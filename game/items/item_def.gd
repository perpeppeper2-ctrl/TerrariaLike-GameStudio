class_name ItemDef
extends Resource
## Minimal Phase 2 subset of ItemDef (docs/DATA_SCHEMAS.md §2.2).

const SCHEMA_VERSION := 1

## Defaults for required fields are deliberately invalid so an omitted key in a .tres
## fails validation instead of silently taking a schema-valid value.
@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var description_key: String = ""
@export var category: String = ""
@export var max_stack: int = 0
