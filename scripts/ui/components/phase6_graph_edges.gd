extends Control
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const Map = preload("res://assets/ui/data/skill_map.gd")
var model: Model
var positions: Dictionary = {}
var shown: Dictionary = {}
var frame_clearance: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func visible_connections() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if model == null:
		return result
	for id in shown:
		var n: Dictionary = model.definition(id)
		for parent in n.req:
			if shown.has(parent):
				result.append({"parent": parent, "child": id})
	return result

func _priority(parent: String, child: String) -> int:
	var n: Dictionary = model.definition(child)
	var connected: bool = model.rank(parent) >= int(n.reqLevels[parent])
	var state: String = model.state(child)
	if connected and state == "owned":
		return 2
	if connected and state == "available":
		return 1
	return 0

## Only the five designated junction segments are coalesced. Logical
## relationships and their state tests still come from the actual model.
func render_paths() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var shared: Dictionary = {}
	for edge in visible_connections():
		var parent: String = edge.parent
		var child: String = edge.child
		var priority: int = _priority(parent, child)
		var points := PackedVector2Array([positions[parent]])
		var origin: Vector2 = positions.attack
		for bend in Map.BENDS.get(parent + ":" + child, []):
			points.append(origin + (bend as Vector2))
		points.append(positions[child])
		if not Map.is_shared_path(parent, child):
			result.append({"parent": parent, "child": child, "points": points, "priority": priority})
			continue
		for i in range(points.size() - 1):
			var a: Vector2 = points[i]
			var b: Vector2 = points[i + 1]
			var forward: bool = a.x < b.x or (a.x == b.x and a.y <= b.y)
			var key: String = str(a if forward else b) + ":" + str(b if forward else a)
			if shared.has(key):
				shared[key]["priority"] = maxi(int(shared[key]["priority"]), priority)
			else:
				shared[key] = {"parent": parent if i == 0 else "", "child": child if i == points.size() - 2 else "", "points": PackedVector2Array([a, b]), "priority": priority}
	for path in shared.values():
		result.append(path)
	return result

## Parametric interval inside a rectangle. An inverted interval means no hit.
static func segment_rect_interval(a: Vector2, b: Vector2, rect: Rect2) -> Vector2:
	var interval := Vector2(0.0, 1.0)
	var direction: Vector2 = b - a
	for axis in range(2):
		if is_zero_approx(direction[axis]):
			if a[axis] < rect.position[axis] or a[axis] > rect.end[axis]:
				return Vector2(1.0, 0.0)
		else:
			var first: float = (rect.position[axis] - a[axis]) / direction[axis]
			var last: float = (rect.end[axis] - a[axis]) / direction[axis]
			interval.x = maxf(interval.x, minf(first, last))
			interval.y = minf(interval.y, maxf(first, last))
			if interval.x > interval.y:
				return Vector2(1.0, 0.0)
	return interval

func _draw() -> void:
	var colors: Array[Color] = [T.EDGE_LOCKED, T.EDGE_READY, T.EDGE_OWNED]
	for path in render_paths():
		var points: PackedVector2Array = path.points
		if points.size() >= 2:
			# Preserve the logical stroke width; antialias subpixel strokes so
			# axial segments do not vanish at fractional camera/window scales.
			draw_polyline(points, colors[int(path.priority)], T.EDGE_WIDTH, true)
