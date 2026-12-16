extends SceneTree
## Standalone content validation (docs/TEST_PLAN.md §3.3, Phase 2 scope).
## Run from the repo root:
##   godot --headless --path game --script <abs>/tools/validate_content.gd
## Phase 2 validates the schema subset implemented in ContentDB and reports the
## 1.0 content minimum as not yet met (full counts are a Phase 5/7 gate).


func _initialize() -> void:
	var db = load("res://core/content_db.gd").new()
	var errors: PackedStringArray = db.load_all("res://data")
	var tile_count: int = db.tiles.size()
	var item_count: int = db.items.size()
	print("Content validation: tiles=%d items=%d recipes=%d statuses=%d skills=%d enemies=%d loot=%d errors=%d" % [
		tile_count,
		item_count,
		db.recipes.size(),
		db.statuses.size(),
		db.skills.size(),
		db.enemies.size(),
		db.loot_tables.size(),
		errors.size(),
	])
	for message: String in errors:
		printerr("INVALID: " + message)
	print("1.0 content minimum: NOT YET MET (Phase 4 subset only; full content is a Phase 5/7 gate)")
	var failed := not errors.is_empty() or tile_count == 0 or item_count == 0
	if failed:
		printerr("Content validation FAILED")
	db.free()
	quit(1 if failed else 0)
