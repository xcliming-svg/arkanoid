extends RefCounted
## Sweep moving circle against axis-aligned rectangle. Hit time is normalized [0, 1].
static func circle_overlaps_rect(center: Vector2, radius: float, rect: Rect2) -> bool:
	return rect.has_area() and center.distance_squared_to(center.clamp(rect.position,rect.end)) <= radius*radius

static func circle_time(start: Vector2, movement: Vector2, center: Vector2, radius: float) -> float:
	var offset := start - center
	var c := offset.length_squared() - radius * radius
	if c <= 0.0:
		return 0.0
	var a := movement.length_squared()
	if a <= 0.0000001:
		return INF
	var b := offset.dot(movement)
	var d := b * b - a * c
	if d < 0.0:
		return INF
	var t := (-b - sqrt(d)) / a
	return t if t >= 0.0 and t <= 1.0 else INF

static func sweep(start: Vector2, movement: Vector2, rect: Rect2, radius: float) -> Dictionary:
	var nearest := start.clamp(rect.position, rect.end)
	var separation := start - nearest
	if separation.length_squared() <= radius * radius:
		var normal := separation.normalized()
		if normal.is_zero_approx():
			normal = -movement.normalized()
		if movement.dot(normal) < 0.0:
			return {"t": 0.0, "normal": normal}
	var best := INF
	var normal := Vector2.ZERO
	for axis: int in [0, 1]:
		if absf(movement[axis]) <= 0.0000001:
			continue
		var side := -1.0 if movement[axis] > 0.0 else 1.0
		var edge := rect.position[axis] if side < 0.0 else rect.end[axis]
		var t := (edge + side * radius - start[axis]) / movement[axis]
		var other := 1 - axis
		var cross := start[other] + movement[other] * t
		if t >= 0.0 and t <= 1.0 and t < best and cross >= rect.position[other] and cross <= rect.end[other]:
			best = t
			normal = Vector2.ZERO
			normal[axis] = side
	for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), Vector2(rect.position.x, rect.end.y), rect.end]:
		var t := circle_time(start, movement, corner, radius)
		if t < best:
			var n := (start + movement * t - corner).normalized()
			if movement.dot(n) < 0.0:
				best = t
				normal = n
	return {"t": best, "normal": normal}
