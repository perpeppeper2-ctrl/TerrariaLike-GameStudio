class_name RecipeDef
extends Resource
## Crafting recipe definition (docs/DATA_SCHEMAS.md §2.3).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var station_id: StringName = &""
@export var inputs: Array[Dictionary] = []
@export var outputs: Array[Dictionary] = []
@export var category: String = ""
@export var sort_order: int = 0
@export var requires_flag: StringName = &""
@export var tags: Array[String] = []
