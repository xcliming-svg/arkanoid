extends RefCounted
## Per-phase schedule with a stable order, deterministic RNG and bounded work.
## Admission and rewards belong to the simulation; this class only issues requests.
const Rules = preload("res://scripts/world/campaign_v3_rules.gd")

var _events: Array[Dictionary] = []
var _seed := 0
var _stage_id := 0
var _clock := ""
var skipped: Array[Dictionary] = []
var _budget := 0
var _last_tick := -1
var fault := ""

func start(events: Array, seed: int, max_events_per_tick: int, stage_id: int = 0, clock: String = "") -> void:
	_events.clear()
	_seed = seed
	_stage_id = stage_id
	_clock = clock
	skipped.clear()
	_budget = max_events_per_tick
	_last_tick = -1
	fault = ""
	for event: Dictionary in events:
		_events.append({"event": event, "next_tick": Rules.ticks(event.at_s), "runs": 0, "done": false})

func clear() -> void:
	_events.clear()

func has_due(tick: int) -> bool:
	for state: Dictionary in _events:
		if not state.done and state.next_tick <= tick:
			return true
	return false

func issue(tick: int, source: Dictionary, units: Array, context: Dictionary) -> Array[Dictionary]:
	var requests: Array[Dictionary] = []
	if tick < _last_tick or not fault.is_empty():
		fault = "timeline tick moved backwards or was faulted"
		return requests
	_last_tick = tick
	var processed := 0
	while true:
		var ready: Array[Dictionary] = []
		for state: Dictionary in _events:
			if not state.done and state.next_tick <= tick:
				ready.append(state)
		if ready.is_empty():
			return requests
		ready.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			if a.next_tick != b.next_tick:
				return a.next_tick < b.next_tick
			if a.event.priority != b.event.priority:
				return a.event.priority > b.event.priority
			return a.event.id < b.event.id
		)
		for state: Dictionary in ready:
			processed += 1
			if processed > _budget:
				fault = "timeline exceeds per-tick event budget"
				return requests
			var event: Dictionary = state.event
			var details := context.duplicate()
			details.occurrence = state.runs + 1
			var due: int = state.next_tick
			if Rules.condition(event.get("condition", {"op": "always"}), source, units, details):
				requests.append({"event_id": event.id, "encounter_id": Rules.encounter_choice(event, source, units, details, _event_rng(event, due, details.occurrence)),
					"due_tick": due, "expiry_tick": due + Rules.ticks(event.ttl_s), "priority": event.priority,
					"overflow": event.overflow, "tags": event.tags, "learn_ids": event.learn_ids,
					"occurrence": state.runs + 1})
			else:
				skipped.append({"event_id": event.id, "due_tick": due, "occurrence": details.occurrence, "reason": "condition_false"})
			state.runs += 1
			if event.repeat_every_s == null or (event.max_runs != null and state.runs >= int(event.max_runs)):
				state.done = true
				continue
			state.next_tick += maxi(1, Rules.ticks(event.repeat_every_s))
			if event.until_s != null and state.next_tick > Rules.ticks(event.until_s):
				state.done = true
	return requests

## Seed per occurrence, not a shared stream: unrelated events and condition
## skips cannot change later weighted choices.
func _event_rng(event: Dictionary, due: int, occurrence: int) -> RandomNumberGenerator:
	var key := "%d:%d:%s:%s:%d:%d" % [_seed, _stage_id, _clock, event.id, due, occurrence]
	var rng := RandomNumberGenerator.new()
	rng.seed = key.sha256_text().substr(0, 15).hex_to_int()
	return rng


## Finite normal-phase occurrences not yet issued. Unbounded boss repeats
## are deliberately not counted as finite unrequested work.
func remaining_finite() -> int:
	var result := 0
	for state: Dictionary in _events:
		if state.done:
			continue
		var event: Dictionary=state.event
		if event.repeat_every_s==null:
			result+=1
			continue
		var remaining := 2147483647
		if event.max_runs!=null:
			remaining=mini(remaining,int(event.max_runs)-int(state.runs))
		if event.until_s!=null:
			remaining=mini(remaining,1+floori(float(Rules.ticks(event.until_s)-int(state.next_tick))/maxi(1,Rules.ticks(event.repeat_every_s))))
		if remaining!=2147483647:
			result+=maxi(0,remaining)
	return result

## Conservative, fixed-clock reservation for configured required events.
## Conditions and weighted alternatives are not evaluated early: their
## largest possible footprint is reserved until the event is issued/skipped.
func future_required_cells(now:int,lookahead:int,costs:Dictionary)->int:
	var total:=0
	var horizon:=now+lookahead
	for state:Dictionary in _events:
		if state.done or not costs.has(state.event.id):
			continue
		var event:Dictionary=state.event
		var due:int=state.next_tick
		if due<=now or due>horizon:
			continue
		var count:=1
		if event.repeat_every_s!=null:
			var interval:=maxi(1,Rules.ticks(event.repeat_every_s))
			var last:=horizon
			if event.until_s!=null:last=mini(last,Rules.ticks(event.until_s))
			count=1+maxi(0,floori(float(last-due)/float(interval)))
			if event.max_runs!=null:count=mini(count,int(event.max_runs)-int(state.runs))
		total+=maxi(0,count)*int(costs[event.id])
	return total
