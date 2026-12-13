extends RefCounted
## Session-local V5 growth and battle request model.
signal changed
# Read-only diagnostic events; never used to decide combat state.
signal combat_metric(key: String, amount: float)
const Definitions = preload("res://assets/ui/data/skill_definitions.gd")
const THRESHOLDS: Array[int] = [0, 0, 5, 8, 11, 14]
const DEFAULT_BATTLE_SECONDS: int = 900
var _defs: Dictionary = {}
var _ranks: Dictionary = {}
var _paid: Dictionary = {}
var _seen: Dictionary = {}
var _discovered: Dictionary = {}
var _slots: Array[String] = ["", "", "", "", "", ""]
var _bonus: Dictionary = {}
var _coins: int = 300
var _hp: float = 100.0
var _max_hp: float = 100.0
var _kills: int = 0
var _seconds: int = DEFAULT_BATTLE_SECONDS
var _cooldowns: Dictionary = {}
var _battle_active: bool = false
var _battle_started: bool = false
var _world_request: Callable
var _requesting: bool = false
var _basic_time: float = 0.0
var _aux_time: float = 0.0
var _repair_time: float = 0.0
var _emergency_cd: float = 0.0
var _shield_hp: float = 0.0
var _shield_time: float = 0.0
var _defense_times: Dictionary = {}
var _wall_requests: Dictionary = {}
var _request_sequence: int = 0
var _ui_tick: float = 0.0
var _ended: bool = false
var _mode: String = ""
var _interactive: bool = false
var _revision: int = 0
var _publishing: bool = false

func _init() -> void:
	for n in Definitions.NODES:
		_defs[n.id] = n
	_discover()

func definition(id: String) -> Dictionary:
	return _defs.get(id, {}).duplicate(true)

func ids() -> Array:
	return _defs.keys()

func rank(id: String) -> int:
	return int(_ranks.get(id, 0))

func active_count() -> int:
	var count: int = 0
	for id in _defs:
		if _defs[id].type == "A" and rank(id) > 0:
			count += 1
	return count

func capacity() -> int:
	var count: int = 0
	var acquired: int = active_count()
	for threshold in THRESHOLDS:
		if acquired >= threshold:
			count += 1
	return count

func eligible(id: String) -> bool:
	return _defs.has(id) and rank(id) > 0 and _defs[id].type == "A"

static func prerequisites_met(data: Dictionary, ranks: Dictionary) -> bool:
	for parent in data.req:
		if int(ranks.get(parent, 0)) < 1:
			return false
	if data.owners.is_empty():
		return true
	for parent in data.owners:
		if int(ranks.get(parent, 0)) >= 1:
			return true
	return false

func state(id: String) -> String:
	if rank(id) > 0:
		return "owned"
	if not _defs.has(id):
		return "locked"
	return "available" if prerequisites_met(_defs[id], _ranks) else "locked"

func _discover() -> void:
	for id in _defs:
		if rank(id) > 0 or (_defs[id].req.is_empty() and _defs[id].owners.is_empty()):
			_discovered[id] = true
		for parent in _defs[id].req + _defs[id].owners:
			if rank(parent) > 0:
				_discovered[id] = true

func price(id: String, level: int) -> int:
	return 20 + 5 * (int(_defs[id].stage) - 1) + 15 * level if _defs.has(id) else 0

func refund_value(id: String) -> int:
	var history: Array = _paid.get(id, [])
	return int(history.back()) if not history.is_empty() else 0

func refund_blockers(id: String) -> Array[String]:
	var blockers: Array[String] = []
	var next: Dictionary = _ranks.duplicate()
	next[id] = maxi(0, rank(id) - 1)
	for child in _defs:
		if int(next.get(child, 0)) > 0 and not prerequisites_met(_defs[child], next):
			blockers.append(child)
	return blockers

func value(id: String, permanent: int = -1, extra: int = -1) -> float:
	if not _defs.has(id):
		return 0.0
	return Definitions.value(_defs[id], rank(id) if permanent < 0 else permanent, int(_bonus.get(id, 0)) if extra < 0 else extra)

func snapshot() -> Dictionary:
	return {"revision": _revision, "ranks": _ranks.duplicate(true), "paid": _paid.duplicate(true), "discovered": _discovered.duplicate(), "seen": _seen.duplicate(), "slots": _slots.duplicate(), "bonus": _bonus.duplicate(), "coins": _coins, "capacity": capacity(), "active_count": active_count(), "hp": _hp, "max_hp": _max_hp, "kills": _kills, "seconds": _seconds, "ended": _ended, "cooldowns": _cooldowns.duplicate(), "battle_active": _battle_active, "interactive": _interactive, "shield_hp": _shield_hp, "shield_time": _shield_time, "defense_times": _defense_times.duplicate(), "wall_requests": _wall_requests.duplicate(true)}

func _result(ok: bool, reason: StringName = &"") -> Dictionary:
	return {"ok": ok, "reason": reason}

func _publish() -> Dictionary:
	_revision += 1
	_publishing = true
	changed.emit()
	_publishing = false
	return _result(true)

func _allowed(mode: String, revision: int) -> bool:
	return not _publishing and not _requesting and _interactive and _mode == mode and revision == _revision

## App-owned lifecycle; only called after successful router commit.
func activate(mode: String) -> void:
	if _publishing or _requesting:
		return
	_mode = mode
	_interactive = mode in ["battle", "skill_tree"]
	if mode == "battle" and not _battle_started:
		start_battle()
	elif mode == "result":
		end_battle()
	else:
		_publish()

func set_interactive(enabled: bool) -> void:
	if _publishing or _requesting:
		return
	var next: bool = enabled and _mode in ["battle", "skill_tree"]
	if next == _interactive:
		return
	_interactive = next
	_publish()

func _reset_battle_state() -> void:
	_bonus.clear()
	_cooldowns.clear()
	_defense_times.clear()
	_wall_requests.clear()
	_ui_tick = 0.0
	_basic_time = 0.0
	_aux_time = 0.0
	_repair_time = 0.0
	_emergency_cd = 0.0
	_shield_hp = 0.0
	_shield_time = 0.0

func start_battle(duration: int = DEFAULT_BATTLE_SECONDS) -> void:
	if duration <= 0 or _publishing or _requesting:
		return
	_reset_battle_state()
	_battle_started = true
	_battle_active = true
	_ended = false
	_kills = 0
	_seconds = duration
	_max_hp = value("castleHP")
	_hp = _max_hp
	_publish()

func end_battle() -> void:
	if _publishing or _requesting:
		return
	_reset_battle_state()
	_battle_active = false
	_ended = true
	_publish()

func purchase_reason(id: String) -> StringName:
	if not _defs.has(id):
		return &"P6_INVALID"
	if rank(id) >= int(_defs[id].max):
		return &"P6_MAX"
	if not prerequisites_met(_defs[id], _ranks):
		return &"P6_LOCKED"
	if _coins < price(id, rank(id)):
		return &"P6_POOR"
	return &""

func buy_rank(id: String, revision: int) -> Dictionary:
	if not _allowed("skill_tree", revision):
		return _result(false, &"P6_STALE")
	var reason: StringName = purchase_reason(id)
	if not reason.is_empty():
		return _result(false, reason)
	var cost: int = price(id, rank(id))
	var history: Array = _paid.get(id, [])
	history.append(cost)
	_paid[id] = history
	_coins -= cost
	_ranks[id] = rank(id) + 1
	_discover()
	if id == "castleHP":
		_sync_max_hp()
	return _publish()

func refund_rank(id: String, revision: int) -> Dictionary:
	if not _allowed("skill_tree", revision):
		return _result(false, &"P6_STALE")
	if rank(id) == 0 or refund_value(id) == 0 or not refund_blockers(id).is_empty() or refund_value(id) > 2147483647 - _coins:
		return _result(false, &"P6_REFUND_BLOCKED")
	var history: Array = _paid[id]
	_coins += int(history.pop_back())
	_ranks[id] = rank(id) - 1
	if rank(id) == 0:
		_bonus.erase(id)
	for i in range(_slots.size()):
		if not eligible(_slots[i]):
			_slots[i] = ""
	var limit: int = capacity()
	for i in range(limit, _slots.size()):
		var overflow: String = _slots[i]
		_slots[i] = ""
		if not overflow.is_empty():
			for target in range(limit):
				if _slots[target].is_empty():
					_slots[target] = overflow
					break
	if id == "castleHP":
		_sync_max_hp()
	return _publish()

func can_place(id: String, target: int, source: int, revision: int) -> bool:
	return _allowed("skill_tree", revision) and eligible(id) and target >= 0 and target < capacity() and _slots.find(id) == source and source != target

func place_skill(id: String, target: int, source: int, revision: int) -> Dictionary:
	if not can_place(id, target, source, revision):
		return _result(false, &"P6_INVALID")
	if source >= 0:
		_slots[source] = _slots[target]
	_slots[target] = id
	return _publish()

func equip_first(id: String, revision: int) -> Dictionary:
	if not _allowed("skill_tree", revision) or not eligible(id) or id in _slots:
		return _result(false, &"P6_INVALID")
	for i in range(capacity()):
		if _slots[i].is_empty():
			return place_skill(id, i, -1, revision)
	return _result(false, &"P6_FULL")

func unequip(index: int, revision: int) -> Dictionary:
	if not _allowed("skill_tree", revision) or index < 0 or index >= capacity() or _slots[index].is_empty():
		return _result(false, &"P6_INVALID")
	_slots[index] = ""
	return _publish()

func view_detail(id: String, revision: int) -> Dictionary:
	if not _allowed("skill_tree", revision) or not _defs.has(id):
		return _result(false, &"P6_INVALID")
	if state(id) in ["available", "owned"] and not _seen.has(id):
		_seen[id] = true
		return _publish()
	return _result(true)

func upgrade_reason(slot: int) -> StringName:
	if _ended or not _battle_active:
		return &"P6_ENDED"
	if not _interactive or _mode != "battle":
		return &"P6_PAUSED"
	if slot < 0 or slot >= capacity() or not eligible(_slots[slot]):
		return &"P6_INVALID"
	var id: String = _slots[slot]
	var level: int = int(_bonus.get(id, 0))
	if level >= int(_defs[id].extra):
		return &"P6_MAX"
	if _coins < price(id, level):
		return &"P6_POOR"
	return &""

func buy_upgrade(slot: int, expected_id: String, revision: int) -> Dictionary:
	if not _allowed("battle", revision) or slot < 0 or slot >= _slots.size() or _slots[slot] != expected_id:
		return _result(false, &"P6_STALE")
	var reason: StringName = upgrade_reason(slot)
	if not reason.is_empty():
		return _result(false, reason)
	var level: int = int(_bonus.get(expected_id, 0))
	_coins -= price(expected_id, level)
	_bonus[expected_id] = level + 1
	return _publish()

## World adapter returns true only after validating and accepting a request.
func set_world_adapter(adapter: Callable) -> void:
	if _publishing or _requesting:
		return
	_world_request = adapter
	_publish()

func cast_reason(slot: int) -> StringName:
	if _ended or not _battle_active:
		return &"P6_ENDED"
	if _mode != "battle" or not _interactive:
		return &"P6_PAUSED"
	if slot < 0 or slot >= capacity() or not eligible(_slots[slot]):
		return &"P6_INVALID"
	if float(_cooldowns.get(_slots[slot], 0.0)) > 0.0:
		return &"P6_COOLDOWN"
	if not _world_request.is_valid():
		return &"P6_WORLD_PENDING"
	return &""

func _cast_result(id: String, result: Dictionary) -> Dictionary:
	combat_metric.emit("cast/"+id+"/attempts",1.0)
	combat_metric.emit("cast/"+id+("/ok" if result.ok else "/rejected"),1.0)
	if not result.ok:
		combat_metric.emit("cast/"+id+"/reason/"+String(result.reason),1.0)
	return result

func cast(slot: int, expected_id: String, revision: int) -> Dictionary:
	var metric_id := expected_id if _defs.has(expected_id) else "invalid"
	if not _allowed("battle", revision) or slot < 0 or slot >= capacity() or _slots[slot] != expected_id:
		return _cast_result(metric_id,_result(false, &"P6_STALE"))
	var reason: StringName = cast_reason(slot)
	if not reason.is_empty():
		return _cast_result(metric_id,_result(false, reason))
	var request: Dictionary = skill_request(expected_id)
	if not _submit(request):
		return _cast_result(metric_id,_result(false, &"P6_WORLD_REJECTED"))
	_cooldowns[expected_id] = Definitions.cooldown(_defs[expected_id], rank(expected_id), int(_bonus.get(expected_id, 0)))
	if expected_id == "shield":
		_shield_hp = float(request.value)
		_shield_time = float(request.effect.duration)
	elif expected_id in ["blockade", "frontstop"]:
		_defense_times[expected_id] = float(request.value)
	elif expected_id == "wallUnlock":
		_wall_requests[request.request_id] = {"remaining": float(request.effect.duration), "growth_remaining": float(request.effect.growth_time), "height_ratio": float(request.value)}
	return _cast_result(metric_id,_publish())

func _submit(request: Dictionary) -> bool:
	if _requesting or not _world_request.is_valid():
		return false
	_request_sequence += 1
	request["request_id"] = _request_sequence
	_requesting = true
	var accepted: Variant = _world_request.call(request.duplicate(true))
	_requesting = false
	return accepted is bool and accepted

func _ball_request(source: String, id: String, amount: int, coefficient: float, diameter: float) -> Dictionary:
	return {"source": source, "kind": "ball", "id": id, "r": rank(id), "t": int(_bonus.get(id, 0)), "e": rank(id) + int(_bonus.get(id, 0)), "count": amount, "base_damage": value("attack"), "damage_coefficient": coefficient, "damage": value("attack") * coefficient, "diameter": diameter, "speed": value("speed"), "lifetime": value("life"), "pierce": 0, "effect": {}}

func skill_request(id: String) -> Dictionary:
	if not eligible(id):
		return {}
	var data: Dictionary = _defs[id]
	var effect: Dictionary = data.effect.duplicate(true)
	var scalar: float = value(id)
	if effect.has("value_key"):
		effect[String(effect.value_key)] = scalar
	for key in effect.keys():
		if String(key).ends_with("_from"):
			effect[String(key).trim_suffix("_from")] = value(String(effect[key]))
	if effect.has("slow_base"):
		effect["slow"] = minf(float(effect.slow_cap), float(effect.slow_base) + float(effect.slow))
	var coefficient: float = float(effect.get("direct_scale", 1.0))
	if effect.has("damage_from"):
		coefficient = float(effect.damage)
	var request: Dictionary = _ball_request("main", id, 1, coefficient, scalar if id == "size" else 16.0)
	request["value"] = scalar
	request["effect"] = effect
	request["event_contract"] = {"event_id": "stable_per_physical_event", "ball_id": "unique_per_ball", "generation": 0}
	if effect.has("speed_scale"):
		request.speed *= float(effect.speed_scale)
	if id == "pierce":
		request.pierce = int(scalar)
	if effect.has("multiplier"):
		var periodic_scale: float = float(effect.get("burn_scale", effect.get("damage_scale", 1.0)))
		effect["effective_tick_scale"] = periodic_scale * float(effect.multiplier)
	if id == "split":
		effect["maximum_generation"] = 1 + int(effect.additional_generations)
	if id == "shield":
		effect["reflection_half_ratio"] = float(effect.reflection)
		effect["reflection_full_ratio"] = float(effect.reflection) * 2.0
	if effect.get("kind") == "defense":
		return {"source": "castle", "kind": "defense", "id": id, "r": rank(id), "t": int(_bonus.get(id, 0)), "e": rank(id) + int(_bonus.get(id, 0)), "count": 0, "value": scalar, "effect": effect}
	return request

func _sync_max_hp() -> void:
	_max_hp = value("castleHP")
	_hp = minf(_hp, _max_hp)

func shield_reflection_half_width(width: float) -> float:
	return width * value("wideShield") if _shield_time > 0.0 and _shield_hp > 0.0 else 0.0

func shield_reflection_full_width(width: float) -> float:
	return shield_reflection_half_width(width) * 2.0

func economy_rules() -> Dictionary:
	return {"coin_multiplier": value("coin"), "fountain_chance": value("coinfountain"), "fountain_extra": int(_defs.coinfountain.effect.extra_count), "heart_count": int(value("heart"))}

## Validate the full area swept by bottom-up growth against the world's occupancy.
func validate_wall_area(area: Rect2, field: Rect2, occupied: Array[Rect2]) -> bool:
	if not area.position.is_finite() or not area.size.is_finite() or not area.has_area():
		return false
	if not field.position.is_finite() or not field.size.is_finite() or not field.has_area() or not field.encloses(area):
		return false
	for rect in occupied:
		if area.intersects(rect):
			return false
	return true

func tick(delta: float) -> void:
	if _requesting or _publishing or not _battle_active or _ended or not _interactive or _mode != "battle" or not is_finite(delta) or delta <= 0.0:
		return
	var timed_state: bool = not _cooldowns.is_empty() or _shield_time > 0.0 or not _defense_times.is_empty() or not _wall_requests.is_empty()
	var boundary: bool = false
	for id in _cooldowns.keys():
		_cooldowns[id] = maxf(0.0, float(_cooldowns[id]) - delta)
		if _cooldowns[id] == 0.0:
			_cooldowns.erase(id)
			boundary = true
	for id in _defense_times.keys():
		_defense_times[id] = maxf(0.0, float(_defense_times[id]) - delta)
		if _defense_times[id] == 0.0:
			_defense_times.erase(id)
			boundary = true
	for request_id in _wall_requests.keys():
		var wall_state: Dictionary = _wall_requests[request_id]
		var was_growing: bool = float(wall_state.growth_remaining) > 0.0
		wall_state.remaining = maxf(0.0, float(wall_state.remaining) - delta)
		wall_state.growth_remaining = maxf(0.0, float(wall_state.growth_remaining) - delta)
		if wall_state.remaining == 0.0:
			_wall_requests.erase(request_id)
			boundary = true
		elif was_growing and wall_state.growth_remaining == 0.0:
			boundary = true
	if _shield_time > 0.0:
		_shield_time = maxf(0.0, _shield_time - delta)
		if _shield_time == 0.0:
			combat_metric.emit("castle/shield_expired_unused",_shield_hp)
			_shield_hp = 0.0
			boundary = true
	_emergency_cd = maxf(0.0, _emergency_cd - delta)
	_basic_time += delta
	var interval: float = value("rate")
	while _basic_time >= interval:
		_basic_time -= interval
		_submit(_ball_request("main", "", int(value("count")), 1.0, 10.0))
	if rank("aux") > 0:
		_aux_time += delta
		var aux_interval: float = float(_defs.aux.effect.interval)
		while _aux_time >= aux_interval:
			_aux_time -= aux_interval
			for i in range(int(value("aux") + value("auxexpand"))):
				_submit(_ball_request("aux_%d" % i, "", 1, float(_defs.aux.effect.damage_scale), 10.0))
	_repair_time += delta
	var repair_interval: float = float(_defs.repair.effect.interval)
	while _repair_time >= repair_interval:
		_repair_time -= repair_interval
		var prior: float = _hp
		_hp = minf(_max_hp, _hp + value("repair"))
		if _hp != prior:
			combat_metric.emit("castle/auto_repair_recovered",_hp-prior)
			boundary = true
	var before_emergency := _hp
	if _try_emergency():
		combat_metric.emit("castle/emergency_recovered_on_tick",_hp-before_emergency)
		boundary = true
	_ui_tick += delta
	if boundary or (timed_state and _ui_tick >= 0.1):
		_ui_tick = 0.0
		_publishing = true
		changed.emit()
		_publishing = false

func _try_emergency() -> bool:
	if rank("emergency") == 0 or _hp <= 0.0 or _hp > _max_hp * float(_defs.emergency.effect.threshold) or _emergency_cd > 0.0:
		return false
	_hp = minf(_max_hp, _hp + value("emergency"))
	_emergency_cd = float(_defs.emergency.effect.cooldown)
	return true

# Optional caller-owned report: authoritative values before end_battle
# clears defenses. The existing return value and V1 save remain unchanged.
func apply_castle_damage(amount: float, report: Variant = null) -> Dictionary:
	if _requesting or _publishing or not _battle_active or _ended or not _interactive or _mode != "battle" or not is_finite(amount) or amount < 0.0:
		return _result(false, &"P6_INVALID")
	var prior := _hp
	var damage: float = amount * (1.0 - value("def"))
	var absorbed: float = minf(damage, _shield_hp)
	_shield_hp -= absorbed
	if _shield_hp <= 0.0:
		_shield_time = 0.0
	_hp = maxf(0.0, _hp - damage + absorbed)
	var hp_damage := prior-_hp
	var recovery := 0.0
	if _hp>0.0:
		var before_recovery := _hp
		_try_emergency()
		recovery=_hp-before_recovery
	if report is Dictionary:
		report.merge({"raw_delivered":amount,"defense_prevented":amount-damage,"shield_absorbed":absorbed,"hp_damage":hp_damage,"overkill":maxf(0.0,damage-absorbed-hp_damage),"emergency_recovered_on_hit":recovery,"hp_net_decrease_on_hit":maxf(0.0,prior-_hp)},true)
	if _hp == 0.0:
		end_battle()
		return _result(true)
	return _publish()

## World-owned status, independent of UI scene lifetime.
func set_health(current: float, maximum: float) -> Dictionary:
	if _publishing or _requesting or not is_finite(current) or not is_finite(maximum) or maximum <= 0.0:
		return _result(false, &"P6_INVALID")
	_max_hp = maximum
	_hp = clampf(current, 0.0, maximum)
	return _publish()

func set_combat_status(kills: int, seconds: int, ended: bool) -> Dictionary:
	if _publishing or _requesting or kills < 0 or seconds < 0:
		return _result(false, &"P6_INVALID")
	_kills = kills
	_seconds = seconds
	if ended:
		end_battle()
		return _result(true)
	return _publish()

func credit_coins(amount: int) -> Dictionary:
	if _publishing or _requesting or amount < 0 or amount > 2147483647 - _coins:
		return _result(false, &"P6_INVALID")
	_coins += amount
	return _publish()
