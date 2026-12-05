extends Control
signal intent(action: StringName)
const Layout = preload("res://scripts/ui/ui_layout.gd")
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
	shade.color = Color(0.03, 0.04, 0.06, 0.82)
	add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box: VBoxContainer = Layout.column(self)
	match mode:
		&"pause":
			Layout.label(box, &"UI_PAUSE", 32)
			_first = _button(box, &"UI_RESUME", &"close")
			_button(box, &"UI_SETTINGS", &"settings")
			_button(box, &"UI_MENU", &"confirm_menu")
			var exit_button: Button = _button(box, &"UI_EXIT_WEB" if OS.has_feature("web") else &"UI_EXIT", &"confirm_exit")
			exit_button.disabled = OS.has_feature("web")
		&"settings":
			Layout.label(box, &"UI_SETTINGS", 32)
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
	_notice = Layout.label(box, &"UI_UNKNOWN", 16)
	_notice.hide()

func _button(box: VBoxContainer, key: StringName, action: StringName) -> Button:
	return Layout.button(box, key, func() -> void: intent.emit(action))

func _add_bus(box: VBoxContainer, bus: String) -> void:
	var row := HBoxContainer.new()
	box.add_child(row)
	var name_label := Label.new()
	name_label.text = Text.get_text(StringName("UI_BUS_" + bus.to_upper()))
	name_label.custom_minimum_size.x = 80
	row.add_child(name_label)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value = float(_settings.buses[bus].volume)
	row.add_child(slider)
	if _first == null:
		_first = slider
	var number := Label.new()
	number.custom_minimum_size.x = 55
	number.text = _volume_text(slider.value)
	row.add_child(number)
	slider.value_changed.connect(func(value: float) -> void:
		_settings.buses[bus].volume = value
		number.text = _volume_text(value))
	var mute := CheckButton.new()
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
