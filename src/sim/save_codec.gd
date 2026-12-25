## Versioned JSON save files in user://saves/.
## The envelope carries a format tag and a version number; loading refuses unknown formats and
## saves from newer versions, and migrates older versions step by step (none exist yet: v1).
##
## Numbers are written as ordinary, readable JSON numbers. Godot's JSON reader does not always
## return the exact double that was written (it can be one bit off), and one bit is enough for a
## loaded company to drift away from the one that was saved. So the envelope also carries
## "exact": the bit patterns of every number in "sim", in document order, as base64. On load each
## number takes its exact value when the two agree to nine digits; a number edited by hand in the
## readable part no longer agrees, and the edit wins.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")

const DEFAULT_SAVE_DIR := "user://saves"
const SLOTS := ["slot_1", "slot_2", "slot_3", "autosave"]

## Folder of the save slots. Tests point it somewhere else so they never touch a player's saves.
static var save_dir := DEFAULT_SAVE_DIR


static func slot_path(slot: String) -> String:
	return "%s/%s.json" % [save_dir, slot]


static func to_json(sim: CompanySim) -> String:
	var state := sim.to_dict()
	var numbers := PackedFloat64Array()
	_collect_numbers(state, numbers)
	var envelope := {
		"format": T.SAVE_FORMAT,
		"version": T.SAVE_VERSION,
		"game_version": T.GAME_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"company": sim.company_name,
		"week": sim.week,
		"cash": sim.cash,
		"sim": state,
		"exact": Marshalls.raw_to_base64(numbers.to_byte_array()),
	}
	# Keys keep their insertion order (no sorting), so the reader walks numbers in the same order.
	return JSON.stringify(envelope, "\t", false, true)


## Returns {"ok": true, "sim": CompanySim} or {"ok": false, "error": String}.
static func from_json(text: String) -> Dictionary:
	var parser := JSON.new()
	if parser.parse(text) != OK:
		return {"ok": false, "error": "Not a valid save file (JSON error on line %d)" % parser.get_error_line()}
	if typeof(parser.data) != TYPE_DICTIONARY:
		return {"ok": false, "error": "Not a save file"}
	var data: Dictionary = parser.data
	if str(data.get("format", "")) != T.SAVE_FORMAT:
		return {"ok": false, "error": "Not a Startup Wars save file"}
	var version := int(data.get("version", 0))
	if version > T.SAVE_VERSION:
		return {"ok": false, "error": "Saved by a newer version of the game (save format %d)" % version}
	if version < 1:
		return {"ok": false, "error": "Unknown save format version %d" % version}
	data = migrate(data, version)
	if typeof(data.get("sim")) != TYPE_DICTIONARY:
		return {"ok": false, "error": "The save has no company in it"}
	var state: Dictionary = data["sim"]
	var exact_text := str(data.get("exact", ""))
	if not exact_text.is_empty():
		var exact := Marshalls.base64_to_raw(exact_text).to_float64_array()
		var found := PackedFloat64Array()
		_collect_numbers(state, found)
		if found.size() == exact.size():
			_restore_numbers(state, exact, [0])
	var sim := CompanySim.new()
	sim.from_dict(state)
	return {"ok": true, "sim": sim}


static func _collect_numbers(v: Variant, out: PackedFloat64Array) -> void:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			out.append(float(v))
		TYPE_DICTIONARY:
			var d: Dictionary = v
			for key: Variant in d.keys():
				_collect_numbers(d[key], out)
		TYPE_ARRAY:
			for item: Variant in (v as Array):
				_collect_numbers(item, out)


static func _restore_numbers(v: Variant, exact: PackedFloat64Array, cursor: Array) -> Variant:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			var i: int = cursor[0]
			cursor[0] = i + 1
			var readable := float(v)
			var e := exact[i]
			if absf(e - readable) <= 1e-9 * maxf(1.0, absf(e)):
				return e
			return v
		TYPE_DICTIONARY:
			var d: Dictionary = v
			for key: Variant in d.keys():
				d[key] = _restore_numbers(d[key], exact, cursor)
			return d
		TYPE_ARRAY:
			var a: Array = v
			for k in a.size():
				a[k] = _restore_numbers(a[k], exact, cursor)
			return a
	return v


## Upgrades an older save, one version at a time. Version 1 is the first format.
static func migrate(data: Dictionary, _from_version: int) -> Dictionary:
	return data


static func save_file(sim: CompanySim, path: String) -> Error:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(to_json(sim))
	file.close()
	return OK


static func load_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"ok": false, "error": "No save in this slot"}
	return from_json(FileAccess.get_file_as_string(path))


## Small description of a slot for the load screen, without building the whole company.
static func describe(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return {"broken": true}
	var data: Dictionary = parsed
	return {
		"company": str(data.get("company", "?")),
		"week": int(data.get("week", 0)),
		"cash": float(data.get("cash", 0.0)),
		"saved_at": str(data.get("saved_at", "")),
		"version": int(data.get("version", 0)),
	}
