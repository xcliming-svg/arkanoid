extends SceneTree
# Same script is run in the immutable HEAD archive and working project.
const FieldScene = preload("res://scenes/world/battlefield.tscn")
const CombatView = preload("res://scripts/world/combat_view.gd")
const Combat = preload("res://scripts/world/combat_world.gd")
var output: String
var rows: Array[Dictionary] = []
var failures: int = 0

func _initialize() -> void:
	_run.call_deferred()

func _wall(_damage: float) -> bool:
	return true

func _check(ok: bool, what: String) -> void:
	if not ok:
		failures += 1
		printerr("PERF_FAIL ",what)

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):
			output = arg.trim_prefix("--output=")
	if output.is_empty():
		quit(1)
		return
	root.size = Vector2i(1024,576)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var initial_nodes := int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	for stage: int in [1,16]:
		for repeat in range(3):
			var vp := SubViewport.new()
			vp.size = Vector2i(1024,576)
			vp.world_2d = World2D.new()
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			root.add_child(vp)
			var field := FieldScene.instantiate() as Battlefield
			vp.add_child(field)
			var screen := TextureRect.new()
			screen.texture = vp.get_texture()
			screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			screen.size = Vector2(1024,576)
			root.add_child(screen)
			var season: StringName = Combat.SEASONS[floori(float(stage-1)/4.0)]
			var definition := BattlefieldDefinition.load_definition(season)
			_check(field.configure(definition),"configure")
			var env: Variant = field.get_node_or_null("Environment")
			if env != null:
				_check(env.commit_environment(env.prepare_environment(definition,5,true)),"environment")
			var cv := CombatView.new()
			cv.z_index = 1
			field.add_child(cv)
			if env != null:
				cv.set("environment",env)
			var world := Combat.new()
			_check(world.start(stage,1234,_wall) and world.step(0),"combat start")
			for mode: String in ["static","stationary","moving"]:
				cv.configure(null if mode == "static" else world,season)
				for i in range(10):
					await process_frame
					await RenderingServer.frame_post_draw
				var before: int = 0 if env == null else env.castle.composition_count
				var cast_before: int = 0 if env == null else env.cast_shadows.update_count
				var contact_before: int = 0 if env == null else env.contact_shadows.update_count
				var ticks := world.sim.now_tick
				var samples: Array[float] = []
				var previous := Time.get_ticks_usec()
				for i in range(120):
					if mode == "moving":
						_check(world.step(0),"step")
					await process_frame
					await RenderingServer.frame_post_draw
					var now := Time.get_ticks_usec()
					samples.append(float(now-previous)/1000.0)
					previous = now
				samples.sort()
				var compositions: int = 0 if env == null else env.castle.composition_count-before
				var cast_updates: int = 0 if env == null else env.cast_shadows.update_count-cast_before
				var contact_updates: int = 0 if env == null else env.contact_shadows.update_count-contact_before
				_check(compositions == 0 and cast_updates <= 120 and contact_updates <= 120,"rebuild limit")
				if mode != "moving":
					_check(cast_updates == 0 and contact_updates == 0,"static updates")
				rows.append({"stage":stage,"repeat":repeat,"mode":mode,"seed":1234,"frames":120,
					"start_tick":ticks,"end_tick":world.sim.now_tick,"units":world.sim.active_count(),
					"median_ms":samples[59],"p95_ms":samples[113],"nodes":int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)),
					"memory_bytes":int(Performance.get_monitor(Performance.MEMORY_STATIC)),
					"compositions":compositions,"cast_updates":cast_updates,"contact_updates":contact_updates})
			cv.configure(null,season)
			screen.queue_free()
			vp.queue_free()
			world.clear()
			for i in range(4):
				await process_frame
			_check(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) == initial_nodes,"nodes after free")
	var file := FileAccess.open(output,FileAccess.WRITE)
	if file == null:
		quit(1)
		return
	file.store_string(JSON.stringify(rows))
	file.close()
	if failures == 0:
		print("ARKANOID_ENVIRONMENT_PERF_OK")
	quit(0 if failures == 0 else 1)
