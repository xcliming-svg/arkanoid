extends SceneTree
## Entry-only isolation: actual schedule, director, grid and movement.
## A downstream sink removes a unit only after its full bounds clear y=0.
## This is not a combat victory, nor a mathematical upper bound (auras and
## reform opportunities can differ when downstream units are removed).
const Catalog = preload("res://scripts/legion/legion_catalog.gd")
const Enemies = preload("res://scripts/legion/enemy_field.gd")
const Unit = preload("res://scripts/legion/enemy_state.gd")
const Runtime = preload("res://scripts/legion/battle_runtime.gd")
var options: Dictionary = {}

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts := arg.split("=",false,1)
		if parts.size()==2:
			options[parts[0]]=parts[1]
	_run.call_deferred()

func _fail(reason: String) -> void:
	printerr("LEGION_ENTRY_PROBE_FAIL ",reason)
	quit(1)

func _run() -> void:
	var catalog := Catalog.new()
	var stage_id := int(options.get("--stage",16))
	var seed_value := int(options.get("--seed",501))
	var policy := String(options.get("--admission","strict-row"))
	var formation_policy := String(options.get("--formation","legacy"))
	if not formation_policy in ["legacy","z-two-front","hz-columns"] or (formation_policy=="hz-columns" and stage_id!=16):
		_fail("formation policy")
		return
	if not catalog.load_data() or not catalog.stages.has(stage_id) or not policy in ["strict-row","available-row","staged-row","lane-row","z-stream"] or (policy in ["lane-row","z-stream"] and stage_id!=16) or (policy=="z-stream" and formation_policy!="hz-columns"):
		_fail("catalog or arguments")
		return
	var stage := catalog.stage(stage_id)
	var tail_interval := int(options.get("--tail-interval","0"))
	if tail_interval != 0 and (stage_id != 16 or tail_interval != 14 or formation_policy != "z-two-front" or policy != "strict-row"):
		_fail("tail interval candidate requires S16, Z two-front and strict row")
		return
	var last_only := String(options.get("--last-packet","0"))=="1"
	var drain_profile := String(options.get("--drain-profile","0"))=="1"
	var segment_only:=int(options.get("--segment","0"))
	if segment_only!=0 and (stage_id!=16 or not segment_only in [3,5] or last_only or drain_profile or tail_interval!=0):
		_fail("segment fixture requires approved S16 H or Z window")
		return
	if drain_profile and not last_only and (stage_id!=16 or tail_interval!=0 or formation_policy!="z-two-front" or policy!="strict-row"):
		_fail("full drain fixture requires approved S16 timing, Z two-front and strict row")
		return
	var swarm := Enemies.new()
	swarm.configure(catalog,BattlefieldDefinition.load_definition(stage.season),stage_id,seed_value)
	var d := swarm.director
	d.lane_rows = policy in ["lane-row","z-stream"]
	d.z_stream_rows = policy=="z-stream"
	d.admit_free_slots = policy=="available-row"
	d.staging_depth = float(swarm.field.wall_top) if policy=="staged-row" else 0.0
	d.z_two_front = formation_policy in ["z-two-front","hz-columns"]
	d.hz_columns = formation_policy=="hz-columns"
	# Independent schedule candidate: preserve the 12 existing Z events,
	# all keys and troop quantities. Only the fixture changes event times.
	# The approved catalog, gameplay schedule and 900-second deadline stay intact.
	if tail_interval > 0:
		var tail: Dictionary = stage.segments[4]
		var events: Array[Dictionary] = d.schedule.get("_events")
		var changed := 0
		var previous := -1
		for event: Dictionary in events:
			if int(event.segment)==4:
				if int(event.repeat_index)!=changed or int(event.at)!=int(tail.start)+changed*int(tail.interval):
					_fail("unexpected approved tail event")
					return
				event.at = int(tail.start)+changed*tail_interval
				changed += 1
			if int(event.at)<=previous or int(event.at)>=int(stage.duration):
				_fail("tail candidate chronology")
				return
			previous=int(event.at)
		if changed!=12 or previous!=int(tail.start)+(int(tail.repeat)-1)*tail_interval or events.size()!=82:
			_fail("tail candidate event count/deadline")
			return
	d.diagnostic_enabled = true
	var cleared := 0
	var cleared_enhanced := 0
	var start := Time.get_ticks_usec()
	var history: Array[Dictionary] = []
	var next_segment := 0
	var total_ticks := int(stage.duration)*Runtime.HZ
	var all_admitted_tick := -1
	var all_entered_tick := -1
	var all_cleared_tick := -1
	var start_tick := 0
	var expected := int(stage.expected_count)
	var expected_enhanced := int(stage.expected_enhanced)
	if segment_only>0:
		# Isolated approved segment: no prior backlog, no moved event times.
		next_segment=segment_only-1
		var window: Dictionary=stage.segments[next_segment]
		start_tick=int(window.start)*Runtime.HZ
		total_ticks=int(window.end)*Runtime.HZ
		d.schedule.drain_until(float(start_tick)/Runtime.HZ-Runtime.DT)
		expected=int(window.expected_count)
		expected_enhanced=0
		for troop: Dictionary in window.troops:
			if troop.enhanced:
				expected_enhanced+=int(troop.count)*(1 if troop.once else int(window.repeat))
	elif last_only:
		# Deliberately discard prior requests in this isolated fixture only.
		# The last packet retains original quantities and movement, with
		# candidate time/geometry only when explicitly selected.
		next_segment = stage.segments.size()-1
		var last: Dictionary = stage.segments[next_segment]
		var interval := tail_interval if tail_interval > 0 else int(last.interval)
		start_tick = (int(last.start)+(int(last.repeat)-1)*interval)*Runtime.HZ
		d.schedule.drain_until(float(start_tick)/Runtime.HZ-Runtime.DT)
		expected = 0
		expected_enhanced = 0
		for troop: Dictionary in last.troops:
			if not troop.once or int(last.repeat)==1:
				expected += int(troop.count)
				if troop.enhanced:
					expected_enhanced += int(troop.count)
	var deadline: Dictionary = {}
	# This counterfactual continuation is confined to the entrance fixture.
	# No actual combat, victory, or production stage is allowed beyond D.
	var probe_end := total_ticks+180*Runtime.HZ if drain_profile else total_ticks
	for tick: int in range(start_tick,probe_end):
		var now := float(tick)/Runtime.HZ
		swarm.step(now,Runtime.DT)
		if not swarm.outgoing.is_empty() or not swarm.melee_damage.is_empty():
			_fail("attack in isolated entrance")
			return
		var leaving: Array[int] = []
		for unit: Unit in swarm.units.values():
			if unit.bounds().position.y>=0.0:
				leaving.append(unit.uid)
				cleared += 1
				if unit.enhanced:
					cleared_enhanced += 1
		for id: int in leaving:
			# Departure means crossing the entrance, not death; no group
			# loss/reform or fake kill event, no new capacity/quantity rule.
			swarm.grid.erase(id)
			swarm.units.erase(id)
		if d.admitted==expected and all_admitted_tick<0:
			all_admitted_tick=tick+1-start_tick
		if swarm.entered==expected and all_entered_tick<0:
			all_entered_tick=tick+1-start_tick
		if cleared==expected and all_cleared_tick<0:
			all_cleared_tick=tick+1-start_tick
		if tick+1==total_ticks:
			deadline={"admitted":d.admitted,"entered":swarm.entered,"cleared":cleared,"enhanced_admitted":d.admitted_enhanced,"enhanced_entered":swarm.enhanced_entered,"enhanced_cleared":cleared_enhanced}
		if (tick+1)%600==0 or tick+1==total_ticks or (drain_profile and cleared==expected):
			var valid := d.requested==d.admitted+d.remaining() and d.admitted==cleared+swarm.units.size() and cleared<=swarm.entered and swarm.entered<=d.admitted and cleared_enhanced<=swarm.enhanced_entered and swarm.enhanced_entered<=d.admitted_enhanced and swarm.units.size()<=d.cap
			for unit: Unit in swarm.units.values():
				valid=valid and swarm.grid.vacant(unit.bounds(),unit.uid)
			if not valid:
				_fail("entry accounting or overlap at tick "+str(tick+1))
				return
		if next_segment<stage.segments.size() and tick+1==int(stage.segments[next_segment].end)*Runtime.HZ:
			var row := {"segment":next_segment+1,"tick":tick+1,"requested":d.requested,"admitted":d.admitted,"cleared":cleared,"entered":swarm.entered,"enhanced_entered":swarm.enhanced_entered,"pending":d.remaining(),"enhanced_requested":d.requested_enhanced,"enhanced_admitted":d.admitted_enhanced,"enhanced_cleared":cleared_enhanced}
			history.append(row)
			print("LEGION_ENTRY_WINDOW ",JSON.stringify(row))
			next_segment+=1
		if drain_profile and tick+1>=total_ticks:
			if d.requested!=expected or d.requested_enhanced!=expected_enhanced:
				_fail("unexpected request after deadline")
				return
			if all_cleared_tick>=0:
				break
	d.finish()
	if drain_profile:
		if d.requested!=expected or d.requested_enhanced!=expected_enhanced or d.admitted+d.expired!=expected or d.admitted_enhanced+d.expired_enhanced!=expected_enhanced or deadline.is_empty():
			_fail("drain profile accounting")
			return
		print("LEGION_ENTRY_DRAIN ",JSON.stringify({"stage":stage_id,"seed":seed_value,"admission":policy,"formation_policy":formation_policy,"tail_interval":tail_interval,"last_only":last_only,"requested":expected,"enhanced_requested":expected_enhanced,"deadline_ticks":total_ticks-start_tick,"deadline":deadline,"all_admitted_ticks":all_admitted_tick,"all_entered_ticks":all_entered_tick,"all_cleared_ticks":all_cleared_tick,"drained":all_cleared_tick>=0,"final_entered":swarm.entered,"final_cleared":cleared,"final_enhanced_entered":swarm.enhanced_entered,"final_enhanced_cleared":cleared_enhanced,"peak_in_world":swarm.peak_in_world,"after_deadline_entered_ticks":maxi(0,all_entered_tick-(total_ticks-start_tick)) if all_entered_tick>=0 else -1,"after_deadline_cleared_ticks":maxi(0,all_cleared_tick-(total_ticks-start_tick)) if all_cleared_tick>=0 else -1}))
		print("ARKANOID_LEGION_ENTRY_DRAIN_OK")
		quit(0)
		return
	if d.requested!=expected or d.requested_enhanced!=expected_enhanced or d.requested!=d.admitted+d.expired or d.requested_enhanced!=d.admitted_enhanced+d.expired_enhanced:
		_fail("final schedule accounting")
		return
	print("LEGION_ENTRY_PROBE ",JSON.stringify({"stage":stage_id,"seed":seed_value,"admission":policy,"formation_policy":formation_policy,"tail_interval":tail_interval,"last_only":last_only,"segment_only":segment_only,"start_tick":start_tick,"ticks":total_ticks-start_tick,"requested":d.requested,"admitted":d.admitted,"expired":d.expired,"cleared":cleared,"entered":swarm.entered,"enhanced_entered":swarm.enhanced_entered,"not_entered":d.requested-swarm.entered,"enhanced_not_entered":d.requested_enhanced-swarm.enhanced_entered,"staging_depth":d.staging_depth,"enhanced_requested":d.requested_enhanced,"enhanced_admitted":d.admitted_enhanced,"enhanced_expired":d.expired_enhanced,"enhanced_cleared":cleared_enhanced,"peak_pending":d.peak_pending,"peak_in_world":swarm.peak_in_world,"longest_wait":d.longest_wait,"counts":d.diagnostic_counts,"history":history,"compute_ms":float(Time.get_ticks_usec()-start)/1000.0}))
	print("ARKANOID_LEGION_ENTRY_PROBE_OK")
	quit(0)
