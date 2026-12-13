extends RefCounted
## Validated data boundary; JSON numbers are normalized only after validation.
const SEASONS := ["spring", "summer", "autumn", "winter"]
const FORMATIONS := ["M", "W", "V", "L", "R", "H", "G", "X", "Z"]
const ROLES := ["일반", "돌격", "원거리", "방패", "회피", "보호막", "회복", "강화"]
const RESISTANCES := ["없음", "물리", "화염", "얼음"]
const CAPS := [250, 480, 900, 1600]
const SIZES := [32, 64, 96, 128, 160]
const HP_SCALE := [1.0, 1.65, 2.5, 3.5, 5.0]
const DAMAGE_SCALE := [1.0, 1.12, 1.25, 1.4, 1.55]
const SPEED_SCALE := [1.0, 0.955, 0.91, 0.865, 0.82]

# Structural action contract for the fixed §5.2 roster. Numeric equality to
# the source table is checked independently by verify_legion_design.mjs.
# Undecided charge timings remain existing candidate data, not new defaults.
const RANGED_IDS := [11,16,19,22,38,41,44,47,49]
const SUPPORT_IDS := [27,33,34,39,40,42,46]
const ACTION_FIELDS := {
	10:["charge_period","charge_warning","charge_duration","charge_multiplier"],
	11:["range"],13:["charge_period","charge_warning","charge_duration","charge_multiplier"],
	14:["shield_ratio"],16:["range"],19:["range"],20:["shield_ratio"],
	21:["barrier_ratio"],22:["range","barrier_ratio"],
	23:["charge_period","charge_warning","charge_duration","charge_multiplier"],
	24:["rage_threshold","rage_speed"],26:["support_period","self_heal_ratio"],
	27:["support_period","radius","target_limit","heal_ratio"],30:["shield_ratio"],
	32:["barrier_ratio"],33:["radius","attack_bonus"],34:["radius","damage_reduction"],
	36:["barrier_ratio"],38:["range"],
	39:["support_period","radius","target_limit","grant_barrier"],
	40:["support_period","radius","target_limit","heal_ratio"],
	41:["range","shots","volley_scale"],42:["radius","speed_bonus"],
	43:["charge_period","charge_warning","charge_duration","charge_multiplier"],
	44:["range","warning"],45:["shield_ratio"],46:["radius","damage_reduction"],
	47:["range","warning"],49:["range","warning"]
}

static func valid_action(id: int, raw: Variant) -> bool:
	if not raw is Dictionary:
		return false
	var kind := "ranged" if id in RANGED_IDS else ("support" if id in SUPPORT_IDS else "melee")
	var required: Array = ACTION_FIELDS.get(id,[])
	if raw.get("attack_kind")!=kind or raw.size()!=required.size()+1:
		return false
	for key: String in required:
		var value: Variant = raw.get(key)
		if not positive(value):
			return false
		if key in ["shield_ratio","barrier_ratio","rage_threshold","self_heal_ratio","heal_ratio","grant_barrier","damage_reduction"] and float(value)>1.0:
			return false
		if key in ["shots","target_limit"] and float(value)!=floorf(float(value)):
			return false
	if kind=="ranged" and float(raw.range)<64.0:
		return false
	if raw.has("charge_period") and float(raw.charge_warning)+float(raw.charge_duration)>float(raw.charge_period):
		return false
	if raw.has("warning") and not positive(raw.warning):
		return false
	return true

var enemies: Dictionary = {}
var stages: Dictionary = {}
var error: String = ""

func load_data() -> bool:
	return configure(_read("enemies"), _read("stages"))

static func _read(name: String) -> Variant:
	var f := FileAccess.open("res://data/legion/%s.json" % name, FileAccess.READ)
	if f == null:
		return null
	return JSON.parse_string(f.get_as_text())

static func positive(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) > 0.0

static func whole(v: Variant, lo: int, hi: int) -> bool:
	return (v is int or v is float) and is_finite(float(v)) and float(v) == floorf(float(v)) and v >= lo and v <= hi

static func named(v: Variant) -> bool:
	return v is String and not v.strip_edges().is_empty()

func _reject(reason: String) -> bool:
	error = reason
	return false

func configure(raw_enemies: Variant, raw_stages: Variant) -> bool:
	error = ""
	var es: Dictionary = {}
	var ss: Dictionary = {}
	var first: Dictionary = {}
	var forms: Dictionary = {}
	if not raw_enemies is Array or raw_enemies.size() != 49 or not raw_stages is Array or raw_stages.size() != 16:
		return _reject("catalog count")
	var cells: Dictionary = {}
	for e: Variant in raw_enemies:
		if not e is Dictionary or not whole(e.get("id"), 1, 49):
			return _reject("enemy id")
		var id := int(e.id)
		if es.has(id) or not named(e.get("name")) or not e.get("role") in ROLES or not e.get("resistance") in RESISTANCES:
			return _reject("enemy identity %d" % id)
		for key: String in ["hp", "speed", "damage", "period"]:
			if not positive(e.get(key)):
				return _reject("enemy numeric %d %s" % [id, key])
		if not whole(e.get("first_stage"), 1, 16) or not named(e.get("attack")) or not named(e.get("behavior")) or not whole(e.get("sprite_row"), 1, 7) or not whole(e.get("sprite_col"), 1, 7):
			return _reject("enemy behavior or sprite %d" % id)
		var cell := Vector2i(int(e.sprite_col), int(e.sprite_row))
		if cells.has(cell):
			return _reject("duplicate sprite cell")
		cells[cell] = true
		if not valid_action(id,e.get("action")):
			return _reject("enemy action schema %d" % id)
		if float(e.action.get("warning",0.0)) >= float(e.period):
			return _reject("enemy warning exceeds attack period %d" % id)
		var normalized: Dictionary = e.duplicate(true)
		for key: String in ["id", "first_stage", "sprite_row", "sprite_col"]:
			normalized[key] = int(normalized[key])
		es[id] = normalized
	for s: Variant in raw_stages:
		if not s is Dictionary or not whole(s.get("id"), 1, 16):
			return _reject("stage id")
		var id := int(s.id)
		@warning_ignore("integer_division")
		var season := (id - 1) / 4
		if ss.has(id) or s.get("season") != SEASONS[season] or not named(s.get("name")) or not whole(s.get("duration"), 1, 900) or not whole(s.get("tier"), 0, 7):
			return _reject("stage identity %d" % id)
		if not positive(s.get("hp_scale")) or not positive(s.get("damage_scale")) or not positive(s.get("quantity_scale")):
			return _reject("stage scale %d" % id)
		if not s.get("segments") is Array or s.segments.size() != 5:
			return _reject("segment count %d" % id)
		var cursor := 0
		var total := 0
		var enhanced := 0
		for g: Variant in s.segments:
			if not g is Dictionary or not whole(g.get("start"), cursor, cursor) or not whole(g.get("end"), cursor + 1, int(s.duration)) or not whole(g.get("interval"), 1, 900) or not g.get("formation") in FORMATIONS:
				return _reject("segment timing %d" % id)
			# The approved S16 schedule reserves a combat-only tail. Other stages
			# retain the original [start, end) request window.
			var request_end: Variant = g.get("request_end", g.end)
			if not whole(request_end, int(g.start) + 1, int(g.end)):
				return _reject("segment request end %d" % id)
			var repeat := ceili((float(request_end) - float(g.start)) / float(g.interval))
			if not whole(g.get("repeat"), repeat, repeat) or not g.get("troops") is Array or g.troops.is_empty():
				return _reject("segment repeat %d" % id)
			forms[g.formation] = true
			var count := 0
			for t: Variant in g.troops:
				if not t is Dictionary or not whole(t.get("enemy_id"), 1, 49) or not whole(t.get("size_px"), 32, 64 + 32 * season) or not int(t.size_px) in SIZES or not whole(t.get("count"), 1, 100000) or not t.get("once") is bool or not t.get("enhanced") is bool:
					return _reject("troop %d" % id)
				var enemy_id := int(t.enemy_id)
				first[enemy_id] = mini(id, int(first.get(enemy_id, id)))
				var n := int(t.count) * (1 if t.once else repeat)
				count += n
				if t.enhanced:
					enhanced += n
			if not whole(g.get("expected_count"), count, count):
				return _reject("segment subtotal %d" % id)
			total += count
			cursor = int(g.end)
		if cursor != int(s.duration) or not whole(s.get("expected_count"), total, total) or not whole(s.get("expected_enhanced"), enhanced, enhanced):
			return _reject("stage total %d" % id)
		var normalized: Dictionary = s.duplicate(true)
		for key: String in ["id", "duration", "tier", "expected_count", "expected_enhanced"]:
			normalized[key] = int(normalized[key])
		for g: Dictionary in normalized.segments:
			for key: String in ["start", "end", "interval", "repeat", "expected_count"]:
				g[key] = int(g[key])
			if g.has("request_end"):
				g.request_end = int(g.request_end)
			for t: Dictionary in g.troops:
				for key: String in ["enemy_id", "size_px", "count"]:
					t[key] = int(t[key])
		ss[id] = normalized
	if forms.size() != FORMATIONS.size() or first.size() != 49:
		return _reject("formation or enemy coverage")
	for id: int in es:
		if int(es[id].first_stage) != int(first[id]):
			return _reject("first stage %d" % id)
	enemies = es
	stages = ss
	return true

func enemy(id: int) -> Dictionary:
	return enemies.get(id, {}).duplicate(true)

func stage(id: int) -> Dictionary:
	return stages.get(id, {}).duplicate(true)

func stats(enemy_id: int, stage_id: int, size_px: int, enhanced: bool) -> Dictionary:
	var e := enemy(enemy_id)
	# The immutable stage definition is read, not deep-copied for every admission.
	var s: Dictionary = stages.get(stage_id, {})
	var i := SIZES.find(size_px)
	if e.is_empty() or s.is_empty() or i < 0 or size_px > 64 + 32 * SEASONS.find(s.season):
		return {}
	e.hp = float(e.hp) * float(s.hp_scale) * HP_SCALE[i] * (2.1 if enhanced else 1.0)
	e.damage = float(e.damage) * float(s.damage_scale) * DAMAGE_SCALE[i] * (1.25 if enhanced else 1.0)
	e.speed = float(e.speed) * SPEED_SCALE[i]
	return e
