extends SceneTree
## Deterministic generator for the Phase 5 1.0 content dataset (docs/DATA_SCHEMAS.md).
## Run from the repo root:
##   godot --headless --path game --script <abs>/tools/generate_phase5_content.gd
## Existing authored definitions are not overwritten unless listed in `items_with_tags`.

const TILE_SCRIPT := "res://world/tile_def.gd"
const WALL_SCRIPT := "res://world/wall_def.gd"
const ITEM_SCRIPT := "res://items/item_def.gd"
const RECIPE_SCRIPT := "res://crafting/recipe_def.gd"
const STATUS_SCRIPT := "res://combat/status_effect_def.gd"
const SKILL_SCRIPT := "res://player/skill_def.gd"
const ENEMY_SCRIPT := "res://enemies/enemy_def.gd"
const LOOT_SCRIPT := "res://enemies/loot_table_def.gd"
const BOSS_SCRIPT := "res://enemies/boss_def.gd"
const BIOME_SCRIPT := "res://world/biome_def.gd"
const WEATHER_SCRIPT := "res://world/weather_def.gd"
const NPC_SCRIPT := "res://npc/npc_def.gd"
const QUEST_SCRIPT := "res://quests/quest_def.gd"
const CROP_SCRIPT := "res://world/crop_def.gd"
const FISH_SCRIPT := "res://world/fish_table_def.gd"
const TELEGRAPH_SCRIPT := "res://combat/telegraph_def.gd"

var _saved := 0


func _arr_str(items: Array) -> Array[String]:
	var out: Array[String] = []
	for item: Variant in items:
		out.append(str(item))
	return out


func _arr_dict(items: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for item: Variant in items:
		out.append(item as Dictionary)
	return out


func _set_tags(res: Resource, arr: Array) -> void:
	res.set("tags", _arr_str(arr))


func _initialize() -> void:
	_gen_tiles()
	_gen_items()
	_gen_walls()
	_gen_statuses()
	_gen_skills()
	_gen_loot_and_enemies()
	_gen_telegraphs()
	_gen_bosses()
	_gen_biomes_weather_fish()
	_gen_crops_seeds()
	_gen_npcs_quests()
	_gen_recipes()
	print("generate_phase5_content: %d resources saved" % _saved)
	quit(0)


func _save(res: Resource, domain: String, id: String) -> void:
	var dir := "res://data/%s" % domain
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var path := "%s/%s.tres" % [dir, id.replace(".", "_")]
	var err := ResourceSaver.save(res, path)
	if err != OK:
		printerr("save failed %s: %d" % [path, err])
		quit(1)
		return
	_saved += 1


func _drops(item_id: String, min_count: int = 1, max_count: int = 1) -> Array[Dictionary]:
	return [{"item_id": StringName(item_id), "min_count": min_count, "max_count": max_count, "chance": 1.0}]


# --- Tiles -------------------------------------------------------------------

func _gen_tiles() -> void:
	var script: Script = load(TILE_SCRIPT)
	var specs: Array[Dictionary] = [
		{"id": "tile.bed", "kind": "furniture", "hardness": 0.4, "tool": "hammer", "action": &"sleep", "tags": ["bed", "furniture"]},
		{"id": "tile.chest", "kind": "furniture", "hardness": 0.5, "tool": "hammer", "action": &"open_chest", "tags": ["chest", "container", "furniture"]},
		{"id": "tile.door", "kind": "door", "hardness": 0.5, "tool": "hammer", "action": &"open_door", "tags": ["door", "furniture"]},
		{"id": "tile.chair", "kind": "furniture", "hardness": 0.3, "tool": "hammer", "tags": ["chair", "furniture"]},
		{"id": "tile.table", "kind": "furniture", "hardness": 0.4, "tool": "hammer", "tags": ["table", "furniture"]},
		{"id": "tile.torch", "kind": "decor", "hardness": 0.2, "tool": "none", "light": 10, "tags": ["light", "torch"]},
		{"id": "tile.lantern", "kind": "furniture", "hardness": 0.3, "tool": "hammer", "light": 12, "tags": ["light", "lantern"]},
		{"id": "tile.wood_platform", "kind": "platform", "hardness": 0.3, "tool": "hammer", "collision": "one_way", "tags": ["platform"]},
		{"id": "tile.wood_fence", "kind": "decor", "hardness": 0.2, "tool": "none", "tags": ["fence"]},
		{"id": "tile.sign", "kind": "furniture", "hardness": 0.3, "tool": "hammer", "tags": ["sign"]},
		{"id": "tile.planter_box", "kind": "furniture", "hardness": 0.4, "tool": "hammer", "tags": ["planter", "furniture"]},
		{"id": "tile.stone_brazier", "kind": "furniture", "hardness": 0.5, "tool": "hammer", "light": 12, "tags": ["light", "brazier"]},
		{"id": "tile.glass_window", "kind": "decor", "hardness": 0.2, "tool": "none", "tags": ["window"]},
		{"id": "tile.waypoint", "kind": "decor", "hardness": 0.3, "tool": "hammer", "light": 8, "decor_only": true, "tags": ["waypoint", "light", "map"]},
		{"id": "tile.lore_tablet", "kind": "furniture", "hardness": 0.4, "tool": "hammer", "decor_only": true, "tags": ["lore", "tablet", "interact"]},
		{"id": "tile.skybloom", "kind": "plant", "hardness": 0.1, "tool": "none", "decor_only": true, "tags": ["plant", "skybloom", "decor"]},
		{"id": "tile.spike_trap", "kind": "decor", "hardness": 0.5, "tool": "hammer", "decor_only": true, "tags": ["trap", "spike", "telegraph"]},
		{"id": "tile.ember_vent", "kind": "decor", "hardness": 0.5, "tool": "hammer", "light": 4, "decor_only": true, "tags": ["trap", "ember", "telegraph"]},
		{"id": "tile.ice_slick", "kind": "decor", "hardness": 0.3, "tool": "hammer", "decor_only": true, "tags": ["trap", "ice", "telegraph"]},
	]
	for spec: Dictionary in specs:
		var tid: String = spec["id"]
		var item_id := "item." + tid.substr(5)
		var path := "res://data/tiles/%s.tres" % tid.replace(".", "_")
		if FileAccess.file_exists(path):
			continue
		var tile: Resource = script.new()
		tile.set("id", StringName(tid))
		tile.set("schema_version", 1)
		tile.set("name_key", "%s.name" % tid)
		tile.set("kind", spec["kind"])
		tile.set("solid", false)
		tile.set("collision_shape", str(spec.get("collision", "none")))
		tile.set("blocks_light", false)
		tile.set("hardness", float(spec["hardness"]))
		tile.set("required_tool", spec["tool"])
		tile.set("required_tier", 0)
		if bool(spec.get("decor_only", false)):
			tile.set("drops", [])
			tile.set("place_item_id", &"")
		else:
			tile.set("drops", _drops(item_id))
			tile.set("place_item_id", StringName(item_id))
		tile.set("light_emission", int(spec.get("light", 0)))
		if spec.has("action"):
			tile.set("interact_action", spec["action"])
		_set_tags(tile, spec["tags"])
		tile.set("atlas_ref", &"tileset.placeholder")
		_save(tile, "tiles", tid)


# --- Items -------------------------------------------------------------------

func _item_base(id: String, category: String, value: int, max_stack: int = 200) -> Resource:
	var script: Script = load(ITEM_SCRIPT)
	var item: Resource = script.new()
	item.set("id", StringName(id))
	item.set("schema_version", 1)
	item.set("name_key", "%s.name" % id)
	item.set("description_key", "%s.description" % id)
	item.set("category", category)
	item.set("max_stack", max_stack)
	item.set("value", value)
	return item


func _save_item(item: Resource, overwrite: bool = false) -> void:
	var id := String(item.get("id"))
	var path := "res://data/items/%s.tres" % id.replace(".", "_")
	if not overwrite and FileAccess.file_exists(path):
		return
	_save(item, "items", id)


func _placeable(id: String, value: int, data_key: String, target: String, tags: Array = []) -> void:
	var item := _item_base(id, "placeable", value)
	item.set("placeable_data", {data_key: StringName(target)})
	if not tags.is_empty():
		_set_tags(item, tags)
	_save_item(item)


func _gen_items() -> void:
	# Missing tile drop/place items for authored Phase 5 tiles.
	_placeable("item.alchemy_table", 30, "tile_id", "tile.alchemy_table")
	_placeable("item.cinder_forge", 45, "tile_id", "tile.cinder_forge")
	_placeable("item.hollow_altar", 60, "tile_id", "tile.hollow_altar")
	_placeable("item.rime_loom", 45, "tile_id", "tile.rime_loom")
	_placeable("item.sunforge", 45, "tile_id", "tile.sunforge")

	# Furniture / utility placeables (13).
	var furniture: Array[Dictionary] = [
		{"id": "item.bed", "value": 25, "tile": "tile.bed"},
		{"id": "item.chest", "value": 20, "tile": "tile.chest"},
		{"id": "item.door", "value": 10, "tile": "tile.door"},
		{"id": "item.chair", "value": 8, "tile": "tile.chair"},
		{"id": "item.table", "value": 12, "tile": "tile.table"},
		{"id": "item.torch", "value": 4, "tile": "tile.torch"},
		{"id": "item.lantern", "value": 18, "tile": "tile.lantern"},
		{"id": "item.wood_platform", "value": 4, "tile": "tile.wood_platform"},
		{"id": "item.wood_fence", "value": 4, "tile": "tile.wood_fence"},
		{"id": "item.sign", "value": 6, "tile": "tile.sign"},
		{"id": "item.planter_box", "value": 10, "tile": "tile.planter_box"},
		{"id": "item.stone_brazier", "value": 16, "tile": "tile.stone_brazier"},
		{"id": "item.glass_window", "value": 12, "tile": "tile.glass_window"},
	]
	for spec: Dictionary in furniture:
		_placeable(spec["id"], int(spec["value"]), "tile_id", spec["tile"], ["furniture"])

	# Placeable background-wall items.
	for pair: Array in [
		["item.stone_wall", 6, "wall.stone"],
		["item.wood_wall", 4, "wall.wood"],
		["item.dirt_wall", 2, "wall.dirt"],
		["item.gloam_wall", 12, "wall.gloam"],
	]:
		_placeable(pair[0], int(pair[1]), "wall_id", pair[2], ["wall"])

	# Ores, logs, bars and other materials.
	var materials: Array[Array] = [
		["item.sunstone_ore", 14], ["item.frostquartz_ore", 18], ["item.ember_ore", 24],
		["item.gloamite_ore", 40], ["item.sunbrass_bar", 36], ["item.cindersteel_bar", 52],
		["item.hollow_shard", 60], ["item.sunwillow_log", 5], ["item.cinderbark_log", 7],
		["item.resin", 6], ["item.clay", 3], ["item.rimebloom", 8], ["item.frost_silk", 20],
		["item.glowcap", 10], ["item.glow_moss", 4],
		["item.sunroot", 8], ["item.glowbean", 12], ["item.frostberry", 10], ["item.emberpepper", 14],
	]
	for pair: Array in materials:
		_save_item(_item_base(pair[0], "material", int(pair[1])))

	# Tools: 6 sets x 3 kinds (tier 0..4) + Driftwood Rod.
	var sets: Array[Dictionary] = [
		{"key": "driftwood", "tier": 0, "use_stamina": 4.0, "use_time": 0.3},
		{"key": "barkbound", "tier": 1, "use_stamina": 6.0, "use_time": 0.45},
		{"key": "sunbrass", "tier": 2, "use_stamina": 8.0, "use_time": 0.55},
		{"key": "frostforged", "tier": 2, "use_stamina": 8.0, "use_time": 0.55},
		{"key": "cindersteel", "tier": 3, "use_stamina": 10.0, "use_time": 0.65},
		{"key": "hollowforged", "tier": 4, "use_stamina": 12.0, "use_time": 0.75},
	]
	for s: Dictionary in sets:
		for kind: String in ["pickaxe", "axe", "hammer"]:
			var id := "item.%s_%s" % [s["key"], kind]
			var item := _item_base(id, "tool", 20 + int(s["tier"]) * 30, 1)
			item.set("tool_data", {
				"tool_kind": kind,
				"tier": int(s["tier"]),
				"use_stamina": float(s["use_stamina"]),
				"use_time_sec": float(s["use_time"]),
			})
			_save_item(item)
	var rod := _item_base("item.driftwood_rod", "tool", 16, 1)
	rod.set("tool_data", {"tool_kind": "rod", "tier": 0, "use_stamina": 3.0, "use_time_sec": 0.4})
	_save_item(rod)

	# Weapons: 6 sets x 3 disciplines + 3 boss-unique weapons.
	var weapon_kinds: Array[Dictionary] = [
		{"suffix": "sword", "discipline": "vanguard", "attack_kind": "melee_arc", "damage_type": "physical", "resource": "stamina", "reach": 36.0},
		{"suffix": "bow", "discipline": "wayfarer", "attack_kind": "projectile", "damage_type": "physical", "resource": "stamina", "reach": 220.0},
		{"suffix": "staff", "discipline": "arcanist", "attack_kind": "cone", "damage_type": "arcane", "resource": "mana", "reach": 110.0},
	]
	for s: Dictionary in sets:
		var key: String = s["key"]
		var tier: int = s["tier"]
		for wk: Dictionary in weapon_kinds:
			var suffix: String = wk["suffix"]
			if key == "driftwood" and suffix == "sword":
				suffix = "sword"
			var id := "item.%s_%s" % [key, suffix]
			var item := _item_base(id, "weapon", 25 + tier * 40, 1)
			item.set("rarity", _rarity_for(tier))
			item.set("weapon_data", {
				"discipline": wk["discipline"],
				"damage": 8 + tier * 6,
				"damage_type": wk["damage_type"],
				"attack_kind": wk["attack_kind"],
				"windup_sec": 0.12 + 0.02 * tier,
				"active_sec": 0.15,
				"recovery_sec": 0.2,
				"resource": wk["resource"],
				"resource_cost": 5.0 + tier,
				"reach_px": wk["reach"],
				"speed_px_s": 360.0 if str(wk["attack_kind"]) == "projectile" else 0.0,
				"knockback": 110.0,
			})
			_save_item(item)
	var boss_weapons: Array[Dictionary] = [
		{"id": "item.rimewarden_frostbow", "discipline": "wayfarer", "damage_type": "frost", "attack_kind": "projectile", "resource": "stamina", "damage": 34, "reach": 240.0},
		{"id": "item.cinderhorn_firestaff", "discipline": "arcanist", "damage_type": "fire", "attack_kind": "cone", "resource": "mana", "damage": 40, "reach": 130.0},
		{"id": "item.aurelith_legend", "discipline": "vanguard", "damage_type": "arcane", "attack_kind": "melee_arc", "resource": "stamina", "damage": 46, "reach": 44.0},
	]
	for spec: Dictionary in boss_weapons:
		var item := _item_base(spec["id"], "weapon", 400, 1)
		item.set("rarity", "legendary")
		item.set("weapon_data", {
			"discipline": spec["discipline"],
			"damage": int(spec["damage"]),
			"damage_type": spec["damage_type"],
			"attack_kind": spec["attack_kind"],
			"windup_sec": 0.18,
			"active_sec": 0.16,
			"recovery_sec": 0.22,
			"resource": spec["resource"],
			"resource_cost": 10.0,
			"reach_px": float(spec["reach"]),
			"speed_px_s": 380.0 if str(spec["attack_kind"]) == "projectile" else 0.0,
			"knockback": 150.0,
		})
		_save_item(item)

	# Armor: 6 sets x head/body/legs.
	for s: Dictionary in sets:
		var key: String = s["key"]
		var tier: int = s["tier"]
		for slot_pair: Array in [["helm", "head"], ["chest", "body"], ["legs", "legs"]]:
			var id := "item.%s_%s" % [key, slot_pair[0]]
			var item := _item_base(id, "armor", 22 + tier * 30, 1)
			item.set("rarity", _rarity_for(tier))
			item.set("armor_data", {
				"equip_slot": slot_pair[1],
				"defense": 1 + tier + (1 if str(slot_pair[1]) == "body" else 0),
				"set_id": StringName("set.%s" % key),
			})
			_save_item(item)

	# Accessories: 6 new + existing item.sunbask_mantle.
	var accessories: Array[Dictionary] = [
		{"id": "item.groveheart", "value": 160, "effects": {"health_regen_per_sec": 0.75, "knockback_resist_pct": 0.3, "move_speed_pct": 0.0}},
		{"id": "item.sunbrass_talon", "value": 180, "effects": {"move_speed_pct": 0.12, "health_regen_per_sec": 0.0, "knockback_resist_pct": 0.0}},
		{"id": "item.rimecore", "value": 220, "effects": {"cold_immune": true, "health_regen_per_sec": 0.5, "knockback_resist_pct": 0.0, "move_speed_pct": 0.0}},
		{"id": "item.emberhorn_crest", "value": 260, "effects": {"heat_immune": true, "knockback_resist_pct": 0.2, "move_speed_pct": 0.0}},
		{"id": "item.frostward_charm", "value": 150, "effects": {"heat_immune": true, "move_speed_pct": 0.05}},
		{"id": "item.hollow_crown", "value": 500, "effects": {"cold_immune": true, "heat_immune": true, "knockback_resist_pct": 0.4, "health_regen_per_sec": 0.5, "move_speed_pct": 0.1}},
	]
	for spec: Dictionary in accessories:
		var item := _item_base(spec["id"], "accessory", int(spec["value"]), 1)
		item.set("rarity", "rare" if int(spec["value"]) < 300 else "legendary")
		item.set("accessory_data", {"effects": spec["effects"]})
		_save_item(item)

	# Meals (8; trail_rations exists) and potions (6; minor_healing_potion exists).
	var meals: Array[Dictionary] = [
		{"id": "item.grilled_skipper", "heal": 24, "mana": 0, "value": 14},
		{"id": "item.sunroot_mash", "heal": 30, "mana": 0, "value": 16},
		{"id": "item.glowbean_stew", "heal": 30, "mana": 20, "value": 20},
		{"id": "item.frostberry_tart", "heal": 26, "mana": 15, "value": 20},
		{"id": "item.emberpepper_skewer", "heal": 28, "mana": 0, "value": 22},
		{"id": "item.moonfin_soup", "heal": 36, "mana": 20, "value": 26},
		{"id": "item.miners_hash", "heal": 34, "mana": 0, "value": 24},
	]
	for spec: Dictionary in meals:
		var meal_id: String = spec["id"]
		var key := meal_id.substr(5)
		var item := _item_base(meal_id, "consumable", int(spec["value"]))
		_set_tags(item, ["meal"])
		item.set("consumable_data", {
			"effect_id": StringName("status.well_fed_%s" % key),
			"heal_hp": int(spec["heal"]),
			"restore_mana": int(spec["mana"]),
			"cooldown_group": "none",
			"cooldown_sec": 0.0,
		})
		_save_item(item)
	var potions: Array[Dictionary] = [
		{"id": "item.healing_potion", "heal": 70, "mana": 0, "group": "heal", "cd": 8.0, "effect": &"", "value": 42},
		{"id": "item.mana_potion", "heal": 0, "mana": 40, "group": "heal", "cd": 8.0, "effect": &"", "value": 34},
		{"id": "item.warming_tonic", "heal": 0, "mana": 0, "group": "tonic", "cd": 10.0, "effect": &"status.cold_immune", "value": 38},
		{"id": "item.cooling_tonic", "heal": 0, "mana": 0, "group": "tonic", "cd": 10.0, "effect": &"status.heat_immune", "value": 38},
		{"id": "item.glow_tonic", "heal": 0, "mana": 0, "group": "tonic", "cd": 10.0, "effect": &"status.glow", "value": 30},
	]
	for spec: Dictionary in potions:
		var item := _item_base(spec["id"], "consumable", int(spec["value"]))
		_set_tags(item, ["potion"])
		item.set("consumable_data", {
			"effect_id": spec["effect"],
			"heal_hp": int(spec["heal"]),
			"restore_mana": int(spec["mana"]),
			"cooldown_group": spec["group"],
			"cooldown_sec": float(spec["cd"]),
		})
		_save_item(item)

	# Fish (6).
	for pair: Array in [
		["item.pond_skipper", 10], ["item.dune_tetra", 12], ["item.snowfin", 14],
		["item.stormgill", 18], ["item.gloam_loach", 26], ["item.moonfin", 22],
	]:
		_save_item(_item_base(pair[0], "fish", int(pair[1])))

	# Existing consumables need tags for the 1.0 minimum counts.
	_tag_existing("item.trail_rations", ["meal"])
	_tag_existing("item.minor_healing_potion", ["potion"])


func _rarity_for(tier: int) -> String:
	match tier:
		0:
			return "common"
		1:
			return "uncommon"
		2:
			return "rare"
		3:
			return "epic"
	return "legendary"


func _tag_existing(id: String, tags: Array) -> void:
	var path := "res://data/items/%s.tres" % id.replace(".", "_")
	var res: Resource = load(path)
	if res == null:
		return
	if res.get("tags") == tags:
		return
	_set_tags(res, tags)
	_save(res, "items", id)


# --- Walls -------------------------------------------------------------------

func _gen_walls() -> void:
	var script: Script = load(WALL_SCRIPT)
	var specs: Array[Dictionary] = [
		{"id": "wall.stone", "hardness": 1.0, "tier": 0, "drop": "item.stone_wall", "tags": ["crafted"]},
		{"id": "wall.wood", "hardness": 0.6, "tier": 0, "drop": "item.wood_wall", "tags": ["crafted"]},
		{"id": "wall.dirt", "hardness": 0.5, "tier": 0, "drop": "item.dirt_wall", "tags": ["natural"]},
		{"id": "wall.gloam", "hardness": 1.5, "tier": 1, "drop": "item.gloam_wall", "tags": ["natural"]},
	]
	for spec: Dictionary in specs:
		var wid: String = spec["id"]
		if FileAccess.file_exists("res://data/walls/%s.tres" % wid.replace(".", "_")):
			continue
		var wall: Resource = script.new()
		wall.set("id", StringName(wid))
		wall.set("schema_version", 1)
		wall.set("name_key", "%s.name" % wid)
		wall.set("hardness", float(spec["hardness"]))
		wall.set("required_tool", "hammer")
		wall.set("required_tier", int(spec["tier"]))
		wall.set("drops", _drops(spec["drop"]))
		wall.set("blocks_light", false)
		_set_tags(wall, spec["tags"])
		wall.set("atlas_ref", &"tileset.placeholder")
		_save(wall, "walls", wid)


# --- Statuses ----------------------------------------------------------------

func _gen_statuses() -> void:
	var script: Script = load(STATUS_SCRIPT)
	for key: String in ["grilled_skipper", "sunroot_mash", "glowbean_stew", "frostberry_tart", "emberpepper_skewer", "moonfin_soup", "miners_hash"]:
		var st: Resource = script.new()
		var sid := "status.well_fed_%s" % key
		st.set("id", StringName(sid))
		st.set("schema_version", 1)
		st.set("name_key", "%s.name" % sid)
		st.set("description_key", "%s.description" % sid)
		st.set("duration_default_sec", 300.0 if key in ["grilled_skipper", "sunroot_mash", "miners_hash"] else 420.0)
		st.set("stack_rule", "replace")
		st.set("tick_interval_sec", 2.0)
		st.set("hp_delta_per_tick", 1)
		st.set("stat_modifiers", {"move_speed_pct": 0.05})
		_set_tags(st, ["buff", "well_fed"])
		_save(st, "statuses", sid)
	for pair: Array in [["status.cold_immune", ["buff", "cold_immune"]], ["status.heat_immune", ["buff", "heat_immune"]]]:
		var st: Resource = script.new()
		var sid: String = pair[0]
		st.set("id", StringName(sid))
		st.set("schema_version", 1)
		st.set("name_key", "%s.name" % sid)
		st.set("description_key", "%s.description" % sid)
		st.set("duration_default_sec", 120.0)
		st.set("stack_rule", "refresh")
		st.set("tick_interval_sec", 0.0)
		st.set("hp_delta_per_tick", 0)
		st.set("stat_modifiers", {})
		_set_tags(st, pair[1])
		_save(st, "statuses", sid)


# --- Skills ------------------------------------------------------------------

func _gen_skills() -> void:
	var script: Script = load(SKILL_SCRIPT)
	var existing: Array[String] = []
	var dir := DirAccess.open("res://data/skills")
	if dir != null:
		for f in dir.get_files():
			if f.ends_with(".tres"):
				var r: Resource = load("res://data/skills/" + f)
				if r != null:
					existing.append(String(r.get("discipline")) + ":%d:%d" % [int(r.get("tier")), int(r.get("node_index"))])
	var names: Dictionary = {
		"vanguard": ["iron_hide", "cleave", "shield_bash", "bulwark", "earthshaker", "unyielding"],
		"wayfarer": ["swift_stride", "trail_kit", "power_shot", "volley", "hunters_mark", "windstep"],
		"arcanist": ["mana_well", "ember_bolt", "arcane_ward", "frost_nova", "mana_surge", "starfall"],
	}
	var prereqs: Dictionary = {
		"vanguard:2:0": ["skill.vanguard_iron_hide"],
		"vanguard:2:1": ["skill.vanguard_cleave"],
		"vanguard:3:0": ["skill.vanguard_shield_bash"],
		"vanguard:3:1": ["skill.vanguard_bulwark"],
		"wayfarer:2:0": ["skill.wayfarer_swift_stride"],
		"wayfarer:2:1": ["skill.wayfarer_trail_kit"],
		"wayfarer:3:0": ["skill.wayfarer_power_shot"],
		"wayfarer:3:1": ["skill.wayfarer_volley"],
		"arcanist:2:0": ["skill.arcanist_mana_well"],
		"arcanist:2:1": ["skill.arcanist_ember_bolt"],
		"arcanist:3:0": ["skill.arcanist_arcane_ward"],
		"arcanist:3:1": ["skill.arcanist_frost_nova"],
	}
	for discipline: String in ["vanguard", "wayfarer", "arcanist"]:
		for tier_idx in 3:
			var tier := tier_idx + 1
			for node in 2:
				var slot := "%s:%d:%d" % [discipline, tier, node]
				if slot in existing:
					continue
				var key: String = names[discipline][tier_idx * 2 + node]
				var sid := "skill.%s_%s" % [discipline, key]
				var active := (tier_idx + node) % 2 == 1 or tier == 3
				var sk: Resource = script.new()
				sk.set("id", StringName(sid))
				sk.set("schema_version", 1)
				sk.set("name_key", "%s.name" % sid)
				sk.set("description_key", "%s.description" % sid)
				sk.set("discipline", discipline)
				sk.set("tier", tier)
				sk.set("node_index", node)
				sk.set("max_rank", 3)
				if prereqs.has(slot):
					var arr: Array[StringName] = []
					for p: String in prereqs[slot]:
						arr.append(StringName(p))
					sk.set("prerequisites", arr)
				sk.set("kind", "active" if active else "passive")
				sk.set("cooldown_sec", 6.0 + 2.0 * tier if active else 0.0)
				sk.set("resource", ("mana" if discipline == "arcanist" else "stamina") if active else "none")
				sk.set("resource_cost", 10 + tier * 2 if active else 0)
				sk.set("effects", {"power_per_rank": 1 + tier})
				_save(sk, "skills", sid)


# --- Loot tables & enemies ---------------------------------------------------

func _loot_table(
	id: String,
	guaranteed_item: String,
	extra_item: String,
	min_c: int = 1,
	max_c: int = 2,
	entry_max_c: int = 200,
	empty_weight: int = 0
) -> void:
	var script: Script = load(LOOT_SCRIPT)
	var path := "res://data/loot/%s.tres" % id.replace(".", "_")
	if FileAccess.file_exists(path):
		return
	var lt: Resource = script.new()
	lt.set("id", StringName(id))
	lt.set("schema_version", 1)
	lt.set("rolls_min", 1)
	lt.set("rolls_max", 2)
	lt.set("entries", _arr_dict([{"item_id": StringName(extra_item), "weight": 80.0, "min_count": 1, "max_count": entry_max_c, "chance": 1.0}]))
	lt.set("guaranteed", _arr_dict([{"item_id": StringName(guaranteed_item), "min_count": min_c, "max_count": max_c}]))
	lt.set("empty_weight", empty_weight)
	_save(lt, "loot", id)


func _gen_loot_and_enemies() -> void:
	var enemy_specs: Array[Dictionary] = [
		{"id": "enemy.mossling", "biome": "biome.verdant_woods", "tier": 1, "hp": 24, "def": 2, "speed": 48.0, "behavior": "hopper", "loot": ["item.moss_fiber", "item.moss_fiber"], "damage": 8, "tag": "verdant", "hurtbox": [14, 14], "tags": ["surface", "verdant"], "loot_entry_max": 2, "loot_guaranteed_max": 1, "empty_weight": 20, "attack": {"id": "atk.hop", "windup_sec": 0.3, "active_sec": 0.15, "recovery_sec": 0.25, "cooldown_sec": 1.1, "range": 20.0, "knockback": 90.0}},
		{"id": "enemy.brambleback", "biome": "biome.verdant_woods", "tier": 1, "hp": 40, "def": 4, "speed": 52.0, "behavior": "armored_charger", "loot": ["item.sunwillow_log", "item.resin"], "damage": 10, "tag": "verdant"},
		{"id": "enemy.sporeling", "biome": "biome.verdant_woods", "tier": 1, "hp": 22, "def": 1, "speed": 30.0, "behavior": "ranged_ground", "loot": ["item.glowcap", "item.moss_fiber"], "damage": 8, "tag": "verdant"},
		{"id": "enemy.sunwillow_wisp", "biome": "biome.verdant_woods", "tier": 1, "hp": 20, "def": 0, "speed": 60.0, "behavior": "night_flyer", "loot": ["item.glow_moss", "item.moss_fiber"], "damage": 9, "tag": "verdant"},
		{"id": "enemy.sandskitter", "biome": "biome.sunscar_desert", "tier": 2, "hp": 34, "def": 3, "speed": 70.0, "behavior": "burrower", "loot": ["item.sand_block", "item.clay"], "damage": 12, "tag": "desert"},
		{"id": "enemy.cactid", "biome": "biome.sunscar_desert", "tier": 2, "hp": 46, "def": 5, "speed": 12.0, "behavior": "stationary_ranged", "loot": ["item.clay", "item.moss_fiber"], "damage": 11, "tag": "desert"},
		{"id": "enemy.glasswing", "biome": "biome.sunscar_desert", "tier": 2, "hp": 26, "def": 1, "speed": 76.0, "behavior": "ranged_flyer", "loot": ["item.sand_block", "item.sunstone_ore"], "damage": 10, "tag": "desert"},
		{"id": "enemy.dune_marauder", "biome": "biome.sunscar_desert", "tier": 2, "hp": 52, "def": 4, "speed": 64.0, "behavior": "skirmisher", "loot": ["item.sunstone_ore", "item.clay"], "damage": 14, "tag": "desert"},
		{"id": "enemy.rimefang", "biome": "biome.frostpeak_range", "tier": 2, "hp": 44, "def": 4, "speed": 68.0, "behavior": "pack_hunter", "loot": ["item.ice_block", "item.frostquartz_ore"], "damage": 14, "tag": "frost", "status": "status.chilled"},
		{"id": "enemy.glacier_crab", "biome": "biome.frostpeak_range", "tier": 3, "hp": 70, "def": 9, "speed": 28.0, "behavior": "armored_walker", "loot": ["item.ice_block", "item.frost_silk"], "damage": 16, "tag": "frost", "status": "status.chilled"},
		{"id": "enemy.snowshade", "biome": "biome.frostpeak_range", "tier": 3, "hp": 48, "def": 3, "speed": 36.0, "behavior": "caster", "loot": ["item.rimebloom", "item.frostquartz_ore"], "damage": 15, "tag": "frost", "status": "status.chilled"},
		{"id": "enemy.icicle_bat", "biome": "biome.frostpeak_range", "tier": 2, "hp": 24, "def": 1, "speed": 84.0, "behavior": "flyer", "loot": ["item.ice_block", "item.rimebloom"], "damage": 10, "tag": "frost", "status": "status.chilled"},
		{"id": "enemy.cinder_imp", "biome": "biome.cinder_peaks", "tier": 3, "hp": 36, "def": 2, "speed": 86.0, "behavior": "fast_melee", "loot": ["item.ash_block", "item.ember_ore"], "damage": 15, "tag": "cinder", "status": "status.scorched"},
		{"id": "enemy.magma_tortoise", "biome": "biome.cinder_peaks", "tier": 3, "hp": 88, "def": 12, "speed": 20.0, "behavior": "armored_spitter", "loot": ["item.basalt_block", "item.ember_ore"], "damage": 18, "tag": "cinder", "status": "status.scorched"},
		{"id": "enemy.ash_wraith", "biome": "biome.cinder_peaks", "tier": 3, "hp": 48, "def": 2, "speed": 42.0, "behavior": "ranged_ground", "loot": ["item.ash_block", "item.ember_ore"], "damage": 16, "tag": "cinder", "status": "status.scorched"},
		{"id": "enemy.obsidian_hound", "biome": "biome.cinder_peaks", "tier": 3, "hp": 56, "def": 6, "speed": 78.0, "behavior": "charger", "loot": ["item.basalt_block", "item.cinderbark_log"], "damage": 17, "tag": "cinder", "status": "status.scorched"},
		{"id": "enemy.gloam_crawler", "biome": "biome.hollow_deep", "tier": 4, "hp": 60, "def": 5, "speed": 74.0, "behavior": "ceiling_ambusher", "loot": ["item.gloam_rock", "item.gloamite_ore"], "damage": 20, "tag": "hollow"},
		{"id": "enemy.crystal_sentinel", "biome": "biome.hollow_deep", "tier": 4, "hp": 96, "def": 14, "speed": 24.0, "behavior": "construct_guard", "loot": ["item.gloamite_ore", "item.glowcap"], "damage": 22, "tag": "hollow"},
		{"id": "enemy.echo_moth", "biome": "biome.hollow_deep", "tier": 4, "hp": 46, "def": 3, "speed": 80.0, "behavior": "ranged_flyer", "loot": ["item.glow_moss", "item.gloamite_ore"], "damage": 18, "tag": "hollow"},
		{"id": "enemy.hollow_husk", "biome": "biome.hollow_deep", "tier": 4, "hp": 72, "def": 8, "speed": 60.0, "behavior": "melee_undead", "loot": ["item.gloam_rock", "item.glowcap"], "damage": 21, "tag": "hollow"},
	]
	var script: Script = load(ENEMY_SCRIPT)
	for spec: Dictionary in enemy_specs:
		var eid: String = spec["id"]
		var key := eid.substr(6)
		var loot_id := "loot.%s" % key
		_loot_table(
			loot_id, spec["loot"][0], spec["loot"][1], 1,
			int(spec.get("loot_guaranteed_max", 2)),
			int(spec.get("loot_entry_max", 200)),
			int(spec.get("empty_weight", 0))
		)
		var path := "res://data/enemies/%s.tres" % eid.replace(".", "_")
		var enemy: Resource = script.new()
		enemy.set("id", StringName(eid))
		enemy.set("schema_version", 1)
		enemy.set("name_key", "%s.name" % eid)
		var biomes: Array[StringName] = [StringName(spec["biome"])]
		enemy.set("biomes", biomes)
		enemy.set("threat_tier", int(spec["tier"]))
		enemy.set("max_hp", int(spec["hp"]))
		enemy.set("defense", int(spec["def"]))
		enemy.set("move_speed", float(spec["speed"]))
		var hb: Array = spec.get("hurtbox", [16, 16])
		enemy.set("hurtbox", Vector2(float(hb[0]), float(hb[1])))
		enemy.set("behavior_id", StringName(spec["behavior"]))
		var atk_override: Dictionary = spec.get("attack", {})
		var atk := {
			"id": StringName(str(atk_override.get("id", "atk.%s" % key))),
			"damage": int(spec["damage"]),
			"damage_type": str(atk_override.get("damage_type", "fire" if str(spec["tag"]) == "cinder" else ("frost" if str(spec["tag"]) == "frost" else "physical"))),
			"windup_sec": float(atk_override.get("windup_sec", 0.35)),
			"active_sec": float(atk_override.get("active_sec", 0.15)),
			"recovery_sec": float(atk_override.get("recovery_sec", 0.25)),
			"cooldown_sec": float(atk_override.get("cooldown_sec", 1.4)),
			"range": float(atk_override.get("range", 30.0)),
			"knockback": float(atk_override.get("knockback", 100.0)),
			"telegraph_id": StringName("telegraph.enemy_%s" % key),
		}
		if spec.has("status"):
			atk["status_effect_id"] = StringName(spec["status"])
		enemy.set("attacks", _arr_dict([atk]))
		enemy.set("loot_table_id", StringName(loot_id))
		enemy.set("spawn_weight", 1.0)
		enemy.set("max_alive", 4)
		_set_tags(enemy, spec.get("tags", ["regular", spec["tag"]]))
		_save(enemy, "enemies", eid)


# --- Telegraphs --------------------------------------------------------------

func _gen_telegraphs() -> void:
	var script: Script = load(TELEGRAPH_SCRIPT)
	var specs: Array[Dictionary] = [
		{"id": "telegraph.grovetusk_slam", "shape": "circle", "length": 64.0, "width": 64.0},
		{"id": "telegraph.grovetusk_root", "shape": "line", "length": 160.0, "width": 24.0},
		{"id": "telegraph.sirocco_dash", "shape": "line", "length": 192.0, "width": 20.0},
		{"id": "telegraph.sirocco_ripple", "shape": "circle", "length": 96.0, "width": 96.0},
		{"id": "telegraph.rimewarden_volley", "shape": "line", "length": 208.0, "width": 28.0},
		{"id": "telegraph.rimewarden_ring", "shape": "circle", "length": 112.0, "width": 112.0},
		{"id": "telegraph.cinderhorn_charge", "shape": "line", "length": 224.0, "width": 32.0},
		{"id": "telegraph.cinderhorn_vents", "shape": "circle", "length": 80.0, "width": 80.0},
		{"id": "telegraph.aurelith_slash", "shape": "arc", "length": 144.0, "width": 36.0},
		{"id": "telegraph.aurelith_echo", "shape": "circle", "length": 128.0, "width": 128.0},
		{"id": "telegraph.enemy_mossling", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_brambleback", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_sporeling", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_sunwillow_wisp", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_sandskitter", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_cactid", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_glasswing", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_dune_marauder", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_rimefang", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_glacier_crab", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_snowshade", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_icicle_bat", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_cinder_imp", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_magma_tortoise", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_ash_wraith", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_obsidian_hound", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_gloam_crawler", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_crystal_sentinel", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_echo_moth", "shape": "circle", "length": 36.0, "width": 36.0},
		{"id": "telegraph.enemy_hollow_husk", "shape": "circle", "length": 36.0, "width": 36.0},
	]
	for spec: Dictionary in specs:
		var tid: String = spec["id"]
		var t: Resource = script.new()
		t.set("id", StringName(tid))
		t.set("schema_version", 1)
		t.set("vfx_id", StringName("vfx.%s" % tid.substr(10)))
		t.set("sfx_id", StringName("sfx.%s" % tid.substr(10)))
		t.set("shape", spec["shape"])
		t.set("length_px", float(spec["length"]))
		t.set("width_px", float(spec["width"]))
		_save(t, "telegraphs", tid)


# --- Bosses ------------------------------------------------------------------

func _gen_bosses() -> void:
	var script: Script = load(BOSS_SCRIPT)
	var specs: Array[Dictionary] = [
		{"id": "boss.grovetusk", "biomes": ["biome.verdant_woods"], "tier": 1, "difficulty": 1, "music": "grovetusk", "xp": 250, "telegraphs": ["telegraph.grovetusk_slam", "telegraph.grovetusk_root"], "hp": 320, "def": 3, "speed": 44.0, "arena": "verdant_grove", "flag": "flag.boss.grovetusk_defeated", "phase_thresholds": [1.0, 0.5], "rewards": ["item.groveheart"], "loot": ["item.sunwillow_log", "item.resin"], "adds": 2, "damage": 16},
		{"id": "boss.sirocco", "biomes": ["biome.sunscar_desert"], "tier": 2, "difficulty": 2, "music": "sirocco", "xp": 400, "telegraphs": ["telegraph.sirocco_dash", "telegraph.sirocco_ripple"], "hp": 480, "def": 5, "speed": 58.0, "arena": "desert_flat", "flag": "flag.boss.sirocco_defeated", "phase_thresholds": [1.0, 0.55], "rewards": ["item.sunbrass_talon"], "loot": ["item.sunstone_ore", "item.clay"], "adds": 2, "damage": 20},
		{"id": "boss.rimewarden_colossus", "biomes": ["biome.frostpeak_range"], "tier": 3, "difficulty": 3, "music": "rimewarden", "xp": 550, "telegraphs": ["telegraph.rimewarden_volley", "telegraph.rimewarden_ring"], "hp": 680, "def": 9, "speed": 34.0, "arena": "frozen_plateau", "flag": "flag.boss.rimewarden_defeated", "phase_thresholds": [1.0, 0.66, 0.33], "rewards": ["item.rimecore", "item.rimewarden_frostbow"], "loot": ["item.frostquartz_ore", "item.rimebloom"], "adds": 3, "damage": 24, "status": "status.chilled"},
		{"id": "boss.cinderhorn_magmaw", "biomes": ["biome.cinder_peaks"], "tier": 3, "difficulty": 3, "music": "cinderhorn", "xp": 700, "telegraphs": ["telegraph.cinderhorn_charge", "telegraph.cinderhorn_vents"], "hp": 760, "def": 10, "speed": 48.0, "arena": "cinder_caldera", "flag": "flag.boss.cinderhorn_defeated", "phase_thresholds": [1.0, 0.66, 0.33], "rewards": ["item.emberhorn_crest", "item.cinderhorn_firestaff"], "loot": ["item.ember_ore", "item.cinderbark_log"], "adds": 3, "damage": 26, "status": "status.scorched"},
		{"id": "boss.aurelith", "biomes": ["biome.hollow_deep"], "tier": 4, "difficulty": 4, "music": "aurelith", "xp": 1000, "telegraphs": ["telegraph.aurelith_slash", "telegraph.aurelith_echo"], "hp": 980, "def": 14, "speed": 54.0, "arena": "hollow_vault", "flag": "flag.boss.aurelith_defeated", "phase_thresholds": [1.0, 0.66, 0.33], "rewards": ["item.hollow_crown", "item.aurelith_legend"], "loot": ["item.gloamite_ore", "item.hollow_shard"], "adds": 4, "damage": 30},
	]
	for spec: Dictionary in specs:
		var bid: String = spec["id"]
		var key := bid.substr(5)
		var loot_id := "loot.%s" % key
		_loot_table(loot_id, spec["loot"][0], spec["loot"][1], 2, 4)
		var phases: Array[Dictionary] = []
		var thresholds: Array = spec["phase_thresholds"]
		for i in thresholds.size():
			phases.append({
				"threshold": float(thresholds[i]),
				"behavior_ids": [StringName("boss_phase_%d" % i)],
				"invulnerable": false,
				"banner_key": "%s.phase_%d.banner" % [bid, i],
			})
		var attacks: Array[Dictionary] = []
		for i in 2:
			var atk := {
				"id": StringName("atk.%s_%d" % [key, i]),
				"telegraph_id": StringName(spec["telegraphs"][i]),
				"damage": int(spec["damage"]) + i * 4,
				"damage_type": "physical" if i == 0 else ("arcane" if key == "aurelith" else "fire" if str(spec["arena"]) == "cinder_caldera" else "frost" if str(spec["arena"]) == "frozen_plateau" else "physical"),
				"windup_sec": 0.5,
				"active_sec": 0.2,
				"recovery_sec": 0.35,
				"cooldown_sec": 2.0,
				"range": 64.0,
				"knockback": 160.0,
			}
			if spec.has("status") and i == 1:
				atk["status_effect_id"] = StringName(spec["status"])
			attacks.append(atk)
		var rewards: Array[Dictionary] = []
		for rid: String in spec["rewards"]:
			rewards.append({"item_id": StringName(rid), "count": 1})
		var biomes: Array[StringName] = []
		for b: String in spec["biomes"]:
			biomes.append(StringName(b))
		var boss: Resource = script.new()
		boss.set("id", StringName(bid))
		boss.set("schema_version", 1)
		boss.set("name_key", "%s.name" % bid)
		boss.set("biomes", biomes)
		boss.set("threat_tier", int(spec["tier"]))
		boss.set("difficulty", int(spec["difficulty"]))
		boss.set("max_hp", int(spec["hp"]))
		boss.set("defense", int(spec["def"]))
		boss.set("move_speed", float(spec["speed"]))
		boss.set("hurtbox", Vector2(32, 32))
		boss.set("behavior_id", &"boss_basic")
		boss.set("attacks", attacks)
		boss.set("loot_table_id", StringName(loot_id))
		boss.set("phases", phases)
		boss.set("arena_kind", spec["arena"])
		boss.set("intro_key", "%s.intro" % bid)
		boss.set("defeat_flag", StringName(spec["flag"]))
		boss.set("rewards", rewards)
		boss.set("music_id", &"music.boss.%s" % str(spec["music"]))
		boss.set("xp_override", int(spec["xp"]))
		boss.set("max_adds", int(spec["adds"]))
		_save(boss, "bosses", bid)


# --- Biomes, weather, fish tables -------------------------------------------

func _gen_biomes_weather_fish() -> void:
	var weather_script: Script = load(WEATHER_SCRIPT)
	var weather_specs: Array[Dictionary] = [
		{"id": "weather.clear_verdant", "biomes": ["biome.verdant_woods"], "weight": 70.0, "min": 240.0, "max": 480.0, "vis": 1.0, "cold": false, "tags": ["clear"]},
		{"id": "weather.rain", "biomes": ["biome.verdant_woods"], "weight": 30.0, "min": 240.0, "max": 360.0, "vis": 0.85, "cold": false, "tags": ["rain"], "mods": {"weight_multipliers": {"item.stormgill": 2.0}}},
		{"id": "weather.clear_sunscar", "biomes": ["biome.sunscar_desert"], "weight": 70.0, "min": 240.0, "max": 480.0, "vis": 1.0, "cold": false, "tags": ["clear"]},
		{"id": "weather.sandstorm", "biomes": ["biome.sunscar_desert"], "weight": 30.0, "min": 240.0, "max": 360.0, "vis": 0.6, "cold": false, "tags": ["sandstorm"]},
		{"id": "weather.clear_frostpeak", "biomes": ["biome.frostpeak_range"], "weight": 60.0, "min": 240.0, "max": 480.0, "vis": 1.0, "cold": false, "tags": ["clear"]},
		{"id": "weather.snowfall", "biomes": ["biome.frostpeak_range"], "weight": 25.0, "min": 240.0, "max": 400.0, "vis": 0.8, "cold": true, "tags": ["snow", "cold"]},
		{"id": "weather.blizzard", "biomes": ["biome.frostpeak_range"], "weight": 15.0, "min": 240.0, "max": 360.0, "vis": 0.5, "cold": true, "tags": ["snow", "cold", "blizzard"], "mods": {"weight_multipliers": {"item.snowfin": 0.5}}},
		{"id": "weather.clear_cinder", "biomes": ["biome.cinder_peaks"], "weight": 70.0, "min": 240.0, "max": 480.0, "vis": 1.0, "cold": false, "tags": ["clear"]},
		{"id": "weather.ashfall", "biomes": ["biome.cinder_peaks"], "weight": 30.0, "min": 240.0, "max": 360.0, "vis": 0.7, "cold": false, "tags": ["ash"]},
		{"id": "weather.clear", "biomes": ["biome.hollow_deep"], "weight": 100.0, "min": 240.0, "max": 480.0, "vis": 1.0, "cold": false, "tags": ["clear", "underground"]},
	]
	for spec: Dictionary in weather_specs:
		var wid: String = spec["id"]
		var b_ids: Array[StringName] = []
		for b: String in spec["biomes"]:
			b_ids.append(StringName(b))
		var w: Resource = weather_script.new()
		w.set("id", StringName(wid))
		w.set("schema_version", 1)
		w.set("name_key", "%s.name" % wid)
		w.set("biome_ids", b_ids)
		w.set("weight", float(spec["weight"]))
		w.set("duration_min_sec", float(spec["min"]))
		w.set("duration_max_sec", float(spec["max"]))
		w.set("fishing_modifiers", spec.get("mods", {}))
		w.set("visibility_modifier", float(spec["vis"]))
		w.set("applies_cold", bool(spec["cold"]))
		w.set("vfx_id", StringName("vfx.%s" % wid.substr(8)))
		w.set("sfx_id", StringName("sfx.%s" % wid.substr(8)))
		_set_tags(w, spec["tags"])
		_save(w, "weather", wid)

	var biome_script: Script = load(BIOME_SCRIPT)
	var biome_specs: Array[Dictionary] = [
		{"id": "biome.verdant_woods", "music": "verdant", "layer": "surface", "surface": "tile.grass", "sub": "tile.dirt", "stone": "tile.stone", "fish": "fish_table.verdant", "weather": ["weather.clear_verdant", "weather.rain"], "decor": ["tile.torch"], "plants": ["tile.skybloom"], "color": Color(0.35, 0.62, 0.3), "enemies": ["enemy.mossling", "enemy.brambleback", "enemy.sporeling", "enemy.sunwillow_wisp"], "tags": ["surface", "starter"]},
		{"id": "biome.sunscar_desert", "music": "sunscar", "layer": "surface", "surface": "tile.sand", "sub": "tile.sand", "stone": "tile.stone", "fish": "fish_table.sunscar", "weather": ["weather.clear_sunscar", "weather.sandstorm"], "decor": ["tile.torch"], "plants": [], "color": Color(0.83, 0.68, 0.35), "enemies": ["enemy.sandskitter", "enemy.cactid", "enemy.glasswing", "enemy.dune_marauder"], "tags": ["surface"]},
		{"id": "biome.frostpeak_range", "music": "frostpeak", "layer": "surface", "surface": "tile.ice", "sub": "tile.ice", "stone": "tile.stone", "fish": "fish_table.frostpeak", "weather": ["weather.clear_frostpeak", "weather.snowfall", "weather.blizzard"], "decor": ["tile.ice_slick", "tile.torch"], "plants": [], "color": Color(0.75, 0.86, 0.95), "enemies": ["enemy.rimefang", "enemy.glacier_crab", "enemy.snowshade", "enemy.icicle_bat"], "tags": ["surface", "cold"]},
		{"id": "biome.cinder_peaks", "music": "cinder", "layer": "surface", "surface": "tile.ash", "sub": "tile.ash", "stone": "tile.basalt", "fish": "", "weather": ["weather.clear_cinder", "weather.ashfall"], "decor": ["tile.ember_vent", "tile.torch"], "plants": [], "color": Color(0.42, 0.2, 0.24), "enemies": ["enemy.cinder_imp", "enemy.magma_tortoise", "enemy.ash_wraith", "enemy.obsidian_hound"], "tags": ["surface", "heat"]},
		{"id": "biome.hollow_deep", "music": "hollow", "layer": "underground", "surface": "tile.gloam_rock", "sub": "tile.gloam_rock", "stone": "tile.gloam_rock", "fish": "fish_table.hollow", "weather": ["weather.clear"], "decor": ["tile.waypoint", "tile.torch"], "plants": ["tile.skybloom"], "color": Color(0.25, 0.22, 0.45), "enemies": ["enemy.gloam_crawler", "enemy.crystal_sentinel", "enemy.echo_moth", "enemy.hollow_husk"], "tags": ["underground", "deep"]},
	]
	for spec: Dictionary in biome_specs:
		var bid: String = spec["id"]
		var wids: Array[StringName] = []
		for w: String in spec["weather"]:
			wids.append(StringName(w))
		var entries: Array[Dictionary] = []
		var enemy_ids: Array = spec["enemies"]
		for i in enemy_ids.size():
			var eid: String = enemy_ids[i]
			var is_hollow := String(spec["id"]) == "biome.hollow_deep"
			entries.append({
				"enemy_id": StringName(eid),
				"weight": 10.0 if i == 0 else 5.0,
				"min_depth_band": "hollow" if is_hollow else "surface",
				"max_depth_band": "hollow" if is_hollow else ("surface" if eid == "enemy.sunwillow_wisp" else "shallow"),
				"time": "night" if eid == "enemy.sunwillow_wisp" else "any",
			})
		var biome: Resource = biome_script.new()
		biome.set("id", StringName(bid))
		biome.set("schema_version", 1)
		biome.set("name_key", "%s.name" % bid)
		biome.set("layer", spec["layer"])
		biome.set("min_region_width", 128)
		biome.set("surface_tile_id", StringName(spec["surface"]))
		biome.set("subsurface_tile_id", StringName(spec["sub"]))
		biome.set("stone_tile_id", StringName(spec["stone"]))
		if not String(spec["fish"]).is_empty():
			biome.set("water_fish_table_id", StringName(spec["fish"]))
		var decor_ids: Array[StringName] = []
		for d: String in spec["decor"]:
			decor_ids.append(StringName(d))
		var plant_ids: Array[StringName] = []
		for p: String in spec["plants"]:
			plant_ids.append(StringName(p))
		biome.set("decor_ids", decor_ids)
		biome.set("plant_ids", plant_ids)
		biome.set("enemy_spawn_entries", entries)
		biome.set("weather_ids", wids)
		biome.set("surface_color", spec["color"])
		biome.set("parallax_ref", &"parallax.%s" % bid.substr(6))
		biome.set("music_id", &"music.biome.%s" % str(spec["music"]))
		biome.set("ambience_id", &"ambience.%s" % bid.substr(6))
		_set_tags(biome, spec["tags"])
		_save(biome, "biomes", bid)

	var fish_script: Script = load(FISH_SCRIPT)
	var fish_specs: Array[Dictionary] = [
		{"id": "fish_table.verdant", "biome": "biome.verdant_woods", "enabled": ["weather.clear_verdant", "weather.rain"], "entries": [
			{"item_id": "item.pond_skipper", "weight": 70.0, "time": "any", "weather_ids": []},
			{"item_id": "item.stormgill", "weight": 25.0, "time": "any", "weather_ids": ["weather.rain"]},
			{"item_id": "item.moonfin", "weight": 20.0, "time": "night", "weather_ids": []},
		]},
		{"id": "fish_table.sunscar", "biome": "biome.sunscar_desert", "enabled": ["weather.clear_sunscar", "weather.sandstorm"], "entries": [
			{"item_id": "item.dune_tetra", "weight": 80.0, "time": "any", "weather_ids": []},
			{"item_id": "item.moonfin", "weight": 20.0, "time": "night", "weather_ids": []},
		]},
		{"id": "fish_table.frostpeak", "biome": "biome.frostpeak_range", "enabled": ["weather.clear_frostpeak", "weather.snowfall", "weather.blizzard"], "entries": [
			{"item_id": "item.snowfin", "weight": 80.0, "time": "any", "weather_ids": []},
			{"item_id": "item.moonfin", "weight": 20.0, "time": "night", "weather_ids": []},
		]},
		{"id": "fish_table.hollow", "biome": "biome.hollow_deep", "enabled": [], "entries": [
			{"item_id": "item.gloam_loach", "weight": 100.0, "time": "any", "weather_ids": []},
		]},
	]
	for spec: Dictionary in fish_specs:
		var fid: String = spec["id"]
		var enabled: Array[StringName] = []
		for w: String in spec["enabled"]:
			enabled.append(StringName(w))
		var entries: Array[Dictionary] = []
		for raw: Dictionary in spec["entries"]:
			var ew: Array[StringName] = []
			for w: String in raw["weather_ids"]:
				ew.append(StringName(w))
			entries.append({
				"item_id": StringName(raw["item_id"]),
				"weight": float(raw["weight"]),
				"time": raw["time"],
				"weather_ids": ew,
			})
		var table: Resource = fish_script.new()
		table.set("id", StringName(fid))
		table.set("schema_version", 1)
		table.set("biome_id", StringName(spec["biome"]))
		table.set("min_water_tiles", 2)
		table.set("enabled_weather_ids", enabled)
		table.set("entries", entries)
		_save(table, "fish_tables", fid)


# --- Crops & seeds -----------------------------------------------------------

func _gen_crops_seeds() -> void:
	var crop_script: Script = load(CROP_SCRIPT)
	var specs: Array[Dictionary] = [
		{"id": "crop.sunroot", "days": 2, "min": 2, "max": 3, "bonus": 0.35, "produce_value": 8},
		{"id": "crop.glowbean", "days": 3, "min": 2, "max": 4, "bonus": 0.3, "produce_value": 12},
		{"id": "crop.frostberry", "days": 3, "min": 2, "max": 3, "bonus": 0.3, "produce_value": 10},
		{"id": "crop.emberpepper", "days": 4, "min": 1, "max": 3, "bonus": 0.25, "produce_value": 14},
	]
	for spec: Dictionary in specs:
		var cid: String = spec["id"]
		var key := cid.substr(5)
		var seed_id := "item.%s_seed" % key
		var seed_item := _item_base(seed_id, "seed", 4)
		_set_tags(seed_item, ["seed"])
		seed_item.set("seed_data", {"crop_id": StringName(cid)})
		_save_item(seed_item)
		var crop: Resource = crop_script.new()
		crop.set("id", StringName(cid))
		crop.set("schema_version", 1)
		crop.set("name_key", "%s.name" % cid)
		crop.set("seed_item_id", StringName(seed_id))
		crop.set("produce_item_id", StringName("item.%s" % key))
		crop.set("days_to_mature", int(spec["days"]))
		crop.set("stages", 3)
		crop.set("harvest_min", int(spec["min"]))
		crop.set("harvest_max", int(spec["max"]))
		crop.set("bonus_seed_chance", float(spec["bonus"]))
		crop.set("plant_tile_id", &"tile.farmland")
		_set_tags(crop, ["crop"])
		_save(crop, "crops", cid)


# --- NPCs & quests -----------------------------------------------------------

func _gen_npcs_quests() -> void:
	var quest_script: Script = load(QUEST_SCRIPT)
	var main_quests: Array[Dictionary] = [
		{"id": "quest.main_01_first_night", "chapter": 1, "objectives": [{"type": "craft", "target_id": &"recipe.barkbound_sword", "count": 1}, {"type": "gather", "target_id": &"item.wood_block", "count": 6}], "rewards": [{"type": "lumen", "amount": 60}, {"type": "xp", "amount": 40}], "sort": 1},
		{"id": "quest.main_02_grovetusk", "chapter": 2, "objectives": [{"type": "kill", "target_id": &"boss.grovetusk", "count": 1}], "rewards": [{"type": "lumen", "amount": 120}, {"type": "xp", "amount": 90}], "sort": 2},
		{"id": "quest.main_03_sunscar", "chapter": 3, "objectives": [{"type": "reach", "target_id": &"biome.sunscar_desert", "count": 1}, {"type": "craft", "target_id": &"recipe.sunbrass_sword", "count": 1}, {"type": "kill", "target_id": &"boss.sirocco", "count": 1}], "rewards": [{"type": "lumen", "amount": 180}, {"type": "xp", "amount": 140}], "sort": 3},
		{"id": "quest.main_04_frost_and_cinder", "chapter": 4, "objectives": [{"type": "reach", "target_id": &"biome.frostpeak_range", "count": 1}, {"type": "reach", "target_id": &"biome.cinder_peaks", "count": 1}, {"type": "craft", "target_id": &"recipe.sunbask_mantle", "count": 1}, {"type": "craft", "target_id": &"recipe.frostward_charm", "count": 1}, {"type": "craft", "target_id": &"recipe.frostforged_helm", "count": 1}, {"type": "craft", "target_id": &"recipe.cindersteel_helm", "count": 1}, {"type": "kill", "target_id": &"boss.rimewarden_colossus", "count": 1}, {"type": "kill", "target_id": &"boss.cinderhorn_magmaw", "count": 1}], "rewards": [{"type": "lumen", "amount": 260}, {"type": "xp", "amount": 220}], "sort": 4},
		{"id": "quest.main_05_aurelith", "chapter": 5, "objectives": [{"type": "reach", "target_id": &"biome.hollow_deep", "count": 1}, {"type": "craft", "target_id": &"recipe.hollowforged_sword", "count": 1}, {"type": "kill", "target_id": &"boss.aurelith", "count": 1}], "rewards": [{"type": "lumen", "amount": 400}, {"type": "xp", "amount": 320}], "sort": 5},
	]
	var prev := &""
	for spec: Dictionary in main_quests:
		var objectives: Array[Dictionary] = []
		for raw: Dictionary in spec["objectives"]:
			objectives.append({
				"type": raw["type"],
				"target_id": raw["target_id"],
				"count": int(raw["count"]),
				"description_key": "quest.%s.objective.%d" % [String(spec["id"]).substr(6), objectives.size()],
			})
		var rewards: Array[Dictionary] = []
		for raw: Dictionary in spec["rewards"]:
			rewards.append(raw)
		var prereqs: Array[StringName] = []
		if not prev.is_empty():
			prereqs.append(prev)
		var q: Resource = quest_script.new()
		q.set("id", StringName(spec["id"]))
		q.set("schema_version", 1)
		q.set("title_key", "%s.title" % spec["id"])
		q.set("description_key", "%s.description" % spec["id"])
		q.set("kind", "main")
		q.set("chapter", int(spec["chapter"]))
		q.set("objectives", objectives)
		q.set("rewards", rewards)
		q.set("prerequisites", prereqs)
		q.set("repeatable", false)
		q.set("available_from", "auto")
		q.set("sort_order", int(spec["sort"]))
		_save(q, "quests", spec["id"])
		prev = StringName(spec["id"])

	var side_quests: Array[Dictionary] = [
		{"id": "quest.side_marlow_meals", "npc": "npc.marlow", "objectives": [{"type": "gather", "target_id": &"item.grilled_skipper", "count": 3}], "rewards": [{"type": "item", "item_id": &"item.trail_rations", "count": 2}, {"type": "xp", "amount": 50}], "sort": 10},
		{"id": "quest.side_orin_harvest", "npc": "npc.orin", "objectives": [{"type": "gather", "target_id": &"item.sunroot", "count": 3}], "rewards": [{"type": "item", "item_id": &"item.glowbean_seed", "count": 3}, {"type": "xp", "amount": 50}], "sort": 11},
		{"id": "quest.side_tessa_caravan", "npc": "npc.tessa", "objectives": [{"type": "gather", "target_id": &"item.resin", "count": 2}], "rewards": [{"type": "item", "item_id": &"item.chest", "count": 1}, {"type": "xp", "amount": 45}], "sort": 12},
		{"id": "quest.side_bryn_ore", "npc": "npc.bryn", "objectives": [{"type": "gather", "target_id": &"item.sunstone_ore", "count": 4}], "rewards": [{"type": "item", "item_id": &"item.sunbrass_bar", "count": 2}, {"type": "xp", "amount": 60}], "sort": 13},
		{"id": "quest.side_sable_reagents", "npc": "npc.sable", "objectives": [{"type": "gather", "target_id": &"item.glowcap", "count": 3}], "rewards": [{"type": "item", "item_id": &"item.minor_healing_potion", "count": 2}, {"type": "xp", "amount": 55}], "sort": 14},
		{"id": "quest.side_wren_shrine", "npc": "npc.wren", "objectives": [{"type": "reach", "target_id": &"biome.cinder_peaks", "count": 1}], "rewards": [{"type": "item", "item_id": &"item.lantern", "count": 2}, {"type": "xp", "amount": 65}], "sort": 15},
	]
	for spec: Dictionary in side_quests:
		var objectives: Array[Dictionary] = []
		for raw: Dictionary in spec["objectives"]:
			objectives.append({
				"type": raw["type"],
				"target_id": raw["target_id"],
				"count": int(raw["count"]),
				"description_key": "quest.%s.objective.%d" % [String(spec["id"]).substr(6), objectives.size()],
			})
		var rewards: Array[Dictionary] = []
		for raw: Dictionary in spec["rewards"]:
			rewards.append(raw)
		var q: Resource = quest_script.new()
		q.set("id", StringName(spec["id"]))
		q.set("schema_version", 1)
		q.set("title_key", "%s.title" % spec["id"])
		q.set("description_key", "%s.description" % spec["id"])
		q.set("kind", "side")
		q.set("chapter", 0)
		q.set("objectives", objectives)
		q.set("rewards", rewards)
		q.set("turn_in_npc_id", StringName(spec["npc"]))
		q.set("repeatable", false)
		q.set("available_from", "npc")
		q.set("sort_order", int(spec["sort"]))
		_save(q, "quests", spec["id"])

	var notice_specs: Array[Dictionary] = [
		{"id": "quest.notice_hunt_mosslings", "objectives": [{"type": "kill", "target_id": &"enemy.mossling", "count": 3}], "rewards": [{"type": "lumen", "amount": 30}, {"type": "xp", "amount": 25}], "sort": 20},
		{"id": "quest.notice_gather_wood", "objectives": [{"type": "gather", "target_id": &"item.wood_block", "count": 10}], "rewards": [{"type": "lumen", "amount": 25}, {"type": "xp", "amount": 20}], "sort": 21},
		{"id": "quest.notice_cook_meal", "objectives": [{"type": "craft", "target_id": &"recipe.trail_rations", "count": 1}], "rewards": [{"type": "lumen", "amount": 30}, {"type": "xp", "amount": 20}], "sort": 22},
		{"id": "quest.notice_fish_skipper", "objectives": [{"type": "fish", "target_id": &"item.pond_skipper", "count": 2}], "rewards": [{"type": "lumen", "amount": 30}, {"type": "xp", "amount": 25}], "sort": 23},
		{"id": "quest.notice_scout_sunscar", "objectives": [{"type": "reach", "target_id": &"biome.sunscar_desert", "count": 1}], "rewards": [{"type": "lumen", "amount": 35}, {"type": "xp", "amount": 25}], "sort": 24},
		{"id": "quest.notice_deliver_stone", "objectives": [{"type": "gather", "target_id": &"item.stone_block", "count": 8}], "rewards": [{"type": "lumen", "amount": 25}, {"type": "xp", "amount": 20}], "sort": 25},
	]
	for spec: Dictionary in notice_specs:
		var objectives: Array[Dictionary] = []
		for raw: Dictionary in spec["objectives"]:
			objectives.append({
				"type": raw["type"],
				"target_id": raw["target_id"],
				"count": int(raw["count"]),
				"description_key": "quest.%s.objective.%d" % [String(spec["id"]).substr(6), objectives.size()],
			})
		var rewards: Array[Dictionary] = []
		for raw: Dictionary in spec["rewards"]:
			rewards.append(raw)
		var q: Resource = quest_script.new()
		q.set("id", StringName(spec["id"]))
		q.set("schema_version", 1)
		q.set("title_key", "%s.title" % spec["id"])
		q.set("description_key", "%s.description" % spec["id"])
		q.set("kind", "notice")
		q.set("chapter", 0)
		q.set("objectives", objectives)
		q.set("rewards", rewards)
		q.set("repeatable", true)
		q.set("available_from", "board")
		q.set("sort_order", int(spec["sort"]))
		_save(q, "quests", spec["id"])

	var npc_script: Script = load(NPC_SCRIPT)
	var npc_specs: Array[Dictionary] = [
		{"id": "npc.marlow", "role": "innkeeper", "cabin": "cabin.verdant_1", "biome": "biome.verdant_woods", "side": "quest.side_marlow_meals", "shop": [["item.trail_rations", 8, 12], ["item.grilled_skipper", 10, 10], ["item.sunroot_seed", 4, 20], ["item.campfire", 12, 8], ["item.torch", 4, 20]]},
		{"id": "npc.orin", "role": "botanist", "cabin": "cabin.verdant_2", "biome": "biome.verdant_woods", "side": "quest.side_orin_harvest", "shop": [["item.sunroot_seed", 4, 20], ["item.glowbean_seed", 6, 20], ["item.frostberry_seed", 6, 20], ["item.emberpepper_seed", 8, 20], ["item.planter_box", 14, 10], ["item.moss_fiber", 3, 30]]},
		{"id": "npc.tessa", "role": "trader", "cabin": "cabin.sunscar_1", "biome": "biome.sunscar_desert", "side": "quest.side_tessa_caravan", "shop": [["item.wood_block", 5, 50], ["item.stone_block", 5, 50], ["item.chest", 24, 10], ["item.table", 16, 10], ["item.chair", 10, 10], ["item.door", 12, 10]]},
		{"id": "npc.bryn", "role": "blacksmith", "cabin": "cabin.sunscar_2", "biome": "biome.sunscar_desert", "side": "quest.side_bryn_ore", "shop": [["item.driftwood_pickaxe", 18, 4], ["item.barkbound_sword", 60, 5], ["item.barkbound_helm", 50, 5], ["item.barkbound_chest", 70, 5], ["item.stone_block", 5, 30]]},
		{"id": "npc.sable", "role": "alchemist", "cabin": "cabin.frostpeak_1", "biome": "biome.frostpeak_range", "side": "quest.side_sable_reagents", "shop": [["item.minor_healing_potion", 28, 10], ["item.mana_potion", 44, 10], ["item.warming_tonic", 52, 6], ["item.cooling_tonic", 52, 6], ["item.glowcap", 12, 20], ["item.rimebloom", 10, 10]]},
		{"id": "npc.wren", "role": "cartographer", "cabin": "cabin.cinder_1", "biome": "biome.cinder_peaks", "side": "quest.side_wren_shrine", "shop": [["item.lantern", 24, 10], ["item.torch", 4, 30], ["item.sign", 8, 10], ["item.glass_window", 16, 10], ["item.stone_brazier", 20, 6]]},
	]
	for spec: Dictionary in npc_specs:
		var shop_entries: Array[Dictionary] = []
		for entry: Array in spec["shop"]:
			shop_entries.append({"item_id": StringName(entry[0]), "buy_price": int(entry[1]), "stock": int(entry[2])})
		var dialogue: Dictionary = {}
		for key: String in ["greeting_day", "greeting_night", "greeting_rain", "greeting_boss"]:
			dialogue[key] = "%s.dialogue.%s" % [spec["id"], key]
		var npc: Resource = npc_script.new()
		npc.set("id", StringName(spec["id"]))
		npc.set("schema_version", 1)
		npc.set("name_key", "%s.name" % spec["id"])
		npc.set("role", spec["role"])
		npc.set("cabin_id", StringName(spec["cabin"]))
		npc.set("cabin_biome_id", StringName(spec["biome"]))
		npc.set("recruit_dialogue_keys", _arr_str(["%s.recruit.0" % spec["id"], "%s.recruit.1" % spec["id"]]))
		npc.set("side_quest_id", StringName(spec["side"]))
		npc.set("dialogue_keys", dialogue)
		npc.set("shop_entries", shop_entries)
		npc.set("stock_refresh", "daily")
		npc.set("home_radius_tiles", 24)
		_set_tags(npc, ["npc", spec["role"]])
		_save(npc, "npcs", spec["id"])


# --- Recipes -----------------------------------------------------------------

func _recipe(id: String, station: String, inputs: Array, outputs: Array, category: String, sort_order: int, flags: Array = []) -> void:
	var path := "res://data/recipes/%s.tres" % id.replace(".", "_")
	if FileAccess.file_exists(path):
		return
	var script: Script = load(RECIPE_SCRIPT)
	var r: Resource = script.new()
	r.set("id", StringName(id))
	r.set("schema_version", 1)
	r.set("name_key", "%s.name" % id)
	r.set("station_id", StringName(station))
	var ins: Array[Dictionary] = []
	for pair: Array in inputs:
		ins.append({"item_id": StringName(pair[0]), "count": int(pair[1])})
	var outs: Array[Dictionary] = []
	for pair: Array in outputs:
		outs.append({"item_id": StringName(pair[0]), "count": int(pair[1])})
	r.set("inputs", ins)
	r.set("outputs", outs)
	r.set("category", category)
	r.set("sort_order", sort_order)
	if not flags.is_empty():
		_set_tags(r, flags)
	_save(r, "recipes", id)


func _gen_recipes() -> void:
	var order := 60
	for c: Array in [
		["recipe.torch", "station.hand", [["item.wood_block", 1]], [["item.torch", 2]], "misc", []],
		["recipe.wood_wall", "station.hand", [["item.wood_block", 1]], [["item.wood_wall", 1]], "building", []],
		["recipe.wood_fence", "station.hand", [["item.wood_block", 2]], [["item.wood_fence", 2]], "building", []],
		["recipe.wood_platform", "station.hand", [["item.wood_block", 1]], [["item.wood_platform", 2]], "building", []],
		["recipe.sign", "station.hand", [["item.wood_block", 1]], [["item.sign", 1]], "building", []],
		["recipe.chest", "station.workbench", [["item.wood_block", 6], ["item.resin", 1]], [["item.chest", 1]], "building", []],
		["recipe.door", "station.workbench", [["item.wood_block", 3]], [["item.door", 1]], "building", []],
		["recipe.chair", "station.workbench", [["item.wood_block", 2]], [["item.chair", 1]], "building", []],
		["recipe.table", "station.workbench", [["item.wood_block", 4]], [["item.table", 1]], "building", []],
		["recipe.bed", "station.workbench", [["item.wood_block", 4], ["item.moss_fiber", 3]], [["item.bed", 1]], "building", []],
		["recipe.lantern", "station.workbench", [["item.torch", 1], ["item.glowcap", 1]], [["item.lantern", 1]], "building", []],
		["recipe.glass_window", "station.workbench", [["item.sand_block", 2], ["item.ash_block", 1]], [["item.glass_window", 1]], "building", []],
		["recipe.planter_box", "station.workbench", [["item.wood_block", 2], ["item.moss_fiber", 1]], [["item.planter_box", 1]], "building", []],
		["recipe.stone_brazier", "station.workbench", [["item.stone_block", 4], ["item.torch", 1]], [["item.stone_brazier", 1]], "building", []],
		["recipe.stone_wall", "station.workbench", [["item.stone_block", 2]], [["item.stone_wall", 1]], "building", []],
		["recipe.dirt_wall", "station.workbench", [["item.dirt_block", 1]], [["item.dirt_wall", 1]], "building", []],
		["recipe.gloam_wall", "station.hollow_altar", [["item.gloam_rock", 1]], [["item.gloam_wall", 1]], "building", []],
		["recipe.alchemy_table", "station.workbench", [["item.wood_block", 6], ["item.stone_block", 2], ["item.glowcap", 1]], [["item.alchemy_table", 1]], "stations", []],
		["recipe.sunforge", "station.workbench", [["item.stone_block", 8], ["item.sand_block", 4], ["item.torch", 2]], [["item.sunforge", 1]], "stations", []],
		["recipe.rime_loom", "station.workbench", [["item.wood_block", 6], ["item.frost_silk", 2], ["item.stone_block", 4]], [["item.rime_loom", 1]], "stations", []],
		["recipe.cinder_forge", "station.workbench", [["item.stone_block", 8], ["item.basalt_block", 4], ["item.torch", 2]], [["item.cinder_forge", 1]], "stations", []],
		["recipe.hollow_altar", "station.workbench", [["item.gloam_rock", 6], ["item.hollow_shard", 2], ["item.stone_brazier", 1]], [["item.hollow_altar", 1]], "stations", []],
	]:
		_recipe(c[0], c[1], c[2], c[3], c[4], order)
		order += 1

	# Material refinement recipes.
	for c: Array in [
		["recipe.sunbrass_bar", "station.sunforge", [["item.sunstone_ore", 2]], [["item.sunbrass_bar", 1]], "misc"],
		["recipe.frost_silk", "station.rime_loom", [["item.rimebloom", 2]], [["item.frost_silk", 1]], "misc"],
		["recipe.cindersteel_bar", "station.cinder_forge", [["item.ember_ore", 2], ["item.basalt_block", 1]], [["item.cindersteel_bar", 1]], "misc"],
		["recipe.hollow_shard", "station.hollow_altar", [["item.gloamite_ore", 2]], [["item.hollow_shard", 1]], "misc"],
	]:
		_recipe(c[0], c[1], c[2], c[3], c[4], order)
		order += 1

	# Tools and weapons per material set.
	var sets: Array[Dictionary] = [
		{"key": "driftwood", "station": "station.hand", "mats": [["item.wood_block", 3]], "weapon_mat": [["item.wood_block", 2]], "extra": ["item.moss_fiber", 1]},
		{"key": "barkbound", "station": "station.workbench", "mats": [["item.wood_block", 3]], "weapon_mat": [["item.wood_block", 3]], "extra": ["item.stone_block", 2]},
		{"key": "sunbrass", "station": "station.sunforge", "mats": [["item.sunbrass_bar", 3]], "weapon_mat": [["item.sunbrass_bar", 3]], "extra": ["item.sand_block", 2]},
		{"key": "frostforged", "station": "station.rime_loom", "mats": [["item.frost_silk", 3]], "weapon_mat": [["item.frost_silk", 3]], "extra": ["item.frostquartz_ore", 2]},
		{"key": "cindersteel", "station": "station.cinder_forge", "mats": [["item.cindersteel_bar", 3]], "weapon_mat": [["item.cindersteel_bar", 3]], "extra": ["item.ember_ore", 2]},
		{"key": "hollowforged", "station": "station.hollow_altar", "mats": [["item.hollow_shard", 3]], "weapon_mat": [["item.hollow_shard", 3]], "extra": ["item.gloamite_ore", 2]},
	]
	for s: Dictionary in sets:
		var key: String = s["key"]
		var station: String = s["station"]
		for kind: String in ["pickaxe", "axe", "hammer"]:
			_recipe("recipe.%s_%s" % [key, kind], station, s["mats"] + [s["extra"]], [["item.%s_%s" % [key, kind], 1]], "tools", 100 + order % 20)
			order += 1
		if key == "driftwood":
			_recipe("recipe.driftwood_rod", "station.workbench", [["item.wood_block", 2], ["item.moss_fiber", 2]], [["item.driftwood_rod", 1]], "tools", 120)
			order += 1
		for suffix: String in ["sword", "bow", "staff"]:
			_recipe("recipe.%s_%s" % [key, suffix], station, s["weapon_mat"] + [s["extra"]], [["item.%s_%s" % [key, suffix], 1]], "weapons", 130 + order % 20)
			order += 1
		for slot_pair: Array in [["helm", "head"], ["chest", "body"], ["legs", "legs"]]:
			_recipe("recipe.%s_%s" % [key, slot_pair[0]], station, s["mats"] + [s["extra"]], [["item.%s_%s" % [key, slot_pair[0]], 1]], "armor", 150 + order % 20)
			order += 1

	# Hazard-protection accessories (crafted, not boss-locked; chapter 4 gate).
	for c: Array in [
		["recipe.sunbask_mantle", "station.sunforge", [["item.sunbrass_bar", 2], ["item.sand_block", 2]], [["item.sunbask_mantle", 1]], "armor"],
		["recipe.frostward_charm", "station.rime_loom", [["item.frost_silk", 2], ["item.rimebloom", 1]], [["item.frostward_charm", 1]], "armor"],
	]:
		_recipe(c[0], c[1], c[2], c[3], c[4], 185 + order % 10)
		order += 1

	# Meals (7 new; trail_rations exists).
	for c: Array in [
		["recipe.grilled_skipper", [["item.pond_skipper", 1]], [["item.grilled_skipper", 1]]],
		["recipe.sunroot_mash", [["item.sunroot", 2]], [["item.sunroot_mash", 1]]],
		["recipe.glowbean_stew", [["item.glowbean", 2], ["item.glowcap", 1]], [["item.glowbean_stew", 1]]],
		["recipe.frostberry_tart", [["item.frostberry", 2]], [["item.frostberry_tart", 1]]],
		["recipe.emberpepper_skewer", [["item.emberpepper", 1], ["item.ember_ore", 1]], [["item.emberpepper_skewer", 1]]],
		["recipe.moonfin_soup", [["item.moonfin", 1], ["item.glow_moss", 1]], [["item.moonfin_soup", 1]]],
		["recipe.miners_hash", [["item.sunroot", 1], ["item.glowbean", 1]], [["item.miners_hash", 1]]],
	]:
		_recipe(c[0], "station.campfire", c[1], c[2], "cooking", 200 + order % 20)
		order += 1

	# Potions (6).
	for c: Array in [
		["recipe.minor_healing_potion", [["item.glowcap", 1], ["item.moss_fiber", 1]], [["item.minor_healing_potion", 1]]],
		["recipe.healing_potion", [["item.glowcap", 2], ["item.sunroot", 1]], [["item.healing_potion", 1]]],
		["recipe.mana_potion", [["item.glow_moss", 2], ["item.glowbean", 1]], [["item.mana_potion", 1]]],
		["recipe.warming_tonic", [["item.emberpepper", 1], ["item.ice_block", 1]], [["item.warming_tonic", 1]]],
		["recipe.cooling_tonic", [["item.rimebloom", 1], ["item.sand_block", 1]], [["item.cooling_tonic", 1]]],
		["recipe.glow_tonic", [["item.glowcap", 2], ["item.frost_silk", 1]], [["item.glow_tonic", 1]]],
	]:
		_recipe(c[0], "station.alchemy_table", c[1], c[2], "alchemy", 230 + order % 20)
		order += 1
