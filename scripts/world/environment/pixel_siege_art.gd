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
	# Convert each 32x32 cell into a blocky 16x16 presentation sprite.
	# Retain atlas coordinates, original source, shadow and corpse data.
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
	# Visibly larger, uniform pixel blocks. Choose an actual occupied color
	# per 2x2 area (not a blurred blend); keep bright eyes/metal accents.
	# This is done on a copy one time, never on the gameplay/source sheet.
	var chunky := Image.create_empty(w,h,false,Image.FORMAT_RGBA8)
	chunky.fill(Color.TRANSPARENT)
	for y in range(0,h,2):
		for x in range(0,w,2):
			var block := Rect2i(x,y,mini(2,w-x),mini(2,h-y))
			var c := _block_color(output,block)
			if c.a > 0.0:
				chunky.fill_rect(block,c)
	_lit_source = source
	_lit_texture = ImageTexture.create_from_image(chunky)
	return _lit_texture

static func _block_color(source: Image, block: Rect2i) -> Color:
	var colors: Array[Color] = []
	var mean := Vector3.ZERO
	var accent := Color.TRANSPARENT
	var accent_score := -1.0
	for y in range(block.position.y,block.end.y):
		for x in range(block.position.x,block.end.x):
			var c := source.get_pixel(x,y)
			if c.a < 0.5:
				continue
			colors.append(c)
			mean += Vector3(c.r,c.g,c.b)
			# Strong saturated and bright pixels often carry the eyes/emblems.
			var score := c.v+c.s*0.28
			if score > accent_score:
				accent_score = score
				accent = c
	if colors.is_empty():
		return Color.TRANSPARENT
	mean /= float(colors.size())
	var result := colors[0]
	var closest := INF
	for c: Color in colors:
		var distance := Vector3(c.r,c.g,c.b).distance_squared_to(mean)
		if distance < closest:
			closest = distance
			result = c
	var mean_peak := maxf(mean.x,maxf(mean.y,mean.z))
	if accent.v > mean_peak+0.24 and (accent.s > 0.30 or accent.v > 0.78):
		result = accent
	# A compact color ramp reinforces the pixel art without removing hues.
	return Color(roundf(result.r*15.0)/15.0,roundf(result.g*15.0)/15.0,roundf(result.b*15.0)/15.0,1.0)
