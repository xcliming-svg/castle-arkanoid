class_name SettingsForm
extends RefCounted

static func populate(panel: MenuPanel, current: Dictionary, apply: Callable, back: Callable) -> void:
	var draft := current.duplicate(true)
	var fullscreen := CheckButton.new()
	fullscreen.text = GameText.get_text(&"FULLSCREEN")
	fullscreen.button_pressed = current.fullscreen
	fullscreen.toggled.connect(func(value: bool) -> void: draft.fullscreen = value)
	panel.items.add_child(fullscreen)
	var languages := OptionButton.new()
	for locale: String in GameSettings.LOCALES:
		languages.add_item(GameText.get_text(StringName("LANG_" + locale.to_upper())))
	languages.select(GameSettings.LOCALES.find(current.locale))
	languages.item_selected.connect(func(index: int) -> void: draft.locale = GameSettings.LOCALES[index])
	panel.items.add_child(languages)
	for bus: StringName in AudioService.BUSES:
		_add_bus(panel.items, bus, draft)
	panel.add_action(&"APPLY", apply.bind(draft))
	panel.add_action(&"BACK", back)
	fullscreen.grab_focus()

static func _add_bus(items: VBoxContainer, bus: StringName, draft: Dictionary) -> void:
	var row := HBoxContainer.new()
	items.add_child(row)
	var label := Label.new()
	label.text = GameText.get_text(StringName("BUS_" + String(bus).to_upper()))
	label.custom_minimum_size.x = 65
	row.add_child(label)
	var level := HSlider.new()
	level.min_value = 0.0
	level.max_value = 1.0
	level.step = 0.01
	level.value = draft.levels[bus]
	level.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level.tooltip_text = label.text
	level.value_changed.connect(func(value: float) -> void: draft.levels[bus] = value)
	row.add_child(level)
	var mute := CheckBox.new()
	mute.text = GameText.get_text(&"MUTE")
	mute.button_pressed = draft.muted[bus]
	mute.toggled.connect(func(value: bool) -> void: draft.muted[bus] = value)
	row.add_child(mute)
