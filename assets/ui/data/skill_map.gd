extends RefCounted
## Approved clean_opt relative layout (Godot y-down, 128-unit grid).
const POSITIONS: Dictionary = {
	"attack": Vector2.ZERO,
	"rate": Vector2(128, -128),
	"crit": Vector2(-128, 0),
	"size": Vector2(-128, -128),
	"speed": Vector2(0, -256),
	"count": Vector2(256, -256),
	"def": Vector2(512, -128),
	"coin": Vector2(384, -256),
	"critd": Vector2(-256, 0),
	"knock": Vector2(0, -128),
	"frag": Vector2(-256, -256),
	"split": Vector2(-384, -128),
	"pierce": Vector2(128, -384),
	"life": Vector2(128, -256),
	"bomb": Vector2(-128, -384),
	"fire": Vector2(-256, -384),
	"ice": Vector2(0, -384),
	"fragp": Vector2(128, -512),
	"resplit": Vector2(-384, -256),
	"aux": Vector2(256, -384),
	"burn": Vector2(-256, -512),
	"firefrag": Vector2(-384, -384),
	"slow": Vector2(0, -512),
	"frost": Vector2(0, -640),
	"icicle": Vector2(0, -768),
	"field": Vector2(-256, -640),
	"repair": Vector2(768, -128),
	"shield": Vector2(512, -256),
	"wallUnlock": Vector2(640, -256),
	"wall": Vector2(640, -384),
	"wallpass": Vector2(640, -512),
	"coinpass": Vector2(640, -640),
	"chainbomb": Vector2(-128, -512),
	"auxexpand": Vector2(256, -512),
	"emergency": Vector2(768, -256),
	"heart": Vector2(384, -384),
	"wideShield": Vector2(512, -384),
	"coinfountain": Vector2(640, -768),
	"wallknock": Vector2(768, -512),
	"wallheal": Vector2(512, -512)
}

## Rendering-only junction: not a skill or interactive node.
const JUNCTION := Vector2(-128, -256)
const BENDS: Dictionary = {
	"size:bomb": [Vector2(-128, -256)],
	"speed:bomb": [Vector2(-128, -256)],
	"size:fire": [Vector2(-128, -256)],
	"speed:fire": [Vector2(-128, -256)],
	"size:ice": [Vector2(-128, -256)],
	"speed:ice": [Vector2(-128, -256)],
	# Fixed routes optimized for the icon-only graph, including minimum-zoom
	# frames with stroke and physical rounding allowance.
	"frag:fragp": [Vector2(-300, -256), Vector2(-364, -320), Vector2(-432, -320), Vector2(-432, -816), Vector2(128, -816)],
	"frag:icicle": [Vector2(-176, -336), Vector2(-176, -592)],
	"knock:wallknock": [Vector2(80, -48), Vector2(816, -48), Vector2(816, -464)],
	"coin:coinpass": [Vector2(336, -304), Vector2(336, -640)]
}

static func is_shared_path(parent: String, child: String) -> bool:
	return parent in ["size", "speed"] and child in ["bomb", "fire", "ice"]
