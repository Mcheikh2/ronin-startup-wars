## Reviewer screenshots of the fixed build (verify agent, wave 1), in a real 1600 x 900 window.
## A balanced bot company that is still going at the end of year five is played week by week
## through the controller (main.advance_week, cards answered through the game screen); then the
## menu's CONTINUE is clicked with a hand-damaged autosave in place.
## Settings, records and saves go to <out>/userdata, never to the player's own files.
##
##   godot --path . --resolution 1600x900 -s res://tools/review/review_shots.gd -- --out=<abs folder>
extends SceneTree

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const SaveCodec := preload("res://src/sim/save_codec.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")
const Main := preload("res://src/game/main.gd")


class Catcher extends Logger:
	var entries := PackedStringArray()
	var lock := Mutex.new()
	func _log_error(function: String, file: String, line: int, code: String, rationale: String, _e: bool, error_type: int, _bt: Array[ScriptBacktrace]) -> void:
		lock.lock()
		entries.append("type %d: %s (%s:%d %s)" % [error_type, rationale if not rationale.is_empty() else code, file.get_file(), line, function])
		lock.unlock()
	func _log_message(_m: String, _e: bool) -> void:
		pass


var out_dir := ""
var main: Main
var catcher := Catcher.new()


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	OS.add_logger(catcher)
	_run.call_deferred()


func note(text: String) -> void:
	print("[review] ", text)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(shot_name: String) -> void:
	await frames(10)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	img.save_png(out_dir.path_join(shot_name + ".png"))
	note("shot %s (%dx%d)" % [shot_name, img.get_width(), img.get_height()])
	await frames(1)


func click_at(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.position = at
	move.global_position = at
	Input.parse_input_event(move)
	await frames(1)
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		Input.parse_input_event(ev)
		await frames(1)
	await frames(2)


func find_button(node: Node, part: String) -> Button:
	if node is Button and (node as Button).text.contains(part) and (node as Button).is_visible_in_tree():
		return node
	for c in node.get_children():
		var b := find_button(c, part)
		if b != null:
			return b
	return null


func _run() -> void:
	# A seed whose balanced company is still trading at week 260 (simulation only, no window work).
	var pick := -1
	for n in range(1, 400):
		var probe := CompanySim.new()
		probe.new_game(n, n % T.MARKETS.size(), "", n % T.TRAIT_COUNT)
		AutoPlayer.new(AutoPlayer.Policy.BALANCED, n).play(probe)
		if probe.outcome == CompanySim.Outcome.TIMEOUT and probe.arr() > 1.0e6:
			pick = n
			break
	note("seed with a five-year company: %d" % pick)

	var data := out_dir.path_join("userdata")
	DirAccess.make_dir_recursive_absolute(data.path_join("saves"))
	SaveCodec.save_dir = data.path_join("saves")
	main = Main.new()
	main.settings.path = data.path_join("settings.cfg")
	main.records.path = data.path_join("records.json")
	root.add_child(main)
	await frames(30)
	main.start_game(pick, pick % T.MARKETS.size(), "Five Year Plan Ltd", pick % T.TRAIT_COUNT, false)
	await frames(10)
	var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, pick)
	var autosave_text := ""
	var guard := 0
	while main.game() != null and guard < 2000:
		guard += 1
		var g = main.game()
		var answered := 0
		while g.card_open() and answered < 8:
			g.choose_card(bot.choose(main.sim))
			answered += 1
			await frames(1)
		if main.game() == null or main.sim.outcome != CompanySim.Outcome.NONE:
			break
		bot.act(main.sim)
		main.advance_week()
		if main.sim.week == 143 and FileAccess.file_exists(SaveCodec.slot_path("autosave")):
			autosave_text = FileAccess.get_file_as_string(SaveCodec.slot_path("autosave"))
		if main.sim.week == 182 and main.game() != null and not main.game().card_open():
			main.game().open_tab(2)
			await shot("review-team-week-182")
			main.game().open_tab(0)
		await frames(1)
	note("left the loop at week %d, screen %d, outcome %s, ARR %.0f" % [main.sim.week, main.screen_kind, CompanySim.OUTCOME_NAMES[main.sim.outcome], main.sim.arr()])
	if main.screen_kind == Main.Screen.END:
		await shot("review-final-edition-year-five")

	# Back on the menu with an autosave that was damaged by hand: an office the game does not have.
	main.show_menu()
	await frames(6)
	var parsed: Variant = JSON.parse_string(autosave_text)
	if parsed is Dictionary:
		var damaged: Dictionary = parsed
		(damaged["sim"] as Dictionary)["office_tier"] = 9
		damaged.erase("exact")
		var f := FileAccess.open(SaveCodec.slot_path("autosave"), FileAccess.WRITE)
		f.store_string(JSON.stringify(damaged, "\t"))
		f.close()
		main.show_menu()
		await frames(10)
		var cont := find_button(main.screen, "CONTINUE")
		note("menu offers CONTINUE: %s" % str(cont != null))
		if cont != null:
			await click_at(cont.get_global_rect().get_center())
			await frames(8)
			note("after the click: game started %s, load screen open %s" % [str(main.game() != null), str(main.top_overlay() != null)])
			await shot("review-continue-damaged-autosave")
	else:
		note("no autosave text was kept at week 143")
	note("engine errors and warnings during the run: %d" % catcher.entries.size())
	for e in catcher.entries:
		note("  " + e)
	main.audio.stop_all()
	await frames(5)
	quit(0)
