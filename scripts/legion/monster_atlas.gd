extends RefCounted
## Product artwork (original sheet copied unchanged). Retain the legacy local
## path only for older development workspaces; the packaged path is preferred.
const PATH := "res://assets/legion/spritesheet.png"
const LEGACY_PATH := "res://local/legion/spritesheet.png"
var texture: Texture2D
var _regions: Dictionary = {}

func load_local() -> bool:
	var path := PATH if ResourceLoader.exists(PATH, "Texture2D") else LEGACY_PATH
	if not ResourceLoader.exists(path, "Texture2D"):
		push_warning("ARKANOID_LEGION_ART_FALLBACK: monster atlas missing")
		return false
	var candidate := ResourceLoader.load(path, "Texture2D") as Texture2D
	if candidate == null or candidate.get_size() != Vector2(224, 224):
		push_warning("Legion monster atlas dimensions invalid")
		return false
	texture = candidate
	_regions.clear()
	print("ARKANOID_LEGION_ART_READY " + path)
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
