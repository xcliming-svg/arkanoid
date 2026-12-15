extends Control
## Each screen scene selects its presentation; only typed intentions leave the UI.
signal intent(action: StringName)
@export var screen_id: String
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const Layout = preload("res://scripts/ui/ui_layout.gd")
const Text = preload("res://scripts/ui/ui_text.gd")
var _data: Dictionary = {}
var _first_focus: Control
var _continue_button: Button
var _notice: Label
var prepared: bool = false

func configure(data: Dictionary) -> void:
	_data = data.duplicate(true)

func _ready() -> void:
	var box: VBoxContainer = Layout.column(self)
	match screen_id:
		"title":
			Layout.label(box, &"UI_TITLE", T.BRAND_TITLE)
			_first_focus = _button(box, &"UI_START", &"start")
		"menu":
			Layout.label(box, &"UI_MENU", T.SCREEN_TITLE)
			_first_focus = _button(box, &"UI_NEW", &"new_game")
			_continue_button = _button(box, &"UI_CONTINUE", &"continue")
			_button(box, &"UI_SETTINGS", &"settings")
			var exit_button: Button = _button(box, &"UI_EXIT_WEB" if OS.has_feature("web") else &"UI_EXIT", &"exit")
			exit_button.disabled = OS.has_feature("web")
		"battle", "skill_tree":
			Layout.label(box, &"UI_BATTLE" if screen_id == "battle" else &"UI_TREE", T.SCREEN_TITLE)
			Layout.label(box, &"UI_FOUNDATION")
			_first_focus = _button(box, &"UI_PAUSE", &"pause")
		"result":
			if _data.has("stage"):
				_stage_result(box)
			else:
				Layout.label(box, &"UI_SUCCESS" if _data.get("success", false) else &"UI_FAILURE", T.SCREEN_TITLE)
				_first_focus = _button(box, &"UI_MENU", &"menu")
		_:
			return
	_notice = Layout.label(box, &"UI_UNKNOWN", T.BODY)
	_notice.hide()
	prepared = true
	if screen_id == "menu":
		update_menu(_data.get("can_continue", false), _data.get("notice", &""))
	elif not String(_data.get("notice", "")).is_empty():
		show_notice(_data.notice)

func _stage_result(box: VBoxContainer) -> void:
	var won := bool(_data.success)
	var target := int(_data.next_stage)
	var stage := Layout.label(box, &"UI_STAGE_NUMBER", T.HEADING)
	stage.text = stage.text % int(_data.stage)
	stage.add_theme_color_override("font_color", T.MUTED)
	var heading := Layout.label(box, &"UI_VICTORY" if won else &"UI_DEFEAT", T.BRAND_TITLE)
	heading.add_theme_color_override("font_color", T.FOCUS if won else Color("#ff9892"))
	var tally := Layout.label(box, &"UI_STAGE_KILLS", T.HEADING)
	tally.text = tally.text % int(_data.kills)
	box.add_child(HSeparator.new())
	if target > 0:
		var prompt := Layout.label(box, &"UI_STAGE_NEXT" if won else &"UI_STAGE_RETRY", T.HEADING)
		prompt.text = prompt.text % target
		_first_focus = _button(box, &"UI_TREE", &"skill_tree")
		_button(box, &"UI_MENU", &"menu")
	else:
		Layout.label(box, &"UI_CAMPAIGN_CLEAR", T.HEADING)
		_first_focus = _button(box, &"UI_MENU", &"menu")

func _button(box: VBoxContainer, key: StringName, action: StringName) -> Button:
	return Layout.button(box, key, func() -> void: intent.emit(action))

## Optional screen-owned transient interaction, delegated by the app.
func cancel_local() -> bool:
	return false

func clear_local() -> void:
	pass

func focus_default() -> void:
	if is_instance_valid(_first_focus):
		_first_focus.grab_focus()

func update_menu(can_continue: bool, notice: StringName = &"") -> void:
	if is_instance_valid(_continue_button):
		_continue_button.disabled = not can_continue
	show_notice(notice)

func show_notice(key: StringName) -> void:
	if not is_instance_valid(_notice):
		return
	_notice.visible = not key.is_empty()
	if not key.is_empty():
		_notice.text = Text.get_text(key)
