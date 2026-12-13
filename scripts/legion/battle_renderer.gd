extends Node2D
## Draw only; runtime is owned by the session.
const Runtime = preload("res://scripts/legion/battle_runtime.gd")
const Atlas = preload("res://scripts/legion/monster_atlas.gd")
const Unit = preload("res://scripts/legion/enemy_state.gd")
var runtime: Runtime
var atlas := Atlas.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	atlas.load_local()

func _process(_delta: float) -> void:
	queue_redraw()

func _draw() -> void:
	if runtime == null:
		return
	var definition := runtime.field
	if definition == null:
		return
	var width := float(definition.world_size.x)
	var stop := float(definition.enemy_stop_y())
	draw_line(Vector2(0, stop), Vector2(width, stop), Color(0.4, 0.8, 0.8, 0.45), 1.0)
	for unit: Unit in runtime.enemies.units.values():
		if unit.position.y + unit.bottom() <= 0.0:
			continue
		var tint := Color.WHITE
		if unit.hit_flash > 0.0:
			tint = Color(2.0, 1.8, 1.8)
		if unit.attacking:
			draw_arc(unit.position, unit.half() + 4.0, 0.0, TAU, 16, Color(1.0, 0.35, 0.1), 2.0)
		if unit.charge_period > 0.0 and fposmod(unit.age + unit.phase, unit.charge_period) < unit.charge_warning:
			var warning_color := Color(1.0, 0.7, 0.2)
			if unit.species == 23: # §5.2 red warning
				warning_color = Color(1.0, 0.1, 0.1)
			elif unit.species == 13: # §5.2 glow before charge
				warning_color = Color(1.0, 1.0, 0.9)
				if unit.hit_flash <= 0.0:
					tint = Color(1.5, 1.5, 1.5)
			draw_arc(unit.position, unit.half() + 3.0, 0.0, TAU, 16, warning_color, 2.0)
		var tex := atlas.sprite(unit.data)
		if tex != null:
			draw_texture_rect(tex, unit.body(), false, tint)
		else:
			var color := Color.from_hsv(float(unit.species) / 49.0, 0.65, 0.85)
			draw_rect(unit.body(), color)
			draw_circle(unit.position, unit.half() * 0.3, Color(0.15, 0.15, 0.2))
		if unit.shield > 0.0:
			draw_rect(unit.front_shield(), Color(0.5, 0.65, 0.85))
		if unit.barrier > 0.0:
			draw_arc(unit.position, unit.half() + 2.0, 0.0, TAU, 16, Color(0.3, 0.7, 1.0), 2.0)
		if unit.enhanced:
			draw_rect(unit.body().grow(2), Color(1.0, 0.75, 0.12), false, 2.0)
		if unit.hp < unit.max_hp:
			var left := unit.body().position - Vector2(0, 3)
			draw_rect(Rect2(left, Vector2(unit.size_px, 2)), Color(0.2, 0.05, 0.06))
			draw_rect(Rect2(left, Vector2(unit.size_px * unit.hp / unit.max_hp, 2)), Color(0.2, 0.9, 0.3))
	for wall: Rect2 in runtime._wall_rects():
		draw_rect(wall, Color(0.5, 0.75, 0.9, 0.75))
	if runtime._active("blockade"):
		var y := float(runtime.defense.blockade.line)
		draw_line(Vector2(0, y), Vector2(width, y), Color(0.6, 0.8, 1.0), 3.0)
	for area: Dictionary in runtime.areas:
		var c := Color(1.0, 0.35, 0.1, 0.25) if area.id == "field" else Color(0.3, 0.7, 1.0, 0.25)
		draw_circle(area.position, float(area.effect.radius), c)
	for shot: Dictionary in runtime.shots:
		if not shot.dead:
			var shot_color := Color(1.0, 0.25, 0.4)
			match int(shot.get("species",0)):
				19: shot_color = Color(0.65, 0.45, 1.0) # crystal
				22: shot_color = Color(0.4, 0.85, 1.0) # ice
				44: shot_color = Color(1.0, 0.45, 0.1) # fire
			draw_circle(shot.position, Runtime.SHOT_RADIUS, shot_color)
	for ball: Dictionary in runtime.balls:
		var c := Color.WHITE
		match runtime._element(ball.id):
			"화염": c = Color(1.0, 0.48, 0.16)
			"얼음": c = Color(0.4, 0.85, 1.0)
		draw_circle(ball.position, float(ball.radius), c)
	if not runtime.ended:
		var span := runtime.shield_reflection_span()
		if span.y > span.x:
			draw_line(Vector2(span.x,definition.wall_top),Vector2(span.y,definition.wall_top),Color(0.3,0.7,1.0,0.9),3.0)
		# Same existing cannon marker and aim direction for every actual source.
		for origin: Vector2 in runtime.cannon_origins():
			var direction := runtime.aim - origin
			direction.y = minf(direction.y, -32.0)
			draw_line(origin, origin + direction.normalized() * 38.0, Color(0.8, 1.0, 0.85, 0.8), 2.0)
			draw_circle(origin, 7.0, Color(0.75, 0.9, 0.85))
