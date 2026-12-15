extends SceneTree
## Real player/world and application composition tests. No production save access.
const World = preload("res://scripts/world/combat_world.gd")
const FieldDefinition = preload("res://scripts/world/battlefield_definition.gd")
const BallWorld = preload("res://scripts/world/player_ball_world.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const App = preload("res://scripts/main.gd")
const Session = preload("res://scripts/session/game_session.gd")
const MainScene = preload("res://scenes/main.tscn")
const BattleScreen = preload("res://scripts/ui/battle_screen.gd")
const Store = preload("res://scripts/persistence/json_store.gd")
const FaultStore = preload("res://tests/fault_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
var checks := 0
var failures := 0
var wall_damage := 0.0

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("COMBAT_INTEGRATION_FAIL ",label)

func _sink(amount: float) -> bool:
	wall_damage += amount
	return true

func _geometry() -> void:
	var r := Rect2(0,0,32,32)
	var lower := BallWorld.sweep_rect(Vector2(16,60),Vector2(0,-40),5,r)
	check(not lower.is_empty() and lower.normal == Vector2.DOWN and absf(float(lower.t)-0.575) < 0.0001,"swept lower face")
	var side := BallWorld.sweep_rect(Vector2(-15,16),Vector2(40,0),5,r)
	check(not side.is_empty() and side.normal == Vector2.LEFT and absf(float(side.t)-0.25) < 0.0001,"swept side")
	check(BallWorld.sweep_rect(Vector2(-6,-6),Vector2(0,4),5,r).is_empty(),"rounded corner no false AABB hit")
	check(BallWorld.sweep_rect(Vector2(16,37),Vector2(0,10),5,r).is_empty(),"outward contact")

func _all_stages() -> void:
	for stage in range(1,17):
		var world := World.new()
		check(world.start(stage,1234,_sink),"start S"+str(stage))
		if world.stage != stage:
			continue
		var season := floori(float(stage-1)/4.0)
		check(world.matches_field(World.SEASONS[season]),"season S"+str(stage))
		var field := FieldDefinition.load_definition(World.SEASONS[season])
		var profile: Dictionary = world.sim.profile
		check(field != null and profile.wall_top == int(field.cap_rect().position.y) and profile.stop_y == profile.wall_top-64,"two-grid castle roof clearance S"+str(stage))
		check(profile.blockade_y == [192,256,320,448][season] and int(profile.blockade_y)%32 == 0,"grid midpoint S"+str(stage))
		check(world.step(0),"tick S"+str(stage))
		var request: Dictionary = world.sim._schedule[0]
		var count := 0
		for spec in request.unit_specs:
			count += int(spec[3])
		check(world.sim.active_count() == count and world.sim.metrics.entered == 1,"actual atomic first legion S"+str(stage))
		check(is_equal_approx(float(world.sim.metrics.coverage),float(request.nominal_cells)*1024.0/(float(profile.field_width)*float(profile.stop_y))),"coverage excludes clearance S"+str(stage))
		check(world.seconds_left() == int(world.sim.profile.duration),"time S"+str(stage))
		world.clear()
		check(world.sim.active_count() == 0 and world.player.balls.is_empty(),"clear S"+str(stage))

func _single() -> World:
	var world := World.new()
	world.start(1,1234,_sink)
	world.step(0)
	var keep: int = world.sim.unit_ids()[0]
	for id in world.sim.unit_ids():
		if id != keep:
			world.sim.hit(id,10000.0,"physical",true)
	world.sim.drain_deaths()
	world.sim.unit(keep).hp = 1000.0 # Isolated skill damage fixture.
	return world

func _ball_fixture(world: World, request: Dictionary) -> void:
	var u := world.sim.unit(world.sim.unit_ids()[0])
	var radius := float(request.diameter)*0.5
	var pos := Vector2(u.center().x,u.rect.end.y+radius+1.0)
	world.player._add(pos,Vector2.UP*float(request.speed),radius,request.damage,request.lifetime,request.pierce,request.id,request.effect,0)

func _skills() -> void:
	var model := Model.new()
	for skill in BallWorld.ATTACK_IDS:
		if skill.is_empty():
			continue
		model._ranks[skill] = 1 # Test fixture only; normal UI still enforces purchases.
		var req := model.skill_request(skill)
		check(not req.is_empty(),"skill request "+skill)
		if req.is_empty():
			continue
		var world := _single()
		var u := world.sim.unit(world.sim.unit_ids()[0])
		_ball_fixture(world,req)
		var initial_hp: float = u.hp
		check(world.step(0),"skill tick "+skill)
		var expected_damage: float = req.damage
		if skill == "bomb":
			expected_damage += float(req.damage)*float(req.effect.damage_scale)
		check(absf(u.hp-(initial_hp-expected_damage)) < 0.0001,"direct/area damage "+skill)
		check(world.player.balls.size() == 1,"parent retained "+skill)
		if world.player.balls.size() != 1:
			world.clear()
			continue
		match skill:
			"pierce":
				check(world.player.balls[0].velocity.y < 0.0 and int(world.player.balls[0].pierce) == int(req.pierce)-1,"pierce consumes once")
			"knock":
				check(u.knock_remaining.y < 0.0,"knockback request")
			"ice":
				check(absf(u.slow_strength-float(req.effect.slow)) < 0.0001,"ice slow")
			"fire":
				check(world.player.burns.has(u.instance_id),"burn registered")
				var burn: Dictionary = world.player.burns.get(u.instance_id,{})
				if not burn.is_empty():
					world.sim.now_tick = burn.next
					var prior := u.hp
					world.player._periodic()
					check(absf(prior-u.hp-float(req.damage)*float(req.effect.effective_tick_scale)) < 0.0001,"burn tick exact")
			"frag","firefrag":
				check(world.player._queued.size() == int(req.effect.fragment_count),"fragment count "+skill)
				for child in world.player._queued:
					check(absf(float(child.damage)-float(req.damage)*float(req.effect.damage_scale)) < 0.0001 and child.skill != skill,"nonrecursive fragment "+skill)
			"split":
				check(world.player._queued.size() == int(req.effect.child_count) and bool(world.player.balls[0].split),"split once")
				for child in world.player._queued:
					check(child.generation == 1 and absf(float(child.damage)-float(req.damage)*float(req.effect.damage_scale)) < 0.0001,"split generation")
			"field","frost":
				check(world.player.fields.size() == 1,"field spawned "+skill)
				if not world.player.fields.is_empty():
					world.sim.now_tick = world.player.fields[0].next
					var prior := u.hp
					world.player._periodic()
					if skill == "field":
						check(absf(prior-u.hp-float(req.damage)*float(req.effect.effective_tick_scale)) < 0.0001,"field tick")
					else:
						check(absf(u.slow_strength-float(req.effect.slow)) < 0.0001,"frost refresh")
			"icicle":
				check(world.player._queued.size() == int(req.effect.icicle_count),"icicle count")
				for child in world.player._queued:
					check(child.velocity == Vector2.DOWN*float(req.effect.speed) and child.pierce == req.effect.pierce,"icicle movement")
			"chainbomb":
				var parent: Dictionary = world.player.balls[0]
				parent.next_pulse = world.sim.now_tick
				var prior := u.hp
				world.step(0)
				check(absf(prior-u.hp-float(req.damage)*float(req.effect.damage_scale)) < 0.0001,"timed explosion")
			_:
				check(world.player.balls[0].velocity.y > 0.0,"reflection "+skill)
		world.clear()

func _defense_and_boundary() -> void:
	var world := _single()
	var u := world.sim.unit(world.sim.unit_ids()[0])
	var old := u.rect.position
	check(world.player.accept({"kind":"defense","id":"frontstop","value":2.0}),"frontstop request")
	world.step(0)
	check(u.rect.position == old and world.sim.now_tick == 2,"frontstop before movement, clock continues")
	check(not world.player.accept({"kind":"defense","id":"wallUnlock","value":0.3}),"undefined wall rejected")
	check(world.player.accept({"kind":"defense","id":"blockade","value":3.0}) and world.sim.blockade_active(),"blockade request accepted")
	check(world.player.accept({"kind":"defense","id":"shield","value":24.0}),"model-owned shield request")
	world.player._add(Vector2(512,474),Vector2.DOWN*360,5,1,2,0,"",{},0)
	world.step(100)
	check(world.player.balls.size() == 1 and world.player.balls[0].velocity.y < 0,"active shield reflects")
	world.player.balls.clear()
	world.player._add(Vector2(512,474),Vector2.DOWN*360,5,1,2,0,"",{},0)
	world.step(0)
	check(world.player.balls.is_empty(),"unshielded bottom exit")
	world.clear()

func _blockade_cases() -> void:
	var world := _single()
	var u := world.sim.unit(world.sim.unit_ids()[0])
	var line := float(world.sim.profile.blockade_y)
	u.rect.position.y = line-float(u.size)-0.01
	var model := Model.new()
	model.activate("skill_tree")
	model.credit_coins(10000)
	for id in ["attack","def","castleHP","shield","repair","emergency","blockade"]:
		check(bool(model.buy_rank(id,int(model.snapshot().revision)).ok),"blockade prerequisite "+id)
	check(bool(model.equip_first("blockade",int(model.snapshot().revision)).ok),"equip blockade")
	model.activate("battle")
	model.set_world_adapter(world.player.accept)
	check(bool(model.cast(0,"blockade",int(model.snapshot().revision)).ok),"blockade actual model cast")
	var expiry := world.sim.now_tick+180
	check(world.sim.blockade_active() and world.sim.snapshot().blockade_y == int(line),"blockade visible world state")
	check(not world.player.accept({"kind":"defense","id":"blockade","value":3.0}),"no overlapping cast")
	world.player._add(Vector2(900,line-1),Vector2.DOWN*360,5,1,1,0,"",{},0)
	check(world.step(0),"blockade initial world tick")
	check(absf(u.rect.end.y-line) < 0.002,"approaching enemy clipped exactly to line")
	check(world.player.balls.size() == 1 and world.player.balls[0].position.y > line,"player ball crosses blockade")
	var held := true
	while world.sim.now_tick < expiry:
		held = held and world.sim.blockade_active()
		world.step(0)
		held = held and u.rect.end.y <= line+0.001
	check(held and not world.sim.blockade_active() and world.sim.now_tick == expiry,"180 ticks block then expire")
	world.step(0)
	check(u.rect.end.y > line,"movement resumes after expiry")
	model.set_world_adapter(Callable())
	world.clear()
	world = _single()
	u = world.sim.unit(world.sim.unit_ids()[0])
	u.rect.position.y = float(world.sim.profile.blockade_y)-float(u.size)+1.0
	var prior := u.rect.end.y
	check(world.player.accept({"kind":"defense","id":"blockade","value":6.0}),"maximum duration")
	check(world.step(0) and u.rect.end.y > prior,"already crossed enemy exempt")
	u.rect.position.y = float(world.sim.profile.stop_y)-float(u.size)-0.01
	world.step(0)
	check(absf(u.rect.end.y-float(world.sim.profile.stop_y)) < 0.002,"passed enemy still respects castle clearance")
	world.clear()
	check(not world.sim.blockade_active(),"world clear removes blockade")

func _capture(name: String) -> void:
	if not "--capture" in OS.get_cmdline_user_args():
		return
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var out := OS.get_environment("ARKANOID_COMBAT_RUN_DIR")
	if not out.begins_with("res://build/combat_rework/"):
		out = "res://build/combat_rework/manual_" + str(Time.get_ticks_msec())
	check(DirAccess.make_dir_recursive_absolute(out) == OK,"capture directory")
	var image := root.get_texture().get_image()
	check(image != null and not image.is_empty() and image.save_png(out.path_join(name+".png")) == OK,"native render capture "+name)
	print("COMBAT_NATIVE_CAPTURE ",out.path_join(name+".png"))

func _app() -> void:
	var base := "user://combat_tests_"+Crypto.new().generate_random_bytes(12).hex_encode()
	if DirAccess.make_dir_recursive_absolute(base) != OK:
		check(false,"test save dir")
		return
	var progress := FaultStore.new(base.path_join("progress.json"),Schemas.progress)
	var settings := Store.new(base.path_join("settings.json"),Schemas.settings)
	root.size = Vector2i(1024,576)
	var app := MainScene.instantiate() as App
	app.configure(progress,settings)
	root.add_child(app)
	app.set_physics_process(false)
	check(app.current_screen_id() == "title" and app._go_menu(),"app title menu")
	check(app._new_game(false),"new game")
	if app._combat != null:
		var model := app._session.ui_model()
		var world := app._combat
		var saved := FileAccess.get_file_as_bytes(base.path_join("progress.json"))
		check(world.stage == 1 and model.snapshot().seconds == 180,"S01 real app starts")
		var battle := app._router.current as BattleScreen
		check(battle != null and battle._combat_view != null and battle._combat_view.sheet != null,"original sheet loaded in world view")
		for i in range(62):
			app._physics_process(1.0/60.0)
		check(world.sim.active_count() == 36 and world.player.balls.size() >= 1 and world.sim.now_tick == 62,"actual world + automatic player ball")
		check(model.snapshot().seconds == 179,"HUD remaining time")
		battle.field_pointer.emit(Vector2(300,100))
		check(world.player.aim == Vector2(300,100),"aim signal through actual screen")
		var tick := world.sim.now_tick
		check(app.request_session_screen("skill_tree"),"tree route")
		app._physics_process(1.0)
		check(world.sim.now_tick == tick,"tree freezes actual world")
		check(app.request_session_screen("battle") and app._combat == world,"battle preserves world")
		app._push_modal(&"pause")
		app._physics_process(1.0)
		check(world.sim.now_tick == tick,"pause freezes world")
		app._pop_modal()
		app._physics_process(1.0/60.0)
		check(world.sim.now_tick == tick+1,"resume world")
		check(app.request_battlefield("winter"),"preview switch")
		tick = world.sim.now_tick
		app._physics_process(1.0/60.0)
		check(world.sim.now_tick == tick,"mismatched preview freezes world")
		check(app.request_battlefield("spring"),"return preview")
		check(FileAccess.get_file_as_bytes(base.path_join("progress.json")) == saved,"combat leaves save schema/bytes untouched")
		if "--capture" in OS.get_cmdline_user_args():
			await _capture("s01_integration")
			check(world.player.accept({"kind":"defense","id":"blockade","value":3.0}),"native visible blockade request")
			await _capture("s01_blockade")
			battle = app._router.current as BattleScreen
			var image := battle._world_viewport.get_texture().get_image()
			var pixel := Vector2i(battle._battlefield.field_to_view(Vector2(16,float(world.sim.profile.blockade_y))).round())
			var color := image.get_pixelv(pixel)
			check(absf(color.r-128.0/255.0)<0.06 and absf(color.g-230.0/255.0)<0.06 and color.b>0.94,"native blockade line visible at projected grid boundary")
		var outcomes: Array[bool] = []
		app.battle_outcome_recorded.connect(func(won: bool) -> void: outcomes.append(won))
		# Optional uninterrupted campaign uses controlled hits to guarantee
		# victory without editing the stage timer. The fast path tests routing.
		var full := "--full-campaign" in OS.get_cmdline_user_args()
		var campaign_ok := true
		var saved_rank := 0
		var saved_coins := 0
		for stage in range(1,17):
			world = app._combat
			if world == null or world.stage != stage:
				check(false,"campaign world S%02d" % stage)
				campaign_ok = false
				break
			check(model.snapshot().battle_active and app._next_stage == 0 and app._session.battlefield_id == World.SEASONS[floori(float(stage-1)/4.0)],"campaign season S%02d" % stage)
			if stage > 1:
				check(model.snapshot().seconds == int(world.sim.profile.duration) and model.snapshot().hp == model.snapshot().max_hp and model.rank("attack") == saved_rank and model.snapshot().coins == saved_coins,"next stage reset and growth S%02d" % stage)
				app._physics_process(1.0/60.0)
			if stage == 16:
				battle = app._router.current as BattleScreen
				var front_rect := battle._view_to_local_rect(battle._battlefield.get_hud_geometry().front)
				check(world.sim.active_count() == 300 and model.snapshot().seconds == 900,"S16 real first legion")
				check(battle._stage_label.text == "ST 16" and not battle._header.get_rect().intersects(front_rect),"S16 header outside enemy field")
				if "--capture" in OS.get_cmdline_user_args():
					await _capture("s16_integration")
			if full:
				var limit := int(world.sim.profile.duration_ticks)
				var remaining := limit - world.sim.now_tick
				for frame in range(remaining):
					if app._combat == null:
						break
					for id in world.sim.unit_ids():
						world.sim.hit(id,10000.0,"physical",true)
					app._physics_process(1.0/60.0)
				var report := app._last_stage_report
				check(report.get("observed_ticks") == limit and report.get("unrequested") == 0 and report.get("expired") == 0 and report.get("requested") == report.get("entered"),"continuous campaign S%02d" % stage)
				print("CAMPAIGN_TIMELINE stage=",stage," ticks=",report.get("observed_ticks")," entered=",report.get("entered"))
				await process_frame
			else:
				world.sim.now_tick = int(world.sim.profile.duration_ticks)-1
				app._physics_process(1.0/60.0)
			check(outcomes.size() == stage and outcomes[-1] and app._combat == null and model.snapshot().ended and app._last_stage_report.outcome == "survived","survival outcome S%02d" % stage)
			if stage == 16:
				check(app.current_screen_id() == "result" and app._session.outcome() == Session.Outcome.SUCCESS and app._next_stage == 0,"final campaign victory")
				break
			var victory := app._router.current
			check(victory.screen_id == "result" and victory._data.get("success") == true and victory._data.get("stage") == stage and app._next_stage == stage+1,"victory screen S%02d" % stage)
			if stage == 1:
				await _capture("victory")
				var tree_scene: Variant = app._router._scenes["skill_tree"]
				app._router._scenes["skill_tree"] = "res://missing_tree_test.tscn"
				victory._first_focus.emit_signal("pressed")
				check(app._router.current == victory and app._next_stage == 2,"tree failure keeps victory actionable")
				app._router._scenes["skill_tree"] = tree_scene
			victory._first_focus.emit_signal("pressed")
			check(app.current_screen_id() == "skill_tree" and app._next_stage == stage+1,"confirmed victory opens tree S%02d" % stage)
			var checkpoint: Dictionary = progress.read().data
			check(checkpoint.get("resume_point_id") == "skill_tree" and int(checkpoint.get("growth",{}).get("campaign_stage",0)) == stage+1,"intermission checkpoint S%02d" % stage)
			if app.current_screen_id() != "skill_tree":
				campaign_ok = false
				break
			var tree := app._router.current
			var done := tree._first_focus as Button
			check(done != null and done.text == "ST %02d 시작" % (stage+1),"next stage button S%02d" % stage)
			check(not app.request_stage_start(16),"cannot skip next stage")
			if stage == 1:
				var result := model.buy_rank("attack",int(model.snapshot().revision))
				check(bool(result.ok) and model.rank("attack") == 1,"skill node purchased between stages")
				saved_rank = model.rank("attack")
				saved_coins = int(model.snapshot().coins)
				var original_scene: Variant = app._router._scenes["battle"]
				app._router._scenes["battle"] = "res://missing_campaign_test.tscn"
				check(not app.request_session_screen("battle") and app._router.current == tree and app._next_stage == 2 and app._combat == null,"failed next screen preserves pending stage")
				app._router._scenes["battle"] = original_scene
			app._physics_process(1.0)
			check(app._combat == null and app._next_stage == stage+1,"between-stage tree does not tick")
			done.emit_signal("pressed")
			check(app.current_screen_id() == "battle" and app._combat != null and app._combat.stage == stage+1,"next stage via actual intent")
			checkpoint = progress.read().data
			var durable_growth: Dictionary = checkpoint.get("growth",{})
			check(checkpoint.get("resume_point_id") == "battle" and int(durable_growth.get("campaign_stage",0)) == stage+1 and int(durable_growth.get("campaign_rank_attack",0)) == saved_rank and int(durable_growth.get("campaign_coins",-1)) == saved_coins,"battle start checkpoint S%02d" % (stage+1))
		check(campaign_ok and outcomes.size() == 16,"all sixteen stage boundaries")
		var final_checkpoint: Dictionary = progress.read().data
		check(final_checkpoint.get("schema_version") == 1 and final_checkpoint.get("growth",{}).get("campaign_stage") == 16,"campaign keeps v1 envelope and final retry checkpoint")
		check(app._go_menu() and app._continue_game() and app._battle_stage == 16,"continue final stage checkpoint")
		app._stop_combat()
		app._show_stage_result(false,0)
		app._router.current._first_focus.emit_signal("pressed")
		check(app.current_screen_id() == "skill_tree" and app._router.current._first_focus.text == "ST 16 재도전","last stage defeat offers retry")
		app._router.current._first_focus.emit_signal("pressed")
		check(app._combat != null and app._combat.stage == 16 and app._session.outcome() == Session.Outcome.NONE,"last stage retry does not complete campaign")
		# Defeat must keep the campaign open, including a retry on the first stage.
		check(app._go_menu() and app._new_game(true),"new campaign after result")
		model = app._session.ui_model()
		world = app._combat
		if world != null:
			app._physics_process(1.0/60.0)
			var melee: int = -1
			for id in world.sim.unit_ids():
				var u := world.sim.unit(id)
				if melee < 0 and u.definition.attack_mode == "melee":
					melee = id
				else:
					world.sim.hit(id,10000.0,"physical",true)
			check(melee >= 0,"wall defeat fixture")
			if melee >= 0:
				var u := world.sim.unit(melee)
				u.rect.position.y = float(world.sim.profile.stop_y)-float(u.size)
				model.set_health(0.1,float(model.snapshot().max_hp))
				progress.fail_write = true
				for i in range(90):
					if app._combat == null:
						break
					app._physics_process(1.0/60.0)
				check(outcomes.size() == 17 and not outcomes[-1] and app._combat == null and model.snapshot().hp == 0.0 and app.current_screen_id() == "result" and app._session.outcome() == Session.Outcome.NONE,"actual wall defeat is not a final result")
				var loss := app._router.current
				check(loss._data.get("success") == false and app._next_stage == 1 and loss._notice.visible,"failed retry save keeps defeat visible")
				loss._first_focus.emit_signal("pressed")
				check(app._router.current == loss and app._combat == null,"retry save failure does not start combat")
				progress.fail_write = false
				loss._first_focus.emit_signal("pressed")
				check(app.current_screen_id() == "skill_tree" and app._router.current._first_focus.text == "ST 01 재도전","defeat opens retry tree")
				await _capture("retry_tree")
				check(app._go_menu() and app._continue_game() and app._retry_stage and app._battle_stage == 1 and app._next_stage == 1,"retry survives reload")
				model = app._session.ui_model()
				check(bool(model.buy_rank("attack",int(model.snapshot().revision)).ok),"edit growth before retry")
				app._router.current._first_focus.emit_signal("pressed")
				check(app._combat != null and app._combat.stage == 1 and app._combat.sim.now_tick == 0 and model.rank("attack") == 1 and model.snapshot().hp == model.snapshot().max_hp and not progress.read().data.growth.has("campaign_retry"),"retry starts fresh with growth")
				app._router._scenes["result"] = "res://missing_result_test.tscn"
				app._stop_combat()
				app._show_stage_result(false,12)
				check(app.current_screen_id() == "result" and app._router.current._first_focus != null,"fallback result remains actionable")
				await _capture("defeat")
				app._router.current._first_focus.emit_signal("pressed")
				check(app.current_screen_id() == "skill_tree","fallback result to tree")
	else:
		check(false,"combat world missing")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	var dir := DirAccess.open(base)
	if dir != null:
		for name in dir.get_files():
			dir.remove(name)
	DirAccess.remove_absolute(base)

func _player_index() -> void:
	var world := World.new()
	check(world.start(16,817,_sink) and world.step(0),"player index fixture")
	var player := world.player
	player._in_tick = true
	var rng := RandomNumberGenerator.new()
	rng.seed = 1847
	var exact := true
	for i in range(160):
		var origin := Vector2(rng.randf_range(0,2048),rng.randf_range(0,220))
		var area := Rect2(origin,Vector2(rng.randf_range(0,160),rng.randf_range(0,160)))
		var expected: Array = []
		var actual: Array = []
		for id in world.sim.unit_ids():
			if area.intersects(world.sim.unit(id).rect,true):
				expected.append(id)
		for id in player._candidate_ids(area):
			if area.intersects(world.sim.unit(id).rect,true):
				actual.append(id)
		exact = exact and expected == actual
	check(exact,"player broadphase matches full scan")
	var victim: int = world.sim.unit_ids()[0]
	var rect := world.sim.unit(victim).rect
	check(victim in player._candidate_ids(rect),"player index includes live enemy")
	world.sim.hit(victim,10000.0,"physical",true)
	check(not victim in player._candidate_ids(rect),"player index excludes killed enemy")
	player._in_tick = false
	world.clear()

func _checkpoint_roundtrip() -> void:
	var model := Model.new()
	model.activate("skill_tree")
	check(bool(model.buy_rank("attack",int(model.snapshot().revision)).ok),"checkpoint buy attack")
	check(bool(model.buy_rank("crit",int(model.snapshot().revision)).ok),"checkpoint buy crit")
	check(bool(model.equip_first("crit",int(model.snapshot().revision)).ok),"checkpoint equip")
	model.view_detail("rate",int(model.snapshot().revision))
	var state := model.snapshot()
	var growth := model.campaign_growth(5)
	var old := {}
	for i in range(128):
		old["legacy_%d" % i] = i
	var session := Session.new("old",Session.BATTLE,old)
	var large := session.campaign_checkpoint(5,Session.SKILL_TREE)
	check(Schemas.progress(large) == Store.OK_STATUS and large.growth.legacy_127 == 127,"preserve all 128 legacy fields")
	large.growth.legacy_128 = 128
	check(Schemas.progress(large) == Store.INVALID,"legacy bound still enforced")
	var invalid_retry := session.campaign_checkpoint(1,Session.BATTLE)
	invalid_retry.growth.campaign_retry = 1
	check(Schemas.progress(invalid_retry) == Store.INVALID,"retry flag cannot leak into battle")
	invalid_retry.resume_point_id = Session.SKILL_TREE
	invalid_retry.growth.campaign_retry = 2
	check(Schemas.progress(invalid_retry) == Store.INVALID,"retry flag must be exactly one")
	var restored := Model.new()
	check(restored.restore_campaign_growth(growth),"checkpoint restore provider")
	var after := restored.snapshot()
	for key in ["ranks","paid","seen","discovered","slots","coins","capacity"]:
		check(state[key] == after[key],"checkpoint preserves "+key)
	var bad := growth.duplicate()
	bad.campaign_rank_attack = 999
	check(not Model.new().restore_campaign_growth(bad),"checkpoint rejects excess rank")
	bad = growth.duplicate()
	bad.erase("campaign_rank_attack")
	check(not Model.new().restore_campaign_growth(bad),"checkpoint rejects missing prerequisite")
	bad = growth.duplicate()
	bad.campaign_slot_crit = 6
	check(not Model.new().restore_campaign_growth(bad),"checkpoint rejects locked slot")
	# Legacy checkpoint with the removed active as the fifth acquired skill:
	# the old third slot is relocated, wall ranks are refunded once.
	var legacy := {"campaign_version":1,"campaign_stage":5,"campaign_coins":100,
		"campaign_rank_attack":1,"campaign_rank_def":1,"campaign_rank_castleHP":1,
		"campaign_rank_shield":1,"campaign_rank_repair":1,"campaign_rank_emergency":1,
		"campaign_rank_wallUnlock":1,"campaign_rank_wall":2,"campaign_rank_wideShield":1,
		"campaign_rank_blockade":1,"campaign_rank_frontstop":1,"campaign_rank_crit":1,
		"campaign_slot_wallUnlock":1,"campaign_slot_crit":2,"campaign_slot_blockade":3,
		"campaign_seen_wall":1,"campaign_discovered_wallUnlock":1}
	var migrated := Model.new()
	check(migrated.restore_campaign_growth(legacy),"legacy wall checkpoint migrates")
	var migrated_state := migrated.snapshot()
	check(migrated_state.coins == 190 and migrated_state.capacity == 2 and migrated_state.slots == ["blockade","crit","","","",""],"retired purchases refund and slot relocation")
	check(migrated.rank("wall") == 0 and migrated.rank("wallUnlock") == 0 and migrated.rank("wideShield") == 1 and migrated.rank("frontstop") == 1,"retired nodes removed without losing dependent skills")
	var clean_growth := migrated.campaign_growth(5)
	check(not clean_growth.has("campaign_rank_wall") and not clean_growth.has("campaign_slot_wallUnlock") and not clean_growth.has("campaign_seen_wall"),"retired keys not saved again")
	var twice := Model.new()
	check(twice.restore_campaign_growth(clean_growth) and twice.snapshot().coins == 190,"migration refund only once")
	var invalid_legacy := legacy.duplicate()
	invalid_legacy.campaign_rank_wall = 6
	check(not Model.new().restore_campaign_growth(invalid_legacy),"legacy retired rank validated")
	var base := "user://campaign_checkpoint_tests_"+Crypto.new().generate_random_bytes(12).hex_encode()
	if DirAccess.make_dir_recursive_absolute(base) != OK:
		check(false,"checkpoint fixture directory")
		return
	var progress := FaultStore.new(base.path_join("progress.json"),Schemas.progress)
	var settings := Store.new(base.path_join("settings.json"),Schemas.settings)
	var saved := {"schema_version":1,"session_id":"campaign_fixture","resume_point_id":"skill_tree","growth":growth}
	check(progress.write(saved) == Store.OK_STATUS,"checkpoint write")
	var app := MainScene.instantiate() as App
	app.configure(progress,settings)
	root.add_child(app)
	app.set_physics_process(false)
	check(app._go_menu() and app._continue_game(),"continue intermission")
	check(app.current_screen_id() == "skill_tree" and app._next_stage == 5 and app._battle_stage == 4 and app._combat == null,"continue pending S05")
	check(app._session.ui_model().snapshot().slots == state.slots,"continue equipped slots")
	var before: Dictionary = progress.read().data
	progress.fail_write = true
	check(not app.request_session_screen("battle") and app._next_stage == 5 and app.current_screen_id() == "skill_tree" and progress.read().data == before,"failed durable transition preserves tree")
	progress.fail_write = false
	check(app.request_session_screen("battle") and app._combat != null and app._combat.stage == 5 and app._session.battlefield_id == &"summer","resume next world after retry")
	check(app._go_menu() and app._continue_game(),"continue battle checkpoint")
	check(app._combat != null and app._combat.stage == 5 and app._combat.sim.now_tick == 0 and app._session.ui_model().rank("crit") == 1,"continue restarts S05 with growth")
	root.remove_child(app)
	app.queue_free()
	await process_frame
	for file in DirAccess.get_files_at(base):
		DirAccess.remove_absolute(base.path_join(file))
	DirAccess.remove_absolute(base)

## Actual S01 node-zero pilot, no skips or injected damage. A fixed central
## aim is an explicitly limited input policy, not a tuned growth benchmark.
func _full_s01() -> void:
	var model := Model.new()
	var world := World.new()
	model.activate("battle")
	var sink := func(amount: float) -> bool:
		var result := model.apply_castle_damage(amount)
		return bool(result.ok) and float(model.snapshot().hp) > 0.0
	check(world.start(1,1234,sink),"full S01 starts")
	model.set_world_adapter(world.player.accept)
	var steps := 0
	var healthy := true
	var limit := int(world.sim.profile.duration_ticks)
	while not world.sim.ended and steps < limit:
		model.tick(1.0/60.0)
		if not world.step(model.shield_reflection_half_width(float(world.sim.profile.field_width))):
			healthy = false
			break
		steps += 1
	var report := world.sim.balance_report()
	var state := model.snapshot()
	check(healthy and world.sim.ended and report.outcome in ["survived","defeat"],"full S01 reaches genuine terminal outcome")
	check((report.outcome == "survived" and steps == limit and float(state.hp) > 0.0) or (report.outcome == "defeat" and float(state.hp) == 0.0),"full S01 terminal time and health")
	check(int(report.requested) == int(report.entered)+int(report.expired) and int(report.terminal_alive_cells) == int(report.entered_cells)-int(report.removed_cells)+int(report.split_child_cells),"full S01 request and area accounting")
	check(state.ranks.is_empty() and int(state.coins) == 300,"full S01 node-zero no drop economy")
	print("BALANCE_PILOT ",JSON.stringify({"stage":1,"seed":1234,"policy":"node_zero_center_aim_no_drops","steps":steps,"wall_hp":state.hp,"max_hp":state.max_hp,"report":report}))
	model.set_world_adapter(Callable())
	world.clear()

func _run() -> void:
	_geometry()
	_player_index()
	_all_stages()
	_skills()
	_defense_and_boundary()
	_blockade_cases()
	if DisplayServer.get_name() == "headless":
		_full_s01()
	await _app()
	await _checkpoint_roundtrip()
	print("COMBAT_INTEGRATION checks=",checks," failures=",failures)
	if failures == 0:
		print("ARKANOID_COMBAT_INTEGRATION_OK")
	quit(0 if failures == 0 else 1)
