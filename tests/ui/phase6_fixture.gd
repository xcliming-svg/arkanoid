extends RefCounted
const Model = preload("res://scripts/session/phase6_model.gd")

static func create(kind: int) -> Model:
	var model := Model.new()
	model.activate("skill_tree")
	if kind == 0:
		return model
	model.credit_coins(20000)
	for id in ["attack", "rate", "def", "coin", "heart", "size", "speed"]:
		for level in range(5):
			model.buy_rank(id, int(model.snapshot().revision))
	model.buy_rank("repair", int(model.snapshot().revision))
	model.buy_rank("wallUnlock", int(model.snapshot().revision))
	var ids: Array[String] = ["attack", "rate", "coin", "def", "heart", "size"]
	for i in range(6):
		if kind == 1 and i not in [0, 3, 5]:
			continue
		model.place_skill(ids[i], i, -1, int(model.snapshot().revision))
	if kind == 2:
		model.credit_coins(123456789)
		model.set_wall_inventory(0, 0)
		model.set_combat_status(123456789, 6000, 0, false)
	return model

# Matched read-only source preview: index.html setPreview(true, false).
# Use normal model commands and credit precisely the observed purchase costs.
static func source_preview(with_wall: bool = false) -> Model:
	var model := Model.new()
	model.activate("skill_tree")
	var ranks: Dictionary = {"attack": 5, "rate": 5, "size": 5, "speed": 5, "def": 5, "coin": 5, "repair": 5, "crit": 1}
	if with_wall:
		ranks["wallUnlock"] = 1
	var cost: int = 0
	for id in ranks:
		for level in range(int(ranks[id])):
			cost += model.price(id, level)
	model.credit_coins(cost)
	for id in ranks:
		for level in range(int(ranks[id])):
			model.buy_rank(id, int(model.snapshot().revision))
	var slots: Array[String] = ["attack", "rate", "size", "speed", "def", "coin"]
	for i in range(slots.size()):
		model.place_skill(slots[i], i, -1, int(model.snapshot().revision))
	return model

# Exactly 5 coins left: attack ranks 250, rate 20, defense 20, wall unlock 25; credit 20.
static func poor_wall() -> Model:
	var model := Model.new()
	model.activate("skill_tree")
	model.credit_coins(20)
	for i in range(5):
		model.buy_rank("attack", int(model.snapshot().revision))
	for id in ["rate", "def", "wallUnlock"]:
		model.buy_rank(id, int(model.snapshot().revision))
	return model
