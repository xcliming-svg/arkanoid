extends Control
## Native and isolated Web matrix; not referenced by the product.
const Battle = preload("res://scripts/ui/battle_screen.gd")
const App = preload("res://scripts/main.gd")
const MAIN = preload("res://scenes/main.tscn")
const Store = preload("res://scripts/persistence/json_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
const Fixture = preload("res://tests/ui/phase6_fixture.gd")
const UI = preload("res://scripts/ui/components/phase6_ui.gd")
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const FONT = preload("res://assets/ui/fonts/fusion-pixel-10px-proportional-ko.ttf")
const Drawing = preload("res://tests/ui/battlefield_probe_drawing.gd")
const SIZES: Array[Vector2i] = [Vector2i(1024,576),Vector2i(1280,720),Vector2i(1365,768),Vector2i(1920,1080),Vector2i(1280,800),Vector2i(853,480)]
var app: App
var battle: Battle
var fixture_path: String = ""
var drawing: Drawing
var hits: Array[Vector2] = []
var bridge: JavaScriptObject
var callback: JavaScriptObject
var busy := false
var failures := 0

func _ready() -> void:
	TranslationServer.set_locale("ko")
	var local := UI.GENERATED.duplicate() as Theme
	var font := FONT.duplicate() as FontFile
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
		bridge.bfRequest = callback
		bridge.bfReady = true
	else:
		_native.call_deferred()

func settle() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	await RenderingServer.frame_post_draw

func rect_data(r: Rect2) -> Array:
	return [r.position.x,r.position.y,r.size.x,r.size.y]

func point_data(p: Vector2) -> Array:
	return [p.x,p.y]

func _record(point: Vector2) -> void:
	hits.append(point)
	if bridge != null:
		bridge.bfHits = hits.size()
		bridge.bfLast = JSON.stringify(point_data(point))

func _cleanup_fixture() -> void:
	if is_instance_valid(app):
		remove_child(app)
		app.queue_free()
		app = null
		battle = null
	if not fixture_path.is_empty():
		for file: String in DirAccess.get_files_at(fixture_path):
			DirAccess.remove_absolute(fixture_path.path_join(file))
		DirAccess.remove_absolute(fixture_path)
		fixture_path = ""

func setup(id: StringName) -> bool:
	_cleanup_fixture()
	fixture_path = "user://battlefield_probe_" + Crypto.new().generate_random_bytes(12).hex_encode()
	if DirAccess.make_dir_recursive_absolute(fixture_path) != OK:
		return false
	app = MAIN.instantiate() as App
	app.configure(Store.new(fixture_path.path_join("progress.json"),Schemas.progress),Store.new(fixture_path.path_join("settings.json"),Schemas.settings))
	add_child(app)
	app.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if app.current_screen_id() != "title":
		return false
	app._router.current.intent.emit(&"start")
	if not app._new_game(false) or not app.request_session_screen("skill_tree"):
		return false
	var model := app._session.ui_model()
	model.credit_coins(20000)
	Fixture.unlock_all(model)
	var ids: Array[String] = ["crit","size","fire","shield","ice","wallUnlock"]
	for i in range(ids.size()):
		if not model.place_skill(ids[i],i,int(-1),int(model.snapshot().revision)).ok:
			return false
	model.credit_coins(123456789)
	if not app.request_session_screen("battle") or not app.request_battlefield(id):
		return false
	model.set_combat_status(123456789,6000,false)
	battle = app._router.current as Battle
	if battle == null or not battle.prepared:
		return false
	battle.field_pointer.connect(_record)
	drawing = Drawing.new()
	drawing.definition = battle._battlefield.definition
	battle._battlefield.add_child(drawing)
	hits.clear()
	if bridge != null:
		bridge.bfHits = 0
		bridge.bfLast = ""
	return true

func measurements() -> Dictionary:
	var f := battle._battlefield
	var group := battle._group.get_rect()
	var hp := battle._health.get_rect()
	var status := battle._status.get_rect()
	var world := Vector2(f.definition.world_size)
	var center := f.display.get_center()
	var error := (battle._world_viewport.get_canvas_transform()*world - f.field_to_view(world)).abs()
	var good := battle._casts.size() == 6 and battle._buys.size() == 6 and absf(group.get_center().x - battle._geometry.center_x) <= 0.01
	good = good and not group.intersects(status) and not group.intersects(hp) and not status.intersects(hp) and battle._view_rect.encloses(group) and battle._view_rect.encloses(status) and battle._view_rect.encloses(hp)
	good = good and hp.size.y == T.HP_HEIGHT and absf(group.end.y - float(battle._geometry.baseline)) <= 0.01 and error.x <= 0.01 and error.y <= 0.01
	for i in range(6):
		good = good and battle._casts[i].size.is_equal_approx(Vector2(T.SLOT,T.SLOT)) and battle._buys[i].size.y >= T.PURCHASE_HEIGHT
	var view_point := battle._view_rect.position + Vector2(center.x,200) * battle._view_rect.size / Battlefield.VIEW_SIZE
	var expected: Vector2 = f.view_to_field(Vector2(center.x,200))
	var mapped: Variant = battle.field_point_at(view_point)
	good = good and mapped is Vector2 and mapped.distance_to(expected) <= 0.01 and battle.field_point_at(battle._view_rect.end) == null
	if f.display.position.x > 0:
		var margin := battle._view_rect.position + Vector2(f.display.position.x-1,200)*battle._view_rect.size/Battlefield.VIEW_SIZE
		good = good and battle.field_point_at(margin) == null
	var snap := battle.model.snapshot()
	var skill: String = snap.slots[0]
	var modal := app._top_modal()
	var focus := get_viewport().gui_get_focus_owner()
	var focus_scope := "none"
	if is_instance_valid(focus):
		if is_instance_valid(modal) and modal.is_ancestor_of(focus):
			focus_scope = "modal"
		elif battle.is_ancestor_of(focus):
			focus_scope = "battle"
	var state := {"coins":snap.coins,"bonus":int(snap.bonus.get(skill,0)),"price":battle.model.price(skill,int(snap.bonus.get(skill,0))),"cooldowns":snap.cooldowns,"hp":battle._health._hp,"max_hp":battle._health._maximum,"interactive":snap.interactive,"modal":is_instance_valid(modal),"focus":focus_scope,"can_process":battle.can_process(),"kills":snap.kills}
	return {"ok":good,"id":str(f.definition.id),"window":[get_window().size.x,get_window().size.y],"logical":point_data(battle.size),"display":rect_data(f.display),"texture":rect_data(battle._view_rect),"zoom":point_data(f.camera.zoom),"center":point_data(f.camera.position),"error":point_data(error),"group":rect_data(group),"status":rect_data(status),"hp":rect_data(hp),"target":point_data(view_point),"expected":point_data(expected),"blocked":point_data(status.get_center()),"buy":point_data(battle._buys[0].get_global_rect().get_center()),"state":state}

func _click(p: Vector2, device: int = 0) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventMouseButton.new()
		event.position = p
		event.global_position = p
		event.button_index = MOUSE_BUTTON_LEFT
		event.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		event.pressed = pressed
		event.device = device
		get_viewport().push_input(event,true)
		await get_tree().process_frame

func _key(code: Key) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.physical_keycode = code
		event.pressed = pressed
		get_viewport().push_input(event,true)
		await get_tree().process_frame
	await settle()

func _touch(p: Vector2) -> void:
	for pressed: bool in [true,false]:
		var event := InputEventScreenTouch.new()
		event.position = p
		event.pressed = pressed
		get_viewport().push_input(event,true)
		await get_tree().process_frame

func _save_capture(path: String) -> bool:
	await settle()
	var image := get_viewport().get_texture().get_image()
	return image != null and not image.is_empty() and image.save_png(path) == OK

func _native() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 1 or DisplayServer.get_name() == "headless":
		get_tree().quit(1)
		return
	var output := args[0]
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		get_tree().quit(1)
		return
	var results: Array[Dictionary] = []
	for resolution in SIZES:
		get_window().size = resolution
		await settle()
		for id in BattlefieldDefinition.IDS:
			if not setup(id):
				failures += 1
				continue
			await settle()
			var report := measurements()
			var key := "%dx%d_%s" % [resolution.x,resolution.y,id]
			var p := Vector2(report.target[0],report.target[1])
			var expected := Vector2(report.expected[0],report.expected[1])
			await _click(p)
			var input_ok := hits.size() == 1 and hits[0].distance_to(expected) <= 0.01
			await _click(Vector2(report.blocked[0],report.blocked[1]))
			await _click(battle._health.get_rect().get_center())
			var before_purchase := battle.model.snapshot()
			await _click(battle._buys[0].get_global_rect().get_center())
			var after_purchase := battle.model.snapshot()
			var skill: String = before_purchase.slots[0]
			var cost: int = battle.model.price(skill,int(before_purchase.bonus.get(skill,0)))
			input_ok = input_ok and hits.size() == 1 and int(after_purchase.bonus.get(skill,0)) == int(before_purchase.bonus.get(skill,0))+1 and after_purchase.coins == before_purchase.coins-cost
			await _key(KEY_1)
			var after_key := battle.model.snapshot()
			input_ok = input_ok and after_key.coins == after_purchase.coins and after_key.bonus == after_purchase.bonus and after_key.cooldowns == after_purchase.cooldowns
			battle._first_focus.grab_focus()
			await _key(KEY_ESCAPE)
			var modal := app._top_modal()
			var focus := get_viewport().gui_get_focus_owner()
			input_ok = input_ok and modal != null and not battle.can_process() and not battle.model.snapshot().interactive and focus != null and modal.is_ancestor_of(focus)
			await _click(Vector2(100,200))
			input_ok = input_ok and hits.size() == 1
			await _key(KEY_ESCAPE)
			input_ok = input_ok and app._top_modal() == null and battle.can_process() and battle.model.snapshot().interactive and get_viewport().gui_get_focus_owner() == battle._first_focus
			await _touch(p)
			await _click(p,-1)
			input_ok = input_ok and hits.size() == 2 and hits[1].distance_to(expected) <= 0.01
			report["input_ok"] = input_ok
			report["hits"] = hits.size()
			# Freeze only the fixture clock for deterministic HP display samples.
			# Live V5 recovery is exercised by the independent model suite.
			app.set_process(false)
			var hp_ok := true
			for ratio: float in [0.0,1.0,25.0,50.0,99.0,100.0]:
				battle.model.set_health(ratio,100.0)
				hp_ok = hp_ok and battle._health._hp == ratio
				var captured := await _save_capture(output.path_join(key+"_hp_"+str(int(ratio))+".png"))
				hp_ok = hp_ok and captured
			battle.model.set_health(150.0,200.0)
			battle.model.set_health(NAN,0.0)
			hp_ok = hp_ok and battle._health._hp == 150.0 and battle._health._maximum == 200.0
			report["hp_ok"] = hp_ok
			battle._hud.hide()
			var plain := output.path_join(key+"_geometry.png")
			var plain_ok := await _save_capture(plain)
			battle._hud.show()
			var combined := output.path_join(key+"_hud.png")
			var combined_ok := await _save_capture(combined)
			var image_size := get_viewport().get_texture().get_image().get_size()
			report["capture_size"] = [image_size.x,image_size.y]
			report["captures"] = [plain,combined]
			report["ok"] = report.ok and input_ok and hp_ok and plain_ok and combined_ok and get_window().size == resolution
			if not report.ok:
				failures += 1
			results.append(report)
			print("BATTLEFIELD_NATIVE ",JSON.stringify(report))
	var file := FileAccess.open(output.path_join("matrix.json"),FileAccess.WRITE)
	if file == null:
		failures += 1
	else:
		file.store_string(JSON.stringify(results,"\t"))
		file.close()
	_cleanup_fixture()
	await get_tree().process_frame
	await get_tree().process_frame
	if failures == 0 and results.size() == 24:
		print("ARKANOID_BATTLEFIELD_NATIVE_OK")
	get_tree().quit(0 if failures == 0 and results.size() == 24 else 1)

func _web_request(args: Array) -> void:
	if busy or args.size() != 2:
		return
	busy = true
	bridge.bfResult = ""
	if String(args[1]) == "geometry":
		if not setup(StringName(args[0])):
			bridge.bfResult = JSON.stringify({"ok":false})
			busy = false
			return
		await settle()
		battle._hud.hide()
	elif String(args[1]) == "hud" and is_instance_valid(battle):
		battle._hud.show()
	elif String(args[1]) == "inspect" and is_instance_valid(battle):
		pass
	elif String(args[1]).begins_with("hp:") and is_instance_valid(battle):
		# Sample injected HP without advancing live V5 recovery between frames.
		app.set_process(false)
		var ratio := String(args[1]).trim_prefix("hp:")
		if ratio == "recovery":
			battle.model.set_health(150.0,200.0)
			battle.model.set_health(NAN,0.0)
		elif ratio in ["0","1","25","50","99","100"]:
			battle.model.set_health(float(ratio),100.0)
		else:
			bridge.bfResult = JSON.stringify({"ok":false})
			busy = false
			return
	else:
		bridge.bfResult = JSON.stringify({"ok":false})
		busy = false
		return
	await settle()
	bridge.bfResult = JSON.stringify(measurements())
	busy = false
