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
const Data = preload("res://scripts/world/campaign_data.gd")
var side := 0
var role_slot := ""
var pair := 0
var counter_pending := false
var triggered := false
var exposed_until := 0
var opening_mult := 1.0
var hit_chain := 0
var shield_generation := 0
var attack_buff := 0.0
var speed_buff := 0.0
var defense_buff := 0.0
var follow_tick := -1
var volley: Array = []
var hit_count := 0
var charge_lead := 0.0
var motion := Vector2.ZERO
var heal_flash_until := 0
var stats: Dictionary
var hp: float
var last_absorbed := 0.0
var last_barrier_broken := false
var last_fx_element := "physical"
var last_fx_velocity := Vector2.ZERO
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
	side = placement.get("side",0)
	role_slot = placement.get("role_slot","")
	pair = placement.get("pair",instance_id)
	definition.attack_mode = {"지원":"support","근접":"melee","원거리":"ranged"}[stats.mode]
	if variant in ["B","E","S","C"]:
		definition.resist_ratio = 0.0
		definition.barrier = "none"
	next_attack_tick = now
	next_ability_tick = now + Data.ticks(stats.get("interval_s",0.0))
	if stats.has("dash_px"):
		next_ability_tick = now + (48 if request.get("formation")=="V" and rect.end.y < request.depth_px else 0)
	if variant=="B" and stage==7:
		innate_barrier_hp = hp*stats.params.shield_pct/100.0
		shield_generation = 1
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
func receive_damage(amount: float, element: String, frontal: bool, now: int = 0) -> float:
	last_absorbed = 0.0
	last_barrier_broken = false
	if dead or not is_finite(amount) or amount < 0.0:
		return 0.0
	var damage := amount
	if definition.resist_element != "none" and element == definition.resist_element:
		damage *= 1.0 - definition.resist_ratio
	damage *= 1.0-defense_buff
	if now < exposed_until:
		damage *= opening_mult
	elif frontal:
		damage *= 1.0-front_reduction()
	var prior_temp := temp_barrier_hp
	var prior_shield := innate_barrier_hp
	var shielded := minf(temp_barrier_hp,damage)
	last_absorbed += shielded
	temp_barrier_hp -= shielded
	damage -= shielded
	if frontal or definition.barrier != "front":
		shielded = minf(innate_barrier_hp,damage)
		last_absorbed += shielded
		innate_barrier_hp -= shielded
		damage -= shielded
	last_barrier_broken = (prior_temp>0 and temp_barrier_hp<=0) or (prior_shield>0 and innate_barrier_hp<=0)
	var prior := hp
	hp = maxf(0.0,hp - damage)
	# Round off residue from repeated fractional resistance calculations.
	if hp < 1e-9:
		hp = 0.0
	dead = hp <= 0.0
	if not dead and amount > 0:
		if variant == "E":
			if stats.effect == "피격 3회 뒤 약점 노출" and now >= exposed_until:
				hit_chain += 1
				if hit_chain == 3:
					expose(now,stats.window_s,stats.incoming_mult)
					hit_chain = 0
			if not triggered and stats.has("on_hp_pct") and hp*100 <= stats.max_hp*stats.on_hp_pct:
				triggered = true
				if stats.has("shield_pct"):
					innate_barrier_hp = stats.max_hp*stats.shield_pct/100.0
				else:
					counter_pending = true
		if variant == "B":
			var p: Dictionary = stats.params
			if stage == 7 and shield_generation == 2 and prior_shield > 0 and innate_barrier_hp <= 0:
				expose(now,p.open_s,p.incoming_mult)
			if stage == 12 and prior_temp > 0 and temp_barrier_hp <= 0 and hp <= stats.max_hp*0.5:
				expose(now,p.open_s,p.incoming_mult)
			if hp*100 <= stats.max_hp*stats.trigger_hp_pct:
				boss_phase_two = true
			if stage==7 and shield_generation==1 and hp*100 <= stats.max_hp*p.refresh_pct:
				innate_barrier_hp = stats.max_hp*p.shield_pct/100.0
				shield_generation = 2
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

func front_reduction() -> float:
	if variant == "B":
		return float(stats.params.get("front_reduction_pct",0))/100.0
	return float(stats.get("front_hit_reduction_pct",0))/100.0

func expose(now: int, duration: float, mult: float) -> void:
	exposed_until = now+Data.ticks(duration)
	opening_mult = mult

func attack_range(_wall_top: float, _season: int) -> float:
	return stats.attack_range_px

func period_ticks() -> int:
	var factor := float(stats.params.period_mult) if variant=="B" and stage==8 and boss_phase_two else 1.0
	return Data.ticks(stats.period_s*factor)

func windup_ticks() -> int:
	return Data.ticks(stats.windup_s)
