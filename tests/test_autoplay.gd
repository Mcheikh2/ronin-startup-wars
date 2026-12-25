## Headless autoplay: bots drive the real weekly loop for whole games and the company has to
## progress the way a player's would. Also guards the balance: the game must be neither trivial
## nor hopeless for the bot that plays sensibly, and unwinnable by pressing random buttons.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")

var t


func _play(game_seed: int, policy: int) -> CompanySim:
	var sim := CompanySim.new()
	sim.new_game(game_seed, game_seed % 3, "", game_seed % T.TRAIT_COUNT)
	AutoPlayer.new(policy, game_seed).play(sim)
	return sim


func test_balanced_bot_builds_a_real_company() -> void:
	for game_seed in [1, 2, 3, 4, 5]:
		var sim := _play(game_seed, AutoPlayer.Policy.BALANCED)
		var tag := "seed %d" % game_seed
		t.check(sim.outcome != CompanySim.Outcome.NONE, "%s: the game reached an ending (week %d)" % [tag, sim.week])
		t.check(sim.launched, "%s: launched a product" % tag)
		t.check(sim.launches >= 3, "%s: shipped at least three releases (%d)" % [tag, sim.launches])
		t.check(sim.decisions.size() >= 5, "%s: answered event cards (%d)" % [tag, sim.decisions.size()])
		t.eq(sim.hist_mrr.size(), sim.week + 1, "%s: one history entry per week" % tag)
		var peak_team := 0
		for n in sim.hist_team:
			peak_team = maxi(peak_team, n)
		t.check(peak_team >= 5, "%s: the team grew past the founder (peak %d)" % [tag, peak_team])
		var peak_mrr := 0.0
		for v in sim.hist_mrr:
			peak_mrr = maxf(peak_mrr, v)
		t.check(peak_mrr >= 20000.0, "%s: reached real revenue (peak MRR %.0f)" % [tag, peak_mrr])
		t.check(sim.office_tier >= 1, "%s: moved out of the kitchen" % tag)


func test_progression_over_time() -> void:
	var sim := CompanySim.new()
	sim.new_game(8, 0, "", T.Trait.MENTOR)
	var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, 8)
	bot.play(sim, 26)
	var early_team := sim.staff.count()
	var early_features := sim.features + sim.pending
	t.eq(sim.week, 26, "half a year of weeks ticked")
	bot.play(sim, 104)
	t.check(sim.week == 104 or sim.outcome != CompanySim.Outcome.NONE, "two years ticked unless the game ended")
	t.check(sim.features + sim.pending > early_features + 20.0, "built far more product by year two")
	t.check(sim.staff.count() >= early_team, "the team did not shrink")
	t.check(sim.total_customers() > 100.0, "has customers by year two (%.0f)" % sim.total_customers())


func test_outcome_distribution_is_neither_trivial_nor_hopeless() -> void:
	var wins := 0
	var losses := 0
	for game_seed in range(1, 13):
		var sim := _play(game_seed, AutoPlayer.Policy.BALANCED)
		if sim.is_win():
			wins += 1
		elif sim.outcome == CompanySim.Outcome.BANKRUPT:
			losses += 1
	t.check(wins >= 2 and wins <= 11, "a sensible bot wins some but not all of 12 games (%d)" % wins)
	t.check(wins + losses < 12 or losses > 0, "outcomes vary")
	var random_wins := 0
	for game_seed in range(1, 9):
		if _play(game_seed, AutoPlayer.Policy.RANDOM).is_win():
			random_wins += 1
	t.eq(random_wins, 0, "random button pressing never wins")


func test_bankruptcy_and_ending_stop_the_clock() -> void:
	var sim := _play(3, AutoPlayer.Policy.RANDOM)
	t.check(sim.outcome != CompanySim.Outcome.NONE, "the random bot's game ended")
	var week := sim.week
	sim.tick()
	t.eq(sim.week, week, "no weeks pass after the ending")
