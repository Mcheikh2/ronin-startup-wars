## Versioned JSON save files in user://saves/.
## The envelope carries a format tag and a version number; loading refuses unknown formats and
## saves from newer versions, and migrates older versions step by step (none exist yet: v1).
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")

const SAVE_DIR := "user://saves"
const SLOTS := ["slot_1", "slot_2", "slot_3", "autosave"]


static func slot_path(slot: String) -> String:
	return "%s/%s.json" % [SAVE_DIR, slot]


static func to_json(sim: CompanySim) -> String:
	var envelope := {
		"format": T.SAVE_FORMAT,
		"version": T.SAVE_VERSION,
		"game_version": T.GAME_VERSION,
		"saved_at": Time.get_datetime_string_from_system(),
		"company": sim.company_name,
		"week": sim.week,
		"cash": sim.cash,
		"sim": sim.to_dict(),
	}
	# full_precision keeps every float exact, so a loaded game continues identically.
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
	var sim := CompanySim.new()
	sim.from_dict(data["sim"])
	return {"ok": true, "sim": sim}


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
