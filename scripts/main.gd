extends Control
## Application composition root. Session rules never depend on this UI.
signal battle_outcome_recorded(won: bool)
const Router = preload("res://scripts/app/screen_router.gd")
const Screen = preload("res://scripts/ui/screen.gd")
const Overlay = preload("res://scripts/ui/overlay.gd")
const Session = preload("res://scripts/session/game_session.gd")
const BattleScreen = preload("res://scripts/ui/battle_screen.gd")
const Store = preload("res://scripts/persistence/json_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
const AudioSettings = preload("res://scripts/audio/audio_settings.gd")
const Layout = preload("res://scripts/ui/ui_layout.gd")
const ProductUI = preload("res://scripts/ui/components/phase6_ui.gd")
const LegionCatalog = preload("res://scripts/legion/legion_catalog.gd")
const LegionRuntime = preload("res://scripts/legion/battle_runtime.gd")
const OVERLAY_PATH: String = "res://scenes/ui/overlay.tscn"
const UI_FONT_PATH: String = "res://assets/ui/fonts/fusion-pixel-10px-proportional-ko.ttf"
var _progress: Store
var _settings_store: Store
var _settings: Dictionary
var _audio := AudioSettings.new()
var _router: Router
var _session: Session
var _legion_catalog: LegionCatalog
var _modals: Array[Overlay] = []
var _focus_stack: Array[Dictionary] = []
var _initial_notice: StringName = &""
var _temporary_session: bool = false
var _handling: bool = false
var _initialized: bool = false
var _scene_overrides: Dictionary = {}
@onready var _screen_host: Control = $ScreenHost
@onready var _overlay_host: Control = $OverlayHost

## Optional dependency injection before attachment; production uses user:// defaults.
func configure(progress: Store, settings: Store, scenes: Dictionary = {}) -> void:
	assert(not is_inside_tree())
	_progress = progress
	_settings_store = settings
	_scene_overrides = scenes.duplicate()

func _ready() -> void:
	get_window().focus_exited.connect(_clear_held_pause)
	TranslationServer.set_locale("ko")
	var font_ready: bool = _configure_ui_font()
	if _progress == null:
		_progress = Store.new("user://progress_v1.json", Schemas.progress)
	if _settings_store == null:
		_settings_store = Store.new("user://settings_v1.json", Schemas.settings)
	_router = Router.new(_screen_host, _scene_overrides if not _scene_overrides.is_empty() else Router.SCENES)
	var stored: Dictionary = _settings_store.read()
	_settings = stored.data if stored.status == Store.OK_STATUS else Schemas.default_settings()
	if stored.status != Store.OK_STATUS and stored.status != Store.MISSING:
		_initial_notice = &"UI_SETTINGS_FAILED"
		push_warning("Settings load: " + String(stored.status))
	if OS.has_feature("web") and not OS.is_userfs_persistent():
		_initial_notice = &"UI_WEB_STORAGE"
	if not font_ready or not _audio.apply(_settings) or not _open_initial_title():
		var box: VBoxContainer = Layout.column(_screen_host)
		Layout.label(box, &"UI_INIT_FAILED")
		return
	_initialized = true
	print("ARKANOID_SETUP_READY")

func _configure_ui_font() -> bool:
	var bundled: FontFile = null
	if ResourceLoader.exists(UI_FONT_PATH, "FontFile"):
		bundled = ResourceLoader.load(UI_FONT_PATH, "FontFile") as FontFile
	if bundled == null or theme == null:
		push_error("Korean UI font or theme unavailable")
		return false
	for character in "시작메인메뉴새게임이어하기설정종료전장스킬트리일시정지음소거확인취소":
		if not bundled.has_char(character.unicode_at(0)):
			push_error("Required Korean UI glyph missing: U+%04X" % character.unicode_at(0))
			return false
	var ui_font := bundled.duplicate() as FontFile
	ui_font.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	ui_font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	ui_font.oversampling = 1.0
	theme = theme.duplicate() as Theme
	theme.default_font = ui_font
	ProductUI.apply(self)
	print("ARKANOID_UI_FONT_READY ko")
	return true

func _open_initial_title() -> bool:
	var candidate: Screen = _prepare("title", {"notice": _initial_notice})
	if candidate == null:
		return false
	_router.commit()
	return true

func _prepare(target: String, data: Dictionary = {}) -> Screen:
	var candidate: Screen = _router.prepare(target, data)
	if candidate != null:
		candidate.intent.connect(_on_screen_intent.bind(candidate))
	return candidate

func current_screen_id() -> String:
	return _router.current_id() if _router != null else ""

func session_snapshot() -> Dictionary:
	return _session.snapshot() if _session != null else {}

func _menu_data() -> Dictionary:
	var saved: Dictionary = _progress.read()
	var notice: StringName = _initial_notice
	if saved.status != Store.OK_STATUS and saved.status != Store.MISSING:
		notice = &"UI_INVALID_SAVE"
		push_warning("Progress load: " + String(saved.status))
	return {"can_continue": saved.status == Store.OK_STATUS, "notice": notice}

func _go_menu() -> bool:
	if _prepare("menu", _menu_data()) == null:
		_notice(&"UI_SCREEN_FAILED")
		return false
	_clear_modals()
	_release_battle()
	_session = null
	_temporary_session = false
	_router.commit()
	return true

func _on_screen_intent(action: StringName, source: Screen) -> void:
	if not _initialized or _handling or _router.busy or not _modals.is_empty() or source != _router.current:
		return
	_handling = true
	match action:
		&"start":
			if current_screen_id() == "title":
				_go_menu()
		&"new_game":
			if current_screen_id() == "menu":
				_request_new()
		&"continue":
			if current_screen_id() == "menu":
				_continue_game()
		&"settings":
			if current_screen_id() == "menu":
				_push_modal(&"settings")
		&"exit":
			if current_screen_id() == "menu" and not OS.has_feature("web"):
				_push_modal(&"confirm_exit")
		&"pause":
			if current_screen_id() in Session.RESUME_IDS:
				_push_modal(&"pause")
		&"skill_tree":
			if current_screen_id() == Session.BATTLE and _session != null:
				_transition_session_screen(Session.SKILL_TREE)
		&"battle":
			if current_screen_id() == Session.SKILL_TREE and _session != null:
				_transition_session_screen(Session.BATTLE)
		&"menu":
			if current_screen_id() == "result":
				_go_menu()
		&"legion_next":
			if current_screen_id() == Session.BATTLE:
				_handling = false
				request_battle_start()
	_handling = false

func _request_new() -> void:
	var saved: Dictionary = _progress.read()
	match saved.status:
		Store.OK_STATUS:
			_push_modal(&"confirm_new")
		Store.MISSING:
			_new_game(false)
		Store.INVALID, Store.UNSUPPORTED:
			_new_game(false)
		_:
			_notice(&"UI_SAVE_FAILED")

func _new_game(overwrite: bool) -> bool:
	var saved: Dictionary = _progress.read()
	if saved.status == Store.OK_STATUS and not overwrite:
		return false
	if saved.status == Store.IO_ERROR or (overwrite and saved.status != Store.OK_STATUS):
		_notice(&"UI_SAVE_FAILED")
		return false
	var temporary: bool = saved.status in [Store.INVALID, Store.UNSUPPORTED]
	var candidate := Session.new(Crypto.new().generate_random_bytes(16).hex_encode())
	if Schemas.progress(candidate.snapshot()) != Store.OK_STATUS:
		_notice(&"UI_SAVE_FAILED")
		return false
	candidate.battle = _make_battle(candidate, 1)
	if candidate.battle == null:
		_notice(&"UI_SCREEN_FAILED")
		return false
	var data: Dictionary = {"session_id": candidate.session_id(), "ui_model": candidate.ui_model(), "battlefield_id": candidate.battlefield_id, "legion_runtime": candidate.battle, "notice": &"UI_TEMP_SESSION" if temporary else &""}
	if _prepare(Session.BATTLE, data) == null:
		_notice(&"UI_SCREEN_FAILED")
		return false
	# Hidden candidate and all connections are ready before the durable commit.
	if not temporary and _progress.write(candidate.snapshot()) != Store.OK_STATUS:
		_router.abort()
		_notice(&"UI_SAVE_FAILED")
		return false
	_clear_modals()
	_session = candidate
	_temporary_session = temporary
	_router.commit()
	_activate_session_screen(Session.BATTLE)
	return true

func _continue_game() -> bool:
	var saved: Dictionary = _progress.read()
	if saved.status != Store.OK_STATUS:
		_router.current.update_menu(false, &"UI_INVALID_SAVE")
		return false
	var data: Dictionary = saved.data
	var candidate := Session.new(data.session_id, data.resume_point_id, data.growth)
	candidate.battle = _make_battle(candidate, 1)
	if candidate.battle == null:
		_notice(&"UI_SCREEN_FAILED")
		return false
	if _prepare(candidate.resume_point(), {"session_id": candidate.session_id(), "ui_model": candidate.ui_model(), "battlefield_id": candidate.battlefield_id, "legion_runtime": candidate.battle}) == null:
		_notice(&"UI_SCREEN_FAILED")
		return false
	_session = candidate
	_temporary_session = false
	_router.commit()
	_activate_session_screen(candidate.resume_point())
	return true

## Future gameplay controller commands. No test buttons or game rules in release UI.
func request_session_screen(target: String) -> bool:
	if not _can_command_session() or not (target in Session.RESUME_IDS):
		return false
	return _transition_session_screen(target)

# Called only from the public guarded command or the guarded screen intent.
func _transition_session_screen(target: String) -> bool:
	var data: Dictionary = {"session_id": _session.session_id(), "ui_model": _session.ui_model(), "battlefield_id": _session.battlefield_id, "legion_runtime": _session.battle, "notice": &"UI_TEMP_SESSION" if _temporary_session else &""}
	if _prepare(target, data) == null:
		_notice(&"UI_SCREEN_FAILED")
		return false
	_router.current.clear_local()
	_session.move_to(target)
	_router.commit()
	_activate_session_screen(target)
	return true

## Runtime-only world selection, without a product selection UI or save changes.
func request_battlefield(value: Variant) -> bool:
	if not _can_command_session() or current_screen_id() != Session.BATTLE:
		return false
	var battle := _router.current as BattleScreen
	if battle == null or not battle.apply_battlefield(value):
		return false
	_session.battlefield_id = battle._battlefield.definition.id
	battle.set_legion_runtime(_session.battle if _session.battle != null and _session.battle.field.id == _session.battlefield_id else null)
	return true

## Restart the same stage on defeat; advance only on a recorded win.
func request_battle_start() -> bool:
	if not _can_command_session() or current_screen_id() != Session.BATTLE or _session.ui_model().snapshot().battle_active:
		return false
	var previous := _session.battle
	var next_id := _session.stage_id
	if previous != null and previous.ended and previous.won:
		if next_id == 16:
			return request_final_result(true)
		next_id += 1
	var candidate := _make_battle(_session, next_id)
	var battle := _router.current as BattleScreen
	if candidate == null or battle == null or not battle.apply_battlefield(candidate.field.id):
		_notice(&"UI_SCREEN_FAILED")
		return false
	_release_battle()
	_session.stage_id = next_id
	_session.battlefield_id = candidate.field.id
	_session.battle = candidate
	battle.set_legion_runtime(candidate)
	candidate.start()
	return true

func record_battle_outcome(won: bool) -> bool:
	# Individual battle outcomes are notifications, never final session outcomes.
	if not _can_command_session() or current_screen_id() != Session.BATTLE:
		return false
	if _session.battle != null:
		if not _session.battle.ended:
			_session.battle._finish(won)
		_session.battle.reported = true
	elif _session.ui_model().snapshot().battle_active:
		_session.ui_model().end_battle()
	battle_outcome_recorded.emit(won)
	return true

func request_final_result(success: bool) -> bool:
	if not _can_command_session():
		return false
	if _prepare("result", {"session_id": _session.session_id(), "success": success}) == null:
		_notice(&"UI_SCREEN_FAILED")
		return false
	_router.current.clear_local()
	_session.finish(Session.Outcome.SUCCESS if success else Session.Outcome.FAILURE)
	_release_battle()
	_router.commit()
	_session.ui_model().activate("result")
	return true

func save_checkpoint() -> String:
	if not _can_command_session() or _temporary_session:
		return Store.INVALID
	return _progress.write(_session.snapshot())

func _can_command_session() -> bool:
	return _initialized and not _handling and not _router.busy and _modals.is_empty() and _session != null and current_screen_id() in Session.RESUME_IDS

func _top_modal() -> Overlay:
	return _modals.back() if not _modals.is_empty() else null

func _collect_focus(root: Node, states: Dictionary) -> void:
	var control: Control = root as Control
	if control != null and control.focus_mode != Control.FOCUS_NONE:
		states[control] = control.focus_mode
		control.focus_mode = Control.FOCUS_NONE
	for child in root.get_children():
		_collect_focus(child, states)

func _push_modal(kind: StringName) -> void:
	if _modals.size() >= 2 or _router.busy:
		return
	var previous: Control = _top_modal() if not _modals.is_empty() else _router.current
	if not is_instance_valid(previous):
		return
	var scene: PackedScene = null
	if ResourceLoader.exists(OVERLAY_PATH, "PackedScene"):
		scene = ResourceLoader.load(OVERLAY_PATH, "PackedScene") as PackedScene
	var node: Node = scene.instantiate() if scene != null and scene.can_instantiate() else null
	if not node is Overlay:
		if node != null:
			node.free()
		push_warning("Overlay could not be prepared: " + String(kind))
		_notice(&"UI_SCREEN_FAILED")
		return
	var modal: Overlay = node as Overlay
	if previous is Screen:
		previous.clear_local()
		if _session != null:
			_session.ui_model().set_interactive(false)
	var owner: Control = get_viewport().gui_get_focus_owner()
	var states: Dictionary = {}
	_collect_focus(previous, states)
	_focus_stack.append({"owner": owner, "modes": states, "previous": previous, "process": previous.process_mode})
	previous.process_mode = Node.PROCESS_MODE_DISABLED
	if previous is Overlay:
		previous.hide()
	modal.configure(kind, _settings)
	modal.intent.connect(_on_modal_intent.bind(modal))
	_modals.append(modal)
	_overlay_host.add_child(modal)
	modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	modal.focus_default()

func _pop_modal() -> void:
	if _modals.is_empty():
		return
	var modal: Overlay = _modals.pop_back()
	modal.hide()
	_overlay_host.remove_child(modal)
	modal.queue_free()
	var saved: Dictionary = _focus_stack.pop_back()
	var previous: Variant = saved.previous
	for control in saved.modes:
		if is_instance_valid(control):
			control.focus_mode = saved.modes[control]
	if is_instance_valid(previous):
		previous.process_mode = saved.process
		previous.show()
	if _modals.is_empty() and _session != null:
		_session.ui_model().set_interactive(true)
	var owner: Variant = saved.owner
	if is_instance_valid(owner) and owner.is_visible_in_tree() and owner.focus_mode != Control.FOCUS_NONE:
		owner.grab_focus()
	elif is_instance_valid(previous):
		if previous is Screen:
			previous.focus_default()
		elif previous is Overlay:
			previous.focus_default()

func _clear_modals() -> void:
	while not _modals.is_empty():
		_pop_modal()

func _on_modal_intent(action: StringName, source: Overlay) -> void:
	if _handling or _router.busy or source != _top_modal():
		return
	_handling = true
	match action:
		&"close":
			_pop_modal()
		&"settings", &"confirm_menu", &"confirm_exit":
			if source.mode == &"pause":
				_push_modal(action)
		&"apply":
			if source.mode == &"settings":
				_apply_settings(source.settings_snapshot())
		&"confirm":
			match source.mode:
				&"confirm_new":
					_new_game(true)
				&"confirm_menu":
					_go_menu()
				&"confirm_exit":
					if not OS.has_feature("web"):
						get_tree().quit()
	_handling = false

func _apply_settings(candidate: Dictionary) -> void:
	if not _audio.can_apply(candidate):
		_notice(&"UI_SETTINGS_FAILED")
		return
	if _settings_store.write(candidate, true) != Store.OK_STATUS:
		_notice(&"UI_SAVE_FAILED")
		return
	if not _audio.apply(candidate):
		_notice(&"UI_SETTINGS_FAILED")
		return
	_settings = candidate.duplicate(true)
	_pop_modal()
	if _initial_notice == &"UI_SETTINGS_FAILED":
		_initial_notice = &""
		if current_screen_id() == "menu":
			var menu: Dictionary = _menu_data()
			_router.current.update_menu(menu.can_continue, menu.notice)

func _notice(key: StringName) -> void:
	var modal: Overlay = _top_modal()
	if modal != null:
		modal.show_notice(key)
	elif is_instance_valid(_router.current):
		_router.current.show_notice(key)

func _input(event: InputEvent) -> void:
	if not _initialized or not event.is_action_pressed(&"pause", true):
		return
	get_viewport().set_input_as_handled()
	if event.is_echo() or _handling or _router.busy:
		return
	_handling = true
	if not _modals.is_empty():
		_pop_modal()
	elif current_screen_id() in Session.RESUME_IDS:
		if not _router.current.cancel_local():
			_push_modal(&"pause")
	_handling = false

func _clear_held_pause() -> void:
	Input.action_release(&"pause")

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		_clear_held_pause()

func _make_battle(owner: Session, stage_id: int) -> LegionRuntime:
	if _legion_catalog == null:
		var source := LegionCatalog.new()
		if not source.load_data():
			push_error("Legion catalog: " + source.error)
			return null
		_legion_catalog = source
	var stage := _legion_catalog.stage(stage_id)
	if stage.is_empty():
		return null
	var definition := BattlefieldDefinition.load_definition(stage.season)
	var runtime := LegionRuntime.new()
	if not runtime.configure(_legion_catalog, definition, stage_id, owner.ui_model(), hash(owner.session_id()) + stage_id):
		return null
	return runtime

func _activate_session_screen(target: String) -> void:
	if target == Session.BATTLE and _session.battle != null and not _session.battle.started:
		_session.battle.start()
	_session.ui_model().activate(target)

func _release_battle() -> void:
	if _session != null and _session.battle != null:
		_session.ui_model().set_world_adapter(Callable())

func _exit_tree() -> void:
	_release_battle()

func _physics_process(_delta: float) -> void:
	if _session == null or not _modals.is_empty() or current_screen_id() != Session.BATTLE:
		return
	var runtime := _session.battle
	if runtime == null or runtime.field.id != _session.battlefield_id:
		return
	if not runtime.ended:
		runtime.step()
	if runtime.ended and not runtime.reported:
		runtime.reported = true
		record_battle_outcome(runtime.won)
		if runtime.won and _session.stage_id == 16:
			request_final_result(true)
