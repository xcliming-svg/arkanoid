extends RefCounted
const Text = preload("res://scripts/ui/ui_text.gd")

static func column(root: Control) -> VBoxContainer:
	var center := CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	center.add_child(panel)
	var margin := MarginContainer.new()
	panel.add_child(margin)
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 20)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(340, 0)
	box.add_theme_constant_override("separation", 12)
	margin.add_child(box)
	return box

static func label(box: VBoxContainer, key: StringName, size: int = 22) -> Label:
	var item := Label.new()
	item.text = Text.get_text(key)
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Fusion Pixel 10px design: integer multiples preserve its pixel grid.
	item.add_theme_font_size_override("font_size", maxi(10, roundi(size / 10.0) * 10))
	box.add_child(item)
	return item

static func button(box: VBoxContainer, key: StringName, action: Callable) -> Button:
	var item := Button.new()
	item.text = Text.get_text(key)
	item.custom_minimum_size = Vector2(0, 42)
	box.add_child(item)
	item.pressed.connect(action)
	return item
