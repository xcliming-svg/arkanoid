extends RefCounted
## Single fixed-step combat owner. The UI and the model share this instance.
const Catalog = preload("res://scripts/legion/legion_catalog.gd")
const Enemies = preload("res://scripts/legion/enemy_field.gd")
const Unit = preload("res://scripts/legion/enemy_state.gd")
const Sweep = preload("res://scripts/legion/collision_math.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const HZ := 60
const DT := 1.0 / HZ
const SHOT_RADIUS := 4.0
const EPS := 0.01
# Normal lower-boundary contact removes the ball. Only an active V5 shield
# reflects it in the product; other policies are explicit diagnostic fixtures.
const LOWER_EXIT := "legacy"
const LOWER_SINGLE_REBOUND := "single-rebound"
const LOWER_LIMITED_REBOUND := "limited-rebound"
const LOWER_LIFETIME_REBOUND := "lifetime-rebound"
# Independent candidate: one free return, rearmed only by a direct enemy contact.
# Wide shield can still return a spent ball without rearming or spending it.
const LOWER_CONTACT_REBOUND := "contact-rebound"
const DEFAULT_LOWER_POLICY := LOWER_EXIT
# Independent S16 completion candidate. Never selected by the product default.
# The nominal schedule ends at 900s; combat continues only while real entry
# is incomplete, up to the explicit diagnostic safety cap.
const COMPLETION_FIXED := "fixed-time"
const COMPLETION_ENTRY_DRAIN := "entry-drain"
const ENTRY_DRAIN_LIMIT_SECONDS := 180
var completion_policy: String = COMPLETION_FIXED
var lower_policy: String = DEFAULT_LOWER_POLICY
var ordinary_rebound_limit: int = 1
var catalog: Catalog
var field: BattlefieldDefinition
var stage: Dictionary
var model: Model
var enemies := Enemies.new()
var rng := RandomNumberGenerator.new()
var aim: Vector2
var ticks: int = 0
var started: bool = false
var ended: bool = false
var won: bool = false
var reported: bool = false
var balls: Array[Dictionary] = []
var shots: Array[Dictionary] = []
var areas: Array[Dictionary] = []
var walls: Array[Dictionary] = []
var defense: Dictionary = {}
var accepted: Dictionary = {}
var _serial: int = 0
var _status_seconds: int = -1
var _status_kills: int = -1
var _new_balls: Array[Dictionary] = []
var interceptions: int = 0
var damage_by_skill: Dictionary = {}
var first_hit_time: float = -1.0
var first_melee_time: float = -1.0
var shots_fired: int = 0
var diagnostic_final_population: Dictionary = {}

func diagnostic_population() -> Dictionary:
	var result: Dictionary = {}
	for unit: Unit in enemies.units.values():
		var zone := "queued" if unit.position.y < 0.0 else ("engaged" if unit.position.y >= enemies.max_y(unit) - 0.05 else "advance")
		var key := "%d/%s" % [unit.species, zone]
		result[key] = int(result.get(key, 0)) + 1
	return result

func configure(source: Catalog, definition: BattlefieldDefinition, stage_id: int, provider: Model, seed_value: int, bottom_policy: String = DEFAULT_LOWER_POLICY, rebound_limit: int = 1, finish_policy: String = COMPLETION_FIXED) -> bool:
	if not finish_policy in [COMPLETION_FIXED,COMPLETION_ENTRY_DRAIN] or (finish_policy==COMPLETION_ENTRY_DRAIN and stage_id!=16):
		return false
	completion_policy=finish_policy
	if source == null or definition == null or provider == null or not bottom_policy in [LOWER_EXIT, LOWER_SINGLE_REBOUND, LOWER_LIMITED_REBOUND, LOWER_LIFETIME_REBOUND, LOWER_CONTACT_REBOUND]:
		return false
	if bottom_policy == LOWER_LIMITED_REBOUND and (rebound_limit < 2 or rebound_limit > 12):
		return false
	lower_policy = bottom_policy
	ordinary_rebound_limit = rebound_limit if lower_policy == LOWER_LIMITED_REBOUND else (1 if lower_policy == LOWER_SINGLE_REBOUND else 0)
	stage = source.stage(stage_id)
	if stage.is_empty() or String(definition.id) != stage.season:
		return false
	catalog = source
	field = definition
	model = provider
	rng.seed = seed_value
	aim = Vector2(field.world_size.x * 0.5, field.wall_top * 0.25)
	enemies.configure(catalog, field, stage_id, seed_value)
	return true

func start() -> void:
	if started:
		return
	started = true
	model.set_world_adapter(accept)
	if not model.combat_metric.is_connected(_trace_model_metric):
		model.combat_metric.connect(_trace_model_metric)
	model.start_battle(int(stage.duration))
	_publish_status()

# Used both at battle completion and when a live session is abandoned.
# The old model cannot retain this world's adapter or metrics listener.
func detach_model() -> void:
	if model==null:
		return
	model.set_world_adapter(Callable())
	if model.combat_metric.is_connected(_trace_model_metric):
		model.combat_metric.disconnect(_trace_model_metric)

func _trace_model_metric(key: String, amount: float) -> void:
	if not enemies.director.diagnostic_enabled:
		return
	if key.begins_with("cast/"):
		var parts := key.split("/")
		if parts.size()>=3:
			var metric := "cast_"+parts[2]
			if parts.size()>3:
				metric+="/"+parts[3]
			enemies.director.trace_skill(parts[1],metric,amount)
	else:
		enemies.director.trace_add(key,amount)

func set_aim(point: Vector2) -> void:
	if not ended and field.front_field_rect().has_point(point):
		aim = point

func elapsed() -> float:
	return float(ticks) / HZ

func _origin(radius: float, source: String) -> Vector2:
	var x := float(field.world_size.x) * 0.5
	if source.begins_with("aux_"):
		var index := int(source.trim_prefix("aux_"))
		x += (-1.0 if index % 2 == 0 else 1.0) * (80.0 + 48.0 * floorf(index / 2.0))
	return Vector2(clampf(x, radius, float(field.world_size.x) - radius), float(field.wall_top) - 32.0)

func cannon_origins() -> Array[Vector2]:
	var result: Array[Vector2] = [_origin(5.0,"main")]
	if model.rank("aux") > 0:
		for i in range(int(model.value("aux") + model.value("auxexpand"))):
			result.append(_origin(5.0,"aux_%d" % i))
	return result

# The renderer and collision use the same V5 reflection extent, not a
# separate guessed visual width. Empty means no active reflection.
func shield_reflection_span() -> Vector2:
	if not _active("shield") or float(model.snapshot().shield_hp) <= 0.0:
		return Vector2.ZERO
	var half_width := float(field.world_size.x) * float(defense.shield.half_ratio)
	if half_width <= 0.0:
		return Vector2.ZERO
	var center := float(field.world_size.x) * 0.5
	return Vector2(center-half_width,center+half_width)

func _new_ball(request: Dictionary, position: Vector2, velocity: Vector2, generation: int = 0) -> Dictionary:
	_serial += 1
	if enemies.director.diagnostic_enabled:
		var trace_id := String(request.id) if not String(request.id).is_empty() else "basic"
		enemies.director.trace_skill(trace_id,"balls")
		enemies.director.trace_skill(trace_id,"derived_balls" if generation>0 else "primary_balls")
		enemies.director.trace_add("source/%s/balls" % String(request.get("source", "derived")))
	return {"uid": _serial, "id": String(request.id), "position": position, "velocity": velocity, "radius": float(request.diameter) * 0.5, "damage": float(request.damage), "base_damage": float(request.base_damage), "life": float(request.lifetime), "pierce": int(request.pierce), "effect": request.effect.duplicate(true), "generation": generation, "split": false, "contacts": {}, "timer": 0.0, "dead": false, "bottom_rebounds": 0, "contact_return_ready": true,"event_index":0,"last_effect_event":0,"last_hit_event":0,"last_boundary_event":0}

# Validate the concrete world request before any projectile or defense is
# mutated. The V5 model still owns purchase, cooldown and rank eligibility.
func _positive_fields(data: Dictionary, keys: Array) -> bool:
	for key: String in keys:
		if not Catalog.positive(data.get(key)):
			return false
	return true

func _valid_world_request(request: Dictionary) -> bool:
	if not started or ended or not request.get("request_id") is int or int(request.request_id)<=0 or accepted.has(request.request_id):
		return false
	if not request.get("id") is String or not request.get("source") is String or not request.get("kind") is String or not request.get("effect") is Dictionary:
		return false
	var id: String = request.id
	var effect: Dictionary = request.effect
	if request.kind=="defense":
		if request.source!="castle" or not Catalog.positive(request.get("value")):
			return false
		match id:
			"shield":
				return Catalog.positive(effect.get("duration")) and (effect.get("reflection_half_ratio") is float or effect.get("reflection_half_ratio") is int) and is_finite(float(effect.reflection_half_ratio)) and float(effect.reflection_half_ratio)>=0.0 and float(effect.reflection_half_ratio)<=0.4
			"frontstop","blockade":
				return true
			"wallUnlock":
				return float(request.value)<=1.0 and _positive_fields(effect,["duration","growth_time"])
			_: return false
	if request.kind!="ball":
		return false
	if not _positive_fields(request,["damage","base_damage","diameter","speed","lifetime"]) or not Catalog.whole(request.get("count"),1,4) or not Catalog.whole(request.get("pierce"),0,7):
		return false
	if request.source!="main":
		if not request.source in ["aux_0","aux_1","aux_2","aux_3"] or not id.is_empty() or int(request.count)!=1:
			return false
	if not id.is_empty() and int(request.count)!=1:
		return false
	match id:
		"","crit","size","pierce":
			return true
		"knock":
			return _positive_fields(effect,["distance"])
		"fire":
			return _positive_fields(effect,["duration","tick","effective_tick_scale"])
		"ice":
			return _positive_fields(effect,["duration","slow"]) and float(effect.slow)<=0.8
		"frag","firefrag":
			if not _positive_fields(effect,["diameter","lifetime","damage_scale"]) or not Catalog.whole(effect.get("fragment_count"),1,8):
				return false
			if id=="frag":
				return Catalog.whole(effect.get("pierce",0),0,3)
			return _positive_fields(effect,["burn_duration","burn_tick","effective_tick_scale"])
		"split":
			return _positive_fields(effect,["damage_scale","lifetime_cap"]) and Catalog.whole(effect.get("child_count"),1,5) and Catalog.whole(effect.get("maximum_generation"),1,2)
		"bomb":
			return _positive_fields(effect,["radius","damage_scale"])
		"chainbomb":
			return _positive_fields(effect,["radius","damage_scale","interval"])
		"field":
			return _positive_fields(effect,["radius","duration","tick","effective_tick_scale"])
		"frost":
			return _positive_fields(effect,["radius","duration","tick","refresh_duration","slow"]) and float(effect.slow)<=0.7
		"icicle":
			return _positive_fields(effect,["diameter","lifetime","damage_scale","speed"]) and Catalog.whole(effect.get("icicle_count"),1,10) and Catalog.whole(effect.get("pierce"),0,1)
		_: return false

func accept(request: Dictionary) -> bool:
	var id := String(request.get("id","")) if request.get("id") is String else "invalid"
	var ok := _accept_world_request(request)
	if enemies.director.diagnostic_enabled:
		enemies.director.trace_skill(id,"world_attempts")
		if not ok:
			enemies.director.trace_skill(id,"world_rejected")
	return ok

func _accept_world_request(request: Dictionary) -> bool:
	if not _valid_world_request(request):
		return false
	var id: String = request.id
	if request.kind == "ball":
		var count := int(request.count)
		var radius := float(request.diameter) * 0.5
		var origin := _origin(radius, String(request.source))
		var direction := aim - origin
		direction.y = minf(direction.y, -32.0)
		direction = direction.normalized()
		if not field.launch_zone_rect().has_point(origin):
			return false
		var footprint := Rect2(origin - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)
		if radius*2.0>=float(field.world_size.x):
			return false
		for uid: int in enemies.grid.query(footprint.grow(EPS)):
			var unit: Unit=enemies.units[uid]
			if Sweep.circle_overlaps_rect(origin,radius,unit.body()) or Sweep.circle_overlaps_rect(origin,radius,unit.front_shield()):
				return false
		for wall: Rect2 in _wall_rects():
			if Sweep.circle_overlaps_rect(origin,radius,wall):
				return false
		for i: int in range(count):
			var offset := (float(i) - float(count - 1) * 0.5) * 0.10
			var vector := direction.rotated(offset)
			vector.y = minf(vector.y, -0.15)
			balls.append(_new_ball(request, origin, vector.normalized() * float(request.speed)))
	elif request.kind == "defense":
		match id:
			"shield":
				defense[id] = {"until": elapsed() + float(request.effect.duration), "half_ratio": float(request.effect.reflection_half_ratio)}
			"frontstop":
				defense[id] = {"until": elapsed() + float(request.value)}
			"blockade":
				var line := field.blockade_line_y()
				# Already-passed enemies are exempt for this cast, even if
				# later knockback moves them above the line again.
				var passed: Dictionary = {}
				for unit: Unit in enemies.units.values():
					if unit.bounds().end.y > line:
						passed[unit.uid] = true
				defense[id] = {"until": elapsed() + float(request.value), "line": line, "passed": passed}
			"wallUnlock":
				# Trial placement: 16px wide vertical wall terminating at enemy stop line.
				var height := float(field.wall_top) * float(request.value)
				var x := clampf(aim.x - 8.0, 0.0, float(field.world_size.x) - 16.0)
				var rect := Rect2(x, float(field.enemy_stop_y()) - height, 16.0, height)
				var occupied: Array[Rect2] = [field.launch_zone_rect()]
				for unit: Unit in enemies.units.values():
					occupied.append(unit.bounds())
				occupied.append_array(_reserved_wall_rects())
				if not model.validate_wall_area(rect, field.front_field_rect(), occupied):
					return false
				walls.append({"rect": rect, "created": elapsed(), "until": elapsed() + float(request.effect.duration), "growth": float(request.effect.growth_time)})
			_: return false
	else:
		return false
	accepted[request.request_id] = true
	if enemies.director.diagnostic_enabled:
		enemies.director.trace_skill(id,"accepted")
		enemies.director.trace_add("source/%s/accepted" % String(request.source))
	return true

func _reserved_wall_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for wall: Dictionary in walls:
		if elapsed()<float(wall.until):
			result.append(wall.rect)
	return result

func _wall_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	for wall: Dictionary in walls:
		if elapsed()>=float(wall.until):
			continue
		var rect: Rect2 = wall.rect
		var height := rect.size.y * clampf((elapsed() - float(wall.created)) / float(wall.growth), 0.0, 1.0)
		if height > 0.0:
			result.append(Rect2(rect.position.x, rect.end.y - height, rect.size.x, height))
	return result

func _active(id: String) -> bool:
	return defense.has(id) and float(defense[id].until) > elapsed()

func entry_drain_active() -> bool:
	return not ended and completion_policy==COMPLETION_ENTRY_DRAIN and ticks>=int(stage.duration)*HZ

func display_seconds() -> int:
	var deadline := battle_time_limit_ticks() if entry_drain_active() else int(stage.duration)*HZ
	return maxi(0,ceili(float(deadline-ticks)/HZ))

func _publish_status() -> void:
	var seconds := display_seconds()
	if seconds != _status_seconds or enemies.kills != _status_kills:
		_status_seconds = seconds
		_status_kills = enemies.kills
		model.set_combat_status(enemies.kills, seconds, false)

func _damage_castle(amount: float, source_key: String = "") -> void:
	if ended:
		return
	var diagnostic := enemies.director.diagnostic_enabled
	var report: Dictionary={}
	var result: Dictionary = model.apply_castle_damage(amount,report if diagnostic else null)
	if diagnostic and result.ok:
		var trace := enemies.director
		for key: String in report:
			trace.trace_add("castle/"+key,float(report[key]))
		if not source_key.is_empty():
			trace.trace_add(source_key+"/castle_hits")
			trace.trace_add(source_key+"/castle_raw_damage",amount)
			trace.trace_add(source_key+"/castle_hp_damage",float(report.get("hp_damage",0.0)))
			trace.trace_add(source_key+"/castle_shield_absorbed",float(report.get("shield_absorbed",0.0)))
	if float(model.snapshot().hp) <= 0.0:
		_finish(false)

func _finish(success: bool) -> void:
	if ended:
		return
	ended = true
	won = success
	if enemies.director.diagnostic_enabled:
		diagnostic_final_population = diagnostic_population()
	enemies.finish()
	balls.clear()
	_new_balls.clear()
	shots.clear()
	areas.clear()
	walls.clear()
	defense.clear()
	detach_model()
	var snap := model.snapshot()
	model.set_combat_status(enemies.kills, 0 if success else maxi(0, int(stage.duration) - floori(elapsed())), bool(snap.battle_active))

func _element(id: String) -> String:
	if id in ["fire", "firefrag", "fire_child", "field"]:
		return "화염"
	if id in ["ice", "frost", "icicle", "icicle_child"]:
		return "얼음"
	return "물리"

func _damage(id: int, amount: float, skill: String, front: bool = false) -> void:
	var key := skill if not skill.is_empty() else "basic"
	var target: Unit = enemies.units.get(id) if enemies.director.diagnostic_enabled else null
	var actual := enemies.damage(id, amount, _element(skill), front)
	if target != null:
		var trace := enemies.director
		trace.trace_skill(key,"damage_events")
		trace.trace_skill(key,"nominal",amount)
		trace.trace_skill(key,"applied",actual)
		trace.trace_add("target/%d/applied" % target.species, actual)
		trace.trace_add("target/%d/row/%d/events" % [target.species, target.formation_row])
		if not target.alive():
			trace.trace_add("target/%d/kills" % target.species)
			trace.trace_skill(key,"kills")
	if actual > 0.0 and first_hit_time < 0.0:
		first_hit_time = elapsed()
	damage_by_skill[key] = float(damage_by_skill.get(key, 0.0)) + actual

func _aoe(center: Vector2, radius: float, damage: float, skill: String) -> void:
	# Area effects exist in the playfield, not in the offscreen spawn queue.
	var playfield := field.front_field_rect()
	var area := Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0).intersection(playfield)
	if not area.has_area():
		return
	for id: int in enemies.grid.query(area):
		var unit: Unit = enemies.units[id]
		var visible_body := unit.body().intersection(playfield)
		if visible_body.has_area() and center.clamp(visible_body.position, visible_body.end).distance_squared_to(center) <= radius * radius:
			_damage(id, damage, skill)

func _burn(unit: Unit, damage: float, duration: float, interval: float, skill: String = "fire", sub_time: float = 0.0) -> void:
	var now:=elapsed()+sub_time
	# Before refreshing an old burn, deliver any previously due ticks.
	# Use the old source/damage, not the incoming application's coefficient.
	enemies.settle_burn(unit,now)
	_collect_periodic_damage()
	if not enemies.units.has(unit.uid):
		return
	if unit.burn_until <= now:
		unit.burn_next = now + interval
	unit.burn_until = now + duration
	unit.burn_interval = interval
	unit.burn_damage = damage
	unit.burn_source = skill

# The physical-event identity is (ball.uid, event_index), plus generation
# for derived balls. All handlers for the same sweep contact receive the
# same index. A replay of that event cannot apply damage or spawn effects.
func _next_event(ball: Dictionary) -> int:
	ball.event_index=int(ball.get("event_index",0))+1
	return int(ball.event_index)

func _claim_event(ball: Dictionary, event_id: int, field_name: String) -> bool:
	if event_id<=int(ball.get(field_name,0)):
		return false
	ball[field_name]=event_id
	return true

func _hit(ball: Dictionary, unit: Unit, normal: Vector2, sub_time: float = 0.0, event_id: int = -1) -> void:
	if event_id<0:
		event_id=_next_event(ball)
	if not _claim_event(ball,event_id,"last_hit_event"):
		return
	var id: String = ball.id
	var effect: Dictionary = ball.effect
	var target := unit.uid
	if enemies.director.diagnostic_enabled:
		enemies.director.trace_skill(id,"contacts")
	_damage(target, float(ball.damage), id, normal.y > 0.5)
	if not enemies.units.has(target):
		return
	match id:
		"knock":
			enemies.knockback(target, float(effect.distance), _reserved_wall_rects())
		"fire":
			_burn(unit, float(ball.damage) * float(effect.effective_tick_scale), float(effect.duration), float(effect.tick), "fire", sub_time)
		"fire_child":
			_burn(unit, float(ball.damage) * float(effect.effective_tick_scale), float(effect.burn_duration), float(effect.burn_tick), "firefrag", sub_time)
		"ice":
			unit.apply_slow(float(effect.slow), float(effect.duration), elapsed()+sub_time)

func _children(ball: Dictionary, count: int, skill: String, velocity: Vector2, diameter: float, life: float, damage: float, pierce: int, effect: Dictionary, generation: int) -> void:
	for i: int in range(count):
		var angle := TAU * float(i) / float(count)
		var direction := velocity.normalized().rotated(angle)
		var pos: Vector2 = ball.position
		var speed := velocity.length()
		if skill == "icicle_child":
			pos += Vector2((float(i) - float(count - 1) * 0.5) * 14.0, -96.0)
			pos.y = maxf(diameter * 0.5, pos.y)
			pos.x = clampf(pos.x, diameter * 0.5, float(field.world_size.x) - diameter * 0.5)
			direction = Vector2.DOWN
			speed = float(effect.speed)
		var request := {"id": skill, "diameter": diameter, "damage": damage, "base_damage": ball.base_damage, "lifetime": life, "pierce": pierce, "effect": effect}
		# A child must start inside the physical playfield even when the
		# generating collision is on a side, top or bottom boundary.
		var radius := diameter * 0.5
		pos += direction * EPS
		pos = pos.clamp(Vector2.ONE * radius,Vector2(float(field.world_size.x)-radius,float(field.wall_top)-radius))
		_new_balls.append(_new_ball(request, pos, direction * speed, generation))

func _collision_effect(ball: Dictionary, sub_time: float = 0.0, event_id: int = -1, event_type: String = "collision") -> void:
	if event_id<0:
		event_id=_next_event(ball)
	if not _claim_event(ball,event_id,"last_effect_event"):
		return
	var effect: Dictionary = ball.effect
	var id: String = ball.id
	var base := float(ball.damage)
	match id:
		"frag", "firefrag":
			_children(ball, int(effect.fragment_count), "fire_child" if id == "firefrag" else "fragment", ball.velocity, float(effect.diameter), float(effect.lifetime), base * float(effect.damage_scale), int(effect.get("pierce", 0)), effect, int(ball.generation) + 1)
		"split":
			if not ball.split and int(ball.generation) < int(effect.maximum_generation):
				ball.split = true
				_children(ball, int(effect.child_count), id, ball.velocity, float(ball.radius) * 2.0, minf(float(ball.life), float(effect.lifetime_cap)), float(ball.damage) * float(effect.damage_scale), 0, effect, int(ball.generation) + 1)
		"bomb":
			enemies.director.trace_skill(id,"explosions")
			_aoe(ball.position, float(effect.radius), base * float(effect.damage_scale), id)
		"chainbomb":
			if event_type=="time":
				enemies.director.trace_skill(id,"explosions")
				_aoe(ball.position,float(effect.radius),base*float(effect.damage_scale),id)
		"field", "frost":
			enemies.director.trace_skill(id,"areas_created")
			areas.append({"id": id, "position": ball.position, "effect": effect, "damage": base * float(effect.get("effective_tick_scale", 0.0)), "until": elapsed()+sub_time+float(effect.duration), "next": elapsed()+sub_time+float(effect.tick)})
		"icicle":
			_children(ball, int(effect.icicle_count), "icicle_child", ball.velocity, float(effect.diameter), float(effect.lifetime), base * float(effect.damage_scale), int(effect.pierce), effect, int(ball.generation) + 1)

func _candidate(best: Dictionary, t: float, normal: Vector2, kind: String, id: int = -1) -> void:
	if t < 0.0 or t > 1.0:
		return
	# Interception does not consume the ball. Resolve a simultaneous boundary
	# at the same time, rather than nudging the ball outside the field.
	# Float32 vector arithmetic can round mathematically equal TOIs apart.
	# This comparison is only for projectile/boundary ties (1e-6).
	var boundary_tie := absf(t-float(best.t)) <= 0.000001
	if boundary_tie and kind == "shot" and String(best.kind) in ["exit","wall","bottom_rebound"]:
		best["tied_boundary"] = {"kind":best.kind,"normal":best.normal,"corner":bool(best.get("corner",false))}
		best.erase("corner")
		best.normal = normal
		best.kind = kind
		best.id = id
	elif boundary_tie and best.kind == "shot" and kind in ["exit","wall","bottom_rebound"] and not best.has("tied_boundary"):
		best["tied_boundary"] = {"kind":kind,"normal":normal}
		best.t = t
	elif t < float(best.t):
		best.erase("tied_boundary")
		best.erase("corner")
		best.t = t
		best.normal = normal
		best.kind = kind
		best.id = id

# The rectangular field can have two simultaneous orthogonal contacts.
# They are one physical event, not two reflection-triggered skill events.
# Obstacle/enemy contacts still use the ordinary candidate ordering.
func _field_boundary(best: Dictionary, t: float, normal: Vector2, kind: String) -> void:
	if t < 0.0 or t > 1.0:
		return
	if String(best.kind) in ["exit","wall","bottom_rebound"] and absf(t-float(best.t)) <= 0.000001 and Vector2(best.normal).dot(normal) == 0.0:
		best.t = minf(float(best.t),t)
		best.normal = Vector2(best.normal) + normal
		best["corner"] = true
		# Lower exit takes precedence over any side reflection at the same
		# instant. Ordinary lower rebound consumes exactly one allowance.
		if kind == "exit" or best.kind == "exit":
			best.kind = "exit"
		elif kind == "bottom_rebound" or best.kind == "bottom_rebound":
			best.kind = "bottom_rebound"
		return
	_candidate(best,t,normal,kind)

func _collision(ball: Dictionary, movement: Vector2, sub_time: float, step_time: float) -> Dictionary:
	var p: Vector2 = ball.position
	var r := float(ball.radius)
	var result := {"t": INF, "normal": Vector2.ZERO, "kind": "", "id": -1}
	if movement.x < 0.0:
		_field_boundary(result, (r - p.x) / movement.x, Vector2.RIGHT, "wall")
	elif movement.x > 0.0:
		_field_boundary(result, (float(field.world_size.x) - r - p.x) / movement.x, Vector2.LEFT, "wall")
	if movement.y < 0.0:
		_field_boundary(result, (r - p.y) / movement.y, Vector2.DOWN, "wall")
	elif movement.y > 0.0:
		var bottom := float(field.wall_top) - r
		var t := maxf(0.0, (bottom - p.y) / movement.y)
		var x := p.x + movement.x * t
		var span := shield_reflection_span()
		var reflect := span.y > span.x and x >= span.x and x <= span.y
		var lower_kind := "exit"
		if reflect:
			lower_kind = "wall"
		elif lower_policy == LOWER_LIFETIME_REBOUND or (lower_policy == LOWER_CONTACT_REBOUND and bool(ball.get("contact_return_ready", true))) or (ordinary_rebound_limit > 0 and int(ball.get("bottom_rebounds", 0)) < ordinary_rebound_limit):
			lower_kind = "bottom_rebound"
		_field_boundary(result, t, Vector2.UP, lower_kind)
	for i: int in range(shots.size()):
		var shot: Dictionary = shots[i]
		if shot.dead:
			continue
		var origin: Vector2 = shot.position + shot.velocity * sub_time
		var t := Sweep.circle_time(p, movement - shot.velocity * step_time, origin, r + SHOT_RADIUS)
		# Interception must precede (or tie) actual castle arrival; a spatial
		# epsilon past the wall would allow a shot that already landed to vanish.
		if t < INF and origin.y + float(shot.velocity.y) * step_time * t <= float(field.wall_top):
			_candidate(result, t, Vector2.ZERO, "shot", i)
	var search := Rect2(p.min(p + movement), (p - (p + movement)).abs()).grow(r + EPS)
	for id: int in enemies.grid.query(search):
		if ball.contacts.has(id):
			continue
		var unit: Unit = enemies.units[id]
		var hit := Sweep.sweep(p, movement, unit.body(), r)
		_candidate(result, float(hit.t), hit.normal, "enemy", id)
		if unit.shield > 0.0 and movement.y < 0.0:
			var shield_hit := Sweep.sweep(p, movement, unit.front_shield(), r)
			if float(shield_hit.t) < INF and shield_hit.normal.y > 0.5:
				_candidate(result, float(shield_hit.t), shield_hit.normal, "enemy", id)
	for wall: Rect2 in _wall_rects():
		var hit := Sweep.sweep(p, movement, wall, r)
		_candidate(result, float(hit.t), hit.normal, "wall")
	return result

func _resolve_boundary(ball: Dictionary, hit: Dictionary, sub_time: float = 0.0, event_id: int = -1) -> void:
	if event_id<0:
		event_id=_next_event(ball)
	if not _claim_event(ball,event_id,"last_boundary_event"):
		return
	if hit.kind == "exit":
		if enemies.director.diagnostic_enabled:
			enemies.director.trace_skill(String(ball.id),"exits")
		ball.dead = true
		return
	# Shield reflection never consumes the ordinary rebound counter.
	if enemies.director.diagnostic_enabled:
		enemies.director.trace_skill(String(ball.id),"boundary_reflections")
	if hit.kind == "bottom_rebound":
		ball.bottom_rebounds = int(ball.get("bottom_rebounds", 0)) + 1
		if lower_policy == LOWER_CONTACT_REBOUND:
			ball.contact_return_ready = false
		if enemies.director.diagnostic_enabled:
			enemies.director.trace_skill(String(ball.id),"bottom_rebounds")
	_collision_effect(ball,sub_time,event_id)
	if bool(hit.get("corner",false)):
		# Two orthogonal plane reflections; do not use a non-unit summed normal.
		ball.velocity = -Vector2(ball.velocity)
	else:
		ball.velocity = Vector2(ball.velocity).bounce(hit.normal)
	ball.position += Vector2(hit.normal) * EPS

func _move_ball(ball: Dictionary, delta: float) -> void:
	# Process the valid portion of the final lifetime interval instead of
	# discarding the entire final physics tick.
	var duration := minf(delta,maxf(0.0,float(ball.life)))
	if duration <= 0.0:
		ball.dead = true
		return
	ball.life = maxf(0.0,float(ball.life)-duration)
	if ball.id == "chainbomb":
		_move_chainbomb(ball,duration)
	else:
		_move_ball_motion(ball,duration,0.0)
	if float(ball.life) <= 0.0:
		ball.dead = true

# A timed explosion is an event on the movement timeline, not an event
# at the final position of a tick. Preserve the relative shot time across
# the substeps, and do not generate an event at or after a terminal exit.
func _event_before_deadline(sub_time: float) -> bool:
	# Compare relative time to avoid cancellation near long stage deadlines.
	# Swept Vector2 coordinates are float32; an exact endpoint contact
	# can round a few nanoseconds before D. Treat that as the boundary.
	return sub_time<float(battle_time_limit_ticks()-ticks)/HZ-0.00000001

func _move_chainbomb(ball: Dictionary, duration: float) -> void:
	var effect: Dictionary = ball.effect
	var interval := float(effect.interval)
	var spent := 0.0
	while spent < duration and not ball.dead:
		var until_event := maxf(0.0,interval-float(ball.timer))
		var slice := minf(duration-spent,until_event)
		var event_due := until_event <= duration-spent
		var advanced := _move_ball_motion(ball,slice,spent) if slice>0.0 else 0.0
		ball.timer = float(ball.timer)+advanced
		spent += advanced
		if ball.dead:
			break
		if event_due and _event_before_deadline(spent):
			ball.timer = maxf(0.0,float(ball.timer)-interval)
			_collision_effect(ball,spent,_next_event(ball),"time")
		else:
			break

func _move_ball_motion(ball: Dictionary, duration: float, sub_time: float) -> float:
	var remaining := duration
	var spent := sub_time
	# Do not discard valid contacts after an arbitrary event count.
	# Zero-time shot events consume distinct live shots; other contacts
	# consume a small bounded time quantum to guarantee forward progress.
	while remaining>0.000001 and not ball.dead:
		for id: int in ball.contacts.keys():
			var unit: Unit=enemies.units.get(id)
			if unit==null or (not Sweep.circle_overlaps_rect(ball.position,float(ball.radius)+EPS,unit.body()) and not Sweep.circle_overlaps_rect(ball.position,float(ball.radius)+EPS,unit.front_shield())):
				ball.contacts.erase(id)
		var movement: Vector2 = ball.velocity * remaining
		var hit := _collision(ball, movement, spent, remaining)
		if float(hit.t) == INF:
			ball.position += movement
			return duration
		ball.position += movement * float(hit.t)
		var consumed := remaining * float(hit.t)
		spent += consumed
		remaining -= consumed
		if not _event_before_deadline(spent):
			ball.dead=true
			break
		var event_id := _next_event(ball)
		match String(hit.kind):
			"exit":
				_resolve_boundary(ball,hit,spent,event_id)
				break
			"shot":
				if not shots[int(hit.id)].dead:
					shots[int(hit.id)].dead = true
					interceptions += 1
					if enemies.director.diagnostic_enabled:
						var key := String(ball.id) if not String(ball.id).is_empty() else "basic"
						enemies.director.trace_skill(key,"intercepted")
						var shot_source := String(shots[int(hit.id)].get("source_key",""))
						if not shot_source.is_empty():
							enemies.director.trace_add(shot_source+"/shots_intercepted")
				if hit.has("tied_boundary"):
					_resolve_boundary(ball,hit.tied_boundary,spent,event_id)
				# Dead shots are excluded from the next sweep; no nudge is needed.
			"enemy":
				var unit: Unit = enemies.units[int(hit.id)]
				ball.contacts[unit.uid] = true
				if lower_policy == LOWER_CONTACT_REBOUND:
					ball.contact_return_ready = true
				_hit(ball,unit,hit.normal,spent,event_id)
				_collision_effect(ball,spent,event_id)
				if int(ball.pierce) > 0:
					ball.pierce = int(ball.pierce) - 1
					ball.position += Vector2(ball.velocity).normalized() * EPS
				else:
					if enemies.director.diagnostic_enabled:
						enemies.director.trace_skill(String(ball.id),"enemy_reflections")
					ball.velocity = Vector2(ball.velocity).bounce(hit.normal)
					ball.position += Vector2(hit.normal) * EPS
			"wall", "bottom_rebound":
				_resolve_boundary(ball,hit,spent,event_id)
		if not ball.dead and String(hit.kind)!="shot":
			var guard_time:=minf(remaining,0.000001)
			remaining-=guard_time
			spent+=guard_time
	return spent-sub_time if ball.dead else duration

func _step_areas(cutoff: float = -1.0, exclusive: bool = false) -> void:
	if cutoff<0.0:
		cutoff=elapsed()
	var keep: Array[Dictionary] = []
	for area: Dictionary in areas:
		var effect: Dictionary = area.effect
		while float(area.next)<=float(area.until)+0.000000001:
			var due:=float(area.next)
			if (exclusive and due>=cutoff) or (not exclusive and due>cutoff+0.000000001):
				break
			area.next=due+float(effect.tick)
			var center: Vector2 = area.position
			var radius := float(effect.radius)
			enemies.director.trace_skill(String(area.id),"area_ticks")
			if area.id == "field":
				_aoe(center, radius, float(area.damage), area.id)
			else:
				for id: int in enemies.grid.query(Rect2(center - Vector2.ONE * radius, Vector2.ONE * radius * 2.0)):
					var unit: Unit = enemies.units[id]
					if field.front_field_rect().has_point(unit.position) and unit.position.distance_to(center) <= radius:
						unit.apply_slow(float(effect.slow),float(effect.refresh_duration),due)
		if cutoff<float(area.until) or (exclusive and cutoff==float(area.until)):
			keep.append(area)
	areas = keep

func battle_time_limit_ticks() -> int:
	return (int(stage.duration)+(ENTRY_DRAIN_LIMIT_SECONDS if completion_policy==COMPLETION_ENTRY_DRAIN else 0))*HZ

func _resolve_deadline() -> bool:
	if ticks < int(stage.duration)*HZ:
		return false
	if completion_policy==COMPLETION_FIXED:
		_finish(true)
		return true
	var d := enemies.director
	var all_entered := d.requested==int(stage.expected_count) and d.requested_enhanced==int(stage.expected_enhanced) and d.admitted==d.requested and d.admitted_enhanced==d.requested_enhanced and enemies.entered==d.requested and enemies.enhanced_entered==d.requested_enhanced and d.expired==0 and d.expired_enhanced==0
	if all_entered:
		_finish(true)
	elif ticks>=battle_time_limit_ticks():
		# Exhausting the drain cap is a failed candidate, never fake entry.
		_finish(false)
	return ended

func _collect_periodic_damage() -> void:
	for skill: String in enemies.periodic_damage:
		var applied:=float(enemies.periodic_damage[skill])
		if applied>0.0 and first_hit_time<0.0:
			first_hit_time=elapsed()
		damage_by_skill[skill]=float(damage_by_skill.get(skill,0.0))+applied
	enemies.periodic_damage.clear()

func step() -> void:
	if ended or not started or _resolve_deadline():
		return
	var time := elapsed()
	var active_walls: Array[Dictionary] = []
	for wall: Dictionary in walls:
		if time < float(wall.until):
			active_walls.append(wall)
	walls = active_walls
	# V2.1 phase order: request and physically admit the due packet before
	# the model's automatic fire, then run enemy movement and attack.
	enemies.prepare_tick(time)
	model.tick(DT)
	var line := float(defense.blockade.line) if _active("blockade") else -1.0
	var passed: Dictionary = defense.blockade.get("passed", {}) if line >= 0.0 else {}
	enemies.step(time, DT, _active("frontstop"), line, _reserved_wall_rects(),true,true,passed)
	_collect_periodic_damage()
	# Cumulative telemetry must survive cleanup on the fatal tick.
	shots_fired += enemies.outgoing.size()
	if first_melee_time < 0.0 and not enemies.melee_damage.is_empty():
		first_melee_time = time
	for event: Dictionary in enemies.outgoing:
		shots.append({"position": event.origin, "velocity": event.velocity, "damage": event.damage, "dead": false,"source_key":event.get("source_key",""), "species":event.get("species",0)})
	for i in range(enemies.melee_damage.size()):
		_damage_castle(enemies.melee_damage[i],enemies.melee_sources[i] if i<enemies.melee_sources.size() else "")
		if ended:
			return
	for ball: Dictionary in balls:
		_move_ball(ball, DT)
	var keep_balls: Array[Dictionary] = []
	for ball: Dictionary in balls:
		if not ball.dead:
			keep_balls.append(ball)
	keep_balls.append_array(_new_balls)
	_new_balls.clear()
	balls = keep_balls
	var keep_shots: Array[Dictionary] = []
	for shot: Dictionary in shots:
		if shot.dead:
			continue
		var prior: Vector2 = shot.position
		shot.position += shot.velocity * DT
		if float(shot.position.y) >= float(field.wall_top):
			var arrival := time + (float(field.wall_top) - prior.y) / float(shot.velocity.y)
			if arrival < float(battle_time_limit_ticks())/HZ:
				_damage_castle(float(shot.damage),String(shot.get("source_key","")))
				if ended:
					return
		else:
			keep_shots.append(shot)
	shots = keep_shots
	# The last valid partial-tick periodic events must not be discarded
	# by deadline cleanup. At D itself no further damage is permitted.
	if ticks+1>=battle_time_limit_ticks():
		var deadline:=float(battle_time_limit_ticks())/HZ
		enemies.settle_burns_before(deadline)
		_collect_periodic_damage()
		_step_areas(deadline,true)
	else:
		_step_areas()
	enemies.resolve_support(DT)
	ticks += 1
	if not _resolve_deadline():
		_publish_status()
