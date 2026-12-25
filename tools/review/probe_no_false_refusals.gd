## Reviewer probe: the new save range check must never refuse a save the game itself wrote.
## Plays 4 bot policies x 30 seeds to the end; every 3 weeks, and whenever a card is waiting,
## the company is saved to JSON text and read back. Any refusal is printed. About 80 seconds.
##
##   godot --headless --path . -s res://tools/review/probe_no_false_refusals.gd
extends SceneTree

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const SaveCodec := preload("res://src/sim/save_codec.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")

const SEEDS := 30


func _check(sim: CompanySim, where: String, tally: Dictionary) -> void:
	tally["checks"] += 1
	var got := SaveCodec.from_json(SaveCodec.to_json(sim))
	if not bool(got["ok"]):
		tally["refused"] += 1
		if int(tally["refused"]) <= 20:
			print("REFUSED %s: %s" % [where, str(got["error"])])
		return
	var back: CompanySim = got["sim"]
	if back.state_hash() != sim.state_hash():
		tally["hash"] += 1
		if int(tally["hash"]) <= 10:
			print("HASH DIFFERS %s" % where)


func _initialize() -> void:
	var started := Time.get_ticks_msec()
	var tally := {"checks": 0, "refused": 0, "hash": 0, "cards": 0}
	for policy in [AutoPlayer.Policy.BALANCED, AutoPlayer.Policy.AGGRESSIVE, AutoPlayer.Policy.FRUGAL, AutoPlayer.Policy.RANDOM]:
		for n in range(1, SEEDS + 1):
			var sim := CompanySim.new()
			sim.new_game(n * 7 + policy, n % T.MARKETS.size(), "", n % T.TRAIT_COUNT)
			_check(sim, "policy %d seed %d week 0" % [policy, n], tally)
			var bot := AutoPlayer.new(policy, n)
			var guard := 0
			while sim.outcome == CompanySim.Outcome.NONE and sim.week < T.MAX_WEEKS and guard < 3000:
				guard += 1
				var g2 := 0
				while sim.has_pending_card() and g2 < 8:
					g2 += 1
					tally["cards"] += 1
					_check(sim, "policy %d seed %d week %d card %s" % [policy, n, sim.week, str(sim.pending_card["id"])], tally)
					sim.resolve_card(bot.choose(sim))
				if sim.outcome != CompanySim.Outcome.NONE or sim.has_pending_card():
					continue
				bot.act(sim)
				sim.tick()
				if sim.week % 3 == 0:
					_check(sim, "policy %d seed %d week %d" % [policy, n, sim.week], tally)
			_check(sim, "policy %d seed %d end (outcome %d, week %d)" % [policy, n, sim.outcome, sim.week], tally)
	print("checks %d, refused %d, hash differs %d, cards seen %d, %.1f s" % [tally["checks"], tally["refused"], tally["hash"], tally["cards"], (Time.get_ticks_msec() - started) / 1000.0])
	quit(0)
