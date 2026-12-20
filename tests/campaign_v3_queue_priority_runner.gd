extends SceneTree
const Data=preload("res://scripts/world/campaign_v3_data.gd")
const Sim=preload("res://scripts/world/campaign_v3_simulation.gd")
var checks:=0
var failures:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_QUEUE_FAIL ",label)

func sink(_amount:float)->bool:
	return true

func enqueue(sim:Sim,event:Dictionary,id:String,priority:int,due:int,expire:int)->void:
	sim._queue_encounter({"event_id":id,"occurrence":1,"encounter_id":event.encounter_id,
		"due_tick":due,"expiry_tick":expire,"priority":priority,"overflow":event.overflow,"learn_ids":event.learn_ids},"normal")

func queued(sim:Sim,id:String)->bool:
	return sim._queue.any(func(request:Dictionary)->bool:return request.event_id==id)

func recorded(sim:Sim,id:String,reason:String)->bool:
	return sim._pending_trace.any(func(entry:Dictionary)->bool:return entry.event==id and entry.reason==reason)

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--candidate":
		quit(1)
		return
	var loaded:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	check(loaded.error.is_empty(),"schema")
	if not loaded.error.is_empty():
		quit(1)
		return
	var sim:=Sim.new()
	check(sim.set_database(loaded.database) and sim.start(1,1234,sink),"actual queue start")
	var events:Dictionary={}
	for event:Dictionary in sim.stage_data.normal_events:
		events[event.id]=event
	var repeat:Dictionary=events["repeat_0024"]
	var intro:Dictionary=events["learn_0034"]
	var limit:int=sim.database.root().rules.limits.max_pending_per_admission_group
	check(limit==1,"configured single pending per admission group")
	# Controller boundary fixture: issue actual content events, do not advance
	# combat or claim natural play. Test reserved queue admission only.
	sim.now_tick=1440
	enqueue(sim,repeat,"ordinary",20,1440,2160)
	check(queued(sim,"ordinary"),"ordinary pending")
	sim.now_tick=2040
	enqueue(sim,intro,"required",80,2040,3240)
	check(queued(sim,"required") and not queued(sim,"ordinary"),"required replaces lower pending repeat")
	check(recorded(sim,"ordinary","priority_preempted") and sim.metrics.required_expired==0,"explicit ordinary expiry, no required expiry")
	enqueue(sim,intro,"required_next",90,2040,3240)
	check(queued(sim,"required") and not queued(sim,"required_next") and recorded(sim,"required_next","pending_cap"),"cannot evict required reservation")
	sim.now_tick=3240
	enqueue(sim,repeat,"ordinary_exact",20,3240,3960)
	check(queued(sim,"required") and recorded(sim,"ordinary_exact","pending_cap"),"TTL inclusive")
	sim.now_tick=3241
	enqueue(sim,repeat,"ordinary_after",20,3241,3961)
	check(queued(sim,"ordinary_after") and not queued(sim,"required") and recorded(sim,"required","ttl"),"expired request no longer occupies slot")
	check(sim.metrics.required_expired==2 and sim.metrics.requested==sim.metrics.entered+sim.metrics.expired+sim._queue.size(),"all requests and required expiries accounted")
	check(sim.active_count()==0 and sim.metrics.geometry_violations==0,"priority does not force placement or spawn")
	sim.clear()
	print("V3_QUEUE_PRIORITY checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_V3_QUEUE_PRIORITY_OK")
	quit(int(failures>0))
