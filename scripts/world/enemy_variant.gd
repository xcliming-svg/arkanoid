extends RefCounted
## Deterministic static stat derivation; no spawning or runtime effects.
const Catalog = preload("res://scripts/world/enemy_catalog.gd")
const D_REF := [10,11,11,11,12,12,12,13,13,14,14,14,14,14,15,15]
const K_REF := [100,100,120,120,120,120,120,140,140,160,160,160,160,160,180,200]
const CADENCE := [12,14,20,43,19,27,32,33,34,43,44,54,23,32,32,33]
const DEPTH := [3,3,3,6,5,5,5,5,6,6,6,6,5,5,5,5]
const SIZE_MULT := {32:1.0,64:0.955,96:0.910,128:0.865,160:0.820}
const SPLIT_IDS := [17,25,28,35,43,48]
const BOSS_IDS := {8:24,12:37,16:49}
const BOSS_HITS := {8:100,12:180,16:320}
const BOSS_SIZES := {8:96,12:128,16:160}
const VARIANTS := ["N","E","S","C","B"]

static func calculate(id: int, stage: int, phase: int, variant: String = "N", size: int = 32) -> Dictionary:
	if stage < 1 or stage > 16 or phase < 1 or phase > 5 or not variant in VARIANTS or not SIZE_MULT.has(size):
		return {}
	var d := Catalog.get_definition(id)
	if d == null or stage < d.first_stage:
		return {}
	var season := floori(float(stage - 1) / 4.0) + 1
	if size > (season + 1) * 32:
		return {}
	var hits := mini(5, d.h0 + (1 if phase >= 4 and d.h0 >= 2 else 0) + (1 if size >= 64 else 0))
	var movement_mult := 1.0
	var damage_mult := 1.0
	var slow_mult := 1.0
	var knock_mult := 1.0
	var stop_mult := 1.0
	var support_receive_mult := 1.0
	var split_count := 0
	var q: float = d.innate_barrier_ratio
	match variant:
		"E":
			if stage < 4 or size < 64 or size > 128:
				return {}
			hits = 12 if stage <= 7 else (16 if stage <= 12 else 24)
			movement_mult = 0.9
			damage_mult = 1.5
			slow_mult = 0.8
			knock_mult = 0.75
			stop_mult = 0.8
		"S":
			if stage < 5 or size != 64 or not id in SPLIT_IDS:
				return {}
			hits = 3
			movement_mult = 0.9
			split_count = 2
		"C":
			if stage < 5 or size != 32 or not id in SPLIT_IDS:
				return {}
			hits = 1
			q = 0.0
			movement_mult = 1.15
			damage_mult = 0.65
		"B":
			if BOSS_IDS.get(stage, 0) != id or BOSS_SIZES.get(stage, 0) != size:
				return {}
			hits = BOSS_HITS[stage]
			movement_mult = 0.7
			damage_mult = 4.0
			slow_mult = 0.5
			knock_mult = 0.35
			stop_mult = 0.5
			support_receive_mult = 0.1
	var r := 0.7 if d.resist_element == "physical" else 1.0
	var hp := maxi(1, floori(float(D_REF[stage - 1]) * hits * r / (1.0 + q) + 1e-9))
	var barrier := floori(hp * q + 1e-9)
	var speed := float((DEPTH[stage - 1] + 1) * 32) / float(CADENCE[stage - 1])
	var damage := 0.0 if d.attack_mode == "support" else d.attack_factor * 0.18 * float(K_REF[stage - 1]) / 100.0 * damage_mult
	return {"id":id, "variant":variant, "size":size, "hp_hits":hits, "max_hp":hp, "innate_barrier_hp":barrier, "damage":damage, "individual_speed":speed * d.speed_ratio * movement_mult * float(SIZE_MULT[size]), "movement_mult":movement_mult, "damage_mult":damage_mult, "slow_mult":slow_mult, "knock_mult":knock_mult, "stop_mult":stop_mult, "support_receive_mult":support_receive_mult, "split_count":split_count, "support_enabled":variant != "C"}
