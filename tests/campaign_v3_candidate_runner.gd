extends SceneTree
## Candidate-only measurable checks: real opening admission across 16 maps,
## forced-boundary boss initial groups, and a 600-tick winter opening probe.
## No full campaign, 1225-cell stress or 240-run balance claim.
const DataV3 = preload("res://scripts/world/campaign_v3_data.gd")
const Simulation = preload("res://scripts/world/campaign_v3_simulation.gd")
var checks := 0
var failures := 0
var functional_only:=false
var opening_counts := [104,116,125,133,218,224,231,238,343,353,363,373,668,687,705,724]
var boss_initial_counts := [24,28,32,36,50,54,60,64,78,84,90,96,128,140,152,168]

func check(ok: bool,label:String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("V3_CANDIDATE_FAIL ",label)

func sink(_amount:float) -> bool:
	return true

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [2,3] or args[0]!="--candidate" or (args.size()==3 and args[2]!="--functional-only"):
		check(false,"--candidate path required")
		finish()
		return
	functional_only=args.size()==3
	var r := DataV3.load_file(args[1],DataV3.SCHEMA_SOURCE,true)
	check(r.error.is_empty(),"candidate load "+r.error)
	if not r.error.is_empty():
		finish()
		return
	var db:RefCounted=r.database
	check(db.root().meta.profile=="fixture" and not db.root().qa.allow_production,"candidate release gate")
	check(db.root().enemies.size()==49 and db.root().stages.size()==16,"49/16 manifest")
	var mb_count:=0
	var split_count:=0
	var learn_count:=0
	var time_total:=0
	for stage in range(1,17):
		var stage_data:Dictionary=db.stage(stage)
		for event:Dictionary in stage_data.normal_events:
			mb_count+=int("mb" in event.tags)
			split_count+=int("split" in event.tags)
			learn_count+=event.learn_ids.size()
		time_total+=int(stage_data.normal_duration_s)
		var sim:=Simulation.new()
		check(sim.set_database(db) and sim.start(stage,42,sink),"start S%d"%stage)
		check(sim.step(),"opening step S%d"%stage)
		check(sim.metrics.alive_cells==opening_counts[stage-1] and sim.metrics.geometry_violations==0,"opening cells/geometry S%d"%stage)
		print("V3_CANDIDATE_OPEN stage=",stage," cells=",sim.metrics.alive_cells," count=",sim.active_count()," target=",opening_counts[stage-1])
		if stage==16 and not functional_only:
			var timings:Array[int]=[]
			var peak:=int(sim.metrics.peak_cells)
			for i in range(600):
				var before:=Time.get_ticks_usec()
				if not sim.step():
					break
				timings.append(Time.get_ticks_usec()-before)
				peak=maxi(peak,int(sim.metrics.peak_cells))
			timings.sort()
			check(timings.size()==600 and sim.metrics.geometry_violations==0,"600-tick winter opening probe")
			if not timings.is_empty():
				print("V3_CANDIDATE_PERF samples=",timings.size()," cells_peak=",peak,
					" p50_us=",timings[int((timings.size()-1)*.5)]," p95_us=",timings[int((timings.size()-1)*.95)]," p99_us=",timings[int((timings.size()-1)*.99)],
					" memory_static_bytes=",Performance.get_monitor(Performance.MEMORY_STATIC))
		sim.now_tick=int(sim.profile.boss_at_tick)
		sim._enter_boss()
		check(not sim.ended and sim.boss_id>0,"forced boss entry S%d %s"%[stage,sim.fault])
		if not sim.ended:
			check(sim.active_count()-sim._guards.size()-1==boss_initial_counts[stage-1],"actual boss initial adds S%d"%stage)
			print("V3_CANDIDATE_BOSS_INIT stage=",stage," adds=",sim.active_count()-sim._guards.size()-1," target=",boss_initial_counts[stage-1])
		sim.clear()
	check(mb_count==46 and split_count==12 and learn_count==46 and time_total==9420,"candidate timetable counts")
	print("V3_CANDIDATE_MANIFEST mb=",mb_count," split=",split_count," learn=",learn_count," duration_s=",time_total)
	finish()

func finish() -> void:
	print("V3_CANDIDATE checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_V3_CANDIDATE_FUNCTIONAL_OK" if functional_only else "ARKANOID_CAMPAIGN_V3_CANDIDATE_SMOKE_OK")
	quit(int(failures>0))
