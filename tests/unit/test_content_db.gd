extends RefCounted


func _valid_tile() -> TileDef:
	var tile := TileDef.new()
	tile.id = &"tile.test"
	tile.schema_version = TileDef.SCHEMA_VERSION
	tile.name_key = "tile.test.name"
	tile.kind = "block"
	tile.solid = true
	tile.hardness = 1.0
	tile.required_tool = "pickaxe"
	tile.required_tier = 0
	tile.atlas_ref = &"tileset.placeholder"
	return tile


func _valid_item() -> ItemDef:
	var item := ItemDef.new()
	item.id = &"item.test"
	item.schema_version = ItemDef.SCHEMA_VERSION
	item.name_key = "item.test.name"
	item.description_key = "item.test.description"
	item.category = "material"
	item.max_stack = 200
	return item


func _repo_path(relative: String) -> String:
	return ProjectSettings.globalize_path("res://").path_join("..").simplify_path().path_join(relative)


func test_loads_project_data(t) -> void:
	var db = load("res://core/content_db.gd").new()
	var errors: PackedStringArray = db.load_all("res://data")
	t.eq(errors.size(), 0, "no data errors: %s" % ", ".join(errors))
	t.eq(db.is_valid(), true)
	t.eq(db.tiles.size(), 11)
	t.eq(db.items.size(), 8)
	var stone: TileDef = db.get_tile(&"tile.stone")
	t.check(stone != null, "tile.stone registered")
	t.eq(stone.solid, true)
	t.eq(stone.required_tool, "pickaxe")
	t.eq(db.get_tile(&"tile.wood").required_tool, "axe")
	var solids: Dictionary = db.tile_solids()
	t.eq(solids.get(&"air"), false)
	t.eq(solids.get(&"tile.stone"), true)
	var dirt_block: ItemDef = db.get_item(&"item.dirt_block")
	t.check(dirt_block != null, "item.dirt_block registered")
	t.eq(dirt_block.category, "material")
	t.eq(db.get_item(&"item.missing"), null)
	var dirt: TileDef = db.get_tile(&"tile.dirt")
	t.eq(dirt.drops.size(), 1)
	t.eq(StringName(dirt.drops[0]["item_id"]), &"item.dirt_block")
	t.eq(dirt.place_item_id, &"item.dirt_block")
	t.check(db.get_tile(&"tile.worldwall").tags.has("unbreakable"), "worldwall unbreakable")
	t.check(db.get_tile(&"tile.worldstone").tags.has("unbreakable"), "worldstone unbreakable")
	t.eq(db.get_tile(&"tile.basalt").required_tier, 1)
	t.eq(db.get_tile(&"tile.gloam_rock").required_tier, 2)
	t.eq(db.get_tile(&"tile.wood").required_tool, "axe")
	db.free()


func test_tile_validation_rules(t) -> void:
	var db = load("res://core/content_db.gd").new()
	var tile := _valid_tile()
	t.eq(db.validate_tile(tile), "")
	tile.id = &"tile.Bad"
	t.ne(db.validate_tile(tile), "")
	tile.id = &"wall.not_a_tile"
	t.ne(db.validate_tile(tile), "")
	tile.id = &"tile.test"
	tile.schema_version = 99
	t.ne(db.validate_tile(tile), "")
	tile.schema_version = TileDef.SCHEMA_VERSION
	tile.name_key = ""
	t.ne(db.validate_tile(tile), "")
	tile.name_key = "tile.test.name"
	tile.kind = "lava"
	t.ne(db.validate_tile(tile), "")
	tile.kind = "platform"
	tile.hardness = 0.0
	t.ne(db.validate_tile(tile), "")
	tile.hardness = 1.0
	tile.required_tool = "spoon"
	t.ne(db.validate_tile(tile), "")
	tile.required_tool = "none"
	tile.required_tier = 5
	t.ne(db.validate_tile(tile), "")
	tile.required_tier = 4
	tile.atlas_ref = &""
	t.ne(db.validate_tile(tile), "")
	tile.atlas_ref = &"tileset.placeholder"
	t.eq(db.validate_tile(tile), "")
	t.ne(db.validate_tile(ItemDef.new()), "")
	db.free()


func test_item_validation_rules(t) -> void:
	var db = load("res://core/content_db.gd").new()
	var item := _valid_item()
	t.eq(db.validate_item(item), "")
	item.id = &"item.Bad"
	t.ne(db.validate_item(item), "")
	item.id = &"item.test"
	item.schema_version = 2
	t.ne(db.validate_item(item), "")
	item.schema_version = ItemDef.SCHEMA_VERSION
	item.name_key = ""
	t.ne(db.validate_item(item), "")
	item.name_key = "item.test.name"
	item.description_key = ""
	t.ne(db.validate_item(item), "")
	item.description_key = "item.test.description"
	item.category = "bogus"
	t.ne(db.validate_item(item), "")
	item.category = "placeable"
	item.max_stack = 0
	t.ne(db.validate_item(item), "")
	item.max_stack = 201
	t.ne(db.validate_item(item), "")
	item.max_stack = 100
	t.ne(db.validate_item(item), "schema allows only 1 or 200")
	item.max_stack = 1
	t.eq(db.validate_item(item), "")
	t.ne(db.validate_item(TileDef.new()), "")
	db.free()


func test_fixture_duplicate_and_invalid(t) -> void:
	var db = load("res://core/content_db.gd").new()
	var dup_errors: PackedStringArray = db.load_all(_repo_path("tests/fixtures/content/duplicate"))
	t.eq(dup_errors.size(), 1, "one duplicate error: %s" % ", ".join(dup_errors))
	t.check(dup_errors[0].contains("duplicate tile id 'tile.dup'"), "duplicate message: %s" % dup_errors[0])
	t.eq(db.is_valid(), false)
	var invalid_errors: PackedStringArray = db.load_all(_repo_path("tests/fixtures/content/invalid"))
	t.eq(invalid_errors.size(), 2, "two invalid errors: %s" % ", ".join(invalid_errors))
	t.check(invalid_errors[0].contains("tile_invalid.tres"), "tile error names file")
	t.check(invalid_errors[1].contains("item_invalid.tres"), "item error names file")
	var missing_errors: PackedStringArray = db.load_all(_repo_path("tests/fixtures/content/does_not_exist"))
	t.check(missing_errors.size() >= 1, "missing dir reported")
	db.free()


func test_omitted_required_fields_fail_validation(t) -> void:
	var db = load("res://core/content_db.gd").new()
	# Fresh resources have only invalid sentinel defaults, so every required field is missing.
	t.ne(db.validate_tile(TileDef.new()), "")
	t.ne(db.validate_item(ItemDef.new()), "")
	t.eq(db.validate_tile(_valid_tile()), "")
	var tile := _valid_tile()
	tile.schema_version = 0
	t.ne(db.validate_tile(tile), "missing schema_version caught")
	tile = _valid_tile()
	tile.kind = ""
	t.ne(db.validate_tile(tile), "missing kind caught")
	tile = _valid_tile()
	tile.hardness = 0.0
	t.ne(db.validate_tile(tile), "missing hardness caught")
	tile = _valid_tile()
	tile.required_tool = ""
	t.ne(db.validate_tile(tile), "missing required_tool caught")
	tile = _valid_tile()
	tile.required_tier = -1
	t.ne(db.validate_tile(tile), "missing required_tier caught")
	var missing_errors: PackedStringArray = db.load_all(_repo_path("tests/fixtures/content/missing_keys"))
	t.eq(missing_errors.size(), 2, "two omitted-field errors: %s" % ", ".join(missing_errors))
	t.check(missing_errors[0].contains("tile_missing.tres"), "tile missing-key error names file")
	t.check(missing_errors[1].contains("item_missing.tres"), "item missing-key error names file")
	t.eq(db.is_valid(), false)
	db.free()
