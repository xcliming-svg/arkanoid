extends "res://scripts/legion/spatial_grid.gd"
## Experimental incremental uniform grid. Only body membership is replaced.
## Center index and exact narrow phase are inherited unchanged.
## Stable UIDs map to recyclable dense slots; each occupied cell owns a
## doubly linked list of recyclable membership nodes. No entity cap here.
var _domain := Rect2i(-8,-8,48,32)
var _heads := PackedInt32Array()
var _slot_by_uid: Dictionary = {}
var _uids := PackedInt64Array()
var _rects: Array[Rect2] = []
var _rect_cells: Array[Rect2i] = []
var _members: Array[PackedInt32Array] = []
var _free_slots := PackedInt32Array()
var _next := PackedInt32Array()
var _prev := PackedInt32Array()
var _owner := PackedInt32Array()
var _coords: Array[Vector2i] = []
var _free_nodes := PackedInt32Array()
var _visit := PackedInt64Array()
var _epoch := 0

func _init() -> void:
	_heads.resize(_domain.size.x * _domain.size.y)
	_heads.fill(-1)

func clear() -> void:
	super.clear()
	_slot_by_uid.clear()
	_uids.clear()
	_rects.clear()
	_rect_cells.clear()
	_members.clear()
	_free_slots.clear()
	_next.clear()
	_prev.clear()
	_owner.clear()
	_coords.clear()
	_free_nodes.clear()
	_visit.clear()
	_epoch = 0
	_domain = Rect2i(-8,-8,48,32)
	_heads.resize(_domain.size.x * _domain.size.y)
	_heads.fill(-1)

func _index(cell: Vector2i) -> int:
	return (cell.y - _domain.position.y) * _domain.size.x + cell.x - _domain.position.x

func _ensure_domain(coverage: Rect2i) -> void:
	if _domain.encloses(coverage):
		return
	var old := _domain
	var old_heads := _heads
	_domain = old.merge(coverage)
	_heads = PackedInt32Array()
	_heads.resize(_domain.size.x * _domain.size.y)
	_heads.fill(-1)
	for y: int in range(old.position.y, old.end.y):
		for x: int in range(old.position.x, old.end.x):
			_heads[_index(Vector2i(x,y))] = old_heads[(y-old.position.y)*old.size.x+x-old.position.x]

func _allocate_slot(id: int) -> int:
	var slot: int
	if _free_slots.is_empty():
		slot = _uids.size()
		_uids.append(id)
		_rects.append(Rect2())
		_rect_cells.append(Rect2i())
		_members.append(PackedInt32Array())
		_visit.append(0)
	else:
		slot = _free_slots[-1]
		_free_slots.resize(_free_slots.size()-1)
		_uids[slot] = id
		_visit[slot] = 0
	_slot_by_uid[id] = slot
	return slot

func _link(slot: int, cell: Vector2i) -> int:
	var node: int
	if _free_nodes.is_empty():
		node = _owner.size()
		_owner.append(slot)
		_coords.append(cell)
		_next.append(-1)
		_prev.append(-1)
	else:
		node = _free_nodes[-1]
		_free_nodes.resize(_free_nodes.size()-1)
		_owner[node] = slot
		_coords[node] = cell
	var index := _index(cell)
	var head := _heads[index]
	_prev[node] = -1
	_next[node] = head
	if head != -1:
		_prev[head] = node
	_heads[index] = node
	return node

func _unlink(node: int) -> void:
	var before := _prev[node]
	var after := _next[node]
	if before == -1:
		_heads[_index(_coords[node])] = after
	else:
		_next[before] = after
	if after != -1:
		_prev[after] = before
	_owner[node] = -1
	_free_nodes.append(node)

func erase(id: int) -> void:
	var slot: int = _slot_by_uid.get(id,-1)
	if slot == -1:
		return
	for node: int in _members[slot]:
		_unlink(node)
	_members[slot] = PackedInt32Array()
	_slot_by_uid.erase(id)
	_free_slots.append(slot)
	_erase_center(id)

func put(id: int, rect: Rect2) -> void:
	var coverage := _cell_rect(rect)
	var slot: int = _slot_by_uid.get(id,-1)
	if slot != -1 and _rect_cells[slot] == coverage:
		_rects[slot] = rect
		_put_center(id,rect)
		return
	var old := Rect2i()
	if slot == -1:
		slot = _allocate_slot(id)
	else:
		old = _rect_cells[slot]
		# Reference grid re-inserts the center when body coverage changes.
		# Preserve center bucket iteration order for the existing aura path.
		_erase_center(id)
	_ensure_domain(coverage)
	var members := PackedInt32Array()
	for node: int in _members[slot]:
		if coverage.has_point(_coords[node]):
			members.append(node)
		else:
			_unlink(node)
	for y: int in range(coverage.position.y,coverage.end.y):
		for x: int in range(coverage.position.x,coverage.end.x):
			var cell := Vector2i(x,y)
			if not old.has_point(cell):
				members.append(_link(slot,cell))
	_members[slot] = members
	_rects[slot] = rect
	_rect_cells[slot] = coverage
	_put_center(id,rect)

func query(rect: Rect2, sort_ids: bool = true) -> Array[int]:
	var result: Array[int] = []
	var coverage := _cell_rect(rect).intersection(_domain)
	_epoch += 1
	for y: int in range(coverage.position.y,coverage.end.y):
		var index := (y-_domain.position.y)*_domain.size.x+coverage.position.x-_domain.position.x
		for x: int in range(coverage.size.x):
			var node := _heads[index+x]
			while node != -1:
				var slot := _owner[node]
				if _visit[slot] != _epoch:
					_visit[slot] = _epoch
					if rect.intersects(_rects[slot]):
						result.append(_uids[slot])
				node = _next[node]
	if sort_ids:
		result.sort()
	return result

func vacant(rect: Rect2, except_id: int = -1) -> bool:
	var coverage := _cell_rect(rect).intersection(_domain)
	var except: int = _slot_by_uid.get(except_id,-1)
	for y: int in range(coverage.position.y,coverage.end.y):
		var index := (y-_domain.position.y)*_domain.size.x+coverage.position.x-_domain.position.x
		for x: int in range(coverage.size.x):
			var node := _heads[index+x]
			while node != -1:
				var slot := _owner[node]
				if slot != except and rect.intersects(_rects[slot]):
					return false
				node = _next[node]
	return true

func clip_axis(rect: Rect2, amount: float, axis: int, except_id: int, obstacles: Array[Rect2]) -> float:
	if is_zero_approx(amount):
		return 0.0
	var swept := rect
	swept.position[axis] = rect.end[axis] if amount > 0.0 else rect.position[axis] + amount
	swept.size[axis] = absf(amount)
	var coverage := _cell_rect(swept).intersection(_domain)
	var allowed := amount
	var except: int = _slot_by_uid.get(except_id,-1)
	for y: int in range(coverage.position.y,coverage.end.y):
		var index := (y-_domain.position.y)*_domain.size.x+coverage.position.x-_domain.position.x
		for x: int in range(coverage.size.x):
			var node := _heads[index+x]
			while node != -1:
				var slot := _owner[node]
				if slot != except:
					var other := _rects[slot]
					if swept.intersects(other):
						allowed = _clip_one(rect,other,allowed,axis)
						if is_zero_approx(allowed):
							return 0.0
				node = _next[node]
	for other: Rect2 in obstacles:
		if swept.intersects(other):
			allowed = _clip_one(rect,other,allowed,axis)
			if is_zero_approx(allowed):
				return 0.0
	return allowed

func storage_stats() -> Dictionary:
	return {"cells":_heads.size(),"live_slots":_slot_by_uid.size(),"slot_capacity":_uids.size(),"live_memberships":_owner.size()-_free_nodes.size(),"membership_capacity":_owner.size(),"free_slots":_free_slots.size()}
