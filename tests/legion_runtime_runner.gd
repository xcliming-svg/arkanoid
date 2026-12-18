extends SceneTree
## V2 §§3–6. Production movement, admission, combat and broadphase regression.
const Profile = preload("res://scripts/world/stage_enemy_profile.gd")
const Layout = preload("res://scripts/world/legion_layout.gd")
const Runtime = preload("res://scripts/world/enemy_runtime.gd")
const Sim = preload("res://scripts/world/legion_simulation.gd")
const COUNTS := [11,15,16,19,29,28,30,35,29,32,38,43,42,42,50,47]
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
	var sim := _fixture(16,"E")
	var rng := RandomNumberGenerator.new()
	rng.seed = 61729
	var legion: Dictionary = sim._legions[0]
	var exact := true
	var attempts := 0
	for squad in range(1):
		var grid: Dictionary = {}
		var peers: Array[Runtime] = []
		var strip: Rect2 = legion.strips[squad]
		for id in sim.unit_ids():
			var u := sim.unit(id)
			if u.squad == squad:
				peers.append(u)
				Sim._grid_put(grid,u,Sim._grid_rect(u.rect))
		for i in range(540):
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
	sim.clear()

func _load_probe(count: int) -> void:
	var sim := Sim.new()
	check(sim.start(16,1234,_sink),"load probe start")
	var requests: Array[Dictionary] = []
	var first: Dictionary = sim._schedule[0]
	# Keep the original 300/900-unit stress population with valid V2 stats.
	first.units.clear()
	first.front_indices.clear()
	for j in range(300):
		var pos := Vector2((j%60)*32,floori(j/60.0)*32)
		first.units.append({"id":1,"variant":"N","squad":0,"size":32,"rect":Rect2(pos,Vector2(32,32)),"x":pos.x,"y":pos.y})
		if j>=240:
			first.front_indices.append(j)
	first.depth_px = 160
	first.nominal_cells = 300
	sim._queue.clear()
	sim._cursor = 0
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

func _fixture(n: int, formation: String) -> Sim:
	var sim := Sim.new()
	check(sim.start(n,42,_sink),"start")
	for row in sim._schedule:
		if row.formation==formation:
			sim._queue.clear()
			sim._queue.append(row)
			sim._cursor=sim._schedule.size()
			sim.now_tick=row.scheduled_tick
			sim._admit()
			break
	return sim

func _run() -> void:
	for stage in range(1,17):
		var profile := Profile.get_stage(stage)
		var rows := Profile.requests(stage,42)
		check(rows.size()==COUNTS[stage-1] and profile.boss_at_tick==60*DURATIONS[stage-1],"schedule")
		var sim := Sim.new()
		check(sim.start(stage,42,_sink) and sim.pending_count()==1,"time zero")
		sim.now_tick=rows[2].scheduled_tick
		check(sim.step() and sim.pending_count()==2 and sim.metrics.entered==1,"queued")
		var first: Array = sim.unit_ids()
		var one := sim.unit(first[0])
		var original := one.hp
		check(sim.hit(one.instance_id,1,"none",false,"contact") and not sim.hit(one.instance_id,1,"none",false,"contact"),"contact")
		sim.release_contact("contact")
		check(sim.hit(one.instance_id,1,"none",false,"contact") and one.hp<=original,"separation")
		for id in first:
			sim.hit(id,1e6,"physical",true)
		check(sim.step() and sim._legions[0].request.sequence==2 and sim.pending_count()==1,"FIFO")
		_geometry(sim,"geometry")
		check(sim.metrics.entry_delay_ticks>0 and sim.drain_deaths().size()==first.size() and sim.drain_deaths().is_empty(),"one death per instance")
		sim.clear()
	var sim := _fixture(1,"M")
	var group: Dictionary = sim._legions[0]
	var survivor := sim.unit(group.ids[0])
	for id in group.front_ids:
		sim.hit(id,1e6,"physical",false)
	sim.step()
	check(group.state=="BROKEN","original front")
	check(sim.slow(survivor.instance_id,0.4,60) and sim.stop(survivor.instance_id,4),"effects")
	var prior := survivor.rect
	for i in 4:
		sim.step()
	check(survivor.rect==prior,"stop")
	sim.step()
	check(survivor.motion.y>0 and survivor.motion.y<survivor.stats.individual_speed/60.0,"slow after stop")
	check(sim.knockback(survivor.instance_id,Vector2.UP,32),"knock")
	sim.step()
	_geometry(sim,"knockback")
	check(Sim.swept_circle(Vector2.ZERO,Vector2(10,0),Vector2(5,5),Vector2(5,-5),1)<0.5,"swept intercept")
	check(Sim.swept_circle(Vector2.ZERO,Vector2.ZERO,Vector2(5,5),Vector2(5,5),1)==INF,"stationary miss")
	sim.clear()
	_spatial_differential()
	_load_probe(1)
	_load_probe(3)
	print("LEGION checks=",checks," failures=",failures)
	if failures==0:
		print("ARKANOID_LEGION_RUNTIME_OK")
	quit(int(failures>0))
