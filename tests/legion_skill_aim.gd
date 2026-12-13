extends RefCounted
## Test-only manual-input policy. Current positions and actual swept first
## contacts, no future spawn knowledge, no runtime damage/aim override.
const Sweep = preload("res://scripts/legion/collision_math.gd")
const Unit = preload("res://scripts/legion/enemy_state.gd")

static func _weight(runtime: Object, u: Unit, element: String) -> float:
	var threat := u.attack_damage / maxf(0.1,u.attack_period)
	var distance := maxf(0.0,runtime.enemies.max_y(u)-u.position.y)
	var pressure := 1.0+3.0/(1.0+distance/64.0)
	var resistance := 0.7 if u.data.resistance==element else 1.0
	return (1.0+threat)*pressure*resistance*(1.0-u.reduction)

static func choose(runtime: Object, request: Dictionary, fallback: Vector2) -> Vector2:
	var id := String(request.id)
	var element: String = runtime._element(id)
	var radius := float(request.diameter)*0.5
	var origin: Vector2 = runtime._origin(radius,String(request.source))
	var best := -INF
	var result := fallback
	var candidates: Array[Vector2] = [fallback]
	for i: int in range(-6,7):
		var direction := Vector2.UP.rotated(float(i)*PI/15.0)
		var reach := origin.y/maxf(0.01,-direction.y)
		if direction.x>0.0:
			reach=minf(reach,(float(runtime.field.world_size.x)-0.01-origin.x)/direction.x)
		elif direction.x<0.0:
			reach=minf(reach,(0.01-origin.x)/direction.x)
		candidates.append((origin+direction*reach).clamp(Vector2(0.01,0.01),Vector2(float(runtime.field.world_size.x)-0.01,origin.y-32.0)))
	for point: Vector2 in candidates:
		var dir := point-origin
		dir.y=minf(dir.y,-32.0)
		dir=dir.normalized()
		var length := (origin.y-radius)/maxf(0.01,-dir.y)
		if dir.x>0.0:
			length=minf(length,(float(runtime.field.world_size.x)-radius-origin.x)/dir.x)
		elif dir.x<0.0:
			length=minf(length,(radius-origin.x)/dir.x)
		var motion := dir*length
		var search := Rect2(origin.min(origin+motion),motion.abs()).grow(radius+0.01)
		var hits: Array[Dictionary] = []
		for uid: int in runtime.enemies.grid.query(search):
			var u: Unit = runtime.enemies.units[uid]
			if u.position.y+u.bottom()<=0.0:
				continue
			var hit := Sweep.sweep(origin,motion,u.body(),radius)
			if u.shield>0.0:
				var shield := Sweep.sweep(origin,motion,u.front_shield(),radius)
				if float(shield.t)<float(hit.t) and shield.normal.y>0.5:
					hit=shield
			if float(hit.t)<INF:
				hits.append({"t":hit.t,"uid":uid})
		if hits.is_empty():
			continue
		hits.sort_custom(func(a: Dictionary,b: Dictionary)->bool: return a.t<b.t or (a.t==b.t and a.uid<b.uid))
		var score := 0.0
		for k: int in range(mini(hits.size(),int(request.pierce)+1)):
			var u: Unit = runtime.enemies.units[int(hits[k].uid)]
			score+=_weight(runtime,u,element)*float(request.damage)/(1.0+float(hits[k].t)*length/float(request.speed))
		if id in ["bomb","field","frost"]:
			var effect: Dictionary = request.effect
			var center := origin+motion*float(hits[0].t)
			var reach := float(effect.radius)
			for uid: int in runtime.enemies.grid.query(Rect2(center-Vector2.ONE*reach,Vector2.ONE*reach*2.0)):
				var u: Unit = runtime.enemies.units[uid]
				if u.position.y+u.bottom()<=0.0:
					continue
				if center.clamp(u.body().position,u.body().end).distance_squared_to(center)<=reach*reach:
					score+=_weight(runtime,u,element)*float(request.damage)*float(effect.get("damage_scale",0.5))
		if score>best:
			best=score
			result=point
	return result
