class_name TileDef
extends Resource
## Tile definition resource (docs/DATA_SCHEMAS.md §2.1).

const SCHEMA_VERSION := 1

## Defaults for required fields are deliberately invalid so an omitted key in a .tres
## fails validation instead of silently taking a schema-valid value.
@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var kind: String = ""
@export var solid: bool = true
@export var collision_shape: String = "full"
@export var blocks_light: bool = true
@export var hardness: float = 0.0
@export var required_tool: String = ""
@export var required_tier: int = -1
@export var drops: Array[Dictionary] = []
@export var place_item_id: StringName = &""
@export var light_emission: int = 0
@export var station_id: StringName = &""
@export var interact_action: StringName = &""
@export var tags: Array[String] = []
@export var atlas_ref: StringName = &""
