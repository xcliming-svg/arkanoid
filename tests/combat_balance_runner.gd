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
	var policy := "none"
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
			"--policy":
				policy = parts[1]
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
	var priorities := {"none":[],"legal":["attack","rate","def","castleHP","coin","heart","life","count","repair","speed"],"attack":["attack","rate","life","count","speed","aux","auxexpand"],"defense":["attack","def","castleHP","repair","emergency"],"economy":["attack","coin","heart","coinfountain"]}
	if not priorities.has(policy) or (not growth_path.is_empty() and policy!="none"):
		_reject("invalid policy or combined growth/policy")
		return
	var initial_budget := int(model.snapshot().coins)
	var purchases: Array[Dictionary] = []
	var spent := 0
	if growth_path.is_empty() and initial_budget != 0:
		_reject("new policy run must start at zero coins")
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
	var limit := int(world.sim.profile.boss_at_tick)
	var status := "running"
	var conserved := true
	while status=="running" and ticks < limit+60*600+90:
		status = world.advance_battle(model)
		if status=="error":
			model.set_world_adapter(Callable())
			world.clear()
			_reject("simulation step")
			return
		ticks += 1
		# Policies can only spend actual collected rewards, via the same legal
		# skill-tree commands as the live game. Do not advance physics in the tree.
		if status=="running" and not world.commands_locked() and not priorities[policy].is_empty() and ticks % 60 == 0:
			var can_buy := false
			for id in priorities[policy]:
				if model.purchase_reason(id).is_empty():
					can_buy = true
					break
			if can_buy:
				model.activate("skill_tree")
				var changed := true
				while changed:
					changed = false
					for id in priorities[policy]:
						var price := model.price(id,model.rank(id))
						if model.buy_rank(id,int(model.snapshot().revision)).ok:
							purchases.append({"id":id,"rank":model.rank(id),"price":price,"tick":ticks})
							spent += price
							changed = true
				model.activate("battle")
		var accounting := world.drops.accounting()
		conserved = conserved and int(accounting.generated_coins)==int(accounting.paid_coins)+int(accounting.pending_coins)+int(accounting.unapproved_coins)+int(accounting.discarded_coins)
		conserved = conserved and is_equal_approx(float(accounting.generated_heal),float(accounting.effective_heal)+float(accounting.excess_heal)+float(accounting.pending_heal)+float(accounting.unapproved_heal)+float(accounting.discarded_heal))
	if status=="running":
		print("BALANCE_TIMEOUT ",stage," ",seed," ",policy," ",world.sim.now_tick)
		model.set_world_adapter(Callable())
		world.clear()
		_reject("watchdog timeout, no game outcome")
		return
	ticks = world.sim.now_tick
	var report := world.sim.balance_report()
	var state := model.snapshot()
	var valid: bool = world.sim.ended and int(report.requested) == int(report.entered)+int(report.expired) and int(report.terminal_alive_cells) == int(report.entered_cells)-int(report.removed_cells)+int(report.split_child_cells)+int(report.boss_cells)-int(report.transition_cells)
	valid = valid and ((report.outcome == "boss_defeated" and ticks > limit and status=="settled" and float(state.hp) > 0.0) or (report.outcome == "defeat" and float(state.hp) == 0.0))
	var drops := world.drops.accounting()
	report.kills_per_minute = float(report.kills)*3600.0/maxi(ticks,1)
	report.collection_ratio = float(drops.paid_coins)/maxi(drops.generated_coins,1)
	report.generated_per_minute = float(drops.generated_coins)*3600.0/maxi(ticks,1)
	report.not_admitted = report.expired+report.unrequested
	valid = valid and conserved and not world.drops.pending() and int(state.coins)==initial_budget-spent+int(drops.paid_coins)
	valid = valid and (status=="defeat" or (status=="settled" and drops.discarded_coins==0 and drops.discarded_heal==0))
	print("BALANCE_RUN ",JSON.stringify({"stage":stage,"seed":seed,"growth_source":growth_path if not growth_path.is_empty() else "independent_stage_budget_0_earned_only","policy":policy,"aim_policy":"fixed_center_no_manual_casts","temporary_upgrades":false,"purchase_priority":priorities[policy],"purchases":purchases,"purchase_count":purchases.size(),"spent":spent,"initial_budget":initial_budget,"coins":state.coins,"drops":drops,"conserved":conserved,"retry_required":status=="defeat","ticks":ticks,"settlement_ticks":world.settlement_ticks,"coins_per_hour":float(drops.paid_coins)*216000.0/maxf(1.0,float(ticks)),"boss_share":float(drops.boss_coins)/maxf(1.0,float(drops.paid_coins)),"elapsed_ms":float(Time.get_ticks_usec()-start_usec)/1000.0,"ranks":state.ranks,"slots":state.slots,"wall_hp":state.hp,"max_hp":state.max_hp,"report":report}))
	model.set_world_adapter(Callable())
	world.clear()
	if not valid:
		_reject("terminal/accounting invariant")
		return
	print("ARKANOID_BALANCE_RUN_OK")
	quit(0)
