extends SceneTree
const Model = preload("res://scripts/session/phase6_model.gd")
const Map = preload("res://assets/ui/data/skill_map.gd")
const UI = preload("res://scripts/ui/components/phase6_ui.gd")
const Fixture = preload("res://tests/ui/phase6_fixture.gd")
var passed: int = 0
var failed: int = 0

func _initialize() -> void:
	call_deferred("_run")

func check(condition: bool, name: String) -> void:
	if condition:
		passed += 1
		print("PHASE6_PASS ", name)
	else:
		failed += 1
		printerr("PHASE6_FAIL ", name)

func rev(model: Model) -> int:
	return int(model.snapshot().revision)

func buy(model: Model, id: String) -> bool:
	return model.buy_rank(id, rev(model)).ok

# Independent requirement snapshot from original plan §4.2 and §8.
const EXPECTED: Array = [["attack","P",[],[],0,0],["crit","A",["attack"],[],-3,0],["size","A",["attack"],[],-2,-2],["rate","P",["attack"],[],0,-1],["def","P",["attack"],[],0,1],["coin","P",["attack"],[],1,0],["knock","A",["size"],[],-3,-2],["frag","A",["knock"],[],-4,-3],["speed","P",["rate"],[],2,-3],["count","P",["life"],[],1,-4],["shield","A",["castleHP"],[],-1,3],["castleHP","P",["def"],[],-1,2],["repair","P",["castleHP"],[],-2,3],["heart","P",["coin"],[],2,0],["fire","A",["crit"],[],-4,-1],["critd","D",[],["crit"],-3,-1],["split","A",["frag","life"],[],-2,-5],["bomb","A",["frag","speed"],[],-2,-3],["pierce","A",["fragp"],[],-7,-4],["life","P",["rate"],[],0,-5],["ice","A",["speed"],[],2,-5],["emergency","P",["repair"],[],-2,4],["burn","D",[],["fire","firefrag","field"],-5,-2],["resplit","D",[],["split"],-2,-6],["fragp","D",[],["frag"],-5,-4],["aux","P",["count"],[],3,-4],["frost","A",["ice","life"],[],1,-5],["wideShield","D",["wall"],["shield"],0,3],["wallUnlock","A",["def"],[],1,2],["coinfountain","P",["heart"],[],2,-1],["firefrag","A",["fire","frag"],[],-4,-2],["field","A",["firefrag","burn"],[],-5,-3],["chainbomb","A",["bomb","split"],[],-2,-4],["auxexpand","D",["speed"],["aux"],4,-3],["slow","D",["life"],["ice","frost"],1,-6],["icicle","A",["frost","slow"],[],2,-6],["wall","D",[],["wallUnlock"],1,3],["blockade","A",["wall","emergency","shield"],[],0,4],["frontstop","A",["blockade"],[],0,5]]
const NUMBERS: Dictionary = {"crit":[5,4.6,2.6,3.4],"size":[28,33,63,48],"knock":[30,39,66,48],"frag":[4,5,8,6],"split":[2,3,5,4],"pierce":[3,4,7,5],"bomb":[40,46,76,64],"chainbomb":[0.65,0.6,0.3,0.45],"fire":[3,3.75,4.5,3],"firefrag":[4,5,8,6],"field":[44,50,86,68],"ice":[3,3.75,4.5,3],"frost":[48,56,80,64],"icicle":[3,4,10,7],"shield":[24,33,60,42],"wallUnlock":[0.3,0.35,0.4,0.3],"blockade":[3,3.5,6,5],"frontstop":[2,2.25,3.5,3],"attack":[10,11,15,15],"rate":[0.85,0.8173076923076923,0.7083333333333334,0.7083333333333334],"speed":[360,381.6,468,468],"life":[8,8.5,10.5,10.5],"count":[1,2,4,4],"aux":[0,2,2,2],"def":[0,0.06,0.3,0.3],"castleHP":[100,120,200,200],"repair":[0,1.2,6,6],"emergency":[0,10,30,30],"coin":[1,1.1,1.5,1.5],"coinfountain":[0,0.06,0.3,0.3],"heart":[1,2,6,6],"critd":[1.65,1.95,2.55,2.55],"fragp":[0,1,3,3],"resplit":[0,1,1,1],"burn":[1,1.2,1.6,1.6],"slow":[0,0.06,0.18,0.18],"auxexpand":[0,2,2,2],"wall":[10,10.75,13.75,13.75],"wideShield":[0,0.08,0.4,0.4]}
var _requests: Array[Dictionary] = []
var _accept_requests: bool = true

func _adapter(request: Dictionary) -> bool:
	_requests.append(request.duplicate(true))
	return _accept_requests

func _fresh() -> Model:
	var model := Model.new()
	model.activate("skill_tree")
	model.credit_coins(100000)
	return model

func _reach(model: Model, id: String, visiting: Array = []) -> bool:
	if model.rank(id) > 0:
		return true
	if id in visiting:
		return false
	var data: Dictionary = model.definition(id)
	var next: Array = visiting + [id]
	for parent in data.req:
		if not _reach(model, parent, next):
			return false
	if not data.owners.is_empty():
		var has_owner: bool = false
		for parent in data.owners:
			if _reach(model, parent, next):
				has_owner = true
				break
		if not has_owner:
			return false
	return buy(model, id)

func _definitions() -> void:
	var model := Model.new()
	var types: Dictionary = {"A": 0, "P": 0, "D": 0}
	var and_count: int = 0
	var or_count: int = 0
	var seen: Dictionary = {}
	var coordinates: Dictionary = {}
	for row in EXPECTED:
		var id: String = row[0]
		var d: Dictionary = model.definition(id)
		check(not d.is_empty() and not seen.has(id), "definition ID " + id)
		seen[id] = true
		check(d.type == row[1] and d.req == row[2] and d.owners == row[3], "exact type/relations " + id)
		types[d.type] += 1
		and_count += d.req.size()
		or_count += d.owners.size()
		var pos: Vector2 = Map.POSITIONS[id]
		check(pos == Vector2(row[4], row[5]) * Map.GRID_STEP and not coordinates.has(pos), "exact unique grid " + id)
		coordinates[pos] = id
		for parent in d.req + d.owners:
			var delta: Vector2 = Map.POSITIONS[parent] - pos
			check(model.ids().has(parent) and (delta.x == 0 or delta.y == 0 or absf(delta.x) == absf(delta.y)), "valid straight relation " + parent + " -> " + id)
		var values: Array = NUMBERS[id]
		var base_rank: int = 1 if d.type == "A" else 0
		var middle_rank: int = mini(base_rank + 1, int(d.max))
		var middle_extra: int = 1 if d.type == "A" and int(d.max) == 1 else 0
		check(is_equal_approx(model.value(id, base_rank, 0), float(values[0])), "base " + id)
		check(is_equal_approx(model.value(id, middle_rank, middle_extra), float(values[1])), "middle " + id)
		check(is_equal_approx(model.value(id, int(d.max), int(d.extra)), float(values[2])), "battle maximum " + id)
		check(is_equal_approx(model.value(id, int(d.max), 0), float(values[3])), "permanent maximum " + id)
		if d.type == "A":
			check(model.value(id, 0, 99) == 0.0, "unowned active disabled " + id)
		else:
			check(d.extra == 0 and not model.eligible(id), "passive cannot equip " + id)
	check(model.ids().size() == 39 and Map.POSITIONS.size() == 39 and types == {"A": 18, "P": 13, "D": 8} and and_count == 42 and or_count == 11, "39 nodes, 53 relations")
	for id in ["def", "castleHP", "repair", "emergency", "shield", "wideShield", "wallUnlock", "wall", "blockade", "frontstop"]:
		check(Map.POSITIONS[id].y > 0.0, "defense below attack " + id)
	var acquired: Dictionary = {}
	var rounds: Array[int] = []
	while true:
		var next: Array = []
		for id in model.ids():
			if not acquired.has(id) and Model.prerequisites_met(model.definition(id), acquired):
				next.append(id)
		if next.is_empty():
			break
		rounds.append(next.size())
		for id in next:
			acquired[id] = 1
	check(acquired.size() == 39 and rounds == [1, 5, 8, 8, 9, 7, 1], "synchronous reachability " + str(rounds))

func _all_skill_cases() -> void:
	for row in EXPECTED:
		var id: String = row[0]
		var model: Model = _fresh()
		var d: Dictionary = model.definition(id)
		if id != "attack":
			var locked: Dictionary = model.snapshot()
			check(not buy(model, id) and locked == model.snapshot(), "locked purchase atomic " + id)
		var reachable: bool = _reach(model, id)
		check(reachable and model.rank(id) == 1 and model.state(id) == "owned", "reachable " + id)
		if not reachable:
			continue
		check(model.eligible(id) == (d.type == "A"), "equip type " + id)
		var exact: bool = true
		while model.rank(id) < int(d.max):
			var before: Dictionary = model.snapshot()
			var cost: int = model.price(id, model.rank(id))
			if not buy(model, id):
				exact = false
				break
			exact = exact and model.snapshot().coins == before.coins - cost and model.refund_value(id) == cost
		var max_state: Dictionary = model.snapshot()
		check(exact and not buy(model, id) and max_state == model.snapshot(), "permanent maximum atomic " + id)
		var refunds: bool = true
		while model.rank(id) > 0:
			var before: Dictionary = model.snapshot()
			var amount: int = model.refund_value(id)
			if not model.refund_rank(id, rev(model)).ok:
				refunds = false
				break
			refunds = refunds and model.snapshot().coins == before.coins + amount
		check(refunds and model.rank(id) == 0 and model.snapshot().paid.get(id, []).is_empty(), "receipt refund " + id)
	var model: Model = _fresh()
	buy(model, "attack")
	buy(model, "attack")
	buy(model, "crit")
	check(model.refund_rank("attack", rev(model)).ok and model.rank("attack") == 1, "rank two to one keeps child")
	var before: Dictionary = model.snapshot()
	check(not model.refund_rank("attack", rev(model)).ok and model.snapshot() == before, "rank one to zero blocked by child")
	var fixture: Dictionary = {"req": ["a"], "owners": ["b", "c"]}
	check(Model.prerequisites_met(fixture, {"a": 1, "c": 1}) and not Model.prerequisites_met(fixture, {"a": 1}) and not Model.prerequisites_met(fixture, {"b": 1}), "AND + alternative OR")
	var stale: int = rev(model)
	buy(model, "size")
	before = model.snapshot()
	check(not model.buy_rank("size", stale).ok and before == model.snapshot(), "stale buy atomic")

func _slot_cases() -> void:
	var model: Model = _fresh()
	var active_ids: Array[String] = []
	while active_ids.size() < 18:
		var progress: bool = false
		for id in model.ids():
			if model.rank(id) == 0 and model.purchase_reason(id).is_empty():
				buy(model, id)
				progress = true
				if model.eligible(id):
					active_ids.append(id)
					var n: int = active_ids.size()
					var expected: int = 2 if n < 5 else 3 if n < 8 else 4 if n < 11 else 5 if n < 14 else 6
					check(model.capacity() == expected, "distinct active threshold " + str(n))
		if not progress:
			break
	check(active_ids.size() == 18, "18 active acquired")
	for id in ["crit", "bomb", "fire", "ice", "shield", "wallUnlock"]:
		check(model.equip_first(id, rev(model)).ok, "equip simultaneously " + id)
	var before: Dictionary = model.snapshot()
	check(not model.equip_first("crit", rev(model)).ok and not model.equip_first("attack", rev(model)).ok and before == model.snapshot(), "duplicate/passive equip atomic")
	check(model.place_skill("crit", 1, 0, rev(model)).ok and model.snapshot().slots[0] == "bomb", "slot swap")
	_slot_shrink_cases()
	for mask in range(64):
		var m: Model = Fixture.create(2)
		for i in range(6):
			if (mask & (1 << i)) == 0:
				m.unequip(i, rev(m))
		m.activate("battle")
		for i in range(6):
			before = m.snapshot()
			var id: String = before.slots[i]
			var result: Dictionary = m.buy_upgrade(i, id, int(before.revision))
			if id.is_empty():
				check(not result.ok and before == m.snapshot(), "empty upgrade atomic %d:%d" % [mask, i])
			else:
				check(result.ok and m.snapshot().coins == before.coins - m.price(id, 0), "upgrade paid %d:%d" % [mask, i])
				var after: Dictionary = m.snapshot()
				check(not m.buy_upgrade(i, id, int(before.revision)).ok and after == m.snapshot(), "stale upgrade atomic %d:%d" % [mask, i])

func _slot_shrink_cases() -> void:
	for filled in [false, true]:
		var m: Model = _fresh()
		for id in ["attack", "crit", "size", "knock", "fire", "rate", "speed", "ice"]:
			check(buy(m, id), "shrink fixture " + id)
		m.place_skill("crit", 0, -1, rev(m))
		if filled:
			m.place_skill("size", 1, -1, rev(m))
		m.place_skill("ice", 2, -1, rev(m))
		var paid: Dictionary = m.snapshot().paid
		check(m.refund_rank("fire", rev(m)).ok and m.capacity() == 2 and m.snapshot().slots[2] == "", "shrink capacity and clear overflow")
		check(m.snapshot().slots[1] == ("size" if filled else "ice") and m.rank("ice") == 1 and m.snapshot().paid.ice == paid.ice, "shrink relocate/unequip without lost receipt")
		if filled:
			check(not "ice" in m.snapshot().slots, "shrink full capacity unequips overflow")

func _effect_cases(model: Model) -> void:
	var r: Dictionary = model.skill_request("frag")
	check(r.effect.fragment_count == 4.0 and r.effect.damage_scale == 0.32 and r.effect.lifetime == 1.05 and r.effect.diameter == 6 and r.effect.pierce == 1 and not r.effect.recursive, "physical fragments exact")
	r = model.skill_request("split")
	check(r.effect.child_count == 2.0 and r.effect.maximum_generation == 2 and r.effect.max_split_per_ball == 1 and r.effect.damage_scale == 0.64 and r.effect.lifetime_cap == 3.5, "split generations and limits")
	r = model.skill_request("pierce")
	check(r.pierce == 3 and is_equal_approx(float(r.speed), model.value("speed") * 1.2) and r.effect.contact_deduplicate == "target_id", "pierce speed and distinct contact")
	r = model.skill_request("bomb")
	check(r.effect.radius == 40.0 and r.effect.damage_scale == 1.25 and r.effect.trigger == "collision_or_reflection", "bomb trigger")
	r = model.skill_request("chainbomb")
	check(r.effect.radius == 28 and r.effect.interval == 0.65 and r.effect.damage_scale == 0.72 and r.damage_coefficient == 0.75 and Model.Definitions.cooldown(model.definition("chainbomb"), 1) == 10.0, "chainbomb interval distinct from CD")
	r = model.skill_request("fire")
	check(r.effect.duration == 3.0 and is_equal_approx(float(r.effect.effective_tick_scale), 0.19 * 1.2) and r.effect.tick == 0.5 and r.damage_coefficient == 0.7, "burn exact")
	r = model.skill_request("firefrag")
	check(r.effect.burn_duration == 2.5 and r.effect.damage_scale == 0.32 and is_equal_approx(float(r.effect.effective_tick_scale), 0.19 * 1.2) and not r.effect.has("pierce"), "fire fragment own burn and no physical pierce")
	r = model.skill_request("field")
	check(r.effect.radius == 44.0 and r.effect.duration == 2.8 and r.effect.tick == 0.5 and is_equal_approx(float(r.effect.effective_tick_scale), 0.38 * 1.2), "field own duration and tick")
	r = model.skill_request("ice")
	check(r.effect.duration == 3.0 and is_equal_approx(float(r.effect.slow), 0.51) and r.effect.refresh == "stronger", "ice slow")
	r = model.skill_request("frost")
	check(r.effect.radius == 48.0 and r.effect.duration == 3.2 and r.effect.refresh_duration == 0.8 and is_equal_approx(float(r.effect.slow), 0.26), "frost refresh")
	r = model.skill_request("icicle")
	check(r.effect.icicle_count == 3.0 and r.effect.speed == 510 and r.effect.lifetime == 1.15 and r.effect.pierce == 1, "icicle exact")
	r = model.skill_request("shield")
	check(r.kind == "defense" and r.effect.duration == 8 and is_equal_approx(float(r.effect.reflection_half_ratio), 0.08) and is_equal_approx(float(r.effect.reflection_full_ratio), 0.16), "shield ratio")
	r = model.skill_request("blockade")
	check(r.effect.exclude_passed and r.effect.requires_world_line and r.effect.duration == 3.0, "blockade contract")
	r = model.skill_request("frontstop")
	check(r.effect.enemies_only and r.effect.duration == 2.0, "frontstop only enemies")

func _battle_cases() -> void:
	var model: Model = Fixture.create(2)
	model.activate("battle")
	var before: Dictionary = model.snapshot()
	check(not model.cast(0, "crit", rev(model)).ok and before == model.snapshot(), "no adapter no cooldown")
	model.set_world_adapter(_adapter)
	_accept_requests = false
	before = model.snapshot()
	check(not model.cast(0, "crit", rev(model)).ok and before == model.snapshot(), "adapter reject atomic")
	_accept_requests = true
	check(model.cast(0, "crit", rev(model)).ok, "crit accepted")
	check(is_equal_approx(float(model.snapshot().cooldowns.crit), 5.0) and _requests.back().count == 1 and is_equal_approx(float(_requests.back().damage_coefficient), 1.95), "crit request and cooldown")
	before = model.snapshot()
	check(not model.cast(0, "crit", rev(model)).ok and before == model.snapshot(), "cooldown blocks repeated cast")
	check(model.buy_upgrade(0, "crit", rev(model)).ok, "upgrade independent of cooldown")
	model.tick(1.0)
	check(is_equal_approx(float(model.snapshot().cooldowns.crit), 4.0), "cooldown tick")
	model.set_interactive(false)
	before = model.snapshot()
	model.tick(5.0)
	check(model.snapshot() == before, "pause stops ticks")
	model.set_interactive(true)
	model.activate("skill_tree")
	before = model.snapshot()
	model.tick(5.0)
	check(model.snapshot() == before, "tree stops ticks")
	check(model.place_skill("crit", 1, 0, rev(model)).ok, "move skill")
	model.activate("battle")
	check(is_equal_approx(float(model.snapshot().cooldowns.crit), 4.0) and model.snapshot().bonus.crit == 1, "screen/slot change preserves cooldown and bonus")
	_requests.clear()
	model.tick(5.0)
	var basic: int = 0
	var aux: int = 0
	for r in _requests:
		if r.source == "main":
			basic += 1
			check(r.count == 2 and r.diameter == 10.0 and r.effect.is_empty(), "basic shot")
		else:
			aux += 1
			check(r.count == 1 and is_equal_approx(float(r.damage_coefficient), 0.55) and r.effect.is_empty(), "aux shot")
	check(basic > 0 and aux == 8, "independent basic/aux timers")
	for id in model.ids():
		if not model.eligible(id):
			continue
		var r: Dictionary = model.skill_request(id)
		var defense: bool = id in ["shield", "wallUnlock", "blockade", "frontstop"]
		check(r.count == (0 if defense else 1) and r.kind == ("defense" if defense else "ball"), "request kind/count " + id)
		check(r.r == 1 and r.e == r.r + r.t, "request ranks " + id)
	_effect_cases(model)
	check(model.skill_request("frag").effect.pierce == 1 and not model.skill_request("firefrag").effect.has("pierce"), "physical fragment-only pierce")
	check(model.skill_request("wallUnlock").effect.growth_time == 3 and is_equal_approx(float(model.skill_request("wallUnlock").effect.duration), 10.75), "wall growth and duration")
	check(model.validate_wall_area(Rect2(10, 10, 5, 10), Rect2(0, 0, 100, 100), []) and not model.validate_wall_area(Rect2(10, 10, 5, 10), Rect2(0, 0, 100, 100), [Rect2(11, 12, 2, 2)]), "wall occupied validation")
	check(model.cast(3, "shield", rev(model)).ok, "shield accepted")
	check(is_equal_approx(model.shield_reflection_half_width(1000.0), 80.0) and is_equal_approx(model.shield_reflection_full_width(1000.0), 160.0), "active shield reflection widths")
	var hp: float = float(model.snapshot().hp)
	model.apply_castle_damage(30.0)
	check(is_equal_approx(float(model.snapshot().hp), hp - 4.2) and model.snapshot().shield_hp == 0.0, "defense then shield then HP")
	check(model.shield_reflection_half_width(1000.0) == 0.0, "empty shield no reflection")
	check(model.cast(5, "wallUnlock", rev(model)).ok and model.snapshot().wall_requests.size() == 1, "accepted wall state")
	model.tick(3.0)
	var wall_state: Dictionary = model.snapshot().wall_requests.values()[0]
	check(wall_state.growth_remaining == 0.0 and is_equal_approx(float(wall_state.remaining), 7.75), "independent growth and lifetime")
	model.end_battle()
	check(model.snapshot().wall_requests.is_empty(), "battle end clears wall request")
	check(model.snapshot().bonus.is_empty() and model.snapshot().cooldowns.is_empty() and model.snapshot().ended and model.rank("crit") == 1, "battle end clears temporary state")
	check(model.economy_rules().fountain_extra == 2 and model.economy_rules().heart_count == 2, "economy rules")

func _artwork_contract() -> void:
	var expected: Dictionary = {
		"attack": "attack.png",
		"rate": "rate.png",
		"crit": "crit.png",
		"critd": "critd.png",
		"size": "size.png",
		"speed": "speed.png",
		"count": "count.png",
		"knock": "knock.png",
		"frag": "frag.png",
		"fragp": "fragp.png",
		"split": "split.png",
		"resplit": "resplit.png",
		"pierce": "pierce.png",
		"life": "life.png",
		"bomb": "bomb.png",
		"chainbomb": "chainbomb.png",
		"fire": "fire.png",
		"burn": "burn.png",
		"firefrag": "firefrag.png",
		"field": "field.png",
		"ice": "ice.png",
		"slow": "slow.png",
		"frost": "frost.png",
		"icicle": "icicle.png",
		"aux": "aux_skill.png",
		"auxexpand": "auxexpand.png",
		"coin": "coin.png",
		"heart": "heart.png",
		"coinfountain": "coinfountain.png",
		"def": "def.png",
		"repair": "repair.png",
		"emergency": "emergency.png",
		"shield": "shield.png",
		"wideShield": "wide_shield.png",
		"wallUnlock": "wall_unlock.png",
		"wall": "wall.png",
	}
	var pixels: Dictionary = {
		"attack": "70520552f83325a82ff2296a11c25e9bd9cc19955b03473b192c8ef27007a122",
		"rate": "ad101f9f59f597adfae015c664dec8db4a3fed8c93670c9635b88b745a7d43be",
		"crit": "fa6c707c76321bb06417509e2cde99828a2b1a103ff95764621505c23edde4f3",
		"critd": "67c5e698caed71ee2c88a1c99c76f1995b8044ce14d407dfde65643dafd304e4",
		"size": "884b2a3808b6825cfbda77c8b2c4c7415232c06b0785de31362aee77aea4eaa0",
		"speed": "ec51ff927cdf7361f7d9d7f8d7daba65f96070c8a6cf4f46e2ea26066f186c54",
		"count": "c75e79475e4b5c40f493c7538e7f75a99485a1189a820f8a1a872795d01e69e8",
		"knock": "5e27cf7a3ac26b92d7096bfc1ae93933384eb766739a11cf505a6eb4efdcdf3d",
		"frag": "2a0dcb045cae8ba0a8bb8eff961714dea0a5aeb7e0856316501ef04e692d1e47",
		"fragp": "7c1cf33c70233cb9af2c49d6db23abbbfb4875547fe94bdb012149ca37feccce",
		"split": "60742a71a44431f3416c870136b21315a5a803f833eb1bd12f2bcb2cca270e4e",
		"resplit": "4b344f34a198774e04c84df6df6a1b866e5af1d875d15f2f182fefcd342def15",
		"pierce": "8e83cb011fada389411ac24d926e9bfd20e84157e0e9b07e57b02475e7f0e38a",
		"life": "d9efe2c2a4adca0d806ef7160eba87c1629eebb5c94905997e37f99e6594a49d",
		"bomb": "98be28f0a91305386f25f0d37c163f0764e9ad255ff9ada7ccc4363203f3ea66",
		"chainbomb": "5cd6596ad0b802c466fd7e40fa241828cdf0d8d74a2d12e273099d657caeeea5",
		"fire": "67fd6ca34263ecca3d15b58856e9fda5f90c22d798dccfc86516672dcbc8447b",
		"burn": "628088b336f90152d044c19b3187a24ddc58c262fcfd26ba7a497c4cb095d152",
		"firefrag": "e5a0086e122580a9e8a75fc25802291f8aafaf3c41eabad783fbdb233c3ae1db",
		"field": "4d1d0b614a9a8e7def47339a9f4ba86ede2b9420e88851843170817df9e0e7bb",
		"ice": "a846c36f5f84835579f9b4c7b254aa6859e87bc95ae9f69a1cd146ac5a5bbc1a",
		"slow": "07d05aa9739a02a66a478e9062a462b11985f1360f78503028f513eb3424b928",
		"frost": "7aa78da04a72189a21afd140067ca05d3f1ee881fda528853f6ebcf5b0352b77",
		"icicle": "8bd66372b6d9c817007dca5f2660d036955cd5e0a02c20985f73cf4fd5a4a6b9",
		"aux": "6e7199ea20c68306491daf67d04daac3f8cda5c46f846ae9c3ef0250cc44a5e2",
		"auxexpand": "6111ce6e8596a6500b70a5051573f8b1a84c6d124de5c3252802c5d4c41275e3",
		"coin": "9ba1e08019e2fc88a017fa83789cf8ed10d5116e6ea04b4f1d6111096c94894b",
		"heart": "e6c669c27a89bee0650ee87795dc89f57819631f5fa739449ab2bc2647dfe969",
		"coinfountain": "cd7f8f9a8fda0133df6cebd4e70196fd3104cc1550dbc814861ebedd8bf7acd4",
		"def": "898b42d6cee63511a273d92b60a5f94c3d471267d47fd16e7cfbf30c4c249b63",
		"repair": "085becbbbfa3ff31ecc657a453c13745e655f24c2d7b8ccd7caa3e3d3084f7ca",
		"emergency": "007d2fcef6fa39ee202e1e64bd560d4ddc5e809b77dbcefc4402acdac510ad97",
		"shield": "5a8cc48140802f711bf950fe150e5baf6a4a2902ba337fa2906495ddbd3d03d4",
		"wideShield": "5892a207a1e64de86e5834af2c8b0b084a77ad8326f4d47ffcb5a15a4d11b230",
		"wallUnlock": "15eb8ccf5734ceb9054631f87efbb1a7ca68d0401b7c871fc9300f12f734d209",
		"wall": "e96345dfc7cda3f9ea344a3b16a541930eb8c40c92a55e814f2468f8321b3974",
	}
	var model := Model.new()
	var other := Model.new()
	var seen: Dictionary = {}
	check(expected.size() == 36 and Map.POSITIONS.size() == 39, "artwork 36 mapped positions")
	for id in expected:
		var path: String = "res://assets/ui/approved/skill_icons/" + expected[id]
		var art: Texture2D = UI.artwork_of(model, id)
		check(Map.POSITIONS.has(id) and id in model.ids(), "artwork map ID " + id)
		check(art != null and art.resource_path == path and art.get_size() == Vector2(40, 40), "artwork path/size " + id)
		check(art != null and art == UI.artwork_of(model, id) and art == UI.artwork_of(other, id) and art == load(path), "artwork resource identity " + id)
		if art != null:
			check(not seen.has(art.get_instance_id()), "artwork unique object " + id)
			seen[art.get_instance_id()] = true
			var image: Image = art.get_image()
			check(image != null and not image.is_empty() and image.get_size() == Vector2i(40, 40), "artwork decoded image " + id)
			if image != null and not image.is_empty():
				if image.get_format() != Image.FORMAT_RGBA8:
					image.convert(Image.FORMAT_RGBA8)
				var digest := HashingContext.new()
				digest.start(HashingContext.HASH_SHA256)
				digest.update(image.get_data())
				check(digest.finish().hex_encode() == pixels[id], "artwork RGBA SHA256 " + id)
	check(seen.size() == 36 and model.ids().size() == 39 and model.definition("root").is_empty() and not Map.POSITIONS.has("root") and UI.artwork_of(model, "root") == null, "artwork complete, root not purchase definition")
	for id in ["castleHP", "blockade", "frontstop"]:
		check(UI.artwork_of(model, id) == null and id in model.ids(), "new node intentional empty artwork " + id)
	check(UI.artwork_of(model, "") == null and UI.artwork_of(model, "unknown_skill") == null, "artwork intentional null")
	check(UI.artwork_of(null, "attack") == null, "artwork null model")


func _run() -> void:
	_definitions()
	_all_skill_cases()
	_slot_cases()
	_battle_cases()
	_artwork_contract()
	if failed == 0:
		print("ARKANOID_PHASE6_MODEL_OK ", passed, "/", passed)
	else:
		printerr("ARKANOID_PHASE6_MODEL_FAIL ", failed, " passed=", passed)
	quit(0 if failed == 0 else 1)
