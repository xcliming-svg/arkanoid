extends SceneTree
## Actual, independent, zero-coin V3 combat cases. Full run defaults to
## 240 cases. An explicit pilot is separate and never counted as a matrix.
const World = preload("res://scripts/world/combat_world.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const Data = preload("res://scripts/world/campaign_v3_data.gd")
const SEEDS := [1234,2345,3456]
const PRIORITIES := {"none":[],"legal":["attack","rate","def","castleHP","coin","heart","life","count","repair","speed"],"attack":["attack","rate","life","count","speed","aux","auxexpand"],"defense":["attack","def","castleHP","repair","emergency"],"economy":["attack","coin","heart","coinfountain"]}
const POLICIES := ["none","legal","attack","defense","economy"]

func _initialize() -> void:
	_run.call_deferred()

func _reject(message: String) -> void:
	printerr("V3_MATRIX_FAIL ",message)
	quit(1)

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() not in [4,5] or args[0] != "--candidate" or args[2] != "--output" or (args.size()==5 and args[4]!="--pilot"):
		_reject("--candidate path --output directory [--pilot]")
		return
	var pilot := args.size()==5
	var path: String = args[1]
	var output: String = args[3]
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:
		_reject("output must be new directory")
		return
	var raw := FileAccess.open(output.path_join("raw.ndjson"),FileAccess.WRITE)
	var groups := FileAccess.open(output.path_join("groups.ndjson"),FileAccess.WRITE)
	if raw==null or groups==null:
		_reject("cannot open output")
		return
	var result := Data.load_file(path, Data.SCHEMA_SOURCE, true)
	if not result.error.is_empty():
		_reject(result.error)
		return
	var db: RefCounted = result.database
	var data_hash := FileAccess.get_sha256(path)
	var state := {"mode":"pilot" if pilot else "full","data_sha256":data_hash,"expected_rows":1 if pilot else 240,"expected_groups":0 if pilot else 80,"rows":0,"groups":0,"invalid":0,"censored":0,"wins":0,"defeats":0,"status":"RUNNING"}
	_write_state(output,state)
	for stage in range(1,2 if pilot else 17):
		for policy: String in (["none"] if pilot else POLICIES):
			var group_rows: Array[Dictionary] = []
			for seed: int in ([1234] if pilot else SEEDS):
				var row := _case(db,stage,seed,policy)
				row.data_sha256=data_hash
				raw.store_line(JSON.stringify(row))
				raw.flush()
				group_rows.append(row)
				state.rows+=1
				if not row.valid:
					state.invalid+=1
				if row.status=="censored":
					state.censored+=1
				if row.status=="settled" and row.valid:
					state.wins+=1
				if row.status=="defeat" and row.valid:
					state.defeats+=1
				print("V3_MATRIX_CASE ",stage," ",seed," ",policy," ",row.status," valid=",row.valid," rows=",state.rows)
				_write_state(output,state)
			if not pilot:
				groups.store_line(JSON.stringify(_group(group_rows,stage,policy)))
				groups.flush()
				state.groups+=1
				_write_state(output,state)
	raw.close()
	groups.close()
	state.status="MEASURED" if state.rows==state.expected_rows and state.groups==state.expected_groups and state.invalid==0 else "FAILED"
	state.balance_acceptance=false
	_write_state(output,state)
	print("V3_MATRIX_SUMMARY ",JSON.stringify(state))
	if state.status!="MEASURED":
		_reject("incomplete or invalid rows")
		return
	print("ARKANOID_V3_MATRIX_PILOT_MEASURED" if pilot else "ARKANOID_V3_MATRIX_240_MEASURED")
	quit(0)

func _write_state(output: String,state: Dictionary) -> void:
	var file := FileAccess.open(output.path_join("state.json"),FileAccess.WRITE)
	if file!=null:
		file.store_string(JSON.stringify(state))
		file.close()

func _group(rows: Array[Dictionary],stage: int,policy: String) -> Dictionary:
	var out := {"stage":stage,"policy":policy,"count":rows.size(),"valid":0,"wins":0,"defeats":0,"censored":0,"invalid":0,"mean_wall_hp":null,"mean_coins":null,"mean_ticks":null}
	var wall := 0.0
	var coins := 0.0
	var ticks := 0.0
	for row in rows:
		if row.status=="censored":
			out.censored+=1
		if not row.valid:
			out.invalid+=1
			continue
		out.valid+=1
		out.wins+=int(row.status=="settled")
		out.defeats+=int(row.status=="defeat")
		wall+=float(row.wall_hp)
		coins+=float(row.coins)
		ticks+=float(row.ticks)
	if out.valid>0:
		out.mean_wall_hp=wall/float(out.valid)
		out.mean_coins=coins/float(out.valid)
		out.mean_ticks=ticks/float(out.valid)
	return out

## Separate fixed-growth diagnostic overrides only this setup hook. The
## default 240 matrix still creates a fresh zero-coin, zero-rank model.
func _initial_growth(model:RefCounted,_db:RefCounted,_stage:int)->Dictionary:
	var snapshot:Dictionary=model.snapshot()
	return {"ok":int(snapshot.coins)==0 and snapshot.ranks.is_empty(),"source":"independent_stage_budget_0_earned_only","ranks":snapshot.ranks}

func _case(db: RefCounted,stage: int,seed: int,policy: String) -> Dictionary:
	var model := Model.new()
	var growth:=_initial_growth(model,db,stage)
	var priorities := PRIORITIES
	var initial_budget := int(model.snapshot().coins)
	var purchases: Array[Dictionary] = []
	var spent := 0
	if not growth.ok or initial_budget!=0:
		return {"stage":stage,"seed":seed,"policy":policy,"status":"error","valid":false,"fault":"invalid initial growth or nonzero initial budget"}
	model.activate("battle")
	var world := World.new()
	var sink := func(amount: float) -> bool:
		var result := model.apply_castle_damage(amount)
		return bool(result.ok) and float(model.snapshot().hp) > 0.0
	if not world.start_v3(stage,seed,sink,db):
		return {"stage":stage,"seed":seed,"policy":policy,"status":"error","valid":false,"fault":"world start"}
	model.set_world_adapter(world.player.accept)
	var start_usec := Time.get_ticks_usec()
	var ticks := 0
	var limit := int(world.sim.profile.boss_at_tick)
	var status := "running"
	var conserved := true
	var peak_memory := OS.get_static_memory_usage()
	var step_elapsed_usec := 0
	while status=="running" and ticks < limit+60*600+90:
		var before := Time.get_ticks_usec()
		status = world.advance_battle(model)
		step_elapsed_usec += Time.get_ticks_usec()-before
		if status=="error":
			break
		ticks += 1
		if ticks%60==0:
			peak_memory=maxi(peak_memory,OS.get_static_memory_usage())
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
	conserved = int(accounting.generated_coins)==int(accounting.paid_coins)+int(accounting.pending_coins)+int(accounting.unapproved_coins)+int(accounting.discarded_coins)
	conserved = conserved and is_equal_approx(float(accounting.generated_heal),float(accounting.effective_heal)+float(accounting.excess_heal)+float(accounting.pending_heal)+float(accounting.unapproved_heal)+float(accounting.discarded_heal))
	var report := world.sim.balance_report()
	var state := model.snapshot()
	var drops := world.drops.accounting()
	var observed_ticks := world.sim.now_tick
	var elapsed_ms := float(Time.get_ticks_usec()-start_usec)/1000.0
	var is_censored := status=="running"
	if is_censored:
		status="censored"
	var cells := int(report.entered_cells)-int(report.removed_cells)+int(report.split_child_cells)+int(report.boss_cells)-int(report.transition_cells)
	var alive := int(report.alive_cells) if is_censored else int(report.terminal_alive_cells)
	var pending := int(report.pending) if is_censored else 0
	var valid: bool = status!="error" and conserved and int(state.coins)==initial_budget-spent+int(drops.paid_coins)
	valid = valid and int(report.requested)==int(report.entered)+int(report.expired)+pending and alive==cells and int(report.geometry_violations)==0
	if not is_censored:
		valid = valid and world.sim.ended and not world.drops.pending()
		valid = valid and ((report.outcome=="boss_defeated" and observed_ticks>limit and status=="settled" and float(state.hp)>0.0) or (report.outcome=="defeat" and status=="defeat" and float(state.hp)==0.0))
		valid = valid and (status=="defeat" or (drops.discarded_coins==0 and drops.discarded_heal==0))
	else:
		valid=valid and not world.sim.ended and ticks==limit+60*600+90
	report.kills_per_minute=float(report.kills)*3600.0/maxi(observed_ticks,1)
	report.collection_ratio=float(drops.paid_coins)/maxi(drops.generated_coins,1)
	report.generated_per_minute=float(drops.generated_coins)*3600.0/maxi(observed_ticks,1)
	report.not_admitted=report.expired+report.unrequested
	var row := {"stage":stage,"seed":seed,"policy":policy,"growth_source":growth.source,"initial_growth":growth,"aim_policy":"fixed_center_no_manual_casts","temporary_upgrades":false,"purchase_priority":priorities[policy],"purchases":purchases,"purchase_count":purchases.size(),"spent":spent,"initial_budget":initial_budget,"coins":state.coins,"drops":drops,"conserved":conserved,"retry_required":status=="defeat","ticks":observed_ticks,"loop_ticks":ticks,"observation_limit":limit+60*600+90,"settlement_ticks":world.settlement_ticks,"coins_per_hour":float(drops.paid_coins)*216000.0/maxf(1.0,float(observed_ticks)),"boss_share":float(drops.boss_coins)/maxf(1.0,float(drops.paid_coins)),"elapsed_ms":elapsed_ms,"combat_step_wall_ms":float(step_elapsed_usec)/1000.0,"peak_static_memory_sampled_bytes":maxi(peak_memory,OS.get_static_memory_usage()),"memory_sample_every_ticks":60,"ranks":state.ranks,"slots":state.slots,"wall_hp":state.hp,"max_hp":state.max_hp,"report":report,"valid":valid,"status":status,"fault":world.fault,"cell_expected":cells,"cell_observed":alive}
	model.set_world_adapter(Callable())
	world.clear()
	return row
