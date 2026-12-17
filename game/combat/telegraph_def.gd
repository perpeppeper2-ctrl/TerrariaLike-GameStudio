class_name TelegraphDef
extends Resource
## Attack telegraph shape definition (docs/DATA_SCHEMAS.md §1, §2.6).
## Timings come from the owning attack; this resource only defines the readable marker.

const SCHEMA_VERSION := 1
const SHAPES: Array[String] = ["line", "circle", "arc"]

@export var id: StringName = &""
@export var schema_version: int = 0
@export var vfx_id: StringName = &""
@export var sfx_id: StringName = &""
@export var shape: String = ""
@export var length_px: float = 0.0
@export var width_px: float = 0.0
