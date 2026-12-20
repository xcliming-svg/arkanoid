extends RefCounted
## Bounded JSON reader and validator for the subset of Draft 2020-12 used by
## arkanoid_campaign_v3.schema.json. No fallback/coercion of malformed content.

const MAX_DEPTH := 128
const MAX_BYTES := 32 * 1024 * 1024

class TokenScanner:
	extends RefCounted

	var tokens: Array[RegExMatch]
	var cursor := 0
	var error := ""

	func token() -> String:
		return tokens[cursor].get_string() if cursor < tokens.size() else ""

	func consume(expected: String, path: String) -> bool:
		if token() != expected:
			error = "%s: expected %s at token %d" % [path, expected, cursor]
			return false
		cursor += 1
		return true

	func value(path: String, depth: int) -> bool:
		if depth > MAX_DEPTH:
			error = path + ": maximum JSON nesting exceeded"
			return false
		var t := token()
		if t == "{":
			cursor += 1
			if token() == "}":
				cursor += 1
				return true
			var keys := {}
			while true:
				t = token()
				if not t.begins_with('"'):
					error = path + ": object key expected"
					return false
				var key: String = JSON.parse_string(t)
				var child := path + "/" + key.replace("~", "~0").replace("/", "~1")
				if keys.has(key):
					error = child + ": duplicate key"
					return false
				keys[key] = true
				cursor += 1
				if not consume(":", child) or not value(child, depth + 1):
					return false
				if token() == "}":
					cursor += 1
					return true
				if not consume(",", path):
					return false
		elif t == "[":
			cursor += 1
			if token() == "]":
				cursor += 1
				return true
			var index := 0
			while true:
				if not value(path + "/" + str(index), depth + 1):
					return false
				index += 1
				if token() == "]":
					cursor += 1
					return true
				if not consume(",", path):
					return false
		elif t.is_empty() or t in ["}", "]", ",", ":"]:
			error = path + ": JSON value expected"
			return false
		else:
			cursor += 1
			return true
		return false

static func pointer(parent: String, key: String) -> String:
	return parent + "/" + key.replace("~", "~0").replace("/", "~1")

static func _whitespace(raw: String) -> bool:
	for i in raw.length():
		if raw[i] not in [" ", "\t", "\r", "\n"]:
			return false
	return true

## Validate Unicode scalar sequences before calling Godot's UTF-8 decoder
## so rejected input does not spill decoder errors into normal engine logs.
static func _valid_utf8(bytes: PackedByteArray) -> bool:
	var i := 0
	while i < bytes.size():
		var b := int(bytes[i])
		var remaining := 0
		var second_min := 0x80
		var second_max := 0xbf
		if b < 0x80:
			i += 1
			continue
		elif b >= 0xc2 and b <= 0xdf:
			remaining = 1
		elif b >= 0xe0 and b <= 0xef:
			remaining = 2
			if b == 0xe0:
				second_min = 0xa0
			elif b == 0xed:
				second_max = 0x9f
		elif b >= 0xf0 and b <= 0xf4:
			remaining = 3
			if b == 0xf0:
				second_min = 0x90
			elif b == 0xf4:
				second_max = 0x8f
		else:
			return false
		if i + remaining >= bytes.size():
			return false
		if int(bytes[i + 1]) < second_min or int(bytes[i + 1]) > second_max:
			return false
		for j in range(2, remaining + 1):
			if int(bytes[i + j]) < 0x80 or int(bytes[i + j]) > 0xbf:
				return false
		i += remaining + 1
	return true

static func parse(bytes: PackedByteArray) -> Dictionary:
	if bytes.is_empty() or bytes.size() > MAX_BYTES:
		return {"error": "/: empty or oversized JSON document"}
	if not _valid_utf8(bytes):
		return {"error": "/: invalid UTF-8"}
	var raw := bytes.get_string_from_utf8()
	if raw.to_utf8_buffer() != bytes:
		return {"error": "/: invalid UTF-8"}
	var lexer := RegEx.new()
	var code := lexer.compile(r'"(?:[^"\\\x00-\x1F]|\\["\\/bfnrt]|\\u[0-9A-Fa-f]{4})*"|-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?|true|false|null|[{}\[\],:]')
	if code != OK:
		return {"error": "/: JSON lexer initialization failed"}
	var scanner := TokenScanner.new()
	scanner.tokens = lexer.search_all(raw)
	var end := 0
	for t in scanner.tokens:
		if not _whitespace(raw.substr(end, t.get_start() - end)):
			return {"error": "/: invalid JSON token at character %d" % end}
		end = t.get_end()
	if not _whitespace(raw.substr(end)):
		return {"error": "/: invalid JSON suffix at character %d" % end}
	if not scanner.value("", 0):
		return {"error": scanner.error}
	if scanner.cursor != scanner.tokens.size():
		return {"error": "/: trailing JSON token"}
	var parser := JSON.new()
	if parser.parse(raw) != OK:
		return {"error": "/: line %d %s" % [parser.get_error_line(), parser.get_error_message()]}
	return {"error": "", "data": parser.data}

static func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and is_finite(v)

static func _matches_type(v: Variant, kind: String) -> bool:
	match kind:
		"object": return v is Dictionary
		"array": return v is Array
		"string": return v is String
		"number": return _is_num(v)
		"integer": return _is_num(v) and float(v) == floorf(v)
		"boolean": return v is bool
		"null": return v == null
	return false

static func _same_value(a: Variant, b: Variant) -> bool:
	if _is_num(a) and _is_num(b):
		return a == b
	return typeof(a) == typeof(b) and a == b

static func validate(value: Variant, schema: Dictionary) -> String:
	return _validate(value, schema, schema, "", 0)

static func _validate(value: Variant, schema: Dictionary, root: Dictionary, path: String, depth: int) -> String:
	if depth > MAX_DEPTH:
		return path + ": schema recursion limit"
	if schema.has("$ref"):
		var ref: String = schema["$ref"]
		if not ref.begins_with("#/$defs/") or not root.get("$defs", {}).has(ref.substr(8)):
			return path + ": unsupported schema reference " + ref
		return _validate(value, root["$defs"][ref.substr(8)], root, path, depth + 1)
	for keyword in ["oneOf", "anyOf"]:
		if not schema.has(keyword):
			continue
		var matches := 0
		var errors: Array[String] = []
		for branch: Dictionary in schema[keyword]:
			var reason := _validate(value, branch, root, path, depth + 1)
			if reason.is_empty():
				matches += 1
			elif errors.size() < 3:
				errors.append(reason)
		if matches == 0 or (keyword == "oneOf" and matches != 1):
			return "%s: %s matched %d branches (%s)" % [path, keyword, matches, "; ".join(errors)]
	if schema.has("const") and not _same_value(value, schema["const"]):
		return path + ": expected constant " + str(schema["const"])
	if schema.has("enum"):
		var found := false
		for option: Variant in schema["enum"]:
			if _same_value(value, option):
				found = true
				break
		if not found:
			return path + ": invalid enum " + str(value)
	if schema.has("type") and not _matches_type(value, schema["type"]):
		return path + ": expected " + str(schema["type"]) + ", got " + type_string(typeof(value))
	if _is_num(value):
		for key in ["minimum", "maximum"]:
			if schema.has(key) and ((key == "minimum" and value < schema[key]) or (key == "maximum" and value > schema[key])):
				return path + ": " + key + " " + str(schema[key])
	elif value is String:
		if schema.has("minLength") and value.length() < int(schema["minLength"]):
			return path + ": string too short"
		if schema.has("maxLength") and value.length() > int(schema["maxLength"]):
			return path + ": string too long"
		if schema.has("pattern"):
			var regex := RegEx.new()
			if regex.compile(schema["pattern"]) != OK or regex.search(value) == null:
				return path + ": invalid string pattern"
	elif value is Array:
		if schema.has("minItems") and value.size() < int(schema["minItems"]):
			return path + ": array too short"
		if schema.has("maxItems") and value.size() > int(schema["maxItems"]):
			return path + ": array too long"
		var unique := {}
		for i in value.size():
			if schema.get("uniqueItems", false):
				var canonical := JSON.stringify(value[i], "", true)
				if unique.has(canonical):
					return pointer(path, str(i)) + ": duplicate array item"
				unique[canonical] = true
			if schema.has("items"):
				var failure := _validate(value[i], schema["items"], root, pointer(path, str(i)), depth + 1)
				if not failure.is_empty():
					return failure
	elif value is Dictionary:
		for key: String in schema.get("required", []):
			if not value.has(key):
				return pointer(path, key) + ": required field missing"
		var props: Dictionary = schema.get("properties", {})
		for key: String in value:
			var child := pointer(path, key)
			if schema.has("propertyNames"):
				var bad := _validate(key, schema["propertyNames"], root, child, depth + 1)
				if not bad.is_empty():
					return bad
			var property_schema: Variant = props.get(key, schema.get("additionalProperties", true))
			if property_schema is bool and not property_schema:
				return child + ": unknown field"
			if property_schema is Dictionary:
				var bad := _validate(value[key], property_schema, root, child, depth + 1)
				if not bad.is_empty():
					return bad
	return ""
