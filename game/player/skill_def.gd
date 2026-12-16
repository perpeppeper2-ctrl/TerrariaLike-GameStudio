class_name SkillDef
extends Resource
## Skill node definition (docs/DATA_SCHEMAS.md §2.4).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var description_key: String = ""
@export var discipline: String = ""
@export var tier: int = 0
@export var node_index: int = -1
@export var max_rank: int = 0
@export var prerequisites: Array[StringName] = []
@export var kind: String = ""
@export var cooldown_sec: float = 0.0
@export var resource: String = "none"
@export var resource_cost: int = 0
@export var effects: Dictionary = {}
