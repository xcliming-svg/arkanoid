extends RefCounted
## One unit's active-effect ledger. Direct HP/damage effects are returned to
## the host so they use the same damage, death, shield and reward pipeline.
const Rules = preload("res://scripts/world/campaign_v3_rules.gd")
var _groups: Dictionary = {}

func is_empty() -> bool:
	return _groups.is_empty()

func expire(now: int) -> void:
	for group: String in _groups.keys():
		var records: Array = _groups[group]
		for index in range(records.size() - 1, -1, -1):
			if records[index].end_tick >= 0 and records[index].end_tick <= now:
				records.remove_at(index)
		if records.is_empty():
			_groups.erase(group)

func apply(id: String, data: Dictionary, target: Dictionary, now: int, source_id: int = 0) -> Dictionary:
	if not target.get("alive", true) or (target.role == "boss_body" and not data.allow_boss_body):
		return {"applied": false}
	expire(now)
	var amount := float(data.amount.value)
	if data.amount.basis == "target_max_hp_pct":
		amount *= float(target.max_hp) / 100.0
	if data.kind in ["heal", "damage"]:
		return {"applied": true, "instant": data.kind, "amount": amount, "damage_type": data.get("damage_type", "")}
	if data.get("apply_to", "") == "castle_player_bridge":
		return {"applied": true, "bridge": data.status_id, "amount": amount, "duration_s": data.duration_s}
	var group: String = data.stacking.group
	var policy: String = data.stacking.policy
	var records: Array = _groups.get(group, [])
	var end := -1 if data.duration_s == null else now + Rules.ticks(data.duration_s)
	var record := {"id": id, "data": data, "amount": amount, "end_tick": end, "source_id": source_id, "refresh_tick": now}
	match policy:
		"no_stack":
			if not records.is_empty():
				return {"applied": false}
		"refresh":
			records.clear()
		"replace_stronger":
			if not records.is_empty():
				var old: Dictionary = records[0]
				var is_lower_better: bool = data.kind == "stat_modifier" and data.attribute in ["move_speed_mult", "attack_period_mult", "incoming_damage_mult"] and amount <= 1.0 and old.amount <= 1.0
				if (is_lower_better and amount > old.amount) or (not is_lower_better and amount < old.amount):
					return {"applied": false}
				records.clear()
		"stack_capped":
			if records.size() >= int(data.stacking.max_stacks):
				return {"applied": false}
	records.append(record)
	_groups[group] = records
	return {"applied": true}

func remove(id: String) -> void:
	for group: String in _groups.keys():
		var records: Array = _groups[group]
		for index in range(records.size() - 1, -1, -1):
			if records[index].id == id:
				records.remove_at(index)
		if records.is_empty():
			_groups.erase(group)

func active_ids() -> Array[String]:
	var ids: Array[String] = []
	for records: Array in _groups.values():
		for record: Dictionary in records:
			if not record.id in ids:
				ids.append(record.id)
	ids.sort()
	return ids

func modifier(attribute: String) -> float:
	var result := 1.0
	for records: Array in _groups.values():
		for record: Dictionary in records:
			if record.data.kind == "stat_modifier" and record.data.attribute == attribute:
				result *= record.amount
	return result

func consume_barrier(damage: float) -> float:
	var left := maxf(damage, 0.0)
	for group: String in _groups.keys():
		var records: Array = _groups[group]
		var index := 0
		while index < records.size() and left > 0.0:
			var record: Dictionary = records[index]
			if record.data.kind != "barrier":
				index += 1
				continue
			var absorbed := minf(left, record.amount)
			record.amount -= absorbed
			left -= absorbed
			if record.amount <= 0.0:
				records.remove_at(index)
			else:
				index += 1
		if records.is_empty():
			_groups.erase(group)
	return left

func barrier_total() -> float:
	var amount := 0.0
	for records: Array in _groups.values():
		for record: Dictionary in records:
			if record.data.kind == "barrier":
				amount += float(record.amount)
	return amount

## Permanent support modifiers are refreshed only while the live support
## selector still includes the target. Timed barriers and self modifiers retain
## their original expiration.
func prune_auras(now: int, live_sources: Dictionary) -> void:
	for group: String in _groups.keys():
		var records: Array = _groups[group]
		for index in range(records.size() - 1, -1, -1):
			var record: Dictionary = records[index]
			if record.data.kind == "stat_modifier" and record.end_tick < 0 and record.source_id != 0:
				if not live_sources.get(record.source_id, false) or int(record.refresh_tick) < now - 1:
					records.remove_at(index)
		if records.is_empty():
			_groups.erase(group)


func barrier_by_kind() -> Dictionary:
	var values := {}
	for records: Array in _groups.values():
		for record: Dictionary in records:
			if record.data.kind=="barrier":
				var key: String=record.data.barrier_kind
				values[key]=float(values.get(key,0.0))+float(record.amount)
	return values
