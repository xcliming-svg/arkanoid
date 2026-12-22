extends RefCounted
## Player projectile integration of the existing V5 request contract.
## No skill coefficients, ranks, costs or cooldowns are owned here.
const Sim = preload("res://scripts/world/legion_simulation.gd")
const DT := 1.0 / 60.0
const EPS := 0.001
const CONTACT_SKIN := 0.02
const CONTACT_PUSH := 0.01
const MAX_GAMEPLAY_EVENTS := 16
const PREVIEW_REFLECTIONS := 2
const PREVIEW_LENGTH_SCALE := 1.5
const ATTACK_IDS := ["","crit","size","knock","frag","split","pierce","bomb","chainbomb","fire","firefrag","field","ice","frost","icicle"]
var sim: Sim
var aim := Vector2.ZERO
var shield_half_width := 0.0
var freeze_until := 0
var balls: Array[Dictionary] = []
var fields: Array[Dictionary] = []
var burns: Dictionary = {}
var _queued: Array[Dictionary] = []
var _frozen: Dictionary = {}
var _next_id := 1
var _query_grid: Dictionary = {}
var _query_ready := false
var _in_tick := false
# Enabled only by the real V3 application route, not the monster guide or replays.
var gameplay_collision_enabled := false

func configure(world: Sim) -> void:
	clear()
	sim = world
	aim = Vector2(float(world.profile.field_width)*0.5,0)

func clear() -> void:
	balls.clear()
	fields.clear()
	burns.clear()
	_queued.clear()
	_frozen.clear()
	_query_grid.clear()
	_query_ready = false
	_in_tick = false
	gameplay_collision_enabled = false
	freeze_until = 0
	shield_half_width = 0.0
	_next_id = 1
	sim = null

func set_aim(point: Vector2) -> bool:
	if sim == null or not point.is_finite() or not Rect2(0,0,sim.profile.field_width,sim.profile.wall_top).has_point(point):
		return false
	aim = point
	return true

func accept(request: Dictionary) -> bool:
	if sim == null or sim.ended:
		return false
	var skill: String = request.get("id","")
	if request.get("kind","") == "defense":
		match skill:
			"shield":
				return true # Absorption and duration belong to Phase6Model.
			"blockade":
				return sim.activate_blockade(float(request.get("value",0.0)))
			"frontstop":
				var seconds := float(request.get("value",0.0))
				if not is_finite(seconds) or seconds <= 0:
					return false
				freeze_until = sim.now_tick + ceili(seconds*60.0)
				_frozen.clear()
				return true
			_:
				return false
	if request.get("kind","") != "ball" or not skill in ATTACK_IDS:
		return false
	var count: int = request.get("count",0)
	var diameter := float(request.get("diameter",0))
	var speed := float(request.get("speed",0))
	var life := float(request.get("lifetime",0))
	var damage := float(request.get("damage",-1))
	var pierce: int = request.get("pierce",0)
	var effect: Dictionary = request.get("effect",{})
	if count <= 0 or diameter <= 0 or diameter >= 64 or speed <= 0 or life <= 0 or damage < 0 or pierce < 0:
		return false
	for v in [diameter,speed,life,damage]:
		if not is_finite(float(v)):
			return false
	var width := float(sim.profile.field_width)
	if count*diameter > width:
		return false
	var source: String = request.get("source","main")
	var x := width*0.5
	if source.begins_with("aux_"):
		var index_text := source.trim_prefix("aux_")
		if not index_text.is_valid_int() or int(index_text) < 0 or int(index_text) >= 4:
			return false
		x = float([288,736,32,992][int(index_text)])/1024.0*width
	elif source != "main":
		return false
	var radius := diameter*0.5
	for i in range(count):
		var origin := _launch_origin(x,count,diameter,i)
		_add(origin,_launch_velocity(origin,speed),radius,damage,life,pierce,skill,effect,0,source,"aux" if source.begins_with("aux_") else "main")
	return true

func _launch_origin(x: float, count: int, diameter: float, index: int) -> Vector2:
	var radius := diameter*0.5
	return Vector2(clampf(x+(index-(count-1)*0.5)*diameter,radius,float(sim.profile.field_width)-radius),float(sim.profile.wall_top)-radius-0.01)

func _launch_velocity(origin: Vector2, speed: float) -> Vector2:
	var direction := aim-origin
	if direction.y >= -EPS:
		direction.y = -maxf(1.0,absf(direction.y))
	return direction.normalized()*speed

func _add(origin: Vector2, velocity: Vector2, radius: float, damage: float, life: float, pierce: int, skill: String, effect: Dictionary, generation: int, source: String = "main", role: String = "child") -> void:
	var element := "fire" if skill in ["fire","firefrag","fire_child","field"] else ("ice" if skill in ["ice","frost","icicle","icicle_child"] else "physical")
	var visual := "explosion" if skill in ["bomb","chainbomb"] else ("fire" if element == "fire" else ("ice" if element == "ice" else "normal"))
	var now := sim.now_tick
	var b := {"source":source,"render_role":role,"visual_key":visual,"id":_next_id,"position":origin,"velocity":velocity,"radius":radius,"damage":damage,"element":element,"expires":now+ceili(life*60.0),"pierce":pierce,"skill":skill,"effect":effect.duplicate(true),"generation":generation,"split":false,"contacts":{},"next_pulse":now+ceili(float(effect.get("interval",1.0))*60.0)}
	_next_id += 1
	_queued.append(b)

static func _closest(point: Vector2, rect: Rect2) -> Vector2:
	return Vector2(clampf(point.x,rect.position.x,rect.end.x),clampf(point.y,rect.position.y,rect.end.y))

# Use a world-distance tie tolerance for gameplay so the same sweep works
# for both a short physics step and a much longer preview segment.
static func _time_epsilon(delta: Vector2, precise: bool) -> float:
	return minf(EPS,EPS/maxf(delta.length(),EPS)) if precise else EPS

static func _candidate(best: Dictionary, t: float, normal: Vector2, delta: Vector2, precise: bool = false) -> Dictionary:
	var tolerance := _time_epsilon(delta,precise)
	var approach := delta.normalized().dot(normal) if precise else delta.dot(normal)
	if t < -tolerance or t > 1.0+tolerance or approach >= (-0.0000001 if precise else -EPS):
		return best
	if best.is_empty() or t < float(best.t)-tolerance or (absf(t-float(best.t)) <= tolerance and normal.y > float(best.normal.y)):
		return {"t":clampf(t,0.0,1.0),"normal":normal}
	return best

## Swept circle against the rounded Minkowski boundary of an AABB.
## The lower face is preferred on an exact face/corner tie.
static func sweep_rect(start: Vector2, delta: Vector2, radius: float, rect: Rect2, precise: bool = false) -> Dictionary:
	var best: Dictionary = {}
	var near := _closest(start,rect)
	var diff := start-near
	if diff.length_squared() < radius*radius-EPS:
		var normal := diff.normalized()
		if normal.is_zero_approx():
			var distances: Array = [[rect.end.y-start.y,Vector2.DOWN],[start.y-rect.position.y,Vector2.UP],[start.x-rect.position.x,Vector2.LEFT],[rect.end.x-start.x,Vector2.RIGHT]]
			distances.sort_custom(func(a: Array,b: Array) -> bool: return a[0] < b[0])
			normal = distances[0][1]
		best = _candidate(best,0.0,normal,delta,precise)
	for face: Array in [[0,rect.position.x-radius,Vector2.LEFT],[0,rect.end.x+radius,Vector2.RIGHT],[1,rect.position.y-radius,Vector2.UP],[1,rect.end.y+radius,Vector2.DOWN]]:
		var axis: int = face[0]
		if absf(delta[axis]) <= (0.0000001 if precise else EPS):
			continue
		var t := (float(face[1])-start[axis])/delta[axis]
		var cross := 1-axis
		var v := start[cross]+delta[cross]*t
		if v >= rect.position[cross]-EPS and v <= rect.end[cross]+EPS:
			best = _candidate(best,t,face[2],delta,precise)
	for sx in [-1,1]:
		for sy in [-1,1]:
			var corner := Vector2(rect.position.x if sx < 0 else rect.end.x,rect.position.y if sy < 0 else rect.end.y)
			var t := Sim.swept_circle(start,start+delta,corner,corner,radius)
			if t == INF:
				continue
			var offset := start+delta*t-corner
			if offset.x*sx >= -EPS and offset.y*sy >= -EPS:
				best = _candidate(best,t,offset.normalized(),delta,precise)
	return best

func _release_contact_ids(contacts: Dictionary, position: Vector2, radius: float) -> void:
	var margin := CONTACT_SKIN if gameplay_collision_enabled else EPS
	for id in contacts.keys():
		var u := sim.unit(id)
		if u == null or _closest(position,u.rect).distance_to(position) > radius+margin:
			contacts.erase(id)

func _release_contacts(ball: Dictionary) -> void:
	_release_contact_ids(ball.contacts,ball.position,ball.radius)

# One reflection owns all enemy surfaces already touching the ball. Do not
# apply their damage/effects again until the ball has left each contact.
# Piercing hits retain their individual target semantics.
func _lock_overlapping_contacts(contacts: Dictionary, point: Vector2, radius: float) -> void:
	var extent := Vector2.ONE*(radius+EPS)
	for id in _candidate_ids(Rect2(point-extent,extent*2.0)):
		var u := sim.unit(id)
		if u != null and _closest(point,u.rect).distance_squared_to(point) <= (radius+EPS)*(radius+EPS):
			contacts[id] = true

func _boundary(start: Vector2, delta: Vector2, radius: float, precise: bool = false) -> Dictionary:
	var best: Dictionary = {}
	var width := float(sim.profile.field_width)
	var bottom := float(sim.profile.wall_top)-radius
	for face: Array in [[0,radius,Vector2.RIGHT],[0,width-radius,Vector2.LEFT],[1,radius,Vector2.DOWN],[1,bottom,Vector2.UP]]:
		var axis: int = face[0]
		if absf(delta[axis]) <= (0.0000001 if precise else EPS):
			continue
		var t := (float(face[1])-start[axis])/delta[axis]
		var candidate := _candidate(best,t,face[2],delta,precise)
		if candidate != best:
			best = candidate
			best["kind"] = "bottom" if face[2] == Vector2.UP else "wall"
	return best

## Enemy rectangles do not move during the player phase. Lazily build a
## read-only index for this phase; kills are filtered at query time.
func _candidate_ids(area: Rect2) -> Array:
	if sim.has_method("query_enemy_ids") and (_in_tick or gameplay_collision_enabled):
		return sim.call("query_enemy_ids",area)
	if not _in_tick:
		return sim.unit_ids()
	if not _query_ready:
		for id in sim.unit_ids():
			var u := sim.unit(id)
			var cells := Sim._grid_rect(u.rect)
			for y in range(cells.position.y,cells.end.y):
				for x in range(cells.position.x,cells.end.x):
					var key := Vector2i(x,y)
					if not _query_grid.has(key):
						_query_grid[key] = []
					_query_grid[key].append(id)
		_query_ready = true
	var cells := Sim._grid_rect(area.grow(EPS))
	var found: Dictionary = {}
	for y in range(cells.position.y,cells.end.y):
		for x in range(cells.position.x,cells.end.x):
			for id in _query_grid.get(Vector2i(x,y),[]):
				if sim.unit(id) != null:
					found[id] = true
	var ids := found.keys()
	ids.sort()
	return ids

# Pure collision query; stable ID order breaks enemy ties, and a wall
# wins an exact wall/enemy tie. Neither a hit nor FX is applied here.
func _first_contact(start: Vector2, delta: Vector2, radius: float, contacts: Dictionary) -> Dictionary:
	var precise := gameplay_collision_enabled
	var tolerance := _time_epsilon(delta,precise)
	var best := _boundary(start,delta,radius,precise)
	var broad := Rect2(start.min(start+delta),start.max(start+delta)-start.min(start+delta)).grow(radius+EPS)
	for id in _candidate_ids(broad):
		if contacts.has(id):
			continue
		var u := sim.unit(id)
		if u == null or not broad.intersects(u.rect,true):
			continue
		var c := sweep_rect(start,delta,radius,u.rect,precise)
		if not c.is_empty() and (best.is_empty() or float(c.t) < float(best.t)-tolerance):
			best = c
			best["kind"] = "enemy"
			best["id"] = id
	return best

func _bottom_reflects(point: Vector2, half_width: float) -> bool:
	return half_width > 0.0 and absf(point.x-float(sim.profile.field_width)*0.5) <= half_width

func _reflection_origin(point: Vector2, normal: Vector2, radius: float) -> Vector2:
	return _clamp_origin(point+normal*CONTACT_PUSH,radius) if gameplay_collision_enabled else point+normal*EPS

# Forecast only the first ball of the next basic volley, with the current
# enemy geometry and shield. All contacts are local, never gameplay state.
func aim_preview(request: Dictionary, half_width: float) -> Array[Dictionary]:
	var segments: Array[Dictionary] = []
	if not gameplay_collision_enabled or sim == null or sim.ended:
		return segments
	var count := int(request.count)
	var diameter := float(request.diameter)
	var radius := diameter*0.5
	var speed := float(request.speed)
	if count <= 0 or diameter <= 0 or speed <= 0 or count*diameter > float(sim.profile.field_width):
		return segments
	var start := _launch_origin(float(sim.profile.field_width)*0.5,count,diameter,0)
	var direction := _launch_velocity(start,speed).normalized()
	var remaining := minf(float(sim.profile.wall_top)*PREVIEW_LENGTH_SCALE, speed*ceili(float(request.lifetime)*60.0)*DT)
	var contacts: Dictionary = {}
	for reflections in range(PREVIEW_REFLECTIONS+1):
		if remaining <= EPS:
			break
		_release_contact_ids(contacts,start,radius)
		var delta := direction*remaining
		var hit := _first_contact(start,delta,radius,contacts)
		var end := start+delta*float(hit.get("t",1.0))
		var segment := {"from":start,"to":end,"reflections":reflections}
		if hit.get("kind","") == "enemy":
			segment["marker"] = end-Vector2(hit.normal)*radius
		segments.append(segment)
		if hit.is_empty() or reflections == PREVIEW_REFLECTIONS or (hit.kind == "bottom" and not _bottom_reflects(end,half_width)):
			break
		remaining -= start.distance_to(end)
		if hit.kind == "enemy":
			contacts[hit.id] = true
			_lock_overlapping_contacts(contacts,end,radius)
		direction = direction.bounce(hit.normal)
		start = _reflection_origin(end,hit.normal,radius)
	return segments

func _advance_one(ball: Dictionary, paths: Array[Dictionary]) -> bool:
	var remaining := 1.0
	var events := 0
	while remaining > 0.000001:
		_release_contacts(ball)
		var start: Vector2 = ball.position
		var delta: Vector2 = ball.velocity*DT*remaining
		var radius: float = ball.radius
		var best := _first_contact(start,delta,radius,ball.contacts)
		var best_id := int(best.get("id",-1))
		var fraction := float(best.get("t",1.0))
		var end := start+delta*fraction
		var t0 := 1.0-remaining
		var t1 := t0+remaining*fraction
		paths.append({"from":start,"to":end,"radius":radius,"t0":t0,"t1":t1})
		ball.position = end
		remaining *= 1.0-fraction
		if best.is_empty():
			return true
		events += 1
		if events > 64:
			sim.abort("player collision solver did not converge")
			return false
		var normal: Vector2 = best.normal
		if best_id >= 0:
			ball.contacts[best_id] = true
			if gameplay_collision_enabled and int(ball.pierce) == 0:
				_lock_overlapping_contacts(ball.contacts,end,radius)
			var frontal: bool = normal.y > 0.0 and ball.velocity.y < 0.0
			var accepted := sim.hit(best_id,ball.damage,ball.element,frontal,"",{"position":end-normal*radius,"velocity":ball.velocity,"skill":ball.skill})
			_on_hit(ball,best_id,accepted)
			_on_collision(ball,end)
			if int(ball.pierce) > 0:
				ball.pierce -= 1
				ball.position += ball.velocity.normalized()*EPS
				if gameplay_collision_enabled and events >= MAX_GAMEPLAY_EVENTS:
					return not sim.ended
				continue
		elif best.kind == "bottom":
			if not _bottom_reflects(end,shield_half_width):
				sim.fx_event("expire",{"position":end,"velocity":ball.velocity,"element":ball.element,"radius":radius})
				return false
			_on_collision(ball,end)
		else:
			_on_collision(ball,end)
		var velocity: Vector2 = ball.velocity
		ball.velocity = velocity.bounce(normal)
		sim.fx_event("bounce",{"position":end-normal*radius,"velocity":ball.velocity,"element":ball.element,"radius":radius})
		ball.position = _reflection_origin(end,normal,radius)
		if sim.ended:
			return false
		# Keep the ball and its speed if a pathological cluster consumes the
		# iteration budget; discard only this tick's unresolved time.
		if gameplay_collision_enabled and events >= MAX_GAMEPLAY_EVENTS:
			return true
	return true

func _area_damage(point: Vector2, radius: float, amount: float, element: String) -> void:
	for id in _candidate_ids(Rect2(point-Vector2.ONE*radius,Vector2.ONE*radius*2.0)):
		var u := sim.unit(id)
		if u != null and _closest(point,u.rect).distance_squared_to(point) <= radius*radius:
			sim.hit(id,amount,element,false)

func _burn(id: int, amount: float, duration: float, interval: float) -> void:
	if sim.unit(id) == null:
		return
	var ticks := ceili(interval*60.0)
	var prior: Dictionary = burns.get(id,{})
	burns[id] = {"damage":amount,"period":ticks,"next":int(prior.get("next",sim.now_tick+ticks)),"end":maxi(int(prior.get("end",0)),sim.now_tick+ceili(duration*60.0))}

func _on_hit(ball: Dictionary, id: int, accepted: bool = true) -> void:
	var effect: Dictionary = ball.effect
	match ball.skill:
		"knock":
			var incoming: Vector2 = ball.velocity
			if accepted and incoming.is_finite() and not incoming.is_zero_approx():
				sim.knockback(id,incoming.normalized(),float(effect.distance))
		"ice":
			sim.slow(id,effect.slow,ceili(float(effect.duration)*60.0))
		"fire","fire_child":
			_burn(id,float(ball.damage)*float(effect.effective_tick_scale),effect.duration,effect.tick)

func _radial(ball: Dictionary, point: Vector2, count: int, radius: float, scale: float, life: float, pierce: int, skill: String, effect: Dictionary, generation: int) -> void:
	var speed: float = ball.velocity.length()
	for i in range(count):
		var direction := Vector2.UP.rotated(TAU*float(i)/float(count))
		var origin := _clamp_origin(point+direction*(radius+EPS),radius)
		_add(origin,direction*speed,radius,float(ball.damage)*scale,life,pierce,skill,effect,generation,str(ball.source),"child")

func _clamp_origin(point: Vector2, radius: float) -> Vector2:
	return Vector2(clampf(point.x,radius,float(sim.profile.field_width)-radius),clampf(point.y,radius,float(sim.profile.wall_top)-radius))

func _on_collision(ball: Dictionary, point: Vector2) -> void:
	var e: Dictionary = ball.effect
	match ball.skill:
		"frag":
			_radial(ball,point,e.fragment_count,float(e.diameter)*0.5,e.damage_scale,e.lifetime,e.pierce,"",{},0)
		"firefrag":
			_radial(ball,point,e.fragment_count,float(e.diameter)*0.5,e.damage_scale,e.lifetime,0,"fire_child",{"duration":e.burn_duration,"tick":e.burn_tick,"effective_tick_scale":e.effective_tick_scale},0)
		"split":
			if not ball.split and int(ball.generation) < int(e.maximum_generation):
				ball.split = true
				var life := minf(float(ball.expires-sim.now_tick)/60.0,float(e.lifetime_cap))
				if life > 0:
					_radial(ball,point,e.child_count,ball.radius,e.damage_scale,life,0,"split",e,int(ball.generation)+1)
		"bomb":
			sim.fx_event("burst",{"position":point,"radius":e.radius,"element":"physical"})
			_area_damage(point,e.radius,float(ball.damage)*float(e.damage_scale),"physical")
		"field","frost":
			sim.fx_event("burst",{"position":point,"radius":e.radius,"element":"fire" if ball.skill=="field" else "ice"})
			fields.append({"position":point,"kind":ball.skill,"radius":e.radius,"end":sim.now_tick+ceili(float(e.duration)*60.0),"next":sim.now_tick+ceili(float(e.tick)*60.0),"period":ceili(float(e.tick)*60.0),"damage":float(ball.damage)*float(e.get("effective_tick_scale",0.0)),"slow":e.get("slow",0.0),"refresh":ceili(float(e.get("refresh_duration",0.0))*60.0)})
		"icicle":
			var radius := float(e.diameter)*0.5
			for i in range(int(e.icicle_count)):
				var offset := (i-(int(e.icicle_count)-1)*0.5)*float(e.diameter)
				var origin := _clamp_origin(point+Vector2(offset,-float(ball.radius)-radius-1.0),radius)
				_add(origin,Vector2.DOWN*float(e.speed),radius,float(ball.damage)*float(e.damage_scale),e.lifetime,e.pierce,"icicle_child",{},0,str(ball.source),"child")

func _periodic() -> void:
	var now := sim.now_tick
	for id in burns.keys():
		var b: Dictionary = burns[id]
		if sim.unit(id) == null or now >= int(b.end):
			burns.erase(id)
		elif now >= int(b.next):
			b.next += int(b.period)
			sim.hit(id,b.damage,"fire",false)
			if sim.unit(id) == null:
				burns.erase(id)
	var active: Array[Dictionary] = []
	for f in fields:
		if now >= int(f.end):
			continue
		if now >= int(f.next):
			f.next += int(f.period)
			sim.fx_event("burst",{"position":f.position,"radius":f.radius,"element":"fire" if f.kind=="field" else "ice"})
			if f.kind == "field":
				_area_damage(f.position,f.radius,f.damage,"fire")
			else:
				var radius := float(f.radius)
				var center: Vector2 = f.position
				for id in _candidate_ids(Rect2(center-Vector2.ONE*radius,Vector2.ONE*radius*2.0)):
					var u := sim.unit(id)
					if _closest(f.position,u.rect).distance_squared_to(f.position) <= float(f.radius)*float(f.radius):
						sim.slow(id,f.slow,f.refresh)
		active.append(f)
	fields = active

func apply_frontstop() -> void:
	if sim.now_tick >= freeze_until:
		_frozen.clear()
		return
	for id in sim.unit_ids():
		if not _frozen.has(id):
			sim.stop(id,freeze_until-sim.now_tick)
			_frozen[id] = true

## Called by Sim after movement and before enemy attacks, on the same tick.
func tick() -> Array[Dictionary]:
	var paths: Array[Dictionary] = []
	_in_tick = true
	_query_ready = false
	_query_grid.clear()
	_periodic()
	if sim.fx_sink.is_valid():
		for b in _queued:
			sim.fx_event("launch",{"position":b.position,"velocity":b.velocity,"element":b.element,"radius":b.radius})
	balls.append_array(_queued)
	_queued.clear()
	var next: Array[Dictionary] = []
	for b in balls:
		if sim.ended:
			break
		if sim.now_tick >= int(b.expires):
			sim.fx_event("expire",{"position":b.position,"velocity":b.velocity,"element":b.element,"radius":b.radius})
			continue
		if b.skill == "chainbomb" and sim.now_tick >= int(b.next_pulse):
			b.next_pulse += ceili(float(b.effect.interval)*60.0)
			sim.fx_event("burst",{"position":b.position,"radius":b.effect.radius,"element":"physical"})
			_area_damage(b.position,b.effect.radius,float(b.damage)*float(b.effect.damage_scale),"physical")
		if _advance_one(b,paths):
			next.append(b)
	balls = next
	_in_tick = false
	_query_grid.clear()
	_query_ready = false
	return paths

func snapshot() -> Dictionary:
	return {"balls":balls.duplicate(true),"fields":fields.duplicate(true),"aim":aim,"shield_half_width":shield_half_width,"burns":burns.duplicate(true),"freeze_until":freeze_until}

func clear_target_marks() -> void:
	burns.clear()
	_frozen.clear()
	_query_grid.clear()
	_query_ready = false
	for ball in balls:
		ball.contacts.clear()
