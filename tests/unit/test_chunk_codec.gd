extends RefCounted


func _make_sample_chunk(cx: int, cy: int) -> ChunkData:
	var chunk := ChunkData.new(cx, cy)
	chunk.generator_version = 1
	chunk.set_tile(0, 0, &"tile.grass")
	chunk.set_tile(31, 0, &"tile.dirt")
	chunk.set_tile(15, 15, &"tile.stone")
	chunk.set_tile(31, 31, &"tile.basalt")
	chunk.set_wall(5, 5, &"wall.dirt")
	chunk.set_wall(31, 31, &"wall.stone")
	chunk.set_liquid(10, 10, ChunkData.LIQUID_WATER, 4)
	chunk.set_liquid(20, 20, ChunkData.LIQUID_LAVA, 8)
	return chunk


func _repack_with_new_payload(encoded: PackedByteArray, payload: PackedByteArray) -> PackedByteArray:
	var digest := StableHash.sha256_bytes(payload)
	var compressed := payload.compress(FileAccess.COMPRESSION_ZSTD)
	var out := PackedByteArray()
	out.resize(ChunkCodec.HEADER_SIZE + compressed.size())
	for i in 4:
		out[i] = ChunkCodec.MAGIC_BYTES[i]
	out.encode_u16(4, ChunkCodec.FORMAT_VERSION)
	out.encode_u16(6, encoded.decode_u16(6))
	out.encode_s32(8, encoded.decode_s32(8))
	out.encode_s32(12, encoded.decode_s32(12))
	out.encode_u32(16, payload.size())
	for i in ChunkCodec.HASH_SIZE:
		out[20 + i] = digest[i]
	for i in compressed.size():
		out[ChunkCodec.HEADER_SIZE + i] = compressed[i]
	return out


func test_round_trip_and_palette_order_independence(t) -> void:
	var chunk := _make_sample_chunk(-3, 7)
	var encoded := ChunkCodec.encode(chunk)
	t.eq(encoded.ok, true)
	var bytes: PackedByteArray = encoded.bytes
	t.check(bytes.size() > ChunkCodec.HEADER_SIZE, "encoded chunk includes header and compressed payload")
	t.check(bytes.size() <= ChunkCodec.MAX_FILE_SIZE, "encoded chunk within 64 KiB limit")

	var known_tiles := {
		&"tile.grass": true,
		&"tile.dirt": true,
		&"tile.stone": true,
		&"tile.basalt": true,
	}
	var known_walls := {&"wall.dirt": true, &"wall.stone": true}
	var decoded := ChunkCodec.decode(bytes, known_tiles, known_walls)
	t.eq(decoded.ok, true)
	var out_chunk: ChunkData = decoded.chunk
	t.check(out_chunk.equals_content(chunk), "decoded chunk equals source")
	t.eq(out_chunk.tile_x, -3)
	t.eq(out_chunk.tile_y, 7)
	t.eq(out_chunk.get_liquid(10, 10), ChunkData.LIQUID_WATER)
	t.eq(out_chunk.get_liquid_level(10, 10), 4)
	t.eq(out_chunk.get_liquid(20, 20), ChunkData.LIQUID_LAVA)
	t.eq(out_chunk.get_liquid_level(20, 20), 8)

	# Empty chunk round-trip.
	var empty := ChunkData.new(0, 0)
	empty.generator_version = 1
	var enc_empty := ChunkCodec.encode(empty)
	t.eq(enc_empty.ok, true)
	var dec_empty := ChunkCodec.decode(enc_empty.bytes)
	t.eq(dec_empty.ok, true)
	t.check((dec_empty.chunk as ChunkData).equals_content(empty), "empty chunk round-trip")

	# Palette order independence: encoding identical content written in different order produces identical bytes.
	var a := ChunkData.new(2, 3)
	a.generator_version = 1
	a.set_tile(1, 1, &"tile.stone")
	a.set_tile(2, 2, &"tile.dirt")
	var b := ChunkData.new(2, 3)
	b.generator_version = 1
	b.set_tile(2, 2, &"tile.dirt")
	b.set_tile(1, 1, &"tile.stone")
	t.eq(ChunkCodec.encode(a).bytes, ChunkCodec.encode(b).bytes, "palette order independent")


func test_writer_palette_overflow(t) -> void:
	var tile_overflow := ChunkData.new(0, 0)
	tile_overflow.generator_version = 1
	for i in 256:
		tile_overflow.set_tile(i % 32, i / 32, StringName("tile.t_%d" % i))
	var res_tile := ChunkCodec.encode(tile_overflow)
	t.eq(res_tile.ok, false)
	t.eq((res_tile.error as SaveError).code, "PALETTE_OVERFLOW")

	var wall_overflow := ChunkData.new(0, 0)
	wall_overflow.generator_version = 1
	for i in 256:
		wall_overflow.set_wall(i % 32, i / 32, StringName("wall.w_%d" % i))
	var res_wall := ChunkCodec.encode(wall_overflow)
	t.eq(res_wall.ok, false)
	t.eq((res_wall.error as SaveError).code, "PALETTE_OVERFLOW")


func test_decode_corruption_matrix(t) -> void:
	var chunk := _make_sample_chunk(1, 2)
	var valid := ChunkCodec.encode(chunk)
	t.eq(valid.ok, true)
	var bytes: PackedByteArray = valid.bytes

	# Truncated header.
	var short_res := ChunkCodec.decode(bytes.slice(0, 10))
	t.eq(short_res.ok, false)
	t.eq((short_res.error as SaveError).code, "TRUNCATED")

	# Oversized file (> 64 KiB).
	var oversized := PackedByteArray()
	oversized.resize(ChunkCodec.MAX_FILE_SIZE + 1)
	var over_res := ChunkCodec.decode(oversized)
	t.eq(over_res.ok, false)
	t.eq((over_res.error as SaveError).code, "SIZE_LIMIT")

	# Bad magic.
	var bad_magic := bytes.duplicate()
	bad_magic[0] = 0x58
	var magic_res := ChunkCodec.decode(bad_magic)
	t.eq(magic_res.ok, false)
	t.eq((magic_res.error as SaveError).code, "BAD_MAGIC")

	# Unsupported format version.
	var bad_ver := bytes.duplicate()
	bad_ver.encode_u16(4, 99)
	var ver_res := ChunkCodec.decode(bad_ver)
	t.eq(ver_res.ok, false)
	t.eq((ver_res.error as SaveError).code, "UNSUPPORTED_VERSION")

	# Uncompressed size out of bounds (0 and > MAX_UNCOMPRESSED_SIZE).
	var zero_usize := bytes.duplicate()
	zero_usize.encode_u32(16, 0)
	t.eq((ChunkCodec.decode(zero_usize).error as SaveError).code, "SIZE_LIMIT")
	var huge_usize := bytes.duplicate()
	huge_usize.encode_u32(16, ChunkCodec.MAX_UNCOMPRESSED_SIZE + 1)
	t.eq((ChunkCodec.decode(huge_usize).error as SaveError).code, "SIZE_LIMIT")

	# Decompression mismatch (wrong uncompressed_size).
	var wrong_usize := bytes.duplicate()
	wrong_usize.encode_u32(16, bytes.decode_u32(16) - 1)
	t.eq((ChunkCodec.decode(wrong_usize).error as SaveError).code, "DECOMPRESSION_FAILED")

	# Payload SHA-256 mismatch.
	var bad_sha := bytes.duplicate()
	bad_sha[20] ^= 0xFF
	t.eq((ChunkCodec.decode(bad_sha).error as SaveError).code, "CHECKSUM_MISMATCH")

	# Unknown tile / wall ID when known sets are provided.
	var unknown_tile := ChunkCodec.decode(bytes, {&"tile.grass": true}, {&"wall.dirt": true, &"wall.stone": true})
	t.eq(unknown_tile.ok, false)
	t.eq((unknown_tile.error as SaveError).code, "UNKNOWN_ID")
	var unknown_wall := ChunkCodec.decode(bytes, {&"tile.grass": true, &"tile.dirt": true, &"tile.stone": true, &"tile.basalt": true}, {&"wall.dirt": true})
	t.eq(unknown_wall.ok, false)
	t.eq((unknown_wall.error as SaveError).code, "UNKNOWN_ID")

	# Corrupt payload with valid header hash: palette count > 255.
	var orig_usize := bytes.decode_u32(16)
	var orig_payload := bytes.slice(ChunkCodec.HEADER_SIZE).decompress(orig_usize, FileAccess.COMPRESSION_ZSTD)
	var bad_palette_payload := orig_payload.duplicate()
	bad_palette_payload.encode_u16(0, 256)
	var repacked_palette := _repack_with_new_payload(bytes, bad_palette_payload)
	var pal_res := ChunkCodec.decode(repacked_palette)
	t.eq(pal_res.ok, false)
	t.eq((pal_res.error as SaveError).code, "INVALID_PALETTE")

	# Corrupt payload with valid header hash: invalid UTF-8 in palette entry.
	var empty_chunk_bytes: PackedByteArray = ChunkCodec.encode(ChunkData.new(0, 0)).bytes
	var empty_payload := empty_chunk_bytes.slice(ChunkCodec.HEADER_SIZE).decompress(
		empty_chunk_bytes.decode_u32(16), FileAccess.COMPRESSION_ZSTD
	)
	# Insert a 1-entry tile palette containing invalid UTF-8 [0xFF, 0xFE].
	var bad_utf8 := PackedByteArray()
	bad_utf8.resize(2 + 2 + 2 + empty_payload.size() - 2)
	bad_utf8.encode_u16(0, 1)
	bad_utf8.encode_u16(2, 2)
	bad_utf8[4] = 0xFF
	bad_utf8[5] = 0xFE
	for i in range(2, empty_payload.size()):
		bad_utf8[4 + i] = empty_payload[i]
	var utf8_res := ChunkCodec.decode(_repack_with_new_payload(empty_chunk_bytes, bad_utf8))
	t.eq(utf8_res.ok, false)
	t.eq((utf8_res.error as SaveError).code, "INVALID_CHUNK")

	# Corrupt payload with valid header hash: invalid liquid kind / level.
	var bad_liq_payload := empty_payload.duplicate()
	# liquid_kind starts at offset: 2 (tile_count=0) + 2 (wall_count=0) + 2048 + 2048 = 4100.
	bad_liq_payload[4100] = 9
	var liq_res := ChunkCodec.decode(_repack_with_new_payload(empty_chunk_bytes, bad_liq_payload))
	t.eq(liq_res.ok, false)
	t.eq((liq_res.error as SaveError).code, "INVALID_LIQUID")

	var bad_lvl_payload := empty_payload.duplicate()
	bad_lvl_payload[4100] = 1  # water
	bad_lvl_payload[4100 + 1024] = 0  # invalid level 0 for non-empty liquid
	var lvl_res := ChunkCodec.decode(_repack_with_new_payload(empty_chunk_bytes, bad_lvl_payload))
	t.eq(lvl_res.ok, false)
	t.eq((lvl_res.error as SaveError).code, "INVALID_LIQUID")

	# Corrupt payload with valid header hash: trailing byte.
	var trailing_payload := empty_payload.duplicate()
	trailing_payload.append(0x00)
	var trail_res := ChunkCodec.decode(_repack_with_new_payload(empty_chunk_bytes, trailing_payload))
	t.eq(trail_res.ok, false)
	t.eq((trail_res.error as SaveError).code, "INVALID_CHUNK")
