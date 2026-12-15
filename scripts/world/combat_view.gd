extends Node2D
## Draw from the real world snapshot inside the existing battlefield camera.
const Combat = preload("res://scripts/world/combat_world.gd")
const SHEET_PATH := "res://local/legion/spritesheet.png"
var combat: Combat
var field_id: StringName
var sheet: Texture2D
var drop_textures: Dictionary = {}

func configure(value: Combat, id: StringName) -> void:
	combat = value
	field_id = id
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sheet == null and ResourceLoader.exists(SHEET_PATH,"Texture2D"):
		sheet = ResourceLoader.load(SHEET_PATH,"Texture2D") as Texture2D
	if drop_textures.is_empty():
		for key in ["normal","fire","ice","explosion","coin","heart"]:
			var path := "res://local/drop_economy/"+String(key)+".png"
			if ResourceLoader.exists(path,"Texture2D"):
				drop_textures[key] = ResourceLoader.load(path,"Texture2D") as Texture2D
	queue_redraw()

func _process(_delta: float) -> void:
	if combat != null and combat.matches_field(field_id):
		queue_redraw()

func _draw() -> void:
	if combat == null or not combat.matches_field(field_id):
		return
	var data := combat.snapshot()
	var p: Dictionary = combat.sim.profile
	draw_rect(Rect2(0,0,float(p.field_width),float(p.wall_top)),Color("#19232c"))
	draw_rect(Rect2(0,float(p.stop_y),float(p.field_width),float(p.wall_top)-float(p.stop_y)),Color("#25323d"))
	for x in range(0,int(p.field_width),32):
		draw_line(Vector2(x,0),Vector2(x,p.stop_y),Color(0.26,0.34,0.40,0.17))
	for y in range(0,int(p.stop_y),32):
		draw_line(Vector2(0,y),Vector2(p.field_width,y),Color(0.26,0.34,0.40,0.17))
	draw_line(Vector2(0,p.wall_top),Vector2(p.field_width,p.wall_top),Color("#79848e"),2.0)
	if data.enemy.blockade_active:
		var line_y: float = data.enemy.blockade_y
		draw_line(Vector2(0,line_y),Vector2(p.field_width,line_y),Color("#80e6ff"),3.0)
	for f in data.player.fields:
		if combat.sim.ended:
			break
		var tint := Color(0.95,0.35,0.10,0.20) if f.kind == "field" else Color(0.32,0.75,1.0,0.20)
		draw_circle(f.position,f.radius,tint)
	for u in data.enemy.units:
		var r: Rect2 = u.rect
		if sheet != null:
			var modulate_color := Color(1.0,0.70,0.70) if u.hit_flash else Color.WHITE
			draw_texture_rect_region(sheet,r,Rect2(u.atlas),modulate_color)
		else:
			# Missing private local asset is visible, never an invalid preload.
			draw_rect(r.grow(-2),Color("#722f41"))
		if u.variant == "E":
			draw_rect(r.grow(-1),Color("#eacb6a"),false,2.0)
		elif u.variant == "S":
			draw_line(r.position,r.position+Vector2(r.size.x,0),Color("#bde596"),2.0)
		elif u.variant == "B":
			draw_rect(r.grow(-1),Color("#d67be9") if u.boss_phase_two else Color("#ca9fdf"),false,3.0)
			var hp_bar := Rect2(r.position+Vector2(0,2),Vector2(r.size.x,5))
			draw_rect(hp_bar,Color("#322638"))
			draw_rect(Rect2(hp_bar.position,Vector2(hp_bar.size.x*float(u.hp)/float(u.max_hp),5)),Color("#ed7388"))
		if u.barrier > 0:
			if u.front_shield:
				draw_line(Vector2(r.position.x,r.end.y-1),r.end-Vector2(0,1),Color("#d6bc70"),2.0)
			else:
				draw_rect(r.grow(-2),Color("#77abef"),false,2.0)
		if u.temp_barrier > 0:
			draw_rect(r.grow(-4),Color("#6fd9ce"),false,1.0)
		if u.windup:
			draw_circle(r.get_center(),minf(r.size.x,r.size.y)*0.38,Color(1.0,0.35,0.23,0.25))
		_draw_effects(u,r)
	for token in data.drops:
		var size := Vector2(9,9) if token.kind == "coin" else Vector2(9,8)
		var texture: Texture2D = drop_textures.get(token.kind)
		if texture != null:
			draw_texture_rect(texture,Rect2(Vector2(token.position)-size*0.5,size),false)
		else:
			draw_rect(Rect2(Vector2(token.position)-size*0.5,size),Color("#FAD246") if token.kind == "coin" else Color("#DC3C46"))
	for effect in data.effects:
		if effect.kind == "heal_text":
			var label := "+<0.1" if float(effect.amount) < 0.05 else "+%.1f" % float(effect.amount)
			draw_string(ThemeDB.fallback_font,Vector2(effect.position)+Vector2(-8,-14),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#DC3C46"))
		else:
			draw_circle(effect.position,3.0,Color(1,1,1,0.55))
	for projectile in data.enemy.projectiles:
		var color: Color = {"fire":Color("#ff9955"),"ice":Color("#7ed9ff"),"magic":Color("#c09aff"),"siege":Color("#e9a6c0")}.get(projectile.element,Color.WHITE)
		draw_circle(projectile.position,projectile.radius,color)
	for ball in data.player.balls:
		if combat.sim.ended:
			break
		var texture: Texture2D = drop_textures.get(ball.visual_key)
		var size := Vector2.ONE * float(ball.radius)*2.0
		if texture != null:
			draw_texture_rect(texture,Rect2(Vector2(ball.position)-size*0.5,size),false)
		else:
			var color: Color = {"fire":Color("#F59632"),"explosion":Color("#F59632"),"ice":Color("#468CE6")}.get(ball.visual_key,Color("#F0EEF5"))
			draw_circle(ball.position,ball.radius,color)
	var half_width: float = data.player.shield_half_width
	if not combat.sim.ended and half_width > 0:
		var center := float(p.field_width)*0.5
		draw_line(Vector2(maxf(0,center-half_width),p.wall_top-1),Vector2(minf(p.field_width,center+half_width),p.wall_top-1),Color("#91daf0"),3.0)

# Indicators remain inside the sprite, away from the shield and boss HP bar.
func _draw_effects(u: Dictionary, r: Rect2) -> void:
	var c := r.get_center()
	var movement: Vector2 = u.motion
	if u.charge_warning:
		for y in [-5.0,1.0]:
			var tip := c + Vector2(0,y+4)
			draw_polyline(PackedVector2Array([tip+Vector2(-7,-5),tip,tip+Vector2(7,-5)]),Color("#ff8d48"),3.0)
	elif not movement.is_zero_approx():
		var facing := movement.normalized()
		var edge := c + facing * (r.size.x*0.5 - 4)
		var side := facing.orthogonal()*2.5
		draw_colored_polygon(PackedVector2Array([edge,edge-facing*3+side,edge-facing*3-side]),Color(1,1,1,0.75))
	if u.healing:
		draw_rect(Rect2(c-Vector2(7,2),Vector2(14,4)),Color("#68ffae"))
		draw_rect(Rect2(c-Vector2(2,7),Vector2(4,14)),Color("#68ffae"))
	var mark := r.position + Vector2(5,6)
	if u.attack_aura:
		draw_colored_polygon(PackedVector2Array([mark+Vector2(0,-3),mark+Vector2(-3,3),mark+Vector2(3,3)]),Color("#ff744d"))
	if u.defense_aura:
		draw_rect(Rect2(mark+Vector2(-3,5),Vector2(6,6)),Color("#7abaff"))
	if u.speed_aura:
		draw_circle(mark+Vector2(0,16),3.0,Color("#ffe066"))
