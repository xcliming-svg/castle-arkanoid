class_name MenuPanel
extends PanelContainer

@onready var items: VBoxContainer = %Items
@onready var heading: Label = %Heading
@onready var message: Label = %Message

func configure(key: StringName) -> void:
	heading.text = GameText.get_text(key)

func add_action(key: StringName, callback: Callable, enabled: bool = true) -> Button:
	var button := Button.new()
	button.name = String(key)
	button.text = GameText.get_text(key)
	button.disabled = not enabled
	button.pressed.connect(callback)
	items.add_child(button)
	return button

func notice(key: StringName) -> void:
	message.visible = not key.is_empty()
	if message.visible:
		message.text = GameText.get_text(key)

func focus_action(preferred: StringName = &"") -> void:
	var button := items.get_node_or_null(NodePath(String(preferred))) as BaseButton if not preferred.is_empty() else null
	if button != null and not button.disabled:
		button.grab_focus()
		return
	for child: Node in items.find_children("*", "BaseButton", true, false):
		var action := child as BaseButton
		if not action.disabled:
			action.grab_focus()
			return
