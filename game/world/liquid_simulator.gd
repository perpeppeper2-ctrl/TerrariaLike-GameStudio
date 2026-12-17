class_name LiquidSimulator
extends RefCounted
## Bounded 4 Hz finite liquid flow simulation on active chunks, with water+lava -> basalt
## (docs/WORLD_DESIGN.md §4, AC-02). No infinite liquid duplication.

const STEP_INTERVAL_SEC := 0.25
const MAX_UPDATES_PER_STEP := 64
const MAX_POPS_PER_STEP := MAX_UPDATES_PER_STEP * 8
const MAX_STEPS_PER_CALL := 8
const MAX_QUEUE_SIZE := MAX_POPS_PER_STEP
const STEP_EPS := 0.000001

var _accum_sec: float = 0.0
var _active_cells: Array[Vector2i] = []
var _head: int = 0
var _pending: Dictionary = {}


func enqueue_area(center: Vector2i, radius: int = 2) -> void:
	if _head > 0 and (_head >= MAX_QUEUE_SIZE or _head * 2 >= _active_cells.size()):
		_active_cells = _active_cells.slice(_head)
		_head = 0
	for dy in range(-radius, radius + 1):
		for dx in range(-radius, radius + 1):
			if _active_cells.size() - _head >= MAX_QUEUE_SIZE:
				return
			var pos := center + Vector2i(dx, dy)
			if not _pending.has(pos):
				_pending[pos] = true
				_active_cells.append(pos)


func step(delta: float, world: WorldState) -> int:
	if delta <= 0.0 or world == null:
		return 0
	_accum_sec += delta
	var processed := 0
	var steps_done := 0
	while _accum_sec + STEP_EPS >= STEP_INTERVAL_SEC and steps_done < MAX_STEPS_PER_CALL:
		_accum_sec = maxf(0.0, _accum_sec - STEP_INTERVAL_SEC)
		steps_done += 1
		processed += _run_step(world)
	if _accum_sec + STEP_EPS >= STEP_INTERVAL_SEC:
		_accum_sec = fposmod(_accum_sec, STEP_INTERVAL_SEC)
	return processed


func _run_step(world: WorldState) -> int:
	var processed := 0
	var pops := 0
	while pops < MAX_POPS_PER_STEP and processed < MAX_UPDATES_PER_STEP \
			and _head < _active_cells.size():
		var pos := _active_cells[_head]
		_head += 1
		_pending.erase(pos)
		pops += 1
		if not world.is_loaded(pos):
			continue
		if _process_cell(pos, world):
			processed += 1
	if _head >= _active_cells.size():
		_active_cells.clear()
		_head = 0
	elif _head >= 64:
		_active_cells = _active_cells.slice(_head)
		_head = 0
	return processed


func _process_cell(pos: Vector2i, world: WorldState) -> bool:
	var liq := world.get_liquid(pos)
	var lvl := world.get_liquid_level(pos)
	if liq == ChunkData.NO_LIQUID or lvl <= 0:
		return false
	# Check water + lava interaction first -> basalt once per cell.
	var neighbors: Array[Vector2i] = [
		pos + Vector2i(0, 1),
		pos + Vector2i(-1, 0),
		pos + Vector2i(1, 0),
		pos + Vector2i(0, -1),
	]
	for npos: Vector2i in neighbors:
		if not world.is_loaded(npos):
			continue
		var nliq := world.get_liquid(npos)
		if (liq == ChunkData.LIQUID_WATER and nliq == ChunkData.LIQUID_LAVA) \
			or (liq == ChunkData.LIQUID_LAVA and nliq == ChunkData.LIQUID_WATER):
			var lava_pos := npos if nliq == ChunkData.LIQUID_LAVA else pos
			world.set_liquid(lava_pos, ChunkData.NO_LIQUID, 0)
			world.set_tile(lava_pos, &"tile.basalt")
			enqueue_area(lava_pos, 1)
			return true

	# Flow straight down into air/same liquid (strict conservation of liquid levels).
	var below := pos + Vector2i(0, 1)
	if world.is_loaded(below) and not world.is_solid(below):
		var b_liq := world.get_liquid(below)
		var b_lvl := world.get_liquid_level(below)
		if b_liq == ChunkData.NO_LIQUID or (b_liq == liq and b_lvl < ChunkData.MAX_LIQUID_LEVEL):
			var room := ChunkData.MAX_LIQUID_LEVEL - b_lvl
			var transfer := mini(lvl, room)
			if transfer > 0:
				var rem := lvl - transfer
				world.set_liquid(pos, ChunkData.NO_LIQUID if rem <= 0 else liq, rem)
				world.set_liquid(below, liq, b_lvl + transfer)
				enqueue_area(below, 1)
				enqueue_area(pos, 1)
				return true

	# Lateral spread if level >= 2 and neighbor has strictly lower level.
	if lvl >= 2:
		for dx: int in [-1, 1]:
			var side := pos + Vector2i(dx, 0)
			if not world.is_loaded(side) or world.is_solid(side):
				continue
			var s_liq := world.get_liquid(side)
			var s_lvl := world.get_liquid_level(side)
			if s_liq == ChunkData.NO_LIQUID or (s_liq == liq and s_lvl + 1 < lvl):
				var flow := (lvl - s_lvl) / 2
				if flow > 0:
					world.set_liquid(pos, liq, lvl - flow)
					world.set_liquid(side, liq, s_lvl + flow)
					enqueue_area(side, 1)
					enqueue_area(pos, 1)
					return true
	return false
