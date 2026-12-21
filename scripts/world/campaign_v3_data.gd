extends RefCounted
## V3 validation/resolution boundary. Candidate/default selection is separate
## from production acceptance and strict data validation.
const Schema = preload("res://scripts/world/campaign_v3_schema.gd")
const SCHEMA_SOURCE := "res://docs/arkanoid_campaign_v3.schema.json"
const SCHEMA_PACKED := "res://data/campaign/arkanoid_campaign_v3.schema.json"
const ACTIVE_CAMPAIGN := "res://data/campaign/active_campaign.json"
const CANDIDATE_SOURCE := "res://docs/arkanoid_campaign_v3.candidate.json"
const CANDIDATE_PACKED := "res://data/campaign/arkanoid_campaign_v3.candidate.json"
# Gameplay data is independent of the last approved shared guide reference.
const GAMEPLAY_SOURCE := "res://docs/arkanoid_campaign_v3.gameplay.json"
const GAMEPLAY_PACKED := "res://data/campaign/arkanoid_campaign_v3.gameplay.json"
const SOURCE := "res://docs/arkanoid_campaign.json"
const PACKED := "res://data/campaign/arkanoid_campaign.json"
const REF_FIELDS := {
	"arena_profile_id": "arena_profiles", "difficulty_profile_id": "difficulty_profiles",
	"boss_profile_id": "boss_profiles", "projectile_id": "projectiles",
	"child_projectile_id": "projectiles", "effect_id": "effects",
	"attack_id": "attacks", "sequence_ability_id": "abilities",
	"movement_id": "movements", "path_override_id": "movements",
	"reward_profile_id": "reward_profiles", "profile_id": "reward_profiles",
	"presentation_id": "presentation_profiles", "variant_id": "variants",
	"enemy_id": "enemies", "formation_id": "formations", "squad_id": "squads",
	"encounter_id": "encounters", "damage_type": "damage_types"
}
const REF_LISTS := {
	"attack_ids": "attacks", "replace_attack_ids": "attacks",
	"ability_ids": "abilities", "replace_ability_ids": "abilities",
	"on_enter_ability_ids": "abilities", "on_exit_ability_ids": "abilities",
	"on_break_ability_ids": "abilities", "on_hit_effect_ids": "effects",
	"ignore_while_effect_ids": "effects", "allowed_variants": "variants",
	"variant_ids": "variants", "initial_encounter_ids": "encounters",
	"learn_ids": "enemies", "expected_enemy_ids": "enemies"
}
var _root: Dictionary
var _stages: Dictionary = {}
var _overrides: Dictionary = {}
var _resolved: Dictionary = {}
var source_hash := ""

static func load_file(path: String, schema_path: String, allow_fixture: bool = false) -> Dictionary:
	return load_bytes(FileAccess.get_file_as_bytes(path), FileAccess.get_file_as_bytes(schema_path), allow_fixture)

static func load_bytes(bytes: PackedByteArray, schema_bytes: PackedByteArray, allow_fixture: bool = false) -> Dictionary:
	var schema_result := Schema.parse(schema_bytes)
	if not schema_result.error.is_empty() or not schema_result.get("data") is Dictionary:
		return {"error": "schema: " + schema_result.error}
	var parsed := Schema.parse(bytes)
	if not parsed.error.is_empty():
		return parsed
	var error := Schema.validate(parsed.data, schema_result.data)
	if not error.is_empty():
		return {"error": error}
	var result := new()
	result._root = parsed.data
	for stage: Dictionary in result._root.stages:
		if result._stages.has(int(stage.id)):
			return {"error": "/stages: duplicate id " + str(stage.id)}
		result._stages[int(stage.id)] = stage
		var by_variant := {}
		for patch: Dictionary in stage.stat_overrides:
			var key: String = patch.enemy_id + ":" + patch.variant_id
			if by_variant.has(key):
				return {"error": "/stages/%d/stat_overrides: duplicate %s" % [int(stage.id), key]}
			by_variant[key] = patch
		result._overrides[int(stage.id)] = by_variant
	error = result._validate(allow_fixture)
	if not error.is_empty():
		return {"error": error}
	var hasher := HashingContext.new()
	hasher.start(HashingContext.HASH_SHA256)
	hasher.update(bytes)
	result.source_hash = hasher.finish().hex_encode()
	_freeze(result._root)
	_freeze(result._stages)
	_freeze(result._overrides)
	return {"error": "", "database": result}

## Campaign-only stage rules live in the active selector, not the shared
## guide/replay database. Missing settings preserve the formation engine.
static func load_stage_combat(selection: Dictionary, db: RefCounted) -> Dictionary:
	var stages: Variant = selection.get("stage_combat", {})
	if not stages is Dictionary:
		return {"error":"stage_combat must be an object"}
	var result := {}
	var movement_defaults := {"mode":"formation","overlap_ratio":0.4,"separation_strength":0.9,"formation_strength":0.15,
		"allow_group_overlap":true,"allow_overtake":true,"speed_variance":0.2,"path_variance_px":48.0,"goal_variance_px":80.0,"wall_queue_depth_px":0.0}
	var movement_limits := {"overlap_ratio":Vector2(0,0.8),"separation_strength":Vector2(0.1,4),"formation_strength":Vector2(0,1),
		"speed_variance":Vector2(0,0.75),"path_variance_px":Vector2(0,256),"goal_variance_px":Vector2(0,512),"wall_queue_depth_px":Vector2(0,256)}
	var wave_limits := {"hp_scale":Vector2(0.05,4),"speed_scale":Vector2(0.1,3),"repeat_interval_scale":Vector2(0.25,10),
		"attack_period_scale":Vector2(0.25,5),"coin_scale":Vector2(0,10)}
	for key: Variant in stages:
		if not key is String or not key.is_valid_int() or int(key)<1 or int(key)>4 or db.stage(int(key)).is_empty():
			return {"error":"stage_combat invalid stage: "+str(key)}
		var entry: Variant = stages[key]
		if not entry is Dictionary or not entry.get("movement",{}) is Dictionary or not entry.get("normal_wave",{}) is Dictionary or not entry.get("enhanced_debris",false) is bool:
			return {"error":"stage_combat invalid entry: "+key}
		var movement: Dictionary = movement_defaults.duplicate()
		movement.merge(entry.get("movement",{}),true)
		if not movement.mode in ["formation","swarm","independent"] or not movement.allow_group_overlap is bool or not movement.allow_overtake is bool:
			return {"error":"stage_combat invalid movement mode/flags: "+key}
		for field: String in movement:
			if not movement_defaults.has(field):
				return {"error":"unknown stage movement field: "+field}
			if movement_limits.has(field) and not _bounded_number(movement[field],movement_limits[field]):
				return {"error":"invalid stage movement value: "+field}
		var wave: Dictionary = entry.get("normal_wave",{})
		for field: String in wave:
			if field=="hp_by_enemy":
				if not wave[field] is Dictionary:
					return {"error":"invalid hp_by_enemy"}
				for enemy: String in wave[field]:
					if db.definition("enemies",enemy).is_empty() or not _bounded_number(wave[field][enemy],Vector2(1,1000000)):
						return {"error":"invalid hp_by_enemy entry: "+enemy}
			elif not wave_limits.has(field) or not _bounded_number(wave[field],wave_limits[field]):
				return {"error":"invalid normal_wave field: "+field}
		result[int(key)] = {"movement":movement,"normal_wave":wave.duplicate(true),"enhanced_debris":entry.get("enhanced_debris",false)}
	_freeze(result)
	return {"error":"","stages":result}

static func _bounded_number(value: Variant, bounds: Vector2) -> bool:
	return (value is int or value is float) and is_finite(float(value)) and float(value)>=bounds.x and float(value)<=bounds.y

static func _freeze(value: Variant) -> void:
	if value is Dictionary:
		for child: Variant in value.values():
			_freeze(child)
		value.make_read_only()
	elif value is Array:
		for child: Variant in value:
			_freeze(child)
		value.make_read_only()

func root() -> Dictionary:
	return _root

func stage(id: int) -> Dictionary:
	return _stages.get(id, {})

func definition(registry: String, id: String) -> Dictionary:
	return _root.get(registry, {}).get(id, {})

func _references(value: Variant, path: String) -> String:
	if value is Dictionary:
		for key: String in value:
			var child: Variant = value[key]
			var p := Schema.pointer(path, key)
			if REF_FIELDS.has(key) and child != null:
				if not (key == "attack_id" and child == "active_attack" and path.contains("/volleys/")) and not _root[REF_FIELDS[key]].has(child):
					return p + ": unresolved reference " + str(child)
			if REF_LISTS.has(key):
				for id: String in child:
					if not _root[REF_LISTS[key]].has(id):
						return p + ": unresolved reference " + id
			var bad := _references(child, p)
			if not bad.is_empty():
				return bad
	elif value is Array:
		for i in value.size():
			var bad := _references(value[i], Schema.pointer(path, str(i)))
			if not bad.is_empty():
				return bad
	return ""

func _validate(allow_fixture: bool) -> String:
	if _root.meta.profile == "fixture":
		if not allow_fixture or _root.qa.allow_production:
			return "/meta/profile: fixture rejected by production loader"
	elif not _root.qa.allow_production:
		return "/qa/allow_production: production must be explicitly enabled"
	var stage_order: Array = _root.campaign.stage_order
	if _stages.size() != stage_order.size() or _root.enemies.size() != _root.campaign.expected_enemy_ids.size():
		return "/campaign: manifest count mismatch"
	for i in stage_order.size():
		if not _stages.has(int(stage_order[i])) or int(_root.stages[i].id) != int(stage_order[i]):
			return "/campaign/stage_order: stage order mismatch"
	for id: String in _root.campaign.expected_enemy_ids:
		if not _root.enemies.has(id):
			return "/campaign/expected_enemy_ids: unregistered " + id
	if _root.meta.profile == "production":
		if stage_order.size() != 16 or _root.enemies.size() != 49:
			return "/campaign: production requires 16 stages and 49 enemies"
		for i in range(1, 50):
			if not _root.enemies.has(str(i)):
				return "/enemies: missing production ID " + str(i)
		for i in range(1, 17):
			if int(stage_order[i - 1]) != i:
				return "/campaign/stage_order: expected S01-S16"
	var error := _references(_root, "")
	if not error.is_empty():
		return error
	error = _validate_definitions()
	if not error.is_empty():
		return error
	var total := 0
	for s: Dictionary in _root.stages:
		total += int(s.normal_duration_s)
		error = _validate_stage(s)
		if not error.is_empty():
			return error
	if _root.meta.profile == "production" and total != 9420:
		return "/stages: production normal duration must be 9420 seconds"
	return _validate_learning_gates()

## The optional introduction declarations in events are an actual data
## contract. A registry may add new IDs and gates without changing code.
## Older migration fixtures with no introduction declarations keep their
## original event order and are not subjected to a fabricated gate.
func _encounter_enemy_ids(id:String)->Dictionary:
	var ids:Dictionary={}
	for instance:Dictionary in _root.encounters[id].squad_instances:
		var squad:Dictionary=_root.squads[instance.squad_id]
		for recipe:Array in squad.members_by_role.values():
			for member:Dictionary in recipe:
				ids[member.enemy_id]=true
	return ids

func _event_encounters(event:Dictionary)->Array:
	var result:Array=[event.encounter_id]
	for key:String in ["alternatives","weighted_choices"]:
		for candidate:Dictionary in event.get(key,[]):
			if not candidate.encounter_id in result:result.append(candidate.encounter_id)
	return result

func _validate_learning_gates()->String:
	var gates:Dictionary={}
	for s:Dictionary in _root.stages:
		for event:Dictionary in s.normal_events:
			for id:String in event.learn_ids:
				var path:="/stages/%d/normal_events/%s/learn_ids"%[int(s.id),event.id]
				if gates.has(id):return path+": duplicate first introduction "+id
				if not _encounter_enemy_ids(event.encounter_id).has(id):return path+": introduction target absent "+id
				gates[id]=Vector2(float(s.id),float(event.at_s))
	if gates.is_empty():return ""
	for s:Dictionary in _root.stages:
		var stage_id:=int(s.id)
		for event:Dictionary in s.normal_events:
			for encounter_id:String in _event_encounters(event):
				for id:String in _encounter_enemy_ids(encounter_id):
					if gates.has(id):
						var gate:Vector2=gates[id]
						if stage_id<gate.x or (stage_id==gate.x and float(event.at_s)<gate.y):
							return "/stages/%d/normal_events/%s: enemy %s before introduction"%( [stage_id,event.id,id] )
		var boss:Dictionary=_root.boss_profiles[s.boss_profile_id]
		var boss_ids:Dictionary={boss.body.enemy_id:true}
		for guard:Dictionary in boss.initial_guards:boss_ids[guard.enemy_id]=true
		for encounter_id:String in boss.initial_encounter_ids:boss_ids.merge(_encounter_enemy_ids(encounter_id))
		for event:Dictionary in boss.reinforcement_events:
			for encounter_id:String in _event_encounters(event):boss_ids.merge(_encounter_enemy_ids(encounter_id))
		for id:String in boss_ids:
			if gates.has(id):
				var gate:Vector2=gates[id]
				if stage_id<gate.x:return "/stages/%d/boss_profile_id: enemy %s before introduction"%[stage_id,id]
	return ""

func _stats_valid(stats: Dictionary, path: String) -> String:
	if stats.barrier.kind == "none" and float(stats.barrier.hp) != 0.0:
		return path + "/barrier: none requires zero HP"
	for key: String in stats.resist_pct:
		if not _root.damage_types.has(key):
			return path + "/resist_pct: unknown damage type " + key
	return ""

func _validate_definitions() -> String:
	for key: String in _root.arena_profiles:
		var arena: Dictionary = _root.arena_profiles[key]
		var path := "/arena_profiles/" + key
		if int(arena.wall_top_px) - int(arena.stop_y_px) != int(_root.rules.field_safe_zone_px) or arena.blockade_y_px >= arena.stop_y_px:
			return path + ": inconsistent wall safety or blockade"
		var intervals: Array[Vector2i] = []
		for lane: Dictionary in arena.lanes.values():
			var interval := Vector2i(int(lane.x_cell), int(lane.x_cell + lane.width_cells))
			if interval.y * int(_root.rules.grid_px) > int(arena.width_px):
				return path + "/lanes: lane outside arena"
			for previous: Vector2i in intervals:
				if interval.x < previous.y and interval.y > previous.x:
					return path + "/lanes: overlapping lane"
			intervals.append(interval)
	for id: String in _root.enemies:
		var enemy: Dictionary = _root.enemies[id]
		var bad := _stats_valid(enemy.stats, "/enemies/" + id + "/stats")
		if not bad.is_empty():
			return bad
		for allowed: String in enemy.allowed_variants:
			var presentation: Dictionary = _root.presentation_profiles[_root.variants[allowed].presentation_id]
			var sprite: String = presentation.sprite_source
			if sprite == "existing_enemy_catalog" and (not id.is_valid_int() or int(id) not in range(1,50)):
				return "/enemies/" + id + "/allowed_variants: new ID requires explicit existing catalog sprite"
		for variant: String in enemy.get("variant_unlocks", {}):
			if not variant in enemy.allowed_variants:
				return "/enemies/" + id + "/variant_unlocks: disallowed variant " + variant
	for id: String in _root.effects:
		var effect: Dictionary = _root.effects[id]
		var path := "/effects/" + id
		var p: String = effect.stacking.policy
		if p in ["independent", "no_stack", "refresh", "replace_stronger"] and int(effect.stacking.max_stacks) != 1:
			return path + "/stacking: policy requires one stack"
		if effect.kind in ["heal", "damage"] and effect.duration_s != 0:
			return path + "/duration_s: instantaneous effect requires zero duration"
		if p == "independent" and effect.duration_s != 0:
			return path + "/stacking: independent is only for instantaneous effects"
		if effect.amount.basis == "target_max_hp_pct" and effect.amount.value > 100:
			return path + "/amount/value: percent exceeds 100"
		if effect.get("apply_to", "") == "castle_player_bridge" and (effect.kind != "status" or effect.get("status_id", "") != "base_launch_delay"):
			return path + ": unsupported castle/player effect"
	for id: String in _root.attacks:
		var attack: Dictionary = _root.attacks[id]
		var path := "/attacks/" + id
		if not _root.damage_types.has(attack.damage.type):
			return path + "/damage/type: unknown damage type"
		if attack.windup_s > attack.period_s:
			return path + ": windup exceeds period"
		if attack.has("origin_offsets_px") and attack.origin_offsets_px.size() != attack.angles_deg.size():
			return path + "/origin_offsets_px: wrong offset count"
		var bad := _validate_terms(attack, path)
		if not bad.is_empty():
			return bad
	for id: String in _root.projectiles:
		var history := {}
		var current := id
		var generation := 0
		while not current.is_empty():
			if history.has(current):
				return "/projectiles/" + id + ": cyclic split reference"
			history[current] = true
			var split: Variant = _root.projectiles[current].split
			if split == null:
				break
			generation += 1
			if generation > int(_root.rules.limits.max_projectile_generation):
				return "/projectiles/" + id + ": split generation limit"
			current = split.child_projectile_id
	for id: String in _root.abilities:
		var ability: Dictionary = _root.abilities[id]
		var path := "/abilities/" + id
		var immediate := 0
		for action: Dictionary in ability.actions:
			if action.op == "wait":
				immediate = 0
			else:
				immediate += 1
				if immediate > int(_root.rules.limits.max_actions_per_unit_tick):
					return path + "/actions: per-tick action budget exceeded"
			if action.op in ["apply_effect", "remove_effect"]:
				if action.target.get("include_boss_body", false) and not _root.effects[action.effect_id].allow_boss_body:
					return path + ": effect not permitted on boss body"
			elif action.op == "volley_sequence":
				var seen_volley := {}
				for v: Dictionary in action.volleys:
					if seen_volley.has(v.id):
						return path + ": duplicate volley ID"
					seen_volley[v.id] = true
				if not seen_volley.has(action.cycle_anchor):
					return path + ": invalid cycle anchor"
			elif action.op == "spawn_children" and ability.trigger.event != "on_death":
				return path + ": spawn_children requires on_death"
		var bad := _validate_terms(ability, path)
		if not bad.is_empty():
			return bad
	for id: String in _root.movements:
		var movement: Dictionary = _root.movements[id]
		for i in movement.steps.size():
			var step: Dictionary = movement.steps[i]
			if step.op == "hold" and step.duration_s == null and (movement.loop or i != movement.steps.size() - 1):
				return "/movements/" + id + ": unreachable step after permanent hold"
		var bad := _validate_terms(movement, "/movements/" + id)
		if not bad.is_empty():
			return bad
	for id: String in _root.squads:
		var squad:Dictionary=_root.squads[id]
		if squad.has("reform_rule"):
			var rule:Dictionary=squad.reform_rule
			if not squad.members_by_role.has("front") and not squad.members_by_role.has("frontline"):
				return "/squads/"+id+"/reform_rule: missing front role"
			if rule.roles.is_empty():
				return "/squads/"+id+"/reform_rule/roles: empty"
			for role:String in rule.roles:
				if not squad.members_by_role.has(role) or role in ["front","frontline"]:
					return "/squads/"+id+"/reform_rule/roles: invalid replacement role "+role
		for role: String in squad.members_by_role:
			var members: Array = _root.squads[id].members_by_role[role]
			for i in members.size():
				if members[i].count is String and i != members.size() - 1:
					return "/squads/" + id + "/members_by_role/" + role + ": fill must be last"
	for id: String in _root.encounters:
		var instances := {}
		for instance: Dictionary in _root.encounters[id].squad_instances:
			if instance.has("tactical_tag") and not instance.tactical_tag in _root.encounters[id].tactical_tags:
				return "/encounters/"+id+"/squad_instances: undeclared tactical tag"
			if instances.has(instance.id):
				return "/encounters/" + id + ": duplicate squad instance id"
			if instance.has("mirror_of") and (not instances.has(instance.mirror_of) or instances[instance.mirror_of].has("mirror_of")):
				return "/encounters/" + id + ": mirror must reference an earlier non-mirror instance"
			instances[instance.id] = instance
	var graph := {}
	for id: String in _root.attacks:
		var a: Dictionary = _root.attacks[id]
		graph["attack:" + id] = ["ability:" + a.sequence_ability_id] if a.has("sequence_ability_id") else []
	for id: String in _root.abilities:
		var edges: Array[String] = []
		for action: Dictionary in _root.abilities[id].actions:
			if action.op == "attack":
				edges.append("attack:" + action.attack_id)
			elif action.op == "volley_sequence":
				for volley: Dictionary in action.volleys:
					if volley.attack_id != "active_attack":
						edges.append("attack:" + volley.attack_id)
		graph["ability:" + id] = edges
	var done := {}
	for node: String in graph:
		if _cycle(graph, node, {}, done):
			return "/abilities: recursive attack/ability sequence at " + node
	return ""

func _validate_terms(value: Variant, path: String) -> String:
	if value is Dictionary:
		if value.get("op") in ["occurrence_mod", "attack_count_mod"] and value.remainder >= value.modulus:
			return path + ": remainder must be smaller than modulus"
		if value.has("scope") and value.scope not in ["self", "boss_body"] and not value.has("max_targets"):
			return path + ": multi-target selector requires max_targets"
		for key: String in value:
			var bad := _validate_terms(value[key], Schema.pointer(path, key))
			if not bad.is_empty():
				return bad
	elif value is Array:
		for i in value.size():
			var bad := _validate_terms(value[i], Schema.pointer(path, str(i)))
			if not bad.is_empty():
				return bad
	return ""

static func _cycle(graph: Dictionary, node: String, visiting: Dictionary, done: Dictionary) -> bool:
	if visiting.has(node):
		return true
	if done.has(node):
		return false
	visiting[node] = true
	for child: String in graph.get(node, []):
		if _cycle(graph, child, visiting, done):
			return true
	visiting.erase(node)
	done[node] = true
	return false

func resolve_unit(stage_id: int, enemy_id: String, variant_id: String, phase: String = "normal") -> Dictionary:
	var cache := "%d:%s:%s:%s" % [stage_id, enemy_id, variant_id, phase]
	if _resolved.has(cache):
		return _resolved[cache]
	var s := stage(stage_id)
	var enemy: Dictionary = _root.enemies.get(enemy_id, {})
	var variant: Dictionary = _root.variants.get(variant_id, {})
	if s.is_empty() or enemy.is_empty() or variant.is_empty() or not variant_id in enemy.allowed_variants or stage_id < int(enemy.first_stage):
		return {}
	var unlock: Dictionary = enemy.get("variant_unlocks", {}).get(variant_id, {})
	if not unlock.is_empty() and (stage_id < int(unlock.min_stage) or not phase in unlock.allowed_phase):
		return {}
	if (variant.role in ["boss_body", "dedicated_guard", "reinforcement"] and phase != "boss") or (variant.role == "miniboss" and phase != "normal"):
		return {}
	var stats: Dictionary = enemy.stats.duplicate(true)
	stats.merge(variant.stats_patch, true)
	var attacks: Array = enemy.attack_ids.duplicate() if variant.inherit_attacks else []
	var abilities: Array = enemy.ability_ids.duplicate() if variant.inherit_abilities else []
	var move: String = variant.get("movement_id", enemy.movement_id)
	var reward: Dictionary = enemy.reward.duplicate(true)
	reward.profile_id = variant.reward_profile_id
	var override: Dictionary = _overrides[stage_id].get(enemy_id + ":" + variant_id, {})
	for patch: Dictionary in [variant, override]:
		stats.merge(patch.get("stats_patch", {}), true)
		if patch.has("replace_attack_ids"):
			attacks = patch.replace_attack_ids.duplicate()
		if patch.has("replace_ability_ids"):
			abilities = patch.replace_ability_ids.duplicate()
		move = patch.get("movement_id", move)
		reward.merge(patch.get("reward_patch", {}), true)
	var difficulty: Dictionary = _root.difficulty_profiles[s.difficulty_profile_id]
	stats.hp *= difficulty.hp_mult
	stats.barrier = stats.barrier.duplicate(true)
	stats.barrier.hp *= difficulty.hp_mult
	stats.move_speed_px_s *= difficulty.speed_mult
	reward.coin_base *= difficulty.reward_mult
	# No-reward guard/reinforcement profiles must not carry a phantom raw coin.
	if _root.reward_profiles[reward.profile_id].coin_mode=="none":
		reward.coin_base=0
	var attack_records := {}
	for id: String in attacks:
		var attack: Dictionary = _root.attacks[id].duplicate(true)
		attack.damage.amount *= difficulty.damage_mult
		attack_records[id] = attack
	var result := {"enemy_id": enemy_id, "variant_id": variant_id, "role": variant.role,
		"name": enemy.name, "tags": enemy.tags, "stats": stats, "attack_ids": attacks,
		"attack_records": attack_records, "ability_ids": abilities, "movement_id": move,
		"reward": reward, "presentation_id": variant.presentation_id}
	_freeze(result)
	_resolved[cache] = result
	return result

func _validate_stage(s: Dictionary) -> String:
	var stage_id := int(s.id)
	var path := "/stages/" + str(stage_id)
	var arena: Dictionary = _root.arena_profiles[s.arena_profile_id]
	if _root.meta.profile == "production":
		var season := (stage_id - 1) / 4
		if int(arena.width_px) != [1024, 1280, 1536, 2048][season] or int(arena.wall_top_px) != [480, 608, 736, 992][season] or int(arena.blockade_y_px) != [192, 256, 320, 448][season]:
			return path + ": arena geometry differs from approved campaign"
		var d: Dictionary = _root.difficulty_profiles[s.difficulty_profile_id]
		if s.difficulty_profile_id != "standard" or d.hp_mult != 1 or d.damage_mult != 1 or d.speed_mult != 1 or d.reward_mult != 1:
			return path + ": only fixed standard difficulty is approved"
	if absf(s.normal_coin_scale * 10000 - roundf(s.normal_coin_scale * 10000)) > 0.000001:
		return path + "/normal_coin_scale: must have at most four decimal places"
	if s.density_budget.peak_target_pct > s.density_budget.soft_cap_pct:
		return path + "/density_budget: peak exceeds soft cap"
	for patch: Dictionary in s.stat_overrides:
		var role: String = _root.variants[patch.variant_id].role
		var phase := "boss" if role in ["boss_body", "dedicated_guard", "reinforcement"] else "normal"
		var resolved := resolve_unit(stage_id, patch.enemy_id, patch.variant_id, phase)
		if resolved.is_empty():
			return path + "/stat_overrides: disallowed unit or variant"
		var bad := _stats_valid(resolved.stats, path + "/stat_overrides/" + patch.enemy_id)
		if not bad.is_empty():
			return bad
	var boss: Dictionary = _root.boss_profiles[s.boss_profile_id]
	var body := resolve_unit(stage_id, boss.body.enemy_id, boss.body.variant_id, "boss")
	if body.is_empty() or body.role != "boss_body":
		return path + "/boss_profile_id: invalid boss body role"
	if _root.reward_profiles[body.reward.profile_id].coin_mode != "fixed" or _root.reward_profiles[body.reward.profile_id].heart_policy != "existing_boss":
		return path + "/boss_profile_id: boss reward must use fixed victory reward"
	var prior := 101.0
	var phases := {}
	for p: Dictionary in boss.phases:
		if (phases.is_empty() and p.hp_pct_lte != 100) or p.hp_pct_lte >= prior or phases.has(p.id):
			return path + "/boss_profile_id: invalid or duplicate phase threshold"
		prior = p.hp_pct_lte
		phases[p.id] = true
	var guards := {}
	for guard: Dictionary in boss.initial_guards:
		if guards.has(guard.id):
			return path + "/boss_profile_id: duplicate dedicated guard ID"
		var unit := resolve_unit(stage_id, guard.enemy_id, guard.variant_id, "boss")
		if unit.is_empty() or unit.role != "dedicated_guard" or not _is_no_reward(unit):
			return path + "/boss_profile_id: invalid dedicated guard"
		guards[guard.id] = guard
	var linked := {}
	var links := {}
	for link: Dictionary in boss.guard_links:
		if links.has(link.id):
			return path + "/boss_profile_id: duplicate guard link"
		for id: String in link.member_ids:
			if not guards.has(id) or linked.has(id) or guards[id].link_id != link.id:
				return path + "/boss_profile_id: mismatched guard link"
			linked[id] = true
		links[link.id] = true
	if linked.size() != guards.size():
		return path + "/boss_profile_id: unlinked dedicated guard"
	var error := _validate_events(s.normal_events, stage_id, "normal", {})
	if not error.is_empty():
		return error
	error = _validate_events(boss.reinforcement_events, stage_id, "boss", phases)
	if not error.is_empty():
		return error
	for encounter_id: String in boss.initial_encounter_ids:
		error = _validate_encounter(stage_id, encounter_id, "boss")
		if not error.is_empty():
			return error
	return _validate_spawn_graph(stage_id)

## Spawn chains are evaluated in the actual stage/phase/variant context.
## A split child cannot recursively spawn the parent or another ancestor.
func _validate_spawn_graph(stage_id: int) -> String:
	for phase: String in ["normal", "boss"]:
		var graph := {}
		for enemy_id: String in _root.enemies:
			for variant_id: String in _root.enemies[enemy_id].allowed_variants:
				var unit := resolve_unit(stage_id, enemy_id, variant_id, phase)
				if unit.is_empty():
					continue
				var node := enemy_id + ":" + variant_id
				var edges: Array[String] = []
				var ids: Array = unit.ability_ids.duplicate()
				if unit.role == "boss_body":
					var boss: Dictionary = _root.boss_profiles[stage(stage_id).boss_profile_id]
					if boss.body.enemy_id == enemy_id:
						for p: Dictionary in boss.phases:
							ids.append_array(p.on_enter_ability_ids)
							ids.append_array(p.get("on_exit_ability_ids", []))
							ids.append_array(p.get("replace_ability_ids", []))
				for aid: String in ids:
					for action: Dictionary in _root.abilities[aid].actions:
						if action.op in ["spawn_children", "spawn_boss_relative"]:
							var target := resolve_unit(stage_id, action.enemy_id, action.variant_id, phase)
							if target.is_empty():
								return "/abilities/" + aid + ": disallowed spawn target in stage " + str(stage_id) + "/" + phase
							edges.append(action.enemy_id + ":" + action.variant_id)
						elif action.op == "spawn_encounter":
							var expanded := expand_encounter(stage_id, action.encounter_id, phase)
							if not expanded.error.is_empty():
								return "/abilities/" + aid + ": " + expanded.error
							for placement: Dictionary in expanded.placements:
								edges.append(placement.unit.enemy_id + ":" + placement.unit.variant_id)
				graph[node] = edges
		var done := {}
		for node: String in graph:
			if _cycle(graph, node, {}, done):
				return "/stages/%d: cyclic spawn reference at %s/%s" % [stage_id, phase, node]
		var depths := {}
		for node: String in graph:
			if _graph_depth(graph, node, depths) > int(_root.rules.limits.max_spawn_generation):
				return "/stages/%d: spawn generation limit at %s/%s" % [stage_id, phase, node]
	return ""

static func _graph_depth(graph: Dictionary, node: String, cache: Dictionary) -> int:
	if cache.has(node):
		return int(cache[node])
	var length := 0
	for child: String in graph.get(node, []):
		length = maxi(length, _graph_depth(graph, child, cache) + 1)
	cache[node] = length
	return length

func _is_no_reward(unit: Dictionary) -> bool:
	var profile: Dictionary = _root.reward_profiles[unit.reward.profile_id]
	return profile.coin_mode == "none" and profile.heart_policy == "none" and profile.eligible_causes.is_empty()

func _validate_events(events: Array, stage_id: int, phase: String, phases: Dictionary) -> String:
	var seen := {}
	var duration: int = int(stage(stage_id).normal_duration_s)
	var has_start := false
	for event: Dictionary in events:
		var path := "/stages/%d/%s_events/%s" % [stage_id, phase, event.id]
		if seen.has(event.id):
			return path + ": duplicate event ID"
		seen[event.id] = true
		has_start = has_start or event.at_s == 0
		if event.clock != phase + "_elapsed":
			return path + "/clock: wrong phase"
		if event.repeat_every_s == null and event.max_runs != 1:
			return path + ": one-shot event requires max_runs=1"
		if event.repeat_every_s != null and int(event.repeat_every_s * 60) < 1:
			return path + ": interval below one tick"
		if event.until_s != null and event.until_s < event.at_s:
			return path + ": until is before first occurrence"
		if event.has("alternatives") and event.has("weighted_choices"):
			return path + ": mutually exclusive alternatives and weighted choices"
		if not event.learn_ids.is_empty() and (event.has("weighted_choices") or event.has("alternatives")):
			return path + ": introduction cannot be randomized"
		if phase == "normal":
			if event.at_s >= duration or (event.until_s != null and event.until_s >= duration):
				return path + ": normal event exceeds boss boundary"
			if _root.meta.profile == "production" and (event.at_s > duration - 12 or (event.repeat_every_s != null and (event.until_s == null or event.until_s > duration - 12))):
				return path + ": new normal events forbidden in final 12 seconds"
		var bad := _validate_terms(event, path)
		if not bad.is_empty():
			return bad
		for candidate: Dictionary in event.get("alternatives", []):
			if not _valid_phase_refs(candidate.condition, phases):
				return path + ": unknown phase in alternative"
		var encounters: Array = [event.encounter_id]
		for key in ["alternatives", "weighted_choices"]:
			for candidate: Dictionary in event.get(key, []):
				encounters.append(candidate.encounter_id)
		for id: String in encounters:
			bad = _validate_encounter(stage_id, id, phase)
			if not bad.is_empty():
				return path + ": " + bad
	if phase == "normal" and not has_start:
		return "/stages/%d/normal_events: missing opening event" % stage_id
	return ""

func _valid_phase_refs(value: Variant, phases: Dictionary) -> bool:
	if value is Dictionary:
		if value.get("op") == "phase_is" and not phases.has(value.phase_id):
			return false
		for child: Variant in value.values():
			if not _valid_phase_refs(child, phases):
				return false
	elif value is Array:
		for child: Variant in value:
			if not _valid_phase_refs(child, phases):
				return false
	return true

func _validate_encounter(stage_id: int, encounter_id: String, phase: String) -> String:
	var result := expand_encounter(stage_id, encounter_id, phase)
	return result.error

func expand_encounter(stage_id: int, encounter_id: String, phase: String) -> Dictionary:
	var s := stage(stage_id)
	var encounter := definition("encounters", encounter_id)
	if s.is_empty() or encounter.is_empty():
		return {"error": "/encounters/" + encounter_id + ": unresolved encounter/stage"}
	var arena: Dictionary = _root.arena_profiles[s.arena_profile_id]
	var grid := int(_root.rules.grid_px)
	var occupied := {}
	var placements: Array[Dictionary] = []
	var units_by_instance := {}
	for instance: Dictionary in encounter.squad_instances:
		var path: String = "/encounters/" + encounter_id + "/" + instance.id
		if not arena.lanes.has(instance.lane_id):
			return {"error": path + ": unknown arena lane"}
		var lane: Dictionary = arena.lanes[instance.lane_id]
		var squad: Dictionary = _root.squads[instance.squad_id]
		var formation: Dictionary = _root.formations[squad.formation_id]
		var slots: Array[Dictionary] = []
		if formation.mode == "row_grid":
			var columns := int(lane.width_cells) if formation.columns is String else int(formation.columns)
			for y in formation.row_roles.size():
				for x in columns:
					slots.append({"x": float(x), "y": float(y), "role": formation.row_roles[y]})
		else:
			for slot: Dictionary in formation.slots:
				var x := float(slot.x_cell)
				slots.append({"x": x, "y": float(slot.y_cell), "role": slot.role})
				if formation.mirror and x != 0:
					slots.append({"x": -x, "y": float(slot.y_cell), "role": slot.role})
		var counts := {}
		for slot: Dictionary in slots:
			counts[slot.role] = int(counts.get(slot.role, 0)) + 1
		var recipes := {}
		if counts.size() != squad.members_by_role.size():
			return {"error": path + ": role count mismatch"}
		for role: String in counts:
			if not squad.members_by_role.has(role):
				return {"error": path + ": missing role recipe " + role}
			var recipe: Array[Dictionary] = []
			for member: Dictionary in squad.members_by_role[role]:
				var count := int(counts[role]) - recipe.size() if member.count is String else int(member.count)
				if count <= 0 or count > int(counts[role]) - recipe.size():
					return {"error": path + ": recipe exceeds slots"}
				var unit := resolve_unit(stage_id, member.enemy_id, member.variant_id, phase)
				if unit.is_empty() or unit.role in ["boss_body", "dedicated_guard"] or (phase == "boss" and (unit.role != "reinforcement" or not _is_no_reward(unit))):
					return {"error": path + ": role/variant not permitted for phase"}
				if formation.mode == "row_grid" and unit.stats.size_px != grid:
					return {"error": path + ": row_grid requires a 32px unit"}
				for i in count:
					recipe.append({"unit": unit, "movement_id": member.get("movement_id", instance.get("path_override_id", squad.movement_id)), "member_speed_mult":member.get("speed_mult",1.0), "member_phase_offset_s":member.get("phase_offset_s",0.0)})
			if recipe.size() != int(counts[role]):
				return {"error": path + ": recipe does not fill role slots"}
			recipes[role] = recipe
		var local: Array[Dictionary] = []
		var bounds := Rect2()
		for slot: Dictionary in slots:
			var member: Dictionary = recipes[slot.role].pop_front()
			var size := float(member.unit.stats.size_px)
			var rect := Rect2(Vector2(slot.x * grid - size * 0.5, slot.y * grid), Vector2(size, size))
			bounds = rect if local.is_empty() else bounds.merge(rect)
			local.append({"unit": member.unit, "rect": rect, "role": slot.role, "movement_id": member.movement_id, "member_speed_mult":member.member_speed_mult, "member_phase_offset_s":member.member_phase_offset_s})
		var lane_rect := Rect2(float(lane.x_cell) * grid, 0, float(lane.width_cells) * grid, float(arena.stop_y_px))
		var offset := Vector2(lane_rect.position.x - bounds.position.x, lane_rect.position.y)
		if instance.anchor == "top_center":
			offset.x += (lane_rect.size.x - bounds.size.x) * 0.5
		elif instance.anchor == "top_right":
			offset.x += lane_rect.size.x - bounds.size.x
		offset += Vector2(instance.offset_cells[0], instance.offset_cells[1]) * grid
		if instance.has("mirror_of"):
			if not units_by_instance.has(instance.mirror_of) or units_by_instance[instance.mirror_of].size() != local.size():
				return {"error": path + ": invalid mirror composition"}
		var instance_records := []
		for i in local.size():
			var record: Dictionary = local[i]
			var rect: Rect2 = record.rect
			rect.position += offset
			if instance.has("mirror_of"):
				var original: Dictionary = units_by_instance[instance.mirror_of][i]
				if original.unit.enemy_id != record.unit.enemy_id or original.unit.variant_id != record.unit.variant_id:
					return {"error": path + ": mirror unit mismatch"}
				rect.position = Vector2(float(arena.width_px) - original.rect.end.x, original.rect.position.y)
			if not lane_rect.encloses(rect):
				return {"error": path + ": footprint outside lane"}
			for y in range(floori(rect.position.y / grid), ceili(rect.end.y / grid)):
				for x in range(floori(rect.position.x / grid), ceili(rect.end.x / grid)):
					var cell := Vector2i(x, y)
					for other: Rect2 in occupied.get(cell, []):
						if rect.intersects(other):
							return {"error": path + ": overlapping footprints"}
					if not occupied.has(cell):
						occupied[cell] = []
					occupied[cell].append(rect)
			record.rect = rect
			record.squad_id = instance.id
			record.admission_group = instance.admission_group
			record.speed_mult = squad.speed_mult * record.member_speed_mult
			record.phase_offset_s = instance.get("phase_offset_s", 0.0) + record.member_phase_offset_s
			placements.append(record)
			instance_records.append(record)
		units_by_instance[instance.id] = instance_records
	return {"error": "", "placements": placements}
