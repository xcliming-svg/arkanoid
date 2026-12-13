extends RefCounted
## Test-only fixed-tick checkpoint. Never reads/writes the V1 game save.
## Only data variants; engine objects and callables are reconstructed by the runner.
const Unit = preload("res://scripts/legion/enemy_state.gd")
const RUNTIME := ["aim","ticks","started","ended","won","reported","balls","shots","areas","walls","defense","accepted","_serial","_status_seconds","_status_kills","_new_balls","interceptions","damage_by_skill","first_hit_time","first_melee_time","shots_fired","diagnostic_final_population"]
const MODEL := ["_ranks","_paid","_seen","_discovered","_slots","_bonus","_coins","_hp","_max_hp","_kills","_seconds","_cooldowns","_battle_active","_battle_started","_requesting","_basic_time","_aux_time","_repair_time","_emergency_cd","_shield_hp","_shield_time","_defense_times","_wall_requests","_request_sequence","_ui_tick","_ended","_mode","_interactive","_revision","_publishing"]
const FIELD := ["kills","enhanced_kills","peak_active","peak_in_world","entered","enhanced_entered","expired_offscreen","enhanced_expired_offscreen","killed_before_entry","enhanced_killed_before_entry","finished","outgoing","melee_damage","melee_sources","periodic_damage","elapsed"]
const DIRECTOR := ["pending","groups","seen","requested","admitted","expired","requested_enhanced","admitted_enhanced","expired_enhanced","peak_pending","longest_wait","_serial","_group_serial","ended","diagnostic_enabled","diagnostic_counts","event_totals","admit_free_slots","staging_depth","z_two_front","lane_rows","hz_columns","z_stream_rows"]
const GRID := ["_cells","_bounds","_coverage","_centers","_center_keys"]
const UNIT := ["uid","group_id","species","size_px","enhanced","data","action","attack_kind","movement_speed","attack_damage","attack_period","half_extent","shield_depth","aura_radius","aura_attack","aura_speed","aura_reduction","has_aura","support_period","charge_period","charge_warning","charge_duration","charge_factor","rage_threshold","rage_speed","position","home_x","target_x","reforming_lane","formation_lane","formation_row","formation_band","formation_front_offset","spawn_event_key","crossing_complete","phase","hp","max_hp","shield","barrier","cooldown","warning","attacking","support_clock","age","slow","slow_until","slow_effects","burn_until","burn_next","burn_damage","burn_interval","burn_source","hit_flash","attack_bonus","speed_bonus","reduction","last_front","entered_field","entered_age"]

static func capture(object: Object, keys: Array) -> Dictionary:
	var result := {}
	for key: String in keys:
		result[key] = object.get(key)
	return result

static func restore(object: Object, keys: Array, values: Dictionary) -> bool:
	if values.size() != keys.size():
		return false
	for key: String in keys:
		if not values.has(key):
			return false
		var current: Variant = object.get(key)
		var value: Variant = values[key]
		if typeof(current) != typeof(value):
			return false
		if current is Array:
			# Preserve the declared element type of the runtime array.
			current.assign(value)
			object.set(key,current)
		else:
			object.set(key,value)
	return true

static func save(path: String, identity: Dictionary, runtime: Object, local: Dictionary) -> bool:
	var field: Object = runtime.enemies
	var director: Object = field.director
	var units := []
	for unit: Unit in field.units.values():
		units.append(capture(unit,UNIT))
	var state := {"identity":identity,"runtime":capture(runtime,RUNTIME),"model":capture(runtime.model,MODEL),"field":capture(field,FIELD),"director":capture(director,DIRECTOR),"grid":capture(field.grid,GRID),"units":units,"cursor":director.schedule.get("_cursor"),"runtime_rng":runtime.rng.state,"director_rng":director.rng.state,"local":local}
	var file := FileAccess.open(path+".tmp",FileAccess.WRITE)
	if file == null:
		return false
	file.store_var(state,false)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path)) == OK

static func load_into(path: String, identity: Dictionary, runtime: Object) -> Dictionary:
	var file := FileAccess.open(path,FileAccess.READ)
	if file == null or file.get_length() > 128*1024*1024:
		return {}
	var raw: Variant = file.get_var(false)
	file.close()
	if not raw is Dictionary or raw.get("identity",{}) != identity:
		return {}
	var field: Object = runtime.enemies
	var director: Object = field.director
	if not restore(runtime,RUNTIME,raw.runtime) or not restore(runtime.model,MODEL,raw.model) or not restore(field,FIELD,raw.field) or not restore(director,DIRECTOR,raw.director) or not restore(field.grid,GRID,raw.grid):
		return {}
	if runtime.ended or runtime.ticks < 1 or runtime.ticks >= runtime.battle_time_limit_ticks():
		return {}
	field.units.clear()
	for state: Dictionary in raw.units:
		var unit := Unit.new(state.uid,state.group_id,state.data,state.size_px,state.enhanced,state.position,state.phase)
		if not restore(unit,UNIT,state) or field.units.has(unit.uid):
			return {}
		field.units[unit.uid] = unit
	director.schedule.set("_cursor",raw.cursor)
	runtime.rng.state = raw.runtime_rng
	director.rng.state = raw.director_rng
	return raw.local
