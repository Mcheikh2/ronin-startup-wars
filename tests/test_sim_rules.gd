## Rules of the economy, one mechanism per test.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const Fmt := preload("res://src/sim/fmt.gd")

var t  # the runner


func _sim(game_seed: int = 3, market: int = 0, trait_id: int = T.Trait.MENTOR) -> CompanySim:
	var sim := CompanySim.new()
	sim.new_game(game_seed, market, "Test Co", trait_id)
	return sim


func _launched(sim: CompanySim, shipped: float = 40.0) -> void:
	sim.pending = shipped
	sim.launch()


func test_new_game_starts_as_one_founder() -> void:
	var sim := _sim()
	t.eq(sim.week, 0, "week starts at 0")
	t.eq(sim.staff.count(), 1, "one person: the founder")
	t.check(sim.staff.is_founder(0), "index 0 is the founder")
	t.eq(sim.staff.salary[0], 0.0, "the founder draws no salary")
	t.near(sim.cash, float(T.MARKETS[0]["cash"]), 0.001, "starting cash comes from the market")
	t.eq(sim.rivals.count(), 3, "three rivals")
	t.eq(sim.candidates.count(), T.CANDIDATE_POOL, "candidate pool filled")
	t.check(not sim.launched, "nothing launched yet")
	t.eq(sim.hist_mrr.size(), 1, "history has the founding week")


func test_weekly_revenue_is_mrr_times_twelve_over_fifty_two() -> void:
	var sim := _sim()
	_launched(sim)
	sim.customers = PackedFloat64Array([500.0, 20.0, 0.0])
	sim.tick()
	var revenue: float = sim.last["revenue"]
	t.near(revenue, sim.mrr() * 12.0 / 52.0, 0.01, "revenue = MRR * 12 / 52")
	t.check(sim.mrr() > 0.0, "customers pay")


func test_cash_moves_by_revenue_minus_costs() -> void:
	var sim := _sim()
	t.eq(sim.hire(0), "", "first hire succeeds")
	var before := sim.cash
	sim.tick()
	var expected := before + float(sim.last["received"]) - float(sim.last["costs"])
	t.near(sim.cash, expected, 0.01, "cash = before + received - costs")
	var breakdown: Dictionary = sim.last["breakdown"]
	t.check(float(breakdown["Salaries"]) > 0.0, "the new hire is paid")


func test_technical_debt_slows_velocity() -> void:
	var clean := _sim(5)
	var messy := _sim(5)
	messy.debt = 200.0
	clean.tick()
	messy.tick()
	t.check(float(messy.last["capacity"]) < float(clean.last["capacity"]) * 0.8, "debt cuts engineering capacity")
	t.check(messy.code_quality() < clean.code_quality(), "debt lowers code quality")


func test_feature_work_writes_debt_and_paydown_removes_it() -> void:
	var sim := _sim()
	sim.set_split(PackedFloat64Array([1.0, 0.0, 0.0, 0.0]))
	for i in 4:
		sim.tick()
	t.check(sim.debt > 0.0, "features write debt")
	t.check(sim.pending > 0.0, "features accumulate for the next launch")
	var debt_before := sim.debt
	sim.set_split(PackedFloat64Array([0.0, 0.0, 1.0, 0.0]))
	sim.tick()
	t.check(sim.debt < debt_before, "paydown removes debt")


func test_cowboys_write_more_debt_than_perfectionists() -> void:
	var cowboy := _sim(9, 0, T.Trait.COWBOY)
	var careful := _sim(9, 0, T.Trait.PERFECTIONIST)
	for sim: CompanySim in [cowboy, careful]:
		sim.set_split(PackedFloat64Array([1.0, 0.0, 0.0, 0.0]))
		for i in 3:
			sim.tick()
	t.check(cowboy.pending > careful.pending, "cowboys ship more")
	t.check(cowboy.debt / cowboy.pending > careful.debt / careful.pending * 2.0, "cowboys write far more debt per feature")


func test_bug_fixing_removes_bugs() -> void:
	var sim := _sim()
	_launched(sim)
	sim.bugs = 30.0
	sim.set_split(PackedFloat64Array([0.0, 1.0, 0.0, 0.0]))
	sim.tick()
	t.check(sim.bugs < 30.0, "bug fixing closes bugs")


func test_launch_ships_pending_features_with_hype_and_bugs() -> void:
	var sim := _sim()
	sim.pending = 2.0
	t.check(not sim.can_launch().is_empty(), "cannot launch below the MVP size")
	sim.pending = 10.0
	t.eq(sim.launch(), "", "launch succeeds")
	t.check(sim.launched, "launched")
	t.near(sim.features, 10.0, 0.001, "pending became shipped features")
	t.near(sim.pending, 0.0, 0.001, "nothing pending after launch")
	t.check(sim.hype > 0.0, "a launch makes hype")
	t.check(sim.bugs > 0.0, "a launch ships bugs")
	t.eq(sim.version_label(), "v1.0", "first launch is v1.0")
	sim.pending = 5.0
	t.check(not sim.can_launch().is_empty(), "launch cooldown applies")


func test_hiring_respects_office_desks() -> void:
	var sim := _sim()
	t.eq(sim.desks(), 2, "kitchen table seats two")
	t.eq(sim.hire(0), "", "second person fits")
	t.check(not sim.hire(0).is_empty(), "third person does not fit at the kitchen table")
	sim.cash = 100000.0
	t.eq(sim.upgrade_office(), "", "office upgrade")
	t.eq(sim.desks(), 6, "co-working seats six")
	t.near(sim.cash, 100000.0 - float(T.OFFICES[1]["fitout"]), 0.01, "fit-out is paid")
	t.eq(sim.hire(0), "", "hiring works again after moving")


func test_firing_pays_severance_and_hurts_morale() -> void:
	var sim := _sim()
	sim.hire(0)
	var morale_before := sim.staff.morale[0]
	var cash_before := sim.cash
	var salary := sim.staff.salary[1]
	t.eq(sim.fire(1), "", "fire succeeds")
	t.near(sim.cash, cash_before - salary / 52.0 * T.SEVERANCE_WEEKS, 0.01, "severance paid")
	t.check(sim.staff.morale[0] < morale_before, "the team takes it badly")
	t.check(not sim.fire(0).is_empty(), "the founder cannot be fired")


func test_servers_scale_with_customers_and_plan() -> void:
	var sims: Array[CompanySim] = []
	for plan in [0, 2]:
		var sim := _sim()
		_launched(sim)
		sim.customers = PackedFloat64Array([20000.0, 1000.0, 50.0])
		sim.set_server_plan(plan)
		sim.tick()
		sims.append(sim)
	var lean := sims[0].servers
	var safe := sims[1].servers
	t.check(lean > 10, "thousands of customers need many servers (%d)" % lean)
	t.check(safe > lean, "the safe plan provisions more servers (%d vs %d)" % [safe, lean])
	t.check(sims[1].server_cost_week() > sims[0].server_cost_week(), "and costs more")
	t.check(sims[0].utilization > sims[1].utilization, "lean servers run hotter")
	var small := _sim()
	_launched(small)
	small.customers = PackedFloat64Array([200.0, 10.0, 0.0])
	small.tick()
	t.check(small.servers < lean, "fewer customers, fewer servers")


## The weekly chance of an outage rises with technical debt, with servers running hot and with
## autonomous agents; an outage costs reputation and customers. Everyone works on features here, so
## operations cover nothing in every case and only the factor under test changes.
func test_incidents_follow_debt_load_and_agents() -> void:
	var chance := func(setup: Callable) -> float:
		var sim := _sim(11)
		_launched(sim)
		sim.customers = PackedFloat64Array([3000.0, 150.0, 4.0])
		sim.set_split(PackedFloat64Array([1.0, 0.0, 0.0, 0.0]))
		setup.call(sim)
		sim.tick()
		return sim.incident_chance
	var calm: float = chance.call(func(_s: CompanySim) -> void: pass)
	var indebted: float = chance.call(func(s: CompanySim) -> void: s.debt = s.features * 3.0)
	var hot: float = chance.call(func(s: CompanySim) -> void:
		s.set_server_plan(0)
		s.hype = 100.0)
	var agents: float = chance.call(func(s: CompanySim) -> void:
		s.set_token_budget_step(3)
		s.set_agent_tier(2)
		s.set_agent_seats(1))
	t.check(calm > 0.0, "a live product can always fail (%.4f a week)" % calm)
	t.check(indebted > calm, "technical debt raises the outage chance (%.4f vs %.4f)" % [indebted, calm])
	t.check(hot > calm, "lean servers under a hype spike raise it (%.4f vs %.4f)" % [hot, calm])
	t.check(agents > calm, "an autopilot agent raises it (%.4f vs %.4f)" % [agents, calm])
	var hit := _sim(12)
	_launched(hit)
	hit.customers = PackedFloat64Array([3000.0, 150.0, 4.0])
	var reputation := hit.reputation
	var headlines := hit.news.size()
	hit._incident(2)
	t.eq(hit.incidents_total, 1, "the outage is counted")
	t.check(hit.reputation < reputation, "an outage costs reputation")
	t.check(hit.incident_churn > 0.0, "and makes customers leave faster for a while")
	t.check(hit.news.size() > headlines, "and makes the news")


func test_ai_agents_boost_until_tokens_run_out() -> void:
	var base := _sim(4)
	var boosted := _sim(4)
	boosted.set_agent_tier(2)
	boosted.set_agent_seats(1)
	boosted.set_token_budget_step(1)
	base.tick()
	boosted.tick()
	t.check(float(boosted.last["capacity"]) > float(base.last["capacity"]) * 1.3, "an autopilot seat adds output")
	t.check(boosted.tokens_used > 0.0, "the agent spends tokens")
	boosted.tokens_used = boosted.token_budget()
	t.check(not boosted.agents_working(), "agents stop when the budget is spent")
	boosted.tick()
	t.eq(int(boosted.last["active_seats"]), 0, "no active seats without tokens")


func test_auto_top_up_bills_overage() -> void:
	var sim := _sim(4)
	sim.set_agent_tier(2)
	sim.set_agent_seats(1)
	sim.set_token_budget_step(0)
	sim.set_auto_topup(true)
	sim.tick()
	var breakdown: Dictionary = sim.last["breakdown"]
	t.check(float(breakdown["Token overage"]) > 0.0, "tokens beyond the budget are billed at the overage price")


func test_churn_rises_with_bugs_and_price() -> void:
	var sim := _sim()
	_launched(sim, 60.0)
	sim.bugs = 0.0
	var calm := sim.churn_rate(T.SEG_TEAMS)
	sim.bugs = 60.0
	var buggy := sim.churn_rate(T.SEG_TEAMS)
	t.check(buggy > calm * 1.3, "bugs drive churn")
	sim.bugs = 0.0
	sim.set_price_step(T.SEG_TEAMS, 4)
	t.check(sim.churn_rate(T.SEG_TEAMS) > calm, "a higher price drives churn")
	var expensive := sim.attractiveness(T.SEG_TEAMS)
	sim.set_price_step(T.SEG_TEAMS, 0)
	t.check(sim.attractiveness(T.SEG_TEAMS) > expensive, "a lower price attracts more")


func test_marketing_and_reputation_raise_attractiveness() -> void:
	var sim := _sim()
	_launched(sim)
	var base := sim.attractiveness(T.SEG_INDIE)
	sim.set_marketing_step(5)
	var marketed := sim.attractiveness(T.SEG_INDIE)
	t.check(marketed > base, "marketing raises attractiveness")
	sim.reputation = 90.0
	t.check(sim.attractiveness(T.SEG_INDIE) > marketed, "reputation raises attractiveness")


func test_customers_arrive_after_launch() -> void:
	var sim := _sim()
	for i in 3:
		sim.tick()
	t.near(sim.total_customers(), 0.0, 0.0001, "no customers before launch")
	_launched(sim)
	for i in 6:
		sim.tick()
		if sim.has_pending_card():
			sim.resolve_card(0)
	t.check(sim.total_customers() > 1.0, "customers arrive after launch")


func test_crunch_burns_people_out() -> void:
	var crunch := _sim(6)
	var calm := _sim(6)
	crunch.set_crunch(2)
	calm.set_crunch(0)
	for i in 10:
		crunch.tick()
		calm.tick()
		for sim: CompanySim in [crunch, calm]:
			if sim.has_pending_card():
				sim.resolve_card(1)
	t.check(crunch.staff.burnout[0] > calm.staff.burnout[0] + 20.0, "crunch builds burnout")


func test_salary_expectations_hurt_morale_when_unpaid() -> void:
	var sim := _sim()
	sim.hire(0)
	var fair := sim.staff.morale[1]
	sim.staff.salary[1] = sim.staff.expect[1] * 0.6
	for i in 6:
		sim.tick()
		if sim.has_pending_card():
			sim.resolve_card(0)
	t.check(sim.staff.morale[1] < fair, "an underpaid hire loses morale")
	var before := sim.staff.salary[1]
	t.eq(sim.give_raise(1), "", "raise")
	t.check(sim.staff.salary[1] > before, "the raise lands")


## People leave: a small base rate, more when paid below what the market offers them. The founder never does.
func test_people_leave_more_often_when_underpaid() -> void:
	var left := [0, 0]
	var founder_gone := 0
	for k in 2:
		for game_seed in range(1, 41):
			var sim := _sim(game_seed)
			sim.hire(0)
			sim.staff.salary[1] = sim.staff.expect[1] * (0.6 if k == 0 else 1.0)
			for w in 52:
				sim.cash = 1.0e6
				sim.tick()
				if sim.has_pending_card():
					sim.resolve_card(0)
				if sim.staff.count() < 2:
					break
			left[k] += sim.departures
			if sim.staff.count() == 0 or not sim.staff.is_founder(0):
				founder_gone += 1
	t.check(int(left[0]) >= int(left[1]) + 5, "underpaid people leave more often (%d of 40 underpaid hires left in a year, %d of 40 fairly paid)" % [left[0], left[1]])
	t.check(int(left[1]) < 10, "fairly paid people mostly stay (%d of 40 left)" % left[1])
	t.eq(founder_gone, 0, "the founder never quits")


func test_term_sheet_adds_cash_and_dilutes() -> void:
	var sim := _sim()
	var cash := sim.cash
	sim.queue_card("term_sheet", {"investor": "Test Fund", "amount": 500000.0, "valuation": 2500000.0, "dilution": 0.2, "round": 0})
	t.check(sim.has_pending_card(), "term sheet shown as a card")
	sim.resolve_card(0)
	t.near(sim.cash, cash + 500000.0, 0.01, "money arrives")
	t.near(sim.ownership, 0.8, 0.0001, "founder owns 80%")
	t.eq(sim.rounds_done, 1, "one round done")


func test_raise_needs_traction() -> void:
	var sim := _sim()
	sim.rounds_done = 1
	t.check(not sim.raise_block_reason().is_empty(), "a seed round needs a launch and revenue")
	t.check(not sim.start_raise(1).is_empty(), "start_raise refuses")


func test_valuation_rewards_growth() -> void:
	var flat := _sim()
	var growing := _sim()
	for sim: CompanySim in [flat, growing]:
		_launched(sim)
		sim.customers = PackedFloat64Array([2000.0, 200.0, 5.0])
	for i in 13:
		flat.hist_mrr.append(flat.mrr())
		growing.hist_mrr.append(growing.mrr() * 0.5)
	t.check(growing.valuation() > flat.valuation() * 1.3, "doubling MRR in a quarter raises the multiple")


func test_running_out_of_cash_is_bankruptcy() -> void:
	var sim := _sim()
	sim.hire(0)
	sim.cash = 100.0
	sim.tick()
	t.eq(sim.outcome, CompanySim.Outcome.BANKRUPT, "negative cash ends the game")
	var week := sim.week
	sim.tick()
	t.eq(sim.week, week, "no ticks after the end")


func test_arr_target_is_a_win() -> void:
	var sim := _sim()
	_launched(sim)
	sim.customers = PackedFloat64Array([0.0, 0.0, 300.0])
	sim.tick()
	t.eq(sim.outcome, CompanySim.Outcome.WIN_ARR, "ARR above the target wins")
	t.check(sim.is_win(), "is_win")


func test_exit_win_depends_on_the_founders_stake() -> void:
	var big := _sim()
	big.queue_card("acquisition_offer", {"acquirer": "Test Buyer", "offer": T.EXIT_STAKE_TARGET * 1.2})
	big.resolve_card(0)
	t.eq(big.outcome, CompanySim.Outcome.WIN_EXIT, "selling with a big enough stake wins")
	var diluted := _sim()
	diluted.ownership = 0.3
	diluted.queue_card("acquisition_offer", {"acquirer": "Test Buyer", "offer": T.EXIT_STAKE_TARGET * 1.2})
	diluted.resolve_card(0)
	t.eq(diluted.outcome, CompanySim.Outcome.EXIT_SMALL, "the same price with 30% ownership is not a win")


func test_five_years_end_the_game() -> void:
	var sim := _sim()
	sim.week = T.MAX_WEEKS - 1
	sim.cash = 1.0e9
	sim.tick()
	t.eq(sim.outcome, CompanySim.Outcome.TIMEOUT, "week 260 ends the run")


## Added in review: the last week used to read "Y6 W01" and "VOL. 6" in a five-year game.
func test_dates_stay_inside_the_five_years() -> void:
	t.eq(Fmt.date(0), "Y1 W01", "the first week")
	t.eq(Fmt.date(51), "Y1 W52", "the last week of year one")
	t.eq(Fmt.date(52), "Y2 W01", "the first week of year two")
	t.eq(Fmt.date(T.MAX_WEEKS - 1), "Y5 W52", "the last week of year five")
	t.eq(Fmt.date(T.MAX_WEEKS), "Y5 W52", "the end of the game is still year five")
	t.eq(Fmt.year_of(T.MAX_WEEKS), 5, "and the paper's last volume is five")
	t.eq(Fmt.year_of(52), 2, "volume two starts in week 52")


func test_rivals_run_their_own_simulation() -> void:
	var sim := _sim(12)
	var features_before := sim.rivals.features.duplicate()
	var cash_before := sim.rivals.cash.duplicate()
	t.eq(sim.rivals.active[0], 0, "the copycat waits for you to launch")
	_launched(sim)
	for i in 30:
		sim.tick()
		if sim.has_pending_card():
			sim.resolve_card(1)
	t.check(sim.rivals.features[1] > features_before[1], "the incumbent keeps shipping")
	t.check(sim.rivals.cash[2] != cash_before[2], "rivals spend and earn")
	t.eq(sim.rivals.active[0], 1, "the copycat entered after your launch")


func test_office_upgrade_raises_morale_and_capacity() -> void:
	var sim := _sim()
	sim.cash = 1000000.0
	var morale := sim.staff.morale[0]
	sim.upgrade_office()
	t.check(sim.staff.morale[0] > morale, "a better office lifts morale")
	t.check(sim.desks() > 2, "more desks")


func test_campaign_costs_and_boosts() -> void:
	var sim := _sim()
	t.check(not sim.start_campaign(0).is_empty(), "no campaign before launch")
	_launched(sim)
	var base := sim.marketing_presence(T.SEG_INDIE)
	var cash := sim.cash
	t.eq(sim.start_campaign(0), "", "meetup sponsorship starts")
	t.near(sim.cash, cash - float(T.CAMPAIGNS[0]["cost"]), 0.01, "campaign is paid upfront")
	t.check(sim.marketing_presence(T.SEG_INDIE) > base, "campaign raises presence")
	t.check(not sim.start_campaign(0).is_empty(), "the same campaign cannot run twice at once")
