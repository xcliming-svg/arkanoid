extends SceneTree
## Live V3 simulation, not a mocked interpreter. The supplied example is
## deliberately used only as a fixture; this is not the 16-map production run.
const DataV3 = preload("res://scripts/world/campaign_v3_data.gd")
const Simulation = preload("res://scripts/world/campaign_v3_simulation.gd")
var checks := 0
var failures := 0
var wall_damage := 0.0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("V3_WORLD_FAIL ",label)

func sink(amount: float) -> bool:
	wall_damage += amount
	return true

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var loaded := DataV3.load_file("res://docs/arkanoid_campaign_v3.example.json",DataV3.SCHEMA_SOURCE,true)
	check(loaded.error.is_empty(),"fixture load")
	if not loaded.error.is_empty():
		finish()
		return
	var sim := Simulation.new()
	check(sim.set_database(loaded.database) and sim.start(8,1234,sink),"start actual world")
	check(sim.step(),"opening tick")
	check(sim.active_count()==16,"atomic 16-unit opening")
	var ids := sim.unit_ids()
	var positions := {}
	for id: int in ids:
		positions[id] = sim.unit(id).rect.position
	for _tick in range(59):
		if not sim.step():
			break
	check(sim.fault.is_empty(),"first second "+sim.fault)
	var advances := 0
	for id: int in ids:
		if sim.unit(id).rect.position.y > positions[id].y:
			advances += 1
	check(advances > 0,"real movement")
	var before := Time.get_ticks_msec()
	while sim.now_tick < int(sim.profile.boss_at_tick) and not sim.ended:
		if not sim.step():
			break
	print("V3_WORLD_NORMAL ticks=",sim.now_tick," elapsed_ms=",Time.get_ticks_msec()-before," damage=",wall_damage," peak_cells=",sim.metrics.peak_cells)
	check(sim.fault.is_empty(),"full duration fault "+sim.fault)
	check(sim.now_tick == int(sim.profile.boss_at_tick) and sim.boss_id>0,"exact normal-to-boss boundary")
	if sim.boss_id<=0 or sim.ended:
		finish()
		return
	check("27" in sim.metrics.learned_ids,"actual introduction")
	check(sim.active_count() == 19,"body+2 guards+16 initial adds")
	check(sim.boss_status().hp==1196 and sim.boss_status().phase_id=="base","real boss initial status")
	var body_id := sim.boss_id
	var body := sim.unit(body_id)
	check(sim.hit(body_id,600.0,"physical",false),"boss hp hit")
	check(sim.boss_status().phase_id=="rage" and body.hp==596,"real boss phase transition")
	for _tick in range(1801):
		if not sim.step():
			break
	check(sim.fault.is_empty(),"30-second boss phase "+sim.fault)
	check(sim.metrics.boss_reinforcements>=16,"boss adds actually initiated")
	check(sim.hit(body_id,100000.0,"physical",false),"boss final hit")
	check(sim.step() and sim.ended and sim.outcome=="boss_defeated","body-only victory")
	var deaths := sim.drain_deaths()
	var rewards := deaths.filter(func(d: Dictionary) -> bool: return d.variant=="B" and d.eligible)
	check(rewards.size()==1,"single eligible boss death")
	print("V3_WORLD_BOSS ",sim.balance_report())
	finish()

func finish() -> void:
	print("V3_WORLD_FIXTURE checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_CAMPAIGN_V3_WORLD_FIXTURE_OK")
	quit(int(failures>0))
