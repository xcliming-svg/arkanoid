extends Control
## Geometry-only UI staging surface; no physics, sprites or world simulation.
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
# Original default roof option 5 uses a 6px shaft half-width; geometry only.
const SHAFT_HALF := 6.0
const CAP_HEIGHT := 24.0
var wall_top: float = 480.0
var wall_bottom: float = 569.0
var tower_centers: PackedFloat32Array = PackedFloat32Array([32, 288, 736, 992])
var enabled: bool = true

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func present(top: float, bottom: float, centers: PackedFloat32Array, visible_preview: bool) -> void:
	wall_top = top
	wall_bottom = bottom
	tower_centers = centers
	enabled = visible_preview
	queue_redraw()

func _draw() -> void:
	if not enabled or wall_bottom <= wall_top:
		return
	var stone: Color = T.SURFACE.darkened(0.24)
	var mortar: Color = T.WORLD.darkened(0.22)
	var edge: Color = T.FRAME.darkened(0.35)
	var cap_bottom: float = minf(wall_bottom, wall_top + CAP_HEIGHT)
	draw_rect(Rect2(0, wall_top, size.x, wall_bottom - wall_top), stone)
	for y in range(int(cap_bottom), int(wall_bottom), 8):
		draw_line(Vector2(0, y), Vector2(size.x, y), mortar)
		var offset: int = 16 if (int((y - cap_bottom) / 8.0) % 2) == 0 else 0
		for x in range(offset, int(size.x), 32):
			draw_line(Vector2(x, y), Vector2(x, minf(y + 8, wall_bottom)), mortar)
	draw_rect(Rect2(0, wall_top, size.x, cap_bottom - wall_top), T.SURFACE)
	draw_line(Vector2(0, wall_top), Vector2(size.x, wall_top), edge, 2.0)
	draw_line(Vector2(0, cap_bottom - 1), Vector2(size.x, cap_bottom - 1), mortar, 2.0)
	for center in tower_centers:
		var left: float = maxf(0, center - SHAFT_HALF)
		var right: float = minf(size.x, center + SHAFT_HALF)
		var top: float = maxf(0, wall_top - 32)
		draw_rect(Rect2(left, top, right - left, wall_bottom - top), T.SURFACE)
		draw_rect(Rect2(left, top, right - left, wall_bottom - top), edge, false, 2.0)
		for y in range(int(top + 8), int(wall_bottom), 8):
			draw_line(Vector2(left + 2, y), Vector2(right - 2, y), mortar)
		var roof_left: float = maxf(0.0, center - 16.0)
		var roof_right: float = minf(size.x, center + 16.0)
		for y in range(4):
			var inset: float = y * 4.0
			draw_rect(Rect2(roof_left + inset, top - (y + 1) * 4.0, maxf(0, roof_right - roof_left - inset * 2.0), 4.0), T.SURFACE.lightened(0.12))
		draw_line(Vector2(roof_left, top - 1), Vector2(roof_right, top - 1), edge, 2.0)
