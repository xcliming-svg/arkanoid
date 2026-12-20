extends SceneTree
## Guide-only departure contract; not a UI/replay acceptance test.
const Data=preload("res://scripts/world/campaign_v3_data.gd")
const Sim=preload("res://scripts/world/campaign_v3_simulation.gd")
var failures:=0
var checks:=0
var wall_damage:=0.0
func _initialize()->void:
	run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_GUIDE_WALL_FAIL ",label)
func sink(amount:float)->bool:
	wall_damage+=amount
	return true
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--candidate":
		quit(1)
		return
	var r:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	check(r.error.is_empty(),"load "+r.error)
	if not r.error.is_empty():
		quit(1)
		return
	var sim:=Sim.new()
	check(sim.set_database(r.database) and sim.start(1,1234,sink),"start")
	sim.exit_after_wall_attack=true
	for i in range(int(sim.profile.boss_at_tick)-1):
		if not sim.step() or sim.wall_exits>=1:
			break
	check(sim.wall_exits>0,"first actual wall departure")
	check(wall_damage>0.0,"actual wall damage")
	check(sim.drain_deaths().is_empty() and sim.metrics.kills==0,"no reward/death")
	check(sim.metrics.geometry_violations==0 and sim.fault.is_empty(),"geometry")
	check(not sim.ended and sim.boss_id==0,"still normal")
	print("V3_GUIDE_WALL exits=",sim.wall_exits," ticks=",sim.now_tick," damage=",wall_damage)
	sim.clear()
	print("V3_GUIDE_WALL checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_V3_GUIDE_WALL_OK")
	quit(int(failures>0))
