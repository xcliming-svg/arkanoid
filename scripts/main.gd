extends Control
## Application composition root. Session rules never depend on this UI.
signal battle_outcome_recorded(won: bool)
const Router = preload("res://scripts/app/screen_router.gd")
const Screen = preload("res://scripts/ui/screen.gd")
const Overlay = preload("res://scripts/ui/overlay.gd")
const Session = preload("res://scripts/session/game_session.gd")
const Combat = preload("res://scripts/world/combat_world.gd")
const CampaignV3 = preload("res://scripts/world/campaign_v3_data.gd")
const CompactArena = preload("res://scripts/world/compact_arena.gd")
var _compact_campaign := false
const BattleScreen = preload("res://scripts/ui/battle_screen.gd")
const Store = preload("res://scripts/persistence/json_store.gd")
const Schemas = preload("res://scripts/persistence/schemas.gd")
const AudioSettings = preload("res://scripts/audio/audio_settings.gd")
const Layout = preload("res://scripts/ui/ui_layout.gd")
const ProductUI = preload("res://scripts/ui/components/phase6_ui.gd")
const OVERLAY_PATH: String = "res://scenes/ui/overlay.tscn"
const UI_FONT_PATH: String = "res://assets/ui/fonts/fusion-pixel-10px-proportional-ko.ttf"
var _progress: Store
var _settings_store: Store
var _settings: Dictionary
var _audio := AudioSettings.new()
var _router: Router
var _session: Session
var _combat: Combat
var _campaign_v3_database: RefCounted
var _campaign_stage_combat: Dictionary = {}
var _campaign_v3_hash := ""
var _battle_stage := 1
# Runtime campaign boundary. Zero means the tree is only a mid-battle visit.
var _next_stage := 0
var _retry_stage := false
var _last_stage_report: Dictionary = {}
var _combat_accumulator := 0.0
var _combat_failed := false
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
	if not _select_candidate():
		var failure: VBoxContainer = Layout.column(_screen_host)
		Layout.label(failure, &"UI_INIT_FAILED")
		return
	var prefix: String = "user://" if _campaign_v3_hash.is_empty() else "user://v3_candidate_"+_campaign_v3_hash+"_"
	if _progress == null:
		_progress = Store.new(prefix+"progress_v1.json", Schemas.progress)
	if _settings_store == null:
		_settings_store = Store.new(prefix+"settings_v1.json", Schemas.settings)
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

## The active campaign is selected by JSON. A candidate still uses its own
## save/settings namespace and the same strict runtime data loader.
func _select_candidate() -> bool:
	var path := ""
	var schema_path := CampaignV3.SCHEMA_SOURCE
	var legacy := false
	if OS.has_feature("campaign_v3_candidate"):
		path = CampaignV3.GAMEPLAY_PACKED
		schema_path = CampaignV3.SCHEMA_PACKED
	for arg in OS.get_cmdline_user_args():
		if arg == "--campaign-v2":
			if legacy or not path.is_empty():
				push_error("Conflicting campaign selection")
				return false
			legacy = true
		elif arg.begins_with("--campaign-v3-data="):
			if legacy or not path.is_empty():
				push_error("Conflicting campaign selection")
				return false
			path = arg.trim_prefix("--campaign-v3-data=")
			if path.is_empty():
				push_error("Empty V3 candidate source")
				return false
	if legacy:
		return true
	if path.is_empty():
		var selection: Variant = JSON.parse_string(FileAccess.get_file_as_string(CampaignV3.ACTIVE_CAMPAIGN))
		if not selection is Dictionary:
			push_error("Missing or invalid active campaign JSON")
			return false
		var version: Variant = selection.get("version")
		if version == 2:
			return true
		if version != 3:
			push_error("Unsupported active campaign version")
			return false
		if OS.has_feature("editor"):
			path = CampaignV3.GAMEPLAY_SOURCE
		else:
			path = CampaignV3.GAMEPLAY_PACKED
			schema_path = CampaignV3.SCHEMA_PACKED
	var r := CampaignV3.load_file(path, schema_path, true)
	if not r.error.is_empty():
		push_error("V3 candidate rejected: " + r.error)
		return false
	_campaign_v3_database = r.database
	_campaign_stage_combat = {}
	# Only the active source/packed counterpart receives production overlays.
	if path in [CampaignV3.GAMEPLAY_SOURCE,CampaignV3.GAMEPLAY_PACKED]:
		var active: Variant = JSON.parse_string(FileAccess.get_file_as_string(CampaignV3.ACTIVE_CAMPAIGN))
		if not active is Dictionary:
			push_error("Invalid active campaign selector")
			return false
		var combat_rules := CampaignV3.load_stage_combat(active,_campaign_v3_database)
		if not combat_rules.error.is_empty():
			push_error(combat_rules.error)
			return false
		_campaign_stage_combat = combat_rules.stages
		if not CompactArena.prepare(String(_campaign_v3_database.root().meta.content_revision)):
			push_error("Compact campaign encounters missing or stale")
			return false
		_compact_campaign = true
	_campaign_v3_hash = _campaign_v3_database.source_hash + ("_compact1" if _compact_campaign else "")
	print("ARKANOID_V3_CANDIDATE_READY ", _campaign_v3_hash)
	return true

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
	if _session != null and _next_stage > 0 and not _write_campaign_checkpoint(_next_stage,Session.SKILL_TREE):
		_router.abort()
		_notice(&"UI_SAVE_FAILED")
		return false
	_clear_modals()
	_stop_combat()
	_session = null
	_next_stage = 0
	_retry_stage = false
	_last_stage_report.clear()
	_temporary_session = false
	_router.commit()
	return true

func _on_screen_intent(action: StringName, source: Screen) -> void:
	if not _initialized or _handling or _router.busy or not _modals.is_empty() or source != _router.current:
		return
	# A failed battle must not block New Game or Continue back at the menu.
	if current_screen_id() == Session.BATTLE and action != &"pause" and (_combat_failed or (_combat != null and _combat.commands_locked())):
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
			if _session != null and (current_screen_id() == Session.BATTLE or (current_screen_id() == "result" and _next_stage > 0)):
				_transition_session_screen(Session.SKILL_TREE)
		&"battle":
			if current_screen_id() == Session.SKILL_TREE and _session != null:
				_transition_session_screen(Session.BATTLE)
		&"menu":
			if current_screen_id() == "result":
				_go_menu()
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

func _campaign_ready() -> bool:
	if _campaign_v3_database!=null:
		for stage in range(1,17):
			if _campaign_v3_database.stage(stage).is_empty():
				_notice(&"UI_SCREEN_FAILED")
				return false
		return true
	if not Combat.Profile.Data.ensure():
		_notice(&"UI_SCREEN_FAILED")
		return false
	for stage in range(1,17):
		if Combat.Profile.get_stage(stage).is_empty():
			_notice(&"UI_SCREEN_FAILED")
			return false
	return true

func _new_game(overwrite: bool) -> bool:
	if not _campaign_ready():
		return false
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
	var data: Dictionary = {"session_id": candidate.session_id(), "ui_model": candidate.ui_model(), "battlefield_id": candidate.battlefield_id, "compact_field": _compact_campaign, "notice": &"UI_TEMP_SESSION" if temporary else &""}
	if _prepare(Session.BATTLE, data) == null:
		_notice(&"UI_SCREEN_FAILED")
		return false
	# Hidden candidate and all connections are ready before the durable commit.
	if not temporary and _progress.write(candidate.snapshot()) != Store.OK_STATUS:
		_router.abort()
		_notice(&"UI_SAVE_FAILED")
		return false
	_clear_modals()
	_stop_combat()
	_battle_stage = 1
	_next_stage = 0
	_retry_stage = false
	_last_stage_report.clear()
	_session = candidate
	_combat_failed = false
	_temporary_session = temporary
	_router.commit()
	_session.ui_model().activate(Session.BATTLE)
	_ensure_combat()
	return true

func _continue_game() -> bool:
	if not _campaign_ready():
		return false
	var saved: Dictionary = _progress.read()
	if saved.status != Store.OK_STATUS:
		_router.current.update_menu(false, &"UI_INVALID_SAVE")
		return false
	var data: Dictionary = saved.data
	var candidate := Session.new(data.session_id, data.resume_point_id, data.growth)
	var stage := 1
	var pending := 0
	var retry := false
	if data.growth.has("campaign_version"):
		if not candidate.ui_model().restore_campaign_growth(data.growth):
			_notice(&"UI_INVALID_SAVE")
			return false
		stage = int(data.growth.campaign_stage)
		if candidate.resume_point() == Session.SKILL_TREE:
			pending = stage
			retry = data.growth.get("campaign_retry",0) == 1
			if not retry:
				stage -= 1
		candidate.battlefield_id = Combat.SEASONS[floori(float(stage-1)/4.0)]
	var screen := _prepare(candidate.resume_point(), {"session_id": candidate.session_id(), "ui_model": candidate.ui_model(), "battlefield_id": candidate.battlefield_id, "compact_field": _compact_campaign})
	if screen == null:
		_notice(&"UI_SCREEN_FAILED")
		return false
	if pending > 0:
		_set_next_stage_label(screen,pending,retry)
	_stop_combat()
	_battle_stage = stage
	_next_stage = pending
	_retry_stage = retry
	_last_stage_report.clear()
	_session = candidate
	_combat_failed = false
	_temporary_session = false
	_router.commit()
	_session.ui_model().activate(candidate.resume_point())
	_ensure_combat()
	return true

## Future gameplay controller commands. No test buttons or game rules in release UI.
func request_session_screen(target: String) -> bool:
	if not _can_command_session() or not (target in Session.RESUME_IDS):
		return false
	return _transition_session_screen(target)

# Called only from the public guarded command or the guarded screen intent.
func _transition_session_screen(target: String) -> bool:
	var advancing := target == Session.BATTLE and _next_stage > 0
	var field: StringName = _session.battlefield_id
	if advancing:
		field = Combat.SEASONS[floori(float(_next_stage-1)/4.0)]
	var data: Dictionary = {"session_id": _session.session_id(), "ui_model": _session.ui_model(), "battlefield_id": field, "compact_field": _compact_campaign, "notice": &"UI_TEMP_SESSION" if _temporary_session else &""}
	var candidate := _prepare(target, data)
	if candidate == null:
		_notice(&"UI_SCREEN_FAILED")
		return false
	# Prepare both the next camera and world before changing the current session.
	var next_world: Combat = null
	if advancing:
		next_world = Combat.new()
		if not candidate is BattleScreen or not _start_world(next_world,_next_stage,_session.layout_seed()):
			_router.abort()
			_notice(&"UI_SCREEN_FAILED")
			return false
	if _next_stage > 0:
		if not _write_campaign_checkpoint(_next_stage,target):
			if next_world != null:
				next_world.clear()
			_router.abort()
			_notice(&"UI_SAVE_FAILED")
			return false
		if target == Session.SKILL_TREE:
			_set_next_stage_label(candidate,_next_stage,_retry_stage)
	_router.current.clear_local()
	_session.move_to(target)
	_router.commit()
	var model := _session.ui_model()
	if advancing:
		_battle_stage = _next_stage
		_next_stage = 0
		_retry_stage = false
		_session.battlefield_id = field
		_combat = next_world
		_combat_accumulator = 0.0
		model.activate(target)
		model.start_battle()
		model.set_world_adapter(_accept_world_request)
		model.set_combat_status(0,_combat.seconds_left(),false)
	else:
		model.activate(target)
	_ensure_combat()
	return true

## Runtime-only world selection, without a product selection UI or save changes.
func request_battlefield(value: Variant) -> bool:
	if not _can_command_session() or current_screen_id() != Session.BATTLE:
		return false
	var battle := _router.current as BattleScreen
	if battle == null or not battle.apply_battlefield(value):
		return false
	_session.battlefield_id = battle._battlefield.definition.id
	return true

## Explicit stage command for existing tooling. Normal play advances from the tree.
func request_battle_start() -> bool:
	return request_stage_start(_battle_stage)

func request_stage_start(stage: int) -> bool:
	if not _can_command_session() or current_screen_id() != Session.BATTLE or _session.ui_model().snapshot().battle_active or _next_stage != 0 or stage < 1 or stage > 16:
		return false
	var season: StringName = Combat.SEASONS[floori(float(stage-1)/4.0)]
	if not request_battlefield(season):
		return false
	_battle_stage = stage
	_session.ui_model().start_battle()
	return _ensure_combat()

func record_battle_outcome(won: bool) -> bool:
	# Individual battle outcomes are notifications, never final session outcomes.
	if not _can_command_session() or current_screen_id() != Session.BATTLE:
		return false
	_stop_combat()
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
	_stop_combat()
	_session.finish(Session.Outcome.SUCCESS if success else Session.Outcome.FAILURE)
	_router.commit()
	_session.ui_model().activate("result")
	return true

func _show_stage_result(won: bool, kills: int) -> void:
	var final_win := won and _battle_stage == 16
	_retry_stage = not won
	_next_stage = 0 if final_win else (_battle_stage + 1 if won else _battle_stage)
	var data := {"session_id":_session.session_id(), "success":won, "stage":_battle_stage,
		"next_stage":_next_stage, "kills":kills}
	var result := _prepare("result", data)
	if result == null:
		_notice(&"UI_SCREEN_FAILED")
		return
	_router.current.clear_local()
	if final_win:
		_session.finish(Session.Outcome.SUCCESS)
	_router.commit()
	_session.ui_model().activate("result")
	# Show the outcome even if saving fails. Both exits retry the checkpoint.
	if _next_stage > 0 and not _write_campaign_checkpoint(_next_stage, Session.SKILL_TREE):
		result.show_notice(&"UI_RESULT_SAVE_FAILED")
	elif _temporary_session:
		result.show_notice(&"UI_TEMP_SESSION")

func _set_next_stage_label(screen: Screen, stage: int, retry: bool) -> void:
	var done := screen._first_focus as Button
	if done != null:
		done.text = ("ST %02d 재도전" if retry else "ST %02d 시작") % stage
		done.tooltip_text = ("ST %02d 재도전 · 스킬과 슬롯을 정비하세요" % stage) if retry else ("ST %02d 보스 처치 · 스킬 노드 정비 후 다음 전투" % (stage-1))

func _write_campaign_checkpoint(stage: int, point: String) -> bool:
	if _temporary_session:
		return true
	var data := _session.campaign_checkpoint(stage,point)
	if not data.is_empty() and _retry_stage and point == Session.SKILL_TREE:
		data.growth["campaign_retry"] = 1
	if data.is_empty() or _progress.write(data) != Store.OK_STATUS:
		return false
	_session.accept_checkpoint(data)
	return true

func save_checkpoint() -> String:
	if not _can_command_session() or _temporary_session:
		return Store.INVALID
	if _next_stage > 0:
		return Store.OK_STATUS if _write_campaign_checkpoint(_next_stage,Session.SKILL_TREE) else Store.IO_ERROR
	if _session.snapshot().growth.has("campaign_version"):
		return Store.OK_STATUS if _write_campaign_checkpoint(_battle_stage,Session.BATTLE) else Store.IO_ERROR
	return _progress.write(_session.snapshot())

func _can_command_session() -> bool:
	return _initialized and not _handling and not _router.busy and _modals.is_empty() and _session != null and current_screen_id() in Session.RESUME_IDS and not _combat_failed and (_combat == null or not _combat.commands_locked())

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

func _start_world(world: Combat, stage: int, seed: int) -> bool:
	if _campaign_v3_database != null:
		if not world.start_v3(stage, seed, _wall_damage, _campaign_v3_database, _campaign_stage_combat.get(stage,{}), _compact_campaign):
			return false
		world.player.gameplay_collision_enabled = true
		return true
	return world.start(stage, seed, _wall_damage)

func _ensure_combat() -> bool:
	if _session == null or current_screen_id() != Session.BATTLE:
		return false
	var battle := _router.current as BattleScreen
	if battle == null:
		return false
	var model := _session.ui_model()
	if not bool(model.snapshot().battle_active):
		return false
	if _combat == null:
		var candidate := Combat.new()
		if not _start_world(candidate,_battle_stage,_session.layout_seed()):
			push_error("Combat stage failed to start")
			return false
		_combat = candidate
		_combat.enable_fx()
		_combat_accumulator = 0.0
		model.set_world_adapter(_accept_world_request)
		model.set_combat_status(0,_combat.seconds_left(),false)
	battle.bind_combat(_combat)
	return true

func _stop_combat() -> void:
	if _combat == null:
		return
	if _session != null:
		_session.ui_model().set_world_adapter(Callable())
	_combat.clear()
	_combat = null
	_combat_accumulator = 0.0
	if _router != null and is_instance_valid(_router.current):
		var battle := _router.current as BattleScreen
		if is_instance_valid(battle):
			battle.bind_combat(null)

func _accept_world_request(request: Dictionary) -> bool:
	return _combat != null and _session != null and current_screen_id() == Session.BATTLE and _modals.is_empty() and _combat.matches_field(_session.battlefield_id) and _combat.player.accept(request)

func _wall_damage(amount: float) -> bool:
	if _session == null:
		return false
	var model := _session.ui_model()
	var result := model.apply_castle_damage(amount)
	if _combat != null and result.ok:
		_combat.sim.fx_wall_result = {"hp_loss":result.get("hp_loss",0.0),"absorbed":result.get("absorbed",0.0),"actual_heal":result.get("actual_heal",0.0)}
	return bool(result.ok) and float(model.snapshot().hp) > 0.0

func _physics_process(delta: float) -> void:
	if _session == null:
		return
	var model := _session.ui_model()
	var state := model.snapshot()
	if not bool(state.battle_active):
		_stop_combat()
		return
	if not _modals.is_empty() or current_screen_id() != Session.BATTLE or not bool(state.interactive):
		return
	if _combat == null:
		return
	# Runtime-only camera preview is preserved. Do not advance a world hidden
	# behind an incompatible preview field or reset a battle on a view switch.
	if not _combat.matches_field(_session.battlefield_id):
		return
	_combat_accumulator += delta
	while _combat_accumulator + 0.000001 >= 1.0/60.0:
		_combat_accumulator -= 1.0/60.0
		var status := _combat.advance_battle(model)
		var seconds := _combat.seconds_left()
		var kills: int = _combat.sim.metrics.kills
		if status == "error":
			_combat_failed = true
			push_error("Combat simulation failed: "+_combat.fault)
			_notice(&"UI_SCREEN_FAILED")
			model.set_combat_status(kills,seconds,true)
			_stop_combat()
			return
		if status in ["settled","defeat"]:
			var won := status == "settled"
			_last_stage_report = _combat.sim.balance_report()
			_last_stage_report["drops"] = _combat.drops.accounting()
			_last_stage_report["settlement_ticks"] = _combat.settlement_ticks
			model.set_combat_status(kills,seconds,true)
			_stop_combat()
			# Only a real world outcome drives campaign progression. The legacy
			# notification command remains independent of final session outcomes.
			_show_stage_result(won, kills)
			battle_outcome_recorded.emit(won)
			return
		var current := model.snapshot()
		if int(current.seconds) != seconds or int(current.kills) != kills:
			model.set_combat_status(kills,seconds,false)

func _exit_tree() -> void:
	_stop_combat()
