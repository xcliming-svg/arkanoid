extends "res://scripts/ui/screen.gd"
const Model = preload("res://scripts/session/phase6_model.gd")
const UI = preload("res://scripts/ui/components/phase6_ui.gd")
var model: Model
var _feedback: Label

func configure(data: Dictionary) -> void:
	super.configure(data)
	model = data.get("ui_model") as Model

func _ready() -> void:
	if model == null:
		return
	_build()
	model.changed.connect(_refresh)
	get_window().focus_exited.connect(_on_focus_out)
	resized.connect(_relayout)
	prepared = true
	_refresh()
	_relayout()
	if not String(_data.get("notice", "")).is_empty():
		show_notice(StringName(_data.notice))

func _build() -> void:
	pass

func _refresh() -> void:
	pass

func _relayout() -> void:
	pass

func _exit_tree() -> void:
	var window: Window = get_window()
	if window != null and window.focus_exited.is_connected(_on_focus_out):
		window.focus_exited.disconnect(_on_focus_out)
	if model != null and model.changed.is_connected(_refresh):
		model.changed.disconnect(_refresh)

func _show_result(result: Dictionary) -> void:
	if is_instance_valid(_feedback):
		_feedback.text = "" if result.ok else Text.get_text(result.reason)

func cancel_local() -> bool:
	return false

func clear_local() -> void:
	pass

func _on_focus_out() -> void:
	if prepared and is_visible_in_tree():
		clear_local()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_on_focus_out()

func slot_size() -> int:
	return T.SLOT

func buy_height() -> int:
	return T.PURCHASE_HEIGHT
