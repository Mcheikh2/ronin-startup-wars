## Scripted players. They drive the company through the same public actions as the UI, which
## makes them the backbone of the balance harness (tools/balance.gd), the autoplay test and the
## capture tour. Each bot has its own RNG, seeded from the game seed, so runs are reproducible.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const EventDeck := preload("res://src/sim/event_deck.gd")

enum Policy { BALANCED, AGGRESSIVE, FRUGAL, RANDOM }
const POLICY_NAMES := ["balanced", "aggressive", "frugal", "random"]
const POLICY_BLURBS := [
	"Hires when the runway allows, pays debt down, raises when it must, sells only at the target.",
	"Crunch, autopilot agents, lean servers, raises early and big, hires to the last desk.",
	"Never raises money, sustainable hours, hires only from profit.",
	"Presses random buttons. A sanity check: the game should not be winnable this way.",
]

var policy: int = Policy.BALANCED
var rng := RandomNumberGenerator.new()
var actions_taken: int = 0


func _init(p: int = Policy.BALANCED, bot_seed: int = 1) -> void:
	policy = p
	rng.seed = bot_seed * 7919 + 17 + p * 104729


## One week: answer any open card, take this week's decisions, advance the clock.
func step(sim: CompanySim) -> void:
	var guard := 0
	while sim.has_pending_card() and guard < 8:
		sim.resolve_card(choose(sim))
		guard += 1
	if sim.outcome != CompanySim.Outcome.NONE or sim.has_pending_card():
		return
	act(sim)
	sim.tick()


func play(sim: CompanySim, max_weeks: int = T.MAX_WEEKS) -> void:
	var safety := 0
	while sim.outcome == CompanySim.Outcome.NONE and sim.week < max_weeks and safety < max_weeks * 3:
		step(sim)
		safety += 1


func act(sim: CompanySim) -> void:
	match policy:
		Policy.RANDOM:
			_act_random(sim)
		_:
			_act_planned(sim)


# --- Planned policies -------------------------------------------------------------------------------

func _act_planned(sim: CompanySim) -> void:
	var aggressive := policy == Policy.AGGRESSIVE
	var frugal := policy == Policy.FRUGAL
	_set_split(sim)
	_maybe_launch(sim, aggressive, frugal)
	_people_care(sim, aggressive, frugal)
	_hire_or_grow(sim, aggressive, frugal)
	_spend(sim, aggressive, frugal)
	_agents(sim, aggressive, frugal)
	_money_moves(sim, aggressive, frugal)
	_survive(sim)


## When the money is about to run out and no round is coming: cut spending, then people.
func _survive(sim: CompanySim) -> void:
	var runway := sim.runway_weeks()
	if runway >= 8.0 or sim.raising_weeks > 0:
		return
	sim.set_marketing_step(0)
	sim.set_agent_seats(0)
	sim.set_token_budget_step(0)
	sim.set_server_plan(0)
	if sim.runway_weeks() < 5.0 and sim.staff.count() > 1:
		var newest := sim.staff.count() - 1
		_do(sim.fire(newest))


func _set_split(sim: CompanySim) -> void:
	if not sim.launched:
		sim.set_split(PackedFloat64Array([0.85, 0.05, 0.05, 0.05]))
		return
	var b := 0.10
	var d := 0.08
	var o := 0.10
	var density := sim.bug_density()
	var ratio := sim.debt_ratio()
	if density > 0.15:
		b = 0.2
	if density > 0.3:
		b = 0.32
	if ratio > 0.35:
		d = 0.18
	if ratio > 0.55:
		d = 0.28
	if sim.ops_coverage < 0.9:
		o = 0.15
	if sim.ops_coverage < 0.6:
		o = 0.22
	var f := maxf(0.2, 1.0 - b - d - o)
	sim.set_split(PackedFloat64Array([f, b, d, o]))


func _maybe_launch(sim: CompanySim, aggressive: bool, frugal: bool) -> void:
	if not sim.can_launch().is_empty():
		return
	if not sim.launched:
		_do(sim.launch())
		return
	var gap := sim.week - sim.last_launch_week
	var wanted_gap := 6 if aggressive else (12 if frugal else 9)
	if gap >= wanted_gap and sim.pending >= maxf(4.0, sim.features * 0.1):
		_do(sim.launch())


func _people_care(sim: CompanySim, aggressive: bool, frugal: bool) -> void:
	var avg_burn := sim.staff.average(sim.staff.burnout)
	if frugal:
		sim.set_crunch(0)
	elif aggressive:
		sim.set_crunch(0 if avg_burn > 55.0 else (1 if avg_burn > 35.0 else 2))
	else:
		sim.set_crunch(0 if avg_burn > 55.0 else 1)
	var runway := sim.runway_weeks()
	for i in sim.staff.count():
		if sim.staff.is_founder(i):
			continue
		if sim.staff.burnout[i] > 80.0 and sim.staff.leave[i] == 0:
			_do(sim.give_time_off(i))
		elif sim.staff.salary[i] < sim.staff.expect[i] * 0.93 and runway > (10.0 if aggressive else 20.0):
			_do(sim.give_raise(i))


func _role_needed(sim: CompanySim) -> int:
	var eng := sim.staff.count_role(T.ROLE_ENGINEER)
	var growth := sim.staff.count_role(T.ROLE_GROWTH)
	var support := sim.staff.count_role(T.ROLE_SUPPORT)
	if not sim.launched or eng < 3:
		return T.ROLE_ENGINEER
	if sim.support_coverage() < 0.6 and support < eng / 2.0:
		return T.ROLE_SUPPORT
	if growth < maxf(1.0, eng / 3.0):
		return T.ROLE_GROWTH
	return T.ROLE_ENGINEER


func _hire_or_grow(sim: CompanySim, aggressive: bool, frugal: bool) -> void:
	var runway := sim.runway_weeks()
	if sim.headcount() >= sim.desks():
		var next_office := sim.office_tier + 1
		if next_office < T.OFFICES.size():
			var fitout: float = T.OFFICES[next_office]["fitout"]
			var margin := 1.5 if aggressive else (4.0 if frugal else 2.5)
			if sim.cash > fitout * margin and runway > (12.0 if aggressive else 30.0):
				_do(sim.upgrade_office())
		return
	var role := _role_needed(sim)
	var best := -1
	var best_score := -1.0
	for c in sim.candidates.count():
		if sim.candidates.roles[c] != role:
			continue
		var score := sim.candidates.skill[c] / (sim.candidates.salary[c] / 100000.0)
		if sim.candidates.traits[c] == T.Trait.COWBOY and not aggressive:
			score *= 0.8
		if score > best_score:
			best_score = score
			best = c
	if best < 0:
		if sim.week % 8 == 0 and sim.cash > 60000.0 and not frugal:
			_do(sim.post_job_ad())
		return
	var weekly := sim.candidates.salary[best] / 52.0 + T.HEAD_OVERHEAD_WEEK
	var burn_after := sim.net_burn() + weekly
	var needed_runway := 18.0 if aggressive else (60.0 if frugal else 30.0)
	if not sim.launched:
		needed_runway = maxf(needed_runway, 30.0)
	var runway_after := 999.0 if burn_after <= 0.0 else sim.cash / burn_after
	if frugal and burn_after > 0.0:
		return
	# Spend investors' money, not the founder's savings: past two people, raise first.
	if aggressive and sim.rounds_done == 0 and burn_after > 0.0 and sim.headcount() >= 2:
		return
	if runway_after >= needed_runway:
		_do(sim.hire(best))


func _spend(sim: CompanySim, aggressive: bool, frugal: bool) -> void:
	if not sim.launched:
		sim.set_marketing_step(0)
		return
	var share := 0.25 if aggressive else (0.05 if frugal else 0.12)
	var target := sim.weekly_revenue() * share
	if sim.runway_weeks() < 16.0:
		target *= 0.3
	var mk_step := 0
	for i in T.MARKETING_STEPS.size():
		if float(T.MARKETING_STEPS[i]) <= target:
			mk_step = i
	sim.set_marketing_step(mk_step)
	sim.set_server_plan(0 if aggressive else (2 if frugal else 1))
	if sim.cash > 200000.0 and sim.runway_weeks() > 40.0 and sim.week % 13 == 0:
		var pick := 2 if sim.staff.count_role(T.ROLE_GROWTH) >= 1 else 1
		if sim.customers[T.SEG_ENTERPRISE] > 5.0 and sim.staff.count_role(T.ROLE_GROWTH) >= 2:
			pick = 4
		_do(sim.start_campaign(pick))
	if aggressive and sim.reputation > 55.0:
		sim.set_price_step(T.SEG_ENTERPRISE, 3)


func _agents(sim: CompanySim, aggressive: bool, frugal: bool) -> void:
	var engineers := sim.staff.count_role(T.ROLE_ENGINEER)
	if engineers < 2 or (frugal and sim.runway_weeks() < 30.0):
		sim.set_agent_seats(0)
		sim.set_token_budget_step(0)
		return
	var tier := 2 if aggressive else (0 if frugal else 1)
	var seats := engineers if not frugal else int(engineers / 2.0)
	sim.set_agent_tier(tier)
	sim.set_agent_seats(seats)
	var monthly: float = float(T.AGENT_TOKENS_WEEK[tier]) * seats * 4.0 * 1.15
	var budget_step := T.TOKEN_BUDGET_STEPS.size() - 1
	for i in T.TOKEN_BUDGET_STEPS.size():
		if float(T.TOKEN_BUDGET_STEPS[i]) >= monthly:
			budget_step = i
			break
	sim.set_token_budget_step(budget_step)
	sim.set_auto_topup(aggressive)


func _money_moves(sim: CompanySim, aggressive: bool, frugal: bool) -> void:
	if frugal:
		return
	var runway := sim.runway_weeks()
	if sim.raise_block_reason().is_empty():
		var wants := runway < (60.0 if aggressive else 30.0) or sim.growth_rate_q() > 0.4
		if sim.rounds_done == 0 and not aggressive and sim.launched and runway > 20.0:
			wants = false
		if wants:
			_do(sim.start_raise(3 if aggressive else 2))
	if sim.year() >= 2 and sim.shop_block_reason().is_empty():
		if sim.stake_value() >= T.EXIT_STAKE_TARGET * (1.0 if aggressive else 1.15):
			_do(sim.shop_company())


# --- Cards ------------------------------------------------------------------------------------------

func choose(sim: CompanySim) -> int:
	var id := str(sim.pending_card.get("id", ""))
	var ctx: Dictionary = sim.pending_card.get("ctx", {})
	if policy == Policy.RANDOM:
		var def_r := EventDeck.get_def(id)
		var n_r: int = (def_r["choices"] as Array).size()
		return rng.randi_range(0, n_r - 1)
	if id == "term_sheet":
		if policy == Policy.FRUGAL:
			return 2
		return 0
	if id == "acquisition_offer":
		var stake := float(ctx.get("offer", 0.0)) * sim.ownership
		if stake >= T.EXIT_STAKE_TARGET:
			return 0
		if stake >= T.EXIT_STAKE_TARGET * 0.84:
			return 1
		return 2
	var def := EventDeck.get_def(id)
	var choices: Array = def["choices"]
	var best := 0
	var best_score := -INF
	for i in choices.size():
		var s := _score(sim, choices[i])
		if s > best_score:
			best_score = s
			best = i
	return best


func _score(sim: CompanySim, choice: Dictionary) -> float:
	var s := 0.0
	var costs := maxf(sim.weekly_costs(), 2000.0)
	var runway := sim.runway_weeks()
	var now: Dictionary = choice.get("now", {})
	for key: String in now.keys():
		var v: Variant = now[key]
		match key:
			"cash":
				s += float(v) / costs * (1.5 if runway < 20.0 else 0.6)
			"cash_burn":
				s += float(v) * (1.5 if runway < 20.0 else 0.6)
			"cash_mrr":
				s += float(v) * sim.mrr() / costs * 0.6
			"reputation":
				s += float(v) * 0.35
			"hype":
				s += float(v) * 0.06
			"morale_all":
				s += float(v) * 0.25
			"burnout_all":
				s -= float(v) * 0.2
			"velocity":
				var m: Array = v
				s += float(m[0]) * float(m[1]) * (4.0 if policy == Policy.AGGRESSIVE else 2.5)
			"features":
				s += float(v) * 0.5
			"pending":
				s += float(v) * 0.4
			"debt":
				s -= float(v) * (0.05 if policy == Policy.AGGRESSIVE else 0.15)
			"debt_pct":
				s -= float(v) * 4.0
			"bugs_pct":
				s -= float(v) * 3.0
			"quit_subject":
				s -= 4.0
			"customers_pct":
				s += float(v) * 60.0
			"dilute":
				s -= float(v) * (20.0 if runway > 10.0 else 4.0)
			"soc2":
				s += 2.0
			"pressure":
				s -= float(v) * 0.05
			"incident":
				s -= 3.0 * float(v)
	if not (choice.get("later", []) as Array).is_empty():
		s += rng.randf_range(-1.2, 1.0)
	return s + rng.randf_range(-0.4, 0.4)


# --- Random policy ----------------------------------------------------------------------------------

func _act_random(sim: CompanySim) -> void:
	if not sim.can_launch().is_empty() and rng.randf() < 0.5:
		pass
	elif rng.randf() < 0.5:
		_do(sim.launch())
	if rng.randf() > 0.35:
		return
	match rng.randi_range(0, 11):
		0:
			sim.set_split(PackedFloat64Array([rng.randf(), rng.randf(), rng.randf(), rng.randf()]))
		1:
			sim.set_crunch(rng.randi_range(0, 2))
		2:
			if sim.candidates.count() > 0:
				_do(sim.hire(rng.randi_range(0, sim.candidates.count() - 1)))
		3:
			if sim.staff.count() > 1 and rng.randf() < 0.3:
				_do(sim.fire(rng.randi_range(1, sim.staff.count() - 1)))
		4:
			sim.set_price_step(rng.randi_range(0, 2), rng.randi_range(0, T.PRICE_STEPS.size() - 1))
		5:
			sim.set_marketing_step(rng.randi_range(0, T.MARKETING_STEPS.size() - 1))
		6:
			sim.set_server_plan(rng.randi_range(0, 2))
		7:
			sim.set_agent_tier(rng.randi_range(0, 2))
			sim.set_agent_seats(rng.randi_range(0, sim.staff.count()))
			sim.set_token_budget_step(rng.randi_range(0, T.TOKEN_BUDGET_STEPS.size() - 1))
		8:
			_do(sim.upgrade_office())
		9:
			_do(sim.start_raise(rng.randi_range(0, T.DILUTION_STEPS.size() - 1)))
		10:
			_do(sim.start_campaign(rng.randi_range(0, T.CAMPAIGNS.size() - 1)))
		11:
			_do(sim.shop_company())


func _do(result: String) -> void:
	if result.is_empty():
		actions_taken += 1
