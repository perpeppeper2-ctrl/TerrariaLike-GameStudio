class_name HealthComponent
extends RefCounted
## Health, invulnerability window, and active status effect manager
## (docs/ARCHITECTURE.md §6, GDD §4.4, AC-08).

signal damaged(amount: int, source_id: StringName)
signal healed(amount: int)
signal died
signal status_changed

const PLAYER_IFRAME_SEC := 0.5
const ENEMY_HIT_COOLDOWN_SEC := 0.2

var max_hp: int = 100
var current_hp: int = 100
var defense: int = 0
var resistances: Dictionary = {}
var hit_invuln_sec: float = PLAYER_IFRAME_SEC
var invuln_timer: float = 0.0
var is_dead: bool = false
var is_creative: bool = false
var active_statuses: Dictionary = {}  # StringName -> {remaining, tick_timer, def}


func _init(p_max_hp: int = 100, p_hit_invuln_sec: float = PLAYER_IFRAME_SEC) -> void:
	max_hp = maxi(1, p_max_hp)
	current_hp = max_hp
	hit_invuln_sec = maxf(0.0, p_hit_invuln_sec)


func set_max_hp(new_max: int, refill: bool = false) -> void:
	max_hp = maxi(1, new_max)
	if refill:
		current_hp = max_hp
		is_dead = false
	else:
		current_hp = mini(current_hp, max_hp)


func reset_full() -> void:
	current_hp = max_hp
	invuln_timer = 0.0
	is_dead = false


func heal(amount: int) -> int:
	if is_dead or amount <= 0:
		return 0
	var before := current_hp
	current_hp = mini(max_hp, current_hp + amount)
	var gained := current_hp - before
	if gained > 0:
		healed.emit(gained)
	return gained


func apply_damage(
	request: DamageRequest,
	status_defs: Dictionary = {},
	knockback_resist_pct: float = 0.0
) -> DamageResult:
	var result := DamageResult.new()
	if is_dead or is_creative or request == null:
		return result
	var invuln := invuln_timer > 0.0 and not request.bypass_invuln
	var stats := {
		"current_hp": current_hp,
		"defense": defense,
		"resistances": resistances,
		"invulnerable": invuln,
		"knockback_resist_pct": knockback_resist_pct,
	}
	result = DamageResolver.apply(stats, request)
	if not result.applied:
		return result
	current_hp = maxi(0, current_hp - result.final_damage)
	if not request.bypass_invuln:
		invuln_timer = hit_invuln_sec
	result.applied_statuses.clear()
	for status_id: StringName in request.status_effects:
		var def := status_defs.get(status_id) as StatusEffectDef
		if def != null and apply_status(def):
			result.applied_statuses.append(status_id)
	damaged.emit(result.final_damage, request.source_id)
	if current_hp <= 0:
		is_dead = true
		died.emit()
	return result


func apply_status(def: StatusEffectDef, duration_override: float = -1.0) -> bool:
	if def == null or def.id.is_empty():
		return false
	var duration := duration_override if duration_override >= 0.0 else def.duration_default_sec
	var emitted := false
	if def.stack_rule == "replace" and _is_well_fed(def):
		for existing_id: StringName in active_statuses.keys():
			var existing_def: StatusEffectDef = active_statuses[existing_id]["def"]
			if _is_well_fed(existing_def) and existing_id != def.id:
				active_statuses.erase(existing_id)
				emitted = true
	if active_statuses.has(def.id):
		var entry: Dictionary = active_statuses[def.id]
		match def.stack_rule:
			"none":
				return false
			"extend_to_max":
				entry["remaining"] = maxf(float(entry["remaining"]), duration)
			_:
				entry["remaining"] = duration
		entry["def"] = def
		if emitted:
			status_changed.emit()
		return true
	active_statuses[def.id] = {
		"remaining": duration,
		"tick_timer": 0.0,
		"def": def,
	}
	status_changed.emit()
	return true


func remove_status(status_id: StringName) -> bool:
	if active_statuses.erase(status_id):
		status_changed.emit()
		return true
	return false


func has_status(status_id: StringName) -> bool:
	return active_statuses.has(status_id)


func clear_all_statuses() -> void:
	if not active_statuses.is_empty():
		active_statuses.clear()
		status_changed.emit()


func step(delta: float) -> void:
	if delta <= 0.0:
		return
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
	var expired: Array[StringName] = []
	var changed_any := false
	for status_id: StringName in active_statuses.keys():
		if not active_statuses.has(status_id):
			continue
		var entry: Dictionary = active_statuses[status_id]
		var def: StatusEffectDef = entry["def"]
		if def.tick_interval_sec > 0.0 and def.hp_delta_per_tick != 0 and not is_dead and not is_creative:
			var tick_timer := float(entry["tick_timer"]) + delta
			while tick_timer >= def.tick_interval_sec and not is_dead:
				tick_timer -= def.tick_interval_sec
				if def.hp_delta_per_tick < 0:
					var dmg_req := DamageRequest.new(def.id, &"self", -def.hp_delta_per_tick, "true", 0.0)
					dmg_req.ignore_defense = true
					dmg_req.bypass_invuln = true
					apply_damage(dmg_req)
				else:
					heal(def.hp_delta_per_tick)
			entry["tick_timer"] = tick_timer
		var rem := float(entry["remaining"]) - delta
		if rem <= 0.0:
			expired.append(status_id)
		else:
			entry["remaining"] = rem
	for status_id: StringName in expired:
		active_statuses.erase(status_id)
		changed_any = true
	if changed_any:
		status_changed.emit()


func stat_modifiers() -> Dictionary:
	var move_speed_pct := 0.0
	var damage_dealt_pct := 0.0
	for status_id: StringName in active_statuses:
		var def: StatusEffectDef = active_statuses[status_id]["def"]
		move_speed_pct += float(def.stat_modifiers.get("move_speed_pct", 0.0))
		damage_dealt_pct += float(def.stat_modifiers.get("damage_dealt_pct", 0.0))
	return {
		"move_speed_pct": move_speed_pct,
		"damage_dealt_pct": damage_dealt_pct,
	}


static func _is_well_fed(def: StatusEffectDef) -> bool:
	return String(def.id).begins_with("status.well_fed_") or def.tags.has("well_fed")
