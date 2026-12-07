extends Control
## Shared Native/Web QA-only fixture. Uses product resources; no product save or logic mutation.
const SplitFrameCandidate = preload("res://tests/ui/rendering_quality_split_frame_candidate.gd")
const UI = preload("res://scripts/ui/components/phase6_ui.gd")
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const FONT = preload("res://assets/ui/fonts/fusion-pixel-10px-proportional-ko.ttf")
const GalleryScene = preload("res://tests/ui/ui_gallery.tscn")
const GalleryScript = preload("res://tests/ui/ui_gallery.gd")
const TreeScreen = preload("res://scripts/ui/skill_tree_screen.gd")
const Overlay = preload("res://scripts/ui/overlay.gd")
const OverlayScene = preload("res://scenes/ui/overlay.tscn")
const Schemas = preload("res://scripts/persistence/schemas.gd")
const ASSET_IDS: Array[String] = ["button_normal","button_hover","button_pressed","button_disabled","resume_normal","resume_hover","resume_pressed","resume_disabled","buy_normal","buy_hover","buy_pressed","buy_disabled","scroll_track","scroll_grabber","scroll_hover","scroll_pressed","slider_track","slider_area","slider_area_hover","slider_grabber","slider_hover","slider_disabled","toggle_checked","toggle_unchecked","toggle_checked_disabled","toggle_unchecked_disabled"]
const LAB_CASES: Array[String] = ["baseline","filter_nearest","filter_linear","margin_5","expanded_center","separate_center","align_physical","split_candidate","applied"]
const ZOOMS: Array[float] = [0.35,0.80,1.50,0.607142857142857]
var surface: Control
var root: Window
var gallery: GalleryScript
var bridge: JavaScriptObject
var callback: JavaScriptObject
var busy: bool = false
var last_result: Dictionary = {}
var targets: Dictionary = {}
var pointer: Vector2 = Vector2(8,8)
var range_press_evidence: Dictionary = {}

func _ready() -> void:
	root = get_tree().root
	var local: Theme = UI.GENERATED.duplicate() as Theme
	var font: FontFile = FONT.duplicate() as FontFile
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font.oversampling = 1.0
	local.default_font = font
	theme = local
	UI.apply(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if OS.has_feature("web"):
		bridge = JavaScriptBridge.get_interface("window")
		callback = JavaScriptBridge.create_callback(_web_request)
		bridge.rqPrepare = callback
		bridge.rqReady = true

func _web_request(args: Array) -> void:
	if args.size() != 1 or busy:
		return
	bridge.rqResult = ""
	bridge.rqResult = JSON.stringify(await prepare(String(args[0])))

func _settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

func _rect_data(rect: Rect2) -> Array:
	return [rect.position.x, rect.position.y, rect.size.x, rect.size.y]

func _expanded(source: Image) -> Image:
	# Preserve all four rings and their corner/edge colors; expand the center
	# from 4x4 to 76x76 without changing texture margins or destination geometry.
	var result: Image = Image.create_empty(84,84,false,Image.FORMAT_RGBA8)
	for y in range(84):
		for x in range(84):
			var u: int = x if x < 4 else x - 72 if x >= 80 else 4 + int(float(x - 4) * 4.0 / 76.0)
			var v: int = y if y < 4 else y - 72 if y >= 80 else 4 + int(float(y - 4) * 4.0 / 76.0)
			result.set_pixel(x,y,source.get_pixel(u,v))
	return result

func _panel(id: String, box: StyleBox, rect: Rect2, fill: Color, variant: String, stretch: Transform2D) -> Dictionary:
	var frame: StyleBoxTexture = UI.source_frame(box).duplicate() as StyleBoxTexture
	var pos: Vector2 = rect.position
	if variant == "align_physical":
		pos = stretch.affine_inverse() * (stretch * pos).round()
	if variant == "margin_5":
		for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
			frame.set_texture_margin(side,5.0)
	if variant == "expanded_center":
		frame.texture = ImageTexture.create_from_image(_expanded(box.texture.get_image()))
	if variant == "separate_center":
		frame.draw_center = false
		var background := ColorRect.new()
		background.color = fill
		background.position = pos
		background.size = rect.size
		surface.add_child(background)
	var panel := Panel.new()
	var rendered: StyleBox = box if variant == "applied" else SplitFrameCandidate.from_texture(frame,true) if variant == "split_candidate" else frame
	panel.add_theme_stylebox_override("panel",rendered)
	panel.position = pos
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(panel)
	var palette: Array[String] = []
	var source_image: Image = frame.texture.get_image()
	for y in range(source_image.get_height()):
		for x in range(source_image.get_width()):
			var rgba: String = source_image.get_pixel(x,y).to_html()
			if not palette.has(rgba):
				palette.append(rgba)
	return {"id":id,"source_palette":palette,"rect":_rect_data(Rect2(panel.position,panel.size)),"expected_rgba":fill.to_html(),"texture_size":[frame.texture.get_width(),frame.texture.get_height()],"margins":[frame.get_texture_margin(SIDE_LEFT),frame.get_texture_margin(SIDE_TOP),frame.get_texture_margin(SIDE_RIGHT),frame.get_texture_margin(SIDE_BOTTOM)],"draw_center":frame.draw_center if rendered is StyleBoxTexture else false,"split_candidate":not rendered is StyleBoxTexture}

func _alpha_panel(id: String, pos: Vector2, bg: Color) -> Dictionary:
	var background := ColorRect.new()
	background.color = bg
	background.position = pos - Vector2(4,4)
	background.size = Vector2(136,40)
	surface.add_child(background)
	var box: StyleBox = theme.get_stylebox("pressed","Phase6Button")
	var source: StyleBoxTexture = UI.source_frame(box)
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",box)
	panel.position = pos
	panel.size = Vector2(128,32)
	surface.add_child(panel)
	return {"id":id,"rect":_rect_data(Rect2(panel.position,panel.size)),"background_rgba":bg.to_html(),"texture":source.texture.resource_path,"margins":[4,3,3,3]}


func _asset_style(id: String) -> StyleBox:
	var parts: PackedStringArray = id.split("_",false,1)
	var role: String = ""
	var state: String = parts[1]
	match parts[0]:
		"button": role = "Phase6Button"
		"resume": role = "Phase6Command"
		"buy": role = "Phase6Buy"
		"scroll":
			role = "VScrollBar"
			state = {"track":"scroll","grabber":"grabber","hover":"grabber_highlight","pressed":"grabber_pressed"}.get(state,"")
		"slider":
			role = "HSlider"
			state = {"track":"slider","area":"grabber_area","area_hover":"grabber_area_highlight"}.get(state,"")
	if role.is_empty() or state.is_empty():
		return null
	return theme.get_stylebox(state,role)

func _asset_atlas(background_color: Color, variant: String) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	var back := ColorRect.new()
	back.color = background_color
	back.size = Vector2(1024,576)
	surface.add_child(back)
	for i in range(ASSET_IDS.size()):
		var id: String = ASSET_IDS[i]
		var p: Vector2 = Vector2(16+int(i%7)*144,20+int(i/7)*132)
		var style: StyleBox = _asset_style(id)
		var bounds: Rect2
		var source: Texture2D = load("res://assets/ui/approved/guiassets/"+id+".png") as Texture2D
		var row: Dictionary = {"id":id,"source":source.resource_path,"source_size":[source.get_width(),source.get_height()],"background_rgba":background_color.to_html()}
		if style != null:
			var panel := Panel.new()
			var box: StyleBoxTexture = UI.source_frame(style).duplicate() as StyleBoxTexture
			var sz: Vector2 = Vector2(112,40)
			if id.begins_with("buy_"):
				sz = Vector2(48,24)
			elif id.begins_with("scroll_"):
				sz = Vector2(6,84)
			elif id.begins_with("slider_"):
				sz = Vector2(112,6)
			panel.position = p
			panel.size = sz
			var rendered: StyleBox = style if variant == "applied" else SplitFrameCandidate.from_texture(box,false) if variant == "split_candidate" else box
			panel.add_theme_stylebox_override("panel",rendered)
			surface.add_child(panel)
			bounds = Rect2(panel.position,panel.size)
			row.merge({"theme_texture":box.texture.resource_path,"kind":"stylebox","margins":[box.get_texture_margin(SIDE_LEFT),box.get_texture_margin(SIDE_TOP),box.get_texture_margin(SIDE_RIGHT),box.get_texture_margin(SIDE_BOTTOM)],"content_margins":[box.get_margin(SIDE_LEFT),box.get_margin(SIDE_TOP),box.get_margin(SIDE_RIGHT),box.get_margin(SIDE_BOTTOM)],"axis_modes":[int(box.axis_stretch_horizontal),int(box.axis_stretch_vertical)],"draw_center":box.draw_center if rendered is StyleBoxTexture else false,"split_candidate":not rendered is StyleBoxTexture})
		else:
			var icon := TextureRect.new()
			var role: String = "HSlider" if id.begins_with("slider_") else "CheckButton"
			var state: String = {"slider_grabber":"grabber","slider_hover":"grabber_highlight","slider_disabled":"grabber_disabled","toggle_checked":"checked","toggle_unchecked":"unchecked","toggle_checked_disabled":"checked_disabled","toggle_unchecked_disabled":"unchecked_disabled"}[id]
			icon.texture = theme.get_icon(state,role)
			row["theme_texture"] = icon.texture.resource_path
			icon.position = p
			icon.size = source.get_size()
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_SCALE
			surface.add_child(icon)
			bounds = Rect2(icon.position,icon.size)
			row["kind"] = "icon"
		var label := Label.new()
		label.text = id
		label.position = p + Vector2(0,92)
		label.add_theme_color_override("font_color",Color.BLACK if background_color.r > 0.5 else Color.WHITE)
		label.add_theme_font_size_override("font_size",10)
		surface.add_child(label)
		row["rect"] = _rect_data(bounds)
		row["variant"] = variant
		rows.append(row)
	return rows

func _controls(node: Node, rows: Array[Dictionary]) -> void:
	if node is Control and node.is_visible_in_tree():
		var c := node as Control
		if not c.theme_type_variation.is_empty() or c is BaseButton or c is Slider or c is ScrollBar or c is PanelContainer:
			var tr: Transform2D = c.get_global_transform_with_canvas()
			var r: Dictionary = {"path":str(c.get_path()),"name":str(c.name),"role":str(c.theme_type_variation),"class":c.get_class(),"rect":_rect_data(c.get_global_rect()),"canvas_origin":[tr.origin.x,tr.origin.y],"canvas_basis":[[tr.x.x,tr.x.y],[tr.y.x,tr.y.y]],"size":[c.size.x,c.size.y],"texture_filter":int(c.texture_filter),"focus":c.has_focus(),"modulate":c.modulate.to_html()}
			if c is BaseButton:
				var b := c as BaseButton
				r.merge({"draw_mode":int(b.get_draw_mode()),"disabled":b.disabled,"pressed":b.button_pressed,"hovered":b.is_hovered()})
			if c is Range:
				r["value"] = (c as Range).value
			rows.append(r)
	for child in node.get_children():
		_controls(child,rows)

func _motion(point: Vector2, held: bool = false) -> void:
	var event := InputEventMouseMotion.new()
	event.position = point
	event.global_position = point
	event.relative = point - pointer
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	pointer = point
	root.push_input(event,true)
	await get_tree().process_frame

func _mouse(pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = pointer
	event.global_position = pointer
	event.button_index = MOUSE_BUTTON_LEFT
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	event.pressed = pressed
	root.push_input(event,true)
	await get_tree().process_frame

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.physical_keycode = code
	event.pressed = true
	root.push_input(event,true)
	await get_tree().process_frame
	event = event.duplicate() as InputEventKey
	event.pressed = false
	root.push_input(event,true)
	await _settle()

func _role_grid() -> void:
	var back := ColorRect.new()
	back.color = T.WORLD
	back.size = Vector2(1024,576)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(back)
	var roles: Array[String] = ["Phase6Button","Phase6Command","Phase6MenuButton","Phase6Compact","Phase6IconButton","Phase6Buy","Phase6Slot"]
	for i in range(roles.size()):
		var role: String = roles[i]
		for j in range(3):
			var button := Button.new()
			button.name = role + ["_normal","_disabled","_selected"][j]
			button.theme_type_variation = StringName(role)
			button.position = Vector2(16+i*144,24+j*76)
			button.size = Vector2(48,48) if role == "Phase6Slot" else Vector2(48,24) if role == "Phase6Buy" else Vector2(112,40)
			button.text = "Test"
			button.disabled = j == 1
			button.toggle_mode = role in ["Phase6Compact","Phase6Slot"]
			button.set_pressed_no_signal(j == 2 and button.toggle_mode)
			if j == 2 and not button.toggle_mode:
				button.free()
				continue
			surface.add_child(button)
			if j == 0:
				targets[role] = button
		var label := Label.new()
		label.text = role
		label.position = Vector2(16+i*144,4)
		label.add_theme_font_size_override("font_size",10)
		surface.add_child(label)
	for j in range(2):
		var slider := HSlider.new()
		slider.name = "Slider_" + str(j)
		slider.position = Vector2(48,292+j*40)
		slider.size = Vector2(180,24)
		slider.max_value = 100
		slider.value = 50
		slider.editable = j == 0
		surface.add_child(slider)
		if j == 0:
			targets["HSlider"] = slider
	for j in range(4):
		var toggle := CheckButton.new()
		toggle.name = "Toggle_" + str(j)
		toggle.text = "Mute"
		toggle.position = Vector2(300,280+j*40)
		toggle.size = Vector2(128,32)
		toggle.disabled = j >= 2
		toggle.set_pressed_no_signal(j%2 == 1)
		surface.add_child(toggle)
		if j == 0:
			targets["CheckButton"] = toggle
	var scroll := VScrollBar.new()
	scroll.name = "Scroll"
	scroll.position = Vector2(500,280)
	scroll.size = Vector2(6,180)
	scroll.max_value = 100
	scroll.page = 35
	scroll.value = 30
	surface.add_child(scroll)
	targets["VScrollBar"] = scroll

func _role_state(target: Control, state: String) -> Dictionary:
	var observed: bool = false
	var button := target as BaseButton
	match state:
		"focus":
			if target.focus_mode == Control.FOCUS_NONE:
				return {"state_result": "N/A", "state_reason": "control is not focusable", "focus_mode": int(target.focus_mode)}
			if target.focus_mode == Control.FOCUS_ACCESSIBILITY:
				return {"state_result": "N/A", "state_reason": "ordinary pointer/Tab focus N/A for accessibility-only mode; separate screen-reader focus NOT_RUN", "focus_mode": int(target.focus_mode)}
			observed = target.has_focus()
		"hover":
			var hovered: Control = root.gui_get_hovered_control()
			observed = hovered != null and (hovered == target or target.is_ancestor_of(hovered))
			if button != null:
				observed = observed and button.get_draw_mode() == BaseButton.DRAW_HOVER
		"pressed":
			if button == null:
				# Range drag verifies actual interaction, not the pressed texture itself.
				if target is Range and range_press_evidence.get("drag_value_changed", false):
					return {"state_result": "NOT_RUN", "state_reason": "range drag value changed; pressed texture still requires independent pixel comparison", "range_drag": range_press_evidence.duplicate()}
				return {"state_result": "FAIL", "state_reason": "range drag not observed", "range_drag": range_press_evidence.duplicate()}
			observed = button.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
		"selected":
			observed = button != null and button.button_pressed and button.get_draw_mode() in [BaseButton.DRAW_PRESSED, BaseButton.DRAW_HOVER_PRESSED]
		_:
			return {"error": "unknown role state " + state}
	return {"state_result": "PASS" if observed else "FAIL"}

func _clear() -> void:
	if root.gui_is_dragging():
		await _key(KEY_ESCAPE)
	await _mouse(false)
	await _motion(Vector2(8,8))
	targets.clear()
	range_press_evidence.clear()
	if is_instance_valid(surface):
		remove_child(surface)
		surface.queue_free()
	surface = Control.new()
	add_child(surface)
	surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gallery = null
	await get_tree().process_frame

func prepare(id: String) -> Dictionary:
	busy = true
	await _clear()
	var ratio: float = minf(float(root.size.x)/1024.0,float(root.size.y)/576.0)
	var fractional: bool = ratio < 1.0 or not is_equal_approx(ratio,roundf(ratio))
	surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if fractional else CanvasItem.TEXTURE_FILTER_NEAREST
	var parts: PackedStringArray = id.split(":")
	var fixtures: Array[Dictionary] = []
	var extra: Dictionary = {}
	await _settle()
	var stretch: Transform2D = root.get_stretch_transform()
	if parts[0] == "lab" and parts.size() == 2 and parts[1] in LAB_CASES:
		var variant: String = parts[1]
		if variant == "filter_nearest":
			surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		elif variant == "filter_linear":
			surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		var back := ColorRect.new()
		back.color = T.WORLD
		back.size = Vector2(1024,576)
		surface.add_child(back)
		var status: StyleBox = theme.get_stylebox("panel","Phase6Status")
		var slot: StyleBox = theme.get_stylebox("normal","Phase6Slot")
		var locked: StyleBox = theme.get_stylebox("disabled","Phase6Slot")
		fixtures.append(_panel("status",status,Rect2(742,485,244,84),T.SURFACE,variant,stretch))
		fixtures.append(_panel("slot",slot,Rect2(316,489,48,48),T.SURFACE,variant,stretch))
		fixtures.append(_panel("node",slot,Rect2(278.928558,369.357178,29,29),T.SURFACE,variant,stretch))
		fixtures.append(_panel("root",status,Rect2(424.642853,425.214294,29,29),T.SURFACE,variant,stretch))
		fixtures.append(_panel("locked",locked,Rect2(100.25,100.75,48,48),T.WORLD,variant,stretch))
		fixtures.append(_alpha_panel("alpha_dark",Vector2(40,220),T.WORLD))
		fixtures.append(_alpha_panel("alpha_light",Vector2(40,270),Color("#E0E0E0")))
	elif parts[0] == "assets" and parts.size() == 3 and parts[1] in ["dark","light"] and parts[2] in ["baseline","nearest","split_candidate","applied"]:
		if parts[2] == "nearest":
			surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		fixtures = _asset_atlas(T.WORLD if parts[1] == "dark" else Color("#E0E0E0"),parts[2])
	elif parts[0] == "roles" and parts.size() == 3:
		_role_grid()
		await _settle()
		var target: Control = targets.get(parts[1]) as Control
		if target != null:
			var point: Vector2 = target.get_global_rect().get_center()
			if target is VScrollBar:
				point.y = target.get_global_rect().position.y + target.size.y * 0.47
			if parts[2] in ["hover","pressed","selected"]:
				await _motion(point)
				await _settle()
				# Reassert the same pointer location if a native mouse event displaced the synthetic hover.
				if target is BaseButton and not (target as BaseButton).is_hovered():
					await _motion(point)
					await _settle()
				if parts[2] != "hover":
					await _mouse(true)
					if parts[2] == "pressed" and target is Range:
						var range_control := target as Range
						var initial: float = range_control.value
						var destination: Vector2 = point + (Vector2(0, target.size.y * 0.15) if target is VScrollBar else Vector2(target.size.x * 0.15, 0))
						await _motion(destination, true)
						await _settle()
						range_press_evidence = {"value_after_down": initial, "value_after_motion": range_control.value, "drag_value_changed": not is_equal_approx(initial, range_control.value), "down": [point.x, point.y], "motion": [destination.x, destination.y]}
					if parts[2] == "selected":
						await _mouse(false)
						await _motion(Vector2(8,8))
			elif parts[2] == "focus":
				# Respect actual focus policy; do not force a click-only control into Tab traversal.
				extra["focus_mode"] = int(target.focus_mode)
				if target.focus_mode == Control.FOCUS_CLICK:
					await _motion(point)
					await _mouse(true)
					await _mouse(false)
					extra["focus_input"] = "pointer click (Tab N/A for click-only mode)"
				elif target.focus_mode == Control.FOCUS_ALL:
					var previous: Control = target.find_prev_valid_focus()
					if previous != null:
						previous.grab_focus()
						await _key(KEY_TAB)
					extra["focus_input"] = "Tab traversal"
			await _settle()
			extra.merge({"target":parts[1],"state_requested":parts[2],"input_method":"Godot viewport injected pointer/keyboard","target_path":str(target.get_path()),"focus":target.has_focus()})
			extra.merge(_role_state(target, parts[2]))
			if target is BaseButton:
				var button := target as BaseButton
				extra.merge({"draw_mode":int(button.get_draw_mode()),"pressed":button.button_pressed,"hovered":button.is_hovered()})
		elif parts[1] != "all":
			extra["error"] = "target not found"
	elif parts[0] == "overlay" and parts.size() == 2:
		var overlay := OverlayScene.instantiate() as Overlay
		overlay.configure(StringName(parts[1]),Schemas.default_settings())
		surface.add_child(overlay)
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.focus_default()
		extra["fixture_method"] = "actual overlay scene, isolated default settings"
	elif (parts[0] in ["tree","battle"] and parts.size() == 2) or (parts[0] == "tree_input" and parts.size() == 3):
		gallery = GalleryScene.instantiate() as GalleryScript
		surface.add_child(gallery)
		gallery.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		gallery.set_chrome_visible(false)
		gallery.set_fixture(int(parts[1]) if parts[0] == "battle" else 2)
		gallery.show_page("battle" if parts[0] == "battle" else "skill_tree")
		await _settle()
		extra["fixture"] = gallery.fixture_kind
		if parts[0] != "battle":
			var tree := gallery.screen as TreeScreen
			tree._set_view(true)
			await _settle()
			var requested_zoom: float = ZOOMS[int(parts[1])]
			tree._zoom_at(requested_zoom-tree._zoom,tree._view.size/2.0)
			await _settle()
			extra.merge({"zoom_requested":requested_zoom,"zoom_actual":tree._zoom,"pan":[tree._pan.x,tree._pan.y],"fixture_method":"QA direct zoom call, not input"})
			if parts[0] == "tree_input":
				tree._ensure_visible("attack")
				await _settle()
				var node: Button = tree._nodes.attack
				var point: Vector2 = node.get_global_rect().get_center()
				await _motion(point)
				if parts[2] in ["pressed","selected","drag"]:
					await _mouse(true)
					if parts[2] == "selected":
						await _mouse(false)
					elif parts[2] == "drag":
						var dest: Vector2 = (tree._slots[0] as Control).get_global_rect().get_center()
						for i in range(1,9):
							await _motion(point.lerp(dest,float(i)/8.0),true)
				await _settle()
				var dragging: bool = root.gui_is_dragging()
				extra.merge({"zoom_actual":tree._zoom,"pan":[tree._pan.x,tree._pan.y],"state_requested":parts[2],"input_method":"Godot viewport injected pointer","node_draw_mode":int(node.get_draw_mode()),"node_pressed":node.button_pressed,"node_hovered":node.is_hovered(),"dragging":dragging,"selection":tree._selected})
				if parts[2] == "drag":
					var payload: Variant = root.gui_get_drag_data()
					extra["state_result"] = "PASS" if dragging and payload is Dictionary and payload.get("id") == "attack" and payload.get("origin") == node.get_instance_id() else "FAIL"
				else:
					extra.merge(_role_state(node, parts[2]))
					if parts[2] == "selected" and tree._selected != "attack":
						extra["state_result"] = "FAIL"

	else:
		busy = false
		last_result = {"error":"unknown fixture "+id}
		return last_result
	await _settle()
	var controls: Array[Dictionary] = []
	_controls(surface,controls)
	stretch = root.get_stretch_transform()
	var visible: Rect2 = root.get_visible_rect()
	last_result = {"case":id,"window":[root.size.x,root.size.y],"logical":[root.content_scale_size.x,root.content_scale_size.y],"viewport":_rect_data(visible),"stretch":[stretch.x.x,stretch.y.y,stretch.origin.x,stretch.origin.y],"filter":int(surface.texture_filter),"fixtures":fixtures,"controls":controls,"extra":extra}
	busy = false
	return last_result
