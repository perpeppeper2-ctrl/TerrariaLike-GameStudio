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

var chunk: ChunkData
var atlas: Texture2D


func setup(p_chunk: ChunkData, p_atlas: Texture2D, origin_px: Vector2 = Vector2.ZERO) -> void:
	chunk = p_chunk
	atlas = p_atlas
	position = origin_px
	queue_redraw()


func _draw() -> void:
	if chunk == null or atlas == null:
		return
	for y in ChunkData.CHUNK_SIZE:
		for x in ChunkData.CHUNK_SIZE:
			var tile_id := chunk.get_tile(x, y)
			if tile_id == ChunkData.AIR:
				continue
			var index: int = ATLAS_INDEX.get(tile_id, -1)
			if index < 0:
				continue
			draw_texture_rect_region(
				atlas,
				Rect2(x * TILE_PX, y * TILE_PX, TILE_PX, TILE_PX),
				Rect2(index * ATLAS_TILE_PX, 0, ATLAS_TILE_PX, ATLAS_TILE_PX)
			)
