class_name EnemyRuntime
extends RefCounted
## Pure fixed-tick enemy combat & behavior runtime (GDD §6, ARCHITECTURE.md §6, AC-08/09).

signal attacked_target(request: DamageRequest)
signal died(enemy_id: StringName, xp_reward: int, loot: Array[Dictionary])

enum AttackState { IDLE, WINDUP, ACTIVE, RECOVERY }

const KNOCKBACK_DECAY_PX_S := 480.0

var def: EnemyDef
var health: HealthComponent
var position: Vector2 = Vector2.ZERO
var velocity: Vector2 = Vector2.ZERO
var attack_state: int = AttackState.IDLE
var state_timer: float = 0.0
var cooldown_timer: float = 0.0
var active_attack: Dictionary = {}
var hit_this_swing: bool = false
var loot_seed: int = 1
var knockback_velocity_x: float = 0.0
var _death_emitted: bool = false
var _last_loot_tables: Dictionary = {}


func _init(
	p_def: EnemyDef,
	spawn_pos: Vector2 = Vector2.ZERO,
	p_loot_seed: int = 1
) -> void:
	def = p_def
	position = spawn_pos
	loot_seed = p_loot_seed
	var hp := 20 if p_def == null else maxi(1, p_def.max_hp)
	health = HealthComponent.new(hp, HealthComponent.ENEMY_HIT_COOLDOWN_SEC)
	if p_def != null:
		health.defense = p_def.defense
		health.resistances = p_def.resistances.duplicate()


func is_dead() -> bool:
	return health.is_dead


func take_hit(
	request: DamageRequest,
	loot_tables: Dictionary = {},
	status_defs: Dictionary = {},
	attacker_x: float = NAN
) -> DamageResult:
	if not loot_tables.is_empty():
		_last_loot_tables = loot_tables
	var res := health.apply_damage(request, status_defs)
	if res.applied and res.knockback_applied > 0.0 and not health.is_dead:
		var dir := 0.0
		if request != null and not is_zero_approx(request.knockback_dir):
			dir = 1.0 if request.knockback_dir > 0.0 else -1.0
		elif not is_nan(attacker_x):
			dir = 1.0 if position.x >= attacker_x else -1.0
		if not is_zero_approx(dir):
			knockback_velocity_x = dir * res.knockback_applied
	if health.is_dead:
		_emit_death_once(_last_loot_tables)
	return res


func roll_drops(loot_tables: Dictionary) -> Array[Dictionary]:
	if def == null or def.loot_table_id.is_empty():
		return []
	var table := loot_tables.get(def.loot_table_id) as LootTableDef
	if table == null:
		return []
	return table.roll_loot(loot_seed)


## Advances AI movement, knockback decay, DoT ticks, and windup->active->recovery->cooldown.
## Returns a DamageRequest on the frame an active attack hits the target within range, else null.
func step(
	delta: float,
	target_pos: Vector2,
	target_alive: bool = true,
	loot_tables: Dictionary = {}
) -> DamageRequest:
	if not loot_tables.is_empty():
		_last_loot_tables = loot_tables
	if delta <= 0.0 or def == null or health.is_dead:
		return null
	health.step(delta)
	if health.is_dead:
		_emit_death_once(_last_loot_tables)
		return null
	if cooldown_timer > 0.0:
		cooldown_timer = maxf(0.0, cooldown_timer - delta)

	if not is_zero_approx(knockback_velocity_x):
		position.x += knockback_velocity_x * delta
		knockback_velocity_x = move_toward(knockback_velocity_x, 0.0, KNOCKBACK_DECAY_PX_S * delta)

	var mods := health.stat_modifiers()
	var speed_mult := maxf(0.2, 1.0 + float(mods.get("move_speed_pct", 0.0)))
	var primary: Dictionary = {} if def.attacks.is_empty() else def.attacks[0]
	var attack_range := float(primary.get("range", 24.0))
	var dist := position.distance_to(target_pos)

	if attack_state == AttackState.IDLE:
		if target_alive and dist > attack_range * 0.85 and absf(knockback_velocity_x) < 1.0:
			var dir := (target_pos - position).normalized()
			velocity.x = dir.x * def.move_speed * speed_mult
			position.x += velocity.x * delta
		else:
			velocity.x = 0.0
		if target_alive and not primary.is_empty() and dist <= attack_range and cooldown_timer <= 0.0:
			active_attack = primary
			attack_state = AttackState.WINDUP
			state_timer = float(primary.get("windup_sec", 0.3))
			hit_this_swing = false
		return null

	state_timer -= delta
	if attack_state == AttackState.WINDUP:
		if state_timer <= 0.0:
			attack_state = AttackState.ACTIVE
			state_timer = float(active_attack.get("active_sec", 0.15))
		return null

	if attack_state == AttackState.ACTIVE:
		var emitted: DamageRequest = null
		if target_alive and not hit_this_swing and position.distance_to(target_pos) <= attack_range + 4.0:
			hit_this_swing = true
			var dealt_mult := maxf(0.1, 1.0 + float(mods.get("damage_dealt_pct", 0.0)))
			emitted = DamageRequest.new(
				def.id,
				&"player",
				int(active_attack.get("damage", 5)),
				String(active_attack.get("damage_type", "physical")),
				float(active_attack.get("knockback", 80.0)),
				1.0 if target_pos.x >= position.x else -1.0
			)
			emitted.attacker_damage_mult = dealt_mult
			var st_id := StringName(str(active_attack.get("status_effect_id", "")))
			if not st_id.is_empty():
				emitted.status_effects.append(st_id)
			attacked_target.emit(emitted)
		if state_timer <= 0.0:
			attack_state = AttackState.RECOVERY
			state_timer = float(active_attack.get("recovery_sec", 0.2))
		return emitted

	if attack_state == AttackState.RECOVERY:
		if state_timer <= 0.0:
			attack_state = AttackState.IDLE
			var windup := float(active_attack.get("windup_sec", 0.0))
			var active_t := float(active_attack.get("active_sec", 0.0))
			var rec := float(active_attack.get("recovery_sec", 0.0))
			var total_cd := float(active_attack.get("cooldown_sec", windup + active_t + rec))
			cooldown_timer = maxf(0.0, total_cd - (windup + active_t + rec))
			active_attack = {}
	return null


func _emit_death_once(loot_tables: Dictionary) -> void:
	if _death_emitted:
		return
	_death_emitted = true
	var drops := roll_drops(loot_tables)
	var xp := 0 if def == null else def.xp_reward()
	var eid := &"" if def == null else def.id
	died.emit(eid, xp, drops)
