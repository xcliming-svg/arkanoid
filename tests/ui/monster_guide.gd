extends Control
## Isolated enemy viewer. Uses the real battle world, stage schedule and renderer.
## No campaign model, save files, player casts or rewards.
const Combat = preload("res://scripts/world/combat_world.gd")
const CombatView = preload("res://scripts/world/combat_view.gd")
const Profile = preload("res://scripts/world/stage_enemy_profile.gd")
const SPEEDS: Array[float] = [0.25, 0.5, 1.0, 2.0, 4.0, 8.0, 16.0, 32.0]
const SEED := 0
const BUILD_ID := "local"
const DT := 1.0 / 60.0
## Allow three nominal 60 Hz frames of simulation at 32x without dropping ticks.
const MAX_TICKS_PER_FRAME := 96

@onready var world: TextureRect = $World
@onready var viewport: SubViewport = $World/WorldViewport
@onready var field: Battlefield = $World/WorldViewport/Battlefield
var combat := Combat.new()
var view: CombatView
var stages: OptionButton
var speeds: OptionButton
var pause_button: Button
var step_button: Button
var status: Label
var toolbar: PanelContainer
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
	view.environment = field.environment
	field.add_child(view)
	_build_controls()
	_set_speed(2)
	_start_stage(1)
	if OS.has_feature("web"):
		var window := JavaScriptBridge.get_interface("window")
		if window != null and window.monsterGuideQA == true:
			browser_qa = window
			speeds.select(SPEEDS.size() - 1)
			_set_speed(SPEEDS.size() - 1)
	if "--monster-guide-smoke" in OS.get_cmdline_user_args():
		_smoke.call_deferred()

func _build_controls() -> void:
	toolbar = PanelContainer.new()
	add_child(toolbar)
	toolbar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	toolbar.offset_left = 8
	toolbar.offset_right = -8
	toolbar.offset_top = -42
	toolbar.offset_bottom = -4
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	toolbar.add_child(row)
	stages = OptionButton.new()
	for i in range(1, Profile.DATA.size() + 1):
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

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_H:
		toolbar.visible = not toolbar.visible
		get_viewport().set_input_as_handled()

func _set_speed(index: int) -> void:
	speed = SPEEDS[index]
	# The engine scales animation delta; fixed simulation ticks retain their
	# original 60 Hz step. Do not multiply delta again in _process.
	Engine.time_scale = speed

func _set_paused(value: bool) -> void:
	get_tree().paused = value
	pause_button.text = "Resume" if value else "Pause"
	pause_button.disabled = not ready_to_run or combat.sim.ended
	step_button.disabled = not value or not ready_to_run or combat.sim.ended

func _wall_sink(amount: float) -> bool:
	wall_damage += amount
	wall_hits += 1
	return true # Observation wall never dies; the original stage duration still applies.

func _start_stage(value: int) -> bool:
	ready_to_run = false
	accumulator = 0.0
	wall_damage = 0.0
	wall_hits = 0
	reported_exit = false
	browser_qa_departed.clear()
	browser_qa_contact = true
	view.configure(null, field.definition.id if field.definition != null else &"spring")
	combat.clear()
	var profile := Profile.get_stage(value)
	if profile.is_empty():
		return _error("Unknown stage")
	var id: StringName = Combat.SEASONS[int(profile.season) - 1]
	var definition := BattlefieldDefinition.load_definition(id)
	var environment := field.environment
	var candidate := environment.prepare_environment(definition, environment.pillar_id, environment.show_stones)
	if candidate == null or not field.configure(definition) or not environment.commit_environment(candidate):
		return _error("Battlefield setup failed")
	if not combat.start(value, SEED, _wall_sink):
		return _error("Combat setup failed")
	combat.sim.exit_after_wall_attack = true
	stage_id = value
	stages.select(value - 1)
	view.configure(combat, id)
	ready_to_run = true
	_set_paused(false)
	_update_status()
	return true

func _error(message: String) -> bool:
	ready_to_run = false
	status.text = message
	_set_paused(true)
	push_error("Monster guide: " + message)
	return false

func _process(delta: float) -> void:
	if not ready_to_run or get_tree().paused or combat.sim.ended:
		return
	accumulator += delta
	var ticks := 0
	while accumulator >= DT and ticks < MAX_TICKS_PER_FRAME and not combat.sim.ended:
		accumulator -= DT
		ticks += 1
		if not _tick_once():
			return
	_update_status()
	if browser_qa != null:
		_report_browser_frame.call_deferred()

func _tick_once() -> bool:
	var before: Dictionary = {}
	if browser_qa != null:
		for id in combat.sim.unit_ids():
			var unit := combat.sim.unit(id)
			before[id] = unit.rect.end.y
	if not combat.step(0.0):
		return _error("Simulation failed: " + combat.sim.fault)
	if browser_qa != null:
		for id in before:
			if combat.sim.unit(id) == null:
				browser_qa_departed[id] = true
				browser_qa_contact = browser_qa_contact and float(before[id]) >= float(combat.sim.profile.wall_top) - 2.0
	if not reported_exit and combat.sim.wall_exits > 0:
		reported_exit = true
		print("MONSTER_GUIDE_FIRST_EXIT ", BUILD_ID, " stage=", stage_id, " tick=", combat.sim.now_tick, " exits=", combat.sim.wall_exits, " hits=", wall_hits)
	if combat.sim.ended:
		accumulator = 0.0
		view.configure(combat, field.definition.id)
		_set_paused(true)
	return true

# Only enabled by the isolated browser acceptance runner. Inspect the real
# renderer's frame snapshot rather than constructing a second drawing model.
func _report_browser_frame() -> void:
	if browser_qa == null or view._snapshot.is_empty():
		return
	var rendered: Array = []
	var still_rendered := 0
	for u in view._snapshot.enemy.units:
		rendered.append(int(u.instance_id))
		if browser_qa_departed.has(int(u.instance_id)):
			still_rendered += 1
	browser_qa.monsterGuideReport = JSON.stringify({
		"build": BUILD_ID, "tick": combat.sim.now_tick, "exits": combat.sim.wall_exits,
		"hits": wall_hits, "departed": browser_qa_departed.size(),
		"contact": browser_qa_contact, "still_rendered": still_rendered,
		"rendered": rendered, "active": combat.sim.active_count(),
		"entered": int(combat.sim.metrics.entered),
		"width": viewport.size.x, "height": viewport.size.y
	})

func _single_step() -> void:
	if not get_tree().paused or not ready_to_run or combat.sim.ended:
		return
	if _tick_once():
		# Explicitly refresh the production snapshot while its viewport is paused.
		view.configure(combat, field.definition.id)
		_update_status()

func _update_status() -> void:
	status.text = "%5.1f/%ds | Enemies %d | Shots %d | Exits %d | Hits %d / %.1f | %s%s" % [
		float(combat.sim.now_tick) * DT, int(combat.sim.profile.duration),
		combat.sim.active_count(), combat.sim.projectile_count(), combat.sim.wall_exits, wall_hits, wall_damage,
		BUILD_ID, " | End" if combat.sim.ended else ""
	]

func _smoke() -> void:
	var ok := true
	for i in range(1, Profile.DATA.size() + 1):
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
			var prior_exits: int = combat.sim.wall_exits
			var prior_hits: int = wall_hits
			if not _tick_once():
				ok = false
				break
			var removed := 0
			for id in before:
				if combat.sim.unit(id) == null:
					removed += 1
					ok = ok and not departed.has(id)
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
		_process((SPEEDS[i] + 0.5) * DT)
		ok = ok and combat.sim.now_tick == int(SPEEDS[i])
		ok = ok and accumulator >= 0.0 and accumulator < DT
	_set_paused(true)
	if ok:
		print("ARKANOID_MONSTER_GUIDE_OK")
	get_tree().quit(0 if ok else 1)

func _exit_tree() -> void:
	Engine.time_scale = previous_time_scale
	get_tree().paused = previous_pause
	if is_instance_valid(world):
		world.texture = null
