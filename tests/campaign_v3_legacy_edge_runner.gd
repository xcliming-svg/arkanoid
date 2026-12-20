extends SceneTree
## Focused migrated-data regression checks, NOT the full D1-D7 acceptance.
const Sim = preload("res://scripts/world/campaign_v3_simulation.gd")
const Data = preload("res://scripts/world/campaign_v3_data.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_LEGACY_EDGE_FAIL ",label)
func sink(_amount:float)->bool:
	return true
func _initialize()->void:
	run.call_deferred()
func _boss(db:RefCounted,stage:int)->Sim:
	var sim:=Sim.new()
	check(sim.set_database(db) and sim.start(stage,1234,sink),"start "+str(stage))
	sim.now_tick=int(sim.profile.boss_at_tick)
	sim._enter_boss()
	check(not sim.ended and sim.boss_id>0,"boss entry "+str(stage))
	return sim
func _pair(sim:Sim)->Array:
	return sim.unit_ids().filter(func(id:int)->bool:return id!=sim.boss_id and sim._vunit(id).required_relative)
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--migrated":
		check(false,"migrated path")
		quit(1)
		return
	var loaded:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	check(loaded.error.is_empty(),"load "+loaded.error)
	if not loaded.error.is_empty():
		quit(1)
		return
	var db:RefCounted=loaded.database
	var sim:=_boss(db,5)
	var body:=sim._vunit(sim.boss_id)
	check(sim.hit(sim.boss_id,float(body.hp)*0.51,"physical",false),"D1 cross both")
	check(sim.phase_machine.id()=="late","D1 phase")
	for i in range(4):
		check(sim.step(),"D1 step")
	var pair:=_pair(sim)
	check(pair.size()==2 and sim._special_pending.size()==1,"D1 first pair admitted, second waits")
	if pair.size()==2:
		check(sim._vunit(pair[0]).entered_tick==sim._vunit(pair[1]).entered_tick,"D1 atomic first")
		for id:int in pair:
			check(sim.hit(id,1000000,"physical",false),"D1 remove first pair")
		check(sim.step(),"D1 retry")
		var second:=_pair(sim)
		check(second.size()==2 and sim._special_pending.is_empty(),"D1 second pair admitted")
		if second.size()==2:
			check(sim._vunit(second[0]).entered_tick==sim._vunit(second[1]).entered_tick and second[0]>pair[1],"D1 atomic second")
		var deaths:=sim.drain_deaths()
		check(deaths.size()==2 and deaths.all(func(d:Dictionary)->bool:return not d.eligible and d.coin==0),"D1 zero reward")
	check(sim.metrics.geometry_violations==0,"D1 geometry")
	sim.clear()
	sim=_boss(db,5)
	body=sim._vunit(sim.boss_id)
	check(sim.hit(sim.boss_id,float(body.hp)*0.51,"physical",false),"D1 pending case cross")
	for i in range(4):
		sim.step()
	check(sim._special_pending.size()==1,"D1 pending before death")
	check(sim.hit(sim.boss_id,1000000,"physical",false) and sim.step(),"D1 body death")
	check(sim.ended and sim.outcome=="boss_defeated" and sim._special_pending.is_empty(),"D1 cancel on victory")
	check(sim.drain_deaths().filter(func(d:Dictionary)->bool:return d.eligible).size()==1,"D6 single eligible body")
	sim.clear()
	sim=_boss(db,10)
	body=sim._vunit(sim.boss_id)
	check(sim._guards.size()==2,"D2 guard pair")
	for i in range(4):
		sim.step()
	check(body.modifier("attack_damage_mult")>1.0,"D2 pair buff")
	if sim._guards.size()==2:
		var guards:=sim._guards.duplicate()
		check(sim.stop(guards[0],60),"D2 stop guard")
		sim.step()
		check(is_equal_approx(body.modifier("attack_damage_mult"),1.0),"D2 stop clears support")
		for i in range(65):
			sim.step()
		check(body.modifier("attack_damage_mult")>1.0,"D2 resumed support")
		check(sim.hit(sim.boss_id,float(body.hp)*0.51,"physical",false),"D2 late phase")
		check(sim.hit(guards[0],1000000,"physical",false) and sim.step(),"D2 first death")
		check(not body.stopped(sim.now_tick),"D2 no stun first death")
		check(sim.hit(guards[1],1000000,"physical",false) and sim.step(),"D2 last death")
		check(body.stopped(sim.now_tick),"D2 last death stun")
	sim.clear()
	sim=_boss(db,11)
	body=sim._vunit(sim.boss_id)
	check(sim.hit(sim.boss_id,float(body.hp)*0.51,"physical",false),"D2 S11 late")
	var max_offset:=0.0
	var observed_barrier:=false
	for i in range(2400):
		if not sim.step():
			break
		if sim._guards.size()==2:
			var g:=sim._vunit(sim._guards[0])
			max_offset=maxf(max_offset,absf(g.center().x-body.center().x))
		if body.effects.barrier_total()>0.0:
			observed_barrier=true
			break
	check(max_offset>150.0,"D2 S11 actual outward move")
	check(observed_barrier,"D2 S11 paired return barrier")
	print("V3_S11 max_offset=",max_offset," barrier=",body.effects.barrier_total()," fault=",sim.fault)
	sim.clear()
	sim=_boss(db,6)
	body=sim._vunit(sim.boss_id)
	var split_id:=""
	for id:String in db.root().projectiles:
		if db.definition("projectiles",id).split!=null:
			split_id=id
			break
	check(not split_id.is_empty(),"D5 split definition")
	if not split_id.is_empty():
		check(sim._projectile_capacity(split_id)==3,"D5 parent+2 children")
		var projectile:=sim._make_projectile({"source_id":sim.boss_id,"origin":body.center(),"angle_deg":0.0,"projectile_id":split_id,"on_hit_effect_ids":[]},1.0)
		sim._projectiles.append(projectile)
		check(sim._projectile_cost()==3,"D5 reservation")
		for i in range(500):
			if sim._projectiles.size()!=1:
				break
			sim._advance_projectiles([])
		check(sim._projectiles.size()==2 and sim._projectile_cost()==2,"D5 split returns parent, children stay")
		for i in range(500):
			if sim._projectiles.is_empty():
				break
			sim._advance_projectiles([])
		check(sim._projectiles.is_empty() and sim._projectile_cost()==0,"D5 children release")
	sim.clear()
	sim=Sim.new()
	check(sim.set_database(db) and sim.start(13,1234,sink),"D3 stage")
	var elite: Dictionary=db.resolve_unit(13,"37","elite","normal")
	check(not elite.is_empty(),"D3 elite resolve")
	if not elite.is_empty():
		var place:=sim._special_placement(elite,Vector2(64,64))
		check(sim._spawn_batch([place]),"D3 actual spawn")
		var e:=sim._vunit(sim.unit_ids()[0])
		for i in range(2):
			check(sim.hit(e.instance_id,1.0,"physical",false),"D3 first two")
		check(is_equal_approx(e.modifier("incoming_damage_mult"),1.0),"D3 no exposure two hits")
		check(sim.hit(e.instance_id,1.0,"physical",false),"D3 third")
		check(is_equal_approx(e.modifier("incoming_damage_mult"),1.3),"D3 exposure immediate")
		for i in range(5):
			check(sim.hit(e.instance_id,1.0,"physical",false),"D3 exposed hits not counted")
		for i in range(121):
			sim.step()
		check(is_equal_approx(e.modifier("incoming_damage_mult"),1.0),"D3 expiration")
		for i in range(2):
			check(sim.hit(e.instance_id,1.0,"physical",false),"D3 new two hits")
		check(is_equal_approx(e.modifier("incoming_damage_mult"),1.0),"D3 old hits ignored")
		check(sim.hit(e.instance_id,1.0,"physical",false),"D3 new third")
		check(is_equal_approx(e.modifier("incoming_damage_mult"),1.3),"D3 new window")
	sim.clear()
	print("V3_LEGACY_EDGE checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_V3_LEGACY_EDGE_OK")
	quit(int(failures>0))
