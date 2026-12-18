class_name LocalizationService
extends RefCounted
## EN/TH catalog lookup with English fallback (UI_UX_SPEC.md §7).
## Source catalogs are JSON maps kept by tools/generate_phase6_localization.py.

const SUPPORTED_LOCALES: Array[String] = ["en", "th"]
const CATALOG_PATHS: Dictionary = {
	"en": "res://assets/localization/strings.en.json",
	"th": "res://assets/localization/strings.th.json",
}

var _catalogs: Dictionary = {}
var _load_attempted: Dictionary = {}
var _locale: String = "en"
var missing_keys: Array[String] = []
var _placeholder_re: RegEx = null


static func is_supported_locale(locale: String) -> bool:
	return locale in SUPPORTED_LOCALES


func ensure_loaded(locale: String) -> bool:
	if not is_supported_locale(locale):
		return false
	if _catalogs.has(locale):
		return true
	if _load_attempted.has(locale):
		return false
	_load_attempted[locale] = true
	var path: String = CATALOG_PATHS[locale]
	if not FileAccess.file_exists(path):
		return false
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var catalog: Dictionary = {}
	for key: Variant in (parsed as Dictionary):
		if typeof(key) != TYPE_STRING or typeof((parsed as Dictionary)[key]) != TYPE_STRING:
			return false
		catalog[String(key)] = (parsed as Dictionary)[key]
	_catalogs[locale] = catalog
	return true


func load_catalog(locale: String) -> bool:
	return ensure_loaded(locale)


func set_locale(locale: String) -> bool:
	if not is_supported_locale(locale) or not ensure_loaded(locale):
		return false
	_locale = locale
	return true


func get_locale() -> String:
	return _locale


func catalog(locale: String = "") -> Dictionary:
	var code := locale if not locale.is_empty() else _locale
	ensure_loaded(code)
	return _catalogs.get(code, {})


func has_key(key: String, locale: String = "") -> bool:
	var code := locale if not locale.is_empty() else _locale
	if not ensure_loaded(code):
		return false
	return (_catalogs[code] as Dictionary).has(key)


## Looks up `key` in the active locale, then English, then returns the key itself.
## `args` is either a single value or an Array of format arguments.
func t(key: String, args: Variant = []) -> String:
	return t_locale(_locale, key, args)


func t_locale(locale: String, key: String, args: Variant = []) -> String:
	var text := _lookup(locale, key)
	if text.is_empty() and locale != "en":
		text = _lookup("en", key)
	if text.is_empty():
		if not (key in missing_keys):
			missing_keys.append(key)
		push_error("LocalizationService: missing key '%s' (%s)" % [key, locale])
		return key
	var format_args: Array = args if typeof(args) == TYPE_ARRAY else [args]
	if format_args.is_empty():
		return text.replace("%%", "%")
	if text.contains("%") and _has_format_placeholder(text.replace("%%", "")):
		return text % format_args
	return text.replace("%%", "%")


func _has_format_placeholder(text: String) -> bool:
	if _placeholder_re == null:
		_placeholder_re = RegEx.new()
		_placeholder_re.compile("%[-+ 0]*\\d*(?:\\.\\d+)?[sdifxXo]")
	return _placeholder_re.search(text) != null


func _lookup(locale: String, key: String) -> String:
	if not ensure_loaded(locale):
		return ""
	var value: Variant = (_catalogs[locale] as Dictionary).get(key)
	return String(value) if typeof(value) == TYPE_STRING else ""


func locale_display_name(locale: String) -> String:
	var key := "ui.settings.language_%s" % ("thai" if locale == "th" else "english")
	return t_locale(locale, key)


func format_time(seconds: float) -> String:
	var total := maxi(0, int(seconds))
	@warning_ignore("integer_division")
	var minutes := total / 60
	var secs := total % 60
	return t("ui.app.time_format", [minutes, secs])
