extends RefCounted
## Pure session state; no SceneTree or persistence dependency.
const UiModel = preload("res://scripts/session/phase6_model.gd")
const BATTLE: String = "battle"
const SKILL_TREE: String = "skill_tree"
const RESUME_IDS: Array[String] = [BATTLE, SKILL_TREE]
enum Outcome { NONE, SUCCESS, FAILURE }
var _id: String
var _resume: String
var _growth: Dictionary
var _outcome: Outcome = Outcome.NONE
var _ui_model: UiModel = UiModel.new()
var battlefield_id: StringName = &"spring"

## Runtime provider; durable campaign fields are encoded at checkpoints.
func ui_model() -> UiModel:
	return _ui_model

func _init(id: String, resume: String = BATTLE, growth: Dictionary = {}) -> void:
	_id = id
	_resume = resume
	_growth = growth.duplicate(true)

func session_id() -> String:
	return _id

# The existing durable random campaign identity survives retry and reload.
func layout_seed() -> int:
	return hash(_id)

func resume_point() -> String:
	return _resume

func outcome() -> Outcome:
	return _outcome

func snapshot() -> Dictionary:
	return {"schema_version": 1, "session_id": _id, "resume_point_id": _resume, "growth": _growth.duplicate(true)}

## Preserve unrelated legacy growth keys. Only the reserved campaign
## namespace is replaced. The caller commits after a successful durable write.
func campaign_checkpoint(stage: int, point: String) -> Dictionary:
	var data := snapshot()
	for key in data.growth.keys():
		if String(key).begins_with("campaign_"):
			if not data.growth.has("campaign_version"):
				# An older arbitrary growth key must not be overwritten.
				return {}
			if key != "campaign_version":
				data.growth.erase(key)
	data.growth.merge(_ui_model.campaign_growth(stage),true)
	data.resume_point_id = point
	return data

func accept_checkpoint(data: Dictionary) -> void:
	assert(data.session_id == _id and data.resume_point_id in RESUME_IDS)
	_growth = data.growth.duplicate(true)

func move_to(point: String) -> void:
	assert(point in RESUME_IDS)
	_resume = point

func finish(value: Outcome) -> void:
	assert(value != Outcome.NONE and _outcome == Outcome.NONE)
	_outcome = value
