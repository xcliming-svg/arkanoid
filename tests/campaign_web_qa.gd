extends Node
## Test-only scene. Exported only from an isolated project by the verifier.
## Controlled boundary positioning and hits; all transitions are production calls.
const App = preload("res://scripts/main.gd")
const MainScene = preload("res://scenes/main.tscn")
const World = preload("res://scripts/world/combat_world.gd")
const Session = preload("res://scripts/session/game_session.gd")
const Store = preload("res://scripts/persistence/json_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
const Battle = preload("res://scripts/ui/battle_screen.gd")
var app: App
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("CAMPAIGN_WEB_FAIL ",label)

func _ready() -> void:
	_run.call_deferred()

func capture(label: String) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	# The browser must observe exactly this live scene, not a past console marker.
	# String-typed acknowledgement avoids Variant boolean coercion.
	var quoted := JSON.stringify(label)
	JavaScriptBridge.eval("window.arkanoidQaState = "+quoted,true)
	print("CAMPAIGN_WEB_CAPTURE "+label)
	var end := Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<end:
		var response: Variant = JavaScriptBridge.eval("String(window.arkanoidQaNext)",true)
		if response is String and response==label:
			print("CAMPAIGN_WEB_ACK "+label)
			return
		await get_tree().process_frame
	check(false,"capture handshake "+label)

func step() -> void:
	app._physics_process(1.0/60)

func _run() -> void:
	var base := "user://campaign_web_"+Crypto.new().generate_random_bytes(12).hex_encode()
	check(DirAccess.make_dir_recursive_absolute(base)==OK,"isolated save")
	app = MainScene.instantiate() as App
	app.configure(Store.new(base.path_join("progress.json"),Schemas.progress),Store.new(base.path_join("settings.json"),Schemas.settings))
	add_child(app)
	app.set_physics_process(false)
	check(app._go_menu() and app._new_game(false),"new campaign")
	for stage in range(1,17):
		var world := app._combat
		if world==null or world.stage!=stage:
			check(false,"stage routing %d"%stage)
			break
		var model := app._session.ui_model()
		step()
		var interest := stage in [1,8,9,16]
		if interest:
			check(app._session.battlefield_id==World.SEASONS[floori(float(stage-1)/4.0)],"season")
			await capture("normal_%02d"%stage)
		world.sim.now_tick=world.sim.profile.boss_at_tick-1
		step()
		var sim := world.sim
		check(sim.boss_id>0 and model.snapshot().seconds==0,"actual transition %d"%stage)
		if interest:
			await capture("boss_%02d"%stage)
			var battle := app._router.current as Battle
			check(battle._boss_panel.visible and (_caption(battle)=="경과 시간"),"boss HUD")
			for frame in 720:
				step()
				if not sim.snapshot().warnings.is_empty():
					break
			check(not sim.snapshot().warnings.is_empty(),"warning %d"%stage)
			await capture("warning_%02d"%stage)
			for frame in 200:
				step()
				if sim.projectile_count()>0:
					break
			check(sim.projectile_count()>0,"shot %d"%stage)
			await capture("shot_%02d"%stage)
			if stage==1:
				var tick := sim.now_tick
				app._push_modal(&"pause")
				step()
				check(sim.now_tick==tick,"boss pause")
				app._pop_modal()
				step()
				check(sim.now_tick==tick+1,"boss resume")
				sim.now_tick=sim.profile.boss_at_tick+3600*60
				step()
				await capture("clock_60min")
				check(battle._time.text=="60:00" and battle._time.size.x>=battle._time.get_combined_minimum_size().x,"60 minute HUD")
			if stage==16:
				var seed := world.battle_seed
				var shot: Dictionary = sim._projectiles[0]
				shot.position.x=16
				shot.position.y=sim.profile.wall_top-shot.radius
				shot.damage=1e8
				step()
				check(app._combat==null and app.current_screen_id()=="result" and app._last_stage_report.outcome=="defeat","actual boss defeat")
				await capture("defeat_16")
				app._router.current._first_focus.emit_signal("pressed")
				check(app.current_screen_id()=="skill_tree" and app._next_stage==16,"retry tree")
				app._router.current._first_focus.emit_signal("pressed")
				world=app._combat
				if world==null:
					check(false,"retry world")
					break
				check(world.stage==16 and world.battle_seed==seed,"retry seed")
				await capture("retry_16")
				sim=world.sim
				sim.now_tick=sim.profile.boss_at_tick-1
				step()
				check(sim.boss_id>0,"retry transition")
		sim.hit(sim.boss_id,1e8,"physical",false)
		step()
		for frame in 90:
			if app._combat==null:
				break
			step()
		check(app._combat==null and app.current_screen_id()=="result" and app._last_stage_report.outcome=="boss_defeated","settled %d"%stage)
		if app.current_screen_id()!="result":
			break
		if stage==16:
			check(app._session.outcome()==Session.Outcome.SUCCESS and app._next_stage==0,"campaign success")
			await capture("final_result")
		else:
			app._router.current._first_focus.emit_signal("pressed")
			check(app.current_screen_id()=="skill_tree" and app._next_stage==stage+1,"next stage")
			if app.current_screen_id()!="skill_tree":
				break
			app._router.current._first_focus.emit_signal("pressed")
	print("CAMPAIGN_WEB_CHECKS ",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_CAMPAIGN_WEB_OK")


func _caption(battle: Battle) -> String:
	return (battle._time.get_parent().get_child(1) as Label).text
