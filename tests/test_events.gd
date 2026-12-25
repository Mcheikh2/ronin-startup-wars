## The newspaper event cards: data validity, eligibility, immediate and delayed effects.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const EventDeck := preload("res://src/sim/event_deck.gd")

const REQUIRED := ["agent_db_rewrite", "friday_push", "blockchain", "extension_bug", "token_burn", "junior_feature"]

var t


## A grown-up company with one person of every trait, agents, investors and customers.
func _rich_sim(game_seed: int = 21) -> CompanySim:
	var sim := CompanySim.new()
	sim.new_game(game_seed, 0, "Event Co", T.Trait.MENTOR)
	sim.pending = 80.0
	sim.launch()
	sim.customers = PackedFloat64Array([3000.0, 300.0, 10.0])
	sim.cash = 5000000.0
	sim.office_tier = 3
	sim.rounds_done = 3
	sim.investors.append("Test Fund")
	sim.pressure = 70.0
	sim.debt = 30.0
	sim.bugs = 12.0
	sim.reputation = 55.0
	for trait_id in T.TRAIT_COUNT:
		var uid := sim.next_uid
		sim.next_uid += 1
		sim.staff.add(uid, "Person %d" % uid, T.ROLE_ENGINEER, trait_id, 0.6, 120000.0, uid)
	var junior := sim.staff.add(sim.next_uid, "Junior Person", T.ROLE_ENGINEER, T.Trait.NINE_TO_FIVER, 0.2, 80000.0, 7)
	sim.next_uid += 1
	sim.staff.burnout[junior] = 85.0
	sim.set_agent_tier(2)
	sim.set_agent_seats(3)
	sim.set_token_budget_step(3)
	sim.tick()
	_clear_cards(sim)
	return sim


func _clear_cards(sim: CompanySim) -> void:
	var guard := 0
	while sim.has_pending_card() and guard < 10:
		sim.resolve_card(2 if str(sim.pending_card["id"]) == "acquisition_offer" else 0)
		guard += 1


func _count_kind(sim: CompanySim, kind: String) -> int:
	var n := 0
	for item in sim.news:
		if str(item["kind"]) == kind:
			n += 1
	return n


func _scheduled_for(sim: CompanySim, id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for e in sim.scheduled:
		if str(e["id"]) == id:
			out.append(e)
	return out


func _ctx_for(sim: CompanySim, def: Dictionary) -> Dictionary:
	var ctx := sim._eligible(def)
	if ctx.is_empty():
		ctx = {"subject": sim.staff.uids[1], "rival": 1}
	match str(def["id"]):
		"term_sheet":
			ctx.merge({"investor": "Test Fund", "amount": 2000000.0, "valuation": 10000000.0, "dilution": 0.2, "round": 3})
		"acquisition_offer":
			ctx.merge({"acquirer": "Test Buyer", "offer": 20000000.0})
		"incident_response":
			ctx.merge({"hours": 5, "severity": 2})
	return ctx


func test_event_file_is_valid() -> void:
	var problems := EventDeck.validate()
	t.check(problems.is_empty(), "events.json problems: " + ", ".join(problems))
	t.check(EventDeck.all().size() >= 30, "at least 30 cards (have %d)" % EventDeck.all().size())



## The example card for modders (examples/event-card.json) uses the same format and passes the same checks.
func test_example_event_card_is_valid() -> void:
	var text := FileAccess.get_file_as_string("res://examples/event-card.json")
	t.check(not text.is_empty(), "the example file exists")
	var problems := EventDeck.validate_text(text)
	t.eq(problems.size(), 0, "the example card is valid: %s" % ", ".join(problems))
	var parsed: Dictionary = JSON.parse_string(text)
	for e: Variant in parsed["events"]:
		var def: Dictionary = e
		var id := str(def["id"])
		var shipped := EventDeck.get_def(id)
		t.check(shipped.is_empty() or shipped == def, "the example id %s does not clash with a different card" % id)
		if not shipped.is_empty():
			continue  # already copied into data/events.json, so the test below plays it
		# Play every choice through the simulation, as if the card were in data/events.json.
		EventDeck.all().append(def)
		EventDeck._by_id[id] = def
		var played := _play_every_choice(def, 500)
		EventDeck.all().erase(def)
		EventDeck._by_id.erase(id)
		t.eq(played, (def["choices"] as Array).size(), "every choice of the example card was played")
		t.check(EventDeck.get_def(id).is_empty() and not EventDeck.all().has(def), "the deck is left as it was")


func test_required_humorous_events_exist() -> void:
	for id: String in REQUIRED:
		var def := EventDeck.get_def(id)
		t.check(not def.is_empty(), "event %s exists" % id)
		t.check(bool(def.get("featured", false)), "event %s is marked featured" % id)
		t.check((def["choices"] as Array).size() >= 2, "event %s offers a choice" % id)


func test_every_choice_of_every_event_applies_cleanly() -> void:
	var played := 0
	for def in EventDeck.all():
		played += _play_every_choice(def, 30 + played)
	t.check(played >= 120, "played %d event choices" % played)


## Shows the card on a well-developed company once per choice, picks that choice, then plays
## until every delayed consequence has had time to arrive. Returns the number of choices played.
func _play_every_choice(def: Dictionary, first_seed: int) -> int:
	var choices: Array = def["choices"]
	var id := str(def["id"])
	for c in choices.size():
		var sim := _rich_sim(first_seed + c)
		var picked: Dictionary = choices[c]
		var blocks: Array = picked.get("later", [])
		var horizon := 2
		for b: Variant in blocks:
			horizon = maxi(horizon, int((b as Dictionary)["delay"][1]) + 1)
		sim.queue_card(id, _ctx_for(sim, def))
		t.check(sim.has_pending_card() and str(sim.pending_card["id"]) == id, "%s shows" % id)
		var followups := _count_kind(sim, "followup")
		sim.resolve_card(c)
		t.eq(_scheduled_for(sim, id).size(), blocks.size(), "%s choice %d schedules its later blocks" % [id, c])
		for w in horizon:
			if sim.outcome != CompanySim.Outcome.NONE:
				break
			_clear_cards(sim)
			sim.tick()
		var finite := is_finite(sim.cash) and is_finite(sim.debt) and is_finite(sim.bugs) and is_finite(sim.reputation) and is_finite(sim.valuation())
		t.check(finite, "%s choice %d leaves finite numbers" % [id, c])
		if sim.outcome == CompanySim.Outcome.NONE:
			t.check(_count_kind(sim, "followup") - followups >= blocks.size(), "%s choice %d: its delayed headlines arrived" % [id, c])
	return choices.size()


func test_friday_push_needs_a_cowboy() -> void:
	var sim := CompanySim.new()
	sim.new_game(5, 0, "No Cowboys", T.Trait.PERFECTIONIST)
	sim.pending = 10.0
	sim.launch()
	var def := EventDeck.get_def("friday_push")
	t.check(sim._eligible(def).is_empty(), "no cowboy, no Friday push")
	var uid := sim.next_uid
	sim.next_uid += 1
	sim.staff.add(uid, "Yee Haw", T.ROLE_ENGINEER, T.Trait.COWBOY, 0.5, 100000.0, 1)
	var ctx := sim._eligible(def)
	t.eq(int(ctx.get("subject", -1)), uid, "the cowboy is the subject")
	t.check(sim.render(str(def["headline"]), ctx).begins_with("YEE HAW PUSHES"), "the headline names them, in capitals")


func test_delayed_consequence_arrives_later() -> void:
	var sim := _rich_sim()
	sim.queue_card("keynote", {"subject": 0, "rival": -1})
	var start := sim.week
	sim.resolve_card(2)
	var mine := _scheduled_for(sim, "keynote")
	t.eq(mine.size(), 1, "the improvised keynote schedules a consequence")
	if mine.is_empty():
		return
	t.eq(int(mine[0]["due"]), start + 2, "due two weeks later")
	var news_before := sim.news.size()
	sim.tick()
	t.eq(_scheduled_for(sim, "keynote").size(), 1, "not yet after one week")
	_clear_cards(sim)
	sim.tick()
	t.check(_scheduled_for(sim, "keynote").is_empty(), "fired after two weeks")
	var found := false
	for i in range(news_before, sim.news.size()):
		if str(sim.news[i]["text"]).contains("KEYNOTE") and str(sim.news[i]["kind"]) == "followup":
			found = true
	t.check(found, "a follow-up headline reports the outcome")


func test_token_burn_empties_the_budget() -> void:
	var sim := _rich_sim()
	sim.queue_card("token_burn", {"subject": -1, "rival": -1})
	sim.resolve_card(1)
	t.check(sim.tokens_used >= sim.token_budget(), "the month's budget is gone")
	t.check(not sim.agents_working(), "agents idle until the month resets")


func test_taking_the_agents_keys_caps_autonomy() -> void:
	var sim := _rich_sim()
	t.eq(sim.effective_agent_tier(), 2, "autopilot before")
	sim.queue_card("agent_db_rewrite", {"subject": sim.staff.uids[1], "rival": -1})
	sim.resolve_card(2)
	t.eq(sim.effective_agent_tier(), 0, "assist only after the keys are taken")
	t.check(sim.mod_weeks_left("agent_cap") >= 15, "for about sixteen weeks")


func test_junior_feature_credit_grows_the_junior() -> void:
	var sim := _rich_sim()
	var def := EventDeck.get_def("junior_feature")
	var ctx := sim._eligible(def)
	t.check(not ctx.is_empty(), "a junior exists, so the card is eligible")
	var junior := sim.staff.index_of(int(ctx["subject"]))
	t.check(sim.staff.skill[junior] < T.JUNIOR_SKILL, "subject is a junior")
	var skill := sim.staff.skill[junior]
	var features := sim.features
	sim.queue_card("junior_feature", ctx)
	sim.resolve_card(0)
	t.near(sim.features, features + 6.0, 0.001, "the accidental feature ships")
	t.check(sim.staff.skill[junior] > skill, "the junior learns from it")


func test_blockchain_needs_investors() -> void:
	var sim := CompanySim.new()
	sim.new_game(8, 1, "Bootstrapped", T.Trait.COWBOY)
	sim.pending = 10.0
	sim.launch()
	t.check(sim._eligible(EventDeck.get_def("blockchain")).is_empty(), "no board, no blockchain request")
	sim.rounds_done = 1
	t.check(not sim._eligible(EventDeck.get_def("blockchain")).is_empty(), "investors bring blockchain requests")


func test_effect_summary_reads_like_a_price_tag() -> void:
	var sim := _rich_sim()
	var summary := sim.effect_summary({"cash": -8000, "reputation": 4, "velocity": [-0.1, 1]})
	t.check(summary.contains("-$8.0k"), "cash shown: " + summary)
	t.check(summary.contains("+4 reputation"), "reputation shown: " + summary)
	t.check(summary.contains("velocity"), "velocity shown: " + summary)
