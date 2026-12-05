extends RefCounted
const Schemas = preload("res://scripts/persistence/schemas.gd")
const Store = preload("res://scripts/persistence/json_store.gd")

func can_apply(data: Dictionary) -> bool:
	if Schemas.settings(data) != Store.OK_STATUS:
		return false
	for bus in Schemas.BUSES:
		if AudioServer.get_bus_index(bus) < 0:
			push_warning("Required audio bus missing: " + bus)
			return false
	return true

func apply(data: Dictionary) -> bool:
	if not can_apply(data):
		return false
	for bus in Schemas.BUSES:
		var index: int = AudioServer.get_bus_index(bus)
		var item: Dictionary = data.buses[bus]
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(float(item.volume), 0.0001)))
		AudioServer.set_bus_mute(index, bool(item.muted) or float(item.volume) == 0.0)
	return true
