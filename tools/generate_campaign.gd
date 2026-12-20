extends SceneTree
const Data = preload("res://scripts/world/campaign_data.gd")
const DataV3 = preload("res://scripts/world/campaign_v3_data.gd")

func _initialize() -> void:
	if not Data.ensure() or DirAccess.make_dir_recursive_absolute(Data.PACKED.get_base_dir()) != OK:
		quit(1)
		return
	if DirAccess.copy_absolute(Data.SOURCE,Data.PACKED) != OK or FileAccess.get_sha256(Data.SOURCE) != FileAccess.get_sha256(Data.PACKED):
		push_error("campaign copy failed")
		quit(1)
		return
	# Keep the V2 pack for legacy rules and prepare the same V3 bytes used by the editor.
	for paths: Array in [[DataV3.CANDIDATE_SOURCE, DataV3.CANDIDATE_PACKED], [DataV3.GAMEPLAY_SOURCE, DataV3.GAMEPLAY_PACKED], [DataV3.SCHEMA_SOURCE, DataV3.SCHEMA_PACKED]]:
		if DirAccess.copy_absolute(paths[0], paths[1]) != OK or FileAccess.get_sha256(paths[0]) != FileAccess.get_sha256(paths[1]):
			push_error("V3 campaign copy failed: " + String(paths[0]))
			quit(1)
			return
	print("ARKANOID_CAMPAIGN_DATA_OK ",FileAccess.get_sha256(Data.PACKED))
	quit(0)
