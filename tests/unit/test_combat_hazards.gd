extends RefCounted


func test_damage_formula_defense_cap_and_fall(t) -> void:
	# GDD formula: max(1, round(base * (1 - min(0.8, def / (def + 60)))))
	t.eq(DamageResolver.compute_damage(20, 0), 20)
	t.eq(DamageResolver.compute_damage(20, 60), 10, "60 def = 50% mitigation")
	t.eq(DamageResolver.compute_damage(100, 10000), 20, "defense mitigation capped at 80%")
	t.eq(DamageResolver.compute_damage(1, 240), 1, "minimum 1 damage")
	t.eq(DamageResolver.compute_damage(25, 240, "fire", {}, 1.0, true), 25, "ignore_defense bypasses armor")
	t.eq(DamageResolver.compute_damage(50, 0, "fire", {"fire": 0.0}), 0, "100% resistance deals 0 damage")
	t.eq(DamageResolver.compute_damage(50, 0, "physical", {}, 0.0), 0, "zero damage mult deals 0 damage")

	# Fall damage: <15 tiles safe, >=15 tiles = max(1, round((tiles - 15) * 4)), Creative exempt.
	t.eq(DamageResolver.compute_fall_damage(14.9), 0)
	t.eq(DamageResolver.compute_fall_damage(15.0), 1)
	t.eq(DamageResolver.compute_fall_damage(20.0), 20)
	t.eq(DamageResolver.compute_fall_damage(30.0, true), 0)


func test_health_iframes_dot_and_well_fed_replace(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)

	var hp := HealthComponent.new(100, HealthComponent.PLAYER_IFRAME_SEC)
	var hit := DamageRequest.new(&"enemy.mossling", &"player", 10, "physical", 50.0)
	var first := hp.apply_damage(hit, db.statuses)
	t.eq(first.applied, true)
	t.eq(first.final_damage, 10)
	t.eq(hp.current_hp, 90)

	# Second hit within 0.5 s i-frame window is blocked.
	hp.step(0.25)
	var blocked := hp.apply_damage(hit, db.statuses)
	t.eq(blocked.applied, false)
	t.eq(hp.current_hp, 90)

	# DoT (chilled: 2 HP/s) bypasses i-frames at 1 Hz.
	var chilled: StatusEffectDef = db.statuses[&"status.chilled"]
	hp.apply_status(chilled)
	hp.step(1.0)
	t.eq(hp.current_hp, 88, "chilled 2 HP/s bypasses i-frames")
	t.eq(hp.invuln_timer, 0.0, "i-frame timer expired after 1.25s total")

	# Well-Fed replace rule + none/extend_to_max rules.
	hp.apply_status(db.statuses[&"status.well_fed_rations"])
	t.eq(hp.has_status(&"status.well_fed_rations"), true)
	hp.apply_status(db.statuses[&"status.well_fed_stew"])
	t.eq(hp.has_status(&"status.well_fed_rations"), false, "old meal buff replaced")
	t.eq(hp.has_status(&"status.well_fed_stew"), true)

	var ext := StatusEffectDef.new()
	ext.id = &"status.ext_test"
	ext.duration_default_sec = 5.0
	ext.stack_rule = "extend_to_max"
	hp.apply_status(ext, 2.0)
	hp.apply_status(ext, 6.0)
	t.almost(float(hp.active_statuses[&"status.ext_test"]["remaining"]), 6.0, 0.001)
	var none_st := StatusEffectDef.new()
	none_st.id = &"status.none_test"
	none_st.duration_default_sec = 5.0
	none_st.stack_rule = "none"
	t.eq(hp.apply_status(none_st, 3.0), true)
	t.eq(hp.apply_status(none_st, 9.0), false)
	t.almost(float(hp.active_statuses[&"status.none_test"]["remaining"]), 3.0, 0.001)

	# Weakened applies -10% damage dealt.
	hp.apply_status(db.statuses[&"status.weakened"])
	t.almost(float(hp.stat_modifiers()["damage_dealt_pct"]), -0.05, 0.001, "-10% weakened + 5% stew")

	# Creative mode ignores damage.
	hp.is_creative = true
	t.eq(hp.apply_damage(hit).applied, false)
	db.free()


func test_hazards_cold_heat_drowning_lava(t) -> void:
	var db: Node = load("res://core/content_db.gd").new()
	db.load_all("res://data")

	var hp := HealthComponent.new(200, HealthComponent.PLAYER_IFRAME_SEC)
	var haz := HazardSystem.new()

	# Cold exposure for 5 s does not chill; crossing 6 s applies status.chilled.
	for _i in 5:
		haz.step(1.0, hp, {"in_cold_zone": true}, db.statuses)
		hp.step(1.0)
	t.eq(hp.has_status(&"status.chilled"), false)
	haz.step(1.0, hp, {"in_cold_zone": true}, db.statuses)
	t.eq(hp.has_status(&"status.chilled"), true)

	# Warm interior clears chilled after 2 s.
	haz.step(1.0, hp, {"in_cold_zone": false, "in_warm_interior": true}, db.statuses)
	t.eq(hp.has_status(&"status.chilled"), true, "1s warm interior not enough")
	haz.step(1.0, hp, {"in_cold_zone": false, "in_warm_interior": true}, db.statuses)
	t.eq(hp.has_status(&"status.chilled"), false, "2s warm interior clears chilled")

	# Campfire within 8 tiles immediately clears chilled.
	for _i in 6:
		haz.step(1.0, hp, {"in_cold_zone": true}, db.statuses)
	t.eq(hp.has_status(&"status.chilled"), true)
	haz.step(0.1, hp, {"in_cold_zone": true, "near_lit_campfire": true}, db.statuses)
	t.eq(hp.has_status(&"status.chilled"), false)

	# Heat exposure 6 s applies status.scorched; heat_immune clears it.
	for _i in 6:
		haz.step(1.0, hp, {"in_heat_zone": true}, db.statuses)
	t.eq(hp.has_status(&"status.scorched"), true)
	haz.step(0.1, hp, {"in_heat_zone": true, "heat_immune": true}, db.statuses)
	t.eq(hp.has_status(&"status.scorched"), false)

	# Drowning: 20 s breath safe, then 5 HP/s; surfacing refills breath.
	for _i in 20:
		haz.step(1.0, hp, {"in_water": true}, db.statuses)
	t.eq(hp.current_hp, 200)
	haz.step(1.0, hp, {"in_water": true}, db.statuses)
	t.eq(hp.current_hp, 195)
	haz.step(0.1, hp, {"in_water": false}, db.statuses)
	t.almost(haz.breath_sec, 20.0, 0.001)

	# Lava: 25 HP/s ignores defense.
	hp.defense = 100
	haz.step(1.0, hp, {"in_lava": true}, db.statuses)
	t.eq(hp.current_hp, 170)

	# Creative exempt from all hazards.
	hp.is_creative = true
	haz.step(5.0, hp, {"in_lava": true, "in_cold_zone": true}, db.statuses)
	t.eq(hp.current_hp, 170)
	db.free()
