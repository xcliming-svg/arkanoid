extends Control
## Isolated enemy viewer. Uses the real battle world, stage schedule and renderer.
## No campaign model, save files, player casts or rewards.
const Combat = preload("res://scripts/world/combat_world.gd")
const ReplayCombat = preload("res://tests/ui/monster_guide_replay_world.gd")
const ReplayReader = preload("res://tests/ui/monster_guide_replay_reader.gd")
const CombatView = preload("res://scripts/world/combat_view.gd")
const Profile = preload("res://scripts/world/stage_enemy_profile.gd")
const DataV3 = preload("res://scripts/world/campaign_v3_data.gd")
const SPEEDS: Array[float] = [0.25, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0, 32.0]
const SEED := 0
const BUILD_ID := "local"
const DT := 1.0 / 60.0
const MAX_TICKS_PER_FRAME := 256
const SIM_BUDGET_US := 18000
const RENDER_FPS: Array[int] = [60, 30, 15]
const METRIC_INTERVAL_US := 500000

@onready var world: TextureRect = $World
@onready var viewport: SubViewport = $World/WorldViewport
@onready var field: Battlefield = $World/WorldViewport/Battlefield
var combat := ReplayCombat.new()
var replay_mode := false
var mode_options: OptionButton
var replay := ReplayReader.new()
var replay_cursor := 0.0
var replay_index := -1
var replay_finished := false
var replay_request: HTTPRequest
var replay_qa := false
var replay_dir := ""
var v3_database: RefCounted
var v3_source_hash := ""
var view: CombatView
var stages: OptionButton
var speeds: OptionButton
var pause_button: Button
var step_button: Button
var status: Label
var toolbar: PanelContainer
var render_options: OptionButton
var shadow_toggle: CheckButton
var detail_toggle: CheckButton
var performance_label: Label
var render_fps := 30
var shadows_enabled := false
var detail_enabled := true
var render_dirty := true
var last_render_us := 0
var metric_start_us := 0
var metric_start_tick := 0
var metric_frames := 0
var metric_sim_us := 0
var metric_render_us := 0
var metric_ticks := 0
var actual_speed := 0.0
var actual_render_fps := 0.0
var last_clock_us := 0
var stage_id := 1
var speed := 1.0
var accumulator := 0.0
var wall_damage := 0.0
var wall_hits := 0
var reported_exit := false
var browser_qa: JavaScriptObject
var browser_qa_departed: Dictionary = {}
var browser_qa_contact := true
var ready_to_run := false
var previous_time_scale := 1.0
var previous_pause := false

func _ready() -> void:
	previous_time_scale = Engine.time_scale
	previous_pause = get_tree().paused
	process_mode = Node.PROCESS_MODE_ALWAYS
	viewport.process_mode = Node.PROCESS_MODE_PAUSABLE
	world.texture = viewport.get_texture()
	view = CombatView.new()
	view.z_index = 1
	field.add_child(view)
	# The original renderer stays intact; only this viewer schedules its updates.
	view.set_process(false)
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_build_controls()
	_set_shadows(false)
	_set_speed(2)
	if not _select_campaign():
		return
	var requested_stage:=1
	replay_mode = OS.has_feature("web") or not replay_dir.is_empty()
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		if window != null and window.monsterGuideObserve == true:
			browser_qa = window
		if window != null and window.monsterGuideQA == true:
			browser_qa = window
			replay_qa = window.monsterGuideReplayQA == true
			replay_mode = replay_qa
			speeds.select(SPEEDS.size() - 1)
			_set_speed(SPEEDS.size() - 1)
			render_options.select(2)
			_set_render_fps(2)
		# Browser acceptance can request one stage through the same actual
		# viewer startup. Ordinary product/Guide startup remains Stage 01.
		if browser_qa!=null:
			var requested:Variant=window.monsterGuideStage
			if (requested is int or requested is float) and float(requested)==floor(float(requested)) and int(requested)>=1 and int(requested)<=Profile.STAGE_COUNT:
				requested_stage=int(requested)
	mode_options.select(0 if replay_mode else 1)
	stages.select(requested_stage-1)
	_start_stage(requested_stage)
	if "--monster-guide-v3-smoke" in OS.get_cmdline_user_args():
		_smoke_v3.call_deferred()
	elif "--monster-guide-smoke" in OS.get_cmdline_user_args():
		_smoke.call_deferred()

## Use the same active JSON selector as the game. Explicit fixture/legacy
## overrides are retained for the separate verification tools.
func _select_campaign() -> bool:
	var path := ""
	var schema_path := DataV3.SCHEMA_SOURCE
	var legacy := false
	if OS.has_feature("monster_guide_v3_candidate"):
		path = DataV3.CANDIDATE_PACKED
		schema_path = DataV3.SCHEMA_PACKED
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--monster-guide-replay-dir="):
			replay_dir = arg.trim_prefix("--monster-guide-replay-dir=")
		elif arg == "--monster-guide-v2":
			if legacy or not path.is_empty():
				return _error("Conflicting Guide campaign selection")
			legacy = true
		elif arg.begins_with("--monster-guide-v3-data="):
			if legacy or not path.is_empty():
				return _error("Conflicting Guide campaign selection")
			path = arg.trim_prefix("--monster-guide-v3-data=")
			if path.is_empty():
				return _error("Empty V3 Guide source")
	if legacy:
		return true
	if path.is_empty():
		var selection: Variant = JSON.parse_string(FileAccess.get_file_as_string(DataV3.ACTIVE_CAMPAIGN))
		if not selection is Dictionary:
			return _error("Missing or invalid active campaign JSON")
		var version: Variant = selection.get("version")
		if version == 2:
			return true
		if version != 3:
			return _error("Unsupported active campaign version")
		if OS.has_feature("editor"):
			path = DataV3.CANDIDATE_SOURCE
		else:
			path = DataV3.CANDIDATE_PACKED
			schema_path = DataV3.SCHEMA_PACKED
	var loaded := DataV3.load_file(path, schema_path, true)
	if not loaded.error.is_empty():
		return _error("V3 candidate rejected: " + loaded.error)
	v3_database = loaded.database
	v3_source_hash = v3_database.source_hash
	print("ARKANOID_V3_MONSTER_GUIDE_READY ", v3_source_hash)
	return true

func _build_controls() -> void:
	toolbar = PanelContainer.new()
	add_child(toolbar)
	toolbar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	toolbar.offset_left = 8
	toolbar.offset_right = -8
	toolbar.offset_top = -78
	toolbar.offset_bottom = -4
	var columns := VBoxContainer.new()
	toolbar.add_child(columns)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	columns.add_child(row)
	stages = OptionButton.new()
	for i in range(1, Profile.STAGE_COUNT + 1):
		stages.add_item("Stage %02d" % i, i)
	row.add_child(stages)
	stages.item_selected.connect(func(index: int) -> void: _start_stage(stages.get_item_id(index)))
	speeds = OptionButton.new()
	for value in SPEEDS:
		speeds.add_item("%sx" % str(value))
	speeds.select(2)
	row.add_child(speeds)
	speeds.item_selected.connect(_set_speed)
	pause_button = Button.new()
	row.add_child(pause_button)
	pause_button.pressed.connect(func() -> void: _set_paused(not get_tree().paused))
	step_button = Button.new()
	step_button.text = "1 tick"
	row.add_child(step_button)
	step_button.pressed.connect(_single_step)
	var restart := Button.new()
	restart.text = "Restart"
	row.add_child(restart)
	restart.pressed.connect(func() -> void: _start_stage(stage_id))
	status = Label.new()
	status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status.add_theme_font_size_override("font_size", 13)
	row.add_child(status)
	var hide := Button.new()
	hide.text = "Hide (H)"
	row.add_child(hide)
	hide.pressed.connect(func() -> void: toolbar.hide())
	var settings := HBoxContainer.new()
	settings.add_theme_constant_override("separation", 6)
	columns.add_child(settings)
	mode_options = OptionButton.new()
	mode_options.add_item("Replay")
	mode_options.add_item("Live")
	settings.add_child(mode_options)
	mode_options.item_selected.connect(_set_mode)
	render_options = OptionButton.new()
	for fps in RENDER_FPS:
		render_options.add_item("%d FPS" % fps)
	render_options.select(1)
	settings.add_child(render_options)
	render_options.item_selected.connect(_set_render_fps)
	shadow_toggle = CheckButton.new()
	shadow_toggle.text = "Shadows"
	shadow_toggle.button_pressed = shadows_enabled
	settings.add_child(shadow_toggle)
	shadow_toggle.toggled.connect(_set_shadows)
	detail_toggle = CheckButton.new()
	detail_toggle.text = "Stones"
	detail_toggle.button_pressed = detail_enabled
	settings.add_child(detail_toggle)
	detail_toggle.toggled.connect(_set_detail)
	performance_label = Label.new()
	performance_label.add_theme_font_size_override("font_size", 12)
	performance_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_child(performance_label)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_H:
		toolbar.visible = not toolbar.visible
		get_viewport().set_input_as_handled()

func _set_speed(index: int) -> void:
	speed = SPEEDS[index]
	# The engine scales animation delta; fixed simulation ticks retain their
	# original 60 Hz step. Do not multiply delta again in _process.
	Engine.time_scale = speed
	# Avoid carrying a backlog from a previously selected speed.
	accumulator = 0.0
	last_clock_us = Time.get_ticks_usec()
	_reset_metrics()

func _set_mode(index: int) -> void:
	replay_mode = index == 0
	_start_stage(stage_id)

func _set_render_fps(index: int) -> void:
	render_fps = RENDER_FPS[index]
	render_dirty = true
	if ready_to_run:
		_render_frame(true)

func _set_shadows(value: bool) -> void:
	shadows_enabled = value
	var environment := field.environment
	if not value:
		environment.clear_dynamic(view)
	view.environment = environment if value else null
	environment.cast_shadows.visible = value
	environment.contact_shadows.visible = value
	render_dirty = true
	if ready_to_run:
		_render_frame(true)

func _set_detail(value: bool) -> void:
	detail_enabled = value
	field.environment.set_show_stones(value)
	render_dirty = true
	if ready_to_run:
		_render_frame(true)

func _reset_metrics() -> void:
	metric_start_us = Time.get_ticks_usec()
	metric_start_tick = combat.sim.now_tick
	metric_frames = 0
	metric_sim_us = 0
	metric_render_us = 0
	metric_ticks = 0
	actual_speed = 0.0
	actual_render_fps = 0.0

func _set_paused(value: bool) -> void:
	get_tree().paused = value
	last_clock_us = Time.get_ticks_usec()
	_reset_metrics()
	pause_button.text = "Resume" if value else "Pause"
	pause_button.disabled = not ready_to_run or combat.sim.ended or replay_finished
	step_button.text = "1 frame" if replay_mode else "1 tick"
	step_button.disabled = not value or not ready_to_run or combat.sim.ended or replay_finished

func _wall_sink(amount: float) -> bool:
	wall_damage += amount
	wall_hits += 1
	return true # Observation wall never dies; V2 boss phase remains open-ended.

func _start_stage(value: int) -> bool:
	ready_to_run = false
	_cancel_replay_request()
	combat.recorded = {}
	replay = ReplayReader.new()
	replay_cursor = 0.0
	replay_index = -1
	replay_finished = false
	accumulator = 0.0
	wall_damage = 0.0
	wall_hits = 0
	reported_exit = false
	browser_qa_departed.clear()
	browser_qa_contact = true
	view.configure(null, field.definition.id if field.definition != null else &"spring")
	combat.clear()
	var season: int
	if v3_database == null:
		var profile := Profile.get_stage(value)
		if profile.is_empty():
			return _error("Unknown stage")
		season = int(profile.season)
	else:
		if value < 1 or value > Profile.STAGE_COUNT or v3_database.stage(value).is_empty():
			return _error("Unknown V3 stage")
		# V3 combat uses the same approved four-stage seasonal rule.
		season = floori(float(value - 1) / 4.0) + 1
	var id: StringName = Combat.SEASONS[season - 1]
	var definition := BattlefieldDefinition.load_definition(id)
	var environment := field.environment
	var candidate := environment.prepare_environment(definition, environment.pillar_id, detail_enabled)
	if candidate == null or not field.configure(definition) or not environment.commit_environment(candidate):
		return _error("Battlefield setup failed")
	var started := combat.start(value,SEED,_wall_sink) if v3_database==null else combat.start_v3(value,SEED,_wall_sink,v3_database)
	if not started:
		return _error("Combat setup failed")
	combat.sim.exit_after_wall_attack = true
	stage_id = value
	stages.select(value - 1)
	view.configure(combat, id)
	# Paint the battlefield even before a replay is accepted.
	_render_frame(true)
	if replay_mode:
		return _load_replay()
	ready_to_run = true
	_set_paused(false)
	_render_frame(true)
	_update_status()
	return true

func _cancel_replay_request() -> void:
	if is_instance_valid(replay_request):
		replay_request.cancel_request()
		replay_request.queue_free()
	replay_request = null

func _load_replay() -> bool:
	_set_paused(true)
	status.text = "Loading replay Stage %02d..." % stage_id
	var filename := "stage-%02d.bin" % stage_id
	var embedded := ("res://scenes/debug/replays/" if v3_database==null else "res://scenes/debug/replays_v3/") + filename
	if FileAccess.file_exists(embedded):
		return _accept_replay(FileAccess.get_file_as_bytes(embedded))
	if OS.has_feature("web"):
		return _replay_error("Embedded replay missing")
	if not OS.has_feature("web"):
		if replay_dir.is_empty():
			return _replay_error("No local replay directory")
		return _accept_replay(FileAccess.get_file_as_bytes(replay_dir.path_join(filename)))
	return _replay_error("Replay unavailable")

func _replay_error(message: String) -> bool:
	# Always recover to a functioning battlefield if a replay is unavailable.
	if replay_mode:
		replay_mode = false
		mode_options.select(1)
		var ok := _start_stage(stage_id)
		if ok:
			performance_label.text = message + " | Live fallback"
		return ok
	ready_to_run = false
	status.text = message
	_set_paused(true)
	return false

func _accept_replay(data: PackedByteArray) -> bool:
	if not replay.open(data,stage_id,int(combat.sim.profile.boss_at_tick),v3_source_hash) or not replay.reaches_boss(int(combat.sim.profile.boss.id)):
		return _replay_error("Invalid, incomplete or mismatched replay; select Live or Restart")
	ready_to_run = true
	if not _apply_replay_frame(0):
		return false
	_set_paused(false)
	_render_frame(true)
	_update_status()
	return true

func _apply_replay_frame(index: int) -> bool:
	if index == replay_index:
		return true
	var frame := replay.frame(index)
	if frame.is_empty():
		return _replay_error("Replay frame invalid; select Live")
	var snap: Dictionary = frame[0]
	if browser_qa != null and not combat.recorded.is_empty() and snap.enemy.phase == "normal":
		var current: Dictionary = {}
		for u in snap.enemy.units:
			current[int(u.instance_id)] = true
		for u in combat.recorded.enemy.units:
			if not current.has(int(u.instance_id)):
				browser_qa_departed[int(u.instance_id)] = true
	combat.recorded = snap
	combat.sim.now_tick = int(snap.enemy.tick)
	combat.sim.ended = bool(snap.enemy.ended)
	combat.sim.wall_exits = int(frame[3])
	wall_hits = int(frame[1])
	wall_damage = float(frame[2])
	replay_index = index
	render_dirty = true
	return true

func _advance_replay(elapsed: float) -> void:
	replay_cursor = minf(float(replay.duration), replay_cursor + elapsed * speed / DT)
	var now := Time.get_ticks_usec()
	if now - last_render_us >= 1000000 / render_fps or replay_cursor >= replay.duration:
		if not _apply_replay_frame(mini(replay.frame_count - 1, floori(replay_cursor / replay.stride))):
			return
		_render_frame(combat.sim.ended)
		if replay_index == replay.frame_count - 1:
			replay_finished = true
			_set_paused(true)
			_update_status()
	_update_metrics()

func _error(message: String) -> bool:
	ready_to_run = false
	status.text = message
	_set_paused(true)
	push_error("Monster guide: " + message)
	return false

func _process(_delta: float) -> void:
	if not ready_to_run or get_tree().paused or combat.sim.ended:
		return

	# Real elapsed time is independent of Godot's capped/scaled frame delta.
	var now := Time.get_ticks_usec()
	var elapsed := float(now - last_clock_us) / 1000000.0
	last_clock_us = now
	# A suspended browser tab is not an instruction to simulate hours of combat.
	if replay_mode:
		_advance_replay(minf(elapsed, 0.25))
		return
	var scaled_delta := minf(elapsed, 0.25) * speed
	if not _advance_ticks(scaled_delta, SIM_BUDGET_US):
		return
	_render_frame()
	_update_metrics()

func _advance_ticks(scaled_delta: float, budget_us: int = 0) -> bool:
	accumulator += scaled_delta
	var start_us := Time.get_ticks_usec()
	var ticks := 0
	while accumulator >= DT and ticks < MAX_TICKS_PER_FRAME and not combat.sim.ended:
		if ticks > 0 and budget_us > 0 and Time.get_ticks_usec() - start_us >= budget_us:
			break
		accumulator -= DT
		ticks += 1
		if not _tick_once():
			return false
	metric_sim_us += Time.get_ticks_usec() - start_us
	metric_ticks += ticks
	render_dirty = render_dirty or ticks > 0
	return true

func _render_frame(force: bool = false) -> void:
	var now := Time.get_ticks_usec()
	if not force and (not render_dirty or now - last_render_us < 1000000 / render_fps):
		return
	last_render_us = now
	render_dirty = false
	view._prepare_frame()
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	metric_frames += 1
	metric_render_us += Time.get_ticks_usec() - now
	if browser_qa != null:
		_report_browser_frame.call_deferred()

func _update_metrics() -> void:
	var now := Time.get_ticks_usec()
	var elapsed_us := now - metric_start_us
	if elapsed_us < METRIC_INTERVAL_US:
		return
	var seconds := float(elapsed_us) / 1000000.0
	actual_speed = float(combat.sim.now_tick - metric_start_tick) * DT / seconds
	actual_render_fps = float(metric_frames) / seconds
	performance_label.text = "Actual %.1fx | Draw %.0f FPS | Sim %.1f ms/100 ticks | Prep %.1f ms/frame | Debt %.1fs" % [
		actual_speed, actual_render_fps,
		float(metric_sim_us) * 0.1 / maxf(1.0, metric_ticks),
		float(metric_render_us) * 0.001 / maxf(1.0, metric_frames),
		accumulator]
	if replay_mode:
		performance_label.text = "Replay | Actual %.1fx | Draw %.0f FPS | Prep %.1f ms/frame | No live simulation" % [actual_speed, actual_render_fps, float(metric_render_us) * 0.001 / maxf(1.0, metric_frames)]
	metric_start_us = now
	metric_start_tick = combat.sim.now_tick
	metric_frames = 0
	metric_sim_us = 0
	metric_render_us = 0
	metric_ticks = 0
	_update_status()

func _tick_once() -> bool:
	var before: Dictionary = {}
	if browser_qa != null:
		for id in combat.sim.unit_ids():
			var unit := combat.sim.unit(id)
			before[id] = unit.rect.end.y
	if not combat.step(0.0):
		return _error("Simulation failed: " + combat.sim.fault)
	if browser_qa != null and combat.sim.boss_id == 0:
		for id in before:
			if combat.sim.unit(id) == null:
				browser_qa_departed[id] = true
				browser_qa_contact = browser_qa_contact and float(before[id]) >= float(combat.sim.profile.wall_top) - 2.0
	if not reported_exit and combat.sim.wall_exits > 0:
		reported_exit = true
		print("MONSTER_GUIDE_FIRST_EXIT ", BUILD_ID, " stage=", stage_id, " tick=", combat.sim.now_tick, " exits=", combat.sim.wall_exits, " hits=", wall_hits)
	if combat.sim.ended:
		accumulator = 0.0
		_render_frame(true)
		_set_paused(true)
		_update_status()
	return true

# Only enabled by the isolated browser acceptance runner. Inspect the real
# renderer's frame snapshot rather than constructing a second drawing model.
func _report_browser_frame() -> void:
	if browser_qa == null or view._snapshot.is_empty() or (replay_mode and combat.recorded.is_empty()):
		return
	var rendered: Array = []
	var still_rendered := 0
	for u in view._snapshot.enemy.units:
		rendered.append(int(u.instance_id))
		if browser_qa_departed.has(int(u.instance_id)):
			still_rendered += 1
	browser_qa.monsterGuideReport = JSON.stringify({
		"build": BUILD_ID, "candidate_sha256":v3_source_hash, "stage":stage_id, "tick": combat.sim.now_tick, "exits": combat.sim.wall_exits,
		"hits": wall_hits, "departed": browser_qa_departed.size(),
		"contact": browser_qa_contact, "still_rendered": still_rendered,
		"rendered": rendered, "active": combat.recorded.enemy.units.size() if replay_mode else combat.sim.active_count(),
		"entered": int(combat.recorded.enemy.metrics.entered) if replay_mode else int(combat.sim.metrics.entered),
		"mode": "replay" if replay_mode else "live",
		"width": viewport.size.x, "height": viewport.size.y,
		"speed": speed, "render_fps": render_fps, "shadows": shadows_enabled,
		"actual_speed": actual_speed, "actual_render_fps": actual_render_fps
	})

func _single_step() -> void:
	if not get_tree().paused or not ready_to_run or combat.sim.ended:
		return
	if replay_mode:
		var next := mini(replay.frame_count - 1, replay_index + 1)
		replay_cursor = float(next * replay.stride)
		if _apply_replay_frame(next):
			_render_frame(true)
			replay_finished = next == replay.frame_count - 1
			_set_paused(true)
			_update_status()
		return
	if _tick_once():
		# Explicitly refresh the production snapshot while its viewport is paused.
		_render_frame(true)
		_update_status()

func _update_status() -> void:
	var enemies: int = combat.recorded.enemy.units.size() if replay_mode and not combat.recorded.is_empty() else combat.sim.active_count()
	var shots: int = combat.recorded.enemy.projectiles.size() if replay_mode and not combat.recorded.is_empty() else combat.sim.projectile_count()
	var phase := str(combat.recorded.enemy.phase) if replay_mode and not combat.recorded.is_empty() else ("boss" if combat.sim.boss_id != 0 else "normal")
	var clock := ("%5.1f/%ds" % [float(combat.sim.now_tick) * DT, int(combat.sim.profile.duration)]) if phase == "normal" else ("Boss +%.1fs" % (float(combat.sim.now_tick-int(combat.sim.profile.boss_at_tick))*DT))
	status.text = "%s | Enemies %d | Shots %d | Exits %d | Hits %d / %.1f | %s%s" % [
		clock,
		enemies, shots, combat.sim.wall_exits, wall_hits, wall_damage,
		BUILD_ID, " | End" if combat.sim.ended else ""
	]
	if replay_mode and replay.duration > 0:
		status.text += " | Rec %.1fs" % (float(replay.duration) * DT)
		if replay_finished and not combat.sim.ended:
			performance_label.text = "Normal phase complete; boss entered. Select Live to observe boss combat."

func _smoke() -> void:
	var ok := true
	# A local complete recording exercises the same replay path and renderer.
	if not replay_dir.is_empty():
		ok = replay_mode and replay.reaches_boss(int(combat.sim.profile.boss.id))
		if ok:
			ok = _apply_replay_frame(replay.frame_count-1)
			_render_frame(true)
			ok = ok and combat.recorded.enemy.phase == "boss" and not combat.sim.ended
	replay_mode = false
	for i in range(1, Profile.STAGE_COUNT + 1):
		if not _start_stage(i):
			ok = false
			break
		_set_paused(true)
		for tick in range(60):
			_single_step()
		if combat.sim.now_tick != 60 or not combat.matches_field(field.definition.id) or viewport.size != Vector2i(1024, 576):
			ok = false
			break
	# Natural movement through the wall: check repeated waves and no player kills.
	if ok and _start_stage(1):
		_set_paused(true)
		var departed: Dictionary = {}
		for tick in range(60 * 45):
			var before: Array = combat.sim.unit_ids()
			var bottoms := {}
			for id in before:
				bottoms[id] = combat.sim.unit(id).rect.end.y
			var prior_exits: int = combat.sim.wall_exits
			var prior_hits: int = wall_hits
			if not _tick_once():
				ok = false
				break
			var removed := 0
			for id in before:
				if combat.sim.unit(id) == null:
					removed += 1
					ok = ok and not departed.has(id) and float(bottoms[id]) >= float(combat.sim.profile.wall_top)-2.0
					departed[id] = true
			ok = ok and removed == combat.sim.wall_exits - prior_exits and removed == wall_hits - prior_hits
			if not ok:
				break
		ok = ok and combat.sim.wall_exits > 0 and wall_hits == combat.sim.wall_exits
		ok = ok and int(combat.sim.metrics.entered) >= 2 and int(combat.sim.metrics.kills) == 0
	else:
		ok = false
	for i in range(SPEEDS.size()):
		_set_speed(i)
		ok = ok and is_equal_approx(Engine.time_scale, SPEEDS[i])
	# Exercise the actual frame-processing loop at both new speeds.
	for i in range(SPEEDS.size() - 2, SPEEDS.size()):
		if not _start_stage(1):
			ok = false
			break
		_set_speed(i)
		ok = _advance_ticks((SPEEDS[i] + 0.5) * DT) and ok
		ok = ok and combat.sim.now_tick == int(SPEEDS[i])
		ok = ok and accumulator >= 0.0 and accumulator < DT
	# V2 has no timed victory: verify every full normal phase through boss entry.
	if FileAccess.file_exists("res://scenes/debug/replays/stage-01.bin"):
		for i in range(1, Profile.STAGE_COUNT + 1):
			var stage_profile := Profile.get_stage(i)
			var reader := ReplayReader.new()
			var data := FileAccess.get_file_as_bytes("res://scenes/debug/replays/stage-%02d.bin" % i)
			if not reader.open(data, i, int(stage_profile.boss_at_tick)) or not reader.reaches_boss(int(stage_profile.boss.id)):
				ok = false
				break
			print("MONSTER_GUIDE_FULL_REPLAY_OK stage=%d ticks=%d" % [i, reader.duration])
	# Viewer-only quality switches preserve the actual combat snapshot.
	_set_paused(true)
	for index in range(RENDER_FPS.size()):
		_set_render_fps(index)
		ok = ok and render_fps == RENDER_FPS[index]
	_set_shadows(true)
	ok = ok and view.environment == field.environment
	_set_shadows(false)
	ok = ok and view.environment == null and field.environment._dynamic.is_empty()
	_set_detail(false)
	ok = ok and not field.environment.show_stones
	_set_detail(true)
	ok = ok and field.environment.show_stones
	if ok:
		print("ARKANOID_MONSTER_GUIDE_OK")
	get_tree().quit(0 if ok else 1)

## Separate candidate integration smoke. Does not replace the V2 smoke,
## all full-duration V3 recordings, or real browser/player QA.
func _smoke_v3() -> void:
	var ok:=v3_database!=null
	var packed_replay := FileAccess.file_exists("res://scenes/debug/replays_v3/stage-01.bin")
	if ok and packed_replay:
		# Check all embedded recordings against the same active source and each
		# actual V3 boss boundary. The recording jobs decode every frame.
		for stage: int in range(1, Profile.STAGE_COUNT + 1):
			var stage_data: Dictionary = v3_database.stage(stage)
			var boss: Dictionary = v3_database.definition("boss_profiles", stage_data.boss_profile_id)
			var reader := ReplayReader.new()
			var data := FileAccess.get_file_as_bytes("res://scenes/debug/replays_v3/stage-%02d.bin" % stage)
			ok = ok and reader.open(data, stage, int(stage_data.normal_duration_s) * 60, v3_source_hash) and reader.reaches_boss(int(boss.body.enemy_id))
			if not ok:
				break
			print("V3_GUIDE_FULL_REPLAY_OK stage=%d ticks=%d" % [stage, reader.duration])
		if ok:
			replay_mode = true
			mode_options.select(0)
			ok = _start_stage(1) and replay_mode
	if ok and (packed_replay or not replay_dir.is_empty()):
		ok=replay_mode and replay.reaches_boss(int(combat.sim.profile.boss.id))
		if ok:
			ok=_apply_replay_frame(replay.frame_count-1)
			_render_frame(true)
			ok=ok and combat.recorded.enemy.phase=="boss"
	replay_mode=false
	mode_options.select(1)
	for i in range(1,Profile.STAGE_COUNT+1):
		if not ok or not _start_stage(i):
			ok=false
			break
		_set_paused(true)
		for tick in range(60):
			if not _tick_once():
				ok=false
				break
		_render_frame(true)
		ok=ok and combat.sim.now_tick==60 and combat.matches_field(field.definition.id) and not view._snapshot.is_empty()
	if ok and _start_stage(1):
		_set_paused(true)
		var normal_ticks:=int(combat.sim.profile.boss_at_tick)
		for tick in range(normal_ticks):
			if not _tick_once():
				ok=false
				break
		ok=ok and combat.sim.wall_exits>0 and wall_damage>0 and int(combat.sim.metrics.kills)==0
		print("V3_GUIDE_LIVE exits=",combat.sim.wall_exits," ticks=",combat.sim.now_tick," damage=",wall_damage)
		ok=ok and combat.sim.now_tick==normal_ticks and combat.sim.boss_id>0
		var initial_adds:=int(combat.sim.metrics.boss_reinforcements)
		# Natural transition and a full minute of live boss reinforcements,
		# including a fixed repeat. Never force the clock to the boundary.
		for tick in range(3600):
			if not _tick_once():
				ok=false
				break
		_render_frame(true)
		ok=ok and combat.sim.boss_id>0 and initial_adds>0 and int(combat.sim.metrics.get("boss_reinforcements",0))>initial_adds and combat.sim.now_tick==normal_ticks+3600 and view._snapshot.enemy.phase=="boss"
	else:
		ok=false
	for index in range(SPEEDS.size()):
		if not ok or not _start_stage(1):
			ok=false
			break
		_set_paused(true)
		speeds.select(index)
		_set_speed(index)
		ok=ok and is_equal_approx(Engine.time_scale,SPEEDS[index])
		ok=ok and _advance_ticks((SPEEDS[index]+0.5)*DT)
		ok=ok and combat.sim.now_tick==int(SPEEDS[index]+0.5)
		ok=ok and accumulator>=0.0 and accumulator<DT
	# Capture the real boss renderer and matching live status, not the last speed fixture.
	if ok and _start_stage(1):
		_set_paused(true)
		speeds.select(2)
		_set_speed(2)
		combat.sim.now_tick=int(combat.sim.profile.boss_at_tick)
		combat.sim.call("_enter_boss")
		for tick in range(240):
			if not _tick_once():
				ok=false
				break
		_render_frame(true)
		_update_status()
		ok=ok and status.text.begins_with("Boss +") and view._snapshot.enemy.phase=="boss"
	else:
		ok=false
	for arg in OS.get_cmdline_user_args():
		if ok and arg.begins_with("--monster-guide-v3-capture="):
			_render_frame(true)
			await RenderingServer.frame_post_draw
			var capture:=get_viewport().get_texture().get_image()
			ok=capture!=null and not capture.is_empty() and capture.save_png(arg.trim_prefix("--monster-guide-v3-capture="))==OK
	if ok:
		print("ARKANOID_V3_MONSTER_GUIDE_SMOKE_OK")
	get_tree().quit(0 if ok else 1)

func _exit_tree() -> void:
	_cancel_replay_request()
	Engine.time_scale = previous_time_scale
	get_tree().paused = previous_pause
	if is_instance_valid(world):
		world.texture = null
