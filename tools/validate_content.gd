extends SceneTree
## Standalone content validation (docs/TEST_PLAN.md §3.3).
## Run from the repo root:
##   godot --headless --path game --script <abs>/tools/validate_content.gd


func _initialize() -> void:
	var db = load("res://core/content_db.gd").new()
	var errors: PackedStringArray = db.load_all("res://data")
	var min_errors: PackedStringArray = db.validate_1_0_minimums()
	var asset_loc_errors: PackedStringArray = db.validate_assets_and_localization("res://assets")
	print("Content validation: tiles=%d walls=%d items=%d recipes=%d statuses=%d skills=%d biomes=%d weather=%d enemies=%d bosses=%d loot=%d npcs=%d quests=%d crops=%d fish_tables=%d errors=%d min_errors=%d asset_loc_errors=%d" % [
		db.tiles.size(),
		db.walls.size(),
		db.items.size(),
		db.recipes.size(),
		db.statuses.size(),
		db.skills.size(),
		db.biomes.size(),
		db.weather.size(),
		db.enemies.size(),
		db.bosses.size(),
		db.loot_tables.size(),
		db.npcs.size(),
		db.quests.size(),
		db.crops.size(),
		db.fish_tables.size(),
		errors.size(),
		min_errors.size(),
		asset_loc_errors.size(),
	])
	for message: String in errors:
		printerr("INVALID: " + message)
	for message: String in min_errors:
		printerr("MINIMUM_UNMET: " + message)
	for message: String in asset_loc_errors:
		printerr("ASSET_LOC_INVALID: " + message)
	var failed: bool = not errors.is_empty() or not min_errors.is_empty() or not asset_loc_errors.is_empty() or db.tiles.is_empty() or db.items.is_empty()
	if failed:
		printerr("Content validation FAILED")
	else:
		print("1.0 content minimums: PASSED")
	db.free()
	quit(1 if failed else 0)
