extends Control
## Original, semantic pixel pictograms; independent from third-party icon packs.
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
var kind: String = ""
var coin: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(T.ICON_CELL, T.ICON_CELL)

func _draw() -> void:
	var origin := Vector2(1, floorf((size.y - 10.0) / 2.0))
	match kind:
		"coin":
			if coin != null:
				draw_texture(coin, ((size - coin.get_size()) / 2.0).floor())
		"kills":
			draw_rect(Rect2(origin + Vector2(1, 0), Vector2(8, 7)), T.TEXT)
			draw_rect(Rect2(origin + Vector2(3, 7), Vector2(4, 3)), T.TEXT)
			for x in [2, 6]:
				draw_rect(Rect2(origin + Vector2(x, 3), Vector2(2, 2)), T.WORLD)
		"time":
			for y in [0, 9]:
				draw_rect(Rect2(origin + Vector2(1, y), Vector2(8, 1)), T.TEXT)
			draw_line(origin + Vector2(2, 1), origin + Vector2(8, 8), T.TEXT)
			draw_line(origin + Vector2(8, 1), origin + Vector2(2, 8), T.TEXT)
