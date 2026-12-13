extends SceneTree
## Single-variable trial: existing vs dense body index; all production rules unchanged.
const Grid = preload("res://scripts/legion/spatial_grid.gd")
const Dense = preload("res://scripts/legion/spatial_grid_dense.gd")
const Runtime = preload("res://scripts/legion/battle_runtime.gd")
const Catalog = preload("res://scripts/legion/legion_catalog.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const Unit = preload("res://scripts/legion/enemy_state.gd")
var options: Dictionary = {}
var source := Catalog.new()
var checks := 0
var failures := 0

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var pair := arg.split("=",false,1)
		if pair.size() == 2:
			options[pair[0]] = pair[1]
	_run.call_deferred()

func _check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if failures <= 20:
			printerr("LEGION_GRID_FAIL ",name)

func _contract() -> void:
	var a := Grid.new()
	var b := Dense.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 67501
	var bodies: Dictionary = {}
	var sizes := [32,64,96,128,160]
	# Negative rows, mixed sizes and shield depth, initially disjoint.
	for i: int in range(150):
		var size := float(sizes[i % sizes.size()])
		var row := floori(float(i)/15.0)
		var p := Vector2(float(i%15)*180.0-360.0,float(row)*190.0-950.0)
		var rect := Rect2(p,Vector2(size,size*(1.125 if i%3==0 else 1.0)))
		bodies[1000+i] = rect
		a.put(1000+i,rect)
		b.put(1000+i,rect)
	for i: int in range(1600):
		var id := 1000+rng.randi_range(0,149)
		var rect: Rect2 = bodies[id]
		var axis := rng.randi_range(0,1)
		var delta := rng.randf_range(-80,80)
		var walls: Array[Rect2] = [Rect2(125,-600,16,250),Rect2(1450,400,64,80)]
		var allowed := a.clip_axis(rect,delta,axis,id,walls)
		var other := b.clip_axis(rect,delta,axis,id,walls)
		_check(allowed==other,"axis clip %d" % i)
		rect.position[axis] += allowed
		if i%17==0:
			# Shield removal shrinks geometry; no change of center.
			rect.size.y = rect.size.x
		if i%11==0:
			a.erase(id)
			b.erase(id)
		bodies[id]=rect
		a.put(id,rect)
		b.put(id,rect)
		var area := Rect2(rect.position+Vector2(rng.randf_range(-200,100),rng.randf_range(-200,100)),Vector2(rng.randf_range(0.01,300),rng.randf_range(0.01,300)))
		var expected: Array[int] = []
		for key: int in bodies:
			if area.intersects(bodies[key]):
				expected.append(key)
		expected.sort()
		_check(a.query(area)==expected and b.query(area)==expected,"sorted query oracle %d" % i)
		var unordered := b.query(area,false)
		unordered.sort()
		_check(unordered==expected,"unordered membership %d" % i)
		_check(a.vacant(area,id)==b.vacant(area,id),"vacant %d" % i)
		_check(a.query_centers(area,false)==b.query_centers(area,false),"center order %d" % i)
	# Thin overlaps and exact touches at positive and negative boundaries.
	a.clear()
	b.clear()
	for x: float in [-64.0,64.0]:
		var rect := Rect2(x-32.0,0,32.0005,32)
		a.put(1,rect)
		b.put(1,rect)
		var area := Rect2(x,0,1,1)
		_check(a.query(area)==[1] and b.query(area)==[1],"sliver")
		a.erase(1)
		b.erase(1)
		a.put(1,Rect2(x-32,0,32,32))
		b.put(1,Rect2(x-32,0,32,32))
		_check(a.vacant(area) and b.vacant(area),"touch")
		a.erase(1)
		b.erase(1)
	# High churn, large external UID and domain expansion.
	for i: int in range(1500):
		var id := 1000000000+i
		var rect := Rect2(-1024.0+float(i%16)*192,-768.0+float(i%12)*192,160,180)
		a.put(id,rect)
		b.put(id,rect)
		_check(a.query(rect)==b.query(rect) and b.query(rect)==[id],"reused slots %d" % i)
		a.erase(id)
		b.erase(id)
		_check(b.query(rect).is_empty(),"erase %d" % i)
	var storage := b.storage_stats()
	_check(storage.live_slots==0 and storage.live_memberships==0 and storage.slot_capacity==1 and storage.membership_capacity<=16,"pool bounded after churn")
	b.clear()
	_check(b.storage_stats().slot_capacity==0,"clear pool")
	print("LEGION_GRID_CONTRACT ",JSON.stringify({"checks":checks,"failures":failures,"storage":storage}))

func _fixture(count: int, dense: bool) -> Runtime:
	var model := Model.new()
	var field := BattlefieldDefinition.load_definition("winter")
	var runtime := Runtime.new()
	if not runtime.configure(source,field,16,model,501):
		return null
	if dense:
		runtime.enemies.grid = Dense.new()
	runtime.start()
	model.activate("battle")
	runtime.enemies.director.ended = true
	var roster := [37,49,38,41,48,26,40,33,42,35]
	var order: Array[int] = []
	for i: int in range(count):
		order.append(roster[i%roster.size()])
	if count>500:
		order.sort_custom(func(a: int,b: int) -> bool:
			var ar := float(source.enemies[a].action.get("range",32.0))
			var br := float(source.enemies[b].action.get("range",32.0))
			return a<b if ar==br else ar>br)
	for i: int in range(count):
		var row := floori(float(i)/62.0)
		var center := Vector2(16.0+float(i%62)*33.0,16.0+row*33.0)
		var u := Unit.new(100000+i,0,source.stats(order[i],16,32,false),32,false,center,0.0)
		if not field.enemy_field_rect().encloses(u.bounds()) or u.position.y>runtime.enemies.max_y(u)+0.001 or not runtime.enemies.grid.vacant(u.bounds()):
			runtime.model.set_world_adapter(Callable())
			return null
		runtime.enemies.units[u.uid]=u
		runtime.enemies.grid.put(u.uid,u.bounds())
	runtime.enemies.profile_enabled=true
	return runtime

func _digest(runtime: Runtime) -> String:
	# Native Variant serialization preserves float/vector precision; no rounded JSON.
	var states: Array = []
	var ids: Array = runtime.enemies.units.keys()
	ids.sort()
	for id: int in ids:
		var u: Unit = runtime.enemies.units[id]
		states.append([id,u.position,u.target_x,u.reforming_lane,u.hp,u.shield,u.barrier,u.age,u.cooldown,u.warning,u.attacking,u.support_clock,u.slow,u.slow_until,u.slow_effects,u.burn_next,u.burn_until,u.burn_damage,u.burn_interval,u.hit_flash,u.attack_bonus,u.speed_bonus,u.reduction,u.last_front])
	var data := [runtime.ticks,runtime.ended,runtime.won,runtime.rng.state,runtime.enemies.director.rng.state,runtime.enemies.kills,runtime.enemies.director.requested,runtime.enemies.director.admitted,runtime.enemies.director.expired,runtime.interceptions,runtime.damage_by_skill,runtime.balls,runtime.shots,runtime.areas,runtime.walls,runtime.defense,runtime.model.snapshot().hp,states]
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(var_to_bytes(data))
	return hash.finish().hex_encode()

func _stats(values: Array[float]) -> Dictionary:
	values.sort()
	var sum := 0.0
	for v: float in values:
		sum += v
	return {"mean":sum/values.size(),"p50":values[ceili(values.size()*0.5)-1],"p95":values[ceili(values.size()*0.95)-1],"p99":values[ceili(values.size()*0.99)-1],"max":values.back()}

func _bench(count: int, dense: bool, blocks: int) -> void:
	var sims: Array[float]=[]
	var moves: Array[float]=[]
	var auras: Array[float]=[]
	var digests: Array[String]=[]
	var memory := 0.0
	var storage: Dictionary={}
	var peak_balls := 0
	var peak_shots := 0
	# Five identical 120-tick windows give 600 measured ticks without changing
	# the original fixture's combat or sustaining count by artificially reviving units.
	for block: int in range(blocks):
		var runtime := _fixture(count,dense)
		if runtime==null:
			_check(false,"fixture")
			return
		var prev_move := 0
		var prev_aura := 0
		var ok := true
		for tick: int in range(120):
			var started := Time.get_ticks_usec()
			runtime.step()
			sims.append((Time.get_ticks_usec()-started)/1000.0)
			var move := int(runtime.enemies.profile_us.get("movement",0))
			var aura := int(runtime.enemies.profile_us.get("auras",0))
			moves.append((move-prev_move)/1000.0)
			auras.append((aura-prev_aura)/1000.0)
			prev_move=move
			prev_aura=aura
			ok = ok and runtime.enemies.units.size()==count and not runtime.ended
			peak_balls=maxi(peak_balls,runtime.balls.size())
			peak_shots=maxi(peak_shots,runtime.shots.size())
			memory=maxf(memory,Performance.get_monitor(Performance.MEMORY_STATIC))
		for u: Unit in runtime.enemies.units.values():
			ok=ok and runtime.field.enemy_field_rect().encloses(u.bounds()) and runtime.enemies.grid.vacant(u.bounds(),u.uid) and u.position.y<=runtime.enemies.max_y(u)+0.001
		_check(ok,"block %d retained count/geometry" % block)
		digests.append(_digest(runtime))
		if dense:
			storage=runtime.enemies.grid.storage_stats()
		runtime.model.set_world_adapter(Callable())
		runtime=null
	_check(digests.size()==blocks and digests.count(digests[0])==blocks,"repeat deterministic state")
	var result := {"count":count,"backend":"dense" if dense else "reference","seed":501,"blocks":blocks,"ticks":sims.size(),"simulation_ms":_stats(sims),"movement_ms":_stats(moves),"auras_ms":_stats(auras),"digest":digests[0],"digests":digests,"static_memory_peak_bytes":memory,"storage":storage,"peak_balls":peak_balls,"peak_shots":peak_shots,"checks":checks,"failures":failures}
	print("LEGION_GRID_AB ",JSON.stringify(result))

func _run() -> void:
	if not source.load_data():
		quit(1)
		return
	if options.get("--mode","contract")=="contract":
		_contract()
	else:
		var count := int(options.get("--count",1500))
		var backend := String(options.get("--backend","reference"))
		var blocks := int(options.get("--blocks",5))
		if not count in [500,750,1000,1500] or not backend in ["reference","dense"] or blocks<1:
			quit(1)
			return
		_bench(count,backend=="dense",blocks)
	if failures==0:
		print("ARKANOID_LEGION_GRID_AB_OK")
	quit(0 if failures==0 else 1)
