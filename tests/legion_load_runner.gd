extends SceneTree
## Winter load: fully in-field non-overlapping entities, not queued reservations.
## Native mode measures actual presented process frames separately from headless simulation.
const Catalog = preload("res://scripts/legion/legion_catalog.gd")
const Runtime = preload("res://scripts/legion/battle_runtime.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const Unit = preload("res://scripts/legion/enemy_state.gd")
const Renderer = preload("res://scripts/legion/battle_renderer.gd")
const FieldScene = preload("res://scenes/world/battlefield.tscn")
var count := 500
var frames := 120
var native := false
# Diagnostics only: the production renderer and combat rules are unchanged.
var probe := ""
class TimedRenderer extends "res://scripts/legion/battle_renderer.gd":
	var draw_us := 0
	var draw_count := 0
	func _draw() -> void:
		var started := Time.get_ticks_usec()
		super._draw()
		draw_us += Time.get_ticks_usec() - started
		draw_count += 1

# Test-only wrapper of the identical production grid. Timings include only
# each wrapped method, not a replacement implementation.
class TimedGrid extends "res://scripts/legion/spatial_grid.gd":
	var clip_us := 0
	var clip_calls := 0
	var clip_blocked := 0
	var put_us := 0
	var put_calls := 0
	var centers_us := 0
	var centers_calls := 0
	var center_candidates := 0
	var vacant_us := 0
	var vacant_calls := 0
	var query_us := 0
	var query_calls := 0
	func clip_axis(rect: Rect2, amount: float, axis: int, except_id: int, obstacles: Array[Rect2]) -> float:
		var started := Time.get_ticks_usec()
		var allowed := super.clip_axis(rect,amount,axis,except_id,obstacles)
		clip_us += Time.get_ticks_usec()-started
		clip_calls += 1
		if absf(allowed) < absf(amount):
			clip_blocked += 1
		return allowed
	func put(id: int, rect: Rect2) -> void:
		var started := Time.get_ticks_usec()
		super.put(id,rect)
		put_us += Time.get_ticks_usec()-started
		put_calls += 1
	func query_centers_in_cells(coverage: Rect2i) -> Array[int]:
		var started := Time.get_ticks_usec()
		var result := super.query_centers_in_cells(coverage)
		centers_us += Time.get_ticks_usec()-started
		centers_calls += 1
		center_candidates += result.size()
		return result
	func vacant(rect: Rect2, except_id: int = -1) -> bool:
		var started := Time.get_ticks_usec()
		var result := super.vacant(rect,except_id)
		vacant_us += Time.get_ticks_usec()-started
		vacant_calls += 1
		return result
	func query(rect: Rect2, sort_ids: bool = true) -> Array[int]:
		var started := Time.get_ticks_usec()
		var result := super.query(rect,sort_ids)
		query_us += Time.get_ticks_usec()-started
		query_calls += 1
		return result
	func totals() -> Dictionary:
		return {"clip_ms":clip_us/1000.0,"clip_calls":clip_calls,"clip_blocked":clip_blocked,"put_ms":put_us/1000.0,"put_calls":put_calls,"centers_ms":centers_us/1000.0,"centers_calls":centers_calls,"center_candidates":center_candidates,"vacant_ms":vacant_us/1000.0,"vacant_calls":vacant_calls,"query_ms":query_us/1000.0,"query_calls":query_calls}

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--count="):
			count = int(arg.trim_prefix("--count="))
		elif arg.begins_with("--frames="):
			frames = int(arg.trim_prefix("--frames="))
		elif arg == "--native":
			native = true
		elif arg.begins_with("--probe="):
			probe = arg.trim_prefix("--probe=")
	_run.call_deferred()

func _percentile(sorted: Array[float], quantile: float) -> float:
	return sorted[clampi(ceili(sorted.size() * quantile) - 1,0,sorted.size()-1)]

func _distribution(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {}
	var sorted := values.duplicate()
	sorted.sort()
	var sum := 0.0
	for v: float in sorted:
		sum += v
	return {"mean":sum / sorted.size(),"p50":_percentile(sorted,0.5),"p95":_percentile(sorted,0.95),"p99":_percentile(sorted,0.99),"max":sorted.back()}

func _run() -> void:
	if not count in [500,750,1000,1500] or frames < 60 or (not probe.is_empty() and (not native or not probe in ["baseline","vsync-off","hidden","hidden-uncapped","grid-detail"])):
		quit(1)
		return
	var source := Catalog.new()
	var model := Model.new()
	var field := BattlefieldDefinition.load_definition("winter")
	var runtime := Runtime.new()
	if not source.load_data() or not runtime.configure(source,field,16,model,501):
		printerr("LEGION_LOAD_FAIL configure")
		quit(1)
		return
	runtime.start()
	model.activate("battle")
	# Disable scheduled admission only for this isolated stress fixture; no product code changes.
	runtime.enemies.director.ended = true
	var timed_grid: TimedGrid = null
	if probe == "grid-detail":
		timed_grid = TimedGrid.new()
		runtime.enemies.grid = timed_grid
	var roster := [37,49,38,41,48,26,40,33,42,35]
	var species_order: Array[int] = []
	for i: int in range(count):
		species_order.append(roster[i % roster.size()])
	# Preserve the 500 baseline arrangement; larger fixtures place long-range
	# troops farther back so every entity starts inside its own movement limit.
	if count > 500:
		species_order.sort_custom(func(a: int, b: int) -> bool:
			var ar := float(source.enemies[a].action.get("range", 32.0))
			var br := float(source.enemies[b].action.get("range", 32.0))
			return a < b if ar == br else ar > br)
	for i: int in range(count):
		@warning_ignore("integer_division")
		var row := i / 62
		var column := i % 62
		var species: int = species_order[i]
		var center := Vector2(16.0 + column * 33.0,16.0 + row * 33.0)
		var unit := Unit.new(i + 100000,0,source.stats(species,16,32,false),32,false,center,0.0)
		if not field.enemy_field_rect().encloses(unit.bounds()) or unit.position.y > runtime.enemies.max_y(unit) + 0.001 or not runtime.enemies.grid.vacant(unit.bounds()):
			printerr("LEGION_LOAD_FAIL invalid fixture ",i)
			model.set_world_adapter(Callable())
			quit(1)
			return
		runtime.enemies.units[unit.uid] = unit
		runtime.enemies.grid.put(unit.uid,unit.bounds())
	var renderer: Renderer = null
	var timed: TimedRenderer = null
	var view: SubViewport = null
	var vsync_before := -1
	var vsync_after := -1
	if native:
		if DisplayServer.get_name() == "headless":
			printerr("LEGION_LOAD_FAIL native mode requires actual display")
			model.set_world_adapter(Callable())
			quit(1)
			return
		root.size = Vector2i(1024,576)
		vsync_before = DisplayServer.window_get_vsync_mode()
		if probe in ["vsync-off","hidden-uncapped","grid-detail"]:
			DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		vsync_after = DisplayServer.window_get_vsync_mode()
		view = SubViewport.new()
		view.size = Vector2i(1024,576)
		view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		var battlefield := FieldScene.instantiate() as Battlefield
		view.add_child(battlefield)
		if not battlefield.configure(field):
			printerr("LEGION_LOAD_FAIL projection")
			model.set_world_adapter(Callable())
			quit(1)
			return
		if probe.is_empty():
			renderer = Renderer.new()
		else:
			timed = TimedRenderer.new()
			renderer = timed
		renderer.runtime = runtime
		renderer.z_index = 10
		battlefield.add_child(renderer)
		var display := TextureRect.new()
		display.texture = view.get_texture()
		display.size = Vector2(1024,576)
		display.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		root.add_child(display)
		if probe in ["hidden","hidden-uncapped"]:
			# Only the Legion CanvasItem is hidden. Battlefield and viewport remain.
			renderer.hide()
		if not probe.is_empty():
			RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
			RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(),true)
		# Same warm-up for all diagnostic arms; do not advance simulation.
		for i: int in range(2 if probe.is_empty() else 12):
			await process_frame
	runtime.enemies.profile_enabled = true
	var times: Array[float] = []
	var frame_times: Array[float] = []
	var min_count := count
	var max_balls := 0
	var max_shots := 0
	var memory := Performance.get_monitor(Performance.MEMORY_STATIC)
	var prior := Time.get_ticks_usec()
	var raw: Array[Dictionary] = []
	var last_draw_us := timed.draw_us if timed != null else 0
	var last_draw_count := timed.draw_count if timed != null else 0
	var phase_prior: Dictionary = {}
	var grid_prior: Dictionary = timed_grid.totals() if timed_grid != null else {}
	var metrics := ["frame_ms","sim_ms","validation_ms","draw_script_ms","draw_calls","render_cpu_ms","render_gpu_ms","render_setup_cpu_ms","process_monitor_ms","physics_monitor_ms","sampling_ms"]
	for i: int in range(frames):
		var started := Time.get_ticks_usec()
		runtime.step()
		var sim_us := Time.get_ticks_usec()-started
		times.append(sim_us/1000.0)
		var validation_started := Time.get_ticks_usec()
		var visible_count := 0
		for unit: Unit in runtime.enemies.units.values():
			if field.enemy_field_rect().encloses(unit.bounds()):
				visible_count += 1
		min_count = mini(min_count,visible_count)
		max_balls = maxi(max_balls,runtime.balls.size())
		max_shots = maxi(max_shots,runtime.shots.size())
		memory = maxf(memory,Performance.get_monitor(Performance.MEMORY_STATIC))
		var validation_us := Time.get_ticks_usec()-validation_started
		if native:
			await process_frame
			var now := Time.get_ticks_usec()
			var frame_ms := (now-prior)/1000.0
			frame_times.append(frame_ms)
			prior = now
			if timed != null:
				var sample_started := Time.get_ticks_usec()
				var row := {"i":i,"tick":runtime.ticks,"active":visible_count,"balls":runtime.balls.size(),"shots":runtime.shots.size(),"areas":runtime.areas.size(),"frame_ms":frame_ms,"sim_ms":sim_us/1000.0,"validation_ms":validation_us/1000.0,"draw_script_ms":(timed.draw_us-last_draw_us)/1000.0,"draw_script_count":timed.draw_count-last_draw_count,"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),"render_cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())+RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport_rid()),"render_gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())+RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid()),"render_setup_cpu_ms":RenderingServer.get_frame_setup_time_cpu(),"process_monitor_ms":1000.0*Performance.get_monitor(Performance.TIME_PROCESS),"physics_monitor_ms":1000.0*Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)}
				last_draw_us = timed.draw_us
				last_draw_count = timed.draw_count
				var phases: Dictionary = {}
				for name: String in runtime.enemies.profile_us:
					var total := int(runtime.enemies.profile_us[name])
					phases[name] = (total-int(phase_prior.get(name,0)))/1000.0
					phase_prior[name] = total
				row["enemy_phases_ms"] = phases
				if timed_grid != null:
					var totals := timed_grid.totals()
					var grid_delta: Dictionary = {}
					for key: String in totals:
						grid_delta[key] = totals[key]-grid_prior[key]
					grid_prior = totals
					row["grid_detail"] = grid_delta
				row["sampling_ms"] = (Time.get_ticks_usec()-sample_started)/1000.0
				raw.append(row)
		if runtime.ended:
			break
	times.sort()
	frame_times.sort()
	var overlap_count := 0
	var boundary_errors := 0
	for unit: Unit in runtime.enemies.units.values():
		if not runtime.enemies.grid.vacant(unit.bounds(), unit.uid):
			overlap_count += 1
		if unit.bounds().end.y > field.enemy_stop_y() + 0.001 or unit.position.y > runtime.enemies.max_y(unit) + 0.001:
			boundary_errors += 1
	var result := {"requested_active":count,"minimum_full_active":min_count,"initial_active":count,"frames":times.size(),"mode":"native" if native else "headless","engine":Engine.get_version_info().string,"os":OS.get_name(),"cpu":OS.get_processor_name(),"resolution":"1024x576" if native else "none","simulation_p95_ms":_percentile(times,0.95),"simulation_p99_ms":_percentile(times,0.99),"frame_p95_ms":_percentile(frame_times,0.95) if native and not frame_times.is_empty() else null,"frame_p99_ms":_percentile(frame_times,0.99) if native and not frame_times.is_empty() else null,"static_memory_peak_bytes":memory,"peak_balls":max_balls,"peak_shots":max_shots,"interceptions":runtime.interceptions,"ended":runtime.ended,"overlap_count_final":overlap_count,"boundary_errors_final":boundary_errors,"target_60fps_met":(_percentile(frame_times,0.95) <= 16.67 and _percentile(frame_times,0.99) <= 16.67) if native and not frame_times.is_empty() else null}
	var means: Dictionary = {}
	for name: String in runtime.enemies.profile_us:
		means[name] = float(runtime.enemies.profile_us[name]) / float(times.size()) / 1000.0
	result["enemy_phase_mean_ms"] = means
	print("LEGION_LOAD ",JSON.stringify(result))
	if not probe.is_empty():
		var stats: Dictionary = {}
		for metric: String in metrics:
			var values: Array[float] = []
			for row: Dictionary in raw:
				values.append(float(row[metric]))
			stats[metric] = _distribution(values)
		var phases: Dictionary = {}
		for name: String in runtime.enemies.profile_us:
			var values: Array[float] = []
			for row: Dictionary in raw:
				values.append(float(row.enemy_phases_ms.get(name,0.0)))
			phases[name] = _distribution(values)
		var meta := {"probe":probe,"count":count,"seed":501,"frames":raw.size(),"gpu":RenderingServer.get_video_adapter_name(),"rendering_method":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"refresh_hz":DisplayServer.screen_get_refresh_rate(),"vsync_before":vsync_before,"vsync_after":vsync_after,"max_fps":Engine.max_fps,"physics_hz":Engine.physics_ticks_per_second,"low_processor_mode":OS.low_processor_usage_mode,"low_processor_sleep_us":OS.low_processor_usage_mode_sleep_usec,"local_atlas":renderer.atlas.texture != null,"draw_count":timed.draw_count,"draw_count_sampled":int(raw.reduce(func(acc: int,row: Dictionary) -> int: return acc+int(row.draw_script_count),0)),"stats":stats,"enemy_phases_ms":phases,"load":result}
		if timed_grid != null:
			var grid_stats: Dictionary = {}
			for metric: String in grid_prior:
				var values: Array[float] = []
				for row: Dictionary in raw:
					values.append(float(row.grid_detail[metric]))
				grid_stats[metric] = _distribution(values)
			meta["grid_detail"] = grid_stats
		# Print buffered data only after the timed loop.
		for row: Dictionary in raw:
			print("LEGION_FRAME ",JSON.stringify(row))
		print("LEGION_PROFILE ",JSON.stringify(meta))
	model.set_world_adapter(Callable())
	if renderer != null:
		renderer.runtime = null
	var measured := min_count == count and times.size() == frames and overlap_count == 0 and boundary_errors == 0
	if not probe.is_empty():
		var hidden := probe in ["hidden","hidden-uncapped"]
		var draw_ok := timed.draw_count == 0 if hidden else timed.draw_count >= frames
		var vsync_ok := vsync_after == DisplayServer.VSYNC_DISABLED if probe in ["vsync-off","hidden-uncapped","grid-detail"] else vsync_after == vsync_before
		measured = measured and raw.size() == frames and draw_ok and vsync_ok
		if not measured:
			printerr("LEGION_PROFILE_FAIL frames/draw/vsync/fixture")
		else:
			print("ARKANOID_LEGION_PROFILE_OK")
	if measured:
		print("ARKANOID_LEGION_LOAD_OK")
	else:
		printerr("LEGION_LOAD_FAIL requested active count not sustained or battle ended")
	quit(0 if measured else 1)
