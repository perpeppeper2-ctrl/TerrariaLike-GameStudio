class_name ChunkRenderer
extends Node2D
## Batched per-chunk tile rendering: one Node2D per chunk, one draw call list in _draw().
## No per-tile nodes (ARCHITECTURE.md §8).

const TILE_PX := 16
const ATLAS_INDEX: Dictionary = {
	&"tile.grass": 1,
	&"tile.dirt": 2,
	&"tile.stone": 3,
	&"tile.wood": 4,
}
const ATLAS_TILE_PX := 16

const TILE_COLORS: Dictionary = {
	&"tile.grass": Color(0.28, 0.62, 0.25),
	&"tile.dirt": Color(0.49, 0.34, 0.22),
	&"tile.stone": Color(0.46, 0.48, 0.52),
	&"tile.wood": Color(0.58, 0.40, 0.22),
	&"tile.wood_platform": Color(0.68, 0.48, 0.27),
	&"tile.wood_fence": Color(0.52, 0.35, 0.20),
	&"tile.sand": Color(0.84, 0.75, 0.47),
	&"tile.ash": Color(0.29, 0.26, 0.27),
	&"tile.basalt": Color(0.21, 0.20, 0.24),
	&"tile.ice": Color(0.62, 0.86, 0.96),
	&"tile.ice_slick": Color(0.75, 0.92, 1.00),
	&"tile.gloam_rock": Color(0.30, 0.24, 0.42),
	&"tile.worldstone": Color(0.14, 0.14, 0.17),
	&"tile.worldwall": Color(0.16, 0.15, 0.19),
	&"tile.sunstone_ore": Color(0.92, 0.72, 0.24),
	&"tile.frostquartz_ore": Color(0.44, 0.84, 0.98),
	&"tile.ember_ore": Color(0.95, 0.38, 0.18),
	&"tile.gloamite_ore": Color(0.72, 0.42, 0.96),
	&"tile.glass_window": Color(0.68, 0.88, 0.96, 0.65),
	&"tile.farmland": Color(0.38, 0.25, 0.14),
	&"tile.workbench": Color(0.64, 0.44, 0.24),
	&"tile.sunforge": Color(0.85, 0.56, 0.20),
	&"tile.rime_loom": Color(0.45, 0.74, 0.88),
	&"tile.cinder_forge": Color(0.78, 0.28, 0.18),
	&"tile.alchemy_table": Color(0.56, 0.34, 0.70),
	&"tile.hollow_altar": Color(0.44, 0.26, 0.58),
	&"tile.planter_box": Color(0.52, 0.36, 0.20),
	&"tile.campfire": Color(0.96, 0.52, 0.16),
	&"tile.torch": Color(0.98, 0.82, 0.28),
	&"tile.lantern": Color(0.96, 0.78, 0.38),
	&"tile.stone_brazier": Color(0.92, 0.46, 0.18),
	&"tile.chest": Color(0.72, 0.50, 0.20),
	&"tile.door": Color(0.50, 0.32, 0.16),
	&"tile.table": Color(0.60, 0.42, 0.24),
	&"tile.chair": Color(0.56, 0.38, 0.20),
	&"tile.bed": Color(0.78, 0.26, 0.28),
	&"tile.sign": Color(0.68, 0.52, 0.32),
	&"tile.waypoint": Color(0.38, 0.82, 0.96),
	&"tile.lore_tablet": Color(0.58, 0.62, 0.68),
	&"tile.skybloom": Color(0.42, 0.88, 0.76),
	&"tile.spike_trap": Color(0.72, 0.74, 0.78),
	&"tile.ember_vent": Color(0.88, 0.30, 0.14),
}

const WALL_COLORS: Dictionary = {
	&"wall.dirt": Color(0.24, 0.17, 0.11),
	&"wall.stone": Color(0.22, 0.23, 0.26),
	&"wall.wood": Color(0.29, 0.20, 0.12),
	&"wall.gloam": Color(0.16, 0.13, 0.23),
}

var chunk: ChunkData
var atlas: Texture2D
var use_procedural_palette: bool = false


func setup(p_chunk: ChunkData, p_atlas: Texture2D, origin_px: Vector2 = Vector2.ZERO, p_procedural_palette: bool = false) -> void:
	chunk = p_chunk
	atlas = p_atlas
	use_procedural_palette = p_procedural_palette
	position = origin_px
	queue_redraw()


func _draw() -> void:
	if chunk == null:
		return
	for y in ChunkData.CHUNK_SIZE:
		var py := y * TILE_PX
		for x in ChunkData.CHUNK_SIZE:
			var px := x * TILE_PX
			var wall_id := chunk.get_wall(x, y)
			if wall_id != ChunkData.NO_WALL and not wall_id.is_empty():
				var wc: Color = WALL_COLORS.get(wall_id, Color(0.20, 0.20, 0.22))
				draw_rect(Rect2(px, py, TILE_PX, TILE_PX), wc)
				if (x + y) % 2 == 0:
					draw_rect(Rect2(px + 2, py + 2, TILE_PX - 4, 2), wc.lightened(0.08))

			var tile_id := chunk.get_tile(x, y)
			if tile_id != ChunkData.AIR:
				var index: int = -1 if use_procedural_palette else int(ATLAS_INDEX.get(tile_id, -1))
				if atlas != null and index >= 0:
					draw_texture_rect_region(
						atlas,
						Rect2(px, py, TILE_PX, TILE_PX),
						Rect2(index * ATLAS_TILE_PX, 0, ATLAS_TILE_PX, ATLAS_TILE_PX)
					)
				else:
					_draw_tile_rect(tile_id, px, py)

			var liq_level := chunk.get_liquid_level(x, y)
			if liq_level > 0:
				var liq_type := chunk.get_liquid(x, y)
				var h := maxf(2.0, float(liq_level) / float(ChunkData.MAX_LIQUID_LEVEL) * float(TILE_PX))
				var lc := Color(0.20, 0.56, 0.92, 0.72) if liq_type == ChunkData.LIQUID_WATER else Color(0.98, 0.36, 0.08, 0.88)
				draw_rect(Rect2(px, py + float(TILE_PX) - h, TILE_PX, h), lc)
				draw_rect(Rect2(px, py + float(TILE_PX) - h, TILE_PX, 2), lc.lightened(0.25))


func _draw_tile_rect(tile_id: StringName, px: int, py: int) -> void:
	var c: Color = TILE_COLORS.get(tile_id, Color(0.65, 0.25, 0.65))
	match tile_id:
		&"tile.wood_platform":
			draw_rect(Rect2(px, py, TILE_PX, 5), c)
			draw_rect(Rect2(px, py, TILE_PX, 2), c.lightened(0.20))
		&"tile.torch":
			draw_rect(Rect2(px + 6, py + 6, 4, 10), Color(0.45, 0.30, 0.16))
			draw_rect(Rect2(px + 5, py + 2, 6, 5), Color(1.0, 0.72, 0.20))
			draw_rect(Rect2(px + 6, py + 3, 4, 3), Color(1.0, 0.95, 0.60))
		&"tile.campfire":
			draw_rect(Rect2(px + 2, py + 11, 12, 4), Color(0.45, 0.28, 0.14))
			draw_rect(Rect2(px + 4, py + 5, 8, 7), Color(0.98, 0.44, 0.14))
			draw_rect(Rect2(px + 6, py + 7, 4, 4), Color(1.0, 0.90, 0.42))
		&"tile.skybloom":
			draw_rect(Rect2(px + 7, py + 7, 2, 9), Color(0.25, 0.62, 0.42))
			draw_rect(Rect2(px + 4, py + 3, 8, 5), c)
		&"tile.grass":
			draw_rect(Rect2(px, py, TILE_PX, TILE_PX), Color(0.49, 0.34, 0.22))
			draw_rect(Rect2(px, py, TILE_PX, 5), c)
			draw_rect(Rect2(px, py, TILE_PX, 2), c.lightened(0.18))
		_:
			draw_rect(Rect2(px, py, TILE_PX, TILE_PX), c)
			draw_rect(Rect2(px, py, TILE_PX, 2), c.lightened(0.16))
			draw_rect(Rect2(px, py + TILE_PX - 2, TILE_PX, 2), c.darkened(0.20))
			if tile_id in [&"tile.sunstone_ore", &"tile.frostquartz_ore", &"tile.ember_ore", &"tile.gloamite_ore"]:
				draw_rect(Rect2(px + 3, py + 4, 4, 4), c.lightened(0.35))
				draw_rect(Rect2(px + 9, py + 9, 4, 4), c.lightened(0.28))
