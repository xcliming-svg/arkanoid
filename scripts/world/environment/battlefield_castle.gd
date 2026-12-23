class_name BattlefieldCastle
extends Sprite2D

const PixelArt = preload("res://scripts/world/environment/pixel_siege_art.gd")
const ROOFS: Array[int] = [5, 2, 8, 3, 6]
var _cache: Dictionary = {}
var composition_count: int = 0

func compose(layout: BattlefieldDefinition, roof: int) -> ImageTexture:
	if not roof in ROOFS or layout == null or not layout.is_valid():
		return null
	var key := "%s:%d" % [layout.id, roof]
	if _cache.has(key):
		return _cache[key] as ImageTexture
	# Original architecture, drawn on one pixel grid. Keep the exact world
	# bounds, transparent silhouette, placement and cache contract.
	var surface := PixelArt.castle(layout,roof)
	var result := ImageTexture.create_from_image(surface)
	_cache[key] = result
	composition_count += 1
	return result
