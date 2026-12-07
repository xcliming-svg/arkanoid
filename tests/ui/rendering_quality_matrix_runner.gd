extends SceneTree
const MatrixScene = preload("res://tests/ui/rendering_quality_matrix.tscn")
const MatrixScript = preload("res://tests/ui/rendering_quality_matrix.gd")
const RESOLUTIONS: Array[Vector2i] = [Vector2i(853,480),Vector2i(1024,576),Vector2i(1280,720),Vector2i(1920,1080),Vector2i(2048,1152),Vector2i(1024,768)]

func _initialize() -> void:
	call_deferred("_run")

func _settle() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func _cases(group: String) -> Array[String]:
	var cases: Array[String] = []
	match group:
		"applied":
			cases.append("lab:applied")
			for bg in ["dark","light"]:
				cases.append("assets:"+bg+":applied")
		"candidate":
			cases.append("lab:split_candidate")
			for bg in ["dark","light"]:
				cases.append("assets:"+bg+":split_candidate")
		"assets":
			for bg in ["dark","light"]:
				for variant in ["baseline","nearest"]:
					cases.append("assets:"+bg+":"+variant)
		"product":
			for i in range(4):
				cases.append("tree:"+str(i))
			for i in range(3):
				cases.append("battle:"+str(i))
			for mode in ["pause","settings","confirm_menu"]:
				cases.append("overlay:"+mode)
		"tree_input":
			for i in range(4):
				for state in ["hover","pressed","selected","drag"]:
					cases.append("tree_input:"+str(i)+":"+state)
		"roles":
			cases.append("roles:all:normal")
			for role in ["Phase6Button","Phase6Command","Phase6MenuButton","Phase6Compact","Phase6IconButton","Phase6Buy","Phase6Slot","HSlider","VScrollBar","CheckButton"]:
				for state in ["hover","pressed","focus"]:
					cases.append("roles:"+role+":"+state)
			for role in ["Phase6Compact","Phase6Slot","CheckButton"]:
				cases.append("roles:"+role+":selected")
	return cases

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() not in [2,3] or args[0] not in ["before","after","after_retry1"] or DisplayServer.get_name() == "headless":
		printerr("RQ_MATRIX_FAIL invalid args/display")
		quit(1)
		return
	var cases: Array[String] = _cases(args[1])
	var suffix: String = ""
	if args.size() == 3:
		if not args[2].begins_with("retry") or not args[2].trim_prefix("retry").is_valid_int():
			printerr("RQ_MATRIX_FAIL invalid retry identifier")
			quit(1)
			return
		suffix = "_" + args[2]
	var out: String = "res://build/ui_rendering_quality/"+args[0]+"/matrix/native/"+args[1]+suffix
	if cases.is_empty() or DirAccess.dir_exists_absolute(out) or DirAccess.make_dir_recursive_absolute(out) != OK:
		printerr("RQ_MATRIX_FAIL invalid or existing output")
		quit(1)
		return
	var matrix := MatrixScene.instantiate() as MatrixScript
	root.add_child(matrix)
	await _settle()
	var captures: int = 0
	var state_failures: int = 0
	var states_not_run: int = 0
	for res in RESOLUTIONS:
		root.size = res
		await _settle()
		for id in cases:
			var row: Dictionary = await matrix.prepare(id)
			if row.has("error") or row.get("extra",{}).has("error"):
				printerr("RQ_MATRIX_FAIL ",row)
				quit(1)
				return
			var name: String = "%dx%d_%s" % [res.x,res.y,id.replace(":","_")]
			var img: Image = root.get_texture().get_image()
			if img == null or img.is_empty() or img.save_png(out.path_join(name+".png")) != OK:
				printerr("RQ_MATRIX_FAIL PNG ",name)
				quit(1)
				return
			row["capture"] = name
			row["requested"] = [res.x,res.y]
			row["image"] = [img.get_width(),img.get_height()]
			var screen: int = DisplayServer.window_get_current_screen()
			row["screen_dpi_reported"] = DisplayServer.screen_get_dpi(screen)
			row["screen_scale_reported"] = DisplayServer.screen_get_scale(screen)
			var file: FileAccess = FileAccess.open(out.path_join(name+".metrics.json"),FileAccess.WRITE)
			if file == null:
				printerr("RQ_MATRIX_FAIL metrics ",name)
				quit(1)
				return
			file.store_string(JSON.stringify(row,"\t"))
			file.close()
			captures += 1
			print("RQ_MATRIX_CAPTURE ",name)
			var state_result: String = row.extra.get("state_result", "")
			if state_result == "FAIL":
				state_failures += 1
				printerr("RQ_MATRIX_STATE_FAIL ", name, " ", row.extra)
			elif state_result == "NOT_RUN":
				states_not_run += 1
				print("RQ_MATRIX_STATE_NOT_RUN ", name, " ", row.extra.state_reason)
	root.remove_child(matrix)
	matrix.queue_free()
	await process_frame
	print("RQ_MATRIX_CAPTURE_SUMMARY group=", args[1], " captures=", captures, " state_failures=", state_failures, " states_not_run=", states_not_run)
	if state_failures == 0:
		print("RQ_MATRIX_OK group=", args[1], " captures=", captures)
	quit(0 if state_failures == 0 else 1)
