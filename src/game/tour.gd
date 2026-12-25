## The screenshot tour, run only with `-- --ronin-shots=<dir>` (see docs/screenshots/README.md).
## It plays a real game: menu and setup through their own handlers, memos dismissed with the
## Enter key, tabs, the board deck and the pause menu opened with their keys, and the company's
## decisions taken by the balanced bot through the same CompanySim actions the buttons call.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")

const SEED := 2207
const MARKET := 0
const COMPANY := "Pocket Lint Labs"
const FOUNDER := T.Trait.COWBOY

var main
var cap
var bot: AutoPlayer


func run(game_main: Node) -> void:
	main = game_main
	cap = main.get_node("/root/RoninCapture")
	await cap.frames(30)
	await cap.shot("01-main-menu", 20)

	main.show_setup()
	await cap.frames(4)
	main.screen.set_choices(COMPANY, MARKET, FOUNDER, SEED, true)
	await cap.shot("02-new-company")

	main.screen._on_start()
	await cap.frames(6)
	await cap.shot("03-tutorial-memo")
	var g = main.game()
	while g.tutorial_open():
		await cap.tap("rsw_confirm")
		await cap.frames(2)

	bot = AutoPlayer.new(AutoPlayer.Policy.BALANCED, SEED)
	# Early weeks, one key press per week (N), until the product is out and has customers.
	while main.sim.week < 18:
		await _decide()
		await cap.tap("rsw_step")
		await cap.frames(2)
	await cap.tap("rsw_tab_2")
	await cap.shot("04-early-game")

	# Play on until a card comes up by itself, then photograph the front page.
	while not main.sim.has_pending_card() and main.sim.week < 60:
		await _week()
	if main.sim.has_pending_card():
		await cap.shot("05-event-card", 20)
		await cap.tap("rsw_tab_%d" % (bot.choose(main.sim) + 1))
		await cap.frames(4)

	# Years two to four.
	while main.sim.outcome == CompanySim.Outcome.NONE and main.sim.week < 170:
		await _week()
	if main.game() != null:
		await cap.tap("rsw_tab_3")
		await cap.shot("06-later-game-team", 16)
		await cap.tap("rsw_tab_4")
		await cap.shot("07-market-and-rivals", 16)
		await cap.tap("rsw_board")
		await cap.shot("08-board-deck", 16)
		await cap.tap("rsw_board")
		await cap.frames(4)
		await cap.tap("rsw_menu")
		await cap.shot("09-pause-menu", 12)
		main.open_settings()
		await cap.shot("10-settings", 12)
		await cap.tap("rsw_menu")
		await cap.tap("rsw_menu")
		await cap.frames(4)

	# To the end of the story.
	while main.sim != null and main.sim.outcome == CompanySim.Outcome.NONE:
		await _week()
	await cap.shot("11-final-edition", 20)
	print("[tour] seed %d ended in week %d: %s, ARR %.0f" % [SEED, main.sim.week, CompanySim.OUTCOME_NAMES[main.sim.outcome], main.sim.arr()])
	cap.finish()


## Answer whatever is open the way the bot would, then let it take this week's decisions.
func _decide() -> void:
	var g = main.game()
	if g == null:
		return
	var guard := 0
	while g.tutorial_open() and guard < 10:
		await cap.tap("rsw_confirm")
		guard += 1
	guard = 0
	while main.sim != null and main.sim.has_pending_card() and guard < 8:
		g.choose_card(bot.choose(main.sim))
		guard += 1
		if main.game() == null:
			return
	if main.sim != null and main.sim.outcome == CompanySim.Outcome.NONE:
		bot.act(main.sim)


func _week() -> void:
	await _decide()
	if main.game() == null or main.sim == null:
		return
	var g = main.game()
	if g.blocking():
		return
	main.advance_week()
	await cap.frames(1)
