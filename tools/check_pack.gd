extends SceneTree
## Run inside a minimal isolated project with the pack as the sole user argument.
func _initialize() -> void:
	var inspector_paths: Array[String] = []
	_walk_pack("res://",inspector_paths)
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 1 or not ProjectSettings.load_resource_pack(args[0], true):
		print("PACK_MOUNT_FAILED")
		quit(1)
		return
	var forbidden: Array[String] = [
		"res://tests", "res://tests/foundation_runner.gd", "res://tests/fault_store.gd",
		"res://tests/foundation_runner.gdc", "res://tests/fault_store.gdc",
		"res://tests/campaign_web_qa.tscn", "res://tests/campaign_web_qa.tscn.remap",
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
	var packed := "res://data/campaign/arkanoid_campaign.json"
	var source := "res://source.json"
	if not FileAccess.file_exists(source) or not FileAccess.file_exists(packed) or FileAccess.get_sha256(source) != FileAccess.get_sha256(packed):
		print("PACK_CAMPAIGN_MISMATCH")
		failed = true
	else:
		var campaign: Variant = JSON.parse_string(FileAccess.get_file_as_string(packed))
		if not campaign is Dictionary or campaign.get("version") != 2 or not campaign.get("stages") is Array or campaign.stages.size()!=16 or campaign.stages[0].stage != 1 or campaign.stages[15].stage != 16:
			print("PACK_CAMPAIGN_INVALID")
			failed = true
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
	for runner in ["combat_integration_runner","enemy_catalog_runner","legion_runtime_runner","combat_balance_runner","drop_economy_runner","drop_probe_session_runner","campaign_v2_runner","campaign_web_qa"]:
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
	var environment_files: Array[String] = [
		"res://local/battlefield_environment/art/spring.tres",
		"res://local/battlefield_environment/art/summer.tres",
		"res://local/battlefield_environment/art/autumn.tres",
		"res://local/battlefield_environment/art/winter.tres",
		"res://local/battlefield_environment/art/castle.tres",
		"res://assets/environment/NOTICE.txt",
		"res://scripts/world/environment/battlefield_artwork.gd",
		"res://scripts/world/environment/battlefield_ground.gd",
		"res://scripts/world/environment/battlefield_castle.gd",
		"res://scripts/world/environment/battlefield_environment.gd",
		"res://scripts/world/environment/world_shadow_layer.gd",
		"res://scripts/world/environment/shadow_mask.gdshader"
	]
	var packed_paths: Array[String] = []
	_walk_pack("res://",packed_paths)
	for path in inspector_paths:
		print("PACK_INSPECTOR_PATH ",path)
		if path != "res://project.godot":
			packed_paths.erase(path)
	var env_internal: Array[String] = []
	for required in environment_files:
		if required.ends_with(".txt"):
			if not FileAccess.file_exists(required):
				print("PACK_ENV_NOTICE_MISSING")
				failed = true
			continue
		if not ResourceLoader.exists(required):
			print("PACK_ENV_MISSING ",required)
			failed = true
			continue
		if required.ends_with(".tres"):
			var art: Resource = load(required)
			var image: Image = art.call("decode") if art != null and art.has_method("decode") else null
			if image == null or image.is_empty():
				print("PACK_ENV_INVALID_PNG ",required)
				failed = true
			elif required.ends_with("castle.tres"):
				if not bool(art.call("valid_castle")):
					print("PACK_ENV_INVALID_CASTLE")
					failed = true
			else:
				var dimensions: Dictionary = {"spring":[1024,608],"summer":[1280,752],"autumn":[1536,898],"winter":[2048,1190]}
				var expected: Array = dimensions[required.get_file().get_basename()]
				var definition_path := "res://data/battlefields/" + required.get_file()
				var definition: Resource = load(definition_path) if ResourceLoader.exists(definition_path) else null
				if image.get_size() != Vector2i(expected[0],expected[1]):
					print("PACK_ENV_INVALID_SIZE ",required)
					failed = true
				elif definition == null or not art.has_method("valid_ground") or not bool(art.call("valid_ground",definition,image)):
					print("PACK_ENV_INVALID_GROUND ",required)
					failed = true
		for suffix in [".remap",".import"]:
			if FileAccess.file_exists(required+suffix):
				var config := ConfigFile.new()
				if config.load(required+suffix) != OK:
					failed = true
				else:
					for key: String in config.get_section_keys("remap"):
						if key.begins_with("path"):
							var internal: String = str(config.get_value("remap",key))
							env_internal.append(internal)
							if not FileAccess.file_exists(internal):
								print("PACK_ENV_REMAP_MISSING ",internal)
								failed = true
	for path in packed_paths:
		var normalized := path.trim_suffix(".remap").trim_suffix(".import")
		if normalized.ends_with(".gdc"):
			normalized = normalized.trim_suffix(".gdc")+".gd"
		if path.begins_with("res://local/battlefield_environment/") or path.begins_with("res://assets/environment/") or path.begins_with("res://scripts/world/environment/"):
			print("PACK_ENV_FILE ",path)
			if not normalized in environment_files:
				print("PACK_ENV_UNAPPROVED ",path)
				failed = true
		elif path.begins_with("res://demo/") or path.begins_with("res://reference/") or normalized.get_file() in ["1. Medieval Terrain & Cobblestone Ground.png","3. Medieval Castles & Royal Architecture.png","9. Medieval Nature, Forest Edges & Farmland.png","source.png","battlefield_environment_sources.json","bake_battlefield_environment.py"]:
			print("PACK_ENV_FORBIDDEN ",path)
			failed = true
		elif path.begins_with("res://.godot/") and ("battlefield_environment" in path or "battlefield_artwork" in path or "battlefield_ground" in path or "battlefield_castle" in path or "world_shadow_layer" in path or "shadow_mask" in path):
			if not path in env_internal:
				print("PACK_ENV_INTERNAL_UNAPPROVED ",path)
				failed = true
	print("PACK_ENV_TOTAL_PATHS ",packed_paths.size())
	for path in packed_paths:
		print("PACK_PATH ",path)
	if not failed:
		print("ARKANOID_PACK_ISOLATION_OK")
	quit(1 if failed else 0)

func _walk_pack(path: String, result: Array[String]) -> void:
	var directory := DirAccess.open(path)
	if directory == null:
		return
	directory.include_hidden = true
	directory.list_dir_begin()
	var name := directory.get_next()
	while not name.is_empty():
		if name != "." and name != "..":
			var child := path.path_join(name)
			if directory.current_is_dir():
				_walk_pack(child,result)
			else:
				result.append(child)
		name = directory.get_next()
	directory.list_dir_end()
