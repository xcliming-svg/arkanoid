extends RefCounted
## Per-instance mutable state. All positions are world pixels; time uses 60 Hz ticks.
const Definition = preload("res://scripts/world/enemy_definition.gd")
const Catalog = preload("res://scripts/world/enemy_catalog.gd")
const Stats = preload("res://scripts/world/enemy_variant.gd")
var instance_id: int
var parent_id: int
var definition: Definition
var variant: String
var size: int
var legion_id: int
var squad: int
var slot: Vector2i
var stage: int
var phase: int
var rect: Rect2
# Cached broadphase occupancy; not part of gameplay state.
var index_rect: Rect2
var index_cells: Rect2i
var slot_x: float
var reform_x := INF
var reform_y := INF
var charge_lead := 0.0
var motion := Vector2.ZERO
var heal_flash_until := 0
var evade_phase := 0.0
var stats: Dictionary
var hp: float
var innate_barrier_hp: float
var temp_barrier_hp := 0.0
var barrier_expiry := 0
var hit_flash_until := 0
var next_attack_tick := 0
var first_attack_scheduled := false
var knock_remaining := Vector2.ZERO
var windup_end := -1
var last_attack_start := -1
var next_ability_tick := 0
var slow_strength := 0.0
var slow_expiry := 0
var stop_expiry := 0
var external_heal_tick := -180
var boss_phase_two := false
var dead := false
var emitted := false
var entered_tick: int
var seed: int
var charge_until := -1
var charge_start := -1
var attack_aura := false
var defense_aura := false
var speed_aura := false

func configure(id: int, parent: int, request: Dictionary, placement: Dictionary, now: int) -> bool:
	instance_id = id
	parent_id = parent
	legion_id = request.sequence
	stage = request.stage
	phase = request.phase
	squad = placement.squad
	slot = Vector2i(placement.x,placement.y)
	rect = placement.rect
	slot_x = rect.position.x
	variant = placement.variant
	size = placement.size
	definition = Catalog.get_definition(placement.id)
	stats = Stats.calculate(placement.id,stage,phase,variant,size)
	if definition == null or stats.is_empty():
		return false
	hp = float(stats.max_hp)
	innate_barrier_hp = float(stats.innate_barrier_hp)
	entered_tick = now
	seed = request.seed
	evade_phase = TAU * float(hash([seed,instance_id]) & 0xffff) / 65536.0
	next_attack_tick = now
	var ability: Dictionary = definition.ability_profile
	next_ability_tick = now + ceili(float(ability.get("period",3.0)) * 60.0)
	return true

func center() -> Vector2:
	return rect.get_center()

func stopped(now: int) -> bool:
	return now < stop_expiry

func expire(now: int) -> void:
	if now >= barrier_expiry:
		temp_barrier_hp = 0.0
	if now >= slow_expiry:
		slow_strength = 0.0

func apply_slow(strength: float, ticks: int, now: int) -> bool:
	if dead or not is_finite(strength) or strength < 0.0 or strength > 1.0 or ticks <= 0:
		return false
	var effective := strength * float(stats.slow_mult)
	if effective > slow_strength or now >= slow_expiry:
		slow_strength = effective
		slow_expiry = now + ticks
	elif is_equal_approx(effective,slow_strength):
		slow_expiry = maxi(slow_expiry,now + ticks)
	return true

func apply_knockback(direction: Vector2, distance: float) -> bool:
	if dead or not direction.is_finite() or direction.is_zero_approx() or not is_finite(distance) or distance < 0.0:
		return false
	knock_remaining = direction.normalized() * distance * float(stats.knock_mult)
	return true

func apply_stop(ticks: int, now: int) -> bool:
	if dead or ticks <= 0:
		return false
	stop_expiry = maxi(stop_expiry, now + ceili(ticks * float(stats.stop_mult)))
	return true

## Damage is already scaled by the calling skill. Directionless effects pass frontal=false.
func receive_damage(amount: float, element: String, frontal: bool) -> float:
	if dead or not is_finite(amount) or amount < 0.0:
		return 0.0
	var damage := amount
	if definition.resist_element != "none" and element == definition.resist_element:
		damage *= 1.0 - definition.resist_ratio
	if defense_aura:
		damage *= 0.85
	var shielded := minf(temp_barrier_hp,damage)
	temp_barrier_hp -= shielded
	damage -= shielded
	if frontal or not definition.id in Catalog.SHIELDS:
		shielded = minf(innate_barrier_hp,damage)
		innate_barrier_hp -= shielded
		damage -= shielded
	var prior := hp
	hp = maxf(0.0,hp - damage)
	# Round off residue from repeated fractional resistance calculations.
	if hp < 1e-9:
		hp = 0.0
	dead = hp <= 0.0
	if variant == "B" and hp <= float(stats.max_hp) * 0.5:
		boss_phase_two = true
	return prior - hp

func heal(ratio: float, external: bool) -> void:
	if dead or not is_finite(ratio) or ratio <= 0:
		return
	hp = minf(float(stats.max_hp),hp + float(stats.max_hp) * ratio * (float(stats.support_receive_mult) if external else 1.0))

func grant_barrier(ratio: float, now: int, duration: int) -> void:
	if dead or not is_finite(ratio) or ratio <= 0 or duration <= 0:
		return
	temp_barrier_hp = maxf(temp_barrier_hp,float(stats.max_hp) * ratio * float(stats.support_receive_mult))
	barrier_expiry = now + duration

func attack_range(wall_top: float, season: int) -> float:
	return clampf(definition.range_base * sqrt(float(season)),64.0,wall_top * 0.65)

func period_ticks() -> int:
	return ceili(definition.attack_period * (0.85 if boss_phase_two else 1.0) * 60.0)

func windup_ticks() -> int:
	var seconds := definition.windup
	if variant == "B" and definition.attack_mode == "melee":
		seconds = 0.9
	if boss_phase_two:
		seconds = maxf(0.4,seconds * 0.85)
	return ceili(seconds * 60.0)
