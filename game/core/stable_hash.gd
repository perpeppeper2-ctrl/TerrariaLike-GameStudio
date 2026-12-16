class_name StableHash
extends RefCounted
## Deterministic, platform-stable hashing and value noise helpers.
## Used by world generation and save checksums; never use Godot's hash() for
## persisted/deterministic data because its algorithm is not a compatibility contract.

const MASK_31 := 0x7FFFFFFF
const MIX_A := 374761393
const MIX_B := 668265263
const MIX_C := 1274126177


static func sha256_bytes(data: PackedByteArray) -> PackedByteArray:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	if not data.is_empty():
		context.update(data)
	return context.finish()


static func sha256_hex(data: PackedByteArray) -> String:
	return sha256_bytes(data).hex_encode()


static func sha256_text_hex(text: String) -> String:
	return sha256_hex(text.to_utf8_buffer())


static func text_seed(text: String) -> int:
	return text.sha256_text().substr(0, 8).hex_to_int() & MASK_31


static func derive_seed(seed_string: String, stream_name: String, generator_version: int) -> int:
	return text_seed("%s|%s|%d" % [seed_string, stream_name, generator_version])


## Deterministic 31-bit integer mix; all intermediate products stay within int64.
static func mix(seed_value: int, a: int, b: int = 0, c: int = 0) -> int:
	var value := (seed_value + a * MIX_A + b * MIX_B + c * MIX_C) & MASK_31
	value = (value ^ (value >> 13)) & MASK_31
	value = (value * MIX_C + 1) & MASK_31
	value = (value ^ (value >> 16)) & MASK_31
	return value


static func unit(seed_value: int, a: int, b: int = 0, c: int = 0) -> float:
	return float(mix(seed_value, a, b, c)) / float(MASK_31)


static func value_noise_1d(seed_value: int, x: int, wavelength: int) -> float:
	var safe_wavelength := maxi(1, wavelength)
	var scaled := float(x) / float(safe_wavelength)
	var lattice := floori(scaled)
	var t := scaled - float(lattice)
	var a := unit(seed_value, lattice)
	var b := unit(seed_value, lattice + 1)
	t = t * t * (3.0 - 2.0 * t)
	return lerpf(a, b, t)


static func value_noise_2d(seed_value: int, x: int, y: int, cell_size: int) -> float:
	var safe_cell := maxi(1, cell_size)
	var scaled_x := float(x) / float(safe_cell)
	var scaled_y := float(y) / float(safe_cell)
	var ix := floori(scaled_x)
	var iy := floori(scaled_y)
	var tx := scaled_x - float(ix)
	var ty := scaled_y - float(iy)
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var a := unit(seed_value, ix, iy)
	var b := unit(seed_value, ix + 1, iy)
	var c := unit(seed_value, ix, iy + 1)
	var d := unit(seed_value, ix + 1, iy + 1)
	return lerpf(lerpf(a, b, tx), lerpf(c, d, tx), ty)
