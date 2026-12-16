extends RefCounted


func _make_service(base_dir: String) -> Node:
	var svc: Node = load("res://save_system/save_service.gd").new(base_dir)
	var db: Node = load("res://core/content_db.gd").new()
	db.load_all("res://data")
	svc.configure_known_ids(db.tiles, {}, db.items)
	db.free()
	return svc


func _cleanup_dir(path: String) -> void:
	var abs_path := ProjectSettings.globalize_path(path) if path.begins_with("user://") else path
	if not DirAccess.dir_exists_absolute(abs_path):
		return
	var dir := DirAccess.open(abs_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var child := abs_path.path_join(entry)
			if dir.current_is_dir():
				_cleanup_dir(child)
			else:
				DirAccess.remove_absolute(child)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_path)


func _copy_dir_recursive(src: String, dst: String) -> void:
	DirAccess.make_dir_recursive_absolute(dst)
	var dir := DirAccess.open(src)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var src_child := src.path_join(entry)
			var dst_child := dst.path_join(entry)
			if dir.current_is_dir():
				_copy_dir_recursive(src_child, dst_child)
			else:
				var bytes := FileAccess.get_file_as_bytes(src_child)
				var f := FileAccess.open(dst_child, FileAccess.WRITE)
				f.store_buffer(bytes)
				f.close()
		entry = dir.get_next()
	dir.list_dir_end()


func _make_snapshot(seed_str: String = "phase1-alpha", mode: String = "survival", day: int = 1) -> Dictionary:
	var state := SaveSchema.default_state()
	state["player"]["position"] = {"x": 128.5, "y": 256.0}
	state["player"]["velocity"] = {"x": 88.0, "y": -140.0}
	state["player"]["inventory_slots"][0] = {"id": "item.dirt_block", "count": 5}
	state["world"]["day"] = day
	state["world"]["time_of_day_sec"] = 120.0
	return {
		"mode": mode,
		"world_seed": seed_str,
		"world_size": "standard",
		"play_time_sec": float(day) * 10.0,
		"state": state,
		"chunks": {},
	}


func test_world_streamer_interaction_save_round_trip(t) -> void:
	var base := "user://test_saves_roundtrip"
	_cleanup_dir(base)
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)

	var dims := TerrainGenerator.world_dimensions("standard")
	var world := WorldState.new(db.tile_solids(), dims)
	var streamer := ChunkStreamer.new()
	streamer.setup(world, "phase1-alpha", "standard", TerrainGenerator.GENERATOR_VERSION)
	streamer.center_on_chunk(Vector2i(10, 4))
	while streamer.has_pending_loads():
		streamer.update(16)

	var interaction := InteractionService.new()
	interaction.setup(world, db.tiles, 42)
	var edit_pos := Vector2i(10 * 32 + 4, 4 * 32 + 6)
	var placed_tile := &"tile.wood"
	world.set_tile(edit_pos, &"tile.wood")
	var mined := interaction.mine_tile(edit_pos, "axe", 0)
	t.eq(mined.ok, true)
	t.eq(interaction.place_tile(edit_pos, placed_tile).ok, true)
	world.set_wall(edit_pos, &"wall.wood")
	var liq_pos := Vector2i(10 * 32 + 8, 4 * 32 + 8)
	world.set_tile(liq_pos, ChunkData.AIR)
	world.set_liquid(liq_pos, ChunkData.LIQUID_WATER, 6)

	# Unload chunk (10, 4) before save; verify dirty pending data persists via SaveService.
	streamer.center_on_chunk(Vector2i(30, 4))
	while streamer.has_pending_loads():
		streamer.update(16)
	t.eq(world.has_chunk(Vector2i(10, 4)), false)

	var persisted := streamer.collect_persisted_chunks()
	t.eq(persisted.size(), 1)
	t.check(persisted.has(Vector2i(10, 4)), "persisted contains chunk (10,4)")

	var svc := _make_service(base)
	var snap := _make_snapshot("phase1-alpha", "survival", 2)
	snap["chunks"] = persisted
	var save_res: SaveResult = svc.save_slot(1, snap)
	t.eq(save_res.ok, true, "save_slot ok: %s" % str(save_res.error))
	streamer.notify_saved(persisted)

	# Only dirty chunk written to main/chunks/.
	var chunks_dir := DirAccess.open(ProjectSettings.globalize_path(base).path_join("slot_1/main/chunks"))
	t.check(chunks_dir != null, "chunks directory created")
	var files: PackedStringArray = chunks_dir.get_files()
	t.eq(files.size(), 1)
	t.eq(files[0], "c_10_4.bin")

	# Load into a fresh WorldState + ChunkStreamer.
	var load_res: LoadResult = svc.load_slot(1, "survival")
	t.eq(load_res.ok, true)
	var loaded_snap: Dictionary = load_res.snapshot
	t.eq(loaded_snap["state"]["player"]["velocity"], {"x": 0.0, "y": 0.0}, "velocity zeroed on load")
	t.eq(loaded_snap["world_seed"], "phase1-alpha")
	t.eq(loaded_snap["chunks"].size(), 1)

	var world2 := WorldState.new(db.tile_solids(), dims)
	var streamer2 := ChunkStreamer.new()
	streamer2.setup(world2, loaded_snap["world_seed"], loaded_snap["world_size"], loaded_snap["generator_version"], loaded_snap["chunks"])
	streamer2.center_on_chunk(Vector2i(10, 4))
	while streamer2.has_pending_loads():
		streamer2.update(16)

	t.eq(world2.get_tile(edit_pos), placed_tile)
	t.eq(world2.get_wall(edit_pos), &"wall.wood")
	t.eq(world2.get_liquid(liq_pos), ChunkData.LIQUID_WATER)
	t.eq(world2.get_liquid_level(liq_pos), 6)

	# Unmodified chunk regenerates identically to fresh generation.
	var pristine_11 := TerrainGenerator.generate_chunk("phase1-alpha", "standard", 1, Vector2i(11, 4))
	t.check((world2.chunks[Vector2i(11, 4)] as ChunkData).equals_content(pristine_11), "unmodified chunk matches fresh generation")

	var slots: Array[SlotInfo] = svc.list_slots()
	t.eq(slots.size(), 4)
	t.eq(slots[0].exists, true)
	t.eq(slots[0].main_valid, true)
	t.eq(slots[0].mode, "survival")
	t.eq(slots[0].world_seed, "phase1-alpha")
	t.eq(slots[1].exists, false)

	svc.free()
	db.free()
	_cleanup_dir(base)


func test_slot_isolation_and_mode_tagging(t) -> void:
	var base := "user://test_saves_slots"
	_cleanup_dir(base)
	var svc := _make_service(base)

	t.eq(svc.save_slot(1, _make_snapshot("seed-s1", "survival", 3)).ok, true)
	t.eq(svc.save_slot(2, _make_snapshot("seed-c2", "creative", 9)).ok, true)

	var bad_mode: LoadResult = svc.load_slot(1, "creative")
	t.eq(bad_mode.ok, false)
	t.eq(bad_mode.code(), "MODE_MISMATCH")

	var ok_s1: LoadResult = svc.load_slot(1, "survival")
	var ok_c2: LoadResult = svc.load_slot(2, "creative")
	t.eq(ok_s1.ok, true)
	t.eq(ok_c2.ok, true)
	t.eq(ok_s1.snapshot["world_seed"], "seed-s1")
	t.eq(ok_c2.snapshot["world_seed"], "seed-c2")
	t.eq(ok_s1.snapshot["state"]["world"]["day"], 3)
	t.eq(ok_c2.snapshot["state"]["world"]["day"], 9)

	t.eq(svc.delete_slot(2), true)
	t.eq(svc.load_slot(2).code(), "MAIN_MISSING")
	t.eq(svc.load_slot(1, "survival").ok, true, "deleting slot 2 keeps slot 1 intact")

	svc.free()
	_cleanup_dir(base)


func test_rotation_stale_staging_and_backup_recovery(t) -> void:
	var base := "user://test_saves_recovery"
	_cleanup_dir(base)
	var svc := _make_service(base)

	t.eq(svc.save_slot(1, _make_snapshot("alpha", "survival", 1)).ok, true)
	t.eq(svc.save_slot(1, _make_snapshot("alpha", "survival", 2)).ok, true)
	t.eq(svc.save_slot(1, _make_snapshot("alpha", "survival", 3)).ok, true)

	t.eq(svc.get_recovery_candidates(1), [0, 1, 2])

	# Leftover staging directory must never be loaded automatically.
	var staging_dir: String = svc.repository.staging_path(1)
	DirAccess.make_dir_recursive_absolute(staging_dir)
	var f := FileAccess.open(staging_dir.path_join("manifest.json"), FileAccess.WRITE)
	f.store_string("{corrupt")
	f.close()
	var after_stale: LoadResult = svc.load_slot(1)
	t.eq(after_stale.ok, true)
	t.eq(after_stale.snapshot["state"]["world"]["day"], 3)

	# Corrupt main/state.json -> load fails cleanly with recovery candidates [1, 2].
	var main_state: String = svc.repository.candidate_path(1, 0).path_join("state.json")
	var sf := FileAccess.open(main_state, FileAccess.WRITE)
	sf.store_string("{\"broken\": true}")
	sf.close()

	var corrupt_load: LoadResult = svc.load_slot(1)
	t.eq(corrupt_load.ok, false)
	t.eq(corrupt_load.recovery_available, true)
	t.eq(corrupt_load.recovery_candidates, [1, 2])

	# Restore backup_1 (day 2) -> corrupt main moved aside to corrupt_<unix>.
	var restored: LoadResult = svc.restore_backup(1, 1)
	t.eq(restored.ok, true)
	t.eq(restored.snapshot["state"]["world"]["day"], 2)
	var reloaded: LoadResult = svc.load_slot(1)
	t.eq(reloaded.ok, true)
	t.eq(reloaded.snapshot["state"]["world"]["day"], 2)

	var slot_root: String = svc.repository.slot_root_path(1)
	var slot_dir := DirAccess.open(slot_root)
	var found_corrupt := false
	for dname: String in slot_dir.get_directories():
		if dname.begins_with(SaveRepository.CORRUPT_PREFIX):
			found_corrupt = true
	t.check(found_corrupt, "corrupt main preserved under corrupt_<unix>")

	# A later successful save cleans up old corrupt_<unix> directories.
	t.eq(svc.save_slot(1, _make_snapshot("alpha", "survival", 4)).ok, true)
	var still_corrupt := false
	for dname: String in DirAccess.open(slot_root).get_directories():
		if dname.begins_with(SaveRepository.CORRUPT_PREFIX):
			still_corrupt = true
	t.eq(still_corrupt, false, "corrupt_<unix> cleaned up after next successful save")

	# Simulate crash where main is missing while backup_1 exists on slot 2.
	t.eq(svc.save_slot(2, _make_snapshot("bravo", "survival", 10)).ok, true)
	t.eq(svc.save_slot(2, _make_snapshot("bravo", "survival", 11)).ok, true)
	_cleanup_dir(svc.repository.candidate_path(2, 0))
	var missing_main: LoadResult = svc.load_slot(2)
	t.eq(missing_main.ok, false)
	t.eq(missing_main.code(), "MAIN_MISSING")
	t.eq(missing_main.recovery_available, true)
	t.eq(missing_main.recovery_candidates, [1])
	var rec2: LoadResult = svc.restore_backup(2, 1)
	t.eq(rec2.ok, true)
	t.eq(rec2.snapshot["state"]["world"]["day"], 10)

	svc.free()
	_cleanup_dir(base)


func test_corruption_matrix_and_schema_bounds(t) -> void:
	var base := "user://test_saves_matrix"
	_cleanup_dir(base)
	var svc := _make_service(base)

	# Invalid slots and backup indices.
	t.eq(svc.save_slot(0, _make_snapshot()).code(), "INVALID_SLOT")
	t.eq(svc.save_slot(5, _make_snapshot()).code(), "INVALID_SLOT")
	t.eq(svc.load_slot(0).code(), "INVALID_SLOT")
	t.eq(svc.restore_backup(1, 0).code(), "INVALID_ARGUMENT")
	t.eq(svc.restore_backup(1, 3).code(), "INVALID_ARGUMENT")
	t.eq(svc.delete_slot(0), false)

	# Unknown item ID and per-item max_stack enforcement.
	var bad_item_snap := _make_snapshot()
	bad_item_snap["state"]["player"]["inventory_slots"][0] = {"id": "item.does_not_exist", "count": 1}
	t.eq(svc.save_slot(1, bad_item_snap).code(), "UNKNOWN_ID")

	var custom_item := ItemDef.new()
	custom_item.id = &"item.unique_sword"
	custom_item.max_stack = 1
	var state_over_stack := SaveSchema.default_state()
	state_over_stack["player"]["inventory_slots"][0] = {"id": "item.unique_sword", "count": 2}
	var stack_err := SaveSchema.validate_state(state_over_stack, {&"item.unique_sword": custom_item})
	t.check(stack_err != null and stack_err.code == "INVALID_STATE", "enforces ItemDef.max_stack=1")

	# Non-finite float rejected in state and manifest.
	var nan_state := SaveSchema.default_state()
	nan_state["player"]["position"] = {"x": NAN, "y": 0.0}
	t.eq(SaveSchema.validate_state(nan_state).code, "INVALID_STATE")

	# Save valid slot 1 first, then ensure failed save (palette overflow) keeps prior main intact.
	t.eq(svc.save_slot(1, _make_snapshot("alpha", "survival", 5)).ok, true)
	var overflow_chunk := ChunkData.new(0, 0)
	overflow_chunk.generator_version = 1
	for i in 256:
		overflow_chunk.set_tile(i % 32, i / 32, StringName("tile.overflow_%d" % i))
	var bad_snap := _make_snapshot("alpha", "survival", 99)
	bad_snap["chunks"] = {Vector2i(0, 0): overflow_chunk}
	var fail_res: SaveResult = svc.save_slot(1, bad_snap)
	t.eq(fail_res.ok, false)
	t.eq(fail_res.code(), "PALETTE_OVERFLOW")
	var intact: LoadResult = svc.load_slot(1)
	t.eq(intact.ok, true)
	t.eq(intact.snapshot["state"]["world"]["day"], 5, "prior save untouched after PALETTE_OVERFLOW")

	# Manifest corruption cases on disk.
	var main_dir: String = svc.repository.candidate_path(1, 0)
	var manifest_path := main_dir.path_join("manifest.json")
	var orig_manifest := FileAccess.get_file_as_bytes(manifest_path)

	# 1. Newer save_version rejected.
	var newer_manifest: Dictionary = JSON.parse_string(orig_manifest.get_string_from_utf8())
	newer_manifest["save_version"] = 999
	var mf := FileAccess.open(manifest_path, FileAccess.WRITE)
	mf.store_buffer(SaveSchema.encode_json_bytes(newer_manifest))
	mf.close()
	t.eq(svc.load_slot(1).code(), "NEWER_VERSION")

	# 2. Unsupported older save_version (< MIN_SUPPORTED_VERSION).
	var older_manifest: Dictionary = JSON.parse_string(orig_manifest.get_string_from_utf8())
	older_manifest["save_version"] = -1
	mf = FileAccess.open(manifest_path, FileAccess.WRITE)
	mf.store_buffer(SaveSchema.encode_json_bytes(older_manifest))
	mf.close()
	t.eq(svc.load_slot(1).code(), "UNSUPPORTED_VERSION")

	# 3. Generator version mismatch.
	var gen_manifest: Dictionary = JSON.parse_string(orig_manifest.get_string_from_utf8())
	gen_manifest["generator_version"] = 99
	mf = FileAccess.open(manifest_path, FileAccess.WRITE)
	mf.store_buffer(SaveSchema.encode_json_bytes(gen_manifest))
	mf.close()
	t.eq(svc.load_slot(1).code(), "GENERATOR_VERSION_MISMATCH")

	# 4. Out-of-bounds dirty chunk coordinates in manifest.
	var oob_manifest: Dictionary = JSON.parse_string(orig_manifest.get_string_from_utf8())
	oob_manifest["dirty_chunks"] = [{
		"cx": 64, "cy": 0, "file": "chunks/c_64_0.bin",
		"sha256": StableHash.sha256_text_hex("x"), "size": 10,
	}]
	mf = FileAccess.open(manifest_path, FileAccess.WRITE)
	mf.store_buffer(SaveSchema.encode_json_bytes(oob_manifest))
	mf.close()
	t.eq(svc.load_slot(1).code(), "INVALID_COORDINATES")

	# 5. Invalid JSON in manifest.
	mf = FileAccess.open(manifest_path, FileAccess.WRITE)
	mf.store_string("{not json")
	mf.close()
	t.eq(svc.load_slot(1).code(), "INVALID_JSON")

	# 6. Missing manifest.
	DirAccess.remove_absolute(manifest_path)
	t.eq(svc.load_slot(1).code(), "NOT_FOUND")

	svc.free()
	_cleanup_dir(base)


func test_v0_migration_and_committed_fixtures(t) -> void:
	var repo_root := ProjectSettings.globalize_path("res://").path_join("..").simplify_path()
	var v0_fixture := repo_root.path_join("tests/fixtures/saves/legacy_v0")
	var bad_magic_fixture := repo_root.path_join("tests/fixtures/saves/corrupt_bad_magic")

	var base := "user://test_saves_migration"
	_cleanup_dir(base)
	var svc := _make_service(base)

	# Copy legacy_v0 fixture into slot 1 main.
	var slot1_main: String = svc.repository.candidate_path(1, 0)
	_copy_dir_recursive(v0_fixture, slot1_main)

	# Mode mismatch must NOT mutate/migrate the v0 save on disk.
	var wrong_mode: LoadResult = svc.load_slot(1, "creative")
	t.eq(wrong_mode.ok, false)
	t.eq(wrong_mode.code(), "MODE_MISMATCH")
	var raw_before: Dictionary = svc.repository.read_manifest_raw(slot1_main)
	t.eq(int(raw_before.manifest["save_version"]), 0, "mode mismatch does not mutate v0 save on disk")

	# Valid load migrates v0 -> v1 in main and preserves pre-migration v0 in backup_1.
	var migrated: LoadResult = svc.load_slot(1, "survival")
	t.eq(migrated.ok, true)
	t.eq(migrated.snapshot["state"]["world"]["day"], 4)
	t.eq(migrated.snapshot["state"]["player"]["velocity"], {"x": 0.0, "y": 0.0})
	t.check((migrated.snapshot["chunks"] as Dictionary).has(Vector2i(5, 4)), "migrated snapshot has chunk (5,4)")
	var migrated_chunk: ChunkData = migrated.snapshot["chunks"][Vector2i(5, 4)]
	t.eq(migrated_chunk.get_tile(2, 3), &"tile.wood")

	var raw_main: Dictionary = svc.repository.read_manifest_raw(slot1_main)
	t.eq(int(raw_main.manifest["save_version"]), 1)
	t.eq(raw_main.manifest["format"], SaveSchema.FORMAT)
	var raw_b1: Dictionary = svc.repository.read_manifest_raw(svc.repository.candidate_path(1, 1))
	t.eq(raw_b1.ok, true)
	t.eq(int(raw_b1.manifest["save_version"]), 0, "backup_1 preserves original v0 save")

	# Failed migration leaves original slot 2 main untouched.
	var slot2_main: String = svc.repository.candidate_path(2, 0)
	_copy_dir_recursive(v0_fixture, slot2_main)
	var tf := FileAccess.open(slot2_main.path_join("state.json"), FileAccess.WRITE)
	tf.store_string("{corrupt_v0_state")
	tf.close()
	var failed_mig: LoadResult = svc.load_slot(2)
	t.eq(failed_mig.ok, false)
	t.eq(failed_mig.code(), "SIZE_MISMATCH")
	var raw_s2: Dictionary = svc.repository.read_manifest_raw(slot2_main)
	t.eq(int(raw_s2.manifest["save_version"]), 0, "failed migration leaves original manifest untouched")
	t.eq(DirAccess.dir_exists_absolute(svc.repository.candidate_path(2, 1)), false)

	# Corrupt bad_magic committed fixture returns BAD_MAGIC cleanly.
	var slot3_main: String = svc.repository.candidate_path(3, 0)
	_copy_dir_recursive(bad_magic_fixture, slot3_main)
	var bad_res: LoadResult = svc.load_slot(3)
	t.eq(bad_res.ok, false)
	t.eq(bad_res.code(), "BAD_MAGIC")

	svc.free()
	_cleanup_dir(base)


func test_concurrency_queue_and_load_block(t) -> void:
	var base := "user://test_saves_concurrency"
	_cleanup_dir(base)
	var svc := _make_service(base)

	var tracker := {
		"started": 0,
		"finished": [],
		"blocked_load": "",
		"blocked_restore": "",
		"blocked_delete": true,
		"mid_finish_load": "",
		"final_finish_load_ok": false,
		"final_finish_saving": true,
		"q2": null,
		"q3": null,
	}

	svc.save_started.connect(func(slot: int) -> void:
		tracker["started"] = int(tracker["started"]) + 1
		if int(tracker["started"]) == 1:
			t.eq(svc.is_saving(slot), true)
			tracker["blocked_load"] = svc.load_slot(slot).code()
			tracker["blocked_restore"] = svc.restore_backup(slot, 1).code()
			tracker["blocked_delete"] = svc.delete_slot(slot)
			tracker["q2"] = svc.save_slot(slot, _make_snapshot("alpha", "survival", 20))
			tracker["q3"] = svc.save_slot(slot, _make_snapshot("alpha", "survival", 30))
	)
	svc.save_finished.connect(func(slot: int, ok: bool) -> void:
		var fin: Array = tracker["finished"]
		fin.append([slot, ok])
		if fin.size() == 1:
			tracker["mid_finish_load"] = svc.load_slot(slot).code()
		elif fin.size() == 2:
			tracker["final_finish_saving"] = svc.is_saving(slot)
			tracker["final_finish_load_ok"] = svc.load_slot(slot).ok
	)

	var first_res: SaveResult = svc.save_slot(1, _make_snapshot("alpha", "survival", 10))
	t.eq(first_res.ok, true, "first save ok: %s" % str(first_res.error))
	t.eq(first_res.queued, false)
	t.eq(svc.is_saving(1), false)

	t.eq(tracker["blocked_load"], "LOAD_BLOCKED_DURING_SAVE")
	t.eq(tracker["blocked_restore"], "LOAD_BLOCKED_DURING_SAVE")
	t.eq(tracker["blocked_delete"], false)
	t.eq(tracker["mid_finish_load"], "LOAD_BLOCKED_DURING_SAVE")
	t.eq(tracker["final_finish_saving"], false, "is_saving cleared before final save_finished")
	t.eq(tracker["final_finish_load_ok"], true, "load_slot succeeds inside final save_finished")
	var q2: SaveResult = tracker["q2"]
	var q3: SaveResult = tracker["q3"]
	t.check(q2 != null and q2.ok and q2.queued, "second save queued")
	t.check(q3 != null and q3.ok and q3.queued, "third save queued")
	# First save + 1 coalesced pending save (latest snapshot 30 wins over 20).
	t.eq(int(tracker["started"]), 2)
	var finished_results: Array = tracker["finished"]
	t.eq(finished_results.size(), 2)
	t.eq(finished_results[0], [1, true])
	t.eq(finished_results[1], [1, true])

	var loaded: LoadResult = svc.load_slot(1)
	t.eq(loaded.ok, true)
	t.eq(loaded.snapshot["state"]["world"]["day"], 30, "latest queued save persisted")

	svc.free()
	_cleanup_dir(base)
