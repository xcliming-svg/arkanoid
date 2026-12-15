extends SceneTree
## Reproducible full-duration balance probe, using production combat and
## skill rules. Fixed center aim and no manual casts are a pilot policy,
## not a representation of skilled human play. Growth is explicit input.
const World = preload("res://scripts/world/combat_world.gd")
const Model = preload("res://scripts/session/phase6_model.gd")

func _initialize() -> void:
	_run.call_deferred()

func _reject(message: String) -> void:
	printerr("BALANCE_RUN_FAIL "+message)
	quit(1)

func _run() -> void:
	var stage := 0
	var seed := -1
	var growth_path := ""
	var seen: Dictionary = {}
	for arg in OS.get_cmdline_user_args():
		var parts: PackedStringArray = arg.split("=",true,1)
		if parts.size() != 2 or seen.has(parts[0]):
			_reject("invalid argument")
			return
		seen[parts[0]] = true
		match parts[0]:
			"--stage":
				if parts[1].is_valid_int():
					stage = int(parts[1])
			"--seed":
				if parts[1].is_valid_int():
					seed = int(parts[1])
			"--growth":
				growth_path = parts[1]
			_:
				_reject("unknown argument")
				return
	if stage < 1 or stage > 16 or seed < 0 or seed > 2147483647:
		_reject("provide valid stage and seed")
		return
	var model := Model.new()
	if not growth_path.is_empty():
		if not growth_path.begins_with("res://build/combat_rework/") or growth_path.contains("..") or not growth_path.ends_with(".json") or not FileAccess.file_exists(growth_path):
			_reject("growth file must be a local combat_rework JSON fixture")
			return
		var file := FileAccess.open(growth_path,FileAccess.READ)
		if file == null or file.get_length() > 65536:
			_reject("invalid growth file")
			return
		var parsed: Variant = JSON.parse_string(file.get_as_text())
		file.close()
		if not parsed is Dictionary or not model.restore_campaign_growth(parsed) or int(parsed.campaign_stage) != stage:
			_reject("growth fixture does not match stage")
			return
	model.activate("battle")
	var world := World.new()
	var sink := func(amount: float) -> bool:
		var result := model.apply_castle_damage(amount)
		return bool(result.ok) and float(model.snapshot().hp) > 0.0
	if not world.start(stage,seed,sink):
		_reject("world start")
		return
	model.set_world_adapter(world.player.accept)
	var start_usec := Time.get_ticks_usec()
	var ticks := 0
	var limit := int(world.sim.profile.duration_ticks)
	while not world.sim.ended and ticks < limit:
		model.tick(1.0/60.0)
		if not world.step(model.shield_reflection_half_width(float(world.sim.profile.field_width))):
			model.set_world_adapter(Callable())
			world.clear()
			_reject("simulation step")
			return
		ticks += 1
	var report := world.sim.balance_report()
	var state := model.snapshot()
	var valid: bool = world.sim.ended and int(report.requested) == int(report.entered)+int(report.expired) and int(report.terminal_alive_cells) == int(report.entered_cells)-int(report.removed_cells)+int(report.split_child_cells)
	valid = valid and ((report.outcome == "survived" and ticks == limit and float(state.hp) > 0.0) or (report.outcome == "defeat" and float(state.hp) == 0.0))
	print("BALANCE_RUN ",JSON.stringify({"stage":stage,"seed":seed,"growth_source":growth_path if not growth_path.is_empty() else "node_zero","policy":"fixed_center_no_manual_casts_no_drops","ticks":ticks,"elapsed_ms":float(Time.get_ticks_usec()-start_usec)/1000.0,"ranks":state.ranks,"slots":state.slots,"wall_hp":state.hp,"max_hp":state.max_hp,"report":report}))
	model.set_world_adapter(Callable())
	world.clear()
	if not valid:
		_reject("terminal/accounting invariant")
		return
	print("ARKANOID_BALANCE_RUN_OK")
	quit(0)
