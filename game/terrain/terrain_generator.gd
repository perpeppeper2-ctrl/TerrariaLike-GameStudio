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
const TILE_SUNSTONE_ORE := &"tile.sunstone_ore"
const TILE_FROSTQUARTZ_ORE := &"tile.frostquartz_ore"
const TILE_EMBER_ORE := &"tile.ember_ore"
const TILE_GLOAMITE_ORE := &"tile.gloamite_ore"
const TILE_WORLDWALL := &"tile.worldwall"
const TILE_WORLDSTONE := &"tile.worldstone"

const BIOME_VERDANT := &"biome.verdant_woods"
const BIOME_SUNSCAR := &"biome.sunscar_desert"
const BIOME_FROSTPEAK := &"biome.frostpeak_range"
const BIOME_CINDER := &"biome.cinder_peaks"
const SURFACE_BIOMES: Array[StringName] = [
	BIOME_VERDANT, BIOME_SUNSCAR, BIOME_FROSTPEAK, BIOME_CINDER,
]
const KEY_ORE_BY_BIOME: Dictionary = {
	BIOME_SUNSCAR: TILE_SUNSTONE_ORE,
	BIOME_FROSTPEAK: TILE_FROSTQUARTZ_ORE,
	BIOME_CINDER: TILE_EMBER_ORE,
}
const VEINS_PER_KEY_REGION := 8
const GLOAMITE_VEINS_STANDARD := 20
const GLOAMITE_VEINS_LARGE := 32
const ORE_HOST_TILES: Array[StringName] = [
	TILE_DIRT, TILE_STONE, TILE_SAND, TILE_ICE, TILE_ASH, TILE_BASALT, TILE_GLOAM_ROCK,
]

# Per-world pure-result cache so streaming each chunk does not recompute plan/regions.
static var _cache_seed: String = ""
static var _cache_size: String = ""
static var _cache_version: int = -1
static var _cache_regions: Array[Dictionary] = []
static var _cache_plan: Dictionary = {}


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
	var world_data := _cached_world_data(seed_string, size_key, generator_version)
	var regions: Array = world_data["regions"]
	var plan: Dictionary = world_data["plan"]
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
	WorldStructures.apply_to_chunk(plan, chunk)
	_apply_ore_veins(plan.get("ore_veins", []), chunk, base_x, base_y)
	return chunk


static func _cached_world_data(
	seed_string: String,
	size_key: String,
	generator_version: int
) -> Dictionary:
	if seed_string != _cache_seed or size_key != _cache_size or generator_version != _cache_version:
		_cache_seed = seed_string
		_cache_size = size_key
		_cache_version = generator_version
		_cache_regions = biome_regions(seed_string, size_key, generator_version)
		_cache_plan = WorldStructures.plan_world(seed_string, size_key, generator_version)
	return {"regions": _cache_regions, "plan": _cache_plan}


static func plan_ore_veins(
	seed_string: String,
	size_key: String,
	generator_version: int,
	spawn_tile: Vector2i = Vector2i(-9999, -9999),
	blocked_rects: Array[Rect2i] = []
) -> Array[Dictionary]:
	var dims := world_dimensions(size_key)
	var veins: Array[Dictionary] = []
	if dims == Vector2i.ZERO:
		return veins
	var regions := biome_regions(seed_string, size_key, generator_version)
	var terrain_seed := StableHash.derive_seed(seed_string, "terrain", generator_version)
	var seed_val := StableHash.derive_seed(seed_string, "ores", generator_version)
	for region_i in regions.size():
		var region: Dictionary = regions[region_i]
		var biome: StringName = region["biome"]
		var ore: StringName = KEY_ORE_BY_BIOME.get(biome, &"")
		if ore.is_empty():
			continue
		var r_start := int(region["start"])
		var r_end := int(region["end"])
		var made := 0
		var attempt := 0
		while made < VEINS_PER_KEY_REGION and attempt < VEINS_PER_KEY_REGION * 16:
			var idx := region_i * 1000 + attempt
			attempt += 1
			var cx := clampi(
				r_start + 20 + int(floor(StableHash.unit(seed_val, idx, 1, 13) * float(r_end - r_start - 40))),
				r_start + 16, r_end - 16
			)
			var depth := 32 + int(floor(StableHash.unit(seed_val, idx, 2, 13) * 145.0))
			var cy := _surface_y_with_seed(terrain_seed, dims.y, cx) + depth
			var vein := _make_vein(
				seed_val, idx, ore, Vector2i(cx, cy), dims, terrain_seed,
				r_start + 8, r_end - 8, false,
				2 + int(floor(StableHash.unit(seed_val, idx, 3, 13) * 5.0)), spawn_tile,
				blocked_rects
			)
			if (vein["cells"] as Array).is_empty():
				continue
			veins.append(vein)
			made += 1
	var gloam_count := GLOAMITE_VEINS_LARGE if size_key == "large" else GLOAMITE_VEINS_STANDARD
	var gloam_made := 0
	var gloam_attempt := 0
	while gloam_made < gloam_count and gloam_attempt < gloam_count * 16:
		var idx := 5000 + gloam_attempt
		var i := gloam_attempt
		gloam_attempt += 1
		var cx := clampi(
			roundi((float(i) + 0.5) / float(gloam_count) * float(dims.x - 32)) + 16 + roundi((StableHash.unit(seed_val, idx, 4, 13) * 2.0 - 1.0) * 18.0),
			16, dims.x - 16
		)
		var cy := _surface_y_with_seed(terrain_seed, dims.y, cx) + HOLLOW_DEEP_DEPTH + 4 + int(floor(StableHash.unit(seed_val, idx, 5, 13) * 28.0))
		var vein := _make_vein(
			seed_val, idx, TILE_GLOAMITE_ORE, Vector2i(cx, cy), dims, terrain_seed,
			12, dims.x - 12, true,
			2 + int(floor(StableHash.unit(seed_val, idx, 6, 13) * 5.0)), spawn_tile,
			blocked_rects
		)
		if (vein["cells"] as Array).is_empty():
			continue
		veins.append(vein)
		gloam_made += 1
	return veins


static func _make_vein(
	seed_val: int,
	index: int,
	ore: StringName,
	center: Vector2i,
	dims: Vector2i,
	terrain_seed: int,
	min_x: int,
	max_x: int,
	hollow_band: bool,
	target_size: int,
	spawn_tile: Vector2i,
	blocked_rects: Array[Rect2i] = []
) -> Dictionary:
	var size := clampi(target_size, 2, 6)
	var cursor_center := center
	for attempt in 4:
		# The seed cell must pass the same rules as every grown cell (blocked rects,
		# depth band, world bounds); otherwise shift and retry instead of seeding inside.
		if not _ore_cell_valid(cursor_center, dims, terrain_seed, min_x, max_x, hollow_band, blocked_rects):
			cursor_center = Vector2i(clampi(cursor_center.x + 24, min_x, max_x), cursor_center.y)
			continue
		var cells: Array[Vector2i] = [cursor_center]
		var cursor := cursor_center
		var guard := 0
		while cells.size() < size and guard < 96:
			guard += 1
			var dir_i := int(floor(StableHash.unit(seed_val, index * 131 + attempt * 17, guard, 71) * 4.0))
			var d: Vector2i = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)][dir_i]
			var nxt := cursor + d
			if not _ore_cell_valid(nxt, dims, terrain_seed, min_x, max_x, hollow_band, blocked_rects):
				continue
			if cells.has(nxt):
				continue
			cells.append(nxt)
			cursor = nxt
		var near_spawn := false
		for cell: Vector2i in cells:
			if cell.distance_to(spawn_tile) < 12.0:
				near_spawn = true
				break
		if not near_spawn and cells.size() >= 2:
			return {"tile": ore, "cells": cells}
		cursor_center = Vector2i(clampi(cursor_center.x + 24, min_x, max_x), cursor_center.y)
	# Deterministic fallback: shift horizontally (staying in the depth band) until a
	# valid non-spawn pair is found, so plan invariants hold for any seed.
	var max_shift := maxi(center.x - min_x, max_x - center.x)
	for step_i in range(1, max_shift + 1):
		for sign_x: int in [-1, 1]:
			var fx := clampi(center.x + sign_x * step_i, min_x, max_x)
			var first_cell := Vector2i(fx, center.y)
			if not _ore_cell_valid(first_cell, dims, terrain_seed, min_x, max_x, hollow_band, blocked_rects):
				continue
			if first_cell.distance_to(spawn_tile) < 12.0:
				continue
			for dir_x: int in [-1, 1]:
				var second_cell := first_cell + Vector2i(dir_x, 0)
				if _ore_cell_valid(second_cell, dims, terrain_seed, min_x, max_x, hollow_band, blocked_rects) \
					and second_cell.distance_to(spawn_tile) >= 12.0:
					return {"tile": ore, "cells": [first_cell, second_cell]}
	return {"tile": ore, "cells": []}


static func _ore_cell_valid(
	cell: Vector2i,
	dims: Vector2i,
	terrain_seed: int,
	min_x: int,
	max_x: int,
	hollow_band: bool,
	blocked_rects: Array[Rect2i] = []
) -> bool:
	if cell.x < min_x or cell.x > max_x or cell.y < 0 or cell.y >= dims.y - 12:
		return false
	for rect: Rect2i in blocked_rects:
		if rect.has_point(cell):
			return false
	var depth := cell.y - _surface_y_with_seed(terrain_seed, dims.y, cell.x)
	if hollow_band:
		return depth >= HOLLOW_DEEP_DEPTH
	return depth >= 24 and depth < HOLLOW_DEEP_DEPTH


static func _apply_ore_veins(
	veins: Array,
	chunk: ChunkData,
	base_x: int,
	base_y: int
) -> void:
	for vein: Variant in veins:
		var v: Dictionary = vein
		var ore: StringName = v["tile"]
		for raw_cell: Variant in v["cells"]:
			var cell: Vector2i = raw_cell
			var lx := cell.x - base_x
			var ly := cell.y - base_y
			if lx < 0 or ly < 0 or lx >= CHUNK_SIZE or ly >= CHUNK_SIZE:
				continue
			if chunk.get_tile(lx, ly) in ORE_HOST_TILES:
				chunk.set_tile(lx, ly, ore)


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
