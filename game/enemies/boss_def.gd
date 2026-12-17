class_name BossDef
extends Resource
## Boss encounter definition (docs/DATA_SCHEMAS.md §2.6).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var biomes: Array[StringName] = []
@export var threat_tier: int = 0
@export var difficulty: int = 0
@export var max_hp: int = 0
@export var defense: int = 0
@export var move_speed: float = 0.0
@export var hurtbox: Vector2 = Vector2.ZERO
@export var behavior_id: StringName = &""
@export var attacks: Array[Dictionary] = []
@export var resistances: Dictionary = {
	"physical": 1.0,
	"arcane": 1.0,
	"fire": 1.0,
	"frost": 1.0,
}
@export var loot_table_id: StringName = &""
@export var xp_override: int = -1
@export var phases: Array[Dictionary] = []
@export var arena_kind: String = ""
@export var intro_key: String = ""
@export var defeat_flag: StringName = &""
@export var rewards: Array[Dictionary] = []
@export var music_id: StringName = &""
@export var max_adds: int = 6


## GDD §4.1 boss XP sequence by difficulty (1..5). Explicit xp_override wins.
const XP_BY_DIFFICULTY: Array[int] = [250, 400, 550, 700, 1000]


func xp_reward() -> int:
	if xp_override >= 0:
		return xp_override
	return XP_BY_DIFFICULTY[clampi(difficulty, 1, 5) - 1]
