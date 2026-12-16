class_name DamageRequest
extends RefCounted
## Pure damage payload passed to DamageResolver / HealthComponent (ARCHITECTURE.md §6).

var source_id: StringName = &""
var target_id: StringName = &""
var base_damage: int = 0
var damage_type: String = "physical"
var knockback: float = 0.0
var knockback_dir: float = 0.0
var status_effects: Array[StringName] = []
var tags: Array[String] = []
var ignore_defense: bool = false
var bypass_invuln: bool = false
var attacker_damage_mult: float = 1.0


func _init(
	p_source_id: StringName = &"",
	p_target_id: StringName = &"",
	p_base_damage: int = 0,
	p_damage_type: String = "physical",
	p_knockback: float = 0.0,
	p_knockback_dir: float = 0.0
) -> void:
	source_id = p_source_id
	target_id = p_target_id
	base_damage = p_base_damage
	damage_type = p_damage_type
	knockback = p_knockback
	knockback_dir = p_knockback_dir
