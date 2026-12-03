class_name CastleApp
extends Node

enum Screen { TITLE, MENU, ARENA, TREE, SUCCESS, FAILURE }
enum Modal { NONE, PAUSE, SETTINGS, WEB_EXIT }

const PANEL := preload("res://scenes/menu_panel.tscn")
const ARENA := preload("res://scenes/arena.tscn")
const HEADINGS: Array[StringName] = [&"TITLE", &"MENU", &"ARENA", &"TREE", &"SUCCESS", &"FAILURE"]

var screen := Screen.TITLE
var modal := Modal.NONE
var session: GameSession
var battlefield: Arena
var page: MenuPanel
var dialog: MenuPanel
var settings: Dictionary
var checkpoint := SlotStore.new("user://framework-session", GameSession.accepts)
var preferences := SlotStore.new("user://settings", GameSettings.accepts)
var _input_frame: int = -1
var _focus_before_modal: Control
var _startup_notice: StringName
@onready var _page_host: CenterContainer = $Interface/Page
@onready var _preview_controls: Button = $Interface/PreviewControls
@onready var _shade: ColorRect = $Overlay/Shade
@onready var audio: AudioService = $Audio

func _ready() -> void:
	_preview_controls.text = GameText.get_text(&"TEST_CONTROLS")
	_preview_controls.toggled.connect(_show_preview_controls)
	var entry := preferences.read()
	settings = entry.data if entry.usable() else GameSettings.defaults()
	GameSettings.apply(settings, audio, false)
	_startup_notice = _notice_for(entry.status)
	_show(Screen.TITLE)
	print("CASTLE_ARKANOID_READY")

func _exit_tree() -> void:
	if modal != Modal.NONE:
		get_tree().paused = false

func _input(event: InputEvent) -> void:
	if event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		if modal == Modal.NONE and session != null:
			open_pause()
		elif modal != Modal.NONE:
			back()

func _take_input() -> bool:
	var frame := Engine.get_process_frames()
	if frame == _input_frame:
		return false
	_input_frame = frame
	return true

func _can_enter(from: Screen) -> bool:
	return screen == from and modal == Modal.NONE and _take_input()

func enter_menu() -> void:
	if screen in [Screen.TITLE, Screen.SUCCESS, Screen.FAILURE] and modal == Modal.NONE and _take_input():
		_show(Screen.MENU)

func new_game() -> void:
	if _can_enter(Screen.MENU):
		session = GameSession.new()
		_show(Screen.ARENA)

func continue_game() -> void:
	if not _can_enter(Screen.MENU):
		return
	var entry := checkpoint.read()
	if not entry.usable():
		_show(Screen.MENU)
		return
	session = GameSession.restore(entry.data)
	_show(Screen.ARENA if session.phase == GameSession.Phase.ARENA else Screen.TREE)
	page.notice(_notice_for(entry.status))

func advance() -> void:
	if session == null or modal != Modal.NONE or not _take_input():
		return
	if session.phase == GameSession.Phase.ARENA:
		session.phase = GameSession.Phase.TREE
		_show(Screen.TREE)
	else:
		session.phase = GameSession.Phase.ARENA
		_show(Screen.ARENA)

func finish(success: bool) -> void:
	if _can_enter(Screen.ARENA):
		session = null
		_show(Screen.SUCCESS if success else Screen.FAILURE)

func save_test_checkpoint() -> void:
	if session != null and modal == Modal.NONE and _take_input():
		var result := checkpoint.write(session.snapshot())
		page.notice(&"SAVED" if result == SlotStore.Status.OK else _notice_for(result))

func _show(next: Screen) -> void:
	_remove(page)
	if battlefield != null:
		_remove(battlefield)
		battlefield = null
	screen = next
	if screen == Screen.ARENA:
		battlefield = ARENA.instantiate() as Arena
		$World.add_child(battlefield)
	_page_host.anchor_left = 0.60 if screen == Screen.ARENA else 0.0
	page = _make_panel(_page_host, HEADINGS[screen])
	match screen:
		Screen.TITLE:
			page.add_action(&"START", enter_menu)
			page.notice(_startup_notice)
		Screen.MENU:
			audio.stop_music()
			var entry := checkpoint.read()
			page.add_action(&"NEW", new_game)
			page.add_action(&"CONTINUE", continue_game, entry.usable())
			page.add_action(&"SETTINGS", open_settings)
			page.add_action(&"EXIT", quit_game)
			page.notice(_notice_for(entry.status))
		Screen.ARENA, Screen.TREE:
			FlowControls.populate(page, battlefield, advance, finish, save_test_checkpoint)
			page.add_action(&"PAUSE", open_pause)
		Screen.SUCCESS, Screen.FAILURE:
			audio.stop_music()
			page.add_action(&"TO_MENU", enter_menu)
	_preview_controls.visible = screen == Screen.ARENA
	_preview_controls.set_pressed_no_signal(false)
	_show_preview_controls(false)

func _show_preview_controls(expanded: bool) -> void:
	_page_host.visible = screen != Screen.ARENA or expanded
	if _page_host.visible:
		page.focus_action()
	else:
		_preview_controls.grab_focus()

func _remove(node: Node) -> void:
	if node != null:
		node.get_parent().remove_child(node)
		node.queue_free()

func _make_panel(host: Control, heading: StringName) -> MenuPanel:
	var panel := PANEL.instantiate() as MenuPanel
	host.add_child(panel)
	panel.configure(heading)
	return panel

func open_pause() -> void:
	if session != null and modal == Modal.NONE and _take_input():
		_show_modal(Modal.PAUSE)

func open_settings() -> void:
	if ((screen == Screen.MENU and modal == Modal.NONE) or modal == Modal.PAUSE) and _take_input():
		_show_modal(Modal.SETTINGS)

func quit_game() -> void:
	if not _can_enter(Screen.MENU):
		return
	if OS.has_feature("web"):
		_show_modal(Modal.WEB_EXIT)
	else:
		get_tree().quit()

func _show_modal(next: Modal) -> void:
	if modal == Modal.NONE:
		_focus_before_modal = get_viewport().gui_get_focus_owner()
		_page_host.hide()
		_preview_controls.hide()
	_remove(dialog)
	modal = next
	get_tree().paused = session != null
	_shade.show()
	var host: CenterContainer = $Overlay/Shade/Modal
	match modal:
		Modal.PAUSE:
			dialog = _make_panel(host, &"PAUSE")
			dialog.add_action(&"RESUME", back)
			dialog.add_action(&"SETTINGS", open_settings)
			dialog.add_action(&"TO_MENU", abandon)
			dialog.focus_action()
		Modal.SETTINGS:
			dialog = _make_panel(host, &"SETTINGS")
			SettingsForm.populate(dialog, settings, apply_settings, back)
		Modal.WEB_EXIT:
			dialog = _make_panel(host, &"EXIT")
			dialog.notice(&"WEB_EXIT")
			dialog.add_action(&"BACK", back)
			dialog.focus_action()

func _dismiss() -> void:
	_remove(dialog)
	dialog = null
	modal = Modal.NONE
	get_tree().paused = false
	_shade.hide()
	_preview_controls.visible = screen == Screen.ARENA
	_page_host.visible = screen != Screen.ARENA or _preview_controls.button_pressed
	if is_instance_valid(_focus_before_modal):
		_focus_before_modal.grab_focus()
	else:
		page.focus_action()
	_focus_before_modal = null

func back() -> void:
	if modal == Modal.NONE or not _take_input():
		return
	if modal == Modal.SETTINGS and session != null:
		_show_modal(Modal.PAUSE)
		dialog.focus_action(&"SETTINGS")
	else:
		_dismiss()

func abandon() -> void:
	if modal == Modal.PAUSE and _take_input():
		_dismiss()
		session = null
		_show(Screen.MENU)

func apply_settings(draft: Dictionary) -> void:
	if modal != Modal.SETTINGS or not _take_input():
		return
	var result := preferences.write(draft)
	if result != SlotStore.Status.OK:
		dialog.notice(_notice_for(result))
		return
	settings = draft.duplicate(true)
	GameSettings.apply(settings, audio, true)
	dialog.notice(&"SAVED")

static func _notice_for(status: SlotStore.Status) -> StringName:
	match status:
		SlotStore.Status.RECOVERED: return &"STORE_RECOVERED"
		SlotStore.Status.VERSION: return &"STORE_VERSION"
		SlotStore.Status.CORRUPT: return &"STORE_CORRUPT"
		SlotStore.Status.IO: return &"STORE_IO"
	return &""
