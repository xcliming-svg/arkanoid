extends SceneTree
const Model = preload("res://scripts/session/phase6_model.gd")
const Map = preload("res://assets/ui/data/skill_map.gd")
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

func _visit(model: Model, id: String, visiting: Dictionary, visited: Dictionary) -> bool:
	if visited.has(id):
		return true
	if visiting.has(id) or model.definition(id).is_empty():
		return false
	visiting[id] = true
	for parent in model.definition(id).req:
		if not _visit(model, parent, visiting, visited):
			return false
	visiting.erase(id)
	visited[id] = true
	return true

func _reach(model: Model, id: String, wanted: int) -> bool:
	var definition: Dictionary = model.definition(id)
	for parent in definition.req:
		if not _reach(model, parent, int(definition.reqLevels[parent])):
			return false
	while model.rank(id) < wanted:
		if not buy(model, id):
			return false
	return true

func _all_skill_cases() -> void:
	var reference := Model.new()
	var visited: Dictionary = {}
	var graph_ok: bool = true
	for id in reference.ids():
		graph_ok = _visit(reference, id, {}, visited) and graph_ok
	check(graph_ok and visited.size() == 40, "V06 acyclic graph with all 40 nodes")
	if not graph_ok:
		return
	for id in reference.ids():
		var model := Model.new()
		model.activate("skill_tree")
		model.credit_coins(100000)
		var definition: Dictionary = model.definition(id)
		var requirements: bool = true
		for parent in definition.req:
			requirements = _reach(model, parent, int(definition.reqLevels[parent])) and requirements
		check(requirements and model.state(id) == "available" and model.snapshot().discovered.has(id), "V06 reachable and discovered " + id)
		if not requirements:
			continue
		var before: Dictionary = model.snapshot()
		var first_price: int = model.price(id, 0)
		check(not before.seen.has(id) and model.view_detail(id, rev(model)).ok and model.snapshot().seen.has(id), "V06 new/viewed " + id)
		check(buy(model, id) and model.rank(id) == 1 and model.snapshot().coins == before.coins - first_price and model.state(id) == "owned", "V06 first paid rank " + id)
		check(model.eligible(id) == (int(definition.extra) > 0), "V07 eligibility " + id)
		var exact: bool = true
		while model.rank(id) < int(definition.max):
			var prior: Dictionary = model.snapshot()
			var cost: int = model.price(id, model.rank(id))
			if not buy(model, id):
				exact = false
				break
			exact = exact and model.snapshot().coins == prior.coins - cost and model.refund_value(id) == cost
		before = model.snapshot()
		check(exact and model.rank(id) == int(definition.max) and model.purchase_reason(id) == &"P6_MAX" and not buy(model, id) and model.snapshot() == before, "V06 exact paid ranks/max atomic " + id)
		var refund_exact: bool = true
		while model.rank(id) > 0:
			var prior: Dictionary = model.snapshot()
			var amount: int = model.refund_value(id)
			if not model.refund_rank(id, rev(model)).ok:
				refund_exact = false
				break
			refund_exact = refund_exact and model.snapshot().coins == prior.coins + amount
		check(refund_exact and model.rank(id) == 0 and model.snapshot().paid.get(id, []).is_empty(), "V06 exact full refund " + id)

# All six original slot indices, every occupancy mask, same-revision races.
func _occupancy_matrix() -> void:
	for mask in range(64):
		var model: Model = Fixture.source_preview()
		for i in range(6):
			if (mask & (1 << i)) == 0:
				model.unequip(i, rev(model))
		model.activate("battle")
		model.credit_coins(10000)
		for i in range(6):
			var before: Dictionary = model.snapshot()
			var id: String = before.slots[i]
			var revision: int = int(before.revision)
			if id.is_empty():
				check(not model.buy_upgrade(i, id, revision).ok and model.snapshot() == before, "V04 mask %d empty %d" % [mask, i + 1])
			else:
				var price: int = model.price(id, int(before.bonus.get(id, 0)))
				var first: Dictionary = model.buy_upgrade(i, id, revision)
				var after: Dictionary = model.snapshot()
				check(first.ok and after.coins == before.coins - price and int(after.bonus.get(id, 0)) == int(before.bonus.get(id, 0)) + 1 and after.slots == before.slots and int(after.revision) == revision + 1, "V04 mask %d occupied %d" % [mask, i + 1])
				check(not model.buy_upgrade(i, id, revision).ok and model.snapshot() == after, "V04 mask %d same-revision race %d" % [mask, i + 1])

func _wall_matrix() -> void:
	var absent := Model.new()
	absent.activate("battle")
	var before: Dictionary = absent.snapshot()
	check(not absent.buy_wall(rev(absent)).ok and not absent.set_building(true, rev(absent)).ok and absent.snapshot() == before, "V05 unearned wall atomic")
	var poor: Model = Fixture.poor_wall()
	check(poor.rank("wallUnlock") == 1 and poor.snapshot().coins == 5, "V05 exact poor wall fixture")
	poor.activate("battle")
	poor.set_wall_inventory(0, 0)
	before = poor.snapshot()
	check(before.coins < poor.wall_pack() and not poor.buy_wall(rev(poor)).ok and poor.snapshot() == before, "V05 insufficient wall purchase atomic")
	var model: Model = Fixture.source_preview(true)
	model.activate("battle")
	model.credit_coins(10000)
	for stock in [0, 1, 29, 30, 31, 49, 50]:
		for placed in [0, 50 - stock]:
			model.set_wall_inventory(stock, placed)
			before = model.snapshot()
			var pack: int = mini(20, 50 - stock - placed)
			var result: Dictionary = model.buy_wall(rev(model))
			var after: Dictionary = model.snapshot()
			check(model.wall_pack() >= 0 and (result.ok and after.stock == stock + pack and after.placed == placed and after.coins == before.coins - pack and after.stock + after.placed <= 50 if pack > 0 else not result.ok and after == before), "V05 wall pack stock=%d placed=%d" % [stock, placed])

func _run() -> void:
	var m := Model.new()
	m.activate("skill_tree")
	var edges: int = 0
	var roots: int = 0
	for id in m.ids():
		var n: Dictionary = m.definition(id)
		edges += n.req.size()
		if n.req.is_empty():
			roots += 1
		check(Map.POSITIONS.has(id), "map " + id)
		for parent in n.req:
			check(not m.definition(parent).is_empty() and int(n.reqLevels[parent]) <= int(m.definition(parent).max), "prerequisite " + parent + " -> " + id)
	check(m.ids().size() == 40 and edges == 45 and roots == 5 and Map.POSITIONS.size() == 41, "V06 counts")
	var old: Dictionary = m.snapshot()
	check(not buy(m, "fragp") and m.snapshot() == old, "V06 locked preserves state")
	check(buy(m, "attack") and m.rank("attack") == 1 and m.snapshot().coins == 280, "V06 unlock cost")
	check(m.snapshot().discovered.has("size") and not m.snapshot().seen.has("size"), "V06 discovered")
	check(m.view_detail("size", rev(m)).ok and m.snapshot().seen.has("size"), "V06 view clears new")
	check(buy(m, "size"), "V06 prerequisite unlock")
	old = m.snapshot()
	check(not m.refund_rank("attack", rev(m)).ok and m.snapshot() == old, "V06 blocked refund atomic")
	check(m.refund_rank("size", rev(m)).ok and m.snapshot().coins == 280, "V06 refund exact cost")
	check(m.equip_first("attack", rev(m)).ok and m.snapshot().slots[0] == "attack", "V07 equip")
	check(buy(m, "rate") and m.equip_first("rate", rev(m)).ok, "V07 second equip")
	check(m.place_skill("attack", 1, 0, rev(m)).ok and m.snapshot().slots[0] == "rate", "V07 swap")
	old = m.snapshot()
	check(not m.place_skill("attack", 2, 1, rev(m)).ok and m.snapshot() == old, "V07 locked target")
	check(not m.place_skill("attack", 0, 1, rev(m) - 1).ok and m.snapshot() == old, "V07 stale target")
	m.activate("battle")
	old = m.snapshot()
	check(not buy(m, "attack") and m.snapshot() == old, "V09 inactive tree command")
	check(m.buy_upgrade(1, "attack", rev(m)).ok and m.snapshot().bonus.attack == 1, "V04 purchase by original slot")
	old = m.snapshot()
	check(not m.buy_upgrade(1, "rate", rev(m)).ok and m.snapshot() == old, "V04 mismatch atomic")
	check(m.buy_upgrade(1, "attack", rev(m)).ok, "V04 second purchase")
	old = m.snapshot()
	check(not m.buy_upgrade(1, "attack", rev(m)).ok and m.snapshot() == old, "V04 max")
	for hp in [0.0, 1.0, 50.0, 99.0, 100.0]:
		check(m.set_health(hp, 100.0).ok and m.snapshot().hp == hp, "V03 HP " + str(hp))
	check(m.set_health(-5.0, 100.0).ok and m.snapshot().hp == 0.0, "V03 negative clamp")
	check(m.set_health(999.0, 200.0).ok and m.snapshot().hp == 200.0, "V03 max reset and clamp")
	old = m.snapshot()
	check(not m.set_health(NAN, 200.0).ok and not m.set_health(1.0, INF).ok and not m.set_health(1.0, 0.0).ok and m.snapshot() == old, "V03 invalid preserves")
	var full: Model = Fixture.create(2)
	check(full.capacity() == 6 and not String(full.snapshot().slots[5]).is_empty(), "V07 capacity six")
	full.activate("battle")
	check(full.snapshot().stock == 0 and full.wall_pack() == 20, "V05 zero stock visible fixture")
	check(full.buy_wall(rev(full)).ok and full.snapshot().stock == 20, "V05 buy stock")
	check(full.set_building(true, rev(full)).ok and full.snapshot().building, "V05 building mode")
	full.set_interactive(false)
	check(not full.snapshot().building, "V05 modal cancels build")
	full.set_interactive(true)
	full.set_wall_inventory(50, 0)
	old = full.snapshot()
	check(not full.buy_wall(rev(full)).ok and old == full.snapshot(), "V05 max stock atomic")
	full.set_combat_status(10, 0, 0, true)
	old = full.snapshot()
	check(not full.buy_upgrade(0, "attack", rev(full)).ok and full.snapshot() == old, "V04 ended")
	var branch := Model.new()
	branch.activate("skill_tree")
	branch.credit_coins(10000)
	for id in ["attack", "rate", "size", "speed", "fire"]:
		check(buy(branch, id), "V06 specialization path " + id)
	old = branch.snapshot()
	check(branch.excluded("bomb") and branch.excluded("icicle") and not buy(branch, "bomb") and branch.snapshot() == old, "V06 subtree exclusion")
	var tight := Model.new()
	tight.activate("skill_tree")
	for i in range(5):
		check(buy(tight, "attack"), "V06 paid progression " + str(i + 1))
	check(buy(tight, "rate") and buy(tight, "def") and tight.snapshot().coins == 10, "V04 low coin setup")
	check(tight.equip_first("attack", rev(tight)).ok, "V07 low coin equip")
	tight.activate("battle")
	old = tight.snapshot()
	check(tight.upgrade_reason(0) == &"P6_POOR" and not tight.buy_upgrade(0, "attack", rev(tight)).ok and tight.snapshot() == old, "V04 insufficient coin atomic")
	var sparse: Model = Fixture.create(1)
	sparse.activate("battle")
	old = sparse.snapshot()
	check(not sparse.buy_upgrade(1, "", rev(sparse)).ok and sparse.snapshot() == old, "V04 empty original slot atomic")
	var capacity_fixture: Model = Fixture.source_preview()
	old = capacity_fixture.snapshot()
	var paid: int = capacity_fixture.refund_value("crit")
	check(capacity_fixture.refund_rank("crit", rev(capacity_fixture)).ok and capacity_fixture.capacity() == 5 and capacity_fixture.snapshot().slots[5].is_empty() and capacity_fixture.snapshot().coins == old.coins + paid, "V06/V07 capacity shrink exact refund")
	_all_skill_cases()
	_occupancy_matrix()
	_wall_matrix()
	var copy: Dictionary = branch.snapshot()
	copy.ranks.attack = 99
	check(branch.rank("attack") == 1, "V06 snapshot defensive copy")
	if failed == 0:
		print("ARKANOID_PHASE6_MODEL_OK ", passed, "/", passed)
	else:
		printerr("ARKANOID_PHASE6_MODEL_FAIL ", failed, " of ", passed + failed)
	quit(0 if failed == 0 else 1)
