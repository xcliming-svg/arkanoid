extends SceneTree
## Fixed-clock independent movement paths, then normal-world entry and
## collision checks for F01, F02 and F08 using candidate JSON.
const Data=preload("res://scripts/world/campaign_v3_data.gd")
const Sim=preload("res://scripts/world/campaign_v3_simulation.gd")
const Movement=preload("res://scripts/world/campaign_v3_movement.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func sink(_amount:float)->bool:return true
func check(ok:bool,what:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_TACTICAL_TIMING_FAIL ",what)
func path_trace(db:RefCounted,id:String,side:float,mult:float,ticks:int)->Array[Vector2]:
	var cursor:=Movement.new()
	cursor.configure(db.definition("movements",id),Vector2.ZERO,side)
	var points:Array[Vector2]=[Vector2.ZERO]
	for tick:int in range(ticks):
		var pos:=points[-1]
		var src:={"position":pos,"stopped":false,"at_front_limit":false}
		var velocity:=cursor.velocity(tick,src,[],{},20.0,mult,100.0)
		points.append(pos+velocity/60.0)
	check(cursor.fault.is_empty(),id+" finite cursor")
	return points
func starts(db:RefCounted,stage:int,left_path:String,right_path:String,direction:Vector2)->void:
	var sim:=Sim.new()
	check(sim.set_database(db) and sim.start(stage,1234,sink) and sim.step(),"S%02d actual start"%stage)
	var initial:Dictionary={}
	var left:Array[int]=[]
	var right:Array[int]=[]
	for id:int in sim.unit_ids():
		var u=sim._vunit(id)
		if u.movement_id==left_path and u.side<0:
			left.append(id)
			initial[id]=u.center()
		elif u.movement_id==right_path and u.side>0:
			right.append(id)
			initial[id]=u.center()
	check(not left.is_empty() and not right.is_empty(),"S%02d both actual path subsets"%stage)
	var first_left:=0.0
	var first_right:=0.0
	var later_right:=0.0
	var ticks:=0
	for i in range(360):
		if not sim.step():
			break
		ticks+=1
		if i==119:
			for id:int in left:
				if sim._units.has(id):
					first_left=maxf(first_left,absf((sim._vunit(id).center()-initial[id]).dot(direction)))
			for id:int in right:
				if sim._units.has(id):
					first_right=maxf(first_right,absf((sim._vunit(id).center()-initial[id]).dot(direction)))
		if i==359:
			for id:int in right:
				if sim._units.has(id):
					later_right=maxf(later_right,absf((sim._vunit(id).center()-initial[id]).dot(direction)))
	check(ticks==360 and sim.fault.is_empty() and sim.metrics.geometry_violations==0,"S%02d 360 real safe ticks"%stage)
	check(first_left>0.1 and first_right<.001 and later_right>0.1,"S%02d real left first, right delayed: %.3f %.3f %.3f"%[stage,first_left,first_right,later_right])
	print("V3_TACTICAL_REAL stage=",stage," left_2s=",first_left," right_2s=",first_right," right_6s=",later_right," left_units=",left.size()," right_units=",right.size())
	sim.clear()
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--candidate":
		quit(1)
		return
	var result:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	check(result.error.is_empty(),"candidate schema "+result.error)
	if not result.error.is_empty():
		quit(1)
		return
	var db:RefCounted=result.database
	var left:=path_trace(db,"p1",-1,1.15,540)
	var right:=path_trace(db,"p1_delayed",1,1.15,540)
	check(absf(left[180].y-69.0)<.01 and is_zero_approx(right[180].y),"P1 left first 3s, right held")
	check(absf(left[300].y-left[180].y)<.01,"P1 left exact 2s hold")
	check(absf(left[360].y-left[300].y-16.0)<.01,"P1 left joins at .8V")
	check(absf(right[360].y-69.0)<.01 and absf(right[480].y-right[360].y)<.01,"P1 right delayed approach + hold")
	check(absf(right[540].y-right[480].y-16.0)<.01,"P1 right joins at .8V")
	var zigleft:=path_trace(db,"p6",-1,1.4,540)
	var zigright:=path_trace(db,"p6_delayed",1,1.4,540)
	check(zigleft[120].x< -1 and zigright[180]==Vector2.ZERO,"P6 opposite sides and actual 3s delay")
	check(zigright[300].x>1 and zigright[540].y>1,"P6 delayed wing moves then advances")
	var f01_count:=0
	for stage:Dictionary in db.root().stages:
		for event:Dictionary in stage.normal_events:
			var e:Dictionary=db.definition("encounters",event.encounter_id)
			if not "F01" in e.tactical_tags:continue
			for instance:Dictionary in e.squad_instances:
				if instance.get("tactical_tag","F01")!="F01":continue
				var q:Dictionary=db.definition("squads",instance.squad_id)
				check(absf(float(q.speed_mult)-(.95 if instance.lane_id=="center" else 1.05))<.00001,"F01 squad speed "+str(stage.id)+" "+event.id)
				f01_count+=1
	check(f01_count>16,"F01 openings and repeated squads checked")
	starts(db,15,"p1","p1_delayed",Vector2.DOWN)
	starts(db,11,"p6","p6_delayed",Vector2.RIGHT)
	print("V3_TACTICAL_TIMING checks=",checks," failures=",failures," f01_squads=",f01_count)
	if failures==0:print("ARKANOID_V3_TACTICAL_TIMING_OK")
	quit(int(failures>0))
