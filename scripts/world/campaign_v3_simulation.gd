extends "res://scripts/world/legion_simulation.gd"
## V3 live enemy world. Reuses the production swept collision and wall sink
## contract, but all encounters, attacks, paths, effects and boss phases are
## resolved from the validated database rather than stage/monster switches.
const V3Unit = preload("res://scripts/world/campaign_v3_unit.gd")
const V3Rules = preload("res://scripts/world/campaign_v3_rules.gd")
const V3Phase = preload("res://scripts/world/campaign_v3_phase.gd")
const V3Timeline = preload("res://scripts/world/campaign_v3_timeline.gd")
const CompactArena = preload("res://scripts/world/compact_arena.gd")
var _compact_mode := false

var database: RefCounted
var stage_data: Dictionary
var arena: Dictionary
var boss_profile: Dictionary
var phase_machine := V3Phase.new()
var timeline := V3Timeline.new()
var _seed := 0
var _next_encounter := 1
var _squads: Dictionary = {}
var _guard_ids: Dictionary = {}
var _links: Dictionary = {}
var _special_pending: Array[Dictionary] = []
var _learned: Dictionary = {}
var _pending_trace: Array[Dictionary] = []
var _event_budget := 0
var _required_plan:Dictionary={}
var _required_lookahead:=0
var _fit_block_reason:=""
var _world_grid: Dictionary = {}
var _states: Array[Dictionary] = []
var _state_units: Array[V3Unit] = []
var _program_units: Array[V3Unit] = []
var enable_program_index:=true
var _snapshot_front:=INF
var _snapshot_wall:=INF
var _by_id: Dictionary = {}
var _context: Dictionary = {}
var _by_squad: Dictionary = {}
var _by_encounter: Dictionary = {}
var _by_role: Dictionary = {}
var _telegraphs: Dictionary = {}
var _melee_lane_by_id: Dictionary = {}
var _melee_lane_counts: Dictionary = {}
var _state_members_dirty := true
var _squad_dirty := true
var _player_changed := false
var enable_vertical_fast_path := true
var vertical_fast_ticks := 0
var _vertical_order: Array[Vector2] = []
var _vertical_used := false
var _campaign_combat: Dictionary = {}
var _movement: Dictionary = {}
var _wave: Dictionary = {}
var _normal_units: Dictionary = {}

func set_database(db: RefCounted) -> bool:
	if not ended or db == null:
		return false
	database = db
	return true

func start(stage: int, seed: int, wall_sink: Callable) -> bool:
	return start_campaign(stage,seed,wall_sink,{})

func start_campaign(stage: int, seed: int, wall_sink: Callable, stage_combat: Dictionary, compact_mode: bool = false) -> bool:
	if database == null or _stepping or not wall_sink.is_valid():
		return false
	var next: Dictionary = database.stage(stage)
	if next.is_empty():
		return false
	clear()
	stage_data = next
	_campaign_combat = stage_combat if stage<=4 else {}
	_movement = _campaign_combat.get("movement",{})
	_wave = _campaign_combat.get("normal_wave",{})
	arena = database.definition("arena_profiles", stage_data.arena_profile_id)
	boss_profile = database.definition("boss_profiles", stage_data.boss_profile_id)
	_compact_mode = compact_mode
	if _compact_mode:
		if not CompactArena.prepare(String(database.root().meta.content_revision)):
			return false
		arena = CompactArena.geometry(stage, arena)
		if arena.is_empty():
			return false
		boss_profile = boss_profile.duplicate(true)
		var limit := floori(float(arena.width_px * arena.stop_y_px) / 1024.0 * 0.45)
		boss_profile.reinforcement_limits.max_alive_cells = mini(int(boss_profile.reinforcement_limits.max_alive_cells), limit)
		boss_profile.reinforcement_limits.max_alive_units = mini(int(boss_profile.reinforcement_limits.max_alive_units), limit)
	var body: Dictionary = database.resolve_unit(stage, boss_profile.body.enemy_id, boss_profile.body.variant_id, "boss")
	profile = {"stage": stage, "season": floori(float(stage - 1) / 4.0) + 1,
		"field_width": arena.width_px, "wall_top": arena.wall_top_px, "stop_y": arena.stop_y_px,
		"blockade_y": arena.blockade_y_px, "duration": int(stage_data.normal_duration_s),
		"boss_at_tick": int(stage_data.normal_duration_s) * 60, "bullet_limit": stage_data.bullet_limit,
		"boss": {"id": int(body.enemy_id), "name": body.name, "hp": body.stats.hp, "size_px": body.stats.size_px},
		"coin_scale": roundi(stage_data.normal_coin_scale * 10000),
		"ref_attack": stage_data.reference.attack, "ref_castle_hp": stage_data.reference.castle_hp}
	profile["early_density"] = stage <= 4 and database.root().meta.content_revision == "v3_early_density_1"
	profile["movement_mode"] = _movement.get("mode","formation")
	profile["enhanced_debris"] = _campaign_combat.get("enhanced_debris",false)
	profile["learning_combat"] = not _campaign_combat.is_empty()
	# Normal-wave economy is scoped separately; restore original scale at boss entry.
	if _wave.has("coin_scale"):
		profile.coin_scale = roundi(float(_wave.coin_scale)*10000)
	_seed = seed
	_wall_sink = wall_sink
	_event_budget = int(database.root().rules.limits.max_events_per_tick)
	_required_lookahead=V3Rules.ticks(stage_data.density_budget.get("required_lookahead_s",0))
	_required_plan.clear()
	if _required_lookahead>0:
		for event:Dictionary in stage_data.normal_events:
			if event.overflow!="required_report":
				continue
			var options:Array=[event.encounter_id]
			for choice:Dictionary in event.get("alternatives",[])+event.get("weighted_choices",[]):
				if not choice.encounter_id in options:options.append(choice.encounter_id)
			var maximum:=0
			for id:String in options:
				var expanded:Dictionary=_expand_encounter(stage,id,"normal")
				if not expanded.error.is_empty():
					fault=expanded.error
					return false
				var cells:=0
				for p:Dictionary in expanded.placements:
					cells+=roundi(p.rect.get_area()/1024.0)
				maximum=maxi(maximum,cells)
			_required_plan[event.id]=maximum
	var normal_events: Array = stage_data.normal_events
	if not _wave.is_empty():
		normal_events = stage_data.normal_events.duplicate(true)
		for event: Dictionary in normal_events:
			if event.repeat_every_s!=null and event.overflow=="wait_then_expire" and event.learn_ids.is_empty():
				event.repeat_every_s *= float(_wave.get("repeat_interval_scale",1.0))
	timeline.start(normal_events, seed, _event_budget, stage, "normal")
	metrics = {"boss_cells":0,"transition_cells":0,"damage_by_source":{},"wall_damage":0.0,"requested":0,"entered":0,"requested_cells":0,"entered_cells":0,"expired":0,"expired_cells":0,"kills":0,"split_children":0,"expired_split_parents":0,"peak_cells":0,"alive_cells":0,"coverage":0.0,"front":0.0,"wall_damage_events":0,"intercepted":0,"boss_kills":0,"entry_delay_ticks":0,
		"removed_cells":0,"split_child_cells":0,"peak_pending":0,"max_entry_delay_ticks":0,"peak_coverage":0.0,"peak_front":0.0,
		"tstar_tick":floori(2.0*float(profile.duration)/3.0)*60,"tstar_coverage":-1.0,"tstar_front":-1.0,"tstar_alive_cells":-1,"tstar_requested_cells":-1,
		"window_coverage_sum":0.0,"window_samples":0,"first_wall_damage_event_tick":-1,"boss_entry_tick":-1,"boss_death_tick":-1,
		"terminal_alive_cells":-1,"terminal_coverage":-1.0,"terminal_front":-1,"unrequested":0,
		"melee_lane_waits":0,"peak_melee_lane_windups":0,"required_expired":0,"boss_reinforcements":0,"learned_ids":[],"learn_intro_admitted":{},"learn_intro_expired":[],"learn_action_seen":{},"events":0,"geometry_violations":0}
	now_tick = 0
	ended = false
	fault = ""
	outcome = ""
	_refresh_states()
	_reserve_due()
	return fault.is_empty()

func _release() -> void:
	super._release()
	timeline.clear()
	_squads.clear()
	_guard_ids.clear()
	_links.clear()
	_special_pending.clear()
	_world_grid.clear()
	_states.clear()
	_state_units.clear()
	_program_units.clear()
	_by_id.clear()
	_by_squad.clear()
	_by_encounter.clear()
	_by_role.clear()
	_telegraphs.clear()
	_melee_lane_by_id.clear()
	_melee_lane_counts.clear()
	_state_members_dirty = true
	_squad_dirty = true
	vertical_fast_ticks=0
	_vertical_order.clear()
	_vertical_used=false
	_normal_units.clear()

func _finish(reason: String) -> void:
	var remaining := timeline.remaining_finite() if boss_id==0 else 0
	var split_pending := 0
	for r in _special_pending:
		split_pending+=int(r.has("parent"))
	super._finish(reason)
	metrics.unrequested=remaining
	metrics.expired_split_parents+=split_pending

func clear() -> void:
	if _stepping:
		return
	super.clear()
	_learned.clear()
	_pending_trace.clear()
	_next_encounter = 1
	_compact_mode = false
	stage_data = {}
	arena = {}
	boss_profile = {}
	_context = {}
	_campaign_combat = {}
	_movement = {}
	_wave = {}

func _vunit(id: int) -> V3Unit:
	return _units.get(id) as V3Unit

func _refresh_states() -> void:
	var front := _front_limit()
	var wall := float(profile.get("wall_top",0))
	var force_geometry:=_state_members_dirty or front!=_snapshot_front or wall!=_snapshot_wall
	_snapshot_front=front
	_snapshot_wall=wall
	if _state_members_dirty:
		_states.clear()
		_state_units.clear()
		_program_units.clear()
		_by_id.clear()
		_by_squad.clear()
		_by_encounter.clear()
		_by_role.clear()
		for id: int in unit_ids():
			var u := _vunit(id)
			if u == null:
				continue
			var s := u.state(front,wall,now_tick)
			_states.append(s)
			_state_units.append(u)
			if u.program_potential:_program_units.append(u)
			_by_id[id] = s
			_index_state(_by_squad, s.squad_id, s)
			_index_state(_by_encounter, s.encounter_id, s)
			_index_state(_by_role, s.role, s)
		_state_members_dirty = false
	# Each refresh represents the same tick-stage snapshot contract as the
	# full rebuild: update mutable fields and retain only immutable identity
	# indices. No selectors or geometry checks are skipped.
	var guide:=_guide_exits_enabled()
	for i in _states.size():
		var s:=_states[i]
		_state_units[i].refresh_state(s,front,wall,now_tick,force_geometry)
		if guide and not s.at_front_limit:
			s.distance_to_castle=INF
			s.at_attack_range=false
	_context = {"phase_id": phase_machine.id() if boss_id != 0 else "", "guard_links": _links,
		"by_id":_by_id,"by_squad":_by_squad,"by_encounter":_by_encounter,"by_role":_by_role}

static func _index_state(index: Dictionary, key: String, state: Dictionary) -> void:
	if not index.has(key):
		index[key] = []
	index[key].append(state)

func _rebuild_grid() -> void:
	_world_grid.clear()
	for id: int in _units:
		var u := _vunit(id)
		_grid_put(_world_grid, u, _grid_rect(u.rect))

func _reserve_due() -> void:
	var elapsed := now_tick - int(profile.boss_at_tick) if boss_id else now_tick
	var s: Dictionary = _by_id.get(boss_id, {"id": 0, "position": Vector2.ZERO, "hp": 1.0, "max_hp": 1.0, "role": "", "squad_id": "", "encounter_id": ""})
	for event: Dictionary in timeline.issue(elapsed, s, _states, _context):
		_queue_encounter(event, "boss" if boss_id else "normal")
	if not timeline.fault.is_empty():
		_fail(timeline.fault)

func _expand_encounter(stage: int, id: String, phase: String) -> Dictionary:
	var original: Dictionary = database.expand_encounter(stage,id,phase)
	if not _compact_mode:
		return original
	return CompactArena.expand(stage,id,phase,original,arena,database.definition("encounters",id))

func _queue_encounter(event: Dictionary, combat_phase: String) -> void:
	var expansion: Dictionary = _expand_encounter(profile.stage, event.encounter_id, combat_phase)
	if not expansion.error.is_empty():
		_fail(expansion.error)
		return
	var key := "%s:%s:%d" % [event.event_id, event.occurrence, _next_encounter]
	_next_encounter += 1
	var encounter: Dictionary = database.definition("encounters", event.encounter_id)
	var instances := {}
	for instance: Dictionary in encounter.squad_instances:
		instances[instance.id] = instance
	var groups := {}
	for placement: Dictionary in expansion.placements:
		var p := placement.duplicate()
		var inst: Dictionary = instances[p.squad_id]
		var lane_data: Dictionary = arena.lanes[inst.lane_id]
		p.lane = Rect2(float(lane_data.x_cell) * 32, 0, float(lane_data.width_cells) * 32, float(arena.stop_y_px))
		p.encounter_key = key
		p.squad_key = key + ":" + p.squad_id
		p.squad_def = inst.squad_id
		p.side = -1 if p.rect.get_center().x < float(arena.width_px) * 0.5 else 1
		_prepare_normal_placement(p, key, groups.size()+placement.rect.position.x+placement.rect.position.y*arena.width_px)
		var group: String = p.admission_group
		if not groups.has(group):
			groups[group] = []
		groups[group].append(p)
	for group: String in groups:
		var placements: Array = groups[group]
		var cells := 0
		for p: Dictionary in placements:
			cells += roundi(p.rect.get_area() / 1024.0)
		metrics.requested += 1
		metrics.requested_cells += cells
		var request := event.duplicate()
		request.placements = placements
		request.nominal_cells = cells
		request.group = group
		request.scheduled_tick = int(event.due_tick) + (int(profile.boss_at_tick) if combat_phase == "boss" else 0)
		request.expires = int(event.expiry_tick) + (int(profile.boss_at_tick) if combat_phase == "boss" else 0)
		_enqueue_request(request)
	metrics.peak_pending = maxi(int(metrics.peak_pending), _queue.size())

## Required introductions and minibosses must not lose a pending slot to an
## earlier ordinary repeat. Replace only lower-priority, expirable requests;
## never evict an already reserved required event or bypass geometry/TTL.
func _enqueue_request(request:Dictionary)->void:
	var same:=0
	var weakest:=-1
	for i in range(_queue.size()-1,-1,-1):
		var pending:Dictionary=_queue[i]
		if pending.group!=request.group:
			continue
		if now_tick>int(pending.expires):
			_expire_request(pending,"ttl")
			_queue.remove_at(i)
			continue
	# All stale entries in the matching group are removed before counting.
	for i in _queue.size():
		var pending:Dictionary=_queue[i]
		if pending.group!=request.group:
			continue
		same+=1
		if pending.overflow!="wait_then_expire" or int(pending.priority)>=int(request.priority):
			continue
		if weakest<0 or int(pending.priority)<int(_queue[weakest].priority) or (int(pending.priority)==int(_queue[weakest].priority) and int(pending.scheduled_tick)>int(_queue[weakest].scheduled_tick)):
			weakest=i
	if same>=int(database.root().rules.limits.max_pending_per_admission_group):
		if weakest<0:
			_expire_request(request,"pending_cap")
			return
		_expire_request(_queue[weakest],"priority_preempted")
		_queue.remove_at(weakest)
	_queue.append(request)

func _expire_request(request: Dictionary, reason: String) -> void:
	metrics.expired += 1
	metrics.expired_cells += int(request.nominal_cells)
	if request.overflow == "required_report":
		metrics.required_expired += 1
	var trace:={"event": request.event_id, "encounter":request.encounter_id,"occurrence":request.occurrence,"group": request.group, "tick": now_tick, "reason": reason}
	if request.has("last_block"):trace.last_block=request.last_block
	for id:String in request.get("learn_ids",[]):
		if request.placements.any(func(p:Dictionary)->bool:return p.unit.enemy_id==id):
			metrics.learn_intro_expired.append({"id":id,"event":request.event_id,"group":request.group,"tick":now_tick,"reason":reason})
	_pending_trace.append(trace)

func _population() -> Vector2i:
	var count := 0
	var cells := 0
	for id: int in _units:
		var u := _vunit(id)
		if boss_id and (u.required_relative or (not boss_profile.reinforcement_limits.include_dedicated_guards and u.resolved.role in ["boss_body", "dedicated_guard"])):
			continue
		count += 1
		cells += roundi(u.rect.get_area() / 1024.0)
	return Vector2i(count, cells)

func query_enemy_ids(area: Rect2) -> Array:
	var cells := _grid_rect(area.grow(EPS))
	var found := {}
	for y in range(cells.position.y,cells.end.y):
		for x in range(cells.position.x,cells.end.x):
			for id in _world_grid.get(Vector2i(x,y),{}):
				if _units.has(id):
					found[id]=true
	var ids:=found.keys()
	ids.sort()
	return ids

func _free_mode() -> bool:
	return boss_id==0 and _movement.get("mode","formation") in ["swarm","independent"]

func _free_role(unit_data: Dictionary) -> bool:
	return _free_mode() and unit_data.role in ["regular","elite"]

## Cache private copies; never mutate the shared validated guide database.
func _normal_unit(unit_data: Dictionary) -> Dictionary:
	if _wave.is_empty() or boss_id!=0 or not unit_data.role in ["regular","elite"]:
		return unit_data
	var key: String = unit_data.enemy_id+":"+unit_data.variant_id
	if _normal_units.has(key):
		return _normal_units[key]
	var result := unit_data.duplicate(true)
	if unit_data.role=="regular" and unit_data.variant_id=="normal":
		var hp_by_enemy: Dictionary = _wave.get("hp_by_enemy",{})
		result.stats.hp = float(hp_by_enemy.get(unit_data.enemy_id,maxf(1.0,float(result.stats.hp)*float(_wave.get("hp_scale",1.0)))))
	result.stats.move_speed_px_s *= float(_wave.get("speed_scale",1.0))
	for attack_id: String in result.attack_records:
		result.attack_records[attack_id].period_s *= float(_wave.get("attack_period_scale",1.0))
	_normal_units[key] = result
	return result

func _prepare_normal_placement(p: Dictionary, key: String, salt: float) -> void:
	p.unit = _normal_unit(p.unit)
	if not _free_role(p.unit):
		return
	p.free_movement = true
	p.lane = Rect2(0,0,float(arena.width_px),float(arena.stop_y_px))
	# Deterministic free-coordinate offset per encounter/slot. Admission
	# still rejects coincident centres, but no longer waits for full AABBs.
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed,key,salt,p.unit.enemy_id])
	var r: Rect2 = p.rect
	var spread := minf(r.size.x*0.28,float(_movement.path_variance_px)*0.2)
	r.position += Vector2(rng.randf_range(-spread,spread),rng.randf_range(0,spread))
	r.position = r.position.clamp(Vector2.ZERO,Vector2(float(arena.width_px),float(arena.stop_y_px))-r.size)
	p.rect = r

func _soft_spawn_clear(p: Dictionary, other_rect: Rect2, other_free: bool, other_group: String) -> bool:
	if not bool(p.get("free_movement",false)) or not other_free:
		return not p.rect.intersects(other_rect)
	var same: bool = p.get("squad_key","")==other_group
	var overlap := float(_movement.overlap_ratio) if same or _movement.allow_group_overlap else 0.0
	var radius := (float(p.rect.size.x)+other_rect.size.x)*0.5
	return p.rect.get_center().distance_squared_to(other_rect.get_center()) >= pow(radius*(1.0-overlap),2)

func _placement_free(p: Dictionary) -> bool:
	if not p.get("free_movement",false):
		return _space_free(p.rect)
	var r: Rect2 = p.rect
	if not Rect2(0,0,float(arena.width_px),float(arena.stop_y_px)).encloses(r):
		return false
	if blockade_active() and r.end.y>float(arena.blockade_y_px):
		return false
	for id: int in query_enemy_ids(r.grow(EPS)):
		var other := _vunit(id)
		if not _soft_spawn_clear(p,other.rect,other.free_movement,other.squad_key):
			return false
	return true

func _space_free(r: Rect2) -> bool:
	if not Rect2(0, 0, float(arena.width_px), float(arena.stop_y_px)).encloses(r):
		return false
	if blockade_active() and r.end.y > float(arena.blockade_y_px):
		return false
	var cells := _grid_rect(r)
	for y in range(cells.position.y, cells.end.y):
		for x in range(cells.position.x, cells.end.x):
			for other: Runtime in _world_grid.get(Vector2i(x, y), {}).values():
				if r.intersects(other.rect):
					return false
	return true

func _fits(placements: Array, cells: int, special: bool = false, required_reserve:int=0) -> bool:
	_fit_block_reason=""
	var population := _population()
	if boss_id:
		var limits: Dictionary = boss_profile.reinforcement_limits
		if not special and (population.x + placements.size() > int(limits.max_alive_units) or population.y + cells > int(limits.max_alive_cells)):
			return false
	else:
		var cap := float(stage_data.density_budget.soft_cap_pct) * 0.01 * float(arena.width_px * arena.stop_y_px) / 1024.0
		if float(population.y + cells) > cap + 0.001:
			return false
		if required_reserve>0 and float(population.y+cells+required_reserve)>cap+.001:
			_fit_block_reason="required_capacity"
			return false
	var reserved: Array[Rect2] = []
	if boss_id and not special:
		for request in _special_pending:
			if request.source!=0 and request.expires<0:
				for required in _relative_placements(request):
					reserved.append(required.rect)
	var mb := 0
	for id: int in _units:
		if _vunit(id).resolved.role == "miniboss":
			mb += 1
	for i in placements.size():
		var p: Dictionary = placements[i]
		if p.unit.role == "miniboss":
			mb += 1
		if mb > 1 or not _placement_free(p):
			return false
		for r: Rect2 in reserved:
			if r.intersects(p.rect):
				return false
		for j in range(i):
			var other: Dictionary = placements[j]
			if not _soft_spawn_clear(p,other.rect,other.get("free_movement",false),other.get("squad_key","")):
				return false
	return true

func _spawn_batch(placements: Array, parent: int = 0) -> bool:
	var fresh: Array[V3Unit] = []
	for source: Dictionary in placements:
		var p := source.duplicate()
		if boss_id==0 and not _campaign_combat.is_empty():
			p.legacy_density = false
			if p.get("free_movement",false):
				p.movement_config = _movement
		var u := V3Unit.new()
		if not u.configure_v3(database, _next_id + fresh.size(), parent, profile.stage, p.unit, p, now_tick, _seed):
			_fail("V3 unit configuration failed")
			return false
		fresh.append(u)
	for i in fresh.size():
		var u := fresh[i]
		var p: Dictionary = placements[i]
		_units[u.instance_id] = u
		fx_event("spawn",{"position":u.center(),"radius":u.rect.size.x*0.4})
		_grid_put(_world_grid, u, _grid_rect(u.rect))
		if not u.squad_key.is_empty():
			if not _squads.has(u.squad_key):
				var squad: Dictionary = database.definition("squads", p.get("squad_def", ""))
				_squads[u.squad_key] = {"members": [], "initial": 0, "front": [], "broken": false, "reformed":false, "definition": squad}
			var group: Dictionary = _squads[u.squad_key]
			group.members.append(u.instance_id)
			group.initial += 1
			if p.get("role", "") in ["front", "frontline"]:
				group.front.append(u.instance_id)
		if u.resolved.role == "dedicated_guard":
			_guards.append(u.instance_id)
			_guard_ids[u.guard_key] = u.instance_id
		elif u.resolved.role == "boss_body":
			boss_id = u.instance_id
		if u.resolved.role in ["regular","elite","miniboss"] and not _learned.has(u.resolved.enemy_id):
			# Actual learning diagnostics are distinguished from the static gate.
			_learned[u.resolved.enemy_id] = now_tick
			metrics.learned_ids.append(u.resolved.enemy_id)
	_next_id += fresh.size()
	_state_members_dirty = true
	_squad_dirty = true
	_refresh_states()
	for u: V3Unit in fresh:
		u.program.emit("on_enter", {}, _by_id[u.instance_id], _states, _context)
	return true

func _admit() -> void:
	if _queue.is_empty():
		return
	_queue.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.priority != b.priority:
			return a.priority > b.priority
		if a.scheduled_tick != b.scheduled_tick:
			return a.scheduled_tick < b.scheduled_tick
		return a.event_id < b.event_id)
	var waiting: Array[Dictionary] = []
	var held_groups: Dictionary = {}
	var reserve_cells:=0
	if boss_id==0 and _required_lookahead>0:
		reserve_cells=timeline.future_required_cells(now_tick,mini(_required_lookahead,int(profile.boss_at_tick)-now_tick-1),_required_plan)
		for queued:Dictionary in _queue:
			if queued.overflow=="required_report" and now_tick<=int(queued.expires):
				reserve_cells+=int(queued.nominal_cells)
	for request: Dictionary in _queue:
		if now_tick > int(request.expires):
			_expire_request(request, "ttl")
			continue
		var reserved_for_required:=reserve_cells if request.overflow!="required_report" else 0
		_fit_block_reason=""
		var fits:=not held_groups.has(request.group) and _fits(request.placements,request.nominal_cells,false,reserved_for_required)
		if _fit_block_reason=="required_capacity":
			request.last_block=_fit_block_reason
		elif request.has("last_block"):
			request.erase("last_block")
		if not fits:
			held_groups[request.group] = true
			waiting.append(request)
			continue
		if not _spawn_batch(request.placements):
			return
		for id:String in request.get("learn_ids",[]):
			if request.placements.any(func(p:Dictionary)->bool:return p.unit.enemy_id==id) and not metrics.learn_intro_admitted.has(id):
				metrics.learn_intro_admitted[id]={"event":request.event_id,"group":request.group,"tick":now_tick}
		if request.overflow=="required_report":reserve_cells=maxi(0,reserve_cells-int(request.nominal_cells))
		metrics.entered += 1
		metrics.entered_cells += int(request.nominal_cells)
		var delay := now_tick - int(request.scheduled_tick)
		metrics.entry_delay_ticks += delay
		metrics.max_entry_delay_ticks = maxi(int(metrics.max_entry_delay_ticks), delay)
		if boss_id:
			metrics.boss_reinforcements += request.placements.size()
		_pending_trace.append({"event": request.event_id, "encounter":request.encounter_id,"occurrence":request.occurrence,"group": request.group, "tick": now_tick, "reason": "entered", "count": request.placements.size()})
	_queue = waiting

func _special_placement(unit_data: Dictionary, center: Vector2, details: Dictionary = {}) -> Dictionary:
	var size := float(unit_data.stats.size_px)
	var placement := {"unit": unit_data, "rect": Rect2(center - Vector2.ONE * size * 0.5, Vector2.ONE * size),
		"lane": Rect2(0, 0, float(arena.width_px), float(arena.stop_y_px))}
	placement.merge(details, true)
	return placement

func _enter_boss() -> void:
	metrics.transition_cells = metrics.alive_cells
	profile.movement_mode = "formation"
	profile.coin_scale = roundi(float(stage_data.normal_coin_scale)*10000)
	for request: Dictionary in _queue:
		_expire_request(request, "transition")
	_queue.clear()
	_units.clear()
	_state_members_dirty = true
	_squad_dirty = true
	_squads.clear()
	_special_pending.clear()
	_contacts.clear()
	_projectiles.clear()
	_world_grid.clear()
	_telegraphs.clear()
	_melee_lane_by_id.clear()
	_melee_lane_counts.clear()
	_blockade_passed.clear()
	_guards.clear()
	_guard_ids.clear()
	_links.clear()
	var body: Dictionary = database.resolve_unit(profile.stage, boss_profile.body.enemy_id, boss_profile.body.variant_id, "boss")
	var center := Vector2(float(arena.width_px) * 0.5, float(body.stats.size_px) * 0.5)
	var placements: Array[Dictionary] = [_special_placement(body, center)]
	for data: Dictionary in boss_profile.initial_guards:
		var guard_data: Dictionary = database.resolve_unit(profile.stage, data.enemy_id, data.variant_id, "boss")
		var offset := Vector2(data.offset_px[0], data.offset_px[1])
		placements.append(_special_placement(guard_data, center + offset, {"guard": data, "movement_id": data.get("movement_id", guard_data.movement_id), "side": data.get("side_sign", 0)}))
	if not _fits(placements, 0, true) or not _spawn_batch(placements):
		if not ended:
			_fail("boss or dedicated guard entry geometry invalid")
		return
	metrics.boss_entry_tick = now_tick
	for p: Dictionary in placements:
		metrics.boss_cells += roundi(p.rect.get_area() / 1024.0)
	phase_machine.configure(boss_profile, body)
	_update_links()
	_update_phase()
	timeline.start(boss_profile.reinforcement_events, _seed, _event_budget, profile.stage, "boss")
	for encounter: String in boss_profile.initial_encounter_ids:
		_queue_encounter({"event_id":"boss_initial_" + encounter,"occurrence":1,"encounter_id":encounter,"due_tick":0,"expiry_tick":0,"priority":1000,"overflow":"required_report","learn_ids":[]}, "boss")
	_admit()
	_sample(false)

func _update_phase() -> void:
	var body := _vunit(boss_id)
	if body == null or body.dead:
		return
	for change: Dictionary in phase_machine.update(body.hp * 100.0 / float(body.stats.max_hp)):
		_context.phase_id = change.phase_id
		body.program.reset_phase()
		body.program.replace_abilities(change.ability_ids)
		body.attack.replace_attacks(change.attack_ids)
		if body.movement_id != change.movement_id:
			body.replace_path(change.movement_id)
		body.program.manual(change.exits, _by_id.get(boss_id, body.state(_front_limit(), profile.wall_top, now_tick)), _states, _context)
		body.program.manual(change.enters, _by_id.get(boss_id, body.state(_front_limit(), profile.wall_top, now_tick)), _states, _context)
		body.boss_phase_two = change.phase_id != boss_profile.phases[0].id
		fx_event("phase",{"position":body.center(),"radius":body.rect.size.x*0.5})

func _update_links() -> void:
	if not boss_id:
		return
	var body := _vunit(boss_id)
	for link: Dictionary in boss_profile.guard_links:
		var members := {}
		for key: String in link.member_ids:
			var guard := _vunit(int(_guard_ids.get(key, 0)))
			members[key] = {"alive": guard != null and not guard.dead, "stopped": guard != null and guard.stopped(now_tick)}
		var prior: Dictionary = _links.get(link.id, {})
		var current := V3Rules.guard_link(link, members)
		_links[link.id] = current
		if not prior.is_empty() and prior.active and not current.active and body != null:
			body.program.emit("on_guard_link_broken", {"link_id":link.id}, body.state(_front_limit(), profile.wall_top, now_tick), _states, _context)

func _v3_velocity(u: V3Unit) -> Vector2:
	var snap: Dictionary = _by_id[u.instance_id]
	var prior_dash := not u.dash.is_empty()
	var desired := u.desired_velocity(now_tick, snap, _states, _context, stage_data.movement_base_px_s)
	if prior_dash and u.dash.is_empty() or (u.path.finished and not u.move_end_sent):
		u.move_end_sent = true
		u.program.emit("on_move_end", {}, snap, _states, _context)
	if u.guard.get("follow_body", false):
		var body := _vunit(boss_id)
		if body != null:
			var offset := Vector2(u.guard.offset_px[0], u.guard.offset_px[1])
			var oscillation:=u.path.relative_oscillation(now_tick-u.entered_tick+1)
			var target := body.center() + offset
			if not oscillation.is_empty():
				target+=Vector2(oscillation.offset)
			var speed:=maxf(float(u.stats.individual_speed),body.motion.length()/DT)
			var correction := (target - u.center()).limit_length(speed*DT*maxf(0.1,1.0-u.slow_strength))*60.0
			desired = correction if not oscillation.is_empty() else correction + Vector2(desired.x, 0)
	if not u.knock_remaining.is_zero_approx():
		var dense := bool(profile.get("early_density",false)) and not u.free_movement
		var speed := maxf(130.0,float(u.stats.individual_speed)) if dense else float(u.stats.individual_speed)
		var move := u.knock_remaining.limit_length(speed * DT)
		u.knock_remaining -= move
		desired = desired * 0.35 + move / DT if dense else move / DT
	return desired

func _guard_returns() -> void:
	if boss_id==0:
		return
	var body:=_vunit(boss_id)
	if body==null or body.dead:
		return
	for link: Dictionary in boss_profile.guard_links:
		if not _links.get(link.id,{}).get("active",false):
			continue
		var returned:=true
		for key: String in link.member_ids:
			var guard:=_vunit(int(_guard_ids.get(key,0)))
			if guard==null or guard.stopped(now_tick):
				returned=false
				break
			var oscillation:=guard.path.relative_oscillation(now_tick-guard.entered_tick+1)
			var target:=body.center()+Vector2(guard.guard.offset_px[0],guard.guard.offset_px[1])
			if oscillation.is_empty() or not oscillation.returned or guard.center().distance_to(target)>EPS:
				returned=false
				break
		if returned:
			var state:=body.state(_front_limit(),profile.wall_top,now_tick)
			var ids:=body.program.emit("on_guard_return",{"link_id":link.id},state,_states,_context)
			if not ids.is_empty():
				_program_commands(body,body.program.run(state,_states,_context,ids,true))

func _update_squads() -> void:
	if not _squad_dirty:
		return
	_squad_dirty=false
	for key: String in _squads.keys():
		var group: Dictionary = _squads[key]
		group.members = group.members.filter(func(id: int) -> bool: return _units.has(id))
		if group.members.is_empty():
			_squads.erase(key)
			continue
		var rule: Dictionary = group.definition.get("break_rule", {})
		if not group.broken and not rule.is_empty():
			var alive_front:=0
			for id:int in group.front:
				alive_front+=int(_units.has(id))
			var front_gone:bool=not group.front.is_empty() and alive_front==0
			var reform:Dictionary=group.definition.get("reform_rule",{})
			if not group.reformed and not reform.is_empty() and not group.front.is_empty() and float(alive_front)/float(group.front.size())<=float(reform.front_remaining_ratio_lte):
				group.reformed=true
				for id:int in group.members:
					var u:=_vunit(id)
					if u.formation_role in reform.roles:
						u.reform_until=now_tick+V3Rules.ticks(reform.delay_s)
						u.squad_mult=float(reform.speed_mult)
						u.replace_path(reform.movement_id)
			if float(group.members.size()) / float(group.initial) <= float(rule.survivor_ratio_lte) or (rule.frontline_lost and front_gone):
				group.broken = true
				for id: int in group.members:
					var u := _vunit(id)
					u.broken = true
					u.replace_path(u.resolved.movement_id)
					u.program.emit("on_squad_break", {}, _by_id[id], _states, _context)

func _advance() -> void:
	_update_squads()
	if _free_mode():
		_advance_swarm()
		return
	# Sorting built-in vectors is deterministic by y then stable ID, without
	# thousands of script callbacks and duplicate rectangle lookups.
	var order: Array[Vector2] = []
	var fast := enable_vertical_fast_path and _splits.is_empty() and boss_id==0
	for id: int in _units:
		var u:=_vunit(id)
		order.append(Vector2(-u.rect.end.y,id))
		if fast and (u.size!=32 or u.rect.position.x!=roundf(u.rect.position.x/32.0)*32.0 or not u.path.single_forward or not u.dash.is_empty() or not u.knock_remaining.is_zero_approx() or not u.guard.is_empty()):
			fast=false
	order.sort()
	var front := _front_limit()
	var block := blockade_active()
	_vertical_used=fast
	_vertical_order.clear()
	if fast:
		_vertical_order=order
	if fast:
		_advance_vertical(order,front,block)
		vertical_fast_ticks+=1
		return
	for item: Vector2 in order:
		var id := int(item.y)
		var u := _vunit(id)
		if u.stopped(now_tick):
			u.motion = Vector2.ZERO
			continue
		var prior := u.rect.position
		var movement := _v3_velocity(u) * DT
		var cap := front
		if block and not _blockade_passed.has(id):
			cap = minf(cap, float(arena.blockade_y_px))
		if absf(movement.x)>EPS:
			_move_axis(u, movement.x, 0, _world_grid, u.lane, 0.0, cap, u.legion_id)
		if absf(movement.y)>EPS:
			_move_axis(u, movement.y, 1, _world_grid, u.lane, 0.0, cap, u.legion_id)
		u.motion = u.rect.position - prior

## Free-coordinate crowd integration. Hit rectangles stay authoritative for
## swept player hits; circular body spacing is only a movement preference.
func _advance_swarm() -> void:
	_vertical_used = false
	_vertical_order.clear()
	var front := _front_limit()
	var block := blockade_active()
	var ids := unit_ids()
	var velocities := {}
	var centroids := {}
	var counts := {}
	# Evaluate from the same pre-move positions; avoid front-first blocking.
	for id: int in ids:
		var u := _vunit(id)
		if u.free_movement:
			centroids[u.squad_key] = float(centroids.get(u.squad_key,0.0))+u.center().x
			counts[u.squad_key] = int(counts.get(u.squad_key,0))+1
	for id: int in ids:
		var u := _vunit(id)
		if u.stopped(now_tick):
			velocities[id] = Vector2.ZERO
			continue
		var knocking := not u.knock_remaining.is_zero_approx()
		var desired := _v3_velocity(u)
		if not u.free_movement:
			velocities[id] = desired
			continue
		# A single forward path can finish at the front; after knockback
		# resume pressure rather than remain stranded behind the crowd.
		if not knocking and u.path.single_forward and u.path.finished and u.rect.end.y<front-EPS and now_tick>=u.hold_until and now_tick>=u.reform_until:
			desired = Vector2.DOWN*u.swarm_speed()*u.modifier("move_speed_mult")*maxf(0.1,1.0-u.slow_strength)
		var speed := maxf(1.0,u.swarm_speed())
		if not knocking and desired.y>0 and u.dash.is_empty():
			var target := u.swarm_goal_x + sin(float(now_tick)*0.032+u.swarm_phase)*float(_movement.path_variance_px)
			if _movement.mode=="swarm":
				var group_x := float(centroids[u.squad_key])/float(counts[u.squad_key])
				target = lerpf(target,group_x,float(_movement.formation_strength))
			desired.x += clampf((target-u.center().x)*0.6,-speed*0.7,speed*0.7)
		var separation := Vector2.ZERO
		# In the final approach, nearby units ahead create soft queue pressure.
		# A vacated front immediately releases the following rank.
		var queue_depth := float(_movement.get("wall_queue_depth_px",0.0))
		var queue_zone := queue_depth>0.0 and front-u.rect.end.y<queue_depth
		var ahead_pressure := 0.0
		for other_id: int in query_enemy_ids(u.rect.grow(u.rect.size.x*(0.9 if queue_zone else 0.6))):
			if other_id==id:
				continue
			var other := _vunit(other_id)
			var delta := u.center()-other.center()
			var distance := delta.length()
			var radius := u.swarm_body_radius + (other.swarm_body_radius if other.free_movement else float(other.size)*0.5)
			var same := u.squad_key==other.squad_key
			var overlap := float(_movement.overlap_ratio) if other.free_movement and (same or _movement.allow_group_overlap) else 0.0
			var spacing := radius*(1.0-overlap)
			if distance<radius and distance<spacing+radius*0.15:
				var away := delta/distance if distance>EPS else Vector2.RIGHT*(1.0 if id>other_id else -1.0)
				var pressure := clampf((spacing+radius*0.15-distance)/maxf(1.0,spacing),0.0,2.0)
				separation += away*pressure*speed*float(_movement.separation_strength)
			if queue_zone and other.free_movement:
				var forward_gap := -delta.y
				var queue_spacing := spacing+radius*0.35
				# Near-equal front positions yield deterministically instead of
				# pressing into one horizontal line. No tile is owned by a unit.
				if (forward_gap>2.0 or (forward_gap>=-2.0 and id>other_id)) and absf(delta.x)<radius*0.85 and forward_gap<queue_spacing:
					var lateral := 1.0-absf(delta.x)/(radius*0.85)
					var longitudinal := clampf(1.0-forward_gap/maxf(1.0,queue_spacing),0.0,1.0)
					ahead_pressure = maxf(ahead_pressure,lateral*longitudinal)
			if not _movement.allow_overtake and delta.y<0 and absf(delta.x)<spacing and distance<radius*1.4:
				desired.y = minf(desired.y,maxf(0.0,other.motion.y/DT))
		# Full steering near the castle allows several softly spaced ranks.
		# Keep free overtaking away from the wall, and preserve knockback.
		if queue_zone and not knocking and desired.y>=0.0:
			desired.y *= 1.0-clampf(ahead_pressure*2.0,0.0,1.0)
			separation.y -= ahead_pressure*speed*1.5
		var steering := separation.limit_length(speed*0.85)
		if not queue_zone and _movement.allow_overtake and desired.y>0 and not knocking:
			steering.y = maxf(steering.y,-desired.y*0.35)
		velocities[id] = desired+steering
	for id: int in ids:
		var u := _vunit(id)
		if u.stopped(now_tick):
			u.motion = Vector2.ZERO
			continue
		var cap := front
		if block and not _blockade_passed.has(id):
			cap = minf(cap,float(arena.blockade_y_px))
		var prior := u.rect.position
		var move: Vector2 = velocities[id]*DT
		if not u.free_movement:
			_move_axis(u,move.x,0,_world_grid,u.lane,0.0,cap,u.legion_id)
			_move_axis(u,move.y,1,_world_grid,u.lane,0.0,cap,u.legion_id)
		else:
			var next := u.rect
			next.position = (prior+move).clamp(Vector2.ZERO,Vector2(float(arena.width_px)-next.size.x,maxf(prior.y,cap-next.size.y)))
			# Fixed minibosses and explicitly non-overlapping groups remain
			# obstacles. Free peers are not clipped against sprite AABBs.
			for other_id: int in query_enemy_ids(next.grow(EPS)):
				if other_id==id:
					continue
				var other := _vunit(other_id)
				if not other.free_movement and next.intersects(other.rect.grow(-EPS)):
					next.position = prior
					break
				if other.free_movement and not _movement.allow_group_overlap and other.squad_key!=u.squad_key:
					var radius := u.swarm_body_radius+other.swarm_body_radius
					if next.get_center().distance_to(other.center())<radius and next.get_center().distance_to(other.center())<u.center().distance_to(other.center()):
						next.position = prior
						break
			if next.position!=prior:
				_grid_erase(_world_grid,id,u.index_cells)
				u.rect = next
				_grid_put(_world_grid,u,_grid_rect(next))
		u.motion = u.rect.position-prior

## Exact fast path for a subset of the generic sweep: all bodies are one-cell
## wide, x-grid-aligned, and moving only forward. Stable front-to-back order
## makes the nearest already moved body's rear in each column the sole
## collision bound. Any complex path/size/dash/knock/guard uses full sweep.
func _advance_vertical(order:Array[Vector2],front:float,block:bool)->void:
	var nearest:=PackedFloat64Array()
	nearest.resize(ceili(float(arena.width_px)/32.0))
	nearest.fill(INF)
	for item:Vector2 in order:
		var id:=int(item.y)
		var u:=_vunit(id)
		var r:=u.rect
		var column:=roundi(r.position.x/32.0)
		if u.stopped(now_tick):
			u.motion=Vector2.ZERO
			nearest[column]=r.position.y
			continue
		var movement:=u.forward_velocity(now_tick,_by_id[id],_states,_context,stage_data.movement_base_px_s)*DT
		var cap:=front
		if block and not _blockade_passed.has(id):
			cap=minf(cap,float(arena.blockade_y_px))
		var prior:=r.position.y
		var target:=prior
		if movement.y>EPS:
			target=minf(prior+movement.y,maxf(prior,cap-r.size.y))
			target=minf(target,maxf(prior,nearest[column]-r.size.y))
		if target!=prior:
			r.position.y=target
			var next_cells:=_grid_rect(r)
			if next_cells!=u.index_cells:
				_grid_erase(_world_grid,id,u.index_cells)
				u.rect=r
				_grid_put(_world_grid,u,next_cells)
			u.rect=r
			u.index_rect=r
			u.index_cells=next_cells
		u.motion=Vector2(0,u.rect.position.y-prior)
		nearest[column]=u.rect.position.y

func _verify_geometry() -> bool:
	var front:=_front_limit()
	# For an exactly x-aligned single-cell sweep, adjacent bodies in each
	# ordered column are the complete set of potential overlaps. Retain
	# bounds and the same Rect2/EPS intersection predicate for every pair.
	if _vertical_used:
		var previous: Array[V3Unit] = []
		previous.resize(ceili(float(arena.width_px)/32.0))
		for item in _vertical_order:
			var u:=_vunit(int(item.y))
			if u.rect.position.x<u.lane.position.x-EPS or u.rect.end.x>u.lane.end.x+EPS or u.rect.position.y<-EPS or u.rect.end.y>front+EPS:
				metrics.geometry_violations+=1
				_fail("V3 unit outside permitted footprint")
				return false
			var column:=int(u.rect.position.x/32.0)
			if column<0 or column>=previous.size():
				metrics.geometry_violations+=1
				_fail("V3 column out of bounds")
				return false
			var other:=previous[column]
			if other!=null:
				var overlap:=u.rect.intersects(other.rect.grow(-EPS)) if u.instance_id<other.instance_id else other.rect.intersects(u.rect.grow(-EPS))
				if overlap:
					metrics.geometry_violations+=1
					_fail("V3 unit collision overlap")
					return false
			previous[column]=u
		return true
	for id: int in _units:
		var u := _vunit(id)
		if u.rect.position.x < u.lane.position.x - EPS or u.rect.end.x > u.lane.end.x + EPS or u.rect.position.y < -EPS or u.rect.end.y > front + EPS:
			metrics.geometry_violations += 1
			_fail("V3 unit outside permitted footprint")
			return false
		for y in range(u.index_cells.position.y,u.index_cells.end.y):
			for x in range(u.index_cells.position.x,u.index_cells.end.x):
				var bucket:Dictionary=_world_grid.get(Vector2i(x,y),{})
				for other_id:int in bucket:
					var other := bucket[other_id] as V3Unit
					if u.free_movement and other.free_movement:
						continue
					if other_id>id and u.rect.intersects(other.rect.grow(-EPS)):
						metrics.geometry_violations += 1
						_fail("V3 unit collision overlap")
						return false
	return true

func _record_learning_action(u:V3Unit,kind:String)->void:
	var id:String=u.resolved.enemy_id
	if metrics.learn_intro_admitted.has(id) and not metrics.learn_action_seen.has(id):
		metrics.learn_action_seen[id]={"kind":kind,"tick":now_tick,"instance":u.instance_id}

func _program_commands(u: V3Unit, commands: Array) -> void:
	for command: Dictionary in commands:
		metrics.events += 1
		var data: Dictionary = command.data
		if command.op in ["set_modifier","dash","hold","move_override"]:
			_record_learning_action(u,command.op)
		match command.op:
			"apply_effect", "remove_effect":
				for target_id: int in command.target_ids:
					var target := _vunit(target_id)
					if target == null:
						continue
					if command.op == "remove_effect":
						target.effects.remove(data.effect_id)
					else:
						var effect: Dictionary = database.definition("effects", data.effect_id)
						var result: Dictionary = target.effects.apply(data.effect_id, effect, target.state(_front_limit(), profile.wall_top, now_tick), now_tick, u.instance_id if target_id != u.instance_id else 0)
						if result.get("applied",false) or result.has("instant"):
							_record_learning_action(u,"apply_effect")
						if result.get("instant") == "heal":
							var prior := target.hp
							target.hp = minf(float(target.stats.max_hp), target.hp + float(result.amount))
							if target.hp>prior:
								fx_event("heal",{"position":target.center(),"target_id":target.instance_id,"actual_heal":target.hp-prior})
							target.heal_flash_until = now_tick + 6
						elif result.get("instant") == "damage":
							hit(target_id, result.amount, result.damage_type, false)
						elif result.get("applied",false) and effect.kind=="status" and effect.status_id=="stop" and effect.duration_s!=null:
							target.stop_expiry=maxi(target.stop_expiry,now_tick+V3Rules.ticks(effect.duration_s))
							target.attack.cancel("stop")
							target.dash.clear()
							_telegraphs.erase(target_id)
							if not target.attack.is_pending():
								_release_melee(target_id)
			"set_modifier":
				u.set_modifier(data, now_tick)
			"clear_modifier":
				u.modifiers.erase(data.key)
			"dash":
				u.start_dash(data, now_tick)
			"hold":
				u.hold_until = now_tick + V3Rules.ticks(data.duration_s)
			"move_override":
				u.override_path(data.movement_id, data.duration_s, now_tick)
			"attack":
				_request_reserved_attack(u,data.attack_id)
			"volley":
				_request_reserved_attack(u,data.attack_id)
			"spawn_encounter":
				_queue_encounter({"event_id":"ability_" + str(u.instance_id),"occurrence":int(metrics.events),"encounter_id":data.encounter_id,
					"due_tick":now_tick - (int(profile.boss_at_tick) if boss_id else 0),
					"expiry_tick":now_tick - (int(profile.boss_at_tick) if boss_id else 0) + 300,
					"priority":100,"overflow":"wait_then_expire","learn_ids":[]}, "boss" if boss_id else "normal")
			"spawn_boss_relative":
				_special_pending.append({"source":u.instance_id,"data":data,"expires":-1 if data.ttl_s == null else now_tick + V3Rules.ticks(data.ttl_s)})
			"spawn_children":
				_special_pending.append({"source":0,"parent":u.instance_id,"rect":u.rect,"lane":u.lane,"data":data,"expires":now_tick+1200})
			"emit_signal":
				u.program.emit(data.signal_id, {"depth":command.depth}, _by_id.get(u.instance_id, {}), _states, _context)
			_:
				_fail("unsupported V3 command " + command.op)
		if ended:
			return

func _relative_placements(request: Dictionary) -> Array[Dictionary]:
	var placements: Array[Dictionary] = []
	var source := _vunit(request.source)
	if source == null or source.dead:
		return placements
	var data: Dictionary = request.data
	var target: Dictionary = database.resolve_unit(profile.stage,data.enemy_id,data.variant_id,"boss")
	for offset: Array in data.offsets_px:
		placements.append(_special_placement(target,source.center()+Vector2(offset[0],offset[1]),{"required_relative":request.expires<0}))
	return placements

func _special_admit() -> void:
	var waiting: Array[Dictionary] = []
	var required_blocked := false
	for request: Dictionary in _special_pending:
		if request.expires >= 0 and now_tick > int(request.expires):
			if request.has("parent"):
				metrics.expired_split_parents += 1
			continue
		var data: Dictionary = request.data
		var placements: Array[Dictionary] = []
		var required: bool = request.source!=0 and request.expires<0
		if request.source != 0:
			placements=_relative_placements(request)
			if placements.is_empty():
				continue
			if required and required_blocked:
				waiting.append(request)
				continue
		else:
			var target: Dictionary = database.resolve_unit(profile.stage,data.enemy_id,data.variant_id,"boss" if boss_id else "normal")
			var r: Rect2 = request.rect
			var child_size := float(target.stats.size_px)
			for index in int(data.count):
				var center := r.position + Vector2((float(index) + 0.5) * child_size, child_size * 0.5)
				var p := _special_placement(target, center, {"lane":request.lane})
				_prepare_normal_placement(p,str(request.get("parent",0)),float(index))
				placements.append(p)
		var cells := 0
		var dedicated := not placements.is_empty()
		for p: Dictionary in placements:
			cells += roundi(p.rect.get_area()/1024.0)
			dedicated = dedicated and p.unit.role == "dedicated_guard"
		if _fits(placements, cells, dedicated or required):
			if not _spawn_batch(placements, request.get("parent", 0)):
				return
			if request.has("parent"):
				metrics.split_children += placements.size()
				metrics.split_child_cells += cells
			else:
				metrics.boss_cells += cells
		else:
			waiting.append(request)
			if required:
				required_blocked=true
	_special_pending = waiting

func hit(id: int, amount: float, element: String, frontal: bool, contact: String = "", fx_context: Dictionary = {}) -> bool:
	var u := _vunit(id)
	if ended or _candidate != null or _in_sink or u == null or not is_finite(amount) or amount < 0:
		return false
	if not contact.is_empty():
		if _contacts.has(contact):
			return false
		_contacts[contact] = id
	_player_changed=true
	var before := u.hp
	var old_barrier := u.innate_barrier_hp
	var old_effect_barriers := u.effects.barrier_by_kind()
	var hp_loss := u.receive_damage(amount, element, frontal, now_tick)
	_fx_hit(u,hp_loss,element,fx_context)
	u.hit_flash_until = now_tick + 6
	var state := u.state(_front_limit(), profile.wall_top, now_tick)
	u.program.begin_tick(now_tick)
	if amount > 0.0 and not u.dead:
		var immediate := u.program.emit("on_hit", {"previous_hp_pct":before*100.0/float(u.stats.max_hp),"hp_pct":u.hp*100.0/float(u.stats.max_hp)}, state, _states, _context)
		if not immediate.is_empty():
			_program_commands(u,u.program.run(state,_states,_context,immediate,true))
			if ended or not _units.has(id):
				return true
	if old_barrier > 0 and u.innate_barrier_hp <= 0:
		u.program.emit("on_barrier_break", {"barrier_kind":u.definition.barrier}, state, _states, _context)
	if not old_effect_barriers.is_empty():
		var remaining := u.effects.barrier_by_kind()
		for kind: String in old_effect_barriers:
			if float(old_effect_barriers[kind])>0.0 and float(remaining.get(kind,0.0))<=0.0:
				var event_ids:=u.program.emit("on_barrier_break", {"barrier_kind":kind},state,_states,_context)
				if not u.dead and not event_ids.is_empty():
					_program_commands(u,u.program.run(state,_states,_context,event_ids,true))
	if u.dead:
		u.program.cancel("death")
		u.attack.cancel("death")
		if id == boss_id:
			_candidate = u
		else:
			u.program.emit("on_death", {}, state, _states, _context)
			_program_commands(u, u.program.run(state, _states, _context))
			_kill(u, "damage")
	elif id == boss_id:
		_refresh_states()
		_update_phase()
	return true

func _kill(runtime: Runtime, cause: String) -> void:
	var u := runtime as V3Unit
	if u == null or u.emitted:
		return
	u.emitted = true
	_fx_death(u,cause)
	metrics.kills += 1
	metrics.removed_cells += roundi(u.rect.get_area() / 1024.0)
	var reward: Dictionary = database.definition("reward_profiles", u.resolved.reward.profile_id)
	var eligible: bool = ("boss_victory" if cause == "boss_defeated" else "damage") in reward.eligible_causes and reward.coin_mode != "none"
	_deaths.append({"instance_id":u.instance_id,"parent_id":u.parent_id,"id":u.definition.id,"variant":u.variant,"stage":u.stage,"phase":u.phase,"cause":cause,"size":u.size,"center":u.center(),"coin":int(u.resolved.reward.coin_base),"eligible":eligible,"death_tick":now_tick})
	if u.instance_id == boss_id:
		metrics.boss_kills += 1
		metrics.boss_death_tick = now_tick
	if u.resolved.role == "dedicated_guard":
		_guards.erase(u.instance_id)
	_telegraphs.erase(u.instance_id)
	_release_melee(u.instance_id)
	_units.erase(u.instance_id)
	_state_members_dirty = true
	_squad_dirty = true
	if u.resolved.role == "dedicated_guard":
		_update_links()
		var body := _vunit(boss_id)
		if body != null:
			body.program.emit("on_guard_member_death", {"link_id":u.guard.link_id}, body.state(_front_limit(),profile.wall_top,now_tick),_states,_context)
	_grid_erase(_world_grid, u.instance_id, u.index_cells)
	for key in _contacts.keys():
		if _contacts[key] == u.instance_id:
			_contacts.erase(key)

func stop(id: int, ticks: int) -> bool:
	_player_changed=true
	var u := _vunit(id)
	if ended or _in_sink or u == null or not u.apply_stop(ticks, now_tick):
		return false
	u.attack.cancel("stop")
	u.program.cancel("stop")
	u.dash.clear()
	u.charge_start = -1
	u.charge_until = -1
	_telegraphs.erase(id)
	if not u.attack.is_pending():
		_release_melee(id)
	_update_links()
	return true

func _projectile_cost() -> int:
	var total := 0
	for projectile: Dictionary in _projectiles:
		total += int(projectile.get("capacity", 1))
	return total

func _projectile_capacity(id: String) -> int:
	var projectile: Dictionary = database.definition("projectiles", id)
	if projectile.split == null:
		return 1
	return 1 + projectile.split.child_angles_deg.size() * _projectile_capacity(projectile.split.child_projectile_id)

func _make_projectile(shot: Dictionary, damage: float) -> Dictionary:
	var def: Dictionary = database.definition("projectiles", shot.projectile_id)
	var origin: Vector2 = shot.origin
	var p := {"id":_next_projectile,"owner":shot.source_id,"position":origin,
		"velocity":Vector2.DOWN.rotated(deg_to_rad(shot.angle_deg))*float(def.speed_px_s),
		"radius":def.radius_px,"damage":damage,"angle":shot.angle_deg,"expires":now_tick+V3Rules.ticks(def.lifetime_s),
		"capacity":_projectile_capacity(shot.projectile_id),"definition":def,"effects":shot.on_hit_effect_ids,
		"launch_tick":now_tick,"element":shot.get("damage",{}).get("type","physical")}
	if def.split != null:
		p.split_y = lerpf(origin.y, float(arena.wall_top_px), float(def.split.at_fraction))
	_next_projectile += 1
	return p

func _can_reserve(cost: int) -> bool:
	return _projectile_cost() + cost <= int(profile.bullet_limit)

func _exit_at_wall(runtime: Runtime) -> void:
	var u:=runtime as V3Unit
	if u==null or not _guide_exits_enabled() or not _units.has(u.instance_id) or u.rect.end.y<_front_limit()-EPS:
		return
	_grid_erase(_world_grid,u.instance_id,u.index_cells)
	_telegraphs.erase(u.instance_id)
	_release_melee(u.instance_id)
	super._exit_at_wall(u)
	_state_members_dirty=true
	_squad_dirty=true
	_refresh_states()

## A windup owns its original 96px wall lane until completion/cancellation.
## The lane is assigned by the source center at reservation; the body has
## independent attacks. No damage, period or tick speed is rewritten.
func _reserve_melee(u:V3Unit)->bool:
	var rule:Dictionary=arena.get("melee_windup_limit",{})
	if rule.is_empty() or u.instance_id==boss_id:
		return true
	if _melee_lane_by_id.has(u.instance_id):
		return true
	var lane:=floori(u.center().x/float(rule.lane_px))
	var count:=int(_melee_lane_counts.get(lane,0))
	if count>=int(rule.max_windups):
		metrics.melee_lane_waits+=1
		return false
	_melee_lane_by_id[u.instance_id]=lane
	_melee_lane_counts[lane]=count+1
	metrics.peak_melee_lane_windups=maxi(int(metrics.peak_melee_lane_windups),count+1)
	return true

func _release_melee(id:int)->void:
	if not _melee_lane_by_id.has(id):
		return
	var lane:int=_melee_lane_by_id[id]
	var remaining:=int(_melee_lane_counts[lane])-1
	if remaining==0:
		_melee_lane_counts.erase(lane)
	else:
		_melee_lane_counts[lane]=remaining
	_melee_lane_by_id.erase(id)

func _request_reserved_attack(u:V3Unit,attack_id:String)->void:
	var was_pending:=u.attack.is_pending()
	var gate:=Callable() if arena.get("melee_windup_limit",{}).is_empty() else func()->bool: return _reserve_melee(u)
	var result:=u.attack.request_attack(attack_id,now_tick,_by_id.get(u.instance_id,{}),_states,_context,gate)
	if not result.is_empty():
		_telegraphs[u.instance_id]=result
	elif not was_pending:
		_release_melee(u.instance_id)

func _attack_step(allow_new: bool) -> void:
	var ids := unit_ids()
	if _guide_exits_enabled():
		for id: int in ids:
			var u:=_vunit(id)
			if u.definition.attack_mode=="support":
				_exit_at_wall(u)
		if _state_members_dirty:
			_refresh_states()
	# Body reserves before ordinary ranged attacks.
	if boss_id in ids:
		ids.erase(boss_id)
		ids.push_front(boss_id)
	for id: int in ids:
		var u := _vunit(id)
		if u == null or u.dead or u.stopped(now_tick):
			continue
		var state: Dictionary = _by_id.get(id, {})
		if not u.attack.needs_tick(now_tick,state,allow_new):
			continue
		if allow_new:
			var was_pending:=u.attack.is_pending()
			var gate:=Callable() if arena.get("melee_windup_limit",{}).is_empty() else func()->bool: return _reserve_melee(u)
			var telegraph := u.attack.begin(now_tick, state, _states, _context, u.modifier("attack_period_mult"),gate)
			if telegraph.is_empty() and not was_pending:
				_release_melee(id)
			if not telegraph.is_empty():
				_telegraphs[id] = telegraph
				u.program.emit("on_attack_due", {}, state, _states, _context)
				if telegraph.has("manual_ability_id"):
					u.program.manual([telegraph.manual_ability_id],state,_states,_context)
		if not u.attack.is_pending():
			_telegraphs.erase(id)
			_release_melee(id)
			if not u.attack.fault.is_empty():
				_fail(u.attack.fault)
				return
			continue
		var reserved := {"cells":0}
		var reserve := func(cost: int) -> bool:
			if not _can_reserve(cost+int(reserved.cells)):
				return false
			reserved.cells += cost
			return true
		var fired := u.attack.fire_due(now_tick, _by_id, reserve)
		for volley: Dictionary in fired:
			for shot: Dictionary in volley.shots:
				var source := _vunit(int(shot.source_id))
				if source == null:
					continue
				_record_learning_action(source,"attack")
				var damage := float(shot.damage.amount)*source.modifier("attack_damage_mult")
				if shot.kind == "melee":
					_deliver(damage, "melee",source.center())
				else:
					var projectile := _make_projectile(shot, damage)
					_projectiles.append(projectile)
					fx_event("launch",{"position":projectile.position,"velocity":projectile.velocity,"radius":projectile.radius})
				if ended:
					return
			if volley.cycle_anchor:
				u.program.emit("on_attack_end", {}, state, _states, _context)
		if not u.attack.is_pending():
			_telegraphs.erase(id)
			_release_melee(id)
			if _guide_exits_enabled() and not fired.is_empty():
				_exit_at_wall(u)
		if not u.attack.fault.is_empty():
			_fail(u.attack.fault)
			return

# Swept-path broadphase for dense waves. Only rejects candidates whose
# radius-expanded swept AABBs cannot share a 64 px cell. The exact continuous
# collision and its time interval remain the authority, in original path order.
const INTERCEPT_CELL := 64.0

static func _intercept_cells(a: Vector2,b: Vector2,radius: float) -> Rect2i:
	var margin := radius+EPS
	var low := Vector2i(floori((minf(a.x,b.x)-margin)/INTERCEPT_CELL),floori((minf(a.y,b.y)-margin)/INTERCEPT_CELL))
	var high := Vector2i(floori((maxf(a.x,b.x)+margin)/INTERCEPT_CELL),floori((maxf(a.y,b.y)+margin)/INTERCEPT_CELL))
	return Rect2i(low,high-low+Vector2i.ONE)

static func _intercept_grid(balls: Array) -> Dictionary:
	var grid := {}
	for i in range(balls.size()):
		var path: Dictionary = balls[i]
		var a: Vector2 = path.from
		var b: Vector2 = path.to
		var radius := float(path.radius)
		var t0 := float(path.get("t0",0.0))
		var t1 := float(path.get("t1",1.0))
		# Nonstandard/injected paths fall back to the unfiltered exact scan.
		if not a.is_finite() or not b.is_finite() or not is_finite(radius) or radius<0.0 or not is_finite(t0) or not is_finite(t1) or t0<0.0 or t1>1.0 or t0>t1:
			return {}
		var cells := _intercept_cells(a,b,radius)
		if cells.get_area()>4096:
			return {}
		for y in range(cells.position.y,cells.end.y):
			for x in range(cells.position.x,cells.end.x):
				var key := Vector2i(x,y)
				if not grid.has(key):
					grid[key] = []
				grid[key].append(i)
	return grid

static func _intercept_time(from: Vector2,to: Vector2,radius: float,balls: Array,grid: Dictionary) -> float:
	var candidates := balls
	if not grid.is_empty():
		var cells := _intercept_cells(from,to,radius)
		if cells.get_area()<=4096:
			var seen := {}
			var indices: Array[int] = []
			for y in range(cells.position.y,cells.end.y):
				for x in range(cells.position.x,cells.end.x):
					var key := Vector2i(x,y)
					if not grid.has(key):
						continue
					for index: int in grid[key]:
						if not seen.has(index):
							seen[index] = true
							indices.append(index)
			indices.sort()
			candidates = []
			for index in indices:
				candidates.append(balls[index])
	var ball_t := INF
	for b: Dictionary in candidates:
		var t0 := float(b.get("t0",0.0))
		var t1 := float(b.get("t1",1.0))
		var local := swept_circle(from.lerp(to,t0),from.lerp(to,t1),b.from,b.to,radius+float(b.radius))
		if local != INF:
			ball_t = minf(ball_t,lerpf(t0,t1,local))
	return ball_t

func _advance_projectiles(balls: Array) -> void:
	var grid := _intercept_grid(balls) if balls.size()*_projectiles.size()>4096 else {}
	var survivors: Array[Dictionary] = []
	var impacts: Array[Dictionary] = []
	for p: Dictionary in _projectiles:
		if now_tick >= int(p.expires):
			continue
		var from: Vector2 = p.position
		var to := from + Vector2(p.velocity) * DT
		var wall_y := float(arena.wall_top_px) - float(p.radius)
		var wall_t := (clampf((wall_y-from.y)/(to.y-from.y),0.0,1.0) if to.y >= wall_y else INF)
		var edge_t := INF
		if to.x < 0.0:
			edge_t = clampf(-from.x/(to.x-from.x),0.0,1.0)
		elif to.x > float(arena.width_px):
			edge_t = clampf((float(arena.width_px)-from.x)/(to.x-from.x),0.0,1.0)
		var ball_t := INF
		if p.definition.interceptable_by_ball:
			ball_t = _intercept_time(from,to,float(p.radius),balls,grid)
		var split_t := INF
		if p.has("split_y") and to.y >= p.split_y:
			split_t = clampf((float(p.split_y)-from.y)/(to.y-from.y),0.0,1.0)
		if ball_t != INF and ball_t <= minf(minf(wall_t,edge_t),split_t)+EPS:
			metrics.intercepted += 1
			fx_event("intercept",{"position":from.lerp(to,ball_t),"radius":p.radius})
		elif split_t != INF and split_t <= minf(wall_t,edge_t):
			fx_event("split",{"position":from.lerp(to,split_t),"radius":p.radius})
			var child_data: Dictionary = p.definition.split
			for angle: float in child_data.child_angles_deg:
				var child := _make_projectile({"source_id":p.owner,"origin":from.lerp(to,split_t),"angle_deg":angle,"projectile_id":child_data.child_projectile_id,"on_hit_effect_ids":p.effects},float(p.damage)*float(child_data.child_damage_mult))
				survivors.append(child)
		elif wall_t != INF and wall_t <= edge_t + EPS:
			impacts.append({"t":wall_t,"p":p,"position":from.lerp(to,wall_t)})
		elif edge_t == INF:
			p.position = to
			survivors.append(p)
	_projectiles = survivors
	impacts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.p.id < b.p.id if a.t == b.t else a.t < b.t)
	for impact: Dictionary in impacts:
		_deliver(impact.p.damage, "boss" if impact.p.owner == boss_id else "projectile",impact.position)
		if ended:
			return
		for id: String in impact.p.effects:
			var effect: Dictionary = database.definition("effects", id)
			if effect.get("apply_to", "") == "castle_player_bridge" and effect.status_id == "base_launch_delay":
				_basic_delay = maxi(_basic_delay, V3Rules.ticks(effect.amount.value))

func step(hits: Array = [], balls: Array = [], player_step: Callable = Callable(), pre_move: Callable = Callable()) -> bool:
	if ended or _stepping:
		return false
	_stepping = true
	var since := Time.get_ticks_usec() if profile_ticks else 0
	if timeline.has_due(now_tick - int(profile.boss_at_tick) if boss_id else now_tick):
		_refresh_states()
	_reserve_due()
	if not ended:
		_special_admit()
		_admit()
	since = _record_cost("admission",since)
	if not ended:
		if _state_members_dirty:
			_refresh_states()
		for u:V3Unit in _state_units:
			u.expire(now_tick)
			u.program.begin_tick(now_tick)
		if pre_move.is_valid():
			pre_move.call()
		_refresh_states()
		_update_links()
		since = _record_cost("expiry_snapshot",since)
		var sources := {}
		# All possible aura sources and active programs appear in the
		# stable-ID subset. Units with neither abilities nor manual attack
		# sequences cannot execute world-effect commands.
		var program_order:Array[V3Unit]=_program_units.duplicate() if enable_program_index else _state_units.duplicate()
		for u:V3Unit in program_order:
			var id:=u.instance_id
			if not _units.has(id):
				continue
			var active:=not u.stopped(now_tick)
			sources[id] = active
			if active and u.program.has_work():
				_program_commands(u, u.program.run(_by_id[id], _states, _context))
				if not u.program.fault.is_empty():
					_fail(u.program.fault)
					break
		if not ended:
			for id: int in unit_ids():
				var u:=_vunit(id)
				if not u.effects.is_empty():
					u.effects.prune_auras(now_tick,sources)
			since = _record_cost("abilities",since)
			_advance()
			since = _record_cost("movement",since)
			if not _verify_geometry():
				_stepping = false
				return false
			since = _record_cost("geometry",since)
			_refresh_states()
			_guard_returns()
			_player_changed=false
			for h: Dictionary in hits:
				hit(h.instance_id,h.amount,h.get("element","physical"),h.get("frontal",false),h.get("contact",""))
			var trajectories := balls
			if player_step.is_valid():
				var result: Variant = player_step.call()
				if result is Array:
					trajectories = result
				else:
					_fail("V3 player step must return trajectories")
			if not ended:
				if _player_changed or _state_members_dirty:
					_refresh_states()
				since = _record_cost("player_snapshot",since)
				_attack_step(_candidate == null)
			if not ended:
				_advance_projectiles(trajectories)
				since = _record_cost("attacks_projectiles",since)
			if not ended:
				_sample()
				now_tick += 1
				if _candidate != null:
					_kill(_candidate,"boss_defeated")
					_finish("boss_defeated")
				elif not boss_id and now_tick == int(profile.boss_at_tick):
					_enter_boss()
	_stepping = false
	return fault.is_empty()

func boss_status() -> Dictionary:
	var body := _vunit(boss_id)
	if body == null:
		return {}
	var thresholds: Array = []
	for p: Dictionary in boss_profile.phases:
		if p.hp_pct_lte != 100:
			thresholds.append(p.hp_pct_lte)
	return {"instance_id":boss_id,"id":body.definition.id,"name":body.definition.name,"hp":body.hp,"max_hp":body.stats.max_hp,
		"shield":body.innate_barrier_hp+body.effects.barrier_total(),"guards":_guards.size(),"thresholds":thresholds,"phase_id":phase_machine.id()}

func snapshot() -> Dictionary:
	var values: Array[Dictionary] = []
	var warnings: Array[Dictionary] = []
	for id: int in unit_ids():
		var u := _vunit(id)
		values.append({"effect":u.stats.effect,"front_active":u.front_reduction()>0,"exposed":u.modifier("incoming_damage_mult")>1,
			"instance_id":id,"id":u.definition.id,"enemy_id":u.resolved.enemy_id,"variant":u.variant,"legion":u.legion_id,
			"squad":u.squad,"squad_id":u.squad_key,"role":u.resolved.role,"rect":u.rect,"atlas":u.definition.atlas_rect(),"hp":u.hp,
			"max_hp":u.stats.max_hp,"barrier":u.innate_barrier_hp,"temp_barrier":u.effects.barrier_total(),
			"windup":_telegraphs.has(id),"charge_warning":(not u.dash.is_empty() and now_tick<u.charge_start) or now_tick<u.reform_until or u.path.charge_warning(u.move_clock),"motion":u.motion,
			"healing":now_tick<u.heal_flash_until,"slow":u.slow_strength if now_tick<u.slow_expiry else 0.0,"stopped":u.stopped(now_tick),"knock":u.knock_remaining,"boss_phase_two":u.boss_phase_two,"hit_flash":now_tick<u.hit_flash_until,
			"front_shield":u.definition.barrier=="front" or u.front_reduction()>0,
			"attack_aura":u.modifier("attack_damage_mult")>1,"defense_aura":u.modifier("incoming_damage_mult")<1,"speed_aura":u.modifier("move_speed_mult")>1})
		if profile.get("learning_combat",false):
			values[-1]["learning_attack_mode"] = u.definition.attack_mode
			var first_attack_id: String = u.resolved.attack_ids[0] if not u.resolved.attack_ids.is_empty() else ""
			var first_attack: Dictionary = u.resolved.attack_records.get(first_attack_id,{})
			values[-1]["learning_heavy"] = u.size>32 or float(first_attack.get("windup_s",0.0))>=0.9
			values[-1]["learning_armored"] = float(u.resolved.stats.resist_pct.get("physical",0.0))>0.0
			values[-1]["learning_captain"] = u.resolved.role=="miniboss" or u.resolved.variant_id=="boss_elite"
		if _telegraphs.has(id):
			warnings.append_array(u.attack.pending_warnings(now_tick,_by_id))
	return {"phase":"boss" if boss_id else "normal","seconds":display_seconds(),"boss":boss_status(),"warnings":warnings,"tick":now_tick,
		"blockade_active":blockade_active(),"blockade_y":profile.get("blockade_y",0),"ended":ended,"outcome":outcome,"metrics":metrics.duplicate(true),
		"units":values,"legions":[],"projectiles":_projectiles.duplicate(true),"pending":_queue.size(),"pending_split_parents":_special_pending.size()}
