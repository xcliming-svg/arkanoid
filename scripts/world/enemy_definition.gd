extends RefCounted
## Static definition only. Runtime state must not be stored here.
const COUNT := 49
const CELL := 32
const ROLES := ["normal", "charge", "ranged", "evade", "shield", "barrier", "heal", "support"]
const ELEMENTS := ["none", "physical", "fire", "ice"]

var id: int
var name: String
var role: String
var resist_element: String
var resist_ratio: float
var h0: int
var speed_ratio: float
var attack_factor: float
var attack_mode: String
var attack_period: float
var windup: float
var range_base: float
var projectile_profile: Dictionary
var ability_profile: Dictionary
var innate_barrier_ratio: float
var atlas_row: int
var atlas_col: int
var first_stage: int

func atlas_rect() -> Rect2i:
	return Rect2i((atlas_col - 1) * CELL, (atlas_row - 1) * CELL, CELL, CELL)

func is_valid() -> bool:
	if id < 1 or id > COUNT or not role in ROLES or not resist_element in ELEMENTS:
		return false
	if first_stage < 1 or first_stage > 16 or h0 < 1 or h0 > 5:
		return false
	if not is_finite(speed_ratio) or speed_ratio <= 0 or not is_finite(attack_factor) or attack_factor < 0:
		return false
	if not is_finite(attack_period) or attack_period <= 0 or not is_finite(windup) or windup < 0 or windup > attack_period:
		return false
	if not is_finite(innate_barrier_ratio) or innate_barrier_ratio < 0 or innate_barrier_ratio > 1:
		return false
	if resist_ratio != (0.0 if resist_element == "none" else 0.3):
		return false
	if atlas_row != floori(float(id - 1) / 7.0) + 1 or atlas_col != (id - 1) % 7 + 1:
		return false
	if attack_mode == "ranged":
		return is_finite(range_base) and range_base >= 64.0 and not projectile_profile.is_empty() and windup > 0
	return attack_mode in ["melee", "support"] and range_base == 0.0 and projectile_profile.is_empty() and (windup == 0.0 if attack_mode == "support" else windup > 0.0)
