class_name TerrainGenerator
extends RefCounted
## Pure, worker-safe procedural world generation (docs/WORLD_DESIGN.md, Phase 3 scope).
## Static functions only: no nodes, autoloads, or shared mutable state.
## Phase 3 generates finite boundaries, 4 surface biome regions, surface strata,
## caves and bounded liquid pockets. Ores, structures, skyreach and decoration are
## Phase 5 content (see docs/PHASE_3_REPORT.md).

const GENERATOR_VERSION := 1
const CHUNK_SIZE := 32
const BORDER_COLUMNS := 8
const BORDER_BOTTOM_ROWS := 12
const SURFACE_BASELINE_RATIO := 0.22
const SURFACE_AMPLITUDE := 24
const HOLLOW_DEEP_DEPTH := 190

const TILE_GRASS := &"tile.grass"
const TILE_DIRT := &"tile.dirt"
const TILE_STONE := &"tile.stone"
const TILE_SAND := &"tile.sand"
const TILE_ICE := &"tile.ice"
const TILE_ASH := &"tile.ash"
const TILE_BASALT := &"tile.basalt"
const TILE_GLOAM_ROCK := &"tile.gloam_rock"
const TILE_WORLDWALL := &"tile.worldwall"
const TILE_WORLDSTONE := &"tile.worldstone"

const BIOME_VERDANT := &"biome.verdant_woods"
const BIOME_SUNSCAR := &"biome.sunscar_desert"
const BIOME_FROSTPEAK := &"biome.frostpeak_range"
const BIOME_CINDER := &"biome.cinder_peaks"
const SURFACE_BIOMES: Array[StringName] = [
	BIOME_VERDANT, BIOME_SUNSCAR, BIOME_FROSTPEAK, BIOME_CINDER,
]


static func world_dimensions(size_key: String) -> Vector2i:
	match size_key:
		"standard":
			return Vector2i(2048, 512)
		"large":
			return Vector2i(4096, 768)
	return Vector2i.ZERO


static func chunk_counts(size_key: String) -> Vector2i:
	var dims := world_dimensions(size_key)
	if dims == Vector2i.ZERO:
		return Vector2i.ZERO
	return Vector2i(
		ceili(float(dims.x) / CHUNK_SIZE),
		ceili(float(dims.y) / CHUNK_SIZE)
	)


static func region_count(world_width: int) -> int:
	return maxi(8, world_width / 256)


static func surface_base_y(world_height: int) -> int:
	return roundi(float(world_height) * SURFACE_BASELINE_RATIO)


static func surface_y(
	seed_string: String,
	size_key: String,
	generator_version: int,
	x: int
) -> int:
	var dims := world_dimensions(size_key)
	if dims == Vector2i.ZERO:
		return 0
	var terrain_seed := StableHash.derive_seed(seed_string, "terrain", generator_version)
	return _surface_y_with_seed(terrain_seed, dims.y, x)


static func biome_regions(
	seed_string: String,
	size_key: String,
	generator_version: int
) -> Array[Dictionary]:
	var dims := world_dimensions(size_key)
	var result: Array[Dictionary] = []
	if dims == Vector2i.ZERO:
		return result
	var count := region_count(dims.x)
	var terrain_seed := StableHash.derive_seed(seed_string, "terrain", generator_version)
	var base_bag: Array[StringName] = [
		BIOME_VERDANT, BIOME_VERDANT, BIOME_SUNSCAR, BIOME_SUNSCAR,
		BIOME_FROSTPEAK, BIOME_FROSTPEAK, BIOME_CINDER, BIOME_CINDER,
	]
	for i in range(base_bag.size() - 1, 0, -1):
		var swap_index := int(floor(StableHash.unit(terrain_seed, i, 202) * float(i + 1)))
		swap_index = clampi(swap_index, 0, i)
		var held := base_bag[i]
		base_bag[i] = base_bag[swap_index]
		base_bag[swap_index] = held
	var boundaries: Array[int] = [0]
	for i in range(1, count):
		var ideal := roundi(float(dims.x) * float(i) / float(count))
		var jitter := roundi((StableHash.unit(terrain_seed, i, 101) * 2.0 - 1.0) * 48.0)
		var boundary := clampi(ideal + jitter, boundaries[i - 1] + 128, dims.x - 128)
		boundaries.append(boundary)
	boundaries.append(dims.x)
	for i in count:
		result.append({
			"index": i,
			"start": boundaries[i],
			"end": boundaries[i + 1],
			"width": boundaries[i + 1] - boundaries[i],
			"biome": base_bag[i % 8],
		})
	return result


static func biome_at(
	seed_string: String,
	size_key: String,
	generator_version: int,
	x: int
) -> StringName:
	var dims := world_dimensions(size_key)
	if dims == Vector2i.ZERO:
		return &""
	return _biome_at_regions(
		biome_regions(seed_string, size_key, generator_version),
		dims.x,
		x
	)


## Returns `sky`, `surface`, `shallow`, `deep`, `hollow`, or `outside`.
static func depth_band(
	seed_string: String,
	size_key: String,
	generator_version: int,
	pos: Vector2i
) -> String:
	var dims := world_dimensions(size_key)
	if dims == Vector2i.ZERO or pos.x < 0 or pos.y < 0 \
		or pos.x >= dims.x or pos.y >= dims.y:
		return "outside"
	var surface := surface_y(seed_string, size_key, generator_version, pos.x)
	var depth := pos.y - surface
	if depth < 0:
		return "sky"
	if depth < 24:
		return "surface"
	if depth < 100:
		return "shallow"
	if depth < HOLLOW_DEEP_DEPTH:
		return "deep"
	return "hollow"


static func generate_chunk(
	seed_string: String,
	size_key: String,
	generator_version: int,
	chunk_coord: Vector2i
) -> ChunkData:
	var chunk := ChunkData.new(chunk_coord.x, chunk_coord.y)
	chunk.generator_version = generator_version
	var dims := world_dimensions(size_key)
	if dims == Vector2i.ZERO:
		return chunk
	var counts := chunk_counts(size_key)
	if chunk_coord.x < 0 or chunk_coord.y < 0 \
		or chunk_coord.x >= counts.x or chunk_coord.y >= counts.y:
		return chunk
	var regions := biome_regions(seed_string, size_key, generator_version)
	var terrain_seed := StableHash.derive_seed(seed_string, "terrain", generator_version)
	var caves_seed := StableHash.derive_seed(seed_string, "caves", generator_version)
	var liquids_seed := StableHash.derive_seed(seed_string, "liquids", generator_version)
	var base_x := chunk_coord.x * CHUNK_SIZE
	var base_y := chunk_coord.y * CHUNK_SIZE
	var column_x := PackedInt32Array()
	var column_surface := PackedInt32Array()
	var column_subdepth := PackedInt32Array()
	var column_biome: Array[StringName] = []
	column_x.resize(CHUNK_SIZE)
	column_surface.resize(CHUNK_SIZE)
	column_subdepth.resize(CHUNK_SIZE)
	column_biome.resize(CHUNK_SIZE)
	for lx in CHUNK_SIZE:
		var wx := base_x + lx
		column_x[lx] = wx
		column_surface[lx] = _surface_y_with_seed(terrain_seed, dims.y, wx)
		column_subdepth[lx] = _subsurface_depth(terrain_seed, wx)
		column_biome[lx] = _biome_at_regions(regions, dims.x, wx)
	for ly in CHUNK_SIZE:
		var wy := base_y + ly
		for lx in CHUNK_SIZE:
			var wx := column_x[lx]
			if wx < BORDER_COLUMNS or wx >= dims.x - BORDER_COLUMNS:
				chunk.set_tile(lx, ly, TILE_WORLDWALL)
				continue
			if wy >= dims.y - BORDER_BOTTOM_ROWS:
				chunk.set_tile(lx, ly, TILE_WORLDSTONE)
				continue
			var surface := column_surface[lx]
			var depth := wy - surface
			var biome := column_biome[lx]
			var tile := ChunkData.AIR
			if depth < 0:
				tile = ChunkData.AIR
			elif depth == 0:
				tile = _surface_tile(biome)
			elif depth <= column_subdepth[lx]:
				tile = _subsurface_tile(biome)
			elif depth >= HOLLOW_DEEP_DEPTH:
				tile = TILE_GLOAM_ROCK
			elif biome == BIOME_CINDER and depth <= column_subdepth[lx] + 12:
				tile = TILE_BASALT
			else:
				tile = TILE_STONE
			if depth > 12 and tile != ChunkData.AIR:
				var cave_a := StableHash.value_noise_2d(caves_seed, wx, wy, 24)
				var cave_b := StableHash.value_noise_2d(caves_seed, wx + 4096, wy + 8192, 11)
				var cave_threshold := 0.68 - minf(float(depth) / 640.0, 0.08)
				if cave_a > cave_threshold and cave_b > 0.42:
					tile = ChunkData.AIR
			chunk.set_tile(lx, ly, tile)
			if tile == ChunkData.AIR and depth > 30:
				var liquid_noise := StableHash.value_noise_2d(liquids_seed, wx, wy, 80)
				if liquid_noise > 0.78:
					var lava := depth >= HOLLOW_DEEP_DEPTH \
						or (biome == BIOME_CINDER and depth > 100)
					chunk.set_liquid(
						lx,
						ly,
						ChunkData.LIQUID_LAVA if lava else ChunkData.LIQUID_WATER,
						ChunkData.MAX_LIQUID_LEVEL
					)
	return chunk


static func _surface_y_with_seed(terrain_seed: int, world_height: int, x: int) -> int:
	var broad := StableHash.value_noise_1d(terrain_seed, x, 128)
	var mid := StableHash.value_noise_1d(terrain_seed, x + 7919, 48)
	var detail := StableHash.value_noise_1d(terrain_seed, x - 3571, 17)
	var mixed := broad * 0.65 + mid * 0.25 + detail * 0.10
	var offset := roundi((mixed * 2.0 - 1.0) * float(SURFACE_AMPLITUDE))
	var base := surface_base_y(world_height)
	return clampi(base + offset, 24, world_height - 80)


static func _subsurface_depth(terrain_seed: int, x: int) -> int:
	return 4 + int(floor(StableHash.unit(terrain_seed, x, 33) * 5.0))


static func _biome_at_regions(regions: Array[Dictionary], world_width: int, x: int) -> StringName:
	var clamped_x := clampi(x, 0, world_width - 1)
	for region: Dictionary in regions:
		if clamped_x >= int(region["start"]) and clamped_x < int(region["end"]):
			return region["biome"]
	return BIOME_VERDANT


static func _surface_tile(biome: StringName) -> StringName:
	match biome:
		BIOME_SUNSCAR:
			return TILE_SAND
		BIOME_FROSTPEAK:
			return TILE_ICE
		BIOME_CINDER:
			return TILE_ASH
		_:
			return TILE_GRASS


static func _subsurface_tile(biome: StringName) -> StringName:
	match biome:
		BIOME_SUNSCAR:
			return TILE_SAND
		BIOME_FROSTPEAK:
			return TILE_ICE
		BIOME_CINDER:
			return TILE_ASH
		_:
			return TILE_DIRT
