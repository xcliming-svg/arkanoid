extends Control
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
var _hp: float = 100.0
var _maximum: float = 100.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size.y = T.HP_HEIGHT

func present(current: float, maximum: float) -> void:
	if not is_finite(current) or not is_finite(maximum) or maximum <= 0.0 or current < 0.0 or current > maximum:
		return
	_hp = current
	_maximum = maximum
	queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		queue_redraw()

func _draw() -> void:
	var track := Rect2(0, 0, size.x, size.y)
	draw_rect(track, T.FRAME)
	var inner: Rect2 = track.grow(-T.HP_BORDER)
	if inner.size.x <= 0.0:
		return
	draw_rect(inner, T.WORLD)
	var ratio: float = _hp / _maximum
	if ratio > 0.0:
		var filled := Rect2(inner.position,Vector2(minf(inner.size.x,maxf(1.0,floorf(inner.size.x*ratio))),inner.size.y))
		draw_rect(filled,Color("#9d3847"))
		draw_rect(Rect2(filled.position,Vector2(filled.size.x,minf(1.0,filled.size.y))),Color("#f5a09a"))
		if filled.size.y > 2.0:
			draw_rect(Rect2(filled.position+Vector2(0,1),Vector2(filled.size.x,filled.size.y-2.0)),T.DANGER)
	# Ten quiet tick marks keep the wall HP strip readable on every map.
	for i in range(1,10):
		var x := roundf(inner.position.x+inner.size.x*float(i)/10.0)
		draw_rect(Rect2(x,inner.position.y,1.0,inner.size.y),Color("#231f2d",0.6))
	var caption: String = "HP %s / %s" % [String.num(_hp, 1), String.num(_maximum, 1)]
	if ratio <= 0.25:
		caption += "  !"
	var font := get_theme_default_font()
	var pos := Vector2(T.GAP,-T.TIGHT)
	draw_string_outline(font,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,get_theme_default_font_size(),2,Color("#191e2c"))
	draw_string(font,pos,caption,HORIZONTAL_ALIGNMENT_LEFT,-1,get_theme_default_font_size(),T.TEXT)
