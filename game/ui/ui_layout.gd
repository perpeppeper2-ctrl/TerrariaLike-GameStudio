class_name UiLayout
extends RefCounted
## Pure HUD/screen layout model at the 640×360 logical canvas
## (docs/UI_UX_SPEC.md §1–3, §6). All rects are logical viewport units.
## No Control nodes or display calls are made here so tests run headless.

const DESIGN_WIDTH := 640.0
const DESIGN_HEIGHT := 360.0
const MARGIN := 8.0
const GAP := 6.0
const SLOT_BASE := 24.0
const SLOT_GAP := 2.0
const BOSS_WIDTH := 220.0
const QUEST_WIDTH := 140.0
const HUD_KEYS: Array[String] = [
	"stats", "statuses", "hotbar", "boss_bar", "quest_tracker",
	"captions", "toast", "interaction_prompt",
]
const TEXT_WIDTH_FACTORS: Dictionary = {
	"en": {"default": 0.56, "combining": 0.0},
	"th": {"default": 0.58, "combining": 0.0},
}


## Maps physical pixels to Godot's expand logical canvas (canvas_items stretch).
static func logical_viewport(physical: Vector2) -> Vector2:
	if physical.x <= 0.0 or physical.y <= 0.0:
		return Vector2(DESIGN_WIDTH, DESIGN_HEIGHT)
	var scale := minf(physical.x / DESIGN_WIDTH, physical.y / DESIGN_HEIGHT)
	return Vector2(ceilf(physical.x / scale), ceilf(physical.y / scale))


## Maps an OS safe rect (physical px) into logical viewport space.
static func safe_rect_logical(
	physical: Vector2,
	screen_size: Vector2i,
	raw_safe: Rect2i
) -> Rect2:
	var logical := logical_viewport(physical)
	if screen_size.x <= 0 or screen_size.y <= 0 or raw_safe.size.x <= 0 or raw_safe.size.y <= 0:
		return Rect2(Vector2.ZERO, logical)
	var lx := raw_safe.position.x / float(screen_size.x) * logical.x
	var ly := raw_safe.position.y / float(screen_size.y) * logical.y
	var lw := raw_safe.size.x / float(screen_size.x) * logical.x
	var lh := raw_safe.size.y / float(screen_size.y) * logical.y
	var rect := Rect2(lx, ly, lw, lh).intersection(Rect2(Vector2.ZERO, logical))
	if rect.size.x < 160.0 or rect.size.y < 90.0:
		return Rect2(Vector2.ZERO, logical)
	return rect


static func clamp_scale(ui_scale: float) -> float:
	return clampf(ui_scale, 0.8, 1.5)


static func font_size(base: float, ui_scale: float) -> int:
	return maxi(8, int(round(base * clamp_scale(ui_scale))))


## Rough text width for wrapping/clipping decisions in headless layout tests.
## Combining marks (Thai tone/vowels) contribute zero advance.
static func estimate_text_width(text: String, size_px: float, locale: String = "en") -> float:
	var factors: Dictionary = TEXT_WIDTH_FACTORS.get(locale, TEXT_WIDTH_FACTORS["en"])
	var width := 0.0
	for i in text.length():
		var code := text.unicode_at(i)
		var combining := (code >= 0x0E31 and code <= 0x0E3A) \
			or (code >= 0x0E47 and code <= 0x0E4E) \
			or code == 0x0E33
		if combining:
			continue
		if code >= 0x0E00 and code <= 0x0E7F:
			width += float(factors["default"])
		elif code == 32:
			width += 0.32
		elif code == 105 or code == 108 or code == 73 or code == 46:
			width += 0.3
		else:
			width += float(factors["default"])
	return width * size_px


static func wrap_lines(text: String, max_width: float, size_px: float, locale: String = "en") -> Array[String]:
	var lines: Array[String] = []
	var locale_text := text
	var current := ""
	for word: String in locale_text.split(" ", true):
		var candidate := word if current.is_empty() else current + " " + word
		if not current.is_empty() and estimate_text_width(candidate, size_px, locale) > max_width:
			lines.append(current)
			current = word
		else:
			current = candidate
	if not current.is_empty() or lines.is_empty():
		lines.append(current)
	return lines


## Returns {fits: bool, lines: Array[String]} for a label box.
static func text_fits(text: String, max_width: float, size_px: float, locale: String = "en", max_lines: int = 4) -> Dictionary:
	var lines := wrap_lines(text, max_width, size_px, locale)
	var wide := false
	for line: String in lines:
		if estimate_text_width(line, size_px, locale) > max_width + 0.5:
			wide = true
	return {"fits": not wide and lines.size() <= max_lines, "lines": lines}


static func _rect(x: float, y: float, w: float, h: float) -> Rect2:
	return Rect2(x, y, maxf(0.0, w), maxf(0.0, h))


## Computes HUD rectangles inside the safe area for the given UI scale/touch state.
## `touch_layout` is an optional TouchLayout.compute_layout result; when provided,
## HUD clusters are kept in the band between the touch columns/below system row.
static func hud_layout(
	viewport: Vector2,
	safe_area: Rect2 = Rect2(),
	ui_scale: float = 1.0,
	touch_layout: Dictionary = {}
) -> Dictionary:
	var view := Rect2(Vector2.ZERO, viewport)
	var safe := view
	if safe_area.size.x >= 160.0 and safe_area.size.y >= 90.0:
		safe = safe_area.intersection(view)
	var inner := Rect2(safe.position + Vector2(MARGIN, MARGIN), safe.size - Vector2(MARGIN * 2.0, MARGIN * 2.0))
	var s := clamp_scale(ui_scale)
	var touch_active := not touch_layout.is_empty() and typeof(touch_layout.get("rects")) == TYPE_DICTIONARY
	var touch_top := view.size.y
	var left_col_end := inner.position.x
	var right_col_start := inner.end.x
	var right_sys_bottom := inner.position.y
	var right_sys_left := view.size.x
	if touch_active:
		var rects: Dictionary = touch_layout["rects"]
		for name: Variant in rects:
			var tr: Rect2 = rects[name]
			touch_top = minf(touch_top, tr.position.y)
			if String(name) in ["bag", "map", "pause"]:
				right_sys_bottom = maxf(right_sys_bottom, tr.end.y)
				right_sys_left = minf(right_sys_left, tr.position.x)
			elif tr.get_center().x < view.size.x * 0.5:
				left_col_end = maxf(left_col_end, tr.end.x)
			else:
				right_col_start = minf(right_col_start, tr.position.x)
	var band_x0 := left_col_end + (GAP if touch_active and left_col_end > inner.position.x else 0.0)
	var band_x1 := right_col_start - (GAP if touch_active and right_col_start < inner.end.x else 0.0)
	if band_x1 - band_x0 < 120.0:
		band_x0 = inner.position.x
		band_x1 = inner.end.x
	var band_w := band_x1 - band_x0
	var center := (band_x0 + band_x1) * 0.5

	var stats_w := minf(130.0 * s, maxf(84.0, band_w * 0.34))
	var stats_h := 58.0 * s
	var stats := _rect(inner.position.x, inner.position.y, stats_w, stats_h)
	var statuses := _rect(inner.position.x, stats.end.y + GAP, stats_w, 26.0 * s)

	# Bottom stack, from the bottom margin upward.
	var slot_gap := SLOT_GAP * s
	var slot := SLOT_BASE * s
	if touch_active:
		slot = minf(slot, (band_w - 9.0 * slot_gap) / 10.0)
	slot = clampf(slot, 16.0, SLOT_BASE * 1.5)
	var hotbar_w := slot * 10.0 + slot_gap * 9.0
	var hotbar_h := slot
	var hotbar := _rect(center - hotbar_w * 0.5, inner.end.y - hotbar_h, hotbar_w, hotbar_h)

	var caption_w := minf(210.0 * s, band_w)
	var caption_h := 16.0 * s
	var captions := _rect(center - caption_w * 0.5, hotbar.position.y - GAP - caption_h, caption_w, caption_h)
	var toast_w := minf(190.0 * s, band_w)
	var toast_h := 18.0 * s
	var toast := _rect(center - toast_w * 0.5, captions.position.y - GAP - toast_h, toast_w, toast_h)
	var prompt_w := minf(150.0 * s, band_w)
	var prompt_h := 18.0 * s
	var interaction_prompt := _rect(center - prompt_w * 0.5, toast.position.y - GAP - prompt_h, prompt_w, prompt_h)

	# Top row: stats on the left, boss bar shares the untouched middle band and
	# must stay left of the touch system buttons when they are present.
	var boss_x0 := maxf(band_x0, stats.end.x + GAP)
	var top_x1 := minf(band_x1, right_sys_left - (GAP if touch_active else 0.0))
	var boss_w := minf(BOSS_WIDTH * s, maxf(0.0, top_x1 - boss_x0))
	var boss_h := 24.0 * s
	var boss_bar := _rect(center - boss_w * 0.5 if boss_w >= BOSS_WIDTH * s else boss_x0, inner.position.y, boss_w, boss_h)
	if boss_bar.position.x < boss_x0:
		boss_bar.position.x = boss_x0
	if boss_bar.end.x > top_x1:
		boss_bar.position.x = maxf(boss_x0, top_x1 - boss_w)
	var top_row_bottom := maxf(stats.end.y, boss_bar.end.y)

	var quest_w := minf(QUEST_WIDTH * s, maxf(80.0, band_w * 0.42))
	var quest_y := maxf(top_row_bottom + GAP, right_sys_bottom + GAP)
	var quest_x := band_x1 - quest_w if touch_active else inner.end.x - quest_w
	var quest_h := 44.0 * s
	var quest_tracker := _rect(quest_x, quest_y, quest_w, quest_h)

	var rects: Dictionary = {
		"stats": stats,
		"statuses": statuses,
		"hotbar": hotbar,
		"boss_bar": boss_bar,
		"quest_tracker": quest_tracker,
		"captions": captions,
		"toast": toast,
		"interaction_prompt": interaction_prompt,
	}
	if touch_active:
		rects["hotbar"] = _rect(clampf(center - hotbar_w * 0.5, band_x0, band_x1 - hotbar_w), inner.end.y - hotbar_h, hotbar_w, hotbar_h)
	return {
		"viewport": viewport,
		"safe_area": safe,
		"inner": inner,
		"scale": s,
		"slot_px": slot,
		"slot_gap": slot_gap,
		"band": Rect2(band_x0, inner.position.y, band_w, inner.size.y),
		"rects": rects,
		"touch_top": touch_top,
	}


## Pairs of HUD rects that intersect (touching edges are allowed).
static func overlaps(rects: Dictionary, keys: Array = []) -> Array:
	var names: Array = keys if not keys.is_empty() else rects.keys()
	names.sort()
	var out: Array = []
	for i in names.size():
		if not rects.has(names[i]):
			continue
		var a: Rect2 = rects[names[i]]
		for j in range(i + 1, names.size()):
			if not rects.has(names[j]):
				continue
			var b: Rect2 = rects[names[j]]
			if a.intersects(b, false):
				out.append([String(names[i]), String(names[j])])
	return out


static func inside_safe_area(rects: Dictionary, safe_area: Rect2, margin: float = 0.5) -> bool:
	var inner := safe_area.grow(-margin)
	for key: Variant in rects:
		var r: Rect2 = rects[key]
		if r.position.x < inner.position.x or r.position.y < inner.position.y \
			or r.end.x > inner.end.x or r.end.y > inner.end.y:
			return false
	return true


## Touch controls must not cover HUD clusters (system row may touch the quest area only if placed below).
static func touch_hud_overlaps(hud: Dictionary, touch_layout: Dictionary) -> Array:
	if touch_layout.is_empty():
		return []
	var touch_rects: Dictionary = touch_layout.get("rects", {})
	var combined: Dictionary = {}
	for key: Variant in (hud["rects"] as Dictionary):
		combined["hud." + String(key)] = (hud["rects"] as Dictionary)[key]
	for key: Variant in touch_rects:
		combined["touch." + String(key)] = touch_rects[key]
	var pairs: Array = []
	for key: Variant in (hud["rects"] as Dictionary):
		var hr: Rect2 = (hud["rects"] as Dictionary)[key]
		for tkey: Variant in touch_rects:
			if hr.intersects(touch_rects[tkey] as Rect2, false):
				pairs.append([String(key), String(tkey)])
	return pairs


## Panel rectangle for modal screens: centered, wraps inside safe area.
static func screen_panel(viewport: Vector2, safe_area: Rect2 = Rect2(), width_ratio: float = 0.72, height_ratio: float = 0.8) -> Rect2:
	var view := Rect2(Vector2.ZERO, viewport)
	var safe := safe_area if safe_area.size.x >= 160.0 and safe_area.size.y >= 90.0 else view
	var pad := 10.0
	var max_w := maxf(120.0, safe.size.x - pad * 2.0)
	var max_h := maxf(90.0, safe.size.y - pad * 2.0)
	var w := minf(max_w, maxf(DESIGN_WIDTH * width_ratio, 240.0))
	var h := minf(max_h, maxf(DESIGN_HEIGHT * height_ratio, 160.0))
	return _rect(safe.position.x + (safe.size.x - w) * 0.5, safe.position.y + (safe.size.y - h) * 0.5, w, h)
