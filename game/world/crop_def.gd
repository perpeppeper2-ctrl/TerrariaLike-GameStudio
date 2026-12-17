class_name CropDef
extends Resource
## Crop definition (docs/DATA_SCHEMAS.md §2.10).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var seed_item_id: StringName = &""
@export var produce_item_id: StringName = &""
@export var days_to_mature: int = 0
@export var stages: int = 3
@export var harvest_min: int = 0
@export var harvest_max: int = 0
@export var bonus_seed_chance: float = -1.0
@export var plant_tile_id: StringName = &""
@export var tags: Array[String] = []


func derived_stage(days_grown: int) -> int:
	if days_to_mature <= 0:
		return 0
	return mini(2, floori((float(maxi(0, days_grown)) / float(days_to_mature)) * 3.0))


func is_mature(days_grown: int) -> bool:
	return days_to_mature > 0 and days_grown >= days_to_mature
