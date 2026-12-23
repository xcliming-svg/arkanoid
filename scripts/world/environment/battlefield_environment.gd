class_name BattlefieldEnvironment
extends Node2D

const ART_ROOT := "res://local/battlefield_environment/art/"
const PixelArt = preload("res://scripts/world/environment/pixel_siege_art.gd")
const PILLARS: Array[int] = [5,2,8,3,6]
var definition: BattlefieldDefinition
var pillar_id: int = 5
var show_stones: bool = true
var _generation: int = 0
var _ground_cache: Dictionary = {}
var _atlas: BattlefieldArtwork
var _static_caster: Sprite2D
var _dynamic: Dictionary = {}
var _foot_cache: Dictionary = {}
var _foot_sheet: Texture2D
var _foot_image: Image
var _dynamic_owner: Node

@onready var ground: BattlefieldGround = $Ground
@onready var castle: BattlefieldCastle = $Castle
@onready var cast_shadows: WorldShadowLayer = $CastShadows
@onready var contact_shadows: WorldShadowLayer = $ContactShadows
@onready var band: Polygon2D = $BottomBand

class Prepared extends RefCounted:
	var owner_id: int
	var generation: int
	var definition: BattlefieldDefinition
	var pillar_id: int
	var show_stones: bool
	var art: BattlefieldArtwork
	var ground_texture: ImageTexture
	var castle_texture: ImageTexture

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_static_caster = cast_shadows.add_caster(self)

func prepare_environment(candidate: BattlefieldDefinition, pillar: int, stones: bool) -> Prepared:
	if candidate == null or not candidate.is_valid() or not pillar in PILLARS or not is_node_ready():
		return null
	var canonical := BattlefieldDefinition.load_definition(candidate.id, candidate.compact)
	if canonical == null or canonical.world_size != candidate.world_size or canonical.wall_top != candidate.wall_top or canonical.wall_bottom != candidate.wall_bottom or canonical.cell_size != candidate.cell_size:
		return null
	if _atlas == null:
		var path := ART_ROOT + "castle.tres"
		if not ResourceLoader.exists(path):
			return null
		var atlas := load(path) as BattlefieldArtwork
		if not castle.prepare(atlas):
			return null
		_atlas = atlas
	var cache_key := canonical.cache_key()
	if not _ground_cache.has(cache_key):
		var path := ART_ROOT + String(canonical.id) + ".tres"
		if not ResourceLoader.exists(path):
			return null
		var art := load(path) as BattlefieldArtwork
		if art == null:
			return null
		var image := art.decode()
		var original := BattlefieldDefinition.load_definition(canonical.id)
		if not art.valid_ground(original,image):
			return null
		if canonical.compact:
			var cropped := _crop_ground(art,image,canonical)
			art = cropped.art
			image = cropped.image
			if not art.valid_ground(canonical,image):
				return null
		_ground_cache[cache_key] = {"art":art,"texture":ImageTexture.create_from_image(image)}
	var entry: Dictionary = _ground_cache[cache_key]
	var result := Prepared.new()
	result.owner_id = get_instance_id()
	result.generation = _generation
	result.definition = canonical
	result.pillar_id = pillar
	result.show_stones = stones
	result.art = entry.art
	result.ground_texture = entry.texture
	result.castle_texture = castle.compose(canonical,pillar)
	if result.castle_texture == null:
		return null
	return result

## Crop the approved seasonal artwork at its original texel size. The stone
## overlays are relocated only when their full 32px patch fits the new field.
static func _crop_ground(source: BattlefieldArtwork, image: Image, next: BattlefieldDefinition) -> Dictionary:
	var width := next.world_size.x
	var height := next.world_size.y
	var x := (source.field.size.x-width)/2
	var y := source.wall_top-next.wall_top
	var output := Image.create_empty(width,height+32,false,Image.FORMAT_RGBA8)
	output.fill(Color.TRANSPARENT)
	output.blit_rect(image,Rect2i(x,y,width,next.wall_top),Vector2i.ZERO)
	output.blit_rect(image,Rect2i(x,source.wall_top,width,next.wall_bottom-next.wall_top),Vector2i(0,next.wall_top))
	var band_height := height-next.wall_bottom
	output.blit_rect(image,Rect2i(x,source.field.size.y-band_height,width,band_height),Vector2i(0,next.wall_bottom))
	var art := BattlefieldArtwork.new()
	art.field = Rect2i(Vector2i.ZERO,next.world_size)
	art.wall_top = next.wall_top
	art.wall_bottom = next.wall_bottom
	var crop := Rect2i(x,y,width,next.wall_top)
	for i in range(0,source.sites.size(),2):
		var patch := Rect2i(source.sites[i],source.sites[i+1],32,32)
		if not crop.encloses(patch) or art.sites.size()*16+32 > width:
			continue
		var patch_x := art.sites.size()*16
		output.blit_rect(image,Rect2i(i*16,source.field.size.y,32,32),Vector2i(patch_x,height))
		art.sites.append(patch.position.x-x)
		art.sites.append(patch.position.y-y)
	return {"art":art,"image":output}

func commit_environment(prepared: Prepared) -> bool:
	if prepared == null or prepared.owner_id != get_instance_id() or prepared.generation != _generation or not is_instance_valid(_static_caster):
		return false
	var next := prepared.definition
	if next == null or prepared.art == null or prepared.ground_texture == null or prepared.castle_texture == null or not prepared.pillar_id in PILLARS:
		return false
	var canonical := BattlefieldDefinition.load_definition(next.id, next.compact)
	var cache_key := next.cache_key()
	if next != canonical or not _ground_cache.has(cache_key):
		return false
	var entry: Dictionary = _ground_cache[cache_key]
	if prepared.art != entry.art or prepared.ground_texture != entry.texture or prepared.castle_texture != castle.compose(next,prepared.pillar_id):
		return false
	if definition == next and pillar_id == prepared.pillar_id and show_stones == prepared.show_stones:
		return true
	if prepared.ground_texture.get_size() != Vector2(next.world_size + Vector2i(0,32)) or prepared.castle_texture.get_size() != next.castle_rect().size:
		return false
	var new_position := next.castle_rect().position
	var pose := WorldShadowLayer.projection(new_position,next.world_size.y,1.30,next.wall_top,0.30/1.30)
	if not cast_shadows.update_caster(_static_caster,prepared.castle_texture,Rect2(Vector2.ZERO,prepared.castle_texture.get_size()),pose):
		return false
	if definition != next:
		clear_dynamic()
		cast_shadows.set_extent(next.world_size)
		contact_shadows.set_extent(next.world_size)
		var r := next.bottom_band_rect()
		band.polygon = PackedVector2Array([r.position,Vector2(r.end.x,r.position.y),r.end,Vector2(r.position.x,r.end.y)])
	ground.apply(prepared.art,prepared.ground_texture,prepared.show_stones)
	if definition != next or ground.material == null:
		ground.material = PixelArt.ground_grade(next)
	if definition != next or castle.material == null:
		castle.material = PixelArt.castle_grade(prepared.castle_texture.get_size())
	castle.texture = prepared.castle_texture
	castle.position = new_position
	definition = next
	pillar_id = prepared.pillar_id
	show_stones = prepared.show_stones
	_generation += 1
	return true

func select_pillar(id: int) -> bool:
	if not id in PILLARS or definition == null:
		return false
	if id == pillar_id:
		return true
	return commit_environment(prepare_environment(definition,id,show_stones))

func set_show_stones(value: bool) -> void:
	if value == show_stones:
		return
	show_stones = value
	ground.show_stones = value
	_generation += 1

func clear_dynamic(owner_node: Node = null) -> void:
	if owner_node != null and _dynamic_owner != owner_node:
		return
	_dynamic_owner = null
	for caster: Sprite2D in _dynamic.values():
		cast_shadows.remove_caster(caster)
	_dynamic.clear()
	var empty: Array[Dictionary] = []
	contact_shadows.set_bands(empty)

static func footprint(image: Image, region: Rect2i) -> Dictionary:
	if image == null or not region.has_area() or not Rect2i(Vector2i.ZERO,image.get_size()).encloses(region):
		return {}
	var bottom := 0
	var left := region.size.x
	var right := 0
	var columns := PackedInt32Array()
	columns.resize(region.size.x)
	columns.fill(-1)
	for y in range(region.size.y):
		for x in range(region.size.x):
			if image.get_pixel(region.position.x+x,region.position.y+y).a >= 128.0/255.0:
				columns[x] = y
				bottom = maxi(bottom,y+1)
				left = mini(left,x)
				right = maxi(right,x+1)
	if bottom == 0:
		return {}
	var spans: Array[Vector2i] = []
	var start := -1
	for x in range(region.size.x+1):
		var foot := x < region.size.x and columns[x] >= maxi(0,bottom-4)
		if foot and start < 0:
			start = x
		elif not foot and start >= 0:
			spans.append(Vector2i(start,x-start))
			start = -1
	return {"bottom":bottom,"left":left,"right":right,"spans":spans}

func submit_monsters(owner_node: Node, sheet: Texture2D, units: Array) -> void:
	if not is_instance_valid(owner_node):
		return
	if definition == null or sheet == null or not owner_node.is_inside_tree() or units.is_empty():
		clear_dynamic(owner_node)
		return
	if _dynamic_owner != owner_node or _foot_sheet != sheet:
		clear_dynamic()
		_dynamic_owner = owner_node
	if _foot_sheet != sheet:
		_foot_sheet = sheet
		_foot_image = sheet.get_image()
		_foot_cache.clear()
		if _foot_image != null and _foot_image.is_compressed() and _foot_image.decompress() != OK:
			_foot_image = null
		if _foot_image == null or _foot_image.is_empty():
			push_warning("Monster atlas pixels unavailable, skipping monster shadows")
	if _foot_image == null or _foot_image.is_empty():
		return
	var seen: Dictionary = {}
	var bands: Array[Dictionary] = []
	for unit: Dictionary in units:
		var id: int = unit.instance_id
		var rect: Rect2 = unit.rect
		var region := Rect2i(unit.atlas)
		if not rect.has_area() or not rect.position.is_finite() or not rect.size.is_finite():
			continue
		if not _foot_cache.has(region):
			_foot_cache[region] = footprint(_foot_image,region)
		var feet: Dictionary = _foot_cache[region]
		if feet.is_empty():
			continue
		var scale_factor := rect.size / Vector2(region.size)
		var base_y: float = rect.position.y + float(feet.bottom)*scale_factor.y
		var pose := WorldShadowLayer.projection(rect.position,base_y)
		pose.x *= scale_factor.x
		pose.y *= scale_factor.y
		var caster: Sprite2D = _dynamic.get(id)
		if not is_instance_valid(caster):
			caster = cast_shadows.add_caster(owner_node)
			if caster == null:
				continue
			_dynamic[id] = caster
		if not cast_shadows.update_caster(caster,sheet,Rect2(region),pose):
			continue
		seen[id] = true
		var core := ceili(definition.world_size.x/1024.0)
		for span: Vector2i in feet.spans:
			var x := roundi(rect.position.x + span.x*scale_factor.x)
			var y := roundi(base_y)
			var w := maxi(1,roundi(span.y*scale_factor.x))
			bands.append({"rect":Rect2(x-1,y-2,w+3,3),"alpha":0.44})
			bands.append({"rect":Rect2(x,y-core,w+1,core),"alpha":0.70 if core > 1 else 0.85})
	for id in _dynamic.keys():
		if not seen.has(id):
			cast_shadows.remove_caster(_dynamic[id])
			_dynamic.erase(id)
	contact_shadows.set_bands(bands)
