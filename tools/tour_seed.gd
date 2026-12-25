## Lists seeds that make a good screenshot tour: the balanced bot, playing the tour's company,
## wins late (so the year-four shots exist) and meets a featured card after week 18.
## The tour (src/game/tour.gd) plays exactly this game, because the screens never change the
## company (tests/test_ui_smoke.gd: test_screens_do_not_change_the_company).
##
##   godot --headless --path . -s res://tools/tour_seed.gd -- --from=2200 --to=2300
extends SceneTree

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")
const EventDeck := preload("res://src/sim/event_deck.gd")
const Tour := preload("res://src/game/tour.gd")


func _initialize() -> void:
	var from := 2200
	var to := 2300
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--from="):
			from = int(arg.get_slice("=", 1))
		elif arg.begins_with("--to="):
			to = int(arg.get_slice("=", 1))
	print("seed  outcome  week  | week %d: office, staff, rounds, MRR | first featured card" % Tour.LATE_WEEK)
	for seed_value in range(from, to):
		var sim := CompanySim.new()
		sim.new_game(seed_value, Tour.MARKET, Tour.COMPANY, Tour.FOUNDER)
		var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, seed_value)
		var featured := ""
		var late := ""
		while sim.outcome == CompanySim.Outcome.NONE:
			if featured.is_empty() and sim.has_pending_card() and sim.week >= 18 and sim.week < 90:
				var id := str(sim.pending_card["id"])
				if bool(EventDeck.get_def(id).get("featured", false)):
					featured = "%s in week %d" % [id, sim.week]
			if sim.week == Tour.LATE_WEEK and late.is_empty():
				late = "%d, %d, %d, %s" % [sim.office_tier, sim.staff.count(), sim.rounds_done, str(int(sim.mrr()))]
			bot.step(sim)
		if sim.is_win() and sim.week > Tour.LATE_WEEK + 10 and not featured.is_empty():
			print("%d  %s  %d  | %s | %s" % [seed_value, CompanySim.OUTCOME_NAMES[sim.outcome], sim.week, late, featured])
	quit()
