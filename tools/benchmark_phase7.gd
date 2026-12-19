extends SceneTree
## Phase 7 headless QA benchmarks (B1–B8, docs/TEST_PLAN.md §3.5).
## Pure logic/state timing only: no display/GPU rendering, no audio output, no
## physical input, no PC/Android export, no thermal/battery measurement. Values are
## actual timings on this device and are not platform parity claims.
## Run from repo root:
##   godot --headless --path game --script ../tools/benchmark_phase7.gd

const SETTINGS_PATH := "user://phase7_bench_settings.cfg"
const SAVE_BASE := "user://phase7_bench_saves"
const SEED := "Phase7Bench"
const FIXED_DT := 1.0 / 60.0

var _db: Node


func _initialize() -> void:
	print("=== Phase 7 headless B1-B8 measurements (logic/state only; no rendering/audio/thermal) ===")
	var mem_info: Dictionary = OS.get_memory_info()
	print("engine=%s os=%s arch=%s cores=%d display=%s phys_ram_mb=%d" % [
		Engine.get_version_info().get("string", "unknown"),
		OS.get_name(), Engine.get_version_info().get("architecture", "unknown"),
		OS.get_processor_count(), DisplayServer.get_name(),
		int(mem_info.get("physical", 0)) / (1024 * 1024),
	])
	print("build_commit=%s" % _git_head())
	var mem_start := OS.get_static_memory_usage()
	print("memory_static_start_bytes=%d" % mem_start)

	_cleanup_all()
	_db = load("res://core/content_db.gd").new()
	var t0 := Time.get_ticks_usec()
	var load_errors: PackedStringArray = _db.load_all("res://data")
	print("content_load: errors=%d total_ms=%.2f" % [load_errors.size(), _ms_since(t0)])

	_bench_b1_surface()
	_bench_b2_underground()
	_bench_b3_combat_stress()
	_bench_b4_edits_liquid()
	_bench_b5_save_load()
	_bench_b6_bosses()
	_bench_b8_boot_load()

	var mem_end := OS.get_static_memory_usage()
	print("memory_static_end_bytes=%d delta_bytes=%d" % [
		mem_end, mem_end - mem_start,
	])
	_cleanup_all()
	_db.free()
	print("=== end Phase 7 measurements ===")
	quit(0)


func _ms_since(t0: int) -> float:
	return float(Time.get_ticks_usec() - t0) / 1000.0


func _git_head() -> String:
	var head_path := ProjectSettings.globalize_path("res://../.git/HEAD")
	if not FileAccess.file_exists(head_path):
		return "unknown"
	var head := FileAccess.get_file_as_string(head_path).strip_edges()
	if head.begins_with("ref: "):
		var ref_path := ProjectSettings.globalize_path("res://../.git/" + head.substr(5).strip_edges())
		if FileAccess.file_exists(ref_path):
			return FileAccess.get_file_as_string(ref_path).strip_edges().left(7)
		return "unknown"
	return head.left(7) if head.length() >= 7 else "unknown"


func _cleanup_all() -> void:
	for suffix: String in ["", ".tmp", ".bak", ".cfg"]:
		_rmrf(SETTINGS_PATH + suffix)
	_rmrf(SAVE_BASE)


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


func _stats_usd(times: Array[float]) -> Dictionary:
	if times.is_empty():
		return {"avg": 0.0, "p95": 0.0, "min": 0.0, "max": 0.0}
	var sorted := times.duplicate()
	sorted.sort()
	var total := 0.0
	for v: float in sorted:
		total += v
	return {
		"avg": total / float(sorted.size()),
		"p95": sorted[mini(sorted.size() - 1, int(floor(float(sorted.size()) * 0.95)))],
		"min": sorted[0],
		"max": sorted[sorted.size() - 1],
	}


func _fmt_ms(stats: Dictionary) -> String:
	return "avg=%.3f p95=%.3f min=%.3f max=%.3f" % [
		float(stats.get("avg", 0.0)) / 1000.0,
		float(stats.get("p95", 0.0)) / 1000.0,
		float(stats.get("min", 0.0)) / 1000.0,
		float(stats.get("max", 0.0)) / 1000.0,
	]


func _new_presentation() -> PresentationDirector:
	var pres := PresentationDirector.new()
	pres.configure({
		"particles": 400, "lights": 48, "sfx_voices": 16,
		"weather_multiplier": 1.0, "parallax_layers": 3,
	}, {
		"high_contrast": false, "colorblind_cues": true, "captions": true,
		"vibration": true, "flashing_reduction": false, "screen_shake_scale": 1.0,
	})
	return pres


func _bench_b1_surface() -> void:
	print("--- B1 steady surface exploration (headless logic: streaming + weather + presentation + HUD layout) ---")
	var dims := TerrainGenerator.world_dimensions("standard")
	var world := WorldState.new(_db.tile_solids(), dims)
	var streamer := ChunkStreamer.new()
	streamer.setup(world, SEED, "standard")
	var tw := TimeWeather.new()
	tw.setup(SEED, _db.weather, _db.biomes)
	var pres := _new_presentation()
	var regions := TerrainGenerator.biome_regions(SEED, "standard", TerrainGenerator.GENERATOR_VERSION)
	var picked_biomes: Dictionary = {}
	var times: Array[float] = []
	var frames := 0
	var max_particles := 0
	var tinted := 0
	var mem_before := OS.get_static_memory_usage()
	var mem_peak := mem_before
	for region: Dictionary in regions:
		var biome_id := StringName(String(region.get("biome", "")))
		if picked_biomes.has(biome_id):
			continue
		picked_biomes[biome_id] = true
		var mid_x := clampi((int(region["start"]) + int(region["end"])) / 2, 32, dims.x - 32)
		streamer.center_on_tile(Vector2i(mid_x, 60))
		for frame in 240:
			var tf := Time.get_ticks_usec()
			# Gradual horizontal traversal within the biome (one tile per 4 frames).
			if frame % 4 == 0:
				streamer.center_on_tile(Vector2i(mid_x + frame / 4, 60))
			streamer.update(2)
			tw.step(FIXED_DT, _db.weather, _db.biomes, false)
			pres.tick(FIXED_DT)
			var weather_id := tw.get_weather(biome_id)
			if frame % 30 == 0:
				pres.spawn_vfx(&"vfx.grovetusk_slam", {"particles": 4, "duration": 0.2})
			pres.world_tint(tw.segment(), weather_id)
			tinted += 1
			UiLayout.hud_layout(Vector2(1920.0, 1080.0), Rect2(), 1.0, {})
			times.append(float(Time.get_ticks_usec() - tf))
			frames += 1
			max_particles = maxi(max_particles, pres.active_particles())
			if frames % 60 == 0:
				mem_peak = maxi(mem_peak, OS.get_static_memory_usage())
	var stats := _stats_usd(times)
	print("b1: biomes=%d frames=%d active_chunks=%d weather_steps=%d hud_layouts=%d active_vfx=%d max_particles=%d budget=%d tint_calls=%d" % [
		picked_biomes.size(), frames, streamer.loaded_count(), frames, frames,
		pres.active_vfx_count(), max_particles, pres.particle_budget, tinted,
	])
	print("b1_logic_tick_ms: %s (avg_logic_tps=%.1f)" % [
		_fmt_ms(stats), 1000.0 / maxf(0.001, float(stats["avg"]) / 1000.0),
	])
	print("b1_memory: before=%d peak_sampled=%d delta=%d" % [
		mem_before, mem_peak, mem_peak - mem_before,
	])


func _bench_b2_underground() -> void:
	print("--- B2 underground / Hollow Deep traversal (headless logic: streaming + liquids + hazards + presentation) ---")
	var dims := TerrainGenerator.world_dimensions("standard")
	var world := WorldState.new(_db.tile_solids(), dims)
	var streamer := ChunkStreamer.new()
	streamer.setup(world, SEED, "standard")
	var pres := _new_presentation()
	var liquid := LiquidSimulator.new()
	var hp := HealthComponent.new(1000000, 0.0)
	var hazards := HazardSystem.new()
	var regions := TerrainGenerator.biome_regions(SEED, "standard", TerrainGenerator.GENERATOR_VERSION)
	var times: Array[float] = []
	var gen_times: Array[float] = []
	var frames := 0
	var processed_liquid := 0
	var mem_before := OS.get_static_memory_usage()
	var mem_peak := mem_before
	var sites := 0
	for region: Dictionary in regions:
		var biome_id := StringName(String(region.get("biome", "")))
		var mid_x := clampi((int(region["start"]) + int(region["end"])) / 2, 32, dims.x - 32)
		var site_cx := mid_x / 32
		for cy in [9, 12]:
			sites += 1
			streamer.center_on_chunk(Vector2i(site_cx, cy))
			streamer.update(9)
			# Ensure a small bounded air pocket with water so liquid.step() measures real work.
			var water_pos := Vector2i(site_cx * 32 + 15, cy * 32 + 10)
			if world.is_loaded(water_pos):
				for dy in range(0, 3):
					world.set_tile(water_pos + Vector2i(0, dy), &"tile.air")
				world.set_tile(water_pos + Vector2i(0, 3), &"tile.stone")
				world.set_liquid(water_pos, ChunkData.LIQUID_WATER, 8)
				liquid.enqueue_area(water_pos, 2)
			for frame in 150:
				var tf := Time.get_ticks_usec()
				if frame % 3 == 0:
					streamer.center_on_chunk(Vector2i(site_cx + frame / 30, cy))
				# Time generation cost separately on a deep chunk sample.
				if frame == 0:
					var tg := Time.get_ticks_usec()
					TerrainGenerator.generate_chunk(SEED, "standard", TerrainGenerator.GENERATOR_VERSION, Vector2i(site_cx, cy))
					gen_times.append(float(Time.get_ticks_usec() - tg))
				streamer.update(2)
				processed_liquid += liquid.step(FIXED_DT, world)
				var ctx := {"in_cold_zone": biome_id == &"biome.frostpeak", "in_heat_zone": biome_id == &"biome.cinder_peaks"}
				hazards.step(FIXED_DT, hp, ctx, _db.statuses)
				pres.tick(FIXED_DT)
				pres.world_tint("night" if cy > 10 else "day", &"weather.clear")
				times.append(float(Time.get_ticks_usec() - tf))
				frames += 1
				if frames % 60 == 0:
					mem_peak = maxi(mem_peak, OS.get_static_memory_usage())
	var stats := _stats_usd(times)
	var gen_stats := _stats_usd(gen_times)
	print("b2: sites=%d frames=%d active_chunks=%d liquid_processed_cells=%d hp=%d statuses=%d chunk_generate_samples=%d" % [
		sites, frames, streamer.loaded_count(), processed_liquid, hp.current_hp, hp.active_statuses.size(), gen_times.size(),
	])
	print("b2_logic_tick_ms: %s (avg_logic_tps=%.1f)" % [
		_fmt_ms(stats), 1000.0 / maxf(0.001, float(stats["avg"]) / 1000.0),
	])
	print("b2_chunk_generate_ms: %s" % _fmt_ms(gen_stats))
	print("b2_memory: before=%d peak_sampled=%d delta=%d" % [
		mem_before, mem_peak, mem_peak - mem_before,
	])


func _bench_b3_combat_stress() -> void:
	print("--- B3 stress combat (synthetic 100/100/100/particles; bypasses spawner caps; NOT a legal world state) ---")
	var pres := _new_presentation()
	var enemy_ids: Array = _db.enemies.keys()
	enemy_ids.sort()
	var target := Vector2(1000.0, 300.0)
	var enemies: Array[EnemyRuntime] = []
	for i in 100:
		var edef := _db.enemies[enemy_ids[i % enemy_ids.size()]] as EnemyDef
		enemies.append(EnemyRuntime.new(edef, target + Vector2(-80.0 + float(i % 20) * 8.0, float((i / 20) - 2) * 12.0), i + 1))
	var projectiles: Array = []
	for i in 100:
		projectiles.append({
			"pos": target + Vector2(-60.0 + float(i % 20) * 6.0, -20.0 - float(i / 20) * 4.0),
			"vel": Vector2(float(i % 7 - 3) * 20.0, float(i % 5 - 2) * 10.0),
			"life": 1.5 + float(i % 10) * 0.1,
			"damage": 4 + (i % 5),
		})
	var drops: Array = []
	for i in 100:
		drops.append({
			"pos": target + Vector2(float(i % 10) * 4.0, float(i / 10) * 3.0),
			"vel": Vector2(float(i % 5 - 2) * 8.0, -30.0),
			"life": 10.0,
		})
	var mem_before := OS.get_static_memory_usage()
	var hp := HealthComponent.new(10000000, 0.0)
	var times: Array[float] = []
	var attack_events := 0
	var damage_applied := 0
	var max_particles := 0
	var max_active_vfx := 0
	var frames := 1200
	for frame in frames:
		var tf := Time.get_ticks_usec()
		var target_alive := not hp.is_dead
		for enemy: EnemyRuntime in enemies:
			enemy.step(FIXED_DT, target, target_alive)
			# Keep every one of the 100 synthetic enemies active for the sample.
			if enemy.is_dead():
				enemy.health.reset_full()
		for p: Dictionary in projectiles:
			var pos: Vector2 = p["pos"]
			var vel: Vector2 = p["vel"]
			p["pos"] = pos + vel * FIXED_DT
			p["life"] = float(p["life"]) - FIXED_DT
			if float(p["life"]) <= 0.0:
				p["life"] = 1.5
				var req := DamageRequest.new(&"stress_projectile", &"player", int(p["damage"]), "physical")
				var res := hp.apply_damage(req)
				attack_events += 1
				if res.applied:
					damage_applied += 1
		if frame % 4 == 0:
			for i in 100:
				var req := DamageRequest.new(&"stress_enemy", &"player", 8 + (i % 7), "physical")
				var res := hp.apply_damage(req)
				attack_events += 1
				if res.applied:
					damage_applied += 1
		for d: Dictionary in drops:
			var dpos: Vector2 = d["pos"]
			var dvel: Vector2 = d["vel"]
			d["pos"] = dpos + dvel * FIXED_DT
			d["vel"] = Vector2(float(dvel.x) * 0.99, minf(float(dvel.y) + 300.0 * FIXED_DT, 200.0))
			d["life"] = float(d["life"]) - FIXED_DT
			if float(d["life"]) <= 0.0:
				d["life"] = 10.0
		pres.spawn_vfx(&"vfx.grovetusk_slam", {"particles": 4, "duration": 0.2})
		pres.tick(FIXED_DT)
		pres.world_tint("day", &"weather.clear")
		times.append(float(Time.get_ticks_usec() - tf))
		max_particles = maxi(max_particles, pres.active_particles())
		max_active_vfx = maxi(max_active_vfx, pres.active_vfx_count())
	var stats := _stats_usd(times)
	print("b3: frames=%d enemies=%d projectiles=%d drops=%d attacks=%d damage_applied=%d max_vfx=%d max_particles=%d particle_budget=%d" % [
		frames, enemies.size(), projectiles.size(), drops.size(), attack_events, damage_applied,
		max_active_vfx, max_particles, pres.particle_budget,
	])
	print("b3_logic_tick_ms: %s (avg_logic_tps=%.1f)" % [
		_fmt_ms(stats), 1000.0 / maxf(0.001, float(stats["avg"]) / 1000.0),
	])
	print("b3_memory_delta_bytes=%d" % (OS.get_static_memory_usage() - mem_before))


func _bench_b4_edits_liquid() -> void:
	print("--- B4 mass tile/wall edits + bounded liquid near chunk boundary + staged save ---")
	var world := WorldState.new(_db.tile_solids(), Vector2i(64, 64))
	world.set_platform_tiles(_db.tile_platforms())
	for coord in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		world.create_chunk(coord)
	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	inv.add_item(&"item.wood_block", 1000, _db.items)
	inv.add_item(&"item.wood_wall", 1000, _db.items)
	var svc := InteractionService.new()
	svc.setup(world, _db.tiles, 42, inv, _db.items, _db.walls)
	# Prepare one wood tile at each edit position.
	var edit_positions: Array[Vector2i] = []
	for i in 500:
		var pos := Vector2i(2 + i % 28, 2 + (i / 28) % 28)
		edit_positions.append(pos)
		world.set_tile(pos, &"tile.wood")
	var tile_times: Array[float] = []
	for pos: Vector2i in edit_positions:
		var tf := Time.get_ticks_usec()
		svc.mine_tile(pos, "axe", 0, pos)
		svc.place_tile(pos, &"tile.wood", pos)
		tile_times.append(float(Time.get_ticks_usec() - tf) / 2.0)
	var wall_positions: Array[Vector2i] = []
	for i in 500:
		wall_positions.append(Vector2i(2 + i % 28, 2 + (i / 28) % 28))
	var wall_place_times: Array[float] = []
	for pos: Vector2i in wall_positions:
		var tf := Time.get_ticks_usec()
		svc.place_wall(pos, &"wall.wood", pos)
		wall_place_times.append(float(Time.get_ticks_usec() - tf))
	var wall_mine_times: Array[float] = []
	for pos: Vector2i in wall_positions:
		var tf := Time.get_ticks_usec()
		svc.mine_wall(pos, "hammer", 0, pos)
		wall_mine_times.append(float(Time.get_ticks_usec() - tf))
	# Before/after comparison for the wall item lookup cache: simulate the old
	# linear scan over all item defs (production now uses the cached map).
	var lookup_linear_times: Array[float] = []
	var lookup_cached_times: Array[float] = []
	for i in 500:
		var tf := Time.get_ticks_usec()
		_linear_wall_item(&"wall.wood")
		lookup_linear_times.append(float(Time.get_ticks_usec() - tf))
		tf = Time.get_ticks_usec()
		svc._place_item_for_wall(&"wall.wood")
		lookup_cached_times.append(float(Time.get_ticks_usec() - tf))
	# Four dirty chunks (one edit per chunk) + staged save cost.
	world.set_tile(Vector2i(5, 5), &"tile.wood")
	world.set_tile(Vector2i(37, 5), &"tile.wood")
	world.set_tile(Vector2i(5, 37), &"tile.wood")
	world.set_tile(Vector2i(37, 37), &"tile.wood")
	var dirty: Dictionary = {}
	for coord: Vector2i in world.chunks:
		var chunk: ChunkData = world.chunks[coord] as ChunkData
		if chunk.is_dirty():
			dirty[coord] = chunk.clone()
	var svc_save: Node = load("res://save_system/save_service.gd").new(SAVE_BASE)
	svc_save.configure_known_ids(_db.tiles, _db.walls, _db.items)
	var stage_t0 := Time.get_ticks_usec()
	var stage_res: SaveResult = svc_save.save_slot(3, _snapshot(SEED, "survival", 1, dirty))
	var stage_ms := _ms_since(stage_t0)
	svc_save.free()
	# Bounded liquid flow across the x=31/32 chunk boundary.
	var lworld := WorldState.new(_db.tile_solids(), Vector2i(64, 32))
	lworld.create_chunk(Vector2i(0, 0))
	lworld.create_chunk(Vector2i(1, 0))
	for x in 64:
		lworld.set_tile(Vector2i(x, 20), &"tile.dirt")
	for y in range(10, 20):
		lworld.set_liquid(Vector2i(31, y), ChunkData.LIQUID_WATER, 8)
		lworld.set_liquid(Vector2i(32, y), ChunkData.LIQUID_WATER, 8)
	var before_units := _liquid_units(lworld)
	var liquid := LiquidSimulator.new()
	liquid.enqueue_area(Vector2i(31, 12), 3)
	var liquid_t0 := Time.get_ticks_usec()
	var liquid_processed := 0
	for i in 120:
		liquid_processed += liquid.step(0.25, lworld)
	var liquid_ms := _ms_since(liquid_t0)
	var after_units := _liquid_units(lworld)
	print("b4: edits_tile_mine_place=%d wall_place=%d wall_mine=%d dirty_chunks=%d staged_save_ok=%s staged_save_ms=%.2f" % [
		edit_positions.size(), wall_positions.size(), wall_positions.size(), dirty.size(),
		str(stage_res.ok), stage_ms,
	])
	print("b4_edit_latency_us: tile_op_%s wall_place_%s wall_mine_%s" % [
		_stats_us_txt(tile_times), _stats_us_txt(wall_place_times), _stats_us_txt(wall_mine_times),
	])
	print("b4_wall_item_lookup_us: linear_%s cached_%s" % [
		_stats_us_txt(lookup_linear_times), _stats_us_txt(lookup_cached_times),
	])
	print("b4_liquid: steps=120 processed_cells=%d total_ms=%.2f avg_ms_per_step=%.3f units_before=%d units_after=%d conserved=%s" % [
		liquid_processed, liquid_ms, liquid_ms / 120.0, before_units, after_units,
		str(before_units == after_units),
	])


func _stats_us_txt(times: Array[float]) -> String:
	var s := _stats_usd(times)
	return "avg=%.2f p95=%.2f max=%.2f" % [
		float(s["avg"]), float(s["p95"]), float(s["max"]),
	]


func _linear_wall_item(wall_id: StringName) -> StringName:
	for iid: Variant in _db.items:
		var idef := _db.items[iid] as ItemDef
		if idef != null and StringName(str(idef.placeable_data.get("wall_id", ""))) == wall_id:
			return StringName(iid)
	return &""


func _liquid_units(world: WorldState) -> int:
	var total := 0
	for y in 32:
		for x in 64:
			total += world.get_liquid_level(Vector2i(x, y))
	return total


func _snapshot(seed_str: String, mode: String, day: int, chunks: Dictionary = {}) -> Dictionary:
	var state := SaveSchema.default_state()
	state["player"]["position"] = {"x": 128.0, "y": 256.0}
	state["player"]["inventory_slots"][0] = {"id": "item.wood_block", "count": 5}
	state["world"]["day"] = day
	state["world"]["time_of_day_sec"] = 120.0
	return {
		"mode": mode,
		"world_seed": seed_str,
		"world_size": "standard",
		"generator_version": TerrainGenerator.GENERATOR_VERSION,
		"play_time_sec": float(day) * 10.0,
		"state": state,
		"chunks": chunks,
	}


func _bench_b5_save_load() -> void:
	print("--- B5 save/load: 500 dirty chunks Standard + autosave during session ---")
	var svc: Node = load("res://save_system/save_service.gd").new(SAVE_BASE)
	svc.configure_known_ids(_db.tiles, _db.walls, _db.items)
	var mem_before := OS.get_static_memory_usage()
	var tb := Time.get_ticks_usec()
	var chunks: Dictionary = {}
	var peak := mem_before
	for i in 500:
		var coord := Vector2i(i % 32, i / 32)
		var chunk := TerrainGenerator.generate_chunk(SEED, "standard", TerrainGenerator.GENERATOR_VERSION, coord)
		chunk.set_tile(0, 0, &"tile.dirt")
		chunk.mark_dirty()
		chunks[coord] = chunk
		if i % 50 == 0:
			peak = maxi(peak, OS.get_static_memory_usage())
	var build_ms := _ms_since(tb)
	var mem_after_build := OS.get_static_memory_usage()
	peak = maxi(peak, mem_after_build)
	var snap := _snapshot(SEED, "survival", 1, chunks)
	var t0 := Time.get_ticks_usec()
	var saved: SaveResult = svc.save_slot(4, snap)
	var save_ms := _ms_since(t0)
	var mem_after_save := OS.get_static_memory_usage()
	peak = maxi(peak, mem_after_save)
	var t1 := Time.get_ticks_usec()
	var loaded: LoadResult = svc.load_slot(4, "survival")
	var load_ms := _ms_since(t1)
	var mem_after_load := OS.get_static_memory_usage()
	peak = maxi(peak, mem_after_load)
	var loaded_chunks := 0 if loaded.snapshot.is_empty() else (loaded.snapshot.get("chunks", {}) as Dictionary).size()
	var edit_ok := false
	if loaded.ok and loaded.snapshot.has("chunks"):
		var c := (loaded.snapshot["chunks"] as Dictionary).get(Vector2i(0, 0)) as ChunkData
		if c != null:
			edit_ok = c.get_tile(0, 0) == &"tile.dirt"
	print("b5_500_chunks: save_ok=%s load_ok=%s manifest_chunks=%d loaded_chunks=%d edit_ok=%s chunk_build_ms=%.2f save_ms=%.2f load_ms=%.2f" % [
		str(saved.ok), str(loaded.ok), chunks.size(), loaded_chunks, str(edit_ok),
		build_ms, save_ms, load_ms,
	])
	print("b5_memory: before=%d after_build=%d after_save=%d after_load=%d sampled_peak_delta=%d" % [
		mem_before, mem_after_build, mem_after_save, mem_after_load, peak - mem_before,
	])
	# Session autosave timer + state-only save measured separately.
	var store: Node = load("res://core/settings_store.gd").new()
	store.load_settings(SETTINGS_PATH)
	var events: Node = load("res://core/game_events.gd").new()
	var session: GameSession = load("res://ui/game_session.gd").new()
	session.persist_settings = false
	session.setup(_db, svc, store, events)
	session.input_router = null
	session.set_setting("gameplay/tutorial_hints", false, false)
	session.new_world("survival", "standard", SEED, 1)
	var ta := Time.get_ticks_usec()
	session.tick(300.0)
	var autosave_ms := _ms_since(ta)
	print("b5_session_autosave: tick(300s) save_status=%s ms=%.2f" % [
		session.save_status, autosave_ms,
	])
	store.free()
	events.free()
	svc.free()


func _bench_b6_bosses() -> void:
	print("--- B6 boss encounters (5 bosses, fixed-tick phases/attacks/add cap; best-effort VFX state only) ---")
	var boss_ids: Array = _db.bosses.keys()
	boss_ids.sort()
	var pres := _new_presentation()
	var total_frames := 0
	for bid: Variant in boss_ids:
		var def := _db.bosses[bid] as BossDef
		var boss := BossRuntime.new(def, Vector2(200.0, 100.0))
		var target := Vector2(240.0, 100.0)
		var phases_seen: Dictionary = {0: true}
		var attacks: Array[int] = [0]
		var phases_count: Array[int] = [0]
		var adds_summoned: Array[int] = [0]
		var adds_rejected: Array[int] = [0]
		var flags: Dictionary = {}
		var defeated: Array[bool] = [false]
		boss.phase_changed.connect(func(phase_index: int, _banner: String) -> void:
			phases_seen[phase_index] = true
			phases_count[0] += 1
		)
		boss.attacked_target.connect(func(_r: DamageRequest) -> void:
			attacks[0] += 1
			pres.spawn_vfx(&"vfx.grovetusk_slam", {"particles": 4, "duration": 0.2})
		)
		boss.defeated.connect(func(_bid: StringName, _flag: StringName, _rewards: Array[Dictionary], _xp: int) -> void:
			defeated[0] = true
		)
		boss.start_encounter()
		# Check add cap once at start (summon up to cap + 2, then release).
		for _i in mini(6, def.max_adds) + 2:
			if boss.summon_add(&"enemy.slime"):
				adds_summoned[0] += 1
			else:
				adds_rejected[0] += 1
		for _i in adds_summoned[0]:
			boss.notify_add_died()
		var times: Array[float] = []
		var ticks := 0
		var max_particles_seen := 0
		var hit_interval := 12
		var hit_damage := maxi(1, int(ceil(float(def.max_hp) / 50.0)))
		for tick in 3000:
			var tf := Time.get_ticks_usec()
			boss.step(FIXED_DT, target, true)
			if tick % hit_interval == 0 and boss.encounter_active and not boss.health.is_dead and not boss.is_phase_invulnerable():
				boss.take_hit(DamageRequest.new(&"bench_player", def.id, hit_damage, "physical"), flags)
			pres.tick(FIXED_DT)
			max_particles_seen = maxi(max_particles_seen, pres.active_particles())
			times.append(float(Time.get_ticks_usec() - tf))
			ticks += 1
			if boss.health.is_dead:
				break
		total_frames += ticks
		var stats := _stats_usd(times)
		var all_telegraphed := true
		for atk: Dictionary in def.attacks:
			if String(atk.get("telegraph_id", "")).is_empty() or float(atk.get("windup_sec", 0.0)) <= 0.0:
				all_telegraphed = false
		print("b6_%s: ticks=%d phases=%d/%d attacks=%d adds_cap=%d adds_summoned=%d adds_rejected=%d defeated=%s flag=%s vfx_max_particles=%d telegraphed=%s tick_us=%s" % [
			String(def.id), ticks, phases_seen.size(), def.phases.size(), attacks[0], mini(6, def.max_adds),
			adds_summoned[0], adds_rejected[0], str(defeated[0]), str(bool(flags.get(def.defeat_flag, false))),
			max_particles_seen, str(all_telegraphed), _stats_us_txt(times),
		])
	print("b6_total_ticks=%d quality_particle_budget=%d" % [total_frames, pres.particle_budget])


func _bench_b8_boot_load() -> void:
	print("--- B8 cold boot/load (in-process init -> menu and menu -> loaded/streamed save; excludes engine process start) ---")
	var t0 := Time.get_ticks_usec()
	var store: Node = load("res://core/settings_store.gd").new()
	store.load_settings(SETTINGS_PATH)
	var loc: Variant = load("res://core/localization_service.gd").new()
	loc.set_locale("en")
	var app: Node = load("res://core/app.gd").new()
	app.store = store
	app.localization = loc
	app._ready()
	var events: Node = load("res://core/game_events.gd").new()
	var svc: Node = load("res://save_system/save_service.gd").new(SAVE_BASE)
	svc.configure_known_ids(_db.tiles, _db.walls, _db.items)
	var audio := AudioDirector.new()
	var pres := _new_presentation()
	var session: GameSession = load("res://ui/game_session.gd").new()
	session.persist_settings = false
	session.setup(_db, svc, store, events, app, audio, pres)
	var ui: Variant = load("res://ui/game_ui.gd").new()
	ui.setup(session, app)
	ui.set_screen_metrics(Vector2(1920.0, 1080.0))
	ui.refresh()
	var menu_ms := _ms_since(t0)
	# Menu -> playable save: write a small save, load via GameSession, stream initial chunks.
	session.set_setting("gameplay/tutorial_hints", false, false)
	session.new_world("survival", "standard", SEED, 2)
	var save_res := session.save_game()
	var tl := Time.get_ticks_usec()
	var load_res := session.load_game(2)
	var load_ms := _ms_since(tl)
	var dims := TerrainGenerator.world_dimensions("standard")
	var world := WorldState.new(_db.tile_solids(), dims)
	var streamer := ChunkStreamer.new()
	streamer.setup(world, SEED, "standard")
	streamer.center_on_tile(Vector2i(1024, 100))
	var ts := Time.get_ticks_usec()
	var guard := 0
	while streamer.has_pending_loads() and guard < 1000:
		streamer.update(2)
		guard += 1
	var chunk_load_ms := _ms_since(ts)
	print("b8: init_to_menu_ms=%.2f menu_to_loaded_save_ms=%.2f save_ok=%s load_ok=%s streamed_initial_chunks=%d chunk_stream_ms=%.2f playable_total_ms=%.2f (headless, no GPU/display)" % [
		menu_ms, load_ms, str(save_res.get("ok", false)), str(load_res.get("ok", false)),
		streamer.loaded_count(), chunk_load_ms, load_ms + chunk_load_ms,
	])
	ui.free()
	audio.dispose()
	store.free()
	events.free()
	app.free()
	svc.free()
