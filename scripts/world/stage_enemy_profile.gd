extends RefCounted
const Data = preload("res://scripts/world/campaign_data.gd")
const Layout = preload("res://scripts/world/legion_layout.gd")
const Field = preload("res://scripts/world/battlefield_definition.gd")
const TICKS_PER_SECOND := 60
const STAGE_COUNT := 16

static func get_stage(stage: int) -> Dictionary:
	var s := Data.stage(stage)
	if s.is_empty():
		return {}
	var season := int(s.season)
	var field := Field.load_definition(Field.IDS[season-1])
	if field == null or field.wall_top != s.wall_y or field.world_size.x != s.field_width_px:
		push_error("campaign stage %d: field geometry mismatch" % stage)
		return {}
	var boundary := int(s.boss_at_s)*60
	return {"stage":stage,"season":season,"field_width":field.world_size.x,"wall_top":field.wall_top,
		"stop_y":field.wall_top-64,"blockade_y":[192,256,320,448][season-1],"duration":int(s.boss_at_s),
		"boss_at_tick":boundary,"bullet_limit":int(s.bullet_limit),"boss":s.boss.duplicate(true),
		"coin_scale":roundi(s.normal_coin_scale*10000),"ref_attack":s.ref_attack,"ref_castle_hp":s.ref_castle_hp}

static func requests(stage: int, seed: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var s := Data.stage(stage)
	if s.is_empty():
		return result
	for w: Dictionary in s.waves:
		var key: String = w.layout
		if Layout.roll(seed,stage,int(w.at_s)) < w.chance_pct:
			key = Layout.other(key)
		var row := Layout.expand(w,key,Data.shapes(s.season),s.field_width_px,s.wall_y-64)
		row.merge({"stage":stage,"seed":seed,"sequence":result.size()+1,"phase":1,"layout":key,"formation":key[0],
			"scheduled_tick":int(w.at_s)*60,"slots":w.slots.duplicate(),"speed_px_s":w.speed_px_s})
		if key[0]=="X":
			# Keep the paired wings in phase, including formations with no evasive ID.
			var lead: Dictionary = s.normal.get("15",{})
			for role in ["b","a"]:
				var candidate: Dictionary = s.normal.get(str(int(w.slots.get(role,0))),{})
				if candidate.get("effect")=="좌우 이동":
					lead = candidate
			row["wing_cycle_s"] = lead.get("cycle_s",1.8)
			row["wing_amplitude_px"] = lead.get("amplitude_px",12)
		result.append(row)
	return result
