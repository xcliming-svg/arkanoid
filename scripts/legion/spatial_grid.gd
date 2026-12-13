extends RefCounted
## Broad phase: every occupied cell is indexed, including negative spawn rows.
const CELL := 64.0
var _cells: Dictionary = {}
var _bounds: Dictionary = {}
var _coverage: Dictionary = {}
# A second single-cell index for exact center-distance support queries.
var _centers: Dictionary = {}
var _center_keys: Dictionary = {}
# Shared immutable empty bucket: no per-cell empty Dictionary allocation.
var _empty_bucket: Dictionary = {}

func clear() -> void:
	_cells.clear()
	_bounds.clear()
	_coverage.clear()
	_centers.clear()
	_center_keys.clear()

func _cell_rect(rect: Rect2) -> Rect2i:
	var lo := Vector2i(floori(rect.position.x / CELL), floori(rect.position.y / CELL))
	# Half-open coverage. A fixed epsilon can omit a thin overlap across a
	# cell boundary. ceil(end / CELL) - 1 excludes only exact touching.
	var hi := Vector2i(ceili(rect.end.x / CELL) - 1, ceili(rect.end.y / CELL) - 1)
	return Rect2i(lo, hi.max(lo) - lo + Vector2i.ONE)

func erase(id: int) -> void:
	if not _bounds.has(id):
		return
	var coverage: Rect2i = _coverage[id]
	for y: int in range(coverage.position.y, coverage.end.y):
		for x: int in range(coverage.position.x, coverage.end.x):
			var cell := Vector2i(x, y)
			var bucket: Dictionary = _cells[cell]
			bucket.erase(id)
			if bucket.is_empty():
				_cells.erase(cell)
	_bounds.erase(id)
	_coverage.erase(id)
	_erase_center(id)

func put(id: int, rect: Rect2) -> void:
	var coverage := _cell_rect(rect)
	if _bounds.has(id) and _coverage[id] == coverage:
		_bounds[id] = rect
		_put_center(id, rect)
		return
	erase(id)
	_bounds[id] = rect
	_coverage[id] = coverage
	_put_center(id, rect)
	for y: int in range(coverage.position.y, coverage.end.y):
		for x: int in range(coverage.position.x, coverage.end.x):
			var cell := Vector2i(x, y)
			if not _cells.has(cell):
				_cells[cell] = {}
			_cells[cell][id] = true

func query(rect: Rect2, sort_ids: bool = true) -> Array[int]:
	var found: Dictionary = {}
	var coverage := _cell_rect(rect)
	for y: int in range(coverage.position.y, coverage.end.y):
		for x: int in range(coverage.position.x, coverage.end.x):
			for id: int in _cells.get(Vector2i(x, y), _empty_bucket):
				if not found.has(id) and rect.intersects(_bounds[id]):
					found[id] = true
	var result: Array[int] = []
	result.assign(found.keys())
	if sort_ids:
		result.sort()
	return result

func vacant(rect: Rect2, except_id: int = -1) -> bool:
	var coverage := _cell_rect(rect)
	for y: int in range(coverage.position.y, coverage.end.y):
		for x: int in range(coverage.position.x, coverage.end.x):
			for id: int in _cells.get(Vector2i(x, y), _empty_bucket):
				if id != except_id and rect.intersects(_bounds[id]):
					return false
	return true

## Exact axis sweep against occupied rectangles. Conservative 0.001px separation
## prevents floating-point overlap; the index is queried only once per move.
static func _clip_one(rect: Rect2, other: Rect2, amount: float, axis: int) -> float:
	var cross := 1 - axis
	if rect.position[cross] >= other.end[cross] or rect.end[cross] <= other.position[cross]:
		return amount
	if rect.intersects(other):
		return 0.0
	if amount > 0.0 and other.position[axis] >= rect.end[axis]:
		return minf(amount, maxf(0.0, other.position[axis] - rect.end[axis] - 0.001))
	if amount < 0.0 and other.end[axis] <= rect.position[axis]:
		return maxf(amount, minf(0.0, other.end[axis] - rect.position[axis] + 0.001))
	return amount

func clip_axis(rect: Rect2, amount: float, axis: int, except_id: int, obstacles: Array[Rect2]) -> float:
	if is_zero_approx(amount):
		return 0.0
	# Entries are non-overlapping at the start of each valid move. The only new
	# occupied area is the leading strip, not the entire swept body.
	var swept := rect
	swept.position[axis] = rect.end[axis] if amount > 0.0 else rect.position[axis] + amount
	swept.size[axis] = absf(amount)
	var coverage := _cell_rect(swept)
	var allowed := amount
	for y: int in range(coverage.position.y, coverage.end.y):
		for x: int in range(coverage.position.x, coverage.end.x):
			for id: int in _cells.get(Vector2i(x, y), _empty_bucket):
				if id == except_id:
					continue
				var other: Rect2 = _bounds[id]
				if swept.intersects(other):
					allowed = _clip_one(rect, other, allowed, axis)
					if is_zero_approx(allowed):
						return 0.0
	for other: Rect2 in obstacles:
		if swept.intersects(other):
			allowed = _clip_one(rect, other, allowed, axis)
			if is_zero_approx(allowed):
				return 0.0
	return allowed

func _erase_center(id: int) -> void:
	if not _center_keys.has(id):
		return
	var key: Vector2i = _center_keys[id]
	var bucket: Dictionary = _centers[key]
	bucket.erase(id)
	if bucket.is_empty():
		_centers.erase(key)
	_center_keys.erase(id)

func _put_center(id: int, rect: Rect2) -> void:
	# Enemy bounds are a square body plus possible positive-Y shield extent.
	var center := rect.position + Vector2.ONE * rect.size.x * 0.5
	var key := Vector2i(floori(center.x / CELL), floori(center.y / CELL))
	if _center_keys.has(id) and _center_keys[id] == key:
		return
	_erase_center(id)
	if not _centers.has(key):
		_centers[key] = {}
	_centers[key][id] = true
	_center_keys[id] = key

func center_coverage(rect: Rect2) -> Rect2i:
	# Center-radius queries include both endpoints; the caller tests distance.
	var lo := Vector2i(floori(rect.position.x / CELL), floori(rect.position.y / CELL))
	var hi := Vector2i(floori(rect.end.x / CELL), floori(rect.end.y / CELL))
	return Rect2i(lo, hi.max(lo) - lo + Vector2i.ONE)

func query_centers_in_cells(coverage: Rect2i) -> Array[int]:
	var result: Array[int] = []
	for y: int in range(coverage.position.y, coverage.end.y):
		for x: int in range(coverage.position.x, coverage.end.x):
			for id: int in _centers.get(Vector2i(x, y), _empty_bucket):
				result.append(id)
	return result

func query_centers(rect: Rect2, sort_ids: bool = true) -> Array[int]:
	var result := query_centers_in_cells(center_coverage(rect))
	if sort_ids:
		result.sort()
	return result
