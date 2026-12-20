extends "res://tests/campaign_v3_balance_matrix_runner.gd"
## Separate reference growth fixture: legal saved skill ranks giving the
## declared attack/castle HP; no in-battle buys or casts. Same combat,
## collection/conservation, terminal or censored rules as the 240 matrix.
## Initial rank costs are recorded as hypothetical previous-stage growth,
## not attributed to this battle's drops.
func _initial_growth(model:RefCounted,db:RefCounted,stage:int)->Dictionary:
	var reference:Dictionary=db.stage(stage).reference
	var attack_rank:=int(reference.attack-10)
	var hp_rank:=int((float(reference.castle_hp)-100.0)/20.0)
	var fixture:={"campaign_version":1,"campaign_stage":stage,"campaign_coins":0}
	if attack_rank>0:fixture["campaign_rank_attack"]=attack_rank
	if hp_rank>0:
		fixture["campaign_rank_def"]=1
		fixture["campaign_rank_castleHP"]=hp_rank
	var restored:bool=model.restore_campaign_growth(fixture)
	var snap:Dictionary=model.snapshot()
	var cost:=0
	for id:String in snap.ranks:
		for level:int in range(int(snap.ranks[id])):
			cost+=model.price(id,level)
	return {"ok":restored and is_equal_approx(model.value("attack"),float(reference.attack)) and is_equal_approx(model.value("castleHP"),float(reference.castle_hp)) and int(snap.coins)==0,"source":"reference_attack_castle_legal_checkpoint","reference":reference,"ranks":snap.ranks,"initial_defense_ratio":model.value("def"),"equivalent_rank_cost":cost,"checkpoint":fixture}

func _run()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size() not in [4,5] or args[0]!="--candidate" or args[2]!="--output" or (args.size()==5 and args[4]!="--pilot"):
		_reject("fixed growth --candidate path --output new_directory [--pilot]")
		return
	var pilot:=args.size()==5
	var output:String=args[3]
	if DirAccess.dir_exists_absolute(output) or DirAccess.make_dir_recursive_absolute(output)!=OK:
		_reject("fixed growth output must be new")
		return
	var result:=Data.load_file(args[1],Data.SCHEMA_SOURCE,true)
	if not result.error.is_empty():
		_reject(result.error)
		return
	for stage:int in range(1,17):
		var setup:=_initial_growth(Model.new(),result.database,stage)
		if not setup.ok:
			_reject("invalid fixed growth setup S%02d "%stage+JSON.stringify(setup))
			return
	var data_hash:=FileAccess.get_sha256(args[1])
	var state:={"mode":"fixed_growth_pilot" if pilot else "fixed_growth_16","data_sha256":data_hash,"expected_rows":1 if pilot else 16,"rows":0,"wins":0,"defeats":0,"censored":0,"invalid":0,"status":"RUNNING","seed":1234,"policy":"none","balance_acceptance":false}
	var raw:=FileAccess.open(output.path_join("raw.ndjson"),FileAccess.WRITE)
	if raw==null:
		_reject("fixed growth raw unavailable")
		return
	_write_state(output,state)
	for stage:int in range(1,2 if pilot else 17):
		var row:=_case(result.database,stage,1234,"none")
		row.data_sha256=data_hash
		raw.store_line(JSON.stringify(row))
		raw.flush()
		state.rows+=1
		state.invalid+=int(not row.valid)
		state.wins+=int(row.valid and row.status=="settled")
		state.defeats+=int(row.valid and row.status=="defeat")
		state.censored+=int(row.status=="censored")
		_write_state(output,state)
		print("V3_FIXED_GROWTH stage=",stage," status=",row.status," valid=",row.valid," rows=",state.rows)
	raw.close()
	state.status="MEASURED" if state.rows==state.expected_rows and state.invalid==0 else "FAILED"
	_write_state(output,state)
	print("V3_FIXED_GROWTH_SUMMARY ",JSON.stringify(state))
	if state.status!="MEASURED":
		_reject("fixed growth invalid/incomplete")
		return
	print("ARKANOID_V3_FIXED_GROWTH_PILOT_MEASURED" if pilot else "ARKANOID_V3_FIXED_GROWTH_16_MEASURED")
	quit(0)
