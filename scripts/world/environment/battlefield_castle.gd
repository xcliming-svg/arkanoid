class_name BattlefieldCastle
extends Sprite2D

const ROOFS: Array[int] = [5, 2, 8, 3, 6]
var _parts: Dictionary[String, Image]
var _surface: Image
var _origin_y: int
var _cache: Dictionary = {}
var composition_count: int = 0

func prepare(art: BattlefieldArtwork) -> bool:
	if art == null or not art.valid_castle():
		return false
	if not _parts.is_empty():
		return true
	var atlas := art.decode()
	if atlas == null:
		return false
	var parts: Dictionary[String, Image] = {}
	for key: String in art.regions:
		var region: Rect2i = art.regions[key]
		if not region.has_area() or not Rect2i(Vector2i.ZERO, atlas.get_size()).encloses(region):
			return false
		parts[key] = atlas.get_region(region)
	for key: String in ["wideStone", "wallCapCrop", "nativeHead5", "nativeHead6", "narrowLeft3",
			"narrowRight3", "nativeCenter6", "wideLeft10", "wideRight10", "windowEnd5",
			"windowEnd6", "roundBody3", "roundWindow", "roof2", "roof3", "roof8", "smallFlag", "statue"]:
		if not parts.has(key):
			return false
	_parts = parts
	return true

func compose(layout: BattlefieldDefinition, roof: int) -> ImageTexture:
	if not roof in ROOFS or layout == null or _parts.is_empty():
		return null
	var key := "%s:%d" % [layout.cache_key(), roof]
	if _cache.has(key):
		return _cache[key] as ImageTexture
	var top := layout.wall_top
	var bottom := layout.wall_bottom
	# Highest possible ink is the 14-pixel flag on the 25-pixel conical roof.
	_origin_y = top + 1 - _parts["roof3"].get_height() - 12
	var width := layout.world_size.x
	_surface = Image.create_empty(width, bottom - _origin_y, false, Image.FORMAT_RGBA8)
	for x: int in range(0, width, BattlefieldGround.CELL):
		for y: int in range(top + 22, bottom, 8):
			_stamp("wideStone", x, y)
		_stamp("wallCapCrop", x, top)
	# Original stonework is still composed from the approved atlas. Cloth
	# and metal details are small additive decorations positioned on the wall.
	var decor_scale := maxi(1,roundi(float(width)/1024.0))
	for fraction: float in [0.12,0.315,0.685,0.88]:
		_standard(roundi(width*fraction),top+23,decor_scale)
	for center: int in layout.tower_centers():
		_tower(center, top, bottom, roof)
	var result := ImageTexture.create_from_image(_surface)
	_surface = null
	_cache[key] = result
	composition_count += 1
	return result

func _stamp(key: String, x: int, world_y: int) -> void:
	var part := _parts[key]
	var at := Vector2i(x, world_y - _origin_y)
	var clipped := Rect2i(at, part.get_size()).intersection(Rect2i(Vector2i.ZERO, _surface.get_size()))
	if clipped.has_area():
		_surface.blend_rect(part, Rect2i(clipped.position - at, clipped.size), clipped.position)

func _tower(center: int, top: int, bottom: int, roof: int) -> void:
	if roof == 5 or roof == 6:
		var narrow := roof == 5
		var left := center - (6 if narrow else 13)
		var head := "nativeHead%d" % roof
		var head_y := top + 4 - (27 if narrow else 21)
		var body_y := head_y + _parts[head].get_height()
		var edge_width := 3 if narrow else 10
		for y: int in range(body_y, bottom, 5):
			_stamp("narrowLeft3" if narrow else "wideLeft10", left, y)
			_stamp("nativeCenter6", left + edge_width, y)
			_stamp("narrowRight3" if narrow else "wideRight10", left + edge_width + 6, y)
		_stamp(head, center - (_parts[head].get_width() >> 1), head_y)
		_stamp("windowEnd%d" % roof, center - 2, body_y)
		if roof == 6:
			_stamp("statue", center - 10, bottom - 28)
		return
	for y: int in range(top + 16, bottom, 5):
		_stamp("roundBody3", center - 10, y)
	var key := "roof%d" % roof
	var roof_top := top + 1 - _parts[key].get_height()
	_stamp("roundWindow", center - 10, top + 1)
	_stamp(key, center - (_parts[key].get_width() >> 1), roof_top)
	if roof == 3:
		_stamp("smallFlag", center - 1, roof_top - 12)

# Draw original pixel accents onto the composed wall; no external sprite
# replacements or changes to the wall silhouette/contact geometry.
func _detail(x: int, y: int, w: int, h: int, scale_px: int, tint: Color) -> void:
	var r := Rect2i(x,y-_origin_y,w*scale_px,h*scale_px).intersection(Rect2i(Vector2i.ZERO,_surface.get_size()))
	if r.has_area():
		_surface.fill_rect(r,tint)

func _standard(center: int, top: int, p: int) -> void:
	var x := center-7*p
	var y := top
	# Shaded gold rod, hem and split crimson pennant. Wall pixels outside
	# the authored 14x20 footprint remain exactly as in the original atlas.
	_detail(x-p,y,16,2,p,Color("#272332"))
	_detail(x,y,14,1,p,Color("#dab36d"))
	_detail(x+p,y+p,12,16,p,Color("#261e2a"))
	_detail(x+2*p,y+2*p,10,14,p,Color("#9b4149"))
	_detail(x+2*p,y+2*p,2,14,p,Color("#c66458"))
	_detail(x+10*p,y+2*p,2,14,p,Color("#70313f"))
	_detail(x+2*p,y+16*p,4,3,p,Color("#9b4149"))
	_detail(x+8*p,y+16*p,4,3,p,Color("#9b4149"))
	_detail(x+4*p,y+4*p,6,2,p,Color("#e8c77e"))
	_detail(x+6*p,y+6*p,2,6,p,Color("#e8c77e"))
	_detail(x+4*p,y+12*p,6,1,p,Color("#d7a65a"))
