extends RefCounted
## Combat instance, never mutates catalog definitions.
const SHIELD_DEPTH_RATIO := 0.125 # Trial geometry; shield extent is included in all movement tests.
var uid: int
var group_id: int
var species: int
var size_px: int
var enhanced: bool
var data: Dictionary
# Immutable per-instance hot-path values. Geometry changes only when a shield breaks.
var action: Dictionary
var attack_kind: String
var movement_speed: float
var attack_damage: float
var attack_period: float
var half_extent: float
var shield_depth: float
var aura_radius: float
var aura_attack: float
var aura_speed: float
var aura_reduction: float
var has_aura: bool
var support_period: float
var charge_period: float
var charge_warning: float
var charge_duration: float
var charge_factor: float
var rage_threshold: float
var rage_speed: float
var position: Vector2
var home_x: float
var target_x: float
var reforming_lane := false
var formation_lane: int = 0
var formation_row: int = 0
var formation_band: int = -1
var formation_front_offset: float = 0.0
var spawn_event_key: String = ""
var crossing_complete := false
var phase: float
var hp: float
var max_hp: float
var shield: float
var barrier: float
var cooldown: float
var warning: float = 0.0
var attacking: bool = false
var support_clock: float = 0.0
var age: float = 0.0
var slow: float = 0.0
var slow_until: float = 0.0
# Independent expirations by strength; only the strongest active slow applies.
var slow_effects: Dictionary = {}
var burn_until: float = 0.0
var burn_next: float = 0.0
var burn_damage: float = 0.0
var burn_interval: float = 0.5
var burn_source: String = "fire"
var hit_flash: float = 0.0
var attack_bonus: float = 0.0
var speed_bonus: float = 0.0
var reduction: float = 0.0
var last_front: bool = false
# First overlap with the playfield, independent of physical admission.
var entered_field: bool = false
var entered_age: float = 0.0

func _init(id: int, packet: int, definition: Dictionary, size: int, elite: bool, center: Vector2, offset: float) -> void:
	uid = id
	group_id = packet
	data = definition
	species = int(data.id)
	size_px = size
	action = data.action
	attack_kind = String(action.attack_kind)
	movement_speed = float(data.speed)
	attack_damage = float(data.damage)
	attack_period = float(data.period)
	half_extent = float(size) * 0.5
	shield_depth = float(size) * SHIELD_DEPTH_RATIO
	aura_radius = float(action.get("radius", 0.0))
	aura_attack = float(action.get("attack_bonus", 0.0))
	aura_speed = float(action.get("speed_bonus", 0.0))
	aura_reduction = float(action.get("damage_reduction", 0.0))
	has_aura = aura_attack > 0.0 or aura_speed > 0.0 or aura_reduction > 0.0
	support_period = float(action.get("support_period", 0.0))
	charge_period = float(action.get("charge_period", 0.0))
	charge_warning = float(action.get("charge_warning", 0.0))
	charge_duration = float(action.get("charge_duration", 0.0))
	charge_factor = float(action.get("charge_multiplier", 1.0))
	rage_threshold = float(action.get("rage_threshold", 0.0))
	rage_speed = float(action.get("rage_speed", 1.0))
	enhanced = elite
	position = center
	home_x = center.x
	target_x = center.x
	phase = offset
	max_hp = float(data.hp)
	hp = max_hp
	shield = max_hp * float(data.action.get("shield_ratio", 0.0))
	barrier = max_hp * float(data.action.get("barrier_ratio", 0.0))
	cooldown = float(data.period) * (0.85 + 0.15 * offset)

func half() -> float:
	return half_extent

func bottom() -> float:
	return half_extent + (shield_depth if shield > 0.0 else 0.0)

func bounds_at(center: Vector2) -> Rect2:
	return Rect2(center - Vector2.ONE * half_extent, Vector2(size_px, size_px + (shield_depth if shield > 0.0 else 0.0)))

func body() -> Rect2:
	return Rect2(position - Vector2.ONE * half_extent, Vector2.ONE * size_px)

func bounds() -> Rect2:
	return bounds_at(position)

func front_shield() -> Rect2:
	if shield <= 0.0:
		return Rect2()
	return Rect2(position + Vector2(-half(), half()), Vector2(size_px, bottom() - half()))

func alive() -> bool:
	return hp > 0.0

func receive_damage(amount: float, element: String, front: bool) -> float:
	if not alive() or amount <= 0.0 or not is_finite(amount):
		return 0.0
	var actual := amount * (0.7 if data.resistance == element else 1.0) * (1.0 - reduction)
	var before := hp + barrier + shield
	if front and shield > 0.0:
		var absorb := minf(actual, shield)
		shield -= absorb
		actual -= absorb
	if barrier > 0.0:
		var absorb := minf(actual, barrier)
		barrier -= absorb
		actual -= absorb
	hp = maxf(0.0, hp - actual)
	hit_flash = 0.12
	return before - hp - barrier - shield

func apply_slow(value: float, duration: float, elapsed: float) -> void:
	if value <= 0.0 or duration <= 0.0:
		return
	slow_effects[value] = maxf(float(slow_effects.get(value,0.0)),elapsed+duration)
	refresh_slow(elapsed)

func refresh_slow(elapsed: float) -> void:
	slow = 0.0
	slow_until = 0.0
	for value: float in slow_effects.keys():
		var until := float(slow_effects[value])
		if until <= elapsed:
			slow_effects.erase(value)
		elif value > slow:
			slow = value
			slow_until = until
