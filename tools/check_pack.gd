extends SceneTree
## Run inside a minimal isolated project with the pack as the sole user argument.
func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1 or not ProjectSettings.load_resource_pack(args[0], true):
		print("PACK_MOUNT_FAILED")
		quit(1)
		return
	var forbidden: Array[String] = [
		"res://tests", "res://tests/foundation_runner.gd", "res://tests/fault_store.gd",
		"res://tests/foundation_runner.gdc", "res://tests/fault_store.gdc",
		"res://tests/native_ui_runner.gd", "res://tests/native_ui_runner.gdc",
		"res://tests/foundation_runner.gd.remap", "res://tests/fault_store.gd.remap",
		"res://tests/native_ui_runner.gd.remap",
		"res://tests/ui", "res://tests/ui/ui_gallery.tscn", "res://tests/ui/ui_gallery.tscn.remap",
		"res://tests/ui/phase6_model_runner.gd", "res://tests/ui/phase6_native_runner.gd",
		"res://tests/ui/phase6_fixture.gd", "res://tests/battlefield_runner.gd", "res://tests/battlefield_runner.gd.remap",
		"res://tests/ui/battlefield_probe.tscn", "res://tests/ui/battlefield_probe.tscn.remap",
		"res://tests/ui/battlefield_probe.gd", "res://tests/ui/battlefield_probe_drawing.gd",
		"res://scripts/ui/components/phase6_battle_backdrop.gd", "res://scripts/ui/components/phase6_battle_backdrop.gd.remap",
		"res://tools", "res://docs", "res://build"
	]
	var failed: bool = false
	for path in forbidden:
		if DirAccess.dir_exists_absolute(path) or FileAccess.file_exists(path) or ResourceLoader.exists(path):
			print("PACK_FORBIDDEN " + path)
			failed = true
	if not ResourceLoader.exists("res://scenes/main.tscn") and not FileAccess.file_exists("res://scenes/main.tscn.remap"):
		print("PACK_MAIN_MISSING")
		failed = true
	for variant in ["ko", "latin", "ja", "zh_hans", "zh_hant", "zh_hk", "zh_tw"]:
		var font_path: String = "res://assets/ui/fonts/fusion-pixel-10px-proportional-" + variant + ".ttf"
		if not ResourceLoader.exists(font_path) and not FileAccess.file_exists(font_path + ".import"):
			print("PACK_FONT_MISSING " + variant)
			failed = true
	for notice in ["OFL.txt", "LICENSES/ark-pixel/OFL.txt", "LICENSES/boutique-bitmap-9x9/OFL.txt", "LICENSES/galmuri/LICENSE.txt"]:
		if not FileAccess.file_exists("res://assets/ui/fonts/" + notice):
			print("PACK_FONT_LICENSE_MISSING " + notice)
			failed = true
	for required in ["res://assets/ui/generated/arkanoid_theme.tres", "res://assets/ui/generated/phase6_tokens.gd", "res://assets/ui/data/skill_definitions.gd", "res://assets/ui/data/skill_map.gd", "res://scripts/session/phase6_model.gd", "res://scripts/ui/battle_screen.gd", "res://scripts/ui/skill_tree_screen.gd", "res://scenes/world/battlefield.tscn", "res://scripts/world/battlefield.gd", "res://scripts/world/battlefield_definition.gd", "res://data/battlefields/spring.tres", "res://data/battlefields/summer.tres", "res://data/battlefields/autumn.tres", "res://data/battlefields/winter.tres", "res://scripts/ui/components/phase6_tree_grid.gd", "res://scripts/ui/components/phase6_status_icon.gd", "res://scripts/ui/components/phase6_ui.gd", "res://scripts/ui/components/phase6_slot_face.gd", "res://scripts/ui/components/phase6_font_scale.gd", "res://scripts/ui/components/phase6_split_frame.gd"]:
		if not ResourceLoader.exists(required) and not FileAccess.file_exists(required + ".remap"):
			print("PACK_PHASE6_MISSING " + required)
			failed = true
	# Every approved texture must resolve in the isolated exported pack.
	var approved_textures: Array[String] = [
		"button_disabled.png",
		"button_hover.png",
		"button_normal.png",
		"button_pressed.png",
		"buy_disabled.png",
		"buy_hover.png",
		"buy_normal.png",
		"buy_pressed.png",
		"resume_disabled.png",
		"resume_hover.png",
		"resume_normal.png",
		"resume_pressed.png",
		"scroll_grabber.png",
		"scroll_hover.png",
		"scroll_pressed.png",
		"scroll_track.png",
		"slider_area.png",
		"slider_area_hover.png",
		"slider_disabled.png",
		"slider_grabber.png",
		"slider_hover.png",
		"slider_track.png",
		"toggle_checked.png",
		"toggle_checked_disabled.png",
		"toggle_unchecked.png",
		"toggle_unchecked_disabled.png"
	]
	var guiassets_source_dir: String = "res://tools/ui/guiassets_inputs"
	for texture_name: String in approved_textures:
		var texture_path: String = "res://assets/ui/approved/guiassets/" + texture_name
		if not ResourceLoader.exists(texture_path) or not (load(texture_path) is Texture2D):
			print("PACK_GUIASSETS_MISSING " + texture_path)
			failed = true
		# The recipe's source crop names are a subset of the approved output names.
		var source_path: String = guiassets_source_dir.path_join(texture_name)
		if ResourceLoader.exists(source_path) or FileAccess.file_exists(source_path) or FileAccess.file_exists(source_path + ".remap"):
			print("PACK_GUIASSETS_SOURCE_FORBIDDEN " + source_path)
			failed = true
	if not FileAccess.file_exists("res://assets/ui/approved/guiassets/LICENSE.txt"):
		print("PACK_GUIASSETS_LICENSE_MISSING")
		failed = true
	if DirAccess.dir_exists_absolute(guiassets_source_dir):
		print("PACK_GUIASSETS_SOURCE_FORBIDDEN " + guiassets_source_dir)
		failed = true
	var skill_textures: Array[String] = ["root.png", "attack.png", "rate.png", "crit.png", "critd.png", "size.png", "speed.png", "count.png", "knock.png", "frag.png", "fragp.png", "split.png", "resplit.png", "pierce.png", "life.png", "bomb.png", "chainbomb.png", "fire.png", "burn.png", "firefrag.png", "field.png", "ice.png", "slow.png", "frost.png", "icicle.png", "aux_skill.png", "auxexpand.png", "coin.png", "heart.png", "coinpass.png", "coinfountain.png", "def.png", "repair.png", "emergency.png", "shield.png", "wide_shield.png", "wall_unlock.png", "wall.png", "wallpass.png", "wallknock.png", "wallheal.png"]
	var skill_root: String = "res://assets/ui/approved/skill_icons/"
	var skill_count: int = 0
	for filename in skill_textures:
		var path: String = skill_root + filename
		var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		if texture == null or texture.get_size() != Vector2(40, 40):
			print("PACK_SKILL_MISSING_OR_SIZE " + path)
			failed = true
		else:
			skill_count += 1
	if not FileAccess.file_exists(skill_root + "NOTICE.txt"):
		print("PACK_SKILL_NOTICE_MISSING")
		failed = true
	for path in ["res://nodes.zip", "res://emergency.zip", skill_root + "nodes.zip", skill_root + "emergency.zip", skill_root + "_aux.png", skill_root + "aux.png", skill_root + "wallUnlock.png", skill_root + "wideShield.png"]:
		if FileAccess.file_exists(path) or ResourceLoader.exists(path):
			print("PACK_SKILL_FORBIDDEN " + path)
			failed = true
	print("PACK_SKILL_TEXTURES ", skill_count, "/41")
	# The runtime atlas must survive export; individual comparison PNGs and
	# test runners are not release assets.
	var legion_sheet := "res://local/legion/spritesheet.png"
	var atlas: Texture2D = load(legion_sheet) as Texture2D if ResourceLoader.exists(legion_sheet) else null
	if atlas == null or atlas.get_size() != Vector2(224,224):
		print("PACK_LEGION_ATLAS_MISSING_OR_SIZE")
		failed = true
	for i in range(1,50):
		var raw := "res://local/legion/sprites/sprite%d.png" % i
		if FileAccess.file_exists(raw) or FileAccess.file_exists(raw+".import") or ResourceLoader.exists(raw):
			print("PACK_LEGION_RAW_FORBIDDEN "+raw)
			failed = true
	for runner in ["combat_integration_runner","enemy_catalog_runner","legion_runtime_runner","combat_balance_runner","drop_economy_runner","drop_probe_session_runner"]:
		var test_path: String = "res://tests/"+String(runner)+".gd"
		if FileAccess.file_exists(test_path) or FileAccess.file_exists(test_path+"c") or FileAccess.file_exists(test_path+".remap") or ResourceLoader.exists(test_path):
			print("PACK_COMBAT_TEST_FORBIDDEN "+test_path)
			failed = true
	for key in ["normal","fire","ice","explosion","coin","heart"]:
		var path := "res://local/drop_economy/"+String(key)+".png"
		var texture: Texture2D = load(path) as Texture2D if ResourceLoader.exists(path) else null
		var expected := Vector2(9,9) if key=="coin" else (Vector2(9,8) if key=="heart" else Vector2(7,7))
		if texture==null or texture.get_size()!=expected:
			print("PACK_DROP_TEXTURE_MISSING_OR_SIZE "+key)
			failed = true
	if not failed:
		print("ARKANOID_PACK_ISOLATION_OK")
	quit(1 if failed else 0)
