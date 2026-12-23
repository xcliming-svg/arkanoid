extends Node2D
class_name Battlefield

const VIEW_SIZE := Vector2(1024, 576)
const PIXEL_RASTER_SIZE := Vector2i(384, 216)
var definition: BattlefieldDefinition
var display := Rect2()
var projection_zoom := Vector2.ONE
@onready var camera: Camera2D = $Camera2D
@onready var environment: BattlefieldEnvironment = $Environment

func configure(candidate: BattlefieldDefinition) -> bool:
	if candidate == null or not candidate.is_valid() or not is_instance_valid(camera):
		return false
	var canonical := BattlefieldDefinition.load_definition(candidate.id, candidate.compact)
	if canonical == null or candidate.world_size != canonical.world_size or candidate.cell_size != canonical.cell_size or candidate.wall_top != canonical.wall_top or candidate.wall_bottom != canonical.wall_bottom:
		return false
	var world := Vector2(candidate.world_size)
	var factor := minf(VIEW_SIZE.x / world.x, VIEW_SIZE.y / world.y)
	var inset := ((VIEW_SIZE - world * factor) / 2.0).round()
	var dimensions := VIEW_SIZE - 2.0 * inset
	var next_zoom := dimensions / world
	if not dimensions.is_finite() or not next_zoom.is_finite() or dimensions.x <= 0 or dimensions.y <= 0 or next_zoom.x <= 0 or next_zoom.y <= 0:
		return false
	var viewport := get_viewport() as SubViewport
	if viewport == null or not camera.enabled or camera.get_viewport() != viewport:
		return false
	# Logical projection and input remain 1024x576. Only the battle raster
	# changes. The original full-size viewport is retained for legacy probes.
	# Compact geometry renders at native world resolution before nearest
	# presentation scaling: the first 512x288 map is exactly doubled.
	if candidate.compact:
		viewport.size = candidate.world_size
	elif definition != null and definition.compact:
		viewport.size = PIXEL_RASTER_SIZE
	elif viewport.size != PIXEL_RASTER_SIZE and viewport.size != Vector2i(VIEW_SIZE):
		return false
	var raster_scale := Vector2(viewport.size)/VIEW_SIZE
	definition = canonical
	display = Rect2(inset, dimensions)
	projection_zoom = next_zoom
	camera.position = world / 2.0
	camera.zoom = next_zoom*raster_scale
	camera.make_current()
	camera.force_update_scroll()
	return true

func field_to_view(point: Vector2) -> Vector2:
	return display.position + point * projection_zoom

func view_to_field(point: Vector2) -> Vector2:
	return (point - display.position) / projection_zoom

func contains_field_point(point: Vector2) -> bool:
	return definition != null and point.is_finite() and definition.field_rect().has_point(point)

func contains_view_point(point: Vector2) -> bool:
	return point.is_finite() and display.has_point(point) and contains_field_point(view_to_field(point))

func project_rect(rect: Rect2) -> Rect2:
	return Rect2(field_to_view(rect.position), rect.size * projection_zoom)

func get_hud_geometry() -> Dictionary:
	if definition == null:
		return {}
	var towers := PackedFloat32Array()
	for x in definition.tower_centers():
		towers.append(field_to_view(Vector2(x, 0)).x)
	return {"display": display, "front": project_rect(definition.front_field_rect()), "wall": project_rect(definition.wall_rect()), "cap": project_rect(definition.cap_rect()), "band": project_rect(definition.bottom_band_rect()), "castle": project_rect(definition.castle_rect()), "towers": towers}
