class_name ItemDef
extends Resource
## Item definition resource (docs/DATA_SCHEMAS.md §2.2).
## Required base fields keep invalid sentinel defaults so omitted keys fail validation.

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var description_key: String = ""
@export var category: String = ""
@export var max_stack: int = 0
@export var rarity: String = "common"
@export var value: int = 0
@export var sellable: bool = true
@export var icon_ref: StringName = &""
@export var tags: Array[String] = []

## Optional category-specific payloads (validated when non-empty in ContentDB).
@export var tool_data: Dictionary = {}
@export var weapon_data: Dictionary = {}
@export var armor_data: Dictionary = {}
@export var accessory_data: Dictionary = {}
@export var consumable_data: Dictionary = {}
@export var seed_data: Dictionary = {}
@export var placeable_data: Dictionary = {}
