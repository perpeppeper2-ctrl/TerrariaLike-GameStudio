extends RefCounted
## Phase 5 world generation: deterministic structure plans, stamped structures/cabins/arenas/shaft,
## ore distribution by biome/depth/spawn exclusion, depth bands, and chunk determinism.

const SEEDS: Array[String] = ["phase1-alpha", "phase1-bravo", "phase1-charlie"]


func _load_world_for_rect(db: Node, seed_str: String, size_key: String, rect: Rect2i) -> WorldState:
	var dims := TerrainGenerator.world_dimensions(size_key)
	var ws := WorldState.new(db.tile_solids(), dims)
	var counts := TerrainGenerator.chunk_counts(size_key)
	var c0 := Vector2i(floori(float(rect.position.x) / 32.0), floori(float(rect.position.y) / 32.0))
	var c1 := Vector2i(floori(float(rect.end.x) / 32.0), floori(float(rect.end.y) / 32.0))
	for cy in range(maxi(0, c0.y), mini(counts.y - 1, c1.y) + 1):
		for cx in range(maxi(0, c0.x), mini(counts.x - 1, c1.x) + 1):
			ws.set_chunk(TerrainGenerator.generate_chunk(seed_str, size_key, 1, Vector2i(cx, cy)))
	return ws


func test_world_plan_invariants_and_determinism(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)

	t.eq(WorldStructures.plan_world("phase1-alpha", "huge", 1), {}, "unknown size yields empty plan")
	t.eq(WorldStructures.validate_world_plan("phase1-alpha", "huge", 1)["error"], "invalid_size")
	t.eq(WorldStructures.plan_world("phase1-alpha", "standard", 1).is_empty(), false)
	# apply_to_chunk tolerates null/empty inputs.
	WorldStructures.apply_to_chunk({}, ChunkData.new(0, 0))
	WorldStructures.apply_to_chunk(WorldStructures.plan_world("phase1-alpha", "standard", 1), null)

	for seed_str: String in SEEDS:
		for size_key: String in ["standard", "large"]:
			var plan := WorldStructures.plan_world(seed_str, size_key, 1)
			var tag := "%s/%s" % [seed_str, size_key]
			var dims := TerrainGenerator.world_dimensions(size_key)
			t.eq(plan["dims"], dims, "%s dims" % tag)
			var expected_cabins := 10 if size_key == "large" else 6
			var expected_sky := 3 if size_key == "large" else 2
			var expected_ruined := 4 if size_key == "large" else 3

			# Deterministic plan and chunk-facing validation (incl. Hollow shaft connectivity).
			t.eq(WorldStructures.plan_world(seed_str, size_key, 1), plan, "%s plan deterministic" % tag)
			var val := WorldStructures.validate_world_plan(seed_str, size_key, 1)
			t.eq(val["ok"], true, "%s validate_world_plan: %s" % [tag, str(val)])
			t.eq(int(val.get("cabins", -1)), expected_cabins, "%s cabins count" % tag)
			t.eq(int(val.get("shrines", -1)), 4, "%s shrines count" % tag)
			t.eq(int(val.get("skyreach", -1)), expected_sky, "%s skyreach count" % tag)
			t.eq(int(val.get("ruined_works", -1)), expected_ruined, "%s ruined works count" % tag)
			t.eq(int(val.get("arenas", -1)), 5, "%s arenas count" % tag)

			# Spawn sits in Verdant Woods and inside world borders.
			var spawn: Vector2i = plan["spawn"]
			var regions := TerrainGenerator.biome_regions(seed_str, size_key, 1)
			t.eq(TerrainGenerator.biome_at(seed_str, size_key, 1, spawn.x), TerrainGenerator.BIOME_VERDANT, "%s spawn biome" % tag)
			var first_verdant: Dictionary = {}
			for reg: Dictionary in regions:
				if reg["biome"] == TerrainGenerator.BIOME_VERDANT:
					first_verdant = reg
					break
			t.check(spawn.x >= int(first_verdant["start"]) and spawn.x < int(first_verdant["end"]), "%s spawn inside first Verdant region" % tag)
			t.eq(spawn.y, TerrainGenerator.surface_y(seed_str, size_key, 1, spawn.x), "%s spawn on surface" % tag)
			t.check(spawn.x >= 32 and spawn.x < dims.x - 32, "%s spawn x inside borders" % tag)
			t.check(spawn.y >= 24 and spawn.y < dims.y - 80, "%s spawn y valid" % tag)
			var pond: Vector2i = plan["pond"]
			t.eq(pond.y, TerrainGenerator.surface_y(seed_str, size_key, 1, pond.x), "%s pond on surface" % tag)
			t.check(pond.x > spawn.x and pond.x < dims.x - 32, "%s pond right of spawn" % tag)
			# Spawn/pond planned rects match stamped extents; no two placed features overlap.
			var placed_rects: Array[Rect2i] = []
			for f: Dictionary in plan["features"]:
				var fr: Rect2i = f["rect"]
				if f["kind"] == "cabin":
					# Porch extends two tiles to the right of the planned cabin rect.
					fr = Rect2i(fr.position, Vector2i(fr.size.x + 2, fr.size.y))
				for other: Rect2i in placed_rects:
					t.eq(fr.intersects(other), false, "%s feature overlap %s vs %s" % [tag, str(fr), str(other)])
				placed_rects.append(fr)
				if f["kind"] == "spawn_clearing":
					t.eq(fr, Rect2i(spawn.x - 6, spawn.y - 8, 13, 10), "%s spawn rect matches stamping" % tag)
				elif f["kind"] == "starter_pond":
					t.eq(fr, Rect2i(pond.x - 2, pond.y - 3, 5, 6), "%s pond rect matches stamping" % tag)

			# Cabins: 6 NPC cabins (+4 loot cabins on Large), exact rect/furniture layout fields.
			var cabins: Array = plan["cabins"]
			t.eq(cabins.size(), expected_cabins, "%s cabin total" % tag)
			var npc_cabins: Dictionary = {}
			var loot_cabins: Dictionary = {}
			var door_positions: Dictionary = {}
			for i in cabins.size():
				var cabin: Dictionary = cabins[i]
				t.eq(cabin["kind"], "cabin")
				t.eq(cabin["rect"].size, Vector2i(11, 7), "%s cabin rect" % tag)
				var cx: int = cabin["anchor"].x
				var cy: int = cabin["surface_y"]
				t.eq(cabin["anchor"], Vector2i(cx, cy - 1))
				t.eq(cabin["door_pos"], Vector2i(cx + 5, cy - 1), "%s door on right wall" % tag)
				t.eq(cabin["chest_pos"], Vector2i(cx - 3, cy - 1), "%s chest inside cabin" % tag)
				t.eq(cabin["rect"].position, Vector2i(cx - 5, cy - 6))
				t.eq(cabin["rect"].end, Vector2i(cx + 6, cy + 1))
				t.check(not door_positions.has(cabin["door_pos"]), "%s unique cabin door" % tag)
				door_positions[cabin["door_pos"]] = true
				t.check(cabin["rect"].position.x >= 24 and cabin["rect"].end.x < dims.x - 24, "%s cabin within x bounds" % tag)
				if i < WorldStructures.CABIN_NPCS.size():
					var spec: Dictionary = WorldStructures.CABIN_NPCS[i]
					t.eq(cabin["cabin_id"], spec["cabin_id"], "%s NPC cabin id" % tag)
					t.eq(cabin["npc_id"], spec["npc_id"], "%s NPC cabin npc id" % tag)
					t.eq(cabin["biome"], spec["biome"], "%s NPC cabin biome" % tag)
					var npc := db.npcs.get(cabin["npc_id"]) as NpcDef
					t.check(npc != null, "%s NPC def exists" % tag)
					t.eq(npc.cabin_id, cabin["cabin_id"], "%s NPC points back at cabin" % tag)
					t.eq(npc.cabin_biome_id, cabin["biome"], "%s NPC cabin biome matches" % tag)
					npc_cabins[cabin["npc_id"]] = true
				else:
					t.eq(cabin["npc_id"], &"", "%s loot cabin has no NPC" % tag)
					t.check(str(cabin["cabin_id"]).begins_with("cabin.loot_"), "%s loot cabin id" % tag)
					loot_cabins[cabin["cabin_id"]] = true
			t.eq(npc_cabins.size(), 6, "%s all 6 NPCs housed" % tag)
			t.eq(loot_cabins.size(), expected_cabins - 6, "%s unique loot cabins" % tag)

			# Shrines: exactly one per surface biome.
			var shrines: Array = plan["shrines"]
			t.eq(shrines.size(), 4, "%s shrines" % tag)
			var shrine_biomes: Dictionary = {}
			for sh: Dictionary in shrines:
				t.eq(sh["kind"], "surface_shrine")
				t.check(sh["biome"] in TerrainGenerator.SURFACE_BIOMES, "%s shrine biome" % tag)
				t.check(not shrine_biomes.has(sh["biome"]), "%s shrine biome unique" % tag)
				shrine_biomes[sh["biome"]] = true
				t.eq(sh["rect"].size, Vector2i(9, 6))
				t.eq(sh["rect"].position, Vector2i(sh["anchor"].x - 4, sh["surface_y"] - 5))
				t.eq(sh["chest_pos"], sh["anchor"])
			t.eq(shrine_biomes.size(), 4)

			# Skyreach islets: dimensions and sky-band placement.
			var skyreach: Array = plan["skyreach"]
			t.eq(skyreach.size(), expected_sky, "%s skyreach" % tag)
			for i_isl in skyreach.size():
				var isl: Dictionary = skyreach[i_isl]
				t.eq(isl["kind"], "skyreach_islet")
				t.eq(isl["variant"], "shrine" if i_isl % 2 == 0 else "grove", "%s islet variant" % tag)
				t.check(int(isl["width"]) >= 24 and int(isl["width"]) <= 40, "%s islet width 24..40" % tag)
				t.check(int(isl["thickness"]) >= 7 and int(isl["thickness"]) <= 10, "%s islet thickness 7..10" % tag)
				t.check(int(isl["islet_y"]) >= 48 and int(isl["islet_y"]) < 62, "%s islet in sky band" % tag)
				t.eq(isl["rect"].size, Vector2i(isl["width"], int(isl["thickness"]) + 6))
				t.eq(isl["anchor"], Vector2i(isl["chest_pos"].x, int(isl["islet_y"]) - 1))
				t.check(isl["rect"].position.x >= 0 and isl["rect"].end.x <= dims.x, "%s islet within width" % tag)

			# Ruined Works underground rooms.
			var ruined: Array = plan["ruined_works"]
			t.eq(ruined.size(), expected_ruined, "%s ruined" % tag)
			for i in ruined.size():
				var rw: Dictionary = ruined[i]
				t.eq(rw["kind"], "ruined_works")
				t.eq(rw["variant"], i % 3)
				t.eq(rw["variant_kind"], ["spike_hall", "ember_vault", "ice_crypt"][i % 3])
				t.eq(rw["trap_tile"], [&"tile.spike_trap", &"tile.ember_vent", &"tile.ice_slick"][i % 3])
				t.eq(rw["trap_positions"].size(), 4, "%s ruined traps placed" % tag)
				t.eq(rw["safe_row_y"], rw["rect"].position.y + 7, "%s ruined safe row" % tag)
				t.check(rw["elite_id"] != &"" and db.enemies.has(rw["elite_id"]), "%s ruined elite exists" % tag)
				t.eq(rw["rect"].size, Vector2i(25, 10))
				t.check(rw["rect"].position.y > TerrainGenerator.surface_y(seed_str, size_key, 1, rw["rect"].position.x) + 30, "%s ruined underground" % tag)
				t.eq(rw["chest_pos"], rw["anchor"] + Vector2i(8, 2))
				t.check(rw["rect"].end.y < dims.y - 12, "%s ruined above world floor" % tag)

			# Boss arenas: 4 surface biomes + Hollow Deep vault with shaft.
			var arenas: Array = plan["arenas"]
			t.eq(arenas.size(), 5)
			for i in 4:
				var a: Dictionary = arenas[i]
				t.eq(a["kind"], "boss_arena")
				t.eq(a["biome"], TerrainGenerator.SURFACE_BIOMES[i], "%s surface arena biome order" % tag)
				t.eq(a["rect"].size, Vector2i(33, 12))
				t.eq(a["anchor"], Vector2i(a["anchor"].x, a["surface_y"] - 1))
				t.check(a["anchor"].x >= 48 and a["anchor"].x < dims.x - 48, "%s arena inside bounds" % tag)
			var hollow: Dictionary = arenas[4]
			t.eq(hollow["kind"], "hollow_arena")
			t.eq(hollow["biome"], &"biome.hollow_deep")
			t.eq(hollow["vault_rect"].size, Vector2i(40, 16), "%s hollow vault 40x16" % tag)
			t.eq(hollow["rect"].size, Vector2i(41, hollow["rect"].size.y))
			t.eq(hollow["shaft_rect"].position.x, hollow["anchor"].x - 2, "%s shaft centered on anchor" % tag)
			t.eq(hollow["shaft_rect"].size.x, 5, "%s shaft 5 wide" % tag)
			t.check(hollow["shaft_rect"].position.y < hollow["vault_rect"].position.y, "%s shaft above vault" % tag)
			t.eq(hollow["shaft_rect"].end.y, hollow["vault_rect"].position.y + 1, "%s shaft meets vault opening row" % tag)
			t.check(hollow["rect"].position.y >= 0 and hollow["rect"].end.y <= dims.y - 12, "%s hollow arena inside world" % tag)
			t.eq(hollow["gate_pos"], Vector2i(hollow["anchor"].x, hollow["vault_rect"].position.y))
			t.eq(hollow["anchor"], Vector2i(hollow["vault_rect"].position.x + 20, hollow["vault_rect"].position.y + 8))
			t.eq(int(plan["features"].size()), 2 + expected_cabins + 4 + expected_sky + expected_ruined + 5, "%s feature list complete" % tag)

	# Different seeds produce different worlds.
	t.ne(WorldStructures.plan_world("phase1-alpha", "standard", 1)["spawn"],
		WorldStructures.plan_world("phase1-bravo", "standard", 1)["spawn"], "seeds place spawn differently")
	db.free()


func test_world_generation_stamped_structures_and_cabin_housing(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)

	for seed_str: String in SEEDS:
		for size_key: String in ["standard", "large"]:
			var tag := "%s/%s" % [seed_str, size_key]
			var plan := WorldStructures.plan_world(seed_str, size_key, 1)
			var dims: Vector2i = plan["dims"]

			# Spawn clearing: air above, grass surface, dirt below, torch, no solid in clearing.
			var spawn: Vector2i = plan["spawn"]
			var sws := _load_world_for_rect(db, seed_str, size_key, Rect2i(spawn - Vector2i(12, 12), Vector2i(48, 24)))
			for x in range(spawn.x - 6, spawn.x + 7):
				for y in range(spawn.y - 8, spawn.y):
					if Vector2i(x, y) == Vector2i(spawn.x + 3, spawn.y - 1):
						continue
					t.eq(sws.get_tile(Vector2i(x, y)), ChunkData.AIR, "%s spawn clearing air" % tag)
				t.eq(sws.get_tile(Vector2i(x, spawn.y)), TerrainGenerator.TILE_GRASS, "%s spawn clearing grass" % tag)
				t.eq(sws.get_tile(Vector2i(x, spawn.y + 1)), TerrainGenerator.TILE_DIRT, "%s spawn clearing dirt" % tag)
			t.eq(sws.get_tile(Vector2i(spawn.x + 3, spawn.y - 1)), &"tile.torch", "%s spawn torch" % tag)
			t.eq(sws.get_tile(spawn), TerrainGenerator.TILE_GRASS, "%s spawn ground tile" % tag)
			t.eq(sws.get_tile(spawn + Vector2i(0, -1)), ChunkData.AIR, "%s spawn stand cell open" % tag)
			t.eq(sws.is_solid(spawn + Vector2i(0, -1)), false, "%s spawn stand cell walkable" % tag)

			# Starter pond: 5x2 water cells at max level with dirt floor and air above.
			var pond: Vector2i = plan["pond"]
			for x in range(pond.x - 2, pond.x + 3):
				for y in range(pond.y - 3, pond.y):
					t.eq(sws.get_tile(Vector2i(x, y)), ChunkData.AIR, "%s pond air above" % tag)
				for y in range(pond.y, pond.y + 2):
					var pp := Vector2i(x, y)
					t.eq(sws.get_liquid(pp), ChunkData.LIQUID_WATER, "%s pond water" % tag)
					t.eq(sws.get_liquid_level(pp), ChunkData.MAX_LIQUID_LEVEL, "%s pond full level" % tag)
					t.eq(sws.is_solid(pp), false, "%s pond water non-solid" % tag)
				t.eq(sws.get_tile(Vector2i(x, pond.y + 2)), TerrainGenerator.TILE_DIRT, "%s pond floor" % tag)

			# Cabins: every stamped cabin passes the real HousingValidator, has furniture and a dry porch.
			for cabin: Dictionary in plan["cabins"]:
				var rect: Rect2i = cabin["rect"]
				var sy: int = cabin["surface_y"]
				var ax: int = cabin["anchor"].x
				var cws := _load_world_for_rect(db, seed_str, size_key, rect.grow(3))
				var hv := HousingValidator.validate_room(cws, cabin["anchor"], db.tiles)
				t.eq(hv["valid"], true, "%s %s housing valid (%s)" % [tag, cabin["cabin_id"], str(hv.get("reason", ""))])
				t.eq(hv["interior_tiles"], 36, "%s %s interior 36" % [tag, cabin["cabin_id"]])
				var hv_door: Vector2i = hv["door_pos"]
				t.eq(hv_door.x, cabin["door_pos"].x, "%s %s door column detected" % [tag, cabin["cabin_id"]])
				t.check(hv_door.y >= sy - 3 and hv_door.y <= sy - 1, "%s %s door row within 3-high door (%s)" % [tag, cabin["cabin_id"], str(hv_door)])
				t.eq(cws.get_tile(cabin["door_pos"]), &"tile.door", "%s door tile" % tag)
				t.eq(cws.get_tile(Vector2i(hv_door.x, sy - 2)), &"tile.door", "%s middle door tile" % tag)
				t.eq(cws.get_tile(cabin["chest_pos"]), &"tile.chest", "%s chest tile" % tag)
				t.eq(cws.get_tile(Vector2i(ax - 1, sy - 1)), &"tile.table", "%s table tile" % tag)
				t.eq(cws.get_tile(Vector2i(ax + 1, sy - 1)), &"tile.chair", "%s chair tile" % tag)
				t.eq(cws.get_tile(Vector2i(ax, sy - 4)), &"tile.torch", "%s torch tile" % tag)
				t.eq(cws.get_tile(Vector2i(ax - 5, sy)), &"tile.wood", "%s floor tile" % tag)
				t.eq(cws.get_tile(Vector2i(ax, sy - 5)), &"tile.wood", "%s roof tile" % tag)
				t.eq(cws.get_wall(Vector2i(ax, sy - 2)), &"wall.wood", "%s interior back wall" % tag)
				# Porch outside the door is open air on a stone floor.
				var door: Vector2i = cabin["door_pos"]
				for px in [door.x + 1, door.x + 2]:
					for py in range(sy - 3, sy):
						t.eq(cws.get_tile(Vector2i(px, py)), ChunkData.AIR, "%s porch air" % tag)
					t.eq(cws.get_tile(Vector2i(px, sy)), TerrainGenerator.TILE_STONE, "%s porch floor" % tag)

			# Surface shrines: enclosed stone room with a right-wall door, chest, brazier, lore tablet, waypoint.
			for sh: Dictionary in plan["shrines"]:
				var srect: Rect2i = sh["rect"]
				var sws2 := _load_world_for_rect(db, seed_str, size_key, srect.grow(2))
				var sh_ax: int = sh["anchor"].x
				var sh_sy: int = sh["surface_y"]
				t.eq(srect, Rect2i(sh_ax - 4, sh_sy - 5, 9, 6), "%s shrine rect" % tag)
				for x in range(sh_ax - 4, sh_ax + 5):
					t.eq(sws2.get_tile(Vector2i(x, sh_sy)), TerrainGenerator.TILE_STONE, "%s shrine floor" % tag)
					t.eq(sws2.get_tile(Vector2i(x, sh_sy - 5)), TerrainGenerator.TILE_STONE, "%s shrine roof" % tag)
					for y in range(sh_sy - 4, sh_sy):
						var sp := Vector2i(x, y)
						t.eq(sws2.get_wall(sp), &"wall.stone", "%s shrine back wall" % tag)
						if x == sh_ax - 4 or x == sh_ax + 4:
							if sp == Vector2i(sh_ax + 4, sh_sy - 2):
								t.eq(sws2.get_tile(sp), &"tile.door", "%s shrine door" % tag)
							else:
								t.eq(sws2.get_tile(sp), TerrainGenerator.TILE_STONE, "%s shrine side wall" % tag)
						else:
							var interior_tile := sws2.get_tile(sp)
							if interior_tile != ChunkData.AIR:
								t.check(interior_tile in [&"tile.chest", &"tile.stone_brazier", &"tile.lore_tablet", &"tile.waypoint"],
									"%s shrine interior unexpected tile %s" % [tag, interior_tile])
								t.eq(sws2.is_solid(sp), false, "%s shrine furniture non-solid" % tag)
				t.eq(sws2.get_tile(sh["anchor"]), &"tile.chest", "%s shrine chest" % tag)
				t.eq(sws2.get_tile(Vector2i(sh_ax - 2, sh_sy - 1)), &"tile.stone_brazier", "%s shrine brazier" % tag)
				t.eq(sws2.get_tile(Vector2i(sh_ax + 2, sh_sy - 1)), &"tile.lore_tablet", "%s shrine lore tablet" % tag)
				t.eq(sws2.get_tile(Vector2i(sh_ax, sh_sy - 3)), &"tile.waypoint", "%s shrine waypoint" % tag)
				t.check(not sws2.is_solid(Vector2i(sh_ax + 5, sh_sy - 2)), "%s shrine door exit open" % tag)

			# Skyreach islets: grass top, dirt then stone underside, chest and torch on top.
			for isl: Dictionary in plan["skyreach"]:
				var irect: Rect2i = isl["rect"]
				var iy: int = isl["islet_y"]
				var thick: int = isl["thickness"]
				var mid_x: int = isl["anchor"].x
				var iws := _load_world_for_rect(db, seed_str, size_key, irect)
				t.eq(iws.get_tile(Vector2i(mid_x, iy)), TerrainGenerator.TILE_GRASS, "%s islet grass top" % tag)
				for dy in range(1, thick):
					var expect_tile := TerrainGenerator.TILE_DIRT if dy < 3 else TerrainGenerator.TILE_STONE
					t.eq(iws.get_tile(Vector2i(mid_x, iy + dy)), expect_tile, "%s islet layer %d" % [tag, dy])
				t.eq(iws.get_tile(Vector2i(mid_x, iy - 1)), &"tile.chest", "%s islet chest" % tag)
				t.eq(iws.get_tile(Vector2i(mid_x, iy - 2)), ChunkData.AIR, "%s islet open sky above chest" % tag)
				t.eq(iws.get_tile(Vector2i(mid_x - 3, iy - 1)), &"tile.torch", "%s islet torch" % tag)
				t.eq(iws.get_tile(Vector2i(mid_x + 2, iy - 1)), &"tile.skybloom", "%s islet skybloom" % tag)
				if isl["variant"] == "shrine":
					t.eq(iws.get_tile(Vector2i(mid_x - 1, iy - 1)), &"tile.lore_tablet", "%s islet shrine lore" % tag)
					t.eq(iws.get_tile(Vector2i(mid_x + 1, iy - 1)), &"tile.waypoint", "%s islet shrine waypoint" % tag)
				else:
					t.eq(iws.get_tile(Vector2i(mid_x - 1, iy - 1)), &"tile.skybloom", "%s islet grove skybloom" % tag)
				t.eq(iws.get_tile(Vector2i(mid_x, iy + thick)), ChunkData.AIR, "%s islet air below underside" % tag)
				# Edges taper: outermost column is grass plus at least dirt layers.
				t.eq(iws.get_tile(Vector2i(irect.position.x, iy)), TerrainGenerator.TILE_GRASS, "%s islet edge grass" % tag)

			# Ruined Works: stone shell, air interior with stone back wall, passable doorway row, chest + brazier.
			for rw: Dictionary in plan["ruined_works"]:
				var rrect: Rect2i = rw["rect"]
				var rws := _load_world_for_rect(db, seed_str, size_key, rrect.grow(1))
				var rx0 := rrect.position.x
				var ry0 := rrect.position.y
				t.eq(rws.get_tile(rrect.position), TerrainGenerator.TILE_STONE, "%s ruined corner" % tag)
				t.eq(rws.get_tile(Vector2i(rx0, rrect.end.y - 1)), TerrainGenerator.TILE_STONE, "%s ruined floor" % tag)
				t.eq(rws.get_tile(Vector2i(rrect.end.x - 1, rrect.position.y)), TerrainGenerator.TILE_STONE, "%s ruined roof" % tag)
				t.eq(rws.get_wall(Vector2i(rx0 + 1, ry0 + 1)), &"wall.stone", "%s ruined back wall" % tag)
				t.eq(rws.get_tile(rw["chest_pos"]), &"tile.chest", "%s ruined chest" % tag)
				t.eq(rws.get_tile(Vector2i(rw["anchor"].x, rrect.end.y - 2)), &"tile.stone_brazier", "%s ruined brazier" % tag)
				# Variant-specific dividers leave a continuous safe corridor/doorway row above the trap row.
				var doorway_row: int = rw["doorway_row"]
				var safe_row: int = rw["safe_row_y"]
				t.eq(safe_row, doorway_row, "%s ruined safe corridor row" % tag)
				var dividers: Array = rw["dividers"]
				for dx_v: Variant in dividers:
					var dx: int = dx_v
					for y in range(ry0 + 1, doorway_row):
						t.eq(rws.get_tile(Vector2i(dx, y)), TerrainGenerator.TILE_STONE, "%s ruined divider wall" % tag)
					t.eq(rws.get_tile(Vector2i(dx, doorway_row)), ChunkData.AIR, "%s ruined doorway open" % tag)
				for x in range(rx0 + 1, rrect.end.x - 1):
					t.eq(rws.get_tile(Vector2i(x, safe_row)), ChunkData.AIR, "%s ruined safe corridor passable" % tag)
					if not (rws.get_tile(Vector2i(x, ry0 + 2)) in [TerrainGenerator.TILE_STONE, &"tile.chest"]):
						t.eq(rws.get_tile(Vector2i(x, ry0 + 2)), ChunkData.AIR, "%s ruined interior air" % tag)
				for tp: Vector2i in rw["trap_positions"]:
					t.eq(rws.get_tile(tp), rw["trap_tile"], "%s ruined trap tile matches variant" % tag)
					t.eq(rws.get_wall(tp), &"wall.stone", "%s ruined trap back wall" % tag)
				t.check(not (rws.get_tile(rw["elite_pos"]) in [TerrainGenerator.TILE_STONE, &"tile.chest"]), "%s ruined elite cell open" % tag)

			# Surface boss arenas: 33-wide stone floor, clear arena air, brazier.
			for i in 4:
				var arena: Dictionary = plan["arenas"][i]
				var arect: Rect2i = arena["rect"]
				var aws := _load_world_for_rect(db, seed_str, size_key, arect.grow(2))
				var ax: int = arena["anchor"].x
				var sy: int = arena["surface_y"]
				for x in range(ax - 16, ax + 17):
					t.eq(aws.get_tile(Vector2i(x, sy)), TerrainGenerator.TILE_STONE, "%s arena stone floor" % tag)
					for y in range(sy - 8, sy):
						if Vector2i(x, y) == arena["anchor"]:
							t.eq(aws.get_tile(Vector2i(x, y)), &"tile.stone_brazier", "%s arena brazier in clearing" % tag)
						else:
							t.eq(aws.get_tile(Vector2i(x, y)), ChunkData.AIR, "%s arena air" % tag)
				t.eq(aws.get_tile(arena["anchor"]), &"tile.stone_brazier", "%s arena brazier" % tag)
				t.check(not aws.is_solid(arena["anchor"]), "%s arena brazier walk-through" % tag)

			# Hollow Deep arena: worldstone vault with top opening under the gloam-rock shaft, altar inside.
			var hollow: Dictionary = plan["arenas"][4]
			var hrect: Rect2i = hollow["rect"]
			var hws := _load_world_for_rect(db, seed_str, size_key, hrect)
			var vrect: Rect2i = hollow["vault_rect"]
			var srect: Rect2i = hollow["shaft_rect"]
			var h_ax: int = hollow["anchor"].x
			t.eq(hws.get_tile(Vector2i(vrect.position.x, vrect.position.y)), &"tile.worldstone", "%s hollow top-left corner" % tag)
			t.eq(hws.get_tile(Vector2i(h_ax, vrect.position.y)), ChunkData.AIR, "%s hollow gate opening" % tag)
			t.eq(hws.get_tile(Vector2i(vrect.position.x, vrect.end.y - 1)), &"tile.worldstone", "%s hollow unbreakable floor" % tag)
			t.eq(hws.get_tile(Vector2i(vrect.end.x - 1, vrect.position.y + 5)), &"tile.worldstone", "%s hollow right wall" % tag)
			t.eq(hws.get_tile(Vector2i(vrect.position.x + 2, vrect.position.y + 2)), ChunkData.AIR, "%s vault interior air" % tag)
			t.eq(hws.get_tile(Vector2i(h_ax, vrect.end.y - 2)), &"tile.hollow_altar", "%s hollow altar" % tag)
			t.eq(hws.get_tile(Vector2i(vrect.position.x + 2, vrect.end.y - 1)), &"tile.worldstone")
			t.eq(hws.get_tile(Vector2i(srect.position.x, srect.position.y)), TerrainGenerator.TILE_GLOAM_ROCK, "%s shaft left wall" % tag)
			t.eq(hws.get_tile(Vector2i(srect.end.x - 1, srect.position.y + 5)), TerrainGenerator.TILE_GLOAM_ROCK, "%s shaft right wall" % tag)
			t.eq(hws.get_tile(Vector2i(h_ax, srect.position.y + 5)), ChunkData.AIR, "%s shaft interior air" % tag)
			# Vertical shaft is continuously open from just under the vault ceiling up to Deep Caverns.
			for y in range(srect.position.y, vrect.position.y + 1):
				t.eq(hws.get_tile(Vector2i(h_ax, y)), ChunkData.AIR, "%s shaft column open at y=%d" % [tag, y])
			# Unbreakable vault walls reject mining even with the best pickaxe tier.
			var inter := InteractionService.new()
			inter.setup(hws, db.tiles, 1)
			var mine_wall := inter.mine_tile(Vector2i(vrect.position.x, vrect.position.y + 5), "pickaxe", 4)
			t.eq(mine_wall.ok, false, "%s worldstone unbreakable" % tag)
			t.eq(mine_wall.error, "unbreakable")
			t.eq(hws.get_tile(Vector2i(vrect.position.x, vrect.position.y + 5)), &"tile.worldstone")
			t.check(dims.y > hrect.end.y, "%s hollow arena above world floor" % tag)
			# Shaft connectivity floods to the junction above the arena rect; capping the shaft fails.
			var junction: Rect2i = hollow["junction_rect"]
			var cws := _load_world_for_rect(db, seed_str, size_key, hrect.merge(junction).grow(2))
			t.eq(WorldStructures.hollow_arena_connected(cws, hollow), true, "%s hollow shaft connected to junction" % tag)
			for cx_cap in range(srect.position.x + 1, srect.end.x - 1):
				cws.set_tile(Vector2i(cx_cap, srect.position.y), TerrainGenerator.TILE_STONE)
			t.eq(WorldStructures.hollow_arena_connected(cws, hollow), false, "%s capped hollow shaft rejected" % tag)
	db.free()


func test_terrain_ores_depth_bands_and_chunk_determinism(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var seed_str := "phase1-alpha"
	var size_key := "standard"
	var dims := TerrainGenerator.world_dimensions(size_key)
	t.eq(dims, Vector2i(2048, 512))

	# Depth bands and surface biome sampling.
	var bx := 700
	var sy := TerrainGenerator.surface_y(seed_str, size_key, 1, bx)
	t.eq(TerrainGenerator.depth_band(seed_str, size_key, 1, Vector2i(bx, sy - 1)), "sky")
	t.eq(TerrainGenerator.depth_band(seed_str, size_key, 1, Vector2i(bx, sy)), "surface")
	t.eq(TerrainGenerator.depth_band(seed_str, size_key, 1, Vector2i(bx, sy + 23)), "surface")
	t.eq(TerrainGenerator.depth_band(seed_str, size_key, 1, Vector2i(bx, sy + 24)), "shallow")
	t.eq(TerrainGenerator.depth_band(seed_str, size_key, 1, Vector2i(bx, sy + 99)), "shallow")
	t.eq(TerrainGenerator.depth_band(seed_str, size_key, 1, Vector2i(bx, sy + 100)), "deep")
	t.eq(TerrainGenerator.depth_band(seed_str, size_key, 1, Vector2i(bx, sy + 189)), "deep")
	t.eq(TerrainGenerator.depth_band(seed_str, size_key, 1, Vector2i(bx, sy + 190)), "hollow")
	t.eq(TerrainGenerator.depth_band(seed_str, size_key, 1, Vector2i(-1, 10)), "outside")
	t.eq(TerrainGenerator.depth_band(seed_str, size_key, 1, Vector2i(10, dims.y)), "outside")
	t.eq(TerrainGenerator.depth_band(seed_str, "nope", 1, Vector2i(10, 10)), "outside")

	# Deterministic chunk generation and invalid chunk guards.
	var sample_coord := Vector2i(0, 0)
	var first_regions := TerrainGenerator.biome_regions(seed_str, size_key, 1)
	sample_coord = Vector2i((int(first_regions[0]["start"]) + 60) / 32, 8)
	var chunk_a := TerrainGenerator.generate_chunk(seed_str, size_key, 1, sample_coord)
	var chunk_b := TerrainGenerator.generate_chunk(seed_str, size_key, 1, sample_coord)
	for ly in ChunkData.CHUNK_SIZE:
		for lx in ChunkData.CHUNK_SIZE:
			t.eq(chunk_a.get_tile(lx, ly), chunk_b.get_tile(lx, ly), "chunk tile deterministic")
			t.eq(chunk_a.get_liquid(lx, ly), chunk_b.get_liquid(lx, ly), "chunk liquid deterministic")
			t.eq(chunk_a.get_wall(lx, ly), chunk_b.get_wall(lx, ly), "chunk wall deterministic")
	var empty_neg := TerrainGenerator.generate_chunk(seed_str, size_key, 1, Vector2i(-1, 0))
	t.eq(empty_neg.get_tile(5, 5), ChunkData.AIR, "negative chunk empty")
	var counts := TerrainGenerator.chunk_counts(size_key)
	var empty_far := TerrainGenerator.generate_chunk(seed_str, size_key, 1, Vector2i(counts.x, 0))
	t.eq(empty_far.get_tile(5, 5), ChunkData.AIR, "out-of-range chunk empty")
	t.eq(TerrainGenerator.world_dimensions("nope"), Vector2i.ZERO)
	t.eq(TerrainGenerator.chunk_counts("nope"), Vector2i.ZERO)

	# Plan-level ore guarantees for Standard and Large across all fixture seeds:
	# >= 8 key-ore veins per affected surface biome region, >= 20 gloamite veins world-wide
	# (more on Large), vein size 2..6, matching biome/depth band, and no cell within 12 tiles of spawn.
	var ore_ids: Array[StringName] = [
		TerrainGenerator.TILE_SUNSTONE_ORE,
		TerrainGenerator.TILE_FROSTQUARTZ_ORE,
		TerrainGenerator.TILE_EMBER_ORE,
		TerrainGenerator.TILE_GLOAMITE_ORE,
	]
	for seed_i: String in SEEDS:
		for size_plan: String in ["standard", "large"]:
			var ptag := "%s/%s" % [seed_i, size_plan]
			var size_dims := TerrainGenerator.world_dimensions(size_plan)
			var plan_i := WorldStructures.plan_world(seed_i, size_plan, 1)
			var spawn_i: Vector2i = plan_i["spawn"]
			var regions_i := TerrainGenerator.biome_regions(seed_i, size_plan, 1)
			var veins_i: Array = plan_i["ore_veins"]
			var region_veins: Dictionary = {}
			for ri in regions_i.size():
				region_veins[ri] = 0
			var gloamite_veins := 0
			var blocked_rects_i: Array[Rect2i] = []
			for f: Dictionary in plan_i["features"]:
				var fr: Rect2i = f["rect"]
				if str(f["kind"]) == "cabin":
					fr = Rect2i(fr.position, Vector2i(fr.size.x + 2, fr.size.y))
				blocked_rects_i.append(fr)
			var vein_in_structure := 0
			for raw_vein: Variant in veins_i:
				var vein: Dictionary = raw_vein
				var ore: StringName = vein["tile"]
				t.check(ore in ore_ids, "%s vein ore known: %s" % [ptag, ore])
				var cells: Array = vein["cells"]
				t.check(cells.size() >= 2 and cells.size() <= 6, "%s vein size 2..6 (got %d)" % [ptag, cells.size()])
				var center: Vector2i = cells[0]
				for raw_cell: Variant in cells:
					var cell: Vector2i = raw_cell
					t.check(cell.x >= 8 and cell.x < size_dims.x - 8 and cell.y >= 0 and cell.y < size_dims.y - 12,
						"%s vein cell inside world" % ptag)
					t.check(_ore_cell_rule_valid(seed_i, size_plan, cell, ore, spawn_i),
						"%s vein cell rule valid at %s ore %s" % [ptag, str(cell), ore])
					for br: Rect2i in blocked_rects_i:
						if br.has_point(cell):
							vein_in_structure += 1
							break
				if ore == TerrainGenerator.TILE_GLOAMITE_ORE:
					gloamite_veins += 1
				else:
					var region_idx := -1
					for ri in regions_i.size():
						if center.x >= int(regions_i[ri]["start"]) and center.x < int(regions_i[ri]["end"]):
							region_idx = ri
							break
					t.check(region_idx >= 0, "%s vein center maps to a region" % ptag)
					if region_idx >= 0:
						region_veins[region_idx] = int(region_veins[region_idx]) + 1
			t.eq(vein_in_structure, 0, "%s planned vein cells avoid structure rects" % ptag)
			var expected_key_regions := 0
			for ri in regions_i.size():
				var rbiome: StringName = regions_i[ri]["biome"]
				if TerrainGenerator.KEY_ORE_BY_BIOME.has(rbiome):
					expected_key_regions += 1
					t.check(int(region_veins[ri]) >= 8,
						"%s region %d (%s) has >= 8 key-ore veins (got %d)" % [ptag, ri, rbiome, int(region_veins[ri])])
			t.check(expected_key_regions >= 3, "%s has all three key-ore biomes represented" % ptag)
			var min_gloamite := 32 if size_plan == "large" else 20
			t.check(gloamite_veins >= min_gloamite, "%s has >= %d gloamite veins (got %d)" % [ptag, min_gloamite, gloamite_veins])

	# Generated-world ore verification for all Standard fixture seeds: generate every chunk
	# containing planned vein cells (across the whole world, every region) and confirm the
	# output ore matches plan (no stray ore, all four ores present, per-region presence).
	for seed_i: String in SEEDS:
		var plan := WorldStructures.plan_world(seed_i, size_key, 1)
		var spawn: Vector2i = plan["spawn"]
		var regions := TerrainGenerator.biome_regions(seed_i, size_key, 1)
		var veins: Array = plan["ore_veins"]
		var chunk_cells: Dictionary = {}
		for raw_vein: Variant in veins:
			var vein: Dictionary = raw_vein
			var ore: StringName = vein["tile"]
			for raw_cell: Variant in vein["cells"]:
				var cell: Vector2i = raw_cell
				var cc := Vector2i(floori(float(cell.x) / float(ChunkData.CHUNK_SIZE)), floori(float(cell.y) / float(ChunkData.CHUNK_SIZE)))
				if not chunk_cells.has(cc):
					chunk_cells[cc] = {}
				var per_chunk: Dictionary = chunk_cells[cc]
				per_chunk[cell] = ore
		var actual_counts: Dictionary = {}
		for oid: StringName in ore_ids:
			actual_counts[oid] = 0
		var actual_region_ore: Dictionary = {}
		for ri in regions.size():
			actual_region_ore[ri] = 0
		var actual_unexpected := 0
		var actual_rule_violations := 0
		var missing_cave_ore := 0
		var overwritten_planned_ore := 0
		for raw_cc: Variant in chunk_cells.keys():
			var cc: Vector2i = raw_cc
			var chunk := TerrainGenerator.generate_chunk(seed_i, size_key, 1, cc)
			var expected_cells: Dictionary = chunk_cells[cc]
			# Every planned vein cell must survive structure stamping in generated chunks.
			for raw_expected: Variant in expected_cells.keys():
				var ec: Vector2i = raw_expected
				var elx := ec.x - cc.x * ChunkData.CHUNK_SIZE
				var ely := ec.y - cc.y * ChunkData.CHUNK_SIZE
				var expected_ore := StringName(expected_cells[raw_expected])
				var got_tile := chunk.get_tile(elx, ely)
				if got_tile != expected_ore:
					if got_tile == ChunkData.AIR:
						missing_cave_ore += 1
					elif got_tile in [TerrainGenerator.TILE_WORLDWALL, TerrainGenerator.TILE_WORLDSTONE] \
							or got_tile in ore_ids:
						overwritten_planned_ore += 1
					else:
						overwritten_planned_ore += 1
			for ly in ChunkData.CHUNK_SIZE:
				for lx in ChunkData.CHUNK_SIZE:
					var tid := chunk.get_tile(lx, ly)
					if not (tid in ore_ids):
						continue
					var wx := cc.x * ChunkData.CHUNK_SIZE + lx
					var wy := cc.y * ChunkData.CHUNK_SIZE + ly
					var wpos := Vector2i(wx, wy)
					actual_counts[tid] = int(actual_counts[tid]) + 1
					if not expected_cells.has(wpos) or StringName(expected_cells[wpos]) != tid:
						actual_unexpected += 1
					if not _ore_cell_rule_valid(seed_i, size_key, wpos, tid, spawn):
						actual_rule_violations += 1
					for ri in regions.size():
						if wx >= int(regions[ri]["start"]) and wx < int(regions[ri]["end"]):
							if tid == TerrainGenerator.KEY_ORE_BY_BIOME.get(regions[ri]["biome"], &""):
								actual_region_ore[ri] = int(actual_region_ore[ri]) + 1
							break
		t.eq(actual_unexpected, 0, "%s generated ore matches planned vein cells" % seed_i)
		t.eq(overwritten_planned_ore, 0, "%s planned ore survives structure stamping (caves skipped: %d)" % [seed_i, missing_cave_ore])
		t.eq(actual_rule_violations, 0, "%s generated ore obeys biome/depth/spawn rules" % seed_i)
		for oid: StringName in ore_ids:
			t.check(int(actual_counts[oid]) > 0, "%s generated world contains %s (count %d)" % [seed_i, oid, int(actual_counts[oid])])
		for ri in regions.size():
			if TerrainGenerator.KEY_ORE_BY_BIOME.has(regions[ri]["biome"]):
				t.check(int(actual_region_ore[ri]) >= 8,
					"%s region %d (%s) yields >= 8 surviving key-ore cells (got %d)" % [seed_i, ri, regions[ri]["biome"], int(actual_region_ore[ri])])

		# Sample one full chunk column per region for broad rule checks across all biomes.
		var chunk_counts := TerrainGenerator.chunk_counts(size_key)
		var unknown_tiles := 0
		var wrong_ore_for_cell := 0
		var ore_near_spawn := 0
		for region: Dictionary in regions:
			var mid_x := clampi((int(region["start"]) + int(region["end"])) / 2, 24, dims.x - 25)
			var cx := mid_x / 32
			for cy in range(0, chunk_counts.y - 1):
				var chunk := TerrainGenerator.generate_chunk(seed_i, size_key, 1, Vector2i(cx, cy))
				for ly in ChunkData.CHUNK_SIZE:
					for lx in ChunkData.CHUNK_SIZE:
						var tid := chunk.get_tile(lx, ly)
						if tid == ChunkData.AIR:
							continue
						if not db.tiles.has(tid):
							unknown_tiles += 1
							continue
						if not (tid in ore_ids):
							continue
						var wx := cx * ChunkData.CHUNK_SIZE + lx
						var wy := cy * ChunkData.CHUNK_SIZE + ly
						if not _ore_cell_rule_valid(seed_i, size_key, Vector2i(wx, wy), tid, spawn):
							wrong_ore_for_cell += 1
						var dx := wx - spawn.x
						var dy := wy - spawn.y
						if dx * dx + dy * dy < 144:
							ore_near_spawn += 1
		t.eq(unknown_tiles, 0, "%s chunks use only known tiles" % seed_i)
		t.eq(wrong_ore_for_cell, 0, "%s ore only in matching biome/depth" % seed_i)
		t.eq(ore_near_spawn, 0, "%s no ore within 12 tiles of spawn" % seed_i)

		# Spawn-area chunks contain no ore within the 12-tile exclusion radius (explicit check).
		var near_ore := 0
		for cy in range((spawn.y - 12) / 32, (spawn.y + 12) / 32 + 1):
			for cx in range((spawn.x - 12) / 32, (spawn.x + 12) / 32 + 1):
				var chunk := TerrainGenerator.generate_chunk(seed_i, size_key, 1, Vector2i(cx, cy))
				for ly in ChunkData.CHUNK_SIZE:
					for lx in ChunkData.CHUNK_SIZE:
						var tid := chunk.get_tile(lx, ly)
						if not (tid in ore_ids):
							continue
						var wx := cx * ChunkData.CHUNK_SIZE + lx
						var wy := cy * ChunkData.CHUNK_SIZE + ly
						var dx := wx - spawn.x
						var dy := wy - spawn.y
						if dx * dx + dy * dy < 144:
							near_ore += 1
		t.eq(near_ore, 0, "%s spawn area has zero ore within 12 tiles" % seed_i)
	db.free()

func test_ore_vein_maker_rejects_blocked_centers(t) -> void:
	var dims := TerrainGenerator.world_dimensions("standard")
	var terrain_seed := StableHash.derive_seed("p5-blocked-vein", "terrain", 1)
	var sx := 600
	var surface_y := TerrainGenerator._surface_y_with_seed(terrain_seed, dims.y, sx)
	var center := Vector2i(sx, surface_y + 60)
	# Center sits on the left edge of a blocked feature footprint; neighbors outside are valid.
	var blocked: Array[Rect2i] = [Rect2i(center.x, center.y - 16, 40, 32)]
	t.eq(blocked[0].has_point(center), true)
	var vein := TerrainGenerator._make_vein(
		4242, 7, TerrainGenerator.TILE_SUNSTONE_ORE, center, dims, terrain_seed,
		16, dims.x - 16, false, 4, Vector2i(-9999, -9999), blocked
	)
	var cells: Array = vein["cells"]
	t.check(cells.size() >= 2 and cells.size() <= 4, "blocked-center vein still yields 2..4 valid cells (got %d)" % cells.size())
	for raw: Variant in cells:
		var cell: Vector2i = raw
		t.eq(blocked[0].has_point(cell), false, "vein never seeds/grows inside blocked rect at %s" % str(cell))


func _ore_cell_rule_valid(seed_str: String, size_key: String, cell: Vector2i, ore: StringName, spawn: Vector2i) -> bool:
	var dx := cell.x - spawn.x
	var dy := cell.y - spawn.y
	if dx * dx + dy * dy < 144:
		return false
	var depth := cell.y - TerrainGenerator.surface_y(seed_str, size_key, 1, cell.x)
	if depth >= TerrainGenerator.HOLLOW_DEEP_DEPTH:
		return ore == TerrainGenerator.TILE_GLOAMITE_ORE
	if depth < 24:
		return false
	var biome := TerrainGenerator.biome_at(seed_str, size_key, 1, cell.x)
	var expected: StringName = TerrainGenerator.KEY_ORE_BY_BIOME.get(biome, &"")
	return not expected.is_empty() and ore == expected

