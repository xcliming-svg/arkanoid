extends RefCounted
## Enemy-side 60 Hz world model. No SceneTree, economy, save or player-ball ownership.
## The caller owns wall HP and collision events. wall_sink(damage: float) -> bool
## returns false immediately when the wall dies. This model stops at that event.
const Profile = preload("res://scripts/world/stage_enemy_profile.gd")
const Layout = preload("res://scripts/world/legion_layout.gd")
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
## Opt-in observation rule; normal campaign retains its original combat balance.
var exit_after_wall_attack := false
var wall_exits := 0
var _wall_sink: Callable
var _schedule: Array[Dictionary] = []
var _queue: Array[Dictionary] = []
var _cursor := 0
var _layout_cache: Dictionary = {}
var _legions: Array[Dictionary] = []
var _units: Dictionary = {}
var _projectiles: Array[Dictionary] = []
var _splits: Array[Dictionary] = []
var _deaths: Array[Dictionary] = []
var _contacts: Dictionary = {}
var _next_id := 1
var _next_projectile := 1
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
	metrics = {"requested":0,"entered":0,"requested_cells":0,"entered_cells":0,"expired":0,"expired_cells":0,"kills":0,"split_children":0,"expired_split_parents":0,"peak_cells":0,"alive_cells":0,"coverage":0.0,"front":0.0,"wall_damage_events":0,"intercepted":0,"boss_kills":0,"entry_delay_ticks":0,
		"removed_cells":0,"split_child_cells":0,"peak_pending":0,"max_entry_delay_ticks":0,"peak_coverage":0.0,"peak_front":0.0,
		"tstar_tick":floori(2.0*float(profile.duration)/3.0)*60,"tstar_coverage":-1.0,"tstar_front":-1.0,"tstar_alive_cells":-1,"tstar_requested_cells":-1,
		"window_coverage_sum":0.0,"window_samples":0,"first_wall_damage_event_tick":-1,"boss_entry_tick":-1,"boss_death_tick":-1,
		"terminal_alive_cells":-1,"terminal_coverage":-1.0,"terminal_front":-1.0,"unrequested":0}
	now_tick = 0
	ended = false
	fault = ""
	outcome = ""
	return true

func clear() -> void:
	if _stepping:
		return
	_release()
	profile.clear()
	metrics.clear()
	tick_costs.clear()
	_deaths.clear()
	_layout_cache.clear()
	_wall_sink = Callable()
	exit_after_wall_attack = false
	wall_exits = 0
	_schedule.clear()
	_cursor = 0
	_next_id = 1
	_next_projectile = 1
	ended = true

func _release() -> void:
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
	metrics.expired = _queue.size()
	metrics.expired_split_parents = _splits.size()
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
	for id in unit_ids():
		var u := unit(id)
		values.append({"instance_id":id,"id":u.definition.id,"variant":u.variant,"legion":u.legion_id,"squad":u.squad,"rect":u.rect,"atlas":u.definition.atlas_rect(),"hp":u.hp,"max_hp":u.stats.max_hp,"barrier":u.innate_barrier_hp,"temp_barrier":u.temp_barrier_hp,"windup":u.windup_end >= 0,
			"charge_warning":u.charge_start >= 0 and now_tick <= u.charge_start and u.charge_until > u.charge_start,
			"motion":u.motion,"healing":now_tick < u.heal_flash_until,
			"boss_phase_two":u.boss_phase_two,"hit_flash":now_tick < u.hit_flash_until,"front_shield":u.definition.id in Catalog.SHIELDS,"attack_aura":u.attack_aura,"defense_aura":u.defense_aura,"speed_aura":u.speed_aura})
	var groups: Array[Dictionary] = []
	for legion in _legions:
		groups.append({"id":legion.request.sequence,"state":legion.state,"strips":legion.strips.duplicate(),"bounds":_bounds(legion)})
	return {"tick":now_tick,"blockade_active":blockade_active(),"blockade_y":profile.get("blockade_y",0),"ended":ended,"outcome":outcome,"metrics":metrics.duplicate(true),"units":values,"legions":groups,"projectiles":_projectiles.duplicate(true),"pending":_queue.size(),"pending_split_parents":_splits.size()}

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
	if u.definition.ability_profile.get("kind","") in ["attack_aura","defense_aura","speed_aura"]:
		_refresh_auras()
	return true

func knockback(id: int, direction: Vector2, distance: float) -> bool:
	var u := unit(id)
	return not ended and not _in_sink and u != null and u.apply_knockback(direction,distance)

func release_contact(contact: String) -> void:
	if not _in_sink:
		_contacts.erase(contact)

## External hit entry: use a stable contact key until separation; empty key is an
## independent hit (e.g. periodic skill). Actual collision detection is external.
func hit(id: int, amount: float, element: String, frontal: bool, contact: String = "") -> bool:
	var u := unit(id)
	if ended or _in_sink or u == null or not is_finite(amount) or amount < 0.0:
		return false
	if not contact.is_empty():
		if _contacts.has(contact):
			return false
		_contacts[contact] = id
	u.receive_damage(amount,element,frontal)
	if amount > 0.0:
		u.hit_flash_until = now_tick + 6
	if u.dead:
		_kill(u,element)
	return true

func _kill(u: Runtime, cause: String) -> void:
	if u.emitted:
		return
	u.emitted = true
	metrics.kills += 1
	var cells := floori(float(u.size)/32.0)
	metrics.removed_cells += cells*cells
	if u.variant == "B":
		metrics.boss_kills += 1
		metrics.boss_death_tick = now_tick
	_deaths.append({"instance_id":u.instance_id,"parent_id":u.parent_id,"id":u.definition.id,"variant":u.variant,"size":u.size,"stage":u.stage,"phase":u.phase,"cause":cause,"center":u.center(),"hp_hits":u.stats.hp_hits,"death_tick":now_tick})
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
	else:
		_record_front_vacancy(u)
	_units.erase(u.instance_id)
	_cleanup_needed = true
	if u.definition.ability_profile.get("kind","") in ["attack_aura","defense_aura","speed_aura"]:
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
	var depth := float(request.depth) * 32.0
	if depth > float(profile.stop_y):
		_fail("legion deeper than enemy field")
		return
	# Admission is atomic; do not spawn an unexempt legion across an active line.
	if blockade_active() and depth > float(profile.blockade_y):
		return
	for legion in _legions:
		if _bounds(legion).x < depth + GAP - EPS:
			return
	var key := "%d:%s:%d" % [request.phase,str(request.special_once),int(request.seed)&1]
	if not _layout_cache.has(key):
		var layout := Layout.build(request,profile.field_width)
		if layout.is_empty():
			_fail("invalid layout for request %s" % str(request.sequence))
			return
		_layout_cache[key] = layout
	var layout: Dictionary = _layout_cache[key]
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
		ids.append(u.instance_id)
		if u.variant == "B":
			metrics.boss_entry_tick = now_tick
	# Record the original front of each strip, not the currently exposed
	# row. Collapse is assessed against this immutable reference.
	var fronts: Array[float] = [-INF,-INF,-INF]
	for u in fresh:
		fronts[u.squad] = maxf(fronts[u.squad],u.rect.end.y)
	var front_ids: Array[int] = []
	for u in fresh:
		if absf(u.rect.end.y-fronts[u.squad]) <= EPS:
			front_ids.append(u.instance_id)
	_next_id += fresh.size()
	_legions.append({"request":request,"entered_tick":now_tick,"ids":ids,"initial_count":ids.size(),"original_losses":0,"front_ids":front_ids,"strips":layout.strips,"state":"ADVANCE","grids":[],"vacancies":[]})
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
		if unit(id).rect.end.y > float(profile.blockade_y) + EPS:
			_blockade_passed[id] = true
	return true

func _front_limit() -> float:
	return float(profile.wall_top) if exit_after_wall_attack else float(profile.stop_y)

func _cap(u: Runtime, front_limit: float) -> float:
	var limit := _front_limit()
	if not exit_after_wall_attack and u.definition.attack_mode == "ranged":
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

## Front casualties open one or more local columns. Split parents retain
## their reserved area until their two children can enter.
func _record_front_vacancy(dead: Runtime) -> void:
	for legion in _legions:
		if legion.request.sequence != dead.legion_id:
			continue
		var live := _live(legion)
		for dx in range(0,dead.size,32):
			var lane := Rect2(dead.rect.position+Vector2(dx,0),Vector2(32,dead.size))
			var front_free := true
			for other in live:
				if other != dead and other.squad == dead.squad and other.rect.end.y > lane.end.y+EPS and _x_overlap(other.rect,lane):
					front_free = false
					break
			if front_free:
				legion.vacancies.append({"squad":dead.squad,"rect":lane})
		return

static func _x_overlap(a: Rect2,b: Rect2) -> bool:
	return a.position.x < b.end.x-EPS and a.end.x > b.position.x+EPS

## Local deterministic assignment: existing lane first, then a reachable
## melee unit in the same strip. A shield already screening support does not leave it.
## No teleportation, no crossing strip borders, no change to unit statistics.
func _assign_reform(legion: Dictionary, live: Array[Runtime], broken: bool) -> void:
	if broken:
		legion.vacancies.clear()
		for u in live:
			u.reform_x = INF
			u.reform_y = INF
			u.charge_lead = 0.0
		return
	if legion.vacancies.is_empty():
		return
	for vacancy in legion.vacancies:
		var target: Rect2 = vacancy.rect
		var squad: int = vacancy.squad
		var strip: Rect2 = legion.strips[squad]
		var assigned := false
		for other in live:
			if other.squad == squad and other.reform_y != INF and absf((other.reform_x if other.reform_x != INF else other.slot_x)-target.position.x) < 32.0-EPS:
				assigned = true
				break
		if assigned:
			continue
		var chosen: Runtime = null
		var chosen_key: Array = []
		for u in live:
			if u.squad != squad or u.size != 32 or u.definition.attack_mode != "melee" or u.reform_y != INF or u.stopped(now_tick) or not u.knock_remaining.is_zero_approx() or u.windup_end >= 0:
				continue
			if u.rect.end.y > target.end.y+EPS:
				continue
			var dest := Rect2(Vector2(target.position.x,u.rect.position.y),u.rect.size)
			if dest.position.x < strip.position.x-EPS or dest.end.x > strip.end.x+EPS:
				continue
			var distance := absf(dest.position.x-u.rect.position.x)
			var sweep := u.rect.merge(dest).grow(-EPS)
			var shield := u.definition.id in Catalog.SHIELDS
			var free := true
			for other in live:
				if other == u or other.squad != squad:
					continue
				# The chosen unit must have access to the vacant lane and may
				# not abandon an existing support screen.
				if sweep.intersects(other.rect) or (other.rect.end.y > u.rect.end.y+EPS and _x_overlap(other.rect,dest)):
					free = false
					break
				if distance > EPS and shield and other.definition.attack_mode == "support" and other.rect.end.y <= u.rect.position.y+EPS and _x_overlap(other.rect,u.rect):
					free = false
					break
			if not free:
				continue
			for split in _splits:
				if split.legion == legion.request.sequence and split.squad == squad and sweep.intersects(split.rect):
					free = false
					break
			if not free:
				continue
			var key := [0 if distance <= EPS else 1,0 if shield else 1,distance,-u.rect.end.y,u.instance_id]
			if chosen == null or _reform_less(key,chosen_key):
				chosen = u
				chosen_key = key
		if chosen != null:
			chosen.reform_x = target.position.x
			chosen.reform_y = target.end.y - chosen.size
	legion.vacancies.clear()

static func _reform_less(a: Array,b: Array) -> bool:
	for i in range(a.size()):
		if a[i] != b[i]:
			return a[i] < b[i]
	return false

func _front_collapsed(legion: Dictionary) -> bool:
	if legion.front_ids.is_empty() or int(legion.original_losses) == 0:
		return false
	for id in legion.front_ids:
		if _units.has(id):
			return false
	return true

# A cosine speed variation produces opposite sine offsets around the
# centre anchor. One full wave per request interval, no backwards motion.
func _squad_speed(legion: Dictionary, squad: int) -> float:
	var speed := float(profile.anchor_speed)
	if legion.request.formation == "X" and squad != 1:
		var phase := TAU * (float(now_tick - int(legion.entered_tick)) + 0.5) / (60.0 * float(profile.cadence))
		speed *= 1.0 + (0.5 if squad == 0 else -0.5) * cos(phase)
	return speed

func _advance() -> void:
	var front := _front_limit()
	for i in range(_legions.size()):
		var legion := _legions[i]
		var live := _live(legion)
		var rear := 0.0
		if i+1 < _legions.size():
			rear = maxf(0.0,_bounds(_legions[i+1]).y + GAP)
		var broken: bool = legion.state == "BROKEN" or int(legion.original_losses)*2 >= int(legion.initial_count) or live.size()*2 <= int(legion.initial_count) or _front_collapsed(legion)
		var reform := false
		_assign_reform(legion,live,broken)
		var engaged := false
		var rebuild: bool = legion.grids.is_empty()
		if rebuild:
			legion.grids = [{},{},{}]
		for squad in range(3):
			var peers: Array[Runtime] = []
			for u in live:
				if u.squad == squad:
					peers.append(u)
			peers.sort_custom(func(a: Runtime,b: Runtime) -> bool: return a.instance_id < b.instance_id if is_equal_approx(a.rect.end.y,b.rect.end.y) else a.rect.end.y > b.rect.end.y)
			var strip: Rect2 = legion.strips[squad]
			var grid: Dictionary = legion.grids[squad]
			for u in peers:
				if rebuild:
					_grid_put(grid,u,_grid_rect(u.rect))
				elif u.index_rect != u.rect:
					var cells := _grid_rect(u.rect)
					if cells != u.index_cells:
						_grid_erase(grid,u.instance_id,u.index_cells)
						_grid_put(grid,u,cells)
					u.index_rect = u.rect
			var anchor := _squad_speed(legion,squad)
			for u in peers:
				u.motion = Vector2.ZERO
				var prior := u.rect.position
				var cap := _cap(u,front)
				var personal := float(u.stats.individual_speed) * (1.15 if u.speed_aura else 1.0)
				var ability: Dictionary = u.definition.ability_profile
				if ability.get("kind","") == "frenzy" and u.hp <= float(u.stats.max_hp)*0.5:
					personal *= 1.2
				if u.stopped(now_tick):
					reform = reform or u.reform_y != INF
					continue
				if not u.knock_remaining.is_zero_approx():
					var displacement := u.knock_remaining.limit_length(personal * DT)
					_move_axis(u,displacement.x,0,grid,strip,rear,cap,legion.request.sequence)
					_move_axis(u,displacement.y,1,grid,strip,rear,cap,legion.request.sequence)
					u.knock_remaining -= displacement
					u.motion = u.rect.position - prior
					reform = reform or u.reform_y != INF
					continue
				var slow := maxf(0.1,1.0-u.slow_strength)
				var speed := personal if broken or u.reform_y != INF else anchor
				if u.slow_strength > 0.0:
					speed = minf(speed,personal * slow)
				var charging := false
				if ability.get("kind","") == "charge":
					if now_tick >= u.next_ability_tick:
						u.charge_start = now_tick + ceili(float(ability.windup)*60)
						u.charge_until = u.charge_start + ceili(float(ability.duration)*60)
						u.next_ability_tick = now_tick + ceili(float(ability.period)*60)
					if u.charge_start >= 0 and now_tick >= u.charge_start and now_tick < u.charge_until:
						charging = true
						speed = personal * float(ability.speed_mult) * slow
				if u.reform_x != INF:
					var before_x := u.rect.position.x
					var lateral := personal*DT*slow
					_move_axis(u,clampf(u.reform_x-before_x,-lateral,lateral),0,grid,strip,rear,cap,legion.request.sequence)
					if absf(u.rect.position.x-u.reform_x) <= EPS:
						u.slot_x = u.rect.position.x
						u.slot.x = roundi((u.slot_x-strip.position.x)/32.0)
						u.reform_x = INF
					# A temporarily blocked lateral route is retried on later ticks.
				elif ability.get("kind","") == "evade":
					var angle := TAU * float(now_tick-u.entered_tick) / (float(ability.period)*60.0) + u.evade_phase
					var desired := u.slot_x + float(ability.amplitude)*sin(angle)
					_move_axis(u,clampf(desired-u.rect.position.x,-personal*DT*slow,personal*DT*slow),0,grid,strip,rear,cap,legion.request.sequence)
				# Recover the distance actually gained during a charge by letting
				# the formation catch up without retreating through another unit.
				var travel := speed * DT
				if not charging and u.charge_lead > 0.0:
					var wait := minf(travel,u.charge_lead)
					travel -= wait
					u.charge_lead -= wait
				_move_axis(u,travel,1,grid,strip,rear,cap,legion.request.sequence)
				u.motion = u.rect.position - prior
				if charging:
					if not broken:
						u.charge_lead += maxf(0.0,u.motion.y-anchor*DT)
					if u.motion.y < travel-EPS:
						u.charge_until = now_tick
				if u.reform_y != INF:
					if u.reform_x == INF and (u.rect.position.y >= u.reform_y-EPS or u.rect.end.y >= cap-EPS):
						u.reform_y = INF
					elif u.reform_x != INF and absf(u.motion.x) <= EPS and u.motion.y <= EPS and travel > EPS:
						# A new occupant blocked this route. Keep the current slot.
						u.reform_x = INF
						u.reform_y = INF
					else:
						reform = true
				engaged = engaged or u.rect.end.y >= _cap(u,_front_limit())-EPS
		legion.state = "BROKEN" if broken else ("REFORM" if reform else ("ENGAGE" if engaged else "ADVANCE"))
		var bounds := _bounds(legion)
		if bounds.x != INF:
			front = bounds.x - GAP

func _eligible(u: Runtime) -> bool:
	if u.stopped(now_tick) or u.definition.attack_mode == "support":
		return false
	if not exit_after_wall_attack and u.definition.attack_mode == "ranged":
		return float(profile.wall_top) - u.rect.end.y <= u.attack_range(profile.wall_top,profile.season) + EPS
	if u.rect.end.y < _front_limit()-EPS:
		return false
	for other_id in _units:
		var other := unit(other_id)
		if other != u and other.rect.position.y >= u.rect.end.y-EPS and other.rect.position.x < u.rect.end.x-EPS and other.rect.end.x > u.rect.position.x+EPS:
			return false
	return true

func _lane(u: Runtime) -> int:
	return -u.instance_id if u.variant == "B" else floori(u.center().x/32.0)

func _deliver(amount: float) -> void:
	if ended or amount <= 0.0:
		return
	metrics.wall_damage_events += 1
	if int(metrics.first_wall_damage_event_tick) < 0:
		metrics.first_wall_damage_event_tick = now_tick
	_in_sink = true
	var alive: Variant = _wall_sink.call(amount)
	_in_sink = false
	if not alive is bool:
		_fail("wall sink must return bool")
	elif not alive:
		_finish("defeat")

func _attack(u: Runtime) -> void:
	var damage := float(u.stats.damage) * (1.15 if u.attack_aura else 1.0)
	if u.definition.attack_mode == "melee":
		_deliver(damage)
		return
	var p := u.definition.projectile_profile
	var velocity := float(p.speed_base) * sqrt(float(profile.season))
	var radius := float(p.radius)
	for angle: Variant in p.angles_deg:
		var v := Vector2.DOWN.rotated(deg_to_rad(float(angle))) * velocity
		_projectiles.append({"id":_next_projectile,"owner":u.instance_id,"launch_tick":now_tick,"position":Vector2(u.center().x,u.rect.end.y+radius),"velocity":v,"radius":radius,"damage":damage*float(p.damage_mult),"element":p.element,"expires":now_tick+ceili(((float(profile.wall_top)+64.0)/velocity+1.0)*60.0)})
		_next_projectile += 1

## A wall exit is not a player kill: no coins, split children or boss reward.
func _exit_at_wall(u: Runtime) -> void:
	if not _units.has(u.instance_id):
		return
	_record_front_vacancy(u)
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
	if u.definition.ability_profile.get("kind","") in ["attack_aura","defense_aura","speed_aura"]:
		_refresh_auras()

func _attacks() -> void:
	if exit_after_wall_attack:
		# Support-only units have no attack damage or windup in the catalog.
		for id in unit_ids():
			var support := unit(id)
			if support.definition.attack_mode == "support" and support.rect.end.y >= _front_limit()-EPS:
				_exit_at_wall(support)
	var lanes: Dictionary = {}
	for id in unit_ids():
		var u := unit(id)
		if u.windup_end < 0:
			continue
		if not _eligible(u):
			u.windup_end = -1
		elif now_tick >= u.windup_end:
			u.windup_end = -1
			_attack(u)
			if ended:
				return
			if exit_after_wall_attack:
				_exit_at_wall(u)
		elif u.definition.attack_mode == "ranged":
			lanes[_lane(u)] = true
	var ready: Array[Runtime] = []
	for id in unit_ids():
		var u := unit(id)
		if u.windup_end >= 0 or not _eligible(u):
			continue
		if not u.first_attack_scheduled:
			u.first_attack_scheduled = true
			u.next_attack_tick = now_tick + absi(hash([u.instance_id,u.seed])) % 25
		if now_tick >= u.next_attack_tick:
			ready.append(u)
	ready.sort_custom(func(a: Runtime,b: Runtime) -> bool: return a.instance_id < b.instance_id if a.next_attack_tick == b.next_attack_tick else a.next_attack_tick < b.next_attack_tick)
	for u in ready:
		var lane := _lane(u)
		if u.definition.attack_mode == "ranged":
			if lanes.has(lane):
				continue
			lanes[lane] = true
		u.last_attack_start = now_tick
		u.next_attack_tick = now_tick + u.period_ticks()
		u.windup_end = now_tick + u.windup_ticks()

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

func _refresh_auras() -> void:
	var ids := unit_ids()
	var casters: Array[Runtime] = []
	for id in ids:
		var u := unit(id)
		u.attack_aura = false
		u.defense_aura = false
		u.speed_aura = false
		if not u.stopped(now_tick) and u.stats.support_enabled and u.definition.ability_profile.get("kind","") in ["attack_aura","defense_aura","speed_aura"]:
			casters.append(u)
	if casters.is_empty():
		return
	var grid := _center_grid(ids)
	for caster in casters:
		var ability := caster.definition.ability_profile
		var kind: String = ability.kind
		for target in _near_centers(grid,caster.center(),float(ability.radius)):
			if target == caster:
				continue
			match kind:
				"attack_aura": target.attack_aura = true
				"defense_aura": target.defense_aura = true
				"speed_aura": target.speed_aura = true

func _support() -> void:
	var ids := unit_ids()
	var heal_proposals: Dictionary = {}
	var barrier_proposals: Dictionary = {}
	var grid: Dictionary = {}
	var grid_ready := false
	for id in ids:
		var caster := unit(id)
		var ability := caster.definition.ability_profile
		var kind: String = ability.get("kind","")
		if not caster.stats.support_enabled or not kind in ["heal","self_heal","temp_barrier"] or now_tick < caster.next_ability_tick:
			continue
		caster.next_ability_tick = now_tick + 180
		if caster.stopped(now_tick):
			continue
		if kind == "self_heal":
			var prior_hp := caster.hp
			caster.heal(ability.ratio,false)
			if caster.hp > prior_hp:
				caster.heal_flash_until = now_tick + 18
			continue
		var candidates: Array[Dictionary] = []
		if not grid_ready:
			grid = _center_grid(ids)
			grid_ready = true
		for target in _near_centers(grid,caster.center(),float(ability.radius)):
			var target_id := target.instance_id
			if id == target_id:
				continue
			var distance := caster.center().distance_squared_to(target.center())
			var ratio := target.hp/float(target.stats.max_hp)
			var goal := float(target.stats.max_hp)*float(ability.ratio)*float(target.stats.support_receive_mult)
			if kind == "heal" and (ratio >= 1.0 or now_tick-target.external_heal_tick < 180):
				continue
			if kind == "temp_barrier" and target.temp_barrier_hp >= goal:
				continue
			candidates.append({"id":target_id,"hp":ratio,"barrier":target.temp_barrier_hp/goal,"distance":distance,"amount":goal})
		candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool:
			if kind == "temp_barrier" and a.barrier != b.barrier:
				return a.barrier < b.barrier
			if a.hp != b.hp:
				return a.hp < b.hp
			if a.distance != b.distance:
				return a.distance < b.distance
			return a.id < b.id)
		var proposals: Dictionary = barrier_proposals if kind == "temp_barrier" else heal_proposals
		for i in range(mini(candidates.size(),ability.max_targets)):
			var c := candidates[i]
			if not proposals.has(c.id) or c.amount > proposals[c.id].amount:
				proposals[c.id] = {"amount":c.amount,"ratio":ability.ratio,"source":id}
	for id in heal_proposals:
		var target := unit(id)
		target.heal(heal_proposals[id].ratio,true)
		target.external_heal_tick = now_tick
		target.heal_flash_until = now_tick + 18
		unit(heal_proposals[id].source).heal_flash_until = now_tick + 18
	for id in barrier_proposals:
		unit(id).grant_barrier(barrier_proposals[id].ratio,now_tick,180)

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
		if ball_t != INF and ball_t <= minf(wall_t,edge_t)+EPS:
			impacts.append({"t":ball_t,"id":p.id,"kind":"ball","damage":0.0})
		elif wall_t != INF and wall_t <= edge_t+EPS:
			impacts.append({"t":wall_t,"id":p.id,"kind":"wall","damage":p.damage})
		elif edge_t == INF:
			p.position = end
			remaining.append(p)
	impacts.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.id < b.id if is_equal_approx(float(a.t),float(b.t)) else a.t < b.t)
	for impact in impacts:
		if impact.kind == "ball":
			metrics.intercepted += 1
		else:
			_deliver(impact.damage)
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
			if blockade_active() and base.end.y <= float(profile.blockade_y)+EPS and r.end.y > float(profile.blockade_y)+EPS:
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
		if free.size() < 2:
			waiting.append(split)
			continue
		var children: Array[Runtime] = []
		for i in range(2):
			var u := Runtime.new()
			var position := free[i].position
			var placement := {"id":split.id,"variant":"C","size":32,"squad":split.squad,"x":floori((position.x-strip.position.x)/32.0),"y":int(split.slot.y)+floori((position.y-base.position.y)/32.0),"rect":free[i]}
			if not u.configure(_next_id+i,split.parent,legion.request,placement,now_tick):
				_fail("invalid split child")
				return
			children.append(u)
		for child in children:
			_units[child.instance_id] = child
			if blockade_active() and base.end.y > float(profile.blockade_y)+EPS:
				_blockade_passed[child.instance_id] = true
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
		if not ended:
			# Movement already refreshed effects. Public hit/stop methods also
			# refresh immediately when a caster dies or is disabled.
			_attacks()
		since = _record_cost("attacks",since)
		if not ended:
			_support()
			_advance_projectiles(trajectories)
		since = _record_cost("support_projectiles",since)
		if not ended:
			_enter_splits()
		if not ended:
			_cleanup()
			_sample()
			now_tick += 1
			if now_tick >= int(profile.duration_ticks):
				_finish("survived")
	_record_cost("cleanup_sample",since)
	_stepping = false
	return fault.is_empty()
