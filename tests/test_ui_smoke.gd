## UI smoke tests: the real game controller and screens, driven the way a player drives them.
## Buttons are pressed (their `pressed` signal, the same one a click or Enter fires), hotkeys go
## through the InputMap, cards are answered on the card. One test sends real mouse and key events
## instead, so the path from the window to the game is covered too. The runner fails a test on any
## engine or script error, so these also catch runtime errors in screens a headless run would not
## draw.
##
## Settings, records, save slots and capture files go to test_ui/ in the run's scratch folder,
## never to the game's user folder, where a player's own files live.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")
const SaveCodec := preload("res://src/sim/save_codec.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const Main := preload("res://src/game/main.gd")
const GameScreen := preload("res://src/ui/game_screen.gd")
const SetupScreen := preload("res://src/ui/setup_screen.gd")
const BoardDeck := preload("res://src/ui/board_deck.gd")
const PauseMenu := preload("res://src/ui/pause_menu.gd")
const SettingsPanel := preload("res://src/ui/settings_panel.gd")
const SlotsPanel := preload("res://src/ui/slots_panel.gd")
const HelpPanel := preload("res://src/ui/help_panel.gd")
const EndScreen := preload("res://src/ui/end_screen.gd")
const Settings := preload("res://src/game/settings.gd")
const Scratch := preload("res://tests/scratch.gd")

var t  # the runner (a SceneTree)
var main: Main
var _orphans_before := 0


# --- Harness ----------------------------------------------------------------------------------------

## The game's files during a test: test_ui/ in the run's scratch folder.
func _dir() -> String:
	return str(t.scratch).path_join("test_ui")


func _saves() -> String:
	return _dir().path_join("saves")


func _open() -> void:
	_wipe()
	DirAccess.make_dir_recursive_absolute(_saves())
	SaveCodec.save_dir = _saves()
	_orphans_before = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	main = Main.new()
	main.settings.path = _dir() + "/settings.cfg"
	main.records.path = _dir() + "/records.json"
	main.capture_dir = _dir() + "/capture"
	t.root.add_child(main)
	await _frames(2)


func _close() -> void:
	if main != null and is_instance_valid(main):
		main.audio.stop_all()
		main.queue_free()
	main = null
	await _frames(3)
	# Stopped sounds are released by the audio server a few mix steps later.
	await t.create_timer(0.25).timeout
	t.root.content_scale_factor = 1.0
	t.root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_EXPAND
	SaveCodec.save_dir = SaveCodec.DEFAULT_SAVE_DIR
	_wipe()
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	t.eq(orphans, _orphans_before, "no nodes left outside the tree after the game is closed")


func _wipe() -> void:
	Scratch.remove_tree(_dir())


func _frames(n: int) -> void:
	for i in n:
		await t.process_frame


## Presses and releases a hotkey action across frames, the way a key press arrives.
func _tap(action: String) -> void:
	Input.action_press(action)
	await t.process_frame
	await t.process_frame
	Input.action_release(action)
	await t.process_frame


## A key press and release as the operating system delivers them: physical key events through
## Input, so the InputMap, the GUI focus and the controller all see them.
func _key(code: Key) -> void:
	var down := InputEventKey.new()
	down.physical_keycode = code
	down.keycode = code
	down.pressed = true
	Input.parse_input_event(down)
	Input.flush_buffered_events()
	await _frames(2)
	var up := down.duplicate() as InputEventKey
	up.pressed = false
	Input.parse_input_event(up)
	Input.flush_buffered_events()
	await _frames(1)


## A left click as the operating system delivers it: a press and a release over the button's
## centre, sent to the viewport, which finds the control under the pointer itself.
func _click(b: Button) -> void:
	t.check(b != null, "button to click exists")
	if b == null:
		return
	var at := b.get_global_rect().get_center()
	for down: bool in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
		ev.pressed = down
		ev.position = at
		ev.global_position = at
		b.get_viewport().push_input(ev, true)
		await _frames(1)
	await _frames(1)


## Presses a button the way a click or Enter does, then lets the frame run.
func _press(b: Button) -> void:
	t.check(b != null, "button exists")
	if b == null:
		return
	t.check(not b.disabled, "button '%s' is enabled" % b.text)
	b.pressed.emit()
	await _frames(2)


func _button(root: Node, text_part: String) -> Button:
	if root is Button and (root as Button).text.contains(text_part) and (root as Button).is_visible_in_tree():
		return root
	for child in root.get_children():
		var found := _button(child, text_part)
		if found != null:
			return found
	return null


func _buttons(root: Node, text_part: String, out: Array[Button]) -> void:
	if root is Button and (root as Button).text.contains(text_part):
		out.append(root as Button)
	for child in root.get_children():
		_buttons(child, text_part, out)


func _has_label(root: Node, text_part: String) -> bool:
	if root is Label and (root as Label).text.contains(text_part):
		return true
	for child in root.get_children():
		if _has_label(child, text_part):
			return true
	return false


func _game() -> GameScreen:
	return main.game()


## The furthest right any visible control of the game screen reached, and where. Content may
## run below the fold inside the tab's scroll box, but nothing may stick out on the right.
var _right_edge := 0.0
var _right_edge_at := ""
var _tab_overflow := 0.0
var _tab_overflow_at := ""


func _measure(where: String) -> void:
	var g := _game()
	if g == null:
		return
	var found := [0.0, ""]
	_max_right(g, found)
	if float(found[0]) > _right_edge:
		_right_edge = float(found[0])
		_right_edge_at = "%s, %s; widths: %s" % [where, found[1], _widths(g.get_child(0), 3)]
	var inside := [0.0, ""]
	_max_right(g._tab_body, inside)
	var over := float(inside[0]) - g._tab_scroll.get_global_rect().end.x
	if over > _tab_overflow:
		_tab_overflow = over
		_tab_overflow_at = "%s, %s" % [where, inside[1]]


## Minimum widths of a container's children, a few levels deep, to see who pushes.
func _widths(node: Node, depth: int) -> String:
	if not node is Control or depth <= 0:
		return ""
	var parts := PackedStringArray()
	for child in node.get_children():
		if child is Control and (child as Control).visible:
			var w := int((child as Control).get_combined_minimum_size().x)
			var inner := _widths(child, depth - 1)
			parts.append("%s %d%s" % [(child as Control).get_class().left(6), w, (" [" + inner + "]") if not inner.is_empty() else ""])
	return ", ".join(parts)


## Walks the visible controls; found = [furthest right edge, a description of that control].
func _max_right(node: Node, found: Array) -> void:
	if node is Control:
		var c := node as Control
		if not c.is_visible_in_tree():
			return
		var edge := c.get_global_rect().end.x
		if edge > float(found[0]) - 0.5 and edge > 1.0:
			var what := c.get_class()
			if c is Label:
				what += " '%s'" % (c as Label).text.left(40)
			elif c is Button:
				what += " '%s'" % (c as Button).text.left(40)
			var parent := c.get_parent()
			if parent != null:
				for sibling in parent.get_children():
					if sibling is Label:
						what += " next to '%s'" % (sibling as Label).text.left(40)
						break
			var g := _game()
			if g != null:
				what += " at %s (rect %s, min %s)" % [str(g.get_path_to(c)), str(c.get_global_rect()), str(c.get_combined_minimum_size())]
			found[0] = edge
			found[1] = what
	for child in node.get_children():
		_max_right(child, found)


func _check_fits() -> void:
	var width := float(ProjectSettings.get_setting("display/window/size/viewport_width"))
	t.check(_right_edge <= width + 1.0, "the game screen fits the %d px canvas (reached %d px at %s)" % [int(width), int(_right_edge), _right_edge_at])
	t.check(_tab_overflow <= 0.5, "tab content stays inside its column (%d px too wide at %s)" % [int(_tab_overflow), _tab_overflow_at])


## The top bar must always show the company's real numbers.
func _check_top_bar(where: String) -> void:
	var g := _game()
	if g == null:
		t.check(false, "game screen exists (%s)" % where)
		return
	t.eq(g._date.text, Fmt.date(main.sim.week), "date in the top bar (%s)" % where)
	t.eq(g._cash.text, Fmt.money(main.sim.cash), "cash in the top bar (%s)" % where)


# --- Tests -----------------------------------------------------------------------------------------

func test_menu_setup_and_tutorial() -> void:
	await _open()
	t.eq(main.screen_kind, Main.Screen.MENU, "starts on the main menu")
	t.check(_button(main.screen, "CONTINUE") == null, "no CONTINUE without an autosave")
	await _press(_button(main.screen, "NEW COMPANY"))
	t.eq(main.screen_kind, Main.Screen.SETUP, "NEW COMPANY opens the setup screen")
	var setup: SetupScreen = main.screen
	setup.set_choices("Smoke Test Co", 1, T.Trait.MENTOR, 4242, true)
	var previewed := setup._founder_name.text
	t.check(not previewed.is_empty(), "the setup screen previews the founder")
	setup.set_choices("Smoke Test Co", 1, T.Trait.MENTOR, 4243, true)
	t.check(setup._founder_name.text != previewed, "another seed, another founder")
	setup.set_choices("Smoke Test Co", 1, T.Trait.MENTOR, 4242, true)
	await _press(_button(main.screen, "START THE COMPANY"))
	t.eq(main.sim.staff.names[0].to_upper(), previewed, "the preview showed the founder this seed made")
	t.eq(main.screen_kind, Main.Screen.GAME, "START opens the game")
	t.eq(main.sim.company_name, "Smoke Test Co", "company name from the form")
	t.eq(main.sim.seed_value, 4242, "seed from the form")
	t.eq(main.sim.market_index, 1, "market from the form")
	t.eq(main.sim.founder_trait, T.Trait.MENTOR, "founder trait from the form")
	var g := _game()
	t.check(g.tutorial_open(), "the first memo is open at week 0")
	await _tap("rsw_step")
	t.eq(main.sim.week, 0, "time does not move while a memo is open")
	var memos := 0
	while g.tutorial_open() and memos < 12:
		await _tap("rsw_confirm")
		memos += 1
	t.eq(memos, 6, "six intro memos, each closed with Enter")
	t.check(not g.tutorial_open(), "memos closed")
	await _tap("rsw_step")
	t.eq(main.sim.week, 1, "N steps one week once the memos are read")
	_check_top_bar("after the first week")
	await _tap("rsw_menu")
	t.check(main.top_overlay() is PauseMenu, "Esc pauses the game")
	await _press(_button(main.top_overlay(), "QUIT TO MENU"))
	t.eq(main.screen_kind, Main.Screen.MENU, "QUIT TO MENU returns to the menu")
	t.check(FileAccess.file_exists(SaveCodec.slot_path("autosave")), "leaving a game autosaves it")
	await _press(_button(main.screen, "CONTINUE"))
	t.eq(main.screen_kind, Main.Screen.GAME, "CONTINUE loads the autosave")
	t.eq(main.sim.week, 1, "the autosave is the week we left")
	t.eq(main.sim.company_name, "Smoke Test Co", "the autosave is our company")
	await _close()


func test_hotkeys_drive_the_game() -> void:
	await _open()
	main.start_game(77, 0, "Hotkey Co", T.Trait.NIGHT_OWL, false)
	await _frames(2)
	var g := _game()
	t.check(not g.tutorial_open(), "no memos when the tutorial is off")
	for k in 7:
		await _tap("rsw_tab_%d" % (k + 1))
		t.eq(g.tab_index, k, "key %d opens tab %d" % [k + 1, k + 1])
		t.check(g._tab_body.get_child_count() > 0, "tab %d has content" % (k + 1))
	await _tap("rsw_step")
	await _tap("rsw_step")
	t.eq(main.sim.week, 2, "N twice: two weeks")
	t.check(main.paused, "stepping leaves the clock paused")
	await _tap("rsw_pause")
	t.check(not main.paused, "Space starts the clock")
	await _tap("rsw_pause")
	t.check(main.paused, "Space stops the clock")
	await _tap("rsw_faster")
	t.eq(main.speed, 2, "+ speeds up")
	await _tap("rsw_slower")
	t.eq(main.speed, 1, "- slows down")
	await _tap("rsw_pause")
	t.check(main.paused, "paused again")
	await _tap("rsw_board")
	t.check(main.top_overlay() is BoardDeck, "B opens the board deck")
	await _tap("rsw_board")
	t.eq(main.overlay_count(), 0, "B closes it")
	await _tap("rsw_help")
	t.check(main.top_overlay() is HelpPanel, "F1 opens the controls")
	await _tap("rsw_menu")
	t.eq(main.overlay_count(), 0, "Esc closes the controls")
	await _tap("rsw_menu")
	t.check(main.top_overlay() is PauseMenu, "Esc opens the pause menu")
	await _tap("rsw_step")
	t.eq(main.sim.week, 2, "no week passes behind the pause menu")
	await _tap("rsw_menu")
	t.eq(main.overlay_count(), 0, "Esc resumes")
	# Quick save and quick load.
	await _tap("rsw_quicksave")
	t.check(FileAccess.file_exists(SaveCodec.slot_path("slot_1")), "F5 writes slot 1")
	var saved_hash: String = main.sim.state_hash()
	await _tap("rsw_step")
	t.eq(main.sim.week, 3, "a week after saving")
	await _tap("rsw_quickload")
	t.eq(main.sim.week, 2, "F9 brings back the saved week")
	t.eq(main.sim.state_hash(), saved_hash, "F9 brings back the exact company")
	# The clock runs on its own at top speed.
	g = _game()
	main.set_speed(3)
	var waited := 0
	while main.sim.week < 4 and waited < 600:
		if g.card_open():
			await _tap("rsw_tab_1")
		await t.process_frame
		waited += 1
	t.check(main.sim.week >= 4, "the running clock advances weeks (week %d)" % main.sim.week)
	await _tap("rsw_pause")
	t.check(main.paused, "Space pauses the running clock")
	_check_top_bar("after running")
	await _close()


## The other tests press buttons through their signal and keys through the InputMap. This one sends
## the events a mouse and a keyboard produce, so the whole path from the window to the game is used.
func test_real_mouse_clicks_and_key_presses_reach_the_game() -> void:
	await _open()
	await _click(_button(main.screen, "NEW COMPANY"))
	t.eq(main.screen_kind, Main.Screen.SETUP, "a mouse click on NEW COMPANY opens the setup screen")
	if main.screen_kind != Main.Screen.SETUP:
		await _close()
		return
	var setup: SetupScreen = main.screen
	setup.set_choices("Click Co", 0, T.Trait.MENTOR, 99, false)
	await _click(_button(main.screen, "START THE COMPANY"))
	t.eq(main.screen_kind, Main.Screen.GAME, "a click on START THE COMPANY opens the game")
	if main.screen_kind != Main.Screen.GAME:
		await _close()
		return
	t.eq(main.sim.company_name, "Click Co", "the clicked start used the form")
	await _key(KEY_3)
	t.eq(_game().tab_index, 2, "the 3 key opens the third tab")
	await _key(KEY_N)
	t.eq(main.sim.week, 1, "the N key steps one week")
	await _key(KEY_SPACE)
	t.check(not main.paused, "the space bar starts the clock")
	await _key(KEY_SPACE)
	t.check(main.paused, "the space bar stops it again")
	var week := main.sim.week
	await _key(KEY_ESCAPE)
	t.check(main.top_overlay() is PauseMenu, "the Esc key opens the pause menu")
	await _click(_button(main.top_overlay(), "RESUME"))
	t.eq(main.overlay_count(), 0, "a click on RESUME closes it")
	await _key(KEY_B)
	t.check(main.top_overlay() is BoardDeck, "the B key opens the board deck")
	await _key(KEY_ESCAPE)
	t.eq(main.overlay_count(), 0, "Esc closes the board deck")
	t.eq(main.sim.week, week, "no week passed while the menus were open")
	await _close()


## Every kind of button in the tabs and under the work split, pressed the way a click presses it,
## changes the company the way its label says.
func test_tab_and_work_buttons_change_the_company() -> void:
	await _open()
	main.start_game(31, 0, "Button Co", T.Trait.MENTOR, false)
	await _frames(2)
	var g := _game()
	var company := main.sim
	# Under the office: the work split presets and the hours.
	await _press(_button(g, "SHIP IT"))
	near(company.split[CompanySim.SPLIT_FEATURES], 0.85, 0.001, "SHIP IT puts most of the time on features")
	await _press(_button(g, "CRUNCH"))
	t.eq(company.crunch, 2, "CRUNCH sets crunch hours")
	await _press(_button(g, "NORMAL"))
	t.eq(company.crunch, 1, "NORMAL sets normal hours again")
	# 3 Team: a job ad, a hire, a raise, time off, letting go.
	g.open_tab(2)
	await _frames(1)
	var cash := company.cash
	await _press(_button(g._tab_body, "POST A JOB AD"))
	near(company.cash, cash - T.JOB_AD_COST, 0.01, "a job ad costs what its button says")
	await _press(_button(g._tab_body, "HIRE"))
	t.eq(company.staff.count(), 2, "HIRE adds the candidate to the team")
	var salary := company.staff.salary[1]
	await _press(_button(g._tab_body, "RAISE"))
	t.check(company.staff.salary[1] > salary, "RAISE pays the new hire more")
	await _press(_button(g._tab_body, "REST"))
	t.check(company.staff.leave[1] > 0, "REST sends them on time off")
	await _press(_button(g._tab_body, "LET GO"))
	t.eq(company.staff.count(), 2, "the first LET GO only asks")
	await _press(_button(g._tab_body, "SURE? LET GO"))
	t.eq(company.staff.count(), 1, "SURE? LET GO lets them go")
	# 1 Company: a bigger office.
	g.open_tab(0)
	await _frames(1)
	await _press(_button(g._tab_body, "MOVE IN"))
	t.eq(company.office_tier, 1, "MOVE IN moves to the next office")
	# 5 Money: a pre-seed round.
	g.open_tab(4)
	await _frames(1)
	await _press(_button(g._tab_body, "SELL 10%"))
	t.check(company.raising_weeks > 0, "SELL 10% starts pitching a round")
	# 6 Ops: servers, agents, tokens.
	g.open_tab(5)
	await _frames(1)
	await _press(_button(g._tab_body, "LEAN"))
	t.eq(company.server_plan, 0, "LEAN picks the lean server plan")
	await _press(_button(g._tab_body, "PAIR"))
	t.eq(company.agent_tier, 1, "PAIR picks the middle autonomy")
	await _press(_button(g._tab_body, "+"))
	t.eq(company.agent_seats, 1, "+ adds an agent seat")
	await _press(_button(g._tab_body, "10M"))
	t.eq(company.token_budget_step, 1, "10M picks a budget of 10M tokens a month")
	var auto := _button(g._tab_body, "Auto top-up") as CheckBox
	t.check(auto != null, "the auto top-up box exists")
	if auto != null:
		auto.button_pressed = true
		await _frames(2)
		t.check(company.auto_topup, "ticking the box turns auto top-up on")
	# Play to the first launch with the +1 WEEK button, answering any card on the card.
	var guard := 0
	while not company.can_launch().is_empty() and guard < 80 and company.outcome == CompanySim.Outcome.NONE:
		guard += 1
		if g.card_open():
			await _tap("rsw_tab_1")
			continue
		await _press(_button(g, "+1 WEEK"))
	t.check(company.can_launch().is_empty(), "enough features for a first launch by week %d" % company.week)
	while g.card_open() and guard < 100:
		guard += 1
		await _tap("rsw_tab_1")
	await _press(g._launch_button)
	t.eq(company.launches, 1, "the LAUNCH button launches")
	# 4 Market, now that there is something to sell: a price, the budget, a campaign.
	g.open_tab(3)
	await _frames(1)
	var plus: Array[Button] = []
	_buttons(g._tab_body, "+", plus)
	t.check(plus.size() >= 4, "three price buttons and the budget button")
	if plus.size() >= 4:
		var step := company.price_step[0]
		await _press(plus[0])
		t.eq(company.price_step[0], step + 1, "+ raises the indie price one step")
		plus.clear()
		_buttons(g._tab_body, "+", plus)
		await _press(plus[3])
		t.eq(company.marketing_step, 1, "+ raises the marketing budget one step")
	await _press(_button(g._tab_body, "START"))
	t.eq(company.campaign_ids.size(), 1, "START runs a campaign")
	t.check(main.sim == company, "still the same company")
	await _close()


func test_bot_plays_through_the_screen() -> void:
	await _open()
	main.start_game(2024, 0, "Bot Co", T.Trait.COWBOY, false)
	await _frames(2)
	var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 5)
	var keyed_launch := false
	var cards := 0
	var guard := 0
	while main.sim != null and main.sim.week < 90 and main.sim.outcome == CompanySim.Outcome.NONE and guard < 400:
		guard += 1
		var g := _game()
		if g.card_open():
			cards += 1
			await _tap("rsw_tab_%d" % (bot.choose(main.sim) + 1))
			continue
		if not keyed_launch and main.sim.can_launch().is_empty():
			await _tap("rsw_launch")
			keyed_launch = true
			t.eq(main.sim.launches, 1, "L launches the product")
			t.check(main.sim.launched, "the product is on sale after L")
		bot.act(main.sim)
		g.refresh()
		if main.sim.week % 9 == 0:
			await _tap("rsw_tab_%d" % (int(main.sim.week / 9.0) % 7 + 1))
		await _tap("rsw_step")
	t.check(guard < 400, "the session did not stall")
	t.check(main.sim.week >= 90 or main.sim.outcome != CompanySim.Outcome.NONE, "ninety weeks played (week %d)" % main.sim.week)
	t.check(keyed_launch, "the first launch came from the L key")
	t.check(cards >= 3, "event cards were answered on the card (%d)" % cards)
	t.check(main.sim.staff.count() >= 3, "the bot hired through the same actions (%d people)" % main.sim.staff.count())
	if main.screen_kind == Main.Screen.GAME:
		# The ninetieth week may end on a card; the board deck waits until it is answered.
		var left_open := 0
		while _game().card_open() and left_open < 10:
			await _tap("rsw_tab_%d" % (bot.choose(main.sim) + 1))
			left_open += 1
		_check_top_bar("after ninety weeks")
		for k in 7:
			_game().open_tab(k)
			await t.process_frame
		await _tap("rsw_board")
		t.check(main.top_overlay() is BoardDeck, "board deck opens late in the game")
		await _frames(2)
		await _tap("rsw_board")
	await _close()


func test_settings_saved_and_applied() -> void:
	await _open()
	await _press(_button(main.screen, "SETTINGS"))
	var panel := main.top_overlay() as SettingsPanel
	t.check(panel != null, "SETTINGS opens the settings panel")
	if panel != null:
		panel.master_slider.value = 40.0
		near(main.settings.master, 0.4, 0.001, "the master slider sets the volume")
		panel.scale_option.select(0)
		panel.scale_option.item_selected.emit(0)
		near(main.settings.ui_scale, 0.8, 0.001, "interface size option")
		near(t.root.content_scale_factor, 0.8, 0.001, "interface size applied to the window")
		var cfg := ConfigFile.new()
		t.eq(cfg.load(_dir() + "/settings.cfg"), OK, "settings written to disk")
		near(float(cfg.get_value("audio", "master", -1.0)), 0.4, 0.001, "saved master volume")
		near(float(cfg.get_value("display", "ui_scale", -1.0)), 0.8, 0.001, "saved interface size")
		var bus := AudioServer.get_bus_index("Master")
		near(db_to_linear(AudioServer.get_bus_volume_db(bus)), 0.4, 0.01, "master bus volume applied")
	await _tap("rsw_menu")
	t.eq(main.overlay_count(), 0, "Esc closes settings")
	# A fresh controller reads the file back.
	var again := Main.new()
	again.settings.path = _dir() + "/settings.cfg"
	again.settings.load_file()
	near(again.settings.master, 0.4, 0.001, "settings load on the next start")
	again.free()
	await _close()


## Added in wave 3: the music and effects sliders, which the review listed as never exercised (the
## tests only moved the master slider).
func test_music_and_effects_sliders_set_their_buses() -> void:
	await _open()
	await _press(_button(main.screen, "SETTINGS"))
	var panel := main.top_overlay() as SettingsPanel
	t.check(panel != null, "SETTINGS opens the settings panel")
	if panel == null:
		await _close()
		return
	var sliders: Array[Node] = panel.find_children("*", "HSlider", true, false)
	t.eq(sliders.size(), 3, "three volume sliders: master, music, effects")
	if sliders.size() == 3:
		t.check(sliders[0] == panel.master_slider, "the first is the master slider")
		var music := sliders[1] as HSlider
		var effects := sliders[2] as HSlider
		music.value = 25.0
		near(main.settings.music, 0.25, 0.001, "the music slider sets the music volume")
		near(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))), 0.25, 0.01, "and the Music bus plays at that volume")
		effects.value = 60.0
		near(main.settings.sfx, 0.6, 0.001, "the effects slider sets the effects volume")
		near(db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))), 0.6, 0.01, "and the SFX bus plays at that volume")
		t.check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music at 25% is not muted")
		music.value = 0.0
		t.check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music at 0% is muted")
		near(main.settings.master, 0.8, 0.001, "the master volume did not move")
		var cfg := ConfigFile.new()
		t.eq(cfg.load(_dir() + "/settings.cfg"), OK, "settings written to disk")
		near(float(cfg.get_value("audio", "music", -1.0)), 0.0, 0.001, "saved music volume")
		near(float(cfg.get_value("audio", "sfx", -1.0)), 0.6, 0.001, "saved effects volume")
	await _tap("rsw_menu")
	var again := Main.new()
	again.settings.path = _dir() + "/settings.cfg"
	again.settings.load_file()
	near(again.settings.sfx, 0.6, 0.001, "the effects volume loads on the next start")
	near(again.settings.music, 0.0, 0.001, "and so does the music volume")
	again.free()
	await _close()


func test_save_and_load_through_the_slots() -> void:
	await _open()
	main.start_game(31, 2, "Slot Co", T.Trait.PERFECTIONIST, false)
	await _frames(2)
	for i in 5:
		main.step_week()
		if _game().card_open():
			_game().choose_card(0)
	var week_saved: int = main.sim.week
	var saved_hash: String = main.sim.state_hash()
	await _tap("rsw_menu")
	await _press(_button(main.top_overlay(), "SAVE GAME"))
	var slots := main.top_overlay() as SlotsPanel
	t.check(slots != null and slots.saving, "SAVE GAME opens the slots to save")
	var save_buttons: Array[Button] = []
	_buttons(main.top_overlay(), "SAVE HERE", save_buttons)
	t.eq(save_buttons.size(), 3, "three slots to save into")
	await _press(save_buttons[1])
	t.check(FileAccess.file_exists(SaveCodec.slot_path("slot_2")), "SAVE HERE writes slot 2")
	t.check(_has_label(main.top_overlay(), "Slot Co"), "the slot now shows the company")
	await _tap("rsw_menu")
	await _tap("rsw_menu")
	t.eq(main.overlay_count(), 0, "Esc twice back to the game")
	for i in 3:
		main.step_week()
		if _game().card_open():
			_game().choose_card(0)
	t.check(main.sim.week > week_saved, "time moved on after saving")
	await _tap("rsw_menu")
	await _press(_button(main.top_overlay(), "LOAD GAME"))
	var load_buttons: Array[Button] = []
	_buttons(main.top_overlay(), "LOAD", load_buttons)
	var enabled: Array[Button] = []
	for b in load_buttons:
		if not b.disabled and b.text == "LOAD":
			enabled.append(b)
	t.eq(enabled.size(), 1, "only the filled slot can be loaded")
	if enabled.size() == 1:
		await _press(enabled[0])
	t.eq(main.overlay_count(), 0, "loading closes the menus")
	t.eq(main.sim.week, week_saved, "the saved week is back")
	t.eq(main.sim.state_hash(), saved_hash, "the saved company is back, exactly")
	_check_top_bar("after loading")
	await _close()


## Found in review: CONTINUE on a damaged autosave did nothing at all. It now opens the load
## screen and says what is wrong.
func test_continue_with_a_damaged_autosave_says_why() -> void:
	await _open()
	var sim := CompanySim.new()
	sim.new_game(5, 0, "Damaged Co", T.Trait.MENTOR)
	var data: Dictionary = JSON.parse_string(SaveCodec.to_json(sim))
	(data["sim"] as Dictionary)["market_index"] = 99
	data.erase("exact")
	var f := FileAccess.open(SaveCodec.slot_path("autosave"), FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	main.show_menu()
	await _frames(2)
	var cont := _button(main.screen, "CONTINUE")
	t.check(cont != null, "the menu offers to continue the autosave")
	await _press(cont)
	t.check(main.sim == null and main.screen_kind == Main.Screen.MENU, "a damaged autosave starts no game")
	var slots := main.top_overlay() as SlotsPanel
	t.check(slots != null and not slots.saving, "CONTINUE opens the load screen instead")
	t.check(slots != null and _has_label(slots, "market_index"), "and the load screen says what is wrong")
	await _close()


func test_ending_records_and_replay() -> void:
	await _open()
	main.start_game(9, 1, "Doomed Co", T.Trait.HYPE_MACHINE, false)
	await _frames(2)
	main.sim.cash = -5.0e6
	main.step_week()
	await _frames(2)
	t.eq(main.sim.outcome, CompanySim.Outcome.BANKRUPT, "no cash: bankrupt")
	t.eq(main.screen_kind, Main.Screen.END, "the final edition shows")
	t.check(_has_label(main.screen, "BANKRUPT"), "the verdict says bankrupt")
	var road := (main.screen as EndScreen).milestones()
	t.check(road.size() >= 2, "the road has the founding and the end")
	if road.size() >= 2:
		t.eq(str(road[0]["text"]), "FOUNDED AT A KITCHEN TABLE", "the road starts at the kitchen table")
		t.check(str(road[road.size() - 1]["text"]).begins_with("RUNS OUT OF MONEY"), "the road ends with the money running out")
	t.check(_has_label(main.screen, "THE ROAD HERE"), "the verdict block shows the road")
	t.eq(main.records.games, 1, "the record counts the company")
	t.check(FileAccess.file_exists(_dir() + "/records.json"), "records written")
	await _press(_button(main.screen, "BOARD DECK"))
	t.check(main.top_overlay() is BoardDeck, "the board deck opens from the end screen")
	await _tap("rsw_menu")
	t.eq(main.overlay_count(), 0, "Esc closes it")
	await _press(_button(main.screen, "SAME SEED, SAME MARKET"))
	t.eq(main.screen_kind, Main.Screen.GAME, "replay starts a new game")
	t.eq(main.sim.seed_value, 9, "same seed")
	t.eq(main.sim.market_index, 1, "same market")
	t.eq(main.sim.week, 0, "from week 0")
	await _tap("rsw_menu")
	await _press(_button(main.top_overlay(), "QUIT TO MENU"))
	t.eq(main.screen_kind, Main.Screen.MENU, "back on the menu")
	t.check(_has_label(main.screen, "1 COMPANY FOUNDED"), "the menu shows the record")
	await _close()


## At the fast speeds the weekly refresh rebuilds the open tab at most once a second; pausing
## catches it up at once, and clicks always rebuild it.
func test_fast_clock_rebuilds_the_tab_at_most_once_a_second() -> void:
	await _open()
	main.start_game(61, 0, "Throttle Co", T.Trait.MENTOR, false)
	await _frames(2)
	var g := _game()
	g.open_tab(2)
	main.speed = 3
	main.paused = false
	main.advance_week()
	t.check(g._tab_dirty, "a week at the fastest speed right after a rebuild waits for the next slot")
	t.eq(g._date.text, Fmt.date(main.sim.week), "the top bar is never held back")
	main.paused = true
	await _frames(1)
	t.check(not g._tab_dirty, "pausing rebuilds the waiting tab at once")
	main.speed = 1
	main.paused = false
	main.advance_week()
	t.check(not g._tab_dirty, "at normal speed every week rebuilds the tab")
	main.paused = true
	await _close()


## Added in review: at the fast speeds the team tab can be a second old. Its buttons must act on
## the person they show: before the fix, HIRE on a card hired whoever had taken the card's place
## when the candidates were replaced, and RAISE and REST went to the row's old index.
func test_buttons_on_a_waiting_tab_act_on_the_person_shown() -> void:
	await _open()
	main.start_game(777, 1, "Stale Tab Inc", T.Trait.PERFECTIONIST, false)
	await _frames(2)
	var g := _game()
	g.open_tab(2)
	await _frames(1)
	var hires: Array[Button] = []
	_buttons(g, "HIRE", hires)
	t.check(not hires.is_empty(), "the team tab shows candidates")
	if hires.is_empty():
		await _close()
		return
	var shown_name: String = main.sim.candidates.names[0]
	t.check(_has_label(hires[0].get_parent().get_parent(), shown_name), "the first card shows the first candidate")
	main.speed = 3
	main.paused = false
	while main.sim.week < T.CANDIDATE_REFRESH_WEEKS:
		main.advance_week()
	t.check(g._tab_dirty, "the tab is waiting for its next rebuild")
	t.check(main.sim.candidates.names[0] != shown_name, "the candidates were replaced while the tab waited")
	var team_before := main.sim.staff.count()
	hires[0].pressed.emit()
	await _frames(1)
	t.eq(main.sim.staff.count(), team_before, "nobody the card did not show is hired")
	# A hire from a fresh card, then a waiting tab whose rows moved: RAISE goes to the person shown.
	main.paused = true
	g.open_tab(2)
	hires.clear()
	_buttons(g, "HIRE", hires)
	hires[0].pressed.emit()
	await _frames(1)
	t.eq(main.sim.staff.count(), team_before + 1, "a hire from a fresh card works")
	var hired_uid: int = main.sim.staff.uids[1]
	g.open_tab(2)
	await _frames(1)
	var raises: Array[Button] = []
	_buttons(g, "RAISE", raises)
	main.sim.staff.remove_at(1)
	main.sim.staff.add(hired_uid + 50, "Someone Else", T.ROLE_ENGINEER, T.Trait.MENTOR, 0.5, 90000.0, 1)
	var other_salary: float = main.sim.staff.salary[1]
	raises[0].pressed.emit()
	await _frames(1)
	t.eq(main.sim.staff.salary[1], other_salary, "RAISE on a row whose person has gone raises nobody else")
	main.paused = true
	await _close()


## Added in wave 3: the team and news tabs keep their rows from week to week and change only what
## changed. Building them again every time cost 70 to 80 ms plus a 28 ms layout frame for a
## 28-person team, a hitch once a second at the fast speeds (docs/PERFORMANCE.md).
func test_team_and_news_tabs_update_in_place() -> void:
	await _open()
	main.start_game(404, 1, "Steady Rows Ltd", T.Trait.MENTOR, false)
	await _frames(2)
	var g := _game()
	var sim := main.sim
	g.open_tab(2)
	await _frames(1)
	await _press(_button(g._tab_body, "HIRE"))
	t.eq(sim.staff.count(), 2, "a hire to have two rows")
	var founder_title := _label_with(g._tab_body, sim.staff.names[0])
	var hire_title := _label_with(g._tab_body, sim.staff.names[1])
	t.check(founder_title != null and hire_title != null, "the team tab shows both people")
	if founder_title == null or hire_title == null:
		await _close()
		return
	for k in 3:
		main.step_week()
		if g.card_open():
			g.choose_card(0)
	await _frames(2)
	t.check(is_instance_valid(founder_title) and founder_title.is_inside_tree(), "three weeks later the founder's row is the same row, not a new one")
	t.check(is_instance_valid(hire_title) and hire_title.is_inside_tree(), "and so is the new hire's")
	var rows: Dictionary = g.panels._team_rows
	t.eq(rows.size(), sim.staff.count(), "one row per person")
	for i in sim.staff.count():
		var row: Dictionary = rows.get(sim.staff.uids[i], {})
		t.check(not row.is_empty() and (row["card"] as Control).get_index() == i, "row %d is %s's, in team order" % [i, sim.staff.names[i]])
		if not row.is_empty():
			near(float(row["morale"].get("value")), clampf(sim.staff.morale[i] / 100.0, 0.0, 1.0), 0.0001, "%s's morale bar shows this week's morale" % sim.staff.names[i])
			near(float(row["burnout"].get("value")), clampf(sim.staff.burnout[i] / 100.0, 0.0, 1.0), 0.0001, "%s's burnout bar shows this week's burnout" % sim.staff.names[i])
	t.check(_has_label(g._tab_body, "%d OF %d DESKS" % [sim.headcount(), sim.desks()]), "the desk count is this week's")
	# A job ad brings new candidates: their cards are new, the people's rows stay.
	var first_candidate := sim.candidates.names[0] if sim.candidates.count() > 0 else ""
	await _press(_button(g._tab_body, "POST A JOB AD"))
	var hires: Array[Button] = []
	_buttons(g._tab_body, "HIRE", hires)
	t.eq(hires.size(), sim.candidates.count(), "a HIRE button for each new candidate")
	t.check(sim.candidates.count() == 0 or _has_label(g._tab_body, sim.candidates.names[0]), "the new candidates are shown")
	t.check(first_candidate.is_empty() or first_candidate == sim.candidates.names[0] or not _has_label(g._tab_body, first_candidate), "the replaced candidates are gone")
	t.check(is_instance_valid(founder_title) and founder_title.is_inside_tree(), "the founder's row is still the same row")
	# Letting someone go drops their row and keeps the others.
	await _press(_button(g._tab_body, "LET GO"))
	await _press(_button(g._tab_body, "SURE? LET GO"))
	t.eq(sim.staff.count(), 1, "the hire is let go")
	await _frames(1)
	t.check(not is_instance_valid(hire_title) or not hire_title.is_inside_tree(), "the row of the person let go is gone")
	t.check(is_instance_valid(founder_title) and founder_title.is_inside_tree(), "the founder's row stays")
	t.eq(rows.size(), 1, "one row left")
	# News: new headlines come in at the top, older rows stay, and at most 80 are shown.
	g.open_tab(6)
	await _frames(1)
	var newest_text := str(sim.news[sim.news.size() - 1]["text"])
	var newest := _label_with(g._tab_body, newest_text)
	t.check(newest != null, "the news tab shows the newest headline")
	for k in 90:
		sim.news.append({"week": sim.week, "text": "TEST HEADLINE %d" % k, "kind": "company"})
	main.step_week()
	if g.card_open():
		g.choose_card(0)
	await _frames(2)
	var shown := g._tab_body.get_child_count() - g.panels.NEWS_FIRST_ROW
	t.eq(shown, 80, "the news tab shows the newest 80 headlines")
	var top := _label_with(g._tab_body.get_child(g.panels.NEWS_FIRST_ROW), str(sim.news[sim.news.size() - 1]["text"]))
	t.check(top != null, "the newest headline is at the top")
	t.check(_label_with(g._tab_body, "TEST HEADLINE 89") != null and _label_with(g._tab_body, "TEST HEADLINE 9") == null, "older headlines beyond the 80 are dropped")
	t.check(newest == null or not is_instance_valid(newest) or not newest.is_inside_tree(), "the headline that fell off the end has no row left")
	await _close()


func _label_with(root: Node, text: String) -> Label:
	if root is Label and (root as Label).text == text:
		return root
	for child in root.get_children():
		var found := _label_with(child, text)
		if found != null:
			return found
	return null


## The screenshot tour never reads or writes the player's settings, records or saves, and ignores the mouse.
## (The test points the capture folder at its scratch folder, so it leaves the game's user folder alone.)
func test_capture_runs_keep_the_players_files() -> void:
	t.check(Main.CAPTURE_DIR.begins_with("user://") and Main.CAPTURE_DIR != "user://", "a capture run has a folder of its own in the game's user folder")
	t.check(not Main.CAPTURE_DIR.path_join("x").begins_with(SaveCodec.DEFAULT_SAVE_DIR + "/"), "apart from the player's saves")
	await _open()
	t.eq(main.capture_dir, _dir() + "/capture", "the test's capture folder is in its scratch folder")
	main._isolate_capture()
	t.check(main.settings.path.begins_with(main.capture_dir + "/"), "capture settings live in the capture folder")
	t.check(main.records.path.begins_with(main.capture_dir + "/"), "capture records live in the capture folder")
	t.check(SaveCodec.save_dir.begins_with(main.capture_dir + "/"), "capture saves live in the capture folder")
	t.check(main.settings.path != Settings.DEFAULT_PATH, "not the player's settings file")
	t.check(main.get_viewport().gui_disable_input, "the real mouse cannot hover the capture")
	t.check(DirAccess.dir_exists_absolute(SaveCodec.save_dir), "the capture save folder exists")
	main.get_viewport().gui_disable_input = false
	await _close()


## Every screen, at every interface size the settings offer, in a 16:9 window: nothing may reach
## past the right or the bottom edge. Content inside a scroll box may run below its fold.
func test_every_screen_fits_every_interface_size() -> void:
	await _open()
	t.root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	var late := CompanySim.new()
	late.new_game(2276, 0, "Fit Check Unlimited Holdings", T.Trait.COWBOY)
	var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 2276)
	while late.week < 170 and late.outcome == CompanySim.Outcome.NONE:
		bot.step(late)
	t.check(late.staff.count() > 15, "a big company to lay out (%d people)" % late.staff.count())
	for s: float in Settings.UI_SCALES:
		main.settings.ui_scale = s
		main.settings.apply_display(t.root)
		var at := " at %d%%" % roundi(s * 100.0)
		main.show_menu()
		await _fits("menu" + at)
		main.show_setup()
		await _fits("setup" + at)
		main.start_game(77, 1, "Memo Check", T.Trait.MENTOR, true)
		await _fits("first memo" + at)
		var copy := CompanySim.new()
		copy.from_dict(late.to_dict())
		if not copy.has_pending_card():
			copy.queue_card("friday_push", {"subject": copy.staff.uids[1], "rival": -1})
		main._begin(copy, false)
		await _fits("event card" + at)
		var answered := 0
		while main.sim.has_pending_card() and answered < 10:
			await _tap("rsw_tab_1")
			answered += 1
		t.check(not main.sim.has_pending_card(), "cards answered with the number keys")
		for k in GameScreen.TAB_NAMES.size():
			_game().open_tab(k)
			await _fits("tab %d%s" % [k + 1, at])
		main.open_board()
		await _fits("board deck" + at)
		main.close_all_overlays()
		main.open_pause()
		await _fits("pause menu" + at)
		main.open_settings()
		await _fits("settings" + at)
		main.close_all_overlays()
		main.open_slots(true)
		await _fits("save slots" + at)
		main.close_all_overlays()
		main.open_help()
		await _fits("help" + at)
		main.close_all_overlays()
		main.sim.cash = -5.0e6
		main.step_week()
		await _frames(1)
		t.eq(main.screen_kind, Main.Screen.END, "the final edition shows" + at)
		await _fits("final edition" + at)
	await _close()


## Checks that the visible controls stay inside the window's canvas.
func _fits(where: String) -> void:
	await _frames(3)
	var canvas: Vector2 = t.root.get_visible_rect().size
	var found := [0.0, "", 0.0, ""]
	_reach(main, found)
	t.check(float(found[0]) <= canvas.x + 1.0, "%s: fits the %d px width (reached %d px: %s)" % [where, int(canvas.x), int(found[0]), found[1]])
	t.check(float(found[2]) <= canvas.y + 1.0, "%s: fits the %d px height (reached %d px: %s)" % [where, int(canvas.y), int(found[2]), found[3]])


## found = [furthest right, what, furthest down, what]. Scroll boxes are measured, not their content.
func _reach(node: Node, found: Array) -> void:
	if node is Control:
		var c := node as Control
		if not c.is_visible_in_tree():
			return
		var r := c.get_global_rect()
		if r.size.x > 0.5 and r.size.y > 0.5:
			var what := c.get_class()
			if c is Label:
				what += " '%s'" % (c as Label).text.left(40)
			elif c is Button:
				what += " '%s'" % (c as Button).text.left(40)
			what += " %s" % str(r)
			if r.end.x > float(found[0]):
				found[0] = r.end.x
				found[1] = what
			if r.end.y > float(found[2]):
				found[2] = r.end.y
				found[3] = what
		if c is ScrollContainer:
			return
	for child in node.get_children():
		_reach(child, found)


func test_full_game_to_the_end_screen() -> void:
	await _open()
	main.start_game(3, 0, "Long Haul Co", T.Trait.PERFECTIONIST, false)
	await _frames(2)
	var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 3)
	var guard := 0
	while main.screen_kind == Main.Screen.GAME and guard < 2000:
		guard += 1
		var g := _game()
		if g.card_open():
			g.choose_card(bot.choose(main.sim))
			continue
		bot.act(main.sim)
		main.advance_week()
		if main.screen_kind == Main.Screen.GAME and main.sim.week % 6 == 0:
			_game().open_tab(int(main.sim.week / 6.0) % 7)
			await t.process_frame
			_measure("tab %d, week %d" % [_game().tab_index + 1, main.sim.week])
	t.eq(main.screen_kind, Main.Screen.END, "a whole game ends on the final edition")
	_check_fits()
	t.check(main.sim.outcome != CompanySim.Outcome.NONE, "the company has an ending")
	t.check(main.sim.week > 52, "it lasted more than a year (week %d)" % main.sim.week)
	await _frames(2)
	await _press(_button(main.screen, "MAIN MENU"))
	t.eq(main.screen_kind, Main.Screen.MENU, "MAIN MENU from the end screen")
	t.check(not FileAccess.file_exists(SaveCodec.slot_path("autosave")), "a finished company leaves no autosave")
	await _close()


## The screens only read the company: a game played through the controller, with every tab, the
## board deck and the cards drawn each week, ends in exactly the state of the same game played by
## the bot alone. (The screenshot tour relies on this to pick its seed headless.)
func test_screens_do_not_change_the_company() -> void:
	var plain := CompanySim.new()
	plain.new_game(515, 2, "Mirror Co", T.Trait.NIGHT_OWL)
	var plain_bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 515)
	while plain.week < 70 and plain.outcome == CompanySim.Outcome.NONE:
		plain_bot.step(plain)
	await _open()
	main.start_game(515, 2, "Mirror Co", T.Trait.NIGHT_OWL, false)
	await _frames(2)
	var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 515)
	var guard := 0
	while main.sim.week < plain.week and main.sim.outcome == CompanySim.Outcome.NONE and guard < 400:
		guard += 1
		_measure("tab %d, week %d" % [_game().tab_index + 1, main.sim.week])
		var g := _game()
		if g.card_open():
			g.choose_card(bot.choose(main.sim))
			await t.process_frame
			continue
		bot.act(main.sim)
		g.refresh()
		g.open_tab(main.sim.week % 7)
		if main.sim.week % 10 == 5:
			main.open_board()
			await _frames(2)
			main.close_overlay()
		main.advance_week()
		await t.process_frame
	t.eq(main.sim.week, plain.week, "both games reached the same week")
	t.eq(main.sim.state_hash(), plain.state_hash(), "the screens left the company exactly as the bot alone would")
	_check_fits()
	await _close()


func near(actual: float, expected: float, tolerance: float, message: String) -> void:
	t.near(actual, expected, tolerance, message)
