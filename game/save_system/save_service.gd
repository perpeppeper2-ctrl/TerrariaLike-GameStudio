extends Node
## App-level save facade (ARCHITECTURE.md §5, docs/SAVE_FORMAT.md).
## Phase 3 scope: 4 slots, manifest/state JSON + zstd chunk codec, staging
## validation, atomic rotation, two backups, restore/recovery, v0→v1 migration,
## structured errors and per-slot in-flight guards. UI triggers/autosave timers
## and background worker threads remain later phases (see docs/PHASE_3_REPORT.md).

signal save_started(slot: int)
signal save_finished(slot: int, ok: bool)

const SAVE_VERSION := SaveSchema.SAVE_VERSION
const SAVE_FORMAT := SaveSchema.FORMAT
const DEFAULT_BASE_DIR := "user://saves"

var repository: SaveRepository

var _busy: Dictionary = {}
var _pending: Dictionary = {}


func _init(p_base_dir: String = DEFAULT_BASE_DIR) -> void:
	repository = SaveRepository.new(p_base_dir)


func _ready() -> void:
	if is_inside_tree() and repository.known_tile_ids.is_empty():
		var db := get_node_or_null("/root/ContentDB")
		if db != null:
			configure_known_ids(db.tiles, db.walls, db.items)


func configure_known_ids(
	tile_ids: Dictionary,
	wall_ids: Dictionary = {},
	item_ids: Dictionary = {}
) -> void:
	repository.known_tile_ids = tile_ids.duplicate()
	repository.known_wall_ids = wall_ids.duplicate()
	repository.known_item_ids = item_ids.duplicate()


func is_saving(slot: int) -> bool:
	return _busy.has(slot)


func save_slot(slot: int, snapshot: Dictionary) -> SaveResult:
	if not SaveSchema.is_valid_slot(slot):
		return SaveResult.new(false, SaveError.new("INVALID_SLOT", "slot must be 1..4"), slot)
	if _busy.has(slot):
		_pending[slot] = snapshot
		var queued := SaveResult.new(true, null, slot)
		queued.queued = true
		return queued
	_busy[slot] = true
	save_started.emit(slot)
	var result := _save_once(slot, snapshot)
	if not _pending.has(slot):
		_busy.erase(slot)
	_emit_finished(slot, result.ok)
	while _pending.has(slot):
		if not _busy.has(slot):
			_busy[slot] = true
		var pending_snapshot: Variant = _pending[slot]
		_pending.erase(slot)
		save_started.emit(slot)
		var pending_result := _save_once(slot, pending_snapshot)
		if not _pending.has(slot):
			_busy.erase(slot)
		_emit_finished(slot, pending_result.ok)
	_busy.erase(slot)
	return result


func load_slot(slot: int, expected_mode: String = "") -> LoadResult:
	if not SaveSchema.is_valid_slot(slot):
		return LoadResult.new(false, SaveError.new("INVALID_SLOT", "slot must be 1..4"))
	if _busy.has(slot):
		return LoadResult.new(
			false,
			SaveError.new("LOAD_BLOCKED_DURING_SAVE", "load blocked while save is in flight")
		)
	var main_dir := repository.candidate_path(slot, 0)
	if not DirAccess.dir_exists_absolute(main_dir):
		var missing_result := LoadResult.new(
			false, SaveError.new("MAIN_MISSING", "main save directory is missing", main_dir)
		)
		return _attach_recovery(slot, missing_result)
	var loaded := _load_dir_with_migrations(main_dir)
	if not loaded.ok:
		var failed := LoadResult.new(false, loaded.error as SaveError)
		return _attach_recovery(slot, failed)
	var manifest: Dictionary = loaded.manifest
	if not expected_mode.is_empty() and String(manifest["mode"]) != expected_mode:
		var mismatch := LoadResult.new(
			false,
			SaveError.new(
				"MODE_MISMATCH",
				"save slot mode '%s' does not match requested mode '%s'" % [
					String(manifest["mode"]), expected_mode,
				]
			)
		)
		return _attach_recovery(slot, mismatch)
	if bool(loaded.get("migrated", false)):
		var stage_error := repository.write_staging_files(
			slot,
			loaded.manifest,
			loaded.state_bytes,
			loaded.chunk_bytes_by_file
		)
		if stage_error != null:
			return LoadResult.new(false, stage_error)
		var rotate_error := repository.rotate_staging(slot)
		if rotate_error != null:
			return LoadResult.new(false, rotate_error)
	var result := LoadResult.new(true)
	result.snapshot = _build_snapshot(loaded)
	return result


func restore_backup(slot: int, backup_index: int) -> LoadResult:
	if not SaveSchema.is_valid_slot(slot):
		return LoadResult.new(false, SaveError.new("INVALID_SLOT", "slot must be 1..4"))
	if backup_index < 1 or backup_index > 2:
		return LoadResult.new(
			false, SaveError.new("INVALID_ARGUMENT", "backup_index must be 1 or 2")
		)
	if _busy.has(slot):
		return LoadResult.new(
			false,
			SaveError.new("LOAD_BLOCKED_DURING_SAVE", "restore blocked while save is in flight")
		)
	var source_dir := repository.candidate_path(slot, backup_index)
	if not DirAccess.dir_exists_absolute(source_dir):
		return LoadResult.new(
			false, SaveError.new("NOT_FOUND", "backup directory not found", source_dir)
		)
	var loaded := _load_dir_with_migrations(source_dir)
	if not loaded.ok:
		return LoadResult.new(false, loaded.error as SaveError)
	var stage_error := repository.write_staging_files(
		slot,
		loaded.manifest,
		loaded.state_bytes,
		loaded.chunk_bytes_by_file
	)
	if stage_error != null:
		return LoadResult.new(false, stage_error)
	var main_dir := repository.candidate_path(slot, 0)
	if DirAccess.dir_exists_absolute(main_dir):
		var main_check := _load_dir_with_migrations(main_dir)
		if not main_check.ok:
			if repository.move_main_to_corrupt(slot).is_empty():
				repository.discard_staging(slot)
				return LoadResult.new(
					false, SaveError.new("IO_ERROR", "failed to move corrupt main aside", main_dir)
				)
	var rotate_error := repository.rotate_staging(slot)
	if rotate_error != null:
		return LoadResult.new(false, rotate_error)
	var result := LoadResult.new(true)
	result.snapshot = _build_snapshot(loaded)
	return result


func delete_slot(slot: int) -> bool:
	if not SaveSchema.is_valid_slot(slot) or _busy.has(slot):
		return false
	return repository.delete_slot(slot)


func get_recovery_candidates(slot: int) -> Array[int]:
	var candidates: Array[int] = []
	if not SaveSchema.is_valid_slot(slot):
		return candidates
	for index in 3:
		var dir_path := repository.candidate_path(slot, index)
		if not DirAccess.dir_exists_absolute(dir_path):
			continue
		var loaded := _load_dir_with_migrations(dir_path)
		if loaded.ok:
			candidates.append(index)
	return candidates


func list_slots() -> Array[SlotInfo]:
	var result: Array[SlotInfo] = []
	for slot in range(SaveSchema.SLOT_MIN, SaveSchema.SLOT_MAX + 1):
		var info := SlotInfo.new()
		info.slot = slot
		var root := repository.slot_root_path(slot)
		info.exists = DirAccess.dir_exists_absolute(root)
		info.recovery_candidates = get_recovery_candidates(slot)
		info.main_valid = info.recovery_candidates.has(0)
		var metadata_source := ""
		if info.main_valid:
			metadata_source = repository.candidate_path(slot, 0)
		elif info.exists:
			for index in [1, 2]:
				if info.recovery_candidates.has(index):
					metadata_source = repository.candidate_path(slot, index)
					break
		if not metadata_source.is_empty():
			var raw := repository.read_manifest_raw(metadata_source)
			if raw.ok:
				var manifest: Dictionary = raw.manifest
				info.mode = String(manifest.get("mode", ""))
				info.world_seed = String(manifest.get("world_seed", ""))
				info.world_size = String(manifest.get("world_size", ""))
				if SaveSchema.is_int(manifest.get("updated_at_unix")):
					info.updated_at_unix = int(manifest["updated_at_unix"])
				if SaveSchema.is_finite_number(manifest.get("play_time_sec")):
					info.play_time_sec = float(manifest["play_time_sec"])
		result.append(info)
	return result


func _save_once(slot: int, snapshot: Dictionary) -> SaveResult:
	var built := _build_manifest_and_files(slot, snapshot)
	if not built.ok:
		return SaveResult.new(false, built.error as SaveError, slot)
	var manifest: Dictionary = built.manifest
	var state_bytes: PackedByteArray = built.state_bytes
	var chunk_bytes: Dictionary = built.chunk_bytes_by_file
	var stage_error := repository.write_staging_files(slot, manifest, state_bytes, chunk_bytes)
	if stage_error != null:
		return SaveResult.new(false, stage_error, slot)
	var rotate_error := repository.rotate_staging(slot)
	if rotate_error != null:
		return SaveResult.new(false, rotate_error, slot)
	repository.cleanup_corrupt_dirs(slot)
	return SaveResult.new(true, null, slot)


func _build_manifest_and_files(slot: int, snapshot: Dictionary) -> Dictionary:
	if typeof(snapshot) != TYPE_DICTIONARY:
		return _fail("INVALID_SNAPSHOT", "snapshot must be a dictionary")
	var mode_value: Variant = snapshot.get("mode")
	if typeof(mode_value) != TYPE_STRING or not (String(mode_value) in SaveSchema.MODES):
		return _fail("INVALID_SNAPSHOT", "snapshot mode must be 'survival' or 'creative'")
	var seed_value: Variant = snapshot.get("world_seed")
	if typeof(seed_value) != TYPE_STRING or String(seed_value).is_empty() \
		or String(seed_value).length() > 128:
		return _fail("INVALID_SNAPSHOT", "snapshot world_seed must be 1..128 characters")
	var size_key_value: Variant = snapshot.get("world_size")
	if typeof(size_key_value) != TYPE_STRING:
		return _fail("INVALID_SNAPSHOT", "snapshot world_size is invalid")
	var size_key := String(size_key_value)
	var dims := TerrainGenerator.world_dimensions(size_key)
	if dims == Vector2i.ZERO:
		return _fail("INVALID_SNAPSHOT", "unknown snapshot world_size '%s'" % size_key)
	var generator_version := TerrainGenerator.GENERATOR_VERSION
	if snapshot.has("generator_version"):
		if not SaveSchema.is_int(snapshot["generator_version"]) \
			or int(snapshot["generator_version"]) != TerrainGenerator.GENERATOR_VERSION:
			return _fail(
				"GENERATOR_VERSION_MISMATCH",
				"snapshot generator_version does not match supported generator"
			)
	var state_value: Variant = snapshot.get("state")
	var state_error := SaveSchema.validate_state(state_value, repository.known_item_ids)
	if state_error != null:
		return {"ok": false, "error": state_error}
	var state_dict: Dictionary = (state_value as Dictionary).duplicate(true)
	var state_bytes := SaveSchema.encode_json_bytes(state_dict)
	if state_bytes.size() > SaveSchema.MAX_STATE_BYTES:
		return _fail("SIZE_LIMIT", "state.json exceeds 16 MiB")
	var now := int(Time.get_unix_time_from_system())
	var created_at := now
	if snapshot.has("created_at_unix"):
		if not SaveSchema.is_int(snapshot["created_at_unix"]) \
			or int(snapshot["created_at_unix"]) < 0:
			return _fail("INVALID_SNAPSHOT", "invalid created_at_unix")
		created_at = int(snapshot["created_at_unix"])
	else:
		created_at = _existing_created_at(slot, now)
	var updated_at := now
	if snapshot.has("updated_at_unix"):
		if not SaveSchema.is_int(snapshot["updated_at_unix"]) \
			or int(snapshot["updated_at_unix"]) < 0:
			return _fail("INVALID_SNAPSHOT", "invalid updated_at_unix")
		updated_at = int(snapshot["updated_at_unix"])
	var play_time := 0.0
	if snapshot.has("play_time_sec"):
		if not SaveSchema.is_finite_number(snapshot["play_time_sec"]) \
			or float(snapshot["play_time_sec"]) < 0.0:
			return _fail("INVALID_SNAPSHOT", "invalid play_time_sec")
		play_time = float(snapshot["play_time_sec"])
	var chunks_value: Variant = snapshot.get("chunks", {})
	if typeof(chunks_value) != TYPE_DICTIONARY:
		return _fail("INVALID_SNAPSHOT", "snapshot chunks must be a dictionary")
	var chunk_counts := Vector2i(
		ceili(float(dims.x) / ChunkData.CHUNK_SIZE),
		ceili(float(dims.y) / ChunkData.CHUNK_SIZE)
	)
	var chunk_bytes_by_file: Dictionary = {}
	var dirty_entries: Array = []
	var sorted_coords: Array = (chunks_value as Dictionary).keys()
	sorted_coords.sort_custom(func(a: Variant, b: Variant) -> bool:
		var ca: Vector2i = a
		var cb: Vector2i = b
		if ca.x != cb.x:
			return ca.x < cb.x
		return ca.y < cb.y
	)
	for key: Variant in sorted_coords:
		if typeof(key) != TYPE_VECTOR2I:
			return _fail("INVALID_SNAPSHOT", "snapshot chunk key must be Vector2i")
		var coord: Vector2i = key
		if coord.x < 0 or coord.y < 0 or coord.x >= chunk_counts.x or coord.y >= chunk_counts.y:
			return _fail(
				"INVALID_COORDINATES",
				"saved chunk (%d,%d) outside world bounds" % [coord.x, coord.y]
			)
		var chunk_value: Variant = (chunks_value as Dictionary)[key]
		if not (chunk_value is ChunkData):
			return _fail("INVALID_SNAPSHOT", "snapshot chunk must be ChunkData")
		var chunk: ChunkData = chunk_value
		if chunk.tile_x != coord.x or chunk.tile_y != coord.y:
			return _fail(
				"INVALID_SNAPSHOT",
				"chunk coordinates (%d,%d) do not match key (%d,%d)" % [
					chunk.tile_x, chunk.tile_y, coord.x, coord.y,
				]
			)
		var encoded := ChunkCodec.encode(chunk, generator_version)
		if not encoded.ok:
			return encoded
		var chunk_bytes: PackedByteArray = encoded.bytes
		var file_name := "chunks/c_%d_%d.bin" % [coord.x, coord.y]
		chunk_bytes_by_file[file_name] = chunk_bytes
		dirty_entries.append({
			"cx": coord.x,
			"cy": coord.y,
			"file": file_name,
			"sha256": StableHash.sha256_hex(chunk_bytes),
			"size": encoded.size,
		})
	var manifest := {
		"format": SaveSchema.FORMAT,
		"save_version": SaveSchema.SAVE_VERSION,
		"game_version": SaveSchema.GAME_VERSION,
		"generator_version": generator_version,
		"world_seed": String(seed_value),
		"world_size": size_key,
		"world_width": dims.x,
		"world_height": dims.y,
		"mode": String(mode_value),
		"created_at_unix": created_at,
		"updated_at_unix": updated_at,
		"play_time_sec": play_time,
		"state": {
			"file": "state.json",
			"sha256": StableHash.sha256_hex(state_bytes),
			"size": state_bytes.size(),
		},
		"dirty_chunks": dirty_entries,
	}
	var manifest_error := SaveSchema.validate_manifest(manifest, generator_version)
	if manifest_error != null:
		return {"ok": false, "error": manifest_error}
	return {
		"ok": true,
		"manifest": manifest,
		"state_bytes": state_bytes,
		"chunk_bytes_by_file": chunk_bytes_by_file,
	}


func _load_dir_with_migrations(dir_path: String) -> Dictionary:
	var raw := repository.read_manifest_raw(dir_path)
	if not raw.ok:
		return raw
	var manifest: Dictionary = raw.manifest
	var version := int(manifest["save_version"])
	if version > SaveSchema.SAVE_VERSION:
		return _fail(
			"NEWER_VERSION",
			"save_version %d is newer than supported version %d" % [
				version, SaveSchema.SAVE_VERSION,
			]
		)
	if version < SaveSchema.MIN_SUPPORTED_VERSION:
		return _fail(
			"UNSUPPORTED_VERSION",
			"save_version %d is older than the minimum supported version %d" % [
				version, SaveSchema.MIN_SUPPORTED_VERSION,
			]
		)
	if version == SaveSchema.SAVE_VERSION:
		var loaded := repository.load_validated(dir_path, {}, TerrainGenerator.GENERATOR_VERSION)
		if loaded.ok:
			loaded["migrated"] = false
		return loaded
	var migrated := _migrate_manifest(manifest, version)
	if not migrated.ok:
		return migrated
	var loaded := repository.load_validated(
		dir_path, migrated.manifest, TerrainGenerator.GENERATOR_VERSION
	)
	if not loaded.ok:
		loaded["migration_failed"] = true
		return loaded
	loaded["migrated"] = true
	return loaded


func _migrate_manifest(source: Dictionary, from_version: int) -> Dictionary:
	var manifest: Dictionary = source.duplicate(true)
	var version := from_version
	var steps := 0
	while version < SaveSchema.SAVE_VERSION:
		steps += 1
		if steps > 64:
			return _fail("MIGRATION_FAILED", "migration step limit exceeded")
		match version:
			0:
				# v0 legacy manifest omitted the format marker and used save_version 0.
				manifest["format"] = SaveSchema.FORMAT
				manifest["save_version"] = 1
				version = 1
			_:
				return _fail(
					"MIGRATION_FAILED",
					"no migration path from save_version %d" % version
				)
	return {"ok": true, "manifest": manifest}


func _build_snapshot(loaded: Dictionary) -> Dictionary:
	var manifest: Dictionary = loaded.manifest
	var state: Dictionary = (loaded.state as Dictionary).duplicate(true)
	var player: Variant = state.get("player")
	if typeof(player) == TYPE_DICTIONARY:
		(player as Dictionary)["velocity"] = {"x": 0.0, "y": 0.0}
	var chunks: Dictionary = {}
	var loaded_chunks: Dictionary = loaded.chunks
	for coord: Variant in loaded_chunks:
		chunks[coord] = (loaded_chunks[coord] as ChunkData).clone()
	return {
		"mode": String(manifest["mode"]),
		"world_seed": String(manifest["world_seed"]),
		"world_size": String(manifest["world_size"]),
		"world_width": int(manifest["world_width"]),
		"world_height": int(manifest["world_height"]),
		"generator_version": int(manifest["generator_version"]),
		"created_at_unix": int(manifest["created_at_unix"]),
		"updated_at_unix": int(manifest["updated_at_unix"]),
		"play_time_sec": float(manifest["play_time_sec"]),
		"state": state,
		"chunks": chunks,
	}


func _existing_created_at(slot: int, fallback: int) -> int:
	var raw := repository.read_manifest_raw(repository.candidate_path(slot, 0))
	if raw.ok:
		var manifest: Dictionary = raw.manifest
		if SaveSchema.is_int(manifest.get("created_at_unix")) \
			and int(manifest["created_at_unix"]) >= 0:
			return int(manifest["created_at_unix"])
	return fallback


func _attach_recovery(slot: int, result: LoadResult) -> LoadResult:
	result.recovery_candidates = get_recovery_candidates(slot)
	result.recovery_available = not result.recovery_candidates.is_empty()
	return result


func _emit_finished(slot: int, ok: bool) -> void:
	save_finished.emit(slot, ok)
	if is_inside_tree():
		var events := get_node_or_null("/root/GameEvents")
		if events != null:
			events.save_finished.emit(slot, ok)


static func _fail(code: String, message: String) -> Dictionary:
	return {"ok": false, "error": SaveError.new(code, message)}
