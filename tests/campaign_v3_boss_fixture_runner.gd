extends SceneTree
## Runtime smoke of all 16 migrated profiles at an explicitly forced boss
## boundary. This does not replace the V2 D1-D7 equivalence or full-map tests.
const DataV3 = preload("res://scripts/world/campaign_v3_data.gd")
const Simulation = preload("res://scripts/world/campaign_v3_simulation.gd")
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("V3_BOSS_FIXTURE_FAIL ",label)

func _initialize() -> void:
	run.call_deferred()

func sink(_amount: float) -> bool:
	return true

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--migrated":
		check(false,"--migrated fixture path required")
		finish()
		return
	var loaded := DataV3.load_file(args[1],DataV3.SCHEMA_SOURCE,true)
	check(loaded.error.is_empty(),"migration load "+loaded.error)
	if not loaded.error.is_empty():
		finish()
		return
	for stage in range(1,17):
		var sim := Simulation.new()
		check(sim.set_database(loaded.database) and sim.start(stage,1234,sink),"start S%d"%stage)
		sim.now_tick = int(sim.profile.boss_at_tick)
		sim._enter_boss()
		check(not sim.ended and sim.boss_id>0,"boss body S%d %s"%[stage,sim.fault])
		if sim.ended or sim.boss_id==0:
			continue
		for _tick in range(900):
			if not sim.step():
				break
		var body := sim.unit(sim.boss_id)
		if body != null and not sim.ended:
			sim.hit(sim.boss_id,body.stats.max_hp * 0.51 + body.innate_barrier_hp+body.temp_barrier_hp,"physical",false)
			for _tick in range(1200):
				if not sim.step():
					break
		check(sim.fault.is_empty(),"live boss steps S%d %s"%[stage,sim.fault])
		check(not sim.ended and sim.boss_id>0,"boss survives observation S%d"%stage)
		if not sim.ended and sim.boss_id>0:
			var previous_boss := sim.boss_id
			check(sim.hit(previous_boss,10000000.0,"physical",false),"body hit S%d"%stage)
			check(sim.step() and sim.ended and sim.outcome=="boss_defeated","body victory S%d"%stage)
			var deaths := sim.drain_deaths().filter(func(d:Dictionary)->bool:return d.variant=="B" and d.eligible)
			check(deaths.size()==1,"single bonus S%d"%stage)
		print("V3_BOSS_FIXTURE stage=",stage," ticks=",sim.now_tick-int(sim.profile.boss_at_tick)," geom=",sim.metrics.get("geometry_violations",-1)," damage=",sim.metrics.get("wall_damage",0)," fault=",sim.fault)
	finish()

func finish() -> void:
	print("V3_BOSS_FIXTURE checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_CAMPAIGN_V3_BOSS_FIXTURE_OK")
	quit(int(failures>0))
