extends SceneTree
const World = preload("res://scripts/world/combat_world.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const Data = preload("res://scripts/world/campaign_v3_data.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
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
