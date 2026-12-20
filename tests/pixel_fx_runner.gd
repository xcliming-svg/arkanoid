extends SceneTree
## Focused FX contract and native density smoke. Isolated user:// stores.
const Main = preload("res://scenes/main.tscn")
const App = preload("res://scripts/main.gd")
const World = preload("res://scripts/world/combat_world.gd")
const Data = preload("res://scripts/world/campaign_v3_data.gd")
const V3Sim = preload("res://scripts/world/campaign_v3_simulation.gd")
const Store = preload("res://scripts/persistence/json_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
var checks := 0
var failures := 0
var run_density := false

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FX_FAIL ",label)

func sink(_amount: float) -> bool:
	return true

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg=="--native-density":
			run_density = true
	check_intercept_grid()
	var loaded := Data.load_file("res://docs/arkanoid_campaign_v3.fx_density.candidate.json",Data.SCHEMA_SOURCE,true)
	check(loaded.error.is_empty(),"density data validates "+loaded.error)
	var caps := Data.load_file("res://docs/arkanoid_campaign_v3.fx_cap_only.candidate.json",Data.SCHEMA_SOURCE,true)
	check(caps.error.is_empty(),"cap only validates "+caps.error)
	var original := Data.load_file("res://docs/arkanoid_campaign_v3.candidate.json",Data.SCHEMA_SOURCE,true)
	check(original.error.is_empty(),"default validates "+original.error)
	if not loaded.error.is_empty() or not caps.error.is_empty() or not original.error.is_empty():
		finish()
		return
	var world := World.new()
	check(world.start_v3(1,42,sink,original.database),"fixture world")
	world.enable_fx()
	check(world.step(0),"first tick")
	var ids := world.sim.unit_ids()
	check(not ids.is_empty(),"initial enemy")
	if not ids.is_empty():
		var id: int = ids[0]
		var u := world.sim.unit(id)
		var before := u.hp
		check(world.sim.hit(id,minf(before*0.1,1.0),"physical",false,"",{"position":u.center(),"skill":"crit","velocity":Vector2.RIGHT}),"actual hit")
		var lost := before-u.hp
		if lost>0:
			var sum := 0.0
			for label in world.fx.labels:
				if label.kind=="hp":
					sum += float(label.amount)
			check(is_equal_approx(sum,lost),"damage labels equal actual HP loss")
		if world.sim.unit(id)!=null:
			for direction in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP,Vector2(1,-1)]:
				world.player._on_hit({"skill":"knock","velocity":direction,"effect":{"distance":16.0}},id)
				check(u.knock_remaining.is_zero_approx() or u.knock_remaining.normalized().is_equal_approx(direction.normalized()),"incoming knock direction")
			check(world.sim.hit(id,10000000.0,"physical",false),"actual death")
			check(world.fx.corpses.size()==1,"one corpse for one confirmed death")
			check(not world.sim.hit(id,1.0,"physical",false),"dead hit rejected")
			check(world.fx.corpses.size()==1,"no duplicate corpse")
			for i in range(600):
				world.fx.step()
			check(world.fx.corpses.is_empty(),"corpse expired")
	world.clear()
	check(world.fx.corpses.is_empty() and world.fx.bursts.is_empty() and world.fx.labels.is_empty(),"FX clear")
	check(world.start(1,42,sink) and world.step(0),"V2 compatibility")
	world.clear()
	if not run_density or DisplayServer.get_name()=="headless":
		finish()
		return
	await native_density()
	finish()

func check_intercept_grid() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 92471
	var paths:Array[Dictionary] = []
	for i in range(192):
		var start := Vector2(rng.randf_range(0,2048),rng.randf_range(0,992))
		var end := start+Vector2(rng.randf_range(-85,85),rng.randf_range(-85,85))
		var t0 := rng.randf_range(0,0.4)
		var t1 := rng.randf_range(0.6,1)
		paths.append({"from":start,"to":end,"radius":rng.randf_range(2,16),"t0":t0,"t1":t1})
	paths.append({"from":Vector2(64,64),"to":Vector2(128,64),"radius":4.0,"t0":0.25,"t1":0.75})
	var grid := V3Sim._intercept_grid(paths)
	check(not grid.is_empty(),"swept broadphase populated")
	var same := true
	for i in range(256):
		var a := Vector2(rng.randf_range(0,2048),rng.randf_range(0,992))
		var b := a+Vector2(rng.randf_range(-75,75),rng.randf_range(-75,75))
		var radius := rng.randf_range(2,16)
		var exact := V3Sim._intercept_time(a,b,radius,paths,{})
		var indexed := V3Sim._intercept_time(a,b,radius,paths,grid)
		if exact!=indexed and not is_equal_approx(exact,indexed):
			same=false
			break
	var edge_exact := V3Sim._intercept_time(Vector2(96,32),Vector2(96,96),5,paths,{})
	var edge_indexed := V3Sim._intercept_time(Vector2(96,32),Vector2(96,96),5,paths,grid)
	check(same and edge_exact==edge_indexed and edge_exact!=INF,"swept broadphase equals unfiltered exact times, including cell edge")

func native_density() -> void:
	var base := "user://pixel_fx_"+Crypto.new().generate_random_bytes(12).hex_encode()
	check(DirAccess.make_dir_recursive_absolute(base)==OK,"isolated store")
	var app := Main.instantiate() as App
	app.configure(Store.new(base.path_join("progress.json"),Schemas.progress),Store.new(base.path_join("settings.json"),Schemas.settings))
	root.add_child(app)
	app.set_physics_process(false)
	await process_frame
	check(app._go_menu() and app._new_game(false),"actual BattleScreen route")
	if app._combat==null:
		app.queue_free()
		return
	check(app.record_battle_outcome(false) and app.request_stage_start(16),"actual ST16 route")
	var world := app._combat
	if world==null:
		app.queue_free()
		return
	app._session.ui_model().set_health(1000000.0,1000000.0)
	world.sim.now_tick = int(world.sim.profile.boss_at_tick)-1
	app._physics_process(1.0/60.0)
	check(world.sim.boss_id>0,"actual boss phase")
	world.sim.profile_ticks=true
	var peak_player := 0
	var peak_enemy := 0
	var peak_burst := 0
	var peak_corpse := 0
	var peak_joint_enemy := 0
	var peak_joint_player := 0
	var max_covered := 0
	var visit_ticks := PackedInt32Array()
	visit_ticks.resize(72)
	visit_ticks.fill(-1000)
	var elapsed := Time.get_ticks_usec()
	for tick in range(360):
		if app._combat==null:
			break
		if tick%24==0:
			var source_index := 0
			for source in ["main","aux_0","aux_1","aux_2","aux_3"]:
				var x := float(world.sim.profile.field_width)*(0.08+0.84*float((int(tick/24)+source_index*3)%17)/16.0)
				source_index += 1
				world.player.set_aim(Vector2(x,30))
				check(world.player.accept({"kind":"ball","id":"","count":6,"diameter":9.0,"speed":520.0,"damage":0.01,"lifetime":6.0,"pierce":2,"source":source,"effect":{}}),"legal density ball request")
		app._physics_process(1.0/60.0)
		peak_player=maxi(peak_player,world.player.balls.size())
		peak_enemy=maxi(peak_enemy,world.sim.projectile_count())
		if world.player.balls.size()>=200 and world.sim.projectile_count()>peak_joint_enemy:
			peak_joint_enemy=world.sim.projectile_count()
			peak_joint_player=world.player.balls.size()
		for ball in world.player.balls:
			mark_visit(ball.position,world.sim.profile,visit_ticks,tick)
		for projectile in world.sim._projectiles:
			mark_visit(projectile.position,world.sim.profile,visit_ticks,tick)
		var covered := 0
		for last in visit_ticks:
			if tick-last<60:
				covered+=1
		max_covered=maxi(max_covered,covered)
		peak_burst=maxi(peak_burst,world.fx.bursts.size())
		peak_corpse=maxi(peak_corpse,world.fx.corpses.size())
		if tick in [119,239,359]:
			await process_frame
			await RenderingServer.frame_post_draw
			# Exercise actual rendering without reading or saving frame pixels.
	print("FX_DENSITY peak_player=",peak_player," peak_enemy=",peak_enemy," joint_player=",peak_joint_player," joint_enemy=",peak_joint_enemy," coverage_cells=",max_covered,"/72 peak_burst=",peak_burst," peak_corpse=",peak_corpse," wall_clock_ms=",(Time.get_ticks_usec()-elapsed)/1000)
	print("FX_DENSITY_TICK_COSTS ",JSON.stringify(world.sim.tick_costs))
	check(peak_player>=200 and peak_joint_enemy>=250,"experimental S16 simultaneous authoritative density")
	app.queue_free()
	await process_frame

func mark_visit(position: Vector2, profile: Dictionary, visits: PackedInt32Array, tick: int) -> void:
	var x := clampi(floori(position.x/float(profile.field_width)*12.0),0,11)
	var y := clampi(floori(position.y/float(profile.wall_top)*6.0),0,5)
	visits[y*12+x]=tick

func finish() -> void:
	print("FX_CHECKS ",checks," failures=",failures)
	if failures==0:
		print("PIXEL_FX_RUNNER_OK")
	quit(int(failures>0))
