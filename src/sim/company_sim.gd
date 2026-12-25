## The whole company and its market, advanced one week at a time.
##
## Plain RefCounted state over packed arrays: no nodes, no rendering, no global randomness.
## Every random draw goes through `rng`, in a fixed order, so a seed plus the same sequence of
## player actions always produces the same company (tests/test_determinism.gd proves it).
## The UI and the autoplay bots change the company only through the public action methods.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const Staff := preload("res://src/sim/staff.gd")
const Rivals := preload("res://src/sim/rivals.gd")
const EventDeck := preload("res://src/sim/event_deck.gd")
const Names := preload("res://src/sim/names.gd")
const Fmt := preload("res://src/sim/fmt.gd")

enum Outcome { NONE, WIN_ARR, WIN_EXIT, EXIT_SMALL, BANKRUPT, TIMEOUT }
const OUTCOME_NAMES := ["Running", "ARR target reached", "Successful exit", "Sold below target", "Bankrupt", "Five years up"]

const SPLIT_FEATURES := 0
const SPLIT_BUGS := 1
const SPLIT_DEBT := 2
const SPLIT_OPS := 3
const SPLIT_NAMES := ["Features", "Bug fixing", "Debt paydown", "Operations"]

# --- Identity ---------------------------------------------------------------------------------------
var seed_value: int = 0
var rng := RandomNumberGenerator.new()
var market_index: int = 0
var company_name: String = ""
var product_name: String = ""
var founder_trait: int = 0

# --- Calendar and result ----------------------------------------------------------------------------
var week: int = 0
var outcome: int = Outcome.NONE
var exit_price: float = 0.0

# --- Product ---------------------------------------------------------------------------------------
var features: float = 0.0          # shipped features (what customers see)
var pending: float = 0.0           # built, not yet launched
var debt: float = 0.0              # technical debt points
var bugs: float = 0.0              # open known bugs
var launched: bool = false
var first_launch_week: int = -1
var last_launch_week: int = -100
var version_major: int = 0
var version_minor: int = 0
var launches: int = 0
var hype: float = 0.0
var reputation: float = T.START_REPUTATION
var soc2: bool = false

# --- Work ------------------------------------------------------------------------------------------
var split := PackedFloat64Array([0.8, 0.1, 0.05, 0.05])
var crunch: int = 1

# --- Market ----------------------------------------------------------------------------------------
var customers := PackedFloat64Array([0.0, 0.0, 0.0])
var price_step := PackedInt32Array([T.PRICE_DEFAULT_STEP, T.PRICE_DEFAULT_STEP, T.PRICE_DEFAULT_STEP])
var tam := PackedFloat64Array()
var base_price := PackedFloat64Array()
var marketing_step: int = 0
var campaign_ids := PackedInt32Array()
var campaign_until := PackedInt32Array()
var incident_churn: float = 0.0

# --- Servers and operations ------------------------------------------------------------------------
var server_plan: int = 1
var servers: int = 0
var utilization: float = 0.0
var ops_coverage: float = 0.0
var incident_chance: float = 0.0
var incidents_total: int = 0
var last_incident_card_week: int = -100

# --- AI agents -------------------------------------------------------------------------------------
var agent_tier: int = 0
var agent_seats: int = 0
var token_budget_step: int = 0
var tokens_used: float = 0.0          # million tokens used this month
var overage_billed: float = 0.0       # million tokens of overage already paid this month
var overage_due: float = 0.0          # dollars of overage to pay this week
var auto_topup: bool = false
var agents_idle_announced: bool = false

# --- Money -----------------------------------------------------------------------------------------
var cash: float = 0.0
var ownership: float = 1.0
var rounds_done: int = 0
var raising_weeks: int = 0
var raise_dilution: float = 0.2
var raise_retry_week: int = 0
var shopping_weeks: int = 0
var climate: float = 0.0
var pressure: float = 0.0
var held_revenue: float = 0.0
var investors := PackedStringArray()

# --- Office ----------------------------------------------------------------------------------------
var office_tier: int = 0

# --- Temporary modifiers: {"kind", "amount", "until"} ------------------------------------------------
var mods: Array[Dictionary] = []

# --- People ----------------------------------------------------------------------------------------
var staff := Staff.new()
var candidates := Staff.new()
var next_uid: int = 1
var departures: int = 0

# --- Rivals ----------------------------------------------------------------------------------------
var rivals := Rivals.new()

# --- Events ----------------------------------------------------------------------------------------
var event_next: Dictionary = {}       # id -> first week it may appear again
var event_used: Dictionary = {}       # id -> true once shown
var scheduled: Array[Dictionary] = [] # {"due", "id", "choice", "block", "ctx"}
var card_queue: Array[Dictionary] = []
var pending_card: Dictionary = {}     # {"id", "ctx", "week"}; empty when none
var decisions: Array[Dictionary] = [] # {"week", "id", "choice"}

# --- History (one entry per week, index 0 is the founding week) --------------------------------------
var hist_cash := PackedFloat64Array()
var hist_mrr := PackedFloat64Array()
var hist_cust := PackedFloat64Array()   # SEG_COUNT per week
var hist_costs := PackedFloat64Array()
var hist_rep := PackedFloat64Array()
var hist_debt := PackedFloat64Array()
var hist_bugs := PackedFloat64Array()
var hist_team := PackedInt32Array()
var hist_rival := PackedFloat64Array()  # rival count per week (total customers each)
var hist_valuation := PackedFloat64Array()
var news: Array[Dictionary] = []        # {"week", "text", "kind"}

# --- Last week's report, for the UI ----------------------------------------------------------------
var last: Dictionary = {}


# ==================================================================================================
# Setup
# ==================================================================================================

func new_game(game_seed: int, market_choice: int, name_of_company: String, trait_of_founder: int) -> void:
	seed_value = game_seed
	rng.seed = game_seed
	market_index = clampi(market_choice, 0, T.MARKETS.size() - 1)
	var m: Dictionary = T.MARKETS[market_index]
	company_name = name_of_company.strip_edges()
	if company_name.is_empty():
		company_name = Names.company(rng)
	product_name = str(m["product"])
	founder_trait = clampi(trait_of_founder, 0, T.TRAIT_COUNT - 1)
	cash = float(m["cash"])
	climate = float(m["climate"])
	tam = PackedFloat64Array(m["tam"])
	base_price = PackedFloat64Array(m["price"])
	var founder := staff.add(0, Names.person(rng), T.ROLE_ENGINEER, founder_trait, 0.55, 0.0, rng.randi() % 1000000)
	staff.expect[founder] = 0.0
	staff.morale[founder] = 78.0
	rivals.setup(m, rng)
	_refresh_candidates()
	_news("%s IS FOUNDED AT A KITCHEN TABLE" % company_name.to_upper(), "company")
	_record_history()


func market() -> Dictionary:
	return T.MARKETS[market_index]


# ==================================================================================================
# The weekly tick
# ==================================================================================================

func can_tick() -> bool:
	return outcome == Outcome.NONE and pending_card.is_empty()


func tick() -> void:
	if not can_tick():
		return
	week += 1
	last = {}
	if (week - 1) % T.WEEKS_PER_MONTH == 0:
		_new_month()
	_engineering()
	_market()
	_servers_and_incidents()
	_money()
	_people()
	_reputation_and_climate()
	_processes()
	_scheduled_consequences()
	_random_events()
	if week % T.CANDIDATE_REFRESH_WEEKS == 0:
		_refresh_candidates()
	_expire()
	_record_history()
	_check_outcome()


func _new_month() -> void:
	tokens_used = 0.0
	overage_billed = 0.0
	agents_idle_announced = false


# --- Engineering -----------------------------------------------------------------------------------

func _engineering() -> void:
	var n := staff.count()
	var engineers := 0
	var mentors := 0
	for i in n:
		staff.agent[i] = 0
		if staff.roles[i] == T.ROLE_ENGINEER and staff.leave[i] == 0:
			engineers += 1
		if staff.traits[i] == T.Trait.MENTOR:
			mentors += 1
	var coordination := 1.0 / (1.0 + T.TEAM_OVERHEAD * maxf(0.0, engineers - 4.0) * (1.0 - 0.25 * minf(mentors, 3.0) / 3.0))
	var drag := debt_velocity()
	var vmod := velocity_mod()
	var tier := effective_agent_tier()
	var seats_left := agent_seats if agents_working() else 0
	var whisperers := float(mini(staff.count_trait(T.Trait.PROMPT_WHISPERER), 3))
	var boost: float = T.AGENT_BOOST[tier] * (1.0 + 0.4 * whisperers)
	var agent_debt: float = T.AGENT_DEBT[tier] * (1.0 - 0.12 * whisperers)
	var made := 0.0
	var debt_new := 0.0
	var fix := 0.0
	var pay := 0.0
	var ops := 0.0
	var token_use := 0.0
	var capacity := 0.0
	var active_seats := 0
	for i in n:
		if staff.roles[i] != T.ROLE_ENGINEER:
			continue
		var out := staff_output(i)
		if out <= 0.0:
			continue
		var mult := 1.0
		if seats_left > 0:
			seats_left -= 1
			active_seats += 1
			staff.agent[i] = 1
			mult = 1.0 + boost
			var tokens_week: float = T.AGENT_TOKENS_WEEK[tier]
			token_use += tokens_week * out
		var agent_share := (mult - 1.0) / mult
		var c := out * mult * coordination * drag * vmod
		capacity += c
		var f := c * split[SPLIT_FEATURES]
		made += f
		var trait_debt: float = T.TRAIT_DEBT[staff.traits[i]]
		debt_new += f * (trait_debt * (1.0 - agent_share) + agent_debt * agent_share)
		var fx := c * split[SPLIT_BUGS]
		if staff.traits[i] == T.Trait.PERFECTIONIST:
			fx *= 1.25
		fix += fx
		pay += c * split[SPLIT_DEBT]
		ops += c * split[SPLIT_OPS]
		if staff.traits[i] == T.Trait.FIREFIGHTER:
			ops += out * 0.5
	var crunch_debt: float = T.CRUNCH_DEBT[crunch]
	pending += made * T.FEATURE_PER_POINT
	# debt_new is the feature work weighted by each author's debt multiplier (trait or agent).
	debt += debt_new * T.FEATURE_PER_POINT * T.DEBT_PER_FEATURE * crunch_debt
	debt = maxf(0.0, debt - pay * T.DEBT_PAYDOWN_PER_POINT)
	if launched:
		bugs += T.BUG_TRICKLE * sqrt(server_load()) * (1.0 + 2.0 * debt_ratio())
	bugs = maxf(0.0, bugs - fix * T.BUGS_PER_FIX_POINT)
	# Tokens
	tokens_used += token_use
	var budget := token_budget()
	if tokens_used > budget:
		if auto_topup:
			var over := tokens_used - budget - overage_billed
			if over > 0.0:
				overage_due += over * T.TOKEN_PRICE_M * T.TOKEN_OVERAGE_MULT
				overage_billed += over
		elif agent_seats > 0 and not agents_idle_announced:
			agents_idle_announced = true
			_news("AGENTS DOWN TOOLS: THE MONTH'S TOKEN BUDGET IS SPENT", "chaos")
	last["capacity"] = capacity
	last["features_made"] = made * T.FEATURE_PER_POINT
	last["ops_points"] = ops
	last["fix_points"] = fix
	last["active_seats"] = active_seats
	last["tokens_week"] = token_use


func staff_output(i: int) -> float:
	if staff.leave[i] > 0:
		return 0.0
	var base := 0.35 + 1.25 * staff.skill[i]
	var m := 0.6 + 0.6 * staff.morale[i] / 100.0
	var b := 1.0
	if staff.burnout[i] > 50.0:
		b = 1.0 - 0.6 * (staff.burnout[i] - 50.0) / 50.0
	var t: float = T.TRAIT_OUTPUT[staff.traits[i]]
	var c: float = T.CRUNCH_OUTPUT[crunch]
	if staff.traits[i] == T.Trait.NINE_TO_FIVER:
		c = minf(c, 1.0)
	var ramp := 1.0
	if not staff.is_founder(i):
		ramp = clampf(0.5 + float(staff.tenure[i]) / T.RAMP_WEEKS, 0.5, 1.0)
	return base * m * b * t * c * ramp


func role_points(role: int) -> float:
	var total := 0.0
	for i in staff.count():
		if staff.roles[i] == role:
			total += staff_output(i)
	return total


# --- Market ----------------------------------------------------------------------------------------

func _market() -> void:
	var m := market()
	var growth: float = m["tam_growth"]
	for s in T.SEG_COUNT:
		tam[s] *= 1.0 + growth
	var your_price := PackedFloat64Array()
	for s in T.SEG_COUNT:
		your_price.append(price_mult(s))
	for item in rivals.tick(rng, week, features, launched, first_launch_week, climate, your_price):
		_news(str(item["text"]), str(item["kind"]))
	hype *= T.HYPE_DECAY
	var won := PackedFloat64Array([0.0, 0.0, 0.0])
	var lost := PackedFloat64Array([0.0, 0.0, 0.0])
	var rates := PackedFloat64Array([0.0, 0.0, 0.0])
	for s in T.SEG_COUNT:
		var taken := customers[s] + rivals.customers_in(s)
		var remaining := maxf(0.0, tam[s] - taken)
		var buy_rate: float = T.SEG_BUY_RATE[s]
		var shoppers := remaining * buy_rate * (1.0 + hype / 80.0) * (1.0 + 0.1 * climate)
		var mine := attractiveness(s)
		var total := mine + T.NO_PURCHASE_PULL
		var theirs := PackedFloat64Array()
		for k in rivals.count():
			var a := rivals.attractiveness(k, s)
			theirs.append(a)
			total += a
		won[s] = shoppers * mine / total
		for k in rivals.count():
			rivals.add_customers(k, s, shoppers * theirs[k] / total)
		# Churn, part of which walks over to the strongest rival.
		rates[s] = churn_rate(s)
		lost[s] = customers[s] * rates[s]
		var best := best_rival(s)
		if best >= 0:
			var gap_churn := customers[s] * rival_gap(s) * T.RIVAL_SWITCH_CHURN
			rivals.add_customers(best, s, minf(gap_churn, lost[s]))
		# Poaching: customers of weaker rivals come to you.
		var mine_value := product_value(s)
		if launched and mine_value > 0.0:
			for k in rivals.count():
				var theirs_value := rivals.value(k, s)
				if theirs_value <= 0.0 or mine_value <= theirs_value:
					continue
				var lead := minf(mine_value / theirs_value - 1.0, 2.0)
				var moved := rivals.customers[k * T.SEG_COUNT + s] * T.RIVAL_POACH_RATE * lead
				rivals.add_customers(k, s, -moved)
				won[s] += moved
		customers[s] = maxf(0.0, customers[s] + won[s] - lost[s])
	incident_churn *= 0.4
	last["won"] = won
	last["lost"] = lost
	last["churn"] = rates


func attractiveness(s: int) -> float:
	if not launched:
		return 0.0
	var v := product_value(s)
	if v <= 0.0:
		return 0.0
	var elasticity: float = T.SEG_PRICE_ELASTICITY[s]
	var a := v * (0.45 + reputation / 100.0) * (1.0 + hype / 50.0) * marketing_presence(s) * pow(price_mult(s), -elasticity)
	if s == T.SEG_ENTERPRISE:
		a *= enterprise_readiness()
	return a


func product_value(s: int) -> float:
	var req: float = T.SEG_FEATURE_REQ[s]
	if features < req * T.SEG_MIN_FIT:
		return 0.0
	var fit := pow(clampf(features / req, 0.0, 3.0), 0.55)
	return fit * (0.35 + 0.65 * quality() / 100.0)


func enterprise_readiness() -> float:
	var sales := role_points(T.ROLE_GROWTH)
	var r := 0.1 + 0.4 * minf(sales, 5.0)
	if soc2:
		r *= 1.5
	if reputation < 45.0:
		r *= 0.45
	return r


func marketing_presence(s: int) -> float:
	var spend: float = T.MARKETING_STEPS[marketing_step]
	var growth := role_points(T.ROLE_GROWTH)
	var hype_machines := float(staff.count_trait(T.Trait.HYPE_MACHINE))
	var p := 1.0 + T.MARKETING_PRESENCE * sqrt(spend / 1000.0) * (1.0 + 0.15 * growth) + 0.1 * growth
	for c in campaign_ids.size():
		var def: Dictionary = T.CAMPAIGNS[campaign_ids[c]]
		var boost: float = def["boost"][s]
		p += boost * (1.0 + 0.3 * hype_machines)
	return p


func churn_rate(s: int) -> float:
	var q := quality()
	var c: float = T.SEG_BASE_CHURN[s] * (1.3 - 0.6 * q / 100.0)
	c += float(T.SEG_BUG_CHURN[s]) * bug_density()
	c += float(T.SEG_PRICE_CHURN[s]) * maxf(0.0, price_mult(s) - 1.0)
	c += incident_churn * float(T.SEG_INCIDENT_CHURN[s])
	c += rival_gap(s) * T.RIVAL_SWITCH_CHURN
	c += mod_sum("churn")
	c *= 1.0 - 0.35 * support_coverage()
	c *= 1.15 - 0.3 * reputation / 100.0
	return clampf(c, 0.001, 0.35)


func best_rival(s: int) -> int:
	var best := -1
	var best_value := 0.0
	for k in rivals.count():
		var v := rivals.value(k, s)
		if v > best_value:
			best_value = v
			best = k
	return best


func rival_gap(s: int) -> float:
	var k := best_rival(s)
	if k < 0:
		return 0.0
	var mine := product_value(s)
	var theirs := rivals.value(k, s)
	if mine <= 0.0:
		return 0.0
	return clampf(theirs / mine - 1.0, 0.0, 2.0)


func support_coverage() -> float:
	var need := 0.0
	for s in T.SEG_COUNT:
		need += customers[s] / float(T.SEG_SUPPORT_NEED[s])
	if need <= 0.0:
		return 1.0
	return clampf(role_points(T.ROLE_SUPPORT) / need, 0.0, 1.0)


func price_mult(s: int) -> float:
	return T.PRICE_STEPS[price_step[s]]


# --- Servers and incidents ---------------------------------------------------------------------------

func server_load() -> float:
	var total_load := 0.0
	for s in T.SEG_COUNT:
		total_load += customers[s] * float(T.SEG_LOAD[s])
	return total_load


func _servers_and_incidents() -> void:
	var ops_points: float = last.get("ops_points", 0.0)
	if not launched:
		servers = 0
		utilization = 0.0
		ops_coverage = 1.0
		incident_chance = 0.0
		return
	var base_load := server_load()
	var plan_util: float = T.SERVER_PLAN_UTIL[server_plan]
	servers = maxi(1, ceili(base_load / (T.SERVER_CAPACITY * plan_util)))
	utilization = base_load * (1.0 + hype / 150.0) / (servers * T.SERVER_CAPACITY)
	var need := T.OPS_NEED_BASE + T.OPS_NEED_PER_SQRT_SERVER * sqrt(float(servers))
	ops_coverage = ops_points / need
	var p := T.INCIDENT_BASE + T.INCIDENT_SCALE * sqrt(float(servers)) + T.INCIDENT_DEBT * debt_ratio()
	if not has_mod("overload_guard"):
		p += T.INCIDENT_OVERLOAD * maxf(0.0, utilization - 0.85)
	p += T.INCIDENT_BUGS * minf(bug_density(), 1.0)
	if not has_mod("agent_cap"):
		var chaos: float = T.AGENT_CHAOS[effective_agent_tier()]
		p += chaos * float(last.get("active_seats", 0))
	p *= 1.25 - 0.85 * minf(ops_coverage, 1.0)
	if has_mod("freeze"):
		p *= 0.6
	incident_chance = minf(p, T.INCIDENT_MAX)
	if rng.randf() < incident_chance:
		var r := rng.randf() + 0.25 * debt_ratio() - 0.15 * minf(ops_coverage, 1.0)
		var severity := 1
		if r >= 0.92:
			severity = 3
		elif r >= 0.62:
			severity = 2
		_incident(severity)


const INCIDENT_LINES := [
	["LOGIN PAGE SULKS FOR TWENTY MINUTES", "SEARCH RETURNS ONLY THE WORD 'NULL' FOR AN HOUR", "NOTIFICATIONS ARRIVE TWICE, THEN NOT AT ALL"],
	["%s DOWN FOR %d HOURS AFTER A 'ROUTINE' CHANGE", "DATABASE FAILOVER FAILS OVER INTO THE VOID FOR %d HOURS", "BILLING SENDS EVERY CUSTOMER EVERY INVOICE FOR %d HOURS"],
	["TOTAL OUTAGE: %s OFFLINE FOR %d HOURS", "THE STATUS PAGE IS THE ONLY THING STILL UP, FOR %d HOURS"],
]


func _incident(severity: int) -> void:
	var sev := clampi(severity, 1, 3)
	var churn_add: Array = [0.006, 0.02, 0.05]
	var rep_loss: Array = [1.5, 4.0, 9.0]
	var burn_add: Array = [2.0, 5.0, 10.0]
	var morale_loss: Array = [0.0, 2.0, 5.0]
	incident_churn += float(churn_add[sev - 1])
	reputation = clampf(reputation - float(rep_loss[sev - 1]), 0.0, 100.0)
	for i in staff.count():
		if staff.roles[i] == T.ROLE_ENGINEER or staff.traits[i] == T.Trait.FIREFIGHTER:
			var relief := 0.5 if staff.traits[i] == T.Trait.FIREFIGHTER else 1.0
			staff.burnout[i] = clampf(staff.burnout[i] + float(burn_add[sev - 1]) * relief, 0.0, 100.0)
			staff.morale[i] = clampf(staff.morale[i] - float(morale_loss[sev - 1]), 0.0, 100.0)
	if sev == 3:
		cash -= mrr() * 0.1
	incidents_total += 1
	var hours := rng.randi_range(2, 6) if sev == 2 else rng.randi_range(8, 30)
	var lines: Array = INCIDENT_LINES[sev - 1]
	var line: String = lines[rng.randi_range(0, lines.size() - 1)]
	var text := line
	if line.count("%s") == 1:
		text = line % [product_name.to_upper(), hours]
	elif line.count("%d") == 1:
		text = line % hours
	_news(text, "incident")
	if sev >= 2 and week - last_incident_card_week >= 8:
		last_incident_card_week = week
		queue_card("incident_response", {"hours": hours, "severity": sev})


# --- Money -----------------------------------------------------------------------------------------

func mrr() -> float:
	var total := 0.0
	for s in T.SEG_COUNT:
		total += customers[s] * base_price[s] * price_mult(s)
	return total * (1.0 + mod_sum("revenue"))


func arr() -> float:
	return mrr() * 12.0


func weekly_revenue() -> float:
	return mrr() * 12.0 / 52.0


func salaries_week() -> float:
	var total := 0.0
	for i in staff.count():
		total += staff.salary[i] / 52.0
	return total


func server_cost_week() -> float:
	var mult: float = market()["server_mult"]
	return servers * T.SERVER_COST_WEEK * mult * maxf(0.2, 1.0 + mod_sum("server_cost")) * (1.0 - 0.12 * minf(ops_coverage, 1.0))


func agent_cost_week() -> float:
	var seat_month: float = T.AGENT_SEAT_MONTH[agent_tier]
	return agent_seats * seat_month / T.WEEKS_PER_MONTH + token_budget() * T.TOKEN_PRICE_M / T.WEEKS_PER_MONTH


func cost_breakdown() -> Dictionary:
	var office: Dictionary = T.OFFICES[office_tier]
	return {
		"Salaries": salaries_week(),
		"People overhead": staff.count() * T.HEAD_OVERHEAD_WEEK,
		"Office rent": float(office["rent"]),
		"Servers": server_cost_week(),
		"AI agents": agent_cost_week(),
		"Marketing": float(T.MARKETING_STEPS[marketing_step]),
	}


func weekly_costs() -> float:
	var total := 0.0
	for v: float in cost_breakdown().values():
		total += v
	return total


func net_burn() -> float:
	return weekly_costs() - weekly_revenue()


## Weeks of cash left at the current net burn; 999 when the company makes money.
func runway_weeks() -> float:
	var burn := net_burn()
	if burn <= 0.0:
		return 999.0
	return maxf(0.0, cash / burn)


func _money() -> void:
	var revenue := weekly_revenue()
	var received := revenue
	if has_mod("hold_revenue"):
		held_revenue += revenue
		received = 0.0
	else:
		received += held_revenue
		held_revenue = 0.0
	var breakdown := cost_breakdown()
	var costs := 0.0
	for v: float in breakdown.values():
		costs += v
	costs += overage_due
	breakdown["Token overage"] = overage_due
	overage_due = 0.0
	cash += received - costs
	last["revenue"] = revenue
	last["received"] = received
	last["costs"] = costs
	last["breakdown"] = breakdown


func growth_rate_q() -> float:
	var n := hist_mrr.size()
	var now := mrr()
	if n < 13 or hist_mrr[n - 13] < 1000.0:
		return 0.5 if now > 3000.0 else 0.0
	return now / hist_mrr[n - 13] - 1.0


func average_churn() -> float:
	var total := total_customers()
	if total <= 0.0:
		return 0.0
	var c := 0.0
	for s in T.SEG_COUNT:
		c += churn_rate(s) * customers[s]
	return c / total


func valuation() -> float:
	var growth := growth_rate_q()
	var multiple := clampf(3.0 + 10.0 * clampf(growth, -0.3, 1.0), 1.5, 12.0)
	var v := maxf(arr() * multiple, 200000.0 + 8000.0 * features + 40000.0 * staff.count())
	v *= 1.0 + 0.3 * climate
	v *= 0.8 + 0.3 * reputation / 100.0
	v *= clampf(1.1 - 6.0 * average_churn(), 0.6, 1.1)
	v *= maxf(0.3, 1.0 + mod_sum("valuation"))
	if pressure >= 90.0:
		v *= 0.85
	return v


func stake_value() -> float:
	return valuation() * ownership


# --- People ----------------------------------------------------------------------------------------

func market_salary(role: int, skill_value: float) -> float:
	var base: float = T.ROLE_SALARY_BASE[role]
	var per_skill: float = T.ROLE_SALARY_SKILL[role]
	return (base + per_skill * skill_value) * (1.0 + T.SALARY_YEARLY_INFLATION * float(year() - 1))


func _people() -> void:
	var office: Dictionary = T.OFFICES[office_tier]
	var office_morale: float = office["morale"]
	var relief: float = office["relief"]
	var mentors := staff.count_trait(T.Trait.MENTOR)
	var growth_4w := 0.0
	var n := hist_mrr.size()
	if n >= 4 and hist_mrr[n - 4] > 0.0:
		growth_4w = mrr() / hist_mrr[n - 4] - 1.0
	var vibe := 0.0
	if growth_4w > 0.02:
		vibe = 4.0
	elif growth_4w < -0.02:
		vibe = -4.0
	if runway_weeks() < 12.0:
		vibe -= 4.0
	var crunch_burn: float = T.CRUNCH_BURN[crunch]
	var crunch_morale: float = T.CRUNCH_MORALE[crunch]
	var i := staff.count() - 1
	while i >= 0:
		staff.tenure[i] += 1
		var founder := staff.is_founder(i)
		if staff.leave[i] > 0:
			staff.leave[i] -= 1
			staff.burnout[i] = maxf(0.0, staff.burnout[i] - 12.0)
			staff.morale[i] = minf(100.0, staff.morale[i] + 2.0)
			i -= 1
			continue
		var trait_id := staff.traits[i]
		var bd := crunch_burn
		if bd > 0.0:
			bd *= float(T.TRAIT_BURN[trait_id])
		if trait_id == T.Trait.NINE_TO_FIVER:
			bd = minf(bd, 0.0) - 0.5
		bd -= relief
		bd += pressure / 50.0
		if trait_id == T.Trait.NIGHT_OWL:
			bd += 0.5
		if trait_id == T.Trait.PERFECTIONIST and quality() < 50.0:
			bd += 1.0
		staff.burnout[i] = clampf(staff.burnout[i] + bd, 0.0, 100.0)
		var target := 60.0 + office_morale + crunch_morale + vibe - 0.2 * staff.burnout[i] - pressure * 0.05
		if founder:
			target += 6.0
		else:
			target += clampf((staff.salary[i] / maxf(staff.expect[i], 1.0) - 1.0) * 80.0, -25.0, 10.0)
		if mentors > 0 and trait_id != T.Trait.MENTOR:
			target += 2.0
		staff.morale[i] = clampf(staff.morale[i] + (target - staff.morale[i]) * 0.15, 0.0, 100.0)
		# Skill and pay expectations
		var growth := 0.0015
		if mentors > 0 and staff.skill[i] < 0.6:
			growth += 0.0025
		staff.skill[i] = minf(1.0, staff.skill[i] + growth)
		if not founder:
			staff.expect[i] = maxf(staff.expect[i], market_salary(staff.roles[i], staff.skill[i]))
		# Leave and quitting
		if staff.burnout[i] >= 90.0 and rng.randf() < 0.3:
			staff.leave[i] = 2 if founder else 3
			if founder:
				_news("FOUNDER FORCED ONTO A BEACH FOR TWO WEEKS", "people")
			else:
				_news("%s TAKES THREE WEEKS OFF. DOCTOR'S ORDERS." % staff.names[i].to_upper(), "people")
		elif not founder:
			# Everyone leaves eventually: a small base rate, more when paid below what the market
			# offers them, much more when unhappy or burnt out.
			var p := T.QUIT_BASE_WEEKLY
			var underpaid := (staff.expect[i] - staff.salary[i]) / maxf(staff.expect[i], 1.0)
			if underpaid > 0.0:
				p += minf(underpaid, 0.5) * T.QUIT_UNDERPAID_WEEKLY
			var unhappy := staff.morale[i] < 35.0 or staff.burnout[i] > 85.0
			if staff.morale[i] < 35.0:
				p += (35.0 - staff.morale[i]) / 35.0 * 0.06
			if staff.burnout[i] > 85.0:
				p += 0.02
			if rng.randf() < p:
				var poacher := rivals.pick_alive(rng) if not unhappy else -1
				if unhappy:
					_news("%s QUITS: 'I NEED TO FIND MYSELF, ELSEWHERE'" % staff.names[i].to_upper(), "people")
				elif poacher >= 0:
					_news("%s HIRES AWAY %s WITH A BIGGER TITLE AND A WORSE CHAIR" % [rivals.names[poacher].to_upper(), staff.names[i].to_upper()], "people")
				else:
					_news("%s LEAVES TO START A PODCAST ABOUT LEAVING" % staff.names[i].to_upper(), "people")
				_remove_staff(i)
		i -= 1


func _remove_staff(i: int) -> void:
	staff.remove_at(i)
	departures += 1
	for j in staff.count():
		staff.morale[j] = clampf(staff.morale[j] - 3.0, 0.0, 100.0)


func _refresh_candidates() -> void:
	candidates.clear()
	for c in T.CANDIDATE_POOL:
		var role := T.ROLE_ENGINEER
		if c > 0:
			var r := rng.randf()
			if r >= 0.45 and r < 0.75:
				role = T.ROLE_GROWTH
			elif r >= 0.75:
				role = T.ROLE_SUPPORT
		var mean := 0.26 + 0.3 * reputation / 100.0 + 0.03 * office_tier
		var skill_value := clampf(rng.randfn(mean, 0.15), 0.08, 0.95)
		var trait_id := _pick_trait()
		var ask := market_salary(role, skill_value) * rng.randf_range(0.9, 1.2)
		candidates.add(-1, Names.person(rng), role, trait_id, skill_value, ask, rng.randi() % 1000000)


func _pick_trait() -> int:
	var total := 0.0
	for w: float in T.TRAIT_WEIGHTS:
		total += w
	var r := rng.randf() * total
	for t in T.TRAIT_COUNT:
		r -= float(T.TRAIT_WEIGHTS[t])
		if r <= 0.0:
			return t
	return T.TRAIT_COUNT - 1


# --- Reputation, climate, processes -----------------------------------------------------------------

func _reputation_and_climate() -> void:
	var office: Dictionary = T.OFFICES[office_tier]
	var target := 18.0 + 0.45 * quality() + 6.0 * log(1.0 + total_customers()) / log(10.0) + float(office["rep"])
	if not launched:
		target = minf(target, 30.0)
	reputation = clampf(reputation + (target - reputation) * 0.03, 0.0, 100.0)
	climate = clampf(climate * 0.985 + rng.randfn(0.0, 0.05), -1.0, 1.0)
	if rounds_done >= 2:
		var expect: float = T.ROUNDS[mini(rounds_done - 1, T.ROUNDS.size() - 1)]["growth_expect"]
		if growth_rate_q() < expect:
			pressure = minf(100.0, pressure + 1.5)
		else:
			pressure = maxf(0.0, pressure - 1.0)
	else:
		pressure = maxf(0.0, pressure - 0.5)


func _processes() -> void:
	if raising_weeks > 0:
		raising_weeks -= 1
		if raising_weeks == 0:
			_finish_raise()
	if shopping_weeks > 0:
		shopping_weeks -= 1
		if shopping_weeks == 0:
			_finish_shopping()


# ==================================================================================================
# Player actions. Each returns "" on success or a short reason for the UI.
# ==================================================================================================

func set_split(values: PackedFloat64Array) -> void:
	var total := 0.0
	for v in values:
		total += maxf(0.0, v)
	if total <= 0.0:
		return
	for k in 4:
		split[k] = maxf(0.0, values[k]) / total


func set_crunch(level: int) -> void:
	crunch = clampi(level, 0, 2)


func launch_threshold() -> float:
	return T.PATCH_FEATURES if launched else T.MVP_FEATURES


func can_launch() -> String:
	if pending < launch_threshold():
		return "Need %.0f ready features to launch (have %.1f)" % [launch_threshold(), pending]
	if week - last_launch_week < T.LAUNCH_COOLDOWN:
		return "Launched %d weeks ago; the press needs %d" % [week - last_launch_week, T.LAUNCH_COOLDOWN]
	return ""


func launch() -> String:
	var why := can_launch()
	if not why.is_empty():
		return why
	var shipped := pending
	var gap := float(week - last_launch_week)
	var fatigue := clampf(gap / T.LAUNCH_FULL_HYPE_GAP, 0.3, 1.0)
	var ratio := debt_ratio()
	var care := 1.0 - 0.06 * float(mini(staff.count_trait(T.Trait.PERFECTIONIST), 3))
	bugs += shipped * T.LAUNCH_BUG_RATE * (1.0 + 2.0 * ratio) * care
	features += shipped
	pending = 0.0
	var hype_machines := float(staff.count_trait(T.Trait.HYPE_MACHINE))
	var campaign_bonus := 1.3 if campaign_ids.size() > 0 else 1.0
	var gain := minf(60.0, 2.2 * shipped) * (0.6 + reputation / 100.0) * fatigue * (1.0 + 0.25 * hype_machines) * campaign_bonus
	if not launched:
		gain = maxf(gain, 20.0)
	hype = minf(100.0, hype + gain)
	var q := quality()
	if q >= 55.0:
		reputation = minf(100.0, reputation + 1.0 + shipped * 0.05 * q / 100.0)
	elif q < 40.0:
		reputation = maxf(0.0, reputation - 2.0)
	launches += 1
	if not launched:
		launched = true
		first_launch_week = week
		version_major = 1
		version_minor = 0
		servers = 1
	elif shipped >= 15.0:
		version_major += 1
		version_minor = 0
	else:
		version_minor += 1
	last_launch_week = week
	_news("%s SHIPS %s %s" % [company_name.to_upper(), product_name.to_upper(), version_label()], "launch")
	return ""


func version_label() -> String:
	if version_major == 0:
		return "v0 (unreleased)"
	return "v%d.%d" % [version_major, version_minor]


func headcount() -> int:
	return staff.count()


func desks() -> int:
	var office: Dictionary = T.OFFICES[office_tier]
	return int(office["desks"])


func hire(ci: int) -> String:
	if ci < 0 or ci >= candidates.count():
		return "No such candidate"
	if headcount() >= desks():
		return "No free desk: move to a bigger office first"
	var fee := candidates.salary[ci] / 52.0 * T.HIRE_FEE_WEEKS
	if cash < fee:
		return "Not enough cash for the hiring fee (%s)" % Fmt.money(fee)
	cash -= fee
	var uid := next_uid
	next_uid += 1
	var idx := staff.add(uid, candidates.names[ci], candidates.roles[ci], candidates.traits[ci], candidates.skill[ci], candidates.salary[ci], candidates.looks[ci])
	staff.expect[idx] = market_salary(staff.roles[idx], staff.skill[idx])
	_news("%s JOINS AS %s (%s)" % [candidates.names[ci].to_upper(), str(T.ROLE_NAMES[candidates.roles[ci]]).to_upper(), str(T.TRAIT_NAMES[candidates.traits[ci]]).to_upper()], "team")
	candidates.remove_at(ci)
	return ""


func fire(i: int) -> String:
	if i < 0 or i >= staff.count():
		return "No such person"
	if staff.is_founder(i):
		return "Founders cannot fire themselves"
	cash -= staff.salary[i] / 52.0 * T.SEVERANCE_WEEKS
	_news("%s IS LET GO; THE TEAM GOES QUIET" % staff.names[i].to_upper(), "team")
	_remove_staff(i)
	for j in staff.count():
		staff.morale[j] = clampf(staff.morale[j] - 3.0, 0.0, 100.0)
	reputation = maxf(0.0, reputation - 0.5)
	return ""


func give_raise(i: int) -> String:
	if i < 0 or i >= staff.count():
		return "No such person"
	if staff.is_founder(i):
		return "Founders pay themselves in equity"
	staff.salary[i] = maxf(staff.salary[i] * 1.1, staff.expect[i])
	staff.morale[i] = minf(100.0, staff.morale[i] + 6.0)
	return ""


func give_time_off(i: int) -> String:
	if i < 0 or i >= staff.count():
		return "No such person"
	if staff.leave[i] > 0:
		return "Already on leave"
	staff.leave[i] = 1
	staff.burnout[i] = maxf(0.0, staff.burnout[i] - 15.0)
	return ""


func post_job_ad() -> String:
	if cash < T.JOB_AD_COST:
		return "Not enough cash for a job ad"
	cash -= T.JOB_AD_COST
	_refresh_candidates()
	return ""


func set_price_step(s: int, step: int) -> void:
	price_step[s] = clampi(step, 0, T.PRICE_STEPS.size() - 1)


func set_marketing_step(step: int) -> void:
	marketing_step = clampi(step, 0, T.MARKETING_STEPS.size() - 1)


func campaign_block_reason(id: int) -> String:
	if id < 0 or id >= T.CAMPAIGNS.size():
		return "No such campaign"
	var def: Dictionary = T.CAMPAIGNS[id]
	if not launched:
		return "Launch something first"
	if campaign_ids.has(id):
		return "Already running"
	if staff.count_role(T.ROLE_GROWTH) < int(def["needs_growth"]):
		return "Needs %d growth people" % int(def["needs_growth"])
	if cash < float(def["cost"]):
		return "Not enough cash"
	return ""


func start_campaign(id: int) -> String:
	var why := campaign_block_reason(id)
	if not why.is_empty():
		return why
	var def: Dictionary = T.CAMPAIGNS[id]
	cash -= float(def["cost"])
	campaign_ids.append(id)
	campaign_until.append(week + int(def["weeks"]))
	var hype_machines := float(staff.count_trait(T.Trait.HYPE_MACHINE))
	hype = minf(100.0, hype + float(def["hype"]) * (1.0 + 0.3 * hype_machines))
	reputation = minf(100.0, reputation + float(def["rep"]))
	_news("CAMPAIGN: %s" % str(def["name"]).to_upper(), "market")
	return ""


func set_server_plan(plan: int) -> void:
	server_plan = clampi(plan, 0, 2)


func set_agent_tier(tier: int) -> void:
	agent_tier = clampi(tier, 0, 2)


func set_agent_seats(n: int) -> void:
	agent_seats = clampi(n, 0, T.MAX_AGENT_SEATS)


func set_token_budget_step(step: int) -> void:
	token_budget_step = clampi(step, 0, T.TOKEN_BUDGET_STEPS.size() - 1)


func set_auto_topup(on: bool) -> void:
	auto_topup = on


func office_block_reason() -> String:
	if office_tier >= T.OFFICES.size() - 1:
		return "Already in the biggest office"
	var next: Dictionary = T.OFFICES[office_tier + 1]
	if cash < float(next["fitout"]):
		return "Fit-out costs %s" % Fmt.money(float(next["fitout"]))
	return ""


func upgrade_office() -> String:
	var why := office_block_reason()
	if not why.is_empty():
		return why
	var next: Dictionary = T.OFFICES[office_tier + 1]
	cash -= float(next["fitout"])
	office_tier += 1
	for i in staff.count():
		staff.morale[i] = minf(100.0, staff.morale[i] + 5.0)
	_news("%s MOVES INTO %s" % [company_name.to_upper(), str(next["name"]).to_upper()], "company")
	return ""


func next_round() -> Dictionary:
	if rounds_done >= T.ROUNDS.size():
		return {}
	return T.ROUNDS[rounds_done]


func raise_block_reason() -> String:
	var r := next_round()
	if r.is_empty():
		return "No rounds left to raise"
	if raising_weeks > 0:
		return "Already pitching (%d weeks left)" % raising_weeks
	if shopping_weeks > 0:
		return "Busy talking to buyers"
	if week < raise_retry_week:
		return "Investors want to see progress first (week %d)" % raise_retry_week
	if bool(r.get("needs_launch", true)) and not launched:
		return "Launch before raising a %s" % str(r["name"])
	if arr() < float(r["min_arr"]):
		return "A %s needs %s ARR" % [str(r["name"]), Fmt.money(float(r["min_arr"]))]
	return ""


func start_raise(dilution_step: int) -> String:
	var why := raise_block_reason()
	if not why.is_empty():
		return why
	raising_weeks = T.RAISE_WEEKS
	raise_dilution = T.DILUTION_STEPS[clampi(dilution_step, 0, T.DILUTION_STEPS.size() - 1)]
	_news("%s STARTS PITCHING A %s" % [company_name.to_upper(), str(next_round()["name"]).to_upper()], "money")
	return ""


func _finish_raise() -> void:
	var r := next_round()
	if r.is_empty():
		return
	var pre := valuation()
	var chance := clampf(0.2 + 0.6 * pre / float(r["ref_valuation"]) + 0.2 * climate, 0.05, 0.95)
	if rng.randf() < chance:
		var d := raise_dilution
		queue_card("term_sheet", {
			"investor": Names.pick(rng, T.INVESTORS), "amount": pre * d / (1.0 - d),
			"valuation": pre / (1.0 - d), "dilution": d, "round": rounds_done,
		})
	else:
		raise_retry_week = week + T.RAISE_RETRY_WEEKS
		_news("INVESTORS PASS ON %s: 'COME BACK WITH MORE TRACTION'" % company_name.to_upper(), "money")


func shop_block_reason() -> String:
	if not launched:
		return "Nobody buys a product that has not launched"
	if shopping_weeks > 0:
		return "Already talking to buyers (%d weeks left)" % shopping_weeks
	if raising_weeks > 0:
		return "Busy pitching investors"
	if valuation() < T.SHOP_MIN_VALUATION:
		return "Buyers start listening at a %s valuation" % Fmt.money(T.SHOP_MIN_VALUATION)
	return ""


func shop_company() -> String:
	var why := shop_block_reason()
	if not why.is_empty():
		return why
	shopping_weeks = T.SHOP_WEEKS
	_news("BANKERS QUIETLY SHOP %s AROUND" % company_name.to_upper(), "money")
	return ""


func _finish_shopping() -> void:
	var v := valuation()
	var chance := clampf(0.35 + 0.4 * clampf(v / 50000000.0, 0.0, 1.0) + 0.1 * climate, 0.05, 0.95)
	if rng.randf() < chance:
		queue_card("acquisition_offer", {"acquirer": Names.pick(rng, T.ACQUIRERS), "offer": v * rng.randf_range(0.75, 1.15)})
	else:
		_news("NO BUYERS FOR %s THIS TIME; BANKERS SEND AN INVOICE" % company_name.to_upper(), "money")
		cash -= 15000.0


# ==================================================================================================
# Events
# ==================================================================================================

func has_pending_card() -> bool:
	return not pending_card.is_empty()


func queue_card(id: String, ctx: Dictionary) -> void:
	var card := {"id": id, "ctx": ctx, "week": week}
	if pending_card.is_empty():
		_show_card(card)
	else:
		card_queue.append(card)


func _show_card(card: Dictionary) -> void:
	pending_card = card
	var def := EventDeck.get_def(str(card["id"]))
	var ctx: Dictionary = card["ctx"]
	_news(render(str(def["headline"]), ctx), str(def["kind"]))


func _random_events() -> void:
	if has_pending_card() or week < T.EVENT_GRACE_WEEKS:
		return
	if launched and week >= 52 and raising_weeks == 0 and shopping_weeks == 0:
		var v := valuation()
		if v >= T.OFFER_MIN_VALUATION and rng.randf() < 0.012:
			queue_card("acquisition_offer", {"acquirer": Names.pick(rng, T.ACQUIRERS), "offer": v * rng.randf_range(0.75, 1.15)})
			return
	var chance := T.EVENT_CHANCE
	if year() >= 3:
		chance += T.EVENT_CHANCE_LATE
	if rng.randf() >= chance:
		return
	var options: Array[Dictionary] = []
	var weights := PackedFloat64Array()
	var total := 0.0
	for def in EventDeck.all():
		var id := str(def["id"])
		if bool(def.get("once", false)) and event_used.has(id):
			continue
		if int(event_next.get(id, 0)) > week:
			continue
		var ctx := _eligible(def)
		if ctx.is_empty():
			continue
		options.append({"id": id, "ctx": ctx})
		var w: float = def["weight"]
		weights.append(w)
		total += w
	if options.is_empty() or total <= 0.0:
		return
	var r := rng.randf() * total
	for i in options.size():
		r -= weights[i]
		if r <= 0.0:
			queue_card(str(options[i]["id"]), options[i]["ctx"])
			return
	queue_card(str(options[options.size() - 1]["id"]), options[options.size() - 1]["ctx"])


## Returns the card context when the event may appear now, or an empty Dictionary.
func _eligible(def: Dictionary) -> Dictionary:
	var req: Dictionary = def.get("requires", {})
	var ctx := {"subject": -1, "rival": -1}
	for key: String in req.keys():
		var v: Variant = req[key]
		match key:
			"system":
				return {}
			"launched":
				if bool(v) != launched:
					return {}
			"min_week":
				if week < int(v):
					return {}
			"min_customers":
				if total_customers() < float(v):
					return {}
			"min_team":
				if staff.count() < int(v):
					return {}
			"agents_min_tier":
				if agent_seats == 0 or effective_agent_tier() < int(v):
					return {}
			"token_budget":
				if token_budget() <= 0.0 or has_mod("agent_guard") or agent_seats == 0:
					return {}
			"raised":
				if (rounds_done > 0) != bool(v):
					return {}
			"min_valuation":
				if valuation() < float(v):
					return {}
			"min_mrr":
				if mrr() < float(v):
					return {}
			"max_runway":
				if runway_weeks() > float(v):
					return {}
			"min_bugs":
				if bugs < float(v):
					return {}
			"min_debt_ratio":
				if debt_ratio() < float(v):
					return {}
			"rival_alive":
				var k := _pick_rival(-1)
				if k < 0:
					return {}
				ctx["rival"] = k
			"rival_style":
				var k2 := _pick_rival(int(v))
				if k2 < 0:
					return {}
				ctx["rival"] = k2
			"office_min":
				if office_tier < int(v):
					return {}
			"min_features":
				if features < float(v):
					return {}
			"min_pending":
				if pending < float(v):
					return {}
			"no_soc2":
				if soc2:
					return {}
			"min_pressure":
				if pressure < float(v):
					return {}
			"min_reputation":
				if reputation < float(v):
					return {}
			"subject":
				var i := _pick_subject(str(v))
				if i < 0:
					return {}
				ctx["subject"] = staff.uids[i]
	return ctx


func _pick_rival(style: int) -> int:
	var options := PackedInt32Array()
	for k in rivals.count():
		if rivals.is_in_market(k) and (style < 0 or rivals.styles[k] == style):
			options.append(k)
	if options.is_empty():
		return -1
	return options[rng.randi_range(0, options.size() - 1)]


func _pick_subject(kind: String) -> int:
	var options := PackedInt32Array()
	var best := -1
	var best_score := -1.0
	for i in staff.count():
		if staff.leave[i] > 0:
			continue
		var trait_id := staff.traits[i]
		var founder := staff.is_founder(i)
		match kind:
			"founder":
				if founder:
					return i
			"cowboy":
				if trait_id == T.Trait.COWBOY:
					options.append(i)
			"night_owl":
				if trait_id == T.Trait.NIGHT_OWL:
					options.append(i)
			"perfectionist":
				if trait_id == T.Trait.PERFECTIONIST:
					options.append(i)
			"mentor":
				if trait_id == T.Trait.MENTOR:
					options.append(i)
			"junior":
				if not founder and staff.roles[i] == T.ROLE_ENGINEER and staff.skill[i] < T.JUNIOR_SKILL:
					options.append(i)
			"engineer":
				if staff.roles[i] == T.ROLE_ENGINEER:
					options.append(i)
			"any":
				options.append(i)
			"burned_out":
				if staff.burnout[i] >= 75.0 and staff.burnout[i] > best_score:
					best_score = staff.burnout[i]
					best = i
			"best_engineer":
				if not founder and staff.roles[i] == T.ROLE_ENGINEER and staff.skill[i] > best_score:
					best_score = staff.skill[i]
					best = i
	if best >= 0:
		return best
	if options.is_empty():
		return -1
	return options[rng.randi_range(0, options.size() - 1)]


func resolve_card(choice: int) -> void:
	if pending_card.is_empty():
		return
	var id := str(pending_card["id"])
	var def := EventDeck.get_def(id)
	var choices: Array = def["choices"]
	var c := clampi(choice, 0, choices.size() - 1)
	var picked: Dictionary = choices[c]
	var ctx: Dictionary = pending_card["ctx"]
	pending_card = {}
	event_used[id] = true
	event_next[id] = week + int(def.get("cooldown", 26))
	decisions.append({"week": week, "id": id, "choice": c})
	_apply(picked.get("now", {}), ctx)
	var blocks: Array = picked.get("later", [])
	for b in blocks.size():
		var block: Dictionary = blocks[b]
		var delay: Array = block["delay"]
		var due := week + rng.randi_range(int(delay[0]), int(delay[1]))
		scheduled.append({"due": due, "id": id, "choice": c, "block": b, "ctx": ctx})
	if pending_card.is_empty() and not card_queue.is_empty() and outcome == Outcome.NONE:
		_show_card(card_queue.pop_front())


func _scheduled_consequences() -> void:
	var remaining: Array[Dictionary] = []
	var due_now: Array[Dictionary] = []
	for entry in scheduled:
		if int(entry["due"]) <= week:
			due_now.append(entry)
		else:
			remaining.append(entry)
	scheduled = remaining
	for entry in due_now:
		var def := EventDeck.get_def(str(entry["id"]))
		var choice: Dictionary = def["choices"][int(entry["choice"])]
		var block: Dictionary = choice["later"][int(entry["block"])]
		var outcomes: Array = block["outcomes"]
		var r := rng.randf()
		var picked: Dictionary = outcomes[outcomes.size() - 1]
		for o: Variant in outcomes:
			var oc: Dictionary = o
			r -= float(oc["p"])
			if r <= 0.0:
				picked = oc
				break
		var ctx: Dictionary = entry["ctx"]
		_news(render(str(picked["headline"]), ctx), "followup")
		_apply(picked.get("effects", {}), ctx)


## Fills {name}, {rival}, {amount}... in event text.
func render(text: String, ctx: Dictionary) -> String:
	var out := text
	var subject := staff.index_of(int(ctx.get("subject", -1)))
	var who := staff.names[subject] if subject >= 0 else "Someone"
	var rival_index := int(ctx.get("rival", -1))
	var rival := rivals.names[rival_index] if rival_index >= 0 else "A rival"
	var investor := str(ctx.get("investor", investors[investors.size() - 1] if not investors.is_empty() else "An investor"))
	var round_index := int(ctx.get("round", rounds_done))
	var round_name := str(T.ROUNDS[mini(round_index, T.ROUNDS.size() - 1)]["name"])
	var amount := float(ctx.get("amount", ctx.get("offer", 0.0)))
	var dilution := float(ctx.get("dilution", 0.0))
	var offer := float(ctx.get("offer", 0.0))
	var pairs := {
		"{name}": who, "{rival}": rival, "{company}": company_name, "{product}": product_name,
		"{investor}": investor, "{acquirer}": str(ctx.get("acquirer", "A buyer")),
		"{amount}": Fmt.money(amount), "{valuation}": Fmt.money(float(ctx.get("valuation", 0.0))),
		"{stake}": Fmt.money(offer * ownership), "{target}": Fmt.money(T.EXIT_STAKE_TARGET),
		"{dilution}": Fmt.pct(dilution), "{round}": round_name,
		"{own_before}": Fmt.pct(ownership, 1), "{own_after}": Fmt.pct(ownership * (1.0 - dilution), 1),
		"{hours}": str(int(ctx.get("hours", 4))),
	}
	# Headlines are set in capitals: names dropped into them are shouted too.
	var bare := text
	for key: String in pairs.keys():
		bare = bare.replace(key, "")
	var shout := bare == bare.to_upper()
	for key: String in pairs.keys():
		if out.contains(key):
			var value := str(pairs[key])
			out = out.replace(key, value.to_upper() if shout else value)
	return out


## Applies a dictionary of effects (see EventDeck.KNOWN_EFFECTS) with the card's context.
func _apply(effects: Dictionary, ctx: Dictionary) -> void:
	var subject := staff.index_of(int(ctx.get("subject", -1)))
	for key: String in effects.keys():
		var v: Variant = effects[key]
		match key:
			"cash":
				cash += float(v)
			"cash_burn":
				cash += float(v) * weekly_costs()
			"cash_mrr":
				cash += float(v) * mrr()
			"reputation":
				reputation = clampf(reputation + float(v), 0.0, 100.0)
			"hype":
				hype = clampf(hype + float(v), 0.0, 100.0)
			"morale_all":
				for i in staff.count():
					staff.morale[i] = clampf(staff.morale[i] + float(v), 0.0, 100.0)
			"burnout_all":
				for i in staff.count():
					staff.burnout[i] = clampf(staff.burnout[i] + float(v), 0.0, 100.0)
			"skill_all":
				for i in staff.count():
					staff.skill[i] = clampf(staff.skill[i] + float(v), 0.0, 1.0)
			"morale_subject":
				if subject >= 0:
					staff.morale[subject] = clampf(staff.morale[subject] + float(v), 0.0, 100.0)
			"burnout_subject":
				if subject >= 0:
					staff.burnout[subject] = clampf(staff.burnout[subject] + float(v), 0.0, 100.0)
			"skill_subject":
				if subject >= 0:
					staff.skill[subject] = clampf(staff.skill[subject] + float(v), 0.0, 1.0)
			"leave_subject":
				if subject >= 0:
					staff.leave[subject] = maxi(staff.leave[subject], int(v))
			"quit_subject":
				if subject >= 0 and bool(v) and not staff.is_founder(subject):
					_news("%s HAS LEFT THE COMPANY" % staff.names[subject].to_upper(), "people")
					_remove_staff(subject)
					subject = -1
			"salary_subject":
				if subject >= 0 and not staff.is_founder(subject):
					staff.salary[subject] *= float(v)
					staff.expect[subject] = maxf(staff.expect[subject], staff.salary[subject])
			"debt":
				debt = maxf(0.0, debt + float(v))
			"debt_pct":
				debt = maxf(0.0, debt * (1.0 + float(v)))
			"bugs":
				bugs = maxf(0.0, bugs + float(v))
			"bugs_pct":
				bugs = maxf(0.0, bugs * (1.0 + float(v)))
			"features":
				features = maxf(0.0, features + float(v))
			"pending":
				pending = maxf(0.0, pending + float(v))
			"customers_pct":
				for s in T.SEG_COUNT:
					customers[s] = maxf(0.0, customers[s] * (1.0 + float(v)))
			"customers_add":
				var pair: Array = v
				var seg := clampi(int(pair[0]), 0, T.SEG_COUNT - 1)
				customers[seg] = maxf(0.0, customers[seg] + float(pair[1]))
			"churn", "velocity", "valuation", "server_cost", "revenue_mod":
				var mod: Array = v
				var kind := "revenue" if key == "revenue_mod" else key
				add_mod(kind, float(mod[0]), int(mod[1]))
			"incident":
				if launched:
					_incident(int(v))
			"tokens_all":
				tokens_used = maxf(tokens_used, token_budget())
				if not auto_topup and agent_seats > 0:
					agents_idle_announced = true
			"token_topup":
				cash -= token_budget() * T.TOKEN_PRICE_M
				tokens_used = 0.0
				agents_idle_announced = false
			"agent_cap", "agent_guard", "overload_guard", "freeze", "hold_revenue":
				add_mod(key, 0.0, int(v))
			"climate":
				climate = clampf(climate + float(v), -1.0, 1.0)
			"rival_boost":
				var k := int(ctx.get("rival", -1))
				if k < 0:
					k = _pick_rival(-1)
				if k >= 0:
					rivals.aggression[k] += float(v)
					rivals.hype[k] = minf(100.0, rivals.hype[k] + 40.0 * float(v))
					rivals.cash[k] += 3000000.0 * float(v)
			"rival_hit":
				var k3 := int(ctx.get("rival", -1))
				if k3 >= 0:
					rivals.quality[k3] = maxf(10.0, rivals.quality[k3] - float(v))
					rivals.rep[k3] = maxf(0.0, rivals.rep[k3] - float(v))
			"soc2":
				soc2 = soc2 or bool(v)
			"pressure":
				pressure = clampf(pressure + float(v), 0.0, 100.0)
			"marketing_mult":
				set_marketing_step(_marketing_step_for(float(T.MARKETING_STEPS[marketing_step]) * float(v)))
			"price_up":
				for s in T.SEG_COUNT:
					set_price_step(s, price_step[s] + int(v))
			"dilute":
				ownership *= 1.0 - float(v)
				investors.append("Friendly angel")
			"exit_accept":
				_accept_exit(ctx)
			"exit_reoffer":
				var again := ctx.duplicate()
				again["offer"] = float(ctx.get("offer", 0.0)) * float(v)
				queue_card("acquisition_offer", again)
			"round_accept":
				_accept_round(ctx)
			"round_reoffer":
				var better := ctx.duplicate()
				better["amount"] = float(ctx.get("amount", 0.0)) * float(v)
				better["valuation"] = float(ctx.get("valuation", 0.0)) * float(v)
				queue_card("term_sheet", better)
			_:
				push_warning("unknown effect " + key)


func _accept_round(ctx: Dictionary) -> void:
	var amount := float(ctx.get("amount", 0.0))
	var d := float(ctx.get("dilution", 0.0))
	var r: Dictionary = T.ROUNDS[mini(int(ctx.get("round", rounds_done)), T.ROUNDS.size() - 1)]
	cash += amount
	ownership *= 1.0 - d
	rounds_done += 1
	investors.append(str(ctx.get("investor", "An investor")))
	pressure = maxf(pressure, 10.0)
	_news("%s RAISES %s %s FROM %s" % [company_name.to_upper(), Fmt.money(amount), str(r["name"]).to_upper(), str(ctx.get("investor", "")).to_upper()], "money")


func _accept_exit(ctx: Dictionary) -> void:
	exit_price = float(ctx.get("offer", 0.0))
	var stake := exit_price * ownership
	outcome = Outcome.WIN_EXIT if stake >= T.EXIT_STAKE_TARGET else Outcome.EXIT_SMALL
	_news("%s BUYS %s FOR %s" % [str(ctx.get("acquirer", "A buyer")).to_upper(), company_name.to_upper(), Fmt.money(exit_price)], "money")


## Short readable summary of a choice's immediate effects, for the card buttons.
func effect_summary(effects: Dictionary) -> String:
	var parts := PackedStringArray()
	for key: String in effects.keys():
		var v: Variant = effects[key]
		match key:
			"cash":
				parts.append(_signed_money(float(v)))
			"cash_burn":
				parts.append(_signed_money(float(v) * weekly_costs()))
			"cash_mrr":
				parts.append(_signed_money(float(v) * mrr()))
			"reputation":
				parts.append("%+d reputation" % int(v))
			"hype":
				parts.append("%+d hype" % int(v))
			"morale_all":
				parts.append("%+d team morale" % int(v))
			"burnout_all":
				parts.append("%+d team burnout" % int(v))
			"velocity":
				var m: Array = v
				parts.append("%+d%% velocity for %d wk" % [int(float(m[0]) * 100.0), int(m[1])])
			"features":
				parts.append("+%d features" % int(v))
			"pending":
				parts.append("+%d ready features" % int(v))
			"debt":
				parts.append("%+d debt" % int(v))
			"bugs":
				parts.append("%+d bugs" % int(v))
			"quit_subject":
				parts.append("they leave")
			"salary_subject":
				parts.append("salary x%.1f" % float(v))
			"dilute":
				parts.append("-%s of the company" % Fmt.pct(float(v)))
			"hold_revenue":
				parts.append("revenue held %d wk" % int(v))
			"server_cost":
				var sc: Array = v
				parts.append("%+d%% server costs" % int(float(sc[0]) * 100.0))
			"freeze":
				parts.append("deploy freeze %d wk" % int(v))
			"token_topup":
				parts.append(_signed_money(-token_budget() * T.TOKEN_PRICE_M))
			"pressure":
				parts.append("%+d board pressure" % int(v))
	return ", ".join(parts)


func _signed_money(v: float) -> String:
	return ("+" + Fmt.money(v)) if v > 0.0 else Fmt.money(v)


# ==================================================================================================
# Modifiers, derived values and bookkeeping
# ==================================================================================================

func add_mod(kind: String, amount: float, weeks: int) -> void:
	mods.append({"kind": kind, "amount": amount, "until": week + weeks})


func has_mod(kind: String) -> bool:
	for m in mods:
		if str(m["kind"]) == kind and int(m["until"]) >= week:
			return true
	return false


func mod_sum(kind: String) -> float:
	var total := 0.0
	for m in mods:
		if str(m["kind"]) == kind and int(m["until"]) >= week:
			total += float(m["amount"])
	return total


func mod_weeks_left(kind: String) -> int:
	var left := 0
	for m in mods:
		if str(m["kind"]) == kind:
			left = maxi(left, int(m["until"]) - week)
	return left


func velocity_mod() -> float:
	var v := 1.0 + mod_sum("velocity")
	if has_mod("freeze"):
		v -= 0.08
	return clampf(v, 0.2, 2.0)


func effective_agent_tier() -> int:
	return 0 if has_mod("agent_cap") else agent_tier


func token_budget() -> float:
	return T.TOKEN_BUDGET_STEPS[token_budget_step]


func agents_working() -> bool:
	return agent_seats > 0 and (auto_topup or tokens_used < token_budget())


func debt_ratio() -> float:
	return debt / (features + pending + 10.0)


func debt_velocity() -> float:
	return 1.0 / (1.0 + T.DEBT_VELOCITY_DRAG * debt_ratio())


func code_quality() -> float:
	return 100.0 / (1.0 + 2.5 * pow(debt_ratio(), 1.3))


func bug_density() -> float:
	return bugs / (features + 5.0)


func quality() -> float:
	return clampf(100.0 - 130.0 * bug_density() - 0.3 * (100.0 - code_quality()), 5.0, 100.0)


func total_customers() -> float:
	var total := 0.0
	for c in customers:
		total += c
	return total


func year() -> int:
	return int(week / float(T.WEEKS_PER_YEAR)) + 1


func _marketing_step_for(amount: float) -> int:
	var best := 0
	var best_gap := INF
	for i in T.MARKETING_STEPS.size():
		var gap := absf(float(T.MARKETING_STEPS[i]) - amount)
		if gap < best_gap:
			best_gap = gap
			best = i
	return best


func _expire() -> void:
	var kept: Array[Dictionary] = []
	for m in mods:
		if int(m["until"]) >= week:
			kept.append(m)
	mods = kept
	var i := campaign_ids.size() - 1
	while i >= 0:
		if campaign_until[i] < week:
			campaign_ids.remove_at(i)
			campaign_until.remove_at(i)
		i -= 1


func _news(text: String, kind: String) -> void:
	news.append({"week": week, "text": text, "kind": kind})


func _record_history() -> void:
	hist_cash.append(cash)
	hist_mrr.append(mrr())
	for s in T.SEG_COUNT:
		hist_cust.append(customers[s])
	hist_costs.append(float(last.get("costs", weekly_costs())))
	hist_rep.append(reputation)
	hist_debt.append(debt)
	hist_bugs.append(bugs)
	hist_team.append(staff.count())
	for k in rivals.count():
		hist_rival.append(rivals.customers_of(k))
	hist_valuation.append(valuation())


func _check_outcome() -> void:
	if outcome != Outcome.NONE:
		return
	if arr() >= T.ARR_TARGET:
		outcome = Outcome.WIN_ARR
		_news("%s PASSES %s IN ANNUAL RECURRING REVENUE" % [company_name.to_upper(), Fmt.money(T.ARR_TARGET)], "company")
	elif cash < 0.0:
		outcome = Outcome.BANKRUPT
		_news("%s RUNS OUT OF MONEY. THE DOMAIN NAME IS FOR SALE." % company_name.to_upper(), "company")
	elif week >= T.MAX_WEEKS:
		outcome = Outcome.TIMEOUT
		_news("FIVE YEARS IN, %s IS STILL HERE" % company_name.to_upper(), "company")


func is_win() -> bool:
	return outcome == Outcome.WIN_ARR or outcome == Outcome.WIN_EXIT


# ==================================================================================================
# Save and load (the versioned file wrapper lives in save_codec.gd)
# ==================================================================================================

func to_dict() -> Dictionary:
	return {
		"seed": seed_value, "rng_state": str(rng.state), "market_index": market_index,
		"company_name": company_name, "product_name": product_name, "founder_trait": founder_trait,
		"week": week, "outcome": outcome, "exit_price": exit_price,
		"features": features, "pending": pending, "debt": debt, "bugs": bugs, "launched": launched,
		"first_launch_week": first_launch_week, "last_launch_week": last_launch_week,
		"version_major": version_major, "version_minor": version_minor, "launches": launches,
		"hype": hype, "reputation": reputation, "soc2": soc2,
		"split": Array(split), "crunch": crunch,
		"customers": Array(customers), "price_step": Array(price_step), "tam": Array(tam),
		"base_price": Array(base_price), "marketing_step": marketing_step,
		"campaign_ids": Array(campaign_ids), "campaign_until": Array(campaign_until), "incident_churn": incident_churn,
		"server_plan": server_plan, "servers": servers, "utilization": utilization, "ops_coverage": ops_coverage,
		"incident_chance": incident_chance, "incidents_total": incidents_total, "last_incident_card_week": last_incident_card_week,
		"agent_tier": agent_tier, "agent_seats": agent_seats, "token_budget_step": token_budget_step,
		"tokens_used": tokens_used, "overage_billed": overage_billed, "overage_due": overage_due,
		"auto_topup": auto_topup, "agents_idle_announced": agents_idle_announced,
		"cash": cash, "ownership": ownership, "rounds_done": rounds_done, "raising_weeks": raising_weeks,
		"raise_dilution": raise_dilution, "raise_retry_week": raise_retry_week, "shopping_weeks": shopping_weeks,
		"climate": climate, "pressure": pressure, "held_revenue": held_revenue, "investors": Array(investors),
		"office_tier": office_tier, "mods": mods.duplicate(true),
		"staff": staff.to_dict(), "candidates": candidates.to_dict(), "next_uid": next_uid, "departures": departures,
		"rivals": rivals.to_dict(),
		"event_next": event_next.duplicate(), "event_used": event_used.duplicate(),
		"scheduled": scheduled.duplicate(true), "card_queue": card_queue.duplicate(true),
		"pending_card": pending_card.duplicate(true), "decisions": decisions.duplicate(true),
		"hist_cash": Array(hist_cash), "hist_mrr": Array(hist_mrr), "hist_cust": Array(hist_cust),
		"hist_costs": Array(hist_costs), "hist_rep": Array(hist_rep), "hist_debt": Array(hist_debt),
		"hist_bugs": Array(hist_bugs), "hist_team": Array(hist_team), "hist_rival": Array(hist_rival),
		"hist_valuation": Array(hist_valuation), "news": news.duplicate(true), "last": _last_for_save(),
	}


func _last_for_save() -> Dictionary:
	var out := {}
	for key: String in last.keys():
		var v: Variant = last[key]
		if v is PackedFloat64Array:
			out[key] = Array(v)
		elif v is Dictionary:
			out[key] = (v as Dictionary).duplicate()
		else:
			out[key] = v
	return out


func from_dict(d: Dictionary) -> void:
	seed_value = int(d["seed"])
	rng.seed = seed_value
	rng.state = str(d["rng_state"]).to_int()
	market_index = int(d["market_index"])
	company_name = str(d["company_name"])
	product_name = str(d["product_name"])
	founder_trait = int(d["founder_trait"])
	week = int(d["week"])
	outcome = int(d["outcome"])
	exit_price = float(d["exit_price"])
	features = float(d["features"])
	pending = float(d["pending"])
	debt = float(d["debt"])
	bugs = float(d["bugs"])
	launched = bool(d["launched"])
	first_launch_week = int(d["first_launch_week"])
	last_launch_week = int(d["last_launch_week"])
	version_major = int(d["version_major"])
	version_minor = int(d["version_minor"])
	launches = int(d["launches"])
	hype = float(d["hype"])
	reputation = float(d["reputation"])
	soc2 = bool(d["soc2"])
	split = PackedFloat64Array(d["split"])
	crunch = int(d["crunch"])
	customers = PackedFloat64Array(d["customers"])
	price_step = PackedInt32Array(d["price_step"])
	tam = PackedFloat64Array(d["tam"])
	base_price = PackedFloat64Array(d["base_price"])
	marketing_step = int(d["marketing_step"])
	campaign_ids = PackedInt32Array(d["campaign_ids"])
	campaign_until = PackedInt32Array(d["campaign_until"])
	incident_churn = float(d["incident_churn"])
	server_plan = int(d["server_plan"])
	servers = int(d["servers"])
	utilization = float(d["utilization"])
	ops_coverage = float(d["ops_coverage"])
	incident_chance = float(d["incident_chance"])
	incidents_total = int(d["incidents_total"])
	last_incident_card_week = int(d["last_incident_card_week"])
	agent_tier = int(d["agent_tier"])
	agent_seats = int(d["agent_seats"])
	token_budget_step = int(d["token_budget_step"])
	tokens_used = float(d["tokens_used"])
	overage_billed = float(d["overage_billed"])
	overage_due = float(d["overage_due"])
	auto_topup = bool(d["auto_topup"])
	agents_idle_announced = bool(d["agents_idle_announced"])
	cash = float(d["cash"])
	ownership = float(d["ownership"])
	rounds_done = int(d["rounds_done"])
	raising_weeks = int(d["raising_weeks"])
	raise_dilution = float(d["raise_dilution"])
	raise_retry_week = int(d["raise_retry_week"])
	shopping_weeks = int(d["shopping_weeks"])
	climate = float(d["climate"])
	pressure = float(d["pressure"])
	held_revenue = float(d["held_revenue"])
	investors = PackedStringArray(d["investors"])
	office_tier = int(d["office_tier"])
	mods.assign(_int_fields(d["mods"], ["until"]))
	staff = Staff.new()
	staff.from_dict(d["staff"])
	candidates = Staff.new()
	candidates.from_dict(d["candidates"])
	next_uid = int(d["next_uid"])
	departures = int(d["departures"])
	rivals = Rivals.new()
	rivals.from_dict(d["rivals"])
	event_next = {}
	var en: Dictionary = d["event_next"]
	for key: String in en.keys():
		event_next[key] = int(en[key])
	event_used = (d["event_used"] as Dictionary).duplicate()
	scheduled.assign(_card_list(d["scheduled"]))
	card_queue.assign(_card_list(d["card_queue"]))
	var pc: Dictionary = d["pending_card"]
	pending_card = {} if pc.is_empty() else _card_list([pc])[0]
	decisions.assign(_int_fields(d["decisions"], ["week", "choice"]))
	hist_cash = PackedFloat64Array(d["hist_cash"])
	hist_mrr = PackedFloat64Array(d["hist_mrr"])
	hist_cust = PackedFloat64Array(d["hist_cust"])
	hist_costs = PackedFloat64Array(d["hist_costs"])
	hist_rep = PackedFloat64Array(d["hist_rep"])
	hist_debt = PackedFloat64Array(d["hist_debt"])
	hist_bugs = PackedFloat64Array(d["hist_bugs"])
	hist_team = PackedInt32Array(d["hist_team"])
	hist_rival = PackedFloat64Array(d["hist_rival"])
	hist_valuation = PackedFloat64Array(d["hist_valuation"])
	news.assign(_int_fields(d["news"], ["week"]))
	last = {}
	var saved_last: Dictionary = d["last"]
	for key: String in saved_last.keys():
		var v: Variant = saved_last[key]
		if key in ["won", "lost", "churn"]:
			last[key] = PackedFloat64Array(v)
		elif key == "active_seats":
			last[key] = int(v)
		else:
			last[key] = v


## JSON turns every number into a float: put the integer fields of saved cards back.
func _card_list(list: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Variant in list:
		var card: Dictionary = (e as Dictionary).duplicate(true)
		for key: String in ["due", "choice", "block", "week"]:
			if card.has(key):
				card[key] = int(card[key])
		var ctx: Dictionary = card.get("ctx", {})
		for key: String in ["subject", "rival", "round", "hours", "severity"]:
			if ctx.has(key):
				ctx[key] = int(ctx[key])
		card["ctx"] = ctx
		out.append(card)
	return out


func _int_fields(list: Array, keys: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e: Variant in list:
		var item: Dictionary = (e as Dictionary).duplicate(true)
		for key: String in keys:
			if item.has(key):
				item[key] = int(item[key])
		out.append(item)
	return out


## A fingerprint of the whole state: equal hashes mean equal companies.
func state_hash() -> String:
	return JSON.stringify(to_dict(), "", true, true).sha256_text()
