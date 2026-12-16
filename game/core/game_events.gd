extends Node
## Typed signal bus only — no state, no gameplay logic (ARCHITECTURE.md §5).

signal world_tile_changed(pos: Vector2i, tile_id: StringName)
signal inventory_changed
signal item_crafted(recipe_id: StringName, count: int)
signal entity_damaged(entity_id: int, amount: int)
signal entity_died(entity_id: int)
signal player_leveled_up(level: int)
signal boss_defeated(boss_id: StringName)
signal quest_progressed(quest_id: StringName, objective_index: int)
signal day_started(day: int)
signal weather_changed(biome_id: StringName, weather_id: StringName)
signal play_sfx(sfx_id: StringName)
signal save_finished(slot: int, ok: bool)
