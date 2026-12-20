extends "res://scripts/world/enemy_runtime.gd"
## V3 mutable unit state, retaining the collision/player-facing Runtime contract.
const V3Attack = preload("res://scripts/world/campaign_v3_attack.gd")
const V3Movement = preload("res://scripts/world/campaign_v3_movement.gd")
const V3Program = preload("res://scripts/world/campaign_v3_program.gd")
const V3Effects = preload("res://scripts/world/campaign_v3_effects.gd")
const V3Rules = preload("res://scripts/world/campaign_v3_rules.gd")

var resolved: Dictionary
var encounter_key := ""
var squad_key := ""
var guard_key := ""
var lane: Rect2
var squad_mult := 1.0
var movement_id := ""
var phase_offset := 0.0
var path := V3Movement.new()
var program := V3Program.new()
var attack := V3Attack.new()
var effects := V3Effects.new()
var modifiers: Dictionary = {}
var dash: Dictionary = {}
var hold_until := -1
var path_override_until := -1
var prior_path: V3Movement
var _database: RefCounted
var move_clock := 0
var move_end_sent := false
var broken := false
var formation_role := ""
var reform_until := -1
var guard: Dictionary = {}
var learned := false
var required_relative := false
var _melee_front_only := false
var _attack_range_px := 64.0
var _individual_speed := 0.0
var _intrinsic_individual := false
var free_movement := false
var swarm_body_radius := 0.0
var swarm_goal_x := 0.0
var swarm_phase := 0.0
var _swarm_speed_mult := 1.0
# True when JSON can execute an ability, including a manual attack sequence.
var program_potential:=false

func configure_v3(db: RefCounted, id: int, parent: int, stage_id: int, data: Dictionary, placement: Dictionary, tick: int, battle_seed: int) -> bool:
	_database = db
	resolved = data
	required_relative = placement.get("required_relative",false)
	formation_role = placement.get("role","")
	instance_id = id
	parent_id = parent
	stage = stage_id
	phase = 2 if data.role in ["boss_body", "dedicated_guard", "reinforcement"] else 1
	entered_tick = tick
	seed = battle_seed
	rect = placement.rect
	size = int(data.stats.size_px)
	if size <= 0 or rect.size != Vector2(size, size):
		return false
	encounter_key = placement.get("encounter_key", "")
	squad_key = placement.get("squad_key", "")
	legion_id = int(placement.get("legion_id", 0))
	squad = int(placement.get("squad_index", 0))
	lane = placement.lane
	squad_mult = placement.get("speed_mult", 1.0)
	movement_id = placement.get("movement_id", data.movement_id)
	phase_offset = placement.get("phase_offset_s", 0.0)
	guard = placement.get("guard", {})
	guard_key = guard.get("id", "")
	side = int(placement.get("side", 0))
	variant = {"boss_body": "B", "dedicated_guard": "G", "reinforcement": "A", "elite": "E", "miniboss": "M"}.get(data.role, "N")
	if data.variant_id == "split_parent":
		variant = "S" if phase == 1 else "A"
	elif data.variant_id == "split_child":
		variant = "C" if phase == 1 else "A"
	var visual_id := int(data.enemy_id)
	var presentation: Dictionary = db.definition("presentation_profiles", data.presentation_id)
	var sprite: String = presentation.sprite_source
	if sprite.begins_with("catalog_"):
		visual_id = int(sprite.trim_prefix("catalog_"))
	if visual_id < 1 or visual_id > 49:
		return false
	definition = Definition.new()
	definition.id = visual_id
	definition.name = data.name
	definition.first_stage = int(db.definition("enemies", data.enemy_id).first_stage)
	definition.atlas_row = floori(float(visual_id - 1) / 7.0) + 1
	definition.atlas_col = ((visual_id - 1) % 7) + 1
	definition.barrier = data.stats.barrier.kind
	definition.resist_element = "none"
	definition.resist_ratio = 0.0
	hp = data.stats.hp
	innate_barrier_hp = data.stats.barrier.hp
	var first_attack: Dictionary = {}
	if not data.attack_ids.is_empty():
		first_attack = data.attack_records[data.attack_ids[0]]
	definition.attack_mode = "support" if first_attack.is_empty() else ("ranged" if first_attack.kind == "projectile" else "melee")
	stats = {"max_hp": hp, "innate_barrier_hp": innate_barrier_hp,
		"individual_speed": data.stats.move_speed_px_s, "coin": data.reward.coin_base,
		"effect": "", "attack_range_px": first_attack.get("range_px", 64),
		"slow_mult": 0.5 if variant == "B" else (0.8 if variant in ["E", "M"] else 1.0),
		"knock_mult": 0.35 if variant == "B" else (0.75 if variant in ["E", "M"] else 1.0),
		"stop_mult": 0.5 if variant == "B" else (0.8 if variant in ["E", "M"] else 1.0),
		"support_receive_mult": 0.1 if variant == "B" else 1.0}
	_melee_front_only=definition.attack_mode=="melee" and data.role not in ["boss_body","dedicated_guard"]
	_attack_range_px=float(stats.attack_range_px)
	_individual_speed=float(stats.individual_speed)
	_intrinsic_individual=data.role in ["boss_body","dedicated_guard"]
	free_movement = placement.get("free_movement",false)
	if free_movement:
		var movement: Dictionary = placement.movement_config
		var rng := RandomNumberGenerator.new()
		rng.seed = hash([battle_seed,id,stage_id])
		_swarm_speed_mult = rng.randf_range(1.0-float(movement.speed_variance),1.0+float(movement.speed_variance))
		_individual_speed *= _swarm_speed_mult
		swarm_body_radius = float(size)*0.5
		swarm_goal_x = clampf(center().x+rng.randf_range(-float(movement.goal_variance_px),float(movement.goal_variance_px)),float(size)*0.5,lane.end.x-float(size)*0.5)
		swarm_phase = rng.randf_range(0,TAU)
		_intrinsic_individual = true
	path.configure(db.definition("movements", movement_id), center(), 1.0 if side == 0 else side, phase_offset)
	program_potential=not data.ability_ids.is_empty() or data.role=="boss_body"
	for record:Dictionary in data.attack_records.values():
		if record.has("sequence_ability_id"):
			program_potential=true
			break
	program.configure(db, id, tick, data.ability_ids)
	attack.configure(db, id, data.attack_records, data.attack_ids, tick)
	if placement.get("legacy_density",true) and stage_id <= 4 and db.root().meta.content_revision == "v3_early_density_1" and data.role == "regular":
		attack._next_attack_tick += (id * 17) % 36
		stats.knock_mult = 0.55 if "frontline" in data.tags else 1.0
	if free_movement:
		attack._next_attack_tick += (id * 17) % 36
	return true

func swarm_speed() -> float:
	return _individual_speed

func state(front: float, wall: float, now: int) -> Dictionary:
	var s := {"id": instance_id, "enemy_id": resolved.enemy_id, "role": resolved.role,
		"max_hp": stats.max_hp, "team": 0, "squad_id": squad_key, "encounter_id": encounter_key,
		"variant_id": resolved.variant_id, "tags": resolved.tags, "effect_ids":[]}
	refresh_state(s,front,wall,now)
	return s

func refresh_state(s: Dictionary, front: float, wall: float, now: int, force_geometry:bool=true) -> void:
	var position:=rect.get_center()
	var changed:bool=force_geometry or s.position!=position
	if changed:
		s.position=position
	s.hp = hp
	s.alive = not dead
	s.stopped = now < stop_expiry
	if not effects.is_empty():
		s.effect_ids = effects.active_ids()
	elif not s.effect_ids.is_empty():
		s.effect_ids = []
	if not changed:
		return
	var bottom := rect.end.y
	s.at_front_limit = bottom >= front - 0.001
	s.distance_to_castle = maxf(0,wall-bottom)
	s.at_attack_range = wall-bottom <= _attack_range_px+0.001
	if _melee_front_only and not s.at_front_limit:
		s.distance_to_castle = INF
		s.at_attack_range = false

func expire(now: int) -> void:
	if now>=barrier_expiry:
		temp_barrier_hp=0.0
	if now>=slow_expiry:
		slow_strength=0.0
	if not effects.is_empty():
		effects.expire(now)
	if not modifiers.is_empty():
		for key: String in modifiers.keys():
			if modifiers[key].end >= 0 and modifiers[key].end <= now:
				modifiers.erase(key)
	if path_override_until >= 0 and now >= path_override_until:
		path = prior_path
		prior_path = null
		path_override_until = -1
	if effects.is_empty() and modifiers.is_empty():
		attack_buff = 0.0
		speed_buff = 0.0
		defense_buff = 0.0
		temp_barrier_hp = 0.0
		return
	attack_buff = modifier("attack_damage_mult") - 1.0
	speed_buff = modifier("move_speed_mult") - 1.0
	defense_buff = 1.0 - modifier("incoming_damage_mult")
	temp_barrier_hp = effects.barrier_total()

func modifier(attribute: String) -> float:
	if effects.is_empty() and modifiers.is_empty():
		return 1.0
	var value := effects.modifier(attribute)
	for modifier_key: String in modifiers:
		if modifiers[modifier_key].attribute == attribute:
			value *= float(modifiers[modifier_key].value)
	return value

func set_modifier(data: Dictionary, tick: int) -> void:
	modifiers[data.key] = {"attribute": data.attribute, "value": data.value,
		"end": -1 if data.duration_s == null else tick + V3Rules.ticks(data.duration_s)}

func front_reduction() -> float:
	return clampf(1.0 - modifier("front_protection_mult"), -10.0, 1.0)

func receive_damage(amount: float, element: String, frontal: bool, _now: int = 0) -> float:
	last_absorbed = 0.0
	last_barrier_broken = false
	if dead or not is_finite(amount) or amount < 0:
		return 0.0
	var damage := amount * (1.0 - float(resolved.stats.resist_pct.get(element, 0.0)) / 100.0)
	damage *= modifier("incoming_damage_mult")
	if frontal:
		damage *= modifier("front_protection_mult")
	var initial_temp := effects.barrier_total()
	var initial_shield := innate_barrier_hp
	var before_effects := damage
	damage = effects.consume_barrier(damage)
	last_absorbed += before_effects - damage
	temp_barrier_hp = effects.barrier_total()
	if frontal or definition.barrier != "front":
		var absorption := minf(innate_barrier_hp, damage)
		last_absorbed += absorption
		innate_barrier_hp -= absorption
		damage -= absorption
	last_barrier_broken = (initial_temp>0 and temp_barrier_hp<=0) or (initial_shield>0 and innate_barrier_hp<=0)
	var before := hp
	hp = maxf(0.0, hp - damage)
	if hp < 0.000000001:
		hp = 0.0
	dead = hp == 0.0
	return before - hp

func override_path(id: String, duration: float, tick: int) -> void:
	if path_override_until < 0:
		prior_path = path
	path = V3Movement.new()
	path.configure(_database.definition("movements", id), center(), 1.0 if side == 0 else side)
	path_override_until = tick + V3Rules.ticks(duration)
	move_end_sent = false

func replace_path(id: String) -> void:
	movement_id = id
	path = V3Movement.new()
	path.configure(_database.definition("movements", id), center(), 1.0 if side == 0 else side, phase_offset)
	move_end_sent = false

func start_dash(data: Dictionary, tick: int) -> void:
	dash = {"data": data, "anchor": center(), "start": tick, "cycle": 0}
	charge_start = tick + V3Rules.ticks(data.warning_s)
	charge_until = charge_start + maxi(1, V3Rules.ticks(data.duration_s))

func desired_velocity(now: int, source: Dictionary, units: Array, context: Dictionary, base_speed: float) -> Vector2:
	if stopped(now):
		return Vector2.ZERO
	if not dash.is_empty():
		var data: Dictionary = dash.data
		var direction := Vector2(data.direction[0], data.direction[1]).normalized()
		var back := V3Rules.ticks(data.get("return_s", 0.0))
		var travel := maxi(1, V3Rules.ticks(data.duration_s))
		var warn := V3Rules.ticks(data.warning_s)
		var cycle_ticks := maxi(1, warn + travel + back)
		var elapsed := now - int(dash.start)
		if elapsed >= cycle_ticks * int(data.get("repeat_count", 1)):
			dash.clear()
			charge_start = -1
			charge_until = -1
			move_end_sent = false
		else:
			var local := elapsed % cycle_ticks
			if local < warn:
				return Vector2.ZERO
			if local < warn + travel:
				return direction * float(data.distance_px) / (float(travel) / 60.0)
			var origin: Vector2 = dash.anchor
			return (origin - center()).limit_length(float(data.distance_px) / maxf(float(back), 1.0)) * 60.0
	if now < hold_until or now < reform_until:
		return Vector2.ZERO
	var individual: bool = broken or _intrinsic_individual
	var velocity := path.velocity(move_clock, source, units, context, base_speed, squad_mult, _individual_speed, individual)
	move_clock += 1
	return velocity * modifier("move_speed_mult") * maxf(0.1, 1.0 - slow_strength)


## Same single-forward path clock and state transitions as desired_velocity.
## Host has verified no guard, dash or knockback and that this unit is moving.
func forward_velocity(now:int, source:Dictionary, units:Array, context:Dictionary, base_speed:float) -> Vector2:
	var velocity:=Vector2.ZERO
	if now>=hold_until and now>=reform_until:
		velocity=path.forward_velocity(move_clock,source,base_speed,squad_mult,_individual_speed,broken or _intrinsic_individual)
		move_clock+=1
	if path.finished and not move_end_sent:
		move_end_sent=true
		program.emit("on_move_end",{},source,units,context)
	return velocity*modifier("move_speed_mult")*maxf(0.1,1.0-slow_strength)
