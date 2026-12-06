extends Node
## Shared responsive UI policy. The world retains explicit nearest sampling.
const T = preload("res://assets/ui/generated/phase6_tokens.gd")
var _theme: Theme
var _surface: Control
var _pixel: FontFile
var _fractional: FontFile
var fractional_active: bool = false
var small_active: bool = false

func configure(surface: Control, theme: Theme, pixel: FontFile) -> void:
	_surface = surface
	_theme = theme
	_pixel = pixel
	_fractional = pixel.duplicate() as FontFile
	_fractional.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_fractional.oversampling = 2.0

func _ready() -> void:
	get_window().size_changed.connect(_sync)
	_sync()

func _exit_tree() -> void:
	var window: Window = get_window()
	if window != null and window.size_changed.is_connected(_sync):
		window.size_changed.disconnect(_sync)

func _sync() -> void:
	if not is_inside_tree() or not is_instance_valid(_surface):
		return
	var window: Window = get_window()
	var logical: Vector2i = window.content_scale_size
	if logical.x <= 0 or logical.y <= 0:
		return
	var ratio: float = minf(float(window.size.x) / logical.x, float(window.size.y) / logical.y)
	small_active = ratio < 1.0
	fractional_active = small_active or not is_equal_approx(ratio, roundf(ratio))
	# The previous rasterization-only experiment left nearest sampling active.
	# Permit smoothing at noninteger UI scales without changing world sampling.
	_surface.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR if fractional_active else CanvasItem.TEXTURE_FILTER_NEAREST
	var desired: FontFile = _fractional if fractional_active else _pixel
	if _theme.default_font != desired:
		_theme.default_font = desired
	var body: int = T.SMALL_BODY if small_active else T.BODY
	if _theme.default_font_size != body:
		_theme.default_font_size = body
	if _theme.get_font_size(&"font_size", &"Phase6Command") != body:
		_theme.set_font_size(&"font_size", &"Phase6Command", body)
