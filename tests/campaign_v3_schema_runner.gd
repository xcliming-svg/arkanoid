extends SceneTree
## Foundation-only runner: production activation, menu/save, pack and full
## runtime tests remain separate acceptance requirements.
const Schema = preload("res://scripts/world/campaign_v3_schema.gd")
const Data = preload("res://scripts/world/campaign_v3_data.gd")
const EXAMPLE := "res://docs/arkanoid_campaign_v3.example.json"
var _checks := 0
var _failures := 0
var _schema: PackedByteArray
var _example: Dictionary

func check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("V3_SCHEMA_FAIL ", label)

func reject(value: Dictionary, label: String, fragment: String) -> void:
	var result := Data.load_bytes(JSON.stringify(value).to_utf8_buffer(), _schema, true)
	check(not result.error.is_empty() and result.error.contains(fragment), label + " error=" + result.error)

func _initialize() -> void:
	_schema = FileAccess.get_file_as_bytes(Data.SCHEMA_SOURCE)
	var parsed := Schema.parse(FileAccess.get_file_as_bytes(EXAMPLE))
	check(parsed.error.is_empty(), "example JSON")
	if not parsed.error.is_empty():
		_finish()
		return
	_example = parsed.data
	var valid := Data.load_file(EXAMPLE, Data.SCHEMA_SOURCE, true)
	check(valid.error.is_empty(), "example " + valid.error)
	check(not Data.load_file(EXAMPLE, Data.SCHEMA_SOURCE, false).error.is_empty(), "fixture blocked")
	for invalid: String in ['{"a":1,"a":2}', '{"a":1,"\\u0061":2}', '{"a":1,}', '[1,]', '{"a" 1}', '[01]', '["\\q"]']:
		check(not Schema.parse(invalid.to_utf8_buffer()).error.is_empty(), "lexical reject " + invalid)
	for malformed: PackedByteArray in [PackedByteArray([0xc0, 0xaf]), PackedByteArray([0xed, 0xa0, 0x80]), PackedByteArray([0xf4, 0x90, 0x80, 0x80]), PackedByteArray([0xe2, 0x82])]:
		check(Schema.parse(malformed).error.contains("UTF-8"), "invalid UTF-8")
	var changed := _example.duplicate(true)
	changed.unregistered = 1
	reject(changed, "unknown root", "unregistered")
	changed = _example.duplicate(true)
	changed.meta.schema_version = 2
	reject(changed, "wrong version", "schema_version")
	changed = _example.duplicate(true)
	changed.enemies["20"].movement_id = "not_registered"
	reject(changed, "unresolved movement", "unresolved reference")
	changed = _example.duplicate(true)
	changed.abilities.heal_nearby.actions[0].op = "execute"
	reject(changed, "unsupported op", "actions")
	changed = _example.duplicate(true)
	changed.attacks.melee_2.damage.amount = -1
	reject(changed, "negative damage", "attacks")
	changed = _example.duplicate(true)
	changed.projectiles.boss_shot.split = {"at_fraction": 0.5, "child_projectile_id": "boss_shot", "child_angles_deg": [-10, 10], "child_damage_mult": 0.5}
	reject(changed, "projectile cycle", "cyclic split")
	changed = _example.duplicate(true)
	var template: Dictionary = changed.abilities.heal_nearby
	template.trigger = {"event": "on_death"}
	template.actions = [{"op": "spawn_children", "enemy_id": "27", "variant_id": "normal", "count": 1, "placement": "parent_slots"}]
	reject(changed, "recursive spawn", "cyclic spawn")
	changed = _example.duplicate(true)
	changed.stages[0].stat_overrides.append(changed.stages[0].stat_overrides[0].duplicate(true))
	reject(changed, "duplicate stage override", "duplicate")
	changed = _example.duplicate(true)
	changed.boss_profiles.s08_boss.phases[1].hp_pct_lte = 100
	reject(changed, "non-descending phase", "phase threshold")
	changed = _example.duplicate(true)
	changed.meta.profile = "production"
	changed.qa.allow_production = true
	reject(changed, "incomplete production", "requires 16 stages")
	if valid.error.is_empty():
		var db: RefCounted = valid.database
		check(db.root().is_read_only() and db.root().enemies["20"].stats.is_read_only(), "immutable records")
		var counts := {"intro_heal": 6, "normal_wings": 16, "boss_wings": 16, "boss_support": 12}
		for id: String in counts:
			var phase := "boss" if id.begins_with("boss") else "normal"
			var result: Dictionary = db.expand_encounter(8, id, phase)
			check(result.error.is_empty() and result.get("placements", []).size() == counts[id], "expansion " + id)
		var body: Dictionary = db.resolve_unit(8, "24", "boss", "boss")
		check(body.role == "boss_body" and body.stats.hp == 1196 and body.stats.is_read_only(), "resolved boss")
		check(db.resolve_unit(8, "24", "boss", "normal").is_empty(), "boss role gate")
		check(db.resolve_unit(7, "24", "boss", "boss").is_empty(), "stage gate")
		check(body.attack_records.boss24_shot.damage.is_read_only(), "nested attack immutable")
	var args := OS.get_cmdline_user_args()
	if args.size() == 2 and args[0] == "--migrated":
		_check_migration(args[1])
	else:
		print("V3_SCHEMA_MIGRATION_NOT_RUN no --migrated fixture given")
	_finish()

func _check_migration(path: String) -> void:
	var r := Data.load_file(path, Data.SCHEMA_SOURCE, true)
	check(r.error.is_empty(), "migrated fixture " + r.error)
	if not r.error.is_empty():
		return
	var db: RefCounted = r.database
	check(db.root().enemies.size() == 49 and db.root().stages.size() == 16, "migration manifest")
	check(not Data.load_file(path, Data.SCHEMA_SOURCE, false).error.is_empty(), "migration fixture blocked")
	var legacy := Schema.parse(FileAccess.get_file_as_bytes("res://docs/arkanoid_campaign.json"))
	check(legacy.error.is_empty(), "preserved V2 input")
	if not legacy.error.is_empty():
		return
	var waves := 0
	var numeric := 0
	for stage: Dictionary in legacy.data.stages:
		var s: Dictionary = db.stage(int(stage.stage))
		waves += s.normal_events.size()
		check(s.normal_duration_s == stage.boss_at_s and s.normal_events.size() == stage.waves.size(), "legacy event count " + str(stage.stage))
		for n: String in stage.normal:
			if n in ["37", "49"]:
				continue # V2 templates that were explicitly not eligible for normal deployment
			var item: Dictionary = db.resolve_unit(int(stage.stage), n, "normal")
			var row: Dictionary = stage.normal[n]
			check(not item.is_empty(), "legacy normal resolve " + n)
			if item.is_empty():
				continue
			check(is_equal_approx(item.stats.hp, row.hp) and item.stats.size_px == row.get("size_px", 32) and is_equal_approx(item.stats.move_speed_px_s, row.speed_px_s) and is_equal_approx(item.stats.barrier.hp, row.get("barrier_hp", 0)) and item.reward.coin_base == row.coin, "legacy normal core stats S%d/%s" % [int(stage.stage), n])
			numeric += 1
		for n: String in stage.elite:
			var item: Dictionary = db.resolve_unit(int(stage.stage), n, "elite")
			var row: Dictionary = stage.elite[n]
			check(not item.is_empty() and is_equal_approx(item.stats.hp, row.hp) and item.stats.size_px == row.get("size_px", 32) and is_equal_approx(item.stats.move_speed_px_s, row.speed_px_s) and item.reward.coin_base == row.coin, "legacy elite core stats S%d/%s" % [int(stage.stage), n])
			numeric += 1
		var b: Dictionary = db.resolve_unit(int(stage.stage), str(int(stage.boss.id)), "boss", "boss")
		check(not b.is_empty() and is_equal_approx(b.stats.hp, stage.boss.hp) and b.stats.size_px == stage.boss.size_px and is_equal_approx(b.stats.move_speed_px_s, stage.boss.speed_px_s) and b.reward.coin_base == stage.boss.coin, "legacy boss core stats S%d" % int(stage.stage))
		numeric += 1
	check(waves == 506, "legacy 506 waves")
	print("V3_SCHEMA_MIGRATION_CORE records=", numeric, " waves=", waves)

func _finish() -> void:
	print("V3_SCHEMA_FOUNDATION checks=", _checks, " failures=", _failures)
	if _failures == 0:
		print("ARKANOID_CAMPAIGN_V3_SCHEMA_FOUNDATION_OK")
	quit(int(_failures > 0))
