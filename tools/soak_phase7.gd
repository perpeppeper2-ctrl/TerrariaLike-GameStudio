extends SceneTree
## Phase 7 headless soak test (B7, docs/TEST_PLAN.md §3.5).
## Simulates 60+ minutes of fixed-tick (60 Hz) gameplay logic with periodic:
## - chunk streaming traversal + tile/wall edits + bounded liquid steps
## - day/night + weather + dawn fan-out (crop growth, NPC restock, notice rotation)
## - enemy/combat updates + presentation/audio tick
## - staged save/load round-trips every 5 simulated minutes (300 s autosave cadence)
## - static memory, node count, and orphan node checks
##
## Headless logic/state only: does NOT measure GPU/display leaks, real audio handles,
## OS thermal throttling, or Android battery drain.
## Run from repo root:
##   godot --headless --path game --script ../tools/soak_phase7.gd

const SAVE_BASE := "user://phase7_soak_saves"
const SEED := "Phase7Soak"
const FIXED_DT := 1.0 / 60.0
const SIM_MINUTES := 60
const SIM_SECONDS := SIM_MINUTES * 60
const TOTAL_TICKS := SIM_SECONDS * 60
const CHECKPOINT_TICKS := 300 * 60  # 5 simulated minutes (matches autosave interval)
const STREAM_INTERVAL := 60         # 1 simulated second


func _initialize() -> void:
	print("=== Phase 7 headless B7 soak (%d sim minutes = %d ticks at 60 Hz) ===" % [SIM_MINUTES, TOTAL_TICKS])
	var wall_start := Time.get_ticks_usec()
	_rmrf(SAVE_BASE)

	var db: Node = load("res://core/content_db.gd").new()
	var load_errors: int = db.load_all("res://data").size()
	if load_errors != 0:
		print("ERROR: content_load errors=%d" % load_errors)
		db.free()
		quit(1)
		return

	var svc: Node = load("res://save_system/save_service.gd").new(SAVE_BASE)
	svc.configure_known_ids(db.tiles, db.walls, db.items)

	var dims := TerrainGenerator.world_dimensions("standard")
	var world := WorldState.new(db.tile_solids(), dims)
	world.set_platform_tiles(db.tile_platforms())
	var streamer := ChunkStreamer.new()
	streamer.setup(world, SEED, "standard")
	streamer.center_on_tile(Vector2i(1024, 100))
	while streamer.has_pending_loads():
		streamer.update(4)

	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	inv.add_item(&"item.wood_block", 200, db.items)
	inv.add_item(&"item.wood_wall", 200, db.items)
	var interaction := InteractionService.new()
	interaction.setup(world, db.tiles, 77, inv, db.items, db.walls)

	var tw := TimeWeather.new()
	tw.setup(SEED, db.weather, db.biomes)
	var crops := CropSystem.new()
	crops.setup(77)
	var liquid := LiquidSimulator.new()
	var hp := HealthComponent.new(100, 10.0)
	var hazards := HazardSystem.new()
	var pres := PresentationDirector.new()
	pres.configure({
		"particles": 400, "lights": 48, "sfx_voices": 16,
		"weather_multiplier": 1.0, "parallax_layers": 3,
	}, {})
	var audio := AudioDirector.new()

	var npc_ids: Array = db.npcs.keys()
	npc_ids.sort()
	var npcs: Array[NpcRuntime] = []
	for i in npc_ids.size():
		var nr := NpcRuntime.new()
		nr.setup(db.npcs[npc_ids[i]] as NpcDef, Vector2i(1024 + i * 8, 100))
		nr.recruit()
		npcs.append(nr)

	var enemy_ids: Array = db.enemies.keys()
	enemy_ids.sort()
	var enemies: Array[EnemyRuntime] = []
	for i in 8:
		var edef := db.enemies[enemy_ids[i % enemy_ids.size()]] as EnemyDef
		enemies.append(EnemyRuntime.new(edef, Vector2(1024.0 + float(i * 12), 100.0), i + 1))

	var quest_log := QuestLog.new()
	quest_log.setup(db.quests, SEED, tw.day)
	var dawn_events := 0
	var last_day := tw.day
	var edits_done := 0
	var saves_ok := 0
	var saves_fail := 0
	var loads_ok := 0
	var loads_fail := 0
	var max_vfx := 0
	var max_particles := 0
	var mem_start := OS.get_static_memory_usage()
	var nodes_start := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans_start := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var mem_samples: Array[int] = [mem_start]
	var mem_peak := mem_start
	var target_pos := Vector2(1040.0, 100.0)
	var player_tile := Vector2i(1024, 100)

	for tick in range(1, TOTAL_TICKS + 1):
		tw.step(FIXED_DT, db.weather, db.biomes, false)
		if tw.day != last_day:
			last_day = tw.day
			dawn_events += 1
			crops.advance_dawn(db.crops)
			for nr: NpcRuntime in npcs:
				nr.restock_shop()
			quest_log.rotate_notice_board(db.quests, SEED, tw.day)

		for nr: NpcRuntime in npcs:
			nr.step(FIXED_DT, tw.time_of_day_sec, false)
		for enemy: EnemyRuntime in enemies:
			enemy.step(FIXED_DT, target_pos, not hp.is_dead)
			if enemy.is_dead():
				enemy.health.reset_full()

		hazards.step(FIXED_DT, hp, {"in_cold_zone": false, "in_heat_zone": false}, db.statuses)
		if hp.current_hp < 50:
			hp.reset_full()

		pres.tick(FIXED_DT)
		audio.tick(FIXED_DT)
		if tick % 30 == 0:
			pres.spawn_vfx(&"vfx.grovetusk_slam", {"particles": 4, "duration": 0.2})
			max_vfx = maxi(max_vfx, pres.active_vfx_count())
			max_particles = maxi(max_particles, pres.active_particles())

		if tick % STREAM_INTERVAL == 0:
			var step_idx := tick / STREAM_INTERVAL
			var walk_x := 1024 + (step_idx % 128) - 64
			player_tile = Vector2i(walk_x, 100)
			streamer.center_on_tile(player_tile)
			streamer.update(2)
			# Small reversible tile/wall edit + bounded liquid step.
			if world.is_loaded(player_tile):
				if step_idx % 2 == 0:
					interaction.place_wall(player_tile, &"wall.wood", player_tile)
					edits_done += 1
				else:
					interaction.mine_wall(player_tile, "hammer", 0, player_tile)
					edits_done += 1
			liquid.step(FIXED_DT, world)

		if tick % CHECKPOINT_TICKS == 0:
			var dirty := streamer.collect_persisted_chunks()
			var state := SaveSchema.default_state()
			state["player"]["position"] = {"x": float(player_tile.x), "y": float(player_tile.y)}
			state["player"]["inventory_slots"] = inv.to_save_data()
			state["world"]["day"] = tw.day
			state["world"]["time_of_day_sec"] = tw.time_of_day_sec
			var snap := {
				"mode": "survival",
				"world_seed": SEED,
				"world_size": "standard",
				"generator_version": TerrainGenerator.GENERATOR_VERSION,
				"play_time_sec": float(tick) * FIXED_DT,
				"state": state,
				"chunks": dirty,
			}
			var sres: SaveResult = svc.save_slot(1, snap)
			if sres.ok:
				saves_ok += 1
				streamer.notify_saved(dirty)
				var lres: LoadResult = svc.load_slot(1, "survival")
				if lres.ok:
					loads_ok += 1
				else:
					loads_fail += 1
			else:
				saves_fail += 1
			var m := OS.get_static_memory_usage()
			mem_samples.append(m)
			mem_peak = maxi(mem_peak, m)
			var nodes_now := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
			var orphans_now := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
			print("checkpoint_min=%d day=%d chunks=%d dirty=%d saves=%d/%d loads=%d/%d mem_bytes=%d nodes=%d orphans=%d" % [
				(tick / 3600), tw.day, streamer.loaded_count(), dirty.size(),
				saves_ok, saves_fail, loads_ok, loads_fail, m, nodes_now, orphans_now,
			])

	var mem_end := OS.get_static_memory_usage()
	var nodes_end := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	var orphans_end := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var wall_sec := float(Time.get_ticks_usec() - wall_start) / 1000000.0
	var mem_mid := mem_samples[mem_samples.size() / 2]
	print("b7_summary: sim_minutes=%d ticks=%d wall_sec=%.2f days_final=%d dawn_events=%d edits=%d saves_ok=%d saves_fail=%d loads_ok=%d loads_fail=%d max_vfx=%d max_particles=%d" % [
		SIM_MINUTES, TOTAL_TICKS, wall_sec, tw.day, dawn_events, edits_done,
		saves_ok, saves_fail, loads_ok, loads_fail, max_vfx, max_particles,
	])
	print("b7_memory: start=%d mid=%d end=%d peak=%d delta_start_to_end=%d delta_mid_to_end=%d" % [
		mem_start, mem_mid, mem_end, mem_peak, mem_end - mem_start, mem_end - mem_mid,
	])
	print("b7_nodes: start=%d end=%d delta=%d orphans_start=%d orphans_end=%d orphans_delta=%d" % [
		nodes_start, nodes_end, nodes_end - nodes_start,
		orphans_start, orphans_end, orphans_end - orphans_start,
	])

	audio.dispose()
	svc.free()
	db.free()
	_rmrf(SAVE_BASE)

	var ok := (saves_fail == 0 and loads_fail == 0 and saves_ok == SIM_MINUTES / 5
		and orphans_end == orphans_start and dawn_events >= 2)
	print("b7_result: %s" % ("PASS" if ok else "FAIL"))
	print("=== end Phase 7 B7 soak ===")
	quit(0 if ok else 1)


func _rmrf(path: String) -> void:
	var abs := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(abs):
		DirAccess.remove_absolute(abs)
		return
	if not DirAccess.dir_exists_absolute(abs):
		return
	var dir := DirAccess.open(abs)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while not name.is_empty():
		if name != "." and name != "..":
			var child := path.path_join(name)
			if dir.current_is_dir():
				_rmrf(child)
			else:
				DirAccess.remove_absolute(ProjectSettings.globalize_path(child))
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs)
