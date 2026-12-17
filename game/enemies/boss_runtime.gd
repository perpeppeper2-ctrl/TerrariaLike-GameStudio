class_name BossRuntime
extends RefCounted
## Fixed-tick boss encounter state machine with phases, telegraphs, arena seal/reopen,
## add cap <= 6, and defeat flag persistence (docs/GDD.md §6, DATA_SCHEMAS §2.6, AC-10).

signal encounter_started(boss_id: StringName)
signal phase_changed(phase_index: int, banner_key: String)
signal arena_sealed_changed(sealed: bool)
signal attacked_target(request: DamageRequest)
signal add_summoned(enemy_id: StringName)
signal defeated(boss_id: StringName, defeat_flag: StringName, rewards: Array[Dictionary], xp: int)
signal encounter_ended_player_death(boss_id: StringName)

enum State { IDLE, WINDUP, ACTIVE, RECOVERY }

const MAX_ADDS_HARD_CAP := 6
const PHASE_INVULN_SEC := 3.0

var def: BossDef
var health: HealthComponent
var position: Vector2 = Vector2.ZERO
var phase_index: int = 0
var arena_sealed: bool = false
var active_adds: int = 0
var attack_state: int = State.IDLE
var state_timer: float = 0.0
var cooldown_timer: float = 0.0
var attack_cursor: int = 0
var active_attack: Dictionary = {}
var hit_this_swing: bool = false
var encounter_active: bool = false
var phase_invuln_remaining_sec: float = 0.0


func _init(p_def: BossDef, spawn_pos: Vector2 = Vector2.ZERO) -> void:
	def = p_def
	position = spawn_pos
	var hp := 200 if p_def == null else maxi(1, p_def.max_hp)
	health = HealthComponent.new(hp, HealthComponent.ENEMY_HIT_COOLDOWN_SEC)
	if p_def != null:
		health.defense = p_def.defense
		health.resistances = p_def.resistances.duplicate()


func start_encounter() -> bool:
	if def == null or encounter_active or health.is_dead:
		return false
	_reset_encounter_state()
	encounter_active = true
	arena_sealed = true
	arena_sealed_changed.emit(true)
	encounter_started.emit(def.id)
	if not def.phases.is_empty():
		phase_changed.emit(0, str(def.phases[0].get("banner_key", "")))
	return true


func on_player_died() -> void:
	if not encounter_active:
		return
	encounter_active = false
	arena_sealed = false
	_reset_encounter_state()
	arena_sealed_changed.emit(false)
	encounter_ended_player_death.emit(def.id if def != null else &"")


func _reset_encounter_state() -> void:
	if health != null:
		health.reset_full()
	phase_index = 0
	attack_state = State.IDLE
	state_timer = 0.0
	cooldown_timer = 0.0
	attack_cursor = 0
	active_attack = {}
	hit_this_swing = false
	active_adds = 0
	phase_invuln_remaining_sec = 0.0


func summon_add(enemy_id: StringName) -> bool:
	if def == null or not encounter_active:
		return false
	var cap := mini(MAX_ADDS_HARD_CAP, def.max_adds)
	if active_adds >= cap:
		return false
	active_adds += 1
	add_summoned.emit(enemy_id)
	return true


func notify_add_died() -> void:
	active_adds = maxi(0, active_adds - 1)


func is_phase_invulnerable() -> bool:
	if def == null or phase_index < 0 or phase_index >= def.phases.size():
		return false
	if not bool(def.phases[phase_index].get("invulnerable", false)):
		return false
	return phase_invuln_remaining_sec > 0.0


func take_hit(request: DamageRequest, progression_flags: Dictionary = {}) -> DamageResult:
	if def == null or not encounter_active or health.is_dead:
		return DamageResult.new()
	if is_phase_invulnerable() and not request.bypass_invuln:
		return DamageResult.new()
	var res := health.apply_damage(request)
	if res.applied and not health.is_dead:
		_update_phase()
	if health.is_dead and encounter_active:
		encounter_active = false
		arena_sealed = false
		active_adds = 0
		arena_sealed_changed.emit(false)
		if not def.defeat_flag.is_empty():
			progression_flags[def.defeat_flag] = true
		var xp := def.xp_reward()
		defeated.emit(def.id, def.defeat_flag, def.rewards.duplicate(true), xp)
	return res


func step(delta: float, target_pos: Vector2, target_alive: bool = true) -> DamageRequest:
	if not encounter_active or def == null or health.is_dead or delta <= 0.0:
		return null
	if not target_alive:
		on_player_died()
		return null
	health.step(delta)
	phase_invuln_remaining_sec = maxf(0.0, phase_invuln_remaining_sec - delta)
	if cooldown_timer > 0.0:
		cooldown_timer = maxf(0.0, cooldown_timer - delta)
	if def.attacks.is_empty():
		return null
	if attack_state == State.IDLE:
		var atk: Dictionary = def.attacks[attack_cursor % def.attacks.size()]
		var arange := float(atk.get("range", 64.0))
		var dist := position.distance_to(target_pos)
		if dist > arange * 0.85:
			var dir := (target_pos - position).normalized()
			position += dir * def.move_speed * delta
		if dist <= arange and cooldown_timer <= 0.0:
			active_attack = atk
			attack_cursor += 1
			attack_state = State.WINDUP
			state_timer = float(atk.get("windup_sec", 0.4))
			hit_this_swing = false
		return null

	state_timer -= delta
	if attack_state == State.WINDUP:
		if state_timer <= 0.0:
			attack_state = State.ACTIVE
			state_timer = float(active_attack.get("active_sec", 0.2))
		return null

	if attack_state == State.ACTIVE:
		var emitted: DamageRequest = null
		var arange := float(active_attack.get("range", 64.0))
		if not hit_this_swing and position.distance_to(target_pos) <= arange + 12.0:
			hit_this_swing = true
			emitted = DamageRequest.new(
				def.id,
				&"player",
				int(active_attack.get("damage", 15)),
				String(active_attack.get("damage_type", "physical")),
				float(active_attack.get("knockback", 120.0)),
				1.0 if target_pos.x >= position.x else -1.0
			)
			attacked_target.emit(emitted)
		if state_timer <= 0.0:
			attack_state = State.RECOVERY
			state_timer = float(active_attack.get("recovery_sec", 0.3))
		return emitted

	if attack_state == State.RECOVERY:
		if state_timer <= 0.0:
			attack_state = State.IDLE
			var w := float(active_attack.get("windup_sec", 0.0))
			var a := float(active_attack.get("active_sec", 0.0))
			var r := float(active_attack.get("recovery_sec", 0.0))
			var cd := float(active_attack.get("cooldown_sec", w + a + r))
			cooldown_timer = maxf(0.0, cd - (w + a + r))
			active_attack = {}
	return null


func _update_phase() -> void:
	if def == null or def.phases.is_empty():
		return
	var hp_ratio := float(health.current_hp) / float(maxi(1, health.max_hp))
	var next_idx := phase_index
	for i in range(phase_index + 1, def.phases.size()):
		var threshold := float(def.phases[i].get("threshold", 0.0))
		if hp_ratio <= threshold:
			next_idx = i
	if next_idx != phase_index:
		phase_index = next_idx
		phase_invuln_remaining_sec = PHASE_INVULN_SEC \
			if bool(def.phases[phase_index].get("invulnerable", false)) else 0.0
		phase_changed.emit(phase_index, str(def.phases[phase_index].get("banner_key", "")))
