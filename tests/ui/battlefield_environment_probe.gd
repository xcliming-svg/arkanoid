extends Node
const FIELD := preload("res://scenes/world/battlefield.tscn")
const TRACE := preload("res://tests/ui/battlefield_environment_exit_trace.gd")
const SEASONS: Array[String] = ["spring","summer","autumn","winter"]
const PILLARS: Array[int] = [5,2,8,3,6]
const LAYERS: Array[String] = ["final","ground","ground_stones","cast","contact","castle","band"]
var view: SubViewport
var screen: TextureRect
var field: Battlefield
var out: String
var captures: int = 0
var failures: int = 0

var trace_mode: String = ""

func _ready() -> void:
	trace_mode = TRACE.mode()
	TRACE.mark(get_tree(),"probe.ready",{},trace_mode)
	if TRACE.mode() == "product-only":
		TRACE.mark(get_tree(),"probe.skipped_product_only")
		get_tree().change_scene_to_file.call_deferred("res://tests/ui/battlefield_environment_product.tscn")
		return
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			out = arg.trim_prefix("--captures=")
	if not OS.has_feature("web") and (out.is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK):
		get_tree().quit(1)
		return
	view = SubViewport.new()
	view.size = Vector2i(1024,576)
	view.world_2d = World2D.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	screen = TextureRect.new()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.texture = view.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.size = Vector2(1024,576)
	add_child(screen)
	field = FIELD.instantiate() as Battlefield
	view.add_child(field)
	TRACE.mark(get_tree(),"probe.view_created")
	await _run()

func _exit_tree() -> void:
	# This is called during both scene replacement and engine teardown.
	# Use the cached mode; do not call JavaScriptBridge during destruction.
	TRACE.mark(get_tree(),"probe.exit_tree",{},trace_mode)

func _run() -> void:
	var env := field.environment
	for season in SEASONS:
		var d := BattlefieldDefinition.load_definition(season)
		if not field.configure(d):
			_fail("configure "+season)
			return
		var candidate := env.prepare_environment(d,5,true)
		if not env.commit_environment(candidate):
			_fail("prepare "+season)
			return
		TRACE.mark(get_tree(),"probe.season_configured",{"season":season})
		for pillar in PILLARS:
			if not env.select_pillar(pillar):
				_fail("pillar")
				return
			for stones: bool in [true,false]:
				var key := "%s-%d-%s" % [season,pillar,"on" if stones else "off"]
				var modes: Array[String] = ["view"]
				if not OS.has_feature("web"):
					modes.append("world")
				for mode in modes:
					view.size = Vector2i(1024,576) if mode == "view" else d.world_size
					field.camera.zoom = field.projection_zoom if mode == "view" else Vector2.ONE
					field.camera.position = Vector2(d.world_size)/2.0
					field.camera.force_update_scroll()
					for layer in LAYERS:
						_set_layer(layer,stones)
						await _capture(key+"-"+mode+"-"+layer)
						if failures > 0:
							return
				view.size = Vector2i(1024,576)
				field.camera.zoom = field.projection_zoom
				field.camera.force_update_scroll()
	_set_layer("final",true)
	TRACE.mark(get_tree(),"probe.captures_complete",{"captures":captures})
	if not OS.has_feature("web"):
		await _union_fixture()
		if failures > 0:
			return
	# Finish the environment capture lifecycle before starting the next scene.
	# The screen must not retain a texture referring to a deleted Viewport.
	var view_id := view.get_instance_id()
	var tracked := TRACE.subtree_ids(view)
	tracked.append(screen.get_instance_id())
	var resources := TRACE.resource_ids(view)
	resources.merge(TRACE.resource_ids(screen),true)
	TRACE.mark(get_tree(),"probe.release_before",{"tracked":TRACE.ids_alive(tracked),"tracked_resources":TRACE.resources_alive(resources)})
	screen.texture = null
	screen.queue_free()
	view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	view.queue_free()
	TRACE.mark(get_tree(),"probe.release_queued",{"tracked":TRACE.ids_alive(tracked),"tracked_resources":TRACE.resources_alive(resources)})
	for i in range(3):
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		TRACE.mark(get_tree(),"probe.release_frame",{"index":i,"tracked":TRACE.ids_alive(tracked),"tracked_resources":TRACE.resources_alive(resources)})
	if is_instance_id_valid(view_id):
		_fail("capture viewport not released")
		return
	screen = null
	view = null
	field = null
	if OS.has_feature("web"):
		TRACE.mark(get_tree(),"probe.release_complete",{"tracked":TRACE.ids_alive(tracked),"tracked_resources":TRACE.resources_alive(resources)})
		JavaScriptBridge.eval("window.__arkanoidEnvironmentDone=true",true)
		if TRACE.mode() == "probe-only":
			TRACE.mark(get_tree(),"probe.isolated_exit_ready")
			return
		TRACE.mark(get_tree(),"probe.change_to_product")
		if get_tree().change_scene_to_file("res://tests/ui/battlefield_environment_product.tscn") != OK:
			_fail("product QA scene")
		return
	print("ARKANOID_ENVIRONMENT_NATIVE_PROBE_OK captures=",captures)
	get_tree().quit(0)

func _set_layer(layer: String, stones: bool) -> void:
	var env := field.environment
	env.ground.visible = layer in ["final","ground","ground_stones"]
	env.cast_shadows.visible = layer in ["final","cast"]
	env.contact_shadows.visible = layer in ["final","contact"]
	env.castle.visible = layer in ["final","castle"]
	env.band.visible = layer in ["final","band"]
	env.set_show_stones(stones and layer != "ground")

func _capture(key: String) -> void:
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__arkanoidEnvAck=''; window.__arkanoidEnvFrame="+JSON.stringify(key),true)
		var start := Time.get_ticks_msec()
		while str(JavaScriptBridge.eval("window.__arkanoidEnvAck || ''",true)) != key:
			if Time.get_ticks_msec()-start > 90000:
				_fail("browser acknowledgement "+key)
				return
			await get_tree().process_frame
	else:
		var image := view.get_texture().get_image()
		if image == null or image.is_empty() or image.save_png(out.path_join(key+".png")) != OK:
			_fail("capture "+key)
			return
	captures += 1

func _union_fixture() -> void:
	var env := field.environment
	_set_layer("cast",false)
	(field.get_node("ViewportBacking") as CanvasLayer).visible = false
	view.transparent_bg = true
	var a := env.cast_shadows.add_caster(self)
	var b := env.cast_shadows.add_caster(self)
	var image := Image.create_empty(20,20,false,Image.FORMAT_RGBA8)
	image.fill(Color.WHITE)
	var tex := ImageTexture.create_from_image(image)
	env.cast_shadows.update_caster(a,tex,Rect2(0,0,20,20),Transform2D(0,Vector2(100,100)))
	env.cast_shadows.update_caster(b,tex,Rect2(0,0,20,20),Transform2D(0,Vector2(110,100)))
	view.size = Vector2i(env.definition.world_size)
	field.camera.zoom = Vector2.ONE
	field.camera.position = Vector2(view.size)/2
	field.camera.force_update_scroll()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var mask := view.get_texture().get_image()
	if absf(mask.get_pixel(104,105).a*255-46) > 1.1 or absf(mask.get_pixel(115,105).a*255-46) > 1.1:
		_fail("cast union alpha")
		return
	if mask.save_png(out.path_join("cast-union.png")) != OK:
		_fail("union capture")
		return
	env.cast_shadows.remove_caster(a)
	env.cast_shadows.remove_caster(b)
	_set_layer("contact",false)
	var bands: Array[Dictionary] = [{"rect":Rect2(100,100,20,20),"alpha":1.0},{"rect":Rect2(110,100,20,20),"alpha":1.0}]
	env.contact_shadows.set_bands(bands)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	mask = view.get_texture().get_image()
	if absf(mask.get_pixel(104,105).a*255-92) > 1.1 or absf(mask.get_pixel(115,105).a*255-92) > 1.1:
		_fail("contact union alpha")
		return
	if mask.save_png(out.path_join("contact-union.png")) != OK:
		_fail("union capture")
		return
	env.clear_dynamic()
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	if view.get_texture().get_image().get_pixel(115,105).a > 1.0/255.0:
		_fail("contact removal")
		return

func _fail(message: String) -> void:
	failures += 1
	printerr("BATTLEFIELD_ENVIRONMENT_PROBE_FAIL ",message)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.__arkanoidEnvironmentError="+JSON.stringify(message),true)
	get_tree().quit(1)
