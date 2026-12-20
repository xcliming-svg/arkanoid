extends SceneTree
## Tests the detached common data interpreter. Does not assert integrated
## attacks, physical movement, spawn admission or a completed production battle.
const Data = preload("res://scripts/world/campaign_v3_data.gd")
const Rules = preload("res://scripts/world/campaign_v3_rules.gd")
const Timeline = preload("res://scripts/world/campaign_v3_timeline.gd")
const Program = preload("res://scripts/world/campaign_v3_program.gd")
const Phase = preload("res://scripts/world/campaign_v3_phase.gd")
const Attack = preload("res://scripts/world/campaign_v3_attack.gd")
const Movement = preload("res://scripts/world/campaign_v3_movement.gd")
const Effects = preload("res://scripts/world/campaign_v3_effects.gd")
var _checks := 0
var _failures := 0

func check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("V3_BEHAVIOR_FAIL ", label)

func fixture_unit(id: int, role: String, hp: float, pos: Vector2, tags: Array, squad: String = "a") -> Dictionary:
	return {"id": id, "role": role, "hp": hp, "max_hp": 100.0, "position": pos,
		"tags": tags, "variant_id": "normal", "squad_id": squad, "encounter_id": "e", "alive": hp > 0.0}

func _initialize() -> void:
	var result := Data.load_file("res://docs/arkanoid_campaign_v3.example.json", Data.SCHEMA_SOURCE, true)
	check(result.error.is_empty(), "load example")
	if not result.error.is_empty():
		_finish()
		return
	var db: RefCounted = result.database
	var caster := fixture_unit(1, "regular", 100, Vector2(0, 0), ["support"])
	var a := fixture_unit(4, "regular", 40, Vector2(5, 5), ["frontline"])
	var b := fixture_unit(3, "regular", 40, Vector2(5, 5), ["frontline"])
	var full := fixture_unit(5, "regular", 100, Vector2(4, 4), ["frontline"])
	var remote := fixture_unit(6, "regular", 1, Vector2(200, 200), ["frontline"])
	var boss := fixture_unit(2, "boss_body", 10, Vector2(1, 1), ["frontline"])
	var dead := fixture_unit(7, "regular", 0, Vector2(1, 1), ["frontline"])
	var units := [caster, a, b, full, remote, boss, dead]
	var selector := {"scope": "same_encounter", "tags_all": ["frontline"], "radius_px": 95,
		"max_targets": 2, "sort": "lowest_hp_ratio", "exclude_self": true, "include_boss_body": false, "include_full_hp": false}
	var selected := Rules.select(selector, caster, units)
	check(selected.size() == 2 and selected[0].id == 3 and selected[1].id == 4, "selector radius/tag/stable tie/cap/boss exclusion")
	check(Rules.select({"scope": "boss_body"}, caster, units).size() == 1, "explicit boss selector")
	check(Rules.select({"scope": "self"}, caster, units)[0].id == 1, "self selector")
	check(Rules.condition({"op": "all", "conditions": [{"op": "hp_pct_lte", "value": 50}, {"op": "not", "condition": {"op": "hp_pct_gt", "value": 50}}]}, a, units, {}), "nested condition")
	check(Rules.condition({"op": "alive_count_gte", "selector": selector, "value": 2}, caster, units, {}), "alive count")
	check(Rules.condition({"op": "occurrence_mod", "modulus": 2, "remainder": 1}, caster, units, {"occurrence": 3}), "occurrence mod")
	check(Rules.guard_link({"member_ids": ["a", "b"], "active_when": "all_alive"}, {"a": true, "b": false}) == {"active": false, "alive": 1}, "guard link")
	_test_program(db, caster, units, boss)
	_test_timeline(db, caster, units)
	_test_effects(db, a, boss)
	_test_movement(db, caster, units)
	_test_attack(db, boss, units)
	_finish()

func _test_program(db: RefCounted, caster: Dictionary, units: Array, boss: Dictionary) -> void:
	var prog := Program.new()
	prog.configure(db, caster.id, 0, ["heal_nearby"])
	prog.begin_tick(179)
	check(prog.run(caster, units, {}).is_empty(), "interval not early")
	prog.begin_tick(180)
	var issued := prog.run(caster, units, {})
	check(issued.size() == 1 and issued[0].op == "apply_effect" and issued[0].target_ids == [3, 4, 5], "interval effect target command")
	check(prog.run(caster, units, {}).is_empty(), "same tick no duplicate")
	prog.begin_tick(359)
	check(prog.run(caster, units, {}).is_empty(), "repeat not early")
	prog.begin_tick(360)
	check(prog.run(caster, units, {}).size() == 1, "interval repeats")
	var profile: Dictionary = db.definition("boss_profiles", "s08_boss")
	var resolved: Dictionary = db.resolve_unit(8, "24", "boss", "boss")
	var phase := Phase.new()
	phase.configure(profile, resolved)
	check(phase.update(100).size() == 1 and phase.id() == "base", "initial phase")
	check(phase.update(51).is_empty(), "phase not early")
	var transition := phase.update(50)
	check(transition.size() == 1 and phase.id() == "rage", "phase at threshold")
	check(phase.update(90).is_empty() and phase.id() == "rage", "phase monotonic after healing")
	prog.configure(db, boss.id, 0, [])
	prog.manual(transition[0].enters, boss, units, {"phase_id": "rage"})
	issued = prog.run(boss, units, {"phase_id": "rage"})
	check(issued.size() == 2 and issued[0].op == "set_modifier" and issued[1].op == "dash", "phase actions in order")
	prog.manual(transition[0].enters, boss, units, {"phase_id": "rage"})
	check(prog.run(boss, units, {}).is_empty(), "phase max uses")
	prog.configure(db, boss.id, 0, [])
	prog.manual(transition[0].enters, boss, units, {})
	prog.cancel("death")
	check(prog.run(boss, units, {}).is_empty(), "cancel on death")
	check(prog.fault.is_empty(), "no program fault")

func _test_timeline(db: RefCounted, caster: Dictionary, units: Array) -> void:
	var profile: Dictionary = db.definition("boss_profiles", "s08_boss")
	var timeline := Timeline.new()
	timeline.start(profile.reinforcement_events, 1234, 16)
	check(timeline.issue(899, caster, units, {}).is_empty(), "timeline not early")
	var batch := timeline.issue(900, caster, units, {"phase_id": "rage"})
	check(batch.size() == 1 and batch[0].encounter_id == "boss_wings" and batch[0].expiry_tick == 1200 and batch[0].occurrence == 1, "phase alternative and TTL")
	check(timeline.issue(900, caster, units, {}).is_empty(), "timeline same tick")
	batch = timeline.issue(1800, caster, units, {"phase_id": "rage"})
	check(batch.size() == 1 and batch[0].encounter_id == "boss_support" and batch[0].occurrence == 2, "alternating phase event")
	check(timeline.fault.is_empty(), "no timeline fault")
	var event: Dictionary = profile.reinforcement_events[0].duplicate(true)
	event.erase("alternatives")
	event.weighted_choices = [{"encounter_id": "boss_wings", "weight": 1}, {"encounter_id": "boss_support", "weight": 1}]
	var other := Timeline.new()
	timeline.start([event], 42, 16)
	other.start([event], 42, 16)
	for i in range(1, 12):
		check(timeline.issue(i * 900, caster, units, {}) == other.issue(i * 900, caster, units, {}), "seed replay " + str(i))

func _test_effects(db: RefCounted, target: Dictionary, boss: Dictionary) -> void:
	var ledger := Effects.new()
	var heal: Dictionary = db.definition("effects", "heal_5")
	check(ledger.apply("heal_5", heal, target, 0).amount == 5.0, "instant heal amount")
	check(not ledger.apply("heal_5", heal, boss, 0).applied, "no boss heal")
	var effect := {"kind": "stat_modifier", "duration_s": 1.0, "allow_boss_body": false,
		"amount": {"basis": "multiplier", "value": 0.8}, "attribute": "move_speed_mult",
		"stacking": {"group": "slow", "policy": "refresh", "max_stacks": 1}}
	check(ledger.apply("slow", effect, target, 0).applied and is_equal_approx(ledger.modifier("move_speed_mult"), 0.8), "modifier")
	ledger.apply("slow", effect, target, 30)
	ledger.expire(60)
	check(is_equal_approx(ledger.modifier("move_speed_mult"), 0.8), "refresh no stack")
	ledger.expire(90)
	check(ledger.active_ids().is_empty(), "expire exactly")
	effect.stacking.policy = "stack_capped"
	effect.stacking.max_stacks = 2
	check(ledger.apply("slow", effect, target, 100).applied and ledger.apply("slow", effect, target, 100).applied and not ledger.apply("slow", effect, target, 100).applied, "bounded stack")
	check(is_equal_approx(ledger.modifier("move_speed_mult"), 0.64), "stack product")
	ledger.remove("slow")
	check(ledger.active_ids().is_empty(), "remove")
	var barrier := {"kind": "barrier", "duration_s": null, "allow_boss_body": true,
		"amount": {"basis": "flat", "value": 15}, "barrier_kind": "all",
		"stacking": {"group": "shield", "policy": "no_stack", "max_stacks": 1}}
	check(ledger.apply("shield", barrier, target, 100).applied, "barrier install")
	check(ledger.consume_barrier(8) == 0.0 and ledger.consume_barrier(9) == 2.0 and ledger.active_ids().is_empty(), "barrier depletion remainder")

func _test_movement(db: RefCounted, source: Dictionary, units: Array) -> void:
	var movement := Movement.new()
	var march: Dictionary = db.definition("movements", "march")
	movement.configure(march, Vector2.ZERO)
	check(movement.velocity(0, source, units, {}, 20, 2, 35) == Vector2(0, 35), "movement personal cap")
	source.at_front_limit = true
	check(movement.velocity(1, source, units, {}, 20, 2, 35).is_zero_approx() and movement.finished, "advance condition")
	var hold := {"base_mult": 1, "loop": false, "steps": [
		{"op": "waypoint", "offset_cells": [1, 0], "speed_mult": 1, "hold_s": 0.5},
		{"op": "hold", "duration_s": null}]}
	movement.configure(hold, Vector2.ZERO)
	source.position = Vector2.ZERO
	for tick in range(60):
		source.position += movement.velocity(tick, source, units, {}, 32, 1, 50) / 60.0
	check(source.position.distance_to(Vector2(32, 0)) <= 0.001, "waypoint actual integrated requested steps")
	check(movement.velocity(60, source, units, {}, 32, 1, 50).is_zero_approx(), "waypoint hold starts")
	check(movement.velocity(90, source, units, {}, 32, 1, 50).is_zero_approx(), "permanent hold")
	source.stopped = true
	movement.configure(march, Vector2.ZERO)
	check(movement.velocity(0, source, units, {}, 32, 1, 50).is_zero_approx(), "stopped movement")
	source.erase("stopped")
	check(movement.fault.is_empty(), "movement no fault")
	check(Rules.guard_link({"member_ids": ["a", "b"], "active_when": "all_alive"}, {"a": {"alive": true, "stopped": true}, "b": {"alive": true}}) == {"active": false, "alive": 2}, "guard alive separate from eligible")

func _test_attack(db: RefCounted, boss: Dictionary, units: Array) -> void:
	var attack := Attack.new()
	var body: Dictionary = db.resolve_unit(8, "24", "boss", "boss")
	boss.distance_to_castle = 100.0
	attack.configure(db, boss.id, body.attack_records, body.attack_ids, 0)
	var telegraph := attack.begin(0, boss, units, {})
	check(telegraph.attack_id == "boss24_shot" and telegraph.windup_end == 68 and telegraph.volleys[0].shots.size() == 2, "attack telegraph locks angles")
	attack.replace_attacks([])
	var reserve_requests: Array[int] = []
	var allow := {"value": false}
	var reserve := func(count: int) -> bool:
		reserve_requests.append(count)
		return allow.value
	var by_id := {boss.id: boss}
	check(attack.fire_due(67, by_id, reserve).is_empty() and reserve_requests.is_empty(), "windup not early")
	check(attack.fire_due(68, by_id, reserve).is_empty() and reserve_requests == [2], "atomic capacity rejected")
	allow.value = true
	var fired := attack.fire_due(69, by_id, reserve)
	check(fired.size() == 1 and fired[0].shots.size() == 2 and fired[0].shots[0].angle_deg == -12 and fired[0].shots[1].angle_deg == 12, "phase override retains locked volley")
	check(fired[0].reserved_capacity == 2 and attack.attack_count() == 1, "count only fired anchor")
	check(attack.fire_due(69, by_id, reserve).is_empty(), "no double delivery")
	attack.configure(db, boss.id, body.attack_records, body.attack_ids, 0)
	attack.begin(0, boss, units, {})
	attack.cancel("stop")
	check(attack.fire_due(68, by_id, reserve).is_empty(), "stop cancels pending attack")
	attack.configure(db, boss.id, body.attack_records, body.attack_ids, 0)
	attack.begin(0, boss, units, {})
	check(attack.fire_due(68, {}, reserve).is_empty() and attack.attack_count() == 0, "missing source does not fire")
	check(attack.fault.is_empty(), "attack no fault")

func _finish() -> void:
	print("V3_BEHAVIOR_FOUNDATION checks=", _checks, " failures=", _failures)
	if _failures == 0:
		print("ARKANOID_CAMPAIGN_V3_BEHAVIOR_FOUNDATION_OK")
	quit(int(_failures > 0))
