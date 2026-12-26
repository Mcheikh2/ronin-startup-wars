## The game controller: screens, the weekly clock, hotkeys, saving, settings and audio.
## The simulation (src/sim) knows nothing about any of this; every button and key ends in one of
## the CompanySim action functions, the same ones the bots and tests call.
extends Node

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const SaveCodec := preload("res://src/sim/save_codec.gd")
const Settings := preload("res://src/game/settings.gd")
const Records := preload("res://src/game/records.gd")
const ThemeKit := preload("res://src/ui/skin.gd")
const P := preload("res://src/ui/palette.gd")
const MenuScreen := preload("res://src/ui/menu_screen.gd")
const SetupScreen := preload("res://src/ui/setup_screen.gd")
const GameScreen := preload("res://src/ui/game_screen.gd")
const EndScreen := preload("res://src/ui/end_screen.gd")
const PauseMenu := preload("res://src/ui/pause_menu.gd")
const SettingsPanel := preload("res://src/ui/settings_panel.gd")
const SlotsPanel := preload("res://src/ui/slots_panel.gd")
const HelpPanel := preload("res://src/ui/help_panel.gd")
const BoardDeck := preload("res://src/ui/board_deck.gd")
const AudioBox := preload("res://src/audio/audio.gd")
const Tour := preload("res://src/game/tour.gd")

enum Screen { MENU, SETUP, GAME, END }

## Seconds per simulated week at speed 1, 2 and 3.
const WEEK_SECONDS := [0.0, 1.2, 0.6, 0.25]
## Settings, records and saves of a capture run (the studio screenshot tour), apart from the player's.
const CAPTURE_DIR := "user://capture"
const AUTOSAVE_EVERY := 13

const ACTIONS := {
	"rsw_pause": [KEY_SPACE],
	"rsw_step": [KEY_N, KEY_PERIOD],
	"rsw_faster": [KEY_EQUAL, KEY_KP_ADD, KEY_BRACKETRIGHT],
	"rsw_slower": [KEY_MINUS, KEY_KP_SUBTRACT, KEY_BRACKETLEFT],
	"rsw_tab_1": [KEY_1, KEY_KP_1], "rsw_tab_2": [KEY_2, KEY_KP_2], "rsw_tab_3": [KEY_3, KEY_KP_3],
	"rsw_tab_4": [KEY_4, KEY_KP_4], "rsw_tab_5": [KEY_5, KEY_KP_5], "rsw_tab_6": [KEY_6, KEY_KP_6],
	"rsw_tab_7": [KEY_7, KEY_KP_7],
	"rsw_launch": [KEY_L],
	"rsw_board": [KEY_B],
	"rsw_menu": [KEY_ESCAPE],
	"rsw_confirm": [KEY_ENTER, KEY_KP_ENTER],
	"rsw_help": [KEY_F1, KEY_H],
	"rsw_quicksave": [KEY_F5],
	"rsw_quickload": [KEY_F9],
}

var settings := Settings.new()
var records := Records.new()
var audio: AudioBox
var ui: Control
var screen_layer: Control
var overlay_layer: Control
var screen_kind: int = Screen.MENU
var screen: Control
var sim: CompanySim
var paused := true
var speed := 1
var capture_mode := false
## Folder of a capture run's files (CAPTURE_DIR); the tests point it at their scratch folder.
var capture_dir := CAPTURE_DIR
var _accum := 0.0
var _overlays: Array[Control] = []
var _last_news := 0
var _tour: Tour


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	register_actions()
	capture_mode = _capture_enabled()
	if capture_mode:
		_isolate_capture()
	else:
		settings.load_file()
	records.load_file()
	audio = AudioBox.new()
	add_child(audio)
	settings.apply_audio()
	if not capture_mode:
		settings.apply_display(get_window())
	ui = Control.new()
	ui.name = "UI"
	ui.theme = ThemeKit.theme()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(ui)
	var bg := ColorRect.new()
	bg.color = P.BONE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bg)
	screen_layer = Control.new()
	screen_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(screen_layer)
	overlay_layer = Control.new()
	overlay_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(overlay_layer)
	show_menu()
	if capture_mode:
		_tour = Tour.new()
		_tour.run.call_deferred(self)


func _capture_enabled() -> bool:
	var cap := get_node_or_null("/root/RoninCapture")
	return cap != null and bool(cap.get("enabled"))


## A capture run starts from empty files in user://capture/ so every run shows the same screens and
## the player's own settings, records and saves are never read or written. The tour drives the game
## through the input map; the real mouse is ignored, so a cursor resting on the window cannot hover
## a button or raise a tooltip in the screenshots.
func _isolate_capture() -> void:
	settings.path = capture_dir + "/settings.cfg"
	records.path = capture_dir + "/records.json"
	SaveCodec.save_dir = capture_dir + "/saves"
	for dir_path: String in [SaveCodec.save_dir, capture_dir]:
		var d := DirAccess.open(dir_path)
		if d != null:
			for f in d.get_files():
				d.remove(f)
	DirAccess.make_dir_recursive_absolute(SaveCodec.save_dir)
	get_viewport().gui_disable_input = true


static func register_actions() -> void:
	for action: String in ACTIONS.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		InputMap.action_erase_events(action)
		for key: int in ACTIONS[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = key as Key
			InputMap.action_add_event(action, ev)


# --- Screens ---------------------------------------------------------------------------------------

func _set_screen(node: Control, kind: int) -> void:
	close_all_overlays()
	if screen != null:
		screen.queue_free()
	screen = node
	screen_kind = kind
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	screen_layer.add_child(screen)


func show_menu() -> void:
	if sim != null and sim.outcome == CompanySim.Outcome.NONE and screen_kind == Screen.GAME and settings.autosave:
		autosave()
	sim = null
	paused = true
	var m := MenuScreen.new()
	m.main = self
	_set_screen(m, Screen.MENU)


func show_setup() -> void:
	var s := SetupScreen.new()
	s.main = self
	_set_screen(s, Screen.SETUP)


## Starts a new company. The setup screen and the tour both come through here.
func start_game(game_seed: int, market: int, company: String, founder_trait: int, tutorial: bool) -> void:
	var s := CompanySim.new()
	s.new_game(game_seed, market, company, founder_trait)
	_begin(s, tutorial)


func _begin(s: CompanySim, tutorial: bool) -> void:
	sim = s
	paused = true
	speed = 1
	_accum = 0.0
	_last_news = sim.news.size()
	var g := GameScreen.new()
	g.main = self
	g.sim = sim
	g.tutorial_enabled = tutorial
	_set_screen(g, Screen.GAME)
	g.refresh()
	if sim.has_pending_card():
		g.show_card()


func game() -> GameScreen:
	return screen as GameScreen if screen_kind == Screen.GAME else null


func show_end() -> void:
	records.add(sim)
	var e := EndScreen.new()
	e.main = self
	e.sim = sim
	_set_screen(e, Screen.END)
	audio.play("win" if sim.is_win() else "lose")
	if settings.autosave:
		DirAccess.remove_absolute(SaveCodec.slot_path("autosave"))


# --- The clock ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	_handle_keys()
	if screen_kind != Screen.GAME or sim == null:
		return
	var g := game()
	if paused or not _overlays.is_empty() or g.blocking() or not sim.can_tick():
		_accum = 0.0
		return
	_accum += delta
	if _accum >= WEEK_SECONDS[speed]:
		_accum = 0.0
		advance_week()


## One week of simulation, then the UI catches up: headlines, sounds, cards, the ending.
func advance_week() -> void:
	if sim == null or not sim.can_tick():
		return
	var cash_before := sim.cash
	var customers_before := sim.total_customers()
	sim.tick()
	var g := game()
	var fresh := sim.news.slice(_last_news)
	_last_news = sim.news.size()
	var sound := "tick"
	for item: Dictionary in fresh:
		match str(item["kind"]):
			"incident":
				sound = "alarm"
				g.office.flash()
				g.office.popup("INCIDENT", P.ORANGE, "incident")
			"money":
				if sim.cash > cash_before + 50000.0:
					sound = "cash"
	var gained := sim.total_customers() - customers_before
	if gained >= 1.0 and sim.week % 2 == 0:
		g.office.popup("+%d CUSTOMERS" % int(gained), P.GREEN, "customers")
	audio.play(sound)
	if settings.autosave and sim.week % AUTOSAVE_EVERY == 0 and sim.outcome == CompanySim.Outcome.NONE:
		autosave()
	if sim.outcome != CompanySim.Outcome.NONE:
		g.refresh()
		show_end()
		return
	g.refresh(true)
	if sim.has_pending_card():
		g.show_card()
	g.after_week()


func toggle_pause() -> void:
	paused = not paused
	_accum = 0.0
	if game() != null:
		game().refresh_top()


func set_speed(value: int) -> void:
	speed = clampi(value, 1, WEEK_SECONDS.size() - 1)
	paused = false
	if game() != null:
		game().refresh_top()


func step_week() -> void:
	paused = true
	if game() != null and not game().blocking() and _overlays.is_empty():
		advance_week()
	if game() != null:
		game().refresh_top()


# --- Keys ----------------------------------------------------------------------------------------------

func _just(action: String) -> bool:
	return Input.is_action_just_pressed(action)


func _handle_keys() -> void:
	if _just("rsw_menu"):
		_on_escape()
		return
	if not _overlays.is_empty():
		var top: Control = _overlays[_overlays.size() - 1]
		if top is BoardDeck and _just("rsw_board"):
			close_overlay()
		return
	if screen_kind != Screen.GAME:
		return
	var g := game()
	if g.card_open():
		for k in 3:
			if _just("rsw_tab_%d" % (k + 1)):
				g.choose_card(k)
		return
	if g.tutorial_open():
		if _just("rsw_confirm"):
			g.tutorial_next()
		return
	if _just("rsw_pause"):
		toggle_pause()
	if _just("rsw_step"):
		step_week()
	if _just("rsw_faster"):
		set_speed(speed + 1)
	if _just("rsw_slower"):
		set_speed(speed - 1)
	for k in 7:
		if _just("rsw_tab_%d" % (k + 1)):
			g.open_tab(k)
	if _just("rsw_launch"):
		g.do_launch()
	if _just("rsw_board"):
		open_board()
	if _just("rsw_help"):
		open_help()
	if _just("rsw_quicksave"):
		save_to("slot_1")
	if _just("rsw_quickload"):
		load_from("slot_1")


func _on_escape() -> void:
	if not _overlays.is_empty():
		close_overlay()
		return
	match screen_kind:
		Screen.GAME:
			open_pause()
		Screen.SETUP:
			show_menu()
		Screen.END:
			show_menu()


# --- Overlays --------------------------------------------------------------------------------------------

func push_overlay(node: Control) -> void:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay_layer.add_child(node)
	_overlays.append(node)
	audio.play("paper")


func close_overlay() -> void:
	if _overlays.is_empty():
		return
	var top: Control = _overlays.pop_back()
	top.queue_free()
	if not _overlays.is_empty():
		var below: Control = _overlays[_overlays.size() - 1]
		if below.has_method("focus_first"):
			below.call("focus_first")
	if game() != null:
		game().refresh()


func close_all_overlays() -> void:
	while not _overlays.is_empty():
		var top: Control = _overlays.pop_back()
		top.queue_free()


func overlay_count() -> int:
	return _overlays.size()


func top_overlay() -> Control:
	return null if _overlays.is_empty() else _overlays[_overlays.size() - 1]


func open_pause() -> void:
	paused = true
	var p := PauseMenu.new()
	p.main = self
	push_overlay(p)


func open_settings() -> void:
	var s := SettingsPanel.new()
	s.main = self
	push_overlay(s)


func open_slots(saving: bool, note: String = "") -> void:
	var s := SlotsPanel.new()
	s.main = self
	s.saving = saving
	s.note = note
	push_overlay(s)


func open_help() -> void:
	var h := HelpPanel.new()
	h.main = self
	push_overlay(h)


func open_board() -> void:
	if sim == null:
		return
	var b := BoardDeck.new()
	b.main = self
	b.sim = sim
	push_overlay(b)


# --- Saving ------------------------------------------------------------------------------------------------

func autosave() -> void:
	if sim != null:
		SaveCodec.save_file(sim, SaveCodec.slot_path("autosave"))


func save_to(slot: String) -> String:
	if sim == null:
		return "No company to save"
	if sim.outcome != CompanySim.Outcome.NONE:
		return "This company's story is over"
	var err := SaveCodec.save_file(sim, SaveCodec.slot_path(slot))
	if err != OK:
		return "Could not write the save (error %d)" % err
	if game() != null:
		game().toast("Saved to %s" % slot.replace("_", " "))
	return ""


func load_from(slot: String) -> String:
	var result := SaveCodec.load_file(SaveCodec.slot_path(slot))
	if not bool(result["ok"]):
		if game() != null:
			game().toast(str(result["error"]))
		return str(result["error"])
	var loaded: CompanySim = result["sim"]
	if loaded.outcome != CompanySim.Outcome.NONE:
		return "That company has already ended"
	_begin(loaded, false)
	game().toast("Loaded %s, %s" % [loaded.company_name, slot.replace("_", " ")])
	return ""


func has_autosave() -> bool:
	return FileAccess.file_exists(SaveCodec.slot_path("autosave"))


func apply_settings() -> void:
	settings.apply_audio()
	if not capture_mode:
		settings.apply_display(get_window())
		settings.save_file()


func quit_game() -> void:
	if sim != null and sim.outcome == CompanySim.Outcome.NONE and settings.autosave:
		autosave()
	audio.stop_all()
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()
