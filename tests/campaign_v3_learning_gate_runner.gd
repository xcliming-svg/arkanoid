extends SceneTree
const Data=preload("res://scripts/world/campaign_v3_data.gd")
const Sim=preload("res://scripts/world/campaign_v3_simulation.gd")
var checks:=0
var failures:=0
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:
		failures+=1
		printerr("V3_LEARNING_GATE_FAIL ",label)
func sink(_amount:float)->bool:return true
func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--candidate":
		quit(1)
		return
	var r:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	check(r.error.is_empty(),"actual candidate "+r.error)
	if not r.error.is_empty():
		quit(1)
		return
	var db:RefCounted=r.database
	var draft:=Data.new()
	draft._root=db.root().duplicate(true)
	var event:Dictionary={}
	for e:Dictionary in draft._root.stages[0].normal_events:
		if "2" in e.learn_ids:event=e
	check(not event.is_empty(),"S01 scheduled introduction")
	if not event.is_empty():
		var early:=event.duplicate(true)
		early.id="early_fixture"
		early.at_s=1
		early.learn_ids=[]
		draft._root.stages[0].normal_events.append(early)
		check(draft._validate_learning_gates().contains("before introduction"),"reject declared enemy before introduction")
		draft._root.stages[0].normal_events.pop_back()
		var copy:=event.duplicate(true)
		copy.id="duplicate_fixture"
		draft._root.stages[0].normal_events.append(copy)
		check(draft._validate_learning_gates().contains("duplicate first introduction"),"reject duplicate introduction")
		draft._root.stages[0].normal_events.pop_back()
		var old:String=event.encounter_id
		event.encounter_id=draft._root.stages[0].normal_events[0].encounter_id
		check(draft._validate_learning_gates().contains("introduction target absent"),"reject absent target")
		event.encounter_id=old
	var sim:=Sim.new()
	check(sim.set_database(db) and sim.start(1,42,sink) and sim.step(),"real S01 opening")
	check(sim.metrics.learn_intro_admitted.has("1") and int(sim.metrics.learn_intro_admitted["1"].tick)==0,"actual first introduction recorded")
	check(not sim.metrics.learn_intro_admitted.has("2") and not sim.metrics.learn_action_seen.has("2"),"no introduced/learned claim before entry")
	sim.clear()
	print("V3_LEARNING_GATE checks=",checks," failures=",failures)
	if failures==0:print("ARKANOID_V3_LEARNING_GATE_OK")
	quit(int(failures>0))
