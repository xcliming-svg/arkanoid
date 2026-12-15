extends SceneTree
# Runs only in a fresh isolated reference project; no writes in castle-arkanoid.
const SEASONS := ["spring","summer","autumn","winter"]
const PILLARS := [5,2,8,3,6]
const LAYERS := ["final","ground","ground_stones","cast","contact","castle","band"]
const SIZES := {"spring":Vector2i(1024,576),"summer":Vector2i(1280,720),"autumn":Vector2i(1536,866),"winter":Vector2i(2048,1158)}
var captures: int = 0
var out: String

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--captures="):
			out = arg.trim_prefix("--captures=")
	if out.is_empty() or DirAccess.make_dir_recursive_absolute(out) != OK:
		quit(1)
		return
	var view := SubViewport.new()
	view.size = Vector2i(1024,576)
	view.world_2d = World2D.new()
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var screen := TextureRect.new()
	screen.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	screen.texture = view.get_texture()
	screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	screen.size = Vector2(1024,576)
	root.add_child(screen)
	var arena := Node2D.new()
	arena.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.add_child(arena)
	var canvas := CanvasLayer.new()
	canvas.layer = -100
	arena.add_child(canvas)
	var backing := ColorRect.new()
	backing.color = Color("#0c0e14")
	canvas.add_child(backing)
	backing.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ground := ArenaGround.new()
	ground.z_index = -2
	arena.add_child(ground)
	var shadow := WorldShadowLayer.new()
	shadow.z_index = -1
	arena.add_child(shadow)
	var contact := WorldShadowLayer.new()
	contact.z_index = -1
	contact.ink = Color(0.1294118,0.1098039,0.1372549,0.36)
	arena.add_child(contact)
	var castle := ArenaCastle.new()
	castle.centered = false
	castle.z_index = 2
	arena.add_child(castle)
	var band := Polygon2D.new()
	band.color = Color("#3b3e44")
	band.z_index = 2
	arena.add_child(band)
	var camera := Camera2D.new()
	arena.add_child(camera)
	camera.make_current()
	var caster := shadow.add_caster(castle)
	if not castle.prepare(load("res://data/arena/art/castle.tres") as ArenaArtwork):
		quit(1)
		return
	for season: String in SEASONS:
		var art := load("res://data/arena/art/"+season+".tres") as ArenaArtwork
		if not ground.select(art) or art.field.size != SIZES[season]:
			quit(1)
			return
		var dimensions := Vector2(art.field.size)
		var factor := minf(1024.0/dimensions.x,576.0/dimensions.y)
		var inset := ((Vector2(1024,576)-dimensions*factor)/2.0).round()
		var zoom := (Vector2(1024,576)-2.0*inset)/dimensions
		shadow.set_extent(art.field.size)
		contact.set_extent(art.field.size)
		band.polygon = PackedVector2Array([Vector2(0,art.wall_bottom),Vector2(dimensions.x,art.wall_bottom),dimensions,Vector2(0,dimensions.y)])
		for pillar: int in PILLARS:
			castle.compose(art,pillar,art.tower_centers(1024.0))
			var pose := WorldShadowLayer.projection(castle.position,dimensions.y,1.30,art.wall_top,0.30/1.30)
			shadow.update_caster(caster,castle.texture,pose)
			for stones: bool in [true,false]:
				var key := "%s-%d-%s" % [season,pillar,"on" if stones else "off"]
				for mode: String in ["view","world"]:
					view.size = Vector2i(1024,576) if mode == "view" else art.field.size
					camera.zoom = zoom if mode == "view" else Vector2.ONE
					camera.position = dimensions/2
					camera.force_update_scroll()
					for layer: String in LAYERS:
						ground.visible = layer in ["final","ground","ground_stones"]
						shadow.visible = layer in ["final","cast"]
						contact.visible = layer in ["final","contact"]
						castle.visible = layer in ["final","castle"]
						band.visible = layer in ["final","band"]
						ground.show_stones = stones and layer != "ground"
						await RenderingServer.frame_post_draw
						await RenderingServer.frame_post_draw
						var stem := key+"-"+mode+"-"+layer+".png"
						var image := view.get_texture().get_image()
						if image == null or image.is_empty() or image.save_png(out.path_join(stem)) != OK:
							printerr("REFERENCE_CAPTURE_FAIL ",stem)
							quit(1)
							return
						captures += 1
	print("ARKANOID_ENVIRONMENT_REFERENCE_NATIVE_OK captures=",captures)
	quit(0)
