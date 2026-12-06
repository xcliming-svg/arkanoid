extends Control
signal intent(action: StringName)
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const Layout = preload("res://scripts/ui/ui_layout.gd")
const UI = preload("res://scripts/ui/components/phase6_ui.gd")
const Text = preload("res://scripts/ui/ui_text.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
var mode: StringName
var _settings: Dictionary
var _first: Control
var _notice: Label

func configure(kind: StringName, settings: Dictionary = {}) -> void:
	mode = kind
	_settings = settings.duplicate(true)

func _ready() -> void:
	var shade := ColorRect.new()
	shade.color = Color(T.SCRIM, T.SCRIM_ALPHA)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box: VBoxContainer = Layout.column(self)
	match mode:
		&"pause":
			Layout.label(box, &"UI_PAUSE", T.SCREEN_TITLE)
			_first = _button(box, &"UI_RESUME", &"close")
			_button(box, &"UI_SETTINGS", &"settings")
			_button(box, &"UI_MENU", &"confirm_menu")
			var exit_button: Button = _button(box, &"UI_EXIT_WEB" if OS.has_feature("web") else &"UI_EXIT", &"confirm_exit")
			exit_button.disabled = OS.has_feature("web")
		&"settings":
			Layout.label(box, &"UI_SETTINGS", T.SCREEN_TITLE)
			for bus in Schemas.BUSES:
				_add_bus(box, bus)
			_button(box, &"UI_APPLY", &"apply")
			_button(box, &"UI_CANCEL", &"close")
		&"confirm_new", &"confirm_menu", &"confirm_exit":
			var key: StringName = &"UI_CONFIRM_NEW"
			if mode == &"confirm_menu":
				key = &"UI_CONFIRM_MENU"
			elif mode == &"confirm_exit":
				key = &"UI_CONFIRM_EXIT"
			Layout.label(box, key)
			_first = _button(box, &"UI_CANCEL", &"close")
			_button(box, &"UI_CONFIRM", &"confirm")
	_notice = Layout.label(box, &"UI_UNKNOWN", T.BODY)
	_notice.hide()

func _button(box: VBoxContainer, key: StringName, action: StringName) -> Button:
	var button: Button = Layout.button(box, key, func() -> void: intent.emit(action))
	button.name = "Action_" + String(action)
	return button

func _add_bus(box: VBoxContainer, bus: String) -> void:
	var row: HBoxContainer = UI.row(box)
	row.name = "Bus_" + bus
	row.custom_minimum_size.y = T.SETTING_ROW
	var name_label := Label.new()
	name_label.text = Text.get_text(StringName("UI_BUS_" + bus.to_upper()))
	name_label.custom_minimum_size.x = T.SETTING_LABEL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.name = "Volume"
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.x = T.SETTING_SLIDER
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value = float(_settings.buses[bus].volume)
	row.add_child(slider)
	if _first == null:
		_first = slider
	var number := Label.new()
	number.custom_minimum_size.x = T.SETTING_VALUE
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.text = _volume_text(slider.value)
	row.add_child(number)
	slider.value_changed.connect(func(value: float) -> void:
		_settings.buses[bus].volume = value
		number.text = _volume_text(value))
	var mute := CheckButton.new()
	mute.name = "Mute"
	mute.text = Text.get_text(&"UI_MUTE")
	mute.button_pressed = bool(_settings.buses[bus].muted)
	row.add_child(mute)
	mute.toggled.connect(func(value: bool) -> void: _settings.buses[bus].muted = value)

func _volume_text(value: float) -> String:
	return Text.get_text(&"UI_VOLUME_FORMAT").format({"percent": roundi(value * 100.0)})

func settings_snapshot() -> Dictionary:
	return _settings.duplicate(true)

func focus_default() -> void:
	if is_instance_valid(_first):
		_first.grab_focus()

func show_notice(key: StringName) -> void:
	_notice.text = Text.get_text(key)
	_notice.show()
