## Results of finished companies, kept across runs in user://records.json (shown on the menu).
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")

const DEFAULT_PATH := "user://records.json"
const KEEP := 30

var path := DEFAULT_PATH
var games := 0
var wins := 0
var best_arr := 0.0
var fastest_win := -1
var history: Array[Dictionary] = []


func load_file() -> void:
	if not FileAccess.file_exists(path):
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	var d: Dictionary = parsed
	games = int(d.get("games", 0))
	wins = int(d.get("wins", 0))
	best_arr = float(d.get("best_arr", 0.0))
	fastest_win = int(d.get("fastest_win", -1))
	history.clear()
	for item: Variant in d.get("history", []):
		if item is Dictionary:
			history.append(item)


func save_file() -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({
		"games": games, "wins": wins, "best_arr": best_arr, "fastest_win": fastest_win, "history": history,
	}, "\t"))


func add(sim: CompanySim) -> void:
	games += 1
	if sim.is_win():
		wins += 1
		if fastest_win < 0 or sim.week < fastest_win:
			fastest_win = sim.week
	best_arr = maxf(best_arr, sim.arr())
	history.push_front({
		"company": sim.company_name, "market": str(T.MARKETS[sim.market_index]["name"]),
		"outcome": CompanySim.OUTCOME_NAMES[sim.outcome], "week": sim.week, "arr": sim.arr(),
		"seed": sim.seed_value, "date": Time.get_date_string_from_system(),
	})
	while history.size() > KEEP:
		history.pop_back()
	save_file()
