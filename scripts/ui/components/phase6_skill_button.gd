extends Button
const Face = preload("res://scripts/ui/components/phase6_slot_face.gd")
const UI = preload("res://scripts/ui/components/phase6_ui.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
signal dropped(result: Dictionary)
var model: Model
var skill_id: String = ""
var target_slot: int = -1
var _indicator: Label
var _click_payload: Dictionary = {}
var _drag_active: bool = false

func _ready() -> void:
	set_process(false)
	_indicator = Label.new()
	_indicator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_indicator.z_index = 1
	_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_indicator.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_indicator.add_theme_font_size_override("font_size", T.BODY)
	_indicator.add_theme_color_override("font_outline_color", T.WORLD)
	_indicator.add_theme_constant_override("outline_size", T.MICRO)
	add_child(_indicator)
	_indicator.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_indicator.offset_left = -(T.ICON_CELL + T.SLOT_INSET)
	_indicator.offset_top = -(T.ICON_CELL + T.SLOT_INSET)
	_indicator.offset_right = -T.MICRO
	_indicator.offset_bottom = -T.MICRO
	_indicator.hide()
	mouse_entered.connect(_update_indicator)
	mouse_exited.connect(_update_indicator)

func set_click_move(payload: Dictionary) -> void:
	_click_payload = payload.duplicate()
	_update_indicator()

func _notification(what: int) -> void:
	if not is_instance_valid(_indicator):
		return
	if what == NOTIFICATION_DRAG_BEGIN:
		var data: Variant = get_viewport().gui_get_drag_data()
		_drag_active = data is Dictionary and model != null and data.get("owner") == model.get_instance_id()
		if _drag_active:
			if data.get("origin") == get_instance_id():
				modulate = Color(1, 1, 1, T.DRAG_ALPHA)
			set_process(target_slot >= 0)
			_update_indicator()
	elif what == NOTIFICATION_DRAG_END:
		_drag_active = false
		set_process(false)
		modulate = Color.WHITE
		_update_indicator()

func _process(_delta: float) -> void:
	_update_indicator()

func _update_indicator() -> void:
	if not is_instance_valid(_indicator):
		return
	if target_slot < 0 or not is_visible_in_tree() or not Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
		_indicator.hide()
		return
	var payload: Variant = get_viewport().gui_get_drag_data() if _drag_active else _click_payload
	if not payload is Dictionary or payload.is_empty():
		_indicator.hide()
		return
	var valid: bool = _can_drop_data(get_local_mouse_position(), payload)
	_indicator.text = "+" if valid else "X"
	_indicator.add_theme_color_override("font_color", T.COIN if valid else T.TEXT)
	_indicator.show()

func _get_drag_data(_at_position: Vector2) -> Variant:
	if model == null or not model.eligible(skill_id):
		return null
	var data: Dictionary = model.snapshot()
	var preview := PanelContainer.new()
	preview.name = "SkillDragPreview"
	preview.set_meta(&"skill_id", skill_id)
	preview.custom_minimum_size = Vector2(T.SLOT, T.SLOT)
	preview.size = preview.custom_minimum_size
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.add_theme_stylebox_override("panel", get_theme_stylebox("panel", &"Phase6SlotFrame"))
	var local := Theme.new()
	local.default_font = get_theme_default_font()
	local.default_font_size = T.BODY
	preview.theme = local
	var face := Face.new()
	preview.add_child(face)
	face.present("", UI.compact_name(model, skill_id), "")
	face.set_artwork(UI.artwork_of(model, skill_id), true)
	set_drag_preview(preview)
	return {"owner": model.get_instance_id(), "origin": get_instance_id(), "id": skill_id, "source": data.slots.find(skill_id), "revision": data.revision}

func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if target_slot < 0 or model == null or not data is Dictionary:
		return false
	if data.get("owner") != model.get_instance_id() or not data.get("id") is String or not data.get("source") is int or not data.get("revision") is int:
		return false
	return model.can_place(data.id, target_slot, data.source, data.revision)

func _drop_data(at_position: Vector2, data: Variant) -> void:
	if _can_drop_data(at_position, data):
		dropped.emit(model.place_skill(data.id, target_slot, data.source, data.revision))
