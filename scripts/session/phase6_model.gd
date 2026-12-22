extends RefCounted
## Session-local V5 growth and battle request model.
signal changed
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
var _coins: int = 0
var _hp: float = 100.0
var _max_hp: float = 100.0
var _kills: int = 0
var _seconds: int = DEFAULT_BATTLE_SECONDS
var _cooldowns: Dictionary = {}
var _battle_active: bool = false
var _battle_started: bool = false
var _world_request: Callable
var _requesting: bool = false
var _main_delayed := false
var _basic_time: float = 0.0
var _aux_time: float = 0.0
var _repair_time: float = 0.0
var _emergency_cd: float = 0.0
var _shield_hp: float = 0.0
var _shield_time: float = 0.0
var _defense_times: Dictionary = {}
var _request_sequence: int = 0
var _ui_tick: float = 0.0
var _ended: bool = false
var _mode: String = ""
var _interactive: bool = false
var _revision: int = 0
var _publishing: bool = false
var _settling: bool = false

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
	return {"revision": _revision, "ranks": _ranks.duplicate(true), "paid": _paid.duplicate(true), "discovered": _discovered.duplicate(), "seen": _seen.duplicate(), "slots": _slots.duplicate(), "bonus": _bonus.duplicate(), "coins": _coins, "capacity": capacity(), "active_count": active_count(), "hp": _hp, "max_hp": _max_hp, "kills": _kills, "seconds": _seconds, "ended": _ended, "cooldowns": _cooldowns.duplicate(), "battle_active": _battle_active, "interactive": _interactive, "settling": _settling, "shield_hp": _shield_hp, "shield_time": _shield_time, "defense_times": _defense_times.duplicate()}

## v1 growth extension: only durable skill-node state. Temporary combat
## upgrades, cooldowns, projectiles and HP are intentionally not persisted.
func campaign_growth(stage: int) -> Dictionary:
	var out := {"campaign_version":1,"campaign_stage":stage,"campaign_coins":_coins}
	for id in _defs:
		if rank(id) > 0:
			out["campaign_rank_"+id] = rank(id)
		if _seen.has(id):
			out["campaign_seen_"+id] = 1
		if _discovered.has(id):
			out["campaign_discovered_"+id] = 1
		var slot := _slots.find(id)
		if slot >= 0:
			out["campaign_slot_"+id] = slot+1
	return out

## Restore only into a fresh, inactive provider. Validate completely before
## applying; rank prices are reconstructed using the unchanged V5 schedule.
func restore_campaign_growth(data: Dictionary) -> bool:
	if _battle_started or _interactive or _publishing or _requesting:
		return false
	if not _checkpoint_integer(data.get("campaign_version"),1,1):
		return false
	var stage: Variant = data.get("campaign_stage")
	var coins: Variant = data.get("campaign_coins")
	if not _checkpoint_integer(stage,1,16) or not _checkpoint_integer(coins,0,2147483647):
		return false
	if data.has("campaign_retry") and not _checkpoint_integer(data.campaign_retry,1,1):
		return false
	var ranks: Dictionary = {}
	var paid: Dictionary = {}
	var discovered: Dictionary = {}
	var seen: Dictionary = {}
	var slots: Array[String] = ["","","","","",""]
	# Existing v1 saves may contain the removed wall nodes. Preserve valid
	# purchases by refunding their original V5 prices and releasing the slot.
	var retired_ranks: Dictionary = {}
	for key in data:
		if not key is String:
			return false
		if not key.begins_with("campaign_") or key in ["campaign_version","campaign_stage","campaign_coins","campaign_retry"]:
			continue
		var matched := false
		for kind in ["rank","seen","discovered","slot"]:
			var prefix: String = "campaign_"+kind+"_"
			if not key.begins_with(prefix):
				continue
			matched = true
			var id: String = key.trim_prefix(prefix)
			var v: Variant = data[key]
			if id in ["wallUnlock","wall"]:
				match kind:
					"rank":
						if not _checkpoint_integer(v,1,1 if id == "wallUnlock" else 5):
							return false
						retired_ranks[id] = int(v)
					"seen","discovered":
						if not _checkpoint_integer(v,1,1):
							return false
					"slot":
						if id != "wallUnlock" or not _checkpoint_integer(v,1,6) or not slots[int(v)-1].is_empty():
							return false
						slots[int(v)-1] = id
				break
			if not _defs.has(id):
				return false
			match kind:
				"rank":
					if not _checkpoint_integer(v,1,int(_defs[id].max)):
						return false
					ranks[id] = int(v)
					var history: Array = []
					for level in range(int(v)):
						history.append(price(id,level))
					paid[id] = history
				"seen","discovered":
					if not _checkpoint_integer(v,1,1):
						return false
					if kind == "seen":
						seen[id] = true
					else:
						discovered[id] = true
				"slot":
					if not _checkpoint_integer(v,1,6) or _defs[id].type != "A" or not slots[int(v)-1].is_empty():
						return false
					slots[int(v)-1] = id
			break
		if not matched:
			return false
	var acquired := 0
	for id in ranks:
		if not prerequisites_met(_defs[id],ranks):
			return false
		if _defs[id].type == "A":
			acquired += 1
	var had_wall: bool = retired_ranks.has("wallUnlock")
	if (retired_ranks.has("wall") and not had_wall) or (had_wall and int(ranks.get("def",0)) < 1):
		return false
	var limit := 0
	var old_limit := 0
	for threshold in THRESHOLDS:
		if acquired >= threshold:
			limit += 1
		if acquired + (1 if had_wall else 0) >= threshold:
			old_limit += 1
	for i in range(slots.size()):
		if slots[i].is_empty():
			continue
		if i >= old_limit or (slots[i] == "wallUnlock" and not had_wall) or (slots[i] != "wallUnlock" and not ranks.has(slots[i])):
			return false
		if slots[i] == "wallUnlock":
			slots[i] = ""
	# Capacity can shrink by one when a purchased active is removed.
	for i in range(limit, slots.size()):
		var overflow: String = slots[i]
		slots[i] = ""
		if not overflow.is_empty():
			for target in range(limit):
				if slots[target].is_empty():
					slots[target] = overflow
					break
	var refunded := 0
	for id in retired_ranks:
		for level in range(int(retired_ranks[id])):
			refunded += 25 + 15 * level
	if refunded > 2147483647 - int(coins):
		return false
	_ranks = ranks
	_paid = paid
	_discovered = discovered
	_seen = seen
	_slots = slots
	_coins = int(coins) + refunded
	_discover()
	_max_hp = value("castleHP")
	_hp = _max_hp
	return true

static func _checkpoint_integer(value: Variant, low: int, high: int) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value) >= low and float(value) <= high and floor(float(value)) == float(value)

func _result(ok: bool, reason: StringName = &"") -> Dictionary:
	return {"ok": ok, "reason": reason}

func _publish() -> Dictionary:
	_revision += 1
	_publishing = true
	changed.emit()
	_publishing = false
	return _result(true)

func _allowed(mode: String, revision: int) -> bool:
	return not _settling and not _publishing and not _requesting and _interactive and _mode == mode and revision == _revision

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
	_settling = false
	_bonus.clear()
	_cooldowns.clear()
	_defense_times.clear()
	_ui_tick = 0.0
	_main_delayed = false
	_basic_time = 0.0
	_aux_time = 0.0
	_repair_time = 0.0
	_emergency_cd = 0.0
	_shield_hp = 0.0
	_shield_time = 0.0

func start_battle() -> void:
	if _publishing or _requesting:
		return
	_reset_battle_state()
	_battle_started = true
	_battle_active = true
	_ended = false
	_kills = 0
	_seconds = DEFAULT_BATTLE_SECONDS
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
	if _settling or _ended or not _battle_active:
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
	if _settling or _ended or not _battle_active:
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

func cast(slot: int, expected_id: String, revision: int) -> Dictionary:
	if not _allowed("battle", revision) or slot < 0 or slot >= capacity() or _slots[slot] != expected_id:
		return _result(false, &"P6_STALE")
	var reason: StringName = cast_reason(slot)
	if not reason.is_empty():
		return _result(false, reason)
	var request: Dictionary = skill_request(expected_id)
	if not _submit(request):
		return _result(false, &"P6_WORLD_REJECTED")
	_cooldowns[expected_id] = Definitions.cooldown(_defs[expected_id], rank(expected_id), int(_bonus.get(expected_id, 0)))
	if expected_id == "shield":
		_shield_hp = float(request.value)
		_shield_time = float(request.effect.duration)
	elif expected_id in ["blockade", "frontstop"]:
		_defense_times[expected_id] = float(request.value)
	return _publish()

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

# Same request for automatic fire and the read-only trajectory preview.
func basic_ball_request() -> Dictionary:
	return _ball_request("main", "", int(value("count")), 1.0, 14.0)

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
	var request: Dictionary = _ball_request("main", id, 1, coefficient, scalar if id == "size" else 14.0)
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

func tick(delta: float) -> void:
	if _settling or _requesting or _publishing or not _battle_active or _ended or not _interactive or _mode != "battle" or not is_finite(delta) or delta <= 0.0:
		return
	var timed_state: bool = not _cooldowns.is_empty() or _shield_time > 0.0 or not _defense_times.is_empty()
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
	if _shield_time > 0.0:
		_shield_time = maxf(0.0, _shield_time - delta)
		if _shield_time == 0.0:
			_shield_hp = 0.0
			boundary = true
	_emergency_cd = maxf(0.0, _emergency_cd - delta)
	_basic_time += delta
	var interval: float = value("rate")
	while _basic_time+1e-9 >= interval:
		_main_delayed = false
		_basic_time -= interval
		_submit(basic_ball_request())
	if rank("aux") > 0:
		_aux_time += delta
		var aux_interval: float = float(_defs.aux.effect.interval)
		while _aux_time >= aux_interval:
			_aux_time -= aux_interval
			for i in range(int(value("aux") + value("auxexpand"))):
				_submit(_ball_request("aux_%d" % i, "", 1, float(_defs.aux.effect.damage_scale), 7.0))
	_repair_time += delta
	var repair_interval: float = float(_defs.repair.effect.interval)
	while _repair_time >= repair_interval:
		_repair_time -= repair_interval
		var prior: float = _hp
		_hp = minf(_max_hp, _hp + value("repair"))
		if _hp != prior:
			boundary = true
	if _try_emergency():
		boundary = true
	_ui_tick += delta
	if boundary or (timed_state and _ui_tick >= 0.1):
		_ui_tick = 0.0
		_publishing = true
		changed.emit()
		_publishing = false

func delay_main(ticks: int) -> void:
	if ticks > 0 and not _main_delayed and can_advance_battle():
		_basic_time -= ticks/60.0
		_main_delayed = true

func _try_emergency() -> bool:
	if rank("emergency") == 0 or _hp <= 0.0 or _hp > _max_hp * float(_defs.emergency.effect.threshold) or _emergency_cd > 0.0:
		return false
	_hp = minf(_max_hp, _hp + value("emergency"))
	_emergency_cd = float(_defs.emergency.effect.cooldown)
	return true

func apply_castle_damage(amount: float) -> Dictionary:
	if _settling or _requesting or _publishing or not _battle_active or _ended or not _interactive or _mode != "battle" or not is_finite(amount) or amount < 0.0:
		return _result(false, &"P6_INVALID")
	var damage: float = amount * (1.0 - value("def"))
	var absorbed: float = minf(damage, _shield_hp)
	_shield_hp -= absorbed
	if _shield_hp <= 0.0:
		_shield_time = 0.0
	var before_hp := _hp
	_hp = maxf(0.0, _hp - damage + absorbed)
	var lost := before_hp - _hp
	var damaged_hp := _hp
	if _hp == 0.0:
		end_battle()
		var terminal := _result(true)
		terminal["hp_loss"] = lost
		terminal["absorbed"] = absorbed
		terminal["actual_heal"] = 0.0
		return terminal
	_try_emergency()
	var result := _publish()
	result["hp_loss"] = lost
	result["absorbed"] = absorbed
	result["actual_heal"] = maxf(0.0,_hp-damaged_hp)
	return result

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

# The skill tree is interactive too, but neither combat nor drops advance there.
func can_advance_battle() -> bool:
	return _battle_active and not _ended and _interactive and _mode == "battle" and not _publishing and not _requesting

## Settlement blocks ordinary battle commands but keeps the reward channel open.
func set_settling(enabled: bool) -> void:
	if _publishing or _requesting or not _battle_active or _ended or _settling == enabled:
		return
	_settling = enabled
	_publish()

func apply_drop_rewards(coins: int, heal: float) -> Dictionary:
	if not can_advance_battle() or _hp <= 0.0 or coins < 0 or coins > 2147483647 - _coins or not is_finite(heal) or heal < 0.0:
		return _result(false, &"P6_INVALID")
	var actual := minf(heal, maxf(0.0,_max_hp-_hp))
	_coins += coins
	_hp += actual
	var result := _publish() if coins > 0 or actual > 0.0 else _result(true)
	result["actual_heal"] = actual
	return result
