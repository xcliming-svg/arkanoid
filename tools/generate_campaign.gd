extends SceneTree
const Data = preload("res://scripts/world/campaign_data.gd")

func _initialize() -> void:
	if not Data.ensure() or DirAccess.make_dir_recursive_absolute(Data.PACKED.get_base_dir()) != OK:
		quit(1)
		return
	if DirAccess.copy_absolute(Data.SOURCE,Data.PACKED) != OK or FileAccess.get_sha256(Data.SOURCE) != FileAccess.get_sha256(Data.PACKED):
		push_error("campaign copy failed")
		quit(1)
		return
	print("ARKANOID_CAMPAIGN_DATA_OK ",FileAccess.get_sha256(Data.PACKED))
	quit(0)
