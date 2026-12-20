extends RefCounted
## Data-only condition and selector evaluation. The simulation supplies a
## snapshot of live unit state; this module never modifies the snapshot.

static func ticks(seconds: float) -> int:
	return roundi(seconds * 60.0)

static func _ratio(unit: Dictionary) -> float:
	return float(unit.get("hp", 0.0)) / maxf(float(unit.get("max_hp", 1.0)), 0.000001)

static func select(selector: Dictionary, source: Dictionary, units: Array, context: Dictionary = {}) -> Array[Dictionary]:
	var scope: String = selector.scope
	var found: Array[Dictionary] = []
	var candidates := units
	# A snapshot's indices are rebuilt with the snapshot, never from moving
	# positions. The fallback is the identical complete selector scan.
	if context.has("by_id"):
		match scope:
			"self":
				candidates = [context.by_id[source.id]] if context.by_id.has(source.id) else []
			"own_squad":
				candidates = context.by_squad.get(source.squad_id, [])
			"same_encounter":
				candidates = context.by_encounter.get(source.encounter_id, [])
			"boss_body", "dedicated_guards":
				candidates = context.by_role.get("boss_body" if scope == "boss_body" else "dedicated_guard", [])
	# Spatial index is lazy and belongs to this immutable-in-use snapshot.
	# Exact distance/role/tag filters and stable sorting remain authoritative.
	if selector.has("radius_px") and candidates.size() > 32 and context.has("by_id"):
		const CELL := 128.0
		if not context.has("radius_index"):
			var grid := {}
			for unit: Dictionary in units:
				var cell := Vector2i(floori(unit.position.x/CELL),floori(unit.position.y/CELL))
				if not grid.has(cell):
					grid[cell]=[]
				grid[cell].append(unit)
			context.radius_index=grid
		var radius := float(selector.radius_px)
		var origin: Vector2 = source.position
		var first := Vector2i(floori((origin.x-radius)/CELL),floori((origin.y-radius)/CELL))
		var last := Vector2i(floori((origin.x+radius)/CELL),floori((origin.y+radius)/CELL))
		var local: Array=[]
		for y in range(first.y,last.y+1):
			for x in range(first.x,last.x+1):
				local.append_array(context.radius_index.get(Vector2i(x,y),[]))
		# The subsequent scope predicates also filter these spatial candidates.
		candidates=local
	for target: Dictionary in candidates:
		if not target.get("alive", true) or float(target.get("hp", 0.0)) <= 0.0:
			continue
		var same: bool = target.id == source.id
		if selector.get("exclude_self", false) and same:
			continue
		var boss: bool = target.role == "boss_body"
		if boss and scope not in ["self", "boss_body"] and not selector.get("include_boss_body", false):
			continue
		if scope == "self" and not same:
			continue
		if scope == "own_squad" and target.squad_id != source.squad_id:
			continue
		if scope == "same_encounter" and target.encounter_id != source.encounter_id:
			continue
		if scope == "boss_body" and not boss:
			continue
		if scope == "dedicated_guards" and target.role != "dedicated_guard":
			continue
		if target.get("team", 0) != source.get("team", 0):
			continue
		if selector.has("radius_px"):
			var position: Vector2 = source.position
			if position.distance_squared_to(target.position) > pow(float(selector.radius_px), 2):
				continue
		if not selector.get("include_full_hp", true) and _ratio(target) >= 1.0:
			continue
		if selector.has("variant_ids") and not target.variant_id in selector.variant_ids:
			continue
		var tags: Array = target.get("tags", [])
		var matches_all := true
		for tag: String in selector.get("tags_all", []):
			if not tag in tags:
				matches_all = false
				break
		if not matches_all:
			continue
		var any_tags: Array = selector.get("tags_any", [])
		var matches_any := any_tags.is_empty()
		for tag: String in any_tags:
			if tag in tags:
				matches_any = true
				break
		if not matches_any:
			continue
		var excluded := false
		for tag: String in selector.get("exclude_tags", []):
			if tag in tags:
				excluded = true
				break
		if not excluded:
			found.append(target)
	var ordering: String = selector.get("sort", "stable_id")
	var origin: Vector2 = source.position
	found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var av := 0.0
		var bv := 0.0
		match ordering:
			"nearest":
				av = origin.distance_squared_to(a.position)
				bv = origin.distance_squared_to(b.position)
			"lowest_hp_ratio":
				av = _ratio(a)
				bv = _ratio(b)
			"highest_hp_ratio":
				av = -_ratio(a)
				bv = -_ratio(b)
			"frontmost":
				av = -float(a.position.y)
				bv = -float(b.position.y)
		return int(a.id) < int(b.id) if av == bv else av < bv
	)
	var cap := int(selector.get("max_targets", 1))
	if found.size() > cap:
		found.resize(cap)
	return found

static func condition(term: Dictionary, source: Dictionary, units: Array, context: Dictionary) -> bool:
	match term.op:
		"always":
			return true
		"all":
			for child: Dictionary in term.conditions:
				if not condition(child, source, units, context):
					return false
			return true
		"any":
			for child: Dictionary in term.conditions:
				if condition(child, source, units, context):
					return true
			return false
		"not":
			return not condition(term.condition, source, units, context)
		"hp_pct_lte":
			return _ratio(source) * 100.0 <= float(term.value)
		"hp_pct_gt":
			return _ratio(source) * 100.0 > float(term.value)
		"at_attack_range":
			return source.get("at_attack_range", false)
		"at_front_limit":
			return source.get("at_front_limit", false)
		"phase_is":
			return context.get("phase_id", "") == term.phase_id
		"guard_link_active":
			return context.get("guard_links", {}).get(term.link_id, {}).get("active", false)
		"guard_alive_count_lte":
			return int(context.get("guard_links", {}).get(term.link_id, {}).get("alive", -1)) >= 0 and int(context.guard_links[term.link_id].alive) <= int(term.value)
		"alive_count_gte":
			return select(term.selector, source, units, context).size() >= int(term.value)
		"alive_count_lte":
			return select(term.selector, source, units, context).size() <= int(term.value)
		"has_effect":
			return term.effect_id in source.get("effect_ids", [])
		"lacks_effect":
			return not term.effect_id in source.get("effect_ids", [])
		"occurrence_mod":
			return int(context.get("occurrence", 0)) % int(term.modulus) == int(term.remainder)
		"attack_count_mod":
			var key := "phase_attack_count" if term.phase_only else "attack_count"
			return int(source.get(key, 0)) % int(term.modulus) == int(term.remainder)
	return false

## Resolve a weighted choice only after the containing event is issued.
## A fixed seed/sequence produces a repeatable stream independently of drawing.
static func encounter_choice(event: Dictionary, source: Dictionary, units: Array, context: Dictionary, rng: RandomNumberGenerator) -> String:
	for choice: Dictionary in event.get("alternatives", []):
		if condition(choice.condition, source, units, context):
			return choice.encounter_id
	var weighted: Array = event.get("weighted_choices", [])
	if not weighted.is_empty():
		var total := 0.0
		for choice: Dictionary in weighted:
			total += float(choice.weight)
		var needle := rng.randf() * total
		for choice: Dictionary in weighted:
			needle -= float(choice.weight)
			if needle < 0.0:
				return choice.encounter_id
		return weighted.back().encounter_id
	return event.encounter_id

static func guard_link(link: Dictionary, members: Dictionary) -> Dictionary:
	var alive := 0
	var eligible := 0
	for id: String in link.member_ids:
		var member: Variant = members.get(id, false)
		if member is Dictionary:
			if member.get("alive", false):
				alive += 1
				if not member.get("stopped", false):
					eligible += 1
		elif member == true:
			alive += 1
			eligible += 1
	var active: bool = eligible == link.member_ids.size() if link.active_when == "all_alive" else eligible > 0
	return {"active": active, "alive": alive}
