class_name DamageResolver
extends RefCounted
## Pure GDD §4.4 damage and fall-damage formulas (AC-08, AC-11).

const MAX_DEFENSE_REDUCTION := 0.8
const DEFENSE_SCALE := 60.0
const FALL_SAFE_TILES := 15.0
const FALL_DAMAGE_PER_TILE := 4.0


static func compute_damage(
	base_damage: int,
	defense: int,
	damage_type: String = "physical",
	resistances: Dictionary = {},
	attacker_damage_mult: float = 1.0,
	ignore_defense: bool = false
) -> int:
	if base_damage <= 0 or attacker_damage_mult <= 0.0:
		return 0
	var resist := clampf(float(resistances.get(damage_type, 1.0)), 0.0, 2.0)
	if resist <= 0.0:
		return 0
	var scaled := float(base_damage) * attacker_damage_mult
	if not ignore_defense:
		var safe_def := maxi(0, defense)
		var reduction := minf(MAX_DEFENSE_REDUCTION, float(safe_def) / (float(safe_def) + DEFENSE_SCALE))
		scaled *= (1.0 - reduction)
	scaled *= resist
	return maxi(1, roundi(scaled))


static func compute_fall_damage(tiles_fallen: float, is_creative: bool = false) -> int:
	if is_creative or tiles_fallen < FALL_SAFE_TILES:
		return 0
	return maxi(1, roundi((tiles_fallen - FALL_SAFE_TILES) * FALL_DAMAGE_PER_TILE))


static func apply(target_stats: Dictionary, request: DamageRequest) -> DamageResult:
	var result := DamageResult.new()
	if request == null or request.base_damage <= 0:
		return result
	if bool(target_stats.get("invulnerable", false)) and not request.bypass_invuln:
		return result
	var defense := int(target_stats.get("defense", 0))
	var resistances: Dictionary = target_stats.get("resistances", {})
	var final_dmg := compute_damage(
		request.base_damage,
		defense,
		request.damage_type,
		resistances,
		request.attacker_damage_mult,
		request.ignore_defense
	)
	var current_hp := int(target_stats.get("current_hp", 0))
	var kb_resist := clampf(float(target_stats.get("knockback_resist_pct", 0.0)), 0.0, 0.8)
	result.applied = true
	result.final_damage = final_dmg
	result.killed = (current_hp - final_dmg) <= 0
	result.knockback_applied = maxf(0.0, request.knockback) * (1.0 - kb_resist)
	result.applied_statuses = request.status_effects.duplicate()
	return result
