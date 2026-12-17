class_name QuestDef
extends Resource
## Quest definition for main chapters, NPC side quests, and notice tasks (DATA_SCHEMAS.md §2.9).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var title_key: String = ""
@export var description_key: String = ""
@export var kind: String = ""  # main | side | notice
@export var chapter: int = 0  # 1..5 for main, 0 otherwise
@export var objectives: Array[Dictionary] = []
@export var rewards: Array[Dictionary] = []
@export var prerequisites: Array[StringName] = []
@export var turn_in_npc_id: StringName = &""
@export var repeatable: bool = false
@export var available_from: String = ""  # npc | board | auto
@export var sort_order: int = 0
