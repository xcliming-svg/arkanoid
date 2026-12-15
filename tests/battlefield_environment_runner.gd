extends SceneTree
const FIELD := preload("res://scenes/world/battlefield.tscn")
const APP := preload("res://scripts/main.gd")
const MAIN := preload("res://scenes/main.tscn")
const STORE := preload("res://scripts/persistence/json_store.gd")
const SCHEMAS := preload("res://scripts/persistence/schemas.gd")
const FAULT := preload("res://tests/fault_environment_battle.gd")
const WORLD := preload("res://scripts/world/combat_world.gd")
const COMBAT_VIEW := preload("res://scripts/world/combat_view.gd")
const EXPECTED := {"spring":[1024,576,480,569,6], "summer":[1280,720,608,711,6], "autumn":[1536,866,736,855,10], "winter":[2048,1158,992,1144,18]}
const PILLARS: Array[int] = [5,2,8,3,6]
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("BATTLEFIELD_ENVIRONMENT_FAIL ",label)

func _run() -> void:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1024,576)
	viewport.world_2d = World2D.new()
	root.add_child(viewport)
	var field := FIELD.instantiate() as Battlefield
	viewport.add_child(field)
	var env := field.environment
	var seen: Dictionary = {}
	var available := true
	for cycle in range(2):
		for season: String in EXPECTED:
			var d := BattlefieldDefinition.load_definition(season)
			var e: Array = EXPECTED[season]
			check(d.world_size == Vector2i(e[0],e[1]) and d.wall_top == e[2] and d.wall_bottom == e[3],season+" geometry")
			var candidate := env.prepare_environment(d,env.pillar_id,env.show_stones)
			check(candidate != null,season+" prepare")
			if candidate == null:
				available = false
				break
			check(field.configure(d) and env.commit_environment(candidate),season+" commit")
			check(env.ground.art.sites.size() == e[4]*2,season+" pebble count")
			check(env.ground.texture.get_size() == Vector2(e[0],e[1]+32),season+" ground extent")
			var ground_texture := env.ground.texture
			var camera := field.camera.get_canvas_transform()
			var geometry := field.get_hud_geometry()
			for pillar in PILLARS + [5]:
				check(env.select_pillar(pillar),season+" pillar "+str(pillar))
				var castle_texture := env.castle.texture
				var count := env.castle.composition_count
				check(castle_texture != null and castle_texture.get_size() == Vector2(e[0],e[3]-e[2]+36) and env.castle.position == Vector2(0,e[2]-36),season+" castle extent")
				for stones: bool in [true,false]:
					env.set_show_stones(stones)
					env.set_show_stones(stones)
					seen["%s-%d-%s" % [season,pillar,str(stones)]] = true
					check(env.ground.show_stones == stones and env.show_stones == stones,"stones")
					check(env.select_pillar(pillar) and env.castle.texture == castle_texture and env.castle.composition_count == count,"idempotent")
					check(env.ground.texture == ground_texture and field.camera.get_canvas_transform() == camera and field.get_hud_geometry() == geometry,"pillar/stone preserve field")
			check(not env.select_pillar(4) and not env.select_pillar(7),"reject unused pillars")
		if not available:
			break
	if available:
		check(seen.size() == 40 and env.castle.composition_count == 20,"40 distinct states and 20 cached castles")
		var winter := env.definition
		var art := env.ground.art
		var previous := env.castle.texture
		check(env.prepare_environment(null,5,true) == null,"null definition")
		var forged := winter.duplicate() as BattlefieldDefinition
		forged.wall_bottom -= 1
		check(env.prepare_environment(forged,5,true) == null,"forged geometry")
		var stale := env.prepare_environment(winter,2,true)
		env.set_show_stones(not env.show_stones)
		check(not env.commit_environment(stale) and env.castle.texture == previous,"stale ticket")
		var other_view := SubViewport.new()
		other_view.size = Vector2i(1024,576)
		other_view.world_2d = World2D.new()
		root.add_child(other_view)
		var other := FIELD.instantiate() as Battlefield
		other_view.add_child(other)
		check(not other.environment.commit_environment(env.prepare_environment(winter,5,true)),"foreign ticket")
		var other_candidate := other.environment.prepare_environment(winter,6,true)
		check(other.environment.commit_environment(other_candidate) and env.pillar_id == 5,"shared resource independent state")
		other_view.queue_free()
		var invalid := art.duplicate() as BattlefieldArtwork
		invalid.sites = PackedInt32Array([1])
		check(not invalid.valid_ground(winter,art.decode()),"odd sites")
		invalid.sites = PackedInt32Array([99999,0])
		check(not invalid.valid_ground(winter,art.decode()),"outside patch")
		check(not invalid.valid_ground(winter,Image.create_empty(1,1,false,Image.FORMAT_RGBA8)),"bad dimensions")
		var no_png := BattlefieldArtwork.new()
		check(no_png.decode() == null and not no_png.valid_castle(),"empty PNG")
		var atlas := load(BattlefieldEnvironment.ART_ROOT+"castle.tres") as BattlefieldArtwork
		var invalid_atlas := atlas.duplicate(true) as BattlefieldArtwork
		invalid_atlas.regions["roof3"] = Rect2i(-1,0,24,25)
		check(not invalid_atlas.valid_castle(),"invalid atlas region")
		_shadow_tests(env)
		_monster_tests(env)
	viewport.queue_free()
	await process_frame
	await process_frame
	if available:
		await _transaction()
	print("ARKANOID_BATTLEFIELD_ENVIRONMENT_CHECKS ",checks," failed=",failures)
	if failures == 0:
		print("ARKANOID_BATTLEFIELD_ENVIRONMENT_OK")
	quit(0 if failures == 0 else 1)

func _shadow_tests(env: BattlefieldEnvironment) -> void:
	var layer := env.cast_shadows
	var fixture := Image.create_empty(8,8,false,Image.FORMAT_RGBA8)
	fixture.fill(Color.WHITE)
	var tex := ImageTexture.create_from_image(fixture)
	var caster := layer.add_caster(env)
	var pose := WorldShadowLayer.projection(Vector2(100,50),100)
	check(pose.origin.is_equal_approx(Vector2(103.45,85)) and pose.y.is_equal_approx(Vector2(-0.069,0.3)),"projection fixture")
	check(layer.update_caster(caster,tex,Rect2(0,0,8,8),pose),"virtual caster")
	var old_transform := caster.transform
	check(not layer.update_caster(caster,tex,Rect2(-1,0,8,8),pose) and caster.transform == old_transform,"reject region")
	check(not layer.set_extent(Vector2i.ZERO),"reject extent")
	var previous := layer.update_count
	check(layer.update_caster(caster,tex,Rect2(0,0,8,8),pose) and layer.update_count == previous,"unchanged caster")
	var flipped := pose
	flipped.x = -pose.x
	flipped.origin.x += 8.0
	check(layer.update_caster(caster,tex,Rect2(0,0,8,8),flipped,0.7) and caster.transform == flipped,"flipped virtual caster")
	check(not layer.update_caster(caster,tex,Rect2(0,0,8,8),flipped,1.1) and is_equal_approx(caster.self_modulate.a,0.7),"invalid alpha preserves caster")
	layer.remove_caster(caster)
	layer.remove_caster(caster)
	check(not layer.update_caster(caster,tex,Rect2(0,0,8,8),pose),"removed handle")

func _sink(_damage: float) -> bool:
	return true

func _monster_tests(env: BattlefieldEnvironment) -> void:
	var fixture := Image.create_empty(10,12,false,Image.FORMAT_RGBA8)
	fixture.set_pixel(1,6,Color.WHITE)
	fixture.set_pixel(2,5,Color.WHITE)
	fixture.set_pixel(7,6,Color.WHITE)
	fixture.set_pixel(3,1,Color.WHITE)
	var info := BattlefieldEnvironment.footprint(fixture,Rect2i(0,0,10,12))
	check(info.bottom == 7 and info.left == 1 and info.right == 8 and info.spans == [Vector2i(1,2),Vector2i(7,1)],"independent foot spans")
	check(BattlefieldEnvironment.footprint(fixture,Rect2i(0,8,10,4)).is_empty(),"empty frame")
	var scaled := {"instance_id":42,"rect":Rect2(100,120,20,24),"atlas":Rect2i(0,0,10,12)}
	env.submit_monsters(env,ImageTexture.create_from_image(fixture),[scaled])
	var bands := env.contact_shadows._feet.bands
	check(bands.size() == 4 and bands[0].rect == Rect2(101,132,7,3) and bands[1].rect == Rect2(102,132,5,2) and bands[3].rect == Rect2(114,132,3,2),"scaled winter contacts use opaque feet")
	env.clear_dynamic()
	var sheet := load("res://local/legion/spritesheet.png") as Texture2D
	check(sheet != null,"real atlas required")
	if sheet == null:
		return
	var world := WORLD.new()
	check(world.start(13,1234,_sink) and world.step(0),"real winter world")
	var units: Array = world.snapshot().enemy.units
	check(not units.is_empty(),"real units")
	if units.is_empty():
		return
	env.submit_monsters(env,sheet,units)
	check(not env._dynamic.is_empty() and not env.contact_shadows._feet.bands.is_empty(),"real cast and contacts")
	var first: Dictionary = units[0].duplicate(true)
	first.rect = Rect2(Vector2(120,150),Vector2(64,64))
	env.submit_monsters(env,sheet,[first])
	check(env._dynamic.size() == 1,"remove absent identities")
	var caster: Sprite2D = env._dynamic.get(first.instance_id)
	if caster != null:
		var original := caster.transform
		first.rect = Rect2(Vector2(150,160),Vector2(64,64))
		env.submit_monsters(env,sheet,[first])
		check(caster.transform != original and caster == env._dynamic[first.instance_id],"move same handle")
	env.submit_monsters(env,sheet,[])
	check(env._dynamic.is_empty() and env.contact_shadows._feet.bands.is_empty(),"empty clears")
	var view := COMBAT_VIEW.new()
	view.environment = env
	env.get_parent().add_child(view)
	view.configure(world,&"winter")
	check(not env._dynamic.is_empty(),"bound view submits shadows")
	view.hide()
	check(env._dynamic.is_empty() and env.contact_shadows._feet.bands.is_empty(),"hide clears both masks immediately")
	view._prepare_frame()
	check(env._dynamic.is_empty(),"hidden view stays clear")
	view.show()
	check(not env._dynamic.is_empty() and not env.contact_shadows._feet.bands.is_empty(),"show resubmits current pose")
	env.clear_dynamic(env)
	check(not env._dynamic.is_empty(),"stale owner cannot clear new view")
	view.configure(world,&"spring")
	check(env._dynamic.is_empty() and env.contact_shadows._feet.bands.is_empty(),"field mismatch clears both masks")
	view.configure(null,&"spring")
	view.queue_free()
	world.clear()

func _transaction() -> void:
	var base := "user://environment_tests_"+Crypto.new().generate_random_bytes(12).hex_encode()
	check(DirAccess.make_dir_recursive_absolute(base) == OK,"isolated save directory")
	var progress := STORE.new(base.path_join("progress.json"),SCHEMAS.progress)
	var app := MAIN.instantiate() as APP
	var scenes: Dictionary = APP.Router.SCENES.duplicate()
	scenes["battle"] = "res://tests/fault_environment_battle.tscn"
	app.configure(progress,STORE.new(base.path_join("settings.json"),SCHEMAS.settings),scenes)
	root.add_child(app)
	app.set_physics_process(false)
	await process_frame
	app._router.current.intent.emit(&"start")
	app._router._scenes["battle"] = "res://tests/fault_environment_initial_battle.tscn"
	check(not app._new_game(false) and app.current_screen_id() == "menu" and progress.read().status == STORE.MISSING,"initial rejection does not save")
	app._router._scenes["battle"] = "res://tests/fault_environment_battle.tscn"
	check(app._new_game(false),"initial valid")
	if app.current_screen_id() == "battle":
		var battle := app._router.current as FAULT
		var env := battle._battlefield.environment
		await process_frame
		var previous := battle._battlefield.definition
		var geometry := battle._geometry.duplicate(true)
		var camera := battle._world_viewport.get_canvas_transform()
		var world_rect := battle._world.get_rect()
		var controls: Array[Rect2] = [battle._header.get_rect(),battle._group.get_rect(),battle._status.get_rect(),battle._health.get_rect()]
		var castle_texture := env.castle.texture
		var saved: Dictionary = progress.read().data
		var extent := env.cast_shadows._mask.size
		var ground_texture := env.ground.texture
		var castle_pose := env._static_caster.transform
		battle.reject_layout = true
		check(not app.request_battlefield("winter"),"HUD relayout rejects")
		check(battle._battlefield.definition == previous and env.definition == previous and app._session.battlefield_id == previous.id and battle._geometry == geometry and battle._world_viewport.get_canvas_transform() == camera,"HUD rejection preserves projection and session")
		battle.reject_late = true
		check(not app.request_battlefield("winter"),"late commit rejects")
		for frame in range(2):
			check(battle._battlefield.definition == previous and env.definition == previous and app._session.battlefield_id == previous.id and env.castle.texture == castle_texture and battle._geometry == geometry and battle._world.get_rect() == world_rect and battle._world_viewport.get_canvas_transform() == camera,"late failure preserves field frame "+str(frame))
			check(controls == [battle._header.get_rect(),battle._group.get_rect(),battle._status.get_rect(),battle._health.get_rect()] and progress.read().data == saved,"late failure preserves controls/V1")
			check(env.ground.texture == ground_texture and env._static_caster.transform == castle_pose and env.cast_shadows._mask.size == extent and env.contact_shadows._mask.size == extent,"late failure preserves ground and masks")
			await process_frame
		check(app.request_battlefield("winter"),"recovery after late fault")
	app.queue_free()
	await process_frame
	await process_frame
	for file: String in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base.path_join(file))
	DirAccess.remove_absolute(base)
