extends RefCounted
## Per-unit ability bytecode interpreter. The host owns position, damage,
## projectiles, spawn admission and effects. Commands are emitted as validated
## dictionary records with a stable source ID; no enemy/stage-specific branches.
const Rules = preload("res://scripts/world/campaign_v3_rules.gd")
var _database: RefCounted
var _source_id := 0
var _abilities: Dictionary = {}
var _active: Dictionary = {}
var _pending_manual: Array[Dictionary] = []
var _state: Dictionary = {}
var _tick := 0
var _max_actions := 0
var _max_depth := 0
var _actions_this_tick := 0
var _hit_count := 0
var _attack_count := 0
var _phase_hits := 0
var _phase_attacks := 0
var _has_interval := false
var _next_interval_due := 9223372036854775807
var fault := ""

func configure(database: RefCounted, source_id: int, entered_tick: int, ability_ids: Array) -> void:
	_database = database
	_source_id = source_id
	_tick = entered_tick
	_max_actions = int(database.root().rules.limits.max_actions_per_unit_tick)
	_max_depth = int(database.root().rules.limits.max_event_chain_depth)
	_state.clear()
	_active.clear()
	_pending_manual.clear()
	_abilities.clear()
	_actions_this_tick = 0
	_hit_count = 0
	_attack_count = 0
	_phase_hits = 0
	_phase_attacks = 0
	fault = ""
	replace_abilities(ability_ids)

func replace_abilities(ability_ids: Array) -> void:
	_abilities.clear()
	_has_interval=false
	_next_interval_due=9223372036854775807
	for id: String in ability_ids:
		_abilities[id] = _database.definition("abilities", id)
		_has_interval = _has_interval or _abilities[id].trigger.event=="interval"
		var state:=_ensure_state(id)
		if _abilities[id].trigger.event=="interval":
			_next_interval_due=mini(_next_interval_due,int(state.next_tick))
	# Active commands belong to their original reservation. A phase change
	# changes future requests, not the committed windup or sequence.

func _ensure_state(id: String) -> Dictionary:
	if not _state.has(id):
		var ability: Dictionary = _database.definition("abilities", id)
		var trigger: Dictionary = ability.trigger
		var next_tick := _tick + Rules.ticks(trigger.get("start_delay_s", 0.0))
		_state[id] = {"uses": 0, "ready_tick": _tick, "next_tick": next_tick, "count": 0}
	return _state[id]

func begin_tick(tick: int) -> void:
	if tick < _tick:
		fault = "ability clock moved backwards"
	elif tick > _tick:
		_tick = tick
		_actions_this_tick = 0

func cancel(reason: String) -> void:
	for channel: String in _active.keys():
		if reason in _active[channel].ability.cancel_on:
			_active.erase(channel)
	_pending_manual = _pending_manual.filter(func(task: Dictionary) -> bool:
		return not reason in _database.definition("abilities",task.id).cancel_on)

func reset_phase() -> void:
	_phase_hits = 0
	_phase_attacks = 0
	for id: String in _state:
		var ability: Dictionary = _database.definition("abilities", id)
		if ability.trigger.event == "every_n_hits" and ability.trigger.reset_on_phase_change:
			_state[id].count = 0

func _matches(trigger: Dictionary, event: String, payload: Dictionary, source: Dictionary, state: Dictionary) -> bool:
	var kind: String = trigger.event
	if kind == event:
		if kind in ["on_guard_link_broken", "on_guard_member_death", "on_guard_return"]:
			return payload.get("link_id", "") == trigger.link_id
		if kind == "on_barrier_break":
			return payload.get("barrier_kind", "") == trigger.barrier_kind
		if kind == "manual":
			return false
		return true
	if event == "on_hit":
		if kind == "hp_cross_down":
			var before := float(payload.get("previous_hp_pct", 100.0))
			var after := float(payload.get("hp_pct", 100.0))
			return before > trigger.threshold_pct and after <= trigger.threshold_pct
		if kind == "every_n_hits":
			for id: String in trigger.ignore_while_effect_ids:
				if id in source.get("effect_ids", []):
					return false
			state.count += 1
			if state.count >= int(trigger.count):
				state.count = 0
				return true
	if event == "on_attack_end" and kind == "every_n_attacks":
		state.count += 1
		if state.count >= int(trigger.count):
			state.count = 0
			return true
	return false

func _source_counts(source: Dictionary) -> Dictionary:
	var snapshot := source.duplicate()
	snapshot.attack_count = _attack_count
	snapshot.phase_attack_count = _phase_attacks
	snapshot.hit_count = _hit_count
	snapshot.phase_hit_count = _phase_hits
	return snapshot

func emit(event: String, payload: Dictionary, source: Dictionary, units: Array, context: Dictionary) -> Array[String]:
	if not fault.is_empty():
		return []
	if event == "on_hit":
		_hit_count += 1
		_phase_hits += 1
	elif event == "on_attack_end":
		_attack_count += 1
		_phase_attacks += 1
	var snapshot := _source_counts(source)
	var candidates: Array[String] = []
	for id: String in _abilities:
		var state := _ensure_state(id)
		if _matches(_abilities[id].trigger, event, payload, snapshot, state):
			candidates.append(id)
	return _start_candidates(candidates, snapshot, units, context, int(payload.get("depth", 0)))

func manual(ids: Array, source: Dictionary, units: Array, context: Dictionary, depth: int = 0) -> void:
	var candidates: Array[String] = []
	for id: String in ids:
		var ability: Dictionary = _database.definition("abilities", id)
		if not ability.is_empty():
			if _active.has(ability.channel):
				if not _pending_manual.any(func(task: Dictionary) -> bool: return task.id==id):
					_pending_manual.append({"id":id,"depth":depth})
			else:
				candidates.append(id)
	_start_candidates(candidates, _source_counts(source), units, context, depth)

func _start_candidates(ids: Array[String], source: Dictionary, units: Array, context: Dictionary, depth: int) -> Array[String]:
	var started: Array[String] = []
	if not fault.is_empty():
		return started
	if depth >= _max_depth:
		fault = "ability chain exceeded depth budget"
		return started
	ids.sort_custom(func(a: String, b: String) -> bool:
		var av: Dictionary = _database.definition("abilities", a)
		var bv: Dictionary = _database.definition("abilities", b)
		return a < b if av.priority == bv.priority else av.priority > bv.priority
	)
	for id: String in ids:
		var ability: Dictionary = _database.definition("abilities", id)
		var state := _ensure_state(id)
		if state.ready_tick > _tick or (ability.max_uses != null and state.uses >= int(ability.max_uses)):
			continue
		if not Rules.condition(ability.condition, source, units, context):
			continue
		var channel: String = ability.channel
		if _active.has(channel):
			continue
		state.uses += 1
		state.ready_tick = _tick + Rules.ticks(ability.cooldown_s)
		_active[channel] = {"id": id, "ability": ability, "index": 0, "ready_tick": _tick,
			"depth": depth, "volley_index": 0}
		started.append(id)
	return started

func has_work()->bool:
	return (_has_interval and _tick>=_next_interval_due) or not _active.is_empty() or not _pending_manual.is_empty() or not fault.is_empty()

func run(source: Dictionary, units: Array, context: Dictionary, event_ids: Array[String] = [], event_only: bool = false) -> Array[Dictionary]:
	var commands: Array[Dictionary] = []
	if not fault.is_empty() or (_abilities.is_empty() and _active.is_empty() and _pending_manual.is_empty()):
		return commands
	var snapshot := _source_counts(source)
	if not event_only:
		for task: Dictionary in _pending_manual.duplicate():
			var ability: Dictionary = _database.definition("abilities",task.id)
			if not _active.has(ability.channel):
				_pending_manual.erase(task)
				_start_candidates([task.id], snapshot, units, context, int(task.depth))
		var interval_ids: Array[String] = []
		_next_interval_due=9223372036854775807
		for id: String in _abilities:
			var ability: Dictionary = _abilities[id]
			if ability.trigger.event != "interval":
				continue
			var state := _ensure_state(id)
			if _tick >= state.next_tick:
				state.next_tick += maxi(1, Rules.ticks(ability.trigger.interval_s))
				interval_ids.append(id)
			_next_interval_due=mini(_next_interval_due,int(state.next_tick))
		_start_candidates(interval_ids, snapshot, units, context, 0)
	var channels: Array = _active.keys()
	channels.sort_custom(func(a: String, b: String) -> bool:
		var av: Dictionary = _active[a].ability
		var bv: Dictionary = _active[b].ability
		return a < b if av.priority == bv.priority else av.priority > bv.priority
	)
	for channel: String in channels:
		var task: Dictionary = _active[channel]
		if event_only and not task.id in event_ids:
			continue
		var ability: Dictionary = task.ability
		while task.ready_tick <= _tick:
			if task.index >= ability.actions.size():
				_active.erase(channel)
				break
			_actions_this_tick += 1
			if _actions_this_tick > _max_actions:
				fault = "ability exceeded per-unit action budget"
				return commands
			var action: Dictionary = ability.actions[task.index]
			var op: String = action.op
			if op == "wait":
				task.index += 1
				task.ready_tick = _tick + maxi(1, Rules.ticks(action.duration_s))
				break
			if op == "volley_sequence":
				var volley: Dictionary = action.volleys[task.volley_index]
				if Rules.condition(volley.get("condition", {"op": "always"}), snapshot, units, context):
					var sources := Rules.select(volley.source_selector, snapshot, units, context)
					for who: Dictionary in sources:
						commands.append({"op": "volley", "source_id": who.id, "ability_id": task.id,
							"tick": _tick, "depth": task.depth + 1, "data": volley})
				task.volley_index += 1
				if task.volley_index < action.volleys.size():
					task.ready_tick = _tick + Rules.ticks(action.volleys[task.volley_index].delay_after_previous_s)
					continue
				task.volley_index = 0
			else:
				var command := {"op": op, "source_id": _source_id, "ability_id": task.id,
					"tick": _tick, "depth": task.depth + 1, "data": action}
				if op in ["apply_effect", "remove_effect"]:
					var ids: Array[int] = []
					for target: Dictionary in Rules.select(action.target, snapshot, units, context):
						ids.append(int(target.id))
					command.target_ids = ids
				commands.append(command)
			task.index += 1
	return commands
