extends SceneTree
## Actual application lifecycle and fixed-step deadline boundary, no product cheats.
const App = preload("res://scripts/main.gd")
const MAIN = preload("res://scenes/main.tscn")
const Store = preload("res://scripts/persistence/json_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
const Runtime = preload("res://scripts/legion/battle_runtime.gd")
var checks := 0
var failures := 0
var base: String
var outcomes: Array[bool] = []

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failures += 1
	print(("LEGION_LIFECYCLE_PASS " if ok else "LEGION_LIFECYCLE_FAIL ") + name)

func _run() -> void:
	base = "user://legion_lifecycle_" + Crypto.new().generate_random_bytes(12).hex_encode()
	if DirAccess.make_dir_recursive_absolute(base) != OK:
		quit(1)
		return
	var app: App = MAIN.instantiate()
	var progress := base.path_join("progress.json")
	app.configure(Store.new(progress,Schemas.progress),Store.new(base.path_join("settings.json"),Schemas.settings))
	root.add_child(app)
	app.set_physics_process(false)
	app.battle_outcome_recorded.connect(func(won: bool) -> void: outcomes.append(won))
	app._on_screen_intent(&"start",app._router.current)
	app._on_screen_intent(&"new_game",app._router.current)
	check(app.current_screen_id()=="battle" and app._session!=null and app._session.stage_id==1,"actual new game S01")
	if app._session==null or app._session.battle==null:
		app.queue_free()
		await process_frame
		quit(1)
		return
	var original := FileAccess.get_file_as_bytes(progress)
	var runtime: Runtime = app._session.battle
	check(runtime.started and not runtime.ended and int(runtime.model.snapshot().seconds)==180,"S01 initial clock")
	check(not app.request_battle_start(),"duplicate start rejected")
	runtime.step()
	var ticks := runtime.ticks
	check(app.request_session_screen("skill_tree"),"battle to tree")
	app._physics_process(Runtime.DT)
	check(runtime.ticks==ticks,"tree freezes runtime")
	check(app.request_session_screen("battle") and app._session.battle==runtime,"tree return retains runtime")
	app._on_screen_intent(&"pause",app._router.current)
	app._physics_process(Runtime.DT)
	check(runtime.ticks==ticks and not app._modals.is_empty(),"modal freezes runtime")
	app._clear_modals()
	# Exercise actual defeat and retry, preserving session and growth.
	var model := runtime.model
	var stage_snapshot := app.session_snapshot()
	runtime._damage_castle(100000.0)
	app._physics_process(Runtime.DT)
	check(runtime.ended and not runtime.won and outcomes==[false],"defeat emitted once")
	app._physics_process(Runtime.DT)
	check(outcomes==[false],"no repeated automatic defeat signal")
	check(app.request_battle_start() and app._session.stage_id==1 and app._session.battle!=runtime,"same stage retry")
	runtime=app._session.battle
	check(runtime.model==model and runtime.ticks==0 and not runtime.ended and runtime.balls.is_empty() and runtime.enemies.units.is_empty(),"retry resets combat only")
	check(app.session_snapshot()==stage_snapshot and FileAccess.get_file_as_bytes(progress)==original,"V1 checkpoint and session growth unchanged")
	# Force only clock position inside the isolated fixture. Runtime.step still
	# performs the real deadline test, cleanup, signal, and next screen routing.
	for stage_id: int in range(1,17):
		runtime=app._session.battle
		var expected_season: String = ["spring","summer","autumn","winter"][floori(float(stage_id-1)/4.0)]
		check(app._session.stage_id==stage_id and String(runtime.field.id)==expected_season and String(app._session.battlefield_id)==expected_season,"S%02d world selection" % stage_id)
		check(int(runtime.model.snapshot().seconds)==int(runtime.stage.duration),"S%02d clock resets" % stage_id)
		runtime.ticks=int(runtime.stage.duration)*Runtime.HZ-1
		app._physics_process(Runtime.DT)
		check(runtime.ended and runtime.won and runtime.reported and runtime.enemies.units.is_empty(),"S%02d actual deadline and cleanup" % stage_id)
		var emitted := outcomes.size()
		app._physics_process(Runtime.DT)
		check(outcomes.size()==emitted,"S%02d single automatic result" % stage_id)
		if stage_id<16:
			check(app.current_screen_id()=="battle" and app.request_battle_start(),"S%02d next stage command" % stage_id)
			if app._session.stage_id!=stage_id+1:
				break
		else:
			check(app.current_screen_id()=="result","S16 final result route")
	check(outcomes.size()==17 and outcomes.count(true)==16 and outcomes.count(false)==1,"sixteen wins plus one retry signal")
	check(FileAccess.get_file_as_bytes(progress)==original,"campaign does not mutate V1 checkpoint")
	app.queue_free()
	await process_frame
	var dir := DirAccess.open(base)
	if dir!=null:
		for name: String in dir.get_files():
			dir.remove(name)
	DirAccess.remove_absolute(base)
	print("ARKANOID_LEGION_LIFECYCLE_CHECKS %d failures=%d" % [checks,failures])
	if failures==0:
		print("ARKANOID_LEGION_LIFECYCLE_OK")
	quit(0 if failures==0 else 1)
