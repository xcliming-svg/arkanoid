extends Control
## Shared visual content, never the owner of commands or hit testing.
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
var _key: Label
var _name: Label
var _value: Label
var _artwork: TextureRect
var _artwork_texture: Texture2D
var _reserved_identity: bool = false
var _content: Array[String] = ["", "", ""]
var _accent: bool = false
var _graph_compact: bool = false
var _graph_icon_only: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_artwork = TextureRect.new()
	_artwork.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_artwork.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_artwork.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_artwork.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_artwork.texture = _artwork_texture
	add_child(_artwork)
	_key = _make_label(HORIZONTAL_ALIGNMENT_LEFT, T.MUTED)
	_name = _make_label(HORIZONTAL_ALIGNMENT_CENTER, T.TEXT)
	_value = _make_label(HORIZONTAL_ALIGNMENT_RIGHT, T.TEXT)
	resized.connect(_layout)
	theme_changed.connect(_layout_deferred)
	_apply_content()

func _make_label(alignment: HorizontalAlignment, color: Color) -> Label:
	var item := Label.new()
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	item.horizontal_alignment = alignment
	item.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	item.clip_text = true
	item.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	item.add_theme_font_size_override("font_size", T.BODY)
	item.add_theme_color_override("font_color", color)
	add_child(item)
	return item

func present(key: String, caption: String, value: String, accent: bool = false) -> void:
	_content = [key, caption, value]
	_accent = accent
	if is_instance_valid(_key):
		_apply_content()

## Graph faces display no textual information. Keep the legacy artwork
## extent calculation, and center the icon in the unchanged frame.
func set_graph_icon_only(value: bool) -> void:
	_graph_icon_only = value
	_layout()

## Preserve the existing compact artwork extent at small zoom.
func set_graph_compact(value: bool) -> void:
	_graph_compact = value
	_layout()

func rank_is_external(target: Vector2) -> bool:
	if _artwork_texture == null and not _reserved_identity:
		return false
	var line: float = maxf(_key.get_combined_minimum_size().y, _value.get_combined_minimum_size().y)
	return target.y - 2.0 * T.SLOT_INSET - line - T.MICRO < 24.0

## Optional skill art occupies the identity area while the rank remains separate.
func set_artwork(texture: Texture2D, reserve_identity: bool = false) -> void:
	if texture == _artwork_texture and reserve_identity == _reserved_identity:
		return
	_artwork_texture = texture
	_reserved_identity = reserve_identity
	if is_instance_valid(_artwork):
		_artwork.texture = texture
		_layout()

func _apply_content() -> void:
	_key.text = _content[0]
	_name.text = _content[1]
	_value.text = _content[2]
	_value.add_theme_color_override("font_color", T.COIN if _accent else T.TEXT)
	_layout()

func _layout_deferred() -> void:
	_layout.call_deferred()

func _fit_label(item: Label, preferred: int, available: float) -> void:
	var font: Font = item.get_theme_font("font")
	var wanted: int = preferred
	if font.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, wanted).x > available:
		wanted = T.BODY
	if item.get_theme_font_size("font_size") != wanted:
		item.add_theme_font_size_override("font_size", wanted)

func _layout() -> void:
	if not is_instance_valid(_key):
		return
	var inset: float = T.SLOT_INSET
	var width: float = maxf(0, size.x - 2.0 * inset)
	var height: float = maxf(0, size.y - 2.0 * inset)
	var preferred: int = get_theme_default_font_size()
	var has_index: bool = not _key.text.is_empty()
	_fit_label(_key, preferred, T.ICON_CELL)
	_fit_label(_name, preferred, width)
	_fit_label(_value, preferred, maxf(0.0, width - T.ICON_CELL - T.MICRO) if has_index else width)
	var line: float = maxf(_key.get_combined_minimum_size().y, maxf(_name.get_combined_minimum_size().y, _value.get_combined_minimum_size().y))
	if not _name.text.is_empty() and (has_index or not _value.text.is_empty()) and height < 2.0 * line + T.MICRO:
		for item in [_key, _name, _value]:
			if item.get_theme_font_size("font_size") != T.BODY:
				item.add_theme_font_size_override("font_size", T.BODY)
		line = maxf(_key.get_combined_minimum_size().y, maxf(_name.get_combined_minimum_size().y, _value.get_combined_minimum_size().y))
	if _artwork_texture != null or _reserved_identity:
		_layout_artwork(inset, width, height, line, has_index)
		return
	_artwork.hide()
	_artwork.size = Vector2.ZERO
	# A standard slot presents two rows: index + value, then identity.
	# A graph's rank-only face (or genuinely tiny zoomed face) uses one row.
	var has_key: bool = not _key.text.is_empty()
	var has_name: bool = not _name.text.is_empty()
	var has_value: bool = not _value.text.is_empty()
	var two_rows: bool = has_name and (has_key or has_value) and height >= 2.0 * line + T.MICRO
	_key.visible = two_rows and has_key
	_name.visible = has_name and (two_rows or not has_value)
	_value.visible = has_value
	var top: float = inset + floorf(maxf(0.0, height - (2.0 * line + T.MICRO if two_rows else line)) / 2.0)
	var key_width: float = minf(width, T.ICON_CELL) if _key.visible else 0.0
	var value_left: float = key_width + T.MICRO if _key.visible else 0.0
	_key.position = Vector2(inset, top)
	_key.size = Vector2(key_width, line)
	_value.position = Vector2(inset + value_left, top)
	_value.size = Vector2(maxf(0.0, width - value_left), line)
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if two_rows and has_key else HORIZONTAL_ALIGNMENT_CENTER
	_name.position = Vector2(inset, top + line + T.MICRO if two_rows else top)
	_name.size = Vector2(width, line)
	if _graph_icon_only:
		_key.hide()
		_name.hide()
		_value.hide()

func _layout_artwork(inset: float, width: float, height: float, line: float, has_key: bool) -> void:
	var has_value: bool = not _value.text.is_empty()
	var info: bool = (has_key or has_value) and not _graph_compact
	_key.visible = info and has_key
	_value.visible = info and has_value
	_name.hide()
	var key_width: float = minf(width, T.ICON_CELL) if _key.visible else 0.0
	var value_left: float = key_width + T.MICRO if _key.visible else 0.0
	_key.position = Vector2(inset, inset)
	_key.size = Vector2(key_width, line)
	_value.position = Vector2(inset + value_left, inset)
	_value.size = Vector2(maxf(0.0, width - value_left), line)
	_value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT if _key.visible else HORIZONTAL_ALIGNMENT_CENTER
	var art_top: float = inset + line + T.MICRO if info else inset
	var art_height: float = maxf(0.0, size.y - inset - art_top)
	var extent: float = floorf(minf(40.0, minf(width, art_height)))
	_artwork.position = Vector2(inset + floorf((width - extent) / 2.0), art_top + floorf((art_height - extent) / 2.0))
	_artwork.size = Vector2.ONE * extent
	_artwork.visible = extent > 0.0 and _artwork_texture != null
	if _graph_icon_only:
		_key.hide()
		_name.hide()
		_value.hide()
		_artwork.position = Vector2(inset + floorf((width - extent) / 2.0), inset + floorf((height - extent) / 2.0))
