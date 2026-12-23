extends RefCounted
## Original pixel-art direction for the preview branch. Paint in a 512-wide
## design grid, then expand with nearest sampling to the canonical world extent.
## No external terrain or architecture source sheets are required.

const ART_WIDTH := 512
const PALETTES := {
	&"spring": ["#465d47", "#4e664b", "#586e50", "#6c7955", "#90845c", "#34483b", "#b5ab79"],
	&"summer": ["#776849", "#806e4c", "#927f52", "#9c875d", "#b49b66", "#54533d", "#d3bb81"],
	&"autumn": ["#745544", "#805e46", "#916a4c", "#a07953", "#bd925d", "#573c38", "#d6ad71"],
	&"winter": ["#667887", "#748794", "#8497a2", "#a1b4bb", "#c0cfd1", "#4a5c70", "#e0e6db"],
}
const STONE_COUNTS := {&"spring": 6, &"summer": 6, &"autumn": 10, &"winter": 18}
const STONE := Color("#566278")
const MORTAR := Color("#252e42")
const STONE_SHADE := Color("#45516a")
const STONE_LIGHT := Color("#89939a")
const INK := Color("#202639")
const GOLD := Color("#d3ad62")
const ROOF_BLUE := Color("#486c91")

static func _fill(image: Image, x: int, y: int, w: int, h: int, tint: Color) -> void:
	if w <= 0 or h <= 0:
		return
	var rect := Rect2i(x,y,w,h).intersection(Rect2i(Vector2i.ZERO,image.get_size()))
	if rect.has_area():
		image.fill_rect(rect,tint)

static func _palette(id: StringName, index: int) -> Color:
	return Color(PALETTES[id][index])

static func _patch(image: Image, x: int, y: int, w: int, h: int, tint: Color) -> void:
	# Deliberate stepped silhouettes instead of procedural fine-grain noise.
	var bevel := maxi(1,floori(float(w)/6.0))
	var step := maxi(1,floori(float(h)/4.0))
	_fill(image,x+bevel,y,w-bevel*2,h,tint)
	_fill(image,x,y+step,w,h-step*2,tint)

static func ground(layout: BattlefieldDefinition) -> Dictionary:
	var id := layout.id
	var extent := layout.world_size
	var front_height := maxi(1,roundi(float(layout.wall_top)*ART_WIDTH/extent.x))
	var low := Image.create_empty(ART_WIDTH,front_height,false,Image.FORMAT_RGBA8)
	low.fill(_palette(id,0))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1927 + BattlefieldDefinition.IDS.find(id)*71
	# Sparse broad terrain clusters. Low contrast in the middle of the combat
	# area; richer color near the edges. No visual fake collision boundaries.
	for i in range(24):
		var edge := i % 2 == 0
		var x := rng.randi_range(-10,90) if edge else rng.randi_range(390,510)
		var y := rng.randi_range(-12,front_height-5)
		var w := rng.randi_range(22,65)
		var h := rng.randi_range(12,30)
		_patch(low,x,y,w,h,_palette(id,1+(i%3)))
		if i%3 == 0:
			_patch(low,x+5,y+4,maxi(8,w-15),maxi(5,h-10),_palette(id,2))
	for i in range(12):
		var x := rng.randi_range(80,ART_WIDTH-100)
		var y := rng.randi_range(8,front_height-18)
		_patch(low,x,y,rng.randi_range(13,35),rng.randi_range(5,15),_palette(id,1))
	# A worn strip immediately before the fortress, with a stepped edge.
	_fill(low,0,front_height-8,ART_WIDTH,8,_palette(id,3))
	for x in range(0,ART_WIDTH,16):
		_fill(low,x,front_height-10-(floori(float(x)/16.0)%3),10,5,_palette(id,3))
		_fill(low,x+2,front_height-4,8,1,_palette(id,4))
	low.resize(extent.x,layout.wall_top,Image.INTERPOLATE_NEAREST)
	var image := Image.create_empty(extent.x,extent.y+32,false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	image.blend_rect(low,Rect2i(Vector2i.ZERO,low.get_size()),Vector2i.ZERO)
	_fill(image,0,layout.wall_top,extent.x,extent.y-layout.wall_top,_palette(id,5))
	var art := BattlefieldArtwork.new()
	art.field = Rect2i(Vector2i.ZERO,extent)
	art.wall_top = layout.wall_top
	art.wall_bottom = layout.wall_bottom
	var sites := PackedInt32Array()
	# Preserve the existing stones toggle / atlas strip contract. Every patch
	# is inside the front field and separate from the base artwork.
	var count: int = STONE_COUNTS[id]
	for i in range(count):
		var x := rng.randi_range(10,maxi(10,extent.x-42))
		var y := rng.randi_range(10,maxi(10,layout.wall_top-42))
		sites.append(x)
		sites.append(y)
		var patch := Image.create_empty(16,16,false,Image.FORMAT_RGBA8)
		patch.fill(Color.TRANSPARENT)
		_patch(patch,2,5,10,7,_palette(id,5))
		_patch(patch,3,4,8,6,_palette(id,3))
		_fill(patch,4,5,5,1,_palette(id,6))
		_patch(patch,10,10,5,4,_palette(id,4))
		patch.resize(32,32,Image.INTERPOLATE_NEAREST)
		image.blend_rect(patch,Rect2i(0,0,32,32),Vector2i(i*32,extent.y))
	art.sites = sites
	art.png = image.save_png_to_buffer()
	return {"art":art,"image":image}

static func _masonry(image: Image, rect: Rect2i, brick_width: int, brick_height: int) -> void:
	_fill(image,rect.position.x,rect.position.y,rect.size.x,rect.size.y,MORTAR)
	var row := 0
	for y in range(rect.position.y,rect.end.y,brick_height):
		var offset := 0 if row%2 == 0 else floori(float(brick_width)/2.0)
		for x in range(rect.position.x-offset,rect.end.x,brick_width):
			var block := Rect2i(x+1,y+1,brick_width-1,brick_height-1).intersection(rect)
			if not block.has_area():
				continue
			var body := STONE if (row+posmod(x,31))%3 != 0 else STONE_SHADE
			_fill(image,block.position.x,block.position.y,block.size.x,block.size.y,body)
			_fill(image,block.position.x,block.position.y,block.size.x,1,STONE_LIGHT)
		row += 1

static func _tower(image: Image, center: int, top: int, roof: int) -> void:
	var h := image.get_height()
	var half := 10 if roof == 5 else 12
	var x := center-half
	var w := half*2
	var crown := maxi(1,top-10)
	_fill(image,x-2,crown+7,w+4,h-crown-7,INK)
	_masonry(image,Rect2i(x,crown+8,w,h-crown-8),10,7)
	_fill(image,x,crown+8,2,h-crown-8,STONE_LIGHT)
	_fill(image,x+w-3,crown+8,3,h-crown-8,STONE_SHADE)
	if roof == 2 or roof == 6:
		var trim := GOLD if roof == 6 else STONE_LIGHT
		_fill(image,x-3,crown+2,w+6,9,INK)
		_fill(image,x-2,crown+4,w+4,6,STONE)
		for dx in range(0,w+2,7):
			_fill(image,x-2+dx,crown,5,6,INK)
			_fill(image,x-1+dx,crown+1,3,4,trim)
		_fill(image,x-2,crown+10,w+4,2,trim)
	else:
		var roof_color := Color("#97534e") if roof == 3 else ROOF_BLUE
		var roof_top := maxi(0,crown-6)
		var roof_h := maxi(3,crown+9-roof_top)
		for y in range(roof_top,crown+9):
			var radius := maxi(1,roundi(float(y-roof_top+1)*(half+2)/roof_h))
			if roof == 8:
				radius = maxi(1,roundi(sqrt(float(y-roof_top+1)/roof_h)*(half+2)))
			_fill(image,center-radius,y,radius*2+1,1,INK)
			_fill(image,center-radius+1,y,maxi(0,radius*2-1),1,roof_color if y%3 != 0 else roof_color.darkened(0.22))
			if radius > 2:
				_fill(image,center-radius+2,y,1,1,roof_color.lightened(0.28))
		_fill(image,x-2,crown+8,w+4,2,GOLD if roof == 3 else STONE_LIGHT)
		_fill(image,center,roof_top-3,1,4,GOLD)
		if roof == 3:
			_fill(image,center+1,roof_top-3,5,2,Color("#d77a50"))
	# Window and warm torch pixels give the fortress readable character.
	var wy := mini(h-8,crown+16)
	_fill(image,center-3,wy,6,8,INK)
	_fill(image,center-2,wy-1,4,2,INK)
	_fill(image,center-1,wy+2,2,4,GOLD)
	_fill(image,x+3,mini(h-3,wy+13),w-6,2,STONE_LIGHT)

static func castle(layout: BattlefieldDefinition, roof: int) -> Image:
	var extent := Vector2i(layout.castle_rect().size)
	var height := maxi(1,roundi(float(extent.y)*ART_WIDTH/extent.x))
	var top := maxi(1,roundi(float(BattlefieldDefinition.CASTLE_MARGIN)*ART_WIDTH/extent.x))
	var image := Image.create_empty(ART_WIDTH,height,false,Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	# Defensive parapet and large staggered stones, not fine-grain tiles.
	_masonry(image,Rect2i(0,top+6,ART_WIDTH,height-top-6),14,7)
	_fill(image,0,top+6,ART_WIDTH,2,STONE_LIGHT)
	_fill(image,0,top+9,ART_WIDTH,2,INK)
	for x in range(0,ART_WIDTH,16):
		_fill(image,x,top,11,7,INK)
		_fill(image,x+1,top+1,9,5,STONE)
		_fill(image,x+1,top+1,9,1,STONE_LIGHT)
	# Repeated banners mark sections without changing collision geometry.
	for x in [80,200,312,432]:
		var y := top+13
		_fill(image,x-1,y-2,13,2,GOLD)
		_fill(image,x,y,11,12,INK)
		_fill(image,x+1,y+1,9,10,Color("#395c77"))
		_fill(image,x+3,y+11,5,3,Color("#395c77"))
		_fill(image,x+4,y+3,3,5,GOLD)
		_fill(image,x+3,y+5,5,1,GOLD)
	for anchor: int in layout.tower_centers():
		_tower(image,roundi(float(anchor)*ART_WIDTH/extent.x),top,roof)
	image.resize(extent.x,extent.y,Image.INTERPOLATE_NEAREST)
	return image
