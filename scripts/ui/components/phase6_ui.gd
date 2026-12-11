extends RefCounted
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const Text = preload("res://scripts/ui/ui_text.gd")
const FontScale = preload("res://scripts/ui/components/phase6_font_scale.gd")
const SplitFrame = preload("res://scripts/ui/components/phase6_split_frame.gd")
const SlotFace = preload("res://scripts/ui/components/phase6_slot_face.gd")
const StatusIcon = preload("res://scripts/ui/components/phase6_status_icon.gd")
const GENERATED = preload("res://assets/ui/generated/arkanoid_theme.tres")

static func apply(root: Control) -> void:
	var inherited_font: Font = root.get_theme_default_font()
	var local: Theme = GENERATED.duplicate() as Theme
	local.default_font = inherited_font
	# Approved roles come from generated resources; unresolved roles retain their fallback.
	_install_frames(local)
	_correct_frames(local)
	root.theme = local
	if inherited_font is FontFile:
		var rasterizer := FontScale.new()
		rasterizer.name = "UIFontScale"
		rasterizer.configure(root, local, inherited_font as FontFile)
		root.add_child(rasterizer)

static func label(parent: Node, value: String, font_size: int = T.BODY) -> Label:
	var item := Label.new()
	item.text = value
	if font_size != T.BODY:
		item.add_theme_font_size_override("font_size", font_size)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(item)
	return item

static func button(parent: Node, value: String, callback: Callable, minimum: Vector2 = Vector2(0, T.BUTTON_HEIGHT)) -> Button:
	var item := Button.new()
	item.theme_type_variation = &"Phase6Command"
	item.text = value
	item.custom_minimum_size = minimum
	parent.add_child(item)
	item.pressed.connect(callback)
	return item

static func panel(parent: Node) -> PanelContainer:
	var item := PanelContainer.new()
	item.theme_type_variation = &"Phase6Panel"
	parent.add_child(item)
	return item

static func status_row(parent: Node, title: String, value: String, kind: String = "") -> Label:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)
	row.add_theme_constant_override("separation", T.GAP)
	row.custom_minimum_size.y = T.STATUS_ROW
	if not kind.is_empty():
		var marker := StatusIcon.new()
		marker.kind = kind
		if kind == "coin":
			marker.coin = row.get_theme_icon("coin", &"Phase6Resources")
		row.add_child(marker)
	var caption: Label = label(row, title)
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var number: Label = label(row, value)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	return number

# Compact identity labels are explicit translations, never blind string slicing.
static func compact_name(model: Model, id: String) -> String:
	var data: Dictionary = model.definition(id)
	var name_key: String = String(data.get("name_key", ""))
	if name_key.ends_with("_NAME"):
		return Text.get_text(StringName(name_key.trim_suffix("_NAME") + "_SHORT"))
	return name_of(model, id)

static func name_of(model: Model, id: String) -> String:
	var data: Dictionary = model.definition(id)
	return Text.get_text(StringName(data.get("name_key", "UI_UNKNOWN")))

static func artwork_of(model: Model, id: String) -> Texture2D:
	if model == null or id.is_empty():
		return null
	var artwork: Variant = model.definition(id).get("artwork")
	return artwork as Texture2D if artwork is Texture2D else null

## Identity artwork, not a price/status icon. Parent owns state and sizing.
static func skill_artwork_view(parent: Node, extent: int) -> TextureRect:
	var view := TextureRect.new()
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.custom_minimum_size = Vector2.ONE * extent
	view.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(view)
	return view

# Existing unresolved stone-slot/panel fallback. No new bitmap or artwork is introduced.
static func _pixel_frame(fill: Color, rim: Color, padding: float, rings: int = T.SLOT_FRAME, vertical_padding: float = -1.0) -> StyleBoxTexture:
	var image: Image = Image.create_empty(12, 12, false, Image.FORMAT_RGBA8)
	image.fill(fill)
	var dark: Color = rim.darkened(0.52)
	var light: Color = rim.lightened(0.20)
	for y in range(12):
		for x in range(12):
			var edge: int = mini(mini(x, 11 - x), mini(y, 11 - y))
			if edge >= rings:
				continue
			var upper: bool = y == edge or x == edge
			var ink: Color = dark if edge == 0 or edge == 3 else light if edge == 1 and upper else rim if edge == 1 or edge == 2 and upper else dark
			image.set_pixel(x, y, ink)
	var frame := StyleBoxTexture.new()
	frame.texture = ImageTexture.create_from_image(image)
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		frame.set_texture_margin(side, float(rings))
		frame.set_content_margin(side, vertical_padding if vertical_padding >= 0.0 and side in [SIDE_TOP, SIDE_BOTTOM] else padding)
	return frame

static func _install_frames(local: Theme) -> void:
	# Migrated buttons and settings controls are defined by the generated Theme.
	# The stone slot's source lineage remains unverified; retain its existing fallback.
	var slot_role: StringName = &"Phase6Slot"
	local.set_type_variation(slot_role, &"Phase6Button")
	for state in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
		var fill: Color = T.WORLD if state in [&"pressed", &"disabled"] else T.SURFACE.lightened(T.HOVER_FACTOR) if state == &"hover" else T.SURFACE
		var rim: Color = T.EDGE_LOCKED if state == &"disabled" else T.SELECTED if state in [&"pressed", &"hover_pressed"] else T.TEXT if state == &"hover" else T.FRAME
		local.set_stylebox(state, slot_role, _pixel_frame(fill, rim, T.SLOT_INSET, T.SLOT_FRAME, T.TIGHT))
	local.set_stylebox(&"focus", slot_role, local.get_stylebox(&"focus", &"Phase6Button"))
	local.set_constant(&"h_separation", slot_role, T.BUTTON_ICON_GAP)
	local.set_font_size(&"font_size", slot_role, T.BODY)
	local.set_color(&"font_disabled_color", slot_role, T.MUTED)
	for state in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		local.set_color(state, slot_role, T.TEXT)
	var graph_rims: Dictionary = {&"Phase6GraphLocked": T.EDGE_LOCKED, &"Phase6GraphReady": T.EDGE_READY, &"Phase6GraphOwned": T.EDGE_OWNED, &"Phase6GraphEquipped": T.COIN}
	for role: StringName in graph_rims:
		local.set_type_variation(role, slot_role)
		var rim: Color = graph_rims[role]
		var frame: StyleBoxTexture = _pixel_frame(T.SURFACE, rim, T.SLOT_INSET, T.SLOT_FRAME, T.TIGHT)
		local.set_stylebox(&"normal", role, SplitFrame.from_texture(frame, true))
	for variation in [&"Phase6SlotFrame", &"Phase6Detail", &"Phase6Status", &"Phase6MenuPanel"]:
		local.set_type_variation(variation, &"Phase6Panel")
		# SlotFace itself owns the identical inset for passive/interactive slots.
		var pad: float = 0.0 if variation == &"Phase6SlotFrame" else T.DETAIL_PADDING if variation == &"Phase6Detail" else T.HUD_PADDING if variation == &"Phase6Status" else T.MODAL_PADDING
		local.set_stylebox(&"panel", variation, _pixel_frame(T.SURFACE, T.FRAME, pad))
	for kind in [&"HBoxContainer", &"VBoxContainer"]:
		local.set_constant(&"separation", kind, T.GAP)
	local.set_icon(&"coin", &"Phase6Resources", price_icon())
	local.set_color(&"font_color", &"Label", T.TEXT)
	# Graph labels must remain legible where relationship lines cross their bounds.
	local.set_type_variation(&"Phase6GraphCaption", &"Label")
	var caption_surface := StyleBoxFlat.new()
	caption_surface.bg_color = T.WORLD
	for side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
		caption_surface.set_content_margin(side, 0.0)
	local.set_stylebox(&"normal", &"Phase6GraphCaption", caption_surface)
	local.set_color(&"font_color", &"CheckButton", T.TEXT)
	local.set_color(&"font_hover_color", &"CheckButton", T.TEXT)
	local.set_color(&"font_pressed_color", &"CheckButton", T.TEXT)
	local.set_stylebox(&"focus", &"CheckButton", local.get_stylebox(&"focus", &"Phase6Button"))
	# Keep the shared visible keyboard focus overlay; all slider/toggle/scroll
	# textures are now inherited from the generated Theme, not overridden here.
	local.set_stylebox(&"focus", &"ScrollContainer", local.get_stylebox(&"focus", &"Phase6Button"))

# Source access for provenance/QA; rendering continues through the installed StyleBox.
static func source_frame(style: StyleBox) -> StyleBoxTexture:
	if style is SplitFrame:
		return (style as SplitFrame).original
	return style as StyleBoxTexture

static func _correct_frames(local: Theme) -> void:
	# Explicit approved roles only; do not alter generated assets or their hash.
	for role in [&"Phase6Button", &"Phase6Command", &"Phase6MenuButton", &"Phase6Compact", &"Phase6IconButton", &"Phase6Buy", &"Phase6Slot"]:
		for state in [&"normal", &"hover", &"pressed", &"hover_pressed", &"disabled"]:
			var source: StyleBoxTexture = source_frame(local.get_stylebox(state, role))
			if source != null:
				local.set_stylebox(state, role, SplitFrame.from_texture(source, role == &"Phase6Slot"))
	for role in [&"Phase6SlotFrame", &"Phase6Detail", &"Phase6Status", &"Phase6MenuPanel"]:
		var source: StyleBoxTexture = source_frame(local.get_stylebox(&"panel", role))
		if source != null:
			local.set_stylebox(&"panel", role, SplitFrame.from_texture(source, true))
	var control_styles: Dictionary = {
		&"VScrollBar": [&"scroll", &"scroll_focus", &"grabber", &"grabber_highlight", &"grabber_pressed"],
		&"HSlider": [&"slider", &"grabber_area", &"grabber_area_highlight"]
	}
	for role in control_styles:
		for state in control_styles[role]:
			var source: StyleBoxTexture = source_frame(local.get_stylebox(state, role))
			if source != null:
				local.set_stylebox(state, role, SplitFrame.from_texture(source))

static func slot_face(parent: Control) -> SlotFace:
	var face := SlotFace.new()
	parent.add_child(face)
	face.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return face

static func row(parent: Node, spacing: int = T.GAP) -> HBoxContainer:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", spacing)
	parent.add_child(item)
	return item

static func column(parent: Node, spacing: int = T.GAP) -> VBoxContainer:
	var item := VBoxContainer.new()
	item.add_theme_constant_override("separation", spacing)
	parent.add_child(item)
	return item

static func role_button(parent: Node, value: String, callback: Callable, minimum: Vector2, variation: StringName) -> Button:
	var item: Button = button(parent, value, callback, minimum)
	item.theme_type_variation = variation
	return item

# Tiny original coin mark for purchase controls, kept separate from skill artwork.
static func price_icon() -> Texture2D:
	var image: Image = Image.create_empty(T.COIN_ICON, T.COIN_ICON, false, Image.FORMAT_RGBA8)
	image.fill(Color.TRANSPARENT)
	for y in range(T.COIN_ICON):
		for x in range(T.COIN_ICON):
			if (x <= 1 or x >= 7) and (y <= 1 or y >= 7):
				continue
			var edge: bool = x == 0 or x == 8 or y == 0 or y == 8
			image.set_pixel(x, y, T.COIN.darkened(0.45) if edge or x == 4 and y >= 2 and y <= 6 else T.COIN)
	return ImageTexture.create_from_image(image)
