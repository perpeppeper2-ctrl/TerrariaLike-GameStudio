class_name WorldStructures
extends RefCounted
## Deterministic placement and validation of Phase 5 world features:
## safe Verdant spawn, 6 NPC cabins (+4 loot cabins on Large), >=4 surface + >=2 skyreach
## shrines/islets, >=2 Ruined Works, 5 Boss Arenas (incl. Hollow Deep vault + shaft).
## Pure static functions: no nodes, autoloads, or disk IO (docs/WORLD_DESIGN.md §2–5, §8).

const CABIN_NPCS: Array[Dictionary] = [
	{"cabin_id": &"cabin.verdant_1", "npc_id": &"npc.marlow", "biome": &"biome.verdant_woods", "occ": 0},
	{"cabin_id": &"cabin.verdant_2", "npc_id": &"npc.orin", "biome": &"biome.verdant_woods", "occ": 1},
	{"cabin_id": &"cabin.sunscar_1", "npc_id": &"npc.tessa", "biome": &"biome.sunscar_desert", "occ": 0},
	{"cabin_id": &"cabin.sunscar_2", "npc_id": &"npc.bryn", "biome": &"biome.sunscar_desert", "occ": 1},
	{"cabin_id": &"cabin.frostpeak_1", "npc_id": &"npc.sable", "biome": &"biome.frostpeak_range", "occ": 0},
	{"cabin_id": &"cabin.cinder_1", "npc_id": &"npc.wren", "biome": &"biome.cinder_peaks", "occ": 0},
]


static func plan_world(
	seed_string: String,
	size_key: String,
	generator_version: int
) -> Dictionary:
	var dims := TerrainGenerator.world_dimensions(size_key)
	if dims == Vector2i.ZERO:
		return {}
	var struct_seed := StableHash.derive_seed(seed_string, "structures", generator_version)
	var sky_seed := StableHash.derive_seed(seed_string, "skyreach", generator_version)
	var regions := TerrainGenerator.biome_regions(seed_string, size_key, generator_version)

	var by_biome: Dictionary = {}
	for r: Dictionary in regions:
		var b: StringName = r["biome"]
		if not by_biome.has(b):
			by_biome[b] = []
		(by_biome[b] as Array).append(r)

	# 1. Safe Verdant spawn clearing (offset from exact region midpoint to preserve strata probes).
	var verdant_regions: Array = by_biome.get(TerrainGenerator.BIOME_VERDANT, [])
	var v0: Dictionary = verdant_regions[0]
	var spawn_x := clampi(int(v0["start"]) + 40, 32, dims.x - 48)
	var spawn_y := TerrainGenerator.surface_y(seed_string, size_key, generator_version, spawn_x)
	var spawn_tile := Vector2i(spawn_x, spawn_y)
	var pond_x := clampi(spawn_x + 28, 24, dims.x - 32)
	var pond_y := TerrainGenerator.surface_y(seed_string, size_key, generator_version, pond_x)

	# Reserved AABB list for every placed structure/clearing, including cabin porches.
	var reserved: Array[Rect2i] = [
		Rect2i(spawn_x - 6, spawn_y - 8, 13, 10),
		Rect2i(pond_x - 2, pond_y - 3, 5, 6),
	]

	var features: Array[Dictionary] = []
	features.append({
		"kind": "spawn_clearing",
		"rect": Rect2i(spawn_x - 6, spawn_y - 8, 13, 10),
		"anchor": spawn_tile,
		"surface_y": spawn_y,
	})
	features.append({
		"kind": "starter_pond",
		"rect": Rect2i(pond_x - 2, pond_y - 3, 5, 6),
		"anchor": Vector2i(pond_x, pond_y),
		"surface_y": pond_y,
	})

	# 2. 6 NPC Cabins (+4 loot-only cabins on Large).
	var cabins: Array[Dictionary] = []
	for spec: Dictionary in CABIN_NPCS:
		var list: Array = by_biome.get(spec["biome"], regions)
		var r: Dictionary = list[int(spec["occ"]) % list.size()]
		var cx := _find_free_x(
			seed_string, size_key, generator_version, r, reserved,
			7, 6, 7, 24, dims.x - 24, struct_seed, cabins.size() + 10
		)
		var cy := TerrainGenerator.surface_y(seed_string, size_key, generator_version, cx)
		reserved.append(Rect2i(cx - 7, cy - 6, 15, 7))
		var cabin := {
			"kind": "cabin",
			"cabin_id": spec["cabin_id"],
			"npc_id": spec["npc_id"],
			"biome": spec["biome"],
			"rect": Rect2i(cx - 5, cy - 6, 11, 7),
			"anchor": Vector2i(cx, cy - 1),
			"door_pos": Vector2i(cx + 5, cy - 1),
			"chest_pos": Vector2i(cx - 3, cy - 1),
			"surface_y": cy,
		}
		cabins.append(cabin)
		features.append(cabin)

	if size_key == "large":
		for extra_i in 4:
			var r: Dictionary = regions[(extra_i * 3 + 2) % regions.size()]
			var cx := _find_free_x(
				seed_string, size_key, generator_version, r, reserved,
				7, 6, 7, 24, dims.x - 24, struct_seed, 100 + extra_i
			)
			var cy := TerrainGenerator.surface_y(seed_string, size_key, generator_version, cx)
			reserved.append(Rect2i(cx - 7, cy - 6, 15, 7))
			var cabin := {
				"kind": "cabin",
				"cabin_id": StringName("cabin.loot_%d" % (extra_i + 1)),
				"npc_id": &"",
				"biome": r["biome"],
				"rect": Rect2i(cx - 5, cy - 6, 11, 7),
				"anchor": Vector2i(cx, cy - 1),
				"door_pos": Vector2i(cx + 5, cy - 1),
				"chest_pos": Vector2i(cx - 3, cy - 1),
				"surface_y": cy,
			}
			cabins.append(cabin)
			features.append(cabin)

	# 3. Surface Shrines (1 per surface biome = 4) + Skyreach Islets & Shrines (2 Standard, 3 Large).
	var shrines: Array[Dictionary] = []
	for i in TerrainGenerator.SURFACE_BIOMES.size():
		var b: StringName = TerrainGenerator.SURFACE_BIOMES[i]
		var list: Array = by_biome.get(b, regions)
		var r: Dictionary = list[list.size() - 1]
		var sx := _find_free_x(
			seed_string, size_key, generator_version, r, reserved,
			4, 5, 6, 24, dims.x - 24, struct_seed, 200 + i
		)
		var sy := TerrainGenerator.surface_y(seed_string, size_key, generator_version, sx)
		reserved.append(Rect2i(sx - 4, sy - 5, 9, 6))
		var sh := {
			"kind": "surface_shrine",
			"biome": b,
			"rect": Rect2i(sx - 4, sy - 5, 9, 6),
			"anchor": Vector2i(sx, sy - 1),
			"chest_pos": Vector2i(sx, sy - 1),
			"surface_y": sy,
		}
		shrines.append(sh)
		features.append(sh)

	var islet_count := 3 if size_key == "large" else 2
	var skyreach: Array[Dictionary] = []
	for i in islet_count:
		var ix := roundi(float(dims.x) * float(i + 1) / float(islet_count + 1))
		ix = clampi(ix, 40, dims.x - 40)
		var width := 24 + int(floor(StableHash.unit(sky_seed, i, 1) * 17.0))  # 24..40 in 20..44
		var thick := 7 + int(floor(StableHash.unit(sky_seed, i, 2) * 4.0))    # 7..10 in 6..12
		var iy := 48 + int(floor(StableHash.unit(sky_seed, i, 3) * 14.0))     # sky band below cy=0
		var half_w := width / 2
		var islet := {
			"kind": "skyreach_islet",
			"variant": "shrine" if i % 2 == 0 else "grove",
			"rect": Rect2i(ix - half_w, iy - 6, width, thick + 6),
			"islet_y": iy,
			"width": width,
			"thickness": thick,
			"anchor": Vector2i(ix, iy - 1),
			"chest_pos": Vector2i(ix, iy - 1),
		}
		skyreach.append(islet)
		features.append(islet)

	# 4. Ruined Works (underground Shallow/Deep, 3 per Standard, 4 per Large).
	var ruined_count := 4 if size_key == "large" else 3
	var ruined_works: Array[Dictionary] = []
	for i in ruined_count:
		var rx := clampi(roundi(float(dims.x) * float(i + 1) / float(ruined_count + 1)) + 16, 48, dims.x - 48)
		var sy := TerrainGenerator.surface_y(seed_string, size_key, generator_version, rx)
		var ry := clampi(sy + 75 + (i % 2) * 45, sy + 40, dims.y - 60)
		var variant := i % 3
		var rect := Rect2i(rx - 12, ry - 6, 25, 10)
		var x0 := rect.position.x
		var floor_row := rect.end.y - 2
		var divider_a := x0 + 8
		var divider_b := x0 + 16
		if variant == 1:
			divider_a = x0 + 7
			divider_b = x0 + 17
		elif variant == 2:
			divider_a = x0 + 9
			divider_b = x0 + 15
		var trap_tile: StringName = &"tile.spike_trap"
		if variant == 1:
			trap_tile = &"tile.ember_vent"
		elif variant == 2:
			trap_tile = &"tile.ice_slick"
		var trap_positions: Array[Vector2i] = []
		var trap_offsets: Array[int] = [3, 5, 14, 22]
		if variant == 1:
			trap_offsets = [2, 5, 10, 18]
		elif variant == 2:
			trap_offsets = [4, 8, 14, 22]
		for off: int in trap_offsets:
			trap_positions.append(Vector2i(x0 + off, floor_row))
		var rw := {
			"kind": "ruined_works",
			"variant": variant,
			"variant_kind": ["spike_hall", "ember_vault", "ice_crypt"][variant],
			"rect": rect,
			"anchor": Vector2i(rx, ry),
			"chest_pos": Vector2i(rx + 8, ry + 2),
			"dividers": [divider_a, divider_b],
			"doorway_row": rect.position.y + 7,
			"safe_row_y": rect.position.y + 7,
			"trap_tile": trap_tile,
			"trap_positions": trap_positions,
			"elite_id": &"enemy.crystal_sentinel",
			"elite_pos": Vector2i(rx, rect.position.y + 7),
		}
		ruined_works.append(rw)
		features.append(rw)

	# 5. 5 Boss Arenas (4 surface biome arenas + Hollow Deep 40x16 vault with access shaft).
	var arenas: Array[Dictionary] = []
	for i in TerrainGenerator.SURFACE_BIOMES.size():
		var b: StringName = TerrainGenerator.SURFACE_BIOMES[i]
		var list: Array = by_biome.get(b, regions)
		var r: Dictionary = list[0]
		var ax := _find_free_x(
			seed_string, size_key, generator_version, r, reserved,
			16, 10, 12, 48, dims.x - 48, struct_seed, 400 + i
		)
		var ay := TerrainGenerator.surface_y(seed_string, size_key, generator_version, ax)
		reserved.append(Rect2i(ax - 16, ay - 10, 33, 12))
		var arena := {
			"kind": "boss_arena",
			"biome": b,
			"rect": Rect2i(ax - 16, ay - 10, 33, 12),
			"anchor": Vector2i(ax, ay - 1),
			"surface_y": ay,
		}
		arenas.append(arena)
		features.append(arena)

	var center_x := dims.x / 2
	var center_offset := roundi((StableHash.unit(struct_seed, 77, 88) * 2.0 - 1.0) * 48.0)
	var h_ax := clampi(center_x + center_offset, 48, dims.x - 48)
	var h_sy := TerrainGenerator.surface_y(seed_string, size_key, generator_version, h_ax)
	var h_ay := clampi(h_sy + TerrainGenerator.HOLLOW_DEEP_DEPTH + 10, h_sy + 190, dims.y - 30)
	var shaft_top_y := h_sy + 130  # Deep Caverns band (+100..+190)
	var junction := Rect2i(h_ax - 3, shaft_top_y - 4, 7, 4)
	var hollow_arena := {
		"kind": "hollow_arena",
		"biome": &"biome.hollow_deep",
		# Includes the junction above the shaft so boundary chunks stamp it.
		"rect": Rect2i(h_ax - 20, shaft_top_y - 4, 41, (h_ay + 10) - (shaft_top_y - 4)),
		"vault_rect": Rect2i(h_ax - 20, h_ay - 8, 40, 16),
		"shaft_rect": Rect2i(h_ax - 2, shaft_top_y, 5, (h_ay - 7) - shaft_top_y),
		"junction_rect": junction,
		"anchor": Vector2i(h_ax, h_ay),
		"gate_pos": Vector2i(h_ax, h_ay - 8),
	}
	arenas.append(hollow_arena)
	features.append(hollow_arena)

	var blocked_rects: Array[Rect2i] = []
	for f: Dictionary in features:
		var fr: Rect2i = f["rect"]
		if str(f["kind"]) == "cabin":
			fr = Rect2i(fr.position, Vector2i(fr.size.x + 2, fr.size.y))
		blocked_rects.append(fr)
	var ore_veins := TerrainGenerator.plan_ore_veins(seed_string, size_key, generator_version, spawn_tile, blocked_rects)
	return {
		"dims": dims,
		"spawn": spawn_tile,
		"pond": Vector2i(pond_x, pond_y),
		"cabins": cabins,
		"shrines": shrines,
		"skyreach": skyreach,
		"ruined_works": ruined_works,
		"arenas": arenas,
		"features": features,
		"ore_veins": ore_veins,
	}


static func apply_to_chunk(plan: Dictionary, chunk: ChunkData) -> void:
	if plan.is_empty() or chunk == null:
		return
	var base_x := chunk.tile_x * ChunkData.CHUNK_SIZE
	var base_y := chunk.tile_y * ChunkData.CHUNK_SIZE
	var chunk_rect := Rect2i(base_x, base_y, ChunkData.CHUNK_SIZE, ChunkData.CHUNK_SIZE)
	for f: Dictionary in plan.get("features", []):
		var frect: Rect2i = f["rect"]
		# Cabins stamp a 2-tile porch to the right, which may spill into the next chunk.
		if str(f["kind"]) == "cabin":
			frect = Rect2i(frect.position, Vector2i(frect.size.x + 2, frect.size.y))
		if not chunk_rect.intersects(frect):
			continue
		match str(f["kind"]):
			"spawn_clearing":
				_stamp_spawn_clearing(chunk, base_x, base_y, f)
			"starter_pond":
				_stamp_pond(chunk, base_x, base_y, f)
			"cabin":
				_stamp_cabin(chunk, base_x, base_y, f)
			"surface_shrine":
				_stamp_surface_shrine(chunk, base_x, base_y, f)
			"skyreach_islet":
				_stamp_skyreach(chunk, base_x, base_y, f)
			"ruined_works":
				_stamp_ruined_works(chunk, base_x, base_y, f)
			"boss_arena":
				_stamp_surface_arena(chunk, base_x, base_y, f)
			"hollow_arena":
				_stamp_hollow_arena(chunk, base_x, base_y, f)


## Validates generated world invariants on a WorldState loaded with all relevant chunks
## or directly via TerrainGenerator (docs/WORLD_DESIGN.md §8, AC-03).
static func validate_world_plan(
	seed_string: String,
	size_key: String,
	generator_version: int = TerrainGenerator.GENERATOR_VERSION
) -> Dictionary:
	var plan := plan_world(seed_string, size_key, generator_version)
	if plan.is_empty():
		return {"ok": false, "error": "invalid_size"}
	var dims: Vector2i = plan["dims"]
	# Every planned feature (cabin rects include the right-side porch) must stay inside
	# world bounds and must not overlap another placed feature.
	var placed: Array[Rect2i] = []
	for f: Dictionary in plan["features"]:
		var fr: Rect2i = f["rect"]
		if str(f["kind"]) == "cabin":
			fr = Rect2i(fr.position, Vector2i(fr.size.x + 2, fr.size.y))
		if fr.position.x < 0 or fr.position.y < 0 or fr.end.x > dims.x or fr.end.y > dims.y:
			return {"ok": false, "error": "feature_out_of_bounds"}
		for other: Rect2i in placed:
			if fr.intersects(other):
				return {"ok": false, "error": "feature_overlap"}
		placed.append(fr)
	var cabins: Array = plan["cabins"]
	var shrines: Array = plan["shrines"]
	var skyreach: Array = plan["skyreach"]
	var ruined: Array = plan["ruined_works"]
	var arenas: Array = plan["arenas"]
	var expected_cabins := 10 if size_key == "large" else 6
	var expected_sky := 3 if size_key == "large" else 2
	if cabins.size() < expected_cabins:
		return {"ok": false, "error": "missing_cabins"}
	if shrines.size() < 4:
		return {"ok": false, "error": "missing_surface_shrines"}
	if skyreach.size() < expected_sky:
		return {"ok": false, "error": "missing_skyreach"}
	if ruined.size() < 2:
		return {"ok": false, "error": "missing_ruined_works"}
	if arenas.size() != 5:
		return {"ok": false, "error": "missing_boss_arenas"}

	# Verify Hollow Deep arena connects through the access shaft to the Deep Caverns junction
	# outside the arena rect, using the full solid-tile map from generated chunks.
	var hollow: Dictionary = arenas[4]
	var hrect: Rect2i = hollow["rect"]
	var junction: Rect2i = hollow["junction_rect"]
	var ext := hrect.merge(junction)
	var min_cx := floori(float(ext.position.x) / ChunkData.CHUNK_SIZE) - 1
	var max_cx := floori(float(ext.end.x) / ChunkData.CHUNK_SIZE) + 1
	var min_cy := floori(float(ext.position.y) / ChunkData.CHUNK_SIZE) - 1
	var max_cy := floori(float(ext.end.y) / ChunkData.CHUNK_SIZE) + 1
	var solids: Dictionary = {ChunkData.AIR: false}
	var ws := WorldState.new(solids, plan["dims"])
	for cy in range(min_cy, max_cy + 1):
		for cx in range(min_cx, max_cx + 1):
			var chunk := TerrainGenerator.generate_chunk(seed_string, size_key, generator_version, Vector2i(cx, cy))
			ws.set_chunk(chunk)
			for ly in ChunkData.CHUNK_SIZE:
				for lx in ChunkData.CHUNK_SIZE:
					var tid := chunk.get_tile(lx, ly)
					if not solids.has(tid):
						solids[tid] = not (tid in _NON_SOLID_TILES)
	ws.set_tile_solids(solids)

	if not hollow_arena_connected(ws, hollow):
		return {"ok": false, "error": "hollow_arena_shaft_blocked"}
	return {
		"ok": true,
		"cabins": cabins.size(),
		"shrines": shrines.size(),
		"skyreach": skyreach.size(),
		"ruined_works": ruined.size(),
		"arenas": arenas.size(),
	}


## Flood-fills from the Hollow Deep arena anchor through the access shaft to the
## Deep Caverns junction outside the arena rect. Capping the shaft must fail.
static func hollow_arena_connected(ws: WorldState, hollow: Dictionary) -> bool:
	if ws == null or hollow.is_empty():
		return false
	var anchor: Vector2i = hollow["anchor"]
	var shaft: Rect2i = hollow["shaft_rect"]
	var junction: Rect2i = hollow.get("junction_rect", Rect2i(shaft.position.x, shaft.position.y - 4, 7, 4))
	var target := Vector2i(shaft.position.x + 2, junction.position.y)
	if ws.is_solid(anchor) or ws.is_solid(target):
		return false
	var visited: Dictionary = {anchor: true}
	var queue: Array[Vector2i] = [anchor]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if cur == target:
			return true
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var nxt := cur + d
			if not ws.is_loaded(nxt) or visited.has(nxt):
				continue
			if not ws.is_solid(nxt):
				visited[nxt] = true
				queue.append(nxt)
	return false


const _NON_SOLID_TILES: Array[StringName] = [
	ChunkData.AIR, &"tile.torch", &"tile.lantern", &"tile.door", &"tile.chest",
	&"tile.table", &"tile.chair", &"tile.sign", &"tile.wood_fence",
	&"tile.glass_window", &"tile.planter_box", &"tile.stone_brazier",
	&"tile.hollow_altar", &"tile.waypoint", &"tile.lore_tablet",
	&"tile.skybloom", &"tile.spike_trap", &"tile.ember_vent", &"tile.ice_slick",
]


static func _set_world_cell(
	chunk: ChunkData,
	base_x: int,
	base_y: int,
	wx: int,
	wy: int,
	tile_id: StringName,
	wall_id: StringName = &"",
	clear_liquid: bool = true
) -> void:
	var lx := wx - base_x
	var ly := wy - base_y
	if not chunk.in_bounds(lx, ly):
		return
	var cur := chunk.get_tile(lx, ly)
	if cur == TerrainGenerator.TILE_WORLDWALL or cur == TerrainGenerator.TILE_WORLDSTONE:
		return
	chunk.set_tile(lx, ly, tile_id)
	if not wall_id.is_empty():
		chunk.set_wall(lx, ly, wall_id)
	if clear_liquid:
		chunk.set_liquid(lx, ly, ChunkData.NO_LIQUID, 0)


static func _stamp_spawn_clearing(chunk: ChunkData, bx: int, by: int, f: Dictionary) -> void:
	var anchor: Vector2i = f["anchor"]
	var sy := int(f["surface_y"])
	for x in range(anchor.x - 6, anchor.x + 7):
		for y in range(sy - 8, sy):
			_set_world_cell(chunk, bx, by, x, y, ChunkData.AIR)
		_set_world_cell(chunk, bx, by, x, sy, TerrainGenerator.TILE_GRASS)
		_set_world_cell(chunk, bx, by, x, sy + 1, TerrainGenerator.TILE_DIRT)
	_set_world_cell(chunk, bx, by, anchor.x + 3, sy - 1, &"tile.torch")


static func _stamp_pond(chunk: ChunkData, bx: int, by: int, f: Dictionary) -> void:
	var anchor: Vector2i = f["anchor"]
	var sy := int(f["surface_y"])
	for x in range(anchor.x - 2, anchor.x + 3):
		for y in range(sy - 3, sy):
			_set_world_cell(chunk, bx, by, x, y, ChunkData.AIR)
		for y in range(sy, sy + 2):
			_set_world_cell(chunk, bx, by, x, y, ChunkData.AIR, &"", false)
			var lx := x - bx
			var ly := y - by
			if chunk.in_bounds(lx, ly):
				chunk.set_liquid(lx, ly, ChunkData.LIQUID_WATER, ChunkData.MAX_LIQUID_LEVEL)
		_set_world_cell(chunk, bx, by, x, sy + 2, TerrainGenerator.TILE_DIRT)


static func _stamp_cabin(chunk: ChunkData, bx: int, by: int, f: Dictionary) -> void:
	var anchor: Vector2i = f["anchor"]
	var sy := int(f["surface_y"])
	var x0 := anchor.x - 5
	var x1 := anchor.x + 5
	var y_top := sy - 5
	for x in range(x0, x1 + 1):
		_set_world_cell(chunk, bx, by, x, sy, &"tile.wood")
		_set_world_cell(chunk, bx, by, x, y_top, &"tile.wood")
		for y in range(y_top + 1, sy):
			if x == x0 or x == x1:
				if x == x1 and y >= sy - 3 and y <= sy - 1:
					_set_world_cell(chunk, bx, by, x, y, &"tile.door", &"wall.wood")
				else:
					_set_world_cell(chunk, bx, by, x, y, &"tile.wood", &"wall.wood")
			else:
				_set_world_cell(chunk, bx, by, x, y, ChunkData.AIR, &"wall.wood")
	# Clear and floor a two-tile porch outside the door so sloped terrain never blocks access.
	for px in [x1 + 1, x1 + 2]:
		for py in range(sy - 3, sy):
			_set_world_cell(chunk, bx, by, px, py, ChunkData.AIR)
		_set_world_cell(chunk, bx, by, px, sy, TerrainGenerator.TILE_STONE)
	# Interior furniture for valid NPC room + starter chest.
	_set_world_cell(chunk, bx, by, anchor.x - 3, sy - 1, &"tile.chest", &"wall.wood")
	_set_world_cell(chunk, bx, by, anchor.x - 1, sy - 1, &"tile.table", &"wall.wood")
	_set_world_cell(chunk, bx, by, anchor.x + 1, sy - 1, &"tile.chair", &"wall.wood")
	_set_world_cell(chunk, bx, by, anchor.x, sy - 4, &"tile.torch", &"wall.wood")


static func _stamp_surface_shrine(chunk: ChunkData, bx: int, by: int, f: Dictionary) -> void:
	var anchor: Vector2i = f["anchor"]
	var sy := int(f["surface_y"])
	var x0 := anchor.x - 4
	var x1 := anchor.x + 4
	var y_top := sy - 5
	for x in range(x0, x1 + 1):
		_set_world_cell(chunk, bx, by, x, sy, TerrainGenerator.TILE_STONE)
		_set_world_cell(chunk, bx, by, x, y_top, TerrainGenerator.TILE_STONE)
		for y in range(y_top + 1, sy):
			if x == x0 or x == x1:
				if x == x1 and y == sy - 2:
					_set_world_cell(chunk, bx, by, x, y, &"tile.door", &"wall.stone")
				else:
					_set_world_cell(chunk, bx, by, x, y, TerrainGenerator.TILE_STONE, &"wall.stone")
			else:
				_set_world_cell(chunk, bx, by, x, y, ChunkData.AIR, &"wall.stone")
	_set_world_cell(chunk, bx, by, anchor.x, sy - 1, &"tile.chest", &"wall.stone")
	_set_world_cell(chunk, bx, by, anchor.x - 2, sy - 1, &"tile.stone_brazier", &"wall.stone")
	_set_world_cell(chunk, bx, by, anchor.x + 2, sy - 1, &"tile.lore_tablet", &"wall.stone")
	_set_world_cell(chunk, bx, by, anchor.x, sy - 3, &"tile.waypoint", &"wall.stone")


static func _stamp_skyreach(chunk: ChunkData, bx: int, by: int, f: Dictionary) -> void:
	var rect: Rect2i = f["rect"]
	var iy := int(f["islet_y"])
	var thick := int(f["thickness"])
	var mid_x: int = (f["anchor"] as Vector2i).x
	for x in range(rect.position.x, rect.end.x):
		var edge_dist := mini(x - rect.position.x, (rect.end.x - 1) - x)
		var local_thick := clampi(mini(thick, edge_dist + 2), 2, thick)
		_set_world_cell(chunk, bx, by, x, iy, TerrainGenerator.TILE_GRASS)
		for dy in range(1, local_thick):
			var tid := TerrainGenerator.TILE_DIRT if dy < 3 else TerrainGenerator.TILE_STONE
			_set_world_cell(chunk, bx, by, x, iy + dy, tid)
	_set_world_cell(chunk, bx, by, mid_x, iy - 1, &"tile.chest")
	_set_world_cell(chunk, bx, by, mid_x - 3, iy - 1, &"tile.torch")
	# Every islet carries skybloom plants; variants differ in shrine or grove dressing.
	for dx: int in [-5, -2, 2, 4, 5]:
		if dx == 0:
			continue
		var px := mid_x + dx
		if px > rect.position.x + 1 and px < rect.end.x - 2:
			_set_world_cell(chunk, bx, by, px, iy - 1, &"tile.skybloom")
	if str(f.get("variant", "shrine")) == "shrine":
		_set_world_cell(chunk, bx, by, mid_x - 1, iy - 1, &"tile.lore_tablet")
		_set_world_cell(chunk, bx, by, mid_x + 1, iy - 1, &"tile.waypoint")
		_set_world_cell(chunk, bx, by, mid_x - 4, iy - 1, &"tile.stone_brazier")
	else:
		_set_world_cell(chunk, bx, by, mid_x - 1, iy - 1, &"tile.skybloom")
		_set_world_cell(chunk, bx, by, mid_x + 1, iy - 1, &"tile.skybloom")


static func _stamp_ruined_works(chunk: ChunkData, bx: int, by: int, f: Dictionary) -> void:
	var rect: Rect2i = f["rect"]
	var anchor: Vector2i = f["anchor"]
	for x in range(rect.position.x, rect.end.x):
		for y in range(rect.position.y, rect.end.y):
			var border := x == rect.position.x or x == rect.end.x - 1 or y == rect.position.y or y == rect.end.y - 1
			if border:
				_set_world_cell(chunk, bx, by, x, y, TerrainGenerator.TILE_STONE, &"wall.stone")
			else:
				_set_world_cell(chunk, bx, by, x, y, ChunkData.AIR, &"wall.stone")
	# Two dividers leave an open doorway row and safe corridor above the trap floor row.
	var doorway_row := int(f.get("doorway_row", rect.position.y + 7))
	for dx: int in f.get("dividers", [rect.position.x + 8, rect.position.x + 16]):
		for y in range(rect.position.y + 1, doorway_row):
			_set_world_cell(chunk, bx, by, dx, y, TerrainGenerator.TILE_STONE, &"wall.stone")
	var trap_tile: StringName = f.get("trap_tile", &"tile.spike_trap")
	for tp: Vector2i in f.get("trap_positions", []):
		_set_world_cell(chunk, bx, by, tp.x, tp.y, trap_tile, &"wall.stone")
	var chest_pos: Vector2i = f["chest_pos"]
	_set_world_cell(chunk, bx, by, chest_pos.x, chest_pos.y, &"tile.chest", &"wall.stone")
	_set_world_cell(chunk, bx, by, anchor.x, rect.end.y - 2, &"tile.stone_brazier", &"wall.stone")


static func _stamp_surface_arena(chunk: ChunkData, bx: int, by: int, f: Dictionary) -> void:
	var rect: Rect2i = f["rect"]
	var sy := int(f["surface_y"])
	for x in range(rect.position.x, rect.end.x):
		for y in range(sy - 8, sy):
			_set_world_cell(chunk, bx, by, x, y, ChunkData.AIR)
		_set_world_cell(chunk, bx, by, x, sy, TerrainGenerator.TILE_STONE)
	var anchor: Vector2i = f["anchor"]
	_set_world_cell(chunk, bx, by, anchor.x, sy - 1, &"tile.stone_brazier")


static func _stamp_hollow_arena(chunk: ChunkData, bx: int, by: int, f: Dictionary) -> void:
	var vrect: Rect2i = f["vault_rect"]
	var srect: Rect2i = f["shaft_rect"]
	var jrect: Rect2i = f.get("junction_rect", Rect2i(srect.position.x, srect.position.y - 4, 7, 4))
	# Carve the Deep Caverns junction above the shaft so the entrance is open outside the arena rect.
	for x in range(jrect.position.x, jrect.end.x):
		for y in range(jrect.position.y, jrect.end.y):
			_set_world_cell(chunk, bx, by, x, y, ChunkData.AIR, &"wall.stone")
	# Carve access shaft from Deep Caverns down into vault ceiling.
	for x in range(srect.position.x, srect.end.x):
		for y in range(srect.position.y, srect.end.y):
			var is_wall := x == srect.position.x or x == srect.end.x - 1
			if is_wall:
				_set_world_cell(chunk, bx, by, x, y, TerrainGenerator.TILE_GLOAM_ROCK, &"wall.stone")
			else:
				_set_world_cell(chunk, bx, by, x, y, ChunkData.AIR, &"wall.stone")
	# 40x16 vault with unbreakable walls/floor and entry opening under shaft.
	for x in range(vrect.position.x, vrect.end.x):
		for y in range(vrect.position.y, vrect.end.y):
			var is_shaft_entry := y == vrect.position.y and x >= srect.position.x + 1 and x <= srect.end.x - 2
			var border := (x == vrect.position.x or x == vrect.end.x - 1 or y == vrect.position.y or y == vrect.end.y - 1) and not is_shaft_entry
			if border:
				_set_world_cell(chunk, bx, by, x, y, TerrainGenerator.TILE_WORLDSTONE, &"wall.stone")
			else:
				_set_world_cell(chunk, bx, by, x, y, ChunkData.AIR, &"wall.stone")
	var anchor: Vector2i = f["anchor"]
	_set_world_cell(chunk, bx, by, anchor.x, vrect.end.y - 2, &"tile.hollow_altar", &"wall.stone")


static func _find_free_x(
	seed_string: String,
	size_key: String,
	generator_version: int,
	region: Dictionary,
	reserved: Array[Rect2i],
	half_w: int,
	top_above: int,
	height: int,
	min_world_x: int,
	max_world_x: int,
	seed_val: int,
	salt: int
) -> int:
	var min_c := min_world_x + half_w
	var max_c := max_world_x - half_w
	var start := clampi(int(region["start"]) + 8, min_c, max_c)
	var end := clampi(int(region["end"]) - 8, min_c, max_c)
	if end < start:
		start = clampi((int(region["start"]) + int(region["end"])) / 2, min_c, max_c)
		end = start
	# Scan the region first (seeded start, wrapping), then the whole usable world band as fallback.
	var passes: Array[Vector2i] = [Vector2i(start, end), Vector2i(min_c, max_c)]
	for pass_range: Vector2i in passes:
		var lo := pass_range.x
		var hi := pass_range.y
		var span := hi - lo
		if span < 0:
			continue
		var first := lo + clampi(roundi(StableHash.unit(seed_val, salt, 0, 19) * float(span)), 0, span)
		for off in span + 1:
			var cand := lo + ((first - lo + off) % (span + 1))
			var sy := TerrainGenerator.surface_y(seed_string, size_key, generator_version, cand)
			var rect := Rect2i(cand - half_w, sy - top_above, half_w * 2 + 1, height)
			var ok := true
			for r: Rect2i in reserved:
				if rect.intersects(r):
					ok = false
					break
			if ok:
				return cand
	return clampi((start + end) / 2, min_c, max_c)
