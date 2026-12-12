extends Control
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
var model: Model
var positions: Dictionary = {}
var shown: Dictionary = {}
var frame_clearance: float = 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

var frames: Dictionary = {}

func visible_connections() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if model == null:
		return result
	for id in shown:
		var n: Dictionary = model.definition(id)
		for parent in n.req:
			if shown.has(parent):
				result.append({"parent": parent, "child": id, "kind": "AND"})
		for owner in n.owners:
			if shown.has(owner):
				result.append({"parent": owner, "child": id, "kind": "OR"})
	return result

func _priority(parent: String, child: String) -> int:
	if model.rank(parent) > 0:
		if model.state(child) == "owned":
			return 2
		if model.state(child) == "available":
			return 1
	return 0

func render_paths() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for edge in visible_connections():
		var parent: String = edge.parent
		var child: String = edge.child
		var a: Vector2 = positions[parent]
		var b: Vector2 = positions[child]
		if (parent == "burn" and child == "field") or (parent == "field" and child == "burn"):
			var offset: Vector2 = (b - a).normalized().orthogonal() * 5.0
			a += offset
			b += offset
		var first: Rect2 = frames.get(parent, Rect2(positions[parent] - Vector2.ONE * T.SLOT / 2.0, Vector2.ONE * T.SLOT))
		var last: Rect2 = frames.get(child, Rect2(positions[child] - Vector2.ONE * T.SLOT / 2.0, Vector2.ONE * T.SLOT))
		var start: Vector2 = a.lerp(b, segment_rect_interval(a, b, first).y)
		var finish: Vector2 = a.lerp(b, segment_rect_interval(a, b, last).x)
		result.append({"parent": parent, "child": child, "kind": edge.kind, "points": PackedVector2Array([start, finish]), "priority": _priority(parent, child)})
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
		var color: Color = colors[int(path.priority)]
		if path.kind == "OR":
			var delta: Vector2 = points[1] - points[0]
			var length: float = delta.length()
			var direction: Vector2 = delta.normalized()
			# Fit the dash pattern to both frame boundaries.
			var dash_count: int = maxi(2, roundi((length + 6.0) / 14.0))
			var dash_length: float = minf(8.0, length / (1.5 * dash_count))
			var step: float = (length - dash_length) / (dash_count - 1)
			for i in range(dash_count):
				var start: Vector2 = points[0] + direction * (step * i)
				var finish: Vector2 = points[1] if i == dash_count - 1 else start + direction * dash_length
				draw_line(start, finish, color, T.EDGE_WIDTH, true)
		else:
			draw_line(points[0], points[1], color, T.EDGE_WIDTH, true)
