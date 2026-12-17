extends RefCounted
## Phase 5 world simulation systems: SpawnDirector, LiquidSimulator, HousingValidator, CropSystem.


func test_spawn_director_caps_safe_zones_and_despawn(t) -> void:
	# Budget constants from WORLD_DESIGN §7 / ARCHITECTURE §6.
	t.eq(SpawnDirector.CAP_SURFACE_DAY, 8)
	t.eq(SpawnDirector.CAP_SURFACE_NIGHT, 14)
	t.eq(SpawnDirector.CAP_UNDERGROUND, 12)
	t.eq(SpawnDirector.CAP_HOLLOW_DEEP, 18)
	t.eq(SpawnDirector.BOSS_ADD_CAP, 6)
	t.eq(SpawnDirector.MIN_PLAYER_DIST_TILES, 12.0)
	t.eq(SpawnDirector.DESPAWN_DIST_TILES, 48.0)
	t.eq(SpawnDirector.OFFSCREEN_DESPAWN_SEC, 10.0)
	t.eq(SpawnDirector.HOUSE_SAFE_RADIUS_TILES, 12.0)
	t.eq(SpawnDirector.WORLD_SPAWN_GRACE_SEC, 20.0)
	t.eq(SpawnDirector.WORLD_SPAWN_SAFE_RADIUS_TILES, 16.0)

	t.eq(SpawnDirector.cap_for("surface", false, false), 8)
	t.eq(SpawnDirector.cap_for("sky", false, false), 8)
	t.eq(SpawnDirector.cap_for("surface", true, false), 14)
	t.eq(SpawnDirector.cap_for("shallow", false, false), 12)
	t.eq(SpawnDirector.cap_for("shallow", true, false), 12)
	t.eq(SpawnDirector.cap_for("deep", true, false), 12)
	t.eq(SpawnDirector.cap_for("hollow", false, false), 18)
	t.eq(SpawnDirector.cap_for("hollow", true, false), 18)
	t.eq(SpawnDirector.cap_for("surface", true, true), 0, "boss fight pauses ambient spawns")
	t.eq(SpawnDirector.cap_for("hollow", true, true), 0, "boss active pauses hollow ambient spawns too")

	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	world.create_chunk(Vector2i(0, 0))  # tiles 0..31 loaded; x >= 32 unloaded
	world.set_tile(Vector2i(20, 20), &"tile.dirt")
	# Solid floor tiles below the open-air spawn cells exercised below.
	for floor_pos: Vector2i in [
		Vector2i(5, 14), Vector2i(6, 13), Vector2i(25, 26), Vector2i(5, 6), Vector2i(28, 26)
	]:
		world.set_tile(floor_pos, &"tile.dirt")

	var player := Vector2(5.0, 25.0)
	var spawn := Vector2i(5, 5)
	var doors: Array[Vector2i] = [Vector2i(17, 12)]

	# Creative mode never spawns hostiles.
	var creative := SpawnDirector.can_spawn_at(Vector2(25, 25), player, doors, spawn, 999.0, true, world)
	t.eq(creative["ok"], false)
	t.eq(creative["reason"], "creative_mode")

	# Player exclusion radius 12 tiles (strictly less than 12 blocked; 12 allowed).
	var close := SpawnDirector.can_spawn_at(Vector2(5, 25 - 11.9), player, doors, spawn, 30.0, false, world)
	t.eq(close["reason"], "too_close_to_player")
	var edge := SpawnDirector.can_spawn_at(Vector2(5, 13), player, doors, spawn, 30.0, false, world)
	t.eq(edge["ok"], true, "exactly 12 tiles from player allowed: %s" % str(edge))

	# World spawn grace zone for first 20 s within 16 tiles.
	var grace_pos := Vector2(6, 12)
	t.eq(SpawnDirector.can_spawn_at(grace_pos, player, doors, spawn, 10.0, false, world)["reason"], "spawn_grace_zone")
	t.eq(SpawnDirector.can_spawn_at(grace_pos, player, doors, spawn, 19.9, false, world)["reason"], "spawn_grace_zone")
	var grace_edge := SpawnDirector.can_spawn_at(grace_pos, player, [], spawn, 20.0, false, world)
	t.eq(grace_edge["ok"], true, "grace expires at 20 s")
	var far_from_spawn := Vector2(25, 25)
	t.eq(SpawnDirector.can_spawn_at(far_from_spawn, player, [], spawn, 5.0, false, world)["ok"], true, "outside 16-tile grace radius allowed")

	# NPC house safe radius 12 tiles; 12 exactly allowed.
	t.eq(SpawnDirector.can_spawn_at(Vector2(17, 12), player, doors, spawn, 30.0, false, world)["reason"], "near_npc_house")
	var door_adj := Vector2(15, 5)
	var near_house := SpawnDirector.can_spawn_at(door_adj, player, doors, spawn, 30.0, false, world)
	t.eq(near_house["reason"], "near_npc_house")
	var house_edge := SpawnDirector.can_spawn_at(Vector2(5, 5), player, [Vector2i(17, 5)], spawn, 30.0, false, world)
	t.eq(house_edge["ok"], true, "exactly 12 tiles from house door allowed")

	# Unloaded and solid cells rejected.
	t.eq(SpawnDirector.can_spawn_at(Vector2(40, 5), player, [], spawn, 30.0, false, world)["reason"], "blocked_or_unloaded")
	t.eq(SpawnDirector.can_spawn_at(Vector2(20, 20), player, [], spawn, 30.0, false, world)["reason"], "blocked_or_unloaded")
	# Decor/plant tiles, liquid, and missing solid ground are all rejected at the spawn cell.
	var air_cell := Vector2(28, 25)
	world.set_tile(Vector2i(28, 25), &"tile.torch")
	t.eq(SpawnDirector.can_spawn_at(air_cell, player, [], spawn, 30.0, false, world)["reason"], "blocked_or_unloaded", "decor blocks spawn")
	world.set_tile(Vector2i(28, 25), &"tile.skybloom")
	t.eq(SpawnDirector.can_spawn_at(air_cell, player, [], spawn, 30.0, false, world)["reason"], "blocked_or_unloaded", "plant blocks spawn")
	world.set_tile(Vector2i(28, 25), ChunkData.AIR)
	world.set_liquid(Vector2i(28, 25), ChunkData.LIQUID_WATER, 4)
	t.eq(SpawnDirector.can_spawn_at(air_cell, player, [], spawn, 30.0, false, world)["reason"], "blocked_or_unloaded", "liquid blocks spawn")
	world.set_liquid(Vector2i(28, 25), ChunkData.NO_LIQUID, 0)
	world.set_tile(Vector2i(28, 26), ChunkData.AIR)
	t.eq(SpawnDirector.can_spawn_at(air_cell, player, [], spawn, 30.0, false, world)["reason"], "no_solid_ground", "solid ground required below")
	world.set_tile(Vector2i(28, 26), &"tile.dirt")
	t.eq(SpawnDirector.can_spawn_at(air_cell, player, [], spawn, 30.0, false, world)["ok"], true, "open air over solid ground allowed")
	var no_world := SpawnDirector.can_spawn_at(Vector2(25, 25), player, [], spawn, 30.0, false, null)
	t.eq(no_world["ok"], true, "static tile checks work without WorldState")

	# Enemy selection: biome/time/depth filters, max_alive cap, deterministic weighted pick.
	var biome := db.biomes[&"biome.verdant_woods"] as BiomeDef
	var day_picks: Dictionary = {}
	for i in 120:
		var eid := SpawnDirector.pick_enemy_for(biome, "surface", false, {}, db.enemies, 777, i)
		day_picks[eid] = int(day_picks.get(eid, 0)) + 1
		t.check(eid != &"enemy.sunwillow_wisp", "night-only wisp never spawns by day")
		t.check(eid != &"", "surface daytime pick non-empty for %s" % str(biome.id))
		t.check(db.enemies.has(eid), "picked enemy exists")
	t.check(day_picks.size() >= 2, "weighted picks vary across rolls")
	t.eq(SpawnDirector.pick_enemy_for(biome, "surface", true, {}, db.enemies, 777, 3),
		SpawnDirector.pick_enemy_for(biome, "surface", true, {}, db.enemies, 777, 3), "deterministic pick")
	var night_picks: Dictionary = {}
	for i in 120:
		var eid := SpawnDirector.pick_enemy_for(biome, "surface", true, {}, db.enemies, 777, i)
		night_picks[eid] = int(night_picks.get(eid, 0)) + 1
	t.check(night_picks.has(&"enemy.sunwillow_wisp"), "night unlocks the wisp")
	# Shallow depth excludes surface-max enemies, but allows shallow entrants.
	var shallow_pick := SpawnDirector.pick_enemy_for(biome, "shallow", true, {}, db.enemies, 777, 0)
	t.check(shallow_pick in [&"enemy.mossling", &"enemy.brambleback", &"enemy.sporeling"], "shallow picks a shallow-capable enemy")
	t.ne(shallow_pick, &"enemy.sunwillow_wisp")
	# Hollow band has no Verdant Woods spawns.
	t.eq(SpawnDirector.pick_enemy_for(biome, "hollow", true, {}, db.enemies, 777, 0), &"")
	# max_alive: count at cap removes enemy from pool.
	var counts: Dictionary = {}
	var first_pick := &""
	for i in 10:
		first_pick = SpawnDirector.pick_enemy_for(biome, "surface", false, counts, db.enemies, 555, i)
		if first_pick != &"":
			counts[first_pick] = int(counts.get(first_pick, 0)) + 1
	var cap_def := db.enemies[first_pick] as EnemyDef
	var capped_counts: Dictionary = {first_pick: cap_def.max_alive}
	for i in 100:
		t.ne(SpawnDirector.pick_enemy_for(biome, "surface", false, capped_counts, db.enemies, 555, i),
			first_pick, "capped enemy is not picked")
	var all_capped: Dictionary = {}
	for eid: StringName in db.enemies:
		all_capped[eid] = (db.enemies[eid] as EnemyDef).max_alive
	t.eq(SpawnDirector.pick_enemy_for(biome, "surface", true, all_capped, db.enemies, 555, 0), &"",
		"no eligible enemy when all at max_alive")
	var cinder := db.biomes[&"biome.cinder_peaks"] as BiomeDef
	var cinder_pick := SpawnDirector.pick_enemy_for(cinder, "surface", true, {}, db.enemies, 1, 0)
	t.check(cinder_pick in [&"enemy.cinder_imp", &"enemy.magma_tortoise", &"enemy.ash_wraith", &"enemy.obsidian_hound"], "Cinder biome picks Cinder enemies")
	var hollow := db.biomes[&"biome.hollow_deep"] as BiomeDef
	t.eq(SpawnDirector.pick_enemy_for(hollow, "shallow", true, {}, db.enemies, 1, 0), &"", "hollow biome has no shallow spawns")

	# Despawn: > 48 tiles OR offscreen >= 10 s.
	var origin := Vector2.ZERO
	t.eq(SpawnDirector.should_despawn(Vector2(48, 0), origin, 0.0), false)
	t.eq(SpawnDirector.should_despawn(Vector2(48.01, 0), origin, 0.0), true)
	t.eq(SpawnDirector.should_despawn(Vector2(10, 0), origin, 9.99), false)
	t.eq(SpawnDirector.should_despawn(Vector2(10, 0), origin, 10.0), true)
	db.free()


func _liquid_world(db: Node) -> WorldState:
	var world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	world.create_chunk(Vector2i(0, 0))
	world.create_chunk(Vector2i(1, 0))
	return world


func _shaft_world(db: Node) -> WorldState:
	# 1-wide vertical shaft at x=5, rows 4..6, walls at x=4 and x=6, floor at (5,7).
	var world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	world.create_chunk(Vector2i(0, 0))
	for y in range(4, 7):
		world.set_tile(Vector2i(4, y), &"tile.dirt")
		world.set_tile(Vector2i(6, y), &"tile.dirt")
	world.set_tile(Vector2i(5, 7), &"tile.dirt")
	return world


func test_liquid_simulator_flow_conservation_basalt_and_bounds(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	t.eq(LiquidSimulator.STEP_INTERVAL_SEC, 0.25)
	t.eq(LiquidSimulator.MAX_UPDATES_PER_STEP, 64)

	# Falling water in a sealed shaft: source drains fully into the cell below, conserving levels.
	var shaft := _shaft_world(db)
	shaft.set_liquid(Vector2i(5, 5), ChunkData.LIQUID_WATER, 8)
	var sim := LiquidSimulator.new()
	sim.enqueue_area(Vector2i(5, 5), 0)
	for dt: float in [0.1, 0.1, 0.04]:
		t.eq(sim.step(dt, shaft), 0, "4 Hz throttle: no work before 0.25 s accum")
	t.eq(shaft.get_liquid(Vector2i(5, 5)), ChunkData.LIQUID_WATER)
	var processed := sim.step(0.01, shaft)  # accumulated 0.25
	t.check(processed >= 1, "step at 4 Hz processes queued cells")
	t.eq(shaft.get_liquid(Vector2i(5, 6)), ChunkData.LIQUID_WATER, "water fell down")
	t.eq(shaft.get_liquid_level(Vector2i(5, 6)), 8)
	t.eq(shaft.get_liquid(Vector2i(5, 5)), ChunkData.NO_LIQUID, "source emptied by full transfer")
	t.eq(shaft.get_liquid_level(Vector2i(5, 5)), 0)
	t.eq(sim.step(-1.0, shaft), 0, "negative delta ignored")
	t.eq(sim.step(0.0, shaft), 0, "zero delta ignored")

	# Lateral spread on a floor: water splits toward empty neighbors and conserves total.
	var pool := _liquid_world(db)
	for x in range(0, 13):
		pool.set_tile(Vector2i(x, 7), &"tile.dirt")
	pool.set_liquid(Vector2i(5, 6), ChunkData.LIQUID_WATER, 8)
	var pool_sim := LiquidSimulator.new()
	pool_sim.enqueue_area(Vector2i(5, 6), 0)
	pool_sim.step(0.25, pool)
	t.eq(world_liquid_total(pool, 0, 12, 0, 7), 8, "lateral spread conserves total liquid level")
	t.check(pool.get_liquid_level(Vector2i(4, 6)) > 0 or pool.get_liquid_level(Vector2i(6, 6)) > 0,
		"water spread sideways")
	for x in range(0, 13):
		if pool.get_liquid(Vector2i(x, 6)) == ChunkData.NO_LIQUID:
			continue
		t.check(pool.get_liquid(Vector2i(x, 6)) == ChunkData.LIQUID_WATER and not pool.is_solid(Vector2i(x, 6)),
			"water only in non-solid cells")

	# Partial downward transfer caps at destination room (sealed 1-wide shaft).
	var partial := _shaft_world(db)
	partial.set_liquid(Vector2i(5, 5), ChunkData.LIQUID_WATER, 3)
	partial.set_liquid(Vector2i(5, 6), ChunkData.LIQUID_WATER, 6)
	var partial_sim := LiquidSimulator.new()
	partial_sim.enqueue_area(Vector2i(5, 5), 0)
	partial_sim.step(0.25, partial)
	t.eq(partial.get_liquid_level(Vector2i(5, 6)), 8, "destination fills to max 8")
	t.eq(partial.get_liquid_level(Vector2i(5, 5)), 1, "remainder stays at source")
	t.eq(partial.get_liquid_level(Vector2i(5, 6)) + partial.get_liquid_level(Vector2i(5, 5)), 9)

	# Level 1 never spreads sideways.
	var one_world := _liquid_world(db)
	for x in range(0, 13):
		one_world.set_tile(Vector2i(x, 7), &"tile.dirt")
	one_world.set_liquid(Vector2i(5, 6), ChunkData.LIQUID_WATER, 1)
	var one_sim := LiquidSimulator.new()
	one_sim.enqueue_area(Vector2i(5, 6), 0)
	one_sim.step(0.25, one_world)
	t.eq(one_world.get_liquid_level(Vector2i(5, 6)), 1)
	t.eq(one_world.get_liquid(Vector2i(4, 6)), ChunkData.NO_LIQUID, "level 1 cannot spread")
	t.eq(one_world.get_liquid(Vector2i(6, 6)), ChunkData.NO_LIQUID)

	# Level 2 splits 1/1 into an empty side.
	t.eq(one_world.set_liquid(Vector2i(5, 6), ChunkData.LIQUID_WATER, 2).ok, true)
	one_sim.enqueue_area(Vector2i(5, 6), 0)
	one_sim.step(0.25, one_world)
	t.eq(world_liquid_total(one_world, 0, 12, 0, 7), 2, "level 2 lateral split conserves liquid")
	t.eq(one_world.get_liquid_level(Vector2i(4, 6)), 1, "level 2 sends 1 to the first side")
	t.eq(one_world.get_liquid_level(Vector2i(5, 6)), 1, "level 2 keeps 1 at source")
	t.eq(one_world.get_liquid_level(Vector2i(6, 6)), 0)

	# Lateral spread requires a neighbor at least 2 levels lower (4 vs 3 does not flow).
	var flat := _liquid_world(db)
	for x in range(4, 8):
		flat.set_tile(Vector2i(x, 7), &"tile.dirt")
	flat.set_tile(Vector2i(4, 6), &"tile.dirt")
	flat.set_tile(Vector2i(7, 6), &"tile.dirt")
	flat.set_liquid(Vector2i(5, 6), ChunkData.LIQUID_WATER, 4)
	flat.set_liquid(Vector2i(6, 6), ChunkData.LIQUID_WATER, 3)
	var flat_sim := LiquidSimulator.new()
	flat_sim.enqueue_area(Vector2i(5, 6), 0)
	flat_sim.enqueue_area(Vector2i(6, 6), 0)
	flat_sim.step(0.25, flat)
	t.eq(flat.get_liquid_level(Vector2i(5, 6)), 4, "no lateral flow when neighbor is only 1 lower")
	t.eq(flat.get_liquid_level(Vector2i(6, 6)), 3, "neighbor level unchanged")
	t.eq(flat.get_liquid_level(Vector2i(4, 6)), 0, "solid wall blocks spread")
	t.eq(flat.get_liquid_level(Vector2i(7, 6)), 0)
	# 4 vs 2 (exactly 2 lower) flows by (4-2)/2 = 1.
	flat.set_liquid(Vector2i(6, 6), ChunkData.LIQUID_WATER, 2)
	flat_sim.enqueue_area(Vector2i(5, 6), 0)
	flat_sim.step(0.25, flat)
	t.eq(flat.get_liquid_level(Vector2i(5, 6)), 3, "4 flows to 2 by half the difference")
	t.eq(flat.get_liquid_level(Vector2i(6, 6)), 3)

	# Water + lava contact converts the lava cell to unbreakable basalt and removes lava.
	var hot := _liquid_world(db)
	var wpos := Vector2i(20, 20)
	var lpos := Vector2i(21, 20)
	hot.set_tile(Vector2i(19, 20), &"tile.dirt")
	hot.set_tile(Vector2i(20, 21), &"tile.dirt")
	hot.set_liquid(wpos, ChunkData.LIQUID_WATER, 4)
	hot.set_liquid(lpos, ChunkData.LIQUID_LAVA, 8)
	var hot_sim := LiquidSimulator.new()
	hot_sim.enqueue_area(wpos, 0)
	var changed := hot_sim.step(0.25, hot)
	t.check(changed >= 1, "basalt formation processed")
	t.eq(hot.get_tile(lpos), &"tile.basalt", "lava cell becomes basalt")
	t.check(hot.is_solid(lpos), "basalt is solid/unbreakable-class tile")
	t.eq(hot.get_liquid(lpos), ChunkData.NO_LIQUID)
	t.eq(hot.get_liquid_level(lpos), 0)
	t.eq(hot.get_liquid(wpos), ChunkData.LIQUID_WATER, "water survives contact")
	# Lava first with water neighbor also turns the lava cell to basalt.
	var hot2 := _liquid_world(db)
	var lpos2 := Vector2i(24, 20)
	var wpos2 := Vector2i(25, 20)
	hot2.set_tile(Vector2i(26, 20), &"tile.dirt")
	hot2.set_tile(Vector2i(25, 21), &"tile.dirt")
	hot2.set_liquid(lpos2, ChunkData.LIQUID_LAVA, 3)
	hot2.set_liquid(wpos2, ChunkData.LIQUID_WATER, 5)
	var hot_sim2 := LiquidSimulator.new()
	hot_sim2.enqueue_area(lpos2, 0)
	hot_sim2.step(0.25, hot2)
	t.eq(hot2.get_tile(lpos2), &"tile.basalt")
	t.eq(hot2.get_liquid(lpos2), ChunkData.NO_LIQUID)
	t.eq(hot2.get_liquid(wpos2), ChunkData.LIQUID_WATER)

	# The update cap bounds work per step (100 queued contacts, 64 processed per step).
	# Pending de-duplicates so re-enqueued neighbor cells cannot grow the queue unboundedly.
	var fresh_world := _liquid_world(db)
	var cap_sim := LiquidSimulator.new()
	for gy in 10:
		for gx in 10:
			var x := gx * 3 + 1
			var y := gy * 3 + 1
			fresh_world.set_liquid(Vector2i(x, y), ChunkData.LIQUID_WATER, 4)
			fresh_world.set_liquid(Vector2i(x + 1, y), ChunkData.LIQUID_LAVA, 8)
			cap_sim.enqueue_area(Vector2i(x, y), 0)
	var first_step := cap_sim.step(0.25, fresh_world)
	t.eq(first_step, LiquidSimulator.MAX_UPDATES_PER_STEP, "per-step update cap is 64")
	var basalt_after_one := 0
	for gy in 10:
		for gx in 10:
			if fresh_world.get_tile(Vector2i(gx * 3 + 2, gy * 3 + 1)) == &"tile.basalt":
				basalt_after_one += 1
	t.eq(basalt_after_one, 64, "exactly 64 contacts resolved in the first step")
	var second_step := cap_sim.step(0.25, fresh_world)
	t.check(second_step >= 36 and second_step <= LiquidSimulator.MAX_UPDATES_PER_STEP,
		"remaining contacts resolved within the next step cap (got %d)" % second_step)
	var basalt_total := 0
	for gy in 10:
		for gx in 10:
			if fresh_world.get_tile(Vector2i(gx * 3 + 2, gy * 3 + 1)) == &"tile.basalt":
				basalt_total += 1
	t.eq(basalt_total, 100, "all 100 contacts eventually resolved")
	# A flooded field of active cells cannot exceed the pop cap or update cap per step.
	var flood_world := _liquid_world(db)
	var flood_sim := LiquidSimulator.new()
	flood_sim.enqueue_area(Vector2i(20, 15), 15)
	var flood_processed := flood_sim.step(0.25, flood_world)
	t.check(flood_processed <= LiquidSimulator.MAX_UPDATES_PER_STEP, "bounded updates on empty active field")
	t.check(flood_sim._active_cells.size() - flood_sim._head <= LiquidSimulator.MAX_QUEUE_SIZE, "active queue bounded")
	var bounded_sim := LiquidSimulator.new()
	bounded_sim.enqueue_area(Vector2i(20, 15), 40)
	t.eq(bounded_sim._pending.size(), LiquidSimulator.MAX_QUEUE_SIZE, "oversized enqueue capped at MAX_QUEUE_SIZE")
	bounded_sim.enqueue_area(Vector2i(20, 15), 40)
	t.eq(bounded_sim._pending.size(), LiquidSimulator.MAX_QUEUE_SIZE, "duplicate enqueue keeps queue capped")
	t.eq(bounded_sim._active_cells.size() - bounded_sim._head, LiquidSimulator.MAX_QUEUE_SIZE)

	# Liquid in an unloaded chunk is not processed and does not crash.
	var dry := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	dry.create_chunk(Vector2i(0, 0))
	var lone_sim := LiquidSimulator.new()
	lone_sim.enqueue_area(Vector2i(40, 10), 0)
	t.eq(lone_sim.step(0.25, dry), 0)
	db.free()


func world_liquid_total(world: WorldState, x0: int, x1: int, y0: int, y1: int) -> int:
	var total := 0
	for x in range(x0, x1 + 1):
		for y in range(y0, y1 + 1):
			if world.get_liquid(Vector2i(x, y)) == ChunkData.LIQUID_WATER:
				total += world.get_liquid_level(Vector2i(x, y))
	return total


func _build_room(
	world: WorldState,
	x0: int,
	y0: int,
	w: int,
	h: int,
	with_door: bool = true
) -> Vector2i:
	for x in range(x0, x0 + w + 2):
		for y in range(y0, y0 + h + 2):
			var border := x == x0 or x == x0 + w + 1 or y == y0 or y == y0 + h + 1
			if border:
				world.set_tile(Vector2i(x, y), &"tile.wood")
			else:
				world.set_tile(Vector2i(x, y), ChunkData.AIR)
				world.set_wall(Vector2i(x, y), &"wall.wood")
	if with_door:
		var dpos := Vector2i(x0 + w + 1, y0 + 2)
		world.set_tile(dpos, &"tile.door")
		world.set_wall(dpos, &"wall.wood")
	world.set_tile(Vector2i(x0 + 1, y0 + 1), &"tile.torch")
	world.set_tile(Vector2i(x0 + 2, y0 + h), &"tile.table")
	world.set_tile(Vector2i(x0 + 3, y0 + h), &"tile.chair")
	return Vector2i(x0 + 1, y0 + 2)


func test_housing_validator_accepts_cabin_and_reports_reasons(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	t.eq(HousingValidator.MIN_INTERIOR_TILES, 24)
	t.eq(HousingValidator.MAX_INTERIOR_TILES, 300)
	var tiles: Dictionary = db.tiles

	# Fresh world per case so mutations never leak between assertions.
	var world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	world.create_chunk(Vector2i(0, 0))
	var anchor := _build_room(world, 10, 10, 6, 4)  # 24 interior tiles, 8x6 outer
	var ok := HousingValidator.validate_room(world, anchor, tiles)
	t.eq(ok["valid"], true, "valid 24-tile cabin accepted: %s" % str(ok))
	t.eq(ok["reason"], "")
	t.eq(ok["interior_tiles"], 24)
	t.eq(ok["door_pos"], Vector2i(17, 12))

	t.eq(HousingValidator.validate_room(null, anchor, tiles)["reason"], "unloaded")
	t.eq(HousingValidator.validate_room(world, Vector2i(40, 40), tiles)["reason"], "unloaded")
	var blocked := HousingValidator.validate_room(world, Vector2i(10, 10), tiles)
	t.eq(blocked["reason"], "anchor_blocked")
	t.eq(blocked["interior_tiles"], 0)

	# too_small: 5x4 interior = 20 tiles.
	var small_world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	small_world.create_chunk(Vector2i(0, 0))
	var small_anchor := _build_room(small_world, 10, 10, 5, 4)
	var small := HousingValidator.validate_room(small_world, small_anchor, tiles)
	t.eq(small["valid"], false)
	t.eq(small["reason"], "too_small")
	t.eq(small["interior_tiles"], 20)

	# too_large: 26x12 interior = 312 > 300.
	var big_world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	big_world.create_chunk(Vector2i(0, 0))
	var big_anchor := _build_room(big_world, 1, 1, 26, 12)
	var big := HousingValidator.validate_room(big_world, big_anchor, tiles)
	t.eq(big["valid"], false)
	t.eq(big["reason"], "too_large")

	# missing_walls: remove one background wall.
	var case_world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	case_world.create_chunk(Vector2i(0, 0))
	anchor = _build_room(case_world, 10, 10, 6, 4)
	case_world.set_wall(Vector2i(12, 12), ChunkData.NO_WALL)
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["reason"], "missing_walls")

	# missing_door: replace door with solid wood.
	case_world = WorldState.new(db.tile_solids(), Vector2i(64, 64))
	case_world.create_chunk(Vector2i(0, 0))
	anchor = _build_room(case_world, 10, 10, 6, 4, false)
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["reason"], "missing_door")

	# door_unreachable: outside of door blocked by solid tile.
	case_world = WorldState.new(db.tile_solids(), Vector2i(64, 64))
	case_world.create_chunk(Vector2i(0, 0))
	anchor = _build_room(case_world, 10, 10, 6, 4)
	case_world.set_tile(Vector2i(18, 12), &"tile.wood")
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["reason"], "door_unreachable")
	# Sealed air cavity beside the door is non-enclosing but not connected to the exterior.
	case_world = WorldState.new(db.tile_solids(), Vector2i(64, 64))
	case_world.create_chunk(Vector2i(0, 0))
	anchor = _build_room(case_world, 10, 10, 6, 4)
	for wall_pos: Vector2i in [Vector2i(19, 12), Vector2i(18, 11), Vector2i(18, 13)]:
		case_world.set_tile(wall_pos, &"tile.wood")
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["reason"], "door_unreachable", "sealed air pocket is not outside")

	# missing_light.
	case_world = WorldState.new(db.tile_solids(), Vector2i(64, 64))
	case_world.create_chunk(Vector2i(0, 0))
	anchor = _build_room(case_world, 10, 10, 6, 4)
	case_world.set_tile(Vector2i(11, 11), ChunkData.AIR)
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["reason"], "missing_light")
	# A lit brazier also satisfies the light requirement.
	case_world.set_tile(Vector2i(11, 11), &"tile.stone_brazier")
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["valid"], true, "brazier counts as light")

	# missing_table.
	case_world = WorldState.new(db.tile_solids(), Vector2i(64, 64))
	case_world.create_chunk(Vector2i(0, 0))
	anchor = _build_room(case_world, 10, 10, 6, 4)
	case_world.set_tile(Vector2i(12, 14), ChunkData.AIR)
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["reason"], "missing_table")

	# missing_chair.
	case_world = WorldState.new(db.tile_solids(), Vector2i(64, 64))
	case_world.create_chunk(Vector2i(0, 0))
	anchor = _build_room(case_world, 10, 10, 6, 4)
	case_world.set_tile(Vector2i(13, 14), ChunkData.AIR)
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["reason"], "missing_chair")

	# not_enclosed: a hole in the outer wall opens to the world edge.
	var open_world := WorldState.new(db.tile_solids(), Vector2i(20, 20))
	open_world.create_chunk(Vector2i(0, 0))
	var open_anchor := _build_room(open_world, 2, 2, 6, 4)
	t.eq(HousingValidator.validate_room(open_world, open_anchor, tiles)["valid"], true, "small-world room valid before hole")
	open_world.set_tile(Vector2i(2, 4), ChunkData.AIR)
	t.eq(HousingValidator.validate_room(open_world, open_anchor, tiles)["reason"], "not_enclosed")

	# Furniture placed outside the enclosure does not count.
	case_world = WorldState.new(db.tile_solids(), Vector2i(64, 64))
	case_world.create_chunk(Vector2i(0, 0))
	anchor = _build_room(case_world, 10, 10, 6, 4)
	case_world.set_tile(Vector2i(12, 14), ChunkData.AIR)
	case_world.set_tile(Vector2i(19, 19), &"tile.table")
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["reason"], "missing_table", "outside table ignored")

	# Multiple doors (including a vertical wall door): valid while any door is reachable,
	# rejected only when every door's outside is blocked.
	case_world = WorldState.new(db.tile_solids(), Vector2i(64, 64))
	case_world.create_chunk(Vector2i(0, 0))
	anchor = _build_room(case_world, 10, 10, 6, 4)
	case_world.set_tile(Vector2i(12, 10), &"tile.door")
	case_world.set_wall(Vector2i(12, 10), &"wall.wood")
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["valid"], true, "two reachable doors valid")
	case_world.set_tile(Vector2i(18, 12), &"tile.wood")
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["valid"], true, "second door keeps room valid")
	case_world.set_tile(Vector2i(12, 9), &"tile.wood")
	t.eq(HousingValidator.validate_room(case_world, anchor, tiles)["reason"], "door_unreachable", "both doors blocked rejected")
	db.free()


func test_crop_system_till_plant_grow_harvest_and_save(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	world.create_chunk(Vector2i(0, 0))
	world.set_tile(Vector2i(5, 5), &"tile.dirt")
	world.set_tile(Vector2i(6, 5), &"tile.grass")
	world.set_tile(Vector2i(7, 5), &"tile.sand")
	var crops := CropSystem.new()
	crops.setup(7)

	# Till only natural soil tiles into farmland.
	t.eq(crops.till_tile(null, Vector2i(5, 5), db.tiles)["error"], "not_loaded")
	t.eq(crops.till_tile(world, Vector2i(40, 5), db.tiles)["error"], "not_loaded")
	t.eq(crops.till_tile(world, Vector2i(7, 5), db.tiles)["error"], "not_tillable")
	world.set_tile(Vector2i(8, 5), ChunkData.AIR)
	t.eq(crops.till_tile(world, Vector2i(8, 5), db.tiles)["error"], "not_tillable")
	var till_dirt := crops.till_tile(world, Vector2i(5, 5), db.tiles)
	t.eq(till_dirt["ok"], true)
	t.eq(world.get_tile(Vector2i(5, 5)), &"tile.farmland")
	t.eq(crops.till_tile(world, Vector2i(6, 5), db.tiles)["ok"], true, "grass is tillable too")
	t.eq(world.get_tile(Vector2i(6, 5)), &"tile.farmland")
	t.eq(crops.till_tile(world, Vector2i(5, 5), db.tiles)["error"], "not_tillable", "already farmland not tillable")

	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	t.eq(inv.add_item(&"item.sunroot_seed", 2, db.items), 0)
	t.eq(inv.add_item(&"item.frostberry_seed", 1, db.items), 0)

	# Planting validations.
	t.eq(crops.plant_seed(world, Vector2i(40, 5), &"item.sunroot_seed", inv, db.items, db.crops)["error"], "not_loaded")
	t.eq(crops.plant_seed(world, Vector2i(5, 5), &"item.stone_block", inv, db.items, db.crops)["error"], "not_a_seed")
	t.eq(crops.plant_seed(world, Vector2i(7, 5), &"item.sunroot_seed", inv, db.items, db.crops)["error"], "invalid_soil")
	# Missing seed item (empty inventory) fails without planting.
	var empty_inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	t.eq(crops.plant_seed(world, Vector2i(5, 5), &"item.sunroot_seed", empty_inv, db.items, db.crops)["error"], "missing_seed")
	t.eq(crops.planted.size(), 0)
	var plant := crops.plant_seed(world, Vector2i(5, 5), &"item.sunroot_seed", inv, db.items, db.crops)
	t.eq(plant["ok"], true)
	t.eq(plant["crop_id"], &"crop.sunroot")
	t.eq(inv.count_item(&"item.sunroot_seed"), 1, "seed consumed")
	t.eq(crops.planted.size(), 1)
	t.eq(crops.get_stage(Vector2i(5, 5), db.crops), 0)
	t.eq(crops.get_stage(Vector2i(6, 5), db.crops), -1, "unplanted cell has no stage")
	t.eq(crops.plant_seed(world, Vector2i(5, 5), &"item.sunroot_seed", inv, db.items, db.crops)["error"], "already_planted")
	# Frostberry (3 days) planted on tilled grass.
	var plant2 := crops.plant_seed(world, Vector2i(6, 5), &"item.frostberry_seed", inv, db.items, db.crops)
	t.eq(plant2["ok"], true)
	t.eq(plant2["crop_id"], &"crop.frostberry")

	# Dawn growth: +1 day per dawn, capped at days_to_mature; derived 3 stages.
	crops.advance_dawn(db.crops)
	t.eq(int(crops.planted[Vector2i(5, 5)]["days_grown"]), 1)
	t.eq(crops.get_stage(Vector2i(5, 5), db.crops), 1, "sunroot stage 1 at half maturity")
	t.eq(int(crops.planted[Vector2i(6, 5)]["days_grown"]), 1)
	t.eq(crops.get_stage(Vector2i(6, 5), db.crops), 1, "frostberry stage 1 after 1/3 days")
	crops.advance_dawn(db.crops)
	t.eq(int(crops.planted[Vector2i(5, 5)]["days_grown"]), 2)
	t.eq(crops.get_stage(Vector2i(5, 5), db.crops), 2, "sunroot mature stage 2")
	crops.advance_dawn(db.crops)
	crops.advance_dawn(db.crops)
	t.eq(int(crops.planted[Vector2i(5, 5)]["days_grown"]), 2, "days_grown capped at days_to_mature")
	t.eq(int(crops.planted[Vector2i(6, 5)]["days_grown"]), 3)
	t.eq(crops.get_stage(Vector2i(6, 5), db.crops), 2, "frostberry stage 2 at 3/3 days")

	# Immature crops cannot be harvested and are not removed.
	var young_world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	young_world.create_chunk(Vector2i(0, 0))
	young_world.set_tile(Vector2i(5, 5), &"tile.farmland")
	var young_sys := CropSystem.new()
	var young_inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	young_inv.add_item(&"item.emberpepper_seed", 1, db.items)
	t.eq(young_sys.plant_seed(young_world, Vector2i(5, 5), &"item.emberpepper_seed", young_inv, db.items, db.crops)["ok"], true)
	young_sys.advance_dawn(db.crops)
	t.eq(young_sys.get_stage(Vector2i(5, 5), db.crops), 0, "emberpepper stage 0 at 1/4 days")
	t.eq(young_sys.harvest(Vector2i(5, 5), young_inv, db.crops, db.items)["error"], "not_mature")
	t.check(young_sys.planted.has(Vector2i(5, 5)), "immature crop remains planted")
	young_sys.advance_dawn(db.crops)
	young_sys.advance_dawn(db.crops)
	t.eq(young_sys.get_stage(Vector2i(5, 5), db.crops), 2, "emberpepper stage 2 at 3/4 days")
	young_sys.advance_dawn(db.crops)
	t.eq(young_sys.get_stage(Vector2i(5, 5), db.crops), 2)
	t.eq(young_sys.harvest(Vector2i(5, 5), young_inv, db.crops, db.items)["ok"], true)

	# Harvest determinism and range across seeds.
	var saw_bonus := false
	var saw_no_bonus := false
	for s in range(1, 40):
		var a_world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
		a_world.create_chunk(Vector2i(0, 0))
		a_world.set_tile(Vector2i(5, 5), &"tile.farmland")
		var a := CropSystem.new()
		a.setup(s)
		var ai := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
		ai.add_item(&"item.sunroot_seed", 1, db.items)
		a.plant_seed(a_world, Vector2i(5, 5), &"item.sunroot_seed", ai, db.items, db.crops)
		a.advance_dawn(db.crops)
		a.advance_dawn(db.crops)
		var res := a.harvest(Vector2i(5, 5), ai, db.crops, db.items)
		t.eq(res["ok"], true)
		t.eq(a.harvest(Vector2i(5, 5), ai, db.crops, db.items)["error"], "no_crop", "harvest removes crop")
		t.check(not a.planted.has(Vector2i(5, 5)), "crop removed after harvest")
		t.check(int(res["produce_count"]) >= 2 and int(res["produce_count"]) <= 3, "sunroot yield 2..3")
		t.check(int(res["bonus_seeds"]) >= 0 and int(res["bonus_seeds"]) <= 1, "bonus seed 0 or 1")
		t.eq(ai.count_item(&"item.sunroot"), int(res["produce_count"]), "produce added to inventory")
		t.eq(ai.count_item(&"item.sunroot_seed"), int(res["bonus_seeds"]), "bonus seed added to inventory")
		if int(res["bonus_seeds"]) == 1:
			saw_bonus = true
		else:
			saw_no_bonus = true
		if s == 1:
			# Same seed/pos/crop yields identical harvest.
			var b_world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
			b_world.create_chunk(Vector2i(0, 0))
			b_world.set_tile(Vector2i(5, 5), &"tile.farmland")
			var b := CropSystem.new()
			b.setup(s)
			var bi := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
			bi.add_item(&"item.sunroot_seed", 1, db.items)
			b.plant_seed(b_world, Vector2i(5, 5), &"item.sunroot_seed", bi, db.items, db.crops)
			b.advance_dawn(db.crops)
			b.advance_dawn(db.crops)
			var res_b := b.harvest(Vector2i(5, 5), bi, db.crops, db.items)
			t.eq(res_b["produce_count"], res["produce_count"], "deterministic produce count")
			t.eq(res_b["bonus_seeds"], res["bonus_seeds"], "deterministic bonus seed")
	t.check(saw_bonus and saw_no_bonus, "bonus seed chance yields both outcomes across seeds")

	# Final-slot harvest atomicity: when the harvest rolls a bonus seed, produce + seed need
	# two add_item outcomes and a single free slot must fail without removing the crop.
	var bonus_seed_val := -1
	for s in range(1, 80):
		var probe_world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
		probe_world.create_chunk(Vector2i(0, 0))
		probe_world.set_tile(Vector2i(5, 5), &"tile.farmland")
		var probe_sys := CropSystem.new()
		probe_sys.setup(s)
		var probe_inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
		probe_inv.add_item(&"item.sunroot_seed", 1, db.items)
		probe_sys.plant_seed(probe_world, Vector2i(5, 5), &"item.sunroot_seed", probe_inv, db.items, db.crops)
		probe_sys.advance_dawn(db.crops)
		probe_sys.advance_dawn(db.crops)
		var pr := probe_sys.harvest(Vector2i(5, 5), probe_inv, db.crops, db.items)
		if int(pr.get("bonus_seeds", 0)) == 1:
			bonus_seed_val = s
			break
	t.check(bonus_seed_val > 0, "found a seed rolling bonus seed")
	if bonus_seed_val > 0:
		var tw := WorldState.new(db.tile_solids(), Vector2i(64, 64))
		tw.create_chunk(Vector2i(0, 0))
		tw.set_tile(Vector2i(5, 5), &"tile.farmland")
		var tsys := CropSystem.new()
		tsys.setup(bonus_seed_val)
		var seed_inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
		seed_inv.add_item(&"item.sunroot_seed", 1, db.items)
		tsys.plant_seed(tw, Vector2i(5, 5), &"item.sunroot_seed", seed_inv, db.items, db.crops)
		tsys.advance_dawn(db.crops)
		tsys.advance_dawn(db.crops)
		var final_inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
		for i in InventoryContainer.PLAYER_SLOTS - 1:
			final_inv.set_slot_direct(i, &"item.stone_block", 200, db.items)
		var before_slots := final_inv.slots.duplicate(true)
		var blocked := tsys.harvest(Vector2i(5, 5), final_inv, db.crops, db.items)
		t.eq(blocked["error"], "inventory_full", "single free slot with bonus seed rejects harvest")
		t.eq(tsys.planted.has(Vector2i(5, 5)), true, "crop stays planted on capacity failure")
		t.eq(final_inv.slots, before_slots, "inventory unchanged on capacity failure")
		var roomy_inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
		for i in InventoryContainer.PLAYER_SLOTS - 2:
			roomy_inv.set_slot_direct(i, &"item.stone_block", 200, db.items)
		var ok_harvest := tsys.harvest(Vector2i(5, 5), roomy_inv, db.crops, db.items)
		t.eq(ok_harvest["ok"], true, "two free slots fit produce and bonus seed")
		t.eq(roomy_inv.count_item(&"item.sunroot"), int(ok_harvest["produce_count"]))
		t.eq(roomy_inv.count_item(&"item.sunroot_seed"), int(ok_harvest["bonus_seeds"]))

	# Inventory-full blocks harvest atomically and keeps the crop.
	var full_inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	for i in InventoryContainer.PLAYER_SLOTS:
		full_inv.set_slot_direct(i, &"item.stone_block", 200, db.items)
	var before_count := full_inv.count_item(&"item.stone_block")
	t.eq(crops.harvest(Vector2i(5, 5), full_inv, db.crops, db.items)["error"], "inventory_full")
	t.check(crops.planted.has(Vector2i(5, 5)), "crop kept when inventory full")
	t.eq(full_inv.count_item(&"item.stone_block"), before_count)

	# Null inventory is rejected and leaves the crop in place.
	var null_inv_res := crops.harvest(Vector2i(6, 5), null, db.crops, db.items)
	t.eq(null_inv_res["error"], "inventory_required")
	t.check(crops.planted.has(Vector2i(6, 5)), "crop kept with null inventory")
	t.eq(crops.plant_seed(world, Vector2i(6, 5), &"item.sunroot_seed", null, db.items, db.crops)["error"], "inventory_required")

	# Save/load round-trip.
	var saved := crops.to_save_data()
	var restored := CropSystem.new()
	restored.setup(999)
	restored.from_save_data(saved, db.crops)
	t.eq(restored.to_save_data(), saved, "crop save round-trip preserves cells and growth")
	t.eq(int(restored.planted[Vector2i(5, 5)]["days_grown"]), 2)
	var sorted_sys := CropSystem.new()
	sorted_sys.from_save_data([
		{"x": 9, "y": 2, "crop_id": "crop.frostberry", "days_grown": 99},
		{"x": 1, "y": 4, "crop_id": "crop.unknown", "days_grown": 1},
		{"x": 1, "y": 2, "crop_id": "crop.sunroot", "days_grown": 1},
	], db.crops)
	t.eq(sorted_sys.planted.size(), 2, "unknown crop skipped when crop_defs given")
	t.eq(int(sorted_sys.planted[Vector2i(9, 2)]["days_grown"]), 3, "days_grown capped at days_to_mature")
	var sorted_out := sorted_sys.to_save_data()
	t.eq([sorted_out[0]["x"], sorted_out[0]["y"], sorted_out[1]["x"], sorted_out[1]["y"]], [1, 2, 9, 2], "save data sorted by x then y")
	var sanitized := CropSystem.new()
	sanitized.from_save_data([
		"garbage",
		{"x": 3, "y": 4, "crop_id": "crop.frostberry", "days_grown": -5},
		{"x": 1, "y": 2, "crop_id": "", "days_grown": 4},
	])
	t.eq(sanitized.planted.size(), 1, "invalid save entries skipped")
	t.eq(int(sanitized.planted[Vector2i(3, 4)]["days_grown"]), 0, "negative days clamped to 0")
	sanitized.from_save_data([])
	t.eq(sanitized.planted.size(), 0)
	db.free()
