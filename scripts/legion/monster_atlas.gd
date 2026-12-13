extends RefCounted
## Local artwork only. No preload dependency on the excluded licensed file.
const PATH := "res://local/legion/spritesheet.png"
var texture: Texture2D
var _regions: Dictionary = {}

func load_local() -> bool:
	if not ResourceLoader.exists(PATH, "Texture2D"):
		if OS.has_feature("web"):
			# The public Web preset deliberately excludes the licensed raw art.
			print("ARKANOID_LEGION_ART_FALLBACK web-public")
		else:
			push_warning("Legion monster atlas missing; local art unavailable")
		return false
	var candidate := ResourceLoader.load(PATH, "Texture2D") as Texture2D
	if candidate == null or candidate.get_size() != Vector2(224, 224):
		push_warning("Legion monster atlas dimensions invalid")
		return false
	texture = candidate
	_regions.clear()
	return true

func region(enemy: Dictionary) -> Rect2:
	return Rect2((int(enemy.sprite_col) - 1) * 32, (int(enemy.sprite_row) - 1) * 32, 32, 32)

func sprite(enemy: Dictionary) -> AtlasTexture:
	if texture == null:
		return null
	var id := int(enemy.id)
	if not _regions.has(id):
		var atlas := AtlasTexture.new()
		atlas.atlas = texture
		atlas.region = region(enemy)
		atlas.filter_clip = true
		_regions[id] = atlas
	return _regions[id] as AtlasTexture
