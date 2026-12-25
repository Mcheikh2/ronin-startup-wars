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
##
## Before a company is built from a file, its shape is checked against a new company: every field
## present, each holding the same kind of value, the team's parallel arrays of equal length. A
## damaged or badly hand-edited file is refused with a reason instead of failing later in play.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const EventDeck := preload("res://src/sim/event_deck.gd")

const DEFAULT_SAVE_DIR := "user://saves"
const SLOTS := ["slot_1", "slot_2", "slot_3", "autosave"]
## Arrays of the company whose length never changes during a game (segments, work split).
const FIXED_LENGTH := ["split", "customers", "price_step", "tam", "base_price"]
## Parts of the company stored as parallel arrays, one entry per person.
const PEOPLE := ["staff", "candidates"]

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
	var problem := shape_problem(state)
	if not problem.is_empty():
		return {"ok": false, "error": "The save is damaged: %s" % problem}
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


## "" when a loaded company has the shape of a new one, otherwise what is wrong, in words.
static func shape_problem(state: Dictionary) -> String:
	var template := CompanySim.new()
	template.new_game(1, 0, "Template", 0)
	var want := template.to_dict()
	var problem := _same_shape(state, want, "")
	if not problem.is_empty():
		return problem
	for key: String in FIXED_LENGTH:
		if (state[key] as Array).size() != (want[key] as Array).size():
			return "'%s' has the wrong length" % key
	for group: String in PEOPLE:
		var people: Dictionary = state[group]
		var count := (people["uids"] as Array).size()
		for key: String in people.keys():
			if (people[key] as Array).size() != count:
				return "'%s.%s' does not match the number of people" % [group, key]
	var rivals: Dictionary = state["rivals"]
	var want_rivals: Dictionary = want["rivals"]
	for key: String in want_rivals.keys():
		if want_rivals[key] is Array and (rivals[key] as Array).size() != (want_rivals[key] as Array).size():
			return "'rivals.%s' has the wrong length" % key
	return range_problem(state)


## "" when every value that picks from one of the game's fixed tables (market, office, prices,
## traits, event cards...) is in range and the lists the screens walk are consistent; otherwise
## what is wrong, in words. The shape check cannot see these: a market number 99 is the right kind
## of value, but the company fails as soon as it plays a week (found in review, 2026-12-25).
static func range_problem(state: Dictionary) -> String:
	var single := {
		"market_index": T.MARKETS.size(), "office_tier": T.OFFICES.size(),
		"marketing_step": T.MARKETING_STEPS.size(), "crunch": T.CRUNCH_NAMES.size(),
		"agent_tier": T.AGENT_SEAT_MONTH.size(), "server_plan": T.SERVER_PLAN_UTIL.size(),
		"token_budget_step": T.TOKEN_BUDGET_STEPS.size(), "founder_trait": T.TRAIT_COUNT,
		"outcome": CompanySim.OUTCOME_NAMES.size(), "rounds_done": T.ROUNDS.size() + 1,
		"week": T.MAX_WEEKS + 1,
	}
	for key: String in single.keys():
		if not _index_ok(state[key], int(single[key])):
			return "'%s' is out of range" % key
	var lists := {
		"price_step": [state["price_step"], T.PRICE_STEPS.size()],
		"campaign_ids": [state["campaign_ids"], T.CAMPAIGNS.size()],
		"staff.traits": [state["staff"]["traits"], T.TRAIT_COUNT],
		"staff.roles": [state["staff"]["roles"], T.ROLE_NAMES.size()],
		"candidates.traits": [state["candidates"]["traits"], T.TRAIT_COUNT],
		"candidates.roles": [state["candidates"]["roles"], T.ROLE_NAMES.size()],
		"rivals.styles": [state["rivals"]["styles"], T.RIVAL_BLITZ + 1],
	}
	for key: String in lists.keys():
		for v: Variant in (lists[key][0] as Array):
			if not _index_ok(v, int(lists[key][1])):
				return "'%s' holds a value out of range" % key
	if (state["campaign_ids"] as Array).size() != (state["campaign_until"] as Array).size():
		return "'campaign_until' does not match 'campaign_ids'"
	var split_total := 0.0
	for v: Variant in (state["split"] as Array):
		if not _is_number(v) or float(v) < 0.0:
			return "'split' holds a value out of range"
		split_total += float(v)
	if split_total <= 0.0:
		return "'split' gives the engineers nothing to do"
	var founder := false
	for v: Variant in (state["staff"]["uids"] as Array):
		if _is_number(v) and int(v) == 0:
			founder = true
	if not founder:
		return "the founder is missing from 'staff'"
	# The charts walk the history series together, one entry per week (customers and rivals per segment and rival).
	var weeks := (state["hist_mrr"] as Array).size()
	if weeks < 1:
		return "'hist_mrr' is empty"
	for key: String in ["hist_cash", "hist_costs", "hist_rep", "hist_debt", "hist_bugs", "hist_team", "hist_valuation"]:
		if (state[key] as Array).size() != weeks:
			return "'%s' does not match 'hist_mrr'" % key
	if (state["hist_cust"] as Array).size() != weeks * T.SEG_COUNT:
		return "'hist_cust' does not match 'hist_mrr'"
	if (state["hist_rival"] as Array).size() != weeks * (state["rivals"]["names"] as Array).size():
		return "'hist_rival' does not match 'hist_mrr'"
	# Entries of the lists the simulation and the screens read field by field.
	for key: String in ["news", "mods", "decisions", "scheduled", "card_queue"]:
		var need: Array = {"news": ["week", "text", "kind"], "mods": ["kind", "amount", "until"],
			"decisions": ["week", "id", "choice"], "scheduled": ["due", "id", "choice", "block", "ctx"],
			"card_queue": ["id", "ctx", "week"]}[key]
		for e: Variant in (state[key] as Array):
			if typeof(e) != TYPE_DICTIONARY:
				return "'%s' holds something that is not an entry" % key
			for field: String in need:
				if not (e as Dictionary).has(field):
					return "an entry of '%s' has no '%s'" % [key, field]
	var cards: Array = (state["card_queue"] as Array).duplicate()
	if not (state["pending_card"] as Dictionary).is_empty():
		cards.append(state["pending_card"])
	for card: Variant in cards:
		var problem := _card_problem(card as Dictionary, "a waiting card")
		if not problem.is_empty():
			return problem
	for entry: Variant in (state["scheduled"] as Array):
		var item: Dictionary = entry
		var wrong := _card_problem(item, "a scheduled consequence")
		if not wrong.is_empty():
			return wrong
		var choices: Array = EventDeck.get_def(str(item["id"]))["choices"]
		if not _index_ok(item["choice"], choices.size()):
			return "a scheduled consequence of '%s' names a choice that does not exist" % str(item["id"])
		var later: Array = (choices[int(item["choice"])] as Dictionary).get("later", [])
		if not _index_ok(item["block"], later.size()):
			return "a scheduled consequence of '%s' names a follow-up that does not exist" % str(item["id"])
	var last: Dictionary = state["last"]
	for key: String in ["won", "lost", "churn"]:
		if last.has(key) and (typeof(last[key]) != TYPE_ARRAY or (last[key] as Array).size() != T.SEG_COUNT):
			return "'last.%s' is damaged" % key
	if last.has("breakdown") and typeof(last["breakdown"]) != TYPE_DICTIONARY:
		return "'last.breakdown' is damaged"
	return ""


static func _card_problem(card: Dictionary, what: String) -> String:
	if not card.has("id") or EventDeck.get_def(str(card["id"])).is_empty():
		return "%s refers to an unknown event card '%s'" % [what, str(card.get("id", ""))]
	if typeof(card.get("ctx")) != TYPE_DICTIONARY:
		return "%s has no context" % what
	return ""


static func _is_number(v: Variant) -> bool:
	return typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT


## A whole number from 0 to size - 1 (JSON gives it back as a float).
static func _index_ok(v: Variant, size: int) -> bool:
	if not _is_number(v):
		return false
	var f := float(v)
	return f == floorf(f) and f >= 0.0 and f < float(size)


static func _same_shape(got: Dictionary, want: Dictionary, where: String) -> String:
	for key: String in want.keys():
		if not got.has(key):
			return "'%s%s' is missing" % [where, key]
		if _kind(got[key]) != _kind(want[key]):
			return "'%s%s' holds the wrong kind of value" % [where, key]
		if where.is_empty() and (key in PEOPLE or key == "rivals"):
			var problem := _same_shape(got[key], want[key], key + ".")
			if not problem.is_empty():
				return problem
	return ""


## JSON gives every number back as a float and every array as an Array: compare kinds, not types.
static func _kind(v: Variant) -> int:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			return TYPE_FLOAT
		TYPE_PACKED_INT32_ARRAY, TYPE_PACKED_INT64_ARRAY, TYPE_PACKED_FLOAT32_ARRAY, TYPE_PACKED_FLOAT64_ARRAY, TYPE_PACKED_STRING_ARRAY:
			return TYPE_ARRAY
	return typeof(v)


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
