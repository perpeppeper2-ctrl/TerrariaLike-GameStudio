class_name EnemyDef
extends Resource
## Enemy definition resource (docs/DATA_SCHEMAS.md §2.6).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var biomes: Array[StringName] = []
@export var threat_tier: int = 0
@export var max_hp: int = 0
@export var defense: int = 0
@export var move_speed: float = 0.0
@export var hurtbox: Vector2 = Vector2.ZERO
@export var behavior_id: StringName = &""
@export var attacks: Array[Dictionary] = []
@export var loot_table_id: StringName = &""
@export var xp_override: int = -1
@export var spawn_weight: float = 0.0
@export var max_alive: int = 0
@export var resistances: Dictionary = {
	"physical": 1.0,
	"arcane": 1.0,
	"fire": 1.0,
	"frost": 1.0,
}
@export var tags: Array[String] = []


func xp_reward() -> int:
	if xp_override >= 0:
		return xp_override
	return 8 + 6 * maxi(1, threat_tier)
