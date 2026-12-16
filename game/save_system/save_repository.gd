class_name SaveRepository
extends RefCounted
## Disk layout, bounded reads, staging validation, atomic rotation, and backups
## (docs/SAVE_FORMAT.md §2–§7). No JSON/object deserialization beyond explicit
## bounded fields.

const MAIN_DIR := "main"
const BACKUP_1_DIR := "backup_1"
const BACKUP_2_DIR := "backup_2"
const STAGING_DIR := "staging"
const MANIFEST_FILE := "manifest.json"
const STATE_FILE := "state.json"
const CORRUPT_PREFIX := "corrupt_"

var base_dir: String = "user://saves"
var known_tile_ids: Dictionary = {}
var known_wall_ids: Dictionary = {}
var known_item_ids: Dictionary = {}


func _init(p_base_dir: String = "user://saves") -> void:
	base_dir = p_base_dir


func slot_root_path(slot: int) -> String:
	return _abs(base_dir).path_join("slot_%d" % slot)


func candidate_path(slot: int, backup_index: int) -> String:
	var dir_name := MAIN_DIR
	if backup_index == 1:
		dir_name = BACKUP_1_DIR
	elif backup_index == 2:
		dir_name = BACKUP_2_DIR
	return slot_root_path(slot).path_join(dir_name)


func staging_path(slot: int) -> String:
	return slot_root_path(slot).path_join(STAGING_DIR)


func read_manifest_raw(dir_path: String) -> Dictionary:
	var manifest_path := dir_path.path_join(MANIFEST_FILE)
	var read_result := read_file_bounded(manifest_path, SaveSchema.MAX_MANIFEST_BYTES)
	if not read_result.ok:
		return read_result
	var bytes: PackedByteArray = read_result.bytes
	var json := JSON.new()
	var parse_error := json.parse(bytes.get_string_from_utf8())
	if parse_error != OK:
		return _fail(
			"INVALID_JSON",
			"manifest.json is not valid JSON: %s" % json.get_error_message(),
			manifest_path
		)
	if typeof(json.data) != TYPE_DICTIONARY:
		return _fail("INVALID_MANIFEST", "manifest.json root must be an object", manifest_path)
	var manifest: Dictionary = json.data
	if not SaveSchema.is_int(manifest.get("save_version")):
		return _fail("INVALID_MANIFEST", "manifest.json missing integer save_version", manifest_path)
	return {"ok": true, "manifest": manifest, "bytes": bytes}


## Validates a save directory fully before any state is returned/applied.
## `manifest_override` is used for migrated manifests read from the same files.
func load_validated(
	dir_path: String,
	manifest_override: Dictionary = {},
	expected_generator_version: int = TerrainGenerator.GENERATOR_VERSION
) -> Dictionary:
	var manifest: Dictionary
	if manifest_override.is_empty():
		var raw_result := read_manifest_raw(dir_path)
		if not raw_result.ok:
			return raw_result
		manifest = raw_result.manifest
	else:
		manifest = manifest_override
	var manifest_error := SaveSchema.validate_manifest(manifest, expected_generator_version)
	if manifest_error != null:
		manifest_error.path = dir_path.path_join(MANIFEST_FILE)
		return {"ok": false, "error": manifest_error}
	var state_result := _load_state_file(dir_path, manifest)
	if not state_result.ok:
		return state_result
	var chunks_result := _load_chunk_files(dir_path, manifest)
	if not chunks_result.ok:
		return chunks_result
	return {
		"ok": true,
		"manifest": manifest,
		"state": state_result.state,
		"state_bytes": state_result.bytes,
		"chunks": chunks_result.chunks,
		"chunk_bytes_by_file": chunks_result.chunk_bytes_by_file,
	}


## Writes state, chunks, then manifest into a fresh staging directory, validates
## the staged save, and removes staging on any failure. main/backups untouched.
func write_staging_files(
	slot: int,
	manifest: Dictionary,
	state_bytes: PackedByteArray,
	chunk_bytes_by_file: Dictionary
) -> SaveError:
	var staging := staging_path(slot)
	if not _remove_dir_recursive(staging):
		return _error("IO_ERROR", "cannot clear stale staging directory", staging)
	if not _ensure_dir(staging) or not _ensure_dir(staging.path_join("chunks")):
		_remove_dir_recursive(staging)
		return _error("IO_ERROR", "cannot create staging directory", staging)
	if not _write_file(staging.path_join(STATE_FILE), state_bytes):
		_remove_dir_recursive(staging)
		return _error("IO_ERROR", "failed to write state.json", staging.path_join(STATE_FILE))
	for relative: Variant in chunk_bytes_by_file:
		var relative_path := String(relative)
		if not _is_chunk_filename(relative_path):
			_remove_dir_recursive(staging)
			return _error("INVALID_ARGUMENT", "invalid chunk staging path '%s'" % relative_path)
		var chunk_bytes: PackedByteArray = chunk_bytes_by_file[relative]
		var target := staging.path_join(relative_path)
		if not _write_file(target, chunk_bytes):
			_remove_dir_recursive(staging)
			return _error("IO_ERROR", "failed to write %s" % relative_path, target)
	var manifest_bytes := SaveSchema.encode_json_bytes(manifest)
	if not _write_file(staging.path_join(MANIFEST_FILE), manifest_bytes):
		_remove_dir_recursive(staging)
		return _error("IO_ERROR", "failed to write manifest.json", staging.path_join(MANIFEST_FILE))
	var validation := load_validated(staging, {}, TerrainGenerator.GENERATOR_VERSION)
	if not validation.ok:
		_remove_dir_recursive(staging)
		return validation.error as SaveError
	return null


## Atomic rotation per docs/SAVE_FORMAT.md §6. Staging must already be validated.
func rotate_staging(slot: int) -> SaveError:
	var root := slot_root_path(slot)
	var staging := root.path_join(STAGING_DIR)
	var main := root.path_join(MAIN_DIR)
	var backup_1 := root.path_join(BACKUP_1_DIR)
	var backup_2 := root.path_join(BACKUP_2_DIR)
	if not DirAccess.dir_exists_absolute(staging):
		return _error("IO_ERROR", "staging directory missing before rotation", staging)
	if DirAccess.dir_exists_absolute(backup_2):
		if not _remove_dir_recursive(backup_2):
			return _error("IO_ERROR", "failed to remove backup_2", backup_2)
	if DirAccess.dir_exists_absolute(backup_1):
		if DirAccess.rename_absolute(backup_1, backup_2) != OK:
			return _error("IO_ERROR", "failed to rotate backup_1 to backup_2", backup_1)
	if DirAccess.dir_exists_absolute(main):
		if DirAccess.rename_absolute(main, backup_1) != OK:
			return _error("IO_ERROR", "failed to rotate main to backup_1", main)
	if DirAccess.rename_absolute(staging, main) != OK:
		return _error("IO_ERROR", "failed to commit staging to main", staging)
	return null


## Moves a faulty main aside to corrupt_<unix>/ kept until a later successful save.
func move_main_to_corrupt(slot: int) -> String:
	var root := slot_root_path(slot)
	var main := root.path_join(MAIN_DIR)
	if not DirAccess.dir_exists_absolute(main):
		return ""
	var stamp := int(Time.get_unix_time_from_system())
	var name := "%s%d" % [CORRUPT_PREFIX, stamp]
	var target := root.path_join(name)
	var suffix := 1
	while DirAccess.dir_exists_absolute(target):
		name = "%s%d_%d" % [CORRUPT_PREFIX, stamp, suffix]
		target = root.path_join(name)
		suffix += 1
	if DirAccess.rename_absolute(main, target) != OK:
		return ""
	return target


func cleanup_corrupt_dirs(slot: int) -> void:
	var root := slot_root_path(slot)
	if not DirAccess.dir_exists_absolute(root):
		return
	var dir := DirAccess.open(root)
	if dir == null:
		return
	for dname: String in dir.get_directories():
		if dname.begins_with(CORRUPT_PREFIX):
			_remove_dir_recursive(root.path_join(dname))


func delete_slot(slot: int) -> bool:
	var root := slot_root_path(slot)
	if not DirAccess.dir_exists_absolute(root):
		return true
	return _remove_dir_recursive(root)


func discard_staging(slot: int) -> bool:
	return _remove_dir_recursive(staging_path(slot))


func read_file_bounded(abs_path: String, max_bytes: int) -> Dictionary:
	if not FileAccess.file_exists(abs_path):
		return _fail("NOT_FOUND", "file not found", abs_path)
	var file := FileAccess.open(abs_path, FileAccess.READ)
	if file == null:
		return _fail("IO_ERROR", "cannot open file", abs_path)
	var length := file.get_length()
	if length < 0:
		file.close()
		return _fail("IO_ERROR", "cannot read file length", abs_path)
	if length > max_bytes:
		file.close()
		return _fail("SIZE_LIMIT", "file exceeds %d bytes" % max_bytes, abs_path)
	var bytes := file.get_buffer(length)
	file.close()
	if bytes.size() != length:
		return _fail("TRUNCATED", "short read", abs_path)
	return {"ok": true, "bytes": bytes}


func _load_state_file(dir_path: String, manifest: Dictionary) -> Dictionary:
	var state_meta: Dictionary = manifest["state"]
	var state_path := dir_path.path_join(STATE_FILE)
	var read_result := read_file_bounded(state_path, SaveSchema.MAX_STATE_BYTES)
	if not read_result.ok:
		return read_result
	var bytes: PackedByteArray = read_result.bytes
	if bytes.size() != int(state_meta["size"]):
		return _fail(
			"SIZE_MISMATCH",
			"state.json size %d != manifest size %d" % [bytes.size(), int(state_meta["size"])],
			state_path
		)
	if StableHash.sha256_hex(bytes) != String(state_meta["sha256"]):
		return _fail("CHECKSUM_MISMATCH", "state.json sha256 mismatch", state_path)
	var json := JSON.new()
	var parse_error := json.parse(bytes.get_string_from_utf8())
	if parse_error != OK:
		return _fail(
			"INVALID_JSON",
			"state.json is not valid JSON: %s" % json.get_error_message(),
			state_path
		)
	var state_error := SaveSchema.validate_state(json.data, known_item_ids)
	if state_error != null:
		state_error.path = state_path
		return {"ok": false, "error": state_error}
	return {"ok": true, "state": json.data, "bytes": bytes}


func _load_chunk_files(dir_path: String, manifest: Dictionary) -> Dictionary:
	var chunks: Dictionary = {}
	var chunk_bytes_by_file: Dictionary = {}
	var manifest_gen := int(manifest["generator_version"])
	for entry: Variant in manifest["dirty_chunks"]:
		var chunk_meta: Dictionary = entry
		var cx := int(chunk_meta["cx"])
		var cy := int(chunk_meta["cy"])
		var relative: String = String(chunk_meta["file"])
		var chunk_path := dir_path.path_join(relative)
		var read_result := read_file_bounded(chunk_path, SaveSchema.MAX_CHUNK_BYTES)
		if not read_result.ok:
			return read_result
		var bytes: PackedByteArray = read_result.bytes
		if bytes.size() != int(chunk_meta["size"]):
			return _fail(
				"SIZE_MISMATCH",
				"chunk file size %d != manifest size %d" % [bytes.size(), int(chunk_meta["size"])],
				chunk_path
			)
		if StableHash.sha256_hex(bytes) != String(chunk_meta["sha256"]):
			return _fail("CHECKSUM_MISMATCH", "chunk file sha256 mismatch", chunk_path)
		var decoded := ChunkCodec.decode(bytes, known_tile_ids, known_wall_ids)
		if not decoded.ok:
			var decode_error: SaveError = decoded.error
			decode_error.path = chunk_path
			return {"ok": false, "error": decode_error}
		var chunk: ChunkData = decoded.chunk
		if chunk.tile_x != cx or chunk.tile_y != cy:
			return _fail(
				"INVALID_COORDINATES",
				"chunk header coords (%d,%d) != manifest (%d,%d)" % [chunk.tile_x, chunk.tile_y, cx, cy],
				chunk_path
			)
		if chunk.generator_version != manifest_gen:
			return _fail(
				"GENERATOR_VERSION_MISMATCH",
				"chunk generator_version does not match manifest",
				chunk_path
			)
		var coord := Vector2i(cx, cy)
		if chunks.has(coord):
			return _fail("DUPLICATE_CHUNK", "duplicate chunk (%d,%d)" % [cx, cy], chunk_path)
		chunks[coord] = chunk
		chunk_bytes_by_file[relative] = bytes
	return {"ok": true, "chunks": chunks, "chunk_bytes_by_file": chunk_bytes_by_file}


func _write_file(abs_path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(abs_path, FileAccess.WRITE)
	if file == null:
		return false
	if bytes.size() > 0:
		file.store_buffer(bytes)
	file.flush()
	var write_error := file.get_error()
	file.close()
	return write_error == OK


func _ensure_dir(abs_path: String) -> bool:
	if DirAccess.dir_exists_absolute(abs_path):
		return true
	return DirAccess.make_dir_recursive_absolute(abs_path) == OK


func _remove_dir_recursive(abs_path: String) -> bool:
	if not DirAccess.dir_exists_absolute(abs_path):
		return true
	var dir := DirAccess.open(abs_path)
	if dir == null:
		return false
	dir.list_dir_begin()
	var entry := dir.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var child := abs_path.path_join(entry)
			if dir.current_is_dir():
				_remove_dir_recursive(child)
			else:
				DirAccess.remove_absolute(child)
		entry = dir.get_next()
	dir.list_dir_end()
	return DirAccess.remove_absolute(abs_path) == OK


static func _is_chunk_filename(relative_path: String) -> bool:
	if not relative_path.begins_with("chunks/") or not relative_path.ends_with(".bin"):
		return false
	var file_name := relative_path.get_file()
	if not file_name.begins_with("c_"):
		return false
	var core := file_name.substr(2, file_name.length() - 6)
	var parts := core.split("_")
	if parts.size() != 2:
		return false
	for part: String in parts:
		if part.is_empty():
			return false
		var start := 1 if part.begins_with("-") else 0
		if part.length() <= start:
			return false
		for i in range(start, part.length()):
			var code := part.unicode_at(i)
			if code < 48 or code > 57:
				return false
	return true


static func _abs(path: String) -> String:
	if path.begins_with("user://") or path.begins_with("res://"):
		return ProjectSettings.globalize_path(path)
	return path


static func _fail(code: String, message: String, path: String = "") -> Dictionary:
	return {"ok": false, "error": SaveError.new(code, message, path)}


static func _error(code: String, message: String, path: String = "") -> SaveError:
	return SaveError.new(code, message, path)
