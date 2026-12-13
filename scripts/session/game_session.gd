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
const LegionRuntime = preload("res://scripts/legion/battle_runtime.gd")
var battlefield_id: StringName = &"spring"
var stage_id: int = 1
var battle: LegionRuntime

## Ephemeral Phase 6 provider; deliberately excluded from the v1 snapshot.
func ui_model() -> UiModel:
	return _ui_model

func _init(id: String, resume: String = BATTLE, growth: Dictionary = {}) -> void:
	_id = id
	_resume = resume
	_growth = growth.duplicate(true)

func session_id() -> String:
	return _id

func resume_point() -> String:
	return _resume

func outcome() -> Outcome:
	return _outcome

func snapshot() -> Dictionary:
	return {"schema_version": 1, "session_id": _id, "resume_point_id": _resume, "growth": _growth.duplicate(true)}

func move_to(point: String) -> void:
	assert(point in RESUME_IDS)
	_resume = point

func finish(value: Outcome) -> void:
	assert(value != Outcome.NONE and _outcome == Outcome.NONE)
	_outcome = value
