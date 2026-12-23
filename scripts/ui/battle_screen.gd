extends "res://scripts/ui/phase6_screen.gd"
const Face = preload("res://scripts/ui/components/phase6_slot_face.gd")
const Health = preload("res://scripts/ui/components/phase6_health.gd")
const Combat = preload("res://scripts/world/combat_world.gd")
const CombatView = preload("res://scripts/world/combat_view.gd")
const WALL_EDGE := T.TIGHT
signal field_pointer(point: Vector2)
var _battlefield: Battlefield
var _combat_view: CombatView
var _world_viewport: SubViewport
var _view_rect := Rect2()
var _price_icon: Texture2D
var _world: TextureRect
var _hud: Control
var _group: HBoxContainer
var _status: PanelContainer
var _coin: Label
var _kills: Label
var _time: Label
var _boss_panel: Control
var _health: Health
var _header: HBoxContainer
var _stage_label: Label
var _cards: Array[VBoxContainer] = []
var _faces: Array[Face] = []
var _casts: Array[Button] = []
var _buys: Array[Button] = []
var _pending_buys: Dictionary = {}
var _geometry: Dictionary = {}
var _display: Dictionary = {}

func _ready() -> void:
	if model == null:
		return
	_world = $World
	_world_viewport = $World/WorldViewport
	_battlefield = $World/WorldViewport/Battlefield
	var definition := BattlefieldDefinition.load_definition(_data.get("battlefield_id", &"spring"), bool(_data.get("compact_field",false)))
	var environment := _battlefield.environment
	var candidate := environment.prepare_environment(definition,environment.pillar_id,environment.show_stones)
	if candidate == null or not _battlefield.configure(definition) or not environment.commit_environment(candidate):
		return
	_world.texture = _world_viewport.get_texture()
	super._ready()
	if _geometry.size() != 5:
		prepared = false

func apply_battlefield(value: Variant) -> bool:
	if not prepared or not is_inside_tree() or not is_instance_valid(_battlefield):
		return false
	var previous := _battlefield.definition
	var environment := _battlefield.environment
	var next := BattlefieldDefinition.load_definition(value, previous.compact)
	var candidate := environment.prepare_environment(next,environment.pillar_id,environment.show_stones)
	if candidate == null or not _battlefield.configure(next):
		return false
	var previous_geometry := _geometry.duplicate(true)
	var previous_view := _view_rect
	var previous_world := _world.get_rect()
	var controls: Array[Control] = [_header,_group,_status,_health,_notice,_feedback]
	var previous_rects: Array[Rect2] = []
	for control in controls:
		previous_rects.append(control.get_rect())
	if _try_relayout() and environment.commit_environment(candidate):
		if is_instance_valid(_combat_view):
			_combat_view.configure(_combat_view.combat,_battlefield.definition.id,model)
		return true
	# Restore both projected geometry and the actual controls on late failure.
	_battlefield.configure(previous)
	_geometry = previous_geometry
	_view_rect = previous_view
	_world.position = previous_world.position
	_world.size = previous_world.size
	for i in range(controls.size()):
		controls[i].position = previous_rects[i].position
		controls[i].size = previous_rects[i].size
	return false

func bind_combat(value: Combat) -> void:
	if not is_instance_valid(_battlefield):
		return
	if value == null:
		if is_instance_valid(_combat_view):
			_combat_view.configure(null,_battlefield.definition.id)
		return
	if not is_instance_valid(_combat_view):
		_combat_view = CombatView.new()
		_combat_view.name = "CombatView"
		_combat_view.z_index = 1
		_combat_view.environment = _battlefield.environment
		_battlefield.add_child(_combat_view)
		field_pointer.connect(_on_combat_pointer)
	_combat_view.configure(value,_battlefield.definition.id,model)
	_stage_label.text = "ST %02d" % value.stage
	_relayout()

func _on_combat_pointer(point: Vector2) -> void:
	if is_instance_valid(_combat_view) and _combat_view.combat != null and _combat_view.combat.matches_field(_battlefield.definition.id):
		if not _combat_view.combat.commands_locked():
			_combat_view.combat.player.set_aim(point)

func _exit_tree() -> void:
	if is_instance_valid(_world):
		_world.texture = null
	_battlefield = null
	_world_viewport = null
	super._exit_tree()

func _build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud = $Hud
	_boss_panel = Control.new()
	_boss_panel.name = "BossStatus"
	_boss_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_boss_panel)
	_boss_panel.draw.connect(_draw_boss)
	_price_icon = _hud.get_theme_icon("coin", &"Phase6Resources")
	_header = $Hud/Navigation
	_header.add_theme_constant_override("separation", T.GAP)
	_stage_label = UI.label(_header, "ST 01")
	_stage_label.add_theme_color_override("font_color",Color("#eac782"))
	_stage_label.add_theme_color_override("font_outline_color",Color("#202532"))
	_stage_label.add_theme_constant_override("outline_size",2)
	_first_focus = UI.role_button(_header, Text.get_text(&"UI_TREE"), func() -> void: intent.emit(&"skill_tree"), Vector2(T.BUTTON_MIN_WIDTH, T.BUTTON_HEIGHT), &"Phase6Command")
	UI.role_button(_header, Text.get_text(&"UI_PAUSE"), func() -> void: intent.emit(&"pause"), Vector2(T.BUTTON_MIN_WIDTH, T.BUTTON_HEIGHT), &"Phase6Command")
	_group = $Hud/Arsenal
	_group.add_theme_constant_override("separation", T.GAP)
	for i in range(6):
		var card := VBoxContainer.new()
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_theme_constant_override("separation", T.BUY_GAP)
		_group.add_child(card)
		var frame: Button = UI.role_button(card, "", _cast.bind(i), Vector2(slot_size(), slot_size()), &"Phase6Slot")
		_casts.append(frame)
		_faces.append(UI.slot_face(frame))
		var buy: Button = UI.role_button(card, "", _complete_buy.bind(i), Vector2(slot_size(), buy_height()), &"Phase6Buy")
		buy.button_down.connect(_begin_buy.bind(i))
		buy.add_theme_constant_override("h_separation", T.BUTTON_ICON_GAP)
		_buys.append(buy)
		_cards.append(card)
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

## Battle-local HUD geometry. Partial overrides remain supported.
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
	var field: Rect2 = value.get("playfield_rect", _view_rect)
	var hp: Rect2 = value.get("hp_rect", Rect2(field.position.x, field.end.y - T.HP_HEIGHT, field.size.x, T.HP_HEIGHT))
	var bay: Rect2 = value.get("right_bay", Rect2())
	var baseline: float = float(value.get("baseline", hp.position.y - T.HP_BORDER - WALL_EDGE))
	var center: float = float(value.get("center_x", field.get_center().x))
	if not _view_rect.encloses(field) or not field.encloses(hp) or (value.has("right_bay") and not field.encloses(bay)):
		return false
	if not is_instance_valid(_group) or hp.size.y < T.HP_HEIGHT:
		return false
	var safe := _view_rect.grow(-T.SAFE).intersection(field)
	var group_size := _group.get_combined_minimum_size()
	var group_height := maxf(slot_size() + T.BUY_GAP + buy_height(), group_size.y)
	if not safe.has_area() or safe.size.x < group_size.x or baseline < safe.position.y + group_height or baseline > hp.position.y - T.HP_BORDER:
		return false
	if center < field.position.x or center > field.end.x:
		return false
	var group_x := clampf(center - group_size.x / 2.0, safe.position.x, safe.end.x - group_size.x)
	var group := Rect2(Vector2(group_x, baseline - group_height), group_size)
	var status_size := _status.get_combined_minimum_size().max(Vector2(T.STATUS_WIDTH, group_height))
	var header := Rect2(Vector2.ZERO, _header.get_combined_minimum_size())
	# Keep navigation out of the enemy field whenever the left castle bay fits.
	var wall_y := _view_to_local_rect(_battlefield.get_hud_geometry().wall).position.y
	var caption_top := hp.position.y-_health.get_theme_default_font_size()-T.TIGHT
	var header_bottom := minf(minf(baseline,safe.end.y),caption_top)
	var lower_header := Rect2(Vector2(safe.position.x,maxf(wall_y,header_bottom-header.size.y)),header.size)
	if safe.encloses(lower_header) and not lower_header.intersects(group) and not lower_header.intersects(hp):
		header = lower_header
	else:
		header.position = Vector2(safe.end.x-header.size.x,safe.position.y)
	if bay.size.x < status_size.x or bay.size.y < status_size.y or bay.intersects(group) or bay.intersects(hp) or bay.intersects(header):
		bay = Rect2(Vector2(safe.end.x - status_size.x, group.position.y - status_size.y - T.GAP), status_size)
		if not safe.encloses(bay) or bay.intersects(header.grow(T.GAP)):
			return false
	if not field.encloses(header) or bay.intersects(header) or group.intersects(header) or hp.intersects(header):
		return false

	# Commit only after all controls fit, including the fallback status panel.
	_geometry = value.duplicate(true)
	_geometry["right_bay"] = bay
	_header.size = header.size
	_header.position = header.position
	_notice.position = safe.position
	_feedback.position = _notice.position + Vector2(0, _notice.get_combined_minimum_size().y + T.GAP)
	_health.position = hp.position
	_health.size = hp.size
	_group.size = group.size
	_group.position = group.position
	_status.size = bay.size
	_status.position = bay.position
	return true

func _relayout() -> void:
	_try_relayout()

func _try_relayout() -> bool:
	if not is_inside_tree() or not is_instance_valid(_group) or not is_instance_valid(_battlefield):
		return false
	var available := size if size.x > 0 and size.y > 0 else Battlefield.VIEW_SIZE
	var factor := minf(available.x / Battlefield.VIEW_SIZE.x, available.y / Battlefield.VIEW_SIZE.y)
	var dimensions := Battlefield.VIEW_SIZE * factor
	var previous_view := _view_rect
	_view_rect = Rect2((available - dimensions) / 2.0, dimensions)
	var projected := _battlefield.get_hud_geometry()
	var field := _view_to_local_rect(projected.display)
	var hp := Rect2(field.position.x, field.end.y - T.HP_HEIGHT, field.size.x, T.HP_HEIGHT)
	var baseline := minf(roundf(_view_to_local_rect(projected.wall).end.y), hp.position.y - T.HP_BORDER) - WALL_EDGE
	var group_height := maxf(slot_size() + T.BUY_GAP + buy_height(), _group.get_combined_minimum_size().y)
	var height := maxf(group_height, _status.get_combined_minimum_size().y)
	var towers: PackedFloat32Array = projected.towers
	var left := _view_rect.position.x + towers[2] * factor + T.GAP
	var right := _view_rect.position.x + towers[3] * factor - T.GAP
	var safe := field.grow(-T.SAFE)
	# The safe rectangle is horizontal only at the bottom: the baseline is fixed.
	var bay := Rect2(maxf(left, safe.position.x), baseline - height, minf(right, safe.end.x) - maxf(left, safe.position.x), height)
	if bay.size.x <= 0.0:
		bay = Rect2(field.position.x, field.position.y, 1, 1)
	if not set_geometry({"playfield_rect": field, "hp_rect": hp, "right_bay": bay, "baseline": baseline, "center_x": field.get_center().x}):
		_view_rect = previous_view
		return false
	_world.position = _view_rect.position
	_world.size = _view_rect.size
	return true

func _view_to_local_rect(rect: Rect2) -> Rect2:
	var scale_factor := _view_rect.size / Battlefield.VIEW_SIZE
	return Rect2(_view_rect.position + rect.position * scale_factor, rect.size * scale_factor)

func field_point_at(local_point: Vector2) -> Variant:
	if not is_instance_valid(_battlefield) or not local_point.is_finite() or not _view_rect.has_point(local_point):
		return null
	var view_point := (local_point - _view_rect.position) * Battlefield.VIEW_SIZE / _view_rect.size
	if not _battlefield.contains_view_point(view_point):
		return null
	return _battlefield.view_to_field(view_point)

func _unhandled_input(event: InputEvent) -> void:
	if not prepared or not is_visible_in_tree() or not can_process() or not bool(_display.get("interactive", false)) or bool(_display.get("settling", false)):
		return
	var point: Vector2
	if event is InputEventMouseMotion and event.device != -1:
		point = event.position
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT and event.device != -1:
		point = event.position
	elif event is InputEventScreenTouch and event.pressed and event.device != -1:
		point = event.position
	else:
		return
	var local_point := get_global_transform_with_canvas().affine_inverse() * point
	for control: Control in [_header, _group, _status, _health, _notice, _feedback]:
		if control.visible and control.get_rect().has_point(local_point):
			return
	var caption_area := Rect2(_health.position - Vector2(0, _health.get_theme_default_font_size() + T.TIGHT), Vector2(_health.size.x, _health.get_theme_default_font_size() + T.TIGHT))
	if caption_area.has_point(local_point):
		return
	if is_instance_valid(_boss_panel) and _boss_panel.visible and _boss_panel_rect().has_point(local_point):
		return
	var field_point: Variant = field_point_at(local_point)
	if field_point != null:
		field_pointer.emit(field_point)
		get_viewport().set_input_as_handled()

func _refresh() -> void:
	_display = model.snapshot()
	if is_instance_valid(_first_focus):
		(_first_focus as Button).disabled = bool(_display.get("settling",false))
	for i in range(6):
		var id: String = _display.slots[i]
		_cards[i].visible = true
		var locked: bool = i >= int(_display.capacity)
		_casts[i].disabled = locked or id.is_empty()
		if id.is_empty():
			_faces[i].set_artwork(null)
			_faces[i].present(str(i + 1), Text.get_text(&"P6_LOCKED" if locked else &"P6_EMPTY"), "")
			_casts[i].tooltip_text = Text.get_text(&"P6_LOCKED" if locked else &"P6_EMPTY")
			_buys[i].text = "-"
			_buys[i].icon = null
			_buys[i].disabled = true
			continue
		var bonus: int = int(_display.bonus.get(id, 0))
		_faces[i].set_artwork(UI.artwork_of(model, id))
		var cd: float = float(_display.cooldowns.get(id, 0.0))
		var cast_reason: StringName = model.cast_reason(i)
		_faces[i].present(str(i + 1), UI.compact_name(model, id), "%ds" % ceili(cd) if cd > 0.0 else Text.get_text(&"P6_CAST_READY") if cast_reason.is_empty() else Text.get_text(&"P6_CAST_WAIT"), true)
		_casts[i].disabled = not cast_reason.is_empty()
		_casts[i].tooltip_text = "%s · %s" % [UI.name_of(model, id), ("%.2fs" % cd) if cd > 0.0 else Text.get_text(cast_reason) if not cast_reason.is_empty() else Text.get_text(&"P6_CAST_READY")]
		var reason: StringName = model.upgrade_reason(i)
		_buys[i].text = Text.get_text(&"P6_MAX") if reason == &"P6_MAX" else str(model.price(id, bonus))
		_buys[i].icon = null if reason == &"P6_MAX" else _price_icon
		_buys[i].disabled = not reason.is_empty()
		_buys[i].tooltip_text = "%s · +%d/%d · %s" % [UI.name_of(model, id), bonus, int(model.definition(id).extra), Text.get_text(reason) if not reason.is_empty() else str(model.price(id, bonus))]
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

func _cast(i: int) -> void:
	_show_result(model.cast(i, _display.slots[i], int(_display.revision)))

func clear_local() -> void:
	_pending_buys.clear()

func _unhandled_key_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or not event is InputEventKey or not event.pressed or event.echo:
		return
	for i in range(6):
		if event.is_action_pressed(StringName("skill_cast_%d" % (i + 1))):
			_cast(i)
			get_viewport().set_input_as_handled()
			return

func _process(_delta: float) -> void:
	if is_instance_valid(_boss_panel):
		var active := is_instance_valid(_combat_view) and _combat_view.combat != null and _combat_view.combat.matches_field(_battlefield.definition.id) and _combat_view.combat.sim.boss_id != 0
		_boss_panel.visible = active
		(_time.get_parent().get_child(1) as Label).text = Text.get_text(&"P6_ELAPSED_TIME" if active else &"P6_TIME")
		if active:
			_boss_panel.queue_redraw()

func _boss_panel_rect() -> Rect2:
	var field := _view_to_local_rect(_battlefield.display)
	return Rect2(field.position+Vector2(12,10),Vector2(minf(340,field.size.x*0.39),58))

func _draw_boss() -> void:
	if not is_instance_valid(_combat_view) or _combat_view.combat == null:
		return
	var sim := _combat_view.combat.sim
	var b := sim.boss_status()
	if b.is_empty():
		return
	var panel_rect := _boss_panel_rect()
	var origin := panel_rect.position
	var width := panel_rect.size.x
	var panel := _boss_panel
	var font := _time.get_theme_font("font")
	var seconds := sim.display_seconds()
	panel.draw_rect(Rect2(origin,Vector2(width,58)),Color("#17192aec"))
	panel.draw_rect(Rect2(origin,Vector2(3,58)),Color("#f59b75"))
	var title := "%s   %d / %d" % [b.name,ceili(b.hp),b.max_hp]
	panel.draw_string(font,origin+Vector2(10,17),title,HORIZONTAL_ALIGNMENT_LEFT,width-18,14,Color("#ffe8c6"))
	var bar := Rect2(origin+Vector2(10,23),Vector2(width-20,9))
	panel.draw_rect(bar,Color("#413043"))
	panel.draw_rect(Rect2(bar.position,Vector2(bar.size.x*b.hp/b.max_hp,9)),Color("#ef6377"))
	for pct: float in b.thresholds:
		var tick := bar.position+Vector2(bar.size.x*pct/100.0,0)
		panel.draw_line(tick,tick+Vector2(0,9),Color.WHITE,2)
	var info := Text.get_text(&"UI_BOSS_STATUS") % [b.guards,ceili(b.shield),floori(seconds/60.0),seconds%60]
	panel.draw_string(font,origin+Vector2(10,50),info,HORIZONTAL_ALIGNMENT_LEFT,width-18,13,Color("#aeeaff"))
