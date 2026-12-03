extends Node

const MAIN := preload("res://scenes/main.tscn")
var failures: int = 0
var checks: int = 0
var folder: String
var app: CastleApp

func _ready() -> void:
	folder = "user://qa-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	if DirAccess.make_dir_absolute(ProjectSettings.globalize_path(folder)) != OK:
		get_tree().quit(1)
		return
	_storage_cases()
	app = MAIN.instantiate() as CastleApp
	app.preferences = SlotStore.new(folder + "/preferences", GameSettings.accepts)
	app.checkpoint = SlotStore.new(folder + "/session", GameSession.accepts)
	add_child(app)
	await _flow()
	_audio_cases()
	_text_cases()
	app.queue_free()
	# Let the audio mixer retire completed playbacks before engine shutdown.
	await get_tree().create_timer(0.25).timeout
	var dir := DirAccess.open(folder)
	for file: String in dir.get_files():
		dir.remove(file)
	dir = null
	DirAccess.remove_absolute(ProjectSettings.globalize_path(folder))
	print("FRAMEWORK_QA checks=%d failures=%d" % [checks, failures])
	get_tree().quit(1 if failures else 0)

func _check(ok: bool, subject: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("QA: " + subject)

func _tick() -> void:
	await get_tree().process_frame
	await get_tree().process_frame

func _click(panel: MenuPanel, key: String) -> void:
	if panel == app.page and not panel.is_visible_in_tree() and app.screen == CastleApp.Screen.ARENA:
		(app.get_node("Interface/PreviewControls") as Button).button_pressed = true
	var button := panel.items.get_node_or_null(key) as Button
	_check(button != null and not button.disabled, "active button " + key)
	if button != null and not button.disabled:
		button.grab_focus()
		button.pressed.emit()
	await _tick()

func _esc() -> void:
	var event := InputEventKey.new()
	event.keycode = KEY_ESCAPE
	event.pressed = true
	Input.parse_input_event(event)
	await _tick()
	event = event.duplicate() as InputEventKey
	event.pressed = false
	Input.parse_input_event(event)
	await _tick()

func _storage_cases() -> void:
	var base := folder + "/storage"
	var store := SlotStore.new(base, GameSession.accepts)
	var arena := {"phase": "arena"}
	var tree := {"phase": "tree"}
	_check(store.read().status == SlotStore.Status.ABSENT, "empty slot")
	_check(store.write({}) == SlotStore.Status.CORRUPT, "validation before IO")
	_check(store.write(arena) == SlotStore.Status.OK, "first write")
	_check(store.write(tree) == SlotStore.Status.OK and store.read().data == tree, "latest generation")
	var raw := FileAccess.get_file_as_string(base + ".1.json")
	_write_fixture(base + ".1.json", "{")
	var recovered := store.read()
	_check(recovered.status == SlotStore.Status.RECOVERED and recovered.data == arena, "recover older intact generation")
	_write_fixture(base + ".1.json", '{"version":2}')
	_check(store.read().status == SlotStore.Status.VERSION and store.write(tree) == SlotStore.Status.VERSION, "future data protected")
	_check(FileAccess.get_file_as_string(base + ".1.json") == '{"version":2}', "future bytes retained")
	_write_fixture(base + ".1.json", raw)
	var lock := ProjectSettings.globalize_path(base + ".lock")
	DirAccess.make_dir_absolute(lock)
	_check(store.write(arena) == SlotStore.Status.IO and store.read().data == tree, "contended writer retains current data")
	DirAccess.remove_absolute(lock)
	# A directory at the temporary filename forces a real open failure.
	var blocked := ProjectSettings.globalize_path(base + ".0.json.tmp")
	DirAccess.make_dir_absolute(blocked)
	_check(store.write(arena) == SlotStore.Status.IO and store.read().data == tree, "IO error preserves good save")
	DirAccess.remove_absolute(blocked)
	_write_fixture(base + ".0.json", "null")
	_write_fixture(base + ".1.json", '{"version":1,"generation":1,"data":{"phase":"bad"}}')
	_check(store.read().status == SlotStore.Status.CORRUPT, "all generations invalid")
	_check(store.write(arena) == SlotStore.Status.CORRUPT, "corrupt evidence retained")
	var settings := GameSettings.defaults()
	for value: Variant in [-0.01, 1.01, NAN, INF, "1", null]:
		settings.levels.Master = value
		_check(not GameSettings.accepts(settings), "invalid volume")
	settings = GameSettings.defaults()
	settings.locale = "zh"
	_check(not GameSettings.accepts(settings), "unimplemented locale")

func _write_fixture(path: String, value: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(value)
	file.close()

func _flow() -> void:
	await _tick()
	_check(app.screen == CastleApp.Screen.TITLE, "title entry")
	await _click(app.page, "START")
	_check((app.page.items.get_node("CONTINUE") as Button).disabled, "empty continue disabled")
	await _click(app.page, "SETTINGS")
	var current := app.settings.duplicate(true)
	current.levels.BGM = 0.42
	current.muted.SFX = true
	app.apply_settings(current)
	await _tick()
	_check(app.preferences.read().data == current and app.settings == current, "settings round trip")
	_check(is_equal_approx(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"BGM"))), 0.42), "BGM level")
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index(&"SFX")), "SFX mute")
	await _esc()
	_check(get_viewport().gui_get_focus_owner() == app.page.items.get_node("SETTINGS"), "settings focus restored")
	app.new_game()
	app.advance()
	_check(app.screen == CastleApp.Screen.ARENA, "duplicate transition blocked")
	await _tick()
	var original_arena := app.battlefield.get_instance_id()
	await _click(app.page, "TEST_SEASON")
	await _click(app.page, "TEST_PILLAR")
	await _click(app.page, "TEST_STONES")
	_check(app.battlefield.season == "summer" and app.battlefield.pillar == 2 and not app.battlefield.ground.show_stones, "preview controls reach the live arena")
	app.battlefield.field_size = Vector2(760, 500)
	await _tick()
	var center := app.battlefield.viewport_to_field(Arena.FIELD_VIEW.get_center())
	_check(center.is_equal_approx(app.battlefield.field_size / 2.0), "variable arena camera and input mapping")
	await _esc()
	_check(get_tree().paused and not app.battlefield.can_process() and not app.page.is_visible_in_tree(), "modal blocks world and UI")
	app.finish(true)
	_check(app.screen == CastleApp.Screen.ARENA, "covered game command rejected")
	await _click(app.dialog, "SETTINGS")
	await _esc()
	_check(app.modal == CastleApp.Modal.PAUSE and get_viewport().gui_get_focus_owner() == app.dialog.items.get_node("SETTINGS"), "nested modal focus")
	await _click(app.dialog, "RESUME")
	_check(not get_tree().paused and app.battlefield.get_instance_id() == original_arena, "resume existing arena")
	await _click(app.page, "TEST_TREE")
	_check(app.screen == CastleApp.Screen.TREE and app.battlefield == null, "tree releases arena")
	await _click(app.page, "TEST_SAVE")
	await _esc()
	await _click(app.dialog, "TO_MENU")
	_check(app.screen == CastleApp.Screen.MENU and app.session == null and not get_tree().paused, "abandon session")
	await _click(app.page, "CONTINUE")
	_check(app.session.phase == GameSession.Phase.TREE, "resume saved phase")
	await _click(app.page, "TEST_ARENA")
	_check(app.battlefield.get_instance_id() != original_arena, "new encounter lifetime")
	await _click(app.page, "TEST_SUCCESS")
	_check(app.screen == CastleApp.Screen.SUCCESS and app.session == null, "success cleanup")
	await _click(app.page, "TO_MENU")
	await _click(app.page, "NEW")
	_check(app.checkpoint.read().data.phase == "tree", "new game protects previous checkpoint")
	await _click(app.page, "TEST_FAILURE")
	_check(app.screen == CastleApp.Screen.FAILURE and app.session == null, "failure cleanup")
	await _click(app.page, "TO_MENU")

func _audio_cases() -> void:
	for bus: StringName in AudioService.BUSES:
		_check(AudioServer.get_bus_index(bus) >= 0, "bus " + String(bus))
	var audio := app.audio
	var stream := AudioStreamWAV.new()
	stream.data = PackedByteArray([128, 128, 128, 128])
	_check(not audio.play_music(null) and not audio.play_music(Resource.new()), "missing and invalid audio")
	_check(audio.play_music(stream) and audio.play_music(stream), "reusing BGM")
	var owner_node := Node.new()
	add_child(owner_node)
	_check(audio.play_effect(stream, &"UI", owner_node), "UI stream bound to scene")
	var effect: WeakRef = weakref(owner_node.get_child(0))
	owner_node.free()
	_check(effect.get_ref() == null, "effect released with scene")
	audio.stop_music()

func _text_cases() -> void:
	var translation := load("res://data/i18n/ko.po") as Translation
	var font := app.page.heading.get_theme_font(&"font")
	for key: String in translation.get_message_list():
		var value := GameText.get_text(key)
		_check(value != key and not value.is_empty(), "translation " + key)
		for code: int in value.to_utf32_buffer().to_int32_array():
			_check(font.has_char(code), "glyph U+%04X" % code)
	_check(GameText.get_text(&"QA_UNKNOWN_KEY") == translation.get_message(&"MESSAGE_MISSING"), "missing translation fallback")
