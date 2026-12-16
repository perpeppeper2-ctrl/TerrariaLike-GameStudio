class_name PlayerProgression
extends RefCounted
## Player XP, level 1..30 scaling, skill allocation, and campfire respec
## (docs/GDD.md §4.1–4.2, docs/DATA_SCHEMAS.md §2.4, AC-05).

signal leveled_up(new_level: int)
signal skill_allocated(skill_id: StringName, rank: int)
signal respec_completed(refunded_points: int)

const MIN_LEVEL := 1
const MAX_LEVEL := 30
const BASE_HP := 100
const BASE_STAMINA := 100
const BASE_MANA := 50
const HP_PER_LEVEL := 5
const STAMINA_PER_LEVEL := 2
const MANA_PER_LEVEL := 2
const RESPEC_COST_LUMEN := 100
const CAMPFIRE_STATION_ID := &"station.campfire"
const RESPEC_RANGE_TILES := 4
const DISCIPLINES: Array[String] = ["vanguard", "wayfarer", "arcanist"]

var level: int = 1
var xp: int = 0
var discipline: String = "wayfarer"
var skill_points: int = 0
var allocated_skills: Dictionary = {}  # StringName -> int rank
var lumen: int = 0
var progression_flags: Dictionary = {}

var current_hp: int = BASE_HP
var current_stamina: float = float(BASE_STAMINA)
var current_mana: float = float(BASE_MANA)


static func xp_to_next(current_level: int) -> int:
	if current_level >= MAX_LEVEL:
		return 0
	return 100 + 50 * (maxi(1, current_level) - 1)


func max_hp() -> int:
	return BASE_HP + (level - 1) * HP_PER_LEVEL


func max_stamina() -> int:
	return BASE_STAMINA + (level - 1) * STAMINA_PER_LEVEL


func max_mana() -> int:
	return BASE_MANA + (level - 1) * MANA_PER_LEVEL


func refill_vitals() -> void:
	current_hp = max_hp()
	current_stamina = float(max_stamina())
	current_mana = float(max_mana())


## Grants XP, handles multi-level gains up to level 30, grants 1 skill point per
## level gained, and refills HP/stamina/mana on every level-up.
func add_xp(amount: int, is_creative: bool = false) -> int:
	if is_creative or amount <= 0 or level >= MAX_LEVEL:
		return 0
	xp += amount
	var levels_gained := 0
	while level < MAX_LEVEL:
		var needed := xp_to_next(level)
		if xp < needed:
			break
		xp -= needed
		level += 1
		skill_points += 1
		levels_gained += 1
		refill_vitals()
		leveled_up.emit(level)
	if level >= MAX_LEVEL:
		xp = 0
	return levels_gained


func get_skill_rank(skill_id: StringName) -> int:
	return int(allocated_skills.get(skill_id, 0))


func spent_skill_points() -> int:
	var total := 0
	for skill_id: StringName in allocated_skills:
		total += int(allocated_skills[skill_id])
	return total


func allocate_skill(skill_id: StringName, skill_defs: Dictionary) -> Dictionary:
	var def := skill_defs.get(skill_id) as SkillDef
	if def == null:
		return {"ok": false, "error": "unknown_skill"}
	if skill_points < 1:
		return {"ok": false, "error": "no_skill_points"}
	var current_rank := get_skill_rank(skill_id)
	if current_rank >= def.max_rank:
		return {"ok": false, "error": "max_rank_reached"}
	for prereq: StringName in def.prerequisites:
		var prereq_def := skill_defs.get(prereq) as SkillDef
		if prereq_def == null or prereq_def.tier >= def.tier:
			return {"ok": false, "error": "invalid_prerequisite"}
		if get_skill_rank(prereq) < 1:
			return {"ok": false, "error": "prerequisite_not_met"}
	skill_points -= 1
	var next_rank := current_rank + 1
	allocated_skills[skill_id] = next_rank
	skill_allocated.emit(skill_id, next_rank)
	return {"ok": true, "rank": next_rank}


func has_lit_campfire_nearby(
	world: WorldState,
	origin_pos: Vector2i,
	tile_defs: Dictionary
) -> bool:
	var stations := CraftingService.nearby_stations(world, origin_pos, tile_defs, RESPEC_RANGE_TILES)
	return CAMPFIRE_STATION_ID in stations


func respec(
	world: WorldState,
	origin_pos: Vector2i,
	tile_defs: Dictionary
) -> Dictionary:
	if not has_lit_campfire_nearby(world, origin_pos, tile_defs):
		return {"ok": false, "error": "missing_campfire"}
	var spent := spent_skill_points()
	if spent <= 0:
		return {"ok": false, "error": "no_allocated_skills"}
	if lumen < RESPEC_COST_LUMEN:
		return {"ok": false, "error": "insufficient_lumen"}
	lumen -= RESPEC_COST_LUMEN
	allocated_skills.clear()
	skill_points += spent
	respec_completed.emit(spent)
	return {"ok": true, "refunded": spent}


func aggregate_skill_bonuses(skill_defs: Dictionary) -> Dictionary:
	var melee_dmg_pct := 0.0
	var ranged_dmg_pct := 0.0
	var magic_dmg_pct := 0.0
	var defense_bonus := 0
	var move_speed_pct := 0.0
	var max_hp_bonus := 0
	for skill_id: StringName in allocated_skills:
		var rank := int(allocated_skills[skill_id])
		if rank <= 0:
			continue
		var def := skill_defs.get(skill_id) as SkillDef
		if def == null:
			continue
		melee_dmg_pct += float(def.effects.get("melee_damage_pct_per_rank", 0.0)) * float(rank)
		ranged_dmg_pct += float(def.effects.get("ranged_damage_pct_per_rank", 0.0)) * float(rank)
		magic_dmg_pct += float(def.effects.get("magic_damage_pct_per_rank", 0.0)) * float(rank)
		defense_bonus += int(def.effects.get("defense_per_rank", 0)) * rank
		move_speed_pct += float(def.effects.get("move_speed_pct_per_rank", 0.0)) * float(rank)
		max_hp_bonus += int(def.effects.get("max_hp_per_rank", 0)) * rank
	return {
		"melee_damage_pct": melee_dmg_pct,
		"ranged_damage_pct": ranged_dmg_pct,
		"magic_damage_pct": magic_dmg_pct,
		"defense_bonus": defense_bonus,
		"move_speed_pct": move_speed_pct,
		"max_hp_bonus": max_hp_bonus,
	}


func to_save_data() -> Dictionary:
	var skills_out: Dictionary = {}
	for k: StringName in allocated_skills:
		skills_out[String(k)] = int(allocated_skills[k])
	var flags_out: Dictionary = {}
	for k: Variant in progression_flags:
		flags_out[String(k)] = bool(progression_flags[k])
	return {
		"level": level,
		"xp": xp,
		"discipline": discipline,
		"skill_points": skill_points,
		"allocated_skills": skills_out,
		"lumen": lumen,
		"progression_flags": flags_out,
		"hp": current_hp,
		"stamina": current_stamina,
		"mana": current_mana,
	}


func from_save_data(data: Dictionary) -> bool:
	var lv := int(data.get("level", 1))
	if lv < MIN_LEVEL or lv > MAX_LEVEL:
		return false
	var disc := String(data.get("discipline", "wayfarer"))
	if not (disc in DISCIPLINES):
		return false
	level = lv
	xp = maxi(0, int(data.get("xp", 0)))
	discipline = disc
	skill_points = maxi(0, int(data.get("skill_points", 0)))
	lumen = maxi(0, int(data.get("lumen", 0)))
	allocated_skills.clear()
	var raw_skills: Variant = data.get("allocated_skills", {})
	if typeof(raw_skills) == TYPE_DICTIONARY:
		for k: Variant in raw_skills:
			var r := int((raw_skills as Dictionary)[k])
			if r > 0:
				allocated_skills[StringName(String(k))] = r
	progression_flags.clear()
	var raw_flags: Variant = data.get("progression_flags", {})
	if typeof(raw_flags) == TYPE_DICTIONARY:
		for k: Variant in raw_flags:
			progression_flags[StringName(String(k))] = bool((raw_flags as Dictionary)[k])
	current_hp = clampi(int(data.get("hp", max_hp())), 0, max_hp())
	current_stamina = clampf(float(data.get("stamina", max_stamina())), 0.0, float(max_stamina()))
	current_mana = clampf(float(data.get("mana", max_mana())), 0.0, float(max_mana()))
	return true
