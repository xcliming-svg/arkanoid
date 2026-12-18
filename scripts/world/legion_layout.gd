extends RefCounted

static func other(layout: String) -> String:
	return layout[0] + ("1" if layout[1]=="0" else "0")

static func roll(seed: int, stage: int, at_s: int) -> int:
	var r := 0
	var bytes := ("%d:%d:%d" % [seed,stage,at_s]).sha256_buffer()
	for i in range(8):
		r = (r*256+bytes[i])%100
	return r

static func expand(w: Dictionary, key: String, shapes: Dictionary, width: int, bottom: int) -> Dictionary:
	if not shapes.get(key) is Array:
		return {}
	var placements: Array[Dictionary] = []
	var composition := {}
	var depth := 0.0
	var cells := 0
	var special := key[0] in ["S","E"]
	var used := {}
	var center_count := 0
	for point: Variant in shapes[key]:
		if not point is Array or point.size() != 3 or not point[2] is String:
			return {}
		for i in range(2):
			if typeof(point[i]) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(point[i]) or point[i] < 0:
				return {}
		var slot: String = point[2]
		if not w.slots.has(slot):
			continue
		used[slot] = true
		var dx := float(point[0])
		var y := float(point[1])
		var role := key[0] if special and slot == "c" else "N"
		var size := 32 if role == "N" else 64
		if size == 64:
			center_count += 1
			if dx != 0:
				return {}
		var id := int(w.slots[slot])
		var label := role + str(id)
		for side: int in ([0] if dx == 0 else [-1,1]):
			var r := Rect2(width*0.5+dx*side-size*0.5,y,size,size)
			if r.position.x < 0 or r.end.x > width or r.end.y > bottom:
				return {}
			for prior in placements:
				if r.intersects(prior.rect):
					return {}
			depth = maxf(depth,r.end.y)
			cells += 4 if size==64 else 1
			composition[label] = int(composition.get(label,0))+1
			placements.append({"id":id,"variant":role,"size":size,"rect":r,"squad":0,"x":r.position.x,"y":y,"pair":placements.size()-int(side==1),"side":side,"role_slot":slot})
	if placements.is_empty() or used.size()!=w.slots.size() or center_count != int(special):
		return {}
	var fronts: Array[int] = []
	for i in placements.size():
		if placements[i].rect.end.y == depth:
			fronts.append(i)
	return {"units":placements,"nominal_cells":cells,"composition":composition,"depth_px":depth,"front_indices":fronts,"initial_count":placements.size(),"strips":[Rect2(0,0,width,bottom)]}
