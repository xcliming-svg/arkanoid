extends RefCounted
const Definition = preload("res://scripts/world/enemy_definition.gd")
const Data = preload("res://scripts/world/campaign_data.gd")

static func get_definition(id: int) -> Definition:
	var row := Data.catalog(id)
	if row.is_empty():
		return null
	var d := Definition.new()
	d.id = id
	d.name = row.name
	d.first_stage = int(row.first_stage)
	d.resist_element = row.resist
	d.resist_ratio = float(row.resist_pct)/100.0
	d.barrier = row.barrier
	d.atlas_row = floori((id-1)/7.0)+1
	d.atlas_col = (id-1)%7+1
	return d if d.is_valid() else null

static func load_catalog() -> Dictionary:
	var result := {}
	for id in range(1,Definition.COUNT+1):
		var d := get_definition(id)
		if d == null:
			return {}
		result[id] = d
	return result
