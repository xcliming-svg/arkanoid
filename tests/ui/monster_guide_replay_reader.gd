extends RefCounted
## Chunked, random-access replay file. Only one chunk is decoded at a time.
const MAGIC := 0x4D475232
const MAGIC_V3 := 0x4D475233
const MAX_RAW := 64 * 1024 * 1024
var stride := 0
var chunk_frames := 0
var duration := 0
var frame_count := 0
var bytes := PackedByteArray()
var offsets: Array[Vector3i] = []
var cached_index := -1
var cached_frames: Array = []

func open(data: PackedByteArray, stage: int, expected_duration: int, expected_v3_hash: String="") -> bool:
	var header_size:=20 if expected_v3_hash.is_empty() else 84
	var expected_magic:=MAGIC if expected_v3_hash.is_empty() else MAGIC_V3
	if data.size() < header_size or data.decode_u32(0) != expected_magic or data.decode_u32(4) != stage:
		return false
	if expected_magic==MAGIC_V3 and (expected_v3_hash.length()!=64 or data.slice(20,84).get_string_from_ascii()!=expected_v3_hash):
		return false
	stride = data.decode_u32(8)
	chunk_frames = data.decode_u32(12)
	duration = data.decode_u32(16)
	if stride != 4 or chunk_frames != 30 or duration != expected_duration or duration % stride != 0:
		return false
	frame_count = int(duration / stride) + 1
	offsets.clear()
	cached_index = -1
	cached_frames.clear()
	var pos := header_size
	while pos + 8 <= data.size():
		var size := data.decode_u32(pos)
		var raw := data.decode_u32(pos + 4)
		pos += 8
		if size <= 0 or raw <= 0 or raw > MAX_RAW or size > data.size() - pos:
			return false
		offsets.append(Vector3i(pos, size, raw))
		pos += size
	if pos != data.size() or offsets.size() != ceili(float(frame_count) / chunk_frames):
		return false
	bytes = data
	return true

func frame(index: int) -> Array:
	if index < 0 or index >= frame_count:
		return []
	var chunk := int(index / chunk_frames)
	if cached_index != chunk:
		var entry := offsets[chunk]
		var raw := bytes.slice(entry.x, entry.x + entry.y).decompress(entry.z, FileAccess.COMPRESSION_ZSTD)
		if raw.size() != entry.z:
			return []
		var decoded: Variant = bytes_to_var(raw)
		if not decoded is Array or decoded.size() != mini(chunk_frames, frame_count - chunk * chunk_frames):
			return []
		cached_frames = decoded
		cached_index = chunk
	var result: Variant = cached_frames[index % chunk_frames]
	if not result is Array or result.size() != 4 or not result[0] is Dictionary:
		return []
	var snap: Dictionary = result[0]
	if not snap.get("enemy") is Dictionary or int(snap.enemy.get("tick", -1)) != index * stride:
		return []
	return result

## A complete V2 recording ends at the real boss-entry boundary, not a victory.
func reaches_boss(expected_id: int) -> bool:
	var last := frame(frame_count-1)
	if last.is_empty():
		return false
	var enemy: Dictionary = last[0].enemy
	if enemy.get("phase") != "boss" or bool(enemy.get("ended",true)) or str(enemy.get("outcome","")) != "" or int(enemy.get("tick",-1)) != duration:
		return false
	var boss: Dictionary = enemy.get("boss",{})
	return int(boss.get("id",0)) == expected_id and float(boss.get("hp",0.0)) > 0.0
