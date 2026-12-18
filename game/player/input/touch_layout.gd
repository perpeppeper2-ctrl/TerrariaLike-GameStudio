class_name TouchLayout
extends RefCounted
## Responsive touch control layout model (UI_UX_SPEC.md §4, §6).
## Pure layout math shared by the on-screen touch overlay and headless tests.
## All rects are in viewport pixels; 48 px is the minimum logical touch target.

const MIN_TARGET := 48.0
const MAX_BUTTON := 72.0
const BASE_STICK := 112.0
const MARGIN := 8.0
const GAP := 8.0
const CONTROL_NAMES: Array[String] = [
	"move_pad", "jump", "primary", "secondary", "interact", "dash",
	"skill_1", "skill_2", "bag", "map", "pause",
]


static func _inside(inner: Rect2, outer: Rect2) -> bool:
	return inner.position.x >= outer.position.x - 0.01 \
		and inner.position.y >= outer.position.y - 0.01 \
		and inner.end.x <= outer.end.x + 0.01 \
		and inner.end.y <= outer.end.y + 0.01


static func _clamp_rect(rect: Rect2, bounds: Rect2) -> Rect2:
	var w := minf(rect.size.x, bounds.size.x)
	var h := minf(rect.size.y, bounds.size.y)
	var x := clampf(rect.position.x, bounds.position.x, bounds.end.x - w)
	var y := clampf(rect.position.y, bounds.position.y, bounds.end.y - h)
	return Rect2(x, y, w, h)


static func _place(rect: Rect2, bounds: Rect2) -> Dictionary:
	# Clamp into bounds; report whether the requested rect already fit.
	var clamped := _clamp_rect(rect, bounds)
	return {"rect": clamped, "clamped": clamped.position.distance_to(rect.position) > 0.01}


## Maps the OS display safe area (physical screen pixels) into viewport pixel space.
static func safe_area_to_viewport(
	raw_safe: Rect2i,
	screen_size: Vector2i,
	viewport_size: Vector2
) -> Rect2:
	var full := Rect2(Vector2.ZERO, viewport_size)
	if raw_safe.size.x <= 0 or raw_safe.size.y <= 0 or screen_size.x <= 0 or screen_size.y <= 0:
		return full
	var sx := viewport_size.x / float(screen_size.x)
	var sy := viewport_size.y / float(screen_size.y)
	var mapped := Rect2(
		raw_safe.position.x * sx,
		raw_safe.position.y * sy,
		raw_safe.size.x * sx,
		raw_safe.size.y * sy
	).intersection(full)
	if mapped.size.x < MIN_TARGET or mapped.size.y < MIN_TARGET:
		return full
	return mapped


## Computes control rects inside the safe area.
## options: handedness ("left"|"right" movement pad side), button_size (0.9..1.5),
## alpha (0.2..1.0), custom_positions: {control_name: Vector2 normalized 0..1 center}.
static func compute_layout(
	viewport_size: Vector2,
	safe_area: Rect2 = Rect2(),
	options: Dictionary = {}
) -> Dictionary:
	var bounds := Rect2(Vector2.ZERO, viewport_size)
	if safe_area.size.x >= MIN_TARGET and safe_area.size.y >= MIN_TARGET:
		var clipped := safe_area.intersection(bounds)
		if clipped.size.x >= MIN_TARGET and clipped.size.y >= MIN_TARGET:
			bounds = clipped

	var handedness := String(options.get("handedness", "left"))
	if not (handedness in ["left", "right"]):
		handedness = "left"
	var size_mult := clampf(float(options.get("button_size", 1.0)), 0.9, 1.5)
	var alpha := clampf(float(options.get("button_alpha", 0.75)), 0.2, 1.0)
	var custom: Dictionary = options.get("custom_positions", {}) if typeof(options.get("custom_positions", {})) == TYPE_DICTIONARY else {}

	var inner := bounds.grow(-MARGIN)
	var sys_px := clampf(44.0 * size_mult, MIN_TARGET, 60.0)
	# Four stacked action buttons must fit between the system row and the bottom margin.
	var stacked_room := floorf((inner.size.y - sys_px - GAP - 3.0 * GAP) / 4.0)
	var button_px := clampf(minf(MIN_TARGET * size_mult, stacked_room), MIN_TARGET, MAX_BUTTON)
	var primary_px := clampf(button_px + 8.0, MIN_TARGET + 8.0, MAX_BUTTON)
	var stick_px := clampf(BASE_STICK * size_mult, 96.0, 168.0)

	var rects: Dictionary = {}
	var move_on_left := handedness == "left"
	# Movement pad bottom-left or bottom-right.
	var pad_x := inner.position.x if move_on_left else inner.end.x - stick_px
	rects["move_pad"] = Rect2(pad_x, inner.end.y - stick_px, stick_px, stick_px)

	# Two action columns anchored to the opposite bottom corner.
	var col1_x := inner.end.x - primary_px if move_on_left else inner.position.x
	var col2_x := col1_x - GAP - button_px if move_on_left else col1_x + primary_px + GAP
	var bottom := inner.end.y
	rects["primary"] = Rect2(col1_x, bottom - primary_px, primary_px, primary_px)
	var stack_y := bottom - primary_px - GAP
	for name in ["secondary", "skill_2"]:
		stack_y -= button_px
		rects[name] = Rect2(col1_x + (primary_px - button_px) * 0.5, stack_y, button_px, button_px)
		stack_y -= GAP
	stack_y = bottom
	for name in ["jump", "dash", "interact", "skill_1"]:
		stack_y -= button_px
		rects[name] = Rect2(col2_x, stack_y, button_px, button_px)
		stack_y -= GAP

	# System buttons top-right (bag, map, pause) with 48 px minimum targets.
	var sys_y := inner.position.y
	for i in 3:
		var name: String = ["bag", "map", "pause"][i]
		rects[name] = Rect2(inner.end.x - (i + 1) * sys_px - i * GAP, sys_y, sys_px, sys_px)

	# Clamp the default layout inside the safe area first.
	var clamped_any := false
	for name: String in rects:
		var placed := _place(rects[name], bounds)
		rects[name] = placed["rect"]
		clamped_any = clamped_any or bool(placed["clamped"])

	# Apply user-customized positions; roll back any control that would overlap another.
	var custom_keys: Array = custom.keys()
	custom_keys.sort()
	var custom_rejected := 0
	for name: Variant in custom_keys:
		var key := String(name)
		if not rects.has(key):
			continue
		var pos: Variant = custom[name]
		if typeof(pos) != TYPE_VECTOR2:
			continue
		var pv: Vector2 = pos
		if is_nan(pv.x) or is_nan(pv.y) or is_inf(pv.x) or is_inf(pv.y):
			continue
		var r: Rect2 = rects[key]
		var center := bounds.position + Vector2(pv.x, pv.y) * bounds.size
		var placed_custom := _place(Rect2(center - r.size * 0.5, r.size), bounds)
		var candidate: Rect2 = placed_custom["rect"]
		var collides := false
		for other: String in rects:
			if other != key and candidate.intersects(rects[other], false):
				collides = true
				break
		if collides:
			custom_rejected += 1
			continue
		clamped_any = clamped_any or bool(placed_custom["clamped"])
		rects[key] = candidate

	return {
		"rects": rects,
		"bounds": bounds,
		"handedness": handedness,
		"button_px": button_px,
		"stick_px": stick_px,
		"alpha": alpha,
		"clamped": clamped_any,
		"custom_rejected": custom_rejected,
	}


## True when every control stays inside the safe bounds and meets the 48 px target.
static func targets_ok(layout: Dictionary) -> bool:
	var bounds: Rect2 = layout["bounds"]
	var rects: Dictionary = layout["rects"]
	for name: String in CONTROL_NAMES:
		if not rects.has(name):
			return false
		var r: Rect2 = rects[name]
		if r.size.x < MIN_TARGET - 0.01 or r.size.y < MIN_TARGET - 0.01:
			return false
		if not _inside(r, bounds):
			return false
	return true


## Overlapping control pairs (touching edges are allowed).
static func overlapping_pairs(layout: Dictionary) -> Array:
	var rects: Dictionary = layout["rects"]
	var names: Array = rects.keys()
	names.sort()
	var pairs: Array = []
	for i in names.size():
		var a: Rect2 = rects[names[i]]
		for j in range(i + 1, names.size()):
			var b: Rect2 = rects[names[j]]
			if a.intersects(b, false):
				pairs.append([names[i], names[j]])
	return pairs


## Returns the control containing a viewport point, or "" when none.
static func hit_test(layout: Dictionary, point: Vector2) -> String:
	var rects: Dictionary = layout["rects"]
	var names: Array = rects.keys()
	names.sort()
	for name: Variant in names:
		if (rects[name] as Rect2).has_point(point):
			return String(name)
	return ""
