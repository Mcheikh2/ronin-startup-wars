## Versioned JSON saves: exact round trip, identical continuation, and refusal of bad files.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")
const SaveCodec := preload("res://src/sim/save_codec.gd")

var t


## The file of the slot test, in the run's scratch folder: never in the game's user folder, where
## a player's saves are.
func _test_path() -> String:
	return str(t.scratch).path_join("saves/test_roundtrip.json")


func _company(weeks: int, game_seed: int = 9) -> CompanySim:
	var sim := CompanySim.new()
	sim.new_game(game_seed, game_seed % 3, "Round Trip Ltd", T.Trait.NIGHT_OWL)
	var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, game_seed)
	bot.play(sim, weeks)
	return sim


func test_round_trip_keeps_every_field() -> void:
	var sim := _company(120)
	t.check(sim.launched, "the company has launched by week 120")
	var text := SaveCodec.to_json(sim)
	var result := SaveCodec.from_json(text)
	t.check(bool(result["ok"]), "the save loads")
	if not bool(result["ok"]):
		return
	var loaded: CompanySim = result["sim"]
	t.eq(loaded.state_hash(), sim.state_hash(), "identical state after the round trip")
	t.eq(loaded.week, sim.week, "same week")
	t.eq(loaded.cash, sim.cash, "exactly the same cash")
	t.eq(loaded.staff.count(), sim.staff.count(), "same team")
	t.eq(loaded.rng.state, sim.rng.state, "same random number generator state")


func test_loaded_game_continues_identically() -> void:
	for game_seed in [3, 9, 14]:
		var original := _company(90, game_seed)
		var loaded: CompanySim = SaveCodec.from_json(SaveCodec.to_json(original))["sim"]
		# Two fresh bots with the same seed make the same decisions from here on.
		var bot_a := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 500 + game_seed)
		var bot_b := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 500 + game_seed)
		bot_a.play(original, 170)
		bot_b.play(loaded, 170)
		t.eq(loaded.week, original.week, "seed %d: same week after 80 more" % game_seed)
		t.eq(loaded.state_hash(), original.state_hash(), "seed %d: identical company 80 weeks after loading" % game_seed)


func test_open_card_and_queue_survive_saving() -> void:
	var sim := _company(60)
	while sim.has_pending_card():
		sim.resolve_card(0)
	sim.queue_card("keynote", {"subject": 0, "rival": -1})
	sim.queue_card("coffee_machine", {"subject": -1, "rival": -1})
	sim.resolve_card(2)
	var loaded: CompanySim = SaveCodec.from_json(SaveCodec.to_json(sim))["sim"]
	t.eq(str(loaded.pending_card.get("id", "")), "coffee_machine", "the open card is still open")
	t.eq(loaded.scheduled.size(), sim.scheduled.size(), "scheduled consequences survive")
	t.eq(typeof(loaded.scheduled[loaded.scheduled.size() - 1]["due"]), TYPE_INT, "due weeks come back as integers")
	t.eq(typeof(loaded.pending_card["ctx"]["subject"]), TYPE_INT, "card context comes back as integers")
	t.check(not loaded.can_tick(), "the loaded game waits for the open card")
	loaded.resolve_card(0)
	sim.resolve_card(0)
	sim.tick()
	loaded.tick()
	t.eq(loaded.state_hash(), sim.state_hash(), "and continues identically after answering it")


func test_file_slots_save_and_load() -> void:
	var sim := _company(40)
	var path := _test_path()
	t.eq(SaveCodec.save_file(sim, path), OK, "writes the file")
	t.check(FileAccess.file_exists(path), "file exists in the run's scratch folder")
	var info := SaveCodec.describe(path)
	t.eq(str(info.get("company", "")), "Round Trip Ltd", "the slot shows the company name")
	t.eq(int(info.get("week", -1)), sim.week, "and the week")
	t.eq(int(info.get("version", -1)), T.SAVE_VERSION, "and the format version")
	var result := SaveCodec.load_file(path)
	t.check(bool(result["ok"]), "loads from disk")
	if bool(result["ok"]):
		t.eq((result["sim"] as CompanySim).state_hash(), sim.state_hash(), "same company from disk")
	DirAccess.remove_absolute(path)
	t.check(not bool(SaveCodec.load_file(path)["ok"]), "an empty slot reports an error instead of crashing")


func test_hand_edited_numbers_win_over_the_exact_copy() -> void:
	var sim := _company(30)
	var data: Dictionary = JSON.parse_string(SaveCodec.to_json(sim))
	t.check(str(data.get("exact", "")).length() > 100, "the save carries the exact number block")
	(data["sim"] as Dictionary)["cash"] = 1234567.0
	var result := SaveCodec.from_json(JSON.stringify(data))
	t.check(bool(result["ok"]), "the edited save loads")
	if bool(result["ok"]):
		t.eq((result["sim"] as CompanySim).cash, 1234567.0, "the edited cash is used")
		t.eq((result["sim"] as CompanySim).week, sim.week, "everything else is kept")
	data.erase("exact")
	var plain := SaveCodec.from_json(JSON.stringify(data))
	t.check(bool(plain["ok"]), "a save without the exact block still loads")


func test_damaged_saves_are_refused_with_a_reason() -> void:
	var sim := _company(20)
	var fresh := func() -> Dictionary: return JSON.parse_string(SaveCodec.to_json(sim))
	var data: Dictionary = fresh.call()
	(data["sim"] as Dictionary).erase("cash")
	var missing := SaveCodec.from_json(JSON.stringify(data))
	t.check(not bool(missing["ok"]), "a save without its cash is refused")
	t.check(str(missing.get("error", "")).contains("'cash' is missing"), "and the reason names the field: %s" % str(missing.get("error", "")))
	data = fresh.call()
	(data["sim"] as Dictionary)["staff"] = "everyone"
	var wrong := SaveCodec.from_json(JSON.stringify(data))
	t.check(not bool(wrong["ok"]), "a team that is not a team is refused")
	t.check(str(wrong.get("error", "")).contains("'staff'"), "with the field named")
	data = fresh.call()
	((data["sim"] as Dictionary)["staff"] as Dictionary).erase("morale")
	t.check(not bool(SaveCodec.from_json(JSON.stringify(data))["ok"]), "a team without morale is refused")
	data = fresh.call()
	(((data["sim"] as Dictionary)["staff"] as Dictionary)["names"] as Array).append("Ghost")
	var ghost := SaveCodec.from_json(JSON.stringify(data))
	t.check(not bool(ghost["ok"]), "a name without a person is refused")
	t.check(str(ghost.get("error", "")).contains("staff.names"), "with the array named")
	data = fresh.call()
	((data["sim"] as Dictionary)["customers"] as Array).append(5.0)
	t.check(not bool(SaveCodec.from_json(JSON.stringify(data))["ok"]), "a fourth customer segment is refused")
	data = fresh.call()
	(((data["sim"] as Dictionary)["rivals"] as Dictionary)["cash"] as Array).pop_back()
	t.check(not bool(SaveCodec.from_json(JSON.stringify(data))["ok"]), "a rival without cash is refused")
	t.check(bool(SaveCodec.from_json(SaveCodec.to_json(sim))["ok"]), "the undamaged save still loads")


## Added in review: values of the right kind but out of range passed the shape check and then
## failed in play (a market number 99 gave 38 script errors in three weeks).
func test_out_of_range_values_are_refused_with_a_reason() -> void:
	var sim := _company(30)
	var cases := {
		"market_index": func(s: Dictionary) -> void: s["market_index"] = 99,
		"office_tier": func(s: Dictionary) -> void: s["office_tier"] = -1,
		"marketing_step": func(s: Dictionary) -> void: s["marketing_step"] = 2.5,
		"price_step": func(s: Dictionary) -> void: (s["price_step"] as Array)[0] = 99,
		"staff.traits": func(s: Dictionary) -> void: (s["staff"]["traits"] as Array)[0] = 99,
		"campaign_ids": func(s: Dictionary) -> void:
			s["campaign_ids"] = [99]
			s["campaign_until"] = [400],
		"unknown event card": func(s: Dictionary) -> void: s["pending_card"] = {"id": "no_such_card", "ctx": {}, "week": 3},
		"choice that does not exist": func(s: Dictionary) -> void: s["scheduled"] = [{"due": 40, "id": "friday_push", "choice": 9, "block": 0, "ctx": {}}],
		"hist_cust": func(s: Dictionary) -> void: s["hist_cust"] = [1.0],
		"week": func(s: Dictionary) -> void: s["week"] = 999,
		"split": func(s: Dictionary) -> void: s["split"] = [0.0, 0.0, 0.0, 0.0],
		"founder": func(s: Dictionary) -> void: (s["staff"]["uids"] as Array)[0] = 77,
	}
	for field: String in cases.keys():
		var data: Dictionary = JSON.parse_string(SaveCodec.to_json(sim))
		(cases[field] as Callable).call(data["sim"])
		var result := SaveCodec.from_json(JSON.stringify(data))
		t.check(not bool(result["ok"]), "a save with a bad %s is refused" % field)
		t.check(str(result.get("error", "")).contains(field), "and the reason names it: %s" % str(result.get("error", "")))
	t.check(bool(SaveCodec.from_json(SaveCodec.to_json(sim))["ok"]), "the undamaged save still loads")


func test_bad_files_are_refused() -> void:
	var garbage := SaveCodec.from_json("this is not json {")
	t.check(not bool(garbage["ok"]), "garbage is refused")
	var other := SaveCodec.from_json(JSON.stringify({"format": "someone-elses-game", "version": 1}))
	t.check(not bool(other["ok"]), "another game's file is refused")
	var sim := _company(10)
	var data: Dictionary = JSON.parse_string(SaveCodec.to_json(sim))
	data["version"] = T.SAVE_VERSION + 1
	var future := SaveCodec.from_json(JSON.stringify(data))
	t.check(not bool(future["ok"]), "a save from a newer version is refused")
	t.check(str(future.get("error", "")).contains("newer"), "with a readable reason")
	data["version"] = 0
	t.check(not bool(SaveCodec.from_json(JSON.stringify(data))["ok"]), "version 0 is refused")
