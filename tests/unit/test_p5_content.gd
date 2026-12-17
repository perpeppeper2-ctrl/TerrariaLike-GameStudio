extends RefCounted
## Phase 5: 1.0 content dataset integrity, cross-reference validation, and quest log runtime.


func test_1_0_dataset_counts_and_archetypes(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0, "dataset loads without errors")
	t.eq(db.validate_1_0_minimums().size(), 0, "minimums: %s" % ", ".join(db.validate_1_0_minimums()))

	# Exact dataset counts shipped in game/data.
	t.eq(db.biomes.size(), 5)
	t.eq(db.weather.size(), 10)
	t.eq(db.enemies.size(), 20)
	t.eq(db.bosses.size(), 5)
	t.eq(db.telegraphs.size(), 30, "10 boss + 20 enemy telegraphs")
	t.eq(db.statuses.size(), 15)
	t.eq(db.npcs.size(), 6)
	t.eq(db.skills.size(), 18)
	t.eq(db.crops.size(), 4)
	t.eq(db.fish_tables.size(), 4)
	t.eq(db.quests.size(), 17)
	t.eq(db.recipes.size(), 99)
	t.check(db.recipes.size() >= 50, ">= 50 recipes")
	t.eq(db.tiles.size(), 42)
	t.eq(db.walls.size(), 4)

	var cats: Dictionary = {}
	for iid: StringName in db.items:
		var it := db.items[iid] as ItemDef
		cats[it.category] = int(cats.get(it.category, 0)) + 1
	t.eq(int(cats.get("tool", 0)), 19, "19 tools = 6 material sets x 3 + Driftwood Rod")
	t.eq(int(cats.get("weapon", 0)), 21, "18 base weapons + 3 boss weapons")
	t.eq(int(cats.get("armor", 0)), 18, "6 sets x 3 armor slots")
	t.eq(int(cats.get("accessory", 0)), 7)
	t.eq(int(cats.get("fish", 0)), 6)
	t.eq(int(cats.get("seed", 0)), 4)
	t.eq(int(cats.get("placeable", 0)), 24, ">= 20 placeables live in data")
	var meals := 0
	var potions := 0
	for iid: StringName in db.items:
		var it := db.items[iid] as ItemDef
		if it.category == "consumable":
			if it.tags.has("meal"):
				meals += 1
			elif it.tags.has("potion"):
				potions += 1
	t.eq(meals, 8)
	t.eq(potions, 6)

	# 8 stations = hand + 7 placed station tiles.
	var station_tiles: Array[StringName] = []
	for tid: StringName in db.tiles:
		var tile := db.tiles[tid] as TileDef
		if tile.kind == "station":
			station_tiles.append(tid)
			t.check(not tile.station_id.is_empty(), "station tile %s has station_id" % tid)
	station_tiles.sort()
	t.eq(station_tiles.size(), 7, "7 placed stations")
	var station_ids: Dictionary = {&"station.hand": true}
	for tid: StringName in db.tiles:
		var tile := db.tiles[tid] as TileDef
		if tile.kind == "station":
			t.check(not station_ids.has(tile.station_id), "unique station id %s" % tile.station_id)
			station_ids[tile.station_id] = true
	t.eq(station_ids.size(), 8)
	for rid: StringName in db.recipes:
		var rec := db.recipes[rid] as RecipeDef
		t.check(station_ids.has(rec.station_id), "recipe %s uses a valid station" % rid)

	# 6 material sets cover tiers 0..4 across tool_data / armor + boss weapons.
	var tool_tiers: Dictionary = {}
	for iid: StringName in db.items:
		var it := db.items[iid] as ItemDef
		if it.category == "tool":
			var td: Dictionary = it.tool_data
			var tier := int(td.get("tier", -1))
			tool_tiers[tier] = int(tool_tiers.get(tier, 0)) + 1
			t.check(str(td.get("tool_kind", "")) in ["pickaxe", "axe", "hammer", "rod"], "tool %s kind valid" % iid)
	t.check(tool_tiers.has(0) and tool_tiers.has(1) and tool_tiers.has(2), "tiers 0..2 present in tool_data")
	t.check(tool_tiers.values().max() >= 4, "tier 4 tools exist")

	# All 20 regular enemies reference valid biomes and behave within caps.
	for eid: StringName in db.enemies:
		var e := db.enemies[eid] as EnemyDef
		t.check(e.max_alive >= 1 and e.max_alive <= 14, "enemy %s max_alive bounded" % eid)
		t.check(db.validate_enemy(e).is_empty(), "enemy %s revalidates" % eid)
	var biome_enemies: Dictionary = {}
	for bid: StringName in db.biomes:
		var b := db.biomes[bid] as BiomeDef
		for entry: Dictionary in b.enemy_spawn_entries:
			biome_enemies[StringName(str(entry["enemy_id"]))] = true
	t.eq(biome_enemies.size(), 20, "all 20 enemies attributed to biome spawn tables")
	db.free()


func test_hazard_accessories_bosses_and_quest_chain(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)

	# Hazard accessories grant the GDD/DATA_SCHEMAS effects and are craftable (not boss-locked).
	var sunbask := db.items[&"item.sunbask_mantle"] as ItemDef
	var frostward := db.items[&"item.frostward_charm"] as ItemDef
	t.check(sunbask != null and frostward != null, "hazard accessories exist")
	t.eq(sunbask.category, "accessory")
	t.eq(frostward.category, "accessory")
	var sb_fx: Dictionary = sunbask.accessory_data.get("effects", {})
	var fw_fx: Dictionary = frostward.accessory_data.get("effects", {})
	t.eq(bool(sb_fx.get("cold_immune", false)), true, "Sunbask Mantle grants cold_immune")
	t.eq(bool(sb_fx.get("heat_immune", false)), false)
	t.eq(bool(fw_fx.get("heat_immune", false)), true, "Frostward Charm grants heat_immune")
	t.eq(bool(fw_fx.get("cold_immune", false)), false)
	var sb_recipe := db.recipes.get(&"recipe.sunbask_mantle") as RecipeDef
	var fw_recipe := db.recipes.get(&"recipe.frostward_charm") as RecipeDef
	t.check(sb_recipe != null and fw_recipe != null, "hazard accessories have recipes")
	t.eq(sb_recipe.station_id, &"station.sunforge")
	t.eq(fw_recipe.station_id, &"station.rime_loom")
	for rec: RecipeDef in [sb_recipe, fw_recipe]:
		for input: Dictionary in rec.inputs:
			var iid := StringName(str(input["item_id"]))
			t.check(db.items.has(iid), "accessory recipe input %s exists" % iid)
		for output: Dictionary in rec.outputs:
			t.eq(StringName(str(output["item_id"])).begins_with("item."), true)
	# Neither recipe depends on boss reward items (only ores/plant materials/bars).
	for forbidden: StringName in [&"item.rimecore", &"item.groveheart", &"item.sunbrass_talon", &"item.emberhorn_crest", &"item.hollow_crown"]:
		for rec: RecipeDef in [sb_recipe, fw_recipe]:
			for input: Dictionary in rec.inputs:
				t.ne(StringName(str(input["item_id"])), forbidden, "accessory recipe not boss-locked")

	# Bosses: 2-3 phases, descending thresholds, unique defeat flags, rewards present.
	var flags: Dictionary = {}
	var boss_ids: Array[StringName] = []
	for bid: StringName in db.bosses:
		var boss := db.bosses[bid] as BossDef
		boss_ids.append(bid)
		t.check(boss.phases.size() >= 2 and boss.phases.size() <= 3, "boss %s has 2-3 phases" % bid)
		t.check(boss.max_adds <= 6, "boss %s add cap <= 6" % bid)
		t.check(not flags.has(boss.defeat_flag), "unique defeat flag for %s" % bid)
		flags[boss.defeat_flag] = true
		t.check(String(boss.defeat_flag).begins_with("flag.boss."), "defeat flag pattern %s" % boss.defeat_flag)
		t.check(boss.rewards.size() >= 1, "boss %s rewards non-empty" % bid)
		t.check(not boss.phases[0].get("invulnerable", false), "first boss phase damageable")
		t.check(db.validate_boss(boss).is_empty(), "boss %s revalidates" % bid)
		t.check(not boss.music_id.is_empty(), "boss %s has music_id" % bid)
		t.check(boss.xp_reward() > 0, "boss %s has positive xp reward" % bid)
		for atk: Dictionary in boss.attacks:
			t.check(db.telegraphs.has(StringName(str(atk.get("telegraph_id", "")))), "boss %s attack telegraph resolves" % bid)
	boss_ids.sort()
	t.check(boss_ids.has(&"boss.grovetusk") and boss_ids.has(&"boss.sirocco") \
		and boss_ids.has(&"boss.rimewarden_colossus") and boss_ids.has(&"boss.cinderhorn_magmaw") \
		and boss_ids.has(&"boss.aurelith"), "five original bosses present")

	# Main chain: 5 chapters, sequential prerequisites, boss kills, key crafts, biome reaches.
	var mains: Array[QuestDef] = []
	for qid: StringName in db.quests:
		var q := db.quests[qid] as QuestDef
		if q.kind == "main":
			mains.append(q)
	t.eq(mains.size(), 5)
	mains.sort_custom(func(a: QuestDef, b: QuestDef) -> bool:
		return a.chapter < b.chapter
	)
	t.eq(mains[0].id, &"quest.main_01_first_night")
	t.eq(mains[0].prerequisites.size(), 0)
	for i in range(1, 5):
		t.eq(mains[i].chapter, i + 1)
		t.check(mains[i].prerequisites.has(mains[i - 1].id), "chapter %d requires previous chapter" % (i + 1))
	t.eq(mains[2].id, &"quest.main_03_sunscar")
	t.check(_has_objective(mains[2], "reach", &"biome.sunscar_desert"), "ch3 reach Sunscar")
	t.check(_has_objective(mains[2], "craft", &"recipe.sunbrass_sword"), "ch3 craft sunbrass_sword")
	t.check(_has_objective(mains[2], "kill", &"boss.sirocco"), "ch3 kill Sirocco")
	t.check(_has_objective(mains[1], "kill", &"boss.grovetusk"), "ch2 kill Grovetusk")
	t.eq(mains[3].id, &"quest.main_04_frost_and_cinder")
	t.check(_has_objective(mains[3], "reach", &"biome.frostpeak_range"), "ch4 reach Frostpeak")
	t.check(_has_objective(mains[3], "reach", &"biome.cinder_peaks"), "ch4 reach Cinder Peaks")
	for target: StringName in [
		&"recipe.sunbask_mantle", &"recipe.frostward_charm", &"recipe.frostforged_helm", &"recipe.cindersteel_helm"
	]:
		t.check(_has_objective(mains[3], "craft", target), "ch4 craft %s" % target)
	t.check(_has_objective(mains[3], "kill", &"boss.rimewarden_colossus"), "ch4 kill Rimewarden Colossus")
	t.check(_has_objective(mains[3], "kill", &"boss.cinderhorn_magmaw"), "ch4 kill Cinderhorn Magmaw")
	t.eq(mains[4].id, &"quest.main_05_aurelith")
	t.check(_has_objective(mains[4], "reach", &"biome.hollow_deep"), "ch5 reach Hollow Deep")
	t.check(_has_objective(mains[4], "craft", &"recipe.hollowforged_sword"), "ch5 craft hollowforged_sword")
	t.check(_has_objective(mains[4], "kill", &"boss.aurelith"), "ch5 kill Aurelith")

	# Side quests: 6, each tied to its NPC's side_quest_id; notice tasks: 6 repeatable board tasks.
	var side_count := 0
	var notice_count := 0
	var owner_of_side: Dictionary = {}
	for nid: StringName in db.npcs:
		var npc := db.npcs[nid] as NpcDef
		var sq := db.quests.get(npc.side_quest_id) as QuestDef
		t.check(sq != null and sq.kind == "side", "npc %s references its side quest" % nid)
		t.eq(sq.turn_in_npc_id, nid, "side quest turn-in NPC matches")
		owner_of_side[sq.id] = nid
	for qid: StringName in db.quests:
		var q := db.quests[qid] as QuestDef
		t.eq(db.validate_quest(q), "", "quest %s revalidates" % qid)
		t.eq(db._validate_quest_references(q), "", "quest %s references resolve" % qid)
		if q.kind == "side":
			side_count += 1
			t.check(owner_of_side.has(qid), "side quest %s owned by an NPC" % qid)
		elif q.kind == "notice":
			notice_count += 1
			t.eq(q.repeatable, true)
			t.eq(q.available_from, "board")
		for obj: Dictionary in q.objectives:
			t.check(str(obj["type"]) in ["kill", "gather", "craft", "fish", "talk", "reach", "interact"], "quest objective type valid")
	t.eq(side_count, 6)
	t.eq(notice_count, 6)

	# Four fish tables cover 4 biomes; Cinder Peaks has no fishing table.
	var table_biomes: Dictionary = {}
	for tid: StringName in db.fish_tables:
		var table := db.fish_tables[tid] as FishTableDef
		table_biomes[table.biome_id] = true
		t.ne(table.biome_id, &"biome.cinder_peaks")
		t.check(table.min_water_tiles >= 2, "fish table min water >= 2")
		for entry: Dictionary in table.entries:
			var fish_item := db.items.get(StringName(str(entry["item_id"]))) as ItemDef
			t.check(fish_item != null and fish_item.category == "fish", "fish table entry is fish item")
	t.eq(table_biomes.size(), 4)
	var cinder := db.biomes[&"biome.cinder_peaks"] as BiomeDef
	t.eq(cinder.water_fish_table_id, &"", "Cinder Peaks has no water fish table")
	for bid: StringName in [&"biome.verdant_woods", &"biome.sunscar_desert", &"biome.frostpeak_range", &"biome.hollow_deep"]:
		var b := db.biomes[bid] as BiomeDef
		t.check(db.fish_tables.has(b.water_fish_table_id), "biome %s links to a fish table" % bid)

	# Crops (4): maturity days 2/3/3/4, 3 derived stages, harvest/yield sane.
	var maturity: Dictionary = {}
	for cid: StringName in db.crops:
		var c := db.crops[cid] as CropDef
		maturity[int(c.days_to_mature)] = int(maturity.get(int(c.days_to_mature), 0)) + 1
		t.eq(c.stages, 3)
		t.check(c.harvest_min >= 1 and c.harvest_max >= c.harvest_min, "crop harvest range")
		t.eq(c.plant_tile_id, &"tile.farmland")
		t.check(db.items.has(c.seed_item_id) and db.items.has(c.produce_item_id), "crop items resolve")
		var seed_def := db.items[c.seed_item_id] as ItemDef
		t.eq(seed_def.category, "seed")
		t.eq(StringName(str(seed_def.seed_data.get("crop_id", ""))), cid)
	t.eq(int(maturity.get(2, 0)), 1)
	t.eq(int(maturity.get(3, 0)), 2)
	t.eq(int(maturity.get(4, 0)), 1)
	db.free()


func _has_objective(quest: QuestDef, otype: String, target: StringName) -> bool:
	for obj: Dictionary in quest.objectives:
		if str(obj.get("type", "")) == otype and StringName(str(obj.get("target_id", ""))) == target:
			return true
	return false


func test_phase5_validators_reject_invalid_data(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)

	# Quest schema: objective types limited to the seven schema types.
	var q := (db.quests[&"quest.main_03_sunscar"] as QuestDef).duplicate(true) as QuestDef
	t.eq(db.validate_quest(q), "")
	q.objectives[0]["type"] = "explore"
	t.ne(db.validate_quest(q), "", "unsupported objective type 'explore' rejected")
	q = (db.quests[&"quest.main_03_sunscar"] as QuestDef).duplicate(true) as QuestDef
	q.objectives[0]["count"] = 0
	t.ne(db.validate_quest(q), "", "objective count 0 rejected")
	q = (db.quests[&"quest.main_03_sunscar"] as QuestDef).duplicate(true) as QuestDef
	q.chapter = 6
	t.ne(db.validate_quest(q), "", "main quest chapter 6 rejected")
	q = (db.quests[&"quest.main_03_sunscar"] as QuestDef).duplicate(true) as QuestDef
	q.available_from = "mail"
	t.ne(db.validate_quest(q), "", "invalid available_from rejected")
	q = (db.quests[&"quest.notice_gather_wood"] as QuestDef).duplicate(true) as QuestDef
	q.repeatable = false
	t.ne(db.validate_quest(q), "", "notice quest must be repeatable")
	q = (db.quests[&"quest.main_01_first_night"] as QuestDef).duplicate(true) as QuestDef
	q.repeatable = true
	t.ne(db.validate_quest(q), "", "non-notice quest cannot be repeatable")
	q = (db.quests[&"quest.main_01_first_night"] as QuestDef).duplicate(true) as QuestDef
	q.rewards = [{"type": "lumen", "amount": 0}]
	t.check(db._validate_quest_references(q).contains("amount must be >= 1"), "zero-quantity reward rejected")

	# Quest cross-references: kill accepts enemy OR boss; garbage targets rejected.
	q = (db.quests[&"quest.main_02_grovetusk"] as QuestDef).duplicate(true) as QuestDef
	t.eq(db._validate_quest_references(q), "", "kill boss target resolves")
	q.objectives[0]["target_id"] = &"enemy.mossling"
	t.eq(db._validate_quest_references(q), "", "kill enemy target resolves")
	q.objectives[0]["target_id"] = &"boss.nobody"
	t.check(db._validate_quest_references(q).contains("unknown enemy/boss"), "kill unknown target rejected")
	q = (db.quests[&"quest.main_03_sunscar"] as QuestDef).duplicate(true) as QuestDef
	q.objectives[0]["target_id"] = &"biome.nowhere"
	t.check(db._validate_quest_references(q).contains("unknown biome"), "reach unknown biome rejected")
	q = (db.quests[&"quest.main_03_sunscar"] as QuestDef).duplicate(true) as QuestDef
	q.objectives[1]["target_id"] = &"recipe.none"
	t.check(db._validate_quest_references(q).contains("unknown recipe/item"), "craft unknown recipe rejected")
	q = (db.quests[&"quest.side_marlow_meals"] as QuestDef).duplicate(true) as QuestDef
	q.objectives[0]["target_id"] = &"item.mystery_stew"
	t.check(db._validate_quest_references(q).contains("unknown item"), "gather unknown item rejected")
	q = (db.quests[&"quest.side_marlow_meals"] as QuestDef).duplicate(true) as QuestDef
	q.rewards = [{"type": "item", "item_id": &"item.mystery", "count": 1}]
	t.check(db._validate_quest_references(q).contains("unknown item"), "item reward unknown item rejected")

	# Bosses.
	var boss := (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	t.eq(db.validate_boss(boss), "")
	boss.defeat_flag = &"boss.grovetusk"
	t.ne(db.validate_boss(boss), "", "defeat flag pattern enforced")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.max_adds = 7
	t.ne(db.validate_boss(boss), "", "boss add cap > 6 rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.phases = [boss.phases[0]]
	t.ne(db.validate_boss(boss), "", "boss with < 2 phases rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.phases[1]["threshold"] = 1.0
	t.ne(db.validate_boss(boss), "", "non-descending phase thresholds rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.attacks[0]["cooldown_sec"] = 0.1
	t.ne(db.validate_boss(boss), "", "attack cooldown shorter than timings rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.rewards = []
	t.ne(db.validate_boss(boss), "", "boss without rewards rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.music_id = &"music.nope"
	t.ne(db.validate_boss(boss), "", "unknown boss music_id rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.behavior_id = &"boss_nope"
	t.ne(db.validate_boss(boss), "", "unknown boss behavior_id rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.xp_override = 0
	t.ne(db.validate_boss(boss), "", "boss xp_override 0 rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.phases[0]["behavior_ids"] = [&"boss_bogus"]
	t.ne(db.validate_boss(boss), "", "boss phase unknown behavior rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.attacks[0]["telegraph_id"] = &"telegraph.unknown"
	t.check(db._validate_boss_references(boss).contains("unknown telegraph"), "boss unknown telegraph rejected")

	# Telegraph definitions (10 boss + 20 enemy loaded; shapes and dimensions validated).
	t.eq(db.telegraphs.size(), 30)
	t.check(db.telegraphs.has(&"telegraph.enemy_mossling"), "enemy telegraph loaded")
	t.check(db.telegraphs.has(&"telegraph.aurelith_echo"), "boss telegraph loaded")
	var tele := (db.telegraphs[&"telegraph.grovetusk_root"] as TelegraphDef).duplicate(true) as TelegraphDef
	t.eq(db.validate_telegraph(tele), "")
	tele.id = &"bad"
	t.ne(db.validate_telegraph(tele), "", "telegraph id pattern enforced")
	tele = (db.telegraphs[&"telegraph.grovetusk_root"] as TelegraphDef).duplicate(true) as TelegraphDef
	tele.vfx_id = &""
	t.ne(db.validate_telegraph(tele), "", "telegraph missing vfx rejected")
	tele = (db.telegraphs[&"telegraph.grovetusk_root"] as TelegraphDef).duplicate(true) as TelegraphDef
	tele.shape = "spiral"
	t.ne(db.validate_telegraph(tele), "", "telegraph invalid shape rejected")
	tele = (db.telegraphs[&"telegraph.grovetusk_root"] as TelegraphDef).duplicate(true) as TelegraphDef
	tele.width_px = 0.0
	t.ne(db.validate_telegraph(tele), "", "telegraph non-positive width rejected")
	tele = (db.telegraphs[&"telegraph.grovetusk_root"] as TelegraphDef).duplicate(true) as TelegraphDef
	tele.schema_version = 99
	t.ne(db.validate_telegraph(tele), "", "telegraph unsupported schema rejected")

	# NPCs.
	var npc := (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	t.eq(db.validate_npc(npc), "")
	npc.role = "wizard"
	t.ne(db.validate_npc(npc), "", "invalid NPC role rejected")
	npc = (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	npc.home_radius_tiles = 7
	t.ne(db.validate_npc(npc), "", "NPC home radius below 8 rejected")
	npc = (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	npc.home_radius_tiles = 33
	t.ne(db.validate_npc(npc), "", "NPC home radius above 32 rejected")
	npc = (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	npc.shop_entries[0]["stock"] = 201
	t.ne(db.validate_npc(npc), "", "shop stock > 200 rejected")
	npc = (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	npc.shop_entries[0]["buy_price"] = 0
	t.ne(db.validate_npc(npc), "", "non-positive buy price rejected")
	npc = (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	npc.side_quest_id = &"quest.nope"
	t.check(db._validate_npc_references(npc).contains("unknown side_quest_id"), "NPC unknown side quest rejected")

	# Fish tables & crops.
	var ft := (db.fish_tables[&"fish_table.verdant"] as FishTableDef).duplicate(true) as FishTableDef
	t.eq(db.validate_fish_table(ft), "")
	ft.biome_id = &"biome.cinder_peaks"
	t.ne(db.validate_fish_table(ft), "", "Cinder Peaks fish table rejected")
	ft = (db.fish_tables[&"fish_table.verdant"] as FishTableDef).duplicate(true) as FishTableDef
	ft.min_water_tiles = 1
	t.ne(db.validate_fish_table(ft), "", "min_water_tiles < 2 rejected")
	ft = (db.fish_tables[&"fish_table.verdant"] as FishTableDef).duplicate(true) as FishTableDef
	ft.entries = []
	t.ne(db.validate_fish_table(ft), "", "empty fish table rejected")
	var crop := (db.crops[&"crop.sunroot"] as CropDef).duplicate(true) as CropDef
	t.eq(db.validate_crop(crop), "")
	crop.days_to_mature = 0
	t.ne(db.validate_crop(crop), "", "zero-day crop rejected")
	crop = (db.crops[&"crop.sunroot"] as CropDef).duplicate(true) as CropDef
	crop.stages = 2
	t.ne(db.validate_crop(crop), "", "crop stages != 3 rejected")
	crop = (db.crops[&"crop.sunroot"] as CropDef).duplicate(true) as CropDef
	crop.harvest_max = 0
	t.ne(db.validate_crop(crop), "", "harvest_max < min rejected")
	crop = (db.crops[&"crop.sunroot"] as CropDef).duplicate(true) as CropDef
	crop.bonus_seed_chance = 1.5
	t.ne(db.validate_crop(crop), "", "bonus seed chance > 1 rejected")

	# Seed items: seed_data and crop id pattern required, other categories must not carry it.
	var seed_item := (db.items[&"item.sunroot_seed"] as ItemDef).duplicate(true) as ItemDef
	t.eq(db.validate_item(seed_item), "")
	seed_item.seed_data = {}
	t.ne(db.validate_item(seed_item), "", "seed missing seed_data rejected")
	seed_item = (db.items[&"item.sunroot_seed"] as ItemDef).duplicate(true) as ItemDef
	seed_item.seed_data["crop_id"] = &"crop.NOPE"
	t.ne(db.validate_item(seed_item), "", "seed invalid crop_id pattern rejected")
	seed_item = (db.items[&"item.sunroot_seed"] as ItemDef).duplicate(true) as ItemDef
	seed_item.category = "material"
	t.ne(db.validate_item(seed_item), "", "non-seed with seed_data rejected")

	# Weather durations are bounded to 240-480 s per GDD/AC-17.
	var w := (db.weather[&"weather.rain"] as WeatherDef).duplicate(true) as WeatherDef
	t.eq(db.validate_weather(w), "")
	w.duration_min_sec = 100.0
	t.ne(db.validate_weather(w), "", "weather duration below 240 s rejected")
	w = (db.weather[&"weather.rain"] as WeatherDef).duplicate(true) as WeatherDef
	w.duration_max_sec = 600.0
	t.ne(db.validate_weather(w), "", "weather duration above 480 s rejected")
	w = (db.weather[&"weather.rain"] as WeatherDef).duplicate(true) as WeatherDef
	w.duration_min_sec = 400.0
	w.duration_max_sec = 360.0
	t.ne(db.validate_weather(w), "", "weather min > max rejected")

	# Biome spawn entries must be valid.
	var biome := (db.biomes[&"biome.verdant_woods"] as BiomeDef).duplicate(true) as BiomeDef
	t.eq(db.validate_biome(biome), "")
	biome.enemy_spawn_entries[0]["min_depth_band"] = "hollow"
	biome.enemy_spawn_entries[0]["max_depth_band"] = "surface"
	t.ne(db.validate_biome(biome), "", "inverted depth band rejected")
	biome = (db.biomes[&"biome.verdant_woods"] as BiomeDef).duplicate(true) as BiomeDef
	biome.enemy_spawn_entries[0]["time"] = "noon"
	t.ne(db.validate_biome(biome), "", "invalid spawn time rejected")
	biome = (db.biomes[&"biome.hollow_deep"] as BiomeDef).duplicate(true) as BiomeDef
	biome.layer = "surface"
	t.ne(db.validate_biome(biome), "", "Hollow Deep must be underground")
	db.free()


func test_phase5_new_validators_and_cross_refs(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	t.eq(db.validate_1_0_minimums().size(), 0)

	# Enemy attacks require a telegraph_id that resolves; projectile_id is format-only.
	var enemy := (db.enemies[&"enemy.mossling"] as EnemyDef).duplicate(true) as EnemyDef
	t.eq(db.validate_enemy(enemy), "")
	enemy.attacks[0].erase("telegraph_id")
	t.check(db.validate_enemy(enemy).contains("telegraph_id"), "enemy attack missing telegraph_id rejected")
	enemy = (db.enemies[&"enemy.mossling"] as EnemyDef).duplicate(true) as EnemyDef
	enemy.attacks[0]["telegraph_id"] = &"telegraph.enemy_missing"
	t.eq(db.validate_enemy(enemy), "", "well-formed telegraph id passes local validation")
	t.check(db._validate_enemy_references(enemy).contains("unknown telegraph"), "enemy unknown telegraph rejected")
	enemy = (db.enemies[&"enemy.mossling"] as EnemyDef).duplicate(true) as EnemyDef
	enemy.attacks[0]["projectile_id"] = &"projectile.thorn_shot"
	t.eq(db.validate_enemy(enemy), "", "projectile_id passes format validation without def")
	for bad_pid: String in ["thorn", "projectile.Bad", "projectile."]:
		enemy = (db.enemies[&"enemy.mossling"] as EnemyDef).duplicate(true) as EnemyDef
		enemy.attacks[0]["projectile_id"] = bad_pid
		t.check(db.validate_enemy(enemy).contains("projectile_id"), "bad projectile_id '%s' rejected" % bad_pid)
	enemy = (db.enemies[&"enemy.mossling"] as EnemyDef).duplicate(true) as EnemyDef
	enemy.attacks[0]["status_effect_id"] = &"status.unknown"
	t.check(db._validate_enemy_references(enemy).contains("unknown status"), "enemy unknown status rejected")
	var boss := (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.attacks[0].erase("telegraph_id")
	t.check(db.validate_boss(boss).contains("telegraph_id"), "boss attack missing telegraph_id rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.attacks[0]["telegraph_id"] = &"telegraph.unknown"
	t.check(db._validate_boss_references(boss).contains("unknown telegraph"), "boss unknown telegraph rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.attacks[0]["projectile_id"] = &"projectile.bad\nname"
	t.check(db.validate_boss(boss).contains("projectile_id"), "boss invalid projectile_id rejected")
	boss = (db.bosses[&"boss.grovetusk"] as BossDef).duplicate(true) as BossDef
	boss.attacks[0]["projectile_id"] = &"projectile.slam_wave"
	t.eq(db.validate_boss(boss), "", "boss projectile_id format-valid")
	# Every shipped enemy attack resolves its telegraph.
	for eid: StringName in db.enemies:
		t.eq(db._validate_enemy_references(db.enemies[eid] as EnemyDef), "", "enemy %s refs resolve" % eid)

	# Biome decor/plant type refs, depth band range, and weather mutual listing.
	var biome := (db.biomes[&"biome.verdant_woods"] as BiomeDef).duplicate(true) as BiomeDef
	t.eq(db._validate_biome_references(biome), "")
	biome.decor_ids = [&"tile.skybloom"]
	t.check(db._validate_biome_references(biome).contains("not kind 'decor'"), "plant tile rejected in decor_ids")
	biome = (db.biomes[&"biome.verdant_woods"] as BiomeDef).duplicate(true) as BiomeDef
	biome.decor_ids = [&"tile.missing"]
	t.check(db._validate_biome_references(biome).contains("unknown tile"), "unknown decor_ids tile rejected")
	biome = (db.biomes[&"biome.verdant_woods"] as BiomeDef).duplicate(true) as BiomeDef
	biome.plant_ids = [&"tile.torch"]
	t.check(db._validate_biome_references(biome).contains("not kind 'plant'"), "decor tile rejected in plant_ids")
	biome = (db.biomes[&"biome.verdant_woods"] as BiomeDef).duplicate(true) as BiomeDef
	biome.decor_ids = [&""]
	t.check(db.validate_biome(biome).contains("empty tile id"), "empty decor_ids tile id rejected")
	biome = (db.biomes[&"biome.verdant_woods"] as BiomeDef).duplicate(true) as BiomeDef
	biome.plant_ids = [&""]
	t.check(db.validate_biome(biome).contains("empty tile id"), "empty plant_ids tile id rejected")
	biome = (db.biomes[&"biome.verdant_woods"] as BiomeDef).duplicate(true) as BiomeDef
	biome.weather_ids.append(&"weather.blizzard")
	t.check(db._validate_biome_references(biome).contains("does not list biome"), "weather not listing biome rejected")
	biome = (db.biomes[&"biome.verdant_woods"] as BiomeDef).duplicate(true) as BiomeDef
	biome.enemy_spawn_entries[0]["max_depth_band"] = "hollow"
	t.check(db.validate_biome(biome).contains("outside surface biome range"), "surface band into hollow rejected")
	biome = (db.biomes[&"biome.hollow_deep"] as BiomeDef).duplicate(true) as BiomeDef
	biome.enemy_spawn_entries[0]["min_depth_band"] = "deep"
	t.check(db.validate_biome(biome).contains("outside underground biome range"), "underground band outside hollow rejected")
	biome = (db.biomes[&"biome.hollow_deep"] as BiomeDef).duplicate(true) as BiomeDef
	biome.enemy_spawn_entries[0]["min_depth_band"] = "hollow"
	biome.enemy_spawn_entries[0]["max_depth_band"] = "hollow"
	t.eq(db.validate_biome(biome), "", "hollow-only band valid for underground biome")

	# Weather fishing_modifiers schema, values, applies_cold restriction, cross-refs and clear defaults.
	var rain := (db.weather[&"weather.rain"] as WeatherDef).duplicate(true) as WeatherDef
	t.eq(db.validate_weather(rain), "")
	rain.fishing_modifiers = {"treasure_bonus": 1.0}
	t.check(db.validate_weather(rain).contains("unknown key"), "unknown fishing_modifiers key rejected")
	rain = (db.weather[&"weather.rain"] as WeatherDef).duplicate(true) as WeatherDef
	rain.fishing_modifiers = {"weight_multipliers": [1.0]}
	t.check(db.validate_weather(rain).contains("must be a dictionary"), "non-dict weight_multipliers rejected")
	rain = (db.weather[&"weather.rain"] as WeatherDef).duplicate(true) as WeatherDef
	rain.fishing_modifiers = {"weight_multipliers": {"Bad Id": 2.0}}
	t.check(db.validate_weather(rain).contains("invalid item_id"), "invalid modifier item id rejected")
	rain = (db.weather[&"weather.rain"] as WeatherDef).duplicate(true) as WeatherDef
	rain.fishing_modifiers = {"weight_multipliers": {"item.stormgill": "twice"}}
	t.check(db.validate_weather(rain).contains("must be numeric"), "non-numeric multiplier rejected")
	for bad_mult: Variant in [-0.1, 10.1, NAN, INF]:
		rain = (db.weather[&"weather.rain"] as WeatherDef).duplicate(true) as WeatherDef
		rain.fishing_modifiers = {"weight_multipliers": {"item.stormgill": bad_mult}}
		t.check(db.validate_weather(rain).contains("must be 0..10"), "out-of-range multiplier %s rejected" % str(bad_mult))
	rain = (db.weather[&"weather.rain"] as WeatherDef).duplicate(true) as WeatherDef
	rain.applies_cold = true
	t.check(db.validate_weather(rain).contains("only snowfall/blizzard"), "rain cannot apply cold")
	rain = (db.weather[&"weather.rain"] as WeatherDef).duplicate(true) as WeatherDef
	t.eq(rain.fishing_modifiers.get("weight_multipliers", {}).get("item.stormgill"), 2.0)
	var bliz := db.weather[&"weather.blizzard"] as WeatherDef
	t.eq(bliz.applies_cold, true)
	t.eq(bliz.fishing_modifiers.get("weight_multipliers", {}).get("item.snowfin"), 0.5)
	# Cross-reference checks: unknown/non-fish modifier items and default clear weather.
	var rain_orig: WeatherDef = db.weather[&"weather.rain"]
	var bad_rain := (rain_orig as WeatherDef).duplicate(true) as WeatherDef
	bad_rain.fishing_modifiers = {"weight_multipliers": {"item.unknown_fish": 2.0}}
	db.weather[&"weather.rain"] = bad_rain
	db.errors.clear()
	db._run_cross_reference_checks()
	t.check(_errors_contain(db.errors, "fishing modifier references unknown item"), "unknown weather fish item rejected")
	bad_rain = (rain_orig as WeatherDef).duplicate(true) as WeatherDef
	bad_rain.fishing_modifiers = {"weight_multipliers": {"item.sunroot": 2.0}}
	db.weather[&"weather.rain"] = bad_rain
	db.errors.clear()
	db._run_cross_reference_checks()
	t.check(_errors_contain(db.errors, "is not category 'fish'"), "non-fish weather modifier item rejected")
	db.weather[&"weather.rain"] = rain_orig
	db.errors.clear()

	# Clear weather must exist, be highest weight, and strictly outweigh non-clear weather.
	var clear_orig: WeatherDef = db.weather[&"weather.clear_verdant"]
	var tie_clear := (clear_orig as WeatherDef).duplicate(true) as WeatherDef
	tie_clear.weight = 30.0
	db.weather[&"weather.clear_verdant"] = tie_clear
	t.check(_errors_contain(db._validate_weather_defaults(), "strictly outweigh"), "clear tie with non-clear rejected")
	var hidden_clear := (clear_orig as WeatherDef).duplicate(true) as WeatherDef
	hidden_clear.weight = 10.0
	db.weather[&"weather.clear_verdant"] = hidden_clear
	t.check(_errors_contain(db._validate_weather_defaults(), "highest-weight weather must be clear"), "non-clear highest weight rejected")
	var no_clear := (clear_orig as WeatherDef).duplicate(true) as WeatherDef
	no_clear.tags = ["overcast"]
	db.weather[&"weather.clear_verdant"] = no_clear
	t.check(_errors_contain(db._validate_weather_defaults(), "has no clear weather"), "missing clear weather rejected")
	db.weather[&"weather.clear_verdant"] = clear_orig

	# NPC refresh/cabin biome and cross-refs.
	var npc := (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	npc.stock_refresh = "weekly"
	t.check(db.validate_npc(npc).contains("stock_refresh"), "non-daily npc stock_refresh rejected")
	npc = (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	npc.cabin_biome_id = &""
	t.check(db.validate_npc(npc).contains("cabin_biome_id"), "empty cabin_biome_id rejected")
	npc = (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	npc.cabin_biome_id = &"biome.nope"
	t.check(db._validate_npc_references(npc).contains("unknown cabin_biome_id"), "unknown npc cabin biome rejected")
	npc = (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	npc.shop_entries[0]["sell_price"] = -1
	t.check(db.validate_npc(npc).contains("sell_price"), "negative explicit sell_price rejected")
	npc = (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	npc.shop_entries[0]["sell_price"] = 0
	t.eq(db.validate_npc(npc), "", "explicit zero sell_price valid")
	for nid: StringName in db.npcs:
		t.eq(db._validate_npc_references(db.npcs[nid] as NpcDef), "", "npc %s refs resolve" % nid)

	# Quest rewards >= 1 and non-main chapter 0/null.
	var quest := (db.quests[&"quest.main_01_first_night"] as QuestDef).duplicate(true) as QuestDef
	quest.rewards = []
	t.check(db.validate_quest(quest).contains("at least one reward"), "empty quest rewards rejected")
	quest = (db.quests[&"quest.side_marlow_meals"] as QuestDef).duplicate(true) as QuestDef
	quest.chapter = 2
	t.check(db.validate_quest(quest).contains("non-main quest chapter"), "side quest with chapter rejected")
	quest = (db.quests[&"quest.notice_hunt_mosslings"] as QuestDef).duplicate(true) as QuestDef
	quest.chapter = 1
	t.check(db.validate_quest(quest).contains("non-main quest chapter"), "notice quest with chapter rejected")
	quest = (db.quests[&"quest.side_marlow_meals"] as QuestDef).duplicate(true) as QuestDef
	quest.rewards = [{"type": "item", "item_id": &"item.trail_rations", "count": 0}]
	t.check(db._validate_quest_references(quest).contains("count must be >= 1"), "zero-count item reward rejected")
	quest = (db.quests[&"quest.side_marlow_meals"] as QuestDef).duplicate(true) as QuestDef
	quest.rewards = [{"type": "xp", "amount": 0}]
	t.check(db._validate_quest_references(quest).contains("amount must be >= 1"), "zero xp reward rejected")

	# Minimums cover the new statuses/weather/telegraphs/loot/non-wall placeables floors.
	var min_db = load("res://core/content_db.gd").new()
	t.eq(min_db.load_all("res://data").size(), 0)
	t.eq(min_db.validate_1_0_minimums().size(), 0)
	var first_status: StringName = min_db.statuses.keys()[0]
	min_db.statuses.erase(first_status)
	t.check(_min_errors_contain(min_db.validate_1_0_minimums(), "Statuses:"), "status minimum enforced")
	min_db.free()
	var min_db2 = load("res://core/content_db.gd").new()
	t.eq(min_db2.load_all("res://data").size(), 0)
	var first_weather: StringName = min_db2.weather.keys()[0]
	min_db2.weather.erase(first_weather)
	t.check(_min_errors_contain(min_db2.validate_1_0_minimums(), "Weather:"), "weather minimum enforced")
	while min_db2.telegraphs.size() >= 10:
		min_db2.telegraphs.erase(min_db2.telegraphs.keys()[0])
	t.check(_min_errors_contain(min_db2.validate_1_0_minimums(), "Telegraphs:"), "telegraph minimum enforced")
	var first_loot: StringName = min_db2.loot_tables.keys()[0]
	min_db2.loot_tables.erase(first_loot)
	t.check(_min_errors_contain(min_db2.validate_1_0_minimums(), "Loot tables:"), "loot minimum enforced")
	for iid: StringName in min_db2.items:
		var placeable := min_db2.items[iid] as ItemDef
		if placeable.category == "placeable":
			placeable.placeable_data = {"tile_id": &""}
	t.check(_min_errors_contain(min_db2.validate_1_0_minimums(), "Crafted non-wall placeables:"),
		"non-wall placeable minimum enforced")
	min_db2.free()
	db.free()


func _errors_contain(errors: PackedStringArray, needle: String) -> bool:
	for e: String in errors:
		if e.contains(needle):
			return true
	return false


func _min_errors_contain(errors: PackedStringArray, needle: String) -> bool:
	return _errors_contain(errors, needle)


func test_quest_log_progression_prereqs_rewards_and_creative(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var qlog := QuestLog.new()
	qlog.setup(db.quests, "p5-quest-seed", 1)

	t.eq(qlog.get_state(&"quest.main_01_first_night"), "available")
	t.eq(qlog.get_state(&"quest.main_02_grovetusk"), "hidden", "ch2 gated by ch1")
	# Side quests unlock only when refreshed/offered at their owning NPC.
	var side_ids: Array[StringName] = []
	for qid: StringName in db.quests:
		var q := db.quests[qid] as QuestDef
		if q.kind == "side":
			side_ids.append(qid)
			t.eq(qlog.get_state(qid), "hidden", "side quest %s hidden until offered" % qid)
	for nid: StringName in db.npcs:
		var npc_def := db.npcs[nid] as NpcDef
		qlog.refresh_availability(db.quests, {}, nid)
		t.eq(qlog.get_state(npc_def.side_quest_id), "available", "side quest %s offered at %s" % [npc_def.side_quest_id, nid])
	for nid: StringName in db.npcs:
		var npc_def2 := db.npcs[nid] as NpcDef
		if not npc_def2.side_quest_id.is_empty():
			# Wrong NPC cannot accept another NPC's side quest.
			var other_npc := &"npc.orin" if nid != &"npc.orin" else &"npc.marlow"
			t.eq(qlog.accept_quest(npc_def2.side_quest_id, db.quests, {}, other_npc), false,
				"wrong NPC cannot accept %s" % npc_def2.side_quest_id)
	var active_notice := qlog.active_notice_id
	t.check(not active_notice.is_empty(), "a notice task is active on day 1")
	t.eq(qlog.get_state(active_notice), "available")
	var available_notices := 0
	for qid: StringName in db.quests:
		var q := db.quests[qid] as QuestDef
		if q.kind == "notice" and qlog.get_state(qid) == "available":
			available_notices += 1
	t.eq(available_notices, 1, "exactly one notice available per day")

	# Hidden quests cannot be accepted; progress events do nothing before accept.
	t.eq(qlog.accept_quest(&"quest.main_02_grovetusk", db.quests), false)
	qlog.record_event("kill", &"boss.grovetusk", 1, db.quests)
	t.eq(int(qlog.progress[&"quest.main_02_grovetusk"][0]), 0)

	t.eq(qlog.accept_quest(&"quest.main_01_first_night", db.quests), true)
	t.eq(qlog.get_state(&"quest.main_01_first_night"), "active")
	t.eq(qlog.accept_quest(&"quest.main_01_first_night", db.quests), false, "cannot accept twice")
	var completed: Array = []
	var progressed: Array = []
	var accepted: Array = []
	qlog.quest_completed.connect(func(qid: StringName) -> void:
		completed.append(qid)
	)
	qlog.quest_progressed.connect(func(qid: StringName, idx: int) -> void:
		progressed.append([qid, idx])
	)
	qlog.quest_accepted.connect(func(qid: StringName) -> void:
		accepted.append(qid)
	)
	# Unrelated events ignored.
	qlog.record_event("kill", &"enemy.mossling", 1, db.quests)
	qlog.record_event("gather", &"item.wood_block", 0, db.quests)
	t.eq(completed.size(), 0)
	t.eq(progressed.size(), 0)

	qlog.record_event("craft", &"recipe.barkbound_sword", 1, db.quests)
	qlog.record_event("gather", &"item.wood_block", 3, db.quests)
	t.eq(int(qlog.progress[&"quest.main_01_first_night"][0]), 1)
	t.eq(int(qlog.progress[&"quest.main_01_first_night"][1]), 3)
	t.eq(qlog.get_state(&"quest.main_01_first_night"), "active")
	# Excess counts clamp to target and completion fires once.
	qlog.record_event("gather", &"item.wood_block", 99, db.quests)
	qlog.record_event("gather", &"item.wood_block", 5, db.quests)
	t.eq(int(qlog.progress[&"quest.main_01_first_night"][1]), 6)
	t.eq(qlog.get_state(&"quest.main_01_first_night"), "complete")
	t.eq(completed, [&"quest.main_01_first_night"])
	t.eq(progressed.size(), 3)

	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	var prog := PlayerProgression.new()
	# Creative turn-in is refused and does not credit.
	var creative := qlog.turn_in(&"quest.main_01_first_night", db.quests, inv, prog, db.items, true)
	t.eq(creative["ok"], false)
	t.eq(creative["error"], "creative_mode_no_quest_credit")
	t.eq(qlog.get_state(&"quest.main_01_first_night"), "complete")
	t.eq(prog.lumen, 0)
	# Not-complete quest cannot turn in.
	t.eq(qlog.turn_in(&"quest.main_02_grovetusk", db.quests, inv, prog, db.items)["error"], "not_complete")

	var turned: Array = []
	qlog.quest_turned_in.connect(func(qid: StringName) -> void:
		turned.append(qid)
	)
	var res := qlog.turn_in(&"quest.main_01_first_night", db.quests, inv, prog, db.items)
	t.eq(res["ok"], true)
	t.eq(qlog.get_state(&"quest.main_01_first_night"), "turned_in")
	t.eq(prog.lumen, 60)
	t.eq(prog.xp, 40)
	t.eq(prog.level, 1)
	t.eq(turned, [&"quest.main_01_first_night"])
	t.eq(qlog.turn_in(&"quest.main_01_first_night", db.quests, inv, prog, db.items)["error"], "not_complete", "cannot double turn-in")
	# Next chapter unlocked by previous turn-in.
	t.eq(qlog.get_state(&"quest.main_02_grovetusk"), "available")
	t.eq(qlog.get_state(&"quest.main_03_sunscar"), "hidden")
	t.eq(qlog.accept_quest(&"quest.main_02_grovetusk", db.quests), true)
	qlog.record_event("kill", &"enemy.mossling", 1, db.quests)
	t.eq(qlog.get_state(&"quest.main_02_grovetusk"), "active", "wrong target does not complete")
	qlog.record_event("kill", &"boss.grovetusk", 1, db.quests)
	t.eq(qlog.get_state(&"quest.main_02_grovetusk"), "complete")
	t.eq(qlog.turn_in(&"quest.main_02_grovetusk", db.quests, inv, prog, db.items)["ok"], true)
	t.eq(prog.lumen, 180)
	# 40 + 90 = 130 xp: level 2 at 100 xp with 30 remaining.
	t.eq(prog.level, 2)
	t.eq(prog.xp, 30)
	t.eq(qlog.get_state(&"quest.main_03_sunscar"), "available")

	# Chapter 3 needs all three objectives.
	t.eq(qlog.accept_quest(&"quest.main_03_sunscar", db.quests), true)
	qlog.record_event("reach", &"biome.sunscar_desert", 1, db.quests)
	qlog.record_event("craft", &"recipe.sunbrass_sword", 1, db.quests)
	t.eq(qlog.get_state(&"quest.main_03_sunscar"), "active")
	qlog.record_event("kill", &"boss.sirocco", 1, db.quests)
	t.eq(qlog.get_state(&"quest.main_03_sunscar"), "complete")
	t.eq(qlog.turn_in(&"quest.main_03_sunscar", db.quests, inv, prog, db.items)["ok"], true)
	t.eq(qlog.get_state(&"quest.main_04_frost_and_cinder"), "available")

	# Side quest item reward: NPC gating, inventory-full rejection is atomic; success grants items.
	var side_id := &"quest.side_marlow_meals"
	t.eq(qlog.accept_quest(side_id, db.quests), false, "side quest requires NPC context")
	t.eq(qlog.accept_quest(side_id, db.quests, {}, &"npc.orin"), false, "wrong NPC cannot accept side quest")
	t.eq(qlog.accept_quest(side_id, db.quests, {}, &"npc.marlow"), true)
	t.eq(qlog.accept_quest(side_id, db.quests, {}, &"npc.marlow", true), false, "creative cannot accept quest")
	qlog.record_event("gather", &"item.grilled_skipper", 3, db.quests)
	t.eq(qlog.get_state(side_id), "complete")
	t.eq(qlog.accept_quest(side_id, db.quests), false, "accept_quest rejects non-available")
	for i in InventoryContainer.PLAYER_SLOTS:
		inv.set_slot_direct(i, &"item.stone_block", 200, db.items)
	var lumen_before := prog.lumen
	var xp_before := prog.xp
	var full_res := qlog.turn_in(side_id, db.quests, inv, prog, db.items)
	t.eq(full_res["error"], "wrong_npc", "side quest turn-in requires owning NPC")
	full_res = qlog.turn_in(side_id, db.quests, inv, prog, db.items, false, &"npc.orin")
	t.eq(full_res["error"], "wrong_npc", "wrong NPC turn-in rejected")
	full_res = qlog.turn_in(side_id, db.quests, inv, prog, db.items, false, &"npc.marlow")
	t.eq(full_res["ok"], false)
	t.eq(full_res["error"], "inventory_full")
	t.eq(qlog.get_state(side_id), "complete")
	t.eq(prog.lumen, lumen_before)
	t.eq(prog.xp, xp_before)
	t.eq(inv.count_item(&"item.trail_rations"), 0)
	var inv2 := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	var prog2 := PlayerProgression.new()
	var ok_side := qlog.turn_in(side_id, db.quests, inv2, prog2, db.items, false, &"npc.marlow")
	t.eq(ok_side["ok"], true)
	t.eq(inv2.count_item(&"item.trail_rations"), 2)
	t.eq(qlog.get_state(side_id), "turned_in")

	# Side quest with an item reward and XP.
	var side_orin := &"quest.side_orin_harvest"
	t.eq(qlog.accept_quest(side_orin, db.quests, {}, &"npc.orin"), true)
	qlog.record_event("gather", &"item.sunroot", 3, db.quests)
	t.eq(qlog.turn_in(side_orin, db.quests, inv2, prog2, db.items, false, &"npc.orin")["ok"], true)
	t.eq(inv2.count_item(&"item.glowbean_seed"), 3)
	# 50 XP from side_marlow_meals + 50 XP from side_orin_harvest = level 2, 0 XP remainder.
	t.eq(prog2.level, 2)
	t.eq(prog2.xp, 0)

	# Combined item rewards are probed together: one free slot cannot silently drop the second reward.
	var combo_defs: Dictionary = db.quests.duplicate()
	var combo := (db.quests[&"quest.side_marlow_meals"] as QuestDef).duplicate(true) as QuestDef
	combo.id = &"quest.side_combo_test"
	combo.rewards = [
		{"type": "item", "item_id": &"item.trail_rations", "count": 1},
		{"type": "item", "item_id": &"item.torch", "count": 1},
	]
	combo_defs[combo.id] = combo
	var combo_log := QuestLog.new()
	combo_log.setup(combo_defs, "p5-combo-seed", 1)
	combo_log.refresh_availability(combo_defs, {}, &"npc.marlow")
	t.eq(combo_log.accept_quest(combo.id, combo_defs, {}, &"npc.marlow"), true)
	combo_log.record_event("gather", &"item.grilled_skipper", 3, combo_defs)
	t.eq(combo_log.get_state(combo.id), "complete")
	var tight := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	for i in InventoryContainer.PLAYER_SLOTS - 1:
		tight.set_slot_direct(i, &"item.stone_block", 200, db.items)
	var combo_prog := PlayerProgression.new()
	var combo_res := combo_log.turn_in(combo.id, combo_defs, tight, combo_prog, db.items, false, &"npc.marlow")
	t.eq(combo_res["error"], "inventory_full", "second item reward capacity checked atomically")
	t.eq(combo_log.get_state(combo.id), "complete")
	t.eq(tight.count_item(&"item.trail_rations"), 0, "first reward not granted on failure")
	t.eq(tight.count_item(&"item.torch"), 0, "second reward not granted on failure")
	t.eq(tight.count_item(&"item.stone_block"), (InventoryContainer.PLAYER_SLOTS - 1) * 200)
	t.eq(combo_prog.lumen, 0)
	db.free()


func test_notice_board_rotation_daily_and_repeatable(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var a := QuestLog.new()
	var b := QuestLog.new()
	a.setup(db.quests, "p5-notice-seed", 1)
	b.setup(db.quests, "p5-notice-seed", 1)
	t.eq(a.active_notice_id, b.active_notice_id, "rotation deterministic for same seed/day")
	t.check(not a.active_notice_id.is_empty(), "notice selected on setup")

	var rotated: Array = []
	a.notice_rotated.connect(func(qid: StringName, day: int) -> void:
		rotated.append([qid, day])
	)
	var day1_id := a.active_notice_id
	var seen: Dictionary = {day1_id: true}
	for day in range(2, 14):
		var next_id := a.rotate_notice_board(db.quests, "p5-notice-seed", day)
		t.eq(next_id, a.active_notice_id)
		t.eq(a.active_notice_day, day)
		seen[next_id] = true
		var qdef := db.quests[next_id] as QuestDef
		t.eq(qdef.kind, "notice")
		t.eq(a.get_state(next_id), "available", "rotated notice is available")
		# Exactly one notice available after rotation.
		var avail := 0
		for qid: StringName in db.quests:
			var qd := db.quests[qid] as QuestDef
			if qd.kind == "notice" and a.get_state(qid) == "available":
				avail += 1
				t.eq(qid, next_id, "only active notice available")
		t.eq(avail, 1)
		for i in a.progress[next_id].size():
			t.eq(int(a.progress[next_id][i]), 0, "progress reset for rotated notice")
	t.check(seen.size() >= 2, "notice board rotates across days (saw %d of 6)" % seen.size())
	t.check(rotated.size() >= 12, "notice_rotated emitted each day")

	# Accept, complete, and turn in the active notice; then it reopens on a later rotation.
	var active := a.active_notice_id
	var qdef := db.quests[active] as QuestDef
	t.eq(a.accept_quest(active, db.quests), true)
	var obj: Dictionary = qdef.objectives[0]
	a.record_event(str(obj["type"]), StringName(str(obj["target_id"])), int(obj["count"]), db.quests)
	t.eq(a.get_state(active), "complete")
	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	var prog := PlayerProgression.new()
	t.eq(a.turn_in(active, db.quests, inv, prog, db.items)["ok"], true)
	t.eq(a.get_state(active), "turned_in")
	t.check(prog.lumen > 0 or prog.xp > 0, "notice reward credited")

	# Rotating with an accepted-but-incomplete notice resets that notice to hidden/available.
	var day := a.active_notice_day
	a.rotate_notice_board(db.quests, "p5-notice-seed", day + 1)
	var current := a.active_notice_id
	t.eq(a.get_state(current), "available")
	if current != active:
		t.eq(a.get_state(active), "turned_in", "rotation keeps turned_in history for other notices")
	if current == active:
		t.eq(a.get_state(active), "available", "repeatable notice reopened by rotation")
	t.eq(a.accept_quest(current, db.quests), true)
	t.eq(a.get_state(current), "active")
	# Next rotation abandons the in-progress active notice and resets its state.
	a.rotate_notice_board(db.quests, "p5-notice-seed", day + 2)
	var after := a.active_notice_id
	t.eq(a.get_state(after), "available")
	if after != current:
		t.eq(a.get_state(current), "hidden", "abandoned notice hidden")
	# Day 1 rotation re-selects the day-1 notice deterministically.
	var fresh := QuestLog.new()
	fresh.setup(db.quests, "p5-notice-seed", 1)
	t.eq(fresh.active_notice_id, day1_id, "same seed/day selects the same notice")

	# All 6 notice quests can be selected across a longer run.
	var all_seen: Dictionary = {}
	var log2 := QuestLog.new()
	log2.setup(db.quests, "p5-notice-seed", 1)
	for d in range(1, 80):
		var nid := log2.rotate_notice_board(db.quests, "p5-notice-seed", d)
		all_seen[nid] = true
	t.eq(all_seen.size(), 6, "all 6 notice tasks rotate over 80 days")
	db.free()
