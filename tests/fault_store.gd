extends "res://scripts/persistence/json_store.gd"
## Fault injection is never referenced by release code.
var fail_write: bool = false
var fail_promote: bool = false
var fail_restore: bool = false

func _write_temp(path: String, data: Dictionary) -> Error:
	if fail_write:
		return ERR_FILE_CANT_WRITE
	return super._write_temp(path, data)

func _rename(source: String, destination: String) -> Error:
	if fail_promote and source.ends_with(".tmp"):
		return ERR_CANT_CREATE
	if fail_restore and source.ends_with(".bak"):
		return ERR_CANT_CREATE
	return super._rename(source, destination)
