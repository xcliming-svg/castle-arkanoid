class_name GameText
extends RefCounted

static func get_text(key: StringName) -> String:
	var value := TranslationServer.translate(key)
	if value == key:
		push_warning("Missing translation: %s" % key)
		return TranslationServer.translate(&"MESSAGE_MISSING")
	return value
