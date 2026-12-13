extends SceneTree
## Native-window QA: input through the Viewport GUI, not direct app intents.
## All save fixtures use a unique user:// directory. Captures are ignored build outputs.
const App = preload("res://scripts/main.gd")
const MAIN = preload("res://scenes/main.tscn")
const Store = preload("res://scripts/persistence/json_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
const Text = preload("res://scripts/ui/ui_text.gd")
var _capture_dir: String = "res://build/ui_qa"
var _app: App
var _base: String
var _failed: int = 0
var _checks: int = 0

func _initialize() -> void:
	var stage: String = OS.get_environment("ARKANOID_UI_QA_LOOP")
	if stage in ["rendering_after", "rendering_after_retry1"]:
		_capture_dir = "res://build/ui_rendering_quality/" + stage.trim_prefix("rendering_") + "/legacy_native"
	call_deferred("_run")

func _check(value: bool, name: String) -> void:
	_checks += 1
	if not value:
		_failed += 1
	print(("NATIVE_UI_PASS " if value else "NATIVE_UI_FAIL ") + name)

func _settle() -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw

func _capture(name: String) -> void:
	await _settle()
	var img: Image = root.get_texture().get_image()
	_check(img != null and not img.is_empty() and img.save_png(_capture_dir.path_join(name + ".png")) == OK, "capture " + name)

func _find_button(node: Node, key: StringName) -> Button:
	if node is Button:
		var button := node as Button
		if button.text == Text.get_text(key):
			return button
	for child in node.get_children():
		var result: Button = _find_button(child, key)
		if result != null:
			return result
	return null

func _key(keycode: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = keycode
	event.physical_keycode = keycode
	event.pressed = true
	root.push_input(event, true)
	await process_frame
	var released := event.duplicate() as InputEventKey
	released.pressed = false
	root.push_input(released, true)
	await _settle()

func _click(node: Node, key: StringName, duplicate: bool = false) -> void:
	if not is_instance_valid(node):
		_check(false, "click missing parent " + String(key))
		return
	var target: Button = _find_button(node, key)
	if not is_instance_valid(target) or not target.is_visible_in_tree() or target.disabled:
		_check(false, "click unavailable " + String(key))
		return
	var point: Vector2 = target.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = point
	motion.global_position = point
	root.push_input(motion, true)
	await process_frame
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.position = point
	press.global_position = point
	press.pressed = true
	press.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(press, true)
	await process_frame
	var release := press.duplicate() as InputEventMouseButton
	release.pressed = false
	release.button_mask = 0
	root.push_input(release, true)
	if duplicate:
		# A second click arrives before the deferred deletion of the old screen.
		var snapshot: Dictionary = _app.session_snapshot()
		var active: Control = _app._router.current
		var repeated_press := press.duplicate() as InputEventMouseButton
		repeated_press.double_click = true
		root.push_input(repeated_press, true)
		root.push_input(release, true)
		_check(not snapshot.is_empty() and _app.session_snapshot() == snapshot and _app._router.current == active and _app._screen_host.get_child_count() == 1 and _app._modals.is_empty(), "T06 duplicate GUI click does not recreate session or screen")
	await _settle()

func _font_check() -> void:
	var font: Font = _app.theme.default_font
	var missing: String = ""
	for character in "시작메인메뉴새게임이어하기설정종료전장스킬트리일시정지음소거확인취소":
		if not font.has_char(character.unicode_at(0)):
			missing += character
	_check(missing.is_empty(), "Korean font coverage; missing=" + missing)

func _inside(owner: Control, modal: Control) -> bool:
	return is_instance_valid(owner) and is_instance_valid(modal) and modal.is_ancestor_of(owner)

func _cleanup() -> void:
	var dir: DirAccess = DirAccess.open(_base)
	if dir != null:
		for name in dir.get_files():
			dir.remove(name)
	DirAccess.remove_absolute(_base)

func _finish() -> void:
	_cleanup()
	print("ARKANOID_NATIVE_UI_CHECKS %d failed=%d" % [_checks, _failed])
	if _failed != 0:
		quit(1)
		return
	print("ARKANOID_NATIVE_UI_OK")
	# The app must perform its own quit via the confirmation button. A timeout fails.
	await _click(_app._top_modal(), &"UI_CONFIRM")
	await create_timer(1.0).timeout
	print("NATIVE_UI_FAIL desktop exit did not quit")
	quit(1)

## Child modes are fixed test operations, never arbitrary commands or normal user saves.
func _restart_child(mode: String, fixture: String) -> void:
	if not fixture.begins_with("user://native_ui_tests_") or not fixture.get_file().trim_prefix("native_ui_tests_").is_valid_hex_number(false):
		print("RESTART_CHILD invalid fixture: " + fixture)
		quit(1)
		return
	_base = fixture
	root.title = "Arkanoid restart QA " + mode
	root.size = Vector2i(1024, 576)
	_app = MAIN.instantiate() as App
	var progress := Store.new(_base.path_join("restart_progress.json"), Schemas.progress)
	_app.configure(progress, Store.new(_base.path_join("restart_settings.json"), Schemas.settings))
	root.add_child(_app)
	root.grab_focus()
	await _settle()
	print("RESTART_CHILD_FOCUS mode=%s has_focus=%s" % [mode, root.has_focus()])
	var expected: Dictionary = progress.read()
	await _key(KEY_ENTER)
	if mode == "seed":
		_check(expected.status == Store.MISSING and _app._router.current._continue_button.disabled, "restart child seed empty")
		await _click(_app._router.current, &"UI_NEW")
		_check(_app.current_screen_id() == "battle" and progress.read().status == Store.OK_STATUS, "restart child seed committed")
	else:
		_check(expected.status == Store.OK_STATUS and not _app._router.current._continue_button.disabled, "restart child continue enabled")
		await _click(_app._router.current, &"UI_CONTINUE")
		_check(_app.current_screen_id() == "battle" and _app.session_snapshot() == expected.data, "restart child restored exact snapshot")
	var result := FileAccess.open(_base.path_join("restart_" + mode + ".json"), FileAccess.WRITE)
	if result == null:
		quit(1)
		return
	result.store_string(JSON.stringify({"pid": OS.get_process_id(), "checks": _checks, "failed": _failed, "session": _app.session_snapshot()}))
	result.close()
	# Keep a real foreground window alive long enough for the parent to observe focus loss.
	await create_timer(1.0).timeout
	quit(0 if _failed == 0 else 1)

# Launch the actual native executable rather than a console launcher that
# can finish before the child window writes its result. Keep PID and result
# evidence together; a missing report is a failure even with exit 0.
func _native_child_executable() -> String:
	var exe := OS.get_executable_path()
	if OS.get_name()=="Windows" and exe.ends_with("_console.exe"):
		var direct := exe.trim_suffix("_console.exe")+".exe"
		if FileAccess.file_exists(direct):
			return direct
	return exe

func _child_args(mode: String) -> PackedStringArray:
	var log_path: String = ProjectSettings.globalize_path(_capture_dir.path_join("restart_" + mode + ".log"))
	return PackedStringArray(["--path", ProjectSettings.globalize_path("res://"), "--log-file", log_path, "--script", "res://tests/native_ui_runner.gd", "--", mode, _base])

func _wait_child(pid: int) -> bool:
	if pid <= 0:
		return false
	var deadline: int = Time.get_ticks_msec() + 15000
	while OS.is_process_running(pid) and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	if OS.is_process_running(pid):
		OS.kill(pid)
		return false
	var exit_code: int = OS.get_process_exit_code(pid)
	print("RESTART_CHILD pid=%d exit=%d" % [pid, exit_code])
	return exit_code == 0

func _restart_and_focus() -> void:
	var pause: Control = _app._top_modal()
	var screen: Control = _app._router.current
	root.grab_focus()
	var deadline: int = Time.get_ticks_msec() + 2000
	while not root.has_focus() and Time.get_ticks_msec() < deadline:
		await create_timer(0.05).timeout
	var had_focus: bool = root.has_focus()
	var focus_events: Array[int] = [0]
	root.focus_exited.connect(func() -> void: focus_events[0] += 1, CONNECT_ONE_SHOT)
	Input.action_press(&"pause")
	var child_exe := _native_child_executable()
	print("RESTART_CHILD_EXECUTABLE ",child_exe)
	var pid: int = OS.create_process(child_exe, _child_args("seed"))
	var seed_ok: bool = await _wait_child(pid)
	print("NATIVE_UI_FOCUS parent_initial=%s focus_exited=%d parent_after=%s pause_held=%s" % [had_focus, focus_events[0], root.has_focus(), Input.is_action_pressed(&"pause")])
	# Windows may keep the parent foreground when a child is started by automation.
	# If that stimulus produces no event, minimize only this QA window and require
	# the same genuine OS focus_exited and action-release assertions before restoring.
	if had_focus and focus_events[0] == 0 and root.has_focus():
		var prior_mode: Window.Mode = root.mode
		root.mode = Window.MODE_MINIMIZED
		var minimize_deadline: int = Time.get_ticks_msec() + 2000
		while focus_events[0] == 0 and Time.get_ticks_msec() < minimize_deadline:
			await create_timer(0.05).timeout
		print("NATIVE_UI_FOCUS_MINIMIZE focus_exited=%d has_focus=%s pause_held=%s" % [focus_events[0], root.has_focus(), Input.is_action_pressed(&"pause")])
		root.mode = prior_mode
		root.grab_focus()
		await _settle()
	# Keep the real OS focus assertion intact. A second native OS window can
	# provide a different stimulus if Windows denies child-process activation.
	if had_focus and focus_events[0] == 0:
		var embed_before: bool = root.gui_embed_subwindows
		root.gui_embed_subwindows = false
		var probe := Window.new()
		probe.title = "Arkanoid QA focus target"
		probe.visible = false
		probe.size = Vector2i(320, 160)
		root.add_child(probe)
		root.grab_focus()
		await create_timer(0.15).timeout
		var prior_focus: bool = root.has_focus()
		probe.show()
		probe.grab_focus()
		var probe_deadline: int = Time.get_ticks_msec() + 3000
		while focus_events[0] == 0 and Time.get_ticks_msec() < probe_deadline:
			await create_timer(0.05).timeout
		print("NATIVE_UI_FOCUS_SECOND_WINDOW native_id=%d initial=%s target=%s root=%s focus_exited=%d pause_held=%s" % [probe.get_window_id(), prior_focus, probe.has_focus(), root.has_focus(), focus_events[0], Input.is_action_pressed(&"pause")])
		probe.hide()
		root.remove_child(probe)
		probe.queue_free()
		root.gui_embed_subwindows = embed_before
		root.grab_focus()
		await _settle()
	# Optional interactive run, never synthetic focus or a relaxed assertion.
	if had_focus and focus_events[0] == 0 and OS.get_environment("ARKANOID_MANUAL_FOCUS") == "1":
		print("NATIVE_UI_FOCUS_MANUAL: switch away from this QA window using Alt+Tab or click another window, then return.")
		var manual_deadline: int = Time.get_ticks_msec() + 20000
		while focus_events[0] == 0 and Time.get_ticks_msec() < manual_deadline:
			await create_timer(0.05).timeout
		print("NATIVE_UI_FOCUS_MANUAL_RESULT events=%d pause_held=%s" % [focus_events[0], Input.is_action_pressed(&"pause")])
		root.grab_focus()
		await _settle()
	_check(seed_ok, "T02 separate native seed process exited successfully")
	_check(had_focus and focus_events[0] > 0, "T06 actual OS window focus loss observed")
	_check(not Input.is_action_pressed(&"pause"), "T06 focus loss clears held pause action")
	_check(_app._top_modal() == pause and screen.process_mode == Node.PROCESS_MODE_DISABLED, "T06 focus loss preserves pause and blocks battle")
	Input.action_release(&"pause")
	var second: int = OS.create_process(child_exe, _child_args("resume"))
	_check(await _wait_child(second), "T02 independent native restart process exited successfully")
	var first: Variant = _read_restart_report("seed")
	var last: Variant = _read_restart_report("resume")
	_check(first is Dictionary and last is Dictionary and first.get("pid") != last.get("pid") and first.get("failed") == 0 and last.get("failed") == 0 and first.get("session") == last.get("session") and not first.get("session", {}).is_empty(), "T02 distinct processes restore same saved session")
	root.grab_focus()
	await _settle()

func _read_restart_report(mode: String) -> Variant:
	var path := _base.path_join("restart_"+mode+".json")
	var raw := FileAccess.get_file_as_string(path)
	# Copy the exact child result into ignored QA evidence before cleanup.
	var file := FileAccess.open(_capture_dir.path_join("restart_"+mode+".json"),FileAccess.WRITE)
	if file!=null:
		file.store_string(raw)
		file.close()
	var parser := JSON.new()
	if raw.is_empty() or parser.parse(raw)!=OK:
		print("RESTART_CHILD_REPORT_MISSING_OR_INVALID ",mode," bytes=",raw.length())
		return null
	return parser.data

func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("NATIVE_UI_FAIL no native display")
		quit(1)
		return
	var args: PackedStringArray = OS.get_cmdline_user_args()
	print("NATIVE_UI_ARGS ", args)
	if args.size() == 2 and args[0] in ["seed", "resume"]:
		await _restart_child(args[0], args[1])
		return
	if not args.is_empty():
		quit(1)
		return
	if DirAccess.make_dir_recursive_absolute(_capture_dir) != OK:
		print("NATIVE_UI_FAIL capture directory")
		quit(1)
		return
	_base = "user://native_ui_tests_" + Crypto.new().generate_random_bytes(12).hex_encode()
	if DirAccess.make_dir_recursive_absolute(_base) != OK:
		print("NATIVE_UI_FAIL fixture directory")
		quit(1)
		return
	root.size = Vector2i(1024, 576)
	_app = MAIN.instantiate() as App
	_app.configure(Store.new(_base.path_join("progress.json"), Schemas.progress), Store.new(_base.path_join("settings.json"), Schemas.settings))
	root.add_child(_app)
	await _settle()
	_check(_app.current_screen_id() == "title", "title native window")
	_font_check()
	await _capture("native_title")
	_check(_inside(root.gui_get_focus_owner(), _app._router.current), "title keyboard focus")
	await _key(KEY_ENTER)
	_check(_app.current_screen_id() == "menu", "keyboard start")
	await _capture("native_menu")
	await _click(_app._router.current, &"UI_SETTINGS")
	_check(is_instance_valid(_app._top_modal()) and _app._top_modal().mode == &"settings", "mouse settings")
	_check(_inside(root.gui_get_focus_owner(), _app._top_modal()), "settings focus inside modal")
	await _capture("native_settings")
	await _key(KEY_ESCAPE)
	_check(_app._top_modal() == null and _inside(root.gui_get_focus_owner(), _app._router.current), "settings escape restores menu focus")
	await _click(_app._router.current, &"UI_NEW", true)
	_check(_app.current_screen_id() == "battle", "mouse new game")
	await _key(KEY_ESCAPE)
	_check(is_instance_valid(_app._top_modal()) and _app._top_modal().mode == &"pause", "keyboard pause")
	await _capture("native_pause")
	await _restart_and_focus()
	var top: Control = _app._top_modal()
	var echo_event := InputEventKey.new()
	echo_event.keycode = KEY_ESCAPE
	echo_event.physical_keycode = KEY_ESCAPE
	echo_event.pressed = true
	echo_event.echo = true
	root.push_input(echo_event, true)
	await _settle()
	_check(_app._top_modal() == top and _app._modals.size() == 1, "T06 GUI echo after focus loss does not toggle pause")
	await _click(_app._top_modal(), &"UI_SETTINGS")
	_check(_app._modals.size() == 2 and _inside(root.gui_get_focus_owner(), _app._top_modal()), "nested settings focus")
	await _key(KEY_ESCAPE)
	_check(_app._modals.size() == 1 and _inside(root.gui_get_focus_owner(), _app._top_modal()), "escape restores pause focus")
	await _key(KEY_ESCAPE)
	_check(_app._top_modal() == null and _app.current_screen_id() == "battle", "escape resumes battle")
	root.size = Vector2i(800, 600)
	await _settle()
	var logical: Vector2 = _app.size
	_check(logical.y > 0.0 and absf(logical.x / logical.y - 16.0 / 9.0) < 0.02, "logical aspect at 800x600")
	await _capture("native_scaled")
	await _key(KEY_ESCAPE)
	await _click(_app._top_modal(), &"UI_MENU")
	_check(is_instance_valid(_app._top_modal()) and _app._top_modal().mode == &"confirm_menu", "menu confirmation")
	await _click(_app._top_modal(), &"UI_CONFIRM")
	_check(_app.current_screen_id() == "menu", "return to menu")
	await _click(_app._router.current, &"UI_CONTINUE")
	_check(_app.current_screen_id() == "battle", "mouse continue")
	await _key(KEY_ESCAPE)
	await _click(_app._top_modal(), &"UI_EXIT")
	_check(is_instance_valid(_app._top_modal()) and _app._top_modal().mode == &"confirm_exit", "desktop exit confirmation")
	await _finish()
