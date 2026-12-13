extends SceneTree
## One reproducible case per process; the PowerShell orchestrator stores and resumes cases.
const Catalog = preload("res://scripts/legion/legion_catalog.gd")
const Runtime = preload("res://scripts/legion/battle_runtime.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const Unit = preload("res://scripts/legion/enemy_state.gd")
const Checkpoint = preload("res://tests/legion_checkpoint.gd")
const SkillAim = preload("res://tests/legion_skill_aim.gd")
const RANKS := [6,12,24,38,61,77,93,122]
const ACTIVES := [2,5,8,11,13,15,15,18]
const SLOTS := [2,3,4,5,5,6,6,6]
var options: Dictionary = {}
var rng := RandomNumberGenerator.new()

func _initialize() -> void:
	for arg: String in OS.get_cmdline_user_args():
		var parts := arg.split("=", false, 1)
		if parts.size() == 2:
			options[parts[0]] = parts[1]
	_run.call_deferred()

func fail(reason: String) -> void:
	printerr("LEGION_CAMPAIGN_FAIL ",reason)
	quit(1)

func _build_tier(model: Model, tier: int) -> bool:
	var file := FileAccess.open("res://tests/legion_tiers.json",FileAccess.READ)
	if file == null:
		return false
	var raw: Variant = JSON.parse_string(file.get_as_text())
	if not raw is Dictionary or raw.size() != 36:
		return false
	model.activate("skill_tree")
	model.credit_coins(100000)
	var desired: Dictionary = {}
	for id: String in raw:
		var count := int(raw[id][tier])
		if model.definition(id).is_empty() or count < 0 or count > int(model.definition(id).max):
			return false
		desired[id] = count
	var bought := 0
	while bought < RANKS[tier]:
		var progress := false
		for id: String in desired:
			if model.rank(id) < int(desired[id]) and model.purchase_reason(id).is_empty():
				if not model.buy_rank(id,int(model.snapshot().revision)).ok:
					return false
				bought += 1
				progress = true
		if not progress:
			return false
	for id: String in desired:
		if model.rank(id) != int(desired[id]):
			return false
	return bought == RANKS[tier] and model.active_count() == ACTIVES[tier] and model.capacity() == SLOTS[tier]

func _priority(stage: int, policy: String) -> Array[String]:
	# Test-only alternative third slot for T1; not a forced product loadout.
	var third := String(options.get("--t1-slot","knock"))
	if stage in [3,4] and policy in ["P0","P1"] and third in ["fire","frag"]:
		return ["crit","size",third,"knock","frag","fire","shield","ice","bomb"]
	if policy == "P2":
		return ["crit","size","knock","shield","ice","fire","frag","bomb","pierce","split","frost","chainbomb","field","icicle"]
	if policy == "P3" and stage >= 13:
		return ["frontstop","blockade","shield","bomb","field","split","chainbomb","frost","icicle","pierce"]
	if policy == "P1" and stage >= 9:
		return ["split","pierce","bomb","frost","icicle","shield","field","chainbomb","fire","frag","crit"]
	if stage <= 4:
		return ["crit","size","knock","frag","fire","shield","ice","bomb"]
	if stage <= 8:
		return ["bomb","fire","ice","frag","size","crit","knock","shield","split","pierce"]
	if stage <= 12:
		return ["bomb","chainbomb","field","split","pierce","frost","fire","shield","frag","crit"]
	return ["chainbomb","field","bomb","split","icicle","shield","pierce","frost","fire","crit"]

const ATTACK_IDS: Array[String]=["crit","size","knock","frag","fire","split","bomb","pierce","ice","frost","firefrag","field","chainbomb","icicle"]

static func _skill_element(id: String) -> String:
	if id in ["fire","firefrag","field"]:
		return "fire"
	if id in ["ice","frost","icicle"]:
		return "ice"
	return "physical"

func _equip(model: Model, stage: int, policy: String, element: String) -> bool:
	var count := 0
	var priority := _priority(stage,policy)
	var override := String(options.get("--loadout",""))
	if element!="mixed":
		if not override.is_empty():
			return false
		for id: String in ATTACK_IDS:
			if not id in priority:
				priority.append(id)
		for id: String in priority:
			if count==model.capacity():
				break
			if id in ATTACK_IDS and _skill_element(id)==element and model.rank(id)>0 and model.eligible(id):
				if not model.equip_first(id,int(model.snapshot().revision)).ok:
					return false
				count+=1
		# Element-only builds may legitimately leave unavailable slots empty.
		return count>0
	if not override.is_empty():
		priority.assign(override.split(",",false))
		if priority.size() != model.capacity():
			return false
		var seen := {}
		for id: String in priority:
			if seen.has(id) or model.rank(id) <= 0 or not model.eligible(id):
				return false
			seen[id] = true
	for id: String in priority:
		if count == model.capacity():
			break
		if model.rank(id) > 0:
			if not model.equip_first(id,int(model.snapshot().revision)).ok:
				return false
			count += 1
	return count == model.capacity()

func _aim(runtime: Runtime, policy: String) -> Vector2:
	if policy == "P2":
		return Vector2(rng.randf_range(0.0,float(runtime.field.world_size.x)),rng.randf_range(0.0,float(runtime.field.enemy_stop_y())))
	var best := -INF
	var result := Vector2(float(runtime.field.world_size.x) * 0.5,float(runtime.field.wall_top) * 0.25)
	for unit: Unit in runtime.enemies.units.values():
		if unit.position.y < 0.0:
			continue
		var score := unit.position.y / float(runtime.field.wall_top)
		if unit.data.action.attack_kind == "support":
			score += 2.0
		elif unit.data.action.attack_kind == "ranged":
			score += 1.0
		if unit.enhanced:
			score += 0.25
		# Stable entity order breaks ties; no hidden changes to combat rules.
		if score > best:
			best = score
			result = unit.position
	return result

# Test-only alternate aim policy. The production runtime receives the same set_aim
# and cast commands as before. All weights are trial parameters, not game values.
const Sweep = preload("res://scripts/legion/collision_math.gd")
var prior_positions: Dictionary = {}
var sample_time: float = -1.0

func _lead_aim(runtime: Runtime, threat_only: bool = false) -> Vector2:
	var origin := runtime._origin(5.0, "main")
	var speed := runtime.model.value("speed")
	var now := runtime.elapsed()
	var dt := maxf(Runtime.DT, now - sample_time)
	var positions: Dictionary = {}
	var velocities: Dictionary = {}
	var scores: Dictionary = {}
	var bins: Dictionary = {}
	for unit: Unit in runtime.enemies.units.values():
		positions[unit.uid] = unit.position
		if unit.position.y < 0.0:
			continue
		var previous: Vector2 = prior_positions.get(unit.uid, unit.position)
		var velocity := (unit.position - previous) / dt
		velocities[unit.uid] = velocity
		var limit := runtime.enemies.max_y(unit)
		var pressure := 1.0 / (1.0 + maxf(0.0, limit - unit.position.y) / 64.0)
		var durability := maxf(1.0, unit.hp + unit.shield + unit.barrier)
		var threat := unit.attack_damage / maxf(0.1, unit.attack_period)
		if unit.attack_kind == "support":
			threat = maxf(threat, 1.0) * 1.5
		elif unit.attack_kind == "ranged":
			threat *= 1.3
		# Independent diagnostic arm: remove only the preference for low-HP
		# targets. Actual speed, damage, inputs and spawn rules stay identical.
		var score := (0.3 + threat) * (0.35 + 2.5 * pressure) / (1.0 if threat_only else sqrt(durability))
		scores[unit.uid] = score
		var point := unit.position
		for i: int in range(2):
			var flight := origin.distance_to(point) / speed
			point = unit.position + velocity * flight
			point.x = clampf(point.x, unit.half_extent, float(runtime.field.world_size.x) - unit.half_extent)
			point.y = clampf(point.y, 0.0, limit)
		var direction := point - origin
		direction.y = minf(direction.y, -32.0)
		var sector := clampi(floori((atan2(direction.x, -direction.y) + PI * 0.5) * 12.0 / PI), 0, 11)
		var priority := score / (1.0 + origin.distance_to(point) / speed)
		if not bins.has(sector) or priority > float(bins[sector].priority):
			bins[sector] = {"point": point, "priority": priority, "uid": unit.uid}
	prior_positions = positions
	sample_time = now
	var best := -INF
	var aim := Vector2(float(runtime.field.world_size.x) * 0.5, float(runtime.field.wall_top) * 0.25)
	# Rank actual first-hit candidates, not inaccessible rear targets. The
	# prediction is a heuristic and never changes the physical collision system.
	for sector: int in range(12):
		if not bins.has(sector):
			continue
		var point: Vector2 = bins[sector].point
		var direction := point - origin
		direction.y = minf(direction.y, -32.0)
		var movement := direction.normalized() * (direction.length() + 96.0)
		var search := Rect2(origin.min(origin + movement), movement.abs()).grow(128.0)
		var hit_time := INF
		var hit_uid := -1
		for id: int in runtime.enemies.grid.query(search):
			if not scores.has(id):
				continue
			var unit: Unit = runtime.enemies.units[id]
			var travel := origin.distance_to(unit.position) / speed
			var predicted: Vector2 = unit.position + Vector2(velocities[id]) * travel
			predicted.x = clampf(predicted.x, unit.half_extent, float(runtime.field.world_size.x) - unit.half_extent)
			predicted.y = clampf(predicted.y, 0.0, runtime.enemies.max_y(unit))
			var hit := Sweep.sweep(origin, movement, unit.bounds_at(predicted), 5.0)
			if float(hit.t) < hit_time:
				hit_time = float(hit.t)
				hit_uid = id
		var value := float(bins[sector].priority) * 0.15
		if hit_uid >= 0:
			value = float(scores[hit_uid]) / (1.0 + movement.length() * hit_time / speed)
		if value > best:
			best = value
			aim = point
	return aim

func _run() -> void:
	var stage_id := int(options.get("--stage",1))
	var seed_value := int(options.get("--seed",501))
	var policy := String(options.get("--policy","P0"))
	var aim_policy := String(options.get("--aim","legacy"))
	var bottom_policy := String(options.get("--bottom",Runtime.DEFAULT_LOWER_POLICY))
	var rebound_limit := int(options.get("--rebound-limit",1))
	var completion_policy := String(options.get("--completion",Runtime.COMPLETION_FIXED))
	var admission := String(options.get("--admission","strict-row"))
	var formation_policy := String(options.get("--formation","legacy"))
	var upgrade_policy := String(options.get("--upgrades","none"))
	var element_policy := String(options.get("--element","mixed"))
	if not upgrade_policy in ["none","max"] or not element_policy in ["mixed","physical","fire","ice"]:
		fail("upgrade or element policy")
		return
	if not formation_policy in ["legacy","z-two-front","hz-columns"] or (formation_policy!="legacy" and stage_id!=16):
		fail("formation policy")
		return
	if not admission in ["strict-row","available-row","staged-row","lane-row","z-stream"] or (admission in ["lane-row","z-stream"] and stage_id!=16) or (admission=="z-stream" and formation_policy!="hz-columns") or not aim_policy in ["legacy","lead","lead-threat","skill-aware"] or not bottom_policy in [Runtime.LOWER_EXIT,Runtime.LOWER_SINGLE_REBOUND,Runtime.LOWER_LIMITED_REBOUND,Runtime.LOWER_LIFETIME_REBOUND,Runtime.LOWER_CONTACT_REBOUND]:
		fail("trial policy")
		return
	var source := Catalog.new()
	if not source.load_data() or not source.stages.has(stage_id) or not policy in ["P0","P1","P2","P3"]:
		fail("arguments/catalog")
		return
	var stage := source.stage(stage_id)
	var tier := int(options.get("--tier",stage.tier))
	if tier < 0 or tier > 7:
		fail("tier")
		return
	rng.seed = seed_value
	var model := Model.new()
	if not _build_tier(model,tier) or not _equip(model,stage_id,policy,element_policy):
		fail("tier or loadout")
		return
	var runtime := Runtime.new()
	if not runtime.configure(source,BattlefieldDefinition.load_definition(stage.season),stage_id,model,seed_value,bottom_policy,rebound_limit,completion_policy):
		fail("runtime configure")
		return
	var diagnostic := String(options.get("--diagnostic", "0")) == "1"
	runtime.enemies.director.diagnostic_enabled = diagnostic
	runtime.enemies.director.z_two_front = formation_policy in ["z-two-front","hz-columns"]
	runtime.enemies.director.hz_columns = formation_policy=="hz-columns"
	runtime.enemies.director.lane_rows = admission in ["lane-row","z-stream"]
	runtime.enemies.director.z_stream_rows = admission=="z-stream"
	runtime.enemies.director.admit_free_slots = admission == "available-row"
	runtime.enemies.director.staging_depth = float(runtime.field.wall_top) if admission == "staged-row" else 0.0
	runtime.start()
	model.activate("battle")
	# Separate test fixture policy: only real V5 purchases, paid from the
	# fixture's existing coins. Never inject upgrades or change product economy.
	var upgrade_levels: Dictionary={}
	var upgrade_spend:=0
	if upgrade_policy=="max":
		var before_coins:=int(model.snapshot().coins)
		var slots: Array=model.snapshot().slots
		for slot: int in range(model.capacity()):
			var id:=String(slots[slot])
			if id.is_empty():
				continue
			var maximum:=int(model.definition(id).extra)
			for n: int in range(maximum):
				if not model.buy_upgrade(slot,id,int(model.snapshot().revision)).ok:
					fail("upgrade purchase "+id)
					return
			if maximum>0:
				upgrade_levels[id]=int(model.snapshot().bonus.get(id,0))
				if upgrade_levels[id]!=maximum:
					fail("upgrade accounting "+id)
					return
		upgrade_spend=before_coins-int(model.snapshot().coins)
	if diagnostic:
		print("LEGION_TRACE_CONFIG ", JSON.stringify({"stage":stage_id,"seed":seed_value,"policy":policy,"tier":tier,"aim":aim_policy,"bottom":bottom_policy,"admission":admission,"slots":model.snapshot().slots}))
	var start_time := Time.get_ticks_usec()
	var hp_min := float(model.snapshot().hp)
	var history: Array[Dictionary] = []
	var next_segment := 0
	var peak_balls := 0
	var peak_shots := 0
	var ready_at: Dictionary = {}
	var last_hp := hp_min
	var hp_loss := 0.0
	var hp_recovery := 0.0
	var window_start := 0
	var trace_history: Array[String] = []
	var prior_compute_ms := 0.0
	var checkpoint := String(options.get("--checkpoint",""))
	var slice_ms := int(options.get("--slice-ms","0"))
	var slice_ticks := int(options.get("--slice-ticks","0"))
	var identity := {"signature":String(options.get("--signature","")),"stage":stage_id,"seed":seed_value,"tier":tier,"policy":policy,"aim":aim_policy,"bottom":bottom_policy,"limit":rebound_limit,"completion":completion_policy,"admission":admission,"formation":formation_policy,"upgrades":upgrade_policy,"element":element_policy,"loadout":String(options.get("--loadout","")),"diagnostic":diagnostic,"t1_slot":String(options.get("--t1-slot","knock")),"engine":Engine.get_version_info().string}
	if not checkpoint.is_empty():
		if not checkpoint.begins_with("res://build/legion/") or checkpoint.contains("..") or not checkpoint.ends_with(".checkpoint") or String(identity.signature).length() != 64:
			fail("checkpoint path or signature")
			return
		if FileAccess.file_exists(checkpoint):
			var saved := Checkpoint.load_into(checkpoint,identity,runtime)
			if saved.is_empty():
				fail("checkpoint invalid or mismatched")
				return
			rng.state = saved.rng_state
			prior_positions = saved.prior_positions
			sample_time = saved.sample_time
			hp_min = saved.hp_min
			history.assign(saved.history)
			next_segment = saved.next_segment
			peak_balls = saved.peak_balls
			peak_shots = saved.peak_shots
			ready_at = saved.ready_at
			last_hp = saved.last_hp
			hp_loss = saved.hp_loss
			hp_recovery = saved.hp_recovery
			window_start = saved.window_start
			trace_history.assign(saved.trace_history)
			prior_compute_ms = saved.compute_ms
			print("LEGION_CHECKPOINT_RESUMED ",runtime.ticks)
			for line: String in trace_history:
				print("LEGION_TRACE ",line)
	var slice_start_tick := runtime.ticks
	while not runtime.ended:
		var time := runtime.elapsed()
		if runtime.ticks % 15 == 0:
			var base_point := _aim(runtime,"P0" if policy == "P2" else policy)
			if aim_policy in ["lead","lead-threat"]:
				base_point = _lead_aim(runtime,aim_policy=="lead-threat")
			elif aim_policy=="skill-aware":
				base_point = SkillAim.choose(runtime,{"id":"","source":"main","diameter":10.0,"damage":model.value("attack"),"speed":model.value("speed"),"pierce":0,"effect":{}},base_point)
			runtime.set_aim(base_point)
			var basic_aim := runtime.aim
			var snap := model.snapshot()
			for slot: int in range(int(snap.capacity)):
				var id: String = snap.slots[slot]
				if id.is_empty() or time < float(ready_at.get(id,0.0)) or not model.cast_reason(slot).is_empty():
					continue
				if policy == "P2":
					runtime.set_aim(_aim(runtime,policy))
				elif aim_policy=="skill-aware":
					var request := model.skill_request(id)
					if request.get("kind")=="ball":
						runtime.set_aim(SkillAim.choose(runtime,request,basic_aim))
					else:
						runtime.set_aim(basic_aim)
				# The model now records actual cast outcomes for both UI and
				# automated callers. Do not count the same attempt twice.
				var cast := model.cast(slot,id,int(model.snapshot().revision))
				if cast.ok:
					var cd := float(model.snapshot().cooldowns.get(id,0.0))
					ready_at[id] = time + cd * (1.25 if policy == "P2" else 1.0)
			# Random active aim must not leak into subsequent automatic basic shots.
			runtime.set_aim(basic_aim)
		runtime.step()
		var hp := float(model.snapshot().hp)
		hp_min = minf(hp_min,hp)
		hp_loss += maxf(0.0,last_hp - hp)
		hp_recovery += maxf(0.0,hp - last_hp)
		last_hp = hp
		peak_balls = maxi(peak_balls,runtime.balls.size())
		peak_shots = maxi(peak_shots,runtime.shots.size())
		if diagnostic and (runtime.ticks - window_start >= 600 or runtime.ended):
			var trace := runtime.enemies.director
			var population := runtime.diagnostic_final_population if runtime.ended else runtime.diagnostic_population()
			var trace_line := JSON.stringify({"from_tick":window_start,"to_tick":runtime.ticks,"ended":runtime.ended,"hp":hp,"requested":trace.requested,"admitted":trace.admitted,"pending":trace.requested-trace.admitted,"entered":runtime.enemies.entered,"enhanced_entered":runtime.enemies.enhanced_entered,"kills":runtime.enemies.kills,"population":population,"counts":trace.diagnostic_counts})
			trace_history.append(trace_line)
			print("LEGION_TRACE ",trace_line)
			trace.diagnostic_counts.clear()
			window_start = runtime.ticks
		if next_segment < stage.segments.size() and runtime.elapsed() >= float(stage.segments[next_segment].end):
			history.append({"segment":next_segment + 1,"hp":hp,"requested":runtime.enemies.director.requested,"admitted":runtime.enemies.director.admitted,"kills":runtime.enemies.kills})
			next_segment += 1
		# Stop at a completed tick only; do not skip ticks or finish a partial case.
		if not runtime.ended and not checkpoint.is_empty() and ((slice_ms > 0 and (Time.get_ticks_usec()-start_time)/1000.0 >= slice_ms) or (slice_ticks > 0 and runtime.ticks-slice_start_tick >= slice_ticks)):
			var local := {"rng_state":rng.state,"prior_positions":prior_positions,"sample_time":sample_time,"hp_min":hp_min,"history":history,"next_segment":next_segment,"peak_balls":peak_balls,"peak_shots":peak_shots,"ready_at":ready_at,"last_hp":last_hp,"hp_loss":hp_loss,"hp_recovery":hp_recovery,"window_start":window_start,"trace_history":trace_history,"compute_ms":prior_compute_ms+(Time.get_ticks_usec()-start_time)/1000.0}
			if not Checkpoint.save(checkpoint,identity,runtime,local):
				fail("checkpoint write")
				return
			print("LEGION_CHECKPOINT_SAVED ",runtime.ticks)
			quit(3)
			return
	var director := runtime.enemies.director
	var result := {"stage":stage_id,"tier":tier,"policy":policy,"seed":seed_value,"engine":Engine.get_version_info().string,"won":runtime.won,"ticks":runtime.ticks,"requested":director.requested,"admitted":director.admitted,"expired":director.expired,"not_due":int(stage.expected_count)-director.requested,"enhanced_requested":director.requested_enhanced,"enhanced_admitted":director.admitted_enhanced,"enhanced_expired":director.expired_enhanced,"enhanced_kills":runtime.enemies.enhanced_kills,"kills":runtime.enemies.kills,"peak_active":runtime.enemies.peak_active,"peak_in_world":runtime.enemies.peak_in_world,"peak_pending":director.peak_pending,"longest_wait":director.longest_wait,"hp_min":hp_min,"hp_end":last_hp,"hp_loss_net":hp_loss,"hp_recovery_net":hp_recovery,"first_hit":runtime.first_hit_time,"first_melee":runtime.first_melee_time,"peak_balls":peak_balls,"peak_shots":peak_shots,"shots":runtime.shots_fired,"intercepted":runtime.interceptions,"damage_by_skill":runtime.damage_by_skill,"history":history,"compute_ms":prior_compute_ms+(Time.get_ticks_usec()-start_time)/1000.0}
	if director.requested != director.admitted + director.expired or director.requested_enhanced != director.admitted_enhanced + director.expired_enhanced or (runtime.won and director.requested != int(stage.expected_count)):
		fail("request accounting")
		return
	result["aim_policy"] = aim_policy
	result["admission_policy"] = admission
	result["entered"] = runtime.enemies.entered
	result["enhanced_entered"] = runtime.enemies.enhanced_entered
	result["not_entered"] = director.requested-runtime.enemies.entered
	result["enhanced_not_entered"] = director.requested_enhanced-runtime.enemies.enhanced_entered
	if result.entered>director.admitted or result.enhanced_entered>director.admitted_enhanced:
		fail("field entry accounting")
		return
	result["loadout"] = String(options.get("--loadout",""))
	result["completion_policy"] = completion_policy
	result["formation_policy"] = formation_policy
	result["upgrade_policy"] = upgrade_policy
	result["element_policy"] = element_policy
	result["upgrade_levels"] = upgrade_levels
	result["upgrade_coins_spent"] = upgrade_spend
	result["equipped_slots"] = model.snapshot().slots
	result["admitted_not_entered"] = director.admitted-runtime.enemies.entered
	result["enhanced_admitted_not_entered"] = director.admitted_enhanced-runtime.enemies.enhanced_entered
	result["entry_accounting"]=runtime.enemies.entry_accounting()
	result["bottom_policy"] = bottom_policy
	result["ordinary_rebound_limit"] = -1 if bottom_policy in [Runtime.LOWER_LIFETIME_REBOUND, Runtime.LOWER_CONTACT_REBOUND] else runtime.ordinary_rebound_limit
	result["t1_slot"] = String(options.get("--t1-slot","knock"))
	if diagnostic:
		var totals: Dictionary={}
		for line: String in trace_history:
			var window: Variant=JSON.parse_string(line)
			if window is Dictionary:
				for key: String in window.counts:
					totals[key]=float(totals.get(key,0.0))+float(window.counts[key])
		var events := director.event_report()
		# Keep full source-event identity separate from the compact
		# LEGION_CASE summary consumed by existing acceptance tools.
		print("LEGION_EVENT_REPORT ",JSON.stringify({"stage":stage_id,"seed":seed_value,"events":events}))
		print("LEGION_METRIC_TOTALS ",JSON.stringify({"stage":stage_id,"seed":seed_value,"metrics":totals}))
	print("LEGION_CASE ",JSON.stringify(result))
	print("ARKANOID_LEGION_CASE_OK")
	quit(0)
