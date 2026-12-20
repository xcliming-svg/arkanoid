extends SceneTree
## Actual natural melee windup admission on the candidate data and lifecycle.
const Data=preload("res://scripts/world/campaign_v3_data.gd")
const Sim=preload("res://scripts/world/campaign_v3_simulation.gd")
var checks:=0
var failures:=0
var damage:=0.0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_MELEE_LANE_FAIL ",label)

func sink(amount:float)->bool:
	damage+=amount
	return true

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--candidate":
		quit(1)
		return
	var r:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	check(r.error.is_empty(),"candidate schema "+r.error)
	if not r.error.is_empty():
		quit(1)
		return
	var sim:=Sim.new()
	check(sim.set_database(r.database) and sim.start(1,42,sink),"candidate world")
	var rule:Dictionary=sim.arena.get("melee_windup_limit",{})
	check(rule.get("lane_px",0)==96 and rule.get("max_windups",0)==1 and rule.size()==2,"explicit 96px and one windup")
	var stopped_once:=false
	var killed_once:=false
	var state_ok:=true
	var normal_ticks:=int(sim.profile.boss_at_tick)-1
	for tick in range(normal_ticks):
		if not sim.step():
			check(false,"actual tick "+sim.fault)
			break
		var lanes:Dictionary={}
		for id:int in sim._melee_lane_by_id:
			var u=sim.unit(id)
			var lane:int=sim._melee_lane_by_id[id]
			state_ok=state_ok and u!=null and u.attack.is_pending() and not lanes.has(lane) and id!=sim.boss_id
			lanes[lane]=1
		state_ok=state_ok and lanes==sim._melee_lane_counts
		if sim.metrics.melee_lane_waits>0 and not sim._melee_lane_by_id.is_empty():
			var id:int=sim._melee_lane_by_id.keys()[0]
			if not stopped_once:
				check(sim.stop(id,120) and not sim._melee_lane_by_id.has(id),"stop releases pending slot")
				stopped_once=true
			elif not killed_once:
				check(sim.hit(id,100000.0,"physical",false) and sim.unit(id)==null and not sim._melee_lane_by_id.has(id),"death releases pending slot")
				killed_once=true
	check(state_ok,"all actual windup lane occupancy and source IDs consistent")
	check(stopped_once and killed_once,"both lifecycle cases executed")
	check(int(sim.metrics.peak_melee_lane_windups)==1 and int(sim.metrics.melee_lane_waits)>0,"blocked actual requests, concurrent peak one")
	check(damage>0 and sim.metrics.geometry_violations==0 and sim.now_tick==normal_ticks,"actual wall attack and unchanged geometry/time")
	print("V3_MELEE_LANE ticks=",sim.now_tick," waits=",sim.metrics.melee_lane_waits," damage=",damage," peak=",sim.metrics.peak_melee_lane_windups)
	check(sim.step() and sim.now_tick==int(sim.profile.boss_at_tick),"natural boss boundary, no clock jump")
	check(sim.boss_id>0 and sim._melee_lane_by_id.is_empty() and sim._melee_lane_counts.is_empty(),"boss transition releases normal reservations")
	sim.clear()
	check(sim._melee_lane_by_id.is_empty() and sim._melee_lane_counts.is_empty(),"clear releases all")
	print("V3_MELEE_LANE checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_V3_MELEE_LANE_OK")
	quit(int(failures>0))
