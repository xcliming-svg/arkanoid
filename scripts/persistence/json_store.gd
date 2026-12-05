extends RefCounted
## A single writer per file; sibling .tmp/.bak protect the previous validated file.
const MAX_BYTES: int = 65536
const OK_STATUS: String = "ok"
const MISSING: String = "missing"
const INVALID: String = "invalid"
const UNSUPPORTED: String = "unsupported_version"
const IO_ERROR: String = "io_error"
var _path: String
## Callable(data, normalize=false): validate; normalize only the freshly decoded data.
var _validator: Callable
var _writing: bool = false

func _init(path: String, validator: Callable) -> void:
	_path = path
	_validator = validator

func _result(status: String, data: Dictionary = {}) -> Dictionary:
	return {"status": status, "data": data}

func _read_at(path: String) -> Dictionary:
	var directory: DirAccess = DirAccess.open(path.get_base_dir())
	if directory == null:
		return _result(IO_ERROR)
	if not directory.file_exists(path.get_file()):
		# A directory occupying the file path is not a missing save.
		if directory.dir_exists(path.get_file()):
			return _result(IO_ERROR)
		return _result(MISSING)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _result(IO_ERROR)
	if file.get_length() > MAX_BYTES:
		file.close()
		return _result(INVALID)
	var length: int = file.get_length()
	var bytes: PackedByteArray = file.get_buffer(length)
	var error: Error = file.get_error()
	file.close()
	if bytes.size() != length or (error != OK and error != ERR_FILE_EOF):
		return _result(IO_ERROR)
	var json := JSON.new()
	if json.parse(bytes.get_string_from_utf8()) != OK:
		return _result(INVALID)
	if not json.data is Dictionary:
		return _result(INVALID)
	var data: Dictionary = json.data
	var status: String = _validator.call(data, true)
	return _result(status, data if status == OK_STATUS else {})

func read() -> Dictionary:
	var primary: Dictionary = _read_at(_path)
	if primary.status != MISSING:
		return primary
	var backup: Dictionary = _read_at(_path + ".bak")
	if backup.status == MISSING:
		return primary
	if backup.status != OK_STATUS:
		return backup
	# A verified backup is recoverable only when the primary is absent.
	if _rename(_path + ".bak", _path) != OK:
		return _result(IO_ERROR)
	return _read_at(_path)

func _rename(source: String, destination: String) -> Error:
	return DirAccess.rename_absolute(source, destination)

func _remove(path: String) -> Error:
	if not FileAccess.file_exists(path):
		return OK
	return DirAccess.remove_absolute(path)

func _write_temp(path: String, data: Dictionary) -> Error:
	var encoded: String = JSON.stringify(data)
	if encoded.to_utf8_buffer().size() > MAX_BYTES:
		return ERR_INVALID_DATA
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(encoded)
	file.flush()
	var error: Error = file.get_error()
	file.close()
	return error

## An explicit settings apply may archive malformed data. Progress uses the default.
func write(data: Dictionary, archive_invalid: bool = false) -> String:
	if _writing:
		return IO_ERROR
	var status: String = _validator.call(data)
	if status != OK_STATUS:
		return status
	_writing = true
	status = _write_transaction(data, archive_invalid)
	_writing = false
	if status != OK_STATUS:
		push_warning("Save transaction failed: %s (%s)" % [_path.get_file(), status])
	return status

func _write_transaction(data: Dictionary, archive_invalid: bool) -> String:
	var old: Dictionary = read()
	var archive: bool = archive_invalid and old.status == INVALID and FileAccess.file_exists(_path)
	if old.status != OK_STATUS and old.status != MISSING and not archive:
		return old.status
	var tmp: String = _path + ".tmp"
	var backup: String = _path + ".bak"
	var previous: String = backup
	if archive:
		previous = _path + ".invalid-" + Crypto.new().generate_random_bytes(16).hex_encode()
		if FileAccess.file_exists(previous):
			return IO_ERROR
	if _write_temp(tmp, data) != OK:
		_remove(tmp)
		return IO_ERROR
	var verified: Dictionary = _read_at(tmp)
	if verified.status != OK_STATUS or FileAccess.get_file_as_bytes(tmp) != JSON.stringify(data).to_utf8_buffer():
		_remove(tmp)
		return IO_ERROR
	var has_previous: bool = archive or old.status == OK_STATUS
	if has_previous:
		if (not archive and _remove(backup) != OK) or _rename(_path, previous) != OK:
			_remove(tmp)
			return IO_ERROR
	if _rename(tmp, _path) != OK:
		_remove(tmp)
		if has_previous and _rename(previous, _path) != OK:
			push_warning("Primary restore failed; previous file retained: " + previous.get_file())
		return IO_ERROR
	# The validated temp is now the primary. A malformed original remains archived.
	if not archive and _remove(backup) != OK:
		push_warning("Save committed; stale backup cleanup failed")
	return OK_STATUS
