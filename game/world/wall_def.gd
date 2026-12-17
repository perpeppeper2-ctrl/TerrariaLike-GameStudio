class_name WallDef
extends Resource
## Background wall definition (docs/DATA_SCHEMAS.md §2.1).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var hardness: float = 0.0
@export var required_tool: String = ""
@export var required_tier: int = -1
@export var drops: Array[Dictionary] = []
@export var blocks_light: bool = false
@export var tags: Array[String] = []
@export var atlas_ref: StringName = &""
