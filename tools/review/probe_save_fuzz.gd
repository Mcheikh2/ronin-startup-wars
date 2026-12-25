## Reviewer probe (verify agent, wave 1): every number in a save, one at a time, set to -1, to
## 1e9 and to 0.5. Each damaged file is loaded; if it loads, the company plays three weeks and every
## engine error is counted. Shows which hand edits the loader refuses, which it trusts (as SECURITY.md
## says it does, "editing a save can give a company any amount of cash"), and which still break.
##
##   godot --headless --path . -s res://tools/review/probe_save_fuzz.gd
extends SceneTree

const CompanySim := preload("res://src/sim/company_sim.gd")
const SaveCodec := preload("res://src/sim/save_codec.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")


class Catcher extends Logger:
	var entries := PackedStringArray()
	var lock := Mutex.new()
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _e: bool, error_type: int, _bt: Array[ScriptBacktrace]) -> void:
		lock.lock()
		entries.append("%s (%s:%d %s)" % [rationale if not rationale.is_empty() else code, file.get_file(), line, function])
		lock.unlock()
	func _log_message(_m: String, _e: bool) -> void:
		pass


var catcher := Catcher.new()


func _paths(v: Variant, path: Array, out: Array) -> void:
	match typeof(v):
		TYPE_INT, TYPE_FLOAT:
			out.append(path.duplicate())
		TYPE_ARRAY:
			if not (v as Array).is_empty():
				_paths((v as Array)[0], path + [0], out)
		TYPE_DICTIONARY:
			for k: Variant in (v as Dictionary).keys():
				_paths((v as Dictionary)[k], path + [k], out)


func _set_at(root_value: Variant, path: Array, value: Variant) -> void:
	var node: Variant = root_value
	for i in path.size() - 1:
		node = node[path[i]]
	node[path[path.size() - 1]] = value


func _initialize() -> void:
	OS.add_logger(catcher)
	var sim := CompanySim.new()
	sim.new_game(4242, 1, "Fuzz Co", 2)
	var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 99)
	for w in 120:
		bot.step(sim)
	while sim.has_pending_card():
		sim.resolve_card(bot.choose(sim))
	sim.queue_card("friday_push", {"subject": sim.staff.uids[sim.staff.count() - 1], "rival": -1})
	var base_text := SaveCodec.to_json(sim)
	var base: Dictionary = JSON.parse_string(base_text)
	var paths: Array = []
	_paths(base["sim"], [], paths)
	var refused := 0
	var loaded_clean := 0
	var broken := 0
	for path: Array in paths:
		for value: Variant in [-1, 1.0e9, 0.5]:
			var env: Dictionary = JSON.parse_string(base_text)
			_set_at(env["sim"], path, value)
			env.erase("exact")
			catcher.entries.clear()
			var res := SaveCodec.from_json(JSON.stringify(env))
			if not bool(res["ok"]):
				refused += 1
				continue
			var s: CompanySim = res["sim"]
			for k in 3:
				var guard := 0
				while s.has_pending_card() and guard < 8:
					s.resolve_card(0)
					guard += 1
				s.tick()
				s.valuation()
				s.runway_weeks()
				s.cost_breakdown()
			if catcher.entries.is_empty():
				loaded_clean += 1
			else:
				broken += 1
				print("BREAKS  %s = %s: %s" % ["/".join(path.map(func(p: Variant) -> String: return str(p))), str(value), catcher.entries[0]])
	print("numbers tried %d x 3 values: refused %d, loaded and played cleanly %d, loaded and raised engine errors %d" % [paths.size(), refused, loaded_clean, broken])
	OS.remove_logger(catcher)
	quit(0)
