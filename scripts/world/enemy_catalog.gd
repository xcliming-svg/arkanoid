extends RefCounted
## V1 §§4, 10–15. Names are reference labels; integer IDs are authoritative.
const Definition = preload("res://scripts/world/enemy_definition.gd")
# id, reference name, role, resist, h0, exact speed numerator / 26, attack factor, period, first ST
const ROWS := [
	[1,"꼬마 망령","normal","none",1,26,0.8,2.8,1],
	[2,"푸른 유령","normal","none",1,35,1.3,2.8,1],
	[3,"그림자 인간","normal","none",2,26,2,2.8,1],
	[4,"검은 망자","normal","none",3,19,1.3,3.2,2],
	[5,"해골 병사","normal","none",1,26,3,2.8,2],
	[6,"해골 전사","normal","none",3,26,3,2.8,4],
	[7,"붉은 눈 망자","normal","none",2,26,2,1.96,2],
	[8,"암흑 좀비","normal","none",5,19,1.3,3.2,3],
	[9,"탐식귀","normal","none",3,19,4.5,3.2,4],
	[10,"그림자 추적자","charge","none",1,35,2,2.8,2],
	[11,"검은 수도사","ranged","none",1,26,1.3,3.5,3],
	[12,"뿔 달린 야수","normal","physical",3,19,3,3.2,4],
	[13,"해골 돌격병","charge","none",2,35,3,2.8,5],
	[14,"해골 방패병","shield","physical",2,19,2,2.8,3],
	[15,"푸른 망령","evade","physical",1,35,1.3,2.8,5],
	[16,"저주받은 신도","ranged","none",1,26,1.3,2.45,6],
	[17,"갈색 악령","evade","none",2,35,2,2.8,5],
	[18,"검은 악마","normal","fire",3,26,3,2.8,6],
	[19,"수정 마법사","ranged","ice",2,19,3,3.5,7],
	[20,"암흑 가시귀","shield","physical",3,19,2,2.8,8],
	[21,"수정 파수꾼","barrier","ice",2,19,2,2.8,7],
	[22,"빙결의 군주","barrier","ice",3,19,3,3.5,15],
	[23,"붉은 악마","charge","fire",2,35,3,2.8,6],
	[24,"광폭 야수","charge","none",3,26,3,2.8,8],
	[25,"녹색 포식자","normal","none",3,19,2,3.2,8],
	[26,"재생 망령","heal","none",3,19,1.3,2.8,7],
	[27,"역병 망령","heal","none",2,19,1.3,2.8,8],
	[28,"보라색 포식귀","normal","physical",5,19,2,3.2,9],
	[29,"암흑 박쥐","evade","none",1,46,2,2.8,9],
	[30,"가시 수호병","shield","physical",3,19,2,2.8,9],
	[31,"지하 포식자","normal","physical",5,13,3,3.2,10],
	[32,"돌가죽 악령","barrier","physical",3,19,2,2.8,10],
	[33,"영혼술사","support","none",1,26,1.3,2.8,10],
	[34,"심연의 감시자","support","physical",3,19,2,2.8,11],
	[35,"소용돌이 악령","evade","none",2,35,3,2.8,11],
	[36,"폭풍 악령","barrier","ice",2,35,2,2.8,11],
	[37,"중갑 악마","normal","physical",5,19,4.5,3.2,12],
	[38,"황혼 망령","ranged","fire",2,26,2,2.8,12],
	[39,"저주술사","support","none",2,19,1.3,2.8,12],
	[40,"역병술사","heal","none",3,19,1.3,2.8,12],
	[41,"다안 포식자","ranged","none",3,19,3,3.5,13],
	[42,"암흑 주술사","support","none",2,26,1.3,2.8,13],
	[43,"암흑 파괴자","charge","fire",3,35,4.5,2.8,13],
	[44,"지옥불 악령","ranged","fire",3,19,4.5,5.25,14],
	[45,"가시 기사","shield","physical",5,19,3,3.2,14],
	[46,"암흑 사제","support","none",3,19,2,2.8,14],
	[47,"영혼 수확자","ranged","ice",2,19,4.5,5.25,15],
	[48,"심연의 거미","normal","physical",5,35,3,2.8,15],
	[49,"심연의 군주","ranged","fire",5,19,4.5,5.25,16],
]
const SUPPORT_ONLY := [27, 33, 34, 39, 40, 42, 46]
const BARRIERS := {14: 0.30, 20: 0.45, 30: 0.50, 45: 0.60, 21: 0.30, 22: 0.35, 32: 0.40, 36: 0.30}
const SHIELDS := [14, 20, 30, 45]
# range, windup, speed, radius, count, per-shot damage multiplier, element
const PROJECTILES := {
	11: [105, 0.6, 128, 4, 1, 1.0, "magic"],
	16: [135, 0.45, 160, 4, 1, 1.0, "magic"],
	19: [155, 0.8, 144, 5, 1, 1.0, "ice"],
	22: [170, 0.9, 136, 6, 1, 1.0, "ice"],
	38: [165, 0.55, 160, 5, 1, 1.0, "magic"],
	41: [200, 0.9, 152, 5, 3, 0.5, "magic"],
	44: [260, 1.2, 128, 8, 1, 1.0, "fire"],
	47: [260, 1.4, 144, 6, 1, 1.0, "magic"],
	49: [330, 1.8, 120, 10, 1, 1.0, "siege"],
}
const ABILITIES := {
	10: {"kind":"charge", "period":6.0, "windup":0.8, "duration":1.1, "speed_mult":1.6},
	13: {"kind":"charge", "period":6.0, "windup":0.8, "duration":1.1, "speed_mult":1.6},
	23: {"kind":"charge", "period":6.0, "windup":0.8, "duration":1.1, "speed_mult":1.6},
	43: {"kind":"charge", "period":6.0, "windup":0.8, "duration":1.1, "speed_mult":1.6},
	24: {"kind":"frenzy", "hp_threshold":0.5, "speed_mult":1.2},
	15: {"kind":"evade", "period":1.8, "amplitude":12.0},
	17: {"kind":"evade", "period":2.4, "amplitude":16.0},
	29: {"kind":"evade", "period":1.6, "amplitude":28.0},
	35: {"kind":"evade", "period":2.8, "amplitude":24.0},
	26: {"kind":"self_heal", "period":3.0, "ratio":0.03},
	27: {"kind":"heal", "period":3.0, "radius":95.0, "max_targets":12, "ratio":0.05},
	33: {"kind":"attack_aura", "radius":95.0, "ratio":0.15},
	34: {"kind":"defense_aura", "radius":95.0, "ratio":0.15},
	39: {"kind":"temp_barrier", "period":3.0, "radius":95.0, "max_targets":12, "ratio":0.15, "duration":3.0},
	40: {"kind":"heal", "period":3.0, "radius":125.0, "max_targets":16, "ratio":0.05},
	42: {"kind":"speed_aura", "radius":95.0, "ratio":0.15},
	46: {"kind":"defense_aura", "radius":125.0, "ratio":0.15},
}

## Return a fresh object so callers cannot mutate the catalog or each other.
static func get_definition(id: int) -> Definition:
	if id < 1 or id > Definition.COUNT:
		return null
	var row: Array = ROWS[id - 1]
	var d := Definition.new()
	d.id = row[0]
	d.name = row[1]
	d.role = row[2]
	d.resist_element = row[3]
	d.resist_ratio = 0.0 if d.resist_element == "none" else 0.3
	d.h0 = row[4]
	d.speed_ratio = float(row[5]) / 26.0
	d.attack_factor = row[6]
	d.attack_period = row[7]
	d.first_stage = row[8]
	d.atlas_row = floori(float(id - 1) / 7.0) + 1
	d.atlas_col = (id - 1) % 7 + 1
	d.innate_barrier_ratio = BARRIERS.get(id, 0.0)
	d.ability_profile = ABILITIES.get(id, {}).duplicate(true)
	d.projectile_profile = {}
	d.range_base = 0.0
	if PROJECTILES.has(id):
		var p: Array = PROJECTILES[id]
		d.attack_mode = "ranged"
		d.range_base = p[0]
		d.windup = p[1]
		d.projectile_profile = {"speed_base":p[2], "radius":p[3], "count":p[4], "damage_mult":p[5], "element":p[6], "angles_deg": [-12, 0, 12] if id == 41 else [0]}
	elif id in SUPPORT_ONLY:
		d.attack_mode = "support"
		d.windup = 0.0
	else:
		d.attack_mode = "melee"
		d.windup = 0.55 if id in SHIELDS else (0.45 if d.role == "charge" else (0.65 if d.h0 >= 3 else 0.45))
	return d if d.is_valid() and d.id == id else null

static func load_catalog() -> Dictionary:
	var result: Dictionary = {}
	for id in range(1, Definition.COUNT + 1):
		var d := get_definition(id)
		if d == null or result.has(d.id):
			return {}
		result[d.id] = d
	return result
