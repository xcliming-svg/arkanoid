extends Node
## Local-only Web load measurement. This source lives under tests/ and is
## copied into an isolated export project, never the public game's PCK.
const Catalog = preload("res://scripts/legion/legion_catalog.gd")
const Runtime = preload("res://scripts/legion/battle_runtime.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const Unit = preload("res://scripts/legion/enemy_state.gd")
const Renderer = preload("res://scripts/legion/battle_renderer.gd")
const FieldScene = preload("res://scenes/world/battlefield.tscn")
var runtime: Runtime
var view: SubViewport
var renderer: Renderer
var count := 500
var frames := 120
var bridge: Object

func _ready() -> void:
	_run.call_deferred()

func _fail(reason: String) -> void:
	printerr("LEGION_WEB_LOAD_FAIL ",reason)
	if runtime!=null:
		runtime.detach_model()
	if renderer!=null:
		renderer.runtime=null

func _distribution(values: Array[float]) -> Dictionary:
	if values.is_empty():
		return {}
	var sorted := values.duplicate()
	sorted.sort()
	var total := 0.0
	for sample: float in sorted:
		total+=sample
	return {"samples":sorted.size(),"mean":total/sorted.size(),"p50":sorted[clampi(ceili(sorted.size()*0.5)-1,0,sorted.size()-1)],"p95":sorted[clampi(ceili(sorted.size()*0.95)-1,0,sorted.size()-1)],"p99":sorted[clampi(ceili(sorted.size()*0.99)-1,0,sorted.size()-1)],"max":sorted.back()}

func _run() -> void:
	if not OS.has_feature("web") or not Engine.has_singleton("JavaScriptBridge"):
		_fail("Web export required")
		return
	bridge=Engine.get_singleton("JavaScriptBridge")
	count=int(bridge.call("eval","Number(new URLSearchParams(location.search).get('count') || '500')",true))
	frames=int(bridge.call("eval","Number(new URLSearchParams(location.search).get('frames') || '120')",true))
	if not count in [500,750,1000,1500] or frames<60 or frames>3600:
		_fail("fixture arguments")
		return
	var source := Catalog.new()
	var model := Model.new()
	var field := BattlefieldDefinition.load_definition("winter")
	runtime=Runtime.new()
	if not source.load_data() or not runtime.configure(source,field,16,model,501):
		_fail("runtime configure")
		return
	runtime.start()
	model.activate("battle")
	# Exactly the same non-overlapping roster/grid as the native load
	# fixture. Disable scheduled admission for this isolated stress case.
	runtime.enemies.director.ended=true
	var roster := [37,49,38,41,48,26,40,33,42,35]
	var species_order: Array[int]=[]
	for i in range(count):
		species_order.append(roster[i%roster.size()])
	if count>500:
		species_order.sort_custom(func(a: int,b: int) -> bool:
			var ar:=float(source.enemies[a].action.get("range",32.0))
			var br:=float(source.enemies[b].action.get("range",32.0))
			return a<b if ar==br else ar>br)
	for i in range(count):
		var row:=floori(float(i)/62.0)
		var column:=i%62
		var unit:=Unit.new(i+100000,0,source.stats(species_order[i],16,32,false),32,false,Vector2(16.0+column*33.0,16.0+row*33.0),0.0)
		if not field.enemy_field_rect().encloses(unit.bounds()) or unit.position.y>runtime.enemies.max_y(unit)+0.001 or not runtime.enemies.grid.vacant(unit.bounds()):
			_fail("invalid physical fixture "+str(i))
			return
		runtime.enemies.units[unit.uid]=unit
		runtime.enemies.grid.put(unit.uid,unit.bounds())
	view=SubViewport.new()
	view.size=Vector2i(1024,576)
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	add_child(view)
	var battlefield:=FieldScene.instantiate() as Battlefield
	view.add_child(battlefield)
	if not battlefield.configure(field):
		_fail("projection")
		return
	renderer=Renderer.new()
	renderer.runtime=runtime
	renderer.z_index=10
	battlefield.add_child(renderer)
	var display:=TextureRect.new()
	display.texture=view.get_texture()
	display.size=Vector2(1024,576)
	display.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	add_child(display)
	var root:=get_tree().root
	RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(),true)
	for i in range(12):
		await get_tree().process_frame
	# Browser-side rAF measures actual presentation cadence independently.
	bridge.call("eval","window.__legionLoadSampling = true",true)
	print("LEGION_WEB_LOAD_READY ",count)
	var frame_ms: Array[float]=[]
	var sim_ms: Array[float]=[]
	var cpu_ms: Array[float]=[]
	var gpu_ms: Array[float]=[]
	var rows: Array[Dictionary]=[]
	var min_active:=count
	var peak_memory:=0.0
	var peak_balls:=0
	var peak_shots:=0
	var peak_pending:=0
	var prior:=Time.get_ticks_usec()
	for i in range(frames):
		var started:=Time.get_ticks_usec()
		runtime.step()
		var sim:=float(Time.get_ticks_usec()-started)/1000.0
		await get_tree().process_frame
		var now:=Time.get_ticks_usec()
		var duration:=float(now-prior)/1000.0
		prior=now
		var active:=0
		for unit: Unit in runtime.enemies.units.values():
			if field.enemy_field_rect().encloses(unit.bounds()):
				active+=1
		var cpu:=RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())+RenderingServer.viewport_get_measured_render_time_cpu(view.get_viewport_rid())
		var gpu:=RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())+RenderingServer.viewport_get_measured_render_time_gpu(view.get_viewport_rid())
		var memory:=Performance.get_monitor(Performance.MEMORY_STATIC)
		var pending:=runtime.enemies.director.remaining()
		min_active=mini(min_active,active)
		peak_memory=maxf(peak_memory,memory)
		peak_balls=maxi(peak_balls,runtime.balls.size())
		peak_shots=maxi(peak_shots,runtime.shots.size())
		peak_pending=maxi(peak_pending,pending)
		frame_ms.append(duration)
		sim_ms.append(sim)
		# Zero/unavailable GPU timer must not be called a measured 0ms.
		if cpu>0.0 and is_finite(cpu):
			cpu_ms.append(cpu)
		if gpu>0.0 and is_finite(gpu):
			gpu_ms.append(gpu)
		rows.append({"index":i,"tick":runtime.ticks,"full_active":active,"physical_including_offscreen":runtime.enemies.units.size(),"pending":pending,"longest_wait":runtime.enemies.director.longest_wait,"balls":runtime.balls.size(),"shots":runtime.shots.size(),"areas":runtime.areas.size(),"frame_ms":duration,"simulation_ms":sim,"render_cpu_ms":cpu if cpu>0.0 else null,"render_gpu_ms":gpu if gpu>0.0 else null,"static_memory_bytes":memory,"draw_calls":Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)})
		if runtime.ended:
			break
	bridge.call("eval","window.__legionLoadSampling = false",true)
	var overlap:=0
	var boundary:=0
	for unit: Unit in runtime.enemies.units.values():
		if not runtime.enemies.grid.vacant(unit.bounds(),unit.uid):
			overlap+=1
		if unit.bounds().end.y>field.enemy_stop_y()+0.001 or unit.position.y>runtime.enemies.max_y(unit)+0.001:
			boundary+=1
	var distribution:=_distribution(frame_ms)
	var valid:=min_active==count and rows.size()==frames and overlap==0 and boundary==0 and not runtime.ended
	var result: Dictionary={"scope":"isolated rendered load, one fixed tick per process frame, not campaign","requested_active":count,"minimum_full_active":min_active,"frames":rows.size(),"seed":501,"engine":Engine.get_version_info().string,"resolution":"1024x576","gpu_adapter":RenderingServer.get_video_adapter_name(),"renderer":RenderingServer.get_current_rendering_method(),"atlas":renderer.atlas.texture!=null,"frame_ms":distribution,"fps":1000.0/float(distribution.mean) if float(distribution.get("mean",0.0))>0.0 else null,"simulation_ms":_distribution(sim_ms),"render_cpu_ms":_distribution(cpu_ms) if not cpu_ms.is_empty() else null,"render_gpu_ms":_distribution(gpu_ms) if not gpu_ms.is_empty() else null,"static_memory_peak_bytes":peak_memory,"peak_balls":peak_balls,"peak_shots":peak_shots,"peak_pending":peak_pending,"overlap_count_final":overlap,"boundary_errors_final":boundary,"fixture_valid":valid,"target_60fps_met":valid and float(distribution.get("p95",INF))<=16.67 and float(distribution.get("p99",INF))<=16.67,"raw_frames":rows}
	runtime.detach_model()
	renderer.runtime=null
	# Buffer output until after the measured interval.
	bridge.call("eval","window.__legionLoadResult = "+JSON.stringify(result),true)
	print("LEGION_WEB_LOAD_RESULT ",JSON.stringify(result))
	if valid:
		print("ARKANOID_LEGION_WEB_LOAD_OK")
	else:
		_fail("active population or final geometry")
