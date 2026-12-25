## UI smoke tests: the real game controller and screens, driven the way a player drives them.
## Buttons are pressed (their `pressed` signal, the same one a click or Enter fires), hotkeys go
## through the InputMap, cards are answered on the card. The runner fails a test on any engine or
## script error, so these also catch runtime errors in screens a headless run would not draw.
##
## Settings, records and save slots go to user://test_ui/, never to the player's own files.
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

const TEST_DIR := "user://test_ui"
const TEST_SAVES := "user://test_ui/saves"

var t  # the runner (a SceneTree)
var main: Main
var _orphans_before := 0


# --- Harness ----------------------------------------------------------------------------------------

func _open() -> void:
	_wipe()
	DirAccess.make_dir_recursive_absolute(TEST_SAVES)
	SaveCodec.save_dir = TEST_SAVES
	_orphans_before = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	main = Main.new()
	main.settings.path = TEST_DIR + "/settings.cfg"
	main.records.path = TEST_DIR + "/records.json"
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
	SaveCodec.save_dir = SaveCodec.DEFAULT_SAVE_DIR
	_wipe()
	var orphans := int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	t.eq(orphans, _orphans_before, "no nodes left outside the tree after the game is closed")


func _wipe() -> void:
	for dir_path: String in [TEST_SAVES, TEST_DIR]:
		var d := DirAccess.open(dir_path)
		if d == null:
			continue
		for f in d.get_files():
			d.remove(f)
	DirAccess.remove_absolute(TEST_SAVES)
	DirAccess.remove_absolute(TEST_DIR)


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
	await _press(_button(main.screen, "START THE COMPANY"))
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
		panel.scale_option.select(2)
		panel.scale_option.item_selected.emit(2)
		near(main.settings.ui_scale, 1.1, 0.001, "interface size option")
		near(t.root.content_scale_factor, 1.1, 0.001, "interface size applied to the window")
		var cfg := ConfigFile.new()
		t.eq(cfg.load(TEST_DIR + "/settings.cfg"), OK, "settings written to disk")
		near(float(cfg.get_value("audio", "master", -1.0)), 0.4, 0.001, "saved master volume")
		near(float(cfg.get_value("display", "ui_scale", -1.0)), 1.1, 0.001, "saved interface size")
		var bus := AudioServer.get_bus_index("Master")
		near(db_to_linear(AudioServer.get_bus_volume_db(bus)), 0.4, 0.01, "master bus volume applied")
	await _tap("rsw_menu")
	t.eq(main.overlay_count(), 0, "Esc closes settings")
	# A fresh controller reads the file back.
	var again := Main.new()
	again.settings.path = TEST_DIR + "/settings.cfg"
	again.settings.load_file()
	near(again.settings.master, 0.4, 0.001, "settings load on the next start")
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
	t.eq(main.records.games, 1, "the record counts the company")
	t.check(FileAccess.file_exists(TEST_DIR + "/records.json"), "records written")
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
		if guard % 40 == 0:
			await t.process_frame
	t.eq(main.screen_kind, Main.Screen.END, "a whole game ends on the final edition")
	t.check(main.sim.outcome != CompanySim.Outcome.NONE, "the company has an ending")
	t.check(main.sim.week > 52, "it lasted more than a year (week %d)" % main.sim.week)
	await _frames(2)
	await _press(_button(main.screen, "MAIN MENU"))
	t.eq(main.screen_kind, Main.Screen.MENU, "MAIN MENU from the end screen")
	t.check(not FileAccess.file_exists(SaveCodec.slot_path("autosave")), "a finished company leaves no autosave")
	await _close()


func near(actual: float, expected: float, tolerance: float, message: String) -> void:
	t.near(actual, expected, tolerance, message)
