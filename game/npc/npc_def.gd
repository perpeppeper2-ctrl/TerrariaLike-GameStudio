class_name NpcDef
extends Resource
## Recruitable NPC definition (docs/DATA_SCHEMAS.md §2.8).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var role: String = ""
@export var cabin_id: StringName = &""
@export var cabin_biome_id: StringName = &""
@export var recruit_dialogue_keys: Array[String] = []
@export var side_quest_id: StringName = &""
@export var dialogue_keys: Dictionary = {}
@export var shop_entries: Array[Dictionary] = []
@export var stock_refresh: String = "daily"
@export var home_radius_tiles: int = 24
@export var tags: Array[String] = []
