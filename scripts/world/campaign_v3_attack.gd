extends RefCounted
## Per-source attack scheduler. Plans are immutable-by-convention snapshots of
## selected attacks/sources/angles at windup start. The simulation must apply
## returned deliveries via its existing collision and wall damage pipeline.
const Rules = preload("res://scripts/world/campaign_v3_rules.gd")

var _database: RefCounted
var _id := 0
var _attack_ids: Array = []
var _resolved: Dictionary = {}
var _plan: Dictionary = {}
var _manual_pending := false
var _manual_cancel: Array = []
var _next_attack_tick := 0
var _attack_count := 0
var _phase_attack_count := 0
var _last_tick := -1
var _max_range := 0.0
var fault := ""

func configure(database: RefCounted, source_id: int, records: Dictionary, attack_ids: Array, entered_tick: int) -> void:
	_database = database
	_id = source_id
	_resolved = records
	_attack_ids = attack_ids.duplicate()
	_refresh_range()
	_plan.clear()
	_manual_pending = false
	_manual_cancel = []
	_next_attack_tick = entered_tick
	_attack_count = 0
	_phase_attack_count = 0
	_last_tick = entered_tick
	fault = ""

## Replacing a phase's attack IDs never rewrites an existing windup.
func replace_attacks(ids: Array) -> void:
	_attack_ids = ids.duplicate()
	_refresh_range()
	_phase_attack_count = 0

func attack_count() -> int:
	return _attack_count

func _record(id: String) -> Dictionary:
	return _resolved.get(id, _database.definition("attacks", id))

func _refresh_range() -> void:
	_max_range = 0.0
	for id: String in _attack_ids:
		_max_range = maxf(_max_range,float(_record(id).range_px))

func _snapshot(source: Dictionary) -> Dictionary:
	var value := source.duplicate()
	value.attack_count = _attack_count
	value.phase_attack_count = _phase_attack_count
	return value

func begin(tick: int, source: Dictionary, units: Array, context: Dictionary, period_mult: float = 1.0, melee_gate: Callable = Callable()) -> Dictionary:
	if tick < _last_tick:
		fault = "attack tick moved backwards"
		return {}
	_last_tick = tick
	if _attack_ids.is_empty() or is_pending() or tick < _next_attack_tick or not source.get("alive", true) or source.get("stopped", false):
		return {}
	if float(source.get("distance_to_castle",INF)) > _max_range:
		return {}
	var snapshot := _snapshot(source)
	var eligible: Array[String] = []
	for id: String in _attack_ids:
		var attack := _record(id)
		if float(source.get("distance_to_castle", INF)) <= float(attack.range_px) and Rules.condition(attack.get("condition", {"op": "always"}), snapshot, units, context):
			eligible.append(id)
	if eligible.is_empty():
		return {}
	eligible.sort_custom(func(a: String, b: String) -> bool:
		var av := _record(a)
		var bv := _record(b)
		return a < b if av.priority == bv.priority else av.priority > bv.priority
	)
	var attack_id: String = eligible[0]
	var attack := _record(attack_id)
	if attack.kind=="melee" and melee_gate.is_valid() and not melee_gate.call():
		return {}
	var volleys: Array[Dictionary] = []
	var anchor := "body"
	if attack.has("sequence_ability_id"):
		var ability: Dictionary = _database.definition("abilities", attack.sequence_ability_id)
		var has_volley := false
		for action: Dictionary in ability.actions:
			if action.op == "volley_sequence":
				has_volley = true
		if not has_volley:
			_manual_pending = true
			_manual_cancel = attack.cancel_on
			return {"attack_id":attack_id,"source_id":_id,"windup_end":tick + Rules.ticks(attack.windup_s),
				"volleys":[],"manual_ability_id":attack.sequence_ability_id}
		for action: Dictionary in ability.actions:
			if action.op != "volley_sequence":
				continue
			anchor = action.cycle_anchor
			for volley: Dictionary in action.volleys:
				if not Rules.condition(volley.get("condition", {"op": "always"}), snapshot, units, context):
					continue
				var selected := Rules.select(volley.source_selector, snapshot, units, context)
				selected.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.id) < int(b.id))
				var ref_id: String = attack_id if volley.attack_id == "active_attack" else volley.attack_id
				var concrete := _record(ref_id)
				volleys.append(_volley(volley, concrete, selected, snapshot))
	else:
		volleys.append(_volley({"id": "body", "delay_after_previous_s": 0.0, "freeze_origin": false,
			"range_policy": "own", "cancel_on_missing_source": true}, attack, [snapshot], snapshot))
	if volleys.is_empty():
		fault = "attack sequence has no eligible volley"
		return {}
	_plan = {"attack_id": attack_id, "cancel_on": attack.cancel_on, "volleys": volleys, "index": 0,
		"anchor": anchor, "counted": false, "period_ticks": maxi(1, Rules.ticks(float(attack.period_s) * period_mult)),
		"ready_tick": tick + Rules.ticks(attack.windup_s) + Rules.ticks(volleys[0].delay_after_previous_s)}
	return {"attack_id": attack_id, "source_id": _id, "windup_end": _plan.ready_tick, "volleys": volleys.duplicate(true)}

func _volley(config: Dictionary, attack: Dictionary, sources: Array, body: Dictionary) -> Dictionary:
	var shots: Array[Dictionary] = []
	var angles: Array = config.get("angle_override_deg", attack.angles_deg)
	var offsets: Array = config.get("origin_offsets_px", attack.get("origin_offsets_px", []))
	for source: Dictionary in sources:
		if config.range_policy == "own" and float(source.get("distance_to_castle", INF)) > float(attack.range_px):
			continue
		if config.range_policy == "boss_body" and float(body.get("distance_to_castle", INF)) > float(attack.range_px):
			continue
		if attack.kind == "melee":
			shots.append({"kind": "melee", "source_id": source.id, "damage": attack.damage, "on_hit_effect_ids": config.get("on_hit_effect_ids", attack.on_hit_effect_ids)})
			continue
		for i in angles.size():
			var offset := Vector2.ZERO
			if offsets.size() == angles.size():
				offset = Vector2(offsets[i][0], offsets[i][1])
			shots.append({"kind": "projectile", "source_id": source.id, "damage": attack.damage,
				"projectile_id": attack.projectile_id, "angle_deg": angles[i], "offset_px": offset,
				"freeze_origin": config.freeze_origin, "origin": source.position + offset,
				"on_hit_effect_ids": config.get("on_hit_effect_ids", attack.on_hit_effect_ids)})
	return {"id": config.id, "delay_after_previous_s": config.delay_after_previous_s, "shots": shots}

func cancel(reason: String) -> void:
	if not _plan.is_empty() and reason in _plan.cancel_on:
		_plan.clear()
	if _manual_pending and reason in _manual_cancel:
		_manual_pending = false

## Capacity callback reserves the whole surviving volley or rejects it. A
## rejected volley remains pending; its angles and source IDs never reroll.
## The caller owns releasing capacity as projectiles expire or subdivide.
func fire_due(tick: int, by_id: Dictionary, reserve: Callable) -> Array[Dictionary]:
	var delivered: Array[Dictionary] = []
	if tick < _last_tick:
		fault = "attack tick moved backwards"
		return delivered
	_last_tick = tick
	if _plan.is_empty() or not fault.is_empty():
		return delivered
	while not _plan.is_empty() and tick >= int(_plan.ready_tick):
		var volley: Dictionary = _plan.volleys[_plan.index]
		var shots: Array[Dictionary] = []
		var cost := 0
		for fixed: Dictionary in volley.shots:
			var state: Dictionary = by_id.get(int(fixed.source_id), {})
			if state.is_empty() or not state.get("alive", true) or state.get("stopped", false):
				continue
			var shot := fixed.duplicate(true)
			if shot.kind == "projectile":
				if not shot.freeze_origin:
					shot.origin = state.position + shot.offset_px
				cost += _capacity(shot.projectile_id)
			shots.append(shot)
		if cost > 0 and (not reserve.is_valid() or not reserve.call(cost)):
			break
		if not shots.is_empty():
			var counted: bool = volley.id == _plan.anchor and not _plan.counted
			if counted:
				_attack_count += 1
				_phase_attack_count += 1
				_plan.counted = true
				_next_attack_tick = tick + int(_plan.period_ticks)
			delivered.append({"volley_id": volley.id, "attack_id": _plan.attack_id, "tick": tick,
				"shots": shots, "reserved_capacity": cost, "cycle_anchor": counted})
		_plan.index += 1
		if _plan.index >= _plan.volleys.size():
			_plan.clear()
			break
		# Missing sources skip the gap, rather than delaying the surviving
		# already-planned follow-up volley.
		_plan.ready_tick = tick if shots.is_empty() else tick + Rules.ticks(_plan.volleys[_plan.index].delay_after_previous_s)
	return delivered

func _capacity(projectile_id: String) -> int:
	var projectile: Dictionary = _database.definition("projectiles", projectile_id)
	if projectile.split == null:
		return 1
	return 1 + projectile.split.child_angles_deg.size() * _capacity(projectile.split.child_projectile_id)

func pending_warnings(tick: int, by_id: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _plan.is_empty():
		return out
	var due := int(_plan.ready_tick)
	for index in range(int(_plan.index),_plan.volleys.size()):
		var volley: Dictionary = _plan.volleys[index]
		if index > int(_plan.index):
			due += Rules.ticks(volley.delay_after_previous_s)
		for shot: Dictionary in volley.shots:
			var source: Dictionary = by_id.get(int(shot.source_id),{})
			if source.is_empty() or not source.get("alive",true) or source.get("stopped",false):
				continue
			if shot.kind=="projectile":
				var origin: Vector2 = shot.origin if shot.freeze_origin else Vector2(source.position)+Vector2(shot.offset_px)
				out.append({"owner":shot.source_id,"origin":origin,"angle":shot.angle_deg,"ticks":maxi(0,due-tick)})
	return out

func needs_tick(tick:int, source:Dictionary, allow_new:bool)->bool:
	return not fault.is_empty() or is_pending() or (allow_new and not _attack_ids.is_empty() and tick>=_next_attack_tick and float(source.get("distance_to_castle",INF))<=_max_range)

func is_pending() -> bool:
	return _manual_pending or not _plan.is_empty()

func request_attack(id: String, tick: int, source: Dictionary, units: Array, context: Dictionary, melee_gate: Callable = Callable()) -> Dictionary:
	if not _plan.is_empty() or source.is_empty() or _record(id).is_empty():
		return {}
	var prior := _attack_ids
	var due := _next_attack_tick
	var was_manual := _manual_pending
	_manual_pending = false
	_attack_ids = [id]
	_refresh_range()
	_next_attack_tick = tick
	var result := begin(tick, source, units, context, 1.0, melee_gate)
	_attack_ids = prior
	_refresh_range()
	if result.is_empty():
		_next_attack_tick = due
		_manual_pending = was_manual
	elif not _plan.is_empty():
		_plan.ready_tick = tick
	return result
