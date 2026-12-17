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
	t.eq(db.tiles.size(), 42)
	t.eq(db.walls.size(), 4)
	t.eq(db.items.size(), 141)
	t.eq(db.recipes.size(), 99)
	t.eq(db.statuses.size(), 15)
	t.eq(db.skills.size(), 18)
	t.eq(db.biomes.size(), 5)
	t.eq(db.weather.size(), 10)
	t.eq(db.enemies.size(), 20)
	t.eq(db.bosses.size(), 5)
	t.eq(db.loot_tables.size(), 25)
	t.eq(db.npcs.size(), 6)
	t.eq(db.quests.size(), 17)
	t.eq(db.crops.size(), 4)
	t.eq(db.fish_tables.size(), 4)
	t.eq(db.validate_1_0_minimums().size(), 0, "1.0 content minimums met: %s" % ", ".join(db.validate_1_0_minimums()))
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
	t.eq(db.validate_item(item), "placeable category requires placeable_data")
	item.placeable_data = {"tile_id": &"tile.torch", "wall_id": &""}
	t.eq(db.validate_item(item), "", "placeable_data with tile_id valid")
	item.placeable_data = {"tile_id": &"tile.torch", "wall_id": &"wall.stone"}
	t.ne(db.validate_item(item), "", "placeable_data with both tile_id and wall_id rejected")
	item.placeable_data = {"tile_id": &"tile.torch"}
	item.max_stack = 0
	t.ne(db.validate_item(item), "")
	item.max_stack = 201
	t.ne(db.validate_item(item), "")
	item.max_stack = 100
	t.ne(db.validate_item(item), "schema allows only 1 or 200")
	item.max_stack = 1
	t.eq(db.validate_item(item), "")
	t.ne(db.validate_item(TileDef.new()), "")
	# Category payload validation
	var sword := _valid_item()
	sword.category = "weapon"
	sword.max_stack = 1
	t.ne(db.validate_item(sword), "weapon requires weapon_data")
	sword.weapon_data = {
		"discipline": "vanguard", "damage": 10, "damage_type": "physical",
		"attack_kind": "melee_arc", "windup_sec": 0.1, "active_sec": 0.1,
		"recovery_sec": 0.1, "resource": "stamina", "resource_cost": 5.0,
	}
	t.eq(db.validate_item(sword), "")
	sword.tool_data = {"tool_kind": "pickaxe", "tier": 0, "use_stamina": 1.0, "use_time_sec": 0.2}
	t.ne(db.validate_item(sword), "non-tool must not define tool_data")
	var qitem := _valid_item()
	qitem.category = "quest"
	qitem.sellable = true
	t.ne(db.validate_item(qitem), "quest item must not be sellable")
	db.free()


func test_phase4_validators_reject_invalid_data(t) -> void:
	var db = load("res://core/content_db.gd").new()
	var rec := RecipeDef.new()
	rec.id = &"recipe.bad"
	rec.schema_version = 1
	rec.name_key = "recipe.bad.name"
	rec.station_id = &"station.hand"
	rec.category = "misc"
	rec.inputs = [{"item_id": &"item.a", "count": 1}, {"item_id": &"item.a", "count": 2}]
	rec.outputs = [{"item_id": &"item.b", "count": 1}]
	t.ne(db.validate_recipe(rec), "duplicate recipe input rejected")

	var st := StatusEffectDef.new()
	st.id = &"status.bad"
	st.schema_version = 1
	st.name_key = "status.bad.name"
	st.description_key = "status.bad.desc"
	st.duration_default_sec = 5.0
	st.stack_rule = "invalid_rule"
	t.ne(db.validate_status(st), "invalid stack_rule rejected")

	var sk := SkillDef.new()
	sk.id = &"skill.bad"
	sk.schema_version = 1
	sk.name_key = "skill.bad.name"
	sk.description_key = "skill.bad.desc"
	sk.discipline = "vanguard"
	sk.tier = 1
	sk.node_index = 0
	sk.max_rank = 3
	sk.kind = "passive"
	sk.cooldown_sec = -1.0
	t.ne(db.validate_skill(sk), "negative skill cooldown rejected")

	var lt := LootTableDef.new()
	lt.id = &"loot.bad"
	lt.schema_version = 1
	lt.rolls_min = 1
	lt.rolls_max = 1
	lt.entries = [{"item_id": &"item.a", "weight": 10.0, "min_count": 3, "max_count": 1, "chance": 1.0}]
	t.ne(db.validate_loot_table(lt), "max_count < min_count rejected")

	var en := EnemyDef.new()
	en.id = &"enemy.bad"
	en.schema_version = 1
	en.name_key = "enemy.bad.name"
	en.threat_tier = 1
	en.max_hp = 10
	en.move_speed = 20.0
	en.hurtbox = Vector2(10, 10)
	en.behavior_id = &"unknown_ai"
	en.spawn_weight = 1.0
	en.max_alive = 2
	en.attacks = [{"damage": 5, "damage_type": "physical", "windup_sec": 0.2, "active_sec": 0.1, "recovery_sec": 0.1, "cooldown_sec": 0.5, "range": 10.0, "knockback": 10.0}]
	t.ne(db.validate_enemy(en), "unknown behavior_id rejected")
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
