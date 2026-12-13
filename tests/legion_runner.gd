extends SceneTree
## Quick contract runner: actual catalog/schedule, enemy and world methods, V5 cast path.
const Catalog = preload("res://scripts/legion/legion_catalog.gd")
const Schedule = preload("res://scripts/legion/spawn_schedule.gd")
const Runtime = preload("res://scripts/legion/battle_runtime.gd")
const Enemies = preload("res://scripts/legion/enemy_field.gd")
const Unit = preload("res://scripts/legion/enemy_state.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const Atlas = preload("res://scripts/legion/monster_atlas.gd")
const Sweep = preload("res://scripts/legion/collision_math.gd")
const SkillAim = preload("res://tests/legion_skill_aim.gd")
const EXPECTED := [[16,214,0],[21,482,0],[25,636,0],[31,1207,1],[37,2020,0],[49,2758,2],[53,3422,2],[61,4532,4],[64,5626,4],[80,7062,6],[88,8672,8],[93,9743,8],[90,12447,432],[78,8992,208],[82,10086,236],[82,13634,2450]]
const ACTIVE := ["crit","size","knock","frag","fire","split","bomb","pierce","ice","frost","firefrag","field","chainbomb","icicle","shield","wallUnlock","blockade","frontstop"]
var source := Catalog.new()
var failures: int = 0
var checks: int = 0

func _initialize() -> void:
	_run.call_deferred()

func check(value: bool, name: String) -> void:
	checks += 1
	if not value:
		failures += 1
		printerr("LEGION_FAIL ", name)
	else:
		print("LEGION_PASS ", name)

func _run() -> void:
	var loaded := source.load_data()
	check(loaded, "catalog load " + source.error)
	if not loaded:
		quit(1)
		return
	_schedule()
	_invalid_action_contract()
	_geometry()
	_art()
	_species()
	_species_tick_contract()
	_spawn()
	_row_admission_contract()
	_lane_admission_contract()
	_z_stream_contract()
	_staged_row_contract()
	_z_two_front_contract()
	_z_product_flank_contract()
	_formation_contract()
	_moving_formation_contract()
	_s15_crossing_role_contract()
	_measurement_contract()
	_hz_column_contract()
	_spawn_reform_contract()
	_reform_completion_contract()
	_movement_budget_contract()
	_periodic_and_cleanup_contract()
	_front_sort_contract()
	_grid_aura_contract()
	_skills()
	_world_request_and_event_contract()
	_effect_coefficients()
	_skill_aim_contract()
	_upgrade_world_contract()
	_timed_effect_contract()
	_collision_clock_contract()
	_final_tick_effect_contract()
	_support_phase_contract()
	_playfield_area_contract()
	_contact_geometry_contract()
	_ball_trajectory_contract()
	_cannon_and_shield_span_contract()
	_dense_contact_contract()
	_tick_phase_contract()
	_wall_expiry_contract()
	_burn_refresh_contract()
	_corner_event_contract()
	_lower_boundary_contract()
	_entry_drain_contract()
	_projectile_lifetime_contract()
	_attack_stop_and_interception_contract()
	_lifetime()
	print("ARKANOID_LEGION_CHECKS ", checks, " failures=", failures)
	if failures == 0:
		print("ARKANOID_LEGION_OK")
	quit(1 if failures > 0 else 0)

func _schedule() -> void:
	var requests := 0
	var counts := [0, 0, 0, 0]
	var duration := 0
	for id: int in range(1, 17):
		var stage := source.stage(id)
		var schedule := Schedule.new()
		schedule.configure(stage)
		duration += int(stage.duration)
		var events := schedule.drain_until(float(stage.duration))
		var total := 0
		var elite := 0
		var last := -1
		var valid := true
		for event: Dictionary in events:
			valid = valid and int(event.at) > last and int(event.at) < int(stage.duration)
			last = int(event.at)
			for t: Dictionary in event.troops:
				var n := int(t.count)
				total += n
				elite += n if t.enhanced else 0
				counts[(2 if t.enhanced else 0) + (1 if t.once else 0)] += n
		requests += events.size()
		check(valid and [events.size(), total, elite] == EXPECTED[id - 1], "stage %d expanded schedule" % id)
		check(schedule.drain_until(float(stage.duration) + 10.0).is_empty(), "stage %d no duplicate/end event" % id)
		for segment: Dictionary in stage.segments:
			schedule.configure(stage)
			schedule.drain_until(float(segment.start) - Runtime.DT)
			var due := schedule.drain_until(float(segment.start))
			check(due.size() == 1 and int(due[0].at) == int(segment.start), "ST%d boundary %d" % [id, int(segment.start)])
	check(requests == 950 and counts == [87272,900,3240,121] and duration == 9420, "independent schedule totals")
	var broken: Array = Catalog._read("enemies")
	broken[0].hp = 0
	check(not Catalog.new().configure(broken, Catalog._read("stages")), "reject zero HP")
	var wrong: Array = Catalog._read("stages")
	wrong[0].segments[1].start = 37
	check(not Catalog.new().configure(Catalog._read("enemies"), wrong), "reject timing gap")
	var winter := Schedule.new()
	winter.configure(source.stage(16))
	winter.drain_until(150.0 - Runtime.DT)
	var mass := winter.drain_until(150.0)
	var once_count := 0
	for troop: Dictionary in mass[0].troops:
		if troop.once and not troop.enhanced:
			once_count += int(troop.count)
	check(once_count == 900, "S16 approved 150s one-off mass")
	winter.drain_until(600.0 - Runtime.DT)
	var final := winter.drain_until(600.0)
	var one_off := 0
	for troop: Dictionary in final[0].troops:
		if troop.once and troop.enhanced:
			one_off += int(troop.count)
	check(one_off == 26, "S16 approved 600s one-off elites")
	winter.drain_until(743.0 - Runtime.DT)
	var last := winter.drain_until(743.0)
	var last_count := 0
	if last.size() == 1:
		for troop: Dictionary in last[0].troops:
			last_count += int(troop.count)
	check(last.size() == 1 and last_count == 190 and winter.drain_until(900.0).is_empty(), "S16 approved 743s final packet and combat-only tail")
	var wrong_cutoff: Array = Catalog._read("stages")
	wrong_cutoff[15].segments[4].request_end = 901
	check(not Catalog.new().configure(Catalog._read("enemies"), wrong_cutoff), "reject request cutoff past segment")

func _invalid_action_contract() -> void:
	var stages: Array = Catalog._read("stages")
	var mutations := [
		[14,"shield_ratio",null],[27,"target_limit",1.5],[34,"damage_reduction",1.1],
		[41,"shots",null],[49,"warning",6.0],[1,"unknown_action",1.0],[10,"charge_period",0.5]
	]
	for mutation: Array in mutations:
		var raw: Array = Catalog._read("enemies")
		var action: Dictionary = raw[int(mutation[0])-1].action
		if mutation[2]==null:
			action.erase(mutation[1])
		else:
			action[mutation[1]]=mutation[2]
		check(not Catalog.new().configure(raw,stages),"reject invalid species %d %s" % [mutation[0],mutation[1]])

func _world_request_and_event_contract() -> void:
	var model := Model.new()
	var runtime := Runtime.new()
	var ready := runtime.configure(source,BattlefieldDefinition.load_definition("spring"),1,model,501)
	check(ready,"world input fixture configure")
	if not ready:
		return
	var base := {"id":"","source":"main","kind":"ball","request_id":50001,"count":1,"damage":10.0,"base_damage":10.0,"diameter":10.0,"speed":360.0,"lifetime":8.0,"pierce":0,"effect":{}}
	check(not runtime.accept(base) and runtime.balls.is_empty() and runtime.accepted.is_empty(),"unstarted world rejects without mutation")
	runtime.start()
	model.activate("battle")
	var invalid: Array[Dictionary] = []
	var no_id: Dictionary = base.duplicate(true)
	no_id.erase("id")
	invalid.append(no_id)
	for mutation: Array in [["request_id",-1],["count",1.5],["pierce",-1],["source","aux_x"],["effect",[]],["id","unknown"]]:
		var request: Dictionary = base.duplicate(true)
		request[mutation[0]]=mutation[1]
		invalid.append(request)
	var bad_effect: Dictionary = base.duplicate(true)
	bad_effect.id="chainbomb"
	bad_effect.effect={"interval":0.0,"radius":28.0,"damage_scale":0.72}
	invalid.append(bad_effect)
	invalid.append({"id":"shield","kind":"defense","source":"castle","request_id":50002,"value":24.0,"effect":{"duration":8.0}})
	var clean := true
	for request: Dictionary in invalid:
		clean=clean and not runtime.accept(request) and runtime.balls.is_empty() and runtime.defense.is_empty() and runtime.accepted.is_empty()
	check(clean,"malformed world requests rejected atomically")
	check(runtime.accept(base) and not runtime.accept(base) and runtime.balls.size()==1,"valid request accepted once")
	var target := _add_enemy(runtime.enemies,9,10001,Vector2(512,200))
	var bomb: Dictionary = base.duplicate(true)
	bomb.id="bomb"
	bomb.effect={"radius":40.0,"damage_scale":1.25}
	var ball := runtime._new_ball(bomb,target.position,Vector2(0,-360))
	var before := target.hp
	var event_id := runtime._next_event(ball)
	runtime._hit(ball,target,Vector2.DOWN,0.0,event_id)
	runtime._collision_effect(ball,0.0,event_id)
	var once := target.hp
	runtime._hit(ball,target,Vector2.DOWN,0.0,event_id)
	runtime._collision_effect(ball,0.0,event_id)
	check(absf(before-once-22.5)<0.001 and target.hp==once,"same physical event does not repeat direct or explosion damage")
	var frag: Dictionary = base.duplicate(true)
	frag.id="frag"
	frag.effect={"fragment_count":4,"diameter":6,"lifetime":1.05,"damage_scale":0.32,"pierce":0}
	var parent := runtime._new_ball(frag,Vector2(256,200),Vector2(0,-360))
	var contact := runtime._next_event(parent)
	runtime._collision_effect(parent,0.0,contact)
	runtime._collision_effect(parent,0.0,contact)
	var ids: Dictionary = {}
	for child: Dictionary in runtime._new_balls:
		ids[child.uid]=true
	check(runtime._new_balls.size()==4 and ids.size()==4,"same event spawns exactly four uniquely identified children")
	runtime._finish(true)
	check(not runtime.accept(base) and runtime.balls.is_empty(),"ended world rejects launch")

func _geometry() -> void:
	var stop := [416,544,672,928]
	for season: int in range(4):
		var field := BattlefieldDefinition.load_definition(Catalog.SEASONS[season])
		check(field != null and field.enemy_stop_y() == stop[season] and field.launch_zone_rect().size.y == 64.0, "season %d launch geometry" % season)
		for size: int in range(32, 65 + season * 32, 32):
			var stats := source.stats(45, season * 4 + 1, size, true)
			var e := Unit.new(1, 0, stats, size, true, Vector2(500.0, 0.0), 0.0)
			var swarm := Enemies.new()
			swarm.configure(source, field, season * 4 + 1, 501)
			e.position.y = swarm.max_y(e) - 10.0
			swarm.units[e.uid] = e
			swarm.grid.put(e.uid, e.bounds())
			swarm._advance(e, 2.0, false, -1.0, [])
			check(e.bounds().end.y <= float(stop[season]) + 0.001 and e.bounds().end.y >= float(stop[season]) - 0.01, "season %d size %d shield stop" % [season,size])
	check(BattlefieldDefinition.load_definition("spring").max_enemy_center_y(32.0) == 384.0 and BattlefieldDefinition.load_definition("winter").max_enemy_center_y(80.0) == 848.0, "large body boundary reference")
	var hit := Sweep.sweep(Vector2(10,100), Vector2(200,0), Rect2(100,90,32,32), 5.0)
	check(is_equal_approx(float(hit.t), 0.425) and hit.normal == Vector2.LEFT, "swept circle against edge")
	check(Sweep.circle_time(Vector2.ZERO,Vector2(100,0),Vector2(50,0),10.0) == 0.4, "swept relative projectile")

func _art() -> void:
	var atlas := Atlas.new()
	var loaded := atlas.load_local()
	check(loaded, "local atlas present and 224x224")
	if not loaded:
		return
	var image := atlas.texture.get_image()
	var cells: Dictionary = {}
	for id: int in range(1,50):
		var rect := Rect2i(atlas.region(source.enemy(id)))
		var cell := image.get_region(rect)
		check(not cells.has(rect.position) and cell.get_used_rect().has_area() and atlas.sprite(source.enemy(id)) != null, "atlas alpha cell %d" % id)
		cells[rect.position] = true
	var args := OS.get_cmdline_user_args()
	var root_path := ""
	for arg: String in args:
		if arg.begins_with("--asset-root="):
			root_path = arg.trim_prefix("--asset-root=")
	if root_path.is_empty():
		print("LEGION_NOT_RUN original per-file pixel correspondence (no --asset-root)")
		return
	var raw_sheet := Image.load_from_file(root_path.path_join("spritesheet.png"))
	check(raw_sheet != null and raw_sheet.get_size() == Vector2i(224,224), "original sheet")
	if raw_sheet == null:
		return
	raw_sheet.convert(Image.FORMAT_RGBA8)
	image.convert(Image.FORMAT_RGBA8)
	var local_raw := Image.load_from_file(ProjectSettings.globalize_path(Atlas.PATH))
	check(local_raw != null and local_raw.get_size() == raw_sheet.get_size(), "local source sheet dimensions")
	if local_raw != null:
		local_raw.convert(Image.FORMAT_RGBA8)
		check(raw_sheet.get_data() == local_raw.get_data(), "local raw sheet pixels match original")
	check(raw_sheet.get_data() == image.get_data(), "imported local sheet pixels match original")
	var matched: Dictionary = {}
	for i: int in range(1,50):
		var original := Image.load_from_file(root_path.path_join("sprites/sprite%d.png" % i))
		if original == null:
			check(false, "individual sprite %d load" % i)
			continue
		original.convert(Image.FORMAT_RGBA8)
		var candidates: Array[int] = []
		for id: int in range(1,50):
			var cell := raw_sheet.get_region(Rect2i(atlas.region(source.enemy(id))))
			if original.get_size() == cell.get_size() and original.get_data() == cell.get_data():
				candidates.append(id)
		check(candidates.size() == 1 and not matched.has(candidates[0] if not candidates.is_empty() else -1), "individual sprite %d unique match %s" % [i,str(candidates)])
		if candidates.size() == 1:
			matched[candidates[0]] = i
	check(matched.size() == 49, "49 raw sprites correspond to atlas cells (name mapping not asserted)")

func _add_enemy(swarm: Enemies, species: int, uid: int, center: Vector2, size: int = 32) -> Unit:
	var stats := source.stats(species, int(swarm.director.stage.id), size, false)
	var unit := Unit.new(uid, 0, stats, size, false, center, 0.0)
	swarm.units[uid] = unit
	swarm.grid.put(uid, unit.bounds())
	return unit

func _formation_contract() -> void:
	# Synthetic packets use only valid existing catalog troops; no runtime
	# schedule or quantity changes. Exercise every actual row planner.
	var Director = preload("res://scripts/legion/spawn_director.gd")
	for form: String in ["M","W","V","L","R","H","G","X","Z"]:
		var d = Director.new()
		d.configure(source,BattlefieldDefinition.load_definition("winter"),16,501)
		var troops: Array[Dictionary] = [{"enemy_id":40,"size_px":32,"count":4,"enhanced":false},{"enemy_id":41,"size_px":64,"count":4,"enhanced":false},{"enemy_id":10,"size_px":32,"count":8,"enhanced":true},{"enemy_id":45,"size_px":64,"count":18,"enhanced":false},{"enemy_id":3,"size_px":32,"count":8,"enhanced":false}]
		d._reserve({"at":0,"formation":form},troops,false)
		var packet: Dictionary = d.pending[0]
		var seen := 0
		var prior_band := -1
		var good := true
		var left := false
		var right := false
		var support_centered := false
		var first_two_defensive := true
		var has_wedge := false
		var row_number := 0
		while int(packet.remaining)>0:
			d._next_row(packet)
			var row: Array = packet.row
			if row.is_empty():
				good=false
				break
			var band: int = d._row_band(row[0].troop,form)
			if form in ["L","R","H","X","Z"]:
				good=good and band>=prior_band
				for slot: Dictionary in row:
					good=good and d._row_band(slot.troop,form)==band
			if form=="Z" and row_number<2:
				first_two_defensive=first_two_defensive and band==0
			var previous_end := -INF
			for slot: Dictionary in row:
				var p: Vector2 = slot.position
				var half := float(slot.size)*0.5
				var gap := 12.0 if form=="G" else 4.0
				good=good and p.x-half>=0.0 and p.x+half<=2048.0 and p.x-half>=previous_end+gap-0.001
				previous_end=p.x+half
				left=left or int(slot.lane)==-1
				right=right or int(slot.lane)==1
				if int(slot.troop.enemy_id)==40 and form=="H":
					support_centered=support_centered or absf(p.x-1024.0)<128.0
				if form=="V" and absf(p.x-1024.0)<64.0:
					has_wedge=has_wedge or absf(p.y+half)<3.1
			seen+=row.size()
			packet.remaining=int(packet.remaining)-row.size()
			packet.row=[]
			prior_band=band
			row_number+=1
		check(good and seen==42,"formation "+form+" rows preserve counts, spacing and role order")
		if form in ["H","X","Z"]:
			check(left and right,"formation "+form+" both flanks")
		if form=="H":
			check(support_centered,"H support central rear")
		if form=="Z":
			check(first_two_defensive,"Z two defensive rows from existing roster")
		if form=="V":
			check(has_wedge,"V centered spearhead")
	var swarm := Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("spring"),1,501)
	swarm.director.ended=true
	var u := _add_enemy(swarm,3,10001,Vector2(512,200))
	u.group_id=99
	swarm.director.groups[99]={"state":"REFORM"}
	var walls: Array[Rect2]=[Rect2(460,180,24,80)]
	swarm._reform(u,walls)
	check(u.target_x>u.position.x,"reform rejects reserved left wall and chooses right vacancy")
	var assigned := u.target_x
	swarm._reform(u,walls)
	check(u.target_x==assigned,"reform keeps assigned lane until reached")
	for i: int in range(120):
		swarm._advance(u,Runtime.DT,false,-1.0,walls)
	check(swarm.grid.vacant(u.bounds(),u.uid) and not u.bounds().intersects(walls[0]) and u.position.y<=swarm.max_y(u)+0.001,"reform movement non-overlap and boundary")

func _moving_formation_contract() -> void:
	# Isolated first/repeated real schedule packets. Later events are consumed
	# without admission ONLY in this fixture; never a campaign/entry acceptance.
	var cases := {"M":[1,0],"W":[1,144],"V":[2,96],"L":[3,120],"R":[3,180],"H":[8,240],"G":[6,288],"X":[5,144],"Z":[16,613]}
	for form: String in cases:
		var stage_id: int = cases[form][0]
		var start: int = cases[form][1]
		var swarm := Enemies.new()
		swarm.configure(source,BattlefieldDefinition.load_definition(source.stage(stage_id).season),stage_id,501)
		var d := swarm.director
		d.schedule.drain_until(float(start)-Runtime.DT)
		d.request_until(float(start))
		d.schedule.drain_until(float(source.stage(stage_id).duration))
		var safe := true
		var moved := false
		var prior: Dictionary = {}
		for tick in range(720):
			swarm.step(float(start)+tick*Runtime.DT,Runtime.DT)
			var sample: Array = []
			for unit: Unit in swarm.units.values():
				var pos := unit.position
				safe = safe and swarm.grid.vacant(unit.bounds(),unit.uid) and unit.bounds().position.x>=-0.001 and unit.bounds().end.x<=swarm.world_width+0.001 and unit.position.y<=swarm.max_y(unit)+0.001
				if prior.has(unit.uid):
					moved = moved or pos.y>float(prior[unit.uid].y)+0.001
				prior[unit.uid]=pos
				if tick%120==0 or tick==719:
					sample.append([unit.uid,unit.species,unit.formation_row,unit.formation_lane,pos.x,pos.y,unit.size_px,unit.enhanced])
			if tick%120==0 or tick==719:
				print("LEGION_FORMATION_TRACE ",JSON.stringify({"fixture":"isolated_schedule_packet","seed":501,"stage":stage_id,"event_at":start,"form":form,"tick":tick+1,"requested":d.requested,"admitted":d.admitted,"entered":swarm.entered,"groups":d.groups,"units":sample}))
		check(safe and moved and d.requested>0 and swarm.entered>0,"moving "+form+" real packet advances without overlap or boundary violation")
		if form=="Z":
			var first: Array[int] = []
			var second: Array[int] = []
			for unit: Unit in swarm.units.values():
				if unit.species==45 and unit.formation_row==0:
					first.append(unit.uid)
				elif unit.species==45 and unit.formation_row==1:
					second.append(unit.uid)
			check(first.size()==16 and second.size()==16,"Z both real front rows actually admitted")
			if first.size()==16 and second.size()==16:
				var group_id: int = swarm.units[first[0]].group_id
				for uid: int in first:
					swarm.damage(uid,100000.0,"화염",true)
				var g: Dictionary = d.groups[group_id]
				check(g.state=="REFORM" and g.front.size()==16 and int(g.front_pending)==0,"Z first row lost, surviving second row remains front")
				for uid: int in second:
					swarm.damage(uid,100000.0,"화염",true)
				check(g.state=="BROKEN" and g.front.is_empty() and int(g.remaining)==158,"Z both rows lost, group breaks below half loss")
				print("LEGION_FORMATION_STATE ",JSON.stringify({"form":"Z","first_row_killed":16,"second_row_killed":16,"state":g.state,"remaining":g.remaining}))
		swarm.finish()
	# A capacity-limited isolated fixture exposes an incompletely admitted
	# first row. The production cap is not changed.
	var swarm := Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("spring"),1,501)
	var d := swarm.director
	d.cap=1
	swarm.step(0.0,Runtime.DT)
	var ids: Array = swarm.units.keys()
	check(ids.size()==1 and d.requested==8,"partial front fixture admits one of eight")
	if ids.size()==1:
		var group_id: int = swarm.units[ids[0]].group_id
		swarm.damage(int(ids[0]),100000.0,"화염",true)
		var group: Dictionary = d.groups[group_id]
		check(group.state=="REFORM" and int(group.front_pending)==7,"unadmitted front slots prevent premature collapse")
		swarm.step(Runtime.DT,Runtime.DT)
		check(group.front.size()==1 and int(group.front_pending)==6,"subsequent front admission tracked")
	swarm.finish()

func _s15_crossing_role_contract() -> void:
	# Original S15 segment 3: 46 spiders, 13 support and 78 ranged.
	# Actual scheduled packet, not fabricated troops.
	var swarm := Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("winter"),15,501)
	var d := swarm.director
	d.schedule.drain_until(360.0-Runtime.DT)
	d.request_until(360.0)
	d.schedule.drain_until(900.0)
	var previous: Dictionary = {}
	var advanced := false
	var roles_ok := true
	for tick in range(720):
		swarm.step(360.0+tick*Runtime.DT,Runtime.DT)
		for unit: Unit in swarm.units.values():
			roles_ok = roles_ok and ((unit.formation_lane!=0) if unit.species==48 else (unit.formation_lane==0))
			if unit.species==48 and previous.has(unit.uid):
				advanced = advanced or unit.position.y>float(previous[unit.uid].y)+0.001
			previous[unit.uid]=unit.position
	var left := 0
	var right := 0
	var holding := 0
	for unit: Unit in swarm.units.values():
		if unit.species==48:
			left += 1 if unit.formation_lane==-1 else 0
			right += 1 if unit.formation_lane==1 else 0
		else:
			holding += 1
	check(d.requested==137 and roles_ok and advanced and left>0 and right>0,"S15 X actual spiders advance from both flanks; support/ranged stay holding")
	print("LEGION_S15_X ",JSON.stringify({"seed":501,"ticks":720,"requested":d.requested,"entered":swarm.entered,"left_spiders":left,"right_spiders":right,"holding":holding}))
	var crossed_left: Dictionary = {}
	var crossed_right: Dictionary = {}
	var completed := 0
	var safe := true
	var center := swarm.world_width*0.5
	for tick in range(720,3600):
		swarm.step(360.0+tick*Runtime.DT,Runtime.DT)
		for unit: Unit in swarm.units.values():
			safe = safe and swarm.grid.vacant(unit.bounds(),unit.uid) and unit.position.y<=swarm.max_y(unit)+0.001
			if unit.formation_lane==-1 and unit.home_x<center and unit.position.x>center+unit.half():
				crossed_left[unit.uid]=true
			if unit.formation_lane==1 and unit.home_x>center and unit.position.x<center-unit.half():
				crossed_right[unit.uid]=true
	for unit: Unit in swarm.units.values():
		completed+=1 if unit.crossing_complete else 0
	print("LEGION_X_CROSS ",JSON.stringify({"left_crossed":crossed_left.size(),"right_crossed":crossed_right.size(),"completed":completed,"entered":swarm.entered,"safe":safe,"ticks":3600}))
	check(safe and crossed_left.size()>0 and crossed_right.size()>0,"S15 X both actual flank waves traverse center with no overlap")
	swarm.finish()

func _measurement_contract() -> void:
	var model := Model.new()
	var runtime := _runtime(model)
	var swarm := runtime.enemies
	var d := swarm.director
	d.diagnostic_enabled=true
	runtime.enemies.director.ended=true
	model.set_world_adapter(Callable())
	var unit := _add_enemy(swarm,1,10001,Vector2(256,-16))
	for i in range(60):
		runtime.step()
	var key := d.species_key(1,false)
	var hp := unit.hp
	swarm.damage(unit.uid,100000.0,"화염",true)
	var counts := d.diagnostic_counts
	check(float(counts.get(key+"/entered",0))==1.0 and float(counts.get(key+"/killed",0))==1.0 and absf(float(counts.get(key+"/damage_received",0))-hp)<0.001,"measurement species entry, kill, actual damage")
	check(absf(float(counts.get(key+"/killed_admitted_seconds",0))-1.0)<0.001 and float(counts.get(key+"/killed_field_seconds",0))>0.0,"measurement survival from admission and entry")
	var elite := Unit.new(10002,0,source.stats(1,1,32,true),32,true,Vector2(384,swarm.max_y(unit)),0.0)
	swarm.units[elite.uid]=elite
	swarm.grid.put(elite.uid,elite.bounds())
	elite.cooldown=0.0
	for i in range(30):
		runtime.step()
	var elite_key := d.species_key(1,true)
	check(float(counts.get(elite_key+"/attacks",0))==1.0 and float(counts.get(elite_key+"/castle_hits",0))==1.0 and absf(float(counts.get(elite_key+"/castle_raw_damage",0))-elite.attack_damage)<0.001,"measurement enhanced attack and actual castle arrival attribution")
	check(absf(float(counts.get("castle/hp_damage",0))-elite.attack_damage)<0.001,"measurement raw and net castle HP loss distinguished")
	runtime._finish(true)
	check(float(counts.get(elite_key+"/surviving_at_end",0))==1.0 and float(counts.get(elite_key+"/surviving_at_end_admitted_seconds",0))>0.0,"measurement living end population right censored")
	print("LEGION_MEASUREMENT ",JSON.stringify(counts))

func _ball_trajectory_contract() -> void:
	# V5 §9.16: prove the confirmed shield reflection, not the
	# undecided ordinary lower rebound. Isolate that candidate with LOWER_EXIT.
	var model := Model.new()
	model.activate("skill_tree")
	model.credit_coins(100000)
	var ready: bool = _reach(model,"wideShield") and model.equip_first("shield",int(model.snapshot().revision)).ok
	check(ready,"trajectory wideShield fixture acquisition")
	if not ready:
		return
	var runtime := Runtime.new()
	if not runtime.configure(source,BattlefieldDefinition.load_definition("spring"),1,model,501,Runtime.LOWER_EXIT):
		check(false,"trajectory shield fixture configuration")
		return
	runtime.start()
	model.activate("battle")
	var cast: Dictionary = model.cast(0,"shield",int(model.snapshot().revision))
	check(cast.ok,"trajectory actual wideShield cast")
	if not cast.ok:
		model.set_world_adapter(Callable())
		return
	runtime.enemies.director.ended=true
	var target := _add_enemy(runtime.enemies,9,10001,Vector2(512,200))
	target.position.y=runtime.enemies.max_y(target)
	runtime.enemies.grid.put(target.uid,target.bounds())
	runtime.set_aim(Vector2(512,200))
	var request := {"id":"","kind":"ball","source":"main","request_id":123456,"diameter":10.0,"damage":1.0,"base_damage":1.0,"speed":360.0,"lifetime":8.0,"pierce":0,"count":1,"effect":{}}
	var accepted := runtime.accept(request)
	check(accepted and runtime.balls.size()==1,"trajectory fixture actual launch acceptance")
	if not accepted:
		runtime.model.set_world_adapter(Callable())
		return
	var ball: Dictionary = runtime.balls[0]
	var initial_hp := target.hp
	var hit_ticks: Array[int] = []
	var prior_hp := initial_hp
	var bounded := true
	for tick in range(23):
		var before: Vector2 = ball.position
		var before_v: Vector2 = ball.velocity
		runtime._move_ball(ball,Runtime.DT)
		var pos: Vector2 = ball.position
		var vel: Vector2 = ball.velocity
		if target.hp<prior_hp:
			hit_ticks.append(tick+1)
			bounded = bounded and before_v.y<0.0 and vel.y>0.0 and is_equal_approx(prior_hp-target.hp,1.0)
		bounded = bounded and absf(pos.x-512.0)<0.001 and pos.y>=float(ball.radius)-0.001 and pos.y<=float(runtime.field.wall_top)-float(ball.radius)+0.001
		print("LEGION_BALL_TRACE ",JSON.stringify({"fixture":"active_wide_shield_swept_motion","ordinary_policy":"isolated_exit_candidate","seed":501,"tick":tick+1,"before":[before.x,before.y],"after":[pos.x,pos.y],"velocity_before":[before_v.x,before_v.y],"velocity_after":[vel.x,vel.y],"target_hp":target.hp,"bottom_rebounds":ball.bottom_rebounds,"dead":ball.dead}))
		prior_hp=target.hp
		if ball.dead:
			break
	check(bounded and hit_ticks.size()==2 and hit_ticks[0]==5 and is_equal_approx(initial_hp-target.hp,2.0),"trajectory two actual enemy hits reflect and apply damage once each")
	check(not ball.dead and int(ball.bottom_rebounds)==0,"trajectory confirmed shield return without ordinary rebound")
	runtime.model.set_world_adapter(Callable())

func _cannon_and_shield_span_contract() -> void:
	# V5 §12.5: one main, then two and four auxiliary sources.
	for count: int in [0,2,4]:
		var model := Model.new()
		model.activate("skill_tree")
		model.credit_coins(100000)
		var ready := true
		if count>0:
			ready = _reach(model,"aux")
		if count==4:
			ready = ready and _reach(model,"auxexpand")
		check(ready,"cannon acquisition %d auxiliaries" % count)
		if not ready:
			continue
		var runtime := _runtime(model)
		var origins := runtime.cannon_origins()
		var correct := origins.size()==count+1
		for i in range(count):
			correct = correct and origins[i+1]==runtime._origin(5.0,"aux_%d" % i)
		check(correct,"cannon renderer origins match actual %d auxiliaries" % count)
		model.tick(2.5)
		var aux_balls := 0
		var source_positions: Dictionary = {}
		for ball: Dictionary in runtime.balls:
			if is_equal_approx(float(ball.damage),float(model.value("attack"))*0.55):
				aux_balls += 1
				source_positions[ball.position]=true
		check(aux_balls==count and source_positions.size()==count,"actual V5 independent auxiliary volley %d" % count)
		model.set_world_adapter(Callable())
	var model := Model.new()
	model.activate("skill_tree")
	model.credit_coins(100000)
	var ready: bool = _reach(model,"wideShield") and model.equip_first("shield",int(model.snapshot().revision)).ok
	check(ready,"reflection span fixture acquisition")
	if not ready:
		return
	var runtime := _runtime(model)
	check(runtime.shield_reflection_span()==Vector2.ZERO,"inactive shield has no reflection span")
	var cast: Dictionary = model.cast(0,"shield",int(model.snapshot().revision))
	var span := runtime.shield_reflection_span()
	check(cast.ok and is_equal_approx(span.y-span.x,1024.0*0.16) and is_equal_approx((span.x+span.y)*0.5,512.0),"rank 1 shield actual span W times 0.16")
	model.apply_castle_damage(100.0)
	check(runtime.shield_reflection_span()==Vector2.ZERO,"depleted shield removes rendered reflection span")
	model.set_world_adapter(Callable())

func _hz_column_contract() -> void:
	var stage: Dictionary=source.stage(16)
	for segment: int in [2,4]:
		var swarm:=Enemies.new()
		swarm.configure(source,BattlefieldDefinition.load_definition("winter"),16,501)
		var d:=swarm.director
		d.z_two_front=true
		d.hz_columns=true
		var window: Dictionary=stage.segments[segment]
		var troops: Array[Dictionary]=[]
		var expected:=0
		var enhanced:=0
		for troop: Dictionary in window.troops:
			if not troop.once:
				troops.append(troop)
				expected+=int(troop.count)
				if troop.enhanced:
					enhanced+=int(troop.count)
		d._reserve({"at":int(window.start),"formation":window.formation},troops,false)
		var packet: Dictionary=d.pending[0]
		var count:=0
		var elites:=0
		var good:=true
		var previous_band:=-1
		var left:=false
		var right:=false
		var middle:=float(swarm.field.world_size.x)*0.5
		var defensive_rows:=0
		while int(packet.remaining)>0:
			d._next_row(packet)
			var row: Array=packet.row
			if row.is_empty():
				good=false
				break
			var band:=d._row_band(row[0].troop,String(window.formation))
			good=good and band>=previous_band
			previous_band=band
			if segment==4 and band==0:
				defensive_rows+=1
			var prior_end:=-INF
			for slot: Dictionary in row:
				var bounds:=d._slot_bounds(slot)
				good=good and bounds.position.x>=0.0 and bounds.end.x<=2048.001 and bounds.end.y<=0.001 and bounds.position.x>=prior_end+3.999
				good=good and d._row_band(slot.troop,String(window.formation))==band
				prior_end=bounds.end.x
				if segment==2 and band==0 or segment==4 and band==1:
					if int(slot.lane)==-1:
						left=true
						good=good and bounds.end.x<middle
					elif int(slot.lane)==1:
						right=true
						good=good and bounds.position.x>middle
					else:
						good=false
				if segment==2 and band==3:
					good=good and bounds.position.x>=middle-205.0 and bounds.end.x<=middle+205.0
				if bool(slot.troop.enhanced):
					elites+=1
			count+=row.size()
			packet.remaining=int(packet.remaining)-row.size()
			packet.row=[]
		check(good and count==expected and elites==enhanced,"HZ original packet roster, physical spacing and role order "+String(window.formation))
		check(left and right,"HZ dedicated outer columns "+String(window.formation))
		if segment==4:
			check(defensive_rows==2,"HZ retains Z two defensive rows")

func _spawn_reform_contract() -> void:
	var swarm:=Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("winter"),16,501)
	var d:=swarm.director
	var troops: Array[Dictionary]=[{"enemy_id":45,"size_px":64,"count":2,"enhanced":true}]
	d.requested=2
	d.requested_enhanced=2
	d._reserve({"at":0,"formation":"L"},troops,false)
	d.admit(swarm.units,swarm.grid,0.0)
	var outside:=swarm.units.size()==2
	for u: Unit in swarm.units.values():
		outside=outside and u.shield>0.0 and u.bounds().end.y<=0.0
	check(outside,"shielded spawn starts fully beyond entry line")
	d.ended=true
	swarm.step(0.0,Runtime.DT,true)
	check(swarm.entered==0 and swarm.enhanced_entered==0,"frozen shielded troops do not count as entry")
	swarm.step(Runtime.DT,Runtime.DT)
	check(swarm.entered==2 and swarm.enhanced_entered==2,"shielded troops count actual movement across entry")
	var reform:=Enemies.new()
	reform.configure(source,BattlefieldDefinition.load_definition("autumn"),9,501)
	reform.director.ended=true
	var unit:=_add_enemy(reform,29,10001,Vector2(512,100))
	unit.group_id=99
	reform.director.groups[99]={"state":"REFORM"}
	unit.target_x=552.0
	unit.age=0.6
	reform._reform(unit)
	var destination:=unit.target_x
	check(unit.reforming_lane and destination<512.0,"evasive offset does not suppress new reform assignment")
	var reached:=false
	for i: int in range(240):
		reform._advance(unit,Runtime.DT,false,-1.0,[])
		if absf(unit.position.x-destination)<=0.001:
			reached=true
			break
	check(reached and reform.grid.vacant(unit.bounds(),unit.uid),"evasive unit reaches actual reform lane without oscillation")
	reform._advance(unit,Runtime.DT,false,-1.0,[])
	check(not unit.reforming_lane,"normal evasive movement resumes after reaching assigned lane")
	var next:=_add_enemy(reform,29,10002,Vector2(900,100))
	next.group_id=99
	reform._reform(next)
	var old_target:=next.target_x
	var blocker:=_add_enemy(reform,3,10003,Vector2(old_target-16.0,100))
	reform._advance(next,Runtime.DT,false,-1.0,[])
	check(not next.reforming_lane and reform.grid.vacant(next.bounds(),next.uid) and reform.grid.vacant(blocker.bounds(),blocker.uid),"new obstacle releases invalid reform lane without overlap")

func _reform_completion_contract() -> void:
	# Controlled combat geometry: one of two original front shields dies.
	# An adjacent support has a clear swept route to surviving shield cover.
	var swarm := Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("winter"),16,501)
	var d := swarm.director
	d.ended=true
	var lost := _add_enemy(swarm,45,10001,Vector2(480,300))
	var cover := _add_enemy(swarm,45,10002,Vector2(548,300))
	var support := _add_enemy(swarm,40,10003,Vector2(512,220))
	var blocker := _add_enemy(swarm,3,10004,Vector2(620,252))
	var rear := _add_enemy(swarm,3,10005,Vector2(700,180))
	for unit: Unit in [lost,cover,support,blocker,rear]:
		unit.group_id=99
	d.groups[99]={"formation":"H","initial":5,"remaining":5,"pending":0,"state":"ADVANCE","front":[lost.uid,cover.uid],"front_lost":false,"front_pending":0}
	swarm.damage(lost.uid,100000.0,"화염",true)
	check(d.groups[99].state=="REFORM","reform actual partial front death starts state")
	# All subsequent movement is the actual tick loop, no coordinate writes.
	var assigned := false
	var finished := false
	var safe := true
	var obstacles: Array[Rect2]=[Rect2(496,236,32,32)]
	for tick in range(300):
		swarm.step(tick*Runtime.DT,Runtime.DT,false,-1.0,obstacles)
		assigned=assigned or (support.reforming_lane and absf(support.target_x-cover.position.x)<0.001)
		for unit: Unit in swarm.units.values():
			safe=safe and swarm.grid.vacant(unit.bounds(),unit.uid)
		if assigned and d.groups[99].state in ["ADVANCE","ENGAGE"]:
			finished=true
			break
	check(assigned and finished and safe and absf(support.position.x-cover.position.x)<0.01 and support.bounds().end.y<=cover.body().position.y,"reform completes actual cover lane and resumes with surviving shield ahead")
	# Killing a non-front member must not restart a settled partial loss.
	# Initial five, after two deaths three remain (>50%).
	swarm.damage(rear.uid,100000.0,"화염",true)
	check(d.groups[99].state in ["ADVANCE","ENGAGE"],"non-front death does not re-enter settled reform")
	swarm.damage(cover.uid,100000.0,"화염",true)
	check(d.groups[99].state=="BROKEN","reform still respects original collapse precedence")
	print("LEGION_REFORM_COMPLETE ",JSON.stringify({"assigned":assigned,"finished":finished,"safe":safe,"support_x":support.position.x,"cover_x":cover.position.x,"state":d.groups[99].state}))
	swarm.finish()

func _movement_budget_contract() -> void:
	var swarm:=Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("autumn"),9,501)
	swarm.director.ended=true
	var normal:=_add_enemy(swarm,3,10001,Vector2(200,100))
	var start:=normal.position
	swarm._advance(normal,Runtime.DT,false,-1.0,[])
	check(absf(normal.position.distance_to(start)-normal.movement_speed*Runtime.DT)<0.001 and normal.position.x==start.x,"straight movement retains catalogue speed")
	var evasive:=_add_enemy(swarm,29,10002,Vector2(512,100))
	evasive.target_x=592.0
	evasive.age=0.6
	start=evasive.position
	swarm._advance(evasive,Runtime.DT,false,-1.0,[])
	var displacement:=evasive.position-start
	check(displacement.x>0.0 and displacement.y>0.0 and absf(displacement.length()-evasive.movement_speed*Runtime.DT)<0.001,"evasion shares one catalogue speed across axes")
	evasive.speed_bonus=0.15
	evasive.apply_slow(0.2,2.0,0.0)
	start=evasive.position
	swarm._advance(evasive,Runtime.DT,false,-1.0,[])
	check(absf(evasive.position.distance_to(start)-evasive.movement_speed*1.15*0.8*Runtime.DT)<0.001,"slow and aura apply to shared movement budget")
	var blocked:=_add_enemy(swarm,3,10003,Vector2(850,100))
	var blocker:=_add_enemy(swarm,3,10004,Vector2(882,100))
	blocked.target_x=950.0
	start=blocked.position
	swarm._advance(blocked,Runtime.DT,false,-1.0,[])
	check(is_equal_approx(blocked.position.x,start.x) and absf(blocked.position.y-start.y-blocked.movement_speed*Runtime.DT)<0.001 and swarm.grid.vacant(blocked.bounds(),blocked.uid) and swarm.grid.vacant(blocker.bounds(),blocker.uid),"blocked lateral move preserves legal forward motion")

func _periodic_and_cleanup_contract() -> void:
	var model := Model.new()
	var runtime := _runtime(model)
	runtime.enemies.director.ended=true
	var u := _add_enemy(runtime.enemies,9,10001,Vector2(512,160))
	var hp := u.hp
	runtime._burn(u,2.0,2.0,0.5,"firefrag")
	for i: int in range(31):
		runtime.step()
	check(is_equal_approx(hp-u.hp,2.0) and is_equal_approx(float(runtime.damage_by_skill.get("firefrag",0.0)),2.0),"periodic damage attributed once to actual skill")
	runtime._finish(true)
	check(runtime.enemies.units.is_empty() and runtime.enemies.grid.query(Rect2(0,0,1024,480)).is_empty() and runtime.enemies.director.groups.is_empty(),"end clears active enemies and collision index")
	model.set_world_adapter(Callable())

func _species() -> void:
	for id: int in range(1,50):
		var swarm := Enemies.new()
		var stage := int(source.enemy(id).first_stage)
		var field := BattlefieldDefinition.load_definition(source.stage(stage).season)
		swarm.configure(source, field, stage, 501)
		var unit := _add_enemy(swarm, id, 10001, Vector2(320.0,100.0))
		var a: Dictionary = unit.data.action
		var ok := unit.hp > 0.0 and float(unit.data.speed) > 0.0
		var element := String(unit.data.resistance) if unit.data.resistance != "없음" else "물리"
		var applied := swarm.damage(unit.uid, 1.0, element, false)
		ok = ok and is_equal_approx(applied, 0.7 if unit.data.resistance != "없음" else 1.0)
		if a.has("shield_ratio"):
			var shield_before := unit.shield
			swarm.damage(unit.uid, 1.0, "얼음", true)
			ok = ok and unit.shield < shield_before and shield_before == unit.max_hp * float(a.shield_ratio)
		if a.has("barrier_ratio"):
			ok = ok and unit.barrier < unit.max_hp * float(a.barrier_ratio)
		if a.has("charge_period"):
			unit.age = 0.1
			ok = ok and swarm._charge_multiplier(unit) == 0.0
			unit.age = float(a.charge_warning) + 0.1
			ok = ok and is_equal_approx(swarm._charge_multiplier(unit),1.6)
		if a.has("rage_threshold"):
			unit.hp = unit.max_hp * 0.5
			ok = ok and is_equal_approx(swarm._charge_multiplier(unit),1.2)
		if unit.data.role == "회피":
			unit.age = 0.6
			ok = ok and not is_equal_approx(swarm._lateral(unit),unit.target_x)
		if a.attack_kind == "support" or a.has("support_period"):
			var ally := _add_enemy(swarm, 3, 10002, Vector2(368.0,100.0))
			ally.hp = ally.max_hp * 0.5
			unit.hp = unit.max_hp * 0.5
			swarm._auras()
			if a.has("attack_bonus"):
				ok = ok and is_equal_approx(ally.attack_bonus,float(a.attack_bonus))
			if a.has("speed_bonus"):
				ok = ok and is_equal_approx(ally.speed_bonus,float(a.speed_bonus))
			if a.has("damage_reduction"):
				ok = ok and is_equal_approx(ally.reduction,float(a.damage_reduction))
			if a.has("support_period"):
				swarm._support(unit,3.0,{}, {})
				if a.has("self_heal_ratio"):
					ok = ok and is_equal_approx(unit.hp,unit.max_hp * 0.53)
				if a.has("heal_ratio"):
					ok = ok and is_equal_approx(ally.hp,ally.max_hp * 0.55)
				if a.has("grant_barrier"):
					ok = ok and is_equal_approx(ally.barrier,ally.max_hp * 0.15)
			swarm.damage(unit.uid,100000.0,"화염",true)
			swarm._auras()
			ok = ok and ally.attack_bonus == 0.0 and ally.speed_bonus == 0.0 and ally.reduction == 0.0
		else:
			unit.position.y = swarm.max_y(unit)
			swarm.grid.put(unit.uid,unit.bounds())
			unit.cooldown = 0.0
			swarm._attack(unit,Runtime.DT)
			ok = ok and unit.attacking
			swarm._attack(unit,3.0)
			if a.attack_kind == "ranged":
				var damage := 0.0
				for shot: Dictionary in swarm.outgoing:
					damage += float(shot.damage)
				ok = ok and swarm.outgoing.size() == int(a.get("shots",1)) and is_equal_approx(damage,float(unit.data.damage) * float(a.get("volley_scale",1.0)))
			else:
				ok = ok and swarm.melee_damage.size() == 1 and is_equal_approx(swarm.melee_damage[0],float(unit.data.damage))
		check(ok,"species %02d %s action" % [id,String(unit.data.name)])

func _species_tick_contract() -> void:
	# 49 independent, real catalogue instances using Runtime.step().
	# No wave/time skip, no direct attack calls, no forced success.
	# No player fire in this isolated enemy-behaviour fixture.
	for id: int in range(1,50):
		var stage_id: int = int(source.enemy(id).first_stage)
		var model := Model.new()
		var runtime := _runtime(model,stage_id)
		var swarm := runtime.enemies
		swarm.director.ended=true
		model.set_world_adapter(Callable())
		var x := float(runtime.field.world_size.x)*0.5
		var unit := _add_enemy(swarm,id,10001,Vector2(x,-16.0))
		var a: Dictionary = unit.action
		var ally: Unit = null
		var needs_ally := unit.attack_kind=="support"
		if needs_ally:
			ally = _add_enemy(swarm,3,10002,Vector2(x+48.0,-16.0))
			ally.hp=ally.max_hp*0.5
		if id in [24,26]:
			unit.hp=unit.max_hp*0.5
		var initial_hp: float = float(model.snapshot().hp)
		var entered_tick := -1
		var warning_tick := -1
		var shot_tick := -1
		var damage_tick := -1
		var effect_tick := -1
		var charge_pause := false
		var charge_move := false
		var rage_move := false
		var lateral_move := false
		var bounded := true
		var expected_damage := unit.attack_damage*float(a.get("volley_scale",1.0))
		var hit_hp := initial_hp
		for tick in range(7200):
			var before := unit.position
			runtime.step()
			bounded = bounded and unit.position.y<=swarm.max_y(unit)+0.001 and swarm.grid.vacant(unit.bounds(),unit.uid)
			if unit.entered_field and entered_tick<0:
				entered_tick=tick+1
			if unit.attacking and warning_tick<0:
				warning_tick=tick+1
			if runtime.shots_fired>0 and shot_tick<0:
				shot_tick=tick+1
			if float(model.snapshot().hp)<initial_hp and damage_tick<0:
				damage_tick=tick+1
				hit_hp=float(model.snapshot().hp)
			if id==26 and unit.hp>unit.max_hp*0.5 and effect_tick<0:
				effect_tick=tick+1
			if needs_ally and effect_tick<0:
				if ally.hp>ally.max_hp*0.5 or ally.barrier>0.0 or ally.attack_bonus>0.0 or ally.speed_bonus>0.0 or ally.reduction>0.0:
					effect_tick=tick+1
			if unit.charge_period>0.0 and unit.position.y<swarm.max_y(unit)-1.0:
				var phase := fposmod(unit.age+unit.phase,unit.charge_period)
				charge_pause = charge_pause or (phase<unit.charge_warning and unit.position.is_equal_approx(before))
				charge_move = charge_move or (phase>=unit.charge_warning and phase<unit.charge_warning+unit.charge_duration and unit.position.y-before.y>unit.movement_speed*Runtime.DT+0.0001)
			if id==24 and unit.position.y<swarm.max_y(unit)-1.0:
				rage_move = rage_move or absf(unit.position.y-before.y-unit.movement_speed*Runtime.DT*1.2)<0.001
			lateral_move = lateral_move or absf(unit.position.x-x)>1.0
			if needs_ally:
				if effect_tick>0 and entered_tick>0:
					break
			elif damage_tick>0 and (id!=26 or effect_tick>0):
				# Observe the whole initial ranged volley, not just its first shot.
				if runtime.shots.is_empty():
					break
		var correct := bounded and entered_tick>0
		if needs_ally:
			correct = correct and effect_tick>0 and runtime.shots_fired==0 and warning_tick<0
		else:
			correct = correct and warning_tick>entered_tick and damage_tick>warning_tick
			if unit.attack_kind=="ranged":
				correct = correct and shot_tick>warning_tick and damage_tick>shot_tick and runtime.shots_fired==int(a.get("shots",1)) and absf(initial_hp-float(model.snapshot().hp)-expected_damage)<0.001
				if a.has("warning"):
					correct = correct and absf(float(shot_tick-warning_tick)*Runtime.DT-float(a.warning))<=Runtime.DT+0.001
			else:
				correct = correct and runtime.shots_fired==0 and absf(initial_hp-hit_hp-expected_damage)<0.001
		if unit.charge_period>0.0:
			correct = correct and charge_pause and charge_move
		if unit.data.role=="회피":
			correct = correct and lateral_move
		if id==26:
			correct = correct and effect_tick>0
		if id==24:
			correct = correct and rage_move
		print("LEGION_SPECIES_TICK ",JSON.stringify({"id":id,"stage":stage_id,"seed":501,"kind":unit.attack_kind,"entered_tick":entered_tick,"warning_tick":warning_tick,"shot_tick":shot_tick,"damage_tick":damage_tick,"support_tick":effect_tick,"shots":runtime.shots_fired,"hp_damage":initial_hp-float(model.snapshot().hp),"charge_pause":charge_pause,"charge_move":charge_move,"rage_move":rage_move,"lateral":lateral_move,"pass":correct}))
		check(correct,"species %02d actual tick approach and attack/support" % id)
		swarm.finish()

func _spawn() -> void:
	var swarm := Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("spring"),1,501)
	for tick: int in range(720):
		swarm.step(float(tick) * Runtime.DT,Runtime.DT)
	check(swarm.director.requested == 8 and swarm.director.admitted == 8 and swarm.director.remaining() == 0,"S01 first packet admission")
	var good := true
	for unit: Unit in swarm.units.values():
		good = good and swarm.grid.vacant(unit.bounds(),unit.uid) and unit.bounds().end.y <= 416.001
	check(good,"packet non-overlap and launch exclusion")
	var ids: Array = swarm.units.keys()
	for i: int in range(4):
		swarm.damage(int(ids[i]),100000.0,"물리",true)
	var broken := false
	for group: Dictionary in swarm.director.groups.values():
		broken = broken or group.state == "BROKEN"
	check(broken and swarm.kills == 4,"half loss enters BROKEN")
	swarm.finish()
	check(swarm.director.requested == swarm.director.admitted + swarm.director.expired and swarm.director.pending.is_empty(),"finish accounting")

func _row_admission_contract() -> void:
	for available: bool in [false, true]:
		var swarm := Enemies.new()
		swarm.configure(source, BattlefieldDefinition.load_definition("spring"), 1, 501)
		var d := swarm.director
		d.admit_free_slots = available
		d.diagnostic_enabled = true
		var troops: Array[Dictionary] = [{"enemy_id":3,"size_px":32,"count":15,"enhanced":false}]
		d.requested = 15
		d._reserve({"at":0,"formation":"M"}, troops, false)
		var packet: Dictionary = d.pending[0]
		d._next_row(packet)
		var row_count: int = packet.row.size()
		var head: Vector2 = packet.row[0].position
		var blocker := _add_enemy(swarm, 3, 10001, head)
		d.admit(swarm.units, swarm.grid, 0.0)
		var expected := row_count - 1 if available else 0
		check(d.admitted == expected and d.remaining() == 15 - expected and int(packet.row_index) == 1 and packet.row[0].position == head, "row head blocked policy " + str(available))
		check(int(d.diagnostic_counts.get("spawn/admitted_after_blocked_slot",0)) == expected, "row vacancy trace " + str(available))
		var non_overlap := true
		for unit: Unit in swarm.units.values():
			non_overlap = non_overlap and swarm.grid.vacant(unit.bounds(),unit.uid)
		check(non_overlap, "partial row non-overlap " + str(available))
		swarm.grid.erase(blocker.uid)
		swarm.units.erase(blocker.uid)
		# The cap is enforced even when the formerly blocked slot becomes free.
		d.cap = swarm.units.size() + 1
		d.admit(swarm.units,swarm.grid,1.0)
		check(d.admitted == expected + 1 and swarm.units.size() == d.cap, "row admission respects cap " + str(available))
		# Clear only the synthetic fixture to exercise the reserved next row.
		d.cap = 100
		for i: int in range(3):
			swarm.units.clear()
			swarm.grid.clear()
			d.admit(swarm.units,swarm.grid,2.0 + float(i))
		check(d.requested == 15 and d.admitted == 15 and d.remaining() == 0 and d.pending.is_empty(), "row admission accounting " + str(available))

func _lane_admission_contract() -> void:
	var swarm := Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("winter"),16,501)
	var d := swarm.director
	d.lane_rows=true
	var troop := {"enemy_id":3,"size_px":32,"count":4,"enhanced":false}
	var troops: Array[Dictionary]=[troop]
	d.requested=4
	d._reserve({"at":0,"formation":"M"},troops,false)
	# Explicit two-row fixture: one shared lane and two disjoint lanes.
	# Run actual admission, collision index, cap and accounting.
	var packet: Dictionary=d.pending[0]
	packet.item=1
	packet.row_index=2
	var slots: Array[Dictionary]=[]
	for x: float in [100.0,300.0,100.0,500.0]:
		slots.append({"troop":troop,"position":Vector2(x,-16.0),"size":32.0,"lane":0})
	packet["lane_queue"]=[{"index":0,"slots":[slots[0],slots[1]]},{"index":1,"slots":[slots[2],slots[3]]}]
	var blocker:=_add_enemy(swarm,3,10001,Vector2(100,-16))
	d.cap=3
	d.admit(swarm.units,swarm.grid,0.0)
	check(d.admitted==2 and swarm.units.size()==3 and d.remaining()==2,"lane candidate disjoint rows advance under cap")
	check(swarm.units.has(1) and swarm.units.has(2) and swarm.units[1].formation_row==0 and swarm.units[2].formation_row==1 and swarm.units[2].position.x==500.0,"lane candidate preserves preceding shared-lane reservation")
	swarm.grid.erase(blocker.uid)
	swarm.units.erase(blocker.uid)
	d.cap=100
	d.admit(swarm.units,swarm.grid,1.0)
	check(d.admitted==3 and swarm.units[3].formation_row==0 and d.remaining()==1,"lane candidate admits shared-lane predecessor first")
	swarm.units[3].position.y=20.0
	swarm.grid.put(3,swarm.units[3].bounds())
	d.admit(swarm.units,swarm.grid,2.0)
	check(d.admitted==4 and d.remaining()==0 and d.pending.is_empty() and swarm.units[4].formation_row==1,"lane candidate drains exact roster when predecessor clears")
	var valid:=true
	for unit: Unit in swarm.units.values():
		valid=valid and swarm.grid.vacant(unit.bounds(),unit.uid)
	check(valid,"lane candidate actual nonoverlap")

func _z_stream_contract() -> void:
	var swarm:=Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("winter"),16,501)
	var d:=swarm.director
	d.lane_rows=true
	d.z_stream_rows=true
	d.diagnostic_enabled=true
	var first_troop:={"enemy_id":3,"size_px":32,"count":1,"enhanced":true}
	var next_troop:={"enemy_id":3,"size_px":32,"count":2,"enhanced":false}
	var first_roster: Array[Dictionary]=[first_troop]
	var next_roster: Array[Dictionary]=[next_troop]
	d.requested=3
	d.requested_enhanced=1
	d._reserve({"at":0,"formation":"Z"},first_roster,true)
	d._reserve({"at":16,"formation":"Z"},next_roster,false)
	var first: Dictionary=d.pending[0]
	var next: Dictionary=d.pending[1]
	first.item=1
	first.row_index=1
	first["lane_queue"]=[{"index":0,"slots":[{"troop":first_troop,"position":Vector2(100,-16),"size":32.0,"lane":-1}]}]
	next.item=1
	next.row_index=1
	next["lane_queue"]=[{"index":0,"slots":[{"troop":next_troop,"position":Vector2(100,-16),"size":32.0,"lane":-1},{"troop":next_troop,"position":Vector2(500,-16),"size":32.0,"lane":0}]}]
	var blocker:=_add_enemy(swarm,3,10001,Vector2(100,-16))
	d.admit(swarm.units,swarm.grid,16.0)
	check(d.admitted==0 and d.remaining()==3,"Z stream cannot bypass priority packet")
	# Same physical fixture but now both packets are regular.
	first.priority=false
	d.cap=2
	d.admit(swarm.units,swarm.grid,16.0)
	check(d.admitted==1 and d.remaining()==2 and swarm.units.size()==2 and swarm.units[1].group_id==int(next.id) and swarm.units[1].position.x==500.0,"Z stream admits only disjoint later slot under cap")
	check(d.admitted_enhanced==0 and int(d.diagnostic_counts.get("spawn/z_later_packet",0))==1,"Z stream preserves same-lane enhanced predecessor and counts later entry")
	swarm.grid.erase(blocker.uid)
	swarm.units.erase(blocker.uid)
	d.cap=100
	d.admit(swarm.units,swarm.grid,17.0)
	check(d.admitted==2 and d.admitted_enhanced==1 and swarm.units[2].group_id==int(first.id) and d.pending.size()==1,"Z stream admits predecessor before same-lane successor")
	swarm.units[2].position.y=21.0
	swarm.grid.put(2,swarm.units[2].bounds())
	d.admit(swarm.units,swarm.grid,18.0)
	check(d.admitted==3 and d.remaining()==0 and d.pending.is_empty() and swarm.units[3].group_id==int(next.id),"Z stream exact roster completion")
	var good:=true
	for u: Unit in swarm.units.values():
		good=good and swarm.grid.vacant(u.bounds(),u.uid)
	check(good,"Z stream has no physical overlap")

func _staged_row_contract() -> void:
	var swarm := Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("spring"),1,501)
	var d := swarm.director
	d.staging_depth=110.0
	d.cap=15
	d.diagnostic_enabled=true
	var troops: Array[Dictionary]=[{"enemy_id":3,"size_px":32,"count":60,"enhanced":false}]
	d.requested=60
	d._reserve({"at":0,"formation":"M"},troops,false)
	d.admit(swarm.units,swarm.grid,0.0)
	check(d.admitted==15 and d.remaining()==45,"physical staging respects active cap")
	d.cap=250
	d.admit(swarm.units,swarm.grid,0.0)
	var valid:=true
	var row_front: Dictionary={}
	var row_rear: Dictionary={}
	for unit: Unit in swarm.units.values():
		var b:=unit.bounds()
		valid=valid and b.position.y>=-110.001 and b.end.y<=0.0 and swarm.grid.vacant(b,unit.uid)
		row_front[unit.formation_row]=maxf(float(row_front.get(unit.formation_row,-INF)),b.end.y)
		row_rear[unit.formation_row]=minf(float(row_rear.get(unit.formation_row,INF)),b.position.y)
	for row: int in row_front:
		if row>0:
			valid=valid and float(row_front[row])<=float(row_rear[row-1])-3.999
	check(valid and row_front.size()>=2,"staged rows preserve physical spacing and depth")
	var prior:=d.admitted
	d.admit(swarm.units,swarm.grid,0.0)
	check(d.admitted==prior and d.remaining()==60-prior and int(d.diagnostic_counts.get("spawn/staging_depth_ticks",0))>0,"depth limit retains pending requests")
	swarm.units.clear()
	swarm.grid.clear()
	for i: int in range(4):
		d.admit(swarm.units,swarm.grid,1.0+float(i))
		swarm.units.clear()
		swarm.grid.clear()
	check(d.admitted==60 and d.remaining()==0,"staging drains original roster exactly once")
	d.finish()
	var entrant:=_add_enemy(swarm,3,10001,Vector2(512,-17))
	swarm.step(0.0,Runtime.DT,true)
	check(swarm.entered==0 and not entrant.entered_field,"offscreen physical instance is not field entry")
	entrant.position.y=-15.0
	swarm.grid.put(entrant.uid,entrant.bounds())
	swarm.step(Runtime.DT,Runtime.DT,true)
	check(swarm.entered==1 and entrant.entered_field,"first bounds overlap counted as entry")
	entrant.position.y=-17.0
	swarm.grid.put(entrant.uid,entrant.bounds())
	swarm.step(2.0*Runtime.DT,Runtime.DT,true)
	entrant.position.y=-15.0
	swarm.grid.put(entrant.uid,entrant.bounds())
	swarm.step(3.0*Runtime.DT,Runtime.DT,true)
	check(swarm.entered==1,"return across entry line cannot double count")

func _z_two_front_contract() -> void:
	var swarm := Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("winter"),16,501)
	var d := swarm.director
	d.z_two_front=true
	var troops: Array[Dictionary]=[]
	for troop: Dictionary in source.stage(16).segments[4].troops:
		if not troop.once:
			troops.append(troop)
	d._reserve({"at":743,"formation":"Z"},troops,false)
	var packet: Dictionary=d.pending[0]
	var total:=0
	var front_sizes: Array[int]=[]
	var flank_count:=0
	var flank_left:=0
	var flank_right:=0
	var previous_band:=-1
	var valid:=true
	while int(packet.remaining)>0:
		d._next_row(packet)
		var row: Array=packet.row
		if row.is_empty():
			valid=false
			break
		var band:=d._row_band(row[0].troop,"Z")
		valid=valid and band>=previous_band
		previous_band=band
		if band==0:
			front_sizes.append(row.size())
		var prior_end:=0.0
		for slot: Dictionary in row:
			var left:=float(slot.position.x)-float(slot.size)*0.5
			var right:=float(slot.position.x)+float(slot.size)*0.5
			valid=valid and left>=prior_end-0.001 and right<=2048.001 and d._row_band(slot.troop,"Z")==band
			prior_end=right
			if band==0:
				valid=valid and int(slot.troop.enemy_id)==45
			if band==1 and int(slot.troop.enemy_id)==48:
				flank_count+=1
				if int(slot.lane)==-1:
					flank_left+=1
				if int(slot.lane)==1:
					flank_right+=1
		total+=row.size()
		packet.remaining=int(packet.remaining)-row.size()
		packet.row=[]
	check(valid and total==190,"Z candidate original packet roster and nonoverlap")
	check(front_sizes==[16,16],"Z candidate two sixteen-unit shield rows")
	check(flank_count==32 and flank_left>0 and flank_right>0,"Z candidate enhanced heavy melee on both flanks")

func _z_product_flank_contract() -> void:
	# Use the unchanged final-stage repeated roster and product defaults.
	var swarm := Enemies.new()
	swarm.configure(source,BattlefieldDefinition.load_definition("winter"),16,501)
	var d := swarm.director
	var troops: Array[Dictionary] = []
	for troop: Dictionary in source.stage(16).segments[4].troops:
		if not troop.once:
			troops.append(troop)
	d._reserve({"at":743,"formation":"Z"},troops,false)
	var packet: Dictionary = d.pending[0]
	var left := 0
	var right := 0
	var shield_count := 0
	var defensive_rows: Array[int] = []
	var seen := 0
	var correct := true
	while int(packet.remaining)>0:
		d._next_row(packet)
		var row: Array = packet.row
		if row.is_empty():
			correct = false
			break
		var row_defenders := 0
		for slot: Dictionary in row:
			var troop: Dictionary = slot.troop
			if int(troop.enemy_id)==48 and bool(troop.enhanced):
				correct = correct and d._row_band(troop,"Z")==1 and int(slot.lane)!=0
				left += 1 if int(slot.lane)==-1 else 0
				right += 1 if int(slot.lane)==1 else 0
			if int(troop.enemy_id)==45:
				correct = correct and d._row_band(troop,"Z")==0 and int(slot.lane)==0
				shield_count += 1
				row_defenders += 1
		if row_defenders > 0:
			defensive_rows.append(row_defenders)
		seen += row.size()
		packet.remaining = int(packet.remaining)-row.size()
		packet.row = []
	check(not d.z_two_front and not d.hz_columns and correct and seen==190,"Z product default roster and defensive/flank role separation")
	check(left>0 and right>0 and left+right==32 and shield_count==32,"Z product enhanced 48 on both flanks; 45 remains defensive")
	check(defensive_rows == [16,16],"Z product two real defensive rows")

func _reach(model: Model, id: String, visiting: Array = []) -> bool:
	if model.rank(id) > 0:
		return true
	if id in visiting:
		return false
	var data := model.definition(id)
	var next: Array = visiting + [id]
	for parent: String in data.req:
		if not _reach(model,parent,next):
			return false
	if not data.owners.is_empty():
		var owner := false
		for parent: String in data.owners:
			if _reach(model,parent,next):
				owner = true
				break
		if not owner:
			return false
	return bool(model.buy_rank(id,int(model.snapshot().revision)).ok)

func _runtime(model: Model, id: int = 1) -> Runtime:
	var runtime := Runtime.new()
	var field := BattlefieldDefinition.load_definition(source.stage(id).season)
	if not runtime.configure(source,field,id,model,501):
		return null
	runtime.start()
	model.activate("battle")
	return runtime

func _front_sort_contract() -> void:
	var swarm := Enemies.new()
	swarm.configure(source, BattlefieldDefinition.load_definition("winter"), 16, 501)
	var random := RandomNumberGenerator.new()
	random.seed = 501
	var ids: Array[int] = []
	var expected: Array[Unit] = []
	# Mixed sizes, shields, negative spawn positions and equal front edges.
	# The fixture is for sort only, so spatial insertion is unnecessary.
	for i: int in range(1600):
		var species := 14 if i % 3 == 0 else 37
		var size := 32 * (1 + i % 5)
		var uid := 100000 + i * 3
		var center := Vector2(1024.0, random.randf_range(-160.0, 820.0))
		var unit := Unit.new(uid, 0, source.stats(species,16,size,false), size,false,center,0.0)
		if i % 7 == 0:
			unit.position.y = 160.0 - unit.bottom()
		swarm.units[uid] = unit
		ids.append(uid)
		expected.append(unit)
	expected.sort_custom(swarm._front_order)
	var actual := swarm._movement_order(ids)
	check(actual == expected, "packed movement order equals exact front/UID reference at 1600 entities")
	swarm.units.erase(ids[17])
	expected.erase(expected.filter(func(u: Unit) -> bool: return u.uid == ids[17])[0])
	check(swarm._movement_order(ids) == expected, "packed movement order ignores removed entity")

func _grid_aura_contract() -> void:
	var swarm := Enemies.new()
	swarm.configure(source, BattlefieldDefinition.load_definition("winter"), 16, 501)
	var grid := swarm.grid
	# These rectangles overlap a cell boundary by less than the old 0.001px epsilon.
	var sliver := Rect2(32.0, 0.0, 32.0005, 32.0)
	grid.put(1, sliver)
	check(not grid.vacant(Rect2(64.0, 0.0, 1.0, 1.0)), "sub-millipixel positive cell overlap detected")
	check(grid.query(Rect2(64.0, 0.0, 1.0, 1.0)) == [1], "query includes positive boundary sliver")
	grid.clear()
	grid.put(1, Rect2(-96.0, -32.0, 32.0005, 32.0))
	check(not grid.vacant(Rect2(-64.0, -16.0, 1.0, 1.0)), "sub-millipixel negative cell overlap detected")
	grid.clear()
	grid.put(1, Rect2(64.0, 0.0, 32.0, 32.0))
	check(grid.vacant(Rect2(32.0, 0.0, 32.0, 32.0)), "touching cell edges not overlap")
	check(is_zero_approx(grid.clip_axis(Rect2(32.0, 0.0, 32.0, 32.0), 0.0005, 0, -1, [])), "short sweep cannot cross occupied cell edge")
	grid.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 735
	var species := [3, 14, 33, 34, 42, 46, 40]
	for i: int in range(350):
		var x := float(i % 25) * 44.0 + 32.0
		var y := floorf(float(i) / 25.0) * 44.0 - 64.0
		_add_enemy(swarm, species[i % species.size()], 10000 + i, Vector2(x,y) + Vector2(rng.randf_range(-2,2),rng.randf_range(-2,2)))
	# Compare optimized support coverage with all-pairs radius and max rules.
	var matches := true
	for pass_index: int in range(2):
		swarm._auras()
		for target: Unit in swarm.units.values():
			var expected := Vector3.ZERO
			for aura: Unit in swarm.units.values():
				if aura.uid == target.uid or not aura.has_aura or aura.position.y < 0.0 or not aura.alive():
					continue
				if target.position.distance_squared_to(aura.position) <= aura.aura_radius * aura.aura_radius:
					expected = expected.max(Vector3(aura.aura_attack,aura.aura_speed,aura.aura_reduction))
			matches = matches and expected.is_equal_approx(Vector3(target.attack_bonus,target.speed_bonus,target.reduction))
		# No cross-tick caching: remove sources and move survivors between cells.
		if pass_index == 0:
			for id: int in range(10000,10050):
				swarm.damage(id,100000.0,"물리",false)
			for unit: Unit in swarm.units.values():
				unit.position += Vector2(64.0,32.0)
				swarm.grid.put(unit.uid,unit.bounds())
	check(matches, "cached aura candidates equal all-pairs reference before and after move/death")

func _skills() -> void:
	for id: String in ACTIVE:
		var model := Model.new()
		model.activate("skill_tree")
		model.credit_coins(100000)
		if not _reach(model,id) or not model.equip_first(id,int(model.snapshot().revision)).ok:
			check(false,"V5 unlock/equip " + id)
			continue
		var runtime := _runtime(model)
		var target: Unit = null
		if not id in ["shield","wallUnlock","blockade","frontstop"]:
			target = _add_enemy(runtime.enemies,37,10001,Vector2(512,355))
			runtime.set_aim(target.position)
		var result := model.cast(0,id,int(model.snapshot().revision))
		var ok: bool = bool(result.ok) and model.snapshot().cooldowns.has(id)
		if id == "wallUnlock":
			ok = ok and runtime.walls.size() == 1 and runtime._wall_rects().is_empty()
		elif id in ["shield","blockade","frontstop"]:
			ok = ok and runtime._active(id)
		else:
			ok = ok and runtime.balls.size() == 1 and runtime.balls[0].id == id and runtime.field.launch_zone_rect().has_point(runtime.balls[0].position)
			for i: int in range(32):
				runtime.step()
			ok = ok and float(runtime.damage_by_skill.get(id,0.0)) > 0.0
		check(ok,"V5 actual cast " + id)
		model.set_world_adapter(Callable())

func _effect_coefficients() -> void:
	for id: String in ["fire", "firefrag", "chainbomb", "shield"]:
		var model := Model.new()
		model.activate("skill_tree")
		model.credit_coins(100000)
		var unlocked: bool = _reach(model, id) and model.equip_first(id, int(model.snapshot().revision)).ok
		check(unlocked, "effect fixture unlock " + id)
		if not unlocked:
			continue
		var runtime := _runtime(model)
		var target := _add_enemy(runtime.enemies, 9, 10001, Vector2(512, 355))
		var cast: Dictionary = model.cast(0, id, int(model.snapshot().revision))
		check(bool(cast.ok), "effect fixture cast " + id)
		if not cast.ok:
			model.set_world_adapter(Callable())
			continue
		if id == "shield":
			var probe := {"position": Vector2(float(runtime.field.world_size.x) * 0.5, float(runtime.field.wall_top) - 20.0), "radius": 5.0, "contacts": {}, "bottom_rebounds": 1}
			check(runtime._collision(probe, Vector2(0, 30), 0.0, Runtime.DT).kind == "exit", "shield alone has no zero-width center reflection")
		elif not runtime.balls.is_empty():
			var ball: Dictionary = runtime.balls[0]
			var effect: Dictionary = ball.effect
			if id == "fire":
				runtime._hit(ball, target, Vector2.DOWN)
				check(is_equal_approx(target.burn_damage, float(ball.damage) * float(effect.effective_tick_scale)), "fire tick scales actual parent damage")
			elif id == "firefrag":
				runtime._collision_effect(ball)
				check(runtime._new_balls.size() == int(effect.fragment_count), "fire fragment actual count")
				if not runtime._new_balls.is_empty():
					var child: Dictionary = runtime._new_balls[0]
					check(is_equal_approx(float(child.damage), float(ball.damage) * float(effect.damage_scale)), "fire fragment scales actual parent damage")
					runtime._hit(child, target, Vector2.DOWN)
					check(is_equal_approx(target.burn_damage, float(child.damage) * float(effect.effective_tick_scale)), "fire fragment burn scales child damage")
			elif id == "chainbomb":
				ball.position = target.position + Vector2(20, 0)
				ball.velocity = Vector2.ZERO
				ball.contacts[target.uid] = true
				ball.timer = float(effect.interval)
				var before: float = target.hp
				runtime._move_ball(ball, Runtime.DT)
				check(is_equal_approx(before - target.hp, float(ball.damage) * float(effect.damage_scale)), "chainbomb explosion scales actual parent damage")
		model.set_world_adapter(Callable())

# V5 periodic effects: check positions at the actual event time and
# overlapping slow durations, not just the presence of a cast request.
func _collision_clock_contract() -> void:
	var runtime:=_runtime(Model.new())
	runtime.enemies.director.ended=true
	var target:=_add_enemy(runtime.enemies,9,10001,Vector2(512,200))
	var fire:={"id":"fire","diameter":16.0,"damage":2.0,"base_damage":2.0,"lifetime":8.0,"pierce":0,"effect":{"duration":3.0,"tick":0.5,"effective_tick_scale":0.5}}
	var ball:=runtime._new_ball(fire,Vector2(512,227),Vector2(0,-360))
	runtime._move_ball(ball,Runtime.DT)
	var event_time:=3.0/360.0
	check(absf(target.burn_next-(0.5+event_time))<0.000001 and absf(target.burn_until-(3.0+event_time))<0.000001,"actual fire contact schedules from sub-tick impact")
	runtime.ticks=30
	var before:=target.hp
	runtime.enemies.step(runtime.elapsed(),Runtime.DT,true)
	check(is_equal_approx(target.hp,before),"burn does not tick before actual impact interval")
	runtime._burn(target,3.0,2.5,0.5,"firefrag",0.012)
	check(is_equal_approx(before-target.hp,1.0) and absf(target.burn_next-(1.0+event_time))<0.000001 and target.burn_source=="firefrag","refresh settles old due tick once before replacing coefficient")
	runtime.ticks=31
	before=target.hp
	runtime.enemies.step(runtime.elapsed(),Runtime.DT,true)
	check(is_equal_approx(before,target.hp),"settled burn tick is not repeated by fixed tick processing")
	runtime.model.set_world_adapter(Callable())
	var area_runtime:=_runtime(Model.new())
	area_runtime.enemies.director.ended=true
	var field_request:={"id":"field","diameter":16.0,"damage":2.0,"base_damage":2.0,"lifetime":8.0,"pierce":0,"effect":{"duration":2.8,"tick":0.5,"radius":80.0,"effective_tick_scale":1.0}}
	ball=area_runtime._new_ball(field_request,Vector2(11,200),Vector2(-360,0))
	area_runtime._move_ball(ball,Runtime.DT)
	check(area_runtime.areas.size()==1 and absf(float(area_runtime.areas[0].next)-(0.5+event_time))<0.000001,"actual wall contact schedules area from sub-tick impact")
	var victim:=_add_enemy(area_runtime.enemies,9,10001,Vector2(24,200))
	before=victim.hp
	area_runtime.ticks=30
	area_runtime._step_areas()
	check(is_equal_approx(before,victim.hp),"area does not tick before actual scheduled interval")
	area_runtime.ticks=31
	area_runtime._step_areas()
	check(is_equal_approx(before-victim.hp,2.0),"area first due damage applied once")
	area_runtime.ticks=180
	area_runtime._step_areas()
	check(is_equal_approx(before-victim.hp,10.0) and area_runtime.areas.is_empty(),"area processes remaining due cadence and no post-expiry ticks")
	area_runtime.model.set_world_adapter(Callable())

func _final_tick_effect_contract() -> void:
	var runtime:=_runtime(Model.new())
	runtime.enemies.director.ended=true
	var deadline:=float(runtime.stage.duration)
	runtime.ticks=int(deadline)*Runtime.HZ-1
	var target:=_add_enemy(runtime.enemies,9,10001,Vector2(512,200))
	var request:={"id":"","diameter":16.0,"damage":2.0,"base_damage":2.0,"lifetime":8.0,"pierce":0,"effect":{}}
	var hp:=target.hp
	var ball:=runtime._new_ball(request,Vector2(512,230),Vector2(0,-360))
	runtime._move_ball(ball,Runtime.DT)
	check(is_equal_approx(target.hp,hp),"ball contact exactly at deadline cannot damage")
	ball=runtime._new_ball(request,Vector2(512,229),Vector2(0,-360))
	runtime._move_ball(ball,Runtime.DT)
	check(is_equal_approx(hp-target.hp,2.0),"ball contact strictly before deadline still damages")
	var chain:={"id":"chainbomb","diameter":16.0,"damage":2.0,"base_damage":2.0,"lifetime":8.0,"pierce":0,"effect":{"interval":Runtime.DT,"radius":28.0,"damage_scale":1.0}}
	ball=runtime._new_ball(chain,Vector2(512,200),Vector2.ZERO)
	ball.contacts[target.uid]=true
	hp=target.hp
	runtime._move_ball(ball,Runtime.DT)
	check(is_equal_approx(hp,target.hp),"chain explosion exactly at deadline is excluded")
	# Independent periodic fixtures within the actual last Runtime.step.
	target.burn_next=deadline-0.005
	target.burn_until=deadline+1.0
	target.burn_damage=2.0
	var late:=_add_enemy(runtime.enemies,9,10002,Vector2(700,200))
	late.burn_next=deadline
	late.burn_until=deadline+1.0
	late.burn_damage=2.0
	var late_hp:=late.hp
	for due: float in [deadline-0.005,deadline]:
		runtime.areas.append({"id":"field","position":target.position,"effect":{"radius":28.0,"tick":0.5},"damage":3.0,"next":due,"until":deadline+1.0})
	runtime.step()
	check(runtime.ended and runtime.won and is_equal_approx(hp-target.hp,5.0) and is_equal_approx(late.hp,late_hp),"last tick settles only pre-deadline burn and area damage")
	check(is_equal_approx(float(runtime.damage_by_skill.get("fire",0.0)),2.0) and is_equal_approx(float(runtime.damage_by_skill.get("field",0.0)),3.0),"final periodic damage attributed once")
	runtime.model.set_world_adapter(Callable())

func _support_phase_contract() -> void:
	var runtime:=_runtime(Model.new(),8)
	runtime.enemies.director.ended=true
	var healer:=_add_enemy(runtime.enemies,27,10001,Vector2(512,200))
	var ally:=_add_enemy(runtime.enemies,9,10002,Vector2(560,200))
	ally.hp=ally.max_hp*0.5
	var before:=ally.hp
	healer.support_clock=healer.support_period-Runtime.DT*0.5
	var request:={"id":"","diameter":10.0,"damage":100000.0,"base_damage":100000.0,"lifetime":8.0,"pierce":0,"effect":{}}
	runtime.balls.append(runtime._new_ball(request,Vector2(512,223),Vector2(0,-360)))
	runtime.step()
	check(not runtime.enemies.units.has(healer.uid) and is_equal_approx(ally.hp,before),"support killed by actual projectile cannot heal later in tick")
	var survivor:=_add_enemy(runtime.enemies,27,10003,Vector2(512,200))
	survivor.support_clock=survivor.support_period-Runtime.DT*0.5
	runtime.step()
	check(is_equal_approx(ally.hp-before,ally.max_hp*0.05),"surviving support heals once after damage")
	runtime.model.set_world_adapter(Callable())

func _skill_aim_contract() -> void:
	var runtime := _runtime(Model.new())
	runtime.enemies.director.ended=true
	var target := _add_enemy(runtime.enemies,9,10001,Vector2(512,200))
	var request := {"id":"","source":"main","diameter":10.0,"damage":10.0,"base_damage":10.0,"speed":360.0,"pierce":0,"lifetime":8.0,"effect":{},"kind":"ball","count":1,"request_id":1234}
	var point := SkillAim.choose(runtime,request,Vector2(32,100))
	runtime.set_aim(point)
	check(runtime.field.front_field_rect().has_point(point) and runtime.accept(request),"skill-aware selects valid actual launch")
	if not runtime.balls.is_empty():
		var ball: Dictionary = runtime.balls[0]
		var hp := target.hp
		for i: int in range(60):
			if ball.dead or target.hp<hp:
				break
			runtime._move_ball(ball,Runtime.DT)
		check(target.hp<hp,"skill-aware first-contact prediction hits visible target")
	runtime.model.set_world_adapter(Callable())

func _upgrade_world_contract() -> void:
	for id: String in ["size","pierce","bomb","fire","chainbomb","split"]:
		var model := Model.new()
		model.activate("skill_tree")
		model.credit_coins(100000)
		var unlocked := _reach(model,id) and bool(model.equip_first(id,int(model.snapshot().revision)).ok)
		check(unlocked,"upgrade world unlock "+id)
		if not unlocked:
			continue
		var runtime := _runtime(model)
		var prior := model.skill_request(id)
		var purchased := model.buy_upgrade(0,id,int(model.snapshot().revision))
		var request := model.skill_request(id)
		var cast := model.cast(0,id,int(model.snapshot().revision))
		check(bool(purchased.ok) and bool(cast.ok) and int(request.t)==1 and runtime.balls.size()==1,"upgrade world actual cast "+id)
		if runtime.balls.size()==1:
			var ball: Dictionary=runtime.balls[0]
			var changed := false
			match id:
				"size": changed=is_equal_approx(float(ball.radius)*2.0,float(prior.diameter)+5.0)
				"pierce": changed=int(ball.pierce)==int(prior.pierce)+1
				"bomb": changed=is_equal_approx(float(ball.effect.radius),float(prior.effect.radius)+6.0)
				"fire": changed=is_equal_approx(float(ball.effect.duration),float(prior.effect.duration)+0.75)
				"chainbomb": changed=is_equal_approx(float(ball.effect.interval),float(prior.effect.interval)-0.05)
				"split": changed=int(ball.effect.child_count)==int(prior.effect.child_count)+1
			check(changed and is_equal_approx(float(ball.damage),float(prior.damage)),"upgrade applied to actual projectile "+id)
		runtime.model.set_world_adapter(Callable())

func _timed_effect_contract() -> void:
	var runtime := _runtime(Model.new())
	runtime.enemies.director.ended = true
	var target := _add_enemy(runtime.enemies,9,10001,Vector2(200,200))
	var request := {"id":"chainbomb","diameter":16.0,"damage":7.5,"base_damage":10.0,"lifetime":8.0,"pierce":0,"effect":{"interval":0.65,"radius":28.0,"damage_scale":0.72}}
	var ball := runtime._new_ball(request,Vector2(153,200),Vector2(360,0))
	ball.timer=0.646
	var before := target.hp
	runtime._move_ball(ball,Runtime.DT)
	check(is_equal_approx(target.hp,before),"chainbomb cannot damage target reached only after scheduled explosion")
	ball = runtime._new_ball(request,Vector2(158,200),Vector2(-360,0))
	ball.timer=0.646
	before=target.hp
	runtime._move_ball(ball,Runtime.DT)
	check(is_equal_approx(before-target.hp,7.5*0.72),"chainbomb hits at scheduled position before leaving radius")
	# No target is placed in the protected launch area. Timer state proves
	# a due event was processed before a later lower-boundary exit.
	ball = runtime._new_ball(request,Vector2(512,float(runtime.field.wall_top)-10.0),Vector2(0,360))
	ball.bottom_rebounds=1
	ball.timer=0.647
	runtime._move_ball(ball,Runtime.DT)
	check(ball.dead and float(ball.timer)<0.01,"chainbomb due before exit is processed")
	ball = runtime._new_ball(request,Vector2(512,float(runtime.field.wall_top)-10.0),Vector2(0,360))
	ball.bottom_rebounds=1
	ball.timer=0.640
	runtime._move_ball(ball,Runtime.DT)
	check(ball.dead and float(ball.timer)>=0.64 and float(ball.timer)<0.65,"chainbomb event after exit is not processed")
	# Use actual V5 base values: 45% ice for 3s and 20% frost for 0.8s.
	target.apply_slow(0.45,3.0,0.0)
	target.apply_slow(0.20,0.8,2.7)
	check(is_equal_approx(target.slow,0.45) and is_equal_approx(target.slow_until,3.0),"weaker frost does not overwrite active ice")
	runtime.enemies.elapsed=3.1
	var start_y := target.position.y
	runtime.enemies._advance(target,Runtime.DT,false,-1.0,[])
	check(is_equal_approx(target.slow,0.20) and is_equal_approx(target.slow_until,3.5),"unexpired frost resumes after ice expiration")
	check(is_equal_approx(target.position.y-start_y,target.movement_speed*Runtime.DT*0.8),"fallback frost affects actual enemy movement")
	runtime.enemies.elapsed=3.5
	start_y=target.position.y
	runtime.enemies._advance(target,Runtime.DT,false,-1.0,[])
	check(is_equal_approx(target.position.y-start_y,target.movement_speed*Runtime.DT),"expired frost no longer slows movement")
	runtime.model.set_world_adapter(Callable())

func _playfield_area_contract() -> void:
	var runtime := _runtime(Model.new())
	runtime.enemies.director.ended=true
	var queued := _add_enemy(runtime.enemies,9,10001,Vector2(400,-17))
	var partial := _add_enemy(runtime.enemies,9,10002,Vector2(440,-8))
	var visible := _add_enemy(runtime.enemies,9,10003,Vector2(480,20))
	var queued_hp := queued.hp
	var partial_hp := partial.hp
	var visible_hp := visible.hp
	runtime._aoe(Vector2(440,1),80.0,1.0,"bomb")
	check(is_equal_approx(queued.hp,queued_hp),"area damage cannot kill unentered offscreen troop")
	check(partial.hp<partial_hp and visible.hp<visible_hp,"area damage reaches physical visible bodies")
	runtime.areas.append({"id":"frost","position":Vector2(440,1),"effect":{"radius":80.0,"tick":0.5,"slow":0.2,"refresh_duration":0.8},"until":3.2,"next":0.0})
	runtime._step_areas()
	check(queued.slow==0.0 and partial.slow==0.0 and is_equal_approx(visible.slow,0.2),"frost center rule stays within playfield")
	runtime.model.set_world_adapter(Callable())

func _contact_geometry_contract() -> void:
	var runtime:=_runtime(Model.new())
	runtime.enemies.director.ended=true
	var target:=_add_enemy(runtime.enemies,9,10001,Vector2(512,200))
	var request:={"id":"pierce","diameter":16.0,"damage":1.0,"base_damage":1.0,"lifetime":8.0,"pierce":2,"effect":{}}
	# At the expanded AABB corner, the circle is actually clear.
	var start:=target.body().end+Vector2(7.0,7.0)
	var ball:=runtime._new_ball(request,start,Vector2(-360,-360))
	ball.contacts[target.uid]=true
	var hp:=target.hp
	runtime._move_ball(ball,Runtime.DT)
	check(target.hp<hp and int(ball.pierce)==1,"circle corner separation permits real recontact")
	hp=target.hp
	runtime._move_ball(ball,Runtime.DT)
	check(is_equal_approx(target.hp,hp) and int(ball.pierce)==1,"continuous circle overlap consumes no second pierce")
	# A maximum-diameter trial ball may have an AABB corner over the
	# stop line even when its circular footprint is clear.
	var radius:=40.0
	var origin:=runtime._origin(radius,"main")
	var enemy:=_add_enemy(runtime.enemies,9,10002,Vector2(origin.x+52.0,float(runtime.field.enemy_stop_y())-16.0))
	var large:={"id":"size","kind":"ball","source":"main","request_id":12345,"diameter":radius*2.0,"damage":1.0,"base_damage":1.0,"speed":360.0,"lifetime":8.0,"pierce":0,"count":1,"effect":{}}
	check(not runtime.enemies.grid.vacant(Rect2(origin-Vector2.ONE*radius,Vector2.ONE*radius*2.0)) and not Sweep.circle_overlaps_rect(origin,radius,enemy.body()) and runtime.accept(large),"large circular launch does not reject empty AABB corner")
	enemy.position.x=origin.x
	runtime.enemies.grid.put(enemy.uid,enemy.bounds())
	large.request_id=12346
	check(not runtime.accept(large) and not runtime.accepted.has(12346),"actual circular launch overlap rejects atomically")
	runtime.model.set_world_adapter(Callable())

func _dense_contact_contract() -> void:
	var runtime:=_runtime(Model.new())
	runtime.enemies.director.ended=true
	var request:={"id":"","diameter":10.0,"damage":1.0,"base_damage":1.0,"lifetime":8.0,"pierce":0,"effect":{}}
	var ball:=runtime._new_ball(request,Vector2(512,205),Vector2(0,-360))
	# Independent hostile shots may overlap. Each actual interception is
	# a separate event even at the same contact time.
	for i: int in range(20):
		runtime.shots.append({"position":Vector2(512,200),"velocity":Vector2(0,180),"damage":1.0,"dead":false})
	runtime._move_ball(ball,Runtime.DT)
	var all_dead:=true
	for shot: Dictionary in runtime.shots:
		all_dead=all_dead and bool(shot.dead)
	check(all_dead and runtime.interceptions==20,"all simultaneous intercepts resolve beyond twelve events")
	check(is_equal_approx(float(ball.position.y),199.0) and not ball.dead,"dense interception preserves full ball motion")
	runtime.model.set_world_adapter(Callable())

func _tick_phase_contract() -> void:
	var model:=Model.new()
	var runtime:=_runtime(model)
	var observed: Array[int]=[]
	model.set_world_adapter(func(request: Dictionary)->bool:
		observed.append(runtime.enemies.director.requested)
		return runtime.accept(request))
	# Arrange automatic fire to coincide with the original first packet.
	model.set("_basic_time",float(model.value("rate"))-Runtime.DT*0.5)
	runtime.step()
	check(not observed.is_empty() and observed[0]>0 and runtime.enemies.director.admitted>0,"due troops admitted before actual automatic fire")
	var requested:=runtime.enemies.director.requested
	runtime.step()
	check(runtime.enemies.director.requested==requested,"split tick preparation does not duplicate schedule requests")
	runtime.model.set_world_adapter(Callable())

func _wall_expiry_contract() -> void:
	var model:=Model.new()
	model.activate("skill_tree")
	model.credit_coins(100000)
	var unlocked:=_reach(model,"wallUnlock") and bool(model.equip_first("wallUnlock",int(model.snapshot().revision)).ok)
	check(unlocked,"wall expiry fixture unlock")
	if not unlocked:
		return
	var runtime:=_runtime(model,16)
	runtime.enemies.director.ended=true
	runtime.set_aim(Vector2(512,200))
	var first:=model.cast(0,"wallUnlock",int(model.snapshot().revision))
	check(bool(first.ok) and runtime._reserved_wall_rects().size()==1,"actual wall reserves full growth area")
	if not first.ok:
		model.set_world_adapter(Callable())
		return
	var expiry:=float(runtime.walls[0].until)
	runtime.ticks=ceili(expiry*Runtime.HZ)
	check(runtime._reserved_wall_rects().is_empty() and runtime._wall_rects().is_empty(),"expired wall absent from both collision and reservation queries")
	var second:=model.skill_request("wallUnlock")
	second.request_id=999999
	check(runtime.accept(second) and runtime._reserved_wall_rects().size()==1,"expired wall does not reject same-position world request before tick cleanup")
	model.set_world_adapter(Callable())

func _burn_refresh_contract() -> void:
	var model := Model.new()
	var runtime := _runtime(model)
	var unit := _add_enemy(runtime.enemies,9,10001,Vector2(512,200))
	runtime._burn(unit,2.0,3.0,0.5,"fire")
	check(is_equal_approx(unit.burn_until,3.0) and is_equal_approx(unit.burn_next,0.5),"burn initial schedule")
	runtime.ticks = 15
	runtime._burn(unit,2.0,3.0,0.5,"fire")
	check(is_equal_approx(unit.burn_until,3.25),"burn reapplication refreshes duration")
	check(is_equal_approx(unit.burn_next,0.5) and is_equal_approx(unit.burn_damage,2.0),"burn refresh keeps cadence and nonstacking damage")
	runtime.ticks = 30
	runtime.enemies.director.ended = true
	var before := unit.hp
	runtime.enemies.step(runtime.elapsed(),Runtime.DT,true)
	check(is_equal_approx(before-unit.hp,2.0) and is_equal_approx(unit.burn_next,1.0),"burn refresh delivers exactly one due tick")
	runtime.ticks = 240
	runtime._burn(unit,3.0,2.5,0.5,"firefrag")
	check(is_equal_approx(unit.burn_next,4.5) and is_equal_approx(unit.burn_until,6.5) and is_equal_approx(unit.burn_damage,3.0) and unit.burn_source=="firefrag","expired burn begins new schedule")
	model.set_world_adapter(Callable())

func _corner_event_contract() -> void:
	var runtime := _runtime(Model.new())
	runtime.enemies.director.ended = true
	var request := {"id":"frag","diameter":10.0,"damage":10.0,"base_damage":10.0,"lifetime":8.0,"pierce":0,"effect":{"fragment_count":4,"diameter":6.0,"lifetime":1.0,"damage_scale":0.3}}
	var ball := runtime._new_ball(request,Vector2(6,6),Vector2(-120,-120))
	runtime._move_ball(ball,Runtime.DT)
	check(runtime._new_balls.size()==4,"corner contact emits one fragment event")
	check(ball.velocity.x>0.0 and ball.velocity.y>0.0 and ball.position.x>=5.0 and ball.position.y>=5.0,"corner contact reflects both axes")
	runtime._new_balls.clear()
	ball = runtime._new_ball(request,Vector2(6,474),Vector2(-120,120))
	runtime._move_ball(ball,Runtime.DT)
	check(ball.dead and runtime._new_balls.is_empty() and ball.bottom_rebounds==0,"ordinary bottom corner exits without reflection effect")
	runtime._new_balls.clear()
	ball = runtime._new_ball(request,Vector2(6,474),Vector2(-120,120))
	ball.bottom_rebounds=1
	runtime._move_ball(ball,Runtime.DT)
	check(ball.dead and runtime._new_balls.is_empty(),"spent bottom corner exits without reflection effect")
	runtime._new_balls.clear()
	ball = runtime._new_ball(request,Vector2(6,6.5),Vector2(-120,-120))
	runtime._move_ball(ball,Runtime.DT)
	check(runtime._new_balls.size()==8 and ball.velocity.x>0.0 and ball.velocity.y>0.0,"separate side and top contacts remain separate events")
	runtime._new_balls.clear()
	ball = runtime._new_ball(request,Vector2(6,6),Vector2(-120,-120))
	# At t=0.5 the ball is at (5,5) and the shot at (14,5).
	# They start separated and approach to their combined radius of 9.
	runtime.shots.append({"position":Vector2(16,5),"velocity":Vector2(-240,0),"damage":10.0,"dead":false})
	runtime._move_ball(ball,Runtime.DT)
	check(runtime.shots[0].dead and runtime.interceptions==1 and runtime._new_balls.size()==4 and ball.velocity.x>0.0 and ball.velocity.y>0.0,"simultaneous projectile interception retains both corner reflections")
	runtime.model.set_world_adapter(Callable())

func _lower_boundary_contract() -> void:
	var model := Model.new()
	model.activate("skill_tree")
	model.credit_coins(100000)
	var ready: bool = _reach(model, "wideShield") and _reach(model, "shield") and model.equip_first("shield", int(model.snapshot().revision)).ok
	check(ready, "wide shield fixture unlock")
	if not ready:
		return
	var runtime := _runtime(model)
	var pos := Vector2(float(runtime.field.world_size.x) * 0.5, float(runtime.field.wall_top) - 6.0)
	var request := {"id": "", "diameter": 10.0, "damage": 10.0, "base_damage": 10.0, "lifetime": 8.0, "pierce": 0, "effect": {}}
	var ball := runtime._new_ball(request, pos, Vector2(0,180))
	var preview := runtime._collision(ball, Vector2(0,3), 0.0, Runtime.DT)
	check(preview.kind == "exit" and int(ball.bottom_rebounds) == 0, "product lower boundary has no ordinary reflection")
	runtime._move_ball(ball, Runtime.DT)
	check(ball.dead and int(ball.bottom_rebounds) == 0, "normal lower contact exits immediately")
	var single := Runtime.new()
	check(single.configure(source,BattlefieldDefinition.load_definition("spring"),1,Model.new(),501,Runtime.LOWER_SINGLE_REBOUND),"historical single-rebound fixture is explicit")
	var historical := single._new_ball(request,pos,Vector2(0,180))
	single._move_ball(historical,Runtime.DT)
	check(not historical.dead and historical.bottom_rebounds==1,"historical single-rebound candidate reflects once")
	historical.position=pos
	historical.velocity=Vector2(0,180)
	single._move_ball(historical,Runtime.DT)
	check(historical.dead,"historical candidate exits at second contact")
	var cast: Dictionary = model.cast(0, "shield", int(model.snapshot().revision))
	check(bool(cast.ok), "wide shield actual cast")
	var spent := runtime._new_ball(request, pos, Vector2(0,180))
	spent.bottom_rebounds = 1
	runtime._move_ball(spent, Runtime.DT)
	check(not spent.dead and float(spent.velocity.y) < 0.0 and int(spent.bottom_rebounds) == 1, "wide shield reflects after ordinary rebound is spent")
	var fresh := runtime._new_ball(request, pos, Vector2(0,180))
	runtime._move_ball(fresh, Runtime.DT)
	check(not fresh.dead and float(fresh.velocity.y) < 0.0 and int(fresh.bottom_rebounds) == 0, "wide shield does not consume ordinary rebound")
	model.set_world_adapter(Callable())
	var legacy_model := Model.new()
	var legacy := Runtime.new()
	var field := BattlefieldDefinition.load_definition("spring")
	check(legacy.configure(source,field,1,legacy_model,501,Runtime.LOWER_EXIT), "legacy comparison setting valid")
	var prior := legacy._new_ball(request,pos,Vector2(0,180))
	legacy._move_ball(prior,Runtime.DT)
	check(bool(prior.dead), "legacy lower contact exits immediately")
	for limit: int in [2,4]:
		var candidate := Runtime.new()
		check(candidate.configure(source,field,1,Model.new(),501,Runtime.LOWER_LIMITED_REBOUND,limit),"limited rebound fixture %d" % limit)
		var probe := candidate._new_ball(request,pos,Vector2(0,180))
		var reflected := true
		for i: int in range(limit):
			probe.position=pos
			probe.velocity=Vector2(0,180)
			candidate._move_ball(probe,Runtime.DT)
			reflected=reflected and not probe.dead and int(probe.bottom_rebounds)==i+1
		probe.position=pos
		probe.velocity=Vector2(0,180)
		candidate._move_ball(probe,Runtime.DT)
		check(reflected and probe.dead,"limited rebound %d exhausts exactly" % limit)
	var lifetime := Runtime.new()
	check(lifetime.configure(source,field,1,Model.new(),501,Runtime.LOWER_LIFETIME_REBOUND),"lifetime rebound fixture")
	var persistent := lifetime._new_ball(request,pos,Vector2(0,180))
	persistent.bottom_rebounds=99
	lifetime._move_ball(persistent,Runtime.DT)
	check(not persistent.dead and int(persistent.bottom_rebounds)==100,"lifetime rebound is independent of contact count")
	persistent.life=0.001
	lifetime._move_ball(persistent,Runtime.DT)
	check(persistent.dead,"lifetime rebound does not extend ball life")
	var contact_model := Model.new()
	contact_model.activate("skill_tree")
	contact_model.credit_coins(100000)
	var contact_ready: bool = _reach(contact_model,"wideShield") and _reach(contact_model,"shield") and contact_model.equip_first("shield",int(contact_model.snapshot().revision)).ok
	check(contact_ready,"contact rebound shield fixture")
	if not contact_ready:
		return
	var contact := Runtime.new()
	check(contact.configure(source,field,1,contact_model,501,Runtime.LOWER_CONTACT_REBOUND),"contact rebound candidate configures")
	contact.start()
	contact_model.activate("battle")
	contact.enemies.director.ended = true
	var returned := contact._new_ball(request,pos,Vector2(0,180))
	contact._move_ball(returned,Runtime.DT)
	check(not returned.dead and not returned.contact_return_ready and returned.bottom_rebounds==1,"contact return spends initial allowance")
	var empty := returned.duplicate(true)
	empty.position=pos
	empty.velocity=Vector2(0,180)
	contact._move_ball(empty,Runtime.DT)
	check(empty.dead,"contact return exits without new enemy contact")
	var target := _add_enemy(contact.enemies,9,10001,Vector2(512,400))
	returned.position=Vector2(512,422)
	returned.velocity=Vector2(0,-180)
	contact._move_ball(returned,Runtime.DT)
	check(returned.contact_return_ready and contact.damage_by_skill.get("basic",0.0)>0.0,"actual enemy collision rearms contact return")
	returned.position=pos
	returned.velocity=Vector2(0,180)
	contact._move_ball(returned,Runtime.DT)
	check(not returned.dead and not returned.contact_return_ready and returned.bottom_rebounds==2,"rearmed contact return spends exactly one allowance")
	var shield_cast: Dictionary = contact_model.cast(0,"shield",int(contact_model.snapshot().revision))
	check(shield_cast.ok,"contact candidate wide shield actual cast")
	returned.position=pos
	returned.velocity=Vector2(0,180)
	contact._move_ball(returned,Runtime.DT)
	check(not returned.dead and not returned.contact_return_ready and returned.bottom_rebounds==2 and returned.velocity.y<0.0,"wide shield returns spent contact ball without rearming")
	returned.position=Vector2(6, float(field.wall_top)-6.0)
	returned.velocity=Vector2(0,180)
	contact._move_ball(returned,Runtime.DT)
	check(returned.dead,"spent contact ball outside shield exits")
	contact_model.set_world_adapter(Callable())

# Compact contract fixture: real catalog units and real schedule/physics,
# deliberately not a normal S16 campaign. The original catalog is untouched.
func _entry_drain_fixture(staged: bool = false) -> Runtime:
	var runtime := Runtime.new()
	var model := Model.new()
	if not runtime.configure(source,BattlefieldDefinition.load_definition("winter"),16,model,501,Runtime.LOWER_SINGLE_REBOUND,1,Runtime.COMPLETION_ENTRY_DRAIN):
		return null
	runtime.stage.duration=1
	runtime.stage.expected_count=40
	runtime.stage.expected_enhanced=20
	runtime.stage.segments=[{"start":0,"end":1,"interval":1,"formation":"G","troops":[{"enemy_id":45,"size_px":64,"count":20,"once":false,"enhanced":true},{"enemy_id":28,"size_px":64,"count":20,"once":false,"enhanced":false}]}]
	runtime.enemies.director.schedule.configure(runtime.stage)
	if staged:
		runtime.enemies.director.staging_depth=900.0
	runtime.start()
	model.activate("battle")
	for i: int in range(Runtime.HZ):
		runtime.step()
	return runtime

func _entry_drain_contract() -> void:
	var fixed := Runtime.new()
	check(fixed.configure(source,BattlefieldDefinition.load_definition("winter"),16,Model.new(),501) and fixed.completion_policy==Runtime.COMPLETION_FIXED and fixed.battle_time_limit_ticks()==900*Runtime.HZ,"product S16 keeps fixed deadline")
	var rejected := Runtime.new()
	check(not rejected.configure(source,BattlefieldDefinition.load_definition("spring"),1,Model.new(),501,Runtime.LOWER_SINGLE_REBOUND,1,Runtime.COMPLETION_ENTRY_DRAIN),"drain policy restricted to S16")
	var runtime := _entry_drain_fixture(true)
	check(runtime!=null,"entry drain fixture configures")
	if runtime==null:
		return
	var d := runtime.enemies.director
	check(not runtime.ended and runtime.ticks==Runtime.HZ and d.requested==40 and d.admitted==40 and runtime.enemies.entered<40,"deadline refuses offscreen-only admission")
	check(runtime.entry_drain_active() and runtime.display_seconds()==180 and int(runtime.model.snapshot().seconds)==180,"drain HUD exposes explicit remaining time")
	var hp := float(runtime.model.snapshot().hp)
	runtime.shots.append({"position":Vector2(512,float(runtime.field.wall_top)-1.0),"velocity":Vector2(0,180),"damage":5.0,"dead":false})
	runtime.step()
	check(float(runtime.model.snapshot().hp)<hp and not runtime.ended,"entry drain keeps real post-deadline combat damage")
	for i: int in range(1200):
		if runtime.ended:
			break
		runtime.step()
	check(runtime.ended and runtime.won and runtime.ticks>Runtime.HZ and d.requested==40 and d.requested_enhanced==20 and runtime.enemies.entered==40 and runtime.enemies.enhanced_entered==20 and d.expired==0 and d.expired_enhanced==0,"entry drain ends only after actual normal and enhanced entries without new requests")
	runtime.model.set_world_adapter(Callable())
	var timeout := _entry_drain_fixture()
	check(timeout!=null,"entry drain timeout fixture")
	if timeout==null:
		return
	# Jump only the clock for this boundary-contract assertion; no win or
	# normal battle completion is inferred from the synthetic jump.
	timeout.ticks=timeout.battle_time_limit_ticks()
	timeout.step()
	check(timeout.ended and not timeout.won and timeout.enemies.entered<40,"entry drain timeout fails rather than fabricating entry")
	timeout.model.set_world_adapter(Callable())
	var fatal := _entry_drain_fixture()
	check(fatal!=null,"entry drain defeat fixture")
	if fatal!=null:
		fatal._damage_castle(100000.0)
		check(fatal.ended and not fatal.won and not fatal.entry_drain_active(),"HP zero ends drain as defeat")
		fatal.model.set_world_adapter(Callable())

func _projectile_lifetime_contract() -> void:
	var model := Model.new()
	var runtime := _runtime(model)
	runtime.enemies.director.ended=true
	var request := {"id":"","diameter":10.0,"damage":10.0,"base_damage":10.0,"lifetime":0.005,"pierce":0,"effect":{}}
	var ball := runtime._new_ball(request,Vector2(512,250),Vector2(0,-360))
	runtime._move_ball(ball,Runtime.DT)
	check(ball.dead and absf(float(ball.position.y)-248.2)<0.001,"last partial ball lifetime moves before expiry")
	var target := _add_enemy(runtime.enemies,9,10001,Vector2(512,200))
	var hp := target.hp
	var short := runtime._new_ball(request,Vector2(512,222),Vector2(0,-360))
	runtime._move_ball(short,Runtime.DT)
	check(short.dead and target.hp<hp and runtime.first_hit_time==0.0,"valid hit in final partial lifetime is counted")
	runtime._damage(999999,1.0,"crit")
	check(runtime.first_hit_time==0.0,"absent target does not overwrite hit time")
	for parent_position: Vector2 in [Vector2(3,3),Vector2(1021,3),Vector2(3,477),Vector2(1021,477)]:
		var parent := runtime._new_ball(request,parent_position,Vector2(360,0))
		runtime._new_balls.clear()
		runtime._children(parent,8,"fragment",parent.velocity,10.0,1.0,1.0,0,{},1)
		var inside := runtime._new_balls.size()==8
		for child: Dictionary in runtime._new_balls:
			var p: Vector2=child.position
			inside=inside and p.x>=5.0 and p.x<=1019.0 and p.y>=5.0 and p.y<=475.0
		check(inside,"child footprint contained at corner "+str(parent_position))
	model.set_world_adapter(Callable())

func _attack_stop_and_interception_contract() -> void:
	var swarm := Enemies.new()
	swarm.configure(source, BattlefieldDefinition.load_definition("autumn"), 9, 501)
	var unit := _add_enemy(swarm, 29, 10001, Vector2(512, 656))
	unit.position.y = swarm.max_y(unit)
	unit.age = 0.6
	swarm.grid.put(unit.uid, unit.bounds())
	var engaged := unit.position
	swarm._advance(unit, Runtime.DT, false, -1.0, [])
	check(unit.position == engaged, "evasive melee stops lateral movement at the attack line")
	swarm.knockback(unit.uid, 32.0)
	var displaced := unit.position
	swarm._advance(unit, Runtime.DT, false, -1.0, [])
	check(unit.position.y > displaced.y and unit.position.y <= swarm.max_y(unit), "knocked-back melee resumes advance within stop line")

	var runtime := _runtime(Model.new())
	runtime.enemies.director.ended = true
	var request := {"id":"","diameter":10.0,"damage":10.0,"base_damage":10.0,"lifetime":8.0,"pierce":0,"effect":{}}
	var ball := runtime._new_ball(request,Vector2(512,474),Vector2(0,60))
	ball.bottom_rebounds = 1
	runtime.shots.append({"position":Vector2(512,463),"velocity":Vector2(0,180),"damage":10.0,"dead":false})
	var hit := runtime._collision(ball, Vector2(0,1), 0.0, Runtime.DT)
	check(hit.kind == "shot" and is_equal_approx(float(hit.t),1.0),"projectile contact wins exact tie with ordinary lower exit")
	runtime._move_ball(ball,Runtime.DT)
	check(runtime.shots[0].dead and runtime.interceptions == 1 and ball.dead,"simultaneous interception and ordinary exit resolve on the same tick")
	runtime.shots.clear()
	ball = runtime._new_ball(request,Vector2(512,474),Vector2(0,60))
	runtime.shots.append({"position":Vector2(512,463),"velocity":Vector2(0,180),"damage":10.0,"dead":false})
	runtime._move_ball(ball,Runtime.DT)
	check(runtime.shots[0].dead and runtime.interceptions == 2 and ball.dead and ball.bottom_rebounds == 0,"fresh ball intercepts and exits without ordinary rebound")
	runtime.shots.clear()
	ball = runtime._new_ball(request,Vector2(1018,200),Vector2(60,0))
	runtime.shots.append({"position":Vector2(1008,200),"velocity":Vector2(120,0),"damage":10.0,"dead":false})
	runtime._move_ball(ball,Runtime.DT)
	check(runtime.shots[0].dead and runtime.interceptions == 3 and not ball.dead and ball.velocity.x < 0.0 and ball.position.x <= 1019.0,"simultaneous side-wall reflection does not move the ball outside")
	runtime.model.set_world_adapter(Callable())

func _lifetime() -> void:
	var model := Model.new()
	var runtime := _runtime(model)
	check(int(model.snapshot().seconds) == 180,"S01 first timer")
	runtime.ticks = 180 * Runtime.HZ - 1
	runtime.step()
	check(runtime.ended and runtime.won and not model.snapshot().battle_active and int(model.snapshot().seconds) == 0,"timeout victory and stop")
	var ticks := runtime.ticks
	runtime.step()
	check(runtime.ticks == ticks and runtime.balls.is_empty() and runtime.shots.is_empty(),"no post-end tick")
	model = Model.new()
	runtime = _runtime(model,16)
	check(int(model.snapshot().seconds) == 900,"S16 first timer")
	runtime._damage_castle(100000.0)
	check(runtime.ended and not runtime.won and float(model.snapshot().hp) == 0.0,"HP zero defeat")
	model.set_world_adapter(Callable())
