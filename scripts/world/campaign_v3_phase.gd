extends RefCounted
## Boss phases are monotonic. A damage event may cross multiple thresholds;
## each crossed phase's exit/enter actions are returned once in data order.

var _profile: Dictionary
var _index := -1
var _base: Dictionary

func configure(profile: Dictionary, base: Dictionary) -> void:
	_profile = profile
	_base = base
	_index = -1

func update(hp_pct: float) -> Array[Dictionary]:
	var transitions: Array[Dictionary] = []
	while _index + 1 < _profile.phases.size() and hp_pct <= float(_profile.phases[_index + 1].hp_pct_lte):
		var exits: Array = []
		if _index >= 0:
			exits = _profile.phases[_index].get("on_exit_ability_ids", [])
		_index += 1
		var current: Dictionary = _profile.phases[_index]
		transitions.append({"phase_id": current.id, "exits": exits,
			"enters": current.on_enter_ability_ids,
			"attack_ids": current.get("replace_attack_ids", _base.attack_ids),
			"ability_ids": current.get("replace_ability_ids", _base.ability_ids),
			"movement_id": current.get("movement_id", _base.movement_id)})
	return transitions

func id() -> String:
	return "" if _index < 0 else _profile.phases[_index].id
