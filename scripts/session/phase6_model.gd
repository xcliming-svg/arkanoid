extends RefCounted
## Session-local UI provider. No persistence or actual combat effects.
signal changed
const Definitions = preload("res://assets/ui/data/skill_definitions.gd")
const THRESHOLDS: Array[int] = [0, 0, 6, 14, 24, 36]
const SPECIAL: Array[String] = ["bomb", "fire", "ice"]
const WALL_LIMIT: int = 50
const WALL_PACK: int = 20
const WALL_INITIAL: int = 10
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
var _seconds: int = 900
var _stock: int = 0
var _placed: int = 0
var _wall_initialized: bool = false
var _building: bool = false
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

func total_rank() -> int:
	var total: int = 0
	for id in _ranks:
		total += rank(id)
	return total

func capacity() -> int:
	var count: int = 0
	for threshold in THRESHOLDS:
		if total_rank() >= threshold:
			count += 1
	return count

func eligible(id: String) -> bool:
	return _defs.has(id) and rank(id) > 0 and int(_defs[id].extra) > 0

func _ancestors(id: String, out: Dictionary) -> void:
	for parent in _defs[id].req:
		if not out.has(parent):
			out[parent] = true
			_ancestors(parent, out)

func incompatible_specializations(id: String) -> Array[String]:
	var result: Array[String] = []
	if not _defs.has(id):
		return result
	var ancestors: Dictionary = {}
	_ancestors(id, ancestors)
	for branch in SPECIAL:
		if branch != id and not ancestors.has(branch):
			continue
		for other in SPECIAL:
			if other != branch and not other in result:
				result.append(other)
	return result

func excluded(id: String) -> bool:
	if not _defs.has(id):
		return true
	for other in incompatible_specializations(id):
		if rank(other) > 0:
			return true
	return false

func missing(id: String) -> Array[String]:
	var result: Array[String] = []
	if _defs.has(id):
		for parent in _defs[id].req:
			if rank(parent) < int(_defs[id].reqLevels[parent]):
				result.append(parent)
	return result

func state(id: String) -> String:
	if rank(id) > 0:
		return "owned"
	if excluded(id):
		return "excluded"
	return "locked" if not missing(id).is_empty() else "available"

func _discover() -> void:
	for id in _defs:
		if rank(id) > 0 or _defs[id].req.is_empty():
			_discovered[id] = true
		for parent in _defs[id].req:
			if rank(parent) > 0:
				_discovered[id] = true

func price(id: String, level: int) -> int:
	return 20 + 5 * (int(_defs[id].stage) - 1) + 15 * level if _defs.has(id) else 0

func refund_value(id: String) -> int:
	var history: Array = _paid.get(id, [])
	return int(history.back()) if not history.is_empty() else 0

func refund_blockers(id: String) -> Array[String]:
	var blockers: Array[String] = []
	for child in _defs:
		if rank(child) > 0 and id in _defs[child].req and rank(id) - 1 < int(_defs[child].reqLevels[id]):
			blockers.append(child)
	return blockers

func wall_pack() -> int:
	return maxi(0, mini(WALL_PACK, WALL_LIMIT - _stock - _placed))

func snapshot() -> Dictionary:
	return {"revision": _revision, "ranks": _ranks.duplicate(true), "paid": _paid.duplicate(true), "discovered": _discovered.duplicate(), "seen": _seen.duplicate(), "slots": _slots.duplicate(), "bonus": _bonus.duplicate(), "coins": _coins, "capacity": capacity(), "total_rank": total_rank(), "hp": _hp, "max_hp": _max_hp, "kills": _kills, "seconds": _seconds, "stock": _stock, "placed": _placed, "building": _building, "ended": _ended}

func _result(ok: bool, reason: StringName = &"") -> Dictionary:
	return {"ok": ok, "reason": reason}

func _publish() -> Dictionary:
	_revision += 1
	_publishing = true
	changed.emit()
	_publishing = false
	return _result(true)

func _allowed(mode: String, revision: int) -> bool:
	return not _publishing and _interactive and _mode == mode and revision == _revision

## App-owned lifecycle; only called after successful router commit.
func activate(mode: String) -> void:
	_mode = mode
	_interactive = mode in ["battle", "skill_tree"]
	_building = false
	if mode == "battle":
		for id in _bonus.keys():
			if not id in _slots:
				_bonus.erase(id)
		if rank("wallUnlock") > 0 and not _wall_initialized:
			_stock = WALL_INITIAL
			_wall_initialized = true
	_publish()

func set_interactive(enabled: bool) -> void:
	var next: bool = enabled and _mode in ["battle", "skill_tree"]
	if next == _interactive and (next or not _building):
		return
	_interactive = next
	if not _interactive:
		_building = false
	_publish()

func purchase_reason(id: String) -> StringName:
	if not _defs.has(id):
		return &"P6_INVALID"
	if rank(id) >= int(_defs[id].max):
		return &"P6_MAX"
	if excluded(id) or not missing(id).is_empty():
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
	return _publish()

func refund_rank(id: String, revision: int) -> Dictionary:
	if not _allowed("skill_tree", revision):
		return _result(false, &"P6_STALE")
	if rank(id) == 0 or refund_value(id) == 0 or not refund_blockers(id).is_empty() or refund_value(id) > 2147483647 - _coins:
		return _result(false, &"P6_REFUND_BLOCKED")
	var history: Array = _paid[id]
	_coins += int(history.pop_back())
	_ranks[id] = rank(id) - 1
	for i in range(_slots.size()):
		if i >= capacity() or not eligible(_slots[i]):
			_slots[i] = ""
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
	if _ended:
		return &"P6_ENDED"
	if slot < 0 or slot >= _slots.size() or not eligible(_slots[slot]):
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

func buy_wall(revision: int) -> Dictionary:
	if not _allowed("battle", revision) or _ended or rank("wallUnlock") == 0:
		return _result(false, &"P6_INVALID")
	var pack: int = wall_pack()
	if pack == 0 or _coins < pack:
		return _result(false, &"P6_MAX" if pack == 0 else &"P6_POOR")
	_stock += pack
	_coins -= pack
	return _publish()

func set_building(enabled: bool, revision: int) -> Dictionary:
	if not _allowed("battle", revision) or (enabled and (_ended or rank("wallUnlock") == 0)):
		return _result(false, &"P6_INVALID")
	if _building == enabled:
		return _result(true)
	_building = enabled
	return _publish()

## Future world adapter commands; valid independent of visible screen.
func set_health(current: float, maximum: float) -> Dictionary:
	if _publishing or not is_finite(current) or not is_finite(maximum) or maximum <= 0.0:
		return _result(false, &"P6_INVALID")
	_max_hp = maximum
	_hp = clampf(current, 0.0, maximum)
	return _publish()

func set_combat_status(kills: int, seconds: int, placed: int, ended: bool) -> Dictionary:
	if _publishing or kills < 0 or seconds < 0 or placed < 0 or placed > WALL_LIMIT - _stock:
		return _result(false, &"P6_INVALID")
	_kills = kills
	_seconds = seconds
	_placed = placed
	_ended = ended
	if ended:
		_building = false
	return _publish()

## Provider-only economy/stock commands. Actual award/placement rules remain external.
func credit_coins(amount: int) -> Dictionary:
	if _publishing or amount < 0 or amount > 2147483647 - _coins:
		return _result(false, &"P6_INVALID")
	_coins += amount
	return _publish()

func set_wall_inventory(stock: int, placed: int) -> Dictionary:
	if _publishing or rank("wallUnlock") == 0 or stock < 0 or placed < 0 or stock > WALL_LIMIT or placed > WALL_LIMIT - stock:
		return _result(false, &"P6_INVALID")
	_stock = stock
	_placed = placed
	_wall_initialized = true
	return _publish()
