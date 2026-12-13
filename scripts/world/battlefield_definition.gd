extends Resource
class_name BattlefieldDefinition

const IDS: Array[StringName] = [&"spring", &"summer", &"autumn", &"winter"]
const CELL := 32
const CAP_HEIGHT := 22
const CASTLE_MARGIN := 36

@export var id: StringName
@export var world_size: Vector2i
@export var cell_size: int = CELL
@export var wall_top: int
@export var wall_bottom: int

func is_valid() -> bool:
	return id in IDS and world_size.x > 0 and world_size.y > 0 and cell_size == CELL \
		and wall_top >= CASTLE_MARGIN and wall_top < wall_bottom and wall_bottom < world_size.y \
		and wall_top + CAP_HEIGHT <= wall_bottom and world_size.x % CELL == 0 and wall_top % CELL == 0

static func validate_catalog(resources: Array) -> Dictionary:
	var result: Dictionary = {}
	if resources.size() != IDS.size():
		return {}
	for candidate in resources:
		if not candidate is BattlefieldDefinition or not candidate.is_valid() or result.has(candidate.id):
			return {}
		result[candidate.id] = candidate
	return result

static func load_definition(value: Variant) -> BattlefieldDefinition:
	if not (value is String or value is StringName) or not StringName(value) in IDS:
		return null
	var resources: Array = []
	for key in IDS:
		var path: String = "res://data/battlefields/%s.tres" % key
		if not ResourceLoader.exists(path):
			return null
		var resource := ResourceLoader.load(path) as BattlefieldDefinition
		if resource == null or resource.id != key:
			return null
		resources.append(resource)
	return validate_catalog(resources).get(StringName(value)) as BattlefieldDefinition

func field_rect() -> Rect2:
	return Rect2(Vector2.ZERO, Vector2(world_size))

func front_field_rect() -> Rect2:
	return Rect2(0, 0, world_size.x, wall_top)

func enemy_stop_y() -> int:
	return wall_top - 2 * cell_size

func enemy_field_rect() -> Rect2:
	return Rect2(0, 0, world_size.x, enemy_stop_y())

func launch_zone_rect() -> Rect2:
	return Rect2(0, enemy_stop_y(), world_size.x, 2 * cell_size)

## V5 requires the battlefield to supply the blockade line. Preserve the
## existing midpoint trial geometry without treating it as approved balance.
func blockade_line_y() -> float:
	return float(enemy_stop_y()) * 0.5

func max_enemy_center_y(extent_bottom: float, attack_range: float = 64.0) -> float:
	return float(wall_top) - maxf(float(2 * cell_size), attack_range) - extent_bottom

func wall_rect() -> Rect2:
	return Rect2(0, wall_top, world_size.x, wall_bottom - wall_top)

func cap_rect() -> Rect2:
	return Rect2(0, wall_top, world_size.x, CAP_HEIGHT)

func bottom_band_rect() -> Rect2:
	return Rect2(0, wall_bottom, world_size.x, world_size.y - wall_bottom)

func castle_rect() -> Rect2:
	return Rect2(0, wall_top - CASTLE_MARGIN, world_size.x, wall_bottom - wall_top + CASTLE_MARGIN)

func tower_centers() -> PackedInt32Array:
	var centers := PackedInt32Array()
	for x: int in [32, 288, 736, 992]:
		centers.append(roundi(x * world_size.x / 1024.0))
	return centers

@warning_ignore("integer_division")
func grid_size() -> Vector2i:
	return Vector2i(world_size.x / CELL, wall_top / CELL)
