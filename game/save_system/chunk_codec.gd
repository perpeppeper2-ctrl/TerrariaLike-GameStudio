class_name ChunkCodec
extends RefCounted
## Binary dirty-chunk codec (docs/SAVE_FORMAT.md §5). Bounded explicit parsing:
## no bytes_to_var/object deserialization.

const MAGIC_BYTES := [0x55, 0x53, 0x41, 0x43]  # "USAC"
const FORMAT_VERSION := 1
const HEADER_SIZE := 52
const MAX_FILE_SIZE := 65536
const MAX_UNCOMPRESSED_SIZE := 65536
const MAX_PALETTE_SIZE := 255
const MAX_ID_BYTES := 64
const HASH_SIZE := 32
const CHUNK_CELLS := 1024


static func encode(chunk: ChunkData, generator_version: int = -1) -> Dictionary:
	if chunk == null:
		return _fail("INVALID_CHUNK", "chunk is null")
	var gen := generator_version if generator_version >= 0 else chunk.generator_version
	if gen < 0 or gen > 65535:
		return _fail("INVALID_CHUNK", "generator_version out of u16 range")
	if chunk.tile_x < -2147483648 or chunk.tile_x > 2147483647 \
		or chunk.tile_y < -2147483648 or chunk.tile_y > 2147483647:
		return _fail("INVALID_COORDINATES", "chunk coordinates out of i32 range")
	var tile_id_set: Dictionary = {}
	var wall_id_set: Dictionary = {}
	var liquid_kinds := PackedByteArray()
	var liquid_levels := PackedByteArray()
	liquid_kinds.resize(CHUNK_CELLS)
	liquid_levels.resize(CHUNK_CELLS)
	for y in ChunkData.CHUNK_SIZE:
		for x in ChunkData.CHUNK_SIZE:
			var index := ChunkData.index_of(x, y)
			var tile_id := chunk.get_tile(x, y)
			if tile_id != ChunkData.AIR:
				tile_id_set[String(tile_id)] = true
			var wall_id := chunk.get_wall(x, y)
			if wall_id != ChunkData.NO_WALL:
				wall_id_set[String(wall_id)] = true
			var liquid_id := chunk.get_liquid(x, y)
			var level := chunk.get_liquid_level(x, y)
			var kind := 0
			if liquid_id == ChunkData.LIQUID_WATER:
				kind = 1
			elif liquid_id == ChunkData.LIQUID_LAVA:
				kind = 2
			elif liquid_id != ChunkData.NO_LIQUID:
				return _fail("UNKNOWN_ID", "unknown liquid id '%s'" % liquid_id)
			if kind == 0:
				if level != 0:
					return _fail("INVALID_LIQUID", "none liquid must have level 0")
			elif level < 1 or level > ChunkData.MAX_LIQUID_LEVEL:
				return _fail("INVALID_LIQUID", "liquid level out of 1..8")
			liquid_kinds[index] = kind
			liquid_levels[index] = level
	if tile_id_set.size() > MAX_PALETTE_SIZE:
		return _fail(
			"PALETTE_OVERFLOW",
			"tile palette needs %d entries (max %d)" % [tile_id_set.size(), MAX_PALETTE_SIZE]
		)
	if wall_id_set.size() > MAX_PALETTE_SIZE:
		return _fail(
			"PALETTE_OVERFLOW",
			"wall palette needs %d entries (max %d)" % [wall_id_set.size(), MAX_PALETTE_SIZE]
		)
	var tile_keys: Array = tile_id_set.keys()
	var wall_keys: Array = wall_id_set.keys()
	tile_keys.sort()
	wall_keys.sort()
	var tile_palette: Array[String] = []
	var wall_palette: Array[String] = []
	var payload_size := 2 + 2
	for key: String in tile_keys:
		var bytes := key.to_utf8_buffer()
		if bytes.size() < 1 or bytes.size() > MAX_ID_BYTES:
			return _fail("INVALID_CHUNK", "tile id byte length out of 1..64")
		tile_palette.append(key)
		payload_size += 2 + bytes.size()
	for key: String in wall_keys:
		var bytes := key.to_utf8_buffer()
		if bytes.size() < 1 or bytes.size() > MAX_ID_BYTES:
			return _fail("INVALID_CHUNK", "wall id byte length out of 1..64")
		wall_palette.append(key)
		payload_size += 2 + bytes.size()
	payload_size += CHUNK_CELLS * 2 + CHUNK_CELLS * 2 + CHUNK_CELLS + CHUNK_CELLS
	if payload_size > MAX_UNCOMPRESSED_SIZE:
		return _fail("SIZE_LIMIT", "uncompressed payload exceeds 64 KiB")
	var tile_index: Dictionary = {}
	for i in tile_palette.size():
		tile_index[tile_palette[i]] = i + 1
	var wall_index: Dictionary = {}
	for i in wall_palette.size():
		wall_index[wall_palette[i]] = i + 1
	var payload := PackedByteArray()
	payload.resize(payload_size)
	var offset := 0
	payload.encode_u16(offset, tile_palette.size())
	offset += 2
	for key: String in tile_palette:
		var bytes := key.to_utf8_buffer()
		payload.encode_u16(offset, bytes.size())
		offset += 2
		for b in bytes.size():
			payload[offset + b] = bytes[b]
		offset += bytes.size()
	payload.encode_u16(offset, wall_palette.size())
	offset += 2
	for key: String in wall_palette:
		var bytes := key.to_utf8_buffer()
		payload.encode_u16(offset, bytes.size())
		offset += 2
		for b in bytes.size():
			payload[offset + b] = bytes[b]
		offset += bytes.size()
	for y in ChunkData.CHUNK_SIZE:
		for x in ChunkData.CHUNK_SIZE:
			var tile_id := chunk.get_tile(x, y)
			var index := 0 if tile_id == ChunkData.AIR else int(tile_index[String(tile_id)])
			payload.encode_u16(offset, index)
			offset += 2
	for y in ChunkData.CHUNK_SIZE:
		for x in ChunkData.CHUNK_SIZE:
			var wall_id := chunk.get_wall(x, y)
			var index := 0 if wall_id == ChunkData.NO_WALL else int(wall_index[String(wall_id)])
			payload.encode_u16(offset, index)
			offset += 2
	for i in CHUNK_CELLS:
		payload[offset + i] = liquid_kinds[i]
	offset += CHUNK_CELLS
	for i in CHUNK_CELLS:
		payload[offset + i] = liquid_levels[i]
	offset += CHUNK_CELLS
	if offset != payload_size:
		return _fail("INVALID_CHUNK", "internal payload size mismatch")
	var digest := StableHash.sha256_bytes(payload)
	var compressed := payload.compress(FileAccess.COMPRESSION_ZSTD)
	if compressed.is_empty():
		return _fail("COMPRESSION_FAILED", "zstd compression produced no output")
	var total_size := HEADER_SIZE + compressed.size()
	if total_size > MAX_FILE_SIZE:
		return _fail("SIZE_LIMIT", "chunk file exceeds 64 KiB")
	var bytes := PackedByteArray()
	bytes.resize(total_size)
	for i in 4:
		bytes[i] = MAGIC_BYTES[i]
	bytes.encode_u16(4, FORMAT_VERSION)
	bytes.encode_u16(6, gen)
	bytes.encode_s32(8, chunk.tile_x)
	bytes.encode_s32(12, chunk.tile_y)
	bytes.encode_u32(16, payload.size())
	for i in HASH_SIZE:
		bytes[20 + i] = digest[i]
	for i in compressed.size():
		bytes[HEADER_SIZE + i] = compressed[i]
	return {
		"ok": true,
		"bytes": bytes,
		"size": bytes.size(),
		"sha256": digest.hex_encode(),
	}


static func decode(
	data: PackedByteArray,
	known_tile_ids: Dictionary = {},
	known_wall_ids: Dictionary = {}
) -> Dictionary:
	if data.size() < HEADER_SIZE:
		return _fail("TRUNCATED", "chunk file shorter than header")
	if data.size() > MAX_FILE_SIZE:
		return _fail("SIZE_LIMIT", "chunk file exceeds 64 KiB")
	for i in 4:
		if data[i] != MAGIC_BYTES[i]:
			return _fail("BAD_MAGIC", "chunk magic is not USAC")
	var format_version := data.decode_u16(4)
	if format_version != FORMAT_VERSION:
		return _fail("UNSUPPORTED_VERSION", "unsupported chunk format_version %d" % format_version)
	var generator_version := data.decode_u16(6)
	var chunk_x := data.decode_s32(8)
	var chunk_y := data.decode_s32(12)
	var uncompressed_size := data.decode_u32(16)
	if uncompressed_size < 1 or uncompressed_size > MAX_UNCOMPRESSED_SIZE:
		return _fail("SIZE_LIMIT", "uncompressed_size out of 1..65536")
	var expected_digest := data.slice(20, 20 + HASH_SIZE)
	var compressed := data.slice(HEADER_SIZE)
	if compressed.is_empty():
		return _fail("TRUNCATED", "missing compressed payload")
	var payload := compressed.decompress(uncompressed_size, FileAccess.COMPRESSION_ZSTD)
	if payload.size() != uncompressed_size:
		return _fail(
			"DECOMPRESSION_FAILED",
			"zstd output size mismatch (expected %d, got %d)" % [uncompressed_size, payload.size()]
		)
	if StableHash.sha256_bytes(payload) != expected_digest:
		return _fail("CHECKSUM_MISMATCH", "payload sha256 mismatch")
	var offset := 0
	var tile_count_result := _read_u16(payload, offset)
	if not tile_count_result.ok:
		return tile_count_result
	var tile_count: int = tile_count_result.value
	offset += 2
	if tile_count > MAX_PALETTE_SIZE:
		return _fail("INVALID_PALETTE", "tile palette count %d exceeds 255" % tile_count)
	var tile_palette: Array[StringName] = [ChunkData.AIR]
	var seen_tiles: Dictionary = {}
	for i in tile_count:
		var length_result := _read_u16(payload, offset)
		if not length_result.ok:
			return length_result
		offset += 2
		var byte_len: int = length_result.value
		if byte_len < 1 or byte_len > MAX_ID_BYTES:
			return _fail("INVALID_CHUNK", "tile palette id length out of 1..64")
		if offset + byte_len > payload.size():
			return _fail("TRUNCATED", "tile palette id truncated")
		var entry_bytes := payload.slice(offset, offset + byte_len)
		offset += byte_len
		if not _is_valid_utf8(entry_bytes):
			return _fail("INVALID_CHUNK", "invalid utf8 in tile palette id")
		var entry := entry_bytes.get_string_from_utf8()
		if entry.is_empty() or entry == "air":
			return _fail("INVALID_CHUNK", "invalid tile palette id")
		if seen_tiles.has(entry):
			return _fail("INVALID_PALETTE", "duplicate tile palette id '%s'" % entry)
		if not known_tile_ids.is_empty() and not known_tile_ids.has(StringName(entry)):
			return _fail("UNKNOWN_ID", "unknown tile id '%s'" % entry)
		seen_tiles[entry] = true
		tile_palette.append(StringName(entry))
	var wall_count_result := _read_u16(payload, offset)
	if not wall_count_result.ok:
		return wall_count_result
	var wall_count: int = wall_count_result.value
	offset += 2
	if wall_count > MAX_PALETTE_SIZE:
		return _fail("INVALID_PALETTE", "wall palette count %d exceeds 255" % wall_count)
	var wall_palette: Array[StringName] = [ChunkData.NO_WALL]
	var seen_walls: Dictionary = {}
	for i in wall_count:
		var length_result := _read_u16(payload, offset)
		if not length_result.ok:
			return length_result
		offset += 2
		var byte_len: int = length_result.value
		if byte_len < 1 or byte_len > MAX_ID_BYTES:
			return _fail("INVALID_CHUNK", "wall palette id length out of 1..64")
		if offset + byte_len > payload.size():
			return _fail("TRUNCATED", "wall palette id truncated")
		var entry_bytes := payload.slice(offset, offset + byte_len)
		offset += byte_len
		if not _is_valid_utf8(entry_bytes):
			return _fail("INVALID_CHUNK", "invalid utf8 in wall palette id")
		var entry := entry_bytes.get_string_from_utf8()
		if entry.is_empty() or entry == "none":
			return _fail("INVALID_CHUNK", "invalid wall palette id")
		if seen_walls.has(entry):
			return _fail("INVALID_PALETTE", "duplicate wall palette id '%s'" % entry)
		if not known_wall_ids.is_empty() and not known_wall_ids.has(StringName(entry)):
			return _fail("UNKNOWN_ID", "unknown wall id '%s'" % entry)
		seen_walls[entry] = true
		wall_palette.append(StringName(entry))
	var blocks_offset := offset
	var blocks_bytes := CHUNK_CELLS * 2
	if blocks_offset + blocks_bytes > payload.size():
		return _fail("TRUNCATED", "block array truncated")
	var walls_offset := blocks_offset + blocks_bytes
	if walls_offset + blocks_bytes > payload.size():
		return _fail("TRUNCATED", "wall array truncated")
	var kinds_offset := walls_offset + blocks_bytes
	if kinds_offset + CHUNK_CELLS > payload.size():
		return _fail("TRUNCATED", "liquid kind array truncated")
	var levels_offset := kinds_offset + CHUNK_CELLS
	if levels_offset + CHUNK_CELLS > payload.size():
		return _fail("TRUNCATED", "liquid level array truncated")
	if levels_offset + CHUNK_CELLS != payload.size():
		return _fail("INVALID_CHUNK", "trailing bytes in chunk payload")
	var chunk := ChunkData.new(chunk_x, chunk_y)
	chunk.generator_version = generator_version
	for y in ChunkData.CHUNK_SIZE:
		for x in ChunkData.CHUNK_SIZE:
			var index := ChunkData.index_of(x, y)
			var tile_index := payload.decode_u16(blocks_offset + index * 2)
			if tile_index >= tile_palette.size():
				return _fail("INVALID_PALETTE", "tile palette index %d out of range" % tile_index)
			chunk.set_tile(x, y, tile_palette[tile_index])
			var wall_index := payload.decode_u16(walls_offset + index * 2)
			if wall_index >= wall_palette.size():
				return _fail("INVALID_PALETTE", "wall palette index %d out of range" % wall_index)
			chunk.set_wall(x, y, wall_palette[wall_index])
			var kind := payload[kinds_offset + index]
			var level := payload[levels_offset + index]
			if kind == 0:
				if level != 0:
					return _fail("INVALID_LIQUID", "empty liquid cell has nonzero level")
			elif kind == 1:
				if level < 1 or level > ChunkData.MAX_LIQUID_LEVEL:
					return _fail("INVALID_LIQUID", "water level out of 1..8")
				chunk.set_liquid(x, y, ChunkData.LIQUID_WATER, level)
			elif kind == 2:
				if level < 1 or level > ChunkData.MAX_LIQUID_LEVEL:
					return _fail("INVALID_LIQUID", "lava level out of 1..8")
				chunk.set_liquid(x, y, ChunkData.LIQUID_LAVA, level)
			else:
				return _fail("INVALID_LIQUID", "invalid liquid kind %d" % kind)
	return {"ok": true, "chunk": chunk, "size": data.size()}


static func _read_u16(payload: PackedByteArray, offset: int) -> Dictionary:
	if offset < 0 or offset + 2 > payload.size():
		return _fail("TRUNCATED", "unexpected end of chunk payload")
	return {"ok": true, "value": payload.decode_u16(offset)}


static func _is_valid_utf8(bytes: PackedByteArray) -> bool:
	var i := 0
	var n := bytes.size()
	while i < n:
		var b := bytes[i]
		if b <= 0x7F:
			i += 1
		elif (b & 0xE0) == 0xC0:
			if i + 1 >= n or b < 0xC2 or (bytes[i + 1] & 0xC0) != 0x80:
				return false
			i += 2
		elif (b & 0xF0) == 0xE0:
			if i + 2 >= n or (bytes[i + 1] & 0xC0) != 0x80 or (bytes[i + 2] & 0xC0) != 0x80:
				return false
			var cp := ((b & 0x0F) << 12) | ((bytes[i + 1] & 0x3F) << 6) | (bytes[i + 2] & 0x3F)
			if cp < 0x800 or (cp >= 0xD800 and cp <= 0xDFFF):
				return false
			i += 3
		elif (b & 0xF8) == 0xF0:
			if i + 3 >= n or (bytes[i + 1] & 0xC0) != 0x80 or (bytes[i + 2] & 0xC0) != 0x80 or (bytes[i + 3] & 0xC0) != 0x80:
				return false
			var cp := ((b & 0x07) << 18) | ((bytes[i + 1] & 0x3F) << 12) | ((bytes[i + 2] & 0x3F) << 6) | (bytes[i + 3] & 0x3F)
			if cp < 0x10000 or cp > 0x10FFFF:
				return false
			i += 4
		else:
			return false
	return true


static func _fail(code: String, message: String) -> Dictionary:
	return {"ok": false, "error": SaveError.new(code, message)}
