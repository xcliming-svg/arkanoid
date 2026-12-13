extends SceneTree
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const FontScale = preload("res://scripts/ui/components/phase6_font_scale.gd")
const SharedUI = preload("res://scripts/ui/components/phase6_ui.gd")
const SplitFrame = preload("res://scripts/ui/components/phase6_split_frame.gd")
const Face = preload("res://scripts/ui/components/phase6_slot_face.gd")
const Gallery = preload("res://tests/ui/ui_gallery.tscn")
const GalleryScript = preload("res://tests/ui/ui_gallery.gd")
const Fixture = preload("res://tests/ui/phase6_fixture.gd")
const App = preload("res://scripts/main.gd")
const MainScene = preload("res://scenes/main.tscn")
const Store = preload("res://scripts/persistence/json_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
const BattleScreen = preload("res://scripts/ui/battle_screen.gd")
const TreeScreen = preload("res://scripts/ui/skill_tree_screen.gd")
const LayoutMap = preload("res://assets/ui/data/skill_map.gd")
const GraphEdges = preload("res://scripts/ui/components/phase6_graph_edges.gd")
const LegionCatalog = preload("res://scripts/legion/legion_catalog.gd")
const LegionRuntime = preload("res://scripts/legion/battle_runtime.gd")
const Battlefield = preload("res://scripts/world/battlefield_definition.gd")
const LegionUnit = preload("res://scripts/legion/enemy_state.gd")
var _out: String = "res://build/ui_standard_l1"
var gallery: GalleryScript
var failed: int = 0
var passed: int = 0
var assertions: Array[Dictionary] = []
var web_geometry: Dictionary = {}
var clean_opt_measurements: Array[Dictionary] = []
var _rendering_capture: bool = false

func _initialize() -> void:
	var loop: String = OS.get_environment("ARKANOID_UI_QA_LOOP")
	if loop in ["1", "2", "3", "4", "5", "6", "7", "8", "9", "10", "11"]:
		_out = "res://build/ui_standard_l" + loop
	elif loop == "final":
		_out = "res://build/ui_standard_final"
	elif loop == "v5":
		_out = "res://build/v5_acceptance"
	elif loop in ["guiassets_before", "guiassets_after"]:
		_out = "res://build/ui_" + loop
	elif loop in ["rendering_before", "rendering_after", "rendering_after_retry1"]:
		_rendering_capture = true
		_out = "res://build/ui_rendering_quality/" + loop.trim_prefix("rendering_") + "/native"
	call_deferred("_run")

func check(condition: bool, name: String) -> void:
	assertions.append({"name": name, "passed": condition})
	if condition:
		passed += 1
		print("PHASE6_NATIVE_PASS ", name)
	else:
		failed += 1
		printerr("PHASE6_NATIVE_FAIL ", name)

func settle() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func capture(name: String) -> void:
	await settle()
	var img: Image = root.get_texture().get_image()
	check(img != null and not img.is_empty() and img.save_png(_out.path_join(name + ".png")) == OK, "capture " + name)
	if img != null:
		print("PHASE6_NATIVE_CAPTURE ", _out.path_join(name + ".png"), " window=", root.size, " image=", img.get_size(), " locale=", TranslationServer.get_locale())
		if _rendering_capture:
			_write_rendering_metadata(name, img.get_size())

func _rendering_controls(node: Node, rows: Array[Dictionary]) -> void:
	if node is Control and node.is_visible_in_tree():
		var control := node as Control
		if not control.theme_type_variation.is_empty() or control is BaseButton or control is Slider or control is ScrollBar or control is PanelContainer:
			var transform: Transform2D = control.get_global_transform_with_canvas()
			var item: Dictionary = {"path": str(control.get_path()), "class": control.get_class(), "role": str(control.theme_type_variation), "size": [control.size.x, control.size.y], "canvas_origin": [transform.origin.x, transform.origin.y], "canvas_basis": [[transform.x.x, transform.x.y], [transform.y.x, transform.y.y]], "texture_filter": int(control.texture_filter), "focus": control.has_focus(), "modulate": control.modulate.to_html(), "self_modulate": control.self_modulate.to_html()}
			if control is BaseButton:
				var button := control as BaseButton
				item.merge({"draw_mode": int(button.get_draw_mode()), "disabled": button.disabled, "pressed": button.button_pressed, "hovered": button.is_hovered()})
			rows.append(item)
	if node is TreeScreen:
		var tree := node as TreeScreen
		rows.append({"path": str(tree.get_path()), "graph_zoom": tree._zoom, "graph_pan": [tree._pan.x, tree._pan.y]})
	for child in node.get_children():
		_rendering_controls(child, rows)

func _write_rendering_metadata(name: String, image_size: Vector2i) -> void:
	var controls: Array[Dictionary] = []
	_rendering_controls(root, controls)
	var screen: int = DisplayServer.window_get_current_screen()
	var visible: Rect2 = root.get_visible_rect()
	var stretch: Transform2D = root.get_stretch_transform()
	var data: Dictionary = {"capture": name, "window": [root.size.x, root.size.y], "image": [image_size.x, image_size.y], "logical": [root.content_scale_size.x, root.content_scale_size.y], "viewport_rect": [visible.position.x, visible.position.y, visible.size.x, visible.size.y], "stretch_origin": [stretch.origin.x, stretch.origin.y], "stretch_basis": [[stretch.x.x, stretch.x.y], [stretch.y.x, stretch.y.y]], "screen_index": screen, "screen_dpi_reported": DisplayServer.screen_get_dpi(screen), "screen_scale_reported": DisplayServer.screen_get_scale(screen), "display_server": DisplayServer.get_name(), "locale": TranslationServer.get_locale(), "fixture": gallery.fixture_kind if is_instance_valid(gallery) else null, "controls": controls}
	var file: FileAccess = FileAccess.open(_out.path_join(name + ".metrics.json"), FileAccess.WRITE)
	check(file != null, "render metadata " + name)
	if file != null:
		file.store_string(JSON.stringify(data, "\t"))
		file.close()

func _shared_style_audit(theme: Theme) -> void:
	var focus: StyleBox = theme.get_stylebox(&"focus", &"Phase6Button")
	for role in [&"Phase6Slot", &"Phase6Buy", &"Phase6Command", &"Phase6Compact", &"Phase6MenuButton", &"Phase6IconButton"]:
		var padding: int = T.SLOT_INSET if role == &"Phase6Slot" else T.BUTTON_COMPACT_PADDING if role in [&"Phase6Buy", &"Phase6Compact", &"Phase6IconButton"] else T.BUTTON_PADDING
		var frames: Array[StyleBox] = []
		for state in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			var frame: StyleBoxTexture = SharedUI.source_frame(theme.get_stylebox(state, role))
			check(frame != null and frame.texture != null and is_equal_approx(frame.get_margin(SIDE_LEFT), padding) and is_equal_approx(frame.get_margin(SIDE_RIGHT), padding) and is_equal_approx(frame.get_margin(SIDE_TOP), T.TIGHT) and is_equal_approx(frame.get_margin(SIDE_BOTTOM), T.TIGHT), "shared state frame/insets " + String(role) + "/" + String(state))
			var installed: StyleBox = theme.get_stylebox(state, role)
			check(frame != null and installed.get_minimum_size().is_equal_approx(frame.get_minimum_size()) and is_equal_approx(installed.get_margin(SIDE_LEFT), padding) and is_equal_approx(installed.get_margin(SIDE_RIGHT), padding) and is_equal_approx(installed.get_margin(SIDE_TOP), T.TIGHT) and is_equal_approx(installed.get_margin(SIDE_BOTTOM), T.TIGHT), "installed state geometry " + String(role) + "/" + String(state))
			if role == &"Phase6Slot":
				check(installed is SplitFrame, "procedural split frame installed " + String(state))
			frames.append(installed)
		check(frames[0] != frames[1] and frames[0] != frames[2] and frames[0] != frames[4] and theme.get_stylebox(&"focus", role) == focus, "shared state identity and focus " + String(role))
	# The imported roles must resolve the actual approved textures, not fallbacks.
	var families: Dictionary = {
		&"Phase6Button": "button", &"Phase6Command": "resume", &"Phase6MenuButton": "resume",
		&"Phase6Compact": "button", &"Phase6IconButton": "button", &"Phase6Buy": "buy"
	}
	var approved_root: String = "res://assets/ui/approved/guiassets/"
	for role: StringName in families:
		var family: String = families[role]
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			var frame: StyleBoxTexture = SharedUI.source_frame(theme.get_stylebox(state, role))
			var suffix: String = "pressed" if state == &"hover_pressed" else String(state)
			var expected_path: String = approved_root + family + "_" + suffix + ".png"
			check(frame != null and frame.texture != null and frame.texture.resource_path == expected_path, "GuiAssets imported role " + String(role) + "/" + String(state))
			if frame != null:
				var margins: Vector4 = Vector4(4, 4, 4, 4) if family == "buy" else Vector4(4, 3, 3, 3)
				check(is_equal_approx(frame.get_texture_margin(SIDE_LEFT), margins.x) and is_equal_approx(frame.get_texture_margin(SIDE_TOP), margins.y) and is_equal_approx(frame.get_texture_margin(SIDE_RIGHT), margins.z) and is_equal_approx(frame.get_texture_margin(SIDE_BOTTOM), margins.w), "GuiAssets nine-slice " + String(role) + "/" + String(state))
		var pressed: StyleBoxTexture = SharedUI.source_frame(theme.get_stylebox(&"pressed", role))
		var hover_pressed: StyleBoxTexture = SharedUI.source_frame(theme.get_stylebox(&"hover_pressed", role))
		check(pressed != null and hover_pressed != null and pressed != hover_pressed and pressed.texture == hover_pressed.texture, "GuiAssets pressed precedence " + String(role))
		check(theme.get_stylebox(&"focus", role) == focus, "GuiAssets separate keyboard focus " + String(role))
	var control_styles: Dictionary = {
		&"VScrollBar": {"scroll": "scroll_track", "scroll_focus": "scroll_track", "grabber": "scroll_grabber", "grabber_highlight": "scroll_hover", "grabber_pressed": "scroll_pressed"},
		&"HSlider": {"slider": "slider_track", "grabber_area": "slider_area", "grabber_area_highlight": "slider_area_hover"}
	}
	for role: StringName in control_styles:
		var mappings: Dictionary = control_styles[role]
		for state: String in mappings:
			var frame: StyleBoxTexture = SharedUI.source_frame(theme.get_stylebox(StringName(state), role))
			check(frame != null and frame.texture != null and frame.texture.resource_path == approved_root + String(mappings[state]) + ".png", "GuiAssets control style " + String(role) + "/" + state)
			if frame != null:
				check(is_equal_approx(frame.get_texture_margin(SIDE_LEFT), 2.0) and is_equal_approx(frame.get_texture_margin(SIDE_TOP), 2.0) and is_equal_approx(frame.get_texture_margin(SIDE_RIGHT), 2.0) and is_equal_approx(frame.get_texture_margin(SIDE_BOTTOM), 2.0), "GuiAssets control margins " + String(role) + "/" + state)
	var control_icons: Dictionary = {
		&"HSlider": {"grabber": "slider_grabber", "grabber_highlight": "slider_hover", "grabber_disabled": "slider_disabled"},
		&"CheckButton": {"checked": "toggle_checked", "unchecked": "toggle_unchecked", "checked_disabled": "toggle_checked_disabled", "unchecked_disabled": "toggle_unchecked_disabled"}
	}
	for role: StringName in control_icons:
		var mappings: Dictionary = control_icons[role]
		var expected_size: Vector2 = Vector2(14, 12) if role == &"HSlider" else Vector2(28, 14)
		for state: String in mappings:
			var icon: Texture2D = theme.get_icon(StringName(state), role)
			check(icon != null and icon.resource_path == approved_root + String(mappings[state]) + ".png" and icon.get_size() == expected_size, "GuiAssets control icon " + String(role) + "/" + state)
	for role in [&"Phase6SlotFrame", &"Phase6Detail", &"Phase6Status", &"Phase6MenuPanel"]:
		var expected: int = 0 if role == &"Phase6SlotFrame" else T.DETAIL_PADDING if role == &"Phase6Detail" else T.HUD_PADDING if role == &"Phase6Status" else T.MODAL_PADDING
		var panel: StyleBox = theme.get_stylebox(&"panel", role)
		check(panel is SplitFrame, "procedural panel corrected " + String(role))
		check(is_equal_approx(panel.get_margin(SIDE_LEFT), expected) and is_equal_approx(panel.get_margin(SIDE_RIGHT), expected) and is_equal_approx(panel.get_margin(SIDE_TOP), expected) and is_equal_approx(panel.get_margin(SIDE_BOTTOM), expected), "shared panel inset " + String(role))
	for foreground in [T.TEXT, T.MUTED, T.COIN]:
		for background in [T.WORLD, T.SURFACE, T.BAND]:
			var l1: float = foreground.srgb_to_linear().get_luminance()
			var l2: float = background.srgb_to_linear().get_luminance()
			check((maxf(l1, l2) + 0.05) / (minf(l1, l2) + 0.05) >= 4.5, "text contrast " + foreground.to_html(false) + "/" + background.to_html(false))

func _face_content(face: Face, label: String) -> void:
	if face._artwork_texture != null:
		var art: TextureRect = face._artwork
		var art_bounds := Rect2(Vector2.ONE * T.SLOT_INSET, face.size - Vector2.ONE * 2 * T.SLOT_INSET)
		check(face._key.visible and art.visible and not face._name.visible and face._value.visible, label + " artwork identity/index/value visible")
		check(art_bounds.encloses(art.get_rect()) and art_bounds.encloses(face._key.get_rect()) and art_bounds.encloses(face._value.get_rect()), label + " common artwork inset")
		check(not face._key.get_rect().intersects(face._value.get_rect()) and not face._key.get_rect().intersects(art.get_rect()) and not face._value.get_rect().intersects(art.get_rect()), label + " artwork/text no overlap")
		check(art.position.y - face._key.get_rect().end.y >= T.MICRO, label + " artwork/info row gap")
		check(art.texture == face._artwork_texture and art.size.x == art.size.y and art.size.x > 0 and art.size.x <= 40, label + " shared square identity fits")
		check(art.mouse_filter == Control.MOUSE_FILTER_IGNORE and art.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, label + " artwork input/filter")
		for item in [face._key, face._value]:
			var info: Label = item
			var font: Font = info.get_theme_font("font")
			check(font.get_string_size(info.text, HORIZONTAL_ALIGNMENT_LEFT, -1, info.get_theme_font_size("font_size")).x <= info.size.x + 0.01, label + " info fits " + info.text)
		return
	check(face._key.visible and face._name.visible and face._value.visible, label + " identity/index/value visible")
	var bounds := Rect2(Vector2.ONE * T.SLOT_INSET, face.size - Vector2.ONE * 2 * T.SLOT_INSET)
	check(bounds.encloses(face._name.get_rect()) and bounds.encloses(face._key.get_rect()) and bounds.encloses(face._value.get_rect()), label + " common inset")
	check(not face._key.get_rect().intersects(face._value.get_rect()) and not face._key.get_rect().intersects(face._name.get_rect()) and not face._value.get_rect().intersects(face._name.get_rect()), label + " no text overlap")
	check(is_equal_approx(face._name.position.y - face._key.get_rect().end.y, T.MICRO), label + " common text row gap")
	var font: Font = face._name.get_theme_font("font")
	var width: float = font.get_string_size(face._name.text, HORIZONTAL_ALIGNMENT_LEFT, -1, face._name.get_theme_font_size("font_size")).x
	check(width <= face._name.size.x + 0.01, label + " compact identity fits without clipping")

func _graph_bounds(tree: TreeScreen, tag: String) -> void:
	var region: Rect2 = tree._view.get_global_rect()
	check(region.encloses((tree._nodes.attack as Control).get_global_rect()), tag + " attack fully visible")
	var clipped: Array[String] = []
	for id in tree._nodes:
		var node: Button = tree._nodes[id]
		if not node.visible:
			continue
		if not region.encloses(node.get_global_rect()):
			clipped.append(id)
	check(clipped.is_empty(), tag + " visible graph nodes inside viewport " + str(clipped))
	_clean_opt_geometry(tree, tag, true)

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		printerr("Native display required")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(_out) != OK:
		quit(1)
		return
	gallery = Gallery.instantiate() as GalleryScript
	root.add_child(gallery)
	gallery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.size = Vector2i(1024, 576)
	gallery.set_chrome_visible(false)
	await settle()
	check(gallery.screen.prepared, "battle prepared")
	_shared_style_audit(gallery.theme)
	await capture("battle_empty")
	gallery.model = Fixture.source_preview()
	gallery.show_page("battle")
	await capture("matched_source_battle")
	var matched: BattleScreen = gallery.screen as BattleScreen
	for i in range(6):
		check(matched._faces[i]._artwork.texture == SharedUI.artwork_of(matched.model, matched.model.snapshot().slots[i]), "battle slot artwork ID " + str(i))
	check(matched.model.active_count() == 18 and matched.model.snapshot().capacity == 6, "V5 fully acquired fixture capacity")
	check(Rect2(Vector2.ZERO, matched.size).encloses(matched._status.get_rect()) and not matched._group.get_rect().intersects(matched._status.get_rect()), "shared HUD status inside safe layout and disjoint")
	check(is_equal_approx(matched._group.get_rect().get_center().x, matched.size.x / 2.0), "arsenal centered on world reference")
	check(matched._status.get_theme_stylebox("panel").get_margin(SIDE_LEFT) == T.HUD_PADDING, "HUD panel role padding")
	for i in range(6):
		var card: VBoxContainer = matched._cards[i]
		var face: Face = matched._faces[i]
		check(face.size.is_equal_approx(Vector2.ONE * T.SLOT) and face.mouse_filter == Control.MOUSE_FILTER_IGNORE, "shared passive slot face %d" % i)
		_face_content(face, "battle slot %d" % i)
		check(matched._buys[i].size.is_equal_approx(Vector2(T.SLOT, T.PURCHASE_HEIGHT)), "purchase role hit size %d" % i)
		check(is_equal_approx(matched._buys[i].position.y, T.SLOT + T.BUY_GAP), "shared slot/purchase gap %d" % i)
		if i > 0:
			check(is_equal_approx(card.position.x - matched._cards[i - 1].get_rect().end.x, T.GAP), "shared arsenal spacing %d" % i)
	gallery.show_page("skill_tree")
	await capture("matched_source_tree")
	var matched_tree: TreeScreen = gallery.screen as TreeScreen
	check(matched_tree._node_faces.attack._artwork.texture == SharedUI.artwork_of(matched_tree.model, "attack") and (matched_tree._nodes.attack as Control).mouse_filter == Control.MOUSE_FILTER_STOP, "attack artwork and interactive input")
	for i in range(6):
		check(matched_tree._loadout_faces[i]._artwork.texture == SharedUI.artwork_of(matched_tree.model, matched_tree.model.snapshot().slots[i]), "tree slot artwork ID " + str(i))
	matched_tree._fit()
	await settle()
	_graph_bounds(matched_tree, "growth explicit fit")
	for i in range(6):
		var slot: Button = matched_tree._slots[i]
		check(slot.size.is_equal_approx(Vector2.ONE * T.SLOT) and matched_tree._loadout_faces[i].size.is_equal_approx(slot.size), "shared interactive slot face %d" % i)
		_face_content(matched_tree._loadout_faces[i], "loadout slot %d" % i)
		if i > 0:
			check(is_equal_approx(slot.get_global_rect().position.x - matched_tree._slots[i - 1].get_global_rect().end.x, T.GAP), "shared loadout spacing %d" % i)
	check(matched_tree._details.get_theme_stylebox("panel").get_margin(SIDE_LEFT) == T.DETAIL_PADDING, "detail role padding")
	matched_tree._set_view(true)
	await capture("matched_source_tree_all")
	_graph_bounds(matched_tree, "all initial fit")
	matched_tree._select("fragp")
	await capture("matched_source_tree_detail")
	# Build a valid threshold fixture with exactly five distinct actives.
	var threshold = Fixture.create(0)
	threshold.credit_coins(10000)
	for id in ["attack", "crit", "size", "knock", "fire", "rate", "speed", "ice"]:
		check(threshold.buy_rank(id, int(threshold.snapshot().revision)).ok, "threshold fixture " + id)
	threshold.place_skill("crit", 0, -1, int(threshold.snapshot().revision))
	threshold.place_skill("ice", 2, -1, int(threshold.snapshot().revision))
	gallery.model = threshold
	gallery.show_page("skill_tree")
	await settle()
	matched_tree = gallery.screen as TreeScreen
	matched_tree._select("fire")
	await settle()
	var refund_before: Dictionary = threshold.snapshot()
	var paid: int = threshold.refund_value("fire")
	await _click(matched_tree._refund_button)
	var refunded: Dictionary = threshold.snapshot()
	check(refunded.coins == refund_before.coins + paid and threshold.rank("fire") == 0, "V5 actual refund receipt")
	check(refunded.capacity == 2 and refunded.slots[1] == "ice" and refunded.slots[2].is_empty() and matched_tree._slots[2].disabled, "V5 capacity shrink relocates overflow")
	matched_tree._close()
	await settle()
	var locked_before: Dictionary = threshold.snapshot()
	var locked_start: Vector2 = matched_tree._slots[0].get_global_rect().get_center()
	var locked_end: Vector2 = matched_tree._slots[2].get_global_rect().get_center()
	check(await _drag_begin(locked_start, locked_end), "V5 locked target pointer drag started")
	await _mouse_button(locked_end, false)
	await settle()
	check(threshold.snapshot() == locked_before, "V5 locked target rejects drop")
	await capture("tree_refund_capacity")
	gallery.model = Fixture.source_preview(true)
	gallery.show_page("battle")
	await capture("matched_source_battle_wall")
	var wall_battle: BattleScreen = gallery.screen as BattleScreen
	check(wall_battle._faces[5]._artwork.texture == SharedUI.artwork_of(wall_battle.model, "wallUnlock"), "V5 wall normal active artwork")
	var wall_before: Dictionary = wall_battle.model.snapshot()
	await _key(KEY_B)
	check(wall_battle.model.snapshot() == wall_before and not wall_battle.cancel_local(), "V5 removed B mode")
	await _battle_boundaries(wall_battle)
	await _remaining_battle_cases()
	gallery.set_fixture(1)
	await capture("battle_sparse")
	var sparse: BattleScreen = gallery.screen as BattleScreen
	var sparse_before: Dictionary = sparse.model.snapshot()
	for index in [1, 2, 4]:
		check(sparse._cards[index].visible and sparse._casts[index].disabled, "V5 sparse empty card " + str(index + 1))
		check(sparse._faces[index]._artwork.texture == null and not sparse._faces[index]._artwork.visible, "sparse card texture clear " + str(index))
	for key in [KEY_2, KEY_3, KEY_5]:
		await _key(key)
	check(sparse.model.snapshot() == sparse_before, "V04 actual empty index keys preserve sparse model")
	await _key(KEY_4)
	check(sparse.model.snapshot() == sparse_before, "V5 missing world rejects slot four without upgrade")
	var tight = Fixture.poor_wall()
	gallery.model = tight
	gallery.show_page("battle")
	await settle()
	var poor: BattleScreen = gallery.screen as BattleScreen
	var poor_before: Dictionary = poor.model.snapshot()
	check(poor._buys[0].disabled, "V5 actual poor purchase disabled")
	await _click_point(poor._buys[0].get_global_rect().get_center())
	await _key(KEY_1)
	check(poor.model.snapshot() == poor_before and not poor._feedback.text.is_empty(), "V5 poor click/key preserve model and feedback")
	await capture("battle_poor")
	gallery.set_fixture(2)
	for hp in [0.0, 1.0, 50.0, 99.0, 100.0]:
		gallery.model.set_health(hp, 100.0)
		await capture("battle_hp_" + str(int(hp)))
		_check_hp_pixels(gallery.screen as BattleScreen, hp / 100.0)
	await capture("battle_full")
	var full_battle: BattleScreen = gallery.screen as BattleScreen
	check(Rect2(Vector2.ZERO, full_battle.size).encloses(full_battle._status.get_rect()) and not full_battle._group.get_rect().intersects(full_battle._status.get_rect()), "V10 long number status fits")
	await _hp_input_probe(full_battle)
	full_battle.model.set_health(40.0, 200.0)
	await capture("battle_hp_damage_max")
	_check_hp_pixels(full_battle, 0.2)
	check(full_battle._health._hp == 40.0 and full_battle._health._maximum == 200.0, "V03 maximum update reaches rendered component")
	var health_before: Dictionary = full_battle.model.snapshot()
	full_battle.model.set_health(NAN, 200.0)
	full_battle.model.set_health(10.0, 0.0)
	await settle()
	check(full_battle.model.snapshot() == health_before and full_battle._health._hp == 40.0, "V03 invalid health retains display")
	full_battle.model.set_health(150.0, 200.0)
	await capture("battle_hp_recovery")
	_check_hp_pixels(full_battle, 0.75)
	gallery.show_page("skill_tree")
	await capture("tree_growth")
	var tree: TreeScreen = gallery.screen as TreeScreen
	tree._set_view(true)
	await capture("tree_all")
	_graph_bounds(tree, "all full fixture fit")
	var attack_node: Button = tree._nodes.attack
	check(attack_node.get_global_transform().get_scale().is_equal_approx(Vector2.ONE), "V08 fit keeps graph glyph scale 1")
	check(not attack_node.tooltip_text.is_empty() and attack_node.text.is_empty(), "V5 graph caption hidden and accessible tooltip")
	var pivot: Vector2 = tree._view.size / 2.0
	var map_point: Vector2 = (pivot - tree._pan) / tree._zoom
	tree._zoom_at(0.2, pivot)
	await settle()
	check((tree._pan + map_point * tree._zoom).is_equal_approx(pivot), "V08 zoom preserves pivot")
	check(attack_node.get_global_transform().get_scale().is_equal_approx(Vector2.ONE), "V08 zoom keeps graph glyph scale 1")
	tree._fit()
	tree._select("icicle")
	await capture("tree_detail")
	var selected_center: Vector2 = tree._pan + tree._positions.icicle * tree._zoom
	check(Rect2(Vector2.ZERO, tree._view.size).has_point(selected_center), "V08 detail keeps selected node visible")
	check(Rect2(Vector2.ZERO, tree._view.size).encloses(tree._details.get_rect()), "V08 detail inside graph region")
	check(not tree._details.get_rect().has_point(selected_center), "V08 adjacent detail does not cover selected node")
	var raster: FontScale = gallery.get_node("UIFontScale") as FontScale
	for res in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2048, 1152), Vector2i(853, 480), Vector2i(1024, 768)]:
		root.size = res
		await settle()
		var ratio: float = minf(float(root.size.x) / 1024.0, float(root.size.y) / 576.0)
		var fractional: bool = ratio < 1.0 or not is_equal_approx(ratio, roundf(ratio))
		var body: int = T.SMALL_BODY if ratio < 1.0 else T.BODY
		check(raster.fractional_active == fractional, "font rasterization policy at " + str(res))
		check(gallery.texture_filter == (CanvasItem.TEXTURE_FILTER_LINEAR if fractional else CanvasItem.TEXTURE_FILTER_NEAREST), "responsive UI sampling at " + str(res))
		check(gallery.theme.default_font_size == body and tree._detail_desc.get_theme_font_size("font_size") == body, "responsive body role at " + str(res))
		if res == Vector2i(853, 480):
			# Compare the exact same scene with the original full policy.
			gallery.theme.default_font = raster._pixel
			gallery.theme.default_font_size = T.BODY
			gallery.theme.set_font_size(&"font_size", &"Phase6Command", T.BODY)
			gallery.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			await capture("tree_853x480_pixel_reference")
			raster._sync()
			await settle()
			check(tree._detail_desc.get_theme_font_size("font_size") == T.SMALL_BODY, "small screen body restored")
			for i in range(6):
				_face_content(tree._loadout_faces[i], "small screen slot " + str(i + 1))
		await capture("tree_" + str(res.x) + "x" + str(res.y))
		check(Rect2(Vector2.ZERO, tree._view.size).encloses(tree._details.get_rect()), "detail bounded at " + str(res))
		check(not tree._tools.get_global_rect().intersects((tree._loadout.get_child(0) as Control).get_global_rect()), "footer groups disjoint at " + str(res))
	root.size = Vector2i(1024, 576)
	await settle()
	check(not raster.fractional_active and gallery.theme.default_font == raster._pixel and gallery.theme.default_font_size == T.BODY and gallery.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "font pixel mode restored at integer size")
	tree._close()
	tree._fit()
	await settle()
	await _drag_cases(tree)
	await _graph_interaction_cases(tree)
	await _artwork_graph_cases(tree)
	await _keyboard_graph_cases(tree)
	await _responsive_matrix()
	await _artwork_exclusion_and_clear()
	await _sequential_tree_cases()
	gallery.show_page("states")
	await capture("states")
	gallery.show_page("skill_icons")
	await settle()
	# The scroll container also owns two non-artwork decoration textures.
	# Inspect the explicit sample grid, not unrelated scrollbar ornaments.
	var samples: Array[Node] = gallery.artwork_grid.find_children("*", "TextureRect", true, false)
	check(samples.size() == 117, "gallery 39 IDs x 3 artwork sizes")
	var sample_keys: Dictionary = {}
	for sample in samples:
		var art: TextureRect = sample as TextureRect
		var id: String = art.get_meta(&"skill_id", "")
		var extent: int = art.get_meta(&"sample_extent", 0)
		var key: String = "%s:%d" % [id, extent]
		check(not sample_keys.has(key) and art.texture == SharedUI.artwork_of(gallery.model, id), "gallery exact identity " + key)
		sample_keys[key] = true
		check(art.size == Vector2.ONE * extent and extent in [40, 32, 24] and art.texture_filter == CanvasItem.TEXTURE_FILTER_NEAREST, "gallery artwork actual size " + key + " " + str(art.size))
	check(sample_keys.size() == 117, "gallery 117 distinct samples")
	await capture("skill_artwork_40_32_24")
	await _legion_renderer_capture()
	await _legion_species_capture()
	root.remove_child(gallery)
	gallery.queue_free()
	await process_frame
	await _integration()
	var geometry_report: FileAccess = FileAccess.open(_out.path_join("clean_opt_geometry.json"), FileAccess.WRITE)
	if geometry_report != null:
		geometry_report.store_string(JSON.stringify(clean_opt_measurements, "\t"))
	var report: FileAccess = FileAccess.open(_out.path_join("assertions.json"), FileAccess.WRITE)
	if report != null:
		report.store_string(JSON.stringify({"passed": passed, "failed": failed, "assertions": assertions, "web_geometry": web_geometry}, "\t"))
		report.close()
	else:
		check(false, "assertion report written")
	print("ARKANOID_PHASE6_NATIVE_CHECKS ", passed + failed, " failed=", failed)
	if failed == 0:
		print("ARKANOID_PHASE6_NATIVE_OK ", passed, "/", passed)
	else:
		printerr("ARKANOID_PHASE6_NATIVE_FAIL ", failed)
	quit(0 if failed == 0 else 1)

func _legion_renderer_capture() -> void:
	# Isolated visual fixture: real renderer, real catalog and V5 model.
	# No unlocked ranks or altered time are applied to the product session.
	root.size = Vector2i(1024,576)
	var catalog := LegionCatalog.new()
	var loaded := catalog.load_data()
	check(loaded,"Legion render fixture catalog")
	if not loaded:
		return
	var model := Fixture.create(2)
	gallery.model = model
	gallery.show_page("battle")
	await settle()
	var battle := gallery.screen as BattleScreen
	var runtime := LegionRuntime.new()
	var configured := runtime.configure(catalog,Battlefield.load_definition("spring"),1,model,501)
	check(configured,"Legion render fixture world")
	if not configured:
		return
	runtime.start()
	model.activate("battle")
	battle.set_legion_runtime(runtime)
	check(battle._legion==runtime and runtime.cannon_origins().size()==5,"Legion actual renderer connected to five cannon sources")
	var cast: Dictionary = model.cast(3,"shield",int(model.snapshot().revision))
	check(cast.ok,"Legion visual fixture actual shield cast")
	for tick in range(180):
		runtime.step()
	var span := runtime.shield_reflection_span()
	check(span.y>span.x and is_equal_approx(span.y-span.x,1024.0*0.16) and not runtime.balls.is_empty(),"Legion actual active shield, balls and five sources before screenshot")
	await capture("legion_aux_shield_active")
	root.size=Vector2i(853,480)
	await settle()
	var field_local := battle._view_rect.position+battle._view_rect.size*Vector2(0.25,0.3)
	var expected: Variant = battle.field_point_at(field_local)
	var before_aim := runtime.aim
	var touch := InputEventScreenTouch.new()
	touch.device=0
	touch.index=0
	touch.position=battle.get_global_transform_with_canvas()*field_local
	touch.pressed=true
	root.push_input(touch,true)
	await process_frame
	touch=touch.duplicate() as InputEventScreenTouch
	touch.pressed=false
	root.push_input(touch,true)
	await settle()
	check(expected is Vector2 and runtime.aim.is_equal_approx(expected) and runtime.aim!=before_aim,"Legion actual small viewport screen touch sets exact world aim")
	var aimed := runtime.aim
	touch=InputEventScreenTouch.new()
	touch.device=0
	touch.index=0
	touch.position=battle._status.get_global_rect().get_center()
	touch.pressed=true
	root.push_input(touch,true)
	await process_frame
	touch=touch.duplicate() as InputEventScreenTouch
	touch.pressed=false
	root.push_input(touch,true)
	await settle()
	check(runtime.aim==aimed,"Legion HUD touch does not change world aim")
	await capture("legion_touch_853x480")
	root.size=Vector2i(1024,576)
	await settle()
	battle.set_legion_runtime(null)
	model.set_world_adapter(Callable())
	runtime.enemies.finish()

func _legion_species_capture() -> void:
	# Display-only specimen fixture, never a simulated campaign or a
	# name-to-image approval. Actual product renderer and collision bodies.
	root.size=Vector2i(1024,576)
	var catalog := LegionCatalog.new()
	if not catalog.load_data():
		check(false,"49 species visual fixture catalog")
		return
	var model := Fixture.create(0)
	gallery.model=model
	gallery.show_page("battle")
	await settle()
	var battle := gallery.screen as BattleScreen
	var runtime := LegionRuntime.new()
	if not battle.apply_battlefield("winter") or not runtime.configure(catalog,Battlefield.load_definition("winter"),16,model,501):
		check(false,"49 species visual fixture winter world")
		return
	runtime.start()
	model.activate("battle")
	runtime.enemies.director.ended=true
	battle.set_legion_runtime(runtime)
	await settle()
	var specimens: Array[Dictionary]=[]
	for variant in range(3):
		runtime.enemies.units.clear()
		runtime.enemies.grid.clear()
		var size_px := 32 if variant==0 else 64
		var enhanced := variant>0
		var valid := true
		for id in range(1,50):
			var pos := Vector2(180+((id-1)%7)*280,112+floori(float(id-1)/7.0)*112)
			var unit := LegionUnit.new(id,0,catalog.stats(id,16,size_px,enhanced),size_px,enhanced,pos,0.0)
			if variant==2:
				# Explicit render-state stimulus, not evidence of natural
				# AI timing. Support species never display attack warnings.
				unit.receive_damage(0.1,"화염",false)
				unit.attacking=unit.attack_kind!="support"
				unit.warning=0.25 if unit.attacking else 0.0
			runtime.enemies.units[id]=unit
			runtime.enemies.grid.put(id,unit.bounds())
			valid=valid and runtime.enemies.grid.vacant(unit.bounds(),id) and battle._legion_renderer.atlas.sprite(unit.data)!=null
			specimens.append({"variant":variant,"id":id,"name":unit.data.name,"row":unit.data.sprite_row,"col":unit.data.sprite_col,"size":size_px,"enhanced":enhanced,"x":pos.x,"y":pos.y,"shield":unit.shield,"barrier":unit.barrier,"warning":unit.warning,"hit_flash":unit.hit_flash})
		check(valid and runtime.enemies.units.size()==49,"49 actual renderer species variant %d" % variant)
		await capture("legion_species_variant_%d" % variant)
	var report := FileAccess.open(_out.path_join("legion_species_specimens.json"),FileAccess.WRITE)
	check(report!=null,"49 species visual fixture index written")
	if report!=null:
		report.store_string(JSON.stringify({"fixture":"local_visual_states_not_natural_gameplay","specimens":specimens},"\t"))
		report.close()
	battle.set_legion_runtime(null)
	model.set_world_adapter(Callable())
	runtime.enemies.finish()

func _remaining_battle_cases() -> void:
	var keys: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
	var order: Array[int] = [5, 0, 3, 1, 4, 2]
	for count in range(7):
		var model = Fixture.source_preview()
		for i in range(count, 6):
			model.unequip(order[i], int(model.snapshot().revision))
		gallery.model = model
		gallery.show_page("battle")
		await settle()
		var battle: BattleScreen = gallery.screen as BattleScreen
		var requests: Array[Dictionary] = []
		model.set_world_adapter(func(request: Dictionary) -> bool:
			requests.append(request)
			return true
		)
		for i in range(6):
			var before: Dictionary = model.snapshot()
			var id: String = before.slots[i]
			check(battle._cards[i].visible and battle._casts[i].disabled == id.is_empty(), "V5 count %d slot %d" % [count, i + 1])
			await _key(keys[i])
			var after: Dictionary = model.snapshot()
			if id.is_empty():
				check(after == before, "V5 empty key atomic %d:%d" % [count, i])
			else:
				check(after.cooldowns.has(id) and after.bonus == before.bonus and after.coins == before.coins, "V5 key cast only %d:%d" % [count, i])
				await _click(battle._buys[i])
				check(int(model.snapshot().bonus.get(id, 0)) == 1 and model.snapshot().coins == before.coins - model.price(id, 0), "V5 separate purchase %d:%d" % [count, i])
		check(requests.size() == count and is_equal_approx(battle._group.get_rect().get_center().x, battle.size.x / 2.0), "V5 count %d requests and center" % count)
		await capture("battle_count_" + str(count))
	gallery.model = Fixture.source_preview()
	gallery.show_page("battle")
	await settle()
	var race: BattleScreen = gallery.screen as BattleScreen
	var requests: Array[Dictionary] = []
	race.model.set_world_adapter(func(request: Dictionary) -> bool:
		requests.append(request)
		return true
	)
	var before: Dictionary = race.model.snapshot()
	var point: Vector2 = race._buys[0].get_global_rect().get_center()
	await _mouse_motion(point, point)
	await _mouse_button(point, true)
	await _key(KEY_1)
	await _mouse_button(point, false)
	await settle()
	var after: Dictionary = race.model.snapshot()
	check(requests.size() == 1 and after.bonus.get("crit", 0) == 1 and after.coins == before.coins - race.model.price("crit", 0), "V5 held purchase and cast independent")
	await _click(race._buys[0])
	check(race.model.snapshot().bonus.get("crit", 0) == 2 and requests.size() == 1, "V5 upgrade does not cast")
	await capture("battle_purchase_race")

func _keyboard_graph_cases(tree: TreeScreen) -> void:
	tree._close()
	tree._set_view(true)
	await settle()
	var expected: Array[Control] = []
	for id in tree._nodes:
		expected.append(tree._nodes[id])
	expected[0].grab_focus()
	await settle()
	for i in range(expected.size()):
		check(root.gui_get_focus_owner() == expected[i], "V08 keyboard tab graph node " + str(i + 1))
		check(tree._view.get_global_rect().encloses(expected[i].get_global_rect()), "V08 keyboard node visible " + str(i + 1))
		if i + 1 < expected.size():
			await _key(KEY_TAB)
	var attack: Button = tree._nodes.attack
	attack.grab_focus()
	await _key(KEY_ENTER)
	check(tree._selected == "attack" and tree._details.visible, "V08 keyboard node activates detail")
	await _key(KEY_TAB)
	check(root.gui_get_focus_owner() == tree._detail_close, "V08 keyboard detail close reachable")
	await _key(KEY_TAB)
	check(root.gui_get_focus_owner() == tree._detail_scroll, "V08 keyboard detail scroll reachable")
	tree._detail_desc.text = (tree._detail_desc.text + "\n").repeat(24)
	await settle()
	await settle()
	var prior: int = tree._detail_scroll.scroll_vertical
	await _key(KEY_PAGEDOWN)
	check(tree._detail_scroll.scroll_vertical > prior, "V08 keyboard page scroll")
	await _key(KEY_HOME)
	check(tree._detail_scroll.scroll_vertical == 0, "V08 keyboard home scroll reset")
	tree._detail_close.grab_focus()
	await _key(KEY_ENTER)
	check(not tree._details.visible and root.gui_get_focus_owner() == attack, "V08 keyboard close restores graph node")
	await capture("tree_keyboard_focus")

# Compare the actual framebuffer with and without the line layer. Geometry
# alone cannot detect a subpixel horizontal or vertical stroke disappearing.
func _edge_raster_probe(tree: TreeScreen, tag: String) -> void:
	await settle()
	var painted: Image = root.get_texture().get_image()
	tree._edges.hide()
	await settle()
	var background: Image = root.get_texture().get_image()
	tree._edges.show()
	await settle()
	if painted == null or background == null or painted.get_size() != background.get_size():
		check(false, "clean_opt edge raster images " + tag)
		return
	var stretch: Transform2D = root.get_stretch_transform()
	var to_pixels: Transform2D = stretch * tree._edges.get_global_transform_with_canvas()
	var viewport: Rect2 = (stretch * tree._view.get_global_rect()).grow(-3.0)
	var frames: Array[Rect2] = []
	for node in tree._nodes.values():
		if node.visible:
			frames.append((stretch * node.get_global_rect()).grow(3.0))
	var misses: Array[String] = []
	var samples: int = 0
	for path in tree._edges.render_paths():
		var points: PackedVector2Array = path.points
		for i in range(points.size() - 1):
			var a: Vector2 = to_pixels * points[i]
			var b: Vector2 = to_pixels * points[i + 1]
			var count: int = maxi(1, ceili(a.distance_to(b) / 2.0))
			var fractions: Array[float] = []
			if path.kind == "OR":
				# The fitted dash pattern is not a fixed 7/7 repeat. Independently
				# derive each expected visible interval from the path length and
				# sample every dash, including short dashes at minimum zoom.
				var length: float = points[i].distance_to(points[i + 1])
				if length > 0.0:
					var dash_count: int = maxi(2, roundi((length + 6.0) / 14.0))
					var dash_fraction: float = minf(8.0 / length, 1.0 / (1.5 * dash_count))
					var stride: float = (1.0 - dash_fraction) / (dash_count - 1)
					var dash_samples: int = maxi(1, ceili(a.distance_to(b) * dash_fraction / 2.0))
					for dash in range(dash_count):
						for k in range(dash_samples):
							fractions.append(dash * stride + dash_fraction * (float(k) + 0.5) / dash_samples)
			else:
				for k in range(1, count):
					fractions.append(float(k) / count)
			for fraction in fractions:
				var point: Vector2 = a.lerp(b, fraction)
				if not viewport.has_point(point):
					continue
				var occluded: bool = false
				for frame in frames:
					if frame.has_point(point):
						occluded = true
						break
				if occluded:
					continue
				samples += 1
				var pixel: Vector2i = Vector2i(point.floor())
				var ink: bool = false
				for y in range(pixel.y - 1, pixel.y + 3):
					for x in range(pixel.x - 1, pixel.x + 3):
						if x >= 0 and y >= 0 and x < painted.get_width() and y < painted.get_height() and painted.get_pixel(x, y) != background.get_pixel(x, y):
							ink = true
				if not ink and misses.size() < 40:
					misses.append("%s:%s segment %d at %s" % [path.parent, path.child, i, str(pixel)])
	check(samples > 100 and misses.is_empty(), "clean_opt raster continuous edges " + tag + " samples=" + str(samples) + " missing=" + str(misses))

func _responsive_matrix() -> void:
	# Actual UI, representative maximum-density state at each supported size.
	gallery.model = Fixture.source_preview(true)
	for res in [Vector2i(1024,576), Vector2i(1280,720), Vector2i(1920,1080), Vector2i(2048,1152), Vector2i(853,480), Vector2i(1024,768)]:
		root.size = res
		gallery.show_page("battle")
		await settle()
		var battle: BattleScreen = gallery.screen as BattleScreen
		var bounds := Rect2(Vector2.ZERO, battle.size)
		check(bounds.encloses(battle._group.get_rect()) and bounds.encloses(battle._status.get_rect()) and not battle._group.get_rect().intersects(battle._status.get_rect()) and not battle._group.get_rect().intersects(battle._health.get_rect()), "V10 dense HUD layout " + str(res))
		for i in range(6):
			_face_content(battle._faces[i], "V10 dense slot " + str(res) + "/" + str(i + 1))
		await capture("acceptance_battle_" + str(res.x) + "x" + str(res.y))
		gallery.show_page("skill_tree")
		await settle()
		var tree: TreeScreen = gallery.screen as TreeScreen
		tree._set_view(true)
		await settle()
		_graph_bounds(tree, "V10 dense graph " + str(res))
		await capture("acceptance_tree_" + str(res.x) + "x" + str(res.y))
		if res in [Vector2i(1024, 576), Vector2i(853, 480)]:
			await _edge_raster_probe(tree, str(res) + " fit")
		for zoom in [T.ZOOM_MIN, T.ZOOM_DEFAULT, T.ZOOM_MAX]:
			tree._zoom_at(zoom - tree._zoom, tree._view.size / 2.0)
			await settle()
			_clean_opt_geometry(tree, str(res) + " zoom=" + str(zoom))
			if res in [Vector2i(1024, 576), Vector2i(853, 480)]:
				await capture("clean_opt_all_%dx%d_zoom_%s" % [res.x, res.y, str(zoom)])
				if is_equal_approx(zoom, T.ZOOM_MIN):
					await _edge_raster_probe(tree, str(res) + " min zoom")
		if res in [Vector2i(1024, 576), Vector2i(853, 480)]:
			for id in ["firefrag", "icicle", "coinfountain", "frontstop", "attack"]:
				tree._ensure_visible(id)
				await settle()
				check(tree._view.get_global_rect().encloses(tree._nodes[id].get_global_rect()), "clean_opt maximum zoom pan reaches " + id + " " + str(res))
			tree._set_view(false)
			await settle()
			for zoom in [T.ZOOM_MIN, T.ZOOM_DEFAULT, T.ZOOM_MAX]:
				tree._zoom_at(zoom - tree._zoom, tree._view.size / 2.0)
				await settle()
				_clean_opt_geometry(tree, "growth " + str(res) + " zoom=" + str(zoom))
				await capture("clean_opt_growth_%dx%d_zoom_%s" % [res.x, res.y, str(zoom)])
			tree._fit()
			await settle()
			_graph_bounds(tree, "clean_opt growth fit " + str(res))
			await capture("clean_opt_growth_%dx%d_fit" % [res.x, res.y])
	root.size = Vector2i(1024,576)
	await settle()

func _sequential_tree_cases() -> void:
	gallery.set_fixture(0)
	gallery.show_page("skill_tree")
	await settle()
	var tree: TreeScreen = gallery.screen as TreeScreen
	tree.model.credit_coins(1000)
	var chain: Array[String] = ["attack", "def", "castleHP", "repair", "emergency"]
	for i in range(chain.size()):
		var id: String = chain[i]
		var node: Button = tree._nodes[id]
		check(node.visible and node.get_meta(&"graph_state") == "available", "sequential actual next available " + id)
		node.grab_focus()
		await settle()
		await _click(node)
		var zoom: float = tree._zoom
		var pan: Vector2 = tree._pan
		var pos: Dictionary = tree._positions.duplicate()
		await _click(tree._buy_button)
		check(tree.model.rank(id) == 1 and tree._zoom == zoom and tree._pan == pan and tree._positions == pos, "sequential actual purchase stable camera " + id)
		await _click(tree._detail_close)
		await settle()
		if i > 0:
			tree._select(chain[i - 1])
			await settle()
			check(tree._refund_button.disabled, "sequential parent refund UI blocked " + chain[i - 1])
			await _click(tree._detail_close)
			await settle()
	tree._set_view(true)
	await settle()
	_graph_bounds(tree, "sequential chain full fit")
	await capture("tree_sequential_chain_all")
	root.size = Vector2i(853, 480)
	await settle()
	tree._fit()
	await settle()
	_graph_bounds(tree, "sequential chain 853 fit")
	await capture("tree_sequential_chain_853x480")
	root.size = Vector2i(1024, 576)
	await settle()

func _artwork_exclusion_and_clear() -> void:
	gallery.model = Fixture.source_preview(true)
	gallery.show_page("skill_tree")
	await settle()
	var tree: TreeScreen = gallery.screen as TreeScreen
	tree._set_view(true)
	check(tree.model.state("fire") == "owned" and tree.model.state("ice") == "owned" and tree.model.state("bomb") == "owned", "V5 coexistence without exclusion")
	for id in ["castleHP", "blockade", "frontstop"]:
		tree._select(id)
		await settle()
		check(tree._detail_preview._artwork.texture == null and tree._node_faces[id]._artwork.texture == null and tree._details.visible, "V5 intentionally empty art " + id)
		await capture("v5_empty_art_" + id)
	tree._close()
	gallery.show_page("battle")
	await settle()
	var battle: BattleScreen = gallery.screen as BattleScreen
	battle.model.activate("skill_tree")
	var removed: Dictionary = battle.model.unequip(0, int(battle.model.snapshot().revision))
	await settle()
	check(removed.ok and battle._faces[0]._artwork.texture == null and battle._casts[0].disabled, "V5 same battle face stale texture cleared")

func _check_hp_pixels(battle: BattleScreen, ratio: float) -> void:
	var image: Image = root.get_texture().get_image()
	var bounds: Rect2 = battle._health.get_global_rect().grow(-T.HP_BORDER)
	var first: int = int(bounds.position.x)
	var y: int = int(bounds.get_center().y)
	var filled: int = 0
	for x in range(first, int(bounds.end.x)):
		var color: Color = image.get_pixel(x, y)
		if absf(color.r - T.DANGER.r) < 0.02 and absf(color.g - T.DANGER.g) < 0.02 and absf(color.b - T.DANGER.b) < 0.02:
			filled += 1
	var expected: int = 0 if ratio == 0.0 else maxi(1, floori(bounds.size.x * ratio))
	check(absi(filled - expected) <= 1, "V03 rendered HP fill ratio " + str(ratio) + " pixels=" + str(filled))

func _hp_input_probe(battle: BattleScreen) -> void:
	var probe := Control.new()
	probe.mouse_filter = Control.MOUSE_FILTER_STOP
	var hits: Array[int] = [0]
	probe.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			hits[0] += 1
	)
	battle._hud.add_child(probe)
	battle._hud.move_child(probe, battle._health.get_index())
	probe.position = battle._health.position
	probe.size = battle._health.size
	await settle()
	await _click_point(probe.get_global_rect().get_center())
	check(hits[0] == 1, "V03 HP passes actual pointer through to underlying control")
	probe.queue_free()
	await settle()

func _battle_boundaries(battle: BattleScreen) -> void:
	var model = battle.model
	await settle()
	print("PHASE6_CAST_FIXTURE focus=",root.has_focus()," slots=",model.snapshot().slots," mode=",model.snapshot().get("mode","")," first_rect=",battle._casts[0].get_global_rect())
	var requests: Array[Dictionary] = []
	model.set_world_adapter(func(request: Dictionary) -> bool:
		requests.append(request)
		return true
	)
	var keys: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
	for i in range(6):
		var before: Dictionary = model.snapshot()
		var id: String = before.slots[i]
		if i == 0:
			await _click(battle._casts[i])
		else:
			await _key(keys[i])
		var after: Dictionary = model.snapshot()
		if not after.cooldowns.has(id):
			print("PHASE6_CAST_DIAGNOSTIC slot=",i," id=",id," disabled=",battle._casts[i].disabled," focus=",root.has_focus()," reason=",model.cast_reason(i)," requests=",requests.size()," feedback=",battle._feedback.text)
		check(after.cooldowns.has(id) and after.bonus == before.bonus and after.coins == before.coins, "V5 cast original index " + str(i + 1))
		await _key(keys[i])
		check(model.snapshot() == after, "V5 cooldown blocks repeat " + str(i + 1))
	check(requests.size() == 6 and requests[5].kind == "defense", "V5 wall defense through normal slot")
	model.set_combat_status(0, 0, true)
	await settle()
	var ended: Dictionary = model.snapshot()
	await _key(KEY_1)
	await _key(KEY_B)
	check(model.snapshot() == ended and battle._casts[0].disabled and battle._buys[0].disabled, "V5 ended blocks keys/buttons")

func _key(code: Key, echo: bool = false) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	event.echo = echo
	root.push_input(event, true)
	await process_frame
	event = event.duplicate() as InputEventKey
	event.pressed = false
	root.push_input(event, true)
	await settle()

func _click(button: BaseButton) -> void:
	# OS focus and deferred layout must be settled before sending the
	# single input event. Do not retry a click that has already fired.
	if not root.has_focus():
		root.grab_focus()
		var deadline := Time.get_ticks_msec()+2000
		while not root.has_focus() and Time.get_ticks_msec()<deadline:
			await process_frame
		if not root.has_focus():
			check(false,"native click window focus unavailable")
			return
	await settle()
	if not is_instance_valid(button) or button.disabled or not button.is_visible_in_tree():
		check(false, "click target unavailable")
		return
	await _click_point(button.get_global_rect().get_center())

func _click_point(point: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	root.push_input(move, true)
	await process_frame
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	event = event.duplicate() as InputEventMouseButton
	event.pressed = false
	event.button_mask = 0
	root.push_input(event, true)
	await settle()

func _mouse_motion(point: Vector2, previous: Vector2, held: bool = false) -> void:
	var move := InputEventMouseMotion.new()
	move.position = point
	move.global_position = point
	move.relative = point - previous
	move.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	root.push_input(move, true)
	await process_frame

func _mouse_button(point: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	root.push_input(event, true)
	await process_frame

func _drag_begin(start: Vector2, end: Vector2) -> bool:
	await _mouse_motion(start, start)
	await _mouse_button(start, true)
	var previous: Vector2 = start
	for step in range(1, 9):
		var point: Vector2 = start.lerp(end, float(step) / 8.0)
		await _mouse_motion(point, previous, true)
		previous = point
	await settle()
	return root.gui_is_dragging()

# Exercise an actual independent Windows window. No synthetic focus emission.
func _real_focus_transfer(tag: String) -> bool:
	var signals: Array[int] = [0]
	var count_focus := func() -> void: signals[0] += 1
	root.focus_exited.connect(count_focus)
	var embed_before: bool = root.gui_embed_subwindows
	root.gui_embed_subwindows = false
	var probe := Window.new()
	probe.title = "Arkanoid QA " + tag
	probe.visible = false
	probe.size = Vector2i(320, 160)
	root.add_child(probe)
	root.grab_focus()
	await create_timer(0.15).timeout
	var initial: bool = root.has_focus()
	probe.show()
	probe.grab_focus()
	var deadline: int = Time.get_ticks_msec() + 3000
	while signals[0] == 0 and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	var observed: bool = initial and probe.get_window_id() != root.get_window_id() and probe.has_focus() and not root.has_focus() and signals[0] > 0
	print("PHASE6_REAL_FOCUS tag=%s initial=%s target=%s root=%s signals=%d" % [tag, initial, probe.has_focus(), root.has_focus(), signals[0]])
	probe.hide()
	root.remove_child(probe)
	probe.queue_free()
	root.gui_embed_subwindows = embed_before
	root.focus_exited.disconnect(count_focus)
	root.grab_focus()
	await settle()
	return observed

func _find_preview(parent: Node) -> Control:
	for child in parent.get_children(true):
		if child.name == &"SkillDragPreview":
			return child as Control
		var result: Control = _find_preview(child)
		if result != null:
			return result
	return null

func _check_drag_artwork(tree: TreeScreen, id: String) -> void:
	var preview: Control = _find_preview(root)
	var face: Face = preview.get_child(0) as Face if preview != null and preview.get_child_count() > 0 else null
	check(preview != null and preview.get_meta(&"skill_id", "") == id and face != null and face._artwork.visible and face._artwork.texture == SharedUI.artwork_of(tree.model, id), "actual drag preview artwork " + id)

# Check actual snapped geometry in graph coordinates, including the half
# stroke and one physical-pixel allowance. Only the incident frame at a
# segment endpoint is exempt. All graph text must be absent.
func _endpoint_on_frame(point: Vector2, rect: Rect2) -> bool:
	var distance: float = minf(minf(absf(point.x - rect.position.x), absf(point.x - rect.end.x)), minf(absf(point.y - rect.position.y), absf(point.y - rect.end.y)))
	return rect.grow(0.01).has_point(point) and distance <= 0.01

func _segment_pair(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> String:
	var ab: Vector2 = b - a
	var cd: Vector2 = d - c
	var denominator: float = ab.cross(cd)
	if absf(denominator) < 0.001:
		if absf((c - a).cross(ab)) > 0.001 or ab.length_squared() < 0.001:
			return ""
		var t0: float = (c - a).dot(ab) / ab.length_squared()
		var t1: float = (d - a).dot(ab) / ab.length_squared()
		var overlap: float = minf(1.0, maxf(t0, t1)) - maxf(0.0, minf(t0, t1))
		return "overlap" if overlap * ab.length() > 0.01 else ""
	var t: float = (c - a).cross(cd) / denominator
	var u: float = (c - a).cross(ab) / denominator
	return "crossing" if t > 0.0001 and t < 0.9999 and u > 0.0001 and u < 0.9999 else ""

func _clean_opt_geometry(tree: TreeScreen, tag: String, fitted: bool = false) -> void:
	var paths: Array[Dictionary] = tree._edges.render_paths()
	var expected_count: int = tree._edges.visible_connections().size()
	var measurements: Dictionary = {"tag": tag, "window": str(root.size), "zoom": tree._zoom, "clearance": tree._edges.frame_clearance, "frames": {}, "paths": []}
	var frame_hits: Array[String] = []
	var angle_errors: Array[String] = []
	var endpoint_errors: Array[String] = []
	var crossings: Array[String] = []
	var shared_overlaps: Array[String] = []
	var visible_text: Array[String] = []
	var empty_paths: Array[String] = []
	var clipped_paths: Array[String] = []
	var duplicate_segments: Array[String] = []
	var node_overlaps: Array[String] = []
	var segments: Dictionary = {}
	var frame_rects: Dictionary = {}
	var to_graph: Transform2D = tree._content.get_global_transform().affine_inverse()
	var to_screen: Transform2D = tree._content.get_global_transform()
	var pad: float = tree._edges.frame_clearance
	for id in tree._nodes:
		var node: Button = tree._nodes[id]
		if node.visible:
			frame_rects[id] = to_graph * node.get_global_rect()
			if not node.text.is_empty():
				visible_text.append(String(id))
			for descendant in node.find_children("*", "Label", true, false):
				var label: Label = descendant as Label
				if label.is_visible_in_tree() and not label.text.is_empty():
					visible_text.append(String(id) + ":" + label.text)
	var origin: Vector2 = tree._positions.attack
	for id in frame_rects:
		var rect: Rect2 = frame_rects[id]
		measurements.frames[id] = [rect.position.x - origin.x, rect.position.y - origin.y, rect.size.x, rect.size.y]
	var ids: Array = frame_rects.keys()
	for i in range(ids.size()):
		for j in range(i + 1, ids.size()):
			var first: Rect2 = frame_rects[ids[i]]
			var second: Rect2 = frame_rects[ids[j]]
			if first.intersects(second):
				node_overlaps.append(String(ids[i]) + ":" + String(ids[j]))
	for path in paths:
		var label: String = String(path.parent) + ":" + String(path.child)
		var raw: PackedVector2Array = path.points
		for i in range(raw.size() - 1):
			var a: Vector2 = raw[i]
			var b: Vector2 = raw[i + 1]
			var forward: bool = a.x < b.x or (a.x == b.x and a.y <= b.y)
			var key: String = str(a if forward else b) + ":" + str(b if forward else a)
			if segments.has(key):
				duplicate_segments.append(label)
			segments[key] = label
		var points: PackedVector2Array = path.points
		var rendered: Array = []
		for point in points:
			rendered.append([point.x - origin.x, point.y - origin.y])
		measurements.paths.append({"edge": label, "kind": path.kind, "points": rendered})
		if points.size() != 2 or points[0].is_equal_approx(points[-1]):
			empty_paths.append(label)
			continue
		var vector: Vector2 = points[1] - points[0]
		if not (absf(vector.x) < 0.01 or absf(vector.y) < 0.01 or absf(absf(vector.x) - absf(vector.y)) < 0.01):
			angle_errors.append(label)
		if not _endpoint_on_frame(points[0], frame_rects[path.parent]) or not _endpoint_on_frame(points[1], frame_rects[path.child]):
			endpoint_errors.append(label)
		if fitted:
			var viewport: Rect2 = tree._view.get_global_rect().grow(-T.EDGE_WIDTH * tree._zoom / 2.0)
			for point in points:
				if not viewport.has_point(to_screen * point):
					clipped_paths.append(label)
					break
		for i in range(points.size() - 1):
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			if a.is_equal_approx(b):
				continue
			for id in frame_rects:
				if (i == 0 and id == path.parent) or (i == points.size() - 2 and id == path.child):
					continue
				var rect: Rect2 = frame_rects[id]
				var hit: Vector2 = GraphEdges.segment_rect_interval(a, b, rect.grow(pad))
				if hit.x <= hit.y:
					frame_hits.append(label + " / " + id)
	for first in range(paths.size()):
		for second in range(first + 1, paths.size()):
			var a: Dictionary = paths[first]
			var b: Dictionary = paths[second]
			var ap: PackedVector2Array = a.points
			var bp: PackedVector2Array = b.points
			if ap.size() != 2 or bp.size() != 2:
				continue
			var relation: String = _segment_pair(ap[0], ap[1], bp[0], bp[1])
			var pair: String = "%s:%s × %s:%s" % [a.parent, a.child, b.parent, b.child]
			if relation == "overlap":
				shared_overlaps.append(pair)
			elif relation == "crossing":
				crossings.append(pair)
	check(paths.size() == expected_count, "V5 one path per relation " + tag)
	check(angle_errors.is_empty(), "V5 no rendered angle violations " + tag + " " + str(angle_errors))
	check(endpoint_errors.is_empty(), "V5 frame boundary endpoints " + tag + " " + str(endpoint_errors))
	check(shared_overlaps.is_empty(), "V5 no positive-length shared segments " + tag + " " + str(shared_overlaps))
	check(crossings.size() <= 3, "V5 interior crossings <=3 " + tag + " " + str(crossings))
	measurements["crossings"] = crossings
	measurements["shared_overlaps"] = shared_overlaps
	measurements["angle_errors"] = angle_errors
	measurements["endpoint_errors"] = endpoint_errors
	check(duplicate_segments.is_empty(), "clean_opt duplicate segments " + tag + " " + str(duplicate_segments))
	check(empty_paths.is_empty(), "clean_opt all paths render " + tag + " " + str(empty_paths))
	check(node_overlaps.is_empty(), "clean_opt node overlaps " + tag + " " + str(node_overlaps))
	check(frame_hits.is_empty(), "clean_opt unrelated frame intrusion " + tag + " " + str(frame_hits))
	check(visible_text.is_empty(), "V5 graph has no visible node captions " + tag + " " + str(visible_text))
	if fitted:
		check(clipped_paths.is_empty(), "clean_opt fitted edge bounds " + tag + " " + str(clipped_paths))
	measurements["frame_hits"] = frame_hits
	measurements["visible_text"] = visible_text
	measurements["empty_paths"] = empty_paths
	clean_opt_measurements.append(measurements)

func _artwork_graph_cases(tree: TreeScreen) -> void:
	tree._close()
	tree._set_view(true)
	await settle()
	for zoom in [T.ZOOM_MIN, T.ZOOM_DEFAULT, T.ZOOM_MAX]:
		tree._zoom_at(zoom - tree._zoom, tree._view.size / 2.0)
		await settle()
		check((tree._nodes.attack as Control).size.x >= T.NODE_MIN, "attack interactive minimum at zoom %.2f" % zoom)
		for id in tree._nodes:
			var face: Face = tree._node_faces[id]
			var hidden: bool = tree.model.state(id) in ["locked"]
			var expected: Texture2D = null if hidden else SharedUI.artwork_of(tree.model, id)
			check(face._artwork.texture == expected and face._artwork.visible == (expected != null), "graph state artwork %s %.2f" % [id, zoom])
			if expected != null:
				var bounds := Rect2(Vector2.ONE * T.SLOT_INSET, face.size - Vector2.ONE * 2 * T.SLOT_INSET)
				check(bounds.encloses(face._artwork.get_rect()) and face._artwork.size.x >= 16.0 and (not face._value.visible or not face._value.get_rect().intersects(face._artwork.get_rect())), "graph artwork fits %s %.2f" % [id, zoom])
				var center_delta: Vector2 = face._artwork.get_rect().get_center() - face.size / 2.0
				check(absf(center_delta.x) <= 1.0 and absf(center_delta.y) <= 1.0, "graph icon centered %s %.2f" % [id, zoom])
		_clean_opt_geometry(tree, str(root.size) + " zoom=" + str(zoom))
		await capture("skill_artwork_zoom_" + str(zoom))
	tree._fit()
	tree._select("fire")
	await settle()
	check(tree._detail_preview._artwork.texture == SharedUI.artwork_of(tree.model, "fire"), "revealed detail artwork")
	check(tree._detail_title.text == SharedUI.name_of(tree.model, "fire") and tree._detail_rank.text.contains("%d/%d" % [tree.model.rank("fire"), tree.model.definition("fire").max]) and not tree._detail_state.text.is_empty() and not tree._detail_desc.text.is_empty(), "clean_opt details retain skill name rank state and description")
	var data: Dictionary = tree.model.definition("fire")
	var condition_ids: Array = data.req + data.owners
	for i in range(condition_ids.size()):
		var id: String = condition_ids[i]
		var allowed: bool = tree.model.snapshot().discovered.has(id) and tree.model.state(id) not in ["locked", "excluded"]
		check(tree._condition_art[i].texture == (SharedUI.artwork_of(tree.model, id) if allowed else null) and not tree._condition_labels[i].text.is_empty(), "condition artwork and text " + id)
	await capture("skill_artwork_conditions")
	tree._select("castleHP")
	await settle()
	check(tree._detail_preview._artwork.texture == null, "V5 new detail artwork intentionally empty")
	check(tree._detail_title.text == SharedUI.name_of(tree.model, "castleHP") and not tree._detail_extra.visible, "V5 passive details retain rank and omit battle upgrade")
	tree._close()
	await settle()
	check(tree._detail_preview._artwork.texture == null, "closed detail cleared")
	tree._set_view(false)
	await settle()
	for id in tree._nodes:
		if not tree._nodes[id].visible:
			check(tree._node_faces[id]._artwork.texture == null, "undiscovered graph cleared " + id)
	tree._set_view(true)
	tree._fit()
	await settle()

func _drag_cases(tree: TreeScreen) -> void:
	var before: Dictionary = tree.model.snapshot()
	var start: Vector2 = tree._slots[0].get_global_rect().get_center()
	var end: Vector2 = tree._slots[1].get_global_rect().get_center()
	var active: bool = await _drag_begin(start, end)
	check(active, "V07 real pointer drag started")
	_check_drag_artwork(tree, before.slots[0])
	await _mouse_button(end, false)
	await settle()
	var swapped: Dictionary = tree.model.snapshot()
	check(swapped.slots[0] == before.slots[1] and swapped.slots[1] == before.slots[0] and int(swapped.revision) == int(before.revision) + 1, "V07 drag swap atomic")
	check(not root.gui_is_dragging(), "V07 drag ends after drop")
	await capture("tree_drag_swap")
	var same_before: Dictionary = tree.model.snapshot()
	active = await _drag_begin(start, end)
	check(active, "V07 same-slot pointer drag started")
	await _mouse_motion(start, end, true)
	await _mouse_button(start, false)
	await settle()
	check(tree.model.snapshot() == same_before, "V07 actual same slot drop preserves model")
	var outside_before: Dictionary = tree.model.snapshot()
	var outside: Vector2 = tree._view.get_global_rect().position + Vector2(T.GAP, T.GAP)
	active = await _drag_begin(start, outside)
	check(active, "V07 outside target pointer drag started")
	await _mouse_button(outside, false)
	await settle()
	check(tree.model.snapshot() == outside_before, "V07 actual non-slot drop preserves model")
	var stale_before: Dictionary = tree.model.snapshot()
	active = await _drag_begin(start, end)
	check(active, "V07 stale drag started")
	tree.model.credit_coins(1)
	await settle()
	var changed: Dictionary = tree.model.snapshot()
	await _mouse_button(end, false)
	await settle()
	check(tree.model.snapshot() == changed and changed.slots == stale_before.slots, "V07 actual stale drop preserves model")
	var cancel_before: Dictionary = tree.model.snapshot()
	active = await _drag_begin(start, end)
	check(active, "V07 cancel drag started")
	if active:
		check(tree.cancel_local(), "V07 local cancel handled")
	await _mouse_button(end, false)
	await settle()
	check(not root.gui_is_dragging() and tree.model.snapshot().slots == cancel_before.slots, "V07 canceled drag preserves slots")
	var focus_before: Dictionary = tree.model.snapshot()
	active = await _drag_begin(start, end)
	check(active, "V07 simulated focus drag started")
	root.focus_exited.emit()
	await _mouse_button(end, false)
	await settle()
	check(not root.gui_is_dragging() and tree.model.snapshot().slots == focus_before.slots, "V07 simulated window focus signal cancels drag")
	var actual_before: Dictionary = tree.model.snapshot()
	active = await _drag_begin(start, end)
	check(active, "V07 actual OS focus drag started")
	var transferred: bool = await _real_focus_transfer("drag")
	await _mouse_button(end, false)
	await settle()
	check(transferred and not root.gui_is_dragging() and tree.model.snapshot() == actual_before, "V07 actual OS focus cancels drag atomically")
	if tree._details.visible:
		tree._close()
	tree._fit()
	await settle()
	var remove_before: Dictionary = tree.model.snapshot()
	await _click(tree._remove_buttons[0])
	check(tree.model.snapshot().slots[0].is_empty() and int(tree.model.snapshot().revision) == int(remove_before.revision) + 1, "V07 actual remove once")
	check(tree._loadout_faces[0]._artwork.texture == null and not tree._loadout_faces[0]._artwork.visible, "removed slot artwork cleared")
	await _click(tree._slots[1])
	await _click(tree._slots[0])
	check(tree.model.snapshot().slots[0] == remove_before.slots[1] and tree.model.snapshot().slots[1].is_empty(), "V07 actual click move into empty")
	await capture("tree_click_move")
	tree._close()
	tree._fit()
	await settle()
	var replace_before: Dictionary = tree.model.snapshot()
	var replace_start: Vector2 = (tree._nodes.pierce as Control).get_global_rect().get_center()
	var replace_end: Vector2 = tree._slots[0].get_global_rect().get_center()
	active = await _drag_begin(replace_start, replace_end)
	check(active, "V07 unequipped graph node pointer drag started")
	_check_drag_artwork(tree, "pierce")
	await _mouse_button(replace_end, false)
	await settle()
	check(tree.model.snapshot().slots[0] == "pierce" and int(tree.model.snapshot().revision) == int(replace_before.revision) + 1, "V07 actual node drop replaces occupant once")
	await capture("tree_drag_replace")

func _wheel(point: Vector2, direction: MouseButton) -> void:
	await _mouse_motion(point, point)
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = direction
	event.factor = 1.0
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	var release: InputEventMouseButton = event.duplicate() as InputEventMouseButton
	release.pressed = false
	root.push_input(release, true)
	await settle()

func _graph_interaction_cases(tree: TreeScreen) -> void:
	tree._close()
	tree._set_view(false)
	await settle()
	# Use blank graph space, not a skill node, for real pointer pan.
	var start: Vector2 = tree._view.get_global_rect().position + Vector2(T.GROUP_GAP, T.GROUP_GAP)
	var end: Vector2 = start + Vector2(T.SLOT, T.SLOT)
	var before: Vector2 = tree._pan
	await _mouse_motion(start, start)
	await _mouse_button(start, true)
	await _mouse_motion(end, start, true)
	await _mouse_button(end, false)
	await settle()
	check((tree._pan - before).is_equal_approx(end - start) and not tree._pan_down, "V08 real pointer pan and release")
	var pivot: Vector2 = end - tree._view.get_global_rect().position
	var map_point: Vector2 = (pivot - tree._pan) / tree._zoom
	var zoom_before: float = tree._zoom
	await _wheel(end, MOUSE_BUTTON_WHEEL_UP)
	check(tree._zoom > zoom_before and (tree._pan + map_point * tree._zoom).is_equal_approx(pivot), "V08 actual wheel zoom preserves cursor")
	tree._set_view(true)
	await settle()
	var hidden: String = ""
	for id in tree._nodes:
		if not tree.model.snapshot().discovered.has(id):
			hidden = id
			break
	check(hidden.is_empty(), "V5 fully acquired fixture has no hidden nodes; undiscovered behavior exercised in product integration")
	if not hidden.is_empty():
		tree._select(hidden)
		await settle()
		check(tree._details.visible, "V08 all mode hidden node detail opens")
		tree._set_view(false)
		await settle()
		check(not tree._details.visible and tree._selected.is_empty() and root.gui_get_focus_owner() == tree._first_focus, "V08 hidden selection closes and restores focus")
	tree._set_view(true)
	tree._select("attack")
	await settle()
	# Stress the same live ScrollContainer using longer test-only content.
	var description: String = tree._detail_desc.text
	tree._detail_desc.text = (description + "\n").repeat(24)
	await settle()
	await settle()
	var bar: VScrollBar = tree._detail_scroll.get_v_scroll_bar()
	check(bar.visible and bar.max_value > bar.page, "V08 long content creates scrollbar")
	var prior_zoom: float = tree._zoom
	var prior_pan: Vector2 = tree._pan
	var prior_scroll: int = tree._detail_scroll.scroll_vertical
	for i in range(4):
		await _wheel(tree._detail_scroll.get_global_rect().get_center(), MOUSE_BUTTON_WHEEL_DOWN)
	print("PHASE6_DETAIL_SCROLL before=%d after=%d zoom_before=%f zoom_after=%f pan_before=%s pan_after=%s" % [prior_scroll, tree._detail_scroll.scroll_vertical, prior_zoom, tree._zoom, prior_pan, tree._pan])
	check(tree._detail_scroll.scroll_vertical > prior_scroll, "V08 actual detail wheel scroll moves content")
	check(is_equal_approx(tree._zoom, prior_zoom) and tree._pan.is_equal_approx(prior_pan), "V08 detail wheel leaves graph zoom and pan unchanged")
	check(SharedUI.source_frame(bar.get_theme_stylebox("grabber")) != null and bar.get_theme_stylebox("grabber") is SplitFrame, "V08 scrollbar uses corrected common frame role")
	await capture("tree_long_scroll")
	tree._select("rate")
	await settle()
	check(tree._detail_scroll.scroll_vertical == 0, "V08 different selection resets detail scroll")
	tree._close()
	await settle()

func _rect_data(item: Control) -> Array[float]:
	var rect: Rect2 = item.get_global_rect()
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]

func _integration() -> void:
	root.size = Vector2i(1024, 576)
	var base: String = "user://phase6_native_" + Crypto.new().generate_random_bytes(12).hex_encode()
	if DirAccess.make_dir_recursive_absolute(base) != OK:
		check(false, "isolated store directory")
		return
	var progress := Store.new(base.path_join("progress.json"), Schemas.progress)
	var app: App = MainScene.instantiate() as App
	app.configure(progress, Store.new(base.path_join("settings.json"), Schemas.settings))
	root.add_child(app)
	await settle()
	await capture("product_title")
	var title_button: Control = app._router.current._first_focus
	check(title_button.theme_type_variation == &"Phase6MenuButton" and title_button.size.y >= T.BUTTON_MENU, "title uses common menu button")
	check(title_button.get_theme_stylebox("normal") == app.theme.get_stylebox("normal", &"Phase6MenuButton"), "title inherits product theme")
	check(title_button.get_theme_font_size("font_size") == T.MENU_TEXT, "menu typography role")
	await _key(KEY_ENTER)
	await capture("product_menu")
	await _key(KEY_ENTER)
	check(app.current_screen_id() == "battle", "V09 title menu battle")
	if app.current_screen_id() != "battle":
		app.queue_free()
		return
	var saved: Dictionary = app.session_snapshot()
	var model = app._session.ui_model()
	var battle: BattleScreen = app._router.current as BattleScreen
	await capture("product_battle_empty")
	check(battle.slot_size() == T.SLOT and battle.buy_height() == T.PURCHASE_HEIGHT, "V10 shared slot and purchase dimensions")
	check(battle._health.position.is_equal_approx(Vector2(0, battle.size.y - T.HP_HEIGHT)) and battle._health.size.is_equal_approx(Vector2(battle.size.x, T.HP_HEIGHT)), "V03 full-width physical bottom HP")
	check(battle._view_to_local_rect(battle._battlefield.get_hud_geometry().wall).end.y <= battle._health.position.y and not battle._group.get_rect().intersects(battle._health.get_rect()) and not battle._status.get_rect().intersects(battle._group.get_rect()), "V10 projected wall bottom and HUD separation")
	check(battle._status.position.x > battle.size.x / 2.0 and battle._status.get_rect().end.x <= battle.size.x, "V05 status in right bay")
	await _click(battle._first_focus as Button)
	check(app.current_screen_id() == "skill_tree", "V09 mouse battle to tree")
	if app.current_screen_id() != "skill_tree":
		app.queue_free()
		return
	var tree: TreeScreen = app._router.current as TreeScreen
	await capture("product_tree_initial")
	check(tree._edges.shown.keys() == ["attack"] and tree._edges.visible_connections().is_empty(), "sequential product initial one node zero edges")
	check((tree._nodes.attack as Control).get_global_rect().get_center().distance_to(tree._view.get_global_rect().get_center()) <= 1.0, "sequential attack centered")
	web_geometry = {"viewport": [1024, 576], "tree_attack": _rect_data(tree._nodes.attack as Control), "tree_coin": _rect_data(tree._coin_header), "tree_slot0": _rect_data(tree._slots[0]), "tree_done": _rect_data(tree._first_focus)}
	check(is_equal_approx(tree._view.position.y, 0.0) and is_equal_approx(tree._split.position.y, TreeScreen.HEADER_HEIGHT) and is_equal_approx(tree._split.get_rect().end.y, tree.size.y - TreeScreen.FOOTER_HEIGHT), "V10 tree graph between derived top and bottom bands")
	web_geometry["tree_growth"] = _rect_data(tree._tools.get_child(0) as Control)
	web_geometry["tree_all"] = _rect_data(tree._tools.get_child(1) as Control)
	await _click(tree._all_view)
	await settle()
	check(tree._edges.shown.size() == 39 and tree._edges.visible_connections().size() == 53, "sequential product full 39 nodes 53 edges")
	_graph_bounds(tree, "sequential product all fit")
	await capture("product_tree_all_fit")
	var unopened: Dictionary = model.snapshot()
	await _click(tree._nodes.rate as Button)
	check(tree._nodes.rate.get_meta(&"graph_state") == "undiscovered" and tree._buy_button.disabled and model.snapshot() == unopened, "sequential inspect undiscovered without purchase or discovery")
	await _click(tree._growth_view)
	await settle()
	check(not tree._details.visible and tree._edges.shown.keys() == ["attack"], "sequential growth hides undiscovered detail")
	check(not tree._tools.get_global_rect().intersects((tree._loadout.get_child(0) as Control).get_global_rect()), "V10 map tools do not overlap slots")
	await _click(tree._nodes.attack as Button)
	check(tree._selected == "attack" and tree._details.visible, "V08 actual node click")
	await capture("product_tree_detail")
	web_geometry["tree_unlock"] = _rect_data(tree._buy_button)
	print("PHASE6_DETAIL_RECT ", tree._details.get_rect(), " info_min=", tree._detail_info.get_combined_minimum_size(), " scroll_min=", tree._detail_scroll.get_combined_minimum_size())
	check(tree._details.size.y <= tree._view.size.y - 2.0 * T.GAP, "V5 full value detail height constrained by graph")
	check(Rect2(Vector2.ZERO, tree._view.size).encloses(tree._details.get_rect()), "V08 product detail inside graph")
	var fixed_positions: Dictionary = tree._positions.duplicate()
	var camera_zoom: float = tree._zoom
	var camera_pan: Vector2 = tree._pan
	var attack_rect: Rect2 = (tree._nodes.attack as Control).get_global_rect()
	await _click(tree._buy_button)
	check(model.rank("attack") == 1 and model.snapshot().coins == 280, "V06 GUI unlock")
	check(tree._positions == fixed_positions and tree._zoom == camera_zoom and tree._pan == camera_pan and (tree._nodes.attack as Control).get_global_rect() == attack_rect, "sequential first purchase preserves camera and position")
	check(tree._edges.shown.size() == 6 and tree._edges.visible_connections().size() == 5 and tree._nodes.rate.visible and tree._nodes.crit.visible and tree._nodes.size.visible, "sequential first purchase shows five children and edges")
	web_geometry["tree_refund"] = _rect_data(tree._refund_button)
	await _key(KEY_ESCAPE)
	await capture("product_tree_first_unlock")
	web_geometry["tree_rate_growth"] = _rect_data(tree._nodes.rate as Control)
	await _click(tree._nodes.attack as Button)
	var refund_zoom: float = tree._zoom
	var refund_pan: Vector2 = tree._pan
	var refund_positions: Dictionary = tree._positions.duplicate()
	await _click(tree._refund_button)
	check(tree._positions == refund_positions and tree._zoom == refund_zoom and tree._pan == refund_pan, "clean_opt refund preserves camera and relative positions")
	check(model.rank("attack") == 0 and model.snapshot().coins == 300 and tree._edges.shown.size() == 6 and tree._edges.visible_connections().size() == 5 and tree._nodes.rate.get_meta(&"graph_state") == "locked", "sequential refund keeps visible locked children")
	await _key(KEY_ESCAPE)
	await capture("product_tree_refund_locked")
	await _click(tree._nodes.rate as Button)
	check(tree._buy_button.disabled and tree._detail_preview._artwork.texture == null, "sequential refund child purchase disabled")
	await _key(KEY_ESCAPE)
	await _click(tree._nodes.attack as Button)
	await _click(tree._buy_button)
	check(model.rank("attack") == 1 and model.snapshot().coins == 280, "sequential repurchase after refund")
	check(not tree._equip_button.visible, "V5 attack passive cannot equip")
	await _key(KEY_ESCAPE)
	await _click(tree._nodes.crit as Button)
	web_geometry["tree_crit"] = _rect_data(tree._nodes.crit as Control)
	web_geometry["tree_crit_unlock"] = _rect_data(tree._buy_button)
	await _click(tree._buy_button)
	check(model.rank("crit") == 1, "V5 GUI acquire active")
	web_geometry["tree_equip"] = _rect_data(tree._equip_button)
	await _click(tree._equip_button)
	check(model.snapshot().slots[0] == "crit", "V5 GUI equip active")
	await capture("product_tree_equipped")
	await _key(KEY_ESCAPE)
	check(not tree._details.visible and app._top_modal() == null, "V08 local escape before pause")
	check(root.gui_get_focus_owner() == tree._nodes.crit, "V08 close restores node focus")
	await _click(tree._first_focus as Button)
	check(app.current_screen_id() == "battle" and app._session.ui_model() == model, "V09 tree to same battle provider")
	if app.current_screen_id() != "battle":
		app.queue_free()
		return
	battle = app._router.current as BattleScreen
	await settle()
	web_geometry["battle_buy"] = _rect_data(battle._buys[0])
	web_geometry["battle_coin"] = _rect_data(battle._coin)
	check(battle._cards[0].get_global_rect().size.is_equal_approx(Vector2(T.SLOT, T.SLOT + T.BUY_GAP + T.PURCHASE_HEIGHT)), "V04 actual shared card dimensions")
	check(is_equal_approx(battle._group.get_rect().end.y, minf(roundf(battle._view_to_local_rect(battle._battlefield.get_hud_geometry().wall).end.y), battle._health.position.y - T.HP_BORDER) - T.TIGHT), "V04 actual slot relationship to projected wall baseline")
	check(not battle._group.get_rect().intersects(battle._status.get_rect()), "V10 arsenal and status separate")
	# Isolate command atomicity from autonomous fixed-step combat.
	# Retain the missing-adapter rejection test, then exercise the production adapter.
	app.set_physics_process(false)
	var runtime = app._session.battle
	model.set_world_adapter(Callable())
	var before_cast: Dictionary = model.snapshot()
	await _key(KEY_1)
	check(model.snapshot() == before_cast, "V5 actual key missing adapter no upgrade")
	model.set_world_adapter(runtime.accept)
	before_cast = model.snapshot()
	var accepted_before: int = runtime.accepted.size()
	await _key(KEY_1)
	var cast_state: Dictionary = model.snapshot()
	check(runtime.accepted.size() == accepted_before + 1 and cast_state.cooldowns.has("crit") and cast_state.coins == before_cast.coins and cast_state.bonus == before_cast.bonus, "V5 actual key casts one ball without upgrade")
	await _click(battle._buys[0])
	check(model.snapshot().bonus.get("crit", 0) == 1, "V5 actual purchase button upgrade")
	var before_echo: Dictionary = model.snapshot()
	await _key(KEY_1, true)
	check(model.snapshot() == before_echo, "V04 echo ignored")
	check(progress.read().data == saved and app.session_snapshot().growth == saved.growth, "V09 v1 progress unchanged")
	await capture("app_battle_purchase")
	# Measure the responsive production layout at the same physical size
	# used by the Web QA. Logical rects are mapped through the canvas scale.
	root.size = Vector2i(853, 480)
	await settle()
	var raster: FontScale = app.get_node("UIFontScale") as FontScale
	check(root.size == Vector2i(853, 480) and raster.small_active, "V10 actual small product viewport and profile")
	web_geometry["small_viewport"] = [root.size.x, root.size.y]
	web_geometry["small_battle_buy"] = _rect_data(battle._buys[0])
	web_geometry["small_battle_coin"] = _rect_data(battle._coin)
	web_geometry["small_battle_tree"] = _rect_data(battle._first_focus)
	check(Rect2(Vector2.ZERO, battle.size).encloses(battle._buys[0].get_global_rect()), "V10 small battle buy within logical viewport")
	var small_before: Dictionary = model.snapshot()
	var small_cost: int = model.price("crit", int(small_before.bonus.get("crit", 0)))
	await _click(battle._buys[0])
	var small_after: Dictionary = model.snapshot()
	check(small_after.bonus.get("crit", 0) == 2, "V04 GUI purchase")
	check(small_after.coins == small_before.coins - small_cost and int(small_after.revision) == int(small_before.revision) + 1, "V10 small actual purchase exact cost and revision")
	check(battle._buys[0].disabled, "V10 small maximum purchase disabled")
	await _click_point(battle._buys[0].get_global_rect().get_center())
	check(model.snapshot() == small_after, "V10 small maximum click atomic")
	await capture("product_battle_853x480")
	app.set_physics_process(true)
	await _click(battle._first_focus as Button)
	check(app.current_screen_id() == "skill_tree", "V10 actual small product Battle to Tree")
	if app.current_screen_id() != "skill_tree":
		root.size = Vector2i(1024, 576)
		app.queue_free()
		return
	tree = app._router.current as TreeScreen
	await settle()
	web_geometry["small_tree_attack"] = _rect_data(tree._nodes.attack as Control)
	web_geometry["small_tree_done"] = _rect_data(tree._first_focus)
	await _click(tree._nodes.attack as Button)
	check(tree._selected == "attack" and tree._details.visible, "V10 actual small product node detail")
	check(Rect2(Vector2.ZERO, tree._view.size).encloses(tree._details.get_rect()), "V10 small product detail within graph")
	web_geometry["small_tree_detail"] = _rect_data(tree._details)
	web_geometry["small_tree_detail_close"] = _rect_data(tree._detail_close)
	await capture("product_tree_detail_853x480")
	await _key(KEY_ESCAPE)
	await _click(tree._first_focus as Button)
	check(app.current_screen_id() == "battle", "V10 actual small product Tree to Battle")
	root.size = Vector2i(1024, 576)
	await settle()
	if app.current_screen_id() != "battle":
		app.queue_free()
		return
	battle = app._router.current as BattleScreen
	check(not raster.small_active and app.theme.default_font_size == T.BODY, "V10 product restores standard font profile")
	check(app.session_snapshot() == saved and progress.read().data == saved, "V10 small product navigation preserves checkpoint")
	Input.action_press(&"pause")
	# Explicitly simulated signal; legacy real-OS test is still independent.
	root.focus_exited.emit()
	check(not Input.is_action_pressed(&"pause"), "V09 simulated window focus signal releases held pause")
	await _key(KEY_ESCAPE)
	check(app._top_modal() != null, "V09 pause")
	await capture("product_pause")
	if app._top_modal() == null:
		app.queue_free()
		return
	var pause_first: Control = app._top_modal()._first
	check(pause_first.get_theme_stylebox("normal") == app.theme.get_stylebox("normal", &"Phase6MenuButton"), "pause inherits same menu style")
	var pause_settings: Button = app._top_modal().find_child("Action_settings", true, false) as Button
	var pause_exit: Button = app._top_modal().find_child("Action_confirm_exit", true, false) as Button
	if is_instance_valid(pause_settings) and is_instance_valid(pause_exit):
		web_geometry["pause_settings"] = _rect_data(pause_settings)
		web_geometry["pause_exit"] = _rect_data(pause_exit)
		await _click(pause_settings)
		check(app._top_modal() != null and app._top_modal().mode == &"settings", "V09 settings via common menu button")
		if app._top_modal() != null and app._top_modal().mode == &"settings":
			await capture("product_settings")
			var settings: Control = app._top_modal()
			var bgm: Control = settings.find_child("Bus_BGM", true, false) as Control
			var sfx: Control = settings.find_child("Bus_SFX", true, false) as Control
			var apply: Button = settings.find_child("Action_apply", true, false) as Button
			if is_instance_valid(bgm) and is_instance_valid(sfx) and is_instance_valid(apply):
				var slider: HSlider = bgm.get_node("Volume") as HSlider
				var mute: CheckButton = sfx.get_node("Mute") as CheckButton
				web_geometry["bgm_volume"] = _rect_data(slider)
				web_geometry["sfx_mute"] = _rect_data(mute)
				web_geometry["settings_apply"] = _rect_data(apply)
				check(slider.size.x >= T.SETTING_SLIDER and is_equal_approx(bgm.size.y, sfx.size.y), "settings common row sizes")
				check(apply.size.y >= T.BUTTON_MENU, "settings common action height")
				await _click_point(slider.get_global_rect().position + slider.size * Vector2(0.25, 0.5))
				await _click(mute)
				check(slider.value < 1.0 and mute.button_pressed, "settings actual slider and toggle")
				await _click(apply)
				check(app._top_modal() != null and app._top_modal().mode == &"pause", "settings apply returns to pause")
			else:
				check(false, "settings geometry found")
				await _key(KEY_ESCAPE)
	else:
		check(false, "pause geometry found")
	await _key(KEY_ESCAPE)
	check(app._top_modal() == null and app.current_screen_id() == "battle", "V09 resume")
	await _key(KEY_ESCAPE)
	if app._top_modal() != null:
		var menu_action: Button = app._top_modal().find_child("Action_confirm_menu", true, false) as Button
		await _click(menu_action)
		check(app._top_modal() != null and app._top_modal().mode == &"confirm_menu", "confirm modal opens")
		if app._top_modal() != null and app._top_modal().mode == &"confirm_menu":
			await capture("product_confirm")
			var cancel: Button = app._top_modal()._first as Button
			check(cancel.get_theme_font_size("font_size") == T.MENU_TEXT and cancel.size.y >= T.BUTTON_MENU, "confirm common action")
			await _click(cancel)
		await _key(KEY_ESCAPE)
	# Battle outcome notifications and provider status are not session completion.
	var outcome_events: Array[bool] = []
	app.battle_outcome_recorded.connect(func(won: bool) -> void: outcome_events.append(won))
	var before_outcome: Dictionary = model.snapshot()
	check(app.record_battle_outcome(false) and app.record_battle_outcome(true) and outcome_events == [false, true] and app.current_screen_id() == "battle" and model.snapshot().ended and model.snapshot().bonus.is_empty() and app.session_snapshot() == saved, "V05 battle outcomes independent of UI and final result")
	model.credit_coins(50)
	model.set_combat_status(123, 3723, false)
	await settle()
	check(model.snapshot().coins == before_outcome.coins + 50 and battle._coin.text == str(model.snapshot().coins) and battle._kills.text == "123" and battle._time.text == "62:03" and app.current_screen_id() == "battle" and app.session_snapshot() == saved, "V05 provider rewards and long timer independent of session")
	await _key(KEY_B)
	check(app.current_screen_id() == "battle" and app._top_modal() == null, "V5 removed wall shortcut in product")
	await _key(KEY_ESCAPE)
	check(app._top_modal() != null, "V5 ordinary ESC pauses")
	await _key(KEY_ESCAPE)
	check(app.request_final_result(true) and app.current_screen_id() == "result", "result scene via existing contract")
	if app.current_screen_id() == "result":
		await capture("product_result")
		var result_action: Control = app._router.current._first_focus
		check(result_action.get_theme_stylebox("normal") == app.theme.get_stylebox("normal", &"Phase6MenuButton") and result_action.get_theme_font_size("font_size") == T.MENU_TEXT, "result common action")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	var dir: DirAccess = DirAccess.open(base)
	if dir != null:
		for name in dir.get_files():
			dir.remove(name)
	DirAccess.remove_absolute(base)
