class_name BattlefieldGround
extends Node2D

const CELL := 32
var art: BattlefieldArtwork
var texture: ImageTexture
var show_stones := true:
	set(value):
		if show_stones != value:
			show_stones = value
			queue_redraw()

func apply(next: BattlefieldArtwork, next_texture: ImageTexture, stones: bool) -> void:
	if art != next or texture != next_texture:
		art = next
		texture = next_texture
		queue_redraw()
	show_stones = stones

func _draw() -> void:
	if texture == null:
		return
	draw_texture_rect_region(texture, Rect2(art.field), Rect2(art.field))
	if show_stones:
		for i: int in range(0, art.sites.size(), 2):
			var target := Rect2(art.sites[i], art.sites[i + 1], CELL, CELL)
			var source := Rect2(i * CELL / 2, art.field.end.y, CELL, CELL)
			draw_texture_rect_region(texture, target, source)
