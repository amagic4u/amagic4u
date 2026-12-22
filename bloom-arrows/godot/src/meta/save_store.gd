class_name SaveStore
extends RefCounted
## Versioned local save with a checksum and a backup copy.
## The checksum detects corruption and casual edits; it is NOT security (the file is on the player's device).

const CURRENT_VERSION := 1


## Sorted keys and a JSON round trip first: JSON turns ints into floats when read back, so the checksum
## must be computed on the already round-tripped form or a valid save would fail verification.
static func _canonical(data: Dictionary) -> String:
	var normalized: Variant = JSON.parse_string(JSON.stringify(data))
	return JSON.stringify(normalized, "", true)


static func checksum(data: Dictionary) -> String:
	return _canonical(data).sha256_text().substr(0, 16)


static func encode(data: Dictionary) -> String:
	return JSON.stringify({"v": CURRENT_VERSION, "sum": checksum(data), "data": data})


## Returns {ok: bool, data: Dictionary, error: String, migrated: bool}
static func decode(text: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"ok": false, "data": {}, "error": "not an object", "migrated": false}
	var root: Dictionary = parsed
	if not root.has("data") or typeof(root["data"]) != TYPE_DICTIONARY or not root.has("v"):
		return {"ok": false, "data": {}, "error": "missing fields", "migrated": false}
	var data: Dictionary = root["data"]
	if str(root.get("sum", "")) != checksum(data):
		return {"ok": false, "data": {}, "error": "checksum mismatch", "migrated": false}
	var ver := int(root["v"])
	if ver > CURRENT_VERSION:
		return {"ok": false, "data": {}, "error": "save is from a newer app version", "migrated": false}
	var migrated := false
	while ver < CURRENT_VERSION:
		data = _migrate(data, ver)
		ver += 1
		migrated = true
	return {"ok": true, "data": data, "error": "", "migrated": migrated}


## Add one `match` arm per version bump; each step upgrades version N to N+1.
static func _migrate(data: Dictionary, _from_version: int) -> Dictionary:
	return data


## Atomic-ish write: write .tmp, keep the previous good file as .bak, then rename. False (and the old save untouched) when
## the text did not reach the disk whole, e.g. because the phone is full. A damaged main file never replaces the backup.
static func save(path: String, data: Dictionary) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return false
	var text := encode(data)
	f.store_string(text)
	f.close()
	if FileAccess.get_file_as_string(tmp) != text:
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path) and decode(FileAccess.get_file_as_string(path))["ok"]:
		DirAccess.rename_absolute(path, path + ".bak")
	return DirAccess.rename_absolute(tmp, path) == OK


## Tries the main file, then a finished temporary file (the app died before the rename), then the backup. Returns {ok, data, error, from_backup}.
static func load_file(path: String) -> Dictionary:
	for candidate in [path, path + ".tmp", path + ".bak"]:
		if not FileAccess.file_exists(candidate):
			continue
		var r := decode(FileAccess.get_file_as_string(candidate))
		if r["ok"]:
			r["from_backup"] = candidate != path
			return r
	return {"ok": false, "data": {}, "error": "no valid save", "migrated": false, "from_backup": false}
