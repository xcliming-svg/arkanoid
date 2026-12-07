extends SceneTree
## QA-only controlled comparisons. No product source or saved data writes.
const UI = preload("res://scripts/ui/components/phase6_ui.gd")
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const OUT: String = "res://build/ui_rendering_quality/experiments/native"
const RESOLUTIONS: Array[Vector2i] = [Vector2i(853,480), Vector2i(1024,576), Vector2i(1280,720), Vector2i(1920,1080), Vector2i(2048,1152), Vector2i(1024,768)]
const CASES: Array[String] = ["baseline", "filter_nearest", "filter_linear", "margin_5", "expanded_center", "separate_center", "align_physical"]
var surface: Control
var theme: Theme
var rows: Array[Dictionary] = []
var failures: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _settle() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func _require(value: bool, message: String) -> void:
	if not value:
		failures += 1
		printerr("RENDERING_LAB_FAIL ", message)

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

func _panel(id: String, box: StyleBoxTexture, rect: Rect2, fill: Color, variant: String, stretch: Transform2D) -> Dictionary:
	var frame: StyleBoxTexture = box.duplicate() as StyleBoxTexture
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
	panel.add_theme_stylebox_override("panel",frame)
	panel.position = pos
	panel.size = rect.size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	surface.add_child(panel)
	return {"id":id,"rect":_rect_data(Rect2(panel.position,panel.size)),"expected_rgba":fill.to_html(),"texture_size":[frame.texture.get_width(),frame.texture.get_height()],"margins":[frame.get_texture_margin(SIDE_LEFT),frame.get_texture_margin(SIDE_TOP),frame.get_texture_margin(SIDE_RIGHT),frame.get_texture_margin(SIDE_BOTTOM)],"draw_center":frame.draw_center}

func _alpha_panel(id: String, pos: Vector2, bg: Color) -> Dictionary:
	var background := ColorRect.new()
	background.color = bg
	background.position = pos - Vector2(4,4)
	background.size = Vector2(136,40)
	surface.add_child(background)
	var box: StyleBoxTexture = theme.get_stylebox("pressed","Phase6Button") as StyleBoxTexture
	var panel := Panel.new()
	panel.add_theme_stylebox_override("panel",box)
	panel.position = pos
	panel.size = Vector2(128,32)
	surface.add_child(panel)
	return {"id":id,"rect":_rect_data(Rect2(panel.position,panel.size)),"background_rgba":bg.to_html(),"texture":box.texture.resource_path,"margins":[4,3,3,3]}

func _run() -> void:
	if DisplayServer.get_name() == "headless" or DirAccess.dir_exists_absolute(OUT):
		printerr("RENDERING_LAB_FAIL native display required and fresh output directory required")
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(OUT) != OK:
		quit(1)
		return
	theme = UI.GENERATED.duplicate() as Theme
	UI._install_frames(theme)
	var status: StyleBoxTexture = theme.get_stylebox("panel","Phase6Status") as StyleBoxTexture
	var slot: StyleBoxTexture = theme.get_stylebox("normal","Phase6Slot") as StyleBoxTexture
	var locked: StyleBoxTexture = theme.get_stylebox("disabled","Phase6Slot") as StyleBoxTexture
	for state in ["normal","hover","pressed","hover_pressed","disabled"]:
		var style: StyleBoxTexture = theme.get_stylebox(state,"Phase6Slot") as StyleBoxTexture
		_require(style.texture.get_image().save_png(OUT.path_join("source_slot_"+state+".png")) == OK,"source slot "+state)
	_require(status.texture.get_image().save_png(OUT.path_join("source_status.png")) == OK,"source status")
	for res in RESOLUTIONS:
		root.size = res
		await _settle()
		for variant in CASES:
			surface = Control.new()
			root.add_child(surface)
			surface.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			var ratio: float = minf(float(root.size.x)/1024.0,float(root.size.y)/576.0)
			var fractional: bool = ratio < 1.0 or not is_equal_approx(ratio,roundf(ratio))
			surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if fractional else CanvasItem.TEXTURE_FILTER_NEAREST
			if variant == "filter_nearest":
				surface.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			elif variant == "filter_linear":
				surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			var backdrop := ColorRect.new()
			backdrop.color = T.WORLD
			backdrop.size = Vector2(1024,576)
			surface.add_child(backdrop)
			await _settle()
			var stretch: Transform2D = root.get_stretch_transform()
			var fixtures: Array[Dictionary] = []
			fixtures.append(_panel("status",status,Rect2(742,485,244,84),T.SURFACE,variant,stretch))
			fixtures.append(_panel("slot",slot,Rect2(316,489,48,48),T.SURFACE,variant,stretch))
			fixtures.append(_panel("node",slot,Rect2(278.928558,369.357178,29,29),T.SURFACE,variant,stretch))
			fixtures.append(_panel("root",status,Rect2(424.642853,425.214294,29,29),T.SURFACE,variant,stretch))
			fixtures.append(_panel("locked",locked,Rect2(100.25,100.75,48,48),T.WORLD,variant,stretch))
			fixtures.append(_alpha_panel("alpha_dark",Vector2(40,220),T.WORLD))
			fixtures.append(_alpha_panel("alpha_light",Vector2(40,270),Color("#E0E0E0")))
			await _settle()
			var img: Image = root.get_texture().get_image()
			var name: String = "%dx%d_%s" % [res.x,res.y,variant]
			_require(img != null and not img.is_empty() and img.save_png(OUT.path_join(name+".png")) == OK,"capture "+name)
			if img != null:
				rows.append({"capture":name,"requested":[res.x,res.y],"window":[root.size.x,root.size.y],"image":[img.get_width(),img.get_height()],"stretch":[stretch.x.x,stretch.y.y,stretch.origin.x,stretch.origin.y],"filter":int(surface.texture_filter),"variant":variant,"fixtures":fixtures})
			root.remove_child(surface)
			surface.queue_free()
			await process_frame
	var file: FileAccess = FileAccess.open(OUT.path_join("cases.json"),FileAccess.WRITE)
	_require(file != null,"case report")
	if file != null:
		file.store_string(JSON.stringify({"rows":rows,"failures":failures},"\t"))
		file.close()
	_require(rows.size() == RESOLUTIONS.size()*CASES.size(),"complete matrix")
	print("RENDERING_LAB_CASES ",rows.size()," failed=",failures)
	if failures == 0:
		print("RENDERING_LAB_OK")
	quit(0 if failures == 0 else 1)
