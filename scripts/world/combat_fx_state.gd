extends RefCounted
## Purely visual, world-owned clock. Never writes simulation state.
const MAX_BURSTS := 1024
const MAX_CORPSES := 512
const MAX_SWARM_PIECES := 12000
const MAX_LABELS := 180
var clock := 0
var sequence := 0
var bursts: Array[Dictionary] = []
var corpses: Array[Dictionary] = []
var labels: Array[Dictionary] = []
var player_trails: Dictionary = {}
var enemy_trails: Dictionary = {}
var _label_index: Dictionary = {}
var _palette := [Color("#845567"),Color("#ab6b78"),Color("#dca891"),Color("#55415a")]
var _atlas_image: Image
var _atlas_cache: Dictionary = {}
var field := Rect2()
var enabled := false
var dense := false
var enhanced_debris := false
var _corpse_pool: Array[Dictionary] = []

func reset() -> void:
	clock = 0
	sequence = 0
	bursts.clear()
	corpses.clear()
	_corpse_pool.clear()
	dense = false
	enhanced_debris = false
	labels.clear()
	player_trails.clear()
	enemy_trails.clear()
	_label_index.clear()
	field = Rect2()

func configure_atlas(texture: Texture2D) -> void:
	if _atlas_image == null and texture != null:
		_atlas_image = texture.get_image()

func step() -> void:
	if not enabled:
		return
	clock += 1
	for i in range(bursts.size()-1,-1,-1):
		if clock >= int(bursts[i].end):
			bursts.remove_at(i)
	for i in range(corpses.size()-1,-1,-1):
		if clock >= int(corpses[i].end):
			if (dense or enhanced_debris) and _corpse_pool.size()<160:
				_corpse_pool.append(corpses[i])
			corpses.remove_at(i)
	for i in range(labels.size()-1,-1,-1):
		if clock >= int(labels[i].end):
			var key: String = labels[i].key
			if _label_index.get(key,{}) == labels[i]:
				_label_index.erase(key)
			labels.remove_at(i)

func capture(player: Array, enemy: Array) -> void:
	if not enabled:
		return
	var limit := 4 if player.size()+enemy.size()>450 else (9 if dense else 7)
	player_trails = _trail_set(player,player_trails,limit)
	enemy_trails = _trail_set(enemy,enemy_trails,limit)

func _trail_set(projectiles: Array, prior: Dictionary, limit: int) -> Dictionary:
	var live: Dictionary = {}
	for p: Dictionary in projectiles:
		var samples: PackedVector2Array = prior.get(p.id,PackedVector2Array())
		if samples.is_empty() or samples[-1].distance_squared_to(p.position)>1.0:
			samples.append(p.position)
		if samples.size()>limit:
			samples.remove_at(0)
		live[p.id] = samples
	return live

func event(kind: String, data: Dictionary) -> void:
	if not enabled:
		return
	sequence += 1
	var pos: Vector2 = data.get("position",Vector2.ZERO)
	var element: String = data.get("element","physical")
	var radius := float(data.get("radius",12))
	var tint := color_for(element)
	var style := "hit"
	var life := 16
	match kind:
		"hit":
			style = "crit" if data.get("skill","") == "crit" else ("ice" if element=="ice" else "hit")
			_label(data, "hp", float(data.get("hp_loss",0)), tint, pos)
			_label(data, "shield", float(data.get("absorbed",0)), Color("#93e2ff"), pos+Vector2(8,-6))
			if float(data.get("hp_loss",0))+float(data.get("absorbed",0)) <= 0:
				style = "shield"
				_label(data,"block",0.0,Color("#aaaac8"),pos)
			elif float(data.get("absorbed",0)) > 0:
				style = "shield"
		"death":
			_corpse(data)
			style = "death"
			life = 36
		"wall":
			style = "shield" if float(data.get("absorbed",0)) > 0 else "hit"
			_label(data,"wall",float(data.get("hp_loss",0)),Color("#ff7587"),pos)
			_label(data,"wall_shield",float(data.get("absorbed",0)),Color("#83eaff"),pos+Vector2(10,0))
			_label(data,"heal",float(data.get("actual_heal",0)),Color("#a6ffb5"),pos+Vector2(-14,0))
		"barrier_break":
			style = "shield"
			life = 20
		"heal":
			_label(data,"heal",float(data.get("actual_heal",0)),Color("#a6ffb5"),pos)
			style = "heal"
		"burst":
			style = "bomb" if element=="physical" else element
			life = 32
		"knock":
			style = "dust"
			life = 20
		"bounce","launch","intercept","expire","split","spawn","phase":
			style = "hit"
			life = 9
			if kind=="intercept":
				tint = Color("#ffa3cf")
			elif kind=="spawn" or kind=="phase":
				style = "death"
				life = 20
		_:
			return
	if dense and kind in ["hit","death","bounce","launch","intercept"]:
		radius *= 1.55 if kind in ["death","hit"] else 1.25
		life += 5
	if bursts.size() >= MAX_BURSTS:
		bursts.pop_front()
	bursts.append({"kind":kind,"style":style,"position":pos,"radius":radius,"tint":tint,"start":clock,"end":clock+life,"direction":data.get("velocity",Vector2.ZERO),"seq":sequence})

func _label(data: Dictionary, kind: String, amount: float, tint: Color, pos: Vector2) -> void:
	if amount <= 0 and kind!="block":
		return
	var key := "%s:%s:%s:%s" % [data.get("target_id",0),kind,data.get("element","physical"),data.get("skill","")]
	var old: Dictionary = _label_index.get(key,{})
	if not old.is_empty() and clock - int(old.start) <= 5:
		old.amount += amount
		return
	if labels.size() >= MAX_LABELS:
		var expired: Dictionary = labels.pop_front()
		if _label_index.get(expired.key,{}) == expired:
			_label_index.erase(expired.key)
	var offset := Vector2(float(sequence%5-2)*7.0,-float(sequence%3)*4.0) if dense else Vector2.ZERO
	var entry := {"key":key,"kind":kind,"amount":amount,"position":pos+offset,"tint":tint,"start":clock,"end":clock+(34 if dense else 42),"crit":data.get("skill","")=="crit"}
	labels.append(entry)
	_label_index[key] = entry

func _samples(data: Dictionary) -> Array:
	var source: Rect2i = data.get("atlas",Rect2i())
	if _atlas_image == null or source.size.x <= 0 or source.size.y <= 0:
		return []
	if _atlas_cache.has(source):
		return _atlas_cache[source]
	var pixels: Array = []
	var box := source.intersection(Rect2i(Vector2i.ZERO,_atlas_image.get_size()))
	var stride := maxi(1,ceili(float(maxi(box.size.x,box.size.y))/32.0))
	for y in range(box.position.y,box.end.y,stride):
		for x in range(box.position.x,box.end.x,stride):
			var tint := _atlas_image.get_pixel(x,y)
			if tint.a > 0.5:
				pixels.append({"uv":Vector2(float(x-source.position.x)/source.size.x,float(y-source.position.y)/source.size.y),"tint":tint})
	_atlas_cache[source] = pixels
	return pixels

func _corpse(data: Dictionary) -> void:
	var rect: Rect2 = data.get("rect",Rect2(Vector2(data.position)-Vector2(12,12),Vector2(24,24)))
	var samples := _samples(data)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([sequence,clock,data.get("target_id",0)])
	var record: Dictionary = _corpse_pool.pop_back() if (dense or enhanced_debris) and not _corpse_pool.is_empty() else {}
	if (dense or enhanced_debris) and corpses.size()>=160:
		record = corpses.pop_front()
	var pieces: Array[Dictionary] = []
	if record.has("pieces"):
		pieces = record.pieces
		pieces.clear()
	var count := 20 if rect.size.x <= 32 else (40 if rect.size.x <= 96 else 96)
	var lifetime := 330 if count==20 else (450 if count==40 else 570)
	if enhanced_debris:
		count = 76 if rect.size.x<=32 else (148 if rect.size.x<=96 else 260)
		lifetime = 720 if rect.size.x<=32 else (900 if rect.size.x<=96 else 1080)
		var total := count
		for old: Dictionary in corpses:
			total += old.pieces.size()
		while total>MAX_SWARM_PIECES and not corpses.is_empty():
			var expired: Dictionary = corpses.pop_front()
			total -= expired.pieces.size()
			if _corpse_pool.size()<160:
				_corpse_pool.append(expired)
	elif dense:
		lifetime = 210 if count==20 else 360
	var direction: Vector2 = data.get("velocity",Vector2.ZERO)
	for i in range(count):
		var sample: Dictionary = samples[rng.randi_range(0,samples.size()-1)] if not samples.is_empty() else {"uv":Vector2(rng.randf(),rng.randf()),"tint":_palette[i%_palette.size()]}
		var origin := rect.position + Vector2(sample.uv)*rect.size
		var spread := rect.size.x*(1.08 if enhanced_debris else 0.45)
		var impulse := rect.size.x*0.48 if enhanced_debris else 4.0
		var offset := Vector2.from_angle(rng.randf_range(0,TAU))*rng.randf_range(5,spread) + direction.normalized()*impulse
		var dest := origin+offset
		dest = dest.clamp(field.position,field.end-Vector2.ONE*2)
		var stays := i%3!=0 if enhanced_debris else i%4==0
		pieces.append({"origin":origin,"dest":dest,"tint":sample.tint,"size":rng.randi_range(1,3),"settle":stays})
	if corpses.size() >= MAX_CORPSES:
		corpses.pop_front()
	record.merge({"pieces":pieces,"start":clock,"settle":clock+(48 if enhanced_debris else 30),"end":clock+lifetime,
		"fade_ticks":180 if enhanced_debris else 48,"enhanced":enhanced_debris},true)
	corpses.append(record)

static func color_for(element: String) -> Color:
	return {"fire":Color("#ff9e45"),"ice":Color("#8eeaff"),"explosion":Color("#ffd08a"),"crit":Color("#fff2a0")}.get(element,Color("#aedfff"))

static func amount_text(amount: float) -> String:
	if amount > 0 and amount < 0.001:
		return "<0.001"
	return String.num(amount,3 if amount<0.1 else 2)
