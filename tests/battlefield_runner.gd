extends SceneTree
const App = preload("res://scripts/main.gd")
const MainScene = preload("res://scenes/main.tscn")
const FieldScene = preload("res://scenes/world/battlefield.tscn")
const Battle = preload("res://scripts/ui/battle_screen.gd")
const Store = preload("res://scripts/persistence/json_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
const FaultStore = preload("res://tests/fault_store.gd")
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const EXPECTED := {
	"spring": [1024, 576, 480, 569, 32, 15, 0, 1024, [32,288,736,992]],
	"summer": [1280, 720, 608, 711, 40, 19, 0, 1024, [40,360,920,1240]],
	"autumn": [1536, 866, 736, 855, 48, 23, 1, 1022, [48,432,1104,1488]],
	"winter": [2048, 1158, 992, 1144, 64, 31, 3, 1018, [64,576,1472,1984]]
}
var failures := 0
var checks := 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String, expected: Variant = "", actual: Variant = "") -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("BATTLEFIELD_FAIL ", label, " expected=", expected, " actual=", actual)
	else:
		print("BATTLEFIELD_PASS ", label)

func close_point(actual: Vector2, expected: Vector2) -> bool:
	return absf(actual.x - expected.x) <= 0.01 and absf(actual.y - expected.y) <= 0.01

func _catalog() -> void:
	var resources: Array = []
	for id: String in EXPECTED:
		var d := BattlefieldDefinition.load_definition(id)
		check(d != null, id + " load")
		if d == null:
			continue
		resources.append(d)
		var e: Array = EXPECTED[id]
		var w: int = e[0]
		var h: int = e[1]
		var top: int = e[2]
		var bottom: int = e[3]
		check(d.id == StringName(id) and d.world_size == Vector2i(w,h) and d.cell_size == 32 and d.wall_top == top and d.wall_bottom == bottom, id + " serialized", e, [d.world_size,d.cell_size,d.wall_top,d.wall_bottom])
		check(d.field_rect() == Rect2(0,0,w,h), id + " field")
		check(d.front_field_rect() == Rect2(0,0,w,top), id + " front")
		check(d.wall_rect() == Rect2(0,top,w,bottom-top), id + " wall")
		check(d.cap_rect() == Rect2(0,top,w,22), id + " cap")
		check(d.bottom_band_rect() == Rect2(0,bottom,w,h-bottom), id + " band")
		check(d.castle_rect() == Rect2(0,top-36,w,bottom-top+36), id + " castle")
		check(d.tower_centers() == PackedInt32Array(e[8]), id + " towers", e[8], d.tower_centers())
		check(d.grid_size() == Vector2i(e[4],e[5]), id + " grid")
		check(d.front_field_rect().get_area()+d.wall_rect().get_area()+d.bottom_band_rect().get_area() == d.field_rect().get_area(), id + " partition")
		for fault: Array in [["id",&""],["id",&"bogus"],["world_size",Vector2i.ZERO],["world_size",Vector2i(w+1,h)],["cell_size",0],["cell_size",64],["wall_top",0],["wall_top",32],["wall_top",top+1],["wall_bottom",top],["wall_bottom",top+21],["wall_bottom",h]]:
			var copy := d.duplicate() as BattlefieldDefinition
			copy.set(fault[0],fault[1])
			check(not copy.is_valid(), id + " reject " + str(fault))
		check(d == BattlefieldDefinition.load_definition(id) and d.world_size == Vector2i(w,h), id + " cached original unchanged")
	check(BattlefieldDefinition.validate_catalog(resources).size() == 4, "catalog complete")
	if resources.size() == 4:
		check(BattlefieldDefinition.validate_catalog(resources.slice(0,3)).is_empty(), "catalog missing")
		check(BattlefieldDefinition.validate_catalog([resources[0],resources[0],resources[2],resources[3]]).is_empty(), "catalog duplicate")
		check(BattlefieldDefinition.validate_catalog([Resource.new(),resources[1],resources[2],resources[3]]).is_empty(), "catalog wrong type")
	for id: Variant in [null, "", "Spring", "typo", 1]:
		check(BattlefieldDefinition.load_definition(id) == null, "reject explicit invalid ID " + str(id))

func _shared_instances() -> void:
	var va := SubViewport.new()
	var vb := SubViewport.new()
	for view: SubViewport in [va,vb]:
		view.size = Vector2i(1024,576)
		view.world_2d = World2D.new()
		root.add_child(view)
	var a := FieldScene.instantiate() as Battlefield
	var b := FieldScene.instantiate() as Battlefield
	va.add_child(a)
	vb.add_child(b)
	var shared := BattlefieldDefinition.load_definition(&"spring")
	check(a.configure(shared) and b.configure(shared),"two instances configure shared spring")
	check(a.definition == shared and b.definition == shared and a.camera != b.camera,"shared definition independent cameras")
	var original_b := b.get_hud_geometry()
	check(a.configure(BattlefieldDefinition.load_definition(&"winter")),"one instance changes season")
	check(b.definition == shared and b.get_hud_geometry() == original_b and shared.world_size == Vector2i(1024,576) and shared.wall_top == 480 and shared.wall_bottom == 569,"other instance and shared definition unchanged")
	var winter := a.definition
	var winter_camera := a.camera.position
	va.size = Vector2i(800, 600)
	check(not a.configure(shared) and a.definition == winter and a.camera.position == winter_camera, "reject mismatched logical viewport without switching")
	va.size = Vector2i(Battlefield.VIEW_SIZE)
	a.camera.enabled = false
	check(not a.configure(shared) and a.definition == winter and a.camera.position == winter_camera, "reject disabled camera without switching")
	va.queue_free()
	vb.queue_free()

func _projection(battle: Battle, id: String) -> void:
	var field := battle._battlefield
	var e: Array = EXPECTED[id]
	var world := Vector2(e[0],e[1])
	var display := Rect2(e[6],0,e[7],576)
	var zoom := display.size / world
	check(field.display == display and close_point(field.projection_zoom,zoom) and close_point(field.camera.position,world/2), id + " camera fit", display, field.display)
	check(field.camera == battle._world_viewport.get_camera_2d(), id + " active camera")
	var points: Array[Vector2] = [Vector2.ZERO,Vector2(world.x,0),Vector2(0,world.y),world,world/2]
	for x in range(0,int(world.x)+1,32):
		points.append(Vector2(x,32))
	for y in range(0,int(e[2])+1,32):
		points.append(Vector2(32,y))
	for x: int in e[8]:
		points.append(Vector2(x,e[2]))
		points.append(Vector2(x,e[3]))
	for p in points:
		var q := display.position + p * zoom
		check(close_point(field.field_to_view(p),q) and close_point(field.view_to_field(q),p), id + " projection " + str(p),q,field.field_to_view(p))
		check(close_point(battle._world_viewport.get_canvas_transform()*p,q), id + " actual canvas " + str(p),q,battle._world_viewport.get_canvas_transform()*p)
	check(not field.contains_field_point(world) and not field.contains_field_point(Vector2(world.x,1)) and not field.contains_field_point(Vector2(1,world.y)),id + " exclusive edges")
	check(not field.contains_field_point(Vector2(NAN,0)) and not field.contains_view_point(Vector2(INF,0)),id + " finite")
	check(field.contains_view_point(display.position) and not field.contains_view_point(Vector2(display.end.x,1)) and not field.contains_view_point(Vector2(display.position.x-1,1)),id + " inset edges")
	check(close_point(battle._group.get_rect().get_center()*Vector2(1,0),Vector2(battle._geometry.center_x,0)),id + " centered HUD")
	check(not battle._group.get_rect().intersects(battle._status.get_rect()) and not battle._group.get_rect().intersects(battle._health.get_rect()),id + " separate HUD")

func _hud_rejection(app: App, battle: Battle) -> void:
	var original := battle._geometry.duplicate(true)
	var hp := battle._health.get_rect()
	var invalid := original.duplicate(true)
	invalid.hp_rect = Rect2(hp.position, Vector2(hp.size.x, T.HP_HEIGHT - 1))
	check(not battle.set_geometry(invalid) and battle._geometry == original and battle._health.get_rect() == hp, "undersized HP rejected without changing layout")
	var overlap := original.duplicate(true)
	var bay: Rect2 = original.right_bay
	bay.position.y = hp.end.y - bay.size.y
	overlap.right_bay = bay
	check(battle.set_geometry(overlap) and not battle._status.get_rect().intersects(hp) and not battle._status.get_rect().intersects(battle._group.get_rect()), "status falls back when the bay covers HP")
	check(battle.set_geometry(original), "restore original HUD")
	var previous := battle._battlefield.definition
	var previous_transform := battle._world_viewport.get_canvas_transform()
	var minimum := battle._status.custom_minimum_size
	battle._status.custom_minimum_size = battle._view_rect.size * 2.0
	var switched := app.request_battlefield(&"winter")
	battle._status.custom_minimum_size = minimum
	check(not switched and app._session.battlefield_id == previous.id and battle._battlefield.definition == previous, "HUD failure preserves session and season")
	check(battle._geometry == original and battle._world_viewport.get_canvas_transform() == previous_transform, "HUD failure preserves layout and camera")
	battle._relayout()

func _run() -> void:
	_catalog()
	_shared_instances()
	var base := "user://battlefield_tests_" + Crypto.new().generate_random_bytes(12).hex_encode()
	if DirAccess.make_dir_recursive_absolute(base) != OK:
		quit(1)
		return
	var progress := FaultStore.new(base.path_join("progress.json"),Schemas.progress)
	var app := MainScene.instantiate() as App
	app.configure(progress,Store.new(base.path_join("settings.json"),Schemas.settings))
	root.add_child(app)
	await process_frame
	app._router.current.intent.emit(&"start")
	progress.fail_write = true
	check(not app._new_game(false) and app.current_screen_id() == "menu" and app._session == null and not app._router.busy and progress.read().status == Store.MISSING,"failed write keeps menu/session/save")
	progress.fail_write = false
	check(app._new_game(false),"new game")
	if app.current_screen_id() != "battle":
		app.queue_free()
		quit(1)
		return
	var battle := app._router.current as Battle
	var saved := app.session_snapshot()
	check(battle._battlefield.definition.id == &"spring" and not saved.has("battlefield_id"),"new spring / v1 snapshot")
	var camera := battle._battlefield.camera
	var count := battle.get_child_count()
	await process_frame
	_hud_rejection(app, battle)
	for cycle in range(2):
		for id: String in EXPECTED:
			check(app.request_battlefield(id),"apply " + id)
			await process_frame
			await process_frame
			_projection(battle,id)
			var geometry := battle._geometry.duplicate(true)
			var transform := camera.get_viewport().get_canvas_transform()
			var bad := battle._battlefield.definition.duplicate() as BattlefieldDefinition
			bad.cell_size = 0
			check(not battle._battlefield.configure(bad) and not battle._battlefield.configure(null) and not app.request_battlefield("bad"),id + " invalid switch")
			check(battle._battlefield.definition.id == StringName(id) and battle._battlefield.camera == camera and battle.get_child_count() == count and battle._geometry == geometry and camera.get_viewport().get_canvas_transform() == transform,id + " invalid switch immediately preserves state")
			check(app.request_battlefield(id) and battle._battlefield.camera == camera and battle.get_child_count() == count and battle._geometry == geometry and camera.get_viewport().get_canvas_transform() == transform,id + " atomic and idempotent")
			check(app.session_snapshot() == saved and progress.read().data == saved,id + " no save changes")
	check(app.request_battlefield("spring") and app.request_battlefield("winter"),"return spring then winter")
	var old_id := camera.get_instance_id()
	check(app.request_session_screen("skill_tree"),"winter to tree")
	var tree := app._router.current
	var before := app.session_snapshot()
	app._session.battlefield_id = &"bad"
	check(not app.request_session_screen("battle") and app._router.current == tree and app.session_snapshot() == before and not app._router.busy and progress.read().data == saved,"invalid candidate preserves tree/save")
	app._session.battlefield_id = &"winter"
	check(app.request_session_screen("battle"),"tree to winter")
	await process_frame
	await process_frame
	battle = app._router.current as Battle
	check(battle._battlefield.definition.id == &"winter" and not is_instance_id_valid(old_id),"winter preserved and old camera freed")
	app._push_modal(&"pause")
	check(not app.request_battlefield("spring") and not battle.can_process(),"modal blocks switch")
	app._pop_modal()
	check(battle.can_process(),"resume")
	for point: String in ["battle","skill_tree"]:
		check(app._go_menu(),"menu")
		var fixture: Dictionary = {"schema_version":1,"session_id":"fixture","resume_point_id":point,"growth":{}}
		check(progress.write(fixture) == Store.OK_STATUS and app._continue_game(),"continue " + point)
		if point == "skill_tree":
			check(app.request_session_screen("battle"),"continue tree to battle")
		battle = app._router.current as Battle
		check(battle != null and battle._battlefield.definition.id == &"spring","continued spring " + point)
	app.queue_free()
	await process_frame
	await process_frame
	for file: String in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base.path_join(file))
	DirAccess.remove_absolute(base)
	print("ARKANOID_BATTLEFIELD_CHECKS ",checks," failed=",failures)
	if failures == 0:
		print("ARKANOID_BATTLEFIELD_OK")
	quit(0 if failures == 0 else 1)
