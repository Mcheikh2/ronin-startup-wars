## Prints a quarterly trace of one bot-played game, for tuning and for reading how the economy moves.
##
##   godot --headless --path . -s res://tools/trace.gd -- --seed=7 --policy=balanced
extends SceneTree

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")
const Fmt := preload("res://src/sim/fmt.gd")


func _initialize() -> void:
	var game_seed := 7
	var policy := AutoPlayer.Policy.BALANCED
	var market := -1
	var every := 13
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			game_seed = int(arg.get_slice("=", 1))
		elif arg.begins_with("--policy="):
			policy = AutoPlayer.POLICY_NAMES.find(arg.get_slice("=", 1)) as AutoPlayer.Policy
		elif arg.begins_with("--market="):
			market = int(arg.get_slice("=", 1))
		elif arg.begins_with("--every="):
			every = int(arg.get_slice("=", 1))
	var sim := CompanySim.new()
	sim.new_game(game_seed, market if market >= 0 else game_seed % 3, "", game_seed % T.TRAIT_COUNT)
	var bot := AutoPlayer.new(policy, game_seed)
	print("%s | %s | founder trait %s | policy %s" % [sim.company_name, T.MARKETS[sim.market_index]["name"], T.TRAIT_NAMES[sim.founder_trait], AutoPlayer.POLICY_NAMES[policy]])
	print("week     cash      MRR   indie teams  ent  team feat  debtR bugs qual  rep   val     own  rivals(cust)")
	while sim.outcome == CompanySim.Outcome.NONE:
		bot.step(sim)
		if sim.week % every == 0 or sim.outcome != CompanySim.Outcome.NONE:
			var rv := PackedStringArray()
			for k in sim.rivals.count():
				rv.append("%s%s" % [Fmt.count(sim.rivals.customers_of(k)), "" if sim.rivals.alive[k] == 1 else "x"])
			print("%4d %9s %8s %6s %5s %4s %4d %5.0f %5.2f %4.0f %4.0f %4.0f %8s %4s  %s" % [
				sim.week, Fmt.money(sim.cash), Fmt.money(sim.mrr()), Fmt.count(sim.customers[0]), Fmt.count(sim.customers[1]),
				Fmt.count(sim.customers[2]), sim.staff.count(), sim.features, sim.debt_ratio(), sim.bugs, sim.quality(), sim.reputation,
				Fmt.money(sim.valuation()), Fmt.pct(sim.ownership), " ".join(rv)])
	print("OUTCOME: ", CompanySim.OUTCOME_NAMES[sim.outcome], " at week ", sim.week, "  ARR ", Fmt.money(sim.arr()), "  exit ", Fmt.money(sim.exit_price), "  stake ", Fmt.money(sim.exit_price * sim.ownership))
	print("incidents ", sim.incidents_total, "  launches ", sim.launches, "  rounds ", sim.rounds_done, "  departures ", sim.departures, "  cards ", sim.decisions.size())
	var last_news := sim.news.slice(maxi(0, sim.news.size() - 12))
	for n in last_news:
		print("  [", Fmt.date(int(n["week"])), "] ", n["text"])
	quit(0)
