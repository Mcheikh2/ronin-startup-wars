## The newspaper event cards: loading and validating data/events.json.
## The rules that decide eligibility and apply effects live in the simulation; this file owns
## the data format, so a modder can add cards without touching code, and the tests can check them.
extends RefCounted

const PATH := "res://data/events.json"
const FORMAT := "ronin-startup-wars-events"

## Every effect key the simulation knows how to apply.
const KNOWN_EFFECTS := [
	"cash", "cash_burn", "cash_mrr", "reputation", "hype", "morale_all", "burnout_all", "skill_all",
	"morale_subject", "burnout_subject", "skill_subject", "leave_subject", "quit_subject", "salary_subject",
	"debt", "debt_pct", "bugs", "bugs_pct", "features", "pending", "customers_pct", "customers_add",
	"churn", "velocity", "incident", "tokens_all", "token_topup", "agent_cap", "agent_guard", "valuation",
	"server_cost", "revenue_mod", "climate", "rival_boost", "rival_hit", "soc2", "freeze", "pressure",
	"hold_revenue", "marketing_mult", "price_up", "overload_guard", "dilute", "exit_accept", "exit_reoffer",
	"round_accept", "round_reoffer",
]
## Every requirement key the simulation checks.
const KNOWN_REQUIRES := [
	"launched", "min_week", "min_customers", "min_team", "subject", "agents_min_tier", "token_budget",
	"raised", "min_valuation", "min_mrr", "max_runway", "min_bugs", "min_debt_ratio", "rival_alive",
	"office_min", "min_features", "min_pending", "no_soc2", "min_pressure", "min_reputation", "system",
	"rival_style",
]
const KNOWN_SUBJECTS := ["founder", "cowboy", "junior", "burned_out", "best_engineer", "engineer", "night_owl", "perfectionist", "mentor", "any"]
const KNOWN_KINDS := ["chaos", "people", "market", "money", "product", "macro", "rival", "absurd", "system"]

static var _cache: Array[Dictionary] = []
static var _by_id: Dictionary = {}


## All event definitions, loaded once.
static func all() -> Array[Dictionary]:
	if _cache.is_empty():
		_load()
	return _cache


static func get_def(id: String) -> Dictionary:
	if _cache.is_empty():
		_load()
	return _by_id.get(id, {})


static func _load() -> void:
	var text := FileAccess.get_file_as_string(PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("events.json could not be parsed")
		return
	var root: Dictionary = parsed
	for e: Variant in root.get("events", []):
		var def: Dictionary = e
		_cache.append(def)
		_by_id[str(def["id"])] = def


## Checks the whole file against the known keys. Returns a list of problems (empty when valid).
static func validate() -> PackedStringArray:
	return validate_text(FileAccess.get_file_as_string(PATH))


## Checks event data in the events.json format: the game's own file, or a modder's (see examples/).
static func validate_text(text: String) -> PackedStringArray:
	var problems := PackedStringArray()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		problems.append("events.json is not a JSON object")
		return problems
	var root: Dictionary = parsed
	if str(root.get("format", "")) != FORMAT:
		problems.append("wrong format tag")
	var seen := {}
	for e: Variant in root.get("events", []):
		var def: Dictionary = e
		var id := str(def.get("id", ""))
		if id.is_empty():
			problems.append("event without id")
			continue
		if seen.has(id):
			problems.append("duplicate id " + id)
		seen[id] = true
		for key: String in ["kind", "headline", "deck", "choices", "requires", "weight", "cooldown"]:
			if not def.has(key):
				problems.append("%s: missing %s" % [id, key])
		if not KNOWN_KINDS.has(str(def.get("kind", ""))):
			problems.append("%s: unknown kind" % id)
		var req: Dictionary = def.get("requires", {})
		for key: String in req.keys():
			if not KNOWN_REQUIRES.has(key):
				problems.append("%s: unknown requirement %s" % [id, key])
		if req.has("subject") and not KNOWN_SUBJECTS.has(str(req["subject"])):
			problems.append("%s: unknown subject %s" % [id, str(req["subject"])])
		var choices: Array = def.get("choices", [])
		if choices.size() < 2 or choices.size() > 3:
			problems.append("%s: needs 2 or 3 choices" % id)
		for c: Variant in choices:
			var choice: Dictionary = c
			if str(choice.get("label", "")).is_empty():
				problems.append("%s: choice without label" % id)
			problems.append_array(_check_effects(id, choice.get("now", {})))
			for b: Variant in choice.get("later", []):
				var block: Dictionary = b
				var delay: Array = block.get("delay", [])
				if delay.size() != 2 or int(delay[0]) < 1 or int(delay[1]) < int(delay[0]):
					problems.append("%s: bad delay" % id)
				var total := 0.0
				for o: Variant in block.get("outcomes", []):
					var outcome: Dictionary = o
					total += float(outcome.get("p", 0.0))
					problems.append_array(_check_effects(id, outcome.get("effects", {})))
					if str(outcome.get("headline", "")).is_empty():
						problems.append("%s: outcome without headline" % id)
				if absf(total - 1.0) > 0.001:
					problems.append("%s: outcome chances add up to %.2f" % [id, total])
	return problems


static func _check_effects(id: String, effects: Dictionary) -> PackedStringArray:
	var problems := PackedStringArray()
	for key: String in effects.keys():
		if not KNOWN_EFFECTS.has(key):
			problems.append("%s: unknown effect %s" % [id, key])
	return problems
