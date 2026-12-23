extends RefCounted
## Devel-only compact V3 encounter overlay. Original validated campaign and
## enemy stats remain unchanged. Each entry indexes an original placement
## and assigns a new 32px cell; source_count guards against stale layouts.
const PATH := "res://data/campaign/compact_encounters.json"
const SEASONS := [&"spring", &"summer", &"autumn", &"winter"]
const LANES := [
	[[1,4],[6,4],[11,4]],
	[[1,5],[7,6],[14,5]],
	[[1,6],[8,8],[17,6]],
	[[1,8],[11,10],[23,8]],
]
const LANE_IDS := ["left","center","right"]
static var _data: Dictionary = {}

static func prepare(revision: String) -> bool:
	if _data.is_empty():
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(PATH))
		if not parsed is Dictionary or not parsed.get("stages") is Dictionary:
			return false
		_data = parsed
	return _data.get("revision") == revision and _data.stages.size() == 16

static func geometry(stage: int, source: Dictionary) -> Dictionary:
	var season := floori(float(stage-1)/4.0)
	var field := BattlefieldDefinition.load_definition(SEASONS[season], true)
	if field == null:
		return {}
	var result := source.duplicate(true)
	result.width_px = field.world_size.x
	result.wall_top_px = field.wall_top
	result.stop_y_px = field.wall_top - 64
	# The same world-space safety zone is kept. Blockade moves with the map.
	result.blockade_y_px = maxi(64, floori(float(source.blockade_y_px) * result.stop_y_px / float(source.stop_y_px) / 32.0) * 32)
	for i in LANE_IDS.size():
		var lane: Array = LANES[season][i]
		result.lanes[LANE_IDS[i]] = {"x_cell":lane[0], "width_cells":lane[1]}
	return result

static func expand(stage: int, id: String, phase: String, source: Dictionary, arena: Dictionary, encounter: Dictionary) -> Dictionary:
	if not source.error.is_empty():
		return source
	var record: Dictionary = _data.stages.get(str(stage),{}).get(phase+":"+id,{})
	if record.is_empty() or int(record.source_count) != source.placements.size():
		return {"error":"Compact encounter data missing or stale: "+id}
	var lane_by_squad := {}
	for instance: Dictionary in encounter.squad_instances:
		lane_by_squad[instance.id] = instance.lane_id
	var result: Array[Dictionary] = []
	var used := {}
	for slot: Array in record.slots:
		var index := int(slot[0])
		if index < 0 or index >= source.placements.size() or used.has(index):
			return {"error":"Invalid compact encounter index: "+id}
		used[index] = true
		var placement: Dictionary = source.placements[index].duplicate()
		var r: Rect2 = placement.rect
		r.position = Vector2(float(slot[1]),float(slot[2]))*32.0
		var lane: Dictionary = arena.lanes[lane_by_squad[placement.squad_id]]
		if not Rect2(float(lane.x_cell)*32.0,0,float(lane.width_cells)*32.0,float(arena.stop_y_px)).encloses(r):
			return {"error":"Compact encounter outside lane: "+id}
		for previous: Dictionary in result:
			if r.intersects(previous.rect):
				return {"error":"Compact encounter overlapping slots: "+id}
		placement.rect = r
		result.append(placement)
	return {"error":"", "placements":result}
