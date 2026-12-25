## The screenshot tour, run only with `-- --ronin-shots=<dir>` (see docs/screenshots/README.md).
## It plays a real game: menu and setup through their own handlers, memos dismissed with the
## Enter key, tabs, the board deck and the pause menu opened with their keys, cards answered with
## the number keys, and the company's decisions taken by the balanced bot through the same
## CompanySim actions the buttons call.
##
## The screens never change the company (tests/test_ui_smoke.gd proves it), so this game is the
## same game the balanced bot plays headless with SEED; the seed was picked that way for a long
## game that ends in a win (tools/tour_seed.gd lists candidates).
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")
const EventDeck := preload("res://src/sim/event_deck.gd")

const SEED := 2276
const MARKET := 0
const COMPANY := "Pocket Lint Labs"
const FOUNDER := T.Trait.COWBOY
const LATE_WEEK := 170

var main
var cap
var bot: AutoPlayer
## The same company played headless by its own bot, one step per week, to prove the tour stays
## on the bot's path (printed at the end).
var shadow: CompanySim
var shadow_bot: AutoPlayer
var _first_divergence := -1


func run(game_main: Node) -> void:
	main = game_main
	cap = main.get_node("/root/RoninCapture")
	await cap.frames(30)
	await _shot("01-main-menu", 20)

	await _press(main.screen, "NEW COMPANY")
	main.screen.set_choices(COMPANY, MARKET, FOUNDER, SEED, true)
	await _shot("02-new-company")

	await _press(main.screen, "START THE COMPANY")
	await cap.frames(6)
	await _shot("03-tutorial-memo")
	var g = main.game()
	while g.tutorial_open():
		await cap.tap("rsw_confirm")
		await cap.frames(2)

	bot = AutoPlayer.new(AutoPlayer.Policy.BALANCED, SEED)
	shadow = CompanySim.new()
	shadow.new_game(SEED, MARKET, COMPANY, FOUNDER)
	shadow_bot = AutoPlayer.new(AutoPlayer.Policy.BALANCED, SEED)
	# Early weeks, one key press per week (N).
	while main.sim.week < 18:
		await _decide()
		var before: int = main.sim.week
		await cap.tap("rsw_step")
		await cap.frames(2)
		if main.sim.week > before:
			_verify()
	await _settle()
	await cap.tap("rsw_tab_2")
	await _shot("04-early-game")

	# Play on until one of the featured cards comes up by itself, then photograph the front page
	# and answer it with its number key.
	while not _featured_card_open() and main.sim.week < 90:
		await _week()
	if _featured_card_open():
		await _shot("05-event-card", 24)
		await cap.tap("rsw_tab_%d" % (bot.choose(main.sim) + 1))
		await cap.frames(4)

	# Years two to four.
	while main.sim.outcome == CompanySim.Outcome.NONE and main.sim.week < LATE_WEEK:
		await _week()
	if main.game() != null:
		await _settle()
		await cap.tap("rsw_tab_3")
		await _shot("06-later-game-team", 16)
		await cap.tap("rsw_tab_4")
		await _shot("07-market-and-rivals", 16)
		await cap.tap("rsw_board")
		await _shot("08-board-deck", 16)
		await cap.tap("rsw_board")
		await cap.frames(4)
		await cap.tap("rsw_menu")
		await _shot("09-pause-menu", 12)
		await _press(main.top_overlay(), "SETTINGS")
		await _shot("10-settings", 12)
		await cap.tap("rsw_menu")
		await cap.frames(2)
		await cap.tap("rsw_menu")
		await cap.frames(4)
		await cap.tap("rsw_tab_1")

	# To the end of the story.
	var stalled := 0
	while main.sim != null and main.sim.outcome == CompanySim.Outcome.NONE and stalled < 300:
		var before: int = main.sim.week
		await _week()
		stalled = 0 if main.sim.week > before else stalled + 1
	if stalled >= 300:
		push_error("[tour] the game stopped moving in week %d" % main.sim.week)
	await _shot("11-final-edition", 24)
	print("[tour] seed %d ended in week %d: %s, ARR %.0f" % [SEED, main.sim.week, CompanySim.OUTCOME_NAMES[main.sim.outcome], main.sim.arr()])
	if _first_divergence < 0:
		print("[tour] every week matched the same seed played headless by the bot")
	else:
		print("[tour] left the headless bot's path in week %d" % _first_divergence)
	cap.finish()


## A shot, then one more frame, so the next key press lands at the start of a frame (a press
## made while the shot is saved is over before the game polls its keys).
func _shot(shot_name: String, settle_frames: int = 12) -> void:
	await cap.shot(shot_name, settle_frames)
	await cap.frames(1)


## After each week of the tour, the shadow plays its week and the two must be identical.
func _verify() -> void:
	if shadow == null or main.sim == null:
		return
	while shadow.week < main.sim.week and shadow.outcome == CompanySim.Outcome.NONE:
		shadow_bot.step(shadow)
	if _first_divergence >= 0 or shadow.state_hash() == main.sim.state_hash():
		return
	_first_divergence = main.sim.week
	var a: Dictionary = main.sim.to_dict()
	var b: Dictionary = shadow.to_dict()
	var keys := PackedStringArray()
	for k: String in a.keys():
		if JSON.stringify(a[k], "", true, true) != JSON.stringify(b.get(k), "", true, true):
			keys.append(k)
	print("[tour] week %d differs from the headless bot in: %s" % [main.sim.week, ", ".join(keys)])


func _featured_card_open() -> bool:
	var g = main.game()
	if g == null or not g.card_open():
		return false
	return bool(EventDeck.get_def(str(main.sim.pending_card["id"])).get("featured", false))


## Presses a button found by its text, the way a click does.
func _press(root: Node, text_part: String) -> void:
	var b := _find_button(root, text_part)
	if b == null:
		push_error("[tour] no button '%s'" % text_part)
		return
	b.pressed.emit()
	await cap.frames(4)


func _find_button(root: Node, text_part: String) -> Button:
	if root is Button and (root as Button).text.contains(text_part):
		return root
	for child in root.get_children():
		var found := _find_button(child, text_part)
		if found != null:
			return found
	return null


## Answers open cards with their number key, the way the bot would, and closes memos with Enter.
## Takes no other decision, so the game stays the bot's game.
func _settle() -> void:
	var guard := 0
	while guard < 24:
		var g = main.game()
		if g == null:
			return
		if g.card_open():
			await cap.tap("rsw_tab_%d" % (bot.choose(main.sim) + 1))
		elif g.tutorial_open():
			await cap.tap("rsw_confirm")
		else:
			return
		guard += 1


## Answer whatever is open the way the bot would, then let it take this week's decisions.
func _decide() -> void:
	await _settle()
	if main.game() == null or main.sim == null:
		return
	if main.sim.outcome == CompanySim.Outcome.NONE:
		bot.act(main.sim)


## One week of the tour. Always lets at least one frame pass, so a loop over it can never freeze
## the window.
func _week() -> void:
	await _decide()
	var g = main.game()
	if g != null and main.sim != null and not g.blocking():
		main.advance_week()
		_verify()
	await cap.frames(1)
