extends RefCounted

static func get_text(key: StringName) -> String:
	var translated: String = TranslationServer.translate(key)
	if translated == String(key):
		push_warning("Missing UI translation: " + String(key))
		var fallback: String = TranslationServer.translate(&"UI_UNKNOWN")
		return fallback if fallback != "UI_UNKNOWN" else "?"
	return translated
