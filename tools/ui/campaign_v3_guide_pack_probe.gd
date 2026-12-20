extends SceneTree
## Isolated project mounts only the actual exported PCK and compares every
## embedded binary against the verified full replay manifests.
func _initialize()->void:
	var args:=OS.get_cmdline_user_args()
	if args.size()!=2:
		quit(1);return
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(args[1]))
	if not parsed is Dictionary or not ProjectSettings.load_resource_pack(args[0],true):
		printerr("V3_GUIDE_PACK_FAIL mount/manifest")
		quit(1);return
	var manifest:Dictionary=parsed
	var errors:Array[String]=[]
	var root:="res://scenes/debug/replays_v3/"
	for stage:int in range(1,17):
		var key:="stage-%02d.bin"%stage
		if not manifest.replays.has(key) or not FileAccess.file_exists(root+key) or FileAccess.get_sha256(root+key)!=String(manifest.replays[key]).to_lower():
			errors.append("missing/mismatch "+key)
	if manifest.replays.size()!=16 or FileAccess.file_exists(root+"stage-17.bin"):
		errors.append("unexpected replay count")
	for name:String in ["arkanoid_campaign_v3.candidate.json","arkanoid_campaign_v3.schema.json"]:
		if not FileAccess.file_exists("res://data/campaign/"+name) or FileAccess.get_sha256("res://data/campaign/"+name)!=String(manifest.data[name]).to_lower():
			errors.append("data hash "+name)
	for path:String in ["res://docs/arkanoid_campaign_v3.example.json","res://docs/arkanoid_campaign.json","res://tests/fixtures/campaign_v2_legacy.json","res://tests/campaign_v3_balance_matrix_runner.gd","res://tools/verify_campaign_v3_foundation.ps1"]:
		if FileAccess.file_exists(path) or ResourceLoader.exists(path):
			errors.append("unexpected development input "+path)
	if not ResourceLoader.exists("res://tests/ui/monster_guide.tscn"):
		errors.append("Guide scene absent")
	if not errors.is_empty():
		printerr("V3_GUIDE_PACK_FAIL ",errors)
		quit(1);return
	print("ARKANOID_V3_GUIDE_FULL_PACK_OK replays=16 source and schema hashes match")
	quit(0)
