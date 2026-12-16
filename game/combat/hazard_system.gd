class_name HazardSystem
extends RefCounted
## Pure fixed-tick environmental hazard evaluator (GDD §4.4, AC-11):
## cold (Frostpeak night/snow), heat (Cinder Peaks), drowning, and lava.

const EXPOSURE_THRESHOLD_SEC := 6.0
const WARM_INTERIOR_CLEAR_SEC := 2.0
const BREATH_MAX_SEC := 20.0
const DROWNING_DPS := 5
const LAVA_DPS := 25

var cold_exposure_sec: float = 0.0
var heat_exposure_sec: float = 0.0
var warm_clear_sec: float = 0.0
var breath_sec: float = BREATH_MAX_SEC
var drown_tick_timer: float = 0.0
var lava_tick_timer: float = 0.0


func reset() -> void:
	cold_exposure_sec = 0.0
	heat_exposure_sec = 0.0
	warm_clear_sec = 0.0
	breath_sec = BREATH_MAX_SEC
	drown_tick_timer = 0.0
	lava_tick_timer = 0.0


## Context keys:
## - in_cold_zone: bool (Frostpeak at night or snowfall/blizzard)
## - in_heat_zone: bool (Cinder Peaks)
## - near_lit_campfire: bool (within 8 tiles)
## - in_warm_interior: bool
## - in_water: bool
## - in_lava: bool
## - cold_immune: bool (Sunbask Mantle / Warming Tonic / status.cold_immune)
## - heat_immune: bool (Frostward Charm / Cooling Tonic / status.heat_immune)
func step(
	delta: float,
	health: HealthComponent,
	context: Dictionary,
	status_defs: Dictionary
) -> void:
	if delta <= 0.0 or health == null or health.is_dead or health.is_creative:
		return
	_step_cold(delta, health, context, status_defs)
	_step_heat(delta, health, context, status_defs)
	_step_drowning(delta, health, context)
	_step_lava(delta, health, context)


func _step_cold(
	delta: float,
	health: HealthComponent,
	context: Dictionary,
	status_defs: Dictionary
) -> void:
	var immune := bool(context.get("cold_immune", false)) or health.has_status(&"status.cold_immune")
	var near_fire := bool(context.get("near_lit_campfire", false))
	var warm_interior := bool(context.get("in_warm_interior", false))
	var cold_zone := bool(context.get("in_cold_zone", false))
	if immune or near_fire:
		cold_exposure_sec = 0.0
		warm_clear_sec = 0.0
		health.remove_status(&"status.chilled")
		return
	if warm_interior:
		cold_exposure_sec = 0.0
		warm_clear_sec += delta
		if warm_clear_sec >= WARM_INTERIOR_CLEAR_SEC:
			health.remove_status(&"status.chilled")
		return
	warm_clear_sec = 0.0
	if cold_zone:
		cold_exposure_sec += delta
		if cold_exposure_sec >= EXPOSURE_THRESHOLD_SEC:
			var chilled := status_defs.get(&"status.chilled") as StatusEffectDef
			if chilled != null:
				health.apply_status(chilled)
	else:
		cold_exposure_sec = 0.0


func _step_heat(
	delta: float,
	health: HealthComponent,
	context: Dictionary,
	status_defs: Dictionary
) -> void:
	var immune := bool(context.get("heat_immune", false)) or health.has_status(&"status.heat_immune")
	var heat_zone := bool(context.get("in_heat_zone", false))
	if immune:
		heat_exposure_sec = 0.0
		health.remove_status(&"status.scorched")
		return
	if heat_zone:
		heat_exposure_sec += delta
		if heat_exposure_sec >= EXPOSURE_THRESHOLD_SEC:
			var scorched := status_defs.get(&"status.scorched") as StatusEffectDef
			if scorched != null:
				health.apply_status(scorched)
	else:
		heat_exposure_sec = 0.0


func _step_drowning(delta: float, health: HealthComponent, context: Dictionary) -> void:
	if not bool(context.get("in_water", false)):
		breath_sec = BREATH_MAX_SEC
		drown_tick_timer = 0.0
		return
	if breath_sec > 0.0:
		breath_sec = maxf(0.0, breath_sec - delta)
		return
	drown_tick_timer += delta
	while drown_tick_timer >= 1.0 and not health.is_dead:
		drown_tick_timer -= 1.0
		var req := DamageRequest.new(&"hazard.drowning", &"player", DROWNING_DPS, "true", 0.0)
		req.ignore_defense = true
		req.bypass_invuln = true
		health.apply_damage(req)


func _step_lava(delta: float, health: HealthComponent, context: Dictionary) -> void:
	if not bool(context.get("in_lava", false)):
		lava_tick_timer = 0.0
		return
	lava_tick_timer += delta
	while lava_tick_timer >= 1.0 and not health.is_dead:
		lava_tick_timer -= 1.0
		var req := DamageRequest.new(&"hazard.lava", &"player", LAVA_DPS, "true", 0.0)
		req.ignore_defense = true
		req.bypass_invuln = true
		health.apply_damage(req)
