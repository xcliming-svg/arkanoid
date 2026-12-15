extends SceneTree
## V1 schedule, all 95 canonical layouts, and isolated deterministic runtime scenarios.
const Profile = preload("res://scripts/world/stage_enemy_profile.gd")
const Layout = preload("res://scripts/world/legion_layout.gd")
const Runtime = preload("res://scripts/world/enemy_runtime.gd")
const Sim = preload("res://scripts/world/legion_simulation.gd")
const COUNTS := [15,18,15,9,19,18,17,19,18,17,18,17,32,27,29,28]
const CELLS := [594,988,1080,1470,3009,2754,2871,2988,4236,4209,4092,4116,7755,7575,7795,7600]
const DURATIONS := [180,240,300,360,360,480,540,600,600,720,780,900,720,840,900,900]
const EPS := 0.01
var checks := 0
var failures := 0
var layout_count := 0
var large_count := 0
var normal_count := 0
var wall_damage := 0.0
var wall_alive := true

func _initialize() -> void:
	_run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("LEGION_FAIL ",label)

func _sink(amount: float) -> bool:
	wall_damage += amount
	return wall_alive

func _layout(request: Dictionary, profile: Dictionary, label: String) -> void:
	var layout := Layout.build(request,profile.field_width)
	check(not layout.is_empty(),label+" layout")
	if layout.is_empty():
		return
	layout_count += 1
	var expected: Dictionary = {}
	var actual: Dictionary = {}
	var occupancy: Dictionary = {}
	var quota: Array[int] = [0,0,0]
	var geometry := true
	var strips: Array = layout.strips
	for i in range(3):
		var strip: Rect2 = strips[i]
		geometry = geometry and strip.size.x == float(request.widths[i])*32.0 and strip.size.y == float(request.depth)*32.0
		if i > 0:
			var previous: Rect2 = strips[i-1]
			geometry = geometry and strip.position.x - previous.end.x >= 32.0
	geometry = geometry and strips[0].position.x >= 32.0 and strips[2].end.x <= float(profile.field_width)-32.0
	for spec in request.unit_specs:
		var key := "%d:%s:%d" % [spec[0],spec[1],spec[2]]
		expected[key] = int(expected.get(key,0)) + int(spec[3])
	for u in layout.units:
		var key := "%d:%s:%d" % [u.id,u.variant,u.size]
		actual[key] = int(actual.get(key,0))+1
		var rect: Rect2 = u.rect
		var strip: Rect2 = strips[u.squad]
		var k: int = u.k
		geometry = geometry and strip.encloses(rect) and rect.size == Vector2(u.size,u.size)
		geometry = geometry and (u.variant != "B" or u.squad == 1)
		for dy in range(k):
			for dx in range(k):
				var cell := Vector2i(floori(rect.position.x/32.0)+dx,floori(rect.position.y/32.0)+dy)
				if occupancy.has(cell):
					geometry = false
				occupancy[cell] = true
		quota[u.squad] += k*k
		if k > 1:
			large_count += 1
		else:
			normal_count += 1
	check(actual == expected,label+" exact composition")
	check(geometry,label+" cells, strips, boss and no overlap")
	check(occupancy.size() == int(request.nominal_cells) and quota == layout.quota,label+" quotas")
	if request.formation in ["V","X","G"]:
		var total := 0
		for width in request.widths:
			total += int(width)*int(request.depth)
		check(occupancy.size() < total,label+" non-rectangular mask")

func _schedule_and_layouts() -> void:
	var total_requests := 0
	var total_duration := 0
	var special_count := 0
	var codes: Dictionary = {}
	for stage in range(1,17):
		var p := Profile.get_stage(stage)
		var reqs := Profile.requests(stage,1234)
		var label := "S%02d" % stage
		check(not p.is_empty() and p.duration == DURATIONS[stage-1] and p.phases.size() == 5,label+" profile")
		check(reqs.size() == COUNTS[stage-1],label+" request count")
		total_duration += int(p.duration)
		total_requests += reqs.size()
		var requested_cells := 0
		var by_phase: Array = [[],[],[],[],[]]
		for i in range(reqs.size()):
			var r := reqs[i]
			var tick: int = r.scheduled_tick
			check(r.sequence == i and tick == i*int(p.cadence)*60 and tick < int(p.duration_ticks),label+" cadence "+str(i))
			check(r.phase == floori(5.0*tick/float(p.duration_ticks))+1,label+" phase "+str(i))
			requested_cells += int(r.nominal_cells)
			by_phase[r.phase-1].append(r)
			if r.special_once:
				special_count += 1
		check(requested_cells == CELLS[stage-1],label+" request cells")
		for phase_index in range(5):
			var phase: Dictionary = p.phases[phase_index]
			var matching: Array = by_phase[phase_index]
			var phase_label := label+"/"+str(phase_index+1)
			check(matching.size() == phase.requests and not matching.is_empty(),phase_label+" count")
			if matching.is_empty():
				continue
			check(matching[0].scheduled_tick == phase.first*60 and matching[-1].scheduled_tick == phase.last*60,phase_label+" request bounds")
			var specials := 0
			for r in matching:
				specials += 1 if r.special_once else 0
				check(r.formation == phase.formation and r.nominal_cells == phase.cells and r.widths == phase.widths and r.depth == phase.depth,phase_label+" unchanged formation")
			check(specials == (0 if phase.special.is_empty() else 1) and bool(matching[0].special_once) == (not phase.special.is_empty()),phase_label+" special only first")
			codes[phase.formation] = true
			var basic: Dictionary = matching[0].duplicate(true)
			basic.unit_specs = phase.units.duplicate(true)
			basic.special_once = false
			basic.seed = 0
			_layout(basic,p,phase_label+" basic")
			if not phase.special.is_empty():
				var special: Dictionary = matching[0].duplicate(true)
				special.seed = 0
				_layout(special,p,phase_label+" special")
	check(total_requests == 316 and total_duration == 157*60 and special_count == 15,"campaign totals")
	check(codes.size() == 9 and layout_count == 95 and large_count == 44 and normal_count == 17914,"layout totals")
	check(Profile.requests(0).is_empty() and Profile.get_stage(17).is_empty(),"invalid stages")
	var p16 := Profile.get_stage(16)
	var r16: Dictionary = Profile.requests(16,0)[-6]
	r16.seed = 1
	var mirrored := Layout.build(r16,p16.field_width)
	check(not mirrored.is_empty() and mirrored == Layout.build(r16,p16.field_width),"repeatable mirrored layout")
	r16.nominal_cells += 1
	check(Layout.build(r16,p16.field_width).is_empty(),"reject wrong quota")

func _geometry(sim: Sim, label: String) -> void:
	var snap := sim.snapshot()
	var ok := true
	var all: Array = snap.units
	var groups: Array = snap.legions
	var strips: Dictionary = {}
	for g in groups:
		strips[g.id] = g.strips
	for i in range(all.size()):
		var a: Rect2 = all[i].rect
		var strip: Rect2 = strips[all[i].legion][all[i].squad]
		ok = ok and a.position.x >= strip.position.x-EPS and a.end.x <= strip.end.x+EPS and a.position.y >= -EPS and a.end.y <= float(sim.profile.stop_y)+EPS
		for j in range(i+1,all.size()):
			var b: Rect2 = all[j].rect
			if a.grow(-EPS).intersects(b.grow(-EPS)):
				ok = false
	for i in range(1,groups.size()):
		var leading: Vector2 = groups[i-1].bounds
		var trailing: Vector2 = groups[i].bounds
		ok = ok and leading.x-trailing.y >= 32.0-EPS
	check(ok,label)

func _fixture(stage: int, phase: int, special: bool = false) -> Sim:
	var sim := Sim.new()
	check(sim.start(stage,1234,_sink),"fixture start")
	var found := false
	for request in Profile.requests(stage,1234):
		if request.phase == phase and bool(request.special_once) == special:
			var r := request.duplicate(true)
			r.scheduled_tick = 0
			sim._schedule.clear()
			sim._schedule.append(r)
			found = true
			break
	check(found,"fixture request")
	if found:
		check(sim.step(),"fixture admit")
	return sim

func _admission_and_lifecycle() -> void:
	var sim := Sim.new()
	check(sim.start(1,1234,_sink),"S01 start")
	check(sim.step() and sim.active_count() == 36 and sim.metrics.entered == 1,"S01 atomic tick zero")
	_geometry(sim,"S01 initial geometry")
	for i in range(800):
		if not sim.step():
			check(false,"S01 step "+str(i))
			break
	check(sim.metrics.requested == 2 and sim.metrics.entered == 2 and sim.active_count() == 72,"S01 second request atomic")
	_geometry(sim,"S01 moving corridors")
	var id: int = sim.unit_ids()[0]
	var u := sim.unit(id)
	var position := u.rect.position
	check(sim.stop(id,10),"freeze")
	for i in range(5):
		sim.step()
	check(u.rect.position == position,"freeze holds position")
	var prior := u.hp
	check(sim.hit(id,1.0,"physical",true,"ball:1:"+str(id)),"first contact")
	check(not sim.hit(id,1.0,"physical",true,"ball:1:"+str(id)) and is_equal_approx(u.hp,prior-1.0),"continuous contact dedup")
	sim.release_contact("ball:1:"+str(id))
	check(sim.hit(id,1.0,"physical",true,"ball:1:"+str(id)) and is_equal_approx(u.hp,prior-2.0),"contact release")
	check(sim.hit(id,10000.0,"physical",true),"kill")
	check(not sim.hit(id,10000.0,"physical",true) and sim.drain_deaths().size() == 1 and sim.drain_deaths().is_empty(),"single death")
	_geometry(sim,"after kill")
	sim.clear()
	check(sim.active_count() == 0 and sim.pending_count() == 0 and sim.projectile_count() == 0 and sim.ended,"clear")
	check(sim.start(1,1234,_sink),"restart")
	sim.step()
	for enemy_id in sim.unit_ids():
		sim.stop(enemy_id,2000)
	for i in range(725):
		sim.step()
	check(sim.metrics.requested == 2 and sim.metrics.entered == 1 and sim.pending_count() == 1 and sim.active_count() == 36,"blocked request stays queued")
	for enemy_id in sim.unit_ids():
		sim.hit(enemy_id,10000.0,"physical",true)
	sim.step()
	check(sim.pending_count() == 0 and sim.metrics.entered == 2 and sim.active_count() == 36,"FIFO admission after space clears")
	_geometry(sim,"FIFO geometry")
	check(sim.start(1,1234,_sink),"restart for expiry")
	sim.now_tick = int(sim.profile.duration_ticks)-1
	check(sim.step() and sim.ended and sim.outcome == "survived","duration boundary")
	check(sim.metrics.requested == sim.metrics.entered+sim.metrics.expired and sim.active_count() == 0 and sim.pending_count() == 0,"expiry accounting")

func _damage_and_variants() -> void:
	var sim := _fixture(3,3)
	var shield: Runtime = null
	for id in sim.unit_ids():
		if sim.unit(id).definition.id == 14:
			shield = sim.unit(id)
			break
	check(shield != null,"shield fixture")
	if shield != null:
		var barrier := shield.innate_barrier_hp
		var hp := shield.hp
		shield.receive_damage(10.0,"physical",false)
		check(is_equal_approx(shield.hp,hp-7.0) and shield.innate_barrier_hp == barrier,"side bypass")
		shield.hp = hp
		shield.receive_damage(10.0,"physical",true)
		check(shield.innate_barrier_hp == 0.0 and is_equal_approx(shield.hp,hp-7.0+barrier),"frontal carry")
		shield.hp = hp
		shield.innate_barrier_hp = barrier
		shield.temp_barrier_hp = 2.0
		shield.defense_aura = true
		shield.receive_damage(10.0,"physical",true)
		check(shield.temp_barrier_hp == 0.0 and shield.innate_barrier_hp == 0.0 and is_equal_approx(shield.hp,hp-10.0*0.7*0.85+2.0+barrier),"damage layer order")
	sim = _fixture(5,5,true)
	var parent: Runtime = null
	for id in sim.unit_ids():
		if sim.unit(id).variant == "S":
			parent = sim.unit(id)
			break
	check(parent != null,"split parent fixture")
	if parent != null:
		var parent_rect := parent.rect
		var parent_id := parent.instance_id
		var squad := parent.squad
		check(sim.hit(parent_id,10000.0,"physical",true),"split parent death")
		sim.step()
		var children := 0
		for id in sim.unit_ids():
			var child := sim.unit(id)
			if child.parent_id == parent_id:
				children += 1
				check(child.variant == "C" and child.size == 32 and child.squad == squad and child.stats.hp_hits == 1 and not child.stats.support_enabled and parent_rect.grow(EPS).encloses(child.rect),"split child contract")
		check(children == 2 and sim.metrics.split_children == 2,"atomic split")
		check(sim.metrics.split_child_cells == 2 and sim.metrics.alive_cells == sim.metrics.entered_cells-sim.metrics.removed_cells+sim.metrics.split_child_cells,"split area accounting")
		_geometry(sim,"split geometry")
	sim = _fixture(8,5,true)
	var boss: Runtime = null
	for id in sim.unit_ids():
		if sim.unit(id).variant == "B":
			boss = sim.unit(id)
			break
	check(boss != null,"boss fixture")
	if boss != null:
		var old_period := boss.period_ticks()
		boss.receive_damage(float(boss.stats.max_hp)*0.51,"magic",false)
		check(boss.boss_phase_two and boss.period_ticks() < old_period,"boss phase transition")
		var hp := boss.hp
		boss.heal(0.05,true)
		check(is_equal_approx(boss.hp-hp,float(boss.stats.max_hp)*0.005),"boss external healing limit")
		boss.heal(1.0,false)
		check(boss.boss_phase_two,"boss phase irreversible")
		check(boss.apply_stop(60,0) and boss.stop_expiry == 30,"boss stop multiplier")
		var entry: int = sim.metrics.boss_entry_tick
		sim.now_tick = entry+120
		sim.hit(boss.instance_id,1000000.0,"magic",true)
		check(sim.balance_report().boss_fight_ticks == 120 and sim.metrics.boss_kills == 1,"boss duration telemetry")

func _ranged_fixture() -> Sim:
	var sim := _fixture(3,2)
	var chosen: Runtime = null
	for id in sim.unit_ids():
		var u := sim.unit(id)
		if chosen == null and u.definition.id == 11:
			chosen = u
		else:
			sim.hit(id,10000.0,"physical",true)
	if chosen == null:
		check(false,"ranged fixture missing")
		return sim
	chosen.rect.position.y = float(sim.profile.wall_top)-chosen.attack_range(sim.profile.wall_top,sim.profile.season)-float(chosen.size)
	for i in range(90):
		sim.step()
		if sim.projectile_count() > 0:
			break
	check(sim.projectile_count() == 1,"ranged windup and projectile")
	return sim

func _attacks_and_projectiles() -> void:
	wall_alive = true
	wall_damage = 0.0
	var sim := _ranged_fixture()
	if sim.projectile_count() == 1:
		var owner: int = sim.unit_ids()[0]
		sim.hit(owner,10000.0,"physical",true)
		for i in range(90):
			sim.step()
			if wall_damage > 0.0:
				break
		check(wall_damage > 0.0 and sim.projectile_count() == 0,"projectile survives owner and hits wall once")
		var prior := wall_damage
		for i in range(10):
			sim.step()
		check(is_equal_approx(wall_damage,prior),"no duplicate wall hit")
	wall_damage = 0.0
	sim = _ranged_fixture()
	if sim.projectile_count() == 1:
		var p: Dictionary = sim.snapshot().projectiles[0]
		var center: Vector2 = p.position
		sim.step([],[{"from":center,"to":center,"radius":5.0}])
		check(sim.metrics.intercepted == 1 and sim.projectile_count() == 0 and wall_damage == 0.0,"projectile intercept")
	check(is_equal_approx(Sim.swept_circle(Vector2.ZERO,Vector2(20,0),Vector2(10,0),Vector2(10,0),2.0),0.4),"swept collision")
	check(Sim.swept_circle(Vector2.ZERO,Vector2(20,0),Vector2(10,10),Vector2(10,10),2.0) == INF,"swept miss")
	# Isolated impact fixture: simultaneous interception and wall contact.
	sim.clear()
	sim.start(1,1234,_sink)
	sim._schedule.clear()
	sim._projectiles.append({"id":1,"owner":99,"position":Vector2(100,474),"velocity":Vector2(0,120),"radius":5.0,"damage":1.0,"expires":100})
	sim._advance_projectiles([{"from":Vector2(106,475),"to":Vector2(106,475),"radius":1.0}])
	check(sim.metrics.intercepted == 1 and sim.metrics.wall_damage_events == 0 and sim.projectile_count() == 0,"intercept wins wall tie")
	# Real melee eligibility and start-to-start timing with a single surviving unit.
	wall_damage = 0.0
	sim = _fixture(1,1)
	var melee: Runtime = sim.unit(sim.unit_ids()[0])
	for enemy_id in sim.unit_ids():
		if enemy_id != melee.instance_id:
			sim.hit(enemy_id,10000.0,"physical",true)
	melee.rect.position.y = float(sim.profile.stop_y)-float(melee.size)
	for i in range(60):
		sim.step()
	check(is_equal_approx(wall_damage,float(melee.stats.damage)) and sim.metrics.wall_damage_events == 1,"melee windup single hit")
	wall_alive = false
	sim = _ranged_fixture()
	for i in range(90):
		if sim.ended:
			break
		sim.step()
	check(sim.ended and sim.outcome == "defeat" and sim.active_count() == 0 and sim.projectile_count() == 0,"wall death cleanup")
	wall_alive = true

func _support_effects() -> void:
	var sim := _fixture(8,3)
	var healer: Runtime = null
	var target: Runtime = null
	for id in sim.unit_ids():
		var u := sim.unit(id)
		if healer == null and u.definition.id == 27:
			healer = u
		elif target == null and u.definition.id == 25:
			target = u
		else:
			sim.hit(id,10000.0,"physical",true)
	check(healer != null and target != null,"healer fixture")
	if healer != null and target != null:
		target.rect.position = healer.rect.position+Vector2(32,0)
		target.hp = float(target.stats.max_hp)*0.5
		var prior := target.hp
		sim.now_tick = 180
		sim._support()
		check(is_equal_approx(target.hp-prior,float(target.stats.max_hp)*0.05),"external heal pulse")
		check(sim.snapshot().units.all(func(u: Dictionary) -> bool: return u.healing),"healer and recipient flash")
		prior = target.hp
		sim._support()
		check(is_equal_approx(target.hp,prior),"no duplicate pulse")
		healer.next_ability_tick = 360
		sim.now_tick = 360
		sim.stop(healer.instance_id,180)
		sim._support()
		check(is_equal_approx(target.hp,prior),"frozen caster no pulse")
		check(not sim.snapshot().units.any(func(u: Dictionary) -> bool: return u.healing),"heal flash expires")
	sim = _fixture(11,2)
	var aura: Runtime = null
	var recipient: Runtime = null
	for id in sim.unit_ids():
		var u := sim.unit(id)
		if aura == null and u.definition.id == 34:
			aura = u
		elif recipient == null and u.definition.id == 36:
			recipient = u
		else:
			sim.hit(id,10000.0,"physical",true)
	check(aura != null and recipient != null,"aura fixture")
	if aura != null and recipient != null:
		recipient.rect.position = aura.rect.position+Vector2(32,0)
		sim._refresh_auras()
		check(recipient.defense_aura and not aura.defense_aura,"defense aura range and self exclusion")
		sim.stop(aura.instance_id,60)
		check(not recipient.defense_aura,"aura stops immediately")
		sim.now_tick += 60
		sim._refresh_auras()
		check(recipient.defense_aura,"aura resumes")
		sim.hit(aura.instance_id,10000.0,"physical",true)
		check(not recipient.defense_aura,"aura death removal")

func _movement_states() -> void:
	var sim := _fixture(1,1)
	var group: Dictionary = sim._legions[0]
	var rear: Runtime = null
	for id in sim.unit_ids():
		if sim.unit(id).rect.position.y < 1.0:
			rear = sim.unit(id)
			break
	for i in range(20):
		sim.step()
	var before := rear.rect.position
	sim.knockback(rear.instance_id,Vector2.UP,2.0)
	sim.stop(rear.instance_id,2)
	sim.step()
	sim.step()
	check(rear.rect.position == before and rear.motion == Vector2.ZERO,"stop holds knockback")
	sim.step()
	check(rear.motion.y < 0.0,"knockback resumes")
	sim.hit(rear.instance_id,10000.0,"physical",true)
	sim.step()
	check(group.state == "ADVANCE","rear casualty does not cause permanent reform")
	sim.hit(group.front_ids[0],10000.0,"physical",true)
	sim.step()
	check(group.state == "REFORM","fill front vacancy")
	for i in range(240):
		sim.step()
	check(group.state == "ADVANCE","rejoin formation after filling vacancy")
	_geometry(sim,"post-reform geometry")
	sim = _fixture(5,3)
	group = sim._legions[0]
	# Isolate the anchor wave. A personal charge can put a wing on hold.
	for id in group.ids:
		sim.unit(id).next_ability_tick = int(sim.profile.duration_ticks)
	var wings: Array[Runtime] = []
	var origins: Array[float] = []
	for squad in range(3):
		for id in group.front_ids:
			if sim.unit(id).squad == squad:
				wings.append(sim.unit(id))
				origins.append(sim.unit(id).rect.position.y)
				break
	for i in range(2):
		var steps := int(sim.profile.cadence)*15*(1 if i == 0 else 2)
		for tick in range(steps):
			sim.step()
		var left := wings[0].rect.position.y-origins[0]
		var centre := wings[1].rect.position.y-origins[1]
		var right := wings[2].rect.position.y-origins[2]
		check((left > centre and centre > right) if i == 0 else (right > centre and centre > left),"X alternating wing lead "+str(i))
		_geometry(sim,"X wave geometry")
	sim = _fixture(5,1)
	var charger: Runtime = null
	for id in sim._legions[0].front_ids:
		if sim.unit(id).definition.id == 13:
			charger = sim.unit(id)
			break
	check(charger != null,"charge fixture")
	if charger != null:
		charger.next_ability_tick = sim.now_tick
		sim.step()
		check(sim.snapshot().units.any(func(u: Dictionary) -> bool: return u.charge_warning),"charge warning")
		for tick in range(114):
			sim.step()
		check(charger.charge_lead > 0.0 and charger.motion.y == 0.0,"wait for formation after charge")
		for tick in range(200):
			sim.step()
		check(charger.charge_lead == 0.0 and charger.motion.y > 0.0,"charge rejoins formation")
		_geometry(sim,"post-charge geometry")
	sim = _fixture(5,2)
	var evader: Runtime = null
	for id in sim.unit_ids():
		if evader == null and sim.unit(id).definition.id == 15:
			evader = sim.unit(id)
		else:
			sim.hit(id,10000.0,"physical",true)
	var req: Dictionary = sim._legions[0].request.duplicate(true)
	var placement: Dictionary = Layout.build(req,sim.profile.field_width).units[evader.instance_id-1]
	var copy := Runtime.new()
	check(copy.configure(evader.instance_id,0,req,placement,0) and copy.evade_phase == evader.evade_phase,"repeatable evade phase")
	req.seed += 1
	check(copy.configure(evader.instance_id,0,req,placement,0) and copy.evade_phase != evader.evade_phase,"seed affects evade phase")
	var strip: Rect2 = sim._legions[0].strips[evader.squad]
	evader.slot_x = strip.get_center().x-16.0
	evader.rect.position.x = evader.slot_x
	sim.slow(evader.instance_id,0.5,120)
	var peak := 0.0
	for tick in range(108):
		sim.step()
		peak = maxf(peak,absf(evader.motion.x))
	check(peak > 0.0 and peak <= float(evader.stats.individual_speed)/120.0+0.0001,"slow limits lateral evade")
	sim.clear()

func _balance_metrics() -> void:
	var sim := _fixture(1,1)
	var report := sim.balance_report()
	check(report.tstar_tick == 7200 and report.tstar_coverage == -1.0 and not report.window_complete,"unsampled tstar explicit")
	var victim: int = sim.unit_ids()[0]
	sim.hit(victim,10000.0,"physical",true)
	sim._sample(false)
	var coverage := float(sim.metrics.coverage)
	check(sim.metrics.removed_cells == 1 and sim.metrics.alive_cells == 35,"removed cell telemetry")
	# Deliberately sample an unchanged fixture, not a full-stage playthrough.
	for tick in range(6300,8101):
		sim.now_tick = tick
		sim._sample()
	report = sim.balance_report()
	check(report.window_complete and report.window_samples == 1801 and is_equal_approx(report.window_mean_coverage,coverage),"complete 30-second window")
	check(is_equal_approx(report.tstar_coverage,coverage) and report.tstar_alive_cells == 35 and is_equal_approx(report.tstar_retention,35.0/36.0),"exact tstar and retention")
	wall_alive = false
	sim._deliver(0.1)
	report = sim.balance_report()
	check(sim.ended and report.outcome == "defeat" and report.terminal_alive_cells == 35 and is_equal_approx(report.terminal_coverage,coverage) and report.first_wall_damage_event_tick == 8100,"terminal population before cleanup")
	check(sim.active_count() == 0 and sim.metrics.alive_cells == 0,"telemetry does not retain instances")
	wall_alive = true
	sim.clear()

func _reform_fixture() -> void:
	var sim := _fixture(3,3)
	var chosen: Array[Runtime] = []
	for id in sim.unit_ids():
		var u := sim.unit(id)
		if u.squad == 0 and u.definition.attack_mode == "melee" and chosen.size() < 4:
			chosen.append(u)
		else:
			sim.hit(id,10000.0,"physical",true)
	check(chosen.size() == 4,"local reform fixture")
	if chosen.size() != 4:
		sim.clear()
		return
	sim._cleanup()
	var legion: Dictionary = sim._legions[0]
	var strip: Rect2 = legion.strips[0]
	legion.initial_count = 4
	legion.original_losses = 0
	legion.front_ids = [chosen[0].instance_id,chosen[2].instance_id,chosen[3].instance_id]
	legion.vacancies.clear()
	var origin := strip.position.x
	chosen[0].rect.position = Vector2(origin,128)
	chosen[1].rect.position = Vector2(origin+64,64)
	chosen[2].rect.position = Vector2(origin+96,128)
	chosen[3].rect.position = Vector2(origin+128,128)
	for u in chosen:
		u.slot_x = u.rect.position.x
	var candidate := chosen[1]
	var before := candidate.rect.position.x
	sim.hit(chosen[0].instance_id,10000.0,"physical",true)
	check(legion.vacancies.size() == 1,"front casualty creates one vacancy")
	check(sim.step(),"reform tick")
	check(legion.state == "REFORM" and candidate.reform_x == origin and candidate.rect.position.x < before and candidate.rect.position.x > origin,"local reform across reachable multiple columns moves gradually")
	_geometry(sim,"reform stays inside lane geometry")
	sim.hit(chosen[2].instance_id,10000.0,"physical",true)
	check(sim.step() and legion.state == "BROKEN" and candidate.reform_x == INF,"half-loss cancels reform")
	_geometry(sim,"broken stays inside lane geometry")
	sim.clear()
	sim = _fixture(1,1)
	legion = sim._legions[0]
	var initial: int = legion.initial_count
	var front_ids: Array = legion.front_ids.duplicate()
	check(front_ids.size() == 12 and front_ids.size()*2 < initial,"original front reference")
	for id in front_ids:
		sim.hit(id,10000.0,"physical",true)
	check(sim.step() and legion.state == "BROKEN" and sim.active_count() > initial/2.0,"front collapse before half-loss")
	_geometry(sim,"front collapse geometry")
	sim.clear()
	sim = _fixture(8,3)
	var shield: Runtime = null
	var support: Runtime = null
	for id in sim.unit_ids():
		var u := sim.unit(id)
		if shield == null and u.definition.id == 20:
			shield = u
		if support == null and u.definition.id == 27:
			support = u
	check(shield != null and support != null,"screen preservation fixture")
	if shield != null and support != null:
		legion = sim._legions[0]
		var sq: int = shield.squad
		strip = legion.strips[sq]
		origin = strip.position.x
		shield.rect.position = Vector2(origin,96)
		support.squad = sq
		support.rect.position = Vector2(origin,32)
		var pair: Array[Runtime] = [shield,support]
		var vacancy := {"squad":sq,"rect":Rect2(origin+64,160,32,32)}
		legion.vacancies = [vacancy]
		sim._assign_reform(legion,pair,false)
		check(shield.reform_x == INF,"shield does not abandon existing support screen")
		support.rect.position.x = origin+96
		legion.vacancies = [vacancy]
		sim._assign_reform(legion,pair,false)
		check(shield.reform_x == origin+64,"unscreening shield can reform into free lane")
	sim.clear()

func _reference_axis(u: Runtime, delta: float, axis: int, peers: Array[Runtime], strip: Rect2, rear: float, front: float) -> Rect2:
	var r := u.rect
	if absf(delta) <= Sim.EPS:
		return r
	var lo := strip.position.x if axis == 0 else rear
	var hi := strip.end.x-r.size.x if axis == 0 else front-r.size.y
	var pos := r.position[axis]
	var target := minf(pos+delta,maxf(pos,hi)) if delta > 0 else maxf(pos+delta,minf(pos,lo))
	var cross := 1-axis
	for other in peers:
		if other == u:
			continue
		var o := other.rect
		if r.position[cross] >= o.end[cross]-Sim.EPS or r.end[cross] <= o.position[cross]+Sim.EPS:
			continue
		if delta > 0 and o.position[axis] >= r.end[axis]-Sim.EPS:
			target = minf(target,maxf(pos,o.position[axis]-r.size[axis]))
		elif delta < 0 and o.end[axis] <= pos+Sim.EPS:
			target = maxf(target,minf(pos,o.end[axis]))
	var p := r.position
	p[axis] = target
	return Rect2(p,r.size)

func _spatial_differential() -> void:
	var sim := _fixture(16,5,true)
	var rng := RandomNumberGenerator.new()
	rng.seed = 61729
	var legion: Dictionary = sim._legions[0]
	var exact := true
	var attempts := 0
	for squad in range(3):
		var grid: Dictionary = {}
		var peers: Array[Runtime] = []
		var strip: Rect2 = legion.strips[squad]
		for id in sim.unit_ids():
			var u := sim.unit(id)
			if u.squad == squad:
				peers.append(u)
				Sim._grid_put(grid,u,Sim._grid_rect(u.rect))
		for i in range(180):
			var u := peers[rng.randi_range(0,peers.size()-1)]
			var axis := rng.randi_range(0,1)
			var delta := rng.randf_range(-96.0,96.0)
			var target := _reference_axis(u,delta,axis,peers,strip,0.0,float(sim.profile.stop_y))
			sim._move_axis(u,delta,axis,grid,strip,0.0,float(sim.profile.stop_y),legion.request.sequence)
			exact = exact and target == u.rect
			attempts += 1
	check(exact and attempts == 540,"spatial movement matches exhaustive reference")
	_geometry(sim,"spatial differential geometry")
	var ids := sim.unit_ids()
	var point_grid := sim._center_grid(ids)
	var queries_ok := true
	for i in range(120):
		var center := Vector2(rng.randf_range(0,float(sim.profile.field_width)),rng.randf_range(0,float(sim.profile.stop_y)))
		var radius := rng.randf_range(0.0,250.0)
		var want: Array[int] = []
		var got: Array[int] = []
		for id in ids:
			if sim.unit(id).center().distance_squared_to(center) <= radius*radius:
				want.append(id)
		for u in sim._near_centers(point_grid,center,radius):
			got.append(u.instance_id)
		got.sort()
		queries_ok = queries_ok and got == want
	check(queries_ok,"spatial support radius matches exhaustive reference")
	sim._refresh_auras()
	var aura_ok := true
	for id in ids:
		var target := sim.unit(id)
		var expected := [false,false,false]
		for caster_id in ids:
			var caster := sim.unit(caster_id)
			if caster == target or caster.stopped(sim.now_tick) or not caster.stats.support_enabled:
				continue
			var ability := caster.definition.ability_profile
			var index := ["attack_aura","defense_aura","speed_aura"].find(ability.get("kind",""))
			if index >= 0 and caster.center().distance_squared_to(target.center()) <= pow(float(ability.radius),2):
				expected[index] = true
		aura_ok = aura_ok and expected == [target.attack_aura,target.defense_aura,target.speed_aura]
	check(aura_ok,"all aura results match exhaustive reference")
	sim.clear()

func _load_probe(count: int) -> void:
	var sim := Sim.new()
	check(sim.start(16,1234,_sink),"load probe start")
	var requests: Array[Dictionary] = []
	var first: Dictionary = sim._schedule[0]
	for i in range(count):
		var r := first.duplicate(true)
		r.sequence = i
		r.scheduled_tick = i
		requests.append(r)
	sim._schedule = requests
	for i in range(count):
		if not sim.step():
			check(false,"load probe admission")
			sim.clear()
			return
		var newest: Dictionary = sim._legions[-1]
		for id in newest.ids:
			var u := sim.unit(id)
			u.rect.position.y += float(count-i-1)*192.0
	check(sim.active_count() == 300*count,"load probe population "+str(count))
	_geometry(sim,"load probe start geometry")
	var samples: Array[int] = []
	sim.profile_ticks = true
	for i in range(150):
		if i == 30:
			sim.tick_costs.clear()
		var start_usec := Time.get_ticks_usec()
		if not sim.step():
			check(false,"load probe tick "+str(i))
			break
		var elapsed := Time.get_ticks_usec()-start_usec
		if i >= 30:
			samples.append(elapsed)
	_geometry(sim,"load probe end geometry")
	check(samples.size() == 120 and sim.active_count() == 300*count,"load probe completed "+str(count))
	if not samples.is_empty():
		samples.sort()
		print("LEGION_PERF units=",300*count," ticks=",samples.size()," p50_us=",samples[ceili(samples.size()*0.50)-1]," p95_us=",samples[ceili(samples.size()*0.95)-1]," p99_us=",samples[ceili(samples.size()*0.99)-1]," max_us=",samples[-1])
		var costs: Dictionary = {}
		for label in sim.tick_costs:
			costs[label] = float(sim.tick_costs[label])/float(samples.size())
		print("LEGION_PHASE_COST units=",300*count," mean_us=",JSON.stringify(costs))
	sim.clear()

func _run() -> void:
	_schedule_and_layouts()
	_admission_and_lifecycle()
	_damage_and_variants()
	_attacks_and_projectiles()
	_support_effects()
	_balance_metrics()
	_reform_fixture()
	_movement_states()
	_spatial_differential()
	_load_probe(1)
	_load_probe(3)
	print("LEGION checks=",checks," failures=",failures," layouts=",layout_count," large=",large_count," normal=",normal_count)
	if failures == 0:
		print("ARKANOID_LEGION_RUNTIME_OK")
	quit(0 if failures == 0 else 1)
