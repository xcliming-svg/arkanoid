extends RefCounted
## The only JSON boundary. Instances copy their own mutable stats from these records.
const SOURCE := "res://docs/arkanoid_campaign.json"
const PACKED := "res://data/campaign/arkanoid_campaign.json"
const Layout = preload("res://scripts/world/legion_layout.gd")
const BODIES := [3,10,14,12,17,23,21,24,29,31,36,37,43,45,22,49]
const PARAMS := [
	"extra_delay_s","dash_px dash_s return_s","front_reduction_pct open_s",
	"every extra_deg exposed_s incoming_mult","add_id thresholds_pct pair_dx_px",
	"split_at_fraction child_angles_deg child_damage_mult every","shield_pct refresh_pct open_s incoming_mult",
	"guard_id guard_dx_px dash_px period_mult dash_s","origin_dx_px angle_deg","guard_id guard_dx_px stun_s",
	"guard_id guard_dx_px move_px cycle_s shield_pct limit","guard_id guard_dx_px barrier_pct interval_s open_s incoming_mult",
	"every dash_px extra_deg dash_s return_s","guard_id guard_dx_px front_reduction_pct open_s",
	"delay_s every","guard_id guard_dx_px volley_gap_s extra_at_pct extra_delay_s"
]
const EFFECTS := {
	"":"", "돌격":"interval_s warning_s dash_px dash_s", "좌우 이동":"amplitude_px cycle_s",
	"광폭":"below_hp_pct speed_mult", "자기 회복":"effect_pct interval_s",
	"치유":"effect_pct interval_s heal_range_px max_targets", "3초 보호막":"effect_pct interval_s radius_px max_targets",
	"공격력 증가":"effect_pct radius_px max_targets","피해 감소":"effect_pct radius_px max_targets","속도 증가":"effect_pct radius_px max_targets",
	"두 번째 타격":"delay_s damage_mult","돌격 1회":"warning_s dash_px","정면 방패":"front_hit_reduction_pct",
	"충돌 후 정지":"pause_s damage_mult","반격탄":"on_hp_pct angles_deg projectile_speed_px_s",
	"두 갈래 탄":"on_hp_pct angles_deg projectile_speed_px_s","보호막 1회":"on_hp_pct shield_pct",
	"돌격 뒤 1발":"dash_px angles_deg projectile_speed_px_s","양옆 공격 강화":"radius_px buff_pct",
	"양옆 가속":"radius_px buff_pct","피격 3회 뒤 약점 노출":"window_s incoming_mult"
}
static var _root: Dictionary = {}
static var error := ""

static func ticks(seconds: float) -> int:
	return ceili(seconds * 60.0 - 1e-9)

static func ensure() -> bool:
	if not _root.is_empty():
		return true
	var path := SOURCE if OS.has_feature("editor") else PACKED
	var bytes := FileAccess.get_file_as_bytes(path)
	var raw := bytes.get_string_from_utf8()
	var parser := JSON.new()
	if bytes.is_empty() or raw.to_utf8_buffer() != bytes:
		error = "missing or invalid UTF-8"
	else:
		error = validate_text(raw,parser)
		if error.is_empty():
			_root = parser.data
			return true
	push_error(path + " " + error)
	return false

static func validate_text(raw: String, parser: JSON = null) -> String:
	if parser == null:
		parser = JSON.new()
	if parser.parse(raw) != OK:
		return "line %d %s" % [parser.get_error_line(),parser.get_error_message()]
	# JSON.parse produces a Dictionary, so duplicate keys are no longer visible
	# after decoding. Inspect string tokens in each object before accepting it.
	var tokens := RegEx.new()
	if tokens.compile('"(?:\\\\.|[^"\\\\])*"\\s*:|"(?:\\\\.|[^"\\\\])*"|[{}]') != OK:
		return "JSON key scanner failed"
	var objects: Array[Dictionary] = []
	for token in tokens.search_all(raw):
		var value := token.get_string()
		if value == "{":
			objects.append({})
		elif value == "}":
			objects.pop_back()
		elif value.ends_with(":"):
			var key: String = JSON.parse_string(value.left(-1).strip_edges())
			var scope: Dictionary = objects.back()
			if scope.has(key):
				return "line %d duplicate key %s" % [raw.substr(0,token.get_start()).count("\n")+1,key]
			scope[key] = true
	return validate(parser.data)

static func stage(id: int) -> Dictionary:
	return _root.stages[id-1] if id >= 1 and id <= 16 and ensure() else {}

static func catalog(id: int) -> Dictionary:
	return _root.catalog.get(str(id),{}) if ensure() else {}

static func rules() -> Dictionary:
	return _root.rules if ensure() else {}

static func shapes(season: int) -> Dictionary:
	return _root.shapes[str(season)] if ensure() else {}

static func _num(v: Variant, lo: float = 0, hi: float = 1e9, integer: bool = false) -> bool:
	return (v is float or v is int) and is_finite(v) and v >= lo and v <= hi and (not integer or floorf(v) == v)

static func _fields(row: Dictionary, fields: String) -> String:
	for key in fields.split(" ",false):
		var v: Variant = row.get(key)
		if key in ["angles_deg","child_angles_deg","extra_deg"]:
			if not v is Array or v.is_empty():
				return key
			for a in v:
				if not _num(a,-89.99,89.99):
					return key
		elif key == "thresholds_pct" or (key == "every" and v is Array):
			if not v is Array or v.size() != 2 or not _num(v[0],1,100,true) or not _num(v[1],1,100,true):
				return key
		elif not _num(v,0.000001,100 if key.ends_with("_pct") else 1e8,key in ["max_targets","every","guard_id","add_id","limit"]):
			return key
	return ""

static func _stats(r: Variant, wall: int, boss: bool = false) -> String:
	if not r is Dictionary:
		return "record"
	var mode: Variant = r.get("mode","원거리" if boss else "근접")
	var effect: Variant = r.get("effect","")
	if not effect is String or not EFFECTS.has(effect):
		return "unknown effect " + str(effect)
	if not _num(r.get("coin"),0,1e7,true) or not _num(r.get("heal_range_px")) or (not boss and not _num(r.get("barrier_hp"))):
		return "coin/barrier_hp/heal_range_px"
	var support_effects := ["치유","3초 보호막","공격력 증가","피해 감소","속도 증가"]
	if (mode=="지원") != (effect in support_effects):
		return "effect/mode"
	if effect in ["공격력 증가","피해 감소","속도 증가"] and r.get("interval_s")!=0:
		return "aura interval"
	if mode == "지원":
		if r.get("period_s") != 0 or r.get("damage") != 0 or r.get("attack_range_px") != 0 or r.get("windup_s") != 0 or not _num(r.get("interval_s")) or effect == "":
			return "support timing"
	elif mode in ["근접","원거리"]:
		if not _num(r.get("attack_range_px"),64,wall) or (mode == "근접" and r.attack_range_px != 64):
			return "attack_range_px"
		var bad := _fields(r,"damage period_s windup_s" + (" projectile_speed_px_s angles_deg" if mode == "원거리" else ""))
		if bad != "" or r.windup_s > r.period_s:
			return "attack " + bad
	else:
		return "mode"
	return _fields(r,"hp speed_px_s " + str(EFFECTS[effect]))

static func validate(d: Variant) -> String:
	if not d is Dictionary or d.get("version") != 2 or not d.get("rules") is Dictionary:
		return "version/rules"
	var ruleset: Dictionary = d.rules
	if not ruleset.get("clock") is Dictionary or ruleset.clock.get("tick_hz") != 60 or not ruleset.get("fire") is Dictionary or not ruleset.get("split") is Dictionary:
		return "rules.clock/fire/split"
	if _fields(ruleset.fire,"pair_delay_s bullet_radius_px boss_bullet_radius_px boss_warning_min_s") != "" or _fields(ruleset.split,"hp_in_ref_hits coin child_hits child_coin child_damage_ratio") != "" or ruleset.split.get("child_count") != 2 or ruleset.split.get("size_px") != 64 or ruleset.split.get("child_px") != 32 or ruleset.split.get("barrier_hp") != 0:
		return "rules.fire/split values"
	if not d.get("catalog") is Dictionary or d.catalog.size() != 49 or not d.get("shapes") is Dictionary:
		return "catalog/shapes"
	for id in range(1,50):
		var c: Variant = d.catalog.get(str(id))
		if not c is Dictionary or not c.get("name") is String or c.name.is_empty() or not _num(c.get("first_stage"),1,16,true) or not c.get("resist") in ["physical","fire","ice","none"] or not _num(c.get("resist_pct"),0,100) or not c.get("barrier") in ["none","front","all"]:
			return "catalog %d" % id
	if not d.get("stages") is Array or d.stages.size() != 16:
		return "stages count"
	var seen := {}
	for i in range(16):
		var s: Variant = d.stages[i]
		if not s is Dictionary or s.get("stage") != i+1:
			return "stage %d missing/duplicate" % (i+1)
		var bad := _stage(d,s,seen)
		if bad != "":
			return "stage %d: %s" % [i+1,bad]
	return ""

static func _stage(d: Dictionary, s: Dictionary, seen: Dictionary) -> String:
	var n := int(s.stage)
	var season := ceili(n/4.0)
	if s.get("season") != season or s.get("wall_y") != [480,608,736,992][season-1] or s.get("field_width_px") != [1024,1280,1536,2048][season-1] or not d.shapes.get(str(season)) is Dictionary:
		return "season/field"
	if not _num(s.get("boss_at_s"),1,1e7,true) or not _num(s.get("bullet_limit"),1,10000,true) or not _num(s.get("ref_attack"),1) or not _num(s.get("ref_castle_hp"),1) or not _num(s.get("normal_coin_scale")) or absf(s.normal_coin_scale*10000-roundf(s.normal_coin_scale*10000)) > 1e-7:
		return "boss_at_s/bullet_limit/ref_attack/normal_coin_scale"
	for table in ["normal","elite"]:
		if not s.get(table) is Dictionary:
			return table
		for key in s[table]:
			var r: Variant = s[table][key]
			if not d.catalog.has(key) or d.catalog[key].first_stage > n:
				return table + " id " + str(key)
			var bad := _stats(r,s.wall_y)
			if bad != "":
				return "%s.%s.%s" % [table,key,bad]
			if table == "elite" and (r.get("id") != int(key) or r.get("size_px") != 64 or not _num(r.get("source_stage"),1,n-1,true) or BODIES[int(r.source_stage)-1] != r.id):
				return "elite source " + key
			if table == "normal" and not r.has("mode"):
				return "normal " + key
	var b: Variant = s.get("boss")
	var invalid := _stats(b,s.wall_y,true)
	if invalid != "" or b.get("id") != BODIES[n-1] or b.get("size_px") != 32*(season+1) or b.windup_s < maxf(1.0,d.rules.fire.boss_warning_min_s) or not b.get("params") is Dictionary or not b.get("name") is String or b.get("trigger_hp_pct") != 50 or not _num(b.get("projectile_radius_px"),1):
		return "boss " + invalid
	var p: Dictionary = b.params
	invalid = _fields(p,PARAMS[n-1])
	if invalid != "" or (n in [4,6,15] and not p.every is Array) or (n == 13 and p.every is Array) or (n == 6 and (p.split_at_fraction >= 1 or p.child_angles_deg.size() != 2)) or (n == 9 and p.get("alternate") != true) or (n == 15 and p.get("stack") != false):
		return "boss.params " + invalid
	if (n==5 and p.thresholds_pct[0]<=p.thresholds_pct[1]) or (n==6 and (b.angles_deg.size()!=1 or b.angles_deg[0]!=0)) or (n==11 and p.limit!=1) or (n==15 and b.angles_deg.filter(func(a: Variant) -> bool: return float(a)==0.0).size()!=1) or (n==16 and p.extra_at_pct>=b.trigger_hp_pct):
		return "boss.params ordering"
	var cap: int = b.angles_deg.size()+p.get("extra_deg",[]).size()+int(n==6)
	if n in [5,8,10,11,12,14,16]:
		var key := str(int(p.get("guard_id",p.get("add_id"))))
		var dx := float(p.get("guard_dx_px",p.get("pair_dx_px")))
		if not s.normal.has(key) or dx < b.size_px*0.5+16 or dx+p.get("move_px",0)+16 > s.field_width_px*0.5:
			return "boss guard/add"
		var guard_stats: Dictionary = s.normal[key]
		if int(key) in [37,49] or (n==5 and guard_stats.get("effect")!="좌우 이동") or (n==8 and guard_stats.get("mode")!="근접") or (n==10 and guard_stats.get("effect")!="공격력 증가") or (n==12 and guard_stats.get("effect")!="3초 보호막") or (n in [14,16] and guard_stats.get("mode")!="원거리"):
			return "incompatible boss guard/add role"
		var guard_shots: int = guard_stats.get("angles_deg",[]).size()*2
		cap = maxi(cap,guard_shots)
		if n==14:
			cap = maxi(cap,b.angles_deg.size()+guard_shots)
	if not s.get("waves") is Array or s.waves.is_empty():
		return "waves"
	var prior := -1
	for i in range(s.waves.size()):
		var w: Variant = s.waves[i]
		var label := "wave %d " % (i+1)
		if not w is Dictionary or not _num(w.get("at_s"),prior+1,s.boss_at_s-1,true) or (i == 0 and w.at_s != 0):
			return label + "at_s"
		prior = int(w.at_s)
		if not _num(w.get("speed_px_s"),0.001) or not _num(w.get("chance_pct"),0,100,true) or not w.get("slots") is Dictionary or not w.get("layout") is String or w.layout.length()!=2 or not w.layout[0] in "MWDPVLRXHGES" or not w.layout[1] in "01":
			return label + "layout/slots/speed/chance_pct"
		var special: bool = w.layout[0] in ["E","S"]
		if special and (w.chance_pct != 0 or not w.slots.has("c") or (w.layout[0]=="S" and n<5)):
			return label + "central slot"
		for slot in w.slots:
			if not _num(w.slots[slot],1,49,true):
				return label + "slot " + str(slot)
			var key := str(int(w.slots[slot]))
			var elite: bool = slot=="c" and w.layout[0]=="E"
			var table: Dictionary = s.elite if elite else s.normal
			if (slot=="c" and w.layout[0]=="S" and int(key) not in [17,25,28,35,43,48]) or not table.has(key) or (not elite and int(key) in [37,49]):
				return label + "unregistered id " + key
			if not elite and not seen.has(key):
				if w.chance_pct > 0:
					return label + "random introduction " + key
				seen[key] = true
			cap = maxi(cap,table[key].get("angles_deg",[]).size()*(1 if elite else 2))
		var shapeset: Dictionary = d.shapes[str(season)]
		var base := Layout.expand(w,w.layout,shapeset,s.field_width_px,s.wall_y-64)
		if base.is_empty():
			return label + "invalid shape " + w.layout
		if w.chance_pct > 0:
			var alt := Layout.expand(w,Layout.other(w.layout),shapeset,s.field_width_px,s.wall_y-64)
			if alt.is_empty() or base.composition != alt.composition:
				return label + "variant composition"
	return "bullet_limit below %d" % cap if cap > s.bullet_limit else ""
