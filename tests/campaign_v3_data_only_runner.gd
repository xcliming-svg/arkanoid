extends SceneTree
## T1 live fixture smoke. T2-T10 are not claimed by this runner.
const DataV3 = preload("res://scripts/world/campaign_v3_data.gd")
const SimV3 = preload("res://scripts/world/campaign_v3_simulation.gd")

var checks := 0
var failures := 0
var wall_damage := 0.0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("V3_T1_FAIL ", label)

func sink(amount: float) -> bool:
	wall_damage += amount
	return true

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size()!=2 or args[0]!="--t1":
		check(false,"--t1 fixture path")
		finish()
		return
	var r := DataV3.load_file(args[1],DataV3.SCHEMA_SOURCE,true)
	check(r.error.is_empty(),"load expanded fixture "+r.error)
	if not r.error.is_empty():
		finish()
		return
	var sim := SimV3.new()
	check(sim.set_database(r.database) and sim.start(8,42,sink) and sim.step(),"actual opening")
	var new_units: Array = []
	var target_id := 0
	for id: int in sim.unit_ids():
		var u = sim.unit(id)
		if u.resolved.enemy_id=="fixture_raider":
			new_units.append(id)
		elif u.resolved.enemy_id=="25":
			target_id=id
	check(new_units.size()==2 and target_id>0,"new JSON ID actually entered in both wings")
	if new_units.is_empty() or target_id==0:
		finish()
		return
	var raider = sim.unit(new_units.back())
	check(raider.definition.id==2,"approved existing sprite mapped to new ID")
	var target = sim.unit(target_id)
	var original_hp: float=target.hp
	var start_position: Vector2=raider.center()
	sim.hit(target_id,5.0,"physical",false)
	var wounded_hp: float=target.hp
	check(wounded_hp<original_hp,"wound existing ally")
	for i in range(220):
		if not sim.step():
			break
	check(sim.fault.is_empty(),"actual movement/effect ticks "+sim.fault)
	var observed_heal: float=target.hp-wounded_hp
	check(observed_heal>0,"new JSON enemy inherited actual heal effect")
	check(raider.center().y>start_position.y,"new JSON enemy inherited actual movement")
	# Remove other attackers so that any subsequent wall hit must be the new type.
	var keep: int=new_units.back()
	for id: int in sim.unit_ids():
		if id!=keep:
			sim.hit(id,100000.0,"physical",false)
	var damage_before:=wall_damage
	for i in range(7200):
		if not sim.step() or wall_damage>damage_before:
			break
	check(sim.fault.is_empty() and wall_damage>damage_before,"new JSON enemy inherited actual attack")
	check(sim.active_count()==1 and sim.boss_id==0,"only custom enemy remains")
	print("V3_T1 observed_heal=",observed_heal," wall_damage=",wall_damage-damage_before," sprite=",raider.definition.id)
	sim.clear()
	finish()

func finish() -> void:
	print("V3_T1 checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_CAMPAIGN_V3_T1_FIXTURE_OK")
	quit(int(failures>0))
