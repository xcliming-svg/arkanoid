extends "res://scripts/ui/phase6_screen.gd"
const Face = preload("res://scripts/ui/components/phase6_slot_face.gd")
const Health = preload("res://scripts/ui/components/phase6_health.gd")
const Backdrop = preload("res://scripts/ui/components/phase6_battle_backdrop.gd")
const WALL_CAP := Backdrop.CAP_HEIGHT
const WALL_EDGE := T.TIGHT
var _backdrop: Backdrop
var _price_icon: Texture2D
var _world: ColorRect
var _hud: Control
var _group: HBoxContainer
var _status: PanelContainer
var _coin: Label
var _kills: Label
var _time: Label
var _health: Health
var _header: HBoxContainer
var _footer: Label
var _cards: Array[VBoxContainer] = []
var _faces: Array[Face] = []
var _wall_face: Face
var _buys: Array[Button] = []
var _pending_buys: Dictionary = {}
var _wall: VBoxContainer
var _wall_mode: Button
var _wall_build_status: Label
var _wall_buy: Button
var _geometry: Dictionary = {}
var _display: Dictionary = {}

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_world = $World
	_world.color = T.WORLD
	_world.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_backdrop = $LayoutGeometry
	_backdrop.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_hud = $Hud
	_price_icon = _hud.get_theme_icon("coin", &"Phase6Resources")
	_header = $Hud/Navigation
	_header.add_theme_constant_override("separation", T.GAP)
	_first_focus = UI.role_button(_header, Text.get_text(&"UI_TREE"), func() -> void: intent.emit(&"skill_tree"), Vector2(T.BUTTON_MIN_WIDTH, T.BUTTON_HEIGHT), &"Phase6Command")
	UI.role_button(_header, Text.get_text(&"UI_PAUSE"), func() -> void: intent.emit(&"pause"), Vector2(T.BUTTON_MIN_WIDTH, T.BUTTON_HEIGHT), &"Phase6Command")
	_footer = UI.label(_hud, Text.get_text(&"P6_WORLD_PENDING"))
	_footer.add_theme_color_override("font_color", T.MUTED)
	_group = $Hud/Arsenal
	_group.add_theme_constant_override("separation", T.GAP)
	for i in range(6):
		var card := VBoxContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_constant_override("separation", T.BUY_GAP)
		_group.add_child(card)
		var frame: PanelContainer = UI.panel(card)
		frame.theme_type_variation = &"Phase6SlotFrame"
		frame.custom_minimum_size = Vector2(slot_size(), slot_size())
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_faces.append(UI.slot_face(frame))
		var buy: Button = UI.role_button(card, "", _complete_buy.bind(i), Vector2(slot_size(), buy_height()), &"Phase6Buy")
		buy.button_down.connect(_begin_buy.bind(i))
		buy.add_theme_constant_override("h_separation", T.BUTTON_ICON_GAP)
		_buys.append(buy)
		_cards.append(card)
	_wall = VBoxContainer.new()
	_wall.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var wall_gap := Control.new()
	wall_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	wall_gap.name = "WallGap"
	wall_gap.custom_minimum_size.x = T.WALL_GAP - 2 * T.GAP
	_group.add_child(wall_gap)
	_group.add_child(_wall)
	_wall.add_theme_constant_override("separation", T.BUY_GAP)
	_wall_mode = UI.role_button(_wall, "", _toggle_wall, Vector2(slot_size(), slot_size()), &"Phase6Slot")
	_wall_mode.clip_text = true
	_wall_face = UI.slot_face(_wall_mode)
	# Preserve the explicit building caption without consuming the artwork area.
	_wall_build_status = UI.label(_wall_mode, Text.get_text(&"P6_BUILD_EXIT_SHORT"))
	_wall_build_status.theme_type_variation = &"Phase6GraphCaption"
	_wall_build_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wall_build_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_wall_build_status.offset_top = -T.STATUS_ROW
	_wall_build_status.offset_bottom = -T.MICRO
	_wall_build_status.hide()
	_wall_buy = UI.role_button(_wall, "", _buy_wall, Vector2(slot_size(), buy_height()), &"Phase6Buy")
	_wall_buy.add_theme_constant_override("h_separation", T.BUTTON_ICON_GAP)
	_status = UI.panel(_hud)
	_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status.theme_type_variation = &"Phase6Status"
	var rows := VBoxContainer.new()
	rows.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rows.add_theme_constant_override("separation", T.STATUS_GAP)
	_status.add_child(rows)
	_coin = UI.status_row(rows, Text.get_text(&"P6_COINS"), "", "coin")
	_coin.add_theme_color_override("font_color", T.COIN)
	_kills = UI.status_row(rows, Text.get_text(&"P6_KILLS"), "", "kills")
	_time = UI.status_row(rows, Text.get_text(&"P6_TIME"), "", "time")
	_health = Health.new()
	_hud.add_child(_health)
	_feedback = UI.label(_hud, "")
	_notice = UI.label(_hud, "")
	theme_changed.connect(_on_ui_theme_changed)

func _on_ui_theme_changed() -> void:
	if prepared:
		_relayout.call_deferred()

## Viewport-space provider. Real world may replace these defaults.
func set_geometry(value: Dictionary) -> bool:
	for key in ["playfield_rect", "hp_rect", "right_bay"]:
		if value.has(key):
			if not value[key] is Rect2:
				return false
			var rect: Rect2 = value[key]
			if not rect.position.is_finite() or not rect.size.is_finite() or rect.size.x <= 0.0 or rect.size.y <= 0.0:
				return false
	for key in ["baseline", "center_x"]:
		if value.has(key):
			if not (value[key] is float or value[key] is int) or not is_finite(float(value[key])):
				return false
	_geometry = value.duplicate(true)
	_relayout()
	return true

func _relayout() -> void:
	if not is_instance_valid(_group):
		return
	var safe := Rect2(Vector2(T.SAFE, T.SAFE), size - Vector2(T.SAFE * 2, T.SAFE * 2))
	if safe.size.x <= 0 or safe.size.y <= T.SLOT + T.BUTTON_HEIGHT:
		return
	var viewport := Rect2(Vector2.ZERO, size)
	var field: Rect2 = _geometry.get("playfield_rect", viewport)
	if not viewport.encloses(field):
		field = viewport
	_world.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	_world.position = field.position
	_world.size = field.size
	_header.size = _header.get_combined_minimum_size()
	_header.position = Vector2(safe.end.x - _header.size.x, safe.position.y)
	_footer.position = safe.position
	_footer.visible = _geometry.is_empty()
	_notice.position = safe.position + Vector2(0, _footer.get_combined_minimum_size().y + T.GAP)
	_feedback.position = _notice.position + Vector2(0, _notice.get_combined_minimum_size().y + T.GAP)
	# The wall preview responds to shared component height and world-space baseline.
	# Original spring coordinates are observation only, not required product coordinates.
	var group_height: float = slot_size() + T.BUY_GAP + buy_height()
	var minimum_bottom: float = safe.position.y + group_height
	var fallback_hp := Rect2(0, size.y - T.HP_HEIGHT, size.x, T.HP_HEIGHT)
	if fallback_hp.position.y - T.HP_BORDER < minimum_bottom:
		return
	var hp_rect: Rect2 = _geometry.get("hp_rect", fallback_hp)
	if not viewport.encloses(hp_rect) or hp_rect.size.y < T.HP_HEIGHT or hp_rect.position.y - T.HP_BORDER < minimum_bottom:
		hp_rect = fallback_hp
	var maximum_bottom: float = hp_rect.position.y - T.HP_BORDER
	var bottom: float = clampf(float(_geometry.get("baseline", maximum_bottom - WALL_EDGE)), minimum_bottom, maximum_bottom)
	var center: float = float(_geometry.get("center_x", field.get_center().x))
	_health.position = hp_rect.position
	_health.size = hp_rect.size
	var group_size: Vector2 = _group.get_combined_minimum_size()
	_group.size = group_size
	_group.position = Vector2(clampf(center - group_size.x / 2, safe.position.x, maxf(safe.position.x, safe.end.x - group_size.x)), bottom - group_height)
	var wall_bottom: float = bottom + WALL_EDGE
	var wall_top: float = bottom - group_height - WALL_EDGE - WALL_CAP
	var towers := PackedFloat32Array([size.x * 32.0 / 1024.0, size.x * 288.0 / 1024.0, size.x * 736.0 / 1024.0, size.x * 992.0 / 1024.0])
	_backdrop.present(wall_top, wall_bottom, towers, _geometry.is_empty())
	var status_size: Vector2 = _status.get_combined_minimum_size().max(Vector2(T.STATUS_WIDTH, group_height))
	var bay: Rect2 = _geometry.get("right_bay", Rect2(towers[2] + Backdrop.SHAFT_HALF, wall_top + WALL_CAP, towers[3] - towers[2] - 2.0 * Backdrop.SHAFT_HALF, wall_bottom - wall_top - WALL_CAP))
	if viewport.encloses(bay) and bay.size.x >= status_size.x and bay.size.y >= status_size.y and not bay.intersects(_group.get_rect()):
		_status.size = bay.size
		_status.position = bay.position
	else:
		_status.size = status_size
		_status.position = Vector2(safe.end.x - status_size.x, maxf(safe.position.y + T.BUTTON_HEIGHT + T.GROUP_GAP, _group.position.y - status_size.y - T.GAP))

func _refresh() -> void:
	_display = model.snapshot()
	for i in range(6):
		var id: String = _display.slots[i]
		_cards[i].visible = not id.is_empty()
		if id.is_empty():
			_faces[i].set_artwork(null)
			_faces[i].present("", "", "")
			(_faces[i].get_parent() as Control).tooltip_text = ""
			continue
		var bonus: int = int(_display.bonus.get(id, 0))
		_faces[i].set_artwork(UI.artwork_of(model, id))
		_faces[i].present(str(i + 1), UI.compact_name(model, id), "+%d" % bonus, true)
		(_faces[i].get_parent() as Control).tooltip_text = UI.name_of(model, id)
		var reason: StringName = model.upgrade_reason(i)
		_buys[i].text = Text.get_text(&"P6_MAX") if reason == &"P6_MAX" else str(model.price(id, bonus))
		_buys[i].icon = null if reason == &"P6_MAX" else _price_icon
		_buys[i].disabled = not reason.is_empty()
		_buys[i].tooltip_text = "%s · +%d/%d · %s" % [UI.name_of(model, id), bonus, int(model.definition(id).extra), Text.get_text(reason) if not reason.is_empty() else str(model.price(id, bonus))]
	_wall.visible = model.rank("wallUnlock") > 0
	var has_skills: bool = false
	for id in _display.slots:
		has_skills = has_skills or not String(id).is_empty()
	var wall_gap: Control = _group.get_node("WallGap") as Control
	wall_gap.visible = _wall.visible and has_skills
	_wall_face.set_artwork(UI.artwork_of(model, "wall") if _wall.visible else null)
	_wall_face.present("B", Text.get_text(&"P6_BUILD_EXIT_SHORT" if _display.building else &"P6_WALL"), str(_display.stock))
	_wall_build_status.visible = _wall.visible and _display.building
	_wall_mode.tooltip_text = Text.get_text(&"P6_BUILD_EXIT") if _display.building else Text.get_text(&"P6_WALL") + " [B]"
	_wall_mode.mouse_default_cursor_shape = Control.CURSOR_CROSS if _display.building else Control.CURSOR_POINTING_HAND
	_wall_mode.toggle_mode = true
	_wall_mode.set_pressed_no_signal(_display.building)
	_wall_mode.disabled = _display.ended
	_wall_buy.text = Text.get_text(&"P6_MAX") if model.wall_pack() == 0 else str(model.wall_pack())
	_wall_buy.icon = null if model.wall_pack() == 0 else _price_icon
	_wall_buy.disabled = _display.ended or model.wall_pack() == 0 or _display.coins < model.wall_pack()
	var wall_reason: StringName = &"P6_ENDED" if _display.ended else &"P6_MAX" if model.wall_pack() == 0 else &"P6_POOR" if _display.coins < model.wall_pack() else &""
	_wall_buy.tooltip_text = "%s · %s" % [Text.get_text(&"P6_WALL"), Text.get_text(wall_reason) if not wall_reason.is_empty() else str(model.wall_pack())]
	_coin.text = str(_display.coins)
	_kills.text = str(_display.kills)
	_time.text = "%02d:%02d" % [int(float(_display.seconds) / 60.0), int(_display.seconds) % 60]
	_health.present(float(_display.hp), float(_display.max_hp))
	_relayout.call_deferred()

func _begin_buy(i: int) -> void:
	var id: String = _display.slots[i]
	_pending_buys[i] = {"id": id, "bonus": int(_display.bonus.get(id, 0))}

func _complete_buy(i: int) -> void:
	var pending: Dictionary = _pending_buys.get(i, {})
	_pending_buys.erase(i)
	var id: String = _display.slots[i]
	# A shortcut may have bought the same offer while this button was held.
	if not pending.is_empty() and pending.id == id and pending.bonus == int(_display.bonus.get(id, 0)):
		_buy(i)

func _buy(i: int) -> void:
	_show_result(model.buy_upgrade(i, _display.slots[i], int(_display.revision)))

func _buy_wall() -> void:
	_show_result(model.buy_wall(int(_display.revision)))

func _toggle_wall() -> void:
	_show_result(model.set_building(not _display.building, int(_display.revision)))

func cancel_local() -> bool:
	if _display.get("building", false):
		_show_result(model.set_building(false, int(_display.revision)))
		return true
	return false

func clear_local() -> void:
	_pending_buys.clear()
	cancel_local()

func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode >= KEY_1 and event.keycode <= KEY_6:
		_buy(int(event.keycode - KEY_1))
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_B and _wall.visible:
		_toggle_wall()
		get_viewport().set_input_as_handled()
