extends RefCounted
const Store = preload("res://scripts/persistence/json_store.gd")
const Session = preload("res://scripts/session/game_session.gd")
const Model = preload("res://scripts/session/phase6_model.gd")
const BUSES: Array[String] = ["Master", "BGM", "SFX"]

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _integer(value: Variant, low: int, high: int) -> bool:
	return _number(value) and float(value) >= low and float(value) <= high and floor(float(value)) == float(value)

static func _version(data: Dictionary) -> String:
	var version: Variant = data.get("schema_version")
	if not _integer(version, 1, 2147483647):
		return Store.INVALID
	return Store.OK_STATUS if int(version) == 1 else Store.UNSUPPORTED

static func _id(value: Variant) -> bool:
	if not value is String or value.is_empty() or value.length() > 64:
		return false
	for i in value.length():
		if not (value[i] in "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_-"):
			return false
	return true

## Normalize only on read, after all fields have been validated.
static func progress(data: Dictionary, normalize: bool = false) -> String:
	var status: String = _version(data)
	if status != Store.OK_STATUS:
		return status
	if data.size() != 4 or not _id(data.get("session_id")) or not (data.get("resume_point_id") is String) or not (data.get("resume_point_id") in Session.RESUME_IDS):
		return Store.INVALID
	var growth: Variant = data.get("growth")
	# Reserve a separate bounded namespace for campaign fields. A valid
	# legacy payload can already contain 128 unrelated entries.
	if not growth is Dictionary or growth.size() > 256:
		return Store.INVALID
	var legacy_keys := 0
	for key in growth:
		if not _id(key) or not _integer(growth[key], 0, 2147483647):
			return Store.INVALID
		if not growth.has("campaign_version") or not key.begins_with("campaign_"):
			legacy_keys += 1
	if legacy_keys > 128:
		return Store.INVALID
	if growth.has("campaign_version"):
		var model := Model.new()
		if not model.restore_campaign_growth(growth):
			return Store.INVALID
		if growth.has("campaign_retry") and data.resume_point_id != Session.SKILL_TREE:
			return Store.INVALID
		if data.resume_point_id == Session.SKILL_TREE and int(growth.campaign_stage) < 2 and not growth.has("campaign_retry"):
			return Store.INVALID
	if normalize:
		data.schema_version = int(data.schema_version)
		for key in growth:
			growth[key] = int(growth[key])
	return Store.OK_STATUS

static func settings(data: Dictionary, normalize: bool = false) -> String:
	var status: String = _version(data)
	if status != Store.OK_STATUS:
		return status
	if data.size() != 2 or not data.get("buses") is Dictionary:
		return Store.INVALID
	var buses: Dictionary = data.buses
	if buses.size() != BUSES.size():
		return Store.INVALID
	for bus in BUSES:
		var item: Variant = buses.get(bus)
		if not item is Dictionary or item.size() != 2:
			return Store.INVALID
		var volume: Variant = item.get("volume")
		if not _number(volume) or float(volume) < 0.0 or float(volume) > 1.0 or not item.get("muted") is bool:
			return Store.INVALID
	if normalize:
		data.schema_version = int(data.schema_version)
		for bus in BUSES:
			buses[bus].volume = float(buses[bus].volume)
	return Store.OK_STATUS

static func default_settings() -> Dictionary:
	var buses: Dictionary = {}
	for bus in BUSES:
		buses[bus] = {"volume": 1.0, "muted": false}
	return {"schema_version": 1, "buses": buses}
