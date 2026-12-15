extends RefCounted
const Model = preload("res://scripts/session/phase6_model.gd")

static func unlock_all(model: Model) -> void:
	var progress: bool = true
	while progress:
		progress = false
		for id in model.ids():
			if model.rank(id) == 0 and model.purchase_reason(id).is_empty():
				progress = model.buy_rank(id, int(model.snapshot().revision)).ok or progress

static func create(kind: int) -> Model:
	var model := Model.new()
	model.activate("skill_tree")
	if kind == 0:
		return model
	model.credit_coins(20000)
	unlock_all(model)
	var ids: Array[String] = ["crit", "size", "fire", "shield", "ice", "blockade"]
	for i in range(ids.size()):
		if kind == 1 and i not in [0, 3, 5]:
			continue
		model.place_skill(ids[i], i, -1, int(model.snapshot().revision))
	if kind == 2:
		model.credit_coins(123456789)
		model.set_combat_status(123456789, 6000, false)
	return model

static func source_preview(with_blockade: bool = false) -> Model:
	var model: Model = create(2)
	if not with_blockade:
		model.place_skill("bomb", 5, -1, int(model.snapshot().revision))
	return model

static func poor_active() -> Model:
	var model := Model.new()
	model.activate("skill_tree")
	model.credit_coins(300) # Explicit UI affordability fixture, not new-game funds.
	for id in ["attack", "def", "crit"]:
		model.buy_rank(id, int(model.snapshot().revision))
	model.equip_first("crit", int(model.snapshot().revision))
	while model.purchase_reason("attack").is_empty():
		model.buy_rank("attack", int(model.snapshot().revision))
	return model
