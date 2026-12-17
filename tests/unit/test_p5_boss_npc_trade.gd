extends RefCounted
## Phase 5 boss encounters, NPC runtime (recruit/housing/schedule/teleport/save), and trade service.


func test_boss_runtime_phases_seal_invuln_adds_and_defeat(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	var def := db.bosses[&"boss.grovetusk"] as BossDef
	var boss := BossRuntime.new(def, Vector2(100, 100))
	t.eq(boss.encounter_active, false)
	t.eq(boss.arena_sealed, false)
	t.eq(boss.phase_index, 0)
	t.eq(boss.health.max_hp, def.max_hp)
	t.eq(boss.health.defense, def.defense)
	t.eq(boss.take_hit(DamageRequest.new(&"player", &"boss.grovetusk", 50)).applied, false, "idle boss ignores hits")
	t.eq(boss.summon_add(&"enemy.mossling"), false, "no adds before encounter")
	t.eq(boss.step(0.1, Vector2(110, 100)), null)

	var started: Array = []
	var phases: Array = []
	var sealed: Array = []
	boss.encounter_started.connect(func(bid: StringName) -> void:
		started.append(bid)
	)
	boss.phase_changed.connect(func(idx: int, banner: String) -> void:
		phases.append([idx, banner])
	)
	boss.arena_sealed_changed.connect(func(s: bool) -> void:
		sealed.append(s)
	)
	t.eq(boss.start_encounter(), true)
	t.eq(boss.encounter_active, true)
	t.eq(boss.arena_sealed, true)
	t.eq(started, [&"boss.grovetusk"])
	t.eq(phases, [[0, "boss.grovetusk.phase_0.banner"]])
	t.eq(sealed, [true])
	t.eq(boss.start_encounter(), false, "double start ignored")
	t.eq(started.size(), 1)

	# Add cap: min(6, def.max_adds) = 2 for Grovetusk.
	var adds: Array = []
	boss.add_summoned.connect(func(eid: StringName) -> void:
		adds.append(eid)
	)
	t.eq(boss.summon_add(&"enemy.mossling"), true)
	t.eq(boss.summon_add(&"enemy.mossling"), true)
	t.eq(boss.summon_add(&"enemy.mossling"), false, "add cap enforced")
	t.eq(boss.active_adds, 2)
	t.eq(adds.size(), 2)
	boss.notify_add_died()
	t.eq(boss.active_adds, 1)
	t.eq(boss.summon_add(&"enemy.mossling"), true, "slot freed by add death")
	boss.notify_add_died()
	boss.notify_add_died()
	boss.notify_add_died()
	t.eq(boss.active_adds, 0, "add count floors at 0")
	# Bosses with max_adds > 6 still hard-cap at 6.
	var def6 := def.duplicate(true) as BossDef
	def6.max_adds = 6
	var boss6 := BossRuntime.new(def6)
	boss6.start_encounter()
	for i in 6:
		t.eq(boss6.summon_add(&"enemy.mossling"), true)
	t.eq(boss6.summon_add(&"enemy.mossling"), false)
	t.eq(boss6.active_adds, BossRuntime.MAX_ADDS_HARD_CAP)
	t.eq(BossRuntime.MAX_ADDS_HARD_CAP, 6)

	# Hit with defense/ignore_defense and phase threshold transition at 50% HP.
	boss.health.invuln_timer = 0.0
	var r1 := boss.take_hit(DamageRequest.new(&"player", &"boss.grovetusk", 20, "physical", 0.0, 0.0))
	t.eq(r1.applied, true)
	t.check(r1.final_damage < 20 and r1.final_damage >= 1, "boss defense reduces physical damage")
	var hp_after := boss.health.current_hp
	# Still inside enemy hit cooldown: normal hit rejected, bypass flag works.
	t.eq(boss.take_hit(DamageRequest.new(&"player", &"boss.grovetusk", 20)).applied, false, "hit cooldown blocks rapid hit")
	var req := DamageRequest.new(&"player", &"boss.grovetusk", 1, "physical", 0.0, 0.0)
	req.bypass_invuln = true
	req.ignore_defense = true
	boss.health.current_hp = int(ceil(def.max_hp * 0.5)) + 2  # 162: above 50% threshold (160)
	var mid := boss.take_hit(req)
	t.eq(mid.applied, true)
	t.eq(boss.phase_index, 0, "above 50% stays phase 0")
	req.base_damage = 2
	var ph := boss.take_hit(req)
	t.eq(ph.applied, true)
	t.eq(boss.phase_index, 1, "crossing 50% enters phase 1")
	t.eq(phases[phases.size() - 1], [1, "boss.grovetusk.phase_1.banner"])
	t.check(boss.health.current_hp <= int(floor(def.max_hp * 0.5)), "hp at or below half after phase hit")
	t.check(hp_after < def.max_hp, "defense-reduced hit lowered hp")

	# Phase invulnerability starts on transition into an invulnerable phase and lasts 3 s.
	var inv_def := def.duplicate(true) as BossDef
	inv_def.max_hp = 300
	inv_def.phases = [
		{"threshold": 1.0, "banner_key": "p0", "invulnerable": false},
		{"threshold": 0.6, "banner_key": "p1", "invulnerable": true},
		{"threshold": 0.25, "banner_key": "p2", "invulnerable": false},
	]
	var inv_boss := BossRuntime.new(inv_def)
	t.eq(inv_boss.start_encounter(), true)
	t.eq(inv_boss.is_phase_invulnerable(), false, "no invulnerability window before transition")
	t.almost(inv_boss.phase_invuln_remaining_sec, 0.0, 0.001)
	var enter_inv := DamageRequest.new(&"player", inv_def.id, 150, "physical", 0.0, 0.0)
	enter_inv.ignore_defense = true
	t.eq(inv_boss.take_hit(enter_inv).applied, true)
	t.eq(inv_boss.phase_index, 1)
	t.eq(inv_boss.is_phase_invulnerable(), true)
	t.almost(inv_boss.phase_invuln_remaining_sec, BossRuntime.PHASE_INVULN_SEC, 0.001)
	t.almost(BossRuntime.PHASE_INVULN_SEC, 3.0, 0.001)
	var plain := DamageRequest.new(&"player", inv_def.id, 40, "physical", 0.0, 0.0)
	plain.ignore_defense = true
	t.eq(inv_boss.take_hit(plain).applied, false, "invulnerable phase rejects normal hit")
	t.eq(inv_boss.health.current_hp, 150)
	var breaker := DamageRequest.new(&"player", inv_def.id, 20, "physical", 0.0, 0.0)
	breaker.bypass_invuln = true
	breaker.ignore_defense = true
	t.eq(inv_boss.take_hit(breaker).applied, true, "bypass_invuln still lands during window")
	t.eq(inv_boss.health.current_hp, 130)
	# Step ticks the window down; after 3 s normal hits land again.
	inv_boss.step(1.0, inv_boss.position + Vector2(200, 0))
	t.almost(inv_boss.phase_invuln_remaining_sec, 2.0, 0.001)
	inv_boss.step(2.0, inv_boss.position + Vector2(200, 0))
	t.almost(inv_boss.phase_invuln_remaining_sec, 0.0, 0.001)
	t.eq(inv_boss.is_phase_invulnerable(), false, "window expires after 3 s")
	t.eq(inv_boss.take_hit(plain).applied, true, "normal hit lands after window")
	t.eq(inv_boss.health.current_hp, 90)
	t.eq(inv_boss.phase_index, 1, "30% HP stays phase 1 above 25% threshold")
	inv_boss.step(0.2, inv_boss.position + Vector2(200, 0))
	var drop_phase := DamageRequest.new(&"player", inv_def.id, 50, "physical", 0.0, 0.0)
	drop_phase.ignore_defense = true
	t.eq(inv_boss.take_hit(drop_phase).applied, true)
	t.eq(inv_boss.health.current_hp, 40)
	t.eq(inv_boss.phase_index, 2)
	t.eq(inv_boss.is_phase_invulnerable(), false, "non-invulnerable phase has no window")

	# Defeat: flag set, rewards + xp emitted, arena unsealed, adds reset, further hits ignored.
	var flags: Dictionary = {}
	var defeats: Array = []
	boss.defeated.connect(func(bid: StringName, flag: StringName, rewards: Array[Dictionary], xp: int) -> void:
		defeats.append([bid, flag, rewards, xp])
	)
	boss.health.invuln_timer = 0.0
	t.eq(sealed[sealed.size() - 1], true)
	var killing := DamageRequest.new(&"player", &"boss.grovetusk", 9999, "physical", 0.0, 0.0)
	killing.bypass_invuln = true
	killing.ignore_defense = true
	var kill_res := boss.take_hit(killing, flags)
	t.eq(kill_res.applied, true)
	t.eq(kill_res.killed, true)
	t.eq(boss.health.is_dead, true)
	t.eq(boss.encounter_active, false)
	t.eq(boss.arena_sealed, false)
	t.eq(boss.active_adds, 0)
	t.eq(boss.start_encounter(), false, "defeated boss cannot restart encounter")
	t.eq(flags.get(def.defeat_flag, false), true, "defeat flag persisted to progression flags")
	t.eq(sealed[sealed.size() - 1], false, "arena unsealed on defeat")
	t.eq(defeats.size(), 1)
	t.eq(defeats[0][0], def.id)
	t.eq(defeats[0][1], def.defeat_flag)
	t.eq(defeats[0][2], def.rewards)
	t.eq(defeats[0][3], 250 * def.difficulty, "default boss xp = 250 * difficulty when no override")
	# xp_override honored when >= 0.
	var xp_def := def.duplicate(true) as BossDef
	xp_def.xp_override = 777
	var xp_boss := BossRuntime.new(xp_def)
	xp_boss.start_encounter()
	var xp_seen: Array = []
	xp_boss.defeated.connect(func(_b: StringName, _f: StringName, _r: Array[Dictionary], xp: int) -> void:
		xp_seen.append(xp)
	)
	xp_boss.take_hit(killing)
	t.eq(xp_seen, [777])
	# GDD §4.1 fixed boss XP by difficulty 1..5: 250 / 400 / 550 / 700 / 1000.
	var expected_boss_xp: Array[int] = [250, 400, 550, 700, 1000]
	t.eq(BossDef.XP_BY_DIFFICULTY, expected_boss_xp)
	for di in expected_boss_xp.size():
		var diff_def := def.duplicate(true) as BossDef
		diff_def.difficulty = di + 1
		diff_def.xp_override = -1
		t.eq(diff_def.xp_reward(), expected_boss_xp[di], "boss xp for difficulty %d" % (di + 1))
	t.eq(boss.take_hit(killing).applied, false, "dead boss ignores hits")
	t.eq(boss.step(0.1, Vector2(100, 100)), null)

	# Player death ends the encounter and unseals the arena without a defeat flag.
	var death_flags: Dictionary = {}
	var ended: Array = []
	var boss3 := BossRuntime.new(def)
	boss3.encounter_ended_player_death.connect(func(bid: StringName) -> void:
		ended.append(bid)
	)
	t.eq(boss3.start_encounter(), true)
	t.eq(boss3.summon_add(&"enemy.mossling"), true)
	boss3.take_hit(DamageRequest.new(&"player", &"boss.grovetusk", 50))
	boss3.phase_index = 1
	boss3.attack_state = BossRuntime.State.WINDUP
	boss3.phase_invuln_remaining_sec = 2.0
	boss3.on_player_died()
	t.eq(boss3.encounter_active, false)
	t.eq(boss3.arena_sealed, false)
	t.eq(boss3.active_adds, 0)
	t.eq(boss3.phase_index, 0, "death resets phase")
	t.eq(boss3.attack_state, BossRuntime.State.IDLE, "death resets attack state")
	t.almost(boss3.phase_invuln_remaining_sec, 0.0, 0.001, "death clears invulnerability")
	t.eq(boss3.health.current_hp, def.max_hp, "death restores full boss health")
	t.eq(ended, [def.id])
	t.eq(death_flags.has(def.defeat_flag), false)
	t.eq(boss3.health.is_dead, false)
	# step() with target_alive=false triggers the same path.
	t.eq(boss3.start_encounter(), true, "encounter can restart after player death")
	t.eq(boss3.summon_add(&"enemy.mossling"), true)
	t.eq(boss3.step(0.1, Vector2(100, 100), false), null)
	t.eq(boss3.encounter_active, false)
	t.eq(boss3.health.current_hp, def.max_hp)
	t.eq(ended.size(), 2)
	# on_player_died while idle is a no-op.
	boss3.on_player_died()
	t.eq(ended.size(), 2)

	# Step state machine: moves toward target when out of range, winds up, deals damage once in active window.
	var step_def := def.duplicate(true) as BossDef
	step_def.max_hp = 100
	step_def.move_speed = 50.0
	step_def.attacks = [{
		"id": &"atk.test", "damage": 12, "damage_type": "physical", "knockback": 100.0,
		"range": 40.0, "windup_sec": 0.3, "active_sec": 0.2, "recovery_sec": 0.2, "cooldown_sec": 1.5,
		"telegraph": "arc", "telegraph_sec": 0.5,
	}]
	step_def.phases = [{"threshold": 1.0, "banner_key": "b0", "invulnerable": false, "behavior_ids": [&"b0"]}]
	var sb := BossRuntime.new(step_def, Vector2(100, 100))
	sb.start_encounter()
	var hits: Array = []
	sb.attacked_target.connect(func(r: DamageRequest) -> void:
		hits.append(r)
	)
	# Far target: moves 50 px/s toward it, no attack yet.
	sb.step(0.5, Vector2(300, 100))
	t.almost(sb.position.x, 125.0, 0.001)
	t.eq(sb.attack_state, BossRuntime.State.IDLE)
	# Teleport boss next to target to start an attack immediately.
	sb.position = Vector2(100, 100)
	sb.step(0.05, Vector2(120, 100))
	t.eq(sb.attack_state, BossRuntime.State.WINDUP)
	t.almost(sb.state_timer, 0.3, 0.001)
	t.eq(sb.step(0.3, Vector2(120, 100)), null)
	t.eq(sb.attack_state, BossRuntime.State.ACTIVE)
	var hit_req := sb.step(0.1, Vector2(120, 100))
	t.check(hit_req != null, "active attack emits one damage request")
	t.eq(hit_req.base_damage, 12)
	t.eq(hit_req.damage_type, "physical")
	t.eq(hit_req.knockback_dir, 1.0, "knockback points away from boss toward target")
	t.eq(sb.step(0.01, Vector2(120, 100)), null, "one hit per swing")
	t.eq(hits.size(), 1)
	# Staying in active window then recovery, then cooldown prevents immediate next swing.
	sb.step(0.1, Vector2(120, 100))
	t.eq(sb.attack_state, BossRuntime.State.RECOVERY)
	sb.step(0.2, Vector2(120, 100))
	t.eq(sb.attack_state, BossRuntime.State.IDLE)
	t.almost(sb.cooldown_timer, 0.8, 0.001, "cooldown minus windup+active+recovery")
	var before_cd := sb.attack_state
	var cd_step := sb.step(0.2, Vector2(120, 100))
	t.eq(cd_step, null)
	t.eq(before_cd, BossRuntime.State.IDLE, "still cooling down")
	# Target out of range during swing -> active window passes without a hit.
	sb.cooldown_timer = 0.0
	sb.step(0.05, Vector2(120, 100))
	sb.step(0.25, Vector2(120, 100))
	var whiff := sb.step(0.1, Vector2(500, 100))
	t.eq(whiff, null, "out-of-range swing misses")
	t.eq(hits.size(), 1)
	# Target dies mid-swing -> encounter ends.
	sb.step(0.1, Vector2(500, 100))
	sb.step(0.1, Vector2(500, 100))
	sb.step(0.2, Vector2(500, 100))
	sb.cooldown_timer = 0.0
	sb.position = Vector2(500, 100)
	sb.step(0.05, Vector2(505, 100))
	sb.step(0.1, Vector2(505, 100), false)
	t.eq(sb.encounter_active, false)
	t.eq(sb.step(0.1, Vector2(505, 100), false), null)
	db.free()


func test_npc_runtime_recruit_house_schedule_movement_and_save(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)

	# Daily schedule mapping (06-18 work / 18-22 social / 22-06 sleep).
	t.eq(NpcRuntime.schedule_for_hour(0.0), "sleep")
	t.eq(NpcRuntime.schedule_for_hour(5.99), "sleep")
	t.eq(NpcRuntime.schedule_for_hour(6.0), "work")
	t.eq(NpcRuntime.schedule_for_hour(12.0), "work")
	t.eq(NpcRuntime.schedule_for_hour(17.999), "work")
	t.eq(NpcRuntime.schedule_for_hour(18.0), "social")
	t.eq(NpcRuntime.schedule_for_hour(21.999), "social")
	t.eq(NpcRuntime.schedule_for_hour(22.0), "sleep")
	t.eq(NpcRuntime.schedule_for_hour(24.0), "sleep")
	t.eq(NpcRuntime.schedule_for_hour(-1.0), "sleep", "23:00 both")
	t.eq(NpcRuntime.schedule_for_hour(-6.0), "social", "-6 wraps to 18:00")

	# time_of_day_sec (1200 s cycle) -> 24-hour clock: 0 s = 05:00, 60 s = 06:00, 780 = 18:00, 840 = 19:00, 1020 = 00:00, 1200 = 05:00.
	t.almost(NpcRuntime.hour_from_time_of_day(0.0), 5.0, 0.001)
	t.almost(NpcRuntime.hour_from_time_of_day(30.0), 5.5, 0.001)
	t.almost(NpcRuntime.hour_from_time_of_day(60.0), 6.0, 0.001)
	t.almost(NpcRuntime.hour_from_time_of_day(420.0), 12.0, 0.001)
	t.almost(NpcRuntime.hour_from_time_of_day(780.0), 18.0, 0.001)
	t.almost(NpcRuntime.hour_from_time_of_day(810.0), 18.5, 0.001)
	t.almost(NpcRuntime.hour_from_time_of_day(840.0), 19.0, 0.001)
	t.almost(NpcRuntime.hour_from_time_of_day(1020.0), 0.0, 0.001)
	t.almost(NpcRuntime.hour_from_time_of_day(1200.0), 5.0, 0.001)
	t.eq(NpcRuntime.hour_from_time_of_day(1200.01) >= 0.0, true)

	var def := db.npcs[&"npc.marlow"] as NpcDef
	t.eq(def.home_radius_tiles, 24)
	var npc := NpcRuntime.new()
	var cabin := Vector2i(10, 10)
	npc.setup(def, cabin)
	t.eq(npc.recruited, false)
	t.eq(npc.housed, false)
	t.eq(npc.cabin_tile, cabin)
	t.eq(npc.home_tile, cabin)
	t.eq(npc.position_tiles, Vector2(cabin))
	t.eq(npc.schedule_state, "at_cabin")
	t.eq(npc.shop_stock.size(), def.shop_entries.size())
	t.eq(int(npc.shop_stock[&"item.trail_rations"]), 12)
	t.eq(int(npc.shop_stock[&"item.torch"]), 20)

	# Unrecruited/unhoused NPC stays at cabin regardless of time and does not move.
	var sched_events: Array = []
	npc.schedule_changed.connect(func(nid: StringName, s: String) -> void:
		sched_events.append([nid, s])
	)
	npc.step(1.0, 420.0)
	t.eq(npc.schedule_state, "at_cabin")
	t.eq(npc.position_tiles, Vector2(cabin))
	t.eq(sched_events.size(), 0)

	# Recruit emits once.
	var recruited_events: Array = []
	npc.recruited_changed.connect(func(nid: StringName) -> void:
		recruited_events.append(nid)
	)
	npc.recruit()
	t.eq(npc.recruited, true)
	t.eq(recruited_events, [def.id])
	npc.recruit()
	t.eq(recruited_events.size(), 1)
	# Recruited but not housed still stays at cabin.
	npc.step(1.0, 420.0)
	t.eq(npc.schedule_state, "at_cabin")

	# Assign house sets home/work/social/bed tiles; defaults fall back to home.
	var home := Vector2i(40, 20)
	var work := Vector2i(50, 20)
	var social := Vector2i(44, 24)
	var bed := Vector2i(41, 20)
	npc.assign_house(home, work, social, bed)
	t.eq(npc.housed, true)
	t.eq(npc.home_tile, home)
	t.eq(npc.work_tile, work)
	t.eq(npc.social_tile, social)
	t.eq(npc.bed_tile, bed)

	# Work shift (time 420 s = 12:00): walks from assigned position to work at 4 tiles/s.
	var start_pos := npc.position_tiles
	t.check(start_pos.distance_to(Vector2(home)) <= 24.001, "assign_house clamps current position to home radius")
	npc.step(1.0, 420.0)
	t.eq(npc.schedule_state, "work")
	t.eq(sched_events[sched_events.size() - 1], [def.id, "work"])
	t.almost(npc.position_tiles.distance_to(start_pos), 4.0, 0.001, "moves 4 tiles in one second")
	t.eq(npc.position_tiles.y > start_pos.y, true)

	# Reach work exactly, then idle without moving.
	for i in 40:
		npc.step(1.0, 420.0)
	t.almost(npc.position_tiles.x, 50.0, 0.2)
	t.almost(npc.position_tiles.y, 20.0, 0.2)
	t.eq(npc.schedule_state, "work")
	var settled := npc.position_tiles
	npc.step(2.0, 420.0)
	t.eq(npc.position_tiles, settled, "idle when at target")

	# Evening social shift (time 850 s = ~19:28).
	npc.step(0.25, 850.0)
	t.eq(npc.schedule_state, "social")
	t.eq(sched_events[sched_events.size() - 1], [def.id, "social"])
	# Night sleep shift (time 1100 s = ~02:13).
	npc.step(0.25, 1100.0)
	t.eq(npc.schedule_state, "sleep")
	# Morning: work again with delta already advancing toward work.
	npc.step(0.25, 60.0)
	t.eq(npc.schedule_state, "work")
	t.eq(sched_events[sched_events.size() - 1], [def.id, "work"])

	# 24-tile home radius clamp: target beyond radius is clamped on x.
	npc.unassign_house()
	t.eq(npc.housed, false)
	t.eq(npc.schedule_state, "at_cabin")
	npc.position_tiles = Vector2(10, 10)
	npc.assign_house(home, Vector2i(100, 20), social, bed)
	for i in 30:
		npc.step(1.0, 420.0)
	t.almost(npc.position_tiles.x, 64.0, 0.001, "clamped to home.x + 24")
	t.almost(npc.position_tiles.y, 20.0, 0.001)
	# Negative direction clamps to home.x - 24.
	npc.assign_house(home, Vector2i(0, 20), social, bed)
	for i in 40:
		npc.step(1.0, 420.0)
	t.almost(npc.position_tiles.x, 16.0, 0.001, "clamped to home.x - 24")
	# Targets far beyond the radius clamp radially (vertical component too).
	npc.assign_house(home, Vector2i(home.x + 1, home.y + 200), social, bed)
	npc.schedule_state = "work"
	npc.position_tiles = Vector2(home.x + 1, home.y)
	npc.step(10.0, 100.0)
	t.check(npc.position_tiles.distance_to(Vector2(home)) <= 24.0001, "vertical target clamped within 24-tile radius")
	t.check(npc.position_tiles.y <= float(home.y) + 24.0001, "clamped y within home radius")

	# Blocked path teleports after 5 s of blocked walking, then resumes normally.
	var teleports: Array = []
	npc.teleported_home.connect(func(nid: StringName, tile: Vector2i) -> void:
		teleports.append([nid, tile])
	)
	npc.position_tiles = Vector2(40, 20)
	npc.assign_house(home, work, social, bed)
	# blocked=true, schedule switch resets blocked timer at first step? schedule already work from prior state? force fresh state:
	npc.schedule_state = "sleep"
	npc.step(2.5, 420.0, true)  # switch to work resets timer -> 0.0? step() adds delta after switch.
	# Transition sets blocked_timer_sec = 0 then path_blocked adds 2.5.
	t.eq(teleports.size(), 0)
	npc.step(2.4, 420.0, true)  # 4.9 s blocked, still short of 5 s
	t.eq(teleports.size(), 0, "no teleport before 5 s blocked")
	npc.step(0.2, 420.0, true)  # 5.1 s -> teleport
	t.eq(teleports.size(), 1)
	t.eq(teleports[0][0], def.id)
	t.eq(teleports[0][1], work)
	t.almost(npc.position_tiles.x, 50.0, 0.001, "teleported to target tile")
	t.almost(npc.position_tiles.y, 20.0, 0.001)
	t.almost(npc.blocked_timer_sec, 0.0, 0.001, "blocked timer reset after teleport")
	# Unblocked movement resets an in-progress blocked timer.
	npc.position_tiles = Vector2(40, 20)
	npc.step(3.0, 420.0, true)
	t.almost(npc.blocked_timer_sec, 3.0, 0.001)
	npc.step(0.05, 420.0, false)
	t.almost(npc.blocked_timer_sec, 0.0, 0.001)
	t.check(npc.position_tiles.x > 40.0, "unblocked movement resumes")
	# Teleport target also respects the 24-tile radius.
	npc.position_tiles = Vector2(40, 20)
	npc.assign_house(home, Vector2i(100, 20), social, bed)
	npc.schedule_state = "sleep"
	npc.step(5.5, 420.0, true)
	t.eq(teleports[teleports.size() - 1][1], Vector2i(64, 20), "blocked teleport target clamped to radius")
	t.almost(npc.position_tiles.x, 64.0, 0.001)

	# shop restock resets stock from def.
	npc.shop_stock[&"item.trail_rations"] = 0
	npc.restock_shop()
	t.eq(int(npc.shop_stock[&"item.trail_rations"]), 12)

	# Save/load round-trip preserving recruitment, housing, position, schedule, and stock.
	npc.position_tiles = Vector2(45.5, 21.25)
	npc.schedule_state = "social"
	npc.shop_stock[&"item.trail_rations"] = 5
	npc.recruit()
	var saved := npc.to_save_data()
	var loaded := NpcRuntime.new()
	loaded.setup(def, cabin)
	loaded.from_save_data(saved)
	t.eq(loaded.recruited, true)
	t.eq(loaded.housed, true)
	t.eq(loaded.home_tile, home)
	t.eq(loaded.position_tiles, Vector2(45.5, 21.25))
	t.eq(loaded.schedule_state, "social", "schedule restored from save key")
	t.eq(int(loaded.shop_stock[&"item.trail_rations"]), 5)
	t.eq(loaded.to_save_data(), saved, "save round-trip stable")
	# Negative stock clamped, missing fields default safely.
	loaded.from_save_data({"recruited": true, "stock": {"item.torch": -4}})
	t.eq(loaded.housed, false)
	t.eq(loaded.schedule_state, "at_cabin")
	t.eq(int(loaded.shop_stock[&"item.torch"]), 0)
	t.eq(loaded.position_tiles, Vector2.ZERO, "missing home and pos fall back to zero tile")
	t.eq(loaded.blocked_timer_sec, 0.0)
	# Missing/invalid schedule, non-finite pos, and unknown stock keys are sanitized.
	loaded.from_save_data({
		"recruited": true, "housed": true,
		"home": {"x": 5, "y": 6},
		"pos": {"x": NAN, "y": INF},
		"schedule": "dancing",
		"blocked_timer_sec": INF,
		"stock": {"item.torch": "many", "item.unknown": 5},
	})
	t.eq(loaded.schedule_state, "at_cabin", "unknown schedule sanitized")
	t.eq(loaded.position_tiles, Vector2(5, 6), "non-finite pos restores to home tile")
	t.eq(loaded.blocked_timer_sec, 0.0, "non-finite blocked timer sanitized")
	t.check(not loaded.shop_stock.has(&"item.unknown"), "unknown stock keys dropped")
	t.eq(int(loaded.shop_stock[&"item.torch"]), 0, "non-numeric saved stock resets to 0")
	# Blocked timer is preserved across save/load.
	loaded.from_save_data({
		"recruited": true, "housed": true,
		"home": {"x": 20, "y": 20}, "work": {"x": 24, "y": 20},
		"pos": {"x": 20, "y": 20}, "schedule": "work",
		"blocked_timer_sec": 2.5,
	})
	t.almost(loaded.blocked_timer_sec, 2.5, 0.001, "blocked timer restored from save")
	loaded.blocked_timer_sec = 3.0
	t.almost(float(loaded.to_save_data()["blocked_timer_sec"]), 3.0, 0.001, "blocked timer exported")
	# Zero/negative delta is a no-op.
	loaded.position_tiles = Vector2(3, 3)
	loaded.step(0.0, 420.0)
	loaded.step(-1.0, 420.0)
	t.eq(loaded.position_tiles, Vector2(3, 3))

	# Every housing/position tile field round-trips; missing fields fall back to home/zero.
	var full_saved := {
		"recruited": true,
		"housed": true,
		"cabin": {"x": 41, "y": 22},
		"home": {"x": 42, "y": 23},
		"work": {"x": 50, "y": 25},
		"social": {"x": 35, "y": 27},
		"bed": {"x": 46, "y": 24},
		"pos": {"x": 43.5, "y": 23.25},
		"schedule": "sleep",
		"blocked_timer_sec": 2.5,
		"stock": {
			"item.trail_rations": 5,
			"item.grilled_skipper": 0,
			"item.sunroot_seed": 0,
			"item.campfire": 0,
			"item.torch": 0,
		},
	}
	var restored := NpcRuntime.new()
	restored.setup(def, Vector2i(9, 9))
	restored.from_save_data(full_saved)
	t.eq(restored.recruited, true)
	t.eq(restored.housed, true)
	t.eq(restored.cabin_tile, Vector2i(41, 22))
	t.eq(restored.home_tile, Vector2i(42, 23))
	t.eq(restored.work_tile, Vector2i(50, 25))
	t.eq(restored.social_tile, Vector2i(35, 27))
	t.eq(restored.bed_tile, Vector2i(46, 24))
	t.eq(restored.position_tiles, Vector2(43.5, 23.25))
	t.eq(restored.schedule_state, "sleep")
	t.almost(restored.blocked_timer_sec, 2.5, 0.001, "blocked timer restored")
	t.eq(restored.to_save_data(), full_saved, "full save round-trip stable")
	# Post-load scheduling works from restored tiles (07:00 -> work at 4 tiles/s; schedule switch clears blocked timer).
	restored.step(4.0, 100.0)
	t.eq(restored.schedule_state, "work")
	t.eq(restored.position_tiles, Vector2(50, 25), "post-load step reaches restored work tile")
	# Missing tile fields default from home instead of stale setup state.
	var fallback_npc := NpcRuntime.new()
	var fallback_def := def.duplicate(true) as NpcDef
	fallback_def.home_radius_tiles = 24
	fallback_npc.setup(fallback_def, Vector2i(9, 9))
	fallback_npc.from_save_data({"recruited": true, "housed": true, "home": {"x": 60, "y": 40}})
	t.eq(fallback_npc.cabin_tile, Vector2i(60, 40), "missing cabin falls back to home")
	t.eq(fallback_npc.work_tile, Vector2i(60, 40))
	t.eq(fallback_npc.social_tile, Vector2i(60, 40))
	t.eq(fallback_npc.bed_tile, Vector2i(60, 40))
	t.eq(fallback_npc.position_tiles, Vector2(60, 40), "missing pos falls back to restored home tile")
	db.free()


func test_trade_service_pricing_stock_and_atomic_transactions(t) -> void:
	var db = load("res://core/content_db.gd").new()
	t.eq(db.load_all("res://data").size(), 0)
	# Sell price: explicit sell_price, else 25% of matching NPC buy_price, else 25% of item value.
	var rations := db.items[&"item.trail_rations"] as ItemDef
	t.eq(rations.value, 16)
	t.eq(TradeService.sell_price_for(rations), 4)
	var mantle := db.items[&"item.sunbask_mantle"] as ItemDef
	t.eq(mantle.value, 120)
	t.eq(TradeService.sell_price_for(mantle), 30)
	var marlow_def := db.npcs[&"npc.marlow"] as NpcDef
	t.eq(TradeService.sell_price_for(rations, marlow_def), 2, "matching NPC buy_price 8 -> 25% = 2")
	var cheap := rations.duplicate() as ItemDef
	cheap.value = 2
	t.eq(TradeService.sell_price_for(cheap), 0, "25% of 2 floors to 0 (no min-1)")
	cheap.value = 3
	t.eq(TradeService.sell_price_for(cheap), 0, "25% of 3 floors to 0")
	cheap.value = 4
	t.eq(TradeService.sell_price_for(cheap), 1)
	cheap.value = 1
	t.eq(TradeService.sell_price_for(cheap), 0)
	var unsellable := rations.duplicate() as ItemDef
	unsellable.sellable = false
	t.eq(TradeService.sell_price_for(unsellable), 0)
	var zero_value := rations.duplicate() as ItemDef
	zero_value.value = 0
	t.eq(TradeService.sell_price_for(zero_value), 0)
	var quest_item := rations.duplicate() as ItemDef
	quest_item.category = "quest"
	quest_item.sellable = true
	t.eq(TradeService.sell_price_for(quest_item), 0, "quest items unsellable even if flagged")
	t.eq(TradeService.sell_price_for(null), 0)
	# NPC-specific sell_price override (including explicit 0) wins over buy_price/value.
	var override_npc := (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	override_npc.shop_entries[0]["sell_price"] = 7
	t.eq(TradeService.sell_price_for(rations, override_npc), 7)
	override_npc.shop_entries[0]["sell_price"] = 0
	t.eq(TradeService.sell_price_for(rations, override_npc), 0, "explicit 0 sell_price stays unsellable")
	override_npc.shop_entries[0]["sell_price"] = null
	t.eq(TradeService.sell_price_for(rations, override_npc), 2, "null sell_price falls back to NPC buy_price")
	# No NPC in data uses sell_price override (fixed-price buy + 25% sell).
	for nid: StringName in db.npcs:
		for entry: Dictionary in (db.npcs[nid] as NpcDef).shop_entries:
			t.check(not entry.has("sell_price"), "no per-entry sell_price override in shipped data")

	var def := db.npcs[&"npc.marlow"] as NpcDef
	var npc := NpcRuntime.new()
	npc.setup(def, Vector2i(10, 10))
	var inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	var prog := PlayerProgression.new()
	prog.lumen = 100

	# Buy 2 trail rations at 8 each -> cost 16, stock 12 -> 10.
	var buy := TradeService.buy_item(npc, &"item.trail_rations", 2, inv, prog, db.items)
	t.eq(buy["ok"], true)
	t.eq(buy["spent"], 16)
	t.eq(prog.lumen, 84)
	t.eq(inv.count_item(&"item.trail_rations"), 2)
	t.eq(int(npc.shop_stock[&"item.trail_rations"]), 10)
	# Invalid requests.
	t.eq(TradeService.buy_item(null, &"item.trail_rations", 1, inv, prog, db.items)["error"], "invalid_request")
	t.eq(TradeService.buy_item(npc, &"item.trail_rations", 0, inv, prog, db.items)["error"], "invalid_request")
	t.eq(TradeService.buy_item(npc, &"item.trail_rations", -2, inv, prog, db.items)["error"], "invalid_request")
	t.eq(TradeService.buy_item(npc, &"item.sunbask_mantle", 1, inv, prog, db.items)["error"], "item_not_sold")
	t.eq(TradeService.buy_item(npc, &"item.trail_rations", 11, inv, prog, db.items)["error"], "out_of_stock")
	t.eq(prog.lumen, 84)
	t.eq(inv.count_item(&"item.trail_rations"), 2)
	t.eq(int(npc.shop_stock[&"item.trail_rations"]), 10)
	# Insufficient lumen: need 6 * 10 = 60? trail rations stock 10 at 8 = 80 > 84? use campfire: 8 at 12 = 96 > 84.
	t.eq(TradeService.buy_item(npc, &"item.campfire", 8, inv, prog, db.items)["error"], "insufficient_lumen")
	t.eq(prog.lumen, 84)
	t.eq(int(npc.shop_stock[&"item.campfire"]), 8)
	# Inventory full: atomic, lumen and stock unchanged.
	var full_inv := InventoryContainer.new(InventoryContainer.PLAYER_SLOTS)
	for i in InventoryContainer.PLAYER_SLOTS:
		full_inv.set_slot_direct(i, &"item.stone_block", 200, db.items)
	t.eq(TradeService.buy_item(npc, &"item.torch", 1, full_inv, prog, db.items)["error"], "inventory_full")
	t.eq(prog.lumen, 84)
	t.eq(int(npc.shop_stock[&"item.torch"]), 20)
	t.eq(full_inv.count_item(&"item.torch"), 0)
	# Zero-price shop entry rejected.
	var bad_price := (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	bad_price.shop_entries[0]["buy_price"] = 0
	var bad_npc := NpcRuntime.new()
	bad_npc.setup(bad_price, Vector2i(10, 10))
	t.eq(TradeService.buy_item(bad_npc, &"item.trail_rations", 1, inv, prog, db.items)["error"], "invalid_price")

	# Sell: marlow buys rations at floor(8 * 0.25) = 2 each; 2 rations -> +4 Lumen.
	t.eq(inv.count_item(&"item.trail_rations"), 2)
	t.eq(TradeService.sell_item(npc, &"item.trail_rations", 2, inv, prog, db.items)["ok"], true)
	t.eq(prog.lumen, 88, "sold 2 rations at 2 Lumen each (25% of NPC buy_price)")
	var sell := TradeService.sell_item(npc, &"item.trail_rations", 2, inv, prog, db.items)
	t.eq(sell["error"], "insufficient_items", "cannot sell more than owned")
	t.eq(inv.count_item(&"item.trail_rations"), 0)
	# Selling with explicit 0 sell_price is rejected as unsellable via sell_item too.
	inv.add_item(&"item.trail_rations", 1, db.items)
	var zero_entry_npc := npc
	var zero_def_npc := (db.npcs[&"npc.marlow"] as NpcDef).duplicate(true) as NpcDef
	zero_def_npc.shop_entries[0]["sell_price"] = 0
	zero_entry_npc.def = zero_def_npc
	t.eq(TradeService.sell_item(zero_entry_npc, &"item.trail_rations", 1, inv, prog, db.items)["error"], "unsellable")
	t.eq(inv.count_item(&"item.trail_rations"), 1, "failed unsellable transaction keeps item")
	t.eq(prog.lumen, 88)
	npc.def = db.npcs[&"npc.marlow"]
	TradeService.sell_item(npc, &"item.trail_rations", 1, inv, prog, db.items)
	t.eq(prog.lumen, 90)
	# Add 5 sunroots (value 8 -> sell 2 each) and sell 2 for 4 Lumen total.
	inv.add_item(&"item.sunroot", 5, db.items)
	var sunroot := db.items[&"item.sunroot"] as ItemDef
	var sun_price := TradeService.sell_price_for(sunroot)
	t.eq(sun_price, 2)
	var lumen_before := prog.lumen
	var sun_sell := TradeService.sell_item(npc, &"item.sunroot", 2, inv, prog, db.items)
	t.eq(sun_sell["ok"], true)
	t.eq(sun_sell["earned"], sun_price * 2)
	t.eq(prog.lumen, lumen_before + sun_price * 2)
	t.eq(inv.count_item(&"item.sunroot"), 3)
	# Unsellable items rejected without inventory changes.
	var rations_defs: Dictionary = db.items.duplicate()
	rations_defs[&"item.sunroot"] = unsellable
	var inv_before := inv.count_item(&"item.sunroot")
	t.eq(TradeService.sell_item(npc, &"item.sunroot", 1, inv, prog, rations_defs)["error"], "unsellable")
	t.eq(inv.count_item(&"item.sunroot"), inv_before)
	var quest_defs: Dictionary = db.items.duplicate()
	quest_defs[&"item.sunroot"] = quest_item
	t.eq(TradeService.sell_item(npc, &"item.sunroot", 1, inv, prog, quest_defs)["error"], "unsellable")
	# Invalid sell requests.
	t.eq(TradeService.sell_item(npc, &"item.missing_item", 1, inv, prog, db.items)["error"], "unknown_item")
	t.eq(TradeService.sell_item(npc, &"item.sunroot", 0, inv, prog, db.items)["error"], "invalid_request")
	t.eq(TradeService.sell_item(null, &"item.sunroot", 1, inv, prog, db.items)["ok"], true, "sell works without NPC")
	# Value-0 items are rejected as unsellable.
	inv.add_item(&"item.wood_block", 1, db.items)
	t.eq(TradeService.sell_price_for(db.items[&"item.wood_block"]), 0)
	t.eq(TradeService.sell_item(npc, &"item.wood_block", 1, inv, prog, db.items)["error"], "unsellable")
	# Sell price computed from the passed item def, not the db entry (same value here).
	db.free()
