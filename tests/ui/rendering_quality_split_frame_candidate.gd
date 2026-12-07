extends StyleBox
## QA-only candidate: preserve original texture, margins and rings; no stretch-sampling of solid center.
@export var original: StyleBoxTexture
@export var outline: StyleBoxTexture
@export var center_color: Color
@export var full_background: bool = false

static func from_texture(source: StyleBoxTexture, full_fill: bool = false) -> StyleBox:
	if source == null or source.texture == null or not source.draw_center:
		return source
	var image: Image = source.texture.get_image()
	if image == null or image.is_empty():
		return source
	var l: int = roundi(source.get_texture_margin(SIDE_LEFT))
	var t: int = roundi(source.get_texture_margin(SIDE_TOP))
	var r: int = roundi(source.get_texture_margin(SIDE_RIGHT))
	var b: int = roundi(source.get_texture_margin(SIDE_BOTTOM))
	if l >= image.get_width() - r or t >= image.get_height() - b:
		return source
	var color: Color = image.get_pixel(l,t)
	if color.a != 1.0:
		return source
	for y in range(t,image.get_height()-b):
		for x in range(l,image.get_width()-r):
			if image.get_pixel(x,y) != color:
				return source
	var result := new()
	result.original = source
	result.outline = source.duplicate() as StyleBoxTexture
	result.outline.draw_center = false
	result.center_color = color * source.modulate_color
	result.full_background = full_fill
	for side in [SIDE_LEFT,SIDE_TOP,SIDE_RIGHT,SIDE_BOTTOM]:
		result.set_content_margin(side,source.get_margin(side))
	return result

func _get_minimum_size() -> Vector2:
	return original.get_minimum_size() if original != null else Vector2.ZERO

func _draw(to_canvas_item: RID, rect: Rect2) -> void:
	if original == null or outline == null:
		return
	var l: float = original.get_texture_margin(SIDE_LEFT)
	var t: float = original.get_texture_margin(SIDE_TOP)
	var r: float = original.get_texture_margin(SIDE_RIGHT)
	var b: float = original.get_texture_margin(SIDE_BOTTOM)
	if rect.size.x <= l+r or rect.size.y <= t+b:
		original.draw(to_canvas_item,rect)
		return
	if full_background:
		# Procedural frame is completely opaque. This is the verified E05 draw order.
		RenderingServer.canvas_item_add_rect(to_canvas_item,rect,center_color)
		outline.draw(to_canvas_item,rect)
	else:
		# Imported frame may have transparent corners: fill only the original center.
		outline.draw(to_canvas_item,rect)
		RenderingServer.canvas_item_add_rect(to_canvas_item,Rect2(rect.position+Vector2(l,t),rect.size-Vector2(l+r,t+b)),center_color)
