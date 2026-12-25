## Reviewer probe (verify agent, wave 1): do card choices matter, and do naive strategies win?
## 200 seeds per mode; about two minutes.
##
##   godot --headless --path . -s res://tools/review/probe_strategies.gd
extends SceneTree

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")
const EventDeck := preload("res://src/sim/event_deck.gd")

const SEEDS := 200

func _initialize() -> void:
	for mode: String in ["balanced", "balanced_cards_first", "balanced_cards_last", "balanced_cards_random", "solo_launch_only", "idle"]:
		var counts := [0, 0, 0, 0, 0, 0]
		var weeks := 0
		for n in range(1, SEEDS + 1):
			var sim := CompanySim.new()
			sim.new_game(n, n % 3, "", n % T.TRAIT_COUNT)
			var bot := AutoPlayer.new(AutoPlayer.Policy.BALANCED, n)
			var rng := RandomNumberGenerator.new()
			rng.seed = n * 31 + 7
			var guard := 0
			while sim.outcome == CompanySim.Outcome.NONE and sim.week < T.MAX_WEEKS and guard < 2000:
				guard += 1
				var g2 := 0
				while sim.has_pending_card() and g2 < 8:
					g2 += 1
					var id := str(sim.pending_card["id"])
					var nchoices: int = (EventDeck.get_def(id)["choices"] as Array).size()
					var pick := 0
					match mode:
						"balanced":
							pick = bot.choose(sim)
						"balanced_cards_first", "solo_launch_only", "idle":
							pick = bot.choose(sim) if id in ["term_sheet", "acquisition_offer"] else 0
						"balanced_cards_last":
							pick = bot.choose(sim) if id in ["term_sheet", "acquisition_offer"] else nchoices - 1
						"balanced_cards_random":
							pick = bot.choose(sim) if id in ["term_sheet", "acquisition_offer"] else rng.randi_range(0, nchoices - 1)
					sim.resolve_card(pick)
				if sim.outcome != CompanySim.Outcome.NONE or sim.has_pending_card():
					continue
				match mode:
					"solo_launch_only":
						if sim.can_launch().is_empty():
							sim.launch()
					"idle":
						pass
					_:
						bot.act(sim)
				sim.tick()
			counts[sim.outcome] += 1
			weeks += sim.week
		var wins: int = counts[CompanySim.Outcome.WIN_ARR] + counts[CompanySim.Outcome.WIN_EXIT]
		print("%-24s win %3d%%  (ARR %d, exit %d, sold small %d, bankrupt %d, timeout %d)  mean end week %.0f" % [mode, int(round(100.0 * wins / SEEDS)), counts[1], counts[2], counts[3], counts[4], counts[5], float(weeks) / SEEDS])
	quit(0)
