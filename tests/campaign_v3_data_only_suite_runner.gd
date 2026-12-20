extends SceneTree
## T2-T10 independent JSON integration fixtures. The Windows verifier hashes
## engine and runner source before and after fixture generation/run.
const Data = preload("res://scripts/world/campaign_v3_data.gd")
const Sim = preload("res://scripts/world/campaign_v3_simulation.gd")
var checks:=0
var failures:=0
var directory: String
var _name := ""
var _initial_failures := 0

func _initialize() -> void:
	run.call_deferred()

func sink(_amount:float) -> bool:
	return true

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_DATA_ONLY_FAIL ",_name," ",label)

func begin_test(id:String) -> void:
	_name=id
	_initial_failures=failures

func end_test() -> void:
	print("V3_DATA_ONLY ",_name," ", "PASS" if failures==_initial_failures else "FAIL")

func load_sim(id:String, seed:int=42, boss:bool=false) -> Sim:
	var result:=Data.load_file(directory.path_join(id+".json"),Data.SCHEMA_SOURCE,true)
	check(result.error.is_empty(),"load "+id+" "+result.error)
	if not result.error.is_empty():
		return null
	var sim:=Sim.new()
	check(sim.set_database(result.database) and sim.start(8,seed,sink),"start "+id)
	if boss:
		sim.now_tick=int(sim.profile.boss_at_tick)
		sim._enter_boss()
		check(sim.boss_id>0 and not sim.ended,"actual forced boss entry")
	else:
		check(sim.step(),"actual opening tick")
	return sim

func advance(sim:Sim, count:int) -> bool:
	for i in count:
		if not sim.step():
			return false
	return not sim.ended and sim.fault.is_empty()

func t2() -> void:
	var sim:=load_sim("t2")
	if sim==null:return
	var left:Array=[]
	var right:Array=[]
	for id in sim.unit_ids():
		var u=sim.unit(id)
		if u.rect.get_center().x<640:
			left.append(u)
		else:right.append(u)
	check(left.size()==8 and right.size()==8,"same 8+8 actual squad units")
	var l=left[0];var r=right[0]
	var ly:float=l.rect.position.y;var ry:float=r.rect.position.y
	check(advance(sim,60),"actual 1 second")
	check(absf(l.rect.position.y-ly)<0.001 and r.rect.position.y-ry>5,"slow hold vs fast march")
	check(l.squad_mult==.6 and r.squad_mult==1.4,"distinct JSON speeds on unit")
	check(sim.metrics.geometry_violations==0,"geometry")
	print("V3_T2 delta_left=",l.rect.position.y-ly," delta_right=",r.rect.position.y-ry)
	sim.clear()

func heal_trial(id:String) -> float:
	var sim:=load_sim(id)
	if sim==null:return -999
	var healer= null
	var target= null
	for key in sim.unit_ids():
		var u=sim.unit(key)
		if u.resolved.enemy_id=="fixture_raider" and u.center().x>640:healer=u
		if u.resolved.enemy_id=="25" and u.center().x>640:target=u
	check(healer!=null and target!=null,"actual caster/target")
	if healer==null or target==null:return -999
	sim.hit(target.instance_id,5,"physical",false)
	var old:float=target.hp
	check(advance(sim,220),"heal interval")
	var healed:float=target.hp-old
	sim.hit(healer.instance_id,10000,"physical",false)
	sim.hit(target.instance_id,5,"physical",false)
	old=target.hp
	check(advance(sim,220),"caster dead interval")
	check(is_equal_approx(target.hp,old),"dead source does not heal")
	sim.clear()
	return healed

func t3() -> void:
	var close:=heal_trial("t3_close")
	var short:=heal_trial("t3_short")
	check(close>0 and is_zero_approx(short),"radius-only actual heal difference")
	print("V3_T3 near_heal=",close," short_heal=",short)

func t4() -> void:
	var sim:=load_sim("t4")
	if sim==null:return
	var mb= null
	for id in sim.unit_ids():
		if sim.unit(id).resolved.role=="miniboss":mb=sim.unit(id)
	check(mb!=null,"actual new miniboss variant")
	if mb==null:return
	check(mb.hp==500 and mb.size==64 and sim.boss_id==0,"MB stats and normal phase")
	var old_tick:=sim.now_tick
	check(advance(sim,60) and sim.now_tick==old_tick+60,"normal timer advances")
	check(mb.charge_start>=0 and not mb.dash.is_empty(),"new MB actual tactical dash")
	check(sim.hit(mb.instance_id,10000,"physical",false),"kill miniboss")
	check(advance(sim,1) and sim.boss_id==0 and not sim.ended,"MB death never wins")
	check(sim.drain_deaths().size()==1,"single MB death")
	sim.clear()

func t5() -> void:
	var sim:=load_sim("t5",42,true)
	if sim==null:return
	var body=sim.unit(sim.boss_id)
	for i in range(1500):
		if sim._telegraphs.has(sim.boss_id):break
		if not sim.step():break
	check(sim._telegraphs.has(sim.boss_id),"body has committed base windup")
	if not sim._telegraphs.has(sim.boss_id):return
	var volley: Dictionary=sim._telegraphs[sim.boss_id].duplicate(true)
	check(volley.volleys[0].shots.size()==2,"base two shots")
	sim.hit(sim.boss_id,body.hp*.26,"physical",false)
	check(sim.boss_status().phase_id=="fixture_mid","threshold crosses once")
	check(sim._telegraphs.has(sim.boss_id) and sim._telegraphs[sim.boss_id]==volley,"committed reservation retained")
	check(advance(sim,1),"phase entry command")
	check(is_equal_approx(body.modifier("attack_period_mult"),.7),"new phase action applied")
	var events_before:int=sim.metrics.events
	sim.hit(sim.boss_id,1.0,"physical",false)
	check(advance(sim,1) and sim.boss_status().phase_id=="fixture_mid" and sim.metrics.events==events_before,"not repeated threshold")
	var old_count:int=body.attack.attack_count()
	for i in range(300):
		if body.attack.attack_count()>old_count:break
		if not sim.step():break
	check(body.attack.attack_count()>old_count,"actual committed base attack fired")
	# Old reservation discharged, new attack has a different angle/shot count.
	for i in range(600):
		if sim._telegraphs.has(sim.boss_id):break
		if not sim.step():break
	check(sim._telegraphs.has(sim.boss_id) and sim._telegraphs[sim.boss_id].attack_id=="fixture_mid_shot","new phase reservation")
	if sim._telegraphs.has(sim.boss_id):
		check(sim._telegraphs[sim.boss_id].volleys[0].shots.size()==1,"new single shot")
	sim.clear()

func kill_adds(sim:Sim)->int:
	var count:=0
	for id in sim.unit_ids():
		if sim.unit(id).resolved.role=="reinforcement":
			sim.hit(id,100000,"physical",false)
			count+=1
	for death:Dictionary in sim.drain_deaths():
		check(not death.eligible and death.coin==0,"boss reinforcement no reward")
	return count

func count_adds(sim:Sim)->int:
	var count:=0
	for id in sim.unit_ids():
		if sim.unit(id).resolved.role=="reinforcement":count+=1
	return count

func t6()->void:
	var sim:=load_sim("t6",42,true)
	if sim==null:return
	check(count_adds(sim)==16,"actual initial 16")
	check(kill_adds(sim)==16,"remove first adds")
	check(advance(sim,120) and count_adds(sim)==0,"no early repeat")
	check(advance(sim,1) and count_adds(sim)==16,"actual 2s regular repeat")
	check(kill_adds(sim)==16,"remove second adds")
	sim.hit(sim.boss_id,600,"physical",false)
	check(sim.boss_status().phase_id=="rage","actual rage")
	check(advance(sim,120) and count_adds(sim)==12,"actual 4s alternate 12")
	var exp:int=sim.metrics.expired
	check(advance(sim,155),"next repeat cap/TTL window")
	check(count_adds(sim)<=20 and sim.metrics.expired>exp,"cap blocks and expires without burst")
	print("V3_T6 adds=",count_adds(sim)," expired=",sim.metrics.expired)
	sim.clear()

func t7()->void:
	var sim:=load_sim("t7",42,true)
	if sim==null:return
	var body=sim.unit(sim.boss_id)
	var guards:=sim._guards.duplicate()
	check(guards.size()==2 and advance(sim,12),"initial guards and buff")
	check(is_equal_approx(body.modifier("incoming_damage_mult"),.8),"link effect active")
	sim.hit(guards[0],10000,"physical",false)
	check(advance(sim,20) and sim._links.guard_pair.active,"one guard retains any_alive link")
	check(is_equal_approx(body.modifier("incoming_damage_mult"),.8),"buff retained")
	sim.hit(guards[1],10000,"physical",false)
	check(advance(sim,20) and not sim._links.guard_pair.active,"second death breaks link")
	check(is_equal_approx(body.modifier("incoming_damage_mult"),1.0),"link effect expires independent of boss phase")
	check(sim.boss_status().phase_id=="base","same boss phase")
	sim.clear()

func timeline_trial(seed:int)->Dictionary:
	var sim:=load_sim("t8",seed)
	if sim==null:return {}
	check(advance(sim,250),"full repeat+TTL ticks")
	var report:={"trace":sim._pending_trace.duplicate(true),"requested":sim.metrics.requested,
		"expired":sim.metrics.expired,"pending":sim.pending_count(),"peak_pending":sim.metrics.peak_pending}
	check(sim.metrics.expired>0 and sim.pending_count()==0,"pending TTL bounded")
	sim.clear()
	return report

func t8()->void:
	var a:=timeline_trial(42)
	var b:=timeline_trial(42)
	check(not a.is_empty() and a==b,"same seed actual admission and expiration replay")
	if not a.is_empty():
		var chosen:={}
		for line:Dictionary in a.trace:
			if line.event=="fixture_weighted":chosen[line.encounter]=true
		check(chosen.size()==2,"weighted candidates both physically requested")
		print("V3_T8 requested=",a.requested," expired=",a.expired," peak_pending=",a.peak_pending)

func t9()->void:
	var sim:=load_sim("t9")
	if sim==null:return
	var patch:Array=[]
	var normal:Array=[]
	for id in sim.unit_ids():
		var u=sim.unit(id)
		if u.resolved.variant_id=="fixture_patch":patch.append(u)
		elif u.resolved.enemy_id=="2":normal.append(u)
	check(patch.size()==4 and normal.size()==10,"patched and original same enemy coexist")
	if patch.size()<2 or normal.is_empty():return
	check(patch[0].hp==77 and patch[0].stats.individual_speed==29 and patch[0].resolved.ability_ids==["heal_nearby"],"resolved patch and ability replacement")
	check(normal[0].hp==19 and normal[0].resolved.ability_ids.is_empty(),"original definition unchanged")
	sim.hit(patch[0].instance_id,7,"physical",false)
	check(patch[0].hp==70 and patch[1].hp==77 and normal[0].hp==19,"independent runtime HP")
	var target=null
	for id in sim.unit_ids():
		var u=sim.unit(id)
		if u.resolved.enemy_id=="25" and u.center().x<640:
			target=u
	check(target!=null,"patched support target")
	if target!=null:
		sim.hit(target.instance_id,5,"physical",false)
		var hp_before:float=target.hp
		check(advance(sim,220) and target.hp>hp_before,"replacement ability actually heals")
	sim.clear()

func t10()->void:
	for id:String in ["t10_op","t10_ref","t10_range","t10_role","t10_unlock","t10_cycle"]:
		var result:=Data.load_file(directory.path_join(id+".json"),Data.SCHEMA_SOURCE,true)
		check(not result.error.is_empty() and result.error.begins_with("/"),"reject "+id+" JSON pointer: "+result.error)
		print("V3_T10 ",id," ",result.error)

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--suite":
		check(false,"--suite directory")
		finish()
		return
	directory=args[1]
	var tests:=[t2,t3,t4,t5,t6,t7,t8,t9,t10]
	for i in tests.size():
		begin_test("T"+str(i+2))
		tests[i].call()
		end_test()
	finish()

func finish()->void:
	print("V3_DATA_ONLY_SUITE checks=",checks," failures=",failures)
	if failures==0:print("ARKANOID_CAMPAIGN_V3_T2_T10_FIXTURE_OK")
	quit(int(failures>0))
