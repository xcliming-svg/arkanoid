extends RefCounted
## Compact requests are independent of the active entity cap. No request is silently discarded.
const Schedule = preload("res://scripts/legion/spawn_schedule.gd")
const Catalog = preload("res://scripts/legion/legion_catalog.gd")
const Unit = preload("res://scripts/legion/enemy_state.gd")
const Grid = preload("res://scripts/legion/spatial_grid.gd")
const GAP := 4.0 # Trial normal spacing; G uses 12px from design.
var schedule := Schedule.new()
var catalog: Catalog
var stage: Dictionary
var field: BattlefieldDefinition
var rng := RandomNumberGenerator.new()
var pending: Array[Dictionary] = []
var groups: Dictionary = {}
var seen: Dictionary = {}
var requested: int = 0
var admitted: int = 0
var expired: int = 0
var requested_enhanced: int = 0
var admitted_enhanced: int = 0
var expired_enhanced: int = 0
var peak_pending: int = 0
var longest_wait: float = 0.0
var _serial: int = 0
var _group_serial: int = 0
var cap: int
var ended: bool = false
# Optional campaign diagnostics; never consulted by simulation decisions.
var diagnostic_enabled := false
var diagnostic_counts: Dictionary = {}
# Test-only candidate until matched-seed campaign evidence supports adoption.
# Strict row-head admission remains the product default.
var admit_free_slots := false
# Test-only bounded physical staging behind the existing rearmost troop.
# Zero keeps the product entrance unchanged.
var staging_depth := 0.0
# Independent Z geometry trial: enhanced non-shield melee forms the flank.
var z_two_front := false
# Trial: H outer melee columns and Z narrow independent flank columns.
var hz_columns := false
# Independent entrance trial: up to four planned rows may advance through
# disjoint x lanes. No earlier waiting footprint in the same lane is bypassed.
var lane_rows := false
# Trial: complete Z row planning and at most two regular packets in disjoint lanes.
var z_stream_rows := false
const ROW_LOOKAHEAD := 4

func trace_add(key: String, amount: float = 1.0) -> void:
	if diagnostic_enabled:
		diagnostic_counts[key] = float(diagnostic_counts.get(key, 0.0)) + amount

func configure(source: Catalog, definition: BattlefieldDefinition, id: int, seed_value: int) -> void:
	catalog = source
	stage = catalog.stage(id)
	field = definition
	cap = Catalog.CAPS[Catalog.SEASONS.find(stage.season)]
	rng.seed = seed_value
	schedule.configure(stage)

func _role_priority(t: Dictionary, formation: String = "R") -> int:
	var e: Dictionary = catalog.enemies[int(t.enemy_id)]
	if formation == "X":
		return 0 if e.role in ["돌격", "회피"] else 1
	if e.role in ["방패", "보호막"] and e.action.attack_kind != "ranged":
		return 0
	if e.action.attack_kind == "support":
		return 3
	if e.action.attack_kind == "ranged":
		return 2
	# R/H/Z distinguish heavy infantry from the ordinary melee middle row.
	if formation in ["R", "H", "Z"] and e.role == "일반" and float(e.hp) >= 45.0:
		return 0
	return 1

func _row_band(t: Dictionary, formation: String) -> int:
	if z_two_front and formation=="Z" and bool(t.enhanced):
		var e: Dictionary = catalog.enemies[int(t.enemy_id)]
		if e.action.attack_kind=="melee" and not e.role in ["방패","보호막"]:
			return 1
	var role := _role_priority(t,formation)
	if formation == "L":
		return 0 if role == 0 else 1
	if formation == "Z" and role == 1 and bool(t.enhanced):
		# Existing enhanced melee troops, not additional fabricated troops.
		return 1
	if formation == "Z" and role == 1:
		return 2
	if formation == "Z" and role >= 2:
		return role + 1
	return role

func request_until(elapsed: float) -> void:
	if ended:
		return
	for event: Dictionary in schedule.drain_until(elapsed):
		var elite: Array[Dictionary] = []
		var regular: Array[Dictionary] = []
		for item: Dictionary in event.troops:
			var key: String = item.key
			if seen.has(key):
				continue
			seen[key] = true
			requested += int(item.count)
			if item.enhanced:
				requested_enhanced += int(item.count)
			if item.once and item.enhanced:
				elite.append(item)
			else:
				regular.append(item)
		if not elite.is_empty():
			_reserve(event, elite, true)
		if not regular.is_empty():
			_reserve(event, regular, false)
	peak_pending = maxi(peak_pending, remaining())

func _reserve(event: Dictionary, items: Array[Dictionary], priority: bool) -> void:
	var troops: Array[Dictionary] = items.duplicate(true)
	var formation: String = event.formation
	if formation in ["L", "R", "H", "X", "Z"]:
		# Stable insertion sort; original ordering retained for same role.
		for i: int in range(1, troops.size()):
			var item: Dictionary = troops[i]
			var j := i
			while j > 0 and _row_band(troops[j - 1],formation) > _row_band(item,formation):
				troops[j] = troops[j - 1]
				j -= 1
			troops[j] = item
	var total := 0
	for t: Dictionary in troops:
		total += int(t.count)
	_group_serial += 1
	var group_id := _group_serial
	groups[group_id] = {"formation": formation, "initial": total, "remaining": total, "pending": total, "state": "QUEUED", "front": [], "front_lost": false}
	var packet := {"id": group_id, "at": int(event.at), "formation": formation, "troops": troops, "item": 0, "offset": 0, "remaining": total, "row_index": 0, "row": [], "priority": priority, "bias": rng.randf_range(-1.0, 1.0)}
	if z_two_front and formation=="Z":
		var defenders := 0
		for t: Dictionary in troops:
			if _row_band(t,formation)==0:
				defenders+=int(t.count)
		packet["defensive_row_count"]=ceili(float(defenders)/2.0)
	if priority:
		var index := 0
		while index < pending.size() and pending[index].priority:
			index += 1
		pending.insert(index, packet)
	else:
		pending.append(packet)

func remaining() -> int:
	return requested - admitted - expired

func _width_ratio(formation: String) -> float:
	match formation:
		"M": return 0.48
		"G": return 0.65
		"W", "L", "Z": return 0.95
		_: return 0.80

func _next_row(packet: Dictionary) -> void:
	if not packet.row.is_empty() or int(packet.remaining) == 0:
		return
	var width := float(field.world_size.x)
	var formation: String = packet.formation
	var band := _row_band(packet.troops[int(packet.item)],formation)
	var available := width * _width_ratio(formation)
	# Trial geometry: two defensive rows when the Z roster supplies them;
	# narrow central H support / X holding rows, wider flank groups.
	if formation == "Z" and band == 0:
		available = width * (0.95 if z_two_front else 0.48)
	elif formation == "H" and band == 3:
		available = width * (0.20 if hz_columns else 0.48)
	if hz_columns and formation=="H" and band==2:
		available=width*0.95
	if hz_columns and formation=="Z" and band==1:
		available=width*0.44
	elif formation == "X" and band == 1:
		available = width * 0.48
	var gap := 12.0 if formation == "G" else GAP
	var row: Array[Dictionary] = []
	var used := 0.0
	while int(packet.item) < packet.troops.size():
		var item: Dictionary = packet.troops[int(packet.item)]
		var size := float(item.size_px)
		# Distinct role rows keep shield/heavy front troops in front of
		# ranged and support troops instead of placing them side by side.
		var front_limit := z_two_front and formation=="Z" and band==0 and row.size()>=int(packet.get("defensive_row_count",0))
		if not row.is_empty() and (front_limit or used + gap + size > available or (formation == "M" and row[0].troop.enemy_id != item.enemy_id) or (formation in ["L","R","H","X","Z"] and _row_band(item,formation) != band)):
			break
		var left := used + (gap if not row.is_empty() else 0.0)
		row.append({"troop": item, "x": left + size * 0.5, "size": size})
		used = left + size
		packet.offset = int(packet.offset) + 1
		if int(packet.offset) == int(item.count):
			packet.offset = 0
			packet.item = int(packet.item) + 1
	var start := (width - used) * (0.5 + float(packet.bias) * 0.25)
	var flanks := (formation == "H" and (band == 1 or (hz_columns and band==0))) or (formation == "X" and band == 0) or (formation == "Z" and band == 1)
	if formation == "V" or (formation == "H" and band == 3) or (formation == "X" and band == 1) or (hz_columns and formation=="Z" and band==0):
		start = (width - used) * 0.5
	var left_count := ceili(float(row.size()) * 0.5)
	var side_gap := maxf(0.0,(width - used) * 0.75)
	if hz_columns and flanks and formation in ["H","Z"]:
		# Preserve a real central lane between the two outer groups.
		side_gap=maxf(0.0,width-used-2.0*GAP)
	if flanks:
		start = (width - used - side_gap) * 0.5
	for index: int in range(row.size()):
		var slot: Dictionary = row[index]
		var x := start + float(slot.x)
		# The entire occupied footprint, including the front shield, starts
		# outside the field. First overlap must be caused by real movement.
		var y := -float(slot.size)*0.5
		var action: Dictionary=catalog.enemies[int(slot.troop.enemy_id)].action
		if float(action.get("shield_ratio",0.0))>0.0:
			y-=float(slot.size)*Unit.SHIELD_DEPTH_RATIO
		var lane := 0
		if flanks:
			lane = -1 if index < left_count else 1
			if index >= left_count:
				x += side_gap
			# A singleton alternates flanks by row; no empty synthetic unit.
			if row.size() == 1 and int(packet.row_index) % 2 == 1:
				x += side_gap
				lane = 1
		var norm := (x - width * 0.5) / (width * 0.5)
		match formation:
			"V": y -= absf(norm) * 48.0
			"X":
				if lane != 0:
					y -= (1.0 + sin(norm * PI * 2.0 + float(packet.row_index))) * 16.0
			"Z":
				if band >= 3:
					y -= 16.0
			"H":
				if band == 3:
					y -= 16.0
		slot["lane"] = lane
		slot["position"] = Vector2(clampf(x, float(slot.size) * 0.5, width - float(slot.size) * 0.5), y)
	packet.row = row
	packet.row_index = int(packet.row_index) + 1
	packet["row_staged"] = false

# Stage the entire current row, preserving x offsets, role order and relative
# y geometry. No troop is teleported after admission and no cap is bypassed.
func _stage_row(packet: Dictionary, units: Dictionary) -> bool:
	if staging_depth <= 0.0 or bool(packet.get("row_staged",false)):
		return true
	var rear := 0.0
	for unit: Unit in units.values():
		rear = minf(rear,unit.bounds().position.y)
	var front := -INF
	var top := INF
	for slot: Dictionary in packet.row:
		var size := float(slot.size)
		var center: Vector2 = slot.position
		var action: Dictionary = catalog.enemies[int(slot.troop.enemy_id)].action
		var shield_depth := size * Unit.SHIELD_DEPTH_RATIO if action.has("shield_ratio") else 0.0
		front = maxf(front,center.y+size*0.5+shield_depth)
		top = minf(top,center.y-size*0.5)
	var gap := 12.0 if packet.formation == "G" else GAP
	var shift := minf(0.0,rear-gap-front)
	if top+shift < -staging_depth:
		return false
	for slot: Dictionary in packet.row:
		slot.position = Vector2(slot.position)+Vector2(0,shift)
	packet["row_staged"] = true
	return true

func _slot_bounds(slot: Dictionary) -> Rect2:
	var size := float(slot.size)
	var center: Vector2 = slot.position
	var action: Dictionary = catalog.enemies[int(slot.troop.enemy_id)].action
	var shield_depth := size * Unit.SHIELD_DEPTH_RATIO if action.has("shield_ratio") else 0.0
	return Rect2(center-Vector2.ONE*size*0.5,Vector2(size,size+shield_depth))

func _same_lane(a: Rect2,b: Rect2,gap: float) -> bool:
	return a.position.x < b.end.x+gap and a.end.x+gap > b.position.x

func _spawn_slot(packet: Dictionary,slot: Dictionary,row_index: int,units: Dictionary,grid: Grid,elapsed: float) -> void:
	var troop: Dictionary = slot.troop
	var data := catalog.stats(int(troop.enemy_id),int(stage.id),int(troop.size_px),bool(troop.enhanced))
	var unit := Unit.new(_serial+1,int(packet.id),data,int(troop.size_px),bool(troop.enhanced),slot.position,rng.randf())
	unit.formation_lane=int(slot.lane)
	unit.formation_row=row_index
	_serial+=1
	units[unit.uid]=unit
	grid.put(unit.uid,unit.bounds())
	packet.remaining=int(packet.remaining)-1
	var group: Dictionary=groups[int(packet.id)]
	group.pending=int(group.pending)-1
	if row_index==0:
		group.front.append(unit.uid)
	if group.state=="QUEUED":
		group.state="ADVANCE"
	admitted+=1
	if unit.enhanced:
		admitted_enhanced+=1
	longest_wait=maxf(longest_wait,elapsed-float(packet.at))

# The packet order and all role bands remain stable. Only disjoint lanes of
# a bounded set of rows can progress concurrently, using actual occupancy.
# Same-lane preceding planned slots and offscreen bodies reserve the entrance.
func _plan_lane_queue(packet: Dictionary, lookahead: int) -> Array:
	var rows: Array=packet.get("lane_queue",[])
	while rows.size()<lookahead and int(packet.item)<packet.troops.size():
		_next_row(packet)
		if packet.row.is_empty():
			break
		rows.append({"index":int(packet.row_index)-1,"slots":packet.row})
		packet.row=[]
	packet["lane_queue"]=rows
	return rows

func _admit_lane_rows(units: Dictionary,grid: Grid,elapsed: float) -> void:
	# Exact rear bound: no need to scan empty grid rows far above all bodies.
	var rear:=0.0
	for unit: Unit in units.values():
		rear=minf(rear,unit.bounds().position.y)
	while not pending.is_empty() and units.size()<cap:
		var first: Dictionary=pending[0]
		var stream: bool=z_stream_rows and first.formation=="Z"
		var packet_limit:=1
		# Only the next regular Z packet may share vacant entrance lanes.
		# A priority packet cannot be bypassed by any ordinary packet.
		if stream and pending.size()>1 and not first.priority and not pending[1].priority and pending[1].formation=="Z":
			packet_limit=2
		var blocked: Array[Rect2]=[]
		var progressed:=false
		var completed: Array[int]=[]
		for packet_index: int in range(packet_limit):
			var packet: Dictionary=pending[packet_index]
			# The complete earlier Z roster must be planned before a later
			# packet can claim any lane. Other formations keep bounded rows.
			var rows:=_plan_lane_queue(packet,int(packet.remaining) if stream else ROW_LOOKAHEAD)
			var gap:=12.0 if packet.formation=="G" else GAP
			for row: Dictionary in rows:
				var index:=0
				while index<row.slots.size() and units.size()<cap:
					var slot: Dictionary=row.slots[index]
					var bounds:=_slot_bounds(slot)
					var unavailable:=false
					for prior: Rect2 in blocked:
						if _same_lane(bounds,prior,gap):
							unavailable=true
							break
					if not unavailable:
						var top:=minf(rear,bounds.position.y)
						var corridor:=Rect2(bounds.position.x-0.5,top,bounds.size.x+1.0,bounds.end.y+gap-top)
						unavailable=not grid.vacant(corridor)
					if unavailable:
						blocked.append(bounds)
						index+=1
						continue
					_spawn_slot(packet,slot,int(row.index),units,grid,elapsed)
					rear=minf(rear,bounds.position.y)
					row.slots.remove_at(index)
					progressed=true
					if int(row.index)>0:
						trace_add("spawn/lane_later_row")
					if packet_index>0:
						trace_add("spawn/z_later_packet")
			var keep: Array=[]
			for row: Dictionary in rows:
				if not row.slots.is_empty():
					keep.append(row)
			packet["lane_queue"]=keep
			if int(packet.remaining)==0:
				completed.append(packet_index)
			if units.size()>=cap or int(packet.item)<packet.troops.size():
				break
		for i: int in range(completed.size()-1,-1,-1):
			pending.remove_at(completed[i])
		if not progressed:
			trace_add("spawn/occupied_ticks")
			break
	if not pending.is_empty() and units.size()>=cap:
		trace_add("spawn/cap_ticks")

func admit(units: Dictionary, grid: Grid, elapsed: float) -> void:
	if ended:
		return
	if lane_rows:
		_admit_lane_rows(units,grid,elapsed)
		return
	var slot_index := 0
	var occupied := false
	while not pending.is_empty() and units.size() < cap:
		var packet: Dictionary = pending[0]
		_next_row(packet)
		if packet.row.is_empty():
			trace_add("spawn/row_empty_ticks")
			break
		if not _stage_row(packet,units):
			trace_add("spawn/staging_depth_ticks")
			break
		var slot: Dictionary = packet.row[slot_index]
		# Both admission policies share the same physical footprint.
		var bounds := _slot_bounds(slot)
		if not grid.vacant(bounds.grow(0.5)):
			if not occupied:
				trace_add("spawn/occupied_ticks")
				occupied = true
			if admit_free_slots:
				trace_add("spawn/blocked_slots")
				slot_index += 1
				# The next row and packet must wait for ALL current slots.
				if slot_index < packet.row.size():
					continue
			break
		_spawn_slot(packet,slot,int(packet.row_index)-1,units,grid,elapsed)
		packet.row.remove_at(slot_index)
		if admit_free_slots and slot_index > 0:
			trace_add("spawn/admitted_after_blocked_slot")
		if int(packet.remaining) == 0:
			pending.pop_front()
			slot_index = 0
		elif packet.row.is_empty():
			slot_index = 0
		elif slot_index >= packet.row.size():
			break
	if not pending.is_empty() and units.size() >= cap:
		trace_add("spawn/cap_ticks")

func on_death(unit: Unit) -> void:
	if not groups.has(unit.group_id):
		return
	var g: Dictionary = groups[unit.group_id]
	g.remaining = int(g.remaining) - 1
	if g.front.has(unit.uid):
		g.front.erase(unit.uid)
		g.front_lost = true
	if int(g.remaining) == 0:
		groups.erase(unit.group_id)
	elif int(g.remaining) * 2 <= int(g.initial) or (g.front_lost and g.front.is_empty()):
		g.state = "BROKEN"
	elif g.front_lost and g.state != "BROKEN":
		g.state = "REFORM"

func finish() -> void:
	if ended:
		return
	ended = true
	expired = requested - admitted
	expired_enhanced = requested_enhanced - admitted_enhanced
	pending.clear()
	groups.clear()
