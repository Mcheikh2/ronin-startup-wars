## Reviewer probe (verify agent, wave 1): tampered save files, out-of-range values that pass the
## shape check. Each is loaded and, if it loads, played for three weeks while engine errors are counted.
## On the builder's code (4ef619b) all 21 loaded and 13 raised script errors; since the review fix
## (db4386e) every one is refused with the field named.
##
##   godot --headless --path . -s res://tools/review/probe_saves.gd
extends SceneTree

const CompanySim := preload("res://src/sim/company_sim.gd")
const SaveCodec := preload("res://src/sim/save_codec.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")

class Catcher extends Logger:
	var entries := PackedStringArray()
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _e: bool, error_type: int, _bt: Array[ScriptBacktrace]) -> void:
		entries.append("%s %s (%s:%d %s)" % [error_type, rationale if not rationale.is_empty() else code, file.get_file(), line, function])
	func _log_message(_m: String, _e: bool) -> void:
		pass

var catcher := Catcher.new()

func _initialize() -> void:
	OS.add_logger(catcher)
	var sim := CompanySim.new()
	sim.new_game(4242, 1, "Probe Co", 2)
	var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 99)
	for w in 80:
		bot.step(sim)
	while sim.has_pending_card():
		sim.resolve_card(bot.choose(sim))
	var base_text := SaveCodec.to_json(sim)
	var cases := {
		"market_index=99": func(s: Dictionary) -> void: s["market_index"] = 99,
		"office_tier=99": func(s: Dictionary) -> void: s["office_tier"] = 99,
		"office_tier=-1": func(s: Dictionary) -> void: s["office_tier"] = -1,
		"marketing_step=99": func(s: Dictionary) -> void: s["marketing_step"] = 99,
		"price_step[0]=99": func(s: Dictionary) -> void: s["price_step"][0] = 99,
		"crunch=7": func(s: Dictionary) -> void: s["crunch"] = 7,
		"agent_tier=9": func(s: Dictionary) -> void: s["agent_tier"] = 9,
		"server_plan=9": func(s: Dictionary) -> void: s["server_plan"] = 9,
		"token_budget_step=99": func(s: Dictionary) -> void: s["token_budget_step"] = 99,
		"staff.traits[0]=99": func(s: Dictionary) -> void: s["staff"]["traits"][0] = 99,
		"staff.roles[0]=9": func(s: Dictionary) -> void: s["staff"]["roles"][0] = 9,
		"campaign_ids=[99]": func(s: Dictionary) -> void:
			s["campaign_ids"] = [99]
			s["campaign_until"] = [9999],
		"pending_card unknown id": func(s: Dictionary) -> void: s["pending_card"] = {"id": "no_such_card", "ctx": {}, "week": 1},
		"scheduled unknown id": func(s: Dictionary) -> void: s["scheduled"] = [{"due": 0, "id": "no_such_card", "choice": 0, "block": 0, "ctx": {}}],
		"scheduled choice=9": func(s: Dictionary) -> void: s["scheduled"] = [{"due": 0, "id": "friday_push", "choice": 9, "block": 0, "ctx": {}}],
		"outcome=42": func(s: Dictionary) -> void: s["outcome"] = 42,
		"week=-5": func(s: Dictionary) -> void: s["week"] = -5,
		"hist_cust short": func(s: Dictionary) -> void: s["hist_cust"] = [1.0],
		"split all zero": func(s: Dictionary) -> void: s["split"] = [0.0, 0.0, 0.0, 0.0],
		"founder_trait=99": func(s: Dictionary) -> void: s["founder_trait"] = 99,
		"rivals.styles[0]=9": func(s: Dictionary) -> void: s["rivals"]["styles"][0] = 9,
	}
	for name: String in cases.keys():
		var env: Dictionary = JSON.parse_string(base_text)
		(cases[name] as Callable).call(env["sim"])
		env.erase("exact")
		var text := JSON.stringify(env)
		catcher.entries.clear()
		var res := SaveCodec.from_json(text)
		var verdict := ""
		if not bool(res["ok"]):
			verdict = "REFUSED: " + str(res["error"])
		else:
			var s: CompanySim = res["sim"]
			for k in 3:
				if s.has_pending_card():
					s.resolve_card(0)
				s.tick()
				s.valuation()
				s.runway_weeks()
				s.cost_breakdown()
			verdict = "LOADED; %d engine errors" % catcher.entries.size()
		print("%-26s %s" % [name, verdict])
		for e in catcher.entries.slice(0, 2):
			print("      ", e)
	OS.remove_logger(catcher)
	quit(0)
