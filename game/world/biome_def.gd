class_name BiomeDef
extends Resource
## Biome definition resource (docs/DATA_SCHEMAS.md §2.5).

const SCHEMA_VERSION := 1

@export var id: StringName = &""
@export var schema_version: int = 0
@export var name_key: String = ""
@export var layer: String = ""  # surface | underground
@export var min_region_width: int = 128
@export var surface_tile_id: StringName = &""
@export var subsurface_tile_id: StringName = &""
@export var stone_tile_id: StringName = &""
@export var tree_tile_id: StringName = &""
@export var decor_ids: Array[StringName] = []
@export var plant_ids: Array[StringName] = []
@export var water_fish_table_id: StringName = &""
@export var enemy_spawn_entries: Array[Dictionary] = []
@export var music_id: StringName = &""
@export var ambience_id: StringName = &""
@export var weather_ids: Array[StringName] = []
@export var surface_color: Color = Color.WHITE
@export var parallax_ref: StringName = &""
@export var tags: Array[String] = []
