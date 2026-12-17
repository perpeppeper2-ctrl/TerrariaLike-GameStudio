class_name HousingValidator
extends RefCounted
## Pure grid flood-fill NPC housing validator capped at 300 interior tiles
## (docs/ARCHITECTURE.md §6, docs/GDD.md §9, AC-15).

const MIN_INTERIOR_TILES := 24
const MAX_INTERIOR_TILES := 300
const OUTSIDE_FLOOD_CAP := 4096


static func validate_room(
	world: WorldState,
	anchor_pos: Vector2i,
	tile_defs: Dictionary
) -> Dictionary:
	if world == null or not world.is_loaded(anchor_pos):
		return {"valid": false, "reason": "unloaded", "interior_tiles": 0}
	if _is_enclosing_tile(world, anchor_pos, tile_defs):
		return {"valid": false, "reason": "anchor_blocked", "interior_tiles": 0}

	var visited: Dictionary = {anchor_pos: true}
	var queue: Array[Vector2i] = [anchor_pos]
	var head := 0
	var missing_walls := false
	var doors: Array[Vector2i] = []
	var has_light := false
	var has_table := false
	var has_chair := false
	var dirs: Array[Vector2i] = [
		Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)
	]

	while head < queue.size():
		var cur := queue[head]
		head += 1
		if visited.size() > MAX_INTERIOR_TILES:
			return {"valid": false, "reason": "too_large", "interior_tiles": visited.size()}
		if world.get_wall(cur) == ChunkData.NO_WALL:
			missing_walls = true
		var tid := world.get_tile(cur)
		if tid != ChunkData.AIR:
			var tdef := tile_defs.get(tid) as TileDef
			if tdef != null:
				if tdef.light_emission > 0 or tdef.tags.has("light"):
					has_light = true
				if tdef.tags.has("table"):
					has_table = true
				if tdef.tags.has("chair"):
					has_chair = true
				if tdef.kind == "door" and not doors.has(cur):
					doors.append(cur)
		for d: Vector2i in dirs:
			var nxt := cur + d
			if not world.is_loaded(nxt):
				return {"valid": false, "reason": "not_enclosed", "interior_tiles": visited.size()}
			var nxt_id := world.get_tile(nxt)
			var nxt_def := tile_defs.get(nxt_id) as TileDef
			if nxt_def != null and nxt_def.kind == "door" and not doors.has(nxt):
				doors.append(nxt)
			if _is_enclosing_tile(world, nxt, tile_defs):
				continue
			if not visited.has(nxt):
				visited[nxt] = true
				queue.append(nxt)
				if visited.size() > MAX_INTERIOR_TILES:
					return {"valid": false, "reason": "too_large", "interior_tiles": visited.size()}

	var area := visited.size()
	if area < MIN_INTERIOR_TILES:
		return {"valid": false, "reason": "too_small", "interior_tiles": area}
	if missing_walls:
		return {"valid": false, "reason": "missing_walls", "interior_tiles": area}
	if doors.is_empty():
		return {"valid": false, "reason": "missing_door", "interior_tiles": area}
	var reachable_door := _first_door_reachable_from_outside(world, doors, visited, tile_defs)
	if reachable_door < 0:
		return {"valid": false, "reason": "door_unreachable", "interior_tiles": area}
	if not has_light:
		return {"valid": false, "reason": "missing_light", "interior_tiles": area}
	if not has_table:
		return {"valid": false, "reason": "missing_table", "interior_tiles": area}
	if not has_chair:
		return {"valid": false, "reason": "missing_chair", "interior_tiles": area}
	return {
		"valid": true,
		"reason": "",
		"interior_tiles": area,
		"door_pos": doors[reachable_door],
	}


static func _is_enclosing_tile(world: WorldState, pos: Vector2i, tile_defs: Dictionary) -> bool:
	var tid := world.get_tile(pos)
	if tid == ChunkData.AIR:
		return false
	var def := tile_defs.get(tid) as TileDef
	if def == null:
		return world.is_solid(pos)
	if def.kind == "door":
		return true
	return def.solid


static func _first_door_reachable_from_outside(
	world: WorldState,
	doors: Array[Vector2i],
	interior: Dictionary,
	tile_defs: Dictionary
) -> int:
	for i in doors.size():
		var door_pos := doors[i]
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var side := door_pos + d
			if not world.is_loaded(side) or interior.has(side):
				continue
			if _is_enclosing_tile(world, side, tile_defs):
				continue
			if _flood_reaches_outside(world, side, interior, tile_defs):
				return i
	return -1


static func _flood_reaches_outside(
	world: WorldState,
	start: Vector2i,
	interior: Dictionary,
	tile_defs: Dictionary
) -> bool:
	var visited: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if visited.size() >= OUTSIDE_FLOOD_CAP:
			return true
		for d: Vector2i in dirs:
			var nxt := cur + d
			if interior.has(nxt):
				continue
			if not world.is_loaded(nxt):
				return true
			if _is_enclosing_tile(world, nxt, tile_defs):
				continue
			if not visited.has(nxt):
				visited[nxt] = true
				queue.append(nxt)
	return false
