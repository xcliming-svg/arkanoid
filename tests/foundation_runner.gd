extends SceneTree
## Run in an isolated user:// directory. No real save file is accessed.
const App = preload("res://scripts/main.gd")
const MAIN = preload("res://scenes/main.tscn")
const Store = preload("res://scripts/persistence/json_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
const Router = preload("res://scripts/app/screen_router.gd")
const FaultStore = preload("res://tests/fault_store.gd")
const Text = preload("res://scripts/ui/ui_text.gd")
var _base: String
var _failed: int = 0
var _checks: int = 0

func _initialize() -> void:
	call_deferred("_run")

func _check(value: bool, name: String) -> void:
	_checks += 1
	if not value:
		_failed += 1
		print("FOUNDATION_FAIL " + name)
	else:
		print("FOUNDATION_PASS " + name)

func _fixture(id: String = "fixture", point: String = "battle") -> Dictionary:
	return {"schema_version": 1, "session_id": id, "resume_point_id": point, "growth": {"fixture_rank": 3}}

func _put(path: String, contents: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(contents)
	file.close()
	return true

func _raw(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path)

func _run() -> void:
	_base = "user://foundation_tests_" + Crypto.new().generate_random_bytes(12).hex_encode()
	if DirAccess.make_dir_recursive_absolute(_base) != OK:
		print("FOUNDATION_FAIL test directory")
		quit(1)
		return
	_test_storage()
	await _test_app()
	await _test_settings_repair()
	await _test_failed_routes()
	_cleanup()
	print("ARKANOID_FOUNDATION_CHECKS %d failed=%d" % [_checks, _failed])
	if _failed == 0:
		print("ARKANOID_FOUNDATION_OK")
	quit(0 if _failed == 0 else 1)

func _test_storage() -> void:
	var path: String = _base.path_join("storage.json")
	var store := FaultStore.new(path, Schemas.progress)
	var initial: Dictionary = _fixture()
	var changed: Dictionary = _fixture("next", "skill_tree")
	_check(store.read().status == Store.MISSING, "T02 missing")
	_check(store.write(initial) == Store.OK_STATUS, "T02 initial write")
	var original: PackedByteArray = _raw(path)
	_check(store.read().data == initial, "T02 valid read")
	var decoded: Dictionary = store.read().data
	_check(decoded.get("schema_version") is int and decoded.get("growth", {}).get("fixture_rank") is int, "T02 decoded progress integer types")
	store.fail_write = true
	_check(store.write(changed) == Store.IO_ERROR and _raw(path) == original, "T04 write failure preserves bytes")
	store.fail_write = false
	store.fail_promote = true
	_check(store.write(changed) == Store.IO_ERROR and _raw(path) == original, "T04 rename failure restores bytes")
	store.fail_restore = true
	_check(store.write(changed) == Store.IO_ERROR and not FileAccess.file_exists(path) and _raw(path + ".bak") == original, "T04 failed restore retains backup")
	store.fail_promote = false
	store.fail_restore = false
	_check(store.read().status == Store.OK_STATUS and _raw(path) == original, "T04 restart recovers backup")
	_check(store.write(changed) == Store.OK_STATUS and store.read().data == changed, "T04 replace existing")
	_check(_put(path + ".tmp", JSON.stringify(initial)), "T04 create orphan temp")
	_check(store.read().data == changed, "T04 ignores orphan temp")
	_check(DirAccess.rename_absolute(path, path + ".bak") == OK, "T04 simulated interrupted promotion")
	_check(store.read().data == changed, "T04 recovered prior commit not temp")
	_check(_put(path, "{bad"), "T03 corrupt fixture")
	_check(store.read().status == Store.INVALID and store.write(initial) == Store.INVALID and _raw(path) == "{bad".to_utf8_buffer(), "T03 invalid primary protected")
	_check(_put(path + ".bak", JSON.stringify(initial)), "T03 valid older backup")
	_check(store.read().status == Store.INVALID, "T03 corrupt primary never hidden by backup")
	var unsupported: Dictionary = initial.duplicate(true)
	unsupported.schema_version = 2
	_check(_put(path, JSON.stringify(unsupported)), "T03 unsupported fixture")
	_check(store.read().status == Store.UNSUPPORTED and store.write(initial) == Store.UNSUPPORTED, "T03 future version protected")
	for invalid in [
		{"schema_version": 1, "session_id": 3, "resume_point_id": "battle", "growth": {}},
		{"schema_version": 1, "session_id": "valid", "resume_point_id": "unknown", "growth": {}},
		{"schema_version": 1, "session_id": "valid", "resume_point_id": "battle", "growth": {"a": -1}},
		{"schema_version": 1, "session_id": "valid", "resume_point_id": "battle", "growth": {"a": 1.25}},
		{"schema_version": 1.5, "session_id": "valid", "resume_point_id": "battle", "growth": {}}
	]:
		_check(_put(path, JSON.stringify(invalid)) and store.read().status == Store.INVALID, "T03 invalid schema field")
	_check(_put(path, "x".repeat(Store.MAX_BYTES + 1)) and store.read().status == Store.INVALID, "T03 size cap")
	var blocked: String = _base.path_join("blocked")
	_check(DirAccess.make_dir_absolute(blocked) == OK, "T03 path collision fixture")
	_check(Store.new(blocked, Schemas.progress).read().status == Store.IO_ERROR, "T03 path is directory")
	_check(Store.new(blocked.path_join("missing").path_join("progress.json"), Schemas.progress).read().status == Store.IO_ERROR, "T03 inaccessible parent")

func _spawn(progress: Store, settings: Store, scenes: Dictionary = {}) -> App:
	var app: App = MAIN.instantiate() as App
	app.configure(progress, settings, scenes)
	root.add_child(app)
	return app

func _intent(app: App, action: StringName) -> void:
	app._router.current.intent.emit(action)

func _modal(app: App, action: StringName) -> void:
	if app._top_modal() != null:
		app._top_modal().intent.emit(action)

func _escape(app: App, echo: bool = false) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = KEY_ESCAPE
	key.pressed = true
	key.echo = echo
	app._input(key)

func _test_app() -> void:
	var path: String = _base.path_join("app_progress.json")
	var settings_path: String = _base.path_join("app_settings.json")
	var progress := Store.new(path, Schemas.progress)
	var settings := Store.new(settings_path, Schemas.settings)
	var app: App = _spawn(progress, settings)
	if app.current_screen_id() != "title":
		_check(false, "T01 title initialized")
		app.free()
		return
	_check(true, "T01 title initialized")
	_intent(app, &"start")
	_check(app.current_screen_id() == "menu", "T01 title to menu")
	_check(app._router.current._continue_button.disabled, "T02 continue disabled")
	_intent(app, &"settings")
	_check(app._top_modal() != null and app._top_modal().mode == &"settings", "T06 menu settings")
	var audio_data: Dictionary = Schemas.default_settings()
	audio_data.buses.BGM.volume = 0.5
	audio_data.buses.SFX.muted = true
	app._apply_settings(audio_data)
	_check(app._top_modal() == null and app.current_screen_id() == "menu", "T06 settings return to menu")
	_check(settings.read().data == audio_data and progress.read().status == Store.MISSING, "T08 settings independent")
	var decoded_settings: Dictionary = settings.read().data
	_check(decoded_settings.get("schema_version") is int and decoded_settings.get("buses", {}).get("BGM", {}).get("volume") is float, "T08 decoded settings numeric types")
	_intent(app, &"new_game")
	_check(app.current_screen_id() == "battle" and progress.read().status == Store.OK_STATUS, "T02 new game")
	if app.current_screen_id() != "battle":
		app.free()
		return
	var first_id: String = app.session_snapshot().get("session_id", "")
	var screen: Control = app._router.current
	var sentinel := Node.new()
	screen.add_child(sentinel)
	_escape(app)
	_check(app._top_modal() != null and screen.process_mode == Node.PROCESS_MODE_DISABLED, "T06 escape pauses processing")
	_escape(app, true)
	_check(app._modals.size() == 1, "T06 key echo ignored")
	_intent(app, &"pause")
	_check(app._modals.size() == 1, "T06 underlying duplicate ignored")
	_check(not app.request_session_screen("skill_tree"), "T06 commands blocked while paused")
	_modal(app, &"settings")
	_check(app._modals.size() == 2 and app._top_modal().mode == &"settings", "T06 pause settings")
	_escape(app)
	_check(app._modals.size() == 1 and screen.process_mode == Node.PROCESS_MODE_DISABLED, "T06 settings closes to pause")
	_modal(app, &"close")
	_check(app._top_modal() == null and app._router.current == screen and sentinel.get_parent() == screen, "T05 pause preserves instance and child")
	_check(app.record_battle_outcome(true) and app.current_screen_id() == "battle", "T07 battle win not final")
	_check(app.record_battle_outcome(false) and app.current_screen_id() == "battle", "T07 battle loss not final")
	_check(not app.request_session_screen("result"), "T07 invalid destination rejected")
	_escape(app)
	_modal(app, &"confirm_menu")
	_modal(app, &"confirm")
	_check(app.current_screen_id() == "menu" and app.session_snapshot().is_empty(), "T05 menu clears active session")
	var before: PackedByteArray = _raw(path)
	_intent(app, &"new_game")
	_check(app._top_modal() != null and app._top_modal().mode == &"confirm_new", "T02 existing save confirmation")
	_modal(app, &"close")
	_check(_raw(path) == before and app.current_screen_id() == "menu" and app.session_snapshot().is_empty(), "T02 cancel preserves bytes and session")
	app.free()
	await process_frame
	app = _spawn(progress, settings)
	_intent(app, &"start")
	_check(not app._router.current._continue_button.disabled, "T02 restart continue enabled")
	_intent(app, &"continue")
	_check(app.current_screen_id() == "battle" and app.session_snapshot().get("session_id") == first_id, "T02 restart restores session")
	_check(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("BGM")), linear_to_db(0.5)) and AudioServer.is_bus_mute(AudioServer.get_bus_index("SFX")), "T08 restored volume and mute")
	app.free()
	await process_frame
	_check(progress.write(_fixture()) == Store.OK_STATUS, "T05 seed growth")
	app = _spawn(progress, settings)
	_intent(app, &"start")
	_intent(app, &"continue")
	for i in range(4):
		_check(app.request_session_screen("skill_tree"), "T05 battle to tree")
		_check(app.session_snapshot().get("growth") == {"fixture_rank": 3} and app.session_snapshot().get("session_id") == "fixture", "T05 growth and id stable")
		_escape(app)
		_check(app._top_modal() != null, "T06 tree pause")
		_escape(app)
		_check(app.request_session_screen("battle"), "T05 tree to battle")
		await process_frame
	_check(app.request_session_screen("skill_tree") and app.save_checkpoint() == Store.OK_STATUS, "T05 explicit checkpoint")
	_check(progress.read().data.resume_point_id == "skill_tree", "T05 checkpoint resume ID")
	_check(app.request_final_result(true) and app.current_screen_id() == "result", "T07 success result")
	_intent(app, &"menu")
	_intent(app, &"continue")
	_check(app.current_screen_id() == "skill_tree", "T02 resume tree")
	_check(app.request_final_result(false) and app.current_screen_id() == "result", "T07 failure result")
	_intent(app, &"menu")
	_intent(app, &"new_game")
	_modal(app, &"confirm")
	_check(app.current_screen_id() == "battle" and app.session_snapshot().get("session_id") != "fixture", "T05 fresh session after result")
	_check(app._screen_host.get_child_count() == 1 and app._overlay_host.get_child_count() == 0, "T09 no retained screen or modal children")
	TranslationServer.set_locale("en")
	_check(Text.get_text(&"UI_MENU") == "메인 메뉴", "T08 Korean fallback")
	_check(Text.get_text(&"MISSING_FIXTURE_KEY") != "MISSING_FIXTURE_KEY", "T08 missing key fallback")
	TranslationServer.set_locale("ko")
	app.free()
	await process_frame
	_check(_put(path, "{broken"), "T03 invalid UI fixture")
	app = _spawn(progress, settings)
	_intent(app, &"start")
	_check(app._router.current._continue_button.disabled, "T03 invalid continue disabled")
	_intent(app, &"new_game")
	_check(app.current_screen_id() == "battle" and app.save_checkpoint() == Store.INVALID and _raw(path) == "{broken".to_utf8_buffer(), "T03 temporary session protects source")
	app.free()
	await process_frame

func _test_settings_repair() -> void:
	var path: String = _base.path_join("repair_settings.json")
	var damaged: String = "{broken settings"
	var settings := FaultStore.new(path, Schemas.settings)
	var defaults: Dictionary = Schemas.default_settings()
	_check(_put(path, damaged), "T08 damaged settings fixture")
	settings.fail_promote = true
	_check(settings.write(defaults, true) == Store.IO_ERROR and _raw(path) == damaged.to_utf8_buffer(), "T08 failed settings repair restores original")
	settings.fail_promote = false
	var progress := Store.new(_base.path_join("repair_progress.json"), Schemas.progress)
	var app: App = _spawn(progress, settings)
	_intent(app, &"start")
	_intent(app, &"settings")
	_modal(app, &"apply")
	_check(app._top_modal() == null and settings.read().data == defaults, "T08 explicit Apply repairs damaged settings")
	var archived: bool = false
	for filename in DirAccess.get_files_at(_base):
		if filename.begins_with(path.get_file() + ".invalid-"):
			archived = _raw(_base.path_join(filename)) == damaged.to_utf8_buffer()
	_check(archived and progress.read().status == Store.MISSING, "T08 malformed original archived and progress unchanged")
	var future: String = '{"schema_version":2}'
	_check(_put(path, future) and settings.write(defaults, true) == Store.UNSUPPORTED and _raw(path) == future.to_utf8_buffer(), "T08 newer settings version protected")
	app.free()
	await process_frame

func _test_failed_routes() -> void:
	var path: String = _base.path_join("failed_route.json")
	var progress := FaultStore.new(path, Schemas.progress)
	var settings := Store.new(_base.path_join("route_settings.json"), Schemas.settings)
	var overrides: Dictionary = Router.SCENES.duplicate()
	overrides.erase("skill_tree")
	var app: App = _spawn(progress, settings, overrides)
	_intent(app, &"start")
	progress.fail_write = true
	_intent(app, &"new_game")
	_check(app.current_screen_id() == "menu" and app.session_snapshot().is_empty() and progress.read().status == Store.MISSING, "T04 failed initial write keeps menu")
	progress.fail_write = false
	_intent(app, &"new_game")
	_check(app.current_screen_id() == "battle", "T04 retry after failed save")
	var snapshot: Dictionary = app.session_snapshot()
	var old: Control = app._router.current
	_check(not app.request_session_screen("skill_tree") and app._router.current == old and app.session_snapshot() == snapshot and not app._router.busy, "T07 missing registration keeps state")
	app._router._scenes["skill_tree"] = "res://tests/missing_skill_tree.tscn"
	_check(not app.request_session_screen("skill_tree") and app._router.current == old and app.session_snapshot() == snapshot and not app._router.busy, "T07 unavailable scene path keeps state")
	_escape(app)
	_check(app._top_modal() != null, "T07 input restored after rejected route")
	app.free()
	await process_frame

func _cleanup() -> void:
	var dir: DirAccess = DirAccess.open(_base)
	if dir == null:
		return
	for file in dir.get_files():
		dir.remove(file)
	for folder in dir.get_directories():
		dir.remove(folder)
	DirAccess.remove_absolute(_base)
