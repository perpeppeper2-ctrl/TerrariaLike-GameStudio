class_name StatusEffectDef
extends Resource
## Status effect definition (docs/DATA_SCHEMAS.md §2.4).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var description_key: String = ""
@export var duration_default_sec: float = -1.0
@export var stack_rule: String = ""
@export var tick_interval_sec: float = 0.0
@export var hp_delta_per_tick: int = 0
@export var stat_modifiers: Dictionary = {}
@export var tags: Array[String] = []
@export var icon_ref: StringName = &""
