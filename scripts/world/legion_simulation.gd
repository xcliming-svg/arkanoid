extends RefCounted
## Enemy-side 60 Hz world model. No SceneTree, economy, save or player-ball ownership.
## The caller owns wall HP and collision events. wall_sink(damage: float) -> bool
## returns false immediately when the wall dies. This model stops at that event.
const Profile = preload("res://scripts/world/stage_enemy_profile.gd")
const Data = preload("res://scripts/world/campaign_data.gd")
const Runtime = preload("res://scripts/world/enemy_runtime.gd")
const Catalog = preload("res://scripts/world/enemy_catalog.gd")
const DT := 1.0 / 60.0
const GAP := 32.0
const EPS := 0.001

var profile: Dictionary = {}
var now_tick := 0
var ended := true
var fault := ""
var outcome := ""
var metrics: Dictionary = {}
## Opt-in observation rule: never changes the normal campaign or a boss battle.
var exit_after_wall_attack := false
var wall_exits := 0
var boss_id := 0
var _candidate: Runtime
var _boss_events: Array[Dictionary] = []
var _guards: Array[int] = []
var _adds := 0
var _thresholds := 0
var _cycle := 0
var _motion := {}
var _support_used := false
var _basic_delay := 0
var _wall_sink: Callable
var fx_sink: Callable
var fx_wall_result: Dictionary = {}

func fx_event(kind: String, data: Dictionary) -> void:
	if fx_sink.is_valid():
		fx_sink.call(kind,data)

func _fx_hit(u: Runtime, hp_loss: float, element: String, context: Dictionary) -> void:
	if not fx_sink.is_valid():
		return
	var incoming: Vector2 = context.get("velocity",Vector2.ZERO)
	if incoming.is_finite() and not incoming.is_zero_approx():
		u.last_fx_velocity = incoming
	u.last_fx_element = element
	fx_event("hit",{"target_id":u.instance_id,"position":context.get("position",u.center()),"velocity":u.last_fx_velocity,"element":element,"skill":context.get("skill",""),"hp_loss":hp_loss,"absorbed":u.last_absorbed,"radius":12})
	if u.last_barrier_broken:
		fx_event("barrier_break",{"target_id":u.instance_id,"position":context.get("position",u.center()),"radius":u.rect.size.x*0.5})

func _fx_death(u: Runtime, cause: String) -> void:
	if fx_sink.is_valid():
		fx_event("death",{"target_id":u.instance_id,"position":u.center(),"rect":u.rect,"atlas":u.definition.atlas_rect(),"velocity":u.last_fx_velocity,"element":u.last_fx_element,"cause":cause,"radius":u.rect.size.x*0.5})
var _schedule: Array[Dictionary] = []
var _queue: Array[Dictionary] = []
var _cursor := 0
var _legions: Array[Dictionary] = []
var _units: Dictionary = {}
var _projectiles: Array[Dictionary] = []
var _splits: Array[Dictionary] = []
var _deaths: Array[Dictionary] = []
var _contacts: Dictionary = {}
var _next_id := 1
var _next_projectile := 1
var _next_pair_tick := 0
var _stepping := false
var _in_sink := false
var _cleanup_needed := false
var _blockade_until := 0
var _blockade_passed: Dictionary = {}
# Optional diagnostics only; disabled in gameplay.
var profile_ticks := false
var tick_costs: Dictionary = {}

func start(stage: int, seed: int, wall_sink: Callable) -> bool:
	if _stepping or not wall_sink.is_valid():
		return false
	var next := Profile.get_stage(stage)
	if next.is_empty():
		return false
	clear()
	profile = next
	_wall_sink = wall_sink
	_schedule = Profile.requests(stage,seed)
	metrics = {"boss_cells":0,"transition_cells":0,"damage_by_source":{},"wall_damage":0.0,"requested":0,"entered":0,"requested_cells":0,"entered_cells":0,"expired":0,"expired_cells":0,"kills":0,"split_children":0,"expired_split_parents":0,"peak_cells":0,"alive_cells":0,"coverage":0.0,"front":0.0,"wall_damage_events":0,"intercepted":0,"boss_kills":0,"entry_delay_ticks":0,
		"removed_cells":0,"split_child_cells":0,"peak_pending":0,"max_entry_delay_ticks":0,"peak_coverage":0.0,"peak_front":0.0,
		"tstar_tick":floori(2.0*float(profile.duration)/3.0)*60,"tstar_coverage":-1.0,"tstar_front":-1.0,"tstar_alive_cells":-1,"tstar_requested_cells":-1,
		"window_coverage_sum":0.0,"window_samples":0,"first_wall_damage_event_tick":-1,"boss_entry_tick":-1,"boss_death_tick":-1,
		"terminal_alive_cells":-1,"terminal_coverage":-1.0,"terminal_front":-1.0,"unrequested":0}
	now_tick = 0
	ended = false
	fault = ""
	outcome = ""
	_reserve_due()
	return true

func clear() -> void:
	if _stepping:
		return
	_release()
	boss_id = 0
	_basic_delay = 0
	_thresholds = 0
	_cycle = 0
	_late_turns = 0
	_support_used = false
	profile.clear()
	metrics.clear()
	tick_costs.clear()
	_deaths.clear()
	_wall_sink = Callable()
	exit_after_wall_attack = false
	wall_exits = 0
	_schedule.clear()
	_cursor = 0
	_next_id = 1
	_next_projectile = 1
	_next_pair_tick = 0
	ended = true

func _release() -> void:
	_candidate = null
	_guards.clear()
	_boss_events.clear()
	_motion.clear()
	_adds = 0
	_cleanup_needed = false
	_blockade_until = 0
	_blockade_passed.clear()
	_units.clear()
	_legions.clear()
	_queue.clear()
	_projectiles.clear()
	_splits.clear()
	_contacts.clear()

func _finish(reason: String) -> void:
	# Preserve real final population before releasing every runtime object.
	_sample(false)
	metrics.terminal_alive_cells = metrics.alive_cells
	metrics.terminal_coverage = metrics.coverage
	metrics.terminal_front = metrics.front
	metrics.unrequested = _schedule.size()-_cursor
	metrics.expired += _queue.size()
	metrics.expired_split_parents += _splits.size()
	for request in _queue:
		metrics.expired_cells += int(request.nominal_cells)
	ended = true
	outcome = reason
	_release()
	metrics.alive_cells = 0
	metrics.coverage = 0.0
	metrics.front = 0.0

func _fail(reason: String) -> void:
	fault = reason
	_finish("error")

func abort(reason: String) -> void:
	if not ended and not _in_sink:
		_fail(reason)

func pending_count() -> int:
	return _queue.size()

func active_count() -> int:
	return _units.size()

func projectile_count() -> int:
	return _projectiles.size()

func unit_ids() -> Array:
	var ids := _units.keys()
	ids.sort()
	return ids

func unit(id: int) -> Runtime:
	return _units.get(id) as Runtime

## Snapshot for renderer/diagnostics. No references to mutable internal containers.
func snapshot() -> Dictionary:
	var values: Array[Dictionary] = []
	var warnings: Array[Dictionary] = []
	for event in _boss_events:
		_preview(warnings,event.shots,event.due,event.get("fixed_origin",false))
		if event.has("follow"):
			_preview(warnings,event.follow,int(event.due)+Data.ticks(profile.boss.params.get("volley_gap_s",0.0)))
	for id in unit_ids():
		var u := unit(id)
		_preview(warnings,u.volley,u.windup_end)
		values.append({"effect":u.stats.effect,"front_active":u.front_reduction()>0 and now_tick>=u.exposed_until,"exposed":now_tick<u.exposed_until,"instance_id":id,"id":u.definition.id,"variant":u.variant,"legion":u.legion_id,"squad":u.squad,"rect":u.rect,"atlas":u.definition.atlas_rect(),"hp":u.hp,"max_hp":u.stats.max_hp,"barrier":u.innate_barrier_hp,"temp_barrier":u.temp_barrier_hp,"windup":u.windup_end >= 0,
			"charge_warning":(u.variant=="B" and not _motion.is_empty() and now_tick<=_motion.start) or u.charge_start >= 0 and now_tick <= u.charge_start and u.charge_until > u.charge_start,
			"motion":u.motion,"healing":now_tick < u.heal_flash_until,"slow":u.slow_strength if now_tick<u.slow_expiry else 0.0,"stopped":u.stopped(now_tick),"knock":u.knock_remaining,
			"boss_phase_two":u.boss_phase_two,"hit_flash":now_tick < u.hit_flash_until,"front_shield":u.definition.barrier=="front" or u.front_reduction()>0,"attack_aura":u.attack_buff>0,"defense_aura":u.defense_buff>0,"speed_aura":u.speed_buff>0})
	var groups: Array[Dictionary] = []
	for legion in _legions:
		groups.append({"id":legion.request.sequence,"state":legion.state,"strips":legion.strips.duplicate(),"bounds":_bounds(legion)})
	return {"phase":"boss" if boss_id else "normal","seconds":display_seconds(),"boss":boss_status(),"warnings":warnings,"tick":now_tick,"blockade_active":blockade_active(),"blockade_y":profile.get("blockade_y",0),"ended":ended,"outcome":outcome,"metrics":metrics.duplicate(true),"units":values,"legions":groups,"projectiles":_projectiles.duplicate(true),"pending":_queue.size(),"pending_split_parents":_splits.size()}

func _preview(out: Array[Dictionary], shots: Array, due: int, fixed: bool = false) -> void:
	for shot: Dictionary in shots:
		var u := unit(shot.owner)
		if u != null and not u.stopped(now_tick):
			out.append({"owner":shot.owner,"origin":shot.position if fixed else _shot_origin(u,shot),"angle":shot.angle,"ticks":maxi(0,due-now_tick)})

func boss_status() -> Dictionary:
	if not boss_id:
		return {}
	var u := unit(boss_id)
	var b: Dictionary = profile.boss
	var marks: Array = b.params.get("thresholds_pct",[b.trigger_hp_pct]).duplicate()
	if b.params.has("extra_at_pct"):
		marks.append(b.params.extra_at_pct)
	return {"instance_id":boss_id,"id":b.id,"name":b.name,"hp":u.hp if u else 0.0,"max_hp":b.hp,
		"shield":u.temp_barrier_hp+u.innate_barrier_hp if u else 0.0,"guards":_guards.size(),"thresholds":marks}

func drain_deaths() -> Array[Dictionary]:
	var result := _deaths.duplicate(true)
	_deaths.clear()
	return result

func slow(id: int, strength: float, ticks: int) -> bool:
	var u := unit(id)
	return not ended and not _in_sink and u != null and u.apply_slow(strength,ticks,now_tick)

func stop(id: int, ticks: int) -> bool:
	var u := unit(id)
	if ended or _in_sink or u == null or not u.apply_stop(ticks,now_tick):
		return false
	u.windup_end = -1
	u.charge_start = -1
	u.charge_until = -1
	if u.variant=="B":
		_cancel_body()
	elif u.variant=="G":
		_cancel_guard(u.instance_id)
	u.counter_pending = false
	u.follow_tick = -1
	u.volley.clear()
	if _aura(u) or u.variant=="G":
		_refresh_auras()
	return true

func knockback(id: int, direction: Vector2, distance: float) -> bool:
	var u := unit(id)
	var ok := not ended and not _in_sink and u != null and u.apply_knockback(direction,distance)
	if ok and not u.knock_remaining.is_zero_approx():
		fx_event("knock",{"position":u.center(),"velocity":direction,"radius":u.rect.size.x*0.35})
	return ok

func release_contact(contact: String) -> void:
	if not _in_sink:
		_contacts.erase(contact)

## External hit entry: use a stable contact key until separation; empty key is an
## independent hit (e.g. periodic skill). Actual collision detection is external.
func hit(id: int, amount: float, element: String, frontal: bool, contact: String = "", fx_context: Dictionary = {}) -> bool:
	var u := unit(id)
	if ended or _candidate != null or _in_sink or u == null or not is_finite(amount) or amount < 0.0:
		return false
	if not contact.is_empty():
		if _contacts.has(contact):
			return false
		_contacts[contact] = id
	var hp_loss := u.receive_damage(amount,element,frontal,now_tick)
	_fx_hit(u,hp_loss,element,fx_context)
	if amount > 0.0:
		u.hit_flash_until = now_tick + 6
	if u.dead:
		if u.instance_id == boss_id:
			_candidate = u
		else:
			_kill(u,element)
	elif u.instance_id == boss_id:
		_threshold_events(u)
	return true

func _kill(u: Runtime, cause: String) -> void:
	if u.emitted:
		return
	u.emitted = true
	_fx_death(u,cause)
	metrics.kills += 1
	var cells := floori(float(u.size)/32.0)
	metrics.removed_cells += cells*cells
	if u.variant == "B":
		metrics.boss_kills += 1
		metrics.boss_death_tick = now_tick
	_deaths.append({"instance_id":u.instance_id,"parent_id":u.parent_id,"id":u.definition.id,"variant":u.variant,"size":u.size,"stage":u.stage,"phase":u.phase,"cause":cause,"center":u.center(),"coin":int(u.stats.coin),"eligible":not u.variant in ["G","A"],"death_tick":now_tick})
	for key in _contacts.keys():
		if _contacts[key] == u.instance_id:
			_contacts.erase(key)
	if u.parent_id == 0:
		for legion in _legions:
			if legion.request.sequence == u.legion_id:
				legion.original_losses += 1
				break
	if u.variant == "S":
		_splits.append({"legion":u.legion_id,"squad":u.squad,"parent":u.instance_id,"id":u.definition.id,"rect":u.rect,"slot":u.slot})
	_units.erase(u.instance_id)
	if u.variant=="G":
		_guards.erase(u.instance_id)
		_cancel_guard(u.instance_id)
		var body := unit(boss_id)
		if profile.stage==10 and body != null and body.boss_phase_two:
			body.stop_expiry = maxi(body.stop_expiry,now_tick+Data.ticks(profile.boss.params.stun_s))
			_cancel_body()
	_cleanup_needed = true
	if _aura(u) or u.variant=="G":
		_refresh_auras()

func _live(legion: Dictionary) -> Array[Runtime]:
	var result: Array[Runtime] = []
	for id in legion.ids:
		var u := unit(id)
		if u != null:
			result.append(u)
	return result

## Bounds include reserved split parents until both children can enter.
func _bounds(legion: Dictionary) -> Vector2:
	var rear := INF
	var front := -INF
	for id in legion.ids:
		var u := unit(id)
		if u != null:
			rear = minf(rear,u.rect.position.y)
			front = maxf(front,u.rect.end.y)
	for split in _splits:
		if split.legion == legion.request.sequence:
			var r: Rect2 = split.rect
			rear = minf(rear,r.position.y)
			front = maxf(front,r.end.y)
	return Vector2(rear,front)

func _cleanup() -> void:
	if not _cleanup_needed:
		return
	_cleanup_needed = false
	for i in range(_legions.size()-1,-1,-1):
		var legion := _legions[i]
		var live := _live(legion)
		var previous_count: int = legion.ids.size()
		legion.ids = live.map(func(u: Runtime) -> int: return u.instance_id)
		if previous_count != live.size():
			legion.grids = []
		if live.is_empty() and _bounds(legion).x == INF:
			_legions.remove_at(i)

func display_seconds() -> int:
	var delta := now_tick-int(profile.get("boss_at_tick",0))
	return floori(delta/60.0) if boss_id != 0 else ceili(-delta/60.0)

func _spawn_special(id: int, variant: String, size: int, center: Vector2, side: int) -> Runtime:
	var u := Runtime.new()
	var request := {"stage":profile.stage,"phase":1,"sequence":-1,"seed":_schedule[0].seed}
	var r := Rect2(center-Vector2.ONE*size*0.5,Vector2.ONE*size)
	var placement := {"id":id,"variant":variant,"size":size,"rect":r,"x":r.position.x,"y":r.position.y,"side":side,"squad":0}
	if not u.configure(_next_id,0,request,placement,now_tick):
		_fail("bad boss or escort configuration")
		return null
	_units[_next_id] = u
	fx_event("spawn",{"position":u.center(),"radius":u.rect.size.x*0.4})
	_next_id += 1
	metrics.boss_cells += roundi(size*size/1024.0)
	return u

func _enter_boss() -> void:
	metrics.expired = _queue.size()
	metrics.expired_split_parents = _splits.size()
	for request in _queue:
		metrics.expired_cells += int(request.nominal_cells)
	metrics.transition_cells = metrics.alive_cells
	_queue.clear()
	_splits.clear()
	_units.clear()
	_contacts.clear()
	_legions.clear()
	_projectiles.clear()
	_blockade_passed.clear()
	_cleanup_needed = false
	var b: Dictionary = profile.boss
	var body := _spawn_special(b.id,"B",b.size_px,Vector2(profile.field_width*0.5,b.size_px*0.5),0)
	if ended:
		return
	boss_id = body.instance_id
	metrics.boss_entry_tick = now_tick
	if b.params.has("guard_id"):
		for side: int in [-1,1]:
			var guard := _spawn_special(b.params.guard_id,"G",32,body.center()+Vector2(side*b.params.guard_dx_px,0),side)
			if ended:
				return
			_guards.append(guard.instance_id)
	_refresh_auras()
	_sample(false)

func _reserve_due() -> void:
	while _cursor < _schedule.size() and int(_schedule[_cursor].scheduled_tick) <= now_tick:
		var request := _schedule[_cursor]
		_queue.append(request)
		metrics.requested += 1
		metrics.requested_cells += int(request.nominal_cells)
		_cursor += 1
	metrics.peak_pending = maxi(int(metrics.peak_pending),_queue.size())

func _admit() -> void:
	if _queue.is_empty():
		return
	var request := _queue[0]
	var depth := float(request.depth_px)
	if depth > float(profile.stop_y):
		_fail("legion deeper than enemy field")
		return
	# Admission is atomic; do not spawn an unexempt legion across an active line.
	if blockade_active() and depth > float(profile.blockade_y):
		return
	for legion in _legions:
		if _bounds(legion).x < depth + GAP - EPS:
			return
	var layout := request
	var fresh: Array[Runtime] = []
	for placement in layout.units:
		var u := Runtime.new()
		if not u.configure(_next_id + fresh.size(),0,request,placement,now_tick):
			_fail("invalid unit definition")
			return
		fresh.append(u)
	var ids: Array[int] = []
	for u in fresh:
		_units[u.instance_id] = u
		fx_event("spawn",{"position":u.center(),"radius":u.rect.size.x*0.4})
		ids.append(u.instance_id)
		if u.variant == "B":
			metrics.boss_entry_tick = now_tick
	var front_ids: Array[int] = []
	for index: int in request.front_indices:
		front_ids.append(ids[index])
	_next_id += fresh.size()
	_legions.append({"request":request,"entered_tick":now_tick,"ids":ids,"initial_count":ids.size(),"original_losses":0,"front_ids":front_ids,"strips":layout.strips,"state":"ADVANCE","grids":[]})
	_queue.pop_front()
	metrics.entered += 1
	metrics.entered_cells += int(request.nominal_cells)
	var delay := now_tick-int(request.scheduled_tick)
	metrics.entry_delay_ticks += delay
	metrics.max_entry_delay_ticks = maxi(int(metrics.max_entry_delay_ticks),delay)

func blockade_active() -> bool:
	return not ended and now_tick < _blockade_until

func activate_blockade(seconds: float) -> bool:
	if ended or _stepping or not is_finite(seconds) or seconds <= 0.0 or seconds > 6.0 or blockade_active():
		return false
	_blockade_until = now_tick + ceili(seconds * 60.0)
	_blockade_passed.clear()
	# A unit already crossing the line is exempt for this entire activation.
	for id in _units:
		if unit(id).rect.end.y > float(profile.blockade_y):
			_blockade_passed[id] = true
	return true

func _guide_exits_enabled() -> bool:
	return exit_after_wall_attack and boss_id == 0

func _front_limit() -> float:
	return float(profile.wall_top) if _guide_exits_enabled() else float(profile.stop_y)

func _cap(u: Runtime, front_limit: float) -> float:
	var limit := _front_limit()
	if not _guide_exits_enabled() and u.definition.attack_mode == "ranged" and not u.variant in ["B","G"]:
		limit = minf(limit,float(profile.wall_top) - u.attack_range(profile.wall_top,profile.season))
	if blockade_active() and not _blockade_passed.has(u.instance_id):
		limit = minf(limit,float(profile.blockade_y))
	return minf(limit,front_limit)

## Mutable broadphase per squad. Query only cells touched by the swept rect.
## Exact axis clipping below remains authoritative; reservations are checked separately.
const GRID_CELL := 32.0

static func _grid_rect(r: Rect2) -> Rect2i:
	var first := Vector2i(floori(r.position.x/GRID_CELL),floori(r.position.y/GRID_CELL))
	# Half-open storage avoids assigning a grid-aligned rect to an extra cell.
	var past := Vector2i(ceili(r.end.x/GRID_CELL),ceili(r.end.y/GRID_CELL))
	return Rect2i(first,(past-first).max(Vector2i.ONE))

static func _grid_put(grid: Dictionary, u: Runtime, cells: Rect2i) -> void:
	u.index_cells = cells
	u.index_rect = u.rect
	for y in range(cells.position.y,cells.end.y):
		for x in range(cells.position.x,cells.end.x):
			var key := Vector2i(x,y)
			if not grid.has(key):
				grid[key] = {}
			grid[key][u.instance_id] = u

static func _grid_erase(grid: Dictionary, id: int, cells: Rect2i) -> void:
	for y in range(cells.position.y,cells.end.y):
		for x in range(cells.position.x,cells.end.x):
			var key := Vector2i(x,y)
			if grid.has(key):
				grid[key].erase(id)
				if grid[key].is_empty():
					grid.erase(key)

static func _clip_axis(r: Rect2, other: Rect2, axis: int, delta: float, pos: float, target: float) -> float:
	var cross := 1-axis
	if r.position[cross] >= other.end[cross] - EPS or r.end[cross] <= other.position[cross] + EPS:
		return target
	if delta > 0 and other.position[axis] >= r.end[axis] - EPS:
		return minf(target,maxf(pos,other.position[axis]-r.size[axis]))
	if delta < 0 and other.end[axis] <= pos + EPS:
		return maxf(target,minf(pos,other.end[axis]))
	return target

func _move_axis(u: Runtime, delta: float, axis: int, grid: Dictionary, strip: Rect2, rear: float, front: float, legion_id: int) -> void:
	if absf(delta) <= EPS:
		return
	var r := u.rect
	var lo := strip.position.x if axis == 0 else rear
	var hi := strip.end.x - r.size.x if axis == 0 else front - r.size.y
	var pos := r.position[axis]
	var target := minf(pos + delta,maxf(pos,hi)) if delta > 0 else maxf(pos + delta,minf(pos,lo))
	if target == pos:
		return
	# Query the swept leading face; retain contacts on cell boundaries.
	var slab_start := r.position
	var slab_size := r.size
	if delta > 0:
		slab_start[axis] = r.end[axis]-EPS
		slab_size[axis] = target-pos+2.0*EPS
	else:
		slab_start[axis] = target-EPS
		slab_size[axis] = pos-target+2.0*EPS
	var cross := 1-axis
	slab_start[cross] += EPS*0.5
	slab_size[cross] -= EPS
	var area := _grid_rect(Rect2(slab_start,slab_size))
	for y in range(area.position.y,area.end.y):
		for x in range(area.position.x,area.end.x):
			var bucket: Dictionary = grid.get(Vector2i(x,y),{})
			for id in bucket:
				if id != u.instance_id:
					var other: Runtime = bucket[id]
					target = _clip_axis(r,other.rect,axis,delta,pos,target)
					if target == pos:
						return
	for split in _splits:
		if split.legion == legion_id and split.squad == u.squad:
			target = _clip_axis(r,split.rect,axis,delta,pos,target)
	if target == pos:
		return
	var moved := r.position
	moved[axis] = target
	var next := Rect2(moved,r.size)
	var previous_cells := u.index_cells if u.index_rect == r else _grid_rect(r)
	var next_cells := _grid_rect(next)
	if previous_cells != next_cells:
		_grid_erase(grid,u.instance_id,previous_cells)
		_grid_put(grid,u,next_cells)
	u.rect = next
	u.index_rect = next
	u.index_cells = next_cells

func _front_collapsed(legion: Dictionary) -> bool:
	if legion.front_ids.is_empty() or int(legion.original_losses) == 0:
		return false
	for id in legion.front_ids:
		if _units.has(id):
			return false
	return true

func _advance() -> void:
	var front := _front_limit()
	for i in range(_legions.size()):
		var legion := _legions[i]
		var live := _live(legion)
		var rear := 0.0 if i+1 == _legions.size() else maxf(0.0,_bounds(_legions[i+1]).y+GAP)
		if int(legion.original_losses)*2 >= int(legion.initial_count) or _front_collapsed(legion):
			legion.state = "BROKEN"
		var rebuild: bool = legion.grids.is_empty()
		if rebuild:
			legion.grids = [{}]
		var grid: Dictionary = legion.grids[0]
		for u in live:
			if rebuild or u.index_rect != u.rect:
				if not rebuild:
					_grid_erase(grid,u.instance_id,u.index_cells)
				_grid_put(grid,u,_grid_rect(u.rect))
		live.sort_custom(func(a: Runtime,b: Runtime) -> bool:
			if a.rect.end.y == b.rect.end.y:
				return a.instance_id < b.instance_id
			return a.rect.end.y > b.rect.end.y)
		for u in live:
			u.motion = Vector2.ZERO
			if u.stopped(now_tick):
				continue
			var prior := u.rect.position
			var cap := _cap(u,front)
			var speed := float(u.stats.individual_speed if legion.state=="BROKEN" else legion.request.speed_px_s)
			var slow := maxf(0.1,1.0-u.slow_strength)
			speed *= (1.0+u.speed_buff)*slow
			var a := u.stats
			if a.effect=="광폭" and u.hp*100 < a.max_hp*a.below_hp_pct:
				speed *= a.speed_mult
			var strip: Rect2 = legion.strips[0]
			var wing: bool = legion.request.formation=="X" and u.role_slot in ["a","b"] and u.side!=0
			# Half-field limits apply to skill knockback as well as normal wing motion.
			if wing:
				var middle := float(profile.field_width)*0.5
				strip = Rect2(0 if u.side<0 else middle,strip.position.y,middle,strip.size.y)
			if not u.knock_remaining.is_zero_approx():
				var move := u.knock_remaining.limit_length(float(a.individual_speed)*DT)
				_move_axis(u,move.x,0,grid,strip,rear,cap,u.legion_id)
				_move_axis(u,move.y,1,grid,strip,rear,cap,u.legion_id)
				u.knock_remaining -= move
				u.motion = u.rect.position-prior
				continue
			if a.effect=="좌우 이동" or wing:
				var cycle: float = legion.request.wing_cycle_s if wing else a.cycle_s
				var amplitude: float = a.get("amplitude_px",legion.request.get("wing_amplitude_px",12))
				var angle := TAU*float(now_tick-u.entered_tick+1)/float(Data.ticks(cycle))
				var desired := u.slot_x + u.side*amplitude*sin(angle)*slow
				if wing:
					var middle := float(profile.field_width)*0.5
					desired = minf(desired,middle-u.size) if u.side<0 else maxf(desired,middle)
				_move_axis(u,desired-prior.x,0,grid,strip,rear,cap,u.legion_id)
			var travel := speed*DT
			var charging := false
			if a.has("dash_px") and u.variant != "B":
				if now_tick >= u.next_ability_tick:
					u.charge_start = now_tick+Data.ticks(a.get("warning_s",a.windup_s))
					u.charge_until = u.charge_start+Data.ticks(a.get("dash_s",1.1))
					u.next_ability_tick = now_tick+Data.ticks(a.interval_s) if a.has("interval_s") else 0x7fffffff
				if u.charge_start >= 0 and now_tick < u.charge_until:
					charging = now_tick >= u.charge_start
					travel = float(a.dash_px)*slow/(u.charge_until-u.charge_start) if charging else 0.0
			if not charging and u.charge_lead > 0.0:
				var wait := minf(travel,u.charge_lead)
				travel -= wait
				u.charge_lead -= wait
			_move_axis(u,travel,1,grid,strip,rear,cap,u.legion_id)
			u.motion = u.rect.position-prior
			if charging:
				if legion.state != "BROKEN":
					u.charge_lead += maxf(0.0,u.motion.y-speed*DT)
				if now_tick+1 == u.charge_until and a.effect=="돌격 뒤 1발":
					u.counter_pending = true
		var bounds := _bounds(legion)
		if bounds.x != INF:
			front = bounds.x-GAP

func _eligible(u: Runtime) -> bool:
	if u.stopped(now_tick) or u.definition.attack_mode == "support":
		return false
	if not _guide_exits_enabled() and u.definition.attack_mode == "ranged":
		return float(profile.wall_top) - u.rect.end.y <= u.attack_range(profile.wall_top,profile.season) + EPS
	if u.variant=="G":
		var body := unit(boss_id)
		if profile.stage!=8 or body==null or body.dead or body.rect.end.y+EPS<profile.wall_top-body.stats.attack_range_px:
			return false
		if absf(u.center().y-body.center().y)>EPS:
			return false
	elif u.rect.end.y < _front_limit()-EPS:
		return false
	for other_id in _units:
		var other := unit(other_id)
		if other != u and other.rect.position.y >= u.rect.end.y-EPS and other.rect.position.x < u.rect.end.x-EPS and other.rect.end.x > u.rect.position.x+EPS:
			return false
	return true

func _deliver(amount: float, source: String = "melee", location: Vector2 = Vector2.INF) -> void:
	if ended or amount <= 0.0:
		return
	metrics.wall_damage_events += 1
	metrics.wall_damage += amount
	metrics.damage_by_source[source] = float(metrics.damage_by_source.get(source,0))+amount
	if int(metrics.first_wall_damage_event_tick) < 0:
		metrics.first_wall_damage_event_tick = now_tick
	_in_sink = true
	fx_wall_result.clear()
	var alive: Variant = _wall_sink.call(amount)
	_in_sink = false
	if fx_sink.is_valid() and not fx_wall_result.is_empty():
		var payload := fx_wall_result.duplicate()
		payload.position = Vector2(location.x if location.is_finite() else float(profile.field_width)*0.5,float(profile.wall_top))
		payload.radius = 12.0
		fx_event("wall",payload)
	if not alive is bool:
		_fail("wall sink must return bool")
	elif not alive:
		_finish("defeat")

# A telegraph owns its phase and shots until the entire volley can launch.
func _cancel_body() -> void:
	# Cancel the body-owned windup and follow-ups. A guard volley whose link
	# has already begun remains its own attack; only its owner can cancel it.
	var pending: Array[Dictionary] = []
	for event in _boss_events:
		if event.kind=="guard":
			pending.append(event)
		elif event.kind=="main" and event.get("guards_first",false) and not event.shots.is_empty():
			pending.append({"kind":"guard","due":event.due,"shots":event.shots})
		elif event.kind=="main" and profile.stage==14 and not event.follow.is_empty():
			pending.append({"kind":"guard","due":event.due,"shots":event.follow})
	_boss_events = pending
	_motion.clear()
	var b := unit(boss_id)
	if b != null:
		b.windup_end = -1

func _cancel_guard(id: int) -> void:
	for event in _boss_events:
		for key in ["shots","follow"]:
			if event.has(key):
				event[key] = event[key].filter(func(item: Dictionary) -> bool: return item.owner!=id)

func _threshold_events(body: Runtime) -> void:
	var p: Dictionary = body.stats.params
	match body.stage:
		5:
			while _thresholds < p.thresholds_pct.size() and body.hp*100 <= body.stats.max_hp*p.thresholds_pct[_thresholds]:
				_thresholds += 1
				_adds += 1
		8:
			if body.boss_phase_two and not body.triggered:
				body.triggered = true
				_motion = {"start":now_tick+60,"from":body.rect.position.y,"length":Data.ticks(p.dash_s),"distance":p.dash_px,"back":0}
		16:
			if body.hp*100 <= body.stats.max_hp*p.extra_at_pct and not body.triggered:
				body.triggered = true
				_boss_events.append({"due":now_tick+Data.ticks(p.extra_delay_s),"kind":"extra","shots":_shots(body,body.stats.angles_deg)})

func _pair_active() -> bool:
	return _guards.size()==2 and not unit(_guards[0]).stopped(now_tick) and not unit(_guards[1]).stopped(now_tick)

func _advance_boss() -> void:
	var b := unit(boss_id)
	var p: Dictionary = b.stats.params
	var base := float(profile.wall_top)-float(b.stats.attack_range_px)-b.size
	var before := b.rect.position
	var age := now_tick-b.entered_tick+1
	var moving: bool = not _motion.is_empty() and now_tick>=_motion.start
	var cap := _cap(b,profile.stop_y)-b.size
	if not b.stopped(now_tick):
		if not b.knock_remaining.is_zero_approx():
			var knock := b.knock_remaining.limit_length(b.stats.individual_speed*DT)
			b.rect.position.y = clampf(before.y+knock.y,0,cap)
			b.knock_remaining -= knock
		elif moving:
			var elapsed := now_tick-int(_motion.start)+1
			var length := int(_motion.length)
			var back := int(_motion.back)
			if elapsed <= length:
				var speed := float(_motion.distance)/length
				b.rect.position.y = minf(cap,before.y+speed*(1.0-b.slow_strength))
				_motion.peak = b.rect.position.y
			elif back>0:
				b.rect.position.y = minf(cap,lerpf(_motion.get("peak",before.y),_motion.from,clampf(float(elapsed-length)/back,0,1)))
			if elapsed >= length+back:
				_motion.clear()
		elif before.y < base:
			b.rect.position.y = minf(minf(cap,base),before.y+float(b.stats.speed_px_s)*DT*(1.0-b.slow_strength))
	b.motion = b.rect.position-before
	var offset := float(p.get("guard_dx_px",0))
	var guard_return := false
	if b.stage==11:
		var cycle := Data.ticks(p.cycle_s)
		offset += p.move_px*0.5*(1.0-cos(TAU*float(age%cycle)/cycle))
		guard_return = age%cycle==0
	if b.stage==12 and age%Data.ticks(p.interval_s)==0 and _pair_active():
		b.temp_barrier_hp = b.stats.max_hp*p.barrier_pct/100.0
		b.barrier_expiry = now_tick+Data.ticks(p.interval_s)
	for id in _guards:
		var guard := unit(id)
		var origin := guard.rect.position
		if not guard.stopped(now_tick):
			var target := b.center()+Vector2(guard.side*offset,0)-guard.rect.size*0.5
			if not guard.knock_remaining.is_zero_approx():
				var knock := guard.knock_remaining.limit_length(guard.stats.individual_speed*DT)
				guard.knock_remaining -= knock
				target = origin+knock
			elif guard.slow_strength>0.0 or origin.distance_to(target)>maxf(4.0,b.motion.length()+2.0):
				var speed := maxf(float(guard.stats.individual_speed),b.motion.length()/DT)
				target = origin.move_toward(target,speed*DT*(1.0-guard.slow_strength))
			target.x = clampf(target.x,0,profile.field_width-guard.size)
			target.y = clampf(target.y,0,maxf(0,_cap(guard,profile.stop_y)-guard.size))
			# Never overlap the body, even when a guard is knocked toward it.
			target.x = minf(target.x,b.rect.position.x-guard.size) if guard.side<0 else maxf(target.x,b.rect.end.x)
			guard.rect.position = target
		guard.motion = guard.rect.position-origin
	if guard_return and b.boss_phase_two and not _support_used and _pair_active():
		var returned := true
		for id in _guards:
			var guard := unit(id)
			returned = returned and guard.center().distance_to(b.center()+Vector2(guard.side*p.guard_dx_px,0))<=EPS
		if returned:
			b.innate_barrier_hp = b.stats.max_hp*p.shield_pct/100.0
			_support_used = true
	if b.stage==5:
		_advance_adds(b,p)

func _advance_adds(b: Runtime, p: Dictionary) -> void:
	var grid := {}
	var adds: Array[Runtime] = []
	for id in _units:
		var u := unit(id)
		_grid_put(grid,u,_grid_rect(u.rect))
		if u.variant=="A":
			adds.append(u)
	for u in adds:
		if u.stopped(now_tick):
			continue
		var origin := u.rect.position
		var field := Rect2(0,0,profile.field_width,profile.stop_y)
		var cap := _cap(u,profile.stop_y)
		var move: float = u.stats.speed_px_s*DT*(1.0-u.slow_strength)
		var x := origin.x
		if not u.knock_remaining.is_zero_approx():
			var delta := u.knock_remaining.limit_length(move)
			x += delta.x
			move = delta.y
			u.knock_remaining -= delta
		elif u.stats.effect=="좌우 이동":
			x = u.slot_x + u.side*float(u.stats.amplitude_px)*sin(TAU*(now_tick-u.entered_tick)/Data.ticks(u.stats.cycle_s))
		_move_axis(u,x-origin.x,0,grid,field,0,cap,-1)
		_move_axis(u,move,1,grid,field,0,cap,-1)
		u.motion = u.rect.position-origin
	if _adds<=0 or b.dead:
		return
	var places: Array[Vector2] = []
	for side: int in [-1,1]:
		var center := b.center()+Vector2(side*p.pair_dx_px,0)
		var rect := Rect2(center-Vector2(16,16),Vector2(32,32))
		if blockade_active() and rect.end.y > profile.blockade_y:
			return
		for u in adds:
			if rect.intersects(u.rect):
				return
		places.append(center)
	for i in range(2):
		_spawn_special(p.add_id,"A",32,places[i],i*2-1)
	_adds -= 1

func _guard_shots() -> Array:
	var result := []
	for id in _guards:
		var u := unit(id)
		if not u.stopped(now_tick) and u.stats.has("angles_deg"):
			result.append_array(_shots(u,u.stats.angles_deg))
	return result

func _telegraph(b: Runtime) -> void:
	var p: Dictionary = b.stats.params
	var late := b.boss_phase_two
	var phase := int(late)
	var turn := _cycle+1
	var shots := _shots(b,b.stats.angles_deg)
	var extra := false
	var due := now_tick+maxi(Data.ticks(Data.rules().fire.boss_warning_min_s),b.windup_ticks())
	if b.stage==2 or (b.stage==13 and turn%int(p.every)==0):
		var times := 2 if b.stage==2 and late else 1
		var length := Data.ticks(p.dash_s)*times
		_motion = {"start":due,"from":b.rect.position.y,"length":length,"distance":p.dash_px*times,"back":Data.ticks(p.return_s)}
		due += length-1
		if b.stage==13 and late:
			shots.append_array(_shots(b,p.extra_deg))
	match b.stage:
		4:
			extra = turn%int(p.every[phase])==0
			if extra:
				shots.append_array(_shots(b,p.extra_deg))
		6:
			if turn%int(p.every[phase])==0:
				shots[0].split = true
		9:
			shots.clear()
			var outward := late and _late_turns%2==1
			for side: int in [-1,1]:
				shots.append(_shot(b,side*float(p.angle_deg)*(-1 if outward else 1),side*p.origin_dx_px))
		15:
			if turn%int(p.every[phase])==0:
				for shot: Dictionary in shots:
					if shot.angle==0:
						shot.delay = Data.ticks(p.delay_s)
	var guards := _guard_shots() if b.stage in [14,16] else []
	var first_guards := b.stage==16 and not late and not guards.is_empty()
	if first_guards:
		var swap := shots
		shots = guards
		guards = swap
	b.windup_end = due
	_boss_events.append({"kind":"main","due":due,"shots":shots,"late":late,"extra":extra,"follow":guards,"guards_first":first_guards})

var _late_turns := 0

func _boss_attacks() -> void:
	var b := unit(boss_id)
	var p: Dictionary = b.stats.params
	var linked := _boss_events.any(func(e: Dictionary) -> bool: return e.kind in ["guard","main_body"] or e.kind=="extra" and b.stage==1)
	if not b.stopped(now_tick) and not linked and b.windup_end<0 and now_tick>=b.next_attack_tick and b.rect.end.y+EPS>=profile.wall_top-b.stats.attack_range_px and _motion.is_empty():
		_telegraph(b)
	var events := _boss_events.duplicate()
	events.sort_custom(func(x: Dictionary,y: Dictionary) -> bool:
		var x_body: bool = x.shots.any(func(shot: Dictionary) -> bool: return shot.owner==boss_id)
		var y_body: bool = y.shots.any(func(shot: Dictionary) -> bool: return shot.owner==boss_id)
		return x_body and not y_body)
	for event: Dictionary in events:
		var shots: Array = event.shots
		for i in range(shots.size()-1,-1,-1):
			var owner := unit(shots[i].owner)
			if owner==null or owner.stopped(now_tick):
				shots.remove_at(i)
			elif not event.get("fixed_origin",false):
				shots[i].position = _shot_origin(owner,shots[i])
		if now_tick < event.due:
			continue
		# If all pre-launch guards vanished, launch the already-telegraphed body now.
		if event.kind=="main" and event.guards_first:
			if shots.is_empty():
				shots = event.follow
				event.guards_first = false
				event.follow = []
				for shot in shots:
					shot.position = _shot_origin(b,shot)
			else:
				if not _fire(shots):
					return
				_boss_events.erase(event)
				_boss_events.append({"kind":"main_body","due":now_tick+Data.ticks(p.volley_gap_s),"shots":event.follow,"late":event.late,"extra":event.extra,"follow":[],"guards_first":false})
				continue
		if not _fire(shots):
			return
		_boss_events.erase(event)
		if not event.kind in ["main","main_body"]:
			continue
		b.windup_end = -1
		b.next_attack_tick = now_tick+b.period_ticks()
		_cycle += 1
		_late_turns += int(event.late)
		if event.late:
			match b.stage:
				1:
					_boss_events.append({"kind":"extra","due":now_tick+Data.ticks(p.extra_delay_s),"shots":shots.duplicate(true),"fixed_origin":true})
				3,14:
					b.expose(now_tick,p.open_s,1.0)
				4:
					if event.extra:
						b.expose(now_tick,p.exposed_s,p.incoming_mult)
		if not event.follow.is_empty():
			var follow: Array = event.follow.filter(func(item: Dictionary) -> bool: return unit(item.owner)!=null and not unit(item.owner).stopped(now_tick))
			for shot in follow:
				shot.position = _shot_origin(unit(shot.owner),shot)
			if b.stage==14 and _fire(follow):
				continue
			_boss_events.append({"kind":"extra" if event.guards_first else "guard","due":now_tick+Data.ticks(p.get("volley_gap_s",0)),"shots":follow})

func _capacity() -> int:
	var count := _projectiles.size()
	for shot in _projectiles:
		count += int(shot.get("split",false))
	return int(profile.bullet_limit)-count

func _shot(u: Runtime, angle: float, dx: float = 0.0) -> Dictionary:
	var body := u.variant=="B"
	var radius := float(u.stats.projectile_radius_px if body else Data.rules().fire.bullet_radius_px)
	var origin := Vector2(u.center().x+dx,u.rect.end.y+radius)
	return {"owner":u.instance_id,"position":origin,"origin_dx":dx,"angle":angle,"radius":radius,"split":false,
		"velocity":Vector2.DOWN.rotated(deg_to_rad(angle))*float(u.stats.projectile_speed_px_s),
		"damage":float(u.stats.damage),"element":"siege" if body else "magic"}

func _shot_origin(u: Runtime, shot: Dictionary) -> Vector2:
	return Vector2(u.center().x+float(shot.get("origin_dx",0)),u.rect.end.y+float(shot.radius))

func _shots(u: Runtime, angles: Array) -> Array:
	var result := []
	for angle: float in angles:
		result.append(_shot(u,angle))
	return result

func _fire(batch: Array) -> bool:
	var needed := 0
	for shot: Dictionary in batch:
		needed += 1+int(shot.split)
	if needed > _capacity():
		return false
	for item: Dictionary in batch:
		var shot := item.duplicate(true)
		var owner := unit(shot.owner)
		shot.damage *= 1.0+owner.attack_buff
		if shot.split:
			shot.split_y = lerpf(shot.position.y,float(profile.wall_top)-shot.radius,profile.boss.params.split_at_fraction)
		shot.id = _next_projectile
		shot.launch_tick = now_tick
		shot.expires = now_tick+Data.ticks((float(profile.wall_top)+64.0)/shot.velocity.y+1)
		_projectiles.append(shot)
		fx_event("launch",{"position":shot.position,"velocity":shot.velocity,"radius":shot.radius})
		_next_projectile += 1
	return true

## Guide-only departures: no death event, currency, split children, or boss rewards.
func _exit_at_wall(u: Runtime) -> void:
	if not _guide_exits_enabled() or not _units.has(u.instance_id) or u.rect.end.y < _front_limit()-EPS:
		return
	for key in _contacts.keys():
		if _contacts[key] == u.instance_id:
			_contacts.erase(key)
	_blockade_passed.erase(u.instance_id)
	var cells := floori(float(u.size)/32.0)
	metrics.removed_cells += cells*cells
	wall_exits += 1
	if u.parent_id == 0:
		for legion in _legions:
			if legion.request.sequence == u.legion_id:
				legion.original_losses += 1
				break
	_units.erase(u.instance_id)
	_cleanup_needed = true
	if _aura(u):
		_refresh_auras()

func _attacks() -> void:
	if _guide_exits_enabled():
		for id in unit_ids():
			var support := unit(id)
			if support.definition.attack_mode == "support" and support.rect.end.y >= _front_limit()-EPS:
				_exit_at_wall(support)
	var ready: Array[Runtime] = []
	var volleys := {}
	for id in unit_ids():
		var u := unit(id)
		if u.variant=="B" or (u.variant=="G" and profile.stage!=8) or u.stopped(now_tick):
			continue
		if u.counter_pending and _fire(_shots(u,u.stats.angles_deg)):
			u.counter_pending = false
		if not _eligible(u):
			u.windup_end = -1
			u.volley.clear()
			continue
		if u.follow_tick >= 0 and now_tick >= u.follow_tick:
			u.follow_tick = -1
			_deliver(u.stats.damage*u.stats.damage_mult*(1.0+u.attack_buff),"melee",u.center())
			if ended:
				return
		if u.windup_end < 0 and now_tick >= u.next_attack_tick:
			if u.definition.attack_mode=="ranged":
				ready.append(u)
				continue
			u.windup_end = now_tick+u.windup_ticks()
			u.last_attack_start = now_tick
		if u.windup_end < 0 or now_tick < u.windup_end:
			continue
		if u.definition.attack_mode=="ranged":
			var pair_key := Vector2i(u.legion_id,u.pair)
			if not volleys.has(pair_key):
				volleys[pair_key] = []
			volleys[pair_key].append(u)
			continue
		u.windup_end = -1
		u.next_attack_tick = now_tick+u.period_ticks()
		var damage := float(u.stats.damage)*(1.0+u.attack_buff)
		if u.stats.effect=="충돌 후 정지":
			damage *= u.stats.damage_mult
			u.stop_expiry = now_tick+Data.ticks(u.stats.pause_s)
		if u.stats.effect=="두 번째 타격" and not u.triggered:
			u.triggered = true
			u.follow_tick = now_tick+Data.ticks(u.stats.delay_s)
		_deliver(damage,"melee",u.center())
		if ended:
			return
		if _guide_exits_enabled():
			_exit_at_wall(u)
	for group: Array in volleys.values():
		var batch := []
		for u: Runtime in group:
			for shot in u.volley:
				shot.position = _shot_origin(u,shot)
			batch.append_array(u.volley)
		if _fire(batch):
			for u: Runtime in group:
				u.volley.clear()
				u.windup_end = -1
				u.next_attack_tick = now_tick+u.period_ticks()
				if _guide_exits_enabled():
					_exit_at_wall(u)
	if now_tick < _next_pair_tick or ready.is_empty():
		return
	var center := float(profile.field_width)*0.5
	ready.sort_custom(func(a: Runtime,b: Runtime) -> bool:
		if a.last_attack_start != b.last_attack_start:
			return a.last_attack_start < b.last_attack_start
		var diff := absf(a.center().x-center)-absf(b.center().x-center)
		return a.instance_id < b.instance_id if diff==0 else diff<0)
	var first := ready[0]
	for u in ready:
		if u.legion_id==first.legion_id and u.pair==first.pair:
			u.volley = _shots(u,u.stats.angles_deg)
			u.last_attack_start = now_tick
			u.windup_end = now_tick+u.windup_ticks()
	_next_pair_tick = now_tick+Data.ticks(Data.rules().fire.pair_delay_s)

## Point grid for support radii; rebuilt from the current world positions.
## Radius tests remain exact, so bucket size does not change targeting.
const SUPPORT_GRID_CELL := 128.0

static func _center_key(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x/SUPPORT_GRID_CELL),floori(point.y/SUPPORT_GRID_CELL))

func _center_grid(ids: Array) -> Dictionary:
	var grid: Dictionary = {}
	for id in ids:
		var u := unit(id)
		var key := _center_key(u.center())
		if not grid.has(key):
			grid[key] = []
		grid[key].append(u)
	return grid

func _near_centers(grid: Dictionary, center: Vector2, radius: float) -> Array[Runtime]:
	var out: Array[Runtime] = []
	var first := _center_key(center-Vector2.ONE*radius)
	var last := _center_key(center+Vector2.ONE*radius)
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			for u: Runtime in grid.get(Vector2i(x,y),[]):
				if center.distance_squared_to(u.center()) <= radius*radius:
					out.append(u)
	return out

func _aura(u: Runtime) -> bool:
	return u.stats.effect in ["공격력 증가","피해 감소","속도 증가","양옆 공격 강화","양옆 가속"]

func _targets(grid: Dictionary, caster: Runtime) -> Array[Runtime]:
	var a := caster.stats
	var targets := _near_centers(grid,caster.center(),a.get("radius_px",a.heal_range_px))
	targets.erase(caster)
	targets.sort_custom(func(x: Runtime,y: Runtime) -> bool:
		var diff := x.hp*float(y.stats.max_hp)-y.hp*float(x.stats.max_hp)
		return x.instance_id<y.instance_id if diff==0 else diff<0)
	targets.resize(mini(targets.size(),a.get("max_targets",targets.size())))
	return targets

func _refresh_auras() -> void:
	var casters: Array[Runtime] = []
	for id in _units:
		var u := unit(id)
		u.attack_buff = 0
		u.defense_buff = 0
		u.speed_buff = 0
		if u.variant!="G" and not u.stopped(now_tick) and _aura(u):
			casters.append(u)
	if boss_id and profile.stage==10 and _pair_active():
		unit(boss_id).attack_buff = float(unit(_guards[0]).stats.effect_pct)/100.0
	if casters.is_empty():
		return
	var grid := _center_grid(unit_ids())
	for caster in casters:
		var a := caster.stats
		var ratio := float(a.get("effect_pct",a.get("buff_pct",0)))/100.0
		for target in _targets(grid,caster):
			match a.effect:
				"공격력 증가","양옆 공격 강화": target.attack_buff = maxf(target.attack_buff,ratio)
				"피해 감소": target.defense_buff = maxf(target.defense_buff,ratio)
				"속도 증가","양옆 가속": target.speed_buff = maxf(target.speed_buff,ratio)

func _support() -> void:
	var grid := {}
	var healed := {}
	var heal_intervals := {}
	var protected := {}
	for id in unit_ids():
		var caster := unit(id)
		var a := caster.stats
		if caster.variant=="G" or not a.effect in ["치유","자기 회복","3초 보호막"] or now_tick < caster.next_ability_tick:
			continue
		caster.next_ability_tick = now_tick+Data.ticks(a.interval_s)
		if caster.stopped(now_tick):
			continue
		var ratio := float(a.effect_pct)/100.0
		if a.effect=="자기 회복":
			var prior := caster.hp
			caster.heal(ratio,false)
			if caster.hp > prior:
				fx_event("heal",{"position":caster.center(),"target_id":caster.instance_id,"actual_heal":caster.hp-prior})
				caster.heal_flash_until = now_tick+18
			continue
		if grid.is_empty():
			grid = _center_grid(unit_ids())
		var proposals := healed if a.effect=="치유" else protected
		for target in _targets(grid,caster):
			var target_id := target.instance_id
			if a.effect=="치유":
				var ticks := Data.ticks(a.interval_s)
				if ratio>proposals.get(target_id,0.0):
					heal_intervals[target_id] = ticks
				elif ratio==proposals.get(target_id,0.0):
					heal_intervals[target_id] = mini(int(heal_intervals[target_id]),ticks)
			proposals[target_id] = maxf(proposals.get(target_id,0),ratio)
	for id in healed:
		var target := unit(id)
		if target.hp < target.stats.max_hp and now_tick-target.external_heal_tick >= int(heal_intervals[id]):
			var prior := target.hp
			target.heal(healed[id],true)
			if target.hp>prior:
				fx_event("heal",{"position":target.center(),"target_id":target.instance_id,"actual_heal":target.hp-prior})
			target.external_heal_tick = now_tick
			target.heal_flash_until = now_tick+18
	for id in protected:
		unit(id).grant_barrier(protected[id],now_tick,180)

## Continuous relative circle collision, including initial overlap.
static func swept_circle(start: Vector2, finish: Vector2, other_start: Vector2, other_finish: Vector2, radius: float) -> float:
	var p := start-other_start
	var v := (finish-start)-(other_finish-other_start)
	var c := p.length_squared()-radius*radius
	if c <= 0.0:
		return 0.0
	var a := v.length_squared()
	if a <= EPS:
		return INF
	var b := 2.0*p.dot(v)
	var disc := b*b-4.0*a*c
	if disc < 0.0:
		return INF
	var t := (-b-sqrt(disc))/(2.0*a)
	return t if t >= 0.0 and t <= 1.0 else INF

func _advance_projectiles(balls: Array) -> void:
	var remaining: Array[Dictionary] = []
	var impacts: Array[Dictionary] = []
	for p in _projectiles:
		if now_tick >= int(p.expires):
			continue
		var start: Vector2 = p.position
		var velocity: Vector2 = p.velocity
		var end := start + velocity*DT
		var wall_y := float(profile.wall_top)-float(p.radius)
		var wall_t := INF
		if start.y >= wall_y:
			wall_t = 0.0
		elif end.y >= wall_y:
			wall_t = (wall_y-start.y)/(end.y-start.y)
		var edge_t := INF
		if end.x < 0.0:
			edge_t = clampf(-start.x/(end.x-start.x),0.0,1.0)
		elif end.x > float(profile.field_width):
			edge_t = clampf((float(profile.field_width)-start.x)/(end.x-start.x),0.0,1.0)
		var ball_t := INF
		for b: Variant in balls:
			if not b is Dictionary or not b.get("from") is Vector2 or not b.get("to") is Vector2 or not (b.get("radius") is float or b.get("radius") is int):
				continue
			var radius := float(b.radius)
			if radius <= 0.0 or not is_finite(radius) or not b.from.is_finite() or not b.to.is_finite():
				continue
			var t0 := clampf(float(b.get("t0",0.0)),0.0,1.0)
			var t1 := clampf(float(b.get("t1",1.0)),t0,1.0)
			var local_t := swept_circle(start.lerp(end,t0),start.lerp(end,t1),b.from,b.to,float(p.radius)+radius)
			if local_t != INF:
				ball_t = minf(ball_t,lerpf(t0,t1,local_t))
		var split_t := INF
		if p.get("split",false) and end.y>=p.split_y:
			split_t = clampf((float(p.split_y)-start.y)/(end.y-start.y),0,1)
		if ball_t != INF and ball_t <= minf(minf(wall_t,edge_t),split_t)+EPS:
			impacts.append({"t":ball_t,"id":p.id,"kind":"ball","damage":0.0,"position":start.lerp(end,ball_t)})
		elif split_t != INF and split_t <= minf(wall_t,edge_t):
			fx_event("split",{"position":start.lerp(end,split_t),"radius":p.radius})
			for angle: float in profile.boss.params.child_angles_deg:
				var child := p.duplicate()
				child.id = _next_projectile
				_next_projectile += 1
				child.position = start.lerp(end,split_t)
				child.velocity = Vector2.DOWN.rotated(deg_to_rad(angle))*velocity.length()
				child.angle = angle
				child.split = false
				child.damage *= profile.boss.params.child_damage_mult
				child.launch_tick = now_tick
				remaining.append(child)
		elif wall_t != INF and wall_t <= edge_t+EPS:
			impacts.append({"t":wall_t,"id":p.id,"kind":"wall","damage":p.damage,"delay":p.get("delay",0),"owner":p.get("owner",0),"position":start.lerp(end,wall_t)})
		elif edge_t == INF:
			p.position = end
			remaining.append(p)
	impacts.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.id < b.id if is_equal_approx(float(a.t),float(b.t)) else a.t < b.t)
	for impact in impacts:
		if impact.kind == "ball":
			metrics.intercepted += 1
			fx_event("intercept",{"position":impact.position})
		else:
			_deliver(impact.damage,"boss" if boss_id and impact.owner==boss_id else "projectile",impact.position)
			_basic_delay = maxi(_basic_delay,impact.delay)
			if ended:
				return
	_projectiles = remaining

func _enter_splits() -> void:
	var waiting: Array[Dictionary] = []
	for split in _splits:
		var legion: Dictionary = {}
		for candidate in _legions:
			if candidate.request.sequence == split.legion:
				legion = candidate
				break
		if legion.is_empty():
			_fail("split lost parent legion")
			return
		var base: Rect2 = split.rect
		var strip: Rect2 = legion.strips[split.squad]
		var free: Array[Rect2] = []
		for offset: Vector2 in [Vector2(0,0),Vector2(32,0),Vector2(0,32),Vector2(32,32)]:
			var r := Rect2(base.position+offset,Vector2(32,32))
			if blockade_active() and r.end.y > float(profile.blockade_y)+EPS:
				continue
			if r.position.x < strip.position.x-EPS or r.end.x > strip.end.x+EPS or r.position.y < 0 or r.end.y > float(profile.stop_y)+EPS:
				continue
			var blocked := false
			for id in _units:
				if unit(id).rect.intersects(r.grow(-EPS)):
					blocked = true
					break
			if not blocked:
				free.append(r)
		var pair: Array[Rect2] = []
		for left in free:
			for right in free:
				if left.position.y==right.position.y and right.position.x-left.position.x==32:
					pair = [left,right]
					break
			if not pair.is_empty():
				break
		if pair.is_empty():
			waiting.append(split)
			continue
		var children: Array[Runtime] = []
		for i in range(2):
			var u := Runtime.new()
			var position := pair[i].position
			var placement := {"id":split.id,"variant":"C","size":32,"squad":split.squad,"x":floori((position.x-strip.position.x)/32.0),"y":int(split.slot.y)+floori((position.y-base.position.y)/32.0),"rect":pair[i],"side":i*2-1,"pair":split.parent}
			if not u.configure(_next_id+i,split.parent,legion.request,placement,now_tick):
				_fail("invalid split child")
				return
			children.append(u)
		for child in children:
			_units[child.instance_id] = child
			fx_event("spawn",{"position":child.center(),"radius":child.rect.size.x*0.4})
			legion.ids.append(child.instance_id)
		legion.grids = []
		_next_id += 2
		metrics.split_children += 2
		metrics.split_child_cells += 2
	_splits = waiting

func _sample(record_window: bool = true) -> void:
	var cells := 0
	var front := 0.0
	for id in _units:
		var u := unit(id)
		var k := floori(float(u.size)/32.0)
		cells += k*k
		front = maxf(front,u.rect.end.y)
	metrics.alive_cells = cells
	metrics.peak_cells = maxi(metrics.peak_cells,cells)
	metrics.coverage = float(cells*1024)/(float(profile.field_width)*float(profile.stop_y))
	metrics.front = front/float(profile.stop_y)
	metrics.peak_coverage = maxf(float(metrics.peak_coverage),float(metrics.coverage))
	metrics.peak_front = maxf(float(metrics.peak_front),float(metrics.front))
	if not record_window:
		return
	var tstar: int = metrics.tstar_tick
	if now_tick == tstar:
		metrics.tstar_coverage = metrics.coverage
		metrics.tstar_front = metrics.front
		metrics.tstar_alive_cells = cells
		metrics.tstar_requested_cells = metrics.requested_cells
	if absi(now_tick-tstar) <= 15*60:
		metrics.window_coverage_sum += float(metrics.coverage)
		metrics.window_samples += 1

## Derived diagnostics. A missing t* or incomplete window stays explicit.
func balance_report() -> Dictionary:
	if profile.is_empty() or metrics.is_empty():
		return {}
	var result := metrics.duplicate(true)
	result["stage"] = profile.stage
	result["outcome"] = outcome
	result["observed_ticks"] = now_tick
	result["pending"] = _queue.size()
	result["window_complete"] = int(metrics.window_samples) == 1801
	result["window_mean_coverage"] = float(metrics.window_coverage_sum)/float(metrics.window_samples) if int(metrics.window_samples) > 0 else -1.0
	result["tstar_retention"] = float(metrics.tstar_alive_cells)/float(metrics.tstar_requested_cells) if int(metrics.tstar_requested_cells) > 0 else -1.0
	result["boss_fight_ticks"] = int(metrics.boss_death_tick)-int(metrics.boss_entry_tick) if int(metrics.boss_entry_tick) >= 0 and int(metrics.boss_death_tick) >= 0 else -1
	return result

func _record_cost(label: String, since: int) -> int:
	if not profile_ticks:
		return 0
	var now := Time.get_ticks_usec()
	tick_costs[label] = int(tick_costs.get(label,0))+now-since
	return now

func step(hits: Array = [], balls: Array = [], player_step: Callable = Callable(), pre_move: Callable = Callable()) -> bool:
	if ended or _stepping:
		return false
	_stepping = true
	var since := Time.get_ticks_usec() if profile_ticks else 0
	_reserve_due()
	_cleanup()
	_admit()
	if not ended:
		for id in unit_ids():
			unit(id).expire(now_tick)
		if pre_move.is_valid():
			pre_move.call()
		since = _record_cost("admission_expiry",since)
		_refresh_auras()
		since = _record_cost("auras_before",since)
		if boss_id:
			if _candidate==null:
				_advance_boss()
		else:
			_advance()
		since = _record_cost("movement",since)
		_refresh_auras()
		since = _record_cost("auras_after",since)
		for h: Variant in hits:
			if h is Dictionary and h.get("instance_id") is int and (h.get("amount") is int or h.get("amount") is float):
				hit(h.instance_id,float(h.amount),str(h.get("element","physical")),bool(h.get("frontal",false)),str(h.get("contact","")))
		var trajectories := balls
		if player_step.is_valid():
			var result: Variant = player_step.call()
			if not result is Array:
				_fail("player step must return ball trajectories")
			else:
				trajectories = result
		since = _record_cost("player",since)
		if not ended and _candidate == null:
			# Movement already refreshed effects. Public hit/stop methods also
			# refresh immediately when a caster dies or is disabled.
			if boss_id:
				_boss_attacks()
			if not ended:
				_attacks()
		elif not ended:
			# Already-due melee damage can still defeat the castle in the winning tick.
			for id in unit_ids():
				var u := unit(id)
				if u.variant!="B" and u.definition.attack_mode=="melee" and not u.stopped(now_tick) and u.windup_end>=0 and u.windup_end<=now_tick:
					_deliver(float(u.stats.damage)*(1.0+u.attack_buff),"melee",u.center())
					if ended:
						break
		since = _record_cost("attacks",since)
		if not ended:
			if _candidate == null:
				_support()
			_advance_projectiles(trajectories)
		since = _record_cost("support_projectiles",since)
		if not ended:
			_enter_splits()
		if not ended:
			_cleanup()
			_sample()
			now_tick += 1
			if _candidate != null:
				_kill(_candidate,"boss_defeated")
				_finish("boss_defeated")
			elif boss_id==0 and now_tick==int(profile.boss_at_tick):
				_enter_boss()
	_record_cost("cleanup_sample",since)
	_stepping = false
	return fault.is_empty()
