class_name FlowControls
extends RefCounted

# These buttons stand in for future battle/growth producers. No gameplay rules.
static func populate(panel: MenuPanel, arena: bool, advance: Callable, finish: Callable, save: Callable) -> void:
	var label := Label.new()
	label.text = GameText.get_text(&"TEST_CONTROLS")
	label.theme_type_variation = &"Caption"
	panel.items.add_child(label)
	panel.add_action(&"TEST_TREE" if arena else &"TEST_ARENA", advance)
	if arena:
		panel.add_action(&"TEST_SUCCESS", finish.bind(true))
		panel.add_action(&"TEST_FAILURE", finish.bind(false))
	panel.add_action(&"TEST_SAVE", save)
