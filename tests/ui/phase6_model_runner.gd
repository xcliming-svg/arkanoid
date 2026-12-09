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
		"coinpass": "coinpass.png",
		"coinfountain": "coinfountain.png",
		"def": "def.png",
		"repair": "repair.png",
		"emergency": "emergency.png",
		"shield": "shield.png",
		"wideShield": "wide_shield.png",
		"wallUnlock": "wall_unlock.png",
		"wall": "wall.png",
		"wallpass": "wallpass.png",
		"wallknock": "wallknock.png",
		"wallheal": "wallheal.png"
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
		"coinpass": "e6fe4c0fc8c8aa86b491f6038f19241439c6f4626642197f407df3f919cf15ed",
		"coinfountain": "cd7f8f9a8fda0133df6cebd4e70196fd3104cc1550dbc814861ebedd8bf7acd4",
		"def": "898b42d6cee63511a273d92b60a5f94c3d471267d47fd16e7cfbf30c4c249b63",
		"repair": "085becbbbfa3ff31ecc657a453c13745e655f24c2d7b8ccd7caa3e3d3084f7ca",
		"emergency": "007d2fcef6fa39ee202e1e64bd560d4ddc5e809b77dbcefc4402acdac510ad97",
		"shield": "5a8cc48140802f711bf950fe150e5baf6a4a2902ba337fa2906495ddbd3d03d4",
		"wideShield": "5892a207a1e64de86e5834af2c8b0b084a77ad8326f4d47ffcb5a15a4d11b230",
		"wallUnlock": "15eb8ccf5734ceb9054631f87efbb1a7ca68d0401b7c871fc9300f12f734d209",
		"wall": "e96345dfc7cda3f9ea344a3b16a541930eb8c40c92a55e814f2468f8321b3974",
		"wallpass": "efa663b65e1d70d143ab551159c8216d112e7e99d89d15e521ad21af8f9ae1aa",
		"wallknock": "05892d9655932d149d062c36d6397f200a3753d73869cd757c19d12c3cbb6a09",
		"wallheal": "6a63877051fc225e62b68e3e5ca87f293fb87e44557ea1f7c22af5fdc30fe349"
	}
	var model := Model.new()
	var other := Model.new()
	var seen: Dictionary = {}
	check(expected.size() == 40 and Map.POSITIONS.size() == 40, "artwork 40 mapped positions")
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
	check(seen.size() == 40 and model.ids().size() == 40 and model.definition("root").is_empty() and not Map.POSITIONS.has("root") and UI.artwork_of(model, "root") == null, "artwork complete, root not purchase definition")
	check(UI.artwork_of(model, "") == null and UI.artwork_of(model, "unknown_skill") == null, "artwork intentional null")
	check(UI.artwork_of(null, "attack") == null, "artwork null model")

func _sequential_cases() -> void:
	var model := Model.new()
	model.activate("skill_tree")
	model.credit_coins(10000)
	check(model.snapshot().discovered.keys() == ["attack"] and model.purchase_reason("attack").is_empty(), "sequential initial attack only")
	var chain: Array[String] = ["attack", "rate", "def", "coin", "heart"]
	var positions: Dictionary = {}
	for id in model.ids():
		var point: Vector2 = Map.POSITIONS[id]
		positions[point] = true
	check(positions.size() == 40 and Map.POSITIONS.attack == Vector2.ZERO, "fixed map 40 unique positions")
	# Independent approved relative layout snapshot; no product JSON dependency.
	var approved: Dictionary = {
		"attack": Vector2(0, 0),
		"rate": Vector2(128, -128),
		"crit": Vector2(-128, 0),
		"size": Vector2(-128, -128),
		"speed": Vector2(0, -256),
		"count": Vector2(256, -256),
		"def": Vector2(512, -128),
		"coin": Vector2(384, -256),
		"critd": Vector2(-256, 0),
		"knock": Vector2(0, -128),
		"frag": Vector2(-256, -256),
		"split": Vector2(-384, -128),
		"pierce": Vector2(128, -384),
		"life": Vector2(128, -256),
		"bomb": Vector2(-128, -384),
		"fire": Vector2(-256, -384),
		"ice": Vector2(0, -384),
		"fragp": Vector2(128, -512),
		"resplit": Vector2(-384, -256),
		"aux": Vector2(256, -384),
		"burn": Vector2(-256, -512),
		"firefrag": Vector2(-384, -384),
		"slow": Vector2(0, -512),
		"frost": Vector2(0, -640),
		"icicle": Vector2(0, -768),
		"field": Vector2(-256, -640),
		"repair": Vector2(768, -128),
		"shield": Vector2(512, -256),
		"wallUnlock": Vector2(640, -256),
		"wall": Vector2(640, -384),
		"wallpass": Vector2(640, -512),
		"coinpass": Vector2(640, -640),
		"chainbomb": Vector2(-128, -512),
		"auxexpand": Vector2(256, -512),
		"emergency": Vector2(768, -256),
		"heart": Vector2(384, -384),
		"wideShield": Vector2(512, -384),
		"coinfountain": Vector2(640, -768),
		"wallknock": Vector2(768, -512),
		"wallheal": Vector2(512, -512)
	}
	var prerequisites: Dictionary = {
		"attack": {},
		"rate": {"attack": 1},
		"crit": {"attack": 1},
		"size": {"attack": 1},
		"speed": {"rate": 1},
		"count": {"rate": 1},
		"coin": {"def": 1},
		"critd": {"crit": 1},
		"knock": {"size": 1},
		"frag": {"size": 1},
		"split": {"size": 1},
		"pierce": {"speed": 1},
		"life": {"speed": 1},
		"bomb": {"size": 1, "speed": 1},
		"fire": {"size": 1, "speed": 1},
		"ice": {"size": 1, "speed": 1},
		"fragp": {"frag": 2, "pierce": 1},
		"resplit": {"split": 2},
		"aux": {"count": 1, "life": 1},
		"burn": {"fire": 1},
		"firefrag": {"fire": 1, "frag": 1},
		"slow": {"ice": 1},
		"icicle": {"frost": 1, "frag": 1},
		"def": {"rate": 1},
		"field": {"burn": 2},
		"frost": {"slow": 1},
		"repair": {"def": 1},
		"shield": {"def": 1},
		"wallUnlock": {"def": 1},
		"wall": {"wallUnlock": 1},
		"wallpass": {"wall": 1},
		"coinpass": {"wallpass": 1, "coin": 1},
		"chainbomb": {"bomb": 2},
		"auxexpand": {"aux": 1},
		"emergency": {"repair": 1},
		"heart": {"coin": 1},
		"wideShield": {"shield": 2},
		"coinfountain": {"coinpass": 1},
		"wallknock": {"wall": 1, "knock": 1},
		"wallheal": {"wall": 1, "heart": 1}
	}
	for id in approved:
		check(Map.POSITIONS.get(id) == approved[id], "clean_opt approved relative position " + id)
		var definition: Dictionary = model.definition(id)
		check(definition.reqLevels == prerequisites[id] and definition.req.size() == prerequisites[id].size(), "clean_opt approved prerequisite ranks " + id)
		for parent in definition.req:
			check(prerequisites[id].has(parent), "clean_opt approved prerequisite " + parent + ":" + id)
	check(not positions.has(Map.JUNCTION) and Map.JUNCTION == Vector2(-128, -256), "clean_opt junction is not a node")
	for i in range(1, chain.size()):
		var id: String = chain[i]
		var parent: String = chain[i - 1]
		var data: Dictionary = model.definition(id)
		check(data.req == [parent] and data.reqLevels == {parent: 1}, "sequential direct prerequisite " + id)
		check(Map.POSITIONS[id] == approved[id] and Map.POSITIONS[parent] == approved[parent], "sequential approved relative placement " + id)
		var before: Dictionary = model.snapshot()
		check(not buy(model, id) and model.snapshot() == before, "sequential no skip " + id)
		check(buy(model, parent) and model.purchase_reason(id).is_empty() and model.snapshot().discovered.has(id), "sequential one base rank " + id)
	check(buy(model, "heart"), "sequential final heart")
	for i in range(chain.size() - 1):
		var before: Dictionary = model.snapshot()
		check(not model.refund_rank(chain[i], rev(model)).ok and model.snapshot() == before, "sequential dependent refund atomic " + chain[i])
	var branch := Model.new()
	branch.activate("skill_tree")
	branch.credit_coins(10000)
	for i in range(5):
		check(buy(branch, "attack"), "attack repeat " + str(i))
	check(branch.snapshot().discovered.size() == 4 and branch.purchase_reason("def") == &"P6_LOCKED" and branch.purchase_reason("coin") == &"P6_LOCKED" and branch.purchase_reason("heart") == &"P6_LOCKED", "attack ranks cannot skip chain")
	check(buy(branch, "crit") and buy(branch, "size") and buy(branch, "split") and branch.rank("rate") == 0, "independent branches")
	check(branch.snapshot().discovered.has("bomb") and branch.purchase_reason("bomb") == &"P6_LOCKED", "partial specialization discovery")
	check(branch.equip_first("split", rev(branch)).ok, "split bonus equip")
	branch.activate("battle")
	check(branch.buy_upgrade(0, "split", rev(branch)).ok, "split battle bonus")
	branch.activate("skill_tree")
	var before: Dictionary = branch.snapshot()
	check(branch.rank("split") == 1 and before.bonus.get("split", 0) == 1 and not buy(branch, "resplit") and branch.snapshot() == before, "battle bonus excluded from base prerequisites")
	check(buy(branch, "split") and buy(branch, "resplit"), "split base two permits resplit")
	var refund := Model.new()
	refund.activate("skill_tree")
	check(buy(refund, "attack") and refund.equip_first("attack", rev(refund)).ok, "refund setup")
	refund.activate("battle")
	check(refund.buy_upgrade(0, "attack", rev(refund)).ok, "attack battle bonus")
	refund.activate("skill_tree")
	check(refund.refund_rank("attack", rev(refund)).ok and refund.rank("attack") == 0, "refund base attack")
	check(refund.snapshot().discovered.size() == 4 and refund.snapshot().discovered.has("rate") and refund.purchase_reason("rate") == &"P6_LOCKED", "discovery persists after refund even with bonus")
	var locked: Dictionary = refund.snapshot()
	check(not buy(refund, "rate") and refund.snapshot() == locked, "refunded parent cannot be replaced by bonus")

func _run() -> void:
	_artwork_contract()
	_sequential_cases()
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
		check(n.req.size() == n.reqLevels.size(), "prerequisite key count " + id)
		for parent in n.req:
			check(not m.definition(parent).is_empty() and int(n.reqLevels.get(parent, 0)) >= 1 and int(n.reqLevels.get(parent, 0)) <= int(m.definition(parent).max), "prerequisite " + parent + " -> " + id)
	check(m.ids().size() == 40 and edges == 49 and roots == 1 and Map.POSITIONS.size() == 40 and m.definition("attack").req.is_empty(), "V06 counts")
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
