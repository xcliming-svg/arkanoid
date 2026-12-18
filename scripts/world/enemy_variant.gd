extends RefCounted
const Data = preload("res://scripts/world/campaign_data.gd")
const SPLIT_IDS := [17,25,28,35,43,48]

static func calculate(id: int, stage: int, _phase: int, variant: String = "N", size: int = 32) -> Dictionary:
	var s := Data.stage(stage)
	if s.is_empty() or not variant in ["N","E","S","C","B","G","A"]:
		return {}
	var key := str(id)
	var r: Dictionary
	var expected := 32
	match variant:
		"B":
			if id != s.boss.id:
				return {}
			r = s.boss.duplicate(true)
			expected = int(r.size_px)
		"E":
			r = s.elite.get(key,{}).duplicate(true)
			expected = 64
		_:
			if id in [37,49]:
				return {}
			r = s.normal.get(key,{}).duplicate(true)
			if variant in ["S","C"]:
				if stage < 5 or id not in SPLIT_IDS or r.is_empty():
					return {}
				var split: Dictionary = Data.rules().split
				var child := variant == "C"
				expected = int(split.child_px if child else split.size_px)
				r.hp = s.ref_attack*(split.child_hits if child else split.hp_in_ref_hits)
				r.barrier_hp = split.barrier_hp
				r.coin = split.child_coin if child else split.coin
				if child:
					r.speed_px_s *= 1.15
					r.damage *= split.child_damage_ratio
	if r.is_empty() or size != expected:
		return {}
	var b := variant=="B"
	var e := variant=="E"
	r.merge({"id":id,"variant":variant,"size":size,"effect":"","mode":"원거리" if b else "근접",
		"max_hp":r.hp,"innate_barrier_hp":r.get("barrier_hp",0),"individual_speed":r.speed_px_s,
		"slow_mult":0.5 if b else (0.8 if e else 1.0),"knock_mult":0.35 if b else (0.75 if e else 1.0),
		"stop_mult":0.5 if b else (0.8 if e else 1.0),"support_receive_mult":0.1 if b else 1.0})
	if variant in ["G","A"]:
		r.coin = 0
	return r
