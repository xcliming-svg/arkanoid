class_name BattlefieldArtwork
extends Resource

@export_storage var png: PackedByteArray
@export_storage var field: Rect2i
@export_storage var wall_top: int
@export_storage var wall_bottom: int
@export_storage var sites: PackedInt32Array
@export_storage var regions: Dictionary

const PARTS := {"wideStone": Vector2i(32,8), "wallCapCrop": Vector2i(32,22), "roundBody3": Vector2i(20,5), "roundWindow": Vector2i(20,15), "roof2": Vector2i(24,14), "roof3": Vector2i(24,25), "roof8": Vector2i(24,22), "nativeHead5": Vector2i(16,29), "nativeHead6": Vector2i(30,25), "narrowLeft3": Vector2i(3,5), "nativeCenter6": Vector2i(6,5), "narrowRight3": Vector2i(3,5), "wideLeft10": Vector2i(10,5), "wideRight10": Vector2i(10,5), "windowEnd5": Vector2i(4,5), "windowEnd6": Vector2i(4,3), "smallFlag": Vector2i(16,14), "statue": Vector2i(20,28)}

func decode() -> Image:
	if png.is_empty():
		return null
	var image := Image.new()
	if image.load_png_from_buffer(png) != OK or image.is_empty():
		return null
	image.convert(Image.FORMAT_RGBA8)
	if image.has_mipmaps():
		image.clear_mipmaps()
	return image

func valid_ground(definition: BattlefieldDefinition, image: Image) -> bool:
	if definition == null or image == null or not regions.is_empty():
		return false
	if field != Rect2i(Vector2i.ZERO, definition.world_size) or wall_top != definition.wall_top or wall_bottom != definition.wall_bottom:
		return false
	if image.get_size() != definition.world_size + Vector2i(0,32) or sites.size() % 2 != 0 or sites.size() * 16 > field.size.x:
		return false
	var front := Rect2i(0,0,field.size.x,wall_top)
	for i in range(0,sites.size(),2):
		var patch := Rect2i(sites[i],sites[i+1],32,32)
		if not patch.intersects(front):
			return false
		for y in range(32):
			for x in range(32):
				if not front.has_point(patch.position + Vector2i(x,y)) and image.get_pixel(i*16+x,field.size.y+y).a != 0:
					return false
	for y in range(32):
		for x in range(sites.size()*16,field.size.x):
			if image.get_pixel(x,field.size.y+y).a != 0:
				return false
	return true

func valid_castle() -> bool:
	var image := decode()
	if image == null or image.get_size() != Vector2i(576,32) or regions.size() != PARTS.size() or not sites.is_empty():
		return false
	var index := 0
	for key: String in PARTS:
		var expected := Rect2i(Vector2i(index*32,0), PARTS[key])
		if regions.get(key) != expected:
			return false
		for y in range(32):
			for x in range(index*32,index*32+32):
				if not expected.has_point(Vector2i(x,y)) and image.get_pixel(x,y).a != 0:
					return false
		index += 1
	return true
