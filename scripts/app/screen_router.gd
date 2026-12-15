extends RefCounted
const Screen = preload("res://scripts/ui/screen.gd")
const ALLOWED: Dictionary = {
	"": ["title"], "title": ["menu"], "menu": ["battle", "skill_tree"],
	"battle": ["skill_tree", "result", "menu"], "skill_tree": ["battle", "result", "menu"],
	"result": ["skill_tree", "menu"]
}
const SCENES: Dictionary = {
	"title": "res://scenes/title/title.tscn",
	"menu": "res://scenes/menu/menu.tscn",
	"battle": "res://scenes/battle/battle.tscn",
	"skill_tree": "res://scenes/skill_tree/skill_tree.tscn",
	"result": "res://scenes/result/result.tscn"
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
	if scene is String and ResourceLoader.exists(scene, "PackedScene"):
		scene = ResourceLoader.load(scene, "PackedScene")
	var node: Node = scene.instantiate() if scene is PackedScene and scene.can_instantiate() else null
	if node is Screen and node.screen_id == target:
		if _mount(node, data):
			return _candidate
		abort()
	elif node != null:
		node.free()
	# A finished battle cannot resume. The result UI can build itself
	# even if its scene is missing, so the player still has a way out.
	if target == "result" and data.has("stage"):
		push_warning("Using built-in stage result screen")
		busy = true
		var fallback := Screen.new()
		fallback.screen_id = "result"
		if _mount(fallback, data):
			return _candidate
		abort()
	return _reject(target)

func _mount(screen: Screen, data: Dictionary) -> bool:
	_candidate = screen
	_candidate.configure(data)
	_candidate.hide()
	_candidate.process_mode = Node.PROCESS_MODE_DISABLED
	_host.add_child(_candidate)
	if not is_instance_valid(_candidate) or _candidate.is_queued_for_deletion() or _candidate.get_parent() != _host or not _candidate.prepared:
		return false
	_candidate.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return true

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
	current.focus_default()
	busy = false
