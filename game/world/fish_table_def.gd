class_name FishTableDef
extends Resource
## Biome fishing table definition (docs/DATA_SCHEMAS.md §2.10).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var biome_id: StringName = &""
@export var min_water_tiles: int = 2
@export var enabled_weather_ids: Array[StringName] = []
@export var entries: Array[Dictionary] = []
