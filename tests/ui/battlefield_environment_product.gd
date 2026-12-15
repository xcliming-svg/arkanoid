extends Node
## Actual app and input path with isolated V1 stores; QA scene only.
const MAIN = preload("res://scenes/main.tscn")
const TRACE := preload("res://tests/ui/battlefield_environment_exit_trace.gd")
const APP = preload("res://scripts/main.gd")
const BATTLE = preload("res://scripts/ui/battle_screen.gd")
const STORE = preload("res://scripts/persistence/json_store.gd")
const SCHEMAS = preload("res://scripts/persistence/schemas.gd")
const STAGES: Array[int] = [1,5,9,13]
const RESOLUTIONS: Array[Vector2i] = [Vector2i(1024,576),Vector2i(1365,768),Vector2i(1280,800),Vector2i(853,480)]
var failures: int = 0
var checks: int = 0
var serial: int = 0
var out: String
var base: String
var app: APP

var trace_mode: String = ""

func _ready() -> void:
	trace_mode = TRACE.mode()
	# QA-only A/B: the product still uses its real GUI and _unhandled_input
	# route; only the root viewport's optional collider picking is disabled.
	var disable_picking := OS.has_feature("web") and bool(JavaScriptBridge.eval("window.__arkanoidExitTraceDisablePicking===true",true))
	if disable_picking:
		get_tree().root.physics_object_picking = false
	else:
		check(ProjectSettings.get_setting("physics/common/enable_object_picking") == false, "product project disables physics picking")
		check(not get_tree().root.physics_object_picking, "root picking disabled without QA override")
	TRACE.mark(get_tree(),"product.ready",{"picking_disabled_by_control":disable_picking,"root_physics_picking":get_tree().root.physics_object_picking},trace_mode)
	_run.call_deferred()

func _exit_tree() -> void:
	# This is called during both scene replacement and engine teardown.
	# Use the cached mode; do not call JavaScriptBridge during destruction.
	TRACE.mark(get_tree(),"product.exit_tree",{},trace_mode)

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("PRODUCT_ENVIRONMENT_FAIL ",label)

func _frames() -> void:
	for i in range(3):
		await get_tree().process_frame
		await RenderingServer.frame_post_draw

func _bridge(request: Dictionary) -> bool:
	serial += 1
	var key := str(serial)
	request.id = key
	JavaScriptBridge.eval("window.__arkanoidProductAck=''; window.__arkanoidProductRequest="+JSON.stringify(request),true)
	var start := Time.get_ticks_msec()
	while str(JavaScriptBridge.eval("window.__arkanoidProductAck||''",true)) != key:
		if Time.get_ticks_msec()-start > 90000:
			check(false,"browser timeout "+str(request))
			return false
		await get_tree().process_frame
	return true

func _resize(extent: Vector2i) -> void:
	if OS.has_feature("web"):
		check(await _bridge({"action":"resize","width":extent.x,"height":extent.y}),"web resize")
	else:
		get_window().size = extent
	await _frames()
	check(get_window().size == extent,"actual window size "+str(extent))

func _content_extent(extent: Vector2i) -> Vector2i:
	if extent.x*576 <= extent.y*1024:
		return Vector2i(extent.x,floori(float(extent.x)*576.0/1024.0))
	return Vector2i(floori(float(extent.y)*1024.0/576.0),extent.y)

func _send_qa_input(battle: BATTLE, point: Vector2, touch: bool, extent: Vector2i) -> void:
	if OS.has_feature("web"):
		var logical := battle.get_global_transform_with_canvas()*point
		# CDP targets physical canvas pixels. Godot centers the content using
		# rounded half-insets (the odd 853x480 case has a one-pixel Y inset).
		# Send integer coordinates instead of letting the browser truncate
		# fractional offsets. For an intentional margin hit, round inward
		# toward the left/top margin, not across the playable boundary.
		var inset := (Vector2(extent-_content_extent(extent))*0.5).round()
		var screen := get_viewport().get_stretch_transform()*logical + inset
		var pixel := screen.round() if battle.field_point_at(point) != null else screen.floor()
		check(await _bridge({"action":"touch" if touch else "mouse","x":pixel.x,"y":pixel.y,
			"width":extent.x,"height":extent.y,"ideal_x":screen.x,"ideal_y":screen.y,
			"inset_x":inset.x,"inset_y":inset.y}),"browser input")
	else:
		var pos := battle.get_global_transform_with_canvas()*point
		# Exercise the same viewport GUI/unhandled dispatch as the live game,
		# not a direct call to BattleScreen._unhandled_input.
		for pressed: bool in [true,false]:
			if touch:
				var event := InputEventScreenTouch.new()
				event.pressed = pressed
				event.position = pos
				get_viewport().push_input(event,true)
			else:
				var event := InputEventMouseButton.new()
				event.button_index = MOUSE_BUTTON_LEFT
				event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
				event.pressed = pressed
				event.position = pos
				event.global_position = pos
				get_viewport().push_input(event,true)
			await get_tree().process_frame
	await _frames()

func _color_near(image: Image, point: Vector2, target: Color) -> bool:
	var center := Vector2i(point.round())
	for y in range(center.y-1,center.y+2):
		for x in range(center.x-1,center.x+2):
			if x>=0 and y>=0 and x<image.get_width() and y<image.get_height():
				var c := image.get_pixel(x,y)
				if absf(c.r-target.r)<0.035 and absf(c.g-target.g)<0.035 and absf(c.b-target.b)<0.035:
					return true
	return false

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			out = arg.trim_prefix("--captures=")
	if not OS.has_feature("web") and (out.is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK):
		get_tree().quit(1)
		return
	base = "user://environment_product_"+Crypto.new().generate_random_bytes(12).hex_encode()
	if DirAccess.make_dir_recursive_absolute(base) != OK:
		get_tree().quit(1)
		return
	app = MAIN.instantiate() as APP
	app.configure(STORE.new(base.path_join("progress.json"),SCHEMAS.progress),STORE.new(base.path_join("settings.json"),SCHEMAS.settings))
	add_child(app)
	app.set_physics_process(false)
	await _frames()
	TRACE.mark(get_tree(),"product.app_created")
	if not app._go_menu() or not app._new_game(false):
		check(false,"initial actual route")
		await _finish()
		return
	for stage in STAGES:
		if stage != 1:
			if not app.record_battle_outcome(true) or not app.request_stage_start(stage):
				check(false,"actual stage route "+str(stage))
				break
		for i in range(62):
			app._physics_process(1.0/60.0)
		var battle := app._router.current as BATTLE
		if battle == null or app._combat == null:
			check(false,"battle and world")
			break
		var d := battle._battlefield.definition
		var world := app._combat
		check(world.stage == stage and world.matches_field(d.id) and battle._battlefield.environment.definition == d,"stage environment "+str(stage))
		check(world.sim.active_count()>0 and not world.player.balls.is_empty(),"live actors and balls")
		check(world.player.accept({"kind":"defense","id":"blockade","value":3.0}),"actual blockade")
		for id in world.sim.unit_ids().slice(0,12):
			world.sim.hit(id,10000.0,"physical",true)
		check(world.step(float(d.world_size.x)*0.45,app._session.ui_model().economy_rules()),"actual drop spawn step")
		check(world.drops.pending(),"visible drop batch")
		TRACE.mark(get_tree(),"product.stage_ready",{"stage":stage,"units":world.sim.active_count()})
		for extent in RESOLUTIONS:
			await _resize(extent)
			var label := "s%02d-%dx%d" % [stage,extent.x,extent.y]
			check(battle._geometry.size()==5 and battle._health.is_visible_in_tree() and battle._casts.size()==6,"HUD "+label)
			check(not battle._group.get_rect().intersects(battle._health.get_rect()) and not battle._status.get_rect().intersects(battle._group.get_rect()),"HUD separation "+label)
			var target := Vector2(d.world_size.x*0.42,d.wall_top*0.24)
			var projected := battle._view_to_local_rect(Rect2(battle._battlefield.field_to_view(target),Vector2.ONE)).position
			var mapped: Variant = battle.field_point_at(projected)
			check(mapped is Vector2 and mapped.distance_to(target)<0.02,"world round trip "+label)
			await _send_qa_input(battle,projected,false,extent)
			check(world.player.aim.distance_to(target)<3.5,"mouse aim %s expected=%s actual=%s" % [label,target,world.player.aim])
			var touch_target := Vector2(d.world_size.x*0.58,d.wall_top*0.31)
			var touch_point := battle._view_to_local_rect(Rect2(battle._battlefield.field_to_view(touch_target),Vector2.ONE)).position
			await _send_qa_input(battle,touch_point,true,extent)
			check(world.player.aim.distance_to(touch_target)<3.5,"touch aim %s expected=%s actual=%s" % [label,touch_target,world.player.aim])
			if battle._battlefield.display.position.x > 0:
				var margin := battle._view_to_local_rect(Rect2(Vector2(battle._battlefield.display.position.x*0.5,100),Vector2.ONE)).position
				var previous := world.player.aim
				check(battle.field_point_at(margin)==null,"margin rejects "+label)
				await _send_qa_input(battle,margin,false,extent)
				check(world.player.aim==previous,"margin no aim "+label)
			var tick := world.sim.now_tick
			app._push_modal(&"pause")
			app._physics_process(1.0)
			check(world.sim.now_tick==tick and not battle.can_process(),"pause "+label)
			app._pop_modal()
			check(battle.can_process(),"resume "+label)
			await _frames()
			if OS.has_feature("web"):
				check(await _bridge({"action":"capture","key":label,"width":extent.x,"height":extent.y}),"web capture "+label)
			else:
				var image := get_viewport().get_texture().get_image()
				# Canvas-items + keep aspect renders only the content area, not
				# the window's external letterbox. Check both independently.
				var content_extent := _content_extent(extent)
				check(get_window().size==extent,"native client dimensions "+label)
				check(image != null and not image.is_empty() and image.get_size()==content_extent,"native content dimensions "+label)
				if image != null and not image.is_empty():
					print("NATIVE_PRODUCT_CAPTURE ",JSON.stringify({"key":label,"window":[extent.x,extent.y],"content":[image.get_width(),image.get_height()],"capture":"raw_viewport_without_letterbox"}))
					check(image.save_png(out.path_join(label+".png"))==OK,"native capture "+label)
				var view_image := battle._world_viewport.get_texture().get_image()
				check(_color_near(view_image,battle._battlefield.field_to_view(Vector2(d.tower_centers()[1],d.wall_top-1)),Color("#91daf0")),"shield above tower "+label)
				check(_color_near(view_image,battle._battlefield.field_to_view(Vector2(16,world.sim.profile.blockade_y)),Color("#80e6ff")),"blockade visible "+label)
			var tracked := TRACE.subtree_ids(battle)
			tracked.append(battle.get_instance_id())
			var resources := TRACE.resource_ids(battle)
			TRACE.mark(get_tree(),"product.transition_before",{"key":label,"tracked":TRACE.ids_alive(tracked),"tracked_resources":TRACE.resources_alive(resources)})
			check(app.request_session_screen("skill_tree") and app.request_session_screen("battle"),"tree round trip "+label)
			await _frames()
			TRACE.mark(get_tree(),"product.transition_after",{"key":label,"tracked":TRACE.ids_alive(tracked),"tracked_resources":TRACE.resources_alive(resources)})
			battle = app._router.current as BATTLE
			check(battle != null and app._combat==world and battle._battlefield.environment.definition==d,"reentry "+label)
			if battle == null:
				break
		if failures > 0:
			break
	await _finish()

func _finish() -> void:
	if is_instance_valid(app):
		# Follow the normal product exit route before releasing the QA app.
		# Drain pending resource/renderer work while the SceneTree is alive.
		var tracked := TRACE.subtree_ids(app)
		var resources := TRACE.resource_ids(app)
		TRACE.mark(get_tree(),"product.finish_before_menu",{"tracked":TRACE.ids_alive(tracked),"tracked_resources":TRACE.resources_alive(resources)})
		check(app._go_menu(),"final menu transition")
		await _frames()
		TRACE.mark(get_tree(),"product.finish_after_menu",{"tracked":TRACE.ids_alive(tracked),"tracked_resources":TRACE.resources_alive(resources)})
		var app_id := app.get_instance_id()
		tracked.append(app_id)
		app.queue_free()
		TRACE.mark(get_tree(),"product.app_release_queued",{"tracked":TRACE.ids_alive(tracked),"tracked_resources":TRACE.resources_alive(resources)})
		await get_tree().process_frame
		app = null
		for i in range(4):
			await _frames()
			TRACE.mark(get_tree(),"product.app_release_frame",{"index":i,"tracked":TRACE.ids_alive(tracked),"tracked_resources":TRACE.resources_alive(resources)})
		check(not is_instance_id_valid(app_id),"app released")
	for file in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base.path_join(file))
	DirAccess.remove_absolute(base)
	TRACE.mark(get_tree(),"product.finish_store_removed",{"checks":checks,"failures":failures})
	if failures==0:
		print("ARKANOID_ENVIRONMENT_PRODUCT_OK checks=",checks)
	else:
		printerr("PRODUCT_ENVIRONMENT_FAILED ",failures)
	if OS.has_feature("web"):
		# Let the browser request a real engine shutdown after this coroutine
		# has returned. Do not quit inside a frame_post_draw continuation.
		TRACE.mark(get_tree(),"product.browser_exit_ready")
		JavaScriptBridge.eval("window.__arkanoidProductResult="+JSON.stringify({"checks":checks,"failures":failures}),true)
		return
	get_tree().quit(0 if failures==0 else 1)
