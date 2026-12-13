extends Control
const Model = preload("res://scripts/session/phase6_model.gd")
const Screen = preload("res://scripts/ui/phase6_screen.gd")
const UI = preload("res://scripts/ui/components/phase6_ui.gd")
const Text = preload("res://scripts/ui/ui_text.gd")
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const Fixture = preload("res://tests/ui/phase6_fixture.gd")
const Map = preload("res://assets/ui/data/skill_map.gd")
const BATTLE = preload("res://scenes/battle/battle.tscn")
const TREE = preload("res://scenes/skill_tree/skill_tree.tscn")
const FONT = preload("res://assets/ui/fonts/fusion-pixel-10px-proportional-ko.ttf")
var model: Model
var screen: Screen
var host: Control
var tools: HBoxContainer
var _chrome_visible: bool = true
var fixture_kind: int = 0
var page: String = "battle"
var hp_values: Array[float] = [0.0, 1.0, 50.0, 99.0, 100.0]
var hp_index: int = 4
var state_panel: PanelContainer
var artwork_grid: GridContainer

func _ready() -> void:
	TranslationServer.set_locale("ko")
	var local: Theme = UI.GENERATED.duplicate() as Theme
	var font: FontFile = FONT.duplicate() as FontFile
	font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	font.oversampling = 1.0
	local.default_font = font
	theme = local
	UI.apply(self)
	# Match the production Main/ScreenHost input transparency. Otherwise the
	# QA wrapper consumes playfield touch before Battle._unhandled_input.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var layout := VBoxContainer.new()
	layout.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(layout)
	layout.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tools = HBoxContainer.new()
	layout.add_child(tools)
	UI.label(tools, Text.get_text(&"P6_GALLERY"))
	UI.button(tools, Text.get_text(&"P6_GALLERY_BATTLE"), show_page.bind("battle"))
	UI.button(tools, Text.get_text(&"P6_GALLERY_TREE"), show_page.bind("skill_tree"))
	UI.button(tools, Text.get_text(&"P6_SLOT_FIXTURE"), _cycle_fixture)
	UI.button(tools, Text.get_text(&"P6_HP_FIXTURE"), _cycle_hp)
	UI.button(tools, Text.get_text(&"P6_GALLERY_STATES"), show_page.bind("states"))
	UI.button(tools, "Artwork 39", show_page.bind("skill_icons"))
	host = Control.new()
	host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	layout.add_child(host)
	set_fixture(0)
	print("ARKANOID_PHASE6_GALLERY_READY")

func set_chrome_visible(value: bool) -> void:
	_chrome_visible = value
	tools.visible = value

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		set_chrome_visible(not _chrome_visible)
		get_viewport().set_input_as_handled()

func set_fixture(kind: int) -> void:
	fixture_kind = kind
	model = Fixture.create(kind)
	show_page(page)

func _cycle_fixture() -> void:
	set_fixture((fixture_kind + 1) % 3)

func _cycle_hp() -> void:
	hp_index = (hp_index + 1) % hp_values.size()
	model.set_health(hp_values[hp_index], 100.0)

func show_page(value: String) -> void:
	if is_instance_valid(screen):
		screen.clear_local()
		host.remove_child(screen)
		screen.queue_free()
		screen = null
	if is_instance_valid(state_panel):
		host.remove_child(state_panel)
		state_panel.queue_free()
		state_panel = null
	page = value
	if page == "states":
		_show_states()
		return
	if page == "skill_icons":
		_show_skill_icons()
		return
	var scene: PackedScene = BATTLE if page == "battle" else TREE
	screen = scene.instantiate() as Screen
	screen.configure({"session_id": "gallery", "ui_model": model})
	screen.intent.connect(_intent)
	host.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	model.activate(page)
	screen.focus_default()

func _intent(action: StringName) -> void:
	if action in [&"battle", &"skill_tree"]:
		show_page(String(action))

func _show_states() -> void:
	model.activate("")
	state_panel = UI.panel(host)
	state_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := VBoxContainer.new()
	state_panel.add_child(box)
	UI.label(box, Text.get_text(&"P6_GALLERY_STATES"), T.HEADING)
	UI.label(box, Text.get_text(&"P6_GALLERY_LONG"))
	var row := HBoxContainer.new()
	box.add_child(row)
	for color in [T.WORLD, T.SURFACE, T.TEXT, T.MUTED, T.FRAME, T.FOCUS, T.SELECTED, T.COIN, T.DANGER, T.EDGE_LOCKED, T.EDGE_READY, T.EDGE_OWNED]:
		var cell := VBoxContainer.new()
		row.add_child(cell)
		var swatch := ColorRect.new()
		swatch.color = color
		swatch.custom_minimum_size = Vector2(T.SLOT, T.SLOT)
		cell.add_child(swatch)
		var hex: Label = UI.label(cell, color.to_html(false))
		hex.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UI.button(box, Text.get_text(&"P6_DISABLED"), func() -> void: pass).disabled = true
	var selected: Button = UI.button(box, Text.get_text(&"P6_SELECTED"), func() -> void: pass)
	selected.toggle_mode = true
	selected.set_pressed_no_signal(true)
	var focus: Button = UI.button(box, Text.get_text(&"P6_FOCUS"), func() -> void: pass)
	focus.grab_focus()

## Audit-only: all IDs, original transparent canvas, nearest sampling at three extents.
func _show_skill_icons() -> void:
	model.activate("")
	state_panel = UI.panel(host)
	state_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := UI.column(state_panel, T.MICRO)
	UI.label(box, "V5 skill artwork · 40 / 32 / 24 px · local QA only", T.HEADING)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(scroll)
	var grid := GridContainer.new()
	artwork_grid = grid
	grid.columns = 5
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", T.GAP)
	grid.add_theme_constant_override("v_separation", T.MICRO)
	scroll.add_child(grid)
	for id in Map.POSITIONS:
		var cell: VBoxContainer = UI.column(grid, 0)
		var images: HBoxContainer = UI.row(cell, T.MICRO)
		for extent in [40, 32, 24]:
			var art: TextureRect = UI.skill_artwork_view(images, extent)
			art.texture = UI.artwork_of(model, id)
			art.set_meta(&"skill_id", id)
			art.set_meta(&"sample_extent", extent)
		UI.label(cell, id)
