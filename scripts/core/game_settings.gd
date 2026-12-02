class_name GameSettings
extends RefCounted

const LOCALES: Array[String] = ["ko"]

static func defaults() -> Dictionary:
	var levels := {}
	var muted := {}
	for bus: StringName in AudioService.BUSES:
		levels[String(bus)] = 1.0
		muted[String(bus)] = false
	return {"fullscreen": false, "locale": "ko", "levels": levels, "muted": muted}

static func accepts(data: Dictionary) -> bool:
	if not data.get("fullscreen") is bool or data.get("locale") not in LOCALES:
		return false
	if not data.get("levels") is Dictionary or not data.get("muted") is Dictionary:
		return false
	for bus: StringName in AudioService.BUSES:
		var level: Variant = data.levels.get(bus)
		if typeof(level) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(float(level)):
			return false
		if level < 0 or level > 1 or not data.muted.get(bus) is bool:
			return false
	return true

static func apply(data: Dictionary, audio: AudioService, user_gesture: bool) -> void:
	TranslationServer.set_locale(data.locale)
	audio.apply_mix(data.levels, data.muted)
	if DisplayServer.get_name() == "headless":
		return
	# Browsers require a user gesture to enter fullscreen.
	if OS.has_feature("web") and not user_gesture:
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if data.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
