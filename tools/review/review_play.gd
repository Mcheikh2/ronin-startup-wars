## Reviewer playtest (verify agent, wave 1): one whole game in a real 1600 x 900 window, driven
## only by key and mouse events pushed through Input, the way the operating system delivers them.
## No CompanySim action is called directly: every decision is a key press or a click on a button.
## Card choices are the ones the balanced bot would pick, pressed as number keys.
## Settings, records and saves go to <out>/userdata, never to the player's own files.
##
##   godot --path . --resolution 1600x900 -s res://tools/review/review_play.gd -- --out=<abs folder>
##
## Run 1 (2026-12-25) clicked at canvas coordinates: once the interface size was 80% those clicks
## missed. Clicks now go through the window's final transform, so they land at any interface size.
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
var notes := PackedStringArray()
var shots := 0
var advisor: AutoPlayer


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.get_slice("=", 1)
	OS.add_logger(catcher)
	_play.call_deferred()


func note(text: String) -> void:
	notes.append(text)
	print("[review] ", text)


func frames(n: int) -> void:
	for i in n:
		await process_frame


func shot(shot_name: String) -> void:
	await frames(8)
	await RenderingServer.frame_post_draw
	var img := root.get_texture().get_image()
	var path := out_dir.path_join(shot_name + ".png")
	img.save_png(path)
	shots += 1
	note("shot %s (%dx%d)" % [shot_name, img.get_width(), img.get_height()])
	await frames(1)


func key(code: Key, text := "", ctrl := false) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = code
	down.keycode = code
	down.ctrl_pressed = ctrl
	down.pressed = true
	if not text.is_empty():
		down.unicode = text.unicode_at(0)
	Input.parse_input_event(down)
	await frames(2)
	var up := down.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	await frames(1)


func type_text(text: String) -> void:
	for ch in text:
		var code: Key = OS.find_keycode_from_string(ch.to_upper()) if ch != " " else KEY_SPACE
		await key(code, ch)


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


## Window coordinates of a point on the canvas (the interface size scales the canvas).
func to_window(p: Vector2) -> Vector2:
	return root.get_final_transform() * p


func click(c: Control) -> bool:
	if c == null:
		return false
	await click_at(to_window(c.get_global_rect().get_center()))
	return true


func find_button(node: Node, part: String, enabled_only := false) -> Button:
	if node is Button and (node as Button).text.contains(part) and (node as Button).is_visible_in_tree():
		if not enabled_only or not (node as Button).disabled:
			return node
	for c in node.get_children():
		var b := find_button(c, part, enabled_only)
		if b != null:
			return b
	return null


func find_kind(node: Node, cls: String) -> Array[Node]:
	var out: Array[Node] = []
	if node.is_class(cls) and (node as CanvasItem).is_visible_in_tree():
		out.append(node)
	for c in node.get_children():
		out.append_array(find_kind(c, cls))
	return out


func _play() -> void:
	var data := out_dir.path_join("userdata")
	DirAccess.make_dir_recursive_absolute(data.path_join("saves"))
	SaveCodec.save_dir = data.path_join("saves")
	main = Main.new()
	main.settings.path = data.path_join("settings.cfg")
	main.records.path = data.path_join("records.json")
	root.add_child(main)
	await frames(40)
	await shot("menu")

	# Menu -> setup with the mouse.
	await click(find_button(main.screen, "NEW COMPANY"))
	await frames(10)
	note("setup screen open: %s" % str(main.screen_kind == Main.Screen.SETUP))
	var edits := find_kind(main.screen, "LineEdit")
	await click(edits[0])
	await key(KEY_A, "", true)
	await type_text("Review Rig Ltd")
	await click(edits[1])
	await key(KEY_A, "", true)
	await type_text("31x337")
	note("name field '%s', seed field '%s' (typed 31x337: the letter must be refused)" % [(edits[0] as LineEdit).text, (edits[1] as LineEdit).text])
	var market_card := _button_with_label(main.screen, "AI PLATFORM")
	await click(market_card)
	var trait_card := _button_with_label(main.screen, "NIGHT OWL")
	await click(trait_card)
	await shot("setup")
	await click(find_button(main.screen, "START THE COMPANY"))
	await frames(12)
	if main.game() == null:
		note("FAIL: no game screen after START")
		return _finish()
	note("company '%s', seed %d, market %d, founder trait %d" % [main.sim.company_name, main.sim.seed_value, main.sim.market_index, main.sim.founder_trait])
	await shot("tutorial")
	var memos := 0
	while main.game().tutorial_open() and memos < 10:
		await key(KEY_ENTER)
		await frames(3)
		memos += 1
	note("memos closed with Enter at the start: %d" % memos)

	advisor = AutoPlayer.new(AutoPlayer.Policy.BALANCED, 31337)
	# Start the clock and go to the fastest speed with the keys.
	await key(KEY_SPACE)
	await key(KEY_EQUAL)
	await key(KEY_EQUAL)
	note("clock running: paused=%s speed=%d" % [str(main.paused), main.speed])

	var last_week := -1
	var card_shot := false
	var did_settings := false
	var did_save := false
	var did_board := false
	var saved_hash := ""
	var saved_week := -1
	var hires := 0
	var moves := 0
	var raises := 0
	var pay_raises := 0
	var launches := 0
	var cards := 0
	var started := Time.get_ticks_msec()
	while Time.get_ticks_msec() - started < 420000:
		await frames(1)
		var g = main.game()
		if g == null:
			break
		if g.card_open():
			if not card_shot:
				await shot("event-card")
				card_shot = true
			var pick := advisor.choose(main.sim)
			await key((KEY_1 + pick) as Key)
			cards += 1
			continue
		if g.tutorial_open():
			await key(KEY_ENTER)
			continue
		if main.sim.week == last_week:
			continue
		last_week = main.sim.week
		var w: int = main.sim.week
		# Decisions, only through keys and clicks.
		# Every count below is of actions that took effect, read back from the company afterwards.
		var lb := find_button(g, "LAUNCH  L", true)
		if lb != null:
			var version_before: String = main.sim.version_label()
			await key(KEY_L)
			if main.sim.version_label() != version_before:
				launches += 1
		if w % 4 == 2:
			await key(KEY_3)
			var hb := find_button(g, "HIRE", true)
			if hb != null and main.sim.runway_weeks() > 45.0 and main.sim.headcount() < main.sim.desks():
				var before: int = main.sim.headcount()
				await click(hb)
				if main.sim.headcount() > before:
					hires += 1
			var rb := find_button(g, "RAISE", true)
			if rb != null and w % 8 == 2 and main.sim.runway_weeks() > 60.0:
				var pay_before := _payroll()
				await click(rb)
				if _payroll() > pay_before:
					pay_raises += 1
			await key(KEY_1)
			var mv := find_button(g, "MOVE IN", true)
			if mv != null and main.sim.headcount() >= main.sim.desks() - 1 and main.sim.runway_weeks() > 40.0:
				var tier_before: int = main.sim.office_tier
				await click(mv)
				if main.sim.office_tier > tier_before:
					moves += 1
			if main.sim.launched and main.sim.runway_weeks() < 30.0 and main.sim.raising_weeks == 0:
				await key(KEY_5)
				var sb := find_button(g, "SELL 20%", true)
				if sb == null:
					sb = find_button(g, "SELL", true)
				if sb != null:
					await click(sb)
					if main.sim.raising_weeks > 0:
						raises += 1
				await key(KEY_1)
		if w == 30 and not did_settings:
			did_settings = true
			await _settings_round()
		if w == 44 and not did_save:
			did_save = true
			await key(KEY_SPACE)  # pause
			await key(KEY_F5)
			saved_hash = main.sim.state_hash()
			saved_week = main.sim.week
			for k in 3:
				await key(KEY_N)
				await frames(2)
				if main.game().card_open():
					await key((KEY_1 + advisor.choose(main.sim)) as Key)
			var moved: int = main.sim.week
			await key(KEY_F9)
			await frames(4)
			note("F5 in week %d, played to week %d, F9: back in week %d, same state hash: %s" % [saved_week, moved, main.sim.week, str(main.sim.state_hash() == saved_hash)])
			last_week = main.sim.week
			await key(KEY_SPACE)
			await key(KEY_EQUAL)
			await key(KEY_EQUAL)
		if w == 100:
			await key(KEY_3)
			await shot("team-tab")
		if w == 130 and not did_board:
			did_board = true
			await key(KEY_B)
			await shot("board-deck")
			await key(KEY_B)
	note("game loop left after %d s: week %d, outcome %s, ARR %.0f, team %d, office tier %d, rounds %d" % [int((Time.get_ticks_msec() - started) / 1000.0), main.sim.week if main.sim != null else -1, CompanySim.OUTCOME_NAMES[main.sim.outcome] if main.sim != null else "?", main.sim.arr() if main.sim != null else 0.0, main.sim.staff.count() if main.sim != null else 0, main.sim.office_tier if main.sim != null else 0, main.sim.rounds_done if main.sim != null else 0])
	note("through the UI, actions that took effect: %d launches by L, %d hires by click, %d pay raises by click, %d office moves by click, %d funding pitches started by click, %d cards answered by number key" % [launches, hires, pay_raises, moves, raises, cards])
	if main.screen_kind == Main.Screen.END:
		await shot("final-edition")
		await key(KEY_ESCAPE)
		await frames(10)
		await shot("menu-after")
		var recs: String = FileAccess.get_file_as_string(main.records.path)
		note("records.json after the game: %d bytes, games=%d" % [recs.length(), int(main.records.games)])
	_finish()


func _payroll() -> float:
	var total := 0.0
	for v in main.sim.staff.salary:
		total += v
	return total


func _button_with_label(node: Node, text: String) -> Button:
	if node is Button:
		for l in find_kind(node, "Label"):
			if (l as Label).text == text:
				return node
	for c in node.get_children():
		var b := _button_with_label(c, text)
		if b != null:
			return b
	return null


func _settings_round() -> void:
	await key(KEY_ESCAPE)
	await frames(4)
	note("Esc opened the pause menu: %s, clock paused: %s" % [str(main.top_overlay() != null), str(main.paused)])
	await shot("pause")
	await click(find_button(main.top_overlay(), "SETTINGS"))
	await frames(6)
	var panel := main.top_overlay()
	var sliders := find_kind(panel, "HSlider")
	# Click a quarter of the way along the master slider.
	var s0 := sliders[0] as HSlider
	var r := s0.get_global_rect()
	await click_at(to_window(Vector2(r.position.x + r.size.x * 0.25, r.get_center().y)))
	note("master volume after a click at 25%%: %.2f (slider %.2f)" % [main.settings.master, s0.value])
	# Interface size: open its list with a click, arrow keys to "90%", Enter. The rest of the game
	# is played at 90%, so every later click also tests the scaled interface.
	var options := find_kind(panel, "OptionButton")
	var size_option := options[options.size() - 1] as OptionButton
	await click(size_option)
	await frames(4)
	var popup := size_option.get_popup()
	note("interface size list open after the click: %s" % str(popup.visible))
	var guard := 0
	while popup.visible and popup.get_focused_item() != 1 and guard < 8:
		await key(KEY_DOWN)
		guard += 1
	await key(KEY_ENTER)
	await frames(6)
	note("interface size after arrow keys + Enter in its list: %.2f (window content scale %.2f)" % [main.settings.ui_scale, root.content_scale_factor])
	await shot("settings")
	await key(KEY_ESCAPE)
	await key(KEY_ESCAPE)
	await frames(6)
	await shot("game-at-90-percent")
	var cfg := ConfigFile.new()
	var err := cfg.load(main.settings.path)
	note("settings.cfg read back: err %d, master %.2f, ui_scale %.2f" % [err, float(cfg.get_value("audio", "master", -1.0)), float(cfg.get_value("display", "ui_scale", -1.0))])
	await key(KEY_SPACE)
	await key(KEY_EQUAL)
	await key(KEY_EQUAL)


func _finish() -> void:
	var errs := catcher.entries
	note("engine errors or warnings during the run: %d" % errs.size())
	for e in errs.slice(0, 12):
		note("  " + e)
	var f := FileAccess.open(out_dir.path_join("review_play.log"), FileAccess.WRITE)
	if f != null:
		f.store_string("\n".join(notes) + "\n")
		f.close()
	if main != null and is_instance_valid(main):
		main.audio.stop_all()
		main.queue_free()
	await frames(6)
	OS.remove_logger(catcher)
	quit(0)
