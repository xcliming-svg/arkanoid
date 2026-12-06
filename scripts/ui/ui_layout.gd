extends RefCounted
const Text = preload("res://scripts/ui/ui_text.gd")
const UI = preload("res://scripts/ui/components/phase6_ui.gd")
const T = preload("res://assets/ui/generated/phase6_tokens.gd")

static func column(root: Control) -> VBoxContainer:
	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel: PanelContainer = UI.panel(center)
	panel.theme_type_variation = &"Phase6MenuPanel"
	panel.custom_minimum_size.x = T.MODAL_WIDTH
	var box: VBoxContainer = UI.column(panel, T.GAP)
	return box

static func label(box: VBoxContainer, key: StringName, font_size: int = T.HEADING) -> Label:
	var item: Label = UI.label(box, Text.get_text(key), font_size)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return item

static func button(box: VBoxContainer, key: StringName, action: Callable) -> Button:
	return UI.role_button(box, Text.get_text(key), action, Vector2(T.BUTTON_MIN_WIDTH, T.BUTTON_MENU), &"Phase6MenuButton")
