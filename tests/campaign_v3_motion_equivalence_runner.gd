extends SceneTree
## Compare optimized front-to-back column sweep against the generic swept
## collision for the same real high-density fixture, including stop/slow/
## blockade and a forced horizontal knockback that must use the generic path.
const Data=preload("res://scripts/world/campaign_v3_data.gd")
const Sim=preload("res://scripts/world/campaign_v3_simulation.gd")
var checks:=0
var failures:=0

func check(ok:bool, label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_MOTION_EQ_FAIL ",label)

func sink(_amount:float)->bool:
	return true

func _initialize()->void:
	run.call_deferred()

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--stress":
		check(false,"--stress path")
		finish()
		return
	var r:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	check(r.error.is_empty(),"load "+r.error)
	if not r.error.is_empty():
		finish()
		return
	var a:=Sim.new()
	var b:=Sim.new()
	b.enable_vertical_fast_path=false
	check(a.set_database(r.database) and b.set_database(r.database) and a.start(16,42,sink) and b.start(16,42,sink),"same start")
	for tick in range(150):
		if tick==15:
			a.activate_blockade(1.0);b.activate_blockade(1.0)
		if tick==30:
			var id:int=a.unit_ids()[0]
			a.stop(id,20);b.stop(id,20)
			a.slow(id,.3,30);b.slow(id,.3,30)
		if tick==100:
			var id:int=a.unit_ids()[0]
			a.knockback(id,Vector2.RIGHT,8);b.knockback(id,Vector2.RIGHT,8)
		if not a.step() or not b.step():
			check(false,"actual tick "+str(tick)+" "+a.fault+" "+b.fault)
			break
		var ids:=a.unit_ids()
		check(ids==b.unit_ids(),"population T%d"%tick)
		var equal:=true
		for id:int in ids:
			var ua:=a.unit(id)
			var ub:=b.unit(id)
			if ua.rect!=ub.rect or ua.hp!=ub.hp or ua.motion!=ub.motion or ua.stop_expiry!=ub.stop_expiry:
				equal=false
				printerr("V3_MOTION_EQ_FIRST_DIFF tick=",tick," ID=",id," A=",ua.rect," B=",ub.rect," motion=",ua.motion,"/",ub.motion)
				break
		check(equal,"all actual rectangles/HP/velocity T%d"%tick)
		if not equal:break
		check(a.metrics==b.metrics and a._projectiles==b._projectiles,"metrics/projectiles T%d"%tick)
	check(a.vertical_fast_ticks>0 and a.vertical_fast_ticks<150 and b.vertical_fast_ticks==0,"fast path and fallback both exercised")
	print("V3_MOTION_EQ fast_ticks=",a.vertical_fast_ticks," generic_ticks=",b.now_tick," cells=",a.metrics.alive_cells)
	a.clear();b.clear()
	finish()

func finish()->void:
	print("V3_MOTION_EQ checks=",checks," failures=",failures)
	if failures==0:print("ARKANOID_CAMPAIGN_V3_MOTION_EQ_OK")
	quit(int(failures>0))
