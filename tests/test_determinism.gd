## Same seed, same decisions, same company: the whole simulation is reproducible.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const AutoPlayer := preload("res://src/sim/autoplayer.gd")

var t


func _play(game_seed: int, market: int, policy: int, weeks: int) -> CompanySim:
	var sim := CompanySim.new()
	sim.new_game(game_seed, market, "", game_seed % T.TRAIT_COUNT)
	var bot := AutoPlayer.new(policy, game_seed)
	bot.play(sim, weeks)
	return sim


func test_same_seed_gives_the_same_company() -> void:
	for policy in [AutoPlayer.Policy.BALANCED, AutoPlayer.Policy.AGGRESSIVE, AutoPlayer.Policy.RANDOM]:
		var a := _play(4242, 2, policy, T.MAX_WEEKS)
		var b := _play(4242, 2, policy, T.MAX_WEEKS)
		t.eq(a.week, b.week, "%s: same end week" % AutoPlayer.POLICY_NAMES[policy])
		t.eq(a.outcome, b.outcome, "%s: same outcome" % AutoPlayer.POLICY_NAMES[policy])
		t.eq(a.state_hash(), b.state_hash(), "%s: identical state after the whole game" % AutoPlayer.POLICY_NAMES[policy])
		t.eq(a.news.size(), b.news.size(), "%s: same headlines" % AutoPlayer.POLICY_NAMES[policy])


func test_generated_names_and_market_follow_the_seed() -> void:
	var a := CompanySim.new()
	a.new_game(77, 1, "", 0)
	var b := CompanySim.new()
	b.new_game(77, 1, "", 0)
	t.eq(a.company_name, b.company_name, "same generated company name")
	t.eq(a.staff.names[0], b.staff.names[0], "same founder name")
	t.eq(Array(a.candidates.names), Array(b.candidates.names), "same first candidates")
	t.eq(Array(a.rivals.names), Array(b.rivals.names), "same rivals")


func test_different_seeds_diverge() -> void:
	var a := _play(11, 0, AutoPlayer.Policy.BALANCED, 120)
	var b := _play(12, 0, AutoPlayer.Policy.BALANCED, 120)
	t.check(a.state_hash() != b.state_hash(), "seeds 11 and 12 produce different companies")
	t.check(a.cash != b.cash, "and different bank balances")


func test_hash_sees_small_changes() -> void:
	var a := _play(5, 0, AutoPlayer.Policy.BALANCED, 30)
	var before := a.state_hash()
	a.cash += 0.01
	t.check(a.state_hash() != before, "one cent changes the fingerprint")
	a.cash -= 0.01
	t.eq(a.state_hash(), before, "and putting it back restores it")
