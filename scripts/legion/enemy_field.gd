extends RefCounted
## Simulation state and collision index; no scene tree or rendering dependency.
const Catalog = preload("res://scripts/legion/legion_catalog.gd")
const Director = preload("res://scripts/legion/spawn_director.gd")
const Grid = preload("res://scripts/legion/spatial_grid.gd")
const Unit = preload("res://scripts/legion/enemy_state.gd")
const SHOT_SPEED := 180.0 # Trial value: projectile speed and normal warnings unspecified.
const DEFAULT_WARNING := 0.35
const MELEE_WARNING := 0.20
var director := Director.new()
var grid := Grid.new()
var units: Dictionary = {}
var field: BattlefieldDefinition
var season: int
var season_range_scale: float
var range_cap: float
var wall_y: float
var world_width: float
var profile_enabled := false
var profile_us: Dictionary = {}
var kills: int = 0
var enhanced_kills: int = 0
var peak_active: int = 0
var peak_in_world: int = 0
var entered: int = 0
var enhanced_entered: int = 0
var outgoing: Array[Dictionary] = []
var melee_damage: Array[float] = []
# Per-tick actual applied damage from periodic effects, consumed once by Runtime.
var periodic_damage: Dictionary = {}
var elapsed: float = 0.0

func configure(catalog: Catalog, definition: BattlefieldDefinition, stage_id: int, seed_value: int) -> void:
	field = definition
	season = Catalog.SEASONS.find(String(definition.id)) + 1
	season_range_scale = sqrt(float(season))
	range_cap = float(field.world_size.y) * 0.65
	wall_y = float(field.wall_top)
	world_width = float(field.world_size.x)
	director.configure(catalog, definition, stage_id, seed_value)

func range_of(unit: Unit) -> float:
	if unit.attack_kind == "ranged":
		# Trial interpretation of 65% cap: entire battlefield height.
		return minf(float(unit.action.range) * season_range_scale, range_cap)
	return 64.0

func max_y(unit: Unit) -> float:
	return wall_y - maxf(64.0, range_of(unit)) - unit.bottom()

func _front_order(u: Unit, v: Unit) -> bool:
	var y := u.position.y + u.bottom()
	var other := v.position.y + v.bottom()
	return u.uid < v.uid if y == other else y > other

## Native integer sort for the usual <= 1600 active entities. The key's
## low 11 bits encode ascending UID order; the high bits encode the front edge.
## If distinct edges ever land in the same 2^-30px bucket, fall back to exact
## comparison for that bucket. No movement or attack rule depends on rounding.
func _movement_order(ids: Array[int]) -> Array[Unit]:
	var source: Array[Unit] = []
	for id: int in ids:
		if units.has(id):
			source.append(units[id])
	if source.size() > 2048:
		source.sort_custom(_front_order)
		return source
	var keys := PackedInt64Array()
	keys.resize(source.size())
	for i: int in range(source.size()):
		var unit: Unit = source[i]
		var edge := unit.position.y + unit.bottom()
		keys[i] = (floori(-edge * 1073741824.0) << 11) | i
	keys.sort()
	var result: Array[Unit] = []
	result.resize(source.size())
	for i: int in range(keys.size()):
		result[i] = source[keys[i] & 2047]
	# Keys in the same bucket already have ascending UID; only rare distinct
	# sub-nanopixel edges need correction, without sorting all equal-row troops.
	var start := 0
	while start < keys.size():
		var end := start + 1
		var bucket := keys[start] >> 11
		var first := result[start].position.y + result[start].bottom()
		var distinct := false
		while end < keys.size() and (keys[end] >> 11) == bucket:
			if result[end].position.y + result[end].bottom() != first:
				distinct = true
			end += 1
		if distinct:
			var tied: Array[Unit] = []
			for i: int in range(start, end):
				tied.append(result[i])
			tied.sort_custom(_front_order)
			for i: int in range(tied.size()):
				result[start + i] = tied[i]
		start = end
	return result

func _profile(name: String, since: int) -> int:
	if not profile_enabled:
		return 0
	var now := Time.get_ticks_usec()
	profile_us[name] = int(profile_us.get(name, 0)) + now - since
	return now

func _move_axis(unit: Unit, change: Vector2, obstacles: Array[Rect2]) -> void:
	if change.is_zero_approx():
		return
	var start := unit.position
	var end := start + change
	# Only the active axis changes; leave the orthogonal coordinate untouched.
	var axis := 0 if change.x != 0.0 else 1
	if axis == 0:
		end.x = clampf(end.x, unit.half_extent, world_width - unit.half_extent)
	else:
		end.y = minf(end.y, max_y(unit))
	var amount := end[axis] - start[axis]
	if is_zero_approx(amount):
		return
	var clipped := grid.clip_axis(unit.bounds(), amount, axis, unit.uid, obstacles)
	if is_zero_approx(clipped):
		return
	unit.position[axis] += clipped
	grid.put(unit.uid, unit.bounds())

func _vacant(area: Rect2, except: int, obstacles: Array[Rect2]) -> bool:
	if not grid.vacant(area, except):
		return false
	for wall: Rect2 in obstacles:
		if area.intersects(wall):
			return false
	return true

func _near(unit: Unit, radius: float, sort_ids: bool = true) -> Array[int]:
	var area := Rect2(unit.position - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
	var result: Array[int] = []
	for id: int in grid.query_centers(area, sort_ids):
		var target: Unit = units[id]
		if target.alive() and target.position.distance_squared_to(unit.position) <= radius * radius:
			result.append(id)
	return result

func _auras() -> void:
	var unit_list := units.values()
	# Positions and membership are immutable during this phase. Aura sources
	# with identical cell coverage can share the broad-phase candidate list.
	# The cache is discarded before movement/death and never caches radius tests.
	var candidates_by_coverage: Dictionary = {}
	for unit: Unit in unit_list:
		unit.attack_bonus = 0.0
		unit.speed_bonus = 0.0
		unit.reduction = 0.0
	for unit: Unit in unit_list:
		if not unit.has_aura or not unit.alive() or unit.position.y < 0.0:
			continue
		var radius := unit.aura_radius
		var center := unit.position
		var radius_squared := radius * radius
		var area := Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
		var attack := unit.aura_attack
		var speed := unit.aura_speed
		var reduction := unit.aura_reduction
		var coverage := grid.center_coverage(area)
		if not candidates_by_coverage.has(coverage):
			var candidates: Array[Unit] = []
			for id: int in grid.query_centers_in_cells(coverage):
				var candidate: Unit = units[id]
				if candidate.alive():
					candidates.append(candidate)
			candidates_by_coverage[coverage] = candidates
		var targets: Array[Unit] = candidates_by_coverage[coverage]
		for target: Unit in targets:
			if target.uid == unit.uid:
				continue
			# Max-composition is commutative; dominated contributions cannot change state.
			if target.attack_bonus >= attack and target.speed_bonus >= speed and target.reduction >= reduction:
				continue
			if target.position.distance_squared_to(center) <= radius_squared:
				target.attack_bonus = maxf(target.attack_bonus, attack)
				target.speed_bonus = maxf(target.speed_bonus, speed)
				target.reduction = maxf(target.reduction, reduction)

func _support(unit: Unit, delta: float, healed: Dictionary, granted: Dictionary) -> void:
	if unit.support_period <= 0.0 or unit.position.y < 0.0:
		return
	var a: Dictionary = unit.action
	unit.support_clock += delta
	if unit.support_clock < unit.support_period:
		return
	unit.support_clock -= unit.support_period
	if a.has("self_heal_ratio"):
		var prior_hp := unit.hp
		unit.hp = minf(unit.max_hp, unit.hp + unit.max_hp * float(a.self_heal_ratio))
		director.trace_add("support/%d/healed" % unit.species, unit.hp - prior_hp)
		return
	var n := 0
	for id: int in _near(unit, float(a.radius)):
		if id == unit.uid:
			continue
		var target: Unit = units[id]
		if a.has("heal_ratio") and target.hp < target.max_hp and not healed.has(id):
			var prior_hp := target.hp
			target.hp = minf(target.max_hp, target.hp + target.max_hp * float(a.heal_ratio))
			director.trace_add("support/%d/healed" % unit.species, target.hp - prior_hp)
			healed[id] = true
			n += 1
		elif a.has("grant_barrier") and target.barrier < target.max_hp * float(a.grant_barrier) and not granted.has(id):
			var prior_barrier := target.barrier
			target.barrier = target.max_hp * float(a.grant_barrier)
			director.trace_add("support/%d/barrier" % unit.species, target.barrier - prior_barrier)
			granted[id] = true
			n += 1
		if n >= int(a.target_limit):
			break

func _charge_multiplier(unit: Unit) -> float:
	if unit.rage_threshold > 0.0 and unit.hp <= unit.max_hp * unit.rage_threshold:
		return unit.rage_speed
	if unit.charge_period > 0.0:
		var phase := fposmod(unit.age + unit.phase, unit.charge_period)
		if phase < unit.charge_warning:
			return 0.0
		if phase < unit.charge_warning + unit.charge_duration:
			return unit.charge_factor
	return 1.0

func _lateral(unit: Unit) -> float:
	# Trial oscillation amplitudes/periods: the design specifies relative, not numeric, differences.
	var x := unit.target_x
	match unit.species:
		15: x += sin(unit.age * 3.0 + unit.phase * TAU) * 12.0
		17: x += (absf(fposmod(unit.age * 2.0 + unit.phase, 2.0) - 1.0) * 2.0 - 1.0) * 20.0
		29: x += sin(unit.age * 2.5 + unit.phase * TAU) * 40.0
		35: x += sin(unit.age * 1.2 + unit.phase * TAU) * 48.0
	return x

func _reform(unit: Unit, obstacles: Array[Rect2] = []) -> void:
	if not director.groups.has(unit.group_id):
		return
	var g: Dictionary = director.groups[unit.group_id]
	if not g.state in ["REFORM", "BROKEN"]:
		return
	# Ordinary evasive oscillation is not a pending lane assignment.
	# Complete an actual reform move before choosing another column.
	if unit.reforming_lane and absf(unit.target_x-unit.position.x)>1.0:
		return
	unit.reforming_lane=false
	var step := float(unit.size_px) + 4.0
	var forward := minf(max_y(unit), unit.position.y + step)
	for sign_value: float in [-1.0, 1.0]:
		var candidate := Vector2(clampf(unit.position.x + step * sign_value, unit.half(), world_width - unit.half()), forward)
		if absf(candidate.x - unit.position.x) < 1.0:
			continue
		var lateral := Vector2(candidate.x,unit.position.y)
		# A free forward destination is insufficient if its entry lane
		# passes through a shield, another body, or a reserved wall.
		if not _vacant(unit.bounds_at(candidate),unit.uid,obstacles) or not _vacant(unit.bounds_at(lateral),unit.uid,obstacles):
			continue
		var shift := candidate.x - unit.position.x
		if absf(grid.clip_axis(unit.bounds(),shift,0,unit.uid,obstacles)-shift) > 0.001:
			continue
		unit.target_x = candidate.x
		unit.reforming_lane=true
		return

func _advance(unit: Unit, delta: float, stop: bool, blockade_y: float, obstacles: Array[Rect2]) -> void:
	if unit.slow_until > 0.0 and unit.slow_until <= elapsed:
		unit.refresh_slow(elapsed)
	if stop:
		return
	# V2.1 §3.1: an engaged attacker stops at its actual attack line.
	# Knockback or shield removal can make room to advance again.
	if unit.attack_kind != "support" and unit.position.y >= max_y(unit):
		return
	var speed := unit.movement_speed * _charge_multiplier(unit) * (1.0 + unit.speed_bonus)
	if unit.slow_until > elapsed:
		speed *= 1.0 - unit.slow
	# During reform the assigned vacant column is the real destination;
	# resume the species' oscillation after reaching it.
	if unit.reforming_lane and absf(unit.target_x-unit.position.x)<=0.001:
		unit.reforming_lane=false
	var lateral := unit.target_x if unit.reforming_lane else _lateral(unit)
	if not unit.reforming_lane and unit.formation_lane != 0 and director.groups.has(unit.group_id) and director.groups[unit.group_id].formation == "X" and director.groups[unit.group_id].state in ["ADVANCE","ENGAGE"]:
		# Opposed mobile flank waves; central holding troops retain their lane.
		# Trial amplitude/period, bounded by the same collision sweep.
		var wave := (1.0 - cos(unit.age * 0.7)) * 0.5
		lateral -= float(unit.formation_lane) * wave * world_width * 0.18
	var budget:=speed*delta
	var limit:=max_y(unit)
	if blockade_y>=0.0 and unit.position.y+unit.bottom()<=blockade_y+0.001:
		limit=minf(limit,blockade_y-unit.bottom())
	var forward:=maxf(0.0,minf(budget,limit-unit.position.y))
	# The catalogue speed is the magnitude of the movement vector, not
	# two independent full-speed axes. Retain swept axis collision tests.
	var dx:=clampf(lateral-unit.position.x,-budget,budget)
	if not is_zero_approx(dx) and forward>0.0:
		dx=Vector2(dx,forward).limit_length(budget).x
	var prior_x:=unit.position.x
	if not is_zero_approx(dx):
		_move_axis(unit,Vector2(dx,0),obstacles)
	# If another moving body now owns the reserved corridor, allow the
	# next blocked advance to reconsider the lane instead of deadlocking.
	if unit.reforming_lane and absf(unit.target_x-unit.position.x)>1.0:
		var shift:=unit.target_x-unit.position.x
		if absf(grid.clip_axis(unit.bounds(),shift,0,unit.uid,obstacles)-shift)>0.001:
			unit.reforming_lane=false
	# A blocked lateral axis releases its unused displacement budget.
	var moved_x:=unit.position.x-prior_x
	var dy:=minf(forward,sqrt(maxf(0.0,budget*budget-moved_x*moved_x)))
	var before := unit.position.y
	if not is_zero_approx(dy):
		_move_axis(unit, Vector2(0, dy), obstacles)
	if dy > 0.0 and unit.position.y - before < dy * 0.25:
		_reform(unit,obstacles)

func _attack(unit: Unit, delta: float) -> void:
	var a: Dictionary = unit.action
	if unit.attack_kind == "support" or unit.position.y < 0.0:
		return
	var ready := unit.position.y >= max_y(unit) - 0.05
	if not ready:
		unit.attacking = false
		unit.warning = 0.0
		return
	if director.groups.has(unit.group_id):
		var g: Dictionary = director.groups[unit.group_id]
		if g.state == "ADVANCE":
			g.state = "ENGAGE"
	if not unit.attacking:
		unit.cooldown -= delta
		if unit.cooldown <= 0.0:
			unit.attacking = true
			unit.warning = float(a.get("warning", DEFAULT_WARNING if a.attack_kind == "ranged" else MELEE_WARNING))
		return
	unit.warning -= delta
	if unit.warning > 0.0:
		return
	unit.attacking = false
	unit.cooldown = maxf(0.0, unit.attack_period - float(a.get("warning", DEFAULT_WARNING if unit.attack_kind == "ranged" else MELEE_WARNING)))
	var damage := unit.attack_damage * (1.0 + unit.attack_bonus)
	if a.attack_kind == "melee":
		melee_damage.append(damage)
		if director.diagnostic_enabled:
			director.trace_add("melee/%d/attacks" % unit.species)
			director.trace_add("melee/%d/raw_damage" % unit.species, damage)
		return
	var shots := int(a.get("shots", 1))
	var origin := unit.position + Vector2(0, unit.bottom())
	for i: int in range(shots):
		var target_x := clampf(origin.x + (float(i) - float(shots - 1) * 0.5) * 40.0, 4.0, float(field.world_size.x) - 4.0)
		var velocity := (Vector2(target_x, field.wall_top) - origin).normalized() * SHOT_SPEED
		outgoing.append({"origin": origin, "velocity": velocity, "damage": damage * float(a.get("volley_scale", 1.0)) / float(shots), "source": unit.uid})

func prepare_tick(time: float) -> void:
	var stamp := Time.get_ticks_usec() if profile_enabled else 0
	elapsed=time
	outgoing.clear()
	melee_damage.clear()
	periodic_damage.clear()
	director.request_until(time)
	director.admit(units,grid,time)
	peak_in_world=maxi(peak_in_world,units.size())
	_profile("admission",stamp)

func step(time: float, delta: float, stop: bool = false, blockade_y: float = -1.0, obstacles: Array[Rect2] = [], prepared: bool = false, defer_support: bool = false) -> void:
	if not prepared:
		prepare_tick(time)
	var stamp := Time.get_ticks_usec() if profile_enabled else 0
	var ids: Array[int] = []
	ids.assign(units.keys())
	ids.sort()
	for id: int in ids:
		if not units.has(id):
			continue
		var unit: Unit = units[id]
		unit.age += delta
		unit.hit_flash = maxf(0.0, unit.hit_flash - delta)
		settle_burn(unit,time)
	stamp = _profile("status", stamp)
	_auras()
	stamp = _profile("auras", stamp)
	# Preserve UID tie-breaking and front-to-back movement without repeated map lookups in the comparator.
	var ordered := _movement_order(ids)
	stamp = _profile("front_sort", stamp)
	for unit: Unit in ordered:
		_advance(unit, delta, stop, blockade_y, obstacles)
	stamp = _profile("movement", stamp)
	var active := 0
	for unit: Unit in units.values():
		if unit.position.y + unit.bottom() > 0.0:
			active += 1
			if not unit.entered_field:
				unit.entered_field = true
				entered += 1
				if unit.enhanced:
					enhanced_entered += 1
	peak_active = maxi(peak_active, active)
	# Attack preparation precedes projectile resolution. Support in the
	# actual battle is deferred until after damage; isolated step callers
	# still receive one full support phase per tick.
	for id: int in ids:
		if units.has(id):
			_attack(units[id],delta)
	_profile("attack_support",stamp)
	if not defer_support:
		resolve_support(delta)

# Both periodic processing and reapplication use the same source accounting.
func settle_burn(unit: Unit, cutoff: float, exclusive: bool = false) -> void:
	while unit.burn_damage>0.0 and unit.burn_until>0.0 and unit.burn_next<=unit.burn_until+0.000000001:
		if (exclusive and unit.burn_next>=cutoff) or (not exclusive and unit.burn_next>cutoff+0.000000001):
			break
		unit.burn_next+=unit.burn_interval
		var applied:=damage(unit.uid,unit.burn_damage,"화염",false)
		periodic_damage[unit.burn_source]=float(periodic_damage.get(unit.burn_source,0.0))+applied
		if director.diagnostic_enabled:
			director.trace_add("skill/%s/dot_applied" % unit.burn_source,applied)
			director.trace_add("target/%d/dot_applied" % unit.species,applied)
		if not units.has(unit.uid):
			break

func settle_burns_before(cutoff: float) -> void:
	var ids: Array[int]=[]
	ids.assign(units.keys())
	ids.sort()
	for id: int in ids:
		if units.has(id):
			settle_burn(units[id],cutoff,true)

func resolve_support(delta: float) -> void:
	var stamp:=Time.get_ticks_usec() if profile_enabled else 0
	var ids: Array[int]=[]
	ids.assign(units.keys())
	ids.sort()
	var healed: Dictionary={}
	var granted: Dictionary={}
	for id: int in ids:
		if units.has(id):
			_support(units[id],delta,healed,granted)
	_profile("attack_support",stamp)

func damage(id: int, amount: float, element: String, front: bool) -> float:
	if not units.has(id):
		return 0.0
	var unit: Unit = units[id]
	var applied := unit.receive_damage(amount, element, front)
	if not unit.alive():
		grid.erase(id)
		units.erase(id)
		director.on_death(unit)
		kills += 1
		if unit.enhanced:
			enhanced_kills += 1
	else:
		grid.put(id, unit.bounds())
	return applied

func knockback(id: int, distance: float, obstacles: Array[Rect2] = []) -> void:
	if units.has(id):
		_move_axis(units[id], Vector2(0, -distance), obstacles)

func finish() -> void:
	director.finish()
	outgoing.clear()
	melee_damage.clear()
	periodic_damage.clear()
	# Retain cumulative counters, not live collision entities or group references.
	units.clear()
	grid.clear()
