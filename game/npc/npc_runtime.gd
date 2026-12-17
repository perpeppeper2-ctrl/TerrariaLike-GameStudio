class_name NpcRuntime
extends RefCounted
## NPC recruitment, housing state, daily schedule (06-18 work / 18-22 social / 22-06 sleep)
## within home radius (24 tiles), and 5 s blocked teleport fallback (GDD §9, WORLD_DESIGN §6, AC-15).

signal recruited_changed(npc_id: StringName)
signal schedule_changed(npc_id: StringName, schedule_state: String)
signal teleported_home(npc_id: StringName, target_tile: Vector2i)

const BLOCKED_TELEPORT_SEC := 5.0
const MOVE_SPEED_TILES_S := 4.0
const SCHEDULE_STATES: Array[String] = ["at_cabin", "work", "social", "sleep"]

var def: NpcDef
var recruited: bool = false
var housed: bool = false
var cabin_tile: Vector2i = Vector2i.ZERO
var home_tile: Vector2i = Vector2i.ZERO
var work_tile: Vector2i = Vector2i.ZERO
var social_tile: Vector2i = Vector2i.ZERO
var bed_tile: Vector2i = Vector2i.ZERO
var position_tiles: Vector2 = Vector2.ZERO
var schedule_state: String = "at_cabin"
var blocked_timer_sec: float = 0.0
var shop_stock: Dictionary = {}  # item_id -> int stock


func setup(p_def: NpcDef, p_cabin_tile: Vector2i) -> void:
	def = p_def
	cabin_tile = p_cabin_tile
	home_tile = p_cabin_tile
	work_tile = p_cabin_tile
	social_tile = p_cabin_tile
	bed_tile = p_cabin_tile
	position_tiles = Vector2(p_cabin_tile)
	recruited = false
	housed = false
	schedule_state = "at_cabin"
	blocked_timer_sec = 0.0
	restock_shop()


func recruit() -> void:
	if not recruited:
		recruited = true
		recruited_changed.emit(def.id if def != null else &"")


func assign_house(
	p_home_tile: Vector2i,
	p_work_tile: Vector2i = Vector2i(-1, -1),
	p_social_tile: Vector2i = Vector2i(-1, -1),
	p_bed_tile: Vector2i = Vector2i(-1, -1)
) -> void:
	housed = true
	home_tile = p_home_tile
	work_tile = p_home_tile if p_work_tile.x < 0 else p_work_tile
	social_tile = p_home_tile if p_social_tile.x < 0 else p_social_tile
	bed_tile = p_home_tile if p_bed_tile.x < 0 else p_bed_tile
	position_tiles = _clamp_to_home(position_tiles, _home_radius())


func unassign_house() -> void:
	housed = false
	if schedule_state != "at_cabin":
		schedule_state = "at_cabin"
		schedule_changed.emit(def.id if def != null else &"", schedule_state)


func restock_shop() -> void:
	shop_stock.clear()
	if def == null:
		return
	for entry: Dictionary in def.shop_entries:
		var iid := StringName(str(entry.get("item_id", "")))
		if not iid.is_empty():
			shop_stock[iid] = maxi(0, int(entry.get("stock", 0)))


## Maps TimeWeather time_of_day_sec (0..1200) to 24-hour clock starting dawn=05:00 -> day=06:00 -> dusk=18:00 -> night=19:00..05:00.
## 06:00-18:00 = work, 18:00-22:00 = social, 22:00-06:00 = sleep.
static func schedule_for_hour(hour: float) -> String:
	var h := fmod(hour, 24.0)
	if h < 0.0:
		h += 24.0
	if h >= 6.0 and h < 18.0:
		return "work"
	if h >= 18.0 and h < 22.0:
		return "social"
	return "sleep"


static func hour_from_time_of_day(time_of_day_sec: float) -> float:
	return TimeWeather.clock_hour_for(time_of_day_sec)


func step(delta: float, time_of_day_sec: float, path_blocked: bool = false) -> void:
	if delta <= 0.0:
		return
	if not recruited or not housed:
		if schedule_state != "at_cabin":
			schedule_state = "at_cabin"
			schedule_changed.emit(def.id if def != null else &"", schedule_state)
		return
	var next_sched := schedule_for_hour(hour_from_time_of_day(time_of_day_sec))
	if next_sched != schedule_state:
		schedule_state = next_sched
		blocked_timer_sec = 0.0
		schedule_changed.emit(def.id if def != null else &"", schedule_state)

	var target_tile := work_tile
	if schedule_state == "social":
		target_tile = social_tile
	elif schedule_state == "sleep":
		target_tile = bed_tile

	var clamped_target := _clamp_to_home(Vector2(target_tile), _home_radius())
	var dist := position_tiles.distance_to(clamped_target)
	if dist <= 0.05:
		blocked_timer_sec = 0.0
		return
	if path_blocked:
		blocked_timer_sec += delta
		if blocked_timer_sec >= BLOCKED_TELEPORT_SEC:
			blocked_timer_sec = 0.0
			position_tiles = clamped_target
			teleported_home.emit(
				def.id if def != null else &"",
				Vector2i(roundi(clamped_target.x), roundi(clamped_target.y))
			)
		return
	blocked_timer_sec = 0.0
	position_tiles = position_tiles.move_toward(clamped_target, MOVE_SPEED_TILES_S * delta)


func _home_radius() -> float:
	return 24.0 if def == null else maxf(0.0, float(def.home_radius_tiles))


func _clamp_to_home(target: Vector2, radius: float) -> Vector2:
	var origin := Vector2(home_tile)
	var offset := target - origin
	if offset.length() > radius:
		offset = offset.normalized() * radius
	return origin + offset


func to_save_data() -> Dictionary:
	return {
		"recruited": recruited,
		"housed": housed,
		"cabin": {"x": cabin_tile.x, "y": cabin_tile.y},
		"home": {"x": home_tile.x, "y": home_tile.y},
		"work": {"x": work_tile.x, "y": work_tile.y},
		"social": {"x": social_tile.x, "y": social_tile.y},
		"bed": {"x": bed_tile.x, "y": bed_tile.y},
		"pos": {"x": position_tiles.x, "y": position_tiles.y},
		"schedule": schedule_state,
		"blocked_timer_sec": blocked_timer_sec,
		"stock": shop_stock.duplicate(),
	}


func from_save_data(data: Dictionary) -> void:
	recruited = bool(data.get("recruited", false))
	housed = bool(data.get("housed", false))
	home_tile = _tile_from(data.get("home"), Vector2i.ZERO)
	cabin_tile = _tile_from(data.get("cabin"), home_tile)
	work_tile = _tile_from(data.get("work"), home_tile)
	social_tile = _tile_from(data.get("social"), home_tile)
	bed_tile = _tile_from(data.get("bed"), home_tile)
	var radius := _home_radius()
	var p: Variant = data.get("pos")
	if typeof(p) == TYPE_DICTIONARY and _is_finite_number((p as Dictionary).get("x")) \
			and _is_finite_number((p as Dictionary).get("y")):
		position_tiles = Vector2(float((p as Dictionary)["x"]), float((p as Dictionary)["y"]))
	else:
		position_tiles = Vector2(home_tile)
	position_tiles = _clamp_to_home(position_tiles, radius)
	var loaded_schedule := str(data.get("schedule", "at_cabin"))
	schedule_state = loaded_schedule if loaded_schedule in SCHEDULE_STATES else "at_cabin"
	blocked_timer_sec = 0.0
	if _is_finite_number(data.get("blocked_timer_sec")):
		blocked_timer_sec = maxf(0.0, float(data["blocked_timer_sec"]))
	_load_stock(data.get("stock"))


func _load_stock(raw: Variant) -> void:
	shop_stock.clear()
	if def == null:
		return
	var saved: Dictionary = raw if typeof(raw) == TYPE_DICTIONARY else {}
	var allowed: Dictionary = {}
	for entry: Dictionary in def.shop_entries:
		var iid := StringName(str(entry.get("item_id", "")))
		if iid.is_empty():
			continue
		allowed[iid] = true
		shop_stock[iid] = 0
	for k: Variant in saved:
		var iid := StringName(String(k))
		if not allowed.has(iid):
			continue
		var v: Variant = saved[k]
		if _is_finite_number(v):
			shop_stock[iid] = clampi(int(v), 0, 200)


static func _is_finite_number(raw: Variant) -> bool:
	if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
		return false
	var value := float(raw)
	return not is_nan(value) and not is_inf(value)


static func _tile_from(raw: Variant, fallback: Vector2i) -> Vector2i:
	if typeof(raw) == TYPE_DICTIONARY:
		var d: Dictionary = raw
		if _is_finite_number(d.get("x")) and _is_finite_number(d.get("y")):
			return Vector2i(int(d["x"]), int(d["y"]))
	return fallback
