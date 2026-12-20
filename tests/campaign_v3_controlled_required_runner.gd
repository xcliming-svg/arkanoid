extends SceneTree
## Controlled required-event fixture. All normal ticks are real. Direct
## reference-sized hits at a fixed 4-tick interval exercise actual damage,
## death, exit/capacity, and MB lifetime; this is not a playable aim policy.
## No wall exit, no clock jump, no arbitrary deletion, no growth mutation.
const Data=preload("res://scripts/world/campaign_v3_data.gd")
const Sim=preload("res://scripts/world/campaign_v3_simulation.gd")
const SEED:=1234
const BOSS_OBSERVATION_TICKS:=3600
const BOSS_INITIAL_COUNTS:=[24,28,32,36,50,54,60,64,78,84,90,96,128,140,152,168]
var damage:=0.0
var damage_events:=0
var active_output:=""
var source_hash:=""
var completed:=0
var failed:=0
var raw:FileAccess
var fixture_hits:=0
var fixture_damage:=0.0

func _initialize()->void:
	run.call_deferred()

func sink(amount:float)->bool:
	damage+=amount
	damage_events+=1
	return true

func save_state(mode:String,stage:int,tick:int,status:String)->void:
	var f:=FileAccess.open(active_output.path_join("state.json"),FileAccess.WRITE)
	if f!=null:
		f.store_string(JSON.stringify({"mode":mode,"status":status,"stage":stage,"tick":tick,
			"seed":SEED,"data_sha256":source_hash,"completed":completed,"failed":failed,"expected":1 if mode=="pilot" else 16}))
		f.close()

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size() not in [4,5] or args[0]!="--candidate" or args[2]!="--output" or (args.size()==5 and args[4]!="--pilot"):
		printerr("V3_CONTROLLED_ERROR --candidate PATH --output NEW_DIRECTORY [--pilot]")
		quit(1)
		return
	var mode:="pilot" if args.size()==5 else "full"
	active_output=args[3]
	if DirAccess.dir_exists_absolute(active_output) or DirAccess.make_dir_recursive_absolute(active_output)!=OK:
		printerr("V3_CONTROLLED_ERROR output must be new directory")
		quit(1)
		return
	var result:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	if not result.error.is_empty():
		printerr("V3_CONTROLLED_ERROR ",result.error)
		quit(1)
		return
	source_hash=FileAccess.get_sha256(args[1])
	raw=FileAccess.open(active_output.path_join("raw.ndjson"),FileAccess.WRITE)
	if raw==null:
		quit(1)
		return
	for stage in range(1,2 if mode=="pilot" else 17):
		var row:=observe(result.database,stage,mode)
		row.data_sha256=source_hash
		raw.store_line(JSON.stringify(row))
		raw.flush()
		completed+=1
		failed+=int(not row.valid)
		save_state(mode,stage,row.normal_ticks,"RUNNING")
		print("V3_CONTROLLED_CASE stage=",stage," valid=",row.valid," normal_ticks=",row.normal_ticks," required_missing=",row.required_missing," max_mb=",row.peak_minibosses," fault=",row.fault)
	raw.close()
	save_state(mode,completed,0,"MEASURED" if failed==0 else "MEASURED_WITH_FAILURES")
	print("V3_CONTROLLED_SUMMARY completed=",completed," failures=",failed," mode=",mode)
	if failed==0:
		print("ARKANOID_V3_CONTROLLED_PILOT_OK" if mode=="pilot" else "ARKANOID_V3_CONTROLLED_16_OK")
	quit(int(failed>0))

func observe(db:RefCounted,stage:int,mode:String)->Dictionary:
	damage=0.0
	damage_events=0
	fixture_hits=0
	fixture_damage=0.0
	var sim:=Sim.new()
	var row:={"stage":stage,"seed":SEED,"normal_ticks":0,"boss_ticks":0,
		"policy":"controlled_reference_hit_every_4_ticks_nonterminal_wall_sink","valid":false,"fault":"",
		"required_missing":[],"peak_minibosses":0,"peak_units":0,"boss_entries":0}
	if not sim.set_database(db) or not sim.start(stage,SEED,sink) or sim._guide_exits_enabled():
		row.fault="normal world start"
		return row
	var start_usec:=Time.get_ticks_usec()
	var expected:int=sim.profile.boss_at_tick
	var declared:Dictionary={}
	var required_groups:Dictionary={}
	var expected_learned:Array[String]=[]
	var expected_mb:=0
	var expected_split:=0
	for event:Dictionary in sim.stage_data.normal_events:
		if event.overflow=="required_report":
			declared[event.id]=event.tags
			var expansion:Dictionary=db.expand_encounter(stage,event.encounter_id,"normal")
			var groups:Dictionary={}
			for placement:Dictionary in expansion.get("placements",[]):
				groups[placement.admission_group]=true
			required_groups[event.id]=groups.keys()
			for id:String in event.learn_ids:
				if not expected_learned.has(id):
					expected_learned.append(id)
			expected_mb+=int("mb" in event.tags)
			expected_split+=int("split" in event.tags)
	var mb_instances:Dictionary={}
	var last_entered:=-1
	save_state(mode,stage,0,"RUNNING")
	while not sim.ended and sim.now_tick<expected:
		if sim.now_tick%4==0:
			_fixture_hit(sim,float(db.stage(stage).reference.attack))
		if not sim.step():
			break
		row.peak_units=maxi(int(row.peak_units),sim.active_count())
		if sim.boss_id==0:
			var mb:Array=sim._by_role.get("miniboss",[])
			row.peak_minibosses=maxi(int(row.peak_minibosses),mb.size())
			if last_entered!=int(sim.metrics.entered):
				for value:Dictionary in mb:
					mb_instances[value.id]=true
				last_entered=int(sim.metrics.entered)
		if sim.now_tick%600==0:
			save_state(mode,stage,sim.now_tick,"RUNNING")
	row.normal_ticks=sim.now_tick
	row.normal_damage=damage
	row.normal_damage_events=damage_events
	row.expected_normal_ticks=expected
	row.fixture_hits=fixture_hits
	row.fixture_reference_damage=fixture_damage
	row.normal_report=sim.balance_report()
	row.normal_learned_ids=sim.metrics.get("learned_ids",[]).duplicate()
	row.expected_minibosses=expected_mb
	row.entered_minibosses=mb_instances.size()
	row.expected_split_parents=expected_split
	var admitted:Dictionary={}
	var stage_trace:Array=sim._pending_trace.duplicate(true)
	for entry:Dictionary in stage_trace:
		if entry.reason=="entered" and int(entry.tick)<expected:
			admitted[entry.event+":"+entry.group]=true
	for id:String in declared:
		for group:String in required_groups[id]:
			if not admitted.has(id+":"+group):
				row.required_missing.append({"id":id,"group":group,"tags":declared[id]})
	row.missing_learned_ids=[]
	for id:String in expected_learned:
		if not id in row.normal_learned_ids:
			row.missing_learned_ids.append(id)
	row.boss_entry_tick=int(sim.metrics.get("boss_entry_tick",-1))
	row.boss_entries=int(row.boss_entry_tick==expected and sim.boss_id>0)
	row.boss_initial_adds=int(sim.metrics.get("boss_reinforcements",0))
	var boss_before:=sim.boss_id
	while not sim.ended and sim.boss_id>0 and sim.now_tick<expected+BOSS_OBSERVATION_TICKS:
		if not sim.step():
			break
		if sim.boss_id!=boss_before:
			row.boss_entries+=1
			break
		if sim.now_tick%600==0:
			save_state(mode,stage,sim.now_tick,"RUNNING")
	row.boss_ticks=maxi(0,sim.now_tick-expected)
	row.boss_adds_after_initial=int(sim.metrics.get("boss_reinforcements",0))-int(row.boss_initial_adds)
	row.total_damage=damage
	row.fault=sim.fault
	row.final_report=sim.balance_report()
	row.pending_trace=sim._pending_trace.duplicate(true)
	row.elapsed_s=float(Time.get_ticks_usec()-start_usec)/1000000.0
	row.valid=row.fault.is_empty() and row.normal_ticks==expected and row.boss_entries==1 and row.boss_ticks==BOSS_OBSERVATION_TICKS and sim.metrics.geometry_violations==0 and row.required_missing.is_empty() and row.missing_learned_ids.is_empty() and row.peak_minibosses<=1 and row.entered_minibosses==expected_mb and row.normal_report.split_children==2*expected_split and row.normal_report.expired_split_parents==0 and row.boss_initial_adds==BOSS_INITIAL_COUNTS[stage-1] and row.boss_adds_after_initial>0
	sim.clear()
	return row

## Keep a newly admitted MB alive at least 10 seconds to permit its
## behavior; then target it before ordinary groups. Clear admission lanes
## through reference-sized real hits, not forced removal or teleportation.
func _fixture_hit(sim:RefCounted,attack:float)->void:
	var target:=0
	var best:=INF
	for id:int in sim.unit_ids():
		var u=sim._vunit(id)
		if u.resolved.role=="miniboss":
			if sim.now_tick-u.entered_tick>=600:
				target=id
				break
			continue
		var score:float=u.rect.position.y
		if u.resolved.variant_id=="split_parent":score-=10000.0
		if score<best:
			target=id
			best=score
	if target>0:
		var result:Variant=sim.hit(target,attack,"physical",false)
		fixture_hits+=1
		fixture_damage+=attack
