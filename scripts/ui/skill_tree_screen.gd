extends "res://scripts/ui/phase6_screen.gd"
const Face = preload("res://scripts/ui/components/phase6_slot_face.gd")
const Map = preload("res://assets/ui/data/skill_map.gd")
const SkillButton = preload("res://scripts/ui/components/phase6_skill_button.gd")
const Edges = preload("res://scripts/ui/components/phase6_graph_edges.gd")
const GRAPH_SIZE := Vector2(1536, 1152)
const MAP_ORIGIN := Vector2(768, 640)
const NODE_SIZE := Vector2(T.SLOT, T.SLOT)
const NODE_CAPTION := Vector2(T.NODE_CAPTION_WIDTH, T.NODE_CAPTION_HEIGHT)
const HEADER_HEIGHT := T.BUTTON_HEIGHT + 2 * T.GAP
const FOOTER_HEIGHT := T.SLOT + T.BUTTON_COMPACT + T.TIGHT + 2 * T.GAP + T.BODY + T.MICRO
var _root: Control
var _header: HBoxContainer
var _summary: Label
var _split: Control
var _coin_header: Label
var _price_icon: Texture2D
var _loadout: CenterContainer
var _tools: HBoxContainer
var _growth_view: Button
var _all_view: Button
var _actions: HBoxContainer
var _view: Control
var _content: Control
var _edges: Edges
var _last_view_size: Vector2 = Vector2.ZERO
var _details: PanelContainer
var _detail_close: Button
var _detail_title: Label
var _detail_box: VBoxContainer
var _detail_info: VBoxContainer
var _detail_scroll: ScrollContainer
var _detail_rank: Label
var _detail_extra: Label
var _detail_rule: HSeparator
var _detail_layout_pending: bool = false
var _remove_buttons: Array[Button] = []
var _detail_preview: Face
var _node_faces: Dictionary = {}
var _loadout_faces: Array[Face] = []
var _detail_desc: Label
var _detail_conditions: Label
var _condition_rows: VBoxContainer
var _condition_art: Array[TextureRect] = []
var _condition_labels: Array[Label] = []
var _detail_state: Label
var _buy_button: Button
var _equip_button: Button
var _refund_button: Button
var _slots: Array[SkillButton] = []
var _nodes: Dictionary = {}
var _positions: Dictionary = {}
var _display: Dictionary = {}
var _selected: String = ""
var _moving: String = ""
var _move_revision: int = -1
var _show_all: bool = false
var _zoom: float = 1.0
var _pan: Vector2 = Vector2.ZERO
var _pan_down: bool = false
var _pan_start: Vector2
var _pan_origin: Vector2
var _fitted: bool = false
var _auto_frame: bool = true
var _layout_fit_pending: bool = false
var _frame_all: bool = false

func _build() -> void:
	_root = $Layout
	($Bands as ColorRect).color = T.BAND
	_header = $Layout/Header
	UI.label(_header, Text.get_text(&"UI_TREE"), T.HEADING)
	_summary = UI.label(_header, "")
	_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coin_header = UI.status_row(_header, Text.get_text(&"P6_COINS"), "", "coin")
	_coin_header.add_theme_color_override("font_color", T.COIN)
	_price_icon = _header.get_theme_icon("coin", &"Phase6Resources")
	UI.role_button(_header, Text.get_text(&"UI_PAUSE"), func() -> void: intent.emit(&"pause"), Vector2(T.BUTTON_MIN_WIDTH, T.BUTTON_HEIGHT), &"Phase6Command")
	_tools = $Layout/Footer/Tools
	_growth_view = UI.role_button(_tools, Text.get_text(&"P6_GROWTH"), _set_view.bind(false), Vector2(0, T.BUTTON_COMPACT), &"Phase6Compact")
	_all_view = UI.role_button(_tools, Text.get_text(&"P6_ALL"), _set_view.bind(true), Vector2(0, T.BUTTON_COMPACT), &"Phase6Compact")
	_growth_view.toggle_mode = true
	_all_view.toggle_mode = true
	UI.role_button(_tools, "+", _zoom_center.bind(T.ZOOM_STEP), Vector2(T.ICON_HIT, T.BUTTON_COMPACT), &"Phase6IconButton")
	UI.role_button(_tools, "-", _zoom_center.bind(-T.ZOOM_STEP), Vector2(T.ICON_HIT, T.BUTTON_COMPACT), &"Phase6IconButton")
	UI.role_button(_tools, Text.get_text(&"P6_FIT"), _fit, Vector2(0, T.BUTTON_COMPACT), &"Phase6Compact")
	UI.role_button(_tools, Text.get_text(&"P6_RESET"), _reset, Vector2(0, T.BUTTON_COMPACT), &"Phase6Compact")
	_actions = $Layout/Footer/Actions
	_first_focus = UI.role_button(_actions, Text.get_text(&"P6_DONE"), func() -> void: intent.emit(&"battle"), Vector2(T.BUTTON_MIN_WIDTH, T.BUTTON_HEIGHT), &"Phase6Command")
	_feedback = UI.label($Layout/Footer, "")
	_feedback.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feedback.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_feedback.offset_top = 0
	_feedback.offset_bottom = T.BODY + T.MICRO
	_split = $Layout/GraphRegion
	_view = $Layout/GraphRegion/Graph
	_view.mouse_filter = Control.MOUSE_FILTER_STOP
	_view.mouse_default_cursor_shape = Control.CURSOR_DRAG
	_view.gui_input.connect(_graph_input)
	_view.resized.connect(_on_graph_resize)
	_content = Control.new()
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.size = GRAPH_SIZE
	_view.add_child(_content)
	_edges = Edges.new()
	_edges.model = model
	_edges.size = GRAPH_SIZE
	_content.add_child(_edges)
	for id in Map.POSITIONS:
		var pos: Vector2 = Map.POSITIONS[id]
		_positions[id] = MAP_ORIGIN + pos
	_edges.positions = _positions.duplicate()
	for id in model.ids():
		var node := SkillButton.new()
		node.model = model
		node.theme_type_variation = &"Phase6Slot"
		node.custom_minimum_size = NODE_SIZE
		node.size = node.custom_minimum_size
		node.position = _positions[id] - node.size / 2
		node.toggle_mode = true
		node.clip_text = true
		node.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		node.pressed.connect(_select.bind(id))
		node.focus_entered.connect(_ensure_visible.bind(id))
		_content.add_child(node)
		_nodes[id] = node
		_node_faces[id] = UI.slot_face(node)
		(_node_faces[id] as Face).set_graph_icon_only(true)
	_build_details()
	_loadout = $Layout/Footer/Loadout
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", T.GAP)
	_loadout.add_child(row)
	for i in range(6):
		var column := VBoxContainer.new()
		column.add_theme_constant_override("separation", T.BUY_GAP)
		row.add_child(column)
		var button := SkillButton.new()
		button.model = model
		button.target_slot = i
		button.custom_minimum_size = Vector2(slot_size(), slot_size())
		button.clip_text = true
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		button.theme_type_variation = &"Phase6Slot"
		button.toggle_mode = true
		button.pressed.connect(_slot_click.bind(i))
		button.dropped.connect(_drop_result)
		column.add_child(button)
		_slots.append(button)
		_loadout_faces.append(UI.slot_face(button))
		var remove: Button = UI.role_button(column, Text.get_text(&"P6_REMOVE"), _remove.bind(i), Vector2(T.SLOT, T.BUTTON_COMPACT), &"Phase6Compact")
		_remove_buttons.append(remove)
		# Reserve the same footer height; empty/locked slots have no action surface.
		remove.modulate.a = 0.0
		remove.disabled = true
	_notice = UI.label(_root, "")
	_notice.position = Vector2(T.SAFE, HEADER_HEIGHT)
	_notice.hide()
	theme_changed.connect(_on_ui_theme_changed)

func _on_ui_theme_changed() -> void:
	if prepared:
		_relayout.call_deferred()
		_update_graph_nodes.call_deferred()
		_schedule_detail_layout()

func _build_details() -> void:
	_details = UI.panel(_split)
	_details.theme_type_variation = &"Phase6Detail"
	_details.custom_minimum_size.x = T.DETAIL
	_details.size = Vector2(T.DETAIL, T.SLOT + T.BUTTON_HEIGHT + 2 * T.DETAIL_PADDING)
	_details.z_index = 2
	_details.mouse_filter = Control.MOUSE_FILTER_STOP
	_details.mouse_force_pass_scroll_events = false
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	_detail_box = box
	box.add_theme_constant_override("separation", T.DETAIL_GAP)
	_details.add_child(box)
	var title_row := HBoxContainer.new()
	box.add_child(title_row)
	var preview: PanelContainer = UI.panel(title_row)
	preview.theme_type_variation = &"Phase6SlotFrame"
	preview.custom_minimum_size = Vector2(T.PREVIEW, T.PREVIEW)
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_detail_preview = UI.slot_face(preview)
	var heading := VBoxContainer.new()
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_theme_constant_override("separation", T.TIGHT)
	title_row.add_child(heading)
	_detail_title = UI.label(heading, "", T.DETAIL_TITLE)
	_detail_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_state = UI.label(heading, "")
	_detail_state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_detail_state.add_theme_color_override("font_color", T.MUTED)
	_detail_close = UI.role_button(title_row, "X", _close, Vector2(T.ICON_HIT, T.ICON_HIT), &"Phase6IconButton")
	_detail_close.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	var scroll := ScrollContainer.new()
	_detail_scroll = scroll
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	scroll.mouse_force_pass_scroll_events = false
	scroll.focus_mode = Control.FOCUS_ALL
	scroll.gui_input.connect(_detail_keyboard_scroll)
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	box.add_child(scroll)
	var info := VBoxContainer.new()
	_detail_info = info
	info.mouse_filter = Control.MOUSE_FILTER_PASS
	# Reserve scrollbar width even before the ScrollContainer has sorted its children.
	# This prevents wrapped labels from reporting a height measured at near-zero width.
	info.custom_minimum_size.x = T.DETAIL - 2 * T.DETAIL_PADDING - T.GROUP_GAP
	info.add_theme_constant_override("separation", T.DETAIL_GAP)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(info)
	_detail_desc = UI.label(info, "")
	_detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(HSeparator.new())
	var levels := HBoxContainer.new()
	levels.mouse_filter = Control.MOUSE_FILTER_PASS
	info.add_child(levels)
	_detail_rank = UI.label(levels, "", T.BODY)
	_detail_extra = UI.label(levels, "")
	for value in [_detail_rank, _detail_extra]:
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_detail_rule = HSeparator.new()
	info.add_child(_detail_rule)
	_detail_conditions = UI.label(info, "")
	_detail_conditions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_condition_rows = UI.column(info, 0)
	_condition_rows.mouse_filter = Control.MOUSE_FILTER_PASS
	_buy_button = UI.role_button(box, "", _buy_selected, Vector2(0, T.BUTTON_HEIGHT), &"Phase6Buy")
	_equip_button = UI.button(box, "", _equip_selected)
	_refund_button = UI.button(box, "", _refund_selected)
	_detail_info.minimum_size_changed.connect(_schedule_detail_layout)
	_detail_scroll.resized.connect(_schedule_detail_layout)
	_details.hide()

func _relayout() -> void:
	if not is_instance_valid(_loadout) or size.x <= 0.0:
		return
	_header.offset_left = T.SAFE
	_header.offset_right = -T.SAFE
	_header.offset_top = T.GAP
	_header.offset_bottom = HEADER_HEIGHT - T.GAP
	_header.add_theme_constant_override("separation", T.GAP)
	_split.offset_top = HEADER_HEIGHT
	_split.offset_bottom = -FOOTER_HEIGHT
	var footer: Control = $Layout/Footer
	footer.offset_top = -FOOTER_HEIGHT
	_loadout.offset_top = T.BODY + T.MICRO + T.GAP
	_loadout.offset_bottom = -T.GAP
	_tools.position = Vector2(T.SAFE, floorf((FOOTER_HEIGHT - _tools.get_combined_minimum_size().y) / 2.0))
	_actions.offset_left = -T.SAFE - T.BUTTON_MIN_WIDTH
	_actions.offset_right = -T.SAFE
	_actions.offset_top = floorf((FOOTER_HEIGHT - T.BUTTON_HEIGHT) / 2.0)
	_actions.offset_bottom = _actions.offset_top + T.BUTTON_HEIGHT
	if _auto_frame:
		_schedule_initial_fit()
	_position_detail()

func _schedule_initial_fit() -> void:
	if _layout_fit_pending or not _auto_frame:
		return
	_layout_fit_pending = true
	_finish_initial_fit.call_deferred()

func _finish_initial_fit() -> void:
	_layout_fit_pending = false
	if _auto_frame:
		if _frame_all or _show_all:
			_fit()
		else:
			_reset()

func _on_graph_resize() -> void:
	if _auto_frame or not _fitted:
		_schedule_initial_fit()
	else:
		_pan += (_view.size - _last_view_size) / 2.0
		_apply_transform()
		if not _selected.is_empty() and _nodes.has(_selected) and _nodes[_selected].visible:
			_ensure_visible(_selected)
	_last_view_size = _view.size

func _refresh() -> void:
	_display = model.snapshot()
	_summary.text = "%s %d/%d  |  %s %d/%d" % [Text.get_text(&"P6_OWNED"), _owned_count(), _nodes.size(), Text.get_text(&"P6_EQUIPPED"), _equipped_count(), _display.capacity]
	_coin_header.text = str(_display.coins)
	_growth_view.set_pressed_no_signal(not _show_all)
	_all_view.set_pressed_no_signal(_show_all)
	var shown: Dictionary = {}
	for id in _nodes:
		var node: SkillButton = _nodes[id]
		var data: Dictionary = model.definition(id)
		var status: String = _graph_state(id)
		var visible_node: bool = _show_all or _display.discovered.has(id)
		node.visible = visible_node
		if visible_node:
			shown[id] = true
		var concealed: bool = status in ["locked", "undiscovered"]
		var face: Face = _node_faces[id]
		face.set_artwork(null if concealed or not visible_node else UI.artwork_of(model, id), visible_node)
		node.set_meta(&"graph_state", status)
		node.theme_type_variation = &"Phase6GraphEquipped" if id in _display.slots else &"Phase6GraphOwned" if model.rank(id) > 0 else &"Phase6GraphReady" if status == "available" else &"Phase6GraphLocked"
		# Preserve the previous icon sizing calculation; rank text is never drawn.
		var mark: String = ""
		if id in _display.slots:
			mark = " +"
		elif status == "available" and not _display.seen.has(id):
			mark = " !"
		node.set_meta(&"graph_rank", "?" if concealed else "%d/%d%s" % [model.rank(id), data.max, mark])
		node.tooltip_text = UI.name_of(model, id) + " · " + String(node.get_meta(&"graph_rank"))
		node.set_pressed_no_signal(id == _selected)
		node.skill_id = id if model.eligible(id) else ""
	_edges.shown = shown
	_update_graph_nodes()
	for i in range(6):
		var item: SkillButton = _slots[i]
		var id: String = _display.slots[i]
		item.skill_id = id
		item.disabled = i >= int(_display.capacity)
		_loadout_faces[i].set_artwork(null if item.disabled or id.is_empty() else UI.artwork_of(model, id), not item.disabled and not id.is_empty())
		_loadout_faces[i].present(str(i + 1), Text.get_text(&"P6_LOCKED") if item.disabled else Text.get_text(&"P6_EMPTY") if id.is_empty() else UI.compact_name(model, id), "%d A" % Model.THRESHOLDS[i] if item.disabled else "" if id.is_empty() else "Lv.%d" % model.rank(id))
		var slot_caption: String = Text.get_text(&"P6_LOCKED") + " %d A" % Model.THRESHOLDS[i] if item.disabled else Text.get_text(&"P6_EMPTY") if id.is_empty() else UI.name_of(model, id) + " · Lv.%d" % model.rank(id)
		item.tooltip_text = "%d · %s" % [i + 1, slot_caption]
		item.set_pressed_no_signal(not id.is_empty() and id == _moving)
		item.set_click_move({} if _moving.is_empty() else {"owner": model.get_instance_id(), "id": _moving, "source": _display.slots.find(_moving), "revision": _move_revision})
		var remove_button: Button = _remove_buttons[i]
		remove_button.disabled = id.is_empty()
		remove_button.mouse_filter = Control.MOUSE_FILTER_IGNORE if id.is_empty() else Control.MOUSE_FILTER_STOP
		remove_button.modulate.a = 0.0 if id.is_empty() else 1.0
	if not _selected.is_empty() and not shown.has(_selected):
		_selected = ""
		_details.hide()
	_refresh_detail()
	_update_focus_chain()

func _graph_state(id: String) -> String:
	if not _display.discovered.has(id):
		return "undiscovered"
	if model.rank(id) >= int(model.definition(id).max):
		return "max"
	return model.state(id)

func _owned_count() -> int:
	var count: int = 0
	for id in model.ids():
		if model.rank(id) > 0:
			count += 1
	return count

func _equipped_count() -> int:
	var count: int = 0
	for id in _display.slots:
		if not String(id).is_empty():
			count += 1
	return count

# Explicit tab traversal covers every visible, enabled control; detail actions
# follow the selected node, with the same return target as pointer dismissal.
func _update_focus_chain() -> void:
	var order: Array[Control] = []
	for child in _header.get_children():
		if child is Button:
			order.append(child)
	for id in _nodes:
		var node: Button = _nodes[id]
		if not node.visible:
			continue
		order.append(node)
		if id == _selected and _details.visible:
			order.append(_detail_close)
			order.append(_detail_scroll)
			for button in [_buy_button, _equip_button, _refund_button]:
				if button.visible and not button.disabled:
					order.append(button)
	for child in _tools.get_children():
		if child is Button:
			order.append(child)
	for i in range(6):
		if not _slots[i].disabled:
			order.append(_slots[i])
		if not _remove_buttons[i].disabled:
			order.append(_remove_buttons[i])
	order.append(_first_focus)
	for i in range(order.size()):
		var control: Control = order[i]
		control.focus_next = control.get_path_to(order[(i + 1) % order.size()])
		control.focus_previous = control.get_path_to(order[posmod(i - 1, order.size())])

func _detail_keyboard_scroll(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	var bar: VScrollBar = _detail_scroll.get_v_scroll_bar()
	var amount: int = maxi(1, int(bar.page))
	match event.keycode:
		KEY_PAGEUP:
			_detail_scroll.scroll_vertical -= amount
		KEY_PAGEDOWN:
			_detail_scroll.scroll_vertical += amount
		KEY_HOME:
			_detail_scroll.scroll_vertical = 0
		KEY_END:
			_detail_scroll.scroll_vertical = int(bar.max_value)
		_:
			return
	_detail_scroll.accept_event()

func _select(id: String) -> void:
	if _selected != id:
		_detail_scroll.scroll_vertical = 0
	_selected = id
	_moving = ""
	_details.show()
	_ensure_visible(id)
	_show_result(model.view_detail(id, int(_display.revision)))
	_refresh()
	_schedule_detail_layout()

func _refresh_detail() -> void:
	if _selected.is_empty():
		_detail_preview.set_artwork(null)
		_set_condition_rows([], [], true)
		return
	var data: Dictionary = model.definition(_selected)
	var status: String = _graph_state(_selected)
	var rank: int = model.rank(_selected)
	_detail_title.text = UI.name_of(model, _selected)
	var concealed: bool = status in ["locked", "undiscovered"]
	_detail_preview.set_artwork(null if concealed else UI.artwork_of(model, _selected), true)
	_detail_preview.present("", "", "" if concealed else str(rank))
	_detail_state.text = Text.get_text(StringName("P6_" + status.to_upper()))
	if _selected in _display.slots:
		_detail_state.text += " · " + Text.get_text(&"P6_EQUIPPED")
	_detail_rank.text = "%s\n%d/%d" % [Text.get_text(&"P6_LEVEL"), rank, data.max]
	var is_active: bool = data.type == "A"
	var bonus: int = int(_display.bonus.get(_selected, 0)) if is_active else 0
	var max_rank: int = int(data.max)
	var max_bonus: int = int(data.extra)
	_detail_extra.visible = is_active
	_detail_extra.text = "%s\n+%d/%d" % [Text.get_text(&"P6_EXTRA"), bonus, max_bonus]
	var base_rank: int = 1 if is_active else 0
	var type_key: StringName = StringName("P6_TYPE_" + String(data.type))
	var description: PackedStringArray = [
		Text.get_text(type_key),
		Text.get_text(StringName(data.desc_key)),
		Text.get_text(StringName(data.applies_key)),
		"%s: %s" % [Text.get_text(&"P6_VALUE_BASE"), _format_value(data, base_rank, 0)],
		"%s: %s" % [Text.get_text(&"P6_VALUE_CURRENT"), _format_value(data, rank, bonus)],
	]
	if rank < max_rank:
		description.append("%s: %s" % [Text.get_text(&"P6_VALUE_NEXT"), _format_value(data, rank + 1, bonus)])
	description.append("%s: %s" % [Text.get_text(&"P6_VALUE_MAX"), _format_value(data, max_rank, 0)])
	if is_active:
		description.append("%s: %s" % [Text.get_text(&"P6_VALUE_BATTLE_MAX"), _format_value(data, max_rank, max_bonus)])
		description.append("CD: %.2fs" % Model.Definitions.cooldown(data, maxi(1, rank), bonus))
	_detail_desc.text = "\n".join(description)
	var conditions: Array[String] = []
	var condition_ids: Array[String] = []
	for parent in data.req:
		conditions.append("AND %s %s" % ["[+]" if model.rank(parent) >= 1 else "[ ]", UI.name_of(model, parent)])
		condition_ids.append(parent)
	for owner in data.owners:
		conditions.append("OR %s %s" % ["[+]" if model.rank(owner) >= 1 else "[ ]", UI.name_of(model, owner)])
		condition_ids.append(owner)
	var reason: StringName = model.purchase_reason(_selected)
	var show_price: bool = reason.is_empty() or reason == &"P6_POOR"
	var action: String = Text.get_text(&"P6_UPGRADE" if rank > 0 else &"P6_UNLOCK")
	_buy_button.text = "%s · %d" % [action, model.price(_selected, rank)] if show_price else Text.get_text(reason)
	_buy_button.icon = _price_icon if show_price else null
	_buy_button.disabled = not reason.is_empty()
	_buy_button.tooltip_text = Text.get_text(reason) if not reason.is_empty() else ""
	if not reason.is_empty() and reason != &"P6_MAX":
		conditions.append(Text.get_text(reason))
	var slot: int = _display.slots.find(_selected)
	_equip_button.visible = model.eligible(_selected)
	_equip_button.text = Text.get_text(&"P6_REMOVE" if slot >= 0 else &"P6_EQUIP")
	_equip_button.disabled = slot < 0 and _equipped_count() >= int(_display.capacity)
	if _equip_button.visible and _equip_button.disabled:
		conditions.append(Text.get_text(&"P6_FULL"))
	_refund_button.visible = rank > 0
	var refund_value: int = model.refund_value(_selected)
	_refund_button.text = "%s · %d" % [Text.get_text(&"P6_REFUND"), refund_value]
	_refund_button.icon = _price_icon if refund_value > 0 else null
	_refund_button.disabled = refund_value == 0 or not model.refund_blockers(_selected).is_empty()
	if _refund_button.visible and _refund_button.disabled:
		conditions.append(Text.get_text(&"P6_REFUND_BLOCKED"))
	_set_condition_rows(conditions, condition_ids, concealed)
	_schedule_detail_layout()

func _format_value(data: Dictionary, permanent: int, extra: int) -> String:
	if data.type == "A" and permanent == 0:
		return Text.get_text(&"P6_LOCKED")
	var v: float = model.value(data.id, permanent, extra)
	if data.unit == "ratio":
		return "%.2f%%" % (v * 100.0)
	return "%s %s" % [str(snappedf(v, 0.0001)), Text.get_text(StringName("P6_UNIT_" + String(data.unit)))]

func _set_condition_rows(conditions: Array[String], ids: Array[String], concealed: bool) -> void:
	_detail_conditions.text = Text.get_text(&"P6_REQUIREMENTS") if not conditions.is_empty() else ""
	_detail_conditions.visible = not conditions.is_empty()
	_condition_rows.visible = not conditions.is_empty()
	while _condition_labels.size() < conditions.size():
		var row: HBoxContainer = UI.row(_condition_rows, T.MICRO)
		row.mouse_filter = Control.MOUSE_FILTER_PASS
		_condition_art.append(UI.skill_artwork_view(row, 24))
		var line: Label = UI.label(row, "")
		line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_condition_labels.append(line)
	for i in range(_condition_labels.size()):
		var active: bool = i < conditions.size()
		var id: String = ids[i] if i < ids.size() else ""
		var revealed: bool = active and not concealed and not id.is_empty() and _display.discovered.has(id) and model.state(id) not in ["locked"]
		var art: TextureRect = _condition_art[i]
		art.texture = UI.artwork_of(model, id) if revealed else null
		art.visible = active and not id.is_empty()
		_condition_labels[i].text = conditions[i] if active else ""
		(_condition_labels[i].get_parent() as Control).visible = active

func _buy_selected() -> void:
	_show_result(model.buy_rank(_selected, int(_display.revision)))

func _refund_selected() -> void:
	_show_result(model.refund_rank(_selected, int(_display.revision)))

func _equip_selected() -> void:
	var source: int = _display.slots.find(_selected)
	if source >= 0:
		_show_result(model.unequip(source, int(_display.revision)))
	else:
		_show_result(model.equip_first(_selected, int(_display.revision)))

func _slot_click(i: int) -> void:
	var id: String = _display.slots[i]
	if not _moving.is_empty():
		var source: int = _display.slots.find(_moving)
		var result: Dictionary = model.place_skill(_moving, i, source, _move_revision)
		_moving = ""
		_refresh()
		_show_result(result)
	elif model.eligible(_selected) and not _selected in _display.slots:
		_show_result(model.place_skill(_selected, i, -1, int(_display.revision)))
	elif not id.is_empty():
		_select(id)
		_moving = id
		_move_revision = int(_display.revision)
		_feedback.text = Text.get_text(&"P6_MOVE")
		_refresh()
	elif model.eligible(_selected):
		_show_result(model.place_skill(_selected, i, _display.slots.find(_selected), int(_display.revision)))

func _remove(i: int) -> void:
	_moving = ""
	_show_result(model.unequip(i, int(_display.revision)))

func _drop_result(result: Dictionary) -> void:
	_moving = ""
	_refresh()
	_show_result(result)

func _close() -> void:
	var prior: String = _selected
	_selected = ""
	_moving = ""
	_details.hide()
	_refresh()
	if _nodes.has(prior) and _nodes[prior].visible:
		_nodes[prior].grab_focus()
	else:
		focus_default()

func _set_view(all: bool) -> void:
	clear_local()
	_show_all = all
	# A hidden node cannot remain the anchor of an interactive detail panel.
	if not all and not _selected.is_empty() and not model.snapshot().discovered.has(_selected):
		_selected = ""
		_details.hide()
		_refresh()
		focus_default()
	else:
		_refresh()
	_reset()

func _bounds() -> Rect2:
	var bounds := Rect2(_positions.attack, Vector2.ZERO)
	for id in _nodes:
		var node: Button = _nodes[id]
		if node.visible:
			bounds = bounds.expand(_positions[id])
	return bounds

# Frame sizes are not uniformly scaled by the camera. Measure
# the live controls after applying each candidate zoom, in view coordinates.
func _fit_screen_bounds() -> Rect2:
	var to_view: Transform2D = _view.get_global_transform().affine_inverse()
	var center: Vector2 = _pan + _positions.attack * _zoom
	var bounds := Rect2(center, Vector2.ZERO)
	for id in _nodes:
		var node: Button = _nodes[id]
		if not node.visible:
			continue
		bounds = bounds.merge(to_view * node.get_global_rect())
	for path in _edges.render_paths():
		for point in path.points:
			bounds = bounds.expand(_pan + (point as Vector2) * _zoom)
	return bounds.grow(T.EDGE_WIDTH * _zoom / 2.0 + 2.0)

func _fit() -> void:
	_auto_frame = true
	_frame_all = true
	if not is_instance_valid(_view) or not _positions.has("attack") or _view.size.x <= 0 or _view.size.y <= 0:
		return
	var bounds: Rect2 = _bounds()
	var available: Vector2 = (_view.size - Vector2.ONE * 2 * T.GAP).max(Vector2.ONE)
	var extent: Vector2 = bounds.size.max(Vector2.ONE)
	_zoom = clampf(minf(available.x / extent.x, available.y / extent.y), T.ZOOM_MIN, 1.0)
	_fitted = true
	# Only fit/reset explicitly change the camera. Refresh and purchases do not.
	for iteration in range(5):
		_pan = _view.size / 2 - bounds.get_center() * _zoom
		_apply_transform()
		var measured: Rect2 = _fit_screen_bounds()
		var ratio: float = minf(available.x / maxf(1.0, measured.size.x), available.y / maxf(1.0, measured.size.y))
		var next_zoom: float = clampf(_zoom * minf(1.0, ratio), T.ZOOM_MIN, 1.0)
		if absf(next_zoom - _zoom) < 0.0005 or iteration == 4:
			_pan += _view.size / 2.0 - measured.get_center()
			_apply_transform()
			break
		_zoom = next_zoom

func _reset() -> void:
	_auto_frame = true
	_frame_all = false
	if not is_instance_valid(_view) or not _positions.has("attack") or _view.size.x <= 0 or _view.size.y <= 0:
		return
	if _show_all:
		_fit()
		return
	_zoom = T.ZOOM_DEFAULT
	_pan = _view.size / 2.0 - _positions.attack * _zoom
	_fitted = true
	_apply_transform()

func _zoom_center(delta: float) -> void:
	_zoom_at(delta, _view.size / 2)

func _zoom_at(delta: float, pivot: Vector2) -> void:
	_auto_frame = false
	var local_point: Vector2 = (pivot - _pan) / _zoom
	_zoom = clampf(_zoom + delta, T.ZOOM_MIN, T.ZOOM_MAX)
	_pan = pivot - local_point * _zoom
	_apply_transform()

func _apply_transform() -> void:
	if not is_instance_valid(_content) or _view.size.x <= 0.0 or _view.size.y <= 0.0:
		return
	_pan.x = clampf(_pan.x, -GRAPH_SIZE.x * _zoom + T.PAN_MARGIN, maxf(T.PAN_MARGIN, _view.size.x - T.PAN_MARGIN))
	_pan.y = clampf(_pan.y, -GRAPH_SIZE.y * _zoom + T.PAN_MARGIN, maxf(T.PAN_MARGIN, _view.size.y - T.PAN_MARGIN))
	_content.scale = Vector2.ONE * _zoom
	_content.position = _pan
	_last_view_size = _view.size
	_update_graph_nodes()
	_position_detail()

# Snap only rendered control origins; keep the model positions, zoom and pan continuous.
# Godot reports canvas coordinates separately from the window stretch transform.
func _pixel_aligned_position(parent: Control, local_position: Vector2) -> Vector2:
	var window: Window = get_window()
	if window == null or not parent.is_inside_tree():
		return local_position
	var transform: Transform2D = window.get_stretch_transform() * parent.get_global_transform_with_canvas()
	if is_zero_approx(transform.determinant()):
		return local_position
	return transform.affine_inverse() * (transform * local_position).round()

# Keep the existing frame and artwork sizes while presenting icons only.
func _update_graph_nodes() -> void:
	if not is_instance_valid(_content):
		return
	var inverse: Vector2 = Vector2.ONE / _zoom
	for id in _nodes:
		var node: Button = _nodes[id]
		var target: Vector2 = (NODE_SIZE * _zoom).round().max(Vector2(T.NODE_MIN, T.NODE_MIN))
		var face: Face = _node_faces[id]
		var rank_text: String = String(node.get_meta(&"graph_rank", ""))
		face.present("", "", rank_text)
		node.custom_minimum_size = target
		node.scale = inverse
		node.size = target.max(node.get_combined_minimum_size())
		node.position = _pixel_aligned_position(_content, _positions[id] - node.size * inverse / 2.0)
		face.set_graph_compact(face.rank_is_external(node.size))
		_edges.frames[id] = Rect2(node.position, node.size * inverse)
	var window: Window = get_window()
	var physical_scale: float = window.get_stretch_transform().get_scale().y if window != null else 1.0
	_edges.frame_clearance = T.EDGE_WIDTH / 2.0 + 1.0 / (_zoom * maxf(physical_scale, 0.01))
	_edges.queue_redraw()

# Panel is a sibling of the clipped graph, never a child of the zoomed content.
# The original popup searches right, left, above, below in that order.
func _schedule_detail_layout() -> void:
	if _detail_layout_pending or not is_instance_valid(_details) or not _details.visible:
		return
	_detail_layout_pending = true
	_reflow_detail.call_deferred()

func _reflow_detail() -> void:
	_detail_layout_pending = false
	_position_detail()

func _position_detail() -> void:
	if not is_instance_valid(_details) or not _details.visible or _selected.is_empty() or _view.size.x < 1 or _view.size.y < 1:
		return
	var gap: float = T.GAP
	var bounds := Rect2(Vector2(gap, gap), _view.size - Vector2.ONE * gap * 2.0)
	var min_size: Vector2 = _details.get_combined_minimum_size()
	# Measure the visible content and actions, rather than reserve an arbitrary 340px.
	var desired: float = min_size.y + _detail_info.get_combined_minimum_size().y - _detail_scroll.get_combined_minimum_size().y
	var panel_size := Vector2(T.DETAIL, clampf(desired, min_size.y, maxf(min_size.y, bounds.size.y)))
	panel_size = panel_size.max(min_size)
	if not _details.size.is_equal_approx(panel_size):
		_details.size = panel_size
	var anchor: Vector2 = _pan + _positions[_selected] * _zoom
	var half: Vector2 = NODE_SIZE * _zoom / 2.0
	if _nodes.has(_selected):
		half = (_nodes[_selected] as Button).size / 2.0
	if not bounds.has_point(anchor):
		anchor = bounds.get_center()
	var max_pos: Vector2 = (bounds.end - panel_size).max(bounds.position)
	var centered: Vector2 = (anchor - panel_size / 2.0).clamp(bounds.position, max_pos)
	var candidates: Array[Vector2] = [
		Vector2(anchor.x + half.x + gap, centered.y),
		Vector2(anchor.x - half.x - gap - panel_size.x, centered.y),
		Vector2(centered.x, anchor.y - half.y - gap - panel_size.y),
		Vector2(centered.x, anchor.y + half.y + NODE_CAPTION.y + gap)
	]
	for point in candidates:
		if bounds.encloses(Rect2(point, panel_size)):
			_details.position = point.round()
			return
	var fallback: Vector2 = candidates[0] if anchor.x < bounds.get_center().x else candidates[1]
	_details.position = fallback.clamp(bounds.position, max_pos).round()

func _graph_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_zoom_at(T.ZOOM_STEP if event.button_index == MOUSE_BUTTON_WHEEL_UP else -T.ZOOM_STEP, event.position)
			_view.accept_event()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_pan_down = event.pressed
			_pan_start = event.position
			_pan_origin = _pan
			_view.accept_event()
	elif event is InputEventMouseMotion and _pan_down:
		if event.position.distance_to(_pan_start) >= T.TIGHT:
			_auto_frame = false
			_pan = _pan_origin + event.position - _pan_start
			_apply_transform()
		_view.accept_event()

func _ensure_visible(id: String) -> void:
	if not _nodes.has(id) or not _fitted or _layout_fit_pending:
		return
	var node: Button = _nodes[id]
	var region: Rect2 = _view.get_global_rect().grow(-T.GAP)
	if not region.encloses(node.get_global_rect()):
		_auto_frame = false
		_pan = _view.size / 2 - _positions[id] * _zoom
		_apply_transform()

func cancel_local() -> bool:
	if get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
		_moving = ""
		_refresh()
		return true
	if _pan_down or not _moving.is_empty():
		_pan_down = false
		_moving = ""
		_feedback.text = ""
		_refresh()
		return true
	if _details.visible:
		_close()
		return true
	return false

func clear_local() -> void:
	_pan_down = false
	_moving = ""
	if is_instance_valid(_feedback):
		_feedback.text = ""
	if is_instance_valid(_details):
		_refresh()
	if get_viewport().gui_is_dragging():
		get_viewport().gui_cancel_drag()
