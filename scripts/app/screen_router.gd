extends RefCounted
const Screen = preload("res://scripts/ui/screen.gd")
const ALLOWED: Dictionary = {
	"": ["title"], "title": ["menu"], "menu": ["battle", "skill_tree"],
	"battle": ["skill_tree", "result", "menu"], "skill_tree": ["battle", "result", "menu"],
	"result": ["menu"]
}
const SCENES: Dictionary = {
	"title": preload("res://scenes/title/title.tscn"),
	"menu": preload("res://scenes/menu/menu.tscn"),
	"battle": preload("res://scenes/battle/battle.tscn"),
	"skill_tree": preload("res://scenes/skill_tree/skill_tree.tscn"),
	"result": preload("res://scenes/result/result.tscn")
}
var _host: Control
var _scenes: Dictionary
var current: Screen
var _candidate: Screen
var busy: bool = false

func _init(host: Control, scenes: Dictionary = SCENES) -> void:
	_host = host
	_scenes = scenes.duplicate()

func current_id() -> String:
	return current.screen_id if is_instance_valid(current) else ""

func prepare(target: String, data: Dictionary) -> Screen:
	if busy or not (target in ALLOWED.get(current_id(), [])):
		push_warning("Rejected screen transition: %s -> %s" % [current_id(), target])
		return null
	if target in ["battle", "skill_tree", "result"] and String(data.get("session_id", "")).is_empty():
		push_warning("Session required for screen: " + target)
		return null
	busy = true
	var scene: Variant = _scenes.get(target)
	if not scene is PackedScene or not scene.can_instantiate():
		return _reject(target)
	var node: Node = scene.instantiate()
	if not node is Screen:
		if node != null:
			node.free()
		return _reject(target)
	_candidate = node as Screen
	if _candidate.screen_id != target:
		abort()
		return null
	_candidate.configure(data)
	_candidate.hide()
	_candidate.process_mode = Node.PROCESS_MODE_DISABLED
	_host.add_child(_candidate)
	_candidate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if not _candidate.prepared:
		abort()
		return null
	return _candidate

func _reject(target: String) -> Screen:
	busy = false
	push_warning("Screen could not be prepared: " + target)
	return null

func abort() -> void:
	if is_instance_valid(_candidate):
		if _candidate.get_parent() != null:
			_candidate.get_parent().remove_child(_candidate)
		_candidate.queue_free()
	_candidate = null
	busy = false

func commit() -> void:
	assert(busy and is_instance_valid(_candidate))
	if is_instance_valid(current):
		current.hide()
		current.process_mode = Node.PROCESS_MODE_DISABLED
		_host.remove_child(current)
		current.queue_free()
	current = _candidate
	_candidate = null
	current.process_mode = Node.PROCESS_MODE_INHERIT
	current.show()
	busy = false
	current.focus_default()
