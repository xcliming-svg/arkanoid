extends SceneTree
## Uses the actual session-owned CombatWorld, player ball collision and drop
## world with V3 data; production V2 remains the default start path.
const World = preload("res://scripts/world/combat_world.gd")
const DataV3 = preload("res://scripts/world/campaign_v3_data.gd")
var failures := 0
var checks := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("V3_COMBAT_FIXTURE_FAIL ",label)

func _initialize() -> void:
	run.call_deferred()

func sink(_amount: float) -> bool:
	return true

func run() -> void:
	var loaded := DataV3.load_file("res://docs/arkanoid_campaign_v3.example.json",DataV3.SCHEMA_SOURCE,true)
	check(loaded.error.is_empty(),"fixture load")
	if not loaded.error.is_empty():
		finish()
		return
	var world := World.new()
	check(world.start_v3(8,42,sink,loaded.database),"V3 CombatWorld starts")
	check(world.step(0),"opening tick")
	var ids := world.sim.unit_ids()
	check(ids.size()==16,"actual initial units")
	if ids.is_empty():
		finish()
		return
	var id: int = ids[0]
	var target := world.sim.unit(id)
	check(world.player.set_aim(target.center()),"aim at actual target")
	check(world.player.accept({"id":"","kind":"ball","count":1,"diameter":14.0,"speed":1600.0,
		"lifetime":4.0,"damage":100000.0,"pierce":0,"source":"main","effect":{}}),"actual player request")
	for _tick in range(180):
		if not world.step(0):
			break
	check(world.sim.fault.is_empty(),"player physics "+world.sim.fault)
	check(world.sim.metrics.kills>0,"actual swept ball kill")
	check(world.player.accept({"kind":"defense","id":"blockade","value":2.0}),"existing blockade skill")
	check(world.sim.blockade_active(),"V3 blockade active")
	world.clear()
	check(world.sim.active_count()==0 and world.player.balls.is_empty(),"clear V3 world")
	check(world.start(1,42,sink) and world.step(0),"existing V2 default start still available")
	world.clear()
	finish()

func finish() -> void:
	print("V3_COMBAT_FIXTURE checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_CAMPAIGN_V3_COMBAT_FIXTURE_OK")
	quit(int(failures>0))
