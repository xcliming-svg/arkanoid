extends SceneTree
## Actual 1225-cell 60Hz enemy/player/projectile/effect stress sample.
## Headless wall-clock costs, not render FPS or Web performance.
const DataV3 = preload("res://scripts/world/campaign_v3_data.gd")
const SimV3 = preload("res://scripts/world/campaign_v3_simulation.gd")
const Player = preload("res://scripts/world/player_ball_world.gd")
const SAMPLE_TICKS := 300
var wall_damage := 0.0

func sink(amount: float) -> bool:
	wall_damage += amount
	return true

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=4 or args[0]!="--stress" or args[2]!="--metrics":
		printerr("V3_STRESS_ERROR --stress fixture --metrics output")
		quit(1)
		return
	var r := DataV3.load_file(args[1],DataV3.SCHEMA_SOURCE,true)
	if not r.error.is_empty():
		printerr("V3_STRESS_ERROR ",r.error)
		quit(1)
		return
	var sim := SimV3.new()
	var admission_start:=Time.get_ticks_usec()
	if not sim.set_database(r.database) or not sim.start(16,42,sink) or not sim.step():
		printerr("V3_STRESS_ERROR opening ",sim.fault)
		quit(1)
		return
	var admission_us:=Time.get_ticks_usec()-admission_start
	var cells_start:=int(sim.metrics.alive_cells)
	var player:=Player.new()
	player.configure(sim)
	player.set_aim(Vector2(1024,32))
	var samples: Array[int]=[]
	var peak_balls:=0
	var peak_projectiles:=0
	var peak_units:=0
	var min_cells:=cells_start
	var peak_memory:=0.0
	sim.profile_ticks=true
	for tick in range(SAMPLE_TICKS):
		if tick%30==0:
			if not player.accept({"id":"","kind":"ball","count":8,"diameter":14.0,"speed":800.0,"lifetime":3.0,"damage":0.01,"pierce":0,"source":"main","effect":{}}):
				printerr("V3_STRESS_ERROR player request")
				break
		var before:=Time.get_ticks_usec()
		if not sim.step([],[],player.tick,player.apply_frontstop):
			break
		samples.append(Time.get_ticks_usec()-before)
		peak_balls=maxi(peak_balls,player.balls.size())
		peak_projectiles=maxi(peak_projectiles,sim._projectiles.size())
		peak_units=maxi(peak_units,sim.active_count())
		min_cells=mini(min_cells,int(sim.metrics.alive_cells))
		peak_memory=maxf(peak_memory,Performance.get_monitor(Performance.MEMORY_STATIC))
	var sorted:=samples.duplicate()
	sorted.sort()
	var p50:=int(sorted[int((sorted.size()-1)*.5)]) if not sorted.is_empty() else -1
	var p95:=int(sorted[int((sorted.size()-1)*.95)]) if not sorted.is_empty() else -1
	var p99:=int(sorted[int((sorted.size()-1)*.99)]) if not sorted.is_empty() else -1
	var valid:bool=samples.size()==SAMPLE_TICKS and cells_start==1225 and min_cells==1225 and peak_balls>0 and peak_projectiles>0 and sim.metrics.events>0 and sim.metrics.geometry_violations==0 and sim.fault.is_empty()
	var within_tick_budget:=valid and p95<=16667 and p99<=16667
	var report:={"engine":Engine.get_version_info(),"seed":42,"stage":16,"sample_count":samples.size(),"cells_start":cells_start,"min_cells":min_cells,
		"peak_units":peak_units,"peak_balls":peak_balls,"peak_projectiles":peak_projectiles,"events":sim.metrics.events,"geometry_violations":sim.metrics.geometry_violations,
		"p50_us":p50,"p95_us":p95,"p99_us":p99,"admission_us":admission_us,"peak_static_memory_bytes":peak_memory,"wall_damage":wall_damage,
		"fault":sim.fault,"vertical_fast_ticks":sim.vertical_fast_ticks,"valid_workload":valid,"within_60hz_tick_budget":within_tick_budget,"tick_cost_totals":sim.tick_costs,"samples_us":samples}
	var file:=FileAccess.open(args[3],FileAccess.WRITE)
	if file==null:
		printerr("V3_STRESS_ERROR cannot save metrics")
		quit(1)
		return
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("V3_STRESS ",JSON.stringify(report.duplicate().merged({"samples_us":[]},true)))
	if valid:
		print("ARKANOID_CAMPAIGN_V3_STRESS_MEASURED")
	if not within_tick_budget:
		printerr("V3_STRESS_FAIL workload or 60Hz budget not satisfied")
	quit(int(not within_tick_budget))
