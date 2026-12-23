extends RefCounted
## Presentation only: original seasonal/architecture atlas and original 49-unit
## sprites are kept. Styling is non-destructive and never changes hit boxes.

const GRADE = preload("res://scripts/world/environment/siege_grade.gdshader")
# Source anchors measured from the existing 1024x576 S01/S05/S09/S13 captures.
const SOURCE := {
	&"spring": Color("#9f9b73"), &"summer": Color("#788b60"),
	&"autumn": Color("#967653"), &"winter": Color("#a4afb5"),
}
const PALETTE := {
	&"spring": Color("#8e8954"), &"summer": Color("#598457"),
	&"autumn": Color("#a16d47"), &"winter": Color("#7896ad"),
}

static func ground_grade(layout: BattlefieldDefinition) -> ShaderMaterial:
	var style := ShaderMaterial.new()
	style.shader = GRADE
	style.set_shader_parameter(&"source_mid",SOURCE[layout.id])
	style.set_shader_parameter(&"palette_mid",PALETTE[layout.id])
	style.set_shader_parameter(&"extent",Vector2(layout.world_size.x,layout.wall_top))
	return style

static func castle_grade(extent: Vector2) -> ShaderMaterial:
	var style := ShaderMaterial.new()
	style.shader = GRADE
	style.set_shader_parameter(&"fortress",true)
	style.set_shader_parameter(&"extent",extent)
	return style

static var _lit_source: Texture2D
static var _lit_texture: Texture2D

static func lit_monsters(source: Texture2D) -> Texture2D:
	# 7x7 atlas, 32px cells. No resampling, silhouette or alpha changes;
	# shadow footprints and corpse extraction continue to use the original.
	if source == null:
		return null
	if source == _lit_source and _lit_texture != null:
		return _lit_texture
	var original := source.get_image()
	if original == null or original.is_empty():
		return source
	if original.is_compressed() and original.decompress() != OK:
		return source
	original.convert(Image.FORMAT_RGBA8)
	if original.has_mipmaps():
		original.clear_mipmaps()
	var output := Image.create_from_data(original.get_width(),original.get_height(),false,Image.FORMAT_RGBA8,original.get_data())
	var w := original.get_width()
	var h := original.get_height()
	for y in range(h):
		for x in range(w):
			var c := original.get_pixel(x,y)
			if c.a <= 0.0:
				continue
			var peak := maxf(c.r,maxf(c.g,c.b))
			# Preserve bright colored eyes and details. Lift the dark body
			# selectively and light only the original upper/left edge pixels.
			var lift := maxf(0.0,0.48-peak)*0.16
			var body := Color(minf(1.0,c.r*1.13+lift),minf(1.0,c.g*1.13+lift),minf(1.0,c.b*1.13+lift),c.a)
			var top := y % 32 == 0 or original.get_pixel(x,y-1).a < 0.5
			var left := x % 32 == 0 or original.get_pixel(x-1,y).a < 0.5
			if (top or left) and peak < 0.57:
				var rim := Color("#8ca9b7",c.a)
				body = body.lerp(rim,0.36 if top else 0.23)
			output.set_pixel(x,y,body)
	_lit_source = source
	_lit_texture = ImageTexture.create_from_image(output)
	return _lit_texture
