extends SceneTree
## Phase 5 headless CPU measurement. Pure logic only: no rendering/GPU, audio, input, or Android thermal
## behavior is exercised. Values are actual timings on this device; they are not PC/Android parity claims.
## Run from repo root:
##   godot --headless --path game --script ../tools/benchmark_phase5.gd

const SEEDS: Array[String] = ["phase1-alpha", "phase1-bravo", "phase1-charlie"]


func _initialize() -> void:
	print("=== Phase 5 headless CPU measurements (logic only; no rendering) ===")
	print("engine=%s os=%s arch=%s cores=%d" % [
		Engine.get_version_info().get("string", "unknown"),
		OS.get_name(), Engine.get_version_info().get("architecture", "unknown"), OS.get_processor_count(),
	])
	print("memory_static_before_bytes=%d" % OS.get_static_memory_usage())
	var db = load("res://core/content_db.gd").new()
	var t0 := Time.get_ticks_usec()
	var load_errors: int = db.load_all("res://data").size()
	print("content_load: errors=%d tiles=%d items=%d recipes=%d biomes=%d weather=%d enemies=%d bosses=%d npcs=%d quests=%d crops=%d fish_tables=%d total_ms=%.2f" % [
		load_errors, db.tiles.size(), db.items.size(), db.recipes.size(), db.biomes.size(), db.weather.size(),
		db.enemies.size(), db.bosses.size(), db.npcs.size(), db.quests.size(), db.crops.size(), db.fish_tables.size(),
		float(Time.get_ticks_usec() - t0) / 1000.0,
	])

	_bench_world_gen(db)
	_bench_simulation(db)
	_bench_boss_npc_trade_quests(db)
	print("memory_static_after_bytes=%d" % OS.get_static_memory_usage())
	print("=== end Phase 5 measurements ===")
	db.free()
	quit(0)


func _bench_world_gen(db: Node) -> void:
	var t0 := Time.get_ticks_usec()
	var plan := WorldStructures.plan_world("phase1-alpha", "standard", 1)
	var plan_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("world_plan_standard: ms=%.2f cabins=%d shrines=%d skyreach=%d ruined=%d arenas=%d" % [
		plan_ms, plan["cabins"].size(), plan["shrines"].size(), plan["skyreach"].size(),
		plan["ruined_works"].size(), plan["arenas"].size(),
	])
	t0 = Time.get_ticks_usec()
	var valid := WorldStructures.validate_world_plan("phase1-alpha", "standard", 1)
	print("world_validate_plan_standard: ok=%s total_ms=%.2f" % [str(valid["ok"]), float(Time.get_ticks_usec() - t0) / 1000.0])

	# 24 chunks spanning each standard biome mid-column and depth bands (cy 2..13).
	var regions := TerrainGenerator.biome_regions("phase1-alpha", "standard", 1)
	var times: Array[float] = []
	for region: Dictionary in regions:
		var cx := clampi((int(region["start"]) + int(region["end"])) / 2, 24, 2047) / 32
		for cy in [3, 6, 9, 12]:
			var tc := Time.get_ticks_usec()
			TerrainGenerator.generate_chunk("phase1-alpha", "standard", 1, Vector2i(cx, cy))
			times.append(float(Time.get_ticks_usec() - tc) / 1000.0)
	times.sort()
	var total_ms := 0.0
	for v: float in times:
		total_ms += v
	print("chunk_generate_standard: chunks=%d avg_ms=%.2f p95_ms=%.2f max_ms=%.2f (caller-thread; worker offload not wired)" % [
		times.size(), total_ms / float(times.size()), times[int(floor(times.size() * 0.95))], times[times.size() - 1],
	])

	# Structure stamping cost alone over pre-generated chunk data.
	var sample_chunk := TerrainGenerator.generate_chunk("phase1-alpha", "standard", 1, Vector2i(9, 0))
	t0 = Time.get_ticks_usec()
	for i in 1000:
		WorldStructures.apply_to_chunk(plan, sample_chunk)
	var apply_us := Time.get_ticks_usec() - t0
	print("structure_apply_1000: total_ms=%.2f us_per_call=%.2f" % [
		float(apply_us) / 1000.0, float(apply_us) / 1000.0,
	])


func _bench_simulation(db: Node) -> void:
	var world := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	world.create_chunk(Vector2i(0, 0))
	world.create_chunk(Vector2i(1, 0))
	for x in range(0, 60):
		world.set_tile(Vector2i(x, 30), &"tile.dirt")
	var doors: Array[Vector2i] = [Vector2i(50, 10)]
	var player := Vector2(10, 10)
	var calls := 10000
	var t0 := Time.get_ticks_usec()
	var ok_count := 0
	for i in calls:
		var pos := Vector2(14 + float(i % 40), 12 + float(i % 16))
		if SpawnDirector.can_spawn_at(pos, player, doors, Vector2i(2, 2), 30.0, false, world)["ok"]:
			ok_count += 1
	var spawn_us := float(Time.get_ticks_usec() - t0) / float(calls)
	var verdant := db.biomes[&"biome.verdant_woods"] as BiomeDef
	t0 = Time.get_ticks_usec()
	var picked := 0
	for i in calls:
		if not SpawnDirector.pick_enemy_for(verdant, "surface", true, {}, db.enemies, 77, i).is_empty():
			picked += 1
	var pick_us := float(Time.get_ticks_usec() - t0) / float(calls)
	print("spawn_director: can_spawn_calls=%d ok=%d us_per_call=%.2f pick_enemy_calls=%d picked=%d us_per_call=%.2f" % [
		calls, ok_count, spawn_us, calls, picked, pick_us,
	])

	# Liquid simulator: 64 queued water cells stepped at 4 Hz over 400 steps.
	var lworld := WorldState.new(db.tile_solids(), Vector2i(64, 64))
	lworld.create_chunk(Vector2i(0, 0))
	lworld.create_chunk(Vector2i(1, 0))
	for x in range(0, 64):
		lworld.set_tile(Vector2i(x, 40), &"tile.dirt")
	for i in 64:
		var px := i % 32 * 2 + 1
		var py := 20 + (i / 32) * 4
		lworld.set_liquid(Vector2i(px, py), ChunkData.LIQUID_WATER, 8)
	var sim := LiquidSimulator.new()
	sim.enqueue_area(Vector2i(32, 28), 20)
	# Warm up one step so flow settles before timing steady state.
	sim.step(0.25, lworld)
	t0 = Time.get_ticks_usec()
	var processed_total := 0
	for i in 400:
		processed_total += sim.step(0.25, lworld)
	var liquid_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("liquid_simulator: steps=400 processed_cells=%d avg_ms_per_step=%.3f us_per_cell=%.2f" % [
		processed_total, liquid_ms / 400.0,
		liquid_ms * 1000.0 / float(maxi(1, processed_total)),
	])

	# Housing validator on a valid stamped cabin.
	var cabin_plan := WorldStructures.plan_world("phase1-alpha", "standard", 1)
	var cabin: Dictionary = cabin_plan["cabins"][0]
	var cws := WorldState.new(db.tile_solids(), Vector2i(2048, 512))
	var c0 := (cabin["rect"] as Rect2i).position / 32
	for cy in range(c0.y - 1, c0.y + 2):
		for cx in range(c0.x - 1, c0.x + 2):
			cws.set_chunk(TerrainGenerator.generate_chunk("phase1-alpha", "standard", 1, Vector2i(cx, cy)))
	t0 = Time.get_ticks_usec()
	var valid_rooms := 0
	for i in 500:
		if HousingValidator.validate_room(cws, cabin["anchor"], db.tiles)["valid"]:
			valid_rooms += 1
	var h_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("housing_validator: calls=500 valid=%d avg_us=%.1f" % [valid_rooms, h_ms * 1000.0 / 500.0])

	# Crop system: 200 crops, dawn advance x100; harvest cost.
	var cropsys := CropSystem.new()
	cropsys.setup(5)
	for i in 200:
		cropsys.planted[Vector2i(i % 50, 10 + i / 50)] = {"crop_id": &"crop.sunroot", "days_grown": 0}
	t0 = Time.get_ticks_usec()
	for i in 100:
		cropsys.advance_dawn(db.crops)
	var dawn_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("crop_system: advance_dawn crops=200 calls=100 total_ms=%.3f us_per_dawn=%.1f" % [
		dawn_ms, dawn_ms * 1000.0 / 100.0,
	])

	# Time/weather: 3600 s simulated via 1 s steps across 5 biomes.
	var tw := TimeWeather.new()
	tw.setup("phase1-alpha", db.weather, db.biomes)
	t0 = Time.get_ticks_usec()
	for i in 3600:
		tw.step(1.0, db.weather, db.biomes)
	var tw_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("time_weather: simulated_sec=3600 step=1s day_reached=%d total_ms=%.3f us_per_sec_step=%.2f" % [
		tw.day, tw_ms, tw_ms * 1000.0 / 3600.0,
	])
	var tw60 := TimeWeather.new()
	tw60.setup("phase1-alpha", db.weather, db.biomes)
	t0 = Time.get_ticks_usec()
	for i in 600:
		tw60.step(1.0 / 60.0, db.weather, db.biomes)
	var tw60_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("time_weather_frame_steps: frames=600 dt=1/60 total_ms=%.3f us_per_frame=%.2f" % [
		tw60_ms, tw60_ms * 1000.0 / 600.0,
	])

	# Fishing catch selection.
	t0 = Time.get_ticks_usec()
	var fish_ok := 0
	for i in 10000:
		if FishingSystem.catch_fish(&"biome.verdant_woods", 8, "day", &"weather.clear_verdant", db.fish_tables, 99, i)["ok"]:
			fish_ok += 1
	var fish_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("fishing_catch: calls=10000 ok=%d us_per_call=%.2f" % [fish_ok, fish_ms * 1000.0 / 10000.0])


func _bench_boss_npc_trade_quests(db: Node) -> void:
	# Boss runtime at 60 Hz for 60 s.
	var boss_def := db.bosses[&"boss.grovetusk"] as BossDef
	var boss := BossRuntime.new(boss_def, Vector2(100, 100))
	boss.start_encounter()
	var t0 := Time.get_ticks_usec()
	var boss_hits: Array[int] = [0]
	boss.attacked_target.connect(func(_r: DamageRequest) -> void:
		boss_hits[0] += 1
	)
	for i in 3600:
		boss.step(1.0 / 60.0, Vector2(130, 100))
	var boss_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("boss_runtime: ticks=3600 (60s at 60Hz) hits=%d total_ms=%.3f us_per_tick=%.2f" % [
		boss_hits[0], boss_ms, boss_ms * 1000.0 / 3600.0,
	])

	# NPC runtime: 6 recruited+housed NPCs at 60 Hz for 60 s.
	var npcs: Array[NpcRuntime] = []
	for i in 6:
		var ndef := db.npcs[db.npcs.keys()[i]] as NpcDef
		var npc := NpcRuntime.new()
		npc.setup(ndef, Vector2i(10, 10))
		npc.recruit()
		npc.assign_house(Vector2i(10, 10), Vector2i(20, 10), Vector2i(14, 16), Vector2i(11, 10))
		npcs.append(npc)
	t0 = Time.get_ticks_usec()
	for i in 3600:
		var tod := fmod(float(i) / 60.0 * 20.0, 1200.0)  # 60 s = 1/20 of 20-min cycle
		for npc: NpcRuntime in npcs:
			npc.step(1.0 / 60.0, tod)
	var npc_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("npc_runtime: npcs=6 ticks=3600 total_ms=%.3f us_per_tick_all6=%.2f" % [
		npc_ms, npc_ms * 1000.0 / 3600.0,
	])

	# Trade buy/sell pair.
	var tdef := db.npcs[&"npc.marlow"] as NpcDef
	var tnpc := NpcRuntime.new()
	tnpc.setup(tdef, Vector2i(10, 10))
	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	var prog := PlayerProgression.new()
	prog.lumen = 1000000
	t0 = Time.get_ticks_usec()
	var trades_ok := 0
	for i in 2000:
		tnpc.shop_stock[&"item.torch"] = 200
		if TradeService.buy_item(tnpc, &"item.torch", 1, inv, prog, db.items)["ok"] \
			and TradeService.sell_item(tnpc, &"item.torch", 1, inv, prog, db.items)["ok"]:
			trades_ok += 1
	var trade_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("trade_service: buy+sell_pairs=2000 ok=%d total_ms=%.3f us_per_pair=%.2f" % [
		trades_ok, trade_ms, trade_ms * 1000.0 / 2000.0,
	])

	# Quest log: record_event and notice rotation.
	var qlog := QuestLog.new()
	qlog.setup(db.quests, "phase1-alpha", 1)
	for qid: StringName in db.quests:
		if (db.quests[qid] as QuestDef).kind == "side":
			qlog.accept_quest(qid, db.quests)
	t0 = Time.get_ticks_usec()
	for i in 5000:
		qlog.record_event("gather", &"item.sunroot", 1, db.quests)
	var qevent_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	t0 = Time.get_ticks_usec()
	for i in 2000:
		qlog.rotate_notice_board(db.quests, "phase1-alpha", 1 + i % 60)
	var qrot_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	print("quest_log: record_event_calls=5000 us_per_call=%.2f notice_rotations=2000 us_per_rotation=%.2f" % [
		qevent_ms * 1000.0 / 5000.0, qrot_ms * 1000.0 / 2000.0,
	])
