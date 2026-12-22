extends SceneTree
const World = preload("res://scripts/world/combat_world.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const Data = preload("res://scripts/world/campaign_v3_data.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if "--ball-smoke" in OS.get_cmdline_user_args():
		_ball_smoke()
		return
	if "--pacing-smoke" in OS.get_cmdline_user_args():
		_pacing_smoke()
		return
	if "--swarm-smoke" in OS.get_cmdline_user_args():
		_swarm_smoke()
		return
	for path: String in OS.get_cmdline_user_args():
		if path == "--full":
			continue
		var loaded := Data.load_file(path,Data.SCHEMA_SOURCE,true)
		if not loaded.error.is_empty():
			printerr("EARLY_FAIL ",loaded.error)
			quit(1)
			return
		for stage in range(1,5):
			if not _case(loaded.database,stage,path):
				quit(1)
				return
	print("EARLY_DENSITY_OK")
	quit(0)

## Short actual campaign opening: verify two unupgraded basic launches per stage.
func _ball_smoke() -> void:
	var loaded := Data.load_file(Data.GAMEPLAY_SOURCE,Data.SCHEMA_SOURCE,true)
	if not loaded.error.is_empty():
		printerr("BALL_FAIL ",loaded.error)
		quit(1)
		return
	var selection: Variant = JSON.parse_string(FileAccess.get_file_as_string(Data.ACTIVE_CAMPAIGN))
	var rules := Data.load_stage_combat(selection,loaded.database)
	if not rules.error.is_empty():
		printerr("BALL_FAIL ",rules.error)
		quit(1)
		return
	var ok := true
	for stage in range(1,5):
		var model := Model.new()
		var world := World.new()
		model.activate("battle")
		var sink := func(amount: float) -> bool:
			var result := model.apply_castle_damage(amount)
			return bool(result.ok) and float(model.snapshot().hp)>0
		if not world.start_v3(stage,1234,sink,loaded.database,rules.stages[stage]):
			printerr("BALL_FAIL start ",stage)
			ok = false
			continue
		model.set_world_adapter(world.player.accept)
		var launch_ticks: Array[int] = []
		var last_id: int = world.player._next_id
		var first_ok := false
		for tick in range(210):
			if world.advance_battle(model)!="running":
				break
			if world.player._next_id>last_id:
				launch_ticks.append(world.sim.now_tick)
				if launch_ticks.size()==1 and not world.player.balls.is_empty():
					var ball: Dictionary = world.player.balls[0]
					first_ok = is_equal_approx(float(ball.radius),7.0) and is_equal_approx(float(ball.damage),10.0) and is_equal_approx(Vector2(ball.velocity).length(),330.0) and int(ball.pierce)==0 and int(ball.expires)-world.sim.now_tick in [319,320] and world.player._next_id==last_id+1
				last_id = world.player._next_id
		var stage_ok := first_ok and launch_ticks.size()==2
		if stage_ok:
			stage_ok = launch_ticks[0] in [101,102,103] and launch_ticks[1]-launch_ticks[0] in [101,102,103]
		print("BALL_STAGE ",stage," launches=",launch_ticks," stats=",first_ok," pass=",stage_ok)
		ok = ok and stage_ok
		model.set_world_adapter(Callable())
		world.clear()
	if ok:
		print("ARKANOID_BALL_SMOKE_OK")
	quit(0 if ok else 1)

## Targeted ST01-ST04 opening, final approach and boss support smoke.
## Boss entry is invoked explicitly after the normal sample; this is not a
## full-stage balance or boss-duration playtest.
func _pacing_smoke() -> void:
	var loaded := Data.load_file(Data.GAMEPLAY_SOURCE,Data.SCHEMA_SOURCE,true)
	if not loaded.error.is_empty():
		printerr("PACING_FAIL ",loaded.error)
		quit(1)
		return
	var selection: Variant = JSON.parse_string(FileAccess.get_file_as_string(Data.ACTIVE_CAMPAIGN))
	var rules := Data.load_stage_combat(selection,loaded.database)
	if not rules.error.is_empty():
		printerr("PACING_FAIL ",rules.error)
		quit(1)
		return
	var expected_open := [6,8,10,10]
	var expected_hp := [600,900,1300,1800]
	var ok := true
	for stage in range(1,5):
		var world := World.new()
		# A non-ending wall sink isolates movement and timed admissions.
		if not world.start_v3(stage,1234,func(_amount:float)->bool:return true,loaded.database,rules.stages[stage]):
			printerr("PACING_FAIL start ",stage)
			ok = false
			continue
		var sim = world.sim
		sim.step()
		var opening: int = sim.active_count()
		var center_open := true
		for id: int in sim.unit_ids():
			var center_x: float = sim.unit(id).center().x
			center_open = center_open and absf(center_x-float(sim.profile.field_width)*0.5)<180.0
		var spread_seen := false
		var overlap_seen := false
		var front_seen := false
		for tick in range(60*(130 if stage==1 else 55)):
			if not sim.step():
				break
			if tick%60!=0:
				continue
			var front: float = sim.call("_front_limit")
			var nearest := 0
			var rear := 0
			for id: int in sim.unit_ids():
				var u = sim.unit(id)
				if not u.free_movement:
					continue
				var gap: float = front-u.rect.end.y
				if gap<5.0:
					nearest += 1
				elif gap<90.0:
					rear += 1
				if not overlap_seen:
					for other_id: int in sim.call("query_enemy_ids",u.rect):
						if other_id>id and sim.unit(other_id).free_movement and u.rect.intersects(sim.unit(other_id).rect):
							overlap_seen = true
			front_seen = front_seen or nearest>0
			spread_seen = spread_seen or (nearest>0 and rear>0)
		var normal_fault: String = sim.fault
		var actions: Dictionary = sim.metrics.learn_action_seen.duplicate(true)
		var learned_first := true
		if stage==1:
			learned_first = actions.has("1") and actions.has("2") and actions.has("3") and int(actions["1"].tick)<48*60 and int(actions["2"].tick)<92*60 and int(actions["3"].tick)<132*60
		# Exercise actual boss entry and its support events without running
		# the remaining normal minutes, which are not part of this smoke.
		sim.now_tick = int(sim.profile.boss_at_tick)
		sim.call("_enter_boss")
		var body_hp: int = 0
		if sim.boss_id!=0:
			body_hp = int(sim.unit(sim.boss_id).stats.max_hp)
		var captain_seen := false
		for tick in range(60*43):
			if not sim.step():
				break
			if tick%30==0:
				for id: int in sim.unit_ids():
					if sim.unit(id).resolved.variant_id=="boss_elite":
						captain_seen = true
		var support: int = sim.metrics.boss_reinforcements
		var passed: bool = opening==expected_open[stage-1] and center_open and learned_first and body_hp==expected_hp[stage-1] and captain_seen and support>opening and normal_fault.is_empty() and sim.fault.is_empty()
		print("PACING_STAGE ",stage," opening=",opening," centered=",center_open," learn_actions=",actions," front=",front_seen," rows=",spread_seen," overlap=",overlap_seen," boss_hp=",body_hp," support=",support," captain=",captain_seen," fault=",normal_fault,"/",sim.fault)
		ok = passed and ok
		world.clear()
	print("ARKANOID_PACING_SMOKE_OK" if ok else "ARKANOID_PACING_SMOKE_FAIL")
	quit(0 if ok else 1)

## Short active-campaign smoke; no aim updates, purchases, artificial
## kills, clock skips, guide runs or performance measurements.
func _swarm_smoke() -> void:
	var loaded := Data.load_file(Data.GAMEPLAY_SOURCE,Data.SCHEMA_SOURCE,true)
	if not loaded.error.is_empty():
		printerr("SWARM_FAIL ",loaded.error)
		quit(1)
		return
	var selection: Variant = JSON.parse_string(FileAccess.get_file_as_string(Data.ACTIVE_CAMPAIGN))
	var rules := Data.load_stage_combat(selection,loaded.database)
	if not rules.error.is_empty():
		printerr("SWARM_FAIL ",rules.error)
		quit(1)
		return
	var ok := true
	var only_stage := 0
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--swarm-stage="):
			only_stage = int(arg.trim_prefix("--swarm-stage="))
			if only_stage<1 or only_stage>4:
				printerr("SWARM_FAIL invalid stage selector")
				quit(1)
				return
	for stage in range(1,5):
		if only_stage!=0 and only_stage!=stage:
			continue
		var model := Model.new()
		var world := World.new()
		model.activate("battle")
		var counts := {"wall":0}
		var sink := func(amount: float) -> bool:
			var result := model.apply_castle_damage(amount)
			world.sim.fx_wall_result = result
			counts.wall += 1
			return bool(result.ok) and float(model.snapshot().hp)>0
		if not world.start_v3(stage,1234,sink,loaded.database,rules.stages.get(stage,{})):
			printerr("SWARM_FAIL start ",stage)
			ok = false
			continue
		model.set_world_adapter(world.player.accept)
		world.enable_fx()
		var first_ball := false
		var overlap := false
		var cross_group := false
		var overtake := false
		var pair_order := {}
		var varied := false
		var debris := false
		var status := "running"
		for tick in range(6600 if stage==1 else 4500):
			status = world.advance_battle(model)
			if not first_ball and not world.player.balls.is_empty():
				var ball: Dictionary = world.player.balls[0]
				first_ball = is_equal_approx(float(ball.radius),7.0) and is_equal_approx(float(ball.damage),10.0) and is_equal_approx(Vector2(ball.velocity).length(),330.0) and int(ball.pierce)==0 and not ball.has("returns") and world.player._next_id==2 and int(ball.expires)-world.sim.now_tick in [319,320] and world.sim.now_tick in [101,102,103]
			if not world.fx.corpses.is_empty():
				var corpse: Dictionary = world.fx.corpses[-1]
				debris = debris or (corpse.pieces.size()>=76 and int(corpse.end-corpse.start)>=720)
			if tick%30==0 and (not cross_group or not overtake):
				var speeds := {}
				for id: int in world.sim.unit_ids():
					var unit = world.sim.unit(id)
					if not unit.free_movement:
						continue
					speeds[roundi(unit.swarm_speed()*10)]=true
					for other_id: int in world.sim.call("query_enemy_ids",unit.rect.grow(16)):
						var other = world.sim.unit(other_id)
						if other_id<=id or not other.free_movement:
							continue
						if unit.rect.intersects(other.rect):
							overlap = true
							cross_group = cross_group or unit.squad_key!=other.squad_key
						if not overtake and absf(unit.swarm_speed()-other.swarm_speed())>0.25:
							var dy := float(unit.center().y-other.center().y)
							if absf(dy)>1.0:
								var pair := Vector2i(id,other_id)
								var order := signf(dy)
								overtake = pair_order.has(pair) and pair_order[pair]!=order
								pair_order[pair] = order
				varied = varied or speeds.size()>1
			if status!="running":
				break
		var passed: bool = world.sim.profile.movement_mode=="swarm" and first_ball and overlap and varied and debris and status=="defeat" and counts.wall>0
		print("SWARM_STAGE ",stage," mode=",world.sim.profile.movement_mode," ball=",first_ball," overlap=",overlap," group_overlap=",cross_group," overtake=",overtake," speeds=",varied," debris=",debris," idle=",status," hp=",model.snapshot().hp," wall_hits=",counts.wall," tick=",world.sim.now_tick," fault=",world.fault,"/",world.sim.fault)
		ok = passed and ok
		model.set_world_adapter(Callable())
		world.clear()
	print("ARKANOID_SWARM_SMOKE_OK" if ok else "ARKANOID_SWARM_SMOKE_FAIL")
	quit(0 if ok else 1)

func _case(db: RefCounted, stage: int, path: String) -> bool:
	var model := Model.new()
	var world := World.new()
	model.activate("battle")
	var counts := {"spawn":0,"hit":0,"death":0,"knock":0,"intercept":0,"wall":0,"enemy_launch":0}
	var sink := func(amount: float) -> bool:
		var result := model.apply_castle_damage(amount)
		world.sim.fx_wall_result = result
		counts.wall += 1
		return bool(result.ok) and float(model.snapshot().hp)>0.0
	if not world.start_v3(stage,1234,sink,db):
		printerr("EARLY_FAIL start ",stage," ",world.sim.fault)
		return false
	model.set_world_adapter(world.player.accept)
	world.enable_fx()
	world.sim.fx_sink = func(kind: String, data: Dictionary) -> void:
		world.fx.event(kind,data)
		if kind in ["spawn","hit","death","knock","intercept"]:
			if kind!="hit" or float(data.get("hp_loss",0))+float(data.get("absorbed",0))>0:
				counts[kind] += 1
		if kind=="launch" and not data.has("element"):
			counts.enemy_launch += 1
	var sum := [0,0,0,0]
	var peak := [0,0,0,0]
	var ticks := 0
	var limit := int(world.sim.profile.boss_at_tick)+60*120+90 if "--full" in OS.get_cmdline_user_args() else 3600
	var quiet := 0
	var first := 0
	var half := 0
	var purchases := 0
	var status := "running"
	var start := Time.get_ticks_usec()
	# Same coarse left/right aiming and earned-only purchase policy for both data sets.
	while status=="running" and ticks<limit:
		if ticks%30==0:
			world.player.set_aim(Vector2(512.0+340.0*sin(float(ticks)*TAU/840.0),40.0))
		var old_hits: int = counts.hit
		var old_launch := world.player._next_id
		status = world.advance_battle(model)
		ticks += 1
		if counts.hit==old_hits and world.player._next_id==old_launch:
			quiet += 1
		var sample := [world.sim.active_count(),world.player.balls.size(),world.sim.projectile_count(),world.fx.corpses.size()]
		for i in range(4):
			sum[i] += sample[i]
			peak[i] = maxi(peak[i],sample[i])
		if ticks==1800:
			half = world.player._next_id-1
		if ticks==600:
			first = world.player._next_id-1
		if status=="running" and ticks%60==0:
			model.activate("skill_tree")
			for id in ["attack","rate","life","count","speed","coin","def","repair","aux","auxexpand"]:
				if model.buy_rank(id,int(model.snapshot().revision)).ok:
					purchases += 1
			model.activate("battle")
		if ticks==3600 or (status!="running" and ticks<3600):
			print("EARLY_60 ",JSON.stringify({"stage":stage,"seconds":float(ticks)/60.0,"status":status,"avg_enemy_ball_shot_corpse":[float(sum[0])/ticks,float(sum[1])/ticks,float(sum[2])/ticks,float(sum[3])/ticks],"peak_enemy_ball_shot_corpse":peak,"events":counts,"launches":world.player._next_id-1,"quiet_ratio":float(quiet)/ticks,"drops":world.drops.accounting(),"purchases":purchases,"ranks":model.snapshot().ranks,"launch_first30s":half,"hp":model.snapshot().hp,"ms_per_tick":float(Time.get_ticks_usec()-start)/1000.0/ticks}))
	var elapsed := float(ticks)/60.0
	var launched := world.player._next_id-1
	var row := {"data":path,"stage":stage,"seconds":elapsed,"status":status,"boss_entry_tick":world.sim.metrics.get("boss_entry_tick",-1),"boss_death_tick":world.sim.metrics.get("boss_death_tick",-1),"fault":world.fault,"sim_fault":world.sim.fault,"avg_enemy_ball_shot_corpse":[float(sum[0])/ticks,float(sum[1])/ticks,float(sum[2])/ticks,float(sum[3])/ticks],"peak_enemy_ball_shot_corpse":peak,"launches":launched,"events":counts,"launch_per_s":float(launched)/elapsed,"hit_per_s":float(counts.hit)/elapsed,"kill_per_s":float(counts.death)/elapsed,"hit_per_ball":float(counts.hit)/maxi(1,launched),"kill_per_ball":float(counts.death)/maxi(1,launched),"kill_spawn_ratio":float(counts.death)/maxi(1,int(counts.spawn)),"quiet_ratio":float(quiet)/ticks,"drops":world.drops.accounting(),"purchases":purchases,"ranks":model.snapshot().ranks,"launch_first10s":first,"launch_first30s":half,"launch_second30s":launched-half,"ms_per_tick":float(Time.get_ticks_usec()-start)/1000.0/ticks,"hp":model.snapshot().hp}
	print("EARLY_ROW ",JSON.stringify(row))
	model.set_world_adapter(Callable())
	world.clear()
	return status!="error"
