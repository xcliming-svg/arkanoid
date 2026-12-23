extends Node2D
## Draw from the real world snapshot inside the existing battlefield camera.
const Combat = preload("res://scripts/world/combat_world.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const AIM_DOT_SPACING := 12.0
const AIM_ALPHA := [0.85,0.50,0.25]
const AIM_REFRESH_TICKS := 3
const SHEET_PATH := "res://local/legion/spritesheet.png"
const FX_FONT = preload("res://assets/ui/fonts/fusion-pixel-10px-proportional-latin.ttf")
const PixelArt = preload("res://scripts/world/environment/pixel_siege_art.gd")
var combat: Combat
var field_id: StringName
var sheet: Texture2D
var _lit_sheet: Texture2D
var drop_textures: Dictionary = {}
var environment: BattlefieldEnvironment
var _snapshot: Dictionary = {}
var _overlay: Node2D
var _cores: Dictionary = {}
var _fx_textures: Dictionary = {}
var _fx_catalog: Dictionary = {}
var _aim_model: Model
var _aim_segments: Array[Dictionary] = []
var _aim_tick := -1
var _aim_point := Vector2.INF
var _aim_shield := -1.0

func _ready() -> void:
	_overlay = Node2D.new()
	_overlay.name = "CombatOverlay"
	_overlay.z_index = 2 # Relative to CombatView (world z=3).
	add_child(_overlay)
	_overlay.draw.connect(_draw_overlay)
	_load_fx()
	visibility_changed.connect(_prepare_frame)

func configure(value: Combat, id: StringName, aim_model: Model = null) -> void:
	_aim_model = aim_model
	_aim_segments.clear()
	_aim_tick = -1
	_aim_point = Vector2.INF
	_aim_shield = -1.0
	if combat != value and is_instance_valid(environment):
		environment.clear_dynamic(self)
	combat = value
	field_id = id
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if sheet == null and ResourceLoader.exists(SHEET_PATH,"Texture2D"):
		sheet = ResourceLoader.load(SHEET_PATH,"Texture2D") as Texture2D
		_lit_sheet = PixelArt.lit_monsters(sheet)
	if combat != null:
		combat.fx.configure_atlas(sheet)
	if sheet == null and value != null:
		push_warning("Monster atlas unavailable, using fallback and skipping shadows: " + SHEET_PATH)
	if drop_textures.is_empty():
		for key in ["normal","fire","ice","explosion","coin","heart"]:
			var path := "res://local/drop_economy/"+String(key)+".png"
			if ResourceLoader.exists(path,"Texture2D"):
				drop_textures[key] = ResourceLoader.load(path,"Texture2D") as Texture2D
	_prepare_frame()

func _process(_delta: float) -> void:
	_prepare_frame()

func _prepare_frame() -> void:
	if not is_visible_in_tree() or combat == null or not combat.matches_field(field_id):
		_aim_segments.clear()
		_aim_tick = -1
		if _snapshot.is_empty():
			return
		_snapshot = {}
		if is_instance_valid(environment):
			environment.clear_dynamic(self)
	else:
		_snapshot = combat.snapshot()
		_update_aim_preview()
		if is_instance_valid(environment):
			environment.submit_monsters(self,sheet,_snapshot.enemy.units)
	queue_redraw()
	if is_instance_valid(_overlay):
		_overlay.queue_redraw()

func _update_aim_preview() -> void:
	if _aim_model == null or not combat.player.gameplay_collision_enabled or combat.commands_locked():
		_aim_segments.clear()
		_aim_tick = -1
		return
	var tick := combat.sim.now_tick
	var point := combat.player.aim
	var shield := _aim_model.shield_reflection_half_width(float(combat.sim.profile.field_width))
	# Aim and shield changes are immediate; moving enemies refresh at 20 Hz.
	if _aim_tick >= 0 and tick >= _aim_tick and tick-_aim_tick < AIM_REFRESH_TICKS and point == _aim_point and shield == _aim_shield:
		return
	_aim_tick = tick
	_aim_point = point
	_aim_shield = shield
	_aim_segments = combat.player.aim_preview(_aim_model.basic_ball_request(),shield)

func _draw_aim_preview() -> void:
	if _aim_segments.is_empty() or combat.sim.ended:
		return
	var offset := 0.0
	var px := _world_pixel()
	var spacing := maxf(AIM_DOT_SPACING,px*4.0)
	var field := Rect2(0,0,float(combat.sim.profile.field_width),float(combat.sim.profile.wall_top))
	for segment in _aim_segments:
		var start: Vector2 = segment.from
		var end: Vector2 = segment.to
		var length := start.distance_to(end)
		var direction := start.direction_to(end)
		var tint := Color(0.72,0.91,1.0,AIM_ALPHA[int(segment.reflections)])
		while offset <= length:
			var at := start+direction*offset
			var dot := Vector2.ONE*px*2.0
			_overlay.draw_rect(Rect2(at-dot*0.5,dot),Color("#263440",tint.a))
			_overlay.draw_rect(Rect2(at-Vector2.ONE*px*0.5,Vector2.ONE*px),tint)
			offset += spacing
		offset -= length
		if segment.has("marker"):
			var inset := field.grow(-5.0)
			var marker: Vector2 = segment.marker
			marker = marker.clamp(inset.position,inset.end)
			_overlay.draw_rect(Rect2(marker-Vector2.ONE*px*1.5,Vector2.ONE*px*3.0),tint,false,px)

# Use the exact blockade coordinate, in a deliberate engraved / dashed
# style rather than an unframed cyan debug-looking line. No collision change.
func _draw_blockade(y: float, width: float) -> void:
	var px := _world_pixel()
	draw_rect(Rect2(0,y-px,width,px*2.0),Color("#243d47",0.92))
	var dash := px*24.0
	var offset := 0.0
	while offset < width:
		var end := minf(width,offset+dash*0.68)
		draw_rect(Rect2(offset,y-px*0.5,end-offset,px),Color("#add5ce",0.95))
		offset += dash
	# Small end brackets define the boundary without suggesting hazards.
	for x: float in [px*2.0,width-px*4.0]:
		draw_rect(Rect2(x,y-px*4.0,px*2.0,px*8.0),Color("#d9c79a"))

func _world_pixel() -> float:
	return 1.0/maxf(0.01,get_global_transform_with_canvas().get_scale().x)

func _exit_tree() -> void:
	if is_instance_valid(environment) and environment.is_node_ready():
		environment.clear_dynamic(self)

func _draw() -> void:
	if _snapshot.is_empty() or combat == null:
		return
	var data := _snapshot
	var p: Dictionary = combat.sim.profile
	if data.enemy.blockade_active:
		var line_y: float = data.enemy.blockade_y
		_draw_blockade(line_y,float(p.field_width))
	_draw_corpses()
	for f in data.player.fields:
		if combat.sim.ended:
			break
		var tint := Color(0.95,0.35,0.10,0.20) if f.kind == "field" else Color(0.32,0.75,1.0,0.20)
		draw_colored_polygon(_ring_points(f.position,f.radius),tint)
		draw_polyline(_ring_points(f.position,f.radius,true),Color(tint,0.68),2.0)
	for u in data.enemy.units:
		var r: Rect2 = u.rect
		if sheet != null:
			var modulate_color := Color(1.0,0.70,0.70) if u.hit_flash else Color.WHITE
			draw_texture_rect_region(_lit_sheet if _lit_sheet != null else sheet,r,Rect2(u.atlas),modulate_color)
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
		if u.get("learning_captain",false):
			draw_rect(r.grow(-1),Color("#eacb6a"),false,2.0)
			var captain_bar := Rect2(r.position+Vector2(0,2),Vector2(r.size.x,4))
			draw_rect(captain_bar,Color("#322638"))
			draw_rect(Rect2(captain_bar.position,Vector2(captain_bar.size.x*float(u.hp)/float(u.max_hp),4)),Color("#eacb6a"))
		if u.barrier > 0 or u.front_active:
			if u.front_shield:
				draw_line(Vector2(r.position.x,r.end.y-1),r.end-Vector2(0,1),Color("#d6bc70"),2.0)
			else:
				draw_rect(r.grow(-2),Color("#77abef"),false,2.0)
		if u.get("learning_armored",false) and not u.front_shield:
			# Small metal corner guard makes physical resistance readable.
			draw_line(r.position+Vector2(r.size.x-10,3),r.position+Vector2(r.size.x-3,3),Color("#c8d6e3"),2.0)
			draw_line(r.position+Vector2(r.size.x-3,3),r.position+Vector2(r.size.x-3,10),Color("#c8d6e3"),2.0)
		if u.temp_barrier > 0:
			draw_rect(r.grow(-4),Color("#6fd9ce"),false,1.0)
		if u.windup:
			var radius := minf(r.size.x,r.size.y)*0.38
			var mode: String = u.get("learning_attack_mode","")
			if mode=="ranged":
				draw_circle(r.get_center(),radius,Color(0.25,0.65,1.0,0.20))
				draw_arc(r.get_center(),radius,0.0,TAU,24,Color("#80d7ff"),2.0)
				draw_line(r.get_center(),r.get_center()+Vector2(0,radius),Color("#80d7ff"),2.0)
			elif mode=="melee" and u.get("learning_heavy",false):
				draw_circle(r.get_center(),radius,Color(1.0,0.72,0.12,0.24))
				draw_arc(r.get_center(),radius,0.0,TAU,24,Color("#ffcd60"),2.5)
				draw_line(Vector2(r.position.x+3,r.end.y-3),Vector2(r.end.x-3,r.end.y-3),Color("#ffcd60"),3.0)
			else:
				draw_circle(r.get_center(),radius,Color(1.0,0.35,0.23,0.25))
		_draw_effects(u,r)
		_draw_status(u,r,data.player.get("burns",{}),int(data.enemy.tick))

func _draw_overlay() -> void:
	if _snapshot.is_empty() or combat == null:
		return
	var data := _snapshot
	var p: Dictionary = combat.sim.profile
	_draw_aim_preview()
	for token in data.drops:
		var size := Vector2(9,9) if token.kind == "coin" else Vector2(9,8)
		if combat.fx.dense and token.kind == "coin":
			size *= 1.6
		var texture: Texture2D = drop_textures.get(token.kind)
		if texture != null:
			_overlay.draw_texture_rect(texture,Rect2(Vector2(token.position)-size*0.5,size),false)
		else:
			_overlay.draw_rect(Rect2(Vector2(token.position)-size*0.5,size),Color("#FAD246") if token.kind == "coin" else Color("#DC3C46"))
	for effect in data.effects:
		if effect.kind == "heal_text":
			var label := "+<0.1" if float(effect.amount) < 0.05 else "+%.1f" % float(effect.amount)
			_overlay.draw_string(ThemeDB.fallback_font,Vector2(effect.position)+Vector2(-8,-14),label,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#DC3C46"))
		else:
			_overlay.draw_circle(effect.position,3.0,Color(1,1,1,0.55))
			if combat.fx.dense and effect.kind == "coin":
				var progress := 1.0-clampf(float(effect.until-combat.drops.tick)/12.0,0,1)
				_overlay.draw_polyline(_ring_points(effect.position,5.0+12.0*progress,true),Color(1,0.82,0.22,1.0-progress),2.0)
	_draw_bursts()
	for projectile in data.enemy.projectiles:
		_draw_trail(projectile,combat.fx.enemy_trails,Color("#ed5578"))
	if not combat.sim.ended:
		for ball in data.player.balls:
			_draw_trail(ball,combat.fx.player_trails,_ball_tint(ball))
	_draw_warnings(data.enemy.warnings,p)
	for projectile in data.enemy.projectiles:
		_draw_core(projectile,true)
	if not combat.sim.ended:
		for ball in data.player.balls:
			_draw_core(ball,false)
	_draw_labels()
	var half_width: float = data.player.shield_half_width
	if not combat.sim.ended and half_width > 0:
		var center := float(p.field_width)*0.5
		var px := _world_pixel()
		var left := maxf(0.0,center-half_width)
		var right := minf(float(p.field_width),center+half_width)
		var y := float(p.wall_top)-px
		# Dark backing, cyan core and light end caps. Actual shield span unchanged.
		_overlay.draw_rect(Rect2(left,y-px,right-left,px*3.0),Color("#223c52"))
		_overlay.draw_rect(Rect2(left,y-px,right-left,px),Color("#99e7f4"))
		_overlay.draw_rect(Rect2(left,y,right-left,px),Color("#4c9fc7"))
		for x: float in [left,maxf(left,right-px*3.0)]:
			_overlay.draw_rect(Rect2(x,y-px*3.0,px*3.0,px*4.0),Color("#e2fbff"))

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
	if u.exposed:
		draw_line(r.position,r.end,Color("#ffae65"),2)
		draw_line(Vector2(r.end.x,r.position.y),Vector2(r.position.x,r.end.y),Color("#ffae65"),2)
	if u.attack_aura or u.speed_aura:
		var direction := Vector2.RIGHT if u.speed_aura else Vector2.UP
		draw_polyline(PackedVector2Array([c-direction*5+direction.orthogonal()*6,c+direction*5,c-direction*5-direction.orthogonal()*6]),Color("#fff5bb"),3)
	if u.defense_aura or u.temp_barrier>0:
		draw_rect(Rect2(c-Vector2(6,6),Vector2(12,12)),Color("#afeaff"),false,2)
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

# Procedural 15px cores are generated once, not per projectile. PixelFX sheets are
# reserved for transient effects; no animated actor or decorative danger bullets.
func _load_fx() -> void:
	var folder := "res://assets/fx/pixelfx/"
	if FileAccess.file_exists(folder+"catalog.json"):
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder+"catalog.json"))
		if data is Dictionary:
			_fx_catalog = data.get("effects",{})
			for name: String in _fx_catalog:
				var path := folder+name+".png"
				if ResourceLoader.exists(path,"Texture2D"):
					_fx_textures[name] = load(path)
	if _fx_textures.size()!=8:
		push_warning("PixelFX catalog incomplete: %d/8 sheets" % _fx_textures.size())
	for key in ["normal","aux","fire","ice","explosion","crit","knock","pierce","icicle","enemy","enemy_fire","enemy_ice","enemy_magic","enemy_siege"]:
		var enemy: bool = key.begins_with("enemy")
		var base: Color = {"normal":Color("#80d9f5"),"aux":Color("#6598ff"),"fire":Color("#ff783b"),"ice":Color("#67bff5"),"explosion":Color("#ffa938"),"crit":Color("#fbc85c"),"knock":Color("#d6a6ff"),"pierce":Color("#7fffe2"),"icicle":Color("#a3f0ff"),"enemy":Color("#ee4b73"),"enemy_fire":Color("#ff783b"),"enemy_ice":Color("#6599dc"),"enemy_magic":Color("#b67cff"),"enemy_siege":Color("#e59caa")}.get(key,Color.WHITE)
		var img := Image.create_empty(15,15,false,Image.FORMAT_RGBA8)
		img.fill(Color.TRANSPARENT)
		for y in range(15):
			for x in range(15):
				var d := Vector2(x-7,y-7)
				var distance := d.length()
				if enemy:
					distance = absf(d.x)+absf(d.y)
				elif key=="icicle" or key=="pierce":
					distance = absf(d.x)*1.45+absf(d.y)*0.8
				if distance>7.0:
					continue
				var tint := Color("#31192f") if enemy else Color("#29405e")
				if distance<=5.6:
					tint=base
				if distance<=3.4:
					tint=Color("#ffd2ac") if enemy else Color("#f2fcff")
				if distance<=2 and not enemy:
					tint=Color.WHITE
				img.set_pixel(x,y,tint)
		_cores[key] = ImageTexture.create_from_image(img)

func _ball_tint(ball: Dictionary) -> Color:
	return {"fire":Color("#ffa64e"),"ice":Color("#81eaff"),"explosion":Color("#ffcc75"),"crit":Color("#fff29a")}.get(ball.get("skill","") if ball.get("skill","")=="crit" else ball.get("visual_key","normal"),Color("#8cdaff"))

func _draw_core(p: Dictionary, enemy: bool) -> void:
	var key := str(p.get("visual_key","normal"))
	if enemy:
		key = "enemy"
		var element := str(p.get("element","physical"))
		if _cores.has("enemy_"+element):
			key = "enemy_"+element
	else:
		match str(p.get("skill","")):
			"crit","knock","pierce":
				key = str(p.skill)
			"icicle","icicle_child":
				key = "icicle"
			_:
				if p.get("render_role","")=="aux" and key=="normal":
					key="aux"
	var texture: Texture2D = _cores.get(key)
	var center: Vector2 = p.position
	var radius := float(p.radius)
	var size := Vector2.ONE*radius*2.0
	# The primary player's ball never becomes sub-pixel at late-season zoom.
	# Enemy shot dimensions and game collision radii stay untouched.
	if not enemy and p.get("render_role","") != "aux":
		size = Vector2.ONE*maxf(size.x,_world_pixel()*3.0)
	if texture != null:
		_overlay.draw_texture_rect(texture,Rect2(center-size*0.5,size),false)
	else:
		_overlay.draw_rect(Rect2(center-size*0.5,size),Color("#ee4b73") if enemy else Color("#a4eaff"))
	if not enemy and p.get("skill","")=="chainbomb":
		_overlay.draw_polyline(_ring_points(center,radius+2.0,true),Color("#ffb44e"),1)

func _draw_trail(p: Dictionary, trails: Dictionary, tint: Color) -> void:
	var samples: PackedVector2Array = trails.get(p.id,PackedVector2Array())
	if samples.size()<2:
		return
	var radius := float(p.radius)
	var px := _world_pixel()
	for i in range(samples.size()):
		var factor := float(i+1)/float(samples.size())
		var width := px*maxi(1,roundi(radius*factor*0.85/px))
		var size := Vector2.ONE*width
		_overlay.draw_rect(Rect2(samples[i]-size*0.5,size),Color(tint,0.17+factor*0.39))

func _ring_points(center: Vector2,radius: float,close: bool=false) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(17 if close else 16):
		points.append((center+Vector2.from_angle(TAU*float(i)/16.0)*radius).round())
	return points

func _draw_warnings(warnings: Array, p: Dictionary) -> void:
	for warning: Dictionary in warnings:
		var origin: Vector2 = warning.origin
		var ray := Vector2.DOWN.rotated(deg_to_rad(warning.angle))
		if ray.y<=0.0001:
			continue
		var length := maxf(0.0,(float(p.wall_top)-origin.y)/ray.y)
		if not is_zero_approx(ray.x):
			length = maxf(0.0,minf(length,((float(p.field_width) if ray.x>0 else 0.0)-origin.x)/ray.x))
		var color := Color("#ffbd70") if int(warning.ticks)>15 else Color("#ff7956")
		_overlay.draw_dashed_line(origin,origin+ray*length,Color(color,0.36),1.0,9.0)
		_overlay.draw_rect(Rect2(origin-Vector2(2,2),Vector2(4,4)),color)

func _draw_status(u: Dictionary,r: Rect2,burns: Dictionary,tick: int) -> void:
	var id: int = u.instance_id
	if burns.has(id) and int(burns[id].end)>tick:
		for i in range(4):
			var phase := float((tick+id*7+i*5)%24)/24.0
			var pos := Vector2(r.position.x+r.size.x*(float(i)+0.5)/4.0,r.end.y-r.size.y*phase)
			draw_rect(Rect2(pos.round(),Vector2(2,4)*(1.0-phase*0.4)),Color("#ff9c38") if i%2==0 else Color("#ffe6a0"))
	if float(u.get("slow",0))>0 or u.get("stopped",false):
		for i in range(4):
			var point := Vector2(r.position.x+r.size.x*float(i)/3.0,r.end.y-3).round()
			draw_colored_polygon(PackedVector2Array([point+Vector2(-2,1),point+Vector2(0,-5),point+Vector2(3,1)]),Color("#93edff"))
	if u.get("stopped",false):
		draw_rect(r.grow(-2),Color("#a8e8ff"),false,1.0)
	var motion: Vector2 = u.get("motion",Vector2.ZERO)
	var knock: Vector2 = u.get("knock",Vector2.ZERO)
	if not knock.is_zero_approx() and not motion.is_zero_approx() and motion.dot(knock)>0.0:
		var backward := -motion.normalized()
		for i in range(3):
			var point := r.get_center()+backward*(r.size.x*0.4+float(i)*4.0)+backward.orthogonal()*float(i-1)*5.0
			draw_rect(Rect2(point.round(),Vector2(3,2)),Color("#cab2a2",0.6))

func _draw_corpses() -> void:
	for corpse: Dictionary in combat.fx.corpses:
		var clock := combat.fx.clock
		var u := clampf(float(clock-corpse.start)/float(corpse.settle-corpse.start),0,1)
		var fade := clampf(float(corpse.end-clock)/float(corpse.get("fade_ticks",48)),0,1)
		for piece: Dictionary in corpse.pieces:
			if u>=1.0 and not piece.settle:
				continue
			var position: Vector2 = Vector2(piece.origin).lerp(piece.dest,1.0-pow(1.0-u,2.0))
			position.y -= sin(u*PI)*10.0
			position = position.clamp(combat.fx.field.position,combat.fx.field.end-Vector2.ONE*3)
			var tint: Color = piece.tint
			if u>=1.0:
				tint = tint.darkened(0.36 if corpse.get("enhanced",false) else 0.45)
			tint.a = fade if piece.settle else 1.0-u*0.95
			draw_rect(Rect2(position.round(),Vector2.ONE*float(piece.size)),tint)

func _draw_bursts() -> void:
	var tick := combat.fx.clock
	for burst: Dictionary in combat.fx.bursts:
		var u := clampf(float(tick-burst.start)/float(burst.end-burst.start),0,1)
		var style: String = burst.style
		var pos: Vector2 = burst.position
		var radius := float(burst.radius)
		var texture: Texture2D = _fx_textures.get(style)
		if texture!=null and burst.kind in ["hit","death","burst","wall","knock","phase","barrier_break"]:
			var meta: Dictionary = _fx_catalog[style]
			var frame := mini(int(meta.frames)-1,floori(u*float(meta.frames)))
			var size := Vector2(meta.w,meta.h)
			var factor := clampf(radius*2.0/size.x,0.4,3.5)
			if burst.kind=="burst":
				factor = clampf(radius*3.1/size.x,0.5,6.0)
			var region := Rect2(Vector2(frame%int(meta.cols),floori(float(frame)/float(meta.cols)))*size,size)
			var pivot := Vector2(meta.pivot[0],meta.pivot[1])
			_overlay.draw_texture_rect_region(texture,Rect2((pos-pivot*factor).round(),size*factor),region,Color(1,1,1,1.0-u*0.35))
		elif burst.kind=="heal":
			var tint := Color("#a6ffb5",1.0-u)
			_overlay.draw_rect(Rect2(pos+Vector2(-5,-1),Vector2(10,2)),tint)
			_overlay.draw_rect(Rect2(pos+Vector2(-1,-5),Vector2(2,10)),tint)
		else:
			var tint := Color(burst.tint,1.0-u)
			for i in range(4):
				var d := Vector2.from_angle(TAU*float(i)/4.0+float(burst.seq%7)*0.17)
				var point := (pos+d*(radius*0.5+u*8)).round()
				_overlay.draw_rect(Rect2(point,Vector2(2,2)),tint)

func _draw_labels() -> void:
	var font := FX_FONT
	var zoom := maxf(0.01,get_global_transform_with_canvas().get_scale().x)
	# Font sizes are in raster pixels, scaled down with the actual viewport so
	# damage labels don't become three times larger after nearest enlargement.
	var raster_scale := get_viewport().get_visible_rect().size.x/Battlefield.VIEW_SIZE.x
	for entry: Dictionary in combat.fx.labels:
		var u := clampf(float(combat.fx.clock-entry.start)/float(entry.end-entry.start),0,1)
		var font_px := 15.0 if entry.crit or entry.kind=="wall" else 11.0
		if combat.fx.dense:
			font_px = 23.0 if entry.crit or entry.kind=="wall" else (20.0 if float(entry.amount)>=20.0 else 16.0)
		font_px = maxf(5.0,roundf(font_px*raster_scale))
		var size := maxi(8,roundi(font_px/zoom))
		var label: String = combat.fx.amount_text(entry.amount)
		if entry.kind=="block":
			label="0"
		elif entry.kind=="heal":
			label="+"+label
		elif entry.kind=="wall":
			label="-"+label
		var pos := Vector2(entry.position) + Vector2(-4,-6-u*19)*raster_scale/zoom
		pos = pos.clamp(Vector2.ZERO,combat.fx.field.end-Vector2(28,0))
		var alpha := clampf((1.0-u)*3,0,1)
		if combat.fx.dense:
			_overlay.draw_string_outline(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,maxi(1,roundi(maxf(1.0,2.0*raster_scale)/zoom)),Color(0.04,0.03,0.06,alpha))
		else:
			_overlay.draw_string(font,pos+Vector2.ONE/zoom,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(0.04,0.03,0.06,alpha))
		_overlay.draw_string(font,pos,label,HORIZONTAL_ALIGNMENT_LEFT,-1,size,Color(entry.tint,alpha))
