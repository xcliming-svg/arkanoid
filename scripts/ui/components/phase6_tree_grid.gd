extends Control
const T = preload("res://assets/ui/generated/phase6_tokens.gd")

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), T.WORLD)
	var ink := Color(T.TEXT, T.GRID_ALPHA)
	for x in range(0, int(size.x), T.GRID):
		draw_line(Vector2(x, 0), Vector2(x, size.y), ink)
	for y in range(0, int(size.y), T.GRID):
		draw_line(Vector2(0, y), Vector2(size.x, y), ink)
