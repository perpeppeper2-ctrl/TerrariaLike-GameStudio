class_name GameUI
extends CanvasLayer
## Headless-safe UI layer (docs/UI_UX_SPEC.md §2–§5). Builds Controls in code,
## keeps every string behind translation keys, and works without a display
## server so screen flow, layout, accessibility and touch mapping are testable.

const MANIFEST_PATH := "res://assets/art_manifest.json"
const FONT_FILES: Dictionary = {
	"latin": "res://assets/fonts/Silkscreen-Regular.ttf",
	"thai": "res://assets/fonts/Sarabun-Regular.ttf",
}
const SETTINGS_TABS: Array[String] = ["video", "audio", "controls", "accessibility", "language", "gameplay"]
const RESOLUTIONS: Array[String] = ["960x540", "1280x720", "1600x900", "1920x1080"]
const WINDOW_MODES: Array[String] = ["windowed", "borderless", "fullscreen"]
const QUALITY_OPTIONS: Array[String] = ["auto", "high", "medium", "low"]
const SHAKE_OPTIONS: Array[String] = ["on", "reduced", "off"]
const SCALE_OPTIONS: Array[float] = [0.8, 1.0, 1.25, 1.5]
const TOUCH_SIZE_OPTIONS: Array[float] = [0.9, 1.0, 1.2, 1.5]
const TOUCH_ALPHA_OPTIONS: Array[float] = [0.4, 0.6, 0.8, 1.0]
const PRIMARY_MODE_OPTIONS: Array[String] = ["hold", "toggle"]
const AIM_MODE_OPTIONS: Array[String] = ["cursor", "stick", "drag"]
const HANDEDNESS_OPTIONS: Array[String] = ["left", "right"]
const RECIPE_CATEGORIES: Array[String] = [
	"all", "tools", "weapons", "armor", "building", "cooking", "alchemy", "stations", "misc",
]
const TOUCH_LABEL_KEYS: Dictionary = {
	"move_pad": "ui.touch.move", "jump": "ui.touch.jump", "primary": "ui.touch.primary",
	"secondary": "ui.touch.secondary", "interact": "ui.touch.interact", "dash": "ui.touch.dash",
	"skill_1": "ui.touch.skill1", "skill_2": "ui.touch.skill2", "bag": "ui.touch.bag",
	"map": "ui.touch.map", "pause": "ui.touch.pause",
}
const TOUCH_ICON_IDS: Dictionary = {
	"move_pad": "icon.ui.touch_move", "jump": "icon.ui.touch_jump", "primary": "icon.ui.touch_primary",
	"secondary": "icon.ui.touch_secondary", "interact": "icon.ui.touch_interact",
	"dash": "icon.ui.touch_dash", "skill_1": "icon.ui.touch_skill1", "skill_2": "icon.ui.touch_skill2",
	"bag": "icon.ui.bag", "map": "icon.ui.map", "pause": "icon.ui.menu",
}
const BUTTON_ICON_MAP: Dictionary = {
	"back": "back", "settings": "settings", "quit": "quit", "save": "save", "load": "load",
	"delete": "delete", "craft": "craft", "equip": "equip", "inventory": "bag", "map": "map",
	"help": "info", "close": "close", "confirm": "check", "cancel": "cancel",
	"pause": "menu", "buy": "trade", "sell": "trade", "restore": "load", "track": "pin",
	"accept": "check", "turn_in": "success", "recruit": "talk", "housing": "house",
	"new": "play", "slots": "load", "continue": "play", "touch": "touch", "controls": "controller",
}

var session: GameSession = null
var app: Variant = null
var loc: Variant = null
var manifest: Dictionary = {}
var font_latin: FontFile = null
var font_thai: FontFile = null
var root: Control = null
var screen_root: Control = null
var touch_root: Control = null

var physical_size: Vector2 = Vector2(1280.0, 720.0)
var logical_size: Vector2 = Vector2(UiLayout.DESIGN_WIDTH, UiLayout.DESIGN_HEIGHT)
var safe_area: Rect2 = Rect2()
var last_hud_layout: Dictionary = {}
var last_touch_layout: Dictionary = {}
var quit_requested: bool = false

var _textures: Dictionary = {}
var _pending_rebind: Dictionary = {}
var _touch_contacts: Dictionary = {}
var _touch_drag_control: String = ""
var _craft_count: int = 1
var _selected_recipe: StringName = &""
var _trade_kind: String = "buy"
var _pending_trade: Dictionary = {}
var _editor_preview: Control = null
var _editor_scale: float = 1.0
var _seed_input: LineEdit = null
var _connected_session: GameSession = null
var _echo_guard: bool = false


func setup(p_session: GameSession, p_app: Variant = null) -> void:
	session = p_session
	app = p_app if p_app != null else (session.app if session != null else null)
	loc = session.loc if session != null else null
	if loc == null and app != null:
		loc = app.get("localization")
	_load_fonts()
	_load_manifest()
	_build_root()
	_connect()
	_apply_screen_metrics()
	refresh()


func _load_fonts() -> void:
	for key: String in FONT_FILES:
		var path := String(FONT_FILES[key])
		if not FileAccess.file_exists(path):
			continue
		var font := FontFile.new()
		var font_bytes := FileAccess.get_file_as_bytes(path)
		if font_bytes.is_empty():
			continue
		font.data = font_bytes
		if key == "latin":
			font_latin = font
		else:
			font_thai = font
	if font_latin != null and font_thai != null:
		var fallbacks: Array[Font] = [font_thai]
		font_latin.fallbacks = fallbacks


func _load_manifest() -> void:
	manifest = {}
	if not FileAccess.file_exists(MANIFEST_PATH):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(MANIFEST_PATH))
	if typeof(parsed) == TYPE_DICTIONARY:
		var data: Variant = (parsed as Dictionary).get("assets")
		if typeof(data) == TYPE_DICTIONARY:
			manifest = data


func _build_root() -> void:
	layer = 10
	root = Control.new()
	root.name = "UIRoot"
	root.size = logical_size
	root.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(root)
	screen_root = Control.new()
	screen_root.name = "ScreenRoot"
	screen_root.size = logical_size
	screen_root.mouse_filter = Control.MOUSE_FILTER_PASS
	root.add_child(screen_root)
	touch_root = Control.new()
	touch_root.name = "TouchRoot"
	touch_root.size = logical_size
	touch_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(touch_root)


func _connect() -> void:
	if session == null or session == _connected_session:
		return
	_connected_session = session
	if not session.screen_changed.is_connected(_on_screen_changed):
		session.screen_changed.connect(_on_screen_changed)
	if not session.state_changed.is_connected(_on_session_dirty):
		session.state_changed.connect(_on_session_dirty)
	if not session.toast_changed.is_connected(_on_toast_changed):
		session.toast_changed.connect(_on_toast_changed)
	if not session.hint_changed.is_connected(_on_hint_changed):
		session.hint_changed.connect(_on_hint_changed)
	if app != null and app.has_signal("input_device_changed"):
		if not app.input_device_changed.is_connected(_on_device_changed):
			app.input_device_changed.connect(_on_device_changed)
	if app != null and app.has_signal("locale_changed"):
		if not app.locale_changed.is_connected(_on_locale_changed):
			app.locale_changed.connect(_on_locale_changed)


func _on_screen_changed(_screen: String) -> void:
	_touch_contacts.clear()
	refresh()


func _on_session_dirty() -> void:
	refresh()


func _on_toast_changed(_text: String, _kind: String) -> void:
	refresh()


func _on_hint_changed(_key: String) -> void:
	refresh()


func _on_device_changed(_device: String) -> void:
	refresh()


func _on_locale_changed(_locale: String) -> void:
	if loc == null or session == null:
		return
	refresh()


## Sets the physical viewport size and OS safe rect (physical pixels) and refreshes layout.
func set_screen_metrics(p_physical: Vector2, safe_rect_physical: Rect2 = Rect2()) -> void:
	physical_size = p_physical
	logical_size = UiLayout.logical_viewport(physical_size)
	if safe_rect_physical.size.x > 0.0 and safe_rect_physical.size.y > 0.0:
		safe_area = UiLayout.safe_rect_logical(
			physical_size, Vector2i(physical_size), Rect2i(safe_rect_physical)
		)
	else:
		safe_area = Rect2(Vector2.ZERO, logical_size)
	_apply_screen_metrics()
	refresh()


func _apply_screen_metrics() -> void:
	if root == null:
		return
	root.size = logical_size
	screen_root.size = logical_size
	touch_root.size = logical_size
	root.theme = _build_theme()


func _ui_scale() -> float:
	if session != null and session.settings != null:
		return UiLayout.clamp_scale(float(session.settings.get_value("ui/ui_scale")))
	return 1.0


func _high_contrast() -> bool:
	if session != null and session.settings != null:
		return bool(session.settings.get_value("accessibility/high_contrast"))
	return false


func _active_font() -> Font:
	var locale_text := "en"
	if loc != null and loc.has_method("get_locale"):
		locale_text = String(loc.get_locale())
	if locale_text == "th" and font_thai != null:
		return font_thai
	if font_latin != null:
		return font_latin
	return font_thai


func _build_theme() -> Theme:
	var th := Theme.new()
	var f := _active_font()
	if f != null:
		th.default_font = f
	th.default_font_size = UiLayout.font_size(10.0, _ui_scale())
	var text_color := Color(0.96, 0.95, 0.88) if _high_contrast() else Color(0.88, 0.92, 0.94)
	th.set_color("font_color", "Label", text_color)
	th.set_color("font_color", "Button", text_color)
	th.set_color("font_disabled_color", "Button", Color(0.52, 0.56, 0.6))
	th.set_stylebox("panel", "PanelContainer", _style_asset("ui.panel", Color(0.07, 0.1, 0.14, 0.96), _border_color(), 8))
	th.set_stylebox("normal", "Button", _style_asset("ui.button_normal", Color(0.14, 0.22, 0.3, 1.0), Color(0.45, 0.58, 0.68), 6))
	th.set_stylebox("hover", "Button", _style_asset("ui.button_hover", Color(0.19, 0.3, 0.4, 1.0), Color(0.7, 0.82, 0.9), 6))
	th.set_stylebox("pressed", "Button", _style_asset("ui.button_pressed", Color(0.28, 0.42, 0.53, 1.0), Color(0.92, 0.85, 0.55), 6))
	th.set_stylebox("disabled", "Button", _style_asset("ui.button_disabled", Color(0.1, 0.13, 0.17, 1.0), Color(0.25, 0.3, 0.35), 6))
	th.set_stylebox("focus", "Button", _focus_style())
	return th


func _border_color() -> Color:
	if _high_contrast():
		return Color(1.0, 0.96, 0.7)
	return Color(0.55, 0.68, 0.78)


func _flat_style(bg: Color, border: Color, margin: float = 6.0) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.content_margin_left = margin
	sb.content_margin_right = margin
	sb.content_margin_top = margin * 0.6
	sb.content_margin_bottom = margin * 0.6
	return sb


func _style_asset(asset_id: String, fallback_bg: Color, border: Color, margin: float) -> StyleBox:
	var tex := _texture(asset_id)
	if tex != null:
		var sb := StyleBoxTexture.new()
		sb.texture = tex
		var m := minf(8.0, float(tex.get_width()) * 0.25)
		sb.texture_margin_left = m
		sb.texture_margin_right = m
		sb.texture_margin_top = m
		sb.texture_margin_bottom = m
		sb.content_margin_left = margin
		sb.content_margin_right = margin
		sb.content_margin_top = margin * 0.6
		sb.content_margin_bottom = margin * 0.6
		sb.modulate_color = Color(1.0, 1.0, 1.0, 0.96)
		return sb
	return _flat_style(fallback_bg, border, margin)


func _focus_style() -> StyleBox:
	return _flat_style(Color(0.0, 0.0, 0.0, 0.0), Color(1.0, 0.92, 0.5), 2.0)


func _slot_style(selected: bool) -> StyleBox:
	if selected:
		return _style_asset("ui.slot_selected", Color(0.24, 0.32, 0.24, 1.0), Color(1.0, 0.9, 0.45), 2.0)
	return _style_asset("ui.slot", Color(0.1, 0.16, 0.22, 1.0), Color(0.32, 0.45, 0.55), 2.0)


func _texture(asset_id: String) -> Texture2D:
	if _textures.has(asset_id):
		return _textures[asset_id] as Texture2D
	var entry: Variant = manifest.get(asset_id)
	if typeof(entry) != TYPE_DICTIONARY:
		_textures[asset_id] = null
		return null
	var path := String((entry as Dictionary).get("path", ""))
	var tex: Texture2D = null
	if not path.is_empty() and FileAccess.file_exists(path):
		var bytes := FileAccess.get_file_as_bytes(path)
		var img := Image.new()
		if not bytes.is_empty() and img.load_png_from_buffer(bytes) == OK and not img.is_empty():
			tex = ImageTexture.create_from_image(img)
	_textures[asset_id] = tex
	return tex


func _t(key: String, args: Variant = []) -> String:
	if loc == null:
		return key
	return String(loc.t(key, args))


# --- Control construction helpers --------------------------------------------

func _clear_children(node: Node) -> void:
	if node == null:
		return
	var children := node.get_children()
	for child: Node in children:
		node.remove_child(child)
		child.queue_free()


func _label(parent: Node, text: String, size_base: float = 10.0, wrap: bool = true) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_size_override("font_size", UiLayout.font_size(size_base, _ui_scale()))
	parent.add_child(lbl)
	return lbl


func _title(parent: Node, text: String) -> Label:
	var lbl := _label(parent, text, 15.0, true)
	lbl.name = "ScreenTitle"
	return lbl


func _button(
	parent: Node,
	text: String,
	action: String,
	callback: Callable,
	disabled: bool = false
) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.disabled = disabled
	btn.clip_text = true
	btn.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	btn.focus_mode = Control.FOCUS_ALL
	btn.set_meta("action", action)
	if not action.is_empty():
		btn.name = "Btn_" + action.replace("/", "_").replace(".", "_")
	if callback.is_valid():
		btn.pressed.connect(callback)
	var icon_name := String(BUTTON_ICON_MAP.get(action, ""))
	if icon_name.is_empty() and action.begins_with("tab_"):
		icon_name = "tab"
	if not icon_name.is_empty():
		var tex := _texture("icon.ui." + icon_name)
		if tex != null:
			btn.icon = tex
			btn.expand_icon = false
	parent.add_child(btn)
	return btn


func _mark_selected(btn: Button) -> void:
	btn.set_meta("selected", true)
	btn.add_theme_stylebox_override(
		"normal",
		_style_asset("ui.slot_selected", Color(0.3, 0.26, 0.12, 1.0), Color(1.0, 0.9, 0.45), 5)
	)


func _button_marked(
	parent: Node,
	text: String,
	action: String,
	callback: Callable,
	selected: bool,
	disabled: bool = false
) -> Button:
	var btn := _button(parent, text, action, callback, disabled)
	if selected:
		_mark_selected(btn)
	return btn


func _begin_panel(
	screen_name: String,
	title: String,
	width_ratio: float = 0.82,
	height_ratio: float = 0.88,
	dim_alpha: float = 0.6
) -> VBoxContainer:
	var dim := ColorRect.new()
	dim.name = "Dim"
	dim.color = Color(0.03, 0.04, 0.06, dim_alpha)
	dim.position = Vector2.ZERO
	dim.size = logical_size
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	screen_root.add_child(dim)
	var rect := UiLayout.screen_panel(logical_size, safe_area, width_ratio, height_ratio)
	var panel := PanelContainer.new()
	panel.name = screen_name + "Panel"
	panel.position = rect.position
	panel.size = rect.size
	panel.set_meta("panel_rect", rect)
	screen_root.add_child(panel)
	var margin := MarginContainer.new()
	for side: String in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		margin.add_theme_constant_override(side, 10)
	panel.add_child(margin)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 5)
	margin.add_child(outer)
	if not title.is_empty():
		_title(outer, title)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0.0, maxf(60.0, rect.size.y - 70.0))
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var content := VBoxContainer.new()
	content.name = "Content"
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 4)
	scroll.add_child(content)
	return content


func _row(parent: Node, separation: int = 6) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", separation)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(row)
	return row


func _section(parent: Node, text: String) -> Label:
	var lbl := _label(parent, text, 12.0, true)
	lbl.add_theme_color_override("font_color", Color(1.0, 0.9, 0.62) if not _high_contrast() else Color(1.0, 1.0, 0.7))
	return lbl


func _spacer(parent: Node) -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(c)
	return c


func _back_button(parent: Node, action: String, callback: Callable) -> Button:
	return _button(parent, _t("ui.app.back"), action, callback)


# --- Settings widgets --------------------------------------------------------

func _on_option_pressed(value: Variant, key: String) -> void:
	if session == null:
		return
	_echo_guard = true
	session.set_setting(key, value)
	_echo_guard = false


func _on_toggle_changed(pressed: bool, key: String) -> void:
	if session == null or _echo_guard:
		return
	_echo_guard = true
	session.set_setting(key, pressed)
	_echo_guard = false


func _on_slider_changed(value: float, key: String) -> void:
	if session == null or _echo_guard:
		return
	_echo_guard = true
	session.set_setting(key, clampf(value, 0.0, 1.0))
	_echo_guard = false


func _option_row(
	parent: Node,
	label_key: String,
	setting_key: String,
	options: Array,
	labels: Array
) -> HBoxContainer:
	var row := _row(parent)
	var name_label := _label(row, _t(label_key), 10.0, false)
	name_label.custom_minimum_size = Vector2(110.0, 0.0)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var current: Variant = session.settings.get_value(setting_key) if session != null and session.settings != null else null
	for i in options.size():
		var option: Variant = options[i]
		var selected := false
		if typeof(option) == TYPE_FLOAT:
			selected = typeof(current) in [TYPE_FLOAT, TYPE_INT] and is_equal_approx(float(current), float(option))
		else:
			selected = String(current) == String(option)
		var text := String(labels[i]) if i < labels.size() else String(option)
		var btn := _button_marked(
			row, text, "opt_" + setting_key.get_file(),
			_on_option_pressed.bind(option, setting_key), selected
		)
		btn.set_meta("option_value", option)
	return row


func _option_row_keys(parent: Node, label_key: String, setting_key: String, options: Array, label_prefix: String) -> HBoxContainer:
	var labels: Array = []
	for option: Variant in options:
		labels.append(_t("%s%s" % [label_prefix, String(option)]))
	return _option_row(parent, label_key, setting_key, options, labels)


func _toggle_row(parent: Node, label_key: String, setting_key: String) -> CheckButton:
	var row := _row(parent)
	var lbl := _label(row, _t(label_key), 10.0, false)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var on := false
	if session != null and session.settings != null:
		on = bool(session.settings.get_value(setting_key))
	var cb := CheckButton.new()
	cb.name = "Toggle_" + setting_key.get_file()
	cb.text = _t("ui.app.on") if on else _t("ui.app.off")
	cb.button_pressed = on
	cb.set_meta("setting_key", setting_key)
	cb.toggled.connect(_on_toggle_changed.bind(setting_key))
	row.add_child(cb)
	return cb


func _slider_row(parent: Node, label_key: String, setting_key: String) -> HSlider:
	var row := _row(parent)
	var lbl := _label(row, _t(label_key), 10.0, false)
	lbl.custom_minimum_size = Vector2(120.0, 0.0)
	var value := 0.0
	if session != null and session.settings != null:
		value = clampf(float(session.settings.get_value(setting_key)), 0.0, 1.0)
	var slider := HSlider.new()
	slider.name = "Slider_" + setting_key.get_file()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = value
	slider.custom_minimum_size = Vector2(140.0, 18.0)
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	var pct := _label(row, "%d%%" % roundi(value * 100.0), 9.0, false)
	pct.custom_minimum_size = Vector2(40.0, 0.0)
	pct.autowrap_mode = TextServer.AUTOWRAP_OFF
	slider.value_changed.connect(_on_slider_changed.bind(setting_key))
	return slider


# --- Main refresh and screen dispatch ---------------------------------------

func refresh() -> void:
	if screen_root == null or session == null:
		return
	_clear_children(screen_root)
	_clear_children(touch_root)
	_editor_preview = null
	_seed_input = null
	last_hud_layout = {}
	last_touch_layout = {}
	if root != null:
		root.theme = _build_theme()
	match session.current_screen:
		"main_menu":
			_build_main_menu()
		"slots":
			_build_slots()
		"world_setup":
			_build_world_setup()
		"recovery":
			_build_recovery()
		"settings":
			_build_settings()
		"hud":
			_build_hud()
		"pause":
			_build_pause()
		"inventory":
			_build_inventory()
		"trade":
			_build_trade()
		"npc":
			_build_npc()
		"quest_map":
			_build_quest_map()
		"death":
			_build_death()
		"help":
			_build_help()
		"tutorial_hint":
			_build_hint()
		_:
			_build_main_menu()
	if session.in_world and _show_touch_overlay():
		_build_touch_overlay()
	session.set_touch_state(last_touch_layout, _touch_contacts)


func _on_quit_pressed() -> void:
	quit_requested = true
	if is_inside_tree():
		get_tree().quit()


# --- Main menu, slots, setup, recovery --------------------------------------

func _build_main_menu() -> void:
	var c := _begin_panel("MainMenu", "", 0.68, 0.86, 0.92)
	var title := _label(c, _t("ui.app.title"), 22.0, true)
	title.name = "GameTitle"
	_label(c, _t("ui.menu.tagline"), 11.0)
	var latest: Dictionary = session.latest_slot()
	if latest.is_empty():
		_label(c, _t("ui.menu.no_saves"), 10.0)
	else:
		var slot_num := int(latest["slot"])
		_label(c, _t("ui.menu.latest_slot", [slot_num]), 10.0)
		_label(c, session.slot_summary(latest), 9.0)
	var continue_btn := _button(
		c, _t("ui.menu.continue"), "continue",
		_resume_latest.bind(), latest.is_empty()
	)
	continue_btn.set_meta("disabled_until_save", latest.is_empty())
	_button(c, _t("ui.menu.play"), "slots", _open_slots_screen)
	_button(c, _t("ui.menu.settings"), "settings", session.open_settings.bind(""))
	_button(c, _t("ui.menu.quit"), "quit", _on_quit_pressed)
	var version := String(ProjectSettings.get_setting("application/config/version", "1.0.0"))
	_label(c, _t("ui.app.version_format", [version]), 8.0)


func _resume_latest() -> void:
	var latest: Dictionary = session.latest_slot()
	if latest.is_empty():
		session.toast("ui.menu.no_saves", "error")
		return
	session.load_game(int(latest["slot"]))


func _open_slots_screen() -> void:
	session.refresh_slots()
	session.open_screen("slots")


func _on_start_new_world() -> void:
	var empty_slot := 0
	for entry: Dictionary in session.refresh_slots():
		if String(entry["status"]) == "empty":
			empty_slot = int(entry["slot"])
			break
	session.world_setup_slot = empty_slot if empty_slot > 0 else 1
	session.world_setup_seed = ""
	session.world_setup_mode = "survival"
	session.world_setup_size = "standard"
	session.world_setup_error = ""
	session.open_screen("world_setup")


func _build_slots() -> void:
	var c := _begin_panel("Slots", _t("ui.slots.title"), 0.88, 0.92, 0.72)
	var nav := _row(c)
	_back_button(nav, "back", session.open_main_menu)
	_spacer(nav)
	_button(nav, _t("ui.world_setup.title"), "new", _on_start_new_world)
	var statuses: Array[Dictionary] = session.refresh_slots()
	for entry: Dictionary in statuses:
		var info: SlotInfo = entry["info"]
		var status := String(entry["status"])
		var card := VBoxContainer.new()
		card.name = "SlotCard_%d" % info.slot
		card.add_theme_constant_override("separation", 2)
		c.add_child(card)
		var head := _row(card)
		var title_text := "%s - %s" % [
			_t("ui.app.slot_format", [info.slot]),
			_t(session.slot_status_key(status)),
		]
		var head_lbl := _label(head, title_text, 11.0, false)
		head_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if status == "ok":
			_button(head, _t("ui.slots.load"), "load", session.load_game.bind(info.slot))
		elif status == "recoverable":
			_button(head, _t("ui.slots.restore"), "restore", _open_recovery.bind(info.slot))
		if status != "empty":
			_button(head, _t("ui.slots.delete"), "delete", session.request_delete_slot.bind(info.slot))
			_label(card, session.slot_summary(entry), 9.0)
			_label(card, _t("ui.slots.play_time_format", [session.format_play_time(info.play_time_sec)]), 9.0)
			if info.updated_at_unix > 0:
				var stamp := Time.get_datetime_string_from_unix_time(info.updated_at_unix, true)
				_label(card, _t("ui.slots.updated_format", [stamp]), 9.0)
		else:
			_label(card, _t("ui.slots.empty"), 9.0)
		if status == "corrupt":
			_label(card, _t("ui.slots.corrupt"), 9.0)
		elif status == "incompatible":
			_label(card, _t("ui.slots.incompatible"), 9.0)
		if session.pending_delete_slot == info.slot:
			var confirm := VBoxContainer.new()
			confirm.name = "DeleteConfirm"
			card.add_child(confirm)
			_label(confirm, _t("ui.slots.delete_confirm"), 10.0)
			_label(confirm, _t("ui.slots.delete_confirm_detail", [info.slot]), 9.0)
			_label(confirm, _t("ui.slots.delete_confirm_hold"), 9.0)
			var drow := _row(confirm)
			_button(drow, _t("ui.slots.delete_yes"), "delete_yes", session.confirm_delete_slot.bind(info.slot))
			_button(drow, _t("ui.slots.delete_cancel"), "delete_cancel", session.cancel_delete)


func _open_recovery(slot: int) -> void:
	session.target_slot = slot
	session.open_screen("recovery")


func _build_world_setup() -> void:
	var c := _begin_panel("WorldSetup", _t("ui.world_setup.title"), 0.78, 0.92, 0.72)
	_section(c, _t("ui.world_setup.mode"))
	var mode_row := _row(c)
	for mode_id: String in ["survival", "creative"]:
		var selected := session.world_setup_mode == mode_id
		var btn := _button_marked(
			mode_row, _t("ui.world_setup.mode_" + mode_id), "mode_" + mode_id,
			_on_world_setup_mode.bind(mode_id), selected
		)
		btn.set_meta("mode", mode_id)
	var desc_key := "ui.world_setup.mode_creative_desc" if session.world_setup_mode == "creative" else "ui.world_setup.mode_survival_desc"
	_label(c, _t(desc_key), 9.0)
	_section(c, _t("ui.world_setup.size"))
	var size_row := _row(c)
	for size_id: String in ["standard", "large"]:
		_button_marked(
			size_row, _t("ui.world_setup.size_" + size_id), "size_" + size_id,
			_on_world_setup_size.bind(size_id), session.world_setup_size == size_id
		)
	if session.world_setup_size == "large":
		_label(c, _t("ui.world_setup.size_large_warning"), 9.0)
	_label(c, _t("ui.world_setup.difficulty"), 9.0)
	_label(c, _t("ui.world_setup.seed"), 10.0)
	var seed_edit := LineEdit.new()
	seed_edit.name = "SeedInput"
	seed_edit.text = session.world_setup_seed
	seed_edit.placeholder_text = _t("ui.world_setup.seed_default", [_t("ui.app.unknown")])
	seed_edit.max_length = 64
	seed_edit.custom_minimum_size = Vector2(160.0, 20.0)
	seed_edit.text_changed.connect(_on_seed_changed)
	c.add_child(seed_edit)
	_seed_input = seed_edit
	if not session.world_setup_error.is_empty():
		var err_lbl := _label(c, _t(session.world_setup_error), 9.0)
		err_lbl.name = "WorldSetupError"
		err_lbl.add_theme_color_override("font_color", Color(1.0, 0.5, 0.45))
	_section(c, _t("ui.world_setup.title"))
	var slot_row := _row(c)
	var slot := session.world_setup_slot if SaveSchema.is_valid_slot(session.world_setup_slot) else 1
	for i in range(SaveSchema.SLOT_MIN, SaveSchema.SLOT_MAX + 1):
		_button_marked(
			slot_row, _t("ui.app.slot_format", [i]), "setup_slot",
			_on_world_setup_slot.bind(i), slot == i
		)
	var nav := _row(c)
	_button(nav, _t("ui.world_setup.start"), "start", _on_world_setup_start)
	_back_button(nav, "back", session.open_screen.bind("slots"))


func _on_world_setup_mode(mode_id: String) -> void:
	session.world_setup_mode = mode_id
	refresh()


func _on_world_setup_size(size_id: String) -> void:
	session.world_setup_size = size_id
	refresh()


func _on_world_setup_slot(slot: int) -> void:
	session.world_setup_slot = slot
	refresh()


func _on_seed_changed(text: String) -> void:
	if session != null:
		session.world_setup_seed = text


func _on_world_setup_start() -> void:
	var seed_text := _seed_input.text if _seed_input != null else session.world_setup_seed
	var slot := session.world_setup_slot if SaveSchema.is_valid_slot(session.world_setup_slot) else 1
	var result: Dictionary = session.new_world(session.world_setup_mode, session.world_setup_size, seed_text, slot)
	if not bool(result.get("ok", false)):
		refresh()


func _build_recovery() -> void:
	var c := _begin_panel("Recovery", _t("ui.recovery.title"), 0.72, 0.86, 0.78)
	_label(c, _t("ui.recovery.description"), 10.0)
	var slot := session.target_slot if SaveSchema.is_valid_slot(session.target_slot) else 1
	var candidates: Array[int] = []
	if session.save_service != null and session.save_service.has_method("get_recovery_candidates"):
		var raw: Array[int] = session.save_service.get_recovery_candidates(slot)
		for idx: int in raw:
			if idx >= 1:
				candidates.append(idx)
	if candidates.is_empty():
		_label(c, _t("ui.recovery.no_candidates"), 10.0)
	else:
		for idx: int in candidates:
			var roww := _row(c)
			var backup_text := _t("ui.recovery.backup_format", [idx])
			var stamp := _backup_timestamp(slot, idx)
			if stamp > 0:
				backup_text += "  %s" % _t("ui.slots.updated_format", [Time.get_datetime_string_from_unix_time(stamp, true)])
			var lbl := _label(roww, backup_text, 10.0, false)
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_button(roww, _t("ui.slots.restore"), "restore", _on_restore_backup.bind(slot, idx))
		_label(c, _t("ui.recovery.restore_confirm"), 9.0)
	_label(c, _t("ui.recovery.remaining_corrupt"), 9.0)
	var nav := _row(c)
	_back_button(nav, "back", session.open_main_menu)


func _backup_timestamp(slot: int, backup_index: int) -> int:
	if session.save_service == null or not ("repository" in session.save_service):
		return 0
	var repo: Variant = session.save_service.get("repository")
	if repo == null or not repo.has_method("read_manifest_raw"):
		return 0
	var raw: Variant = repo.call("read_manifest_raw", repo.call("candidate_path", slot, backup_index))
	if typeof(raw) == TYPE_DICTIONARY and bool((raw as Dictionary).get("ok", false)):
		var manifest: Variant = (raw as Dictionary).get("manifest", {})
		if typeof(manifest) == TYPE_DICTIONARY:
			return int((manifest as Dictionary).get("updated_at_unix", 0))
	return 0


func _on_restore_backup(slot: int, backup_index: int) -> void:
	var result: Dictionary = session.restore_backup(slot, backup_index)
	if not bool(result.get("ok", false)):
		refresh()


# --- Settings ----------------------------------------------------------------

func _build_settings() -> void:
	var c := _begin_panel("Settings", _t("ui.settings.title"), 0.9, 0.94, 0.78)
	var tabs := _row(c, 4)
	for tab: String in SETTINGS_TABS:
		var selected := session.settings_tab == tab
		var btn := _button_marked(
			tabs, _t("ui.settings.tab_" + tab), "tab_" + tab,
			_on_settings_tab.bind(tab), selected
		)
		btn.set_meta("tab", tab)
	var body := VBoxContainer.new()
	body.name = "SettingsBody"
	body.add_theme_constant_override("separation", 3)
	c.add_child(body)
	match session.settings_tab:
		"video":
			_build_settings_video(body)
		"audio":
			_build_settings_audio(body)
		"controls":
			_build_settings_controls(body)
		"accessibility":
			_build_settings_accessibility(body)
		"language":
			_build_settings_language(body)
		_:
			_build_settings_gameplay(body)
	var nav := _row(c)
	_back_button(nav, "back", session.back)


func _on_settings_tab(tab: String) -> void:
	session.settings_tab = tab
	refresh()


func _build_settings_video(parent: VBoxContainer) -> void:
	_option_row_keys(parent, "ui.settings.window_mode", "display/window_mode", WINDOW_MODES, "ui.settings.window_")
	_option_row(parent, "ui.settings.resolution", "display/resolution", RESOLUTIONS, RESOLUTIONS)
	_toggle_row(parent, "ui.settings.vsync", "display/vsync")
	_option_row_keys(parent, "ui.settings.quality", "display/quality_tier", QUALITY_OPTIONS, "ui.settings.quality_")
	_option_row_keys(parent, "ui.settings.screen_shake", "display/screen_shake", SHAKE_OPTIONS, "ui.settings.screen_shake_")
	_toggle_row(parent, "ui.settings.damage_numbers", "display/damage_numbers")
	_option_row(parent, "ui.settings.ui_scale", "ui/ui_scale", SCALE_OPTIONS, ["80%", "100%", "125%", "150%"])
	_option_row(parent, "ui.settings.touch_button_size", "ui/touch_button_size", TOUCH_SIZE_OPTIONS, ["90%", "100%", "120%", "150%"])
	_option_row(parent, "ui.settings.touch_button_alpha", "ui/touch_button_alpha", TOUCH_ALPHA_OPTIONS, ["40%", "60%", "80%", "100%"])


func _build_settings_audio(parent: VBoxContainer) -> void:
	for row_def: Array in [
		["ui.settings.master_volume", "audio/master_volume"],
		["ui.settings.music_volume", "audio/music_volume"],
		["ui.settings.ambience_volume", "audio/ambience_volume"],
		["ui.settings.sfx_volume", "audio/sfx_volume"],
		["ui.settings.ui_volume", "audio/ui_volume"],
	]:
		_slider_row(parent, String(row_def[0]), String(row_def[1]))
	_toggle_row(parent, "ui.settings.pause_on_background", "audio/pause_on_background")


func _build_settings_controls(parent: VBoxContainer) -> void:
	_option_row_keys(parent, "ui.settings.primary_mode", "controls/primary_mode", PRIMARY_MODE_OPTIONS, "ui.settings.mode_")
	_option_row_keys(parent, "ui.settings.aim_mode", "controls/aim_mode", AIM_MODE_OPTIONS, "ui.settings.aim_")
	_option_row_keys(parent, "ui.settings.touch_handedness", "controls/touch_handedness", HANDEDNESS_OPTIONS, "ui.settings.handedness_")
	if not _pending_rebind.is_empty() and String(_pending_rebind.get("group", "")) == "keyboard":
		_rebind_prompt(parent)
	_section(parent, _t("ui.settings.keybindings"))
	_binding_rows(parent, "keyboard")
	if not _pending_rebind.is_empty() and String(_pending_rebind.get("group", "")) == "controller":
		_rebind_prompt(parent)
	_section(parent, _t("ui.settings.controller_bindings"))
	_binding_rows(parent, "controller")
	var reset_row := _row(parent)
	_button(reset_row, _t("ui.settings.reset_defaults"), "reset_bindings", _on_reset_bindings)
	_button(reset_row, _t("ui.settings.reset_defaults"), "reset_touch", _on_reset_touch_layout)
	_section(parent, _t("ui.settings.touch_layout_editor"))
	_label(parent, _t("ui.settings.touch_edit_hint"), 9.0)
	_build_touch_editor(parent)


func _rebind_prompt(parent: VBoxContainer) -> void:
	var row := _row(parent)
	var group := String(_pending_rebind.get("group", ""))
	var action := String(_pending_rebind.get("action", ""))
	var key := "ui.settings.press_key" if group == "keyboard" else "ui.settings.press_button"
	var lbl := _label(row, "%s (%s)" % [_t(key), _t("ui.action." + action)], 10.0, false)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.name = "RebindPrompt"
	_button(row, _t("ui.app.cancel"), "cancel", _cancel_rebind)


func _binding_rows(parent: VBoxContainer, group: String) -> void:
	var actions: Array = InputBindings.REBINDABLE_KEYBOARD
	for action: String in actions:
		var row := _row(parent, 4)
		var lbl := _label(row, _t("ui.action." + action), 9.0, false)
		lbl.custom_minimum_size = Vector2(110.0, 0.0)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var binding_label := _binding_label(action, group)
		var btn := _button(row, binding_label, "rebind_%s_%s" % [group, action], _start_rebind.bind(action, group))
		btn.set_meta("rebind_action", action)
		btn.set_meta("rebind_group", group)


func _binding_label(action: String, group: String) -> String:
	if session != null and session.input_router != null and session.input_router.bindings != null:
		return session.input_router.bindings.binding_label(action, group)
	return ""


func _start_rebind(action: String, group: String) -> void:
	_pending_rebind = {"action": action, "group": group}
	refresh()


func _cancel_rebind() -> void:
	_pending_rebind = {}
	refresh()


# --- Settings accessibility / language / gameplay ---------------------------

func _build_settings_accessibility(parent: VBoxContainer) -> void:
	_toggle_row(parent, "ui.settings.high_contrast", "accessibility/high_contrast")
	_toggle_row(parent, "ui.settings.colorblind_cues", "accessibility/colorblind_cues")
	_toggle_row(parent, "ui.settings.captions", "accessibility/captions")
	_toggle_row(parent, "ui.settings.vibration", "accessibility/vibration")
	_toggle_row(parent, "ui.settings.flashing_reduction", "accessibility/flashing_reduction")


func _build_settings_language(parent: VBoxContainer) -> void:
	var row := _row(parent)
	var current := "en"
	if loc != null and loc.has_method("get_locale"):
		current = String(loc.get_locale())
	_button_marked(row, _t("ui.settings.language_english"), "lang_en", _on_language.bind("en"), current == "en")
	_button_marked(row, _t("ui.settings.language_thai"), "lang_th", _on_language.bind("th"), current == "th")
	var status := _label(parent, _t("ui.settings.language_applied"), 9.0)
	status.name = "LanguageApplied"


func _on_language(locale: String) -> void:
	if session == null:
		return
	if session.set_setting("language/locale", locale):
		if session.loc != null:
			session.loc.set_locale(locale)
		session.toast("ui.settings.language_applied", "info")
		refresh()


func _build_settings_gameplay(parent: VBoxContainer) -> void:
	_toggle_row(parent, "ui.settings.confirm_delete", "gameplay/confirm_delete")
	_toggle_row(parent, "ui.settings.tutorial_hints", "gameplay/tutorial_hints")
	var row := _row(parent)
	_button(row, _t("ui.settings.tutorial_hints_replay"), "replay_hints", _on_replay_hints)
	_button(row, _t("ui.settings.reset_defaults"), "reset_all", _on_reset_all_settings)


func _on_replay_hints() -> void:
	session.reset_hints()
	session.toast("ui.settings.saved", "info")
	refresh()


func _on_reset_all_settings() -> void:
	for prefix: String in ["display/", "audio/", "ui/", "controls/", "accessibility/", "language/", "gameplay/"]:
		session.reset_setting_prefix(prefix)
	refresh()


func _on_reset_bindings() -> void:
	if session.input_router != null:
		session.input_router.reset_bindings()
		if session.settings != null and session.persist_settings and session.settings.has_method("save_settings"):
			session.settings.save_settings()
		session.toast("ui.settings.binding_reset", "info")
	refresh()


func _on_reset_touch_layout() -> void:
	session.set_setting("controls/touch_layout", {})
	refresh()




# --- Rebinding capture -------------------------------------------------------

func _apply_rebind_result(action: String, group: String, result: Dictionary) -> void:
	if bool(result.get("ok", false)):
		_pending_rebind = {}
		if session.settings != null and session.persist_settings and session.settings.has_method("save_settings"):
			session.settings.save_settings()
		session.toast("ui.settings.binding_saved", "info", [_t("ui.action." + action)])
	else:
		var err := String(result.get("error", ""))
		if err == "conflict":
			var conflict_action := String(result.get("conflict_action", ""))
			var conflict_key := "ui.action." + conflict_action
			var conflict_label := _t(conflict_key) if loc != null and loc.has_key(conflict_key) else conflict_action
			session.toast("ui.settings.binding_conflict", "error", [conflict_label])
		else:
			session.toast("ui.error.unknown", "error")
	refresh()


## Programmatic rebind entry used by tests and the input capture path.
func rebind_keyboard_action(action: String, binding: Variant) -> Dictionary:
	var result: Dictionary = {}
	if session != null and session.input_router != null:
		result = session.input_router.rebind_keyboard(action, binding)
	_apply_rebind_result(action, "keyboard", result)
	return result


func rebind_controller_action(action: String, binding: Variant) -> Dictionary:
	var result: Dictionary = {}
	if session != null and session.input_router != null:
		result = session.input_router.rebind_controller(action, binding)
	_apply_rebind_result(action, "controller", result)
	return result


func _input(event: InputEvent) -> void:
	# Viewport input events arrive in the stretched logical canvas (canvas_items + expand),
	# matching TouchLayout rects; no physical-to-logical conversion is needed here.
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_touch_contacts[touch.index] = touch.position
		else:
			_touch_contacts.erase(touch.index)
		return
	if event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_touch_contacts[drag.index] = drag.position
		return
	if _pending_rebind.is_empty():
		return
	var group := String(_pending_rebind.get("group", ""))
	var action := String(_pending_rebind.get("action", ""))
	if group == "keyboard":
		if event is InputEventKey:
			var key_ev := event as InputEventKey
			if key_ev.pressed and not key_ev.echo:
				var code := int(key_ev.physical_keycode)
				if code <= 0:
					code = int(key_ev.keycode)
				_apply_rebind_result(action, "keyboard", session.input_router.rebind_keyboard(action, {"kind": "key", "code": code}))
		elif event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.pressed:
				_apply_rebind_result(action, "keyboard", session.input_router.rebind_keyboard(action, {"kind": "mouse", "code": int(mb.button_index)}))
	elif group == "controller" and event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			_apply_rebind_result(action, "controller", session.input_router.rebind_controller(action, int(jb.button_index)))


# --- Touch layout editor -----------------------------------------------------

func _touch_options() -> Dictionary:
	if app != null and app.has_method("touch_constraints"):
		return app.touch_constraints()
	var out: Dictionary = {}
	if session != null and session.settings != null:
		out = {
			"handedness": String(session.settings.get_value("controls/touch_handedness")),
			"button_size": float(session.settings.get_value("ui/touch_button_size")),
			"button_alpha": float(session.settings.get_value("ui/touch_button_alpha")),
			"custom_positions": (session.settings.get_value("controls/touch_layout") as Dictionary).duplicate(true),
		}
	return out


func _compute_touch_layout() -> Dictionary:
	return TouchLayout.compute_layout(logical_size, safe_area, _touch_options())


func _build_touch_editor(parent: VBoxContainer) -> void:
	var preview := Control.new()
	preview.name = "TouchLayoutEditor"
	preview.custom_minimum_size = Vector2(300.0, 170.0)
	preview.clip_contents = true
	preview.add_theme_stylebox_override("panel", _flat_style(Color(0.04, 0.06, 0.09, 0.9), _border_color(), 4.0))
	parent.add_child(preview)
	_editor_preview = preview
	var layout := _compute_touch_layout()
	_editor_scale = 300.0 / maxf(1.0, logical_size.x)
	var rects: Dictionary = layout.get("rects", {})
	for name: String in TouchLayout.CONTROL_NAMES:
		if not rects.has(name):
			continue
		var rect: Rect2 = rects[name]
		var btn := Button.new()
		btn.name = "Edit_" + name
		btn.text = _t(String(TOUCH_LABEL_KEYS.get(name, "ui.touch.move")))
		btn.clip_text = true
		btn.position = rect.position * _editor_scale
		btn.size = rect.size * _editor_scale
		btn.custom_minimum_size = btn.size
		btn.set_meta("touch_control", name)
		btn.gui_input.connect(_on_touch_editor_input.bind(name))
		var tex := _texture(String(TOUCH_ICON_IDS.get(name, "")))
		if tex != null:
			btn.icon = tex
			btn.expand_icon = true
		preview.add_child(btn)


func _on_touch_editor_input(event: InputEvent, control_name: String) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_touch_drag_control = control_name
				_editor_drag_to(control_name, mb.position)
			else:
				_touch_drag_control = ""
				_commit_touch_layout()
	elif event is InputEventMouseMotion and _touch_drag_control == control_name:
		_editor_drag_to(control_name, (event as InputEventMouseMotion).position)


func _editor_drag_to(control_name: String, local_pos: Vector2) -> void:
	if _editor_preview == null or _editor_scale <= 0.0:
		return
	var node := _editor_preview.get_node_or_null("Edit_" + control_name) as Button
	if node == null:
		return
	var preview_pos := node.position + local_pos
	var logical_pos := preview_pos / _editor_scale
	var bounds: Rect2 = last_editor_bounds()
	var norm := Vector2(
		clampf((logical_pos.x - bounds.position.x) / maxf(1.0, bounds.size.x), 0.0, 1.0),
		clampf((logical_pos.y - bounds.position.y) / maxf(1.0, bounds.size.y), 0.0, 1.0)
	)
	_set_touch_position_silent(control_name, norm)
	var rect: Rect2 = TouchLayout.compute_layout(logical_size, safe_area, _touch_options())["rects"][control_name]
	node.position = rect.position * _editor_scale
	node.size = rect.size * _editor_scale


func last_editor_bounds() -> Rect2:
	return TouchLayout.compute_layout(logical_size, safe_area, _touch_options()).get("bounds", Rect2(Vector2.ZERO, logical_size))


func _set_touch_position_silent(control_name: String, norm: Vector2) -> void:
	if session == null or session.settings == null:
		return
	var current: Dictionary = (session.settings.get_value("controls/touch_layout") as Dictionary).duplicate(true)
	current[control_name] = Vector2(clampf(norm.x, 0.0, 1.0), clampf(norm.y, 0.0, 1.0))
	session.settings.set_value("controls/touch_layout", current)


func _commit_touch_layout() -> void:
	if session != null and session.settings != null:
		if session.persist_settings and session.settings.has_method("save_settings"):
			session.settings.save_settings()
		_apply_live_setting("controls/touch_layout", session.settings.get_value("controls/touch_layout"))


func _apply_live_setting(key: String, value: Variant) -> void:
	if app != null and not session._settings_is_autoload() and app.has_method("apply_setting"):
		app.apply_setting(key, value)


## Moves a touch control to a normalized center (tests/editor); persists and refreshes.
func set_touch_position(control_name: String, norm: Vector2) -> void:
	_set_touch_position_silent(control_name, norm)
	_commit_touch_layout()
	refresh()


# --- HUD ---------------------------------------------------------------------

func _is_touch_device() -> bool:
	return app != null and app.has_method("current_device") and String(app.current_device()) == "touch"


func _show_touch_overlay() -> bool:
	return _is_touch_device() and session.current_screen in ["hud", "tutorial_hint"]


func _hud_rects() -> Dictionary:
	last_touch_layout = _compute_touch_layout() if _show_touch_overlay() else {}
	var layout := UiLayout.hud_layout(logical_size, safe_area, _ui_scale(), last_touch_layout)
	last_hud_layout = layout
	return layout


func _place(node: Control, rect: Rect2, name: String = "") -> void:
	if not name.is_empty():
		node.name = name
	node.position = rect.position
	node.size = rect.size
	node.custom_minimum_size = Vector2(minf(rect.size.x, 160.0), 0.0)
	if node.get_parent() != screen_root:
		if node.get_parent() != null:
			node.get_parent().remove_child(node)
		screen_root.add_child(node)


func _build_hud() -> void:
	var layout := _hud_rects()
	var rects: Dictionary = layout["rects"]
	# Top-left stats cluster.
	var stats := VBoxContainer.new()
	stats.name = "HudStats"
	stats.add_theme_constant_override("separation", 2)
	_place(stats, rects["stats"])
	var prog := session.progression
	var lvl := _row(stats, 4)
	if prog != null:
		_label(lvl, _t("ui.hud.level", [prog.level]), 9.0, false).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var hp_bar := _bar(stats, "HP", "ui.hud.hp", float(prog.current_hp), float(maxi(1, prog.max_hp())))
		var st_bar := _bar(stats, "Stamina", "ui.hud.stamina", prog.current_stamina, float(maxi(1, prog.max_stamina())))
		var mp_bar := _bar(stats, "Mana", "ui.hud.mana", prog.current_mana, float(maxi(1, prog.max_mana())))
		hp_bar.name = "HpBar"
		st_bar.name = "StaminaBar"
		mp_bar.name = "ManaBar"
		if session.mode == "creative":
			_label(stats, _t("ui.hud.creative_badge"), 8.0, false).name = "CreativeBadge"
	var statuses := VBoxContainer.new()
	statuses.name = "HudStatuses"
	statuses.add_theme_constant_override("separation", 1)
	_place(statuses, rects["statuses"])
	_label(statuses, _t("ui.hud.status_effects"), 8.0, false)
	if session.active_statuses.is_empty():
		_label(statuses, _t("ui.app.none"), 8.0, false)
	else:
		for entry: Variant in session.active_statuses:
			_label(statuses, _status_text(entry), 8.0, false)
	_label(statuses, _t("ui.hud.meal_buff"), 8.0, false)

	# Boss bar.
	if not session.active_boss.is_empty():
		var boss := VBoxContainer.new()
		boss.name = "HudBossBar"
		_label(boss, _boss_name(), 9.0, false)
		var max_hp := maxf(1.0, float(session.active_boss.get("max_hp", 1.0)))
		_bar(boss, "BossHP", "", float(session.active_boss.get("hp", max_hp)), max_hp)
		if session.active_boss.has("phase") or session.active_boss.has("max_phase"):
			_label(boss, _t("ui.hud.boss_phase_format", [
				int(session.active_boss.get("phase", 1)), int(session.active_boss.get("max_phase", 1))
			]), 8.0, false)
		_place(boss, rects["boss_bar"])

	# Quest tracker top-right.
	var quest := VBoxContainer.new()
	quest.name = "HudQuestTracker"
	quest.add_theme_constant_override("separation", 1)
	_label(quest, _t("ui.hud.quest_tracker"), 8.0, false)
	_label(quest, _tracked_quest_text(), 8.0, true)
	_place(quest, rects["quest_tracker"])

	# Hotbar bottom-center.
	var hotbar := HBoxContainer.new()
	hotbar.name = "HudHotbar"
	hotbar.add_theme_constant_override("separation", int(layout["slot_gap"]))
	_place(hotbar, rects["hotbar"])
	var slot_px := float(layout["slot_px"])
	for i in InventoryContainer.HOTBAR_SLOTS:
		var entry: Variant = session.hotbar_item(i)
		var btn := _make_item_slot(entry, i, session.selected_hotbar == i, slot_px, "hotbar_%d" % i)
		btn.pressed.connect(_on_hotbar_pressed.bind(i))
		hotbar.add_child(btn)

	# Captions, toast, interaction prompt.
	var caption_text := " / ".join(session.audio.visible_captions()) if session.audio != null and session.audio.has_method("visible_captions") else ""
	if not caption_text.is_empty():
		var cap := _label(screen_root, caption_text, 9.0, true)
		cap.name = "HudCaptions"
		_place(cap, rects["captions"])
	if not session.toast_text.is_empty():
		var toast := _label(screen_root, session.toast_text, 9.0, true)
		toast.name = "HudToast"
		_place(toast, rects["toast"])
	if not session.interaction_prompt_key.is_empty():
		var prompt := _label(screen_root, _interaction_prompt_text(), 9.0, false)
		prompt.name = "HudInteractionPrompt"
		_place(prompt, rects["interaction_prompt"])

	# Save indicator + persistent save failure banner.
	var save_row := _row(screen_root, 4)
	save_row.name = "HudSaveRow"
	_place(save_row, Rect2(rects["stats"].position.x, (rects["statuses"] as Rect2).end.y + 2.0, minf(220.0, logical_size.x - 16.0), 18.0))
	var save_key := "ui.hud.save_ok"
	if session.save_status == "saving":
		save_key = "ui.app.saving"
	elif session.save_error_visible or session.save_status == "error":
		save_key = "ui.hud.save_error"
	var save_lbl := _label(save_row, _t(save_key), 8.0, false)
	save_lbl.name = "HudSaveStatus"
	save_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if session.save_error_visible:
		var err_panel := VBoxContainer.new()
		err_panel.name = "SaveErrorPanel"
		_place(err_panel, UiLayout.screen_panel(logical_size, safe_area, 0.5, 0.3))
		_label(err_panel, _t("ui.app.save_failed"), 12.0, false)
		_label(err_panel, _t("ui.app.save_failed_detail"), 9.0)
		for line: String in session.save_detail.split("\n"):
			if not line.is_empty():
				_label(err_panel, line, 9.0)
		_button(err_panel, _t("ui.app.ok"), "ack_save_error", session.acknowledge_save_error)
	# Touch system buttons fall back to HUD buttons on non-touch devices when hidden.
	if not _show_touch_overlay():
		var sys := _row(screen_root, 4)
		sys.name = "HudSystemButtons"
		var inner: Rect2 = layout["inner"]
		var quest_rect: Rect2 = rects["quest_tracker"]
		var sys_w := minf(162.0, inner.size.x)
		var sys_x := clampf(quest_rect.end.x - sys_w, inner.position.x, inner.end.x - sys_w)
		var sys_y := minf(quest_rect.end.y + 4.0, inner.end.y - 22.0)
		_place(sys, Rect2(sys_x, sys_y, sys_w, 22.0))
		_button(sys, _t("ui.hud.inventory_open"), "inventory", _open_inventory_from_hud)
		_button(sys, _t("ui.hud.map_open"), "map", session.open_screen.bind("quest_map"))
		_button(sys, _t("ui.hud.pause_open"), "pause", session.open_screen.bind("pause"))


func _bar(parent: Node, label_name: String, label_key: String, value: float, max_value: float) -> ProgressBar:
	var row := _row(parent, 3)
	row.name = label_name + "Row"
	if not label_key.is_empty():
		var lbl := _label(row, _t(label_key), 8.0, false)
		lbl.custom_minimum_size = Vector2(54.0, 0.0)
	var bar := ProgressBar.new()
	bar.name = label_name + "Progress"
	bar.min_value = 0.0
	bar.max_value = maxf(1.0, max_value)
	bar.value = clampf(value, 0.0, bar.max_value)
	bar.show_percentage = false
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.custom_minimum_size = Vector2(70.0, 10.0)
	row.add_child(bar)
	var val := _label(row, "%d/%d" % [roundi(value), roundi(max_value)], 8.0, false)
	val.custom_minimum_size = Vector2(54.0, 0.0)
	val.autowrap_mode = TextServer.AUTOWRAP_OFF
	return bar


func _status_text(entry: Variant) -> String:
	var status_id := ""
	var remaining := 0.0
	if typeof(entry) == TYPE_DICTIONARY:
		status_id = String((entry as Dictionary).get("id", ""))
		remaining = float((entry as Dictionary).get("remaining_sec", (entry as Dictionary).get("remaining", 0.0)))
	else:
		status_id = String(entry)
	if not status_id.begins_with("status."):
		status_id = "status." + status_id
	var sid := StringName(status_id)
	var name_text := String(sid)
	if session.db != null and session.db.statuses.has(sid):
		var def := session.db.statuses[sid] as StatusEffectDef
		if def != null:
			name_text = _t(def.name_key)
	if remaining > 0.0:
		return _t("ui.hud.status_time_format", [name_text, remaining])
	return name_text


func _boss_name() -> String:
	var boss_id := String(session.active_boss.get("id", ""))
	if boss_id.is_empty():
		return String(session.active_boss.get("name", _t("ui.app.unknown")))
	var bn := StringName(boss_id)
	if session.db != null and session.db.bosses.has(bn):
		var def: Variant = session.db.bosses[bn]
		if def != null and "name_key" in def:
			return _t(String(def.name_key))
	return boss_id


func _tracked_quest_text() -> String:
	if session.quest_log == null or session.db == null or session.tracked_quest_id.is_empty():
		return _t("ui.hud.quest_none")
	var qid := session.tracked_quest_id
	if not session.db.quests.has(qid):
		return _t("ui.hud.quest_none")
	var qdef := session.db.quests[qid] as QuestDef
	var text := _t(qdef.title_key)
	if qdef.objectives.size() > 0:
		var prog := session.objective_progress(qid, 0)
		text += "  %s" % _t("ui.quest.objective_format", [int(prog.get("have", 0)), int(prog.get("need", 1))])
	return text


func _interaction_prompt_text() -> String:
	var key := session.interaction_prompt_key
	if loc != null and loc.has_key(key):
		return _t(key)
	return key


func _on_hotbar_pressed(index: int) -> void:
	session.select_hotbar(index)


func _open_inventory_from_hud() -> void:
	session.open_screen("inventory")


func _make_item_slot(entry: Variant, index: int, selected: bool, slot_px: float, action: String) -> Button:
	var btn := Button.new()
	btn.name = "Slot_%d" % index
	btn.custom_minimum_size = Vector2(slot_px, slot_px)
	btn.size = Vector2(slot_px, slot_px)
	btn.clip_text = true
	btn.add_theme_stylebox_override("normal", _slot_style(selected))
	btn.set_meta("slot_index", index)
	btn.set_meta("action", action)
	if typeof(entry) == TYPE_DICTIONARY:
		var stack: Dictionary = entry
		var iid := StringName(String(stack.get("id", "")))
		var count := int(stack.get("count", 0))
		var idef: ItemDef = null
		if session.db != null:
			idef = session.db.items.get(iid) as ItemDef
		if idef != null:
			var tex := _texture(String(idef.icon_ref))
			if tex != null:
				btn.icon = tex
				btn.expand_icon = true
				btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			btn.tooltip_text = _t(idef.name_key)
			btn.text = _t("ui.app.item_count_format", [count]) if count > 1 else ""
			btn.set_meta("item_id", String(iid))
		else:
			btn.text = String(iid)
		btn.set_meta("item_count", count)
	btn.pressed.connect(_on_slot_button_pressed.bind(action, index))
	return btn


func _on_slot_button_pressed(action: String, index: int) -> void:
	if action == "hotbar":
		session.select_hotbar(index)
	elif action.begins_with("hotbar_"):
		session.select_hotbar(index)
	elif action == "inventory":
		_on_inventory_slot_pressed(index)
	elif action == "chest":
		_on_chest_slot_pressed(index)
	elif action == "equipment":
		_on_equipment_slot_pressed(index)


# --- Pause -------------------------------------------------------------------

func _build_pause() -> void:
	var c := _begin_panel("Pause", _t("ui.pause.title"), 0.62, 0.86, 0.72)
	_button(c, _t("ui.pause.resume"), "resume", _on_pause_resume)
	var save_btn := _button(c, _t("ui.pause.save"), "save", _on_pause_save)
	save_btn.disabled = session.save_status == "saving" or (session.save_service != null and session.save_service.has_method("is_saving") and bool(session.save_service.is_saving(session.target_slot)))
	if session.save_status == "saving":
		_label(c, _t("ui.pause.save_in_progress"), 9.0)
	_button(c, _t("ui.pause.settings"), "settings", session.open_settings.bind(""))
	_button(c, _t("ui.help.title"), "help", session.open_screen.bind("help"))
	_button(c, _t("ui.pause.save_quit"), "save_quit", session.request_save_quit)
	_label(c, _save_status_text(), 9.0).name = "SaveStatus"
	if session.pending_save_quit:
		var confirm := VBoxContainer.new()
		confirm.name = "SaveQuitConfirm"
		c.add_child(confirm)
		_label(confirm, _t("ui.pause.save_quit_confirm"), 10.0)
		var row := _row(confirm)
		_button(row, _t("ui.app.confirm"), "confirm", _on_save_quit_confirm)
		_button(row, _t("ui.app.cancel"), "cancel", session.cancel_save_quit)
	if session.save_error_visible or session.save_status == "error":
		var err_box := VBoxContainer.new()
		err_box.name = "SaveErrorPanel"
		c.add_child(err_box)
		_label(err_box, _t("ui.app.save_failed"), 11.0)
		_label(err_box, _t("ui.app.save_failed_detail"), 9.0)
		_button(err_box, _t("ui.app.ok"), "ack_save_error", session.acknowledge_save_error)
	_back_button(c, "back", session.back)


func _save_status_text() -> String:
	if session.save_status == "saving":
		return _t("ui.app.saving")
	if session.save_status == "error":
		return _t("ui.app.save_failed")
	if session.save_status == "ok":
		return _t("ui.app.saved")
	return ""


func _on_pause_resume() -> void:
	session.open_screen("hud")


func _on_pause_save() -> void:
	session.save_game()
	refresh()


func _on_save_quit_confirm() -> void:
	var result: Dictionary = session.save_and_quit_to_menu()
	if not bool(result.get("ok", false)):
		refresh()


# --- Inventory / equipment / crafting / chest / housing ---------------------

func _build_inventory() -> void:
	var c := _begin_panel("Inventory", _t("ui.inventory.title"), 0.93, 0.95, 0.72)
	var top := _row(c, 4)
	var tab_inv := _button_marked(
		top, _t("ui.inventory.tab_inventory"), "inv_tab", _on_inventory_tab.bind("inventory"), session.inventory_tab == "inventory" or session.inventory_tab == "chest"
	)
	tab_inv.set_meta("tab", "inventory")
	_button_marked(top, _t("ui.inventory.tab_crafting"), "craft_tab", _on_inventory_tab.bind("crafting"), session.inventory_tab == "crafting")
	_spacer(top)
	_label(top, _t("ui.inventory.title"), 9.0, false)
	if session.inventory_tab == "crafting":
		_build_crafting(c)
	else:
		_build_inventory_grid(c)
	_build_housing_panel(c)
	var nav := _row(c)
	_button(nav, _t("ui.app.close"), "close", _close_inventory)
	_back_button(nav, "back", session.back)


func _on_inventory_tab(tab: String) -> void:
	session.inventory_tab = tab
	refresh()


func _close_inventory() -> void:
	if session.chest != null:
		session.close_chest()
	session.open_screen("hud")


func _build_inventory_grid(parent: VBoxContainer) -> void:
	var layout := _hud_rects()
	var slot_px := maxf(18.0, minf(24.0 * float(layout["scale"]), 28.0))
	var cols := _row(parent, 10)
	cols.name = "InventoryColumns"
	var inv_box := VBoxContainer.new()
	inv_box.name = "BackpackSection"
	cols.add_child(inv_box)
	_label(inv_box, _t("ui.inventory.backpack"), 10.0, false)
	var grid := GridContainer.new()
	grid.name = "InventoryGrid"
	grid.columns = 10
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	inv_box.add_child(grid)
	for i in InventoryContainer.PLAYER_SLOTS:
		var entry: Variant = session.inventory.get_slot(i) if session.inventory != null else null
		var selected := session.selected_inventory_slot == i
		var btn := _make_item_slot(entry, i, selected, slot_px, "inventory")
		if i < InventoryContainer.HOTBAR_SLOTS:
			btn.set_meta("hotbar", true)
			btn.set_meta("hotbar_number", i + 1)
			var slot_word := _t("ui.app.slot_format", [i + 1])
			var tip := "%s %s" % [_t("ui.inventory.hotbar"), slot_word]
			if typeof(entry) == TYPE_DICTIONARY:
				tip += " - %s" % _slot_item_name(StringName(String((entry as Dictionary).get("id", ""))))
			btn.tooltip_text = tip
		grid.add_child(btn)
	var actions := _row(inv_box, 4)
	actions.name = "InventoryActions"
	var sel := session.selected_inventory_slot
	var can_act := sel >= 0 and session.inventory != null and typeof(session.inventory.get_slot(sel)) == TYPE_DICTIONARY
	_button(actions, _t("ui.inventory.equip"), "equip", _on_inventory_equip.bind(sel), not can_act)
	_button(actions, _t("ui.inventory.quick_move"), "quick_move", _on_inventory_quick_move.bind(sel), not (can_act and session.chest != null))
	_button(actions, _t("ui.inventory.split"), "split", _on_inventory_split.bind(sel), not can_act)
	_button(actions, _t("ui.inventory.drop"), "drop", _on_inventory_drop.bind(sel), not can_act)
	if session.chest != null:
		var chest_box := VBoxContainer.new()
		chest_box.name = "ChestSection"
		cols.add_child(chest_box)
		_label(chest_box, _t("ui.inventory.chest"), 10.0, false)
		var chest_grid := GridContainer.new()
		chest_grid.name = "ChestGrid"
		chest_grid.columns = 5
		chest_grid.add_theme_constant_override("h_separation", 2)
		chest_grid.add_theme_constant_override("v_separation", 2)
		chest_box.add_child(chest_grid)
		for i in session.chest.slot_count:
			var entry: Variant = session.chest.get_slot(i)
			var btn := _make_item_slot(entry, i, session.selected_chest_slot == i, slot_px, "chest")
			chest_grid.add_child(btn)
		_button(chest_box, _t("ui.inventory.quick_move"), "chest_quick", _on_chest_quick_move.bind(session.selected_chest_slot), typeof(session.chest.get_slot(session.selected_chest_slot)) != TYPE_DICTIONARY if session.selected_chest_slot >= 0 else true)
		_button(chest_box, _t("ui.app.close"), "close_chest", session.close_chest)
	var equip_box := VBoxContainer.new()
	equip_box.name = "EquipmentSection"
	cols.add_child(equip_box)
	_label(equip_box, _t("ui.inventory.equipment"), 10.0, false)
	for si in EquipmentState.SLOT_ORDER.size():
		var slot_name: String = EquipmentState.SLOT_ORDER[si]
		var iid := session.equipment.get_equipped(slot_name) if session.equipment != null else &""
		var text := _slot_item_name(iid) if not iid.is_empty() else _t("ui.inventory.empty_slot")
		var ebtn := _button(
			equip_box,
			"%s: %s" % [_t("ui.app.slot_format", [si + 1]), text],
			"unequip", _on_equipment_unequip.bind(slot_name), iid.is_empty()
		)
		ebtn.set_meta("equip_slot", slot_name)
		ebtn.set_meta("item_id", String(iid))
	_section(equip_box, _t("ui.inventory.stats"))
	var stats: Dictionary = session.equipment_stats()
	_label(equip_box, _t("ui.inventory.stat_defense", [int(stats.get("defense", 0))]), 9.0, false)
	_label(equip_box, _t("ui.inventory.stat_knockback_resist", [roundi(float(stats.get("knockback_resist_pct", 0.0)) * 100.0)]), 9.0, false)
	_label(equip_box, _t("ui.inventory.stat_move_speed", [roundi(float(stats.get("move_speed_pct", 0.0)) * 100.0)]), 9.0, false)
	_label(equip_box, _t("ui.inventory.stat_regen", [float(stats.get("health_regen_per_sec", 0.0))]), 9.0, false)
	if session.progression != null:
		_label(equip_box, _t("ui.app.lumen_format", [session.progression.lumen]), 9.0, false)
		_label(equip_box, _t("ui.app.xp_format", [session.progression.xp, PlayerProgression.xp_to_next(session.progression.level)]), 9.0, false)


func _slot_item_name(item_id: StringName) -> String:
	if session.db != null:
		var idef := session.db.items.get(item_id) as ItemDef
		if idef != null:
			return _t(idef.name_key)
	return String(item_id)


func _on_inventory_slot_pressed(index: int) -> void:
	if session == null or session.inventory == null:
		return
	if session.selected_inventory_slot < 0:
		session.inventory_select_slot(index)
	elif session.selected_inventory_slot == index:
		session.selected_inventory_slot = -1
		session.state_changed.emit()
	else:
		var from_index := session.selected_inventory_slot
		var ok: bool = session.inventory_move(from_index, index)
		if ok:
			session.selected_inventory_slot = index
		else:
			session.inventory_select_slot(index)
	refresh()


func _on_chest_slot_pressed(index: int) -> void:
	if session == null or session.chest == null:
		return
	if session.selected_chest_slot < 0:
		session.selected_chest_slot = index
	elif session.selected_chest_slot == index:
		session.selected_chest_slot = -1
	else:
		var ok: bool = session.chest.move_slot(session.selected_chest_slot, index, session.db.items)
		if not ok:
			session.selected_chest_slot = index
		session.state_changed.emit()
	refresh()


func _on_equipment_slot_pressed(index: int) -> void:
	if index >= 0 and index < EquipmentState.SLOT_ORDER.size():
		_on_equipment_unequip(EquipmentState.SLOT_ORDER[index])


func _on_inventory_equip(index: int) -> void:
	if index < 0:
		session.toast("ui.inventory.empty_slot", "error")
		return
	var result: Dictionary = session.equip_inventory_slot(index)
	if not bool(result.get("ok", false)):
		session.toast("ui.error.unknown" if String(result.get("error", "")) == "missing_inventory" else "ui.inventory.empty_slot", "error")
	refresh()


func _on_inventory_quick_move(index: int) -> void:
	if index < 0 or session.chest == null:
		return
	if not session.inventory_quick_move(index):
		session.toast("ui.inventory.chest_full" if session.inventory != null else "ui.error.inventory_full", "error")
	refresh()


func _on_chest_quick_move(index: int) -> void:
	if index < 0 or session.chest == null:
		return
	if not session.chest_quick_move(index):
		session.toast("ui.error.inventory_full", "error")
	refresh()


func _on_inventory_split(index: int) -> void:
	if index < 0 or session.inventory == null:
		return
	var entry: Variant = session.inventory.get_slot(index)
	if typeof(entry) != TYPE_DICTIONARY:
		return
	var count := int((entry as Dictionary).get("count", 1))
	if count <= 1:
		session.toast("ui.inventory.empty_slot", "info")
		return
	if not session.inventory_split(index, count / 2):
		session.toast("ui.error.inventory_full", "error")
	refresh()


func _on_inventory_drop(index: int) -> void:
	if index < 0:
		return
	var dropped: Dictionary = session.inventory_drop(index)
	if not bool(dropped.get("ok", false)):
		session.toast("ui.inventory.empty_slot", "error")
	refresh()


func _on_equipment_unequip(slot_name: String) -> void:
	var result: Dictionary = session.unequip_slot(slot_name)
	if not bool(result.get("ok", false)):
		var key := "ui.error.unknown"
		match String(result.get("error", "")):
			"inventory_full":
				key = "ui.error.inventory_full"
			"empty_slot":
				key = "ui.inventory.empty_slot"
			"unknown_slot":
				key = "ui.inventory.unknown_slot"
			"missing_inventory":
				key = "ui.inventory.missing_inventory"
		session.toast(key, "error")
	refresh()


func _build_housing_panel(parent: VBoxContainer) -> void:
	var check: Dictionary = session.housing_check()
	var row := _row(parent, 4)
	_label(row, _t("ui.inventory.housing_checklist"), 9.0, false).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if bool(check.get("valid", false)):
		_label(row, _t("ui.housing.valid_rooms"), 9.0, false)
	else:
		var reason := String(check.get("reason", ""))
		_label(row, _t(session.housing_reason_key(reason)), 9.0, false)


# --- Crafting ----------------------------------------------------------------

func _station_display_name(station_id: StringName) -> String:
	if session != null and session.db != null:
		for tid: Variant in session.db.tiles:
			var tdef := session.db.tiles[tid] as TileDef
			if tdef != null and tdef.station_id == station_id and not tdef.name_key.is_empty():
				return _t(tdef.name_key)
	return String(station_id).trim_prefix("station.")


func _build_crafting(parent: VBoxContainer) -> void:
	var filter := _row(parent, 4)
	filter.name = "RecipeFilters"
	for category: String in RECIPE_CATEGORIES:
		var key := "ui.inventory.recipe_category_all" if category == "all" else ("ui.recipe_category." + category)
		_button_marked(
			filter, _t(key), "cat_" + category, _on_recipe_category.bind(category),
			session.recipe_category == category
		)
	_button_marked(
		filter, _t("ui.inventory.recipe_craftable_only"), "craftable_only",
		_on_craftable_only, session.craftable_only
	)
	var stations: Array[StringName] = session.crafting_stations()
	var station_names: Array[String] = []
	for sid: StringName in stations:
		station_names.append(_station_display_name(sid))
	_label(parent, _t("ui.inventory.station_nearby", [", ".join(station_names)]), 9.0)
	var list := VBoxContainer.new()
	list.name = "RecipeList"
	list.add_theme_constant_override("separation", 4)
	parent.add_child(list)
	var entries: Array[Dictionary] = session.crafting_entries()
	if entries.is_empty():
		_label(list, _t("ui.app.none"), 9.0)
		return
	for entry: Dictionary in entries:
		var recipe: RecipeDef = entry["recipe"]
		var craftable := bool(entry["craftable"])
		var card := VBoxContainer.new()
		card.name = "RecipeCard_" + String(recipe.id).replace(".", "_")
		card.add_theme_constant_override("separation", 1)
		list.add_child(card)
		var row := _row(card, 4)
		var name_lbl := _label(row, _t(recipe.name_key), 9.0, false)
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var craft_btn := _button(row, _t("ui.inventory.craft_button"), "craft", _on_craft_recipe.bind(recipe.id), not craftable)
		craft_btn.set_meta("recipe_id", String(recipe.id))
		var output_names: Array[String] = []
		for out_entry: Dictionary in recipe.outputs:
			output_names.append("%s %s" % [
				_slot_item_name(StringName(str(out_entry.get("item_id", "")))),
				_t("ui.app.item_count_format", [int(out_entry.get("count", 1))]),
			])
		var head_text := "-> %s" % ", ".join(output_names)
		if not recipe.station_id.is_empty():
			head_text += "  |  %s" % _t("ui.inventory.station_required", [_station_display_name(recipe.station_id)])
		_label(card, head_text, 8.0, true)
		var need_texts: Array[String] = []
		for in_entry: Dictionary in recipe.inputs:
			var iid := StringName(str(in_entry.get("item_id", "")))
			var need := int(in_entry.get("count", 1))
			var have := session.inventory.count_item(iid) if session.inventory != null else 0
			need_texts.append("%s %s" % [
				_slot_item_name(iid),
				_t("ui.quest.objective_format", [have, need]),
			])
		if not need_texts.is_empty():
			_label(card, " + ".join(need_texts), 8.0, true)
		var status_lbl := _label(card, _craft_status_text(entry), 8.0, true)
		status_lbl.name = "RecipeStatus"
		status_lbl.add_theme_color_override("font_color", Color(0.6, 0.95, 0.6) if craftable else Color(1.0, 0.72, 0.55))
	var count_row := _row(parent, 4)
	count_row.name = "CraftCountRow"
	_label(count_row, _t("ui.inventory.craft_count"), 9.0, false)
	_button(count_row, "-", "count_minus", _on_craft_count_delta.bind(-1))
	var count_lbl := _label(count_row, "%d" % _craft_count, 9.0, false)
	count_lbl.autowrap_mode = TextServer.AUTOWRAP_OFF
	_button(count_row, "+", "count_plus", _on_craft_count_delta.bind(1))


func _craft_status_text(entry: Dictionary) -> String:
	var recipe: RecipeDef = entry["recipe"]
	var check: CraftCheck = entry["check"]
	var parts: Array[String] = []
	if not bool(entry.get("station_ok", true)):
		parts.append(_t("ui.inventory.station_missing", [_station_display_name(recipe.station_id)]))
	if not check.ok:
		match check.error:
			"missing_station":
				parts.append(_t("ui.error.no_station"))
			"missing_ingredients":
				parts.append(_t("ui.inventory.missing_ingredients"))
			"inventory_full":
				parts.append(_t("ui.inventory.output_full"))
			"missing_flag":
				parts.append(_t("ui.inventory.missing_flag"))
			"unknown_recipe":
				parts.append(_t("ui.inventory.unknown_recipe"))
			_:
				parts.append(_t("ui.error.unknown"))
	elif parts.is_empty():
		parts.append(_t("ui.app.ok"))
	return " | ".join(parts)


func _on_recipe_category(category: String) -> void:
	session.recipe_category = category
	_selected_recipe = &""
	refresh()


func _on_craftable_only() -> void:
	session.craftable_only = not session.craftable_only
	refresh()


func _on_craft_count_delta(delta: int) -> void:
	_craft_count = clampi(_craft_count + delta, 1, 99)
	refresh()


func _on_craft_recipe(recipe_id: StringName) -> void:
	session.craft_recipe(recipe_id, _craft_count)
	refresh()


# --- Trade -------------------------------------------------------------------

func _build_trade() -> void:
	var c := _begin_panel("Trade", _t("ui.trade.title"), 0.86, 0.92, 0.75)
	var npc := session.current_npc()
	if npc == null or npc.def == null:
		_label(c, _t("ui.error.unknown"), 10.0)
		_back_button(c, "back", session.back)
		return
	var head := _row(c, 6)
	_label(head, _t(npc.def.name_key), 12.0, false).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(head, _t("ui.npc.role_" + npc.def.role), 9.0, false)
	_label(c, _t("ui.trade.daily_restock"), 9.0)
	if not npc.recruited:
		_label(c, _t("ui.npc.recruit"), 9.0)
		_button(c, _t("ui.npc.recruit"), "recruit", session.recruit_current_npc)
		_back_button(c, "back", session.back)
		return
	var tabs := _row(c, 4)
	_button_marked(tabs, _t("ui.trade.buy_tab"), "trade_buy", _on_trade_tab.bind("buy"), _trade_kind == "buy")
	_button_marked(tabs, _t("ui.trade.sell_tab"), "trade_sell", _on_trade_tab.bind("sell"), _trade_kind == "sell")
	if _trade_kind == "buy":
		_build_trade_buy(c, npc)
	else:
		_build_trade_sell(c, npc)
	if not _pending_trade.is_empty():
		var confirm := _row(c, 4)
		confirm.name = "TradeConfirm"
		_label(confirm, String(_pending_trade.get("summary", "")), 10.0, false).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_button(confirm, _t("ui.trade.confirm"), "confirm_trade", _on_trade_confirm)
		_button(confirm, _t("ui.app.cancel"), "cancel_trade", _on_trade_cancel)
	_back_button(c, "back", session.back)


func _on_trade_tab(tab: String) -> void:
	_trade_kind = tab
	_pending_trade = {}
	refresh()


func _build_trade_buy(parent: VBoxContainer, npc: NpcRuntime) -> void:
	var entries: Array[Dictionary] = session.npc_trade_entries()
	if entries.is_empty():
		_label(parent, _t("ui.quest.none"), 9.0)
		return
	for entry: Dictionary in entries:
		var item_id: StringName = entry["item_id"]
		var idef: ItemDef = entry["item"]
		var row := _row(parent, 4)
		var lbl := _label(row, "%s - %s  %s" % [
			_t(idef.name_key),
			_t("ui.trade.price_format", [int(entry["buy_price"])]),
			_t("ui.trade.stock_format", [int(entry["stock"])]),
		], 9.0, false)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var stock := int(entry["stock"])
		_button(
			row, _t("ui.trade.buy"), "buy", _on_trade_select_buy.bind(item_id),
			stock <= 0 or int(entry["buy_price"]) <= 0
		)


func _build_trade_sell(parent: VBoxContainer, npc: NpcRuntime) -> void:
	var entries: Array[Dictionary] = session.npc_sell_entries()
	if entries.is_empty():
		_label(parent, _t("ui.quest.none"), 9.0)
		return
	for entry: Dictionary in entries:
		var item_id: StringName = entry["item_id"]
		var idef: ItemDef = entry["item"]
		var price := int(entry["sell_price"])
		var row := _row(parent, 4)
		var lbl := _label(row, "%s x%d - %s" % [
			_t(idef.name_key), int(entry["count"]),
			_t("ui.trade.sell_each_format", [price]),
		], 9.0, false)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not bool(entry.get("sellable", false)) or price <= 0:
			_label(row, _t("ui.trade.unsellable"), 8.0, false)
		else:
			_button(row, _t("ui.trade.sell"), "sell", _on_trade_select_sell.bind(item_id), false)


func _on_trade_select_buy(item_id: StringName) -> void:
	if session.db == null:
		return
	var idef := session.db.items.get(item_id) as ItemDef
	if idef == null:
		return
	var buy_price := 0
	for entry: Dictionary in session.npc_trade_entries():
		if entry["item_id"] == item_id:
			buy_price = int(entry["buy_price"])
			break
	_pending_trade = {
		"kind": "buy", "item_id": item_id,
		"summary": "%s  %s" % [_t("ui.trade.buy"), _t("ui.trade.price_format", [buy_price])],
	}
	refresh()


func _on_trade_select_sell(item_id: StringName) -> void:
	if session.db == null:
		return
	var idef := session.db.items.get(item_id) as ItemDef
	if idef == null:
		return
	var sell_price := 0
	for entry: Dictionary in session.npc_sell_entries():
		if entry["item_id"] == item_id:
			sell_price = int(entry["sell_price"])
			break
	_pending_trade = {
		"kind": "sell", "item_id": item_id,
		"summary": "%s x1  %s" % [_t(idef.name_key), _t("ui.trade.sell_each_format", [sell_price])],
	}
	refresh()


func _on_trade_confirm() -> void:
	if _pending_trade.is_empty():
		return
	var item_id := StringName(String(_pending_trade.get("item_id", "")))
	var kind := String(_pending_trade.get("kind", "buy"))
	var result: Dictionary = session.trade_buy(item_id, 1) if kind == "buy" else session.trade_sell(item_id, 1)
	if bool(result.get("ok", false)):
		_pending_trade = {}
	else:
		_pending_trade = {}
	refresh()


func _on_trade_cancel() -> void:
	_pending_trade = {}
	refresh()


# --- Quest log & map ---------------------------------------------------------

func _build_quest_map() -> void:
	var c := _begin_panel("QuestMap", _t("ui.quest.title"), 0.9, 0.94, 0.75)
	var tabs := _row(c, 4)
	for tab: String in ["main", "side", "notice"]:
		_button_marked(
			tabs, _t("ui.quest.tab_" + tab), "quest_tab_" + tab,
			_on_quest_tab.bind(tab), session.quest_tab == tab
		)
	_spacer(tabs)
	_label(tabs, _t("ui.quest.notice_refresh"), 8.0, false)
	var entries: Array[Dictionary] = session.quest_entries(session.quest_tab)
	if entries.is_empty():
		_label(c, _t("ui.quest.none"), 9.0)
	for entry: Dictionary in entries:
		var qdef: QuestDef = entry["def"]
		var state := String(entry["state"])
		var card := VBoxContainer.new()
		card.name = "QuestCard_" + String(qdef.id).replace(".", "_")
		card.add_theme_constant_override("separation", 1)
		c.add_child(card)
		var head := _row(card, 4)
		var title := _label(head, _t(qdef.title_key), 11.0, true)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_label(head, _t("ui.quest." + state), 9.0, false)
		_label(card, _t(qdef.description_key), 9.0)
		var prog_raw: Variant = entry.get("progress", [])
		for oi in qdef.objectives.size():
			var obj: Dictionary = qdef.objectives[oi]
			var need := int(obj.get("count", 1))
			var have := 0
			if typeof(prog_raw) == TYPE_ARRAY and oi < (prog_raw as Array).size():
				have = int((prog_raw as Array)[oi])
			_label(card, "%s  %s" % [
				_t(String(obj.get("description_key", ""))),
				_t("ui.quest.objective_format", [have, need]),
			], 9.0)
		var rewards: Array[String] = []
		for reward: Dictionary in qdef.rewards:
			match String(reward.get("type", "")):
				"xp":
					rewards.append(_t("ui.quest.reward_xp", [int(reward.get("amount", 0))]))
				"lumen":
					rewards.append(_t("ui.quest.reward_lumen", [int(reward.get("amount", 0))]))
				"item":
					rewards.append(_t("ui.quest.reward_item_format", [
						_slot_item_name(StringName(str(reward.get("item_id", "")))), int(reward.get("amount", 1))
					]))
		if not rewards.is_empty():
			_label(card, "%s: %s" % [_t("ui.quest.rewards"), ", ".join(rewards)], 9.0)
		var actions := _row(card, 4)
		if state == "available":
			_button(actions, _t("ui.quest.accept"), "accept_quest", _on_quest_accept.bind(qdef.id))
		if state == "complete":
			_button(actions, _t("ui.quest.turn_in"), "turn_in_quest", _on_quest_turn_in.bind(qdef.id))
		if state == "active" or state == "complete":
			if session.tracked_quest_id == qdef.id:
				_button(actions, _t("ui.quest.untrack"), "untrack_quest", _on_quest_track.bind(&""))
			else:
				_button(actions, _t("ui.quest.track"), "track_quest", _on_quest_track.bind(qdef.id))
	_section(c, _t("ui.map.title"))
	var notice_id := session.quest_log.active_notice_id if session.quest_log != null else &""
	var notice_text := _t("ui.quest.hidden")
	if not notice_id.is_empty() and session.db != null:
		var nq := session.db.quests.get(notice_id) as QuestDef
		notice_text = _t(nq.title_key) if nq != null else String(notice_id)
	_label(c, "%s: %s" % [_t("ui.quest.notice_board"), notice_text], 9.0)
	for marker: Dictionary in session.map_markers():
		var pos: Vector2i = marker["pos"]
		_label(c, "%s (%d, %d)" % [
			_t(String(marker["label_key"])), pos.x, pos.y
		], 9.0)
	_label(c, "%s: %s / %s / %s / %s" % [
		_t("ui.map.legend"), _t("ui.map.player"), _t("ui.map.shrine"), _t("ui.map.npc"), _t("ui.map.death")
	], 8.0)
	_label(c, _t("ui.map.unexplored"), 8.0)
	var nav := _row(c)
	_back_button(nav, "back", session.back)


func _on_quest_tab(tab: String) -> void:
	session.quest_tab = tab
	refresh()


func _on_quest_accept(quest_id: StringName) -> void:
	session.accept_quest(quest_id)
	refresh()


func _on_quest_turn_in(quest_id: StringName) -> void:
	session.turn_in_quest(quest_id)
	refresh()


func _on_quest_track(quest_id: StringName) -> void:
	session.track_quest(quest_id)
	refresh()


# --- NPC dialogue / housing --------------------------------------------------

func _build_npc() -> void:
	var c := _begin_panel("Npc", _t("ui.npc.talk"), 0.8, 0.9, 0.72)
	var npc := session.current_npc()
	if npc == null or npc.def == null:
		_label(c, _t("ui.error.unknown"), 10.0)
		_back_button(c, "back", session.back)
		return
	var head := _row(c, 6)
	var name_lbl := _label(head, _t(npc.def.name_key), 13.0, false)
	name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_label(head, _t("ui.npc.role_" + npc.def.role), 9.0, false)
	var greeting := session.npc_greeting()
	if not greeting.is_empty():
		_label(c, greeting, 10.0)
	if not npc.recruited:
		_button(c, _t("ui.npc.recruit"), "recruit", session.recruit_current_npc)
	else:
		_label(c, _t("ui.npc.recruited_toast", [_t(npc.def.name_key)]), 9.0)
		var row := _row(c, 4)
		_button(row, _t("ui.npc.trade"), "trade", session.open_screen.bind("trade"))
		var schedule_key := "ui.npc.schedule_" + npc.schedule_state
		if loc != null and loc.has_key(schedule_key):
			_label(row, _t(schedule_key), 9.0, false)
	_section(c, _t("ui.npc.housing"))
	if npc.housed:
		_label(c, _t("ui.npc.assigned_home", [npc.home_tile.x, npc.home_tile.y]), 9.0)
	else:
		var check: Dictionary = session.housing_check()
		if bool(check.get("valid", false)):
			_label(c, _t("ui.housing.valid_rooms"), 9.0)
			_button(c, _t("ui.housing.assign"), "assign_house", _on_assign_housing)
		else:
			_label(c, _t("ui.npc.not_housed_reason", [_t(session.housing_reason_key(String(check.get("reason", ""))))]), 9.0)
			_label(c, _t("ui.housing.missing_requirements"), 9.0)
		_label(c, _t("ui.inventory.housing_checklist"), 9.0)
		var candidates: Array[Dictionary] = session.housing_candidates(npc.def.id, 12)
		if candidates.is_empty():
			_label(c, _t("ui.inventory.no_valid_room"), 9.0)
		else:
			for ci in candidates.size():
				var cand: Dictionary = candidates[ci]
				var anchor: Vector2i = cand["anchor"]
				var cand_row := _row(c, 4)
				var cand_lbl := _label(cand_row, "(%d, %d) - %d" % [anchor.x, anchor.y, int(cand.get("interior_tiles", 0))], 9.0, false)
				cand_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				var assign_btn := _button(cand_row, _t("ui.housing.assign"), "assign_house_candidate", _on_assign_housing_at.bind(anchor))
				assign_btn.set_meta("candidate_anchor", anchor)
	_back_button(c, "back", session.back)


func _on_assign_housing() -> void:
	var result: Dictionary = session.assign_housing(session.current_npc_id)
	if not bool(result.get("ok", false)):
		session.toast("ui.hud.toast_housing_invalid", "error", [_t(session.housing_reason_key(String(result.get("error", ""))))])
	refresh()


func _on_assign_housing_at(anchor: Vector2i) -> void:
	var result: Dictionary = session.assign_housing(session.current_npc_id, anchor)
	if not bool(result.get("ok", false)):
		session.toast("ui.hud.toast_housing_invalid", "error", [_t(session.housing_reason_key(String(result.get("error", ""))))])
	refresh()


# --- Death / help / hint -----------------------------------------------------

func _build_death() -> void:
	var c := _begin_panel("Death", _t("ui.death.title"), 0.62, 0.72, 0.8)
	_label(c, _t("ui.death.retained_items"), 10.0)
	_label(c, _t("ui.death.weakened"), 10.0)
	var secs := maxi(0, ceili(session.respawn_timer))
	_label(c, _t("ui.death.respawn_in", [secs]), 11.0).name = "RespawnCountdown"
	if session.mode == "creative":
		_label(c, _t("ui.death.creative_no_death"), 9.0)
	_button(c, _t("ui.death.respawn_now"), "respawn", session.respawn)


func _build_help() -> void:
	var c := _begin_panel("Help", _t("ui.help.title"), 0.82, 0.9, 0.78)
	for pair: Array in [["move", "movement"], ["mine", "mining"], ["craft", "crafting"], ["housing", "housing"], ["danger", "danger"]]:
		var hint_key := String(pair[0])
		var help_key := String(pair[1])
		_section(c, _t("ui.hint.%s_title" % hint_key))
		_label(c, _t("ui.help." + help_key), 10.0)
		_label(c, _t("ui.hint.%s_body" % hint_key), 9.0)
	var nav := _row(c)
	_button(nav, _t("ui.help.close"), "close_help", session.back)
	_back_button(nav, "back", session.back)


func _build_hint() -> void:
	var c := _begin_panel("Hint", _t("ui.hint.%s_title" % _hint_name()), 0.62, 0.66, 0.45)
	_label(c, _t("ui.hint.%s_body" % _hint_name()), 10.0)
	var row := _row(c)
	_button(row, _t("ui.hint.next"), "next_hint", _on_hint_next)
	_button(row, _t("ui.hint.dismiss"), "dismiss_hint", session.dismiss_hint)


func _hint_name() -> String:
	var key := session.active_hint
	if key.is_empty():
		key = "move"
	return key


func _on_hint_next() -> void:
	if session != null:
		session.next_hint()
	refresh()


# --- Touch overlay -----------------------------------------------------------

func _build_touch_overlay() -> void:
	var layout := _compute_touch_layout()
	last_touch_layout = layout
	var rects: Dictionary = layout.get("rects", {})
	var alpha := float(layout.get("alpha", 0.75))
	for name: String in TouchLayout.CONTROL_NAMES:
		if not rects.has(name):
			continue
		var rect: Rect2 = rects[name]
		var btn := Button.new()
		btn.name = "Touch_" + name
		btn.text = _t(String(TOUCH_LABEL_KEYS.get(name, "ui.touch.move")))
		btn.clip_text = true
		btn.position = rect.position
		btn.size = rect.size
		btn.custom_minimum_size = rect.size
		btn.modulate = Color(1.0, 1.0, 1.0, alpha)
		# Visual overlay only: GameUI._input maps ScreenTouch/ScreenDrag contacts into
		# logical coords and GameSession.tick polls the shared InputRouter.
		btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.focus_mode = Control.FOCUS_NONE
		btn.set_meta("touch_control", name)
		btn.set_meta("touch_rect", rect)
		var style_tex := _texture("ui.touch_button")
		if style_tex != null:
			var sb := StyleBoxTexture.new()
			sb.texture = style_tex
			sb.texture_margin_left = 6.0
			sb.texture_margin_right = 6.0
			sb.texture_margin_top = 6.0
			sb.texture_margin_bottom = 6.0
			btn.add_theme_stylebox_override("normal", sb)
			btn.add_theme_stylebox_override("pressed", sb)
		var icon := _texture(String(TOUCH_ICON_IDS.get(name, "")))
		if icon != null:
			btn.icon = icon
			btn.expand_icon = true
		touch_root.add_child(btn)


## Injects a touch contact (logical viewport coordinates) and returns current intent.
func handle_touch(contact_id: int, position: Vector2, pressed: bool) -> InputIntent:
	if pressed:
		_touch_contacts[contact_id] = position
	else:
		_touch_contacts.erase(contact_id)
	return touch_state_snapshot()


func touch_state_snapshot() -> InputIntent:
	if session == null or session.input_router == null:
		return InputIntent.new()
	if last_touch_layout.is_empty():
		last_touch_layout = _compute_touch_layout()
	return session.input_router.map_device_state({}, last_touch_layout, _touch_contacts)


## Convenience for touch UI tests: presses the center of a named control and releases.
func tap_touch_control(control_name: String) -> InputIntent:
	if last_touch_layout.is_empty():
		last_touch_layout = _compute_touch_layout()
	var rects: Dictionary = last_touch_layout.get("rects", {})
	if not rects.has(control_name):
		return InputIntent.new()
	var center: Vector2 = (rects[control_name] as Rect2).get_center()
	return handle_touch(0, center, true)


func release_all_touches() -> void:
	_touch_contacts.clear()
