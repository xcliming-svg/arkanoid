extends Control
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const Map = preload("res://assets/ui/data/skill_map.gd")
var model: Model
var positions: Dictionary = {}
var shown: Dictionary = {}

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

func _draw() -> void:
	for edge in visible_connections():
		var id: String = edge.child
		var parent: String = edge.parent
		var n: Dictionary = model.definition(id)
		var connected: bool = model.rank(parent) >= int(n.reqLevels[parent])
		var state: String = model.state(id)
		var color: Color = T.EDGE_LOCKED
		if connected and state == "owned":
			color = T.EDGE_OWNED
		elif connected and state == "available":
			color = T.EDGE_READY
		var points := PackedVector2Array([positions[parent]])
		var origin: Vector2 = positions.attack
		for bend in Map.BENDS.get(parent + ":" + id, []):
			points.append(origin + (bend as Vector2))
		points.append(positions[id])
		draw_polyline(points, color, T.EDGE_WIDTH)
