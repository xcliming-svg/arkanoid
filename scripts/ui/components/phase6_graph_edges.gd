extends Control
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
var model: Model
var positions: Dictionary = {}
var shown: Dictionary = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _draw() -> void:
	if model == null:
		return
	for id in shown:
		if id == "root":
			continue
		var n: Dictionary = model.definition(id)
		var parents: Array = n.req if not n.req.is_empty() else ["root"]
		for parent in parents:
			if not shown.has(parent):
				continue
			var connected: bool = parent == "root" or model.rank(parent) >= int(n.reqLevels.get(parent, 1))
			var state: String = model.state(id)
			var color: Color = T.EDGE_LOCKED
			if connected and state == "owned":
				color = T.EDGE_OWNED
			elif connected and state == "available":
				color = T.EDGE_READY
			draw_line(positions[parent], positions[id], color, T.EDGE_WIDTH)
