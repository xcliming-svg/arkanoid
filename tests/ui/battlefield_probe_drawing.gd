extends Node2D
## Test-only world geometry, using the actual camera and definition.
var definition: BattlefieldDefinition

func _draw() -> void:
	if definition == null:
		return
	var d := definition
	draw_rect(d.wall_rect(), Color("#324d65"))
	draw_rect(d.cap_rect(), Color("#617e96"))
	draw_rect(d.bottom_band_rect(), Color("#b46743"))
	# Keep the diagnostic strokes visible even at winter zoom and 853x480.
	# Geometry is unchanged; stroke width is strictly test-only presentation.
	var field := get_parent() as Battlefield
	var grid_width: float = 2.0 / minf(field.projection_zoom.x, field.projection_zoom.y)
	for x in range(0,d.world_size.x,32):
		draw_rect(Rect2(x,0,grid_width,d.wall_top),Color("#405364"))
	for y in range(0,d.wall_top,32):
		draw_rect(Rect2(0,y,d.world_size.x,grid_width),Color("#405364"))
	draw_rect(d.field_rect().grow(-1), Color("#e6e4da"),false,2)
	draw_rect(d.front_field_rect().grow(-1),Color("#a2cf88"),false,2)
	draw_rect(d.castle_rect().grow(-1),Color("#e8bd63"),false,2)
	for x in d.tower_centers():
		draw_line(Vector2(x,d.wall_top-36),Vector2(x,d.wall_bottom),Color("#ea8585"),2)
