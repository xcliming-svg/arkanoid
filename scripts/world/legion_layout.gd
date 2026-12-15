extends RefCounted
## V1 §16.1: three strips, quota, reserved cells, deterministic role placement.
const Catalog = preload("res://scripts/world/enemy_catalog.gd")
const Definition = preload("res://scripts/world/enemy_definition.gd")
const Stats = preload("res://scripts/world/enemy_variant.gd")
const CELL := 32
const CODES := ["M","W","V","L","R","H","G","X","Z"]
const CENTER_ORDER := [1,0,2]
const VARIANT_ORDER := {"B":0,"E":1,"S":2,"N":3}

static func _less(a: Array, b: Array) -> bool:
	for i in range(mini(a.size(), b.size())):
		if a[i] != b[i]:
			return a[i] < b[i]
	return a.size() < b.size()

static func _score(code: String, squad: int, x: int, y: int, w: int, depth: int) -> float:
	var u := absf(x - (w - 1) / 2.0) / maxf((w - 1) / 2.0, 1.0)
	match code:
		"V":
			var front := depth - 1 - roundi((depth - 1) * (0.28 * u + (0.0 if squad == 1 else 0.23)))
			return (100.0 if y > front else 0.0) + 3.0 * absf(y - front) + u
		"X":
			var c: float = [0.25,0.50,0.75][squad] * (depth - 1)
			return 3.0 * absf(y - c) + 0.25 * absf(sin((x + 1) * PI / (w + 1)) - 0.5)
		"G":
			return (3.0 if (x + 2 * y + squad) % 3 == 0 else 0.0) + 0.03 * y + 0.001 * x
	return 0.0

static func _role(d: Definition) -> int:
	if d.attack_mode == "support":
		return 0
	if d.attack_mode == "melee" and d.innate_barrier_ratio > 0:
		return 1
	if d.attack_mode == "ranged":
		return 2
	if d.role in ["charge","evade"]:
		return 3
	return 4 if d.h0 >= 3 else 5

static func _role_key(code: String, role: int, slot: Dictionary, depth: int) -> Array:
	var y: int = slot.y
	var squad: int = slot.squad
	var x: int = slot.x
	var preferred := 0
	if role == 0 and code in ["H","Z"]:
		preferred = 0 if squad == 1 else 1
	elif role == 3 and code in ["V","X"]:
		preferred = 0 if ((squad == 1) == (code == "V")) else 1
	var vertical := float(y)
	if role in [1,3,4]:
		vertical = -float(y)
	elif role == 5:
		vertical = absf(y - (depth - 1) / 2.0)
	return [preferred,vertical,squad,y,x]

static func build(request: Dictionary, field_width: int) -> Dictionary:
	var code: String = request.get("formation", "")
	var widths: Array = request.get("widths", [])
	var depth: int = request.get("depth", 0)
	var cells: int = request.get("nominal_cells", 0)
	var specs: Array = request.get("unit_specs", [])
	if not code in CODES or widths.size() != 3 or depth <= 0 or cells <= 0 or specs.is_empty() or field_width % CELL != 0:
		return {}
	for w: Variant in widths:
		if not w is int or w <= 0:
			return {}
	var total_width: int = widths[0] + widths[1] + widths[2] + 2
	if (total_width + 2) * CELL > field_width or cells > (total_width - 2) * depth:
		return {}
	var total_slots := (total_width - 2) * depth
	var quota: Array[int] = []
	var remainders: Array = []
	var assigned := 0
	for i in range(3):
		var exact := float(cells * int(widths[i]) * depth) / total_slots
		var whole := floori(exact)
		quota.append(whole)
		assigned += whole
		remainders.append([-(exact - whole), CENTER_ORDER.find(i), i])
	remainders.sort_custom(_less)
	for i in range(cells - assigned):
		quota[remainders[i][2]] += 1
	for i in range(3):
		if quota[i] <= 0 or quota[i] > int(widths[i]) * depth:
			return {}
	var units: Array[Dictionary] = []
	var actual_cells := 0
	var definitions: Dictionary = {}
	for spec: Variant in specs:
		if not spec is Array or spec.size() != 4 or not spec[0] is int or not spec[1] is String or not spec[2] is int or not spec[3] is int:
			return {}
		var id: int = spec[0]
		var variant: String = spec[1]
		var size: int = spec[2]
		var count: int = spec[3]
		if not VARIANT_ORDER.has(variant) or count <= 0 or count > cells:
			return {}
		var stats := Stats.calculate(id, request.get("stage", 0), request.get("phase", 0), variant, size)
		if stats.is_empty():
			return {}
		if not definitions.has(id):
			definitions[id] = Catalog.get_definition(id)
		var k := floori(float(size) / CELL)
		actual_cells += k * k * count
		for n in range(count):
			units.append({"id":id,"variant":variant,"size":size,"k":k,"role":_role(definitions[id]),"ordinal":units.size()})
	if actual_cells != cells:
		return {}
	var large: Array[Dictionary] = []
	var small: Array[Dictionary] = []
	for unit in units:
		if unit.k > 1:
			large.append(unit)
		else:
			small.append(unit)
	large.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return _less([-a.k,VARIANT_ORDER[a.variant],a.id,a.ordinal],[-b.k,VARIANT_ORDER[b.variant],b.id,b.ordinal]))
	small.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return _less([0 if code == "M" else a.role,a.id,a.ordinal],[0 if code == "M" else b.role,b.id,b.ordinal]))
	var occupied: Array[Dictionary] = [{},{},{}]
	var used: Array[int] = [0,0,0]
	var placed: Array[Dictionary] = []
	for unit in large:
		var best: Dictionary = {}
		var best_key: Array = []
		var k: int = unit.k
		for squad in CENTER_ORDER:
			var w: int = widths[squad]
			if used[squad] + k * k > quota[squad]:
				continue
			for y in range(depth - k + 1):
				for x in range(w - k + 1):
					var free := true
					var score := 0.0
					for dy in range(k):
						for dx in range(k):
							if occupied[squad].has(Vector2i(x+dx,y+dy)):
								free = false
							score += _score(code,squad,x+dx,y+dy,w,depth)
					if not free:
						continue
					var back: bool = unit.role in [0,2]
					var key: Array = [0 if unit.variant != "B" or squad == 1 else 1,score / (k*k) + 0.01 * (y if back else -y),CENTER_ORDER.find(squad),y,x]
					if best.is_empty() or _less(key,best_key):
						best = {"squad":squad,"x":x,"y":y}
						best_key = key
		if best.is_empty():
			return {}
		var sq: int = best.squad
		for dy in range(k):
			for dx in range(k):
				occupied[sq][Vector2i(best.x+dx,best.y+dy)] = true
		used[sq] += k*k
		placed.append(_place(unit,best))
	var slots: Array[Dictionary] = []
	for squad in range(3):
		var candidates: Array[Dictionary] = []
		for y in range(depth):
			for x in range(widths[squad]):
				if not occupied[squad].has(Vector2i(x,y)):
					candidates.append({"squad":squad,"x":x,"y":y,"score":_score(code,squad,x,y,widths[squad],depth)})
		candidates.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return _less([a.score,-a.y,a.x],[b.score,-b.y,b.x]))
		for n in range(quota[squad] - used[squad]):
			slots.append(candidates[n])
	if slots.size() != small.size():
		return {}
	for unit in small:
		var best_index := 0
		var best_key: Array = []
		for i in range(slots.size()):
			var slot := slots[i]
			var key: Array = [slot.squad,slot.y,slot.x] if code == "M" else _role_key(code,unit.role,slot,depth)
			if i == 0 or _less(key,best_key):
				best_index = i
				best_key = key
		placed.append(_place(unit,slots[best_index]))
		slots.remove_at(best_index)
	var offset := floori((float(field_width) / CELL - total_width) / 2.0) * CELL
	var starts: Array[int] = [offset,offset+(int(widths[0])+1)*CELL,offset+(int(widths[0])+int(widths[1])+2)*CELL]
	var mirror: bool = (int(request.get("seed",0)) & 1) == 1 and code != "X" and widths[0] == widths[2]
	for unit in placed:
		if mirror:
			unit.squad = 2 - int(unit.squad)
			unit.x = int(widths[unit.squad]) - int(unit.x) - int(unit.k)
		unit["rect"] = Rect2(starts[unit.squad]+int(unit.x)*CELL,int(unit.y)*CELL,unit.size,unit.size)
	if mirror:
		quota.reverse()
	var strips: Array[Rect2] = []
	for i in range(3):
		strips.append(Rect2(starts[i],0,int(widths[i])*CELL,depth*CELL))
	return {"units":placed,"strips":strips,"quota":quota,"depth_px":depth*CELL,"nominal_cells":cells,"formation":code}

static func _place(unit: Dictionary, slot: Dictionary) -> Dictionary:
	var out := unit.duplicate()
	out["squad"] = slot.squad
	out["x"] = slot.x
	out["y"] = slot.y
	return out
