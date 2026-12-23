class_name WorldShadowLayer
extends Sprite2D

const LIGHT_X := 0.069
const LIGHT_Y := 0.30
@export var ink := Color(0.1294118, 0.1098039, 0.1372549, 0.18)
var _mask := SubViewport.new()
var _casters: Dictionary = {}
var _last_frame: int = -1
var update_count: int = 0

class FootprintCanvas extends Node2D:
	var bands: Array[Dictionary] = []
	func _draw() -> void:
		for band in bands:
			draw_rect(band.rect, Color(1,1,1,band.alpha))

var _feet := FootprintCanvas.new()

func _ready() -> void:
	centered = false
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_mask.world_2d = World2D.new()
	_mask.transparent_bg = true
	_mask.disable_3d = true
	_mask.gui_disable_input = true
	_mask.canvas_item_default_texture_filter = Viewport.DEFAULT_CANVAS_ITEM_TEXTURE_FILTER_NEAREST
	_mask.render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_mask)
	_mask.add_child(_feet)
	texture = _mask.get_texture()
	var tint := ShaderMaterial.new()
	tint.shader = preload("res://scripts/world/environment/shadow_mask.gdshader")
	tint.set_shader_parameter(&"ink", ink)
	material = tint

func _exit_tree() -> void:
	# The mask ViewportTexture must be detached before its viewport is freed.
	# Do not schedule redraws from owner tree_exiting during scene teardown.
	_mask.render_target_update_mode = SubViewport.UPDATE_DISABLED
	for entry: Dictionary in _casters.values():
		var owner_node: Node = entry.owner
		if is_instance_valid(owner_node) and owner_node.tree_exiting.is_connected(entry.callback):
			owner_node.tree_exiting.disconnect(entry.callback)
	_casters.clear()
	_feet.bands.clear()
	texture = null
	material = null

func set_extent(extent: Vector2i) -> bool:
	if extent.x <= 0 or extent.y <= 0 or extent.x > 2048 or extent.y > 1158:
		return false
	if extent != _mask.size:
		_mask.size = extent
		invalidate()
	return true

func add_caster(owner_node: Node) -> Sprite2D:
	if not is_instance_valid(owner_node) or not owner_node.is_inside_tree():
		return null
	var caster := Sprite2D.new()
	caster.centered = false
	_mask.add_child(caster)
	# Bound methods with different arguments can compare equal in Signal.connect.
	# Each closure is a distinct Callable for this particular caster.
	var callback := func() -> void: remove_caster(caster)
	if owner_node.tree_exiting.connect(callback, CONNECT_ONE_SHOT) != OK:
		caster.queue_free()
		return null
	_casters[caster] = {"owner":owner_node, "callback":callback}
	return caster

func update_caster(caster: Sprite2D, source: Texture2D, region: Rect2, pose: Transform2D, alpha: float = 1.0) -> bool:
	if not is_instance_valid(caster) or not _casters.has(caster) or source == null or not pose.is_finite() or not is_finite(alpha) or alpha < 0.0 or alpha > 1.0:
		return false
	if not region.position.is_finite() or not region.size.is_finite() or not region.has_area() or not Rect2(Vector2.ZERO, source.get_size()).encloses(region):
		return false
	# Color channels use float32, while the caller's alpha is a float64.
	var modulation := Color(1,1,1,alpha)
	if caster.texture == source and caster.transform == pose and caster.region_rect == region and caster.self_modulate == modulation:
		return true
	caster.texture = source
	caster.region_enabled = true
	caster.region_rect = region
	caster.region_filter_clip_enabled = true
	caster.transform = pose
	caster.self_modulate = modulation
	invalidate()
	return true

func remove_caster(caster: Sprite2D) -> void:
	if not is_instance_valid(caster) or not _casters.has(caster):
		return
	var entry: Dictionary = _casters[caster]
	_casters.erase(caster)
	var owner_node: Node = entry.owner
	if is_instance_valid(owner_node) and owner_node.tree_exiting.is_connected(entry.callback):
		owner_node.tree_exiting.disconnect(entry.callback)
	caster.hide()
	caster.queue_free()
	invalidate()

func set_bands(bands: Array[Dictionary]) -> void:
	if _feet.bands == bands:
		return
	_feet.bands = bands
	if _feet.is_inside_tree():
		_feet.queue_redraw()
	invalidate()

func invalidate() -> void:
	if not is_inside_tree() or not _mask.is_inside_tree():
		return
	var frame := Engine.get_process_frames()
	if frame != _last_frame:
		_last_frame = frame
		update_count += 1
		_mask.render_target_update_mode = SubViewport.UPDATE_ONCE

static func projection(sprite_origin: Vector2, base_y: float, stretch: float = LIGHT_Y,
		edge_y: float = 0.0, compression: float = 1.0, lift: float = 0.0,
		direction: float = LIGHT_X) -> Transform2D:
	var dy := sprite_origin.y - base_y
	var origin := Vector2(sprite_origin.x - direction * dy + direction * lift,
		edge_y + (base_y + stretch * dy - LIGHT_Y * lift - edge_y) * compression)
	return Transform2D(Vector2.RIGHT, Vector2(-direction, stretch * compression), origin)
