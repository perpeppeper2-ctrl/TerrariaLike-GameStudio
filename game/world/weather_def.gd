class_name WeatherDef
extends Resource
## Weather state definition (docs/DATA_SCHEMAS.md §2.5).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var biome_ids: Array[StringName] = []
@export var weight: float = 0.0
@export var duration_min_sec: float = 0.0
@export var duration_max_sec: float = 0.0
@export var fishing_modifiers: Dictionary = {}
@export var visibility_modifier: float = 1.0
@export var applies_cold: bool = false
@export var vfx_id: StringName = &""
@export var sfx_id: StringName = &""
@export var tags: Array[String] = []
