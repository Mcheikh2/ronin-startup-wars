## The three rival companies, each with its own small weekly simulation, stored as parallel
## packed arrays. Rivals share the market pool with the player: their attractiveness is
## compared with yours every week, so their moves change your acquisition and churn.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")

var names := PackedStringArray()
var taglines := PackedStringArray()
var styles := PackedInt32Array()
var alive := PackedInt32Array()          # 0 once it has shut down
var active := PackedInt32Array()         # 0 until it has entered the market
var enter_delay := PackedInt32Array()    # copycat: weeks after your first launch
var features := PackedFloat64Array()
var velocity := PackedFloat64Array()
var quality := PackedFloat64Array()
var rep := PackedFloat64Array()
var cash := PackedFloat64Array()
var marketing := PackedFloat64Array()
var hype := PackedFloat64Array()
var aggression := PackedFloat64Array()
var burn_base := PackedFloat64Array()
var rounds := PackedInt32Array()
var customers := PackedFloat64Array()    # count * SEG_COUNT
var price := PackedFloat64Array()        # count * SEG_COUNT, multipliers of the market's base price
var focus := PackedFloat64Array()        # count * SEG_COUNT
var base_price := PackedFloat64Array()   # the market's base prices (SEG_COUNT)
var respawn_week := PackedInt32Array()   # week a newcomer takes a dead rival's slot (-1 while alive)
var newcomers: int = 0                   # how many newcomers have entered so far


func count() -> int:
	return names.size()


func setup(market: Dictionary, rng: RandomNumberGenerator) -> void:
	base_price = PackedFloat64Array(market["price"])
	var tam: Array = market["tam"]
	for def: Dictionary in T.RIVALS:
		names.append(str(def["name"]))
		taglines.append(str(def["tagline"]))
		var style: int = def["style"]
		styles.append(style)
		alive.append(1)
		active.append(0 if style == T.RIVAL_COPYCAT else 1)
		enter_delay.append(rng.randi_range(8, 16))
		features.append(float(def["features"]) * rng.randf_range(0.85, 1.15))
		velocity.append(float(def["velocity"]) * rng.randf_range(0.9, 1.1))
		quality.append(float(def["quality"]))
		rep.append(float(def["rep"]))
		cash.append(float(def["cash"]))
		marketing.append(0.0)
		hype.append(0.0)
		aggression.append(0.0)
		burn_base.append(float(def["burn"]))
		rounds.append(0)
		respawn_week.append(-1)
		for s in T.SEG_COUNT:
			var share: float = def["start_share"][s]
			customers.append(float(tam[s]) * share * rng.randf_range(0.8, 1.2))
			price.append(float(def["price"][s]))
			focus.append(float(def["focus"][s]))


## A random rival that is still in business and selling, or -1.
func pick_alive(rng: RandomNumberGenerator) -> int:
	var open := PackedInt32Array()
	for k in count():
		if alive[k] == 1 and is_in_market(k):
			open.append(k)
	if open.is_empty():
		return -1
	return open[rng.randi_range(0, open.size() - 1)]


func is_in_market(k: int) -> bool:
	return alive[k] == 1 and active[k] == 1


func value(k: int, s: int) -> float:
	if not is_in_market(k):
		return 0.0
	var req: float = T.SEG_FEATURE_REQ[s]
	if features[k] < req * T.SEG_MIN_FIT:
		return 0.0
	var fit := pow(clampf(features[k] / req, 0.0, 3.0), 0.55)
	return fit * (0.35 + 0.65 * quality[k] / 100.0) * focus[k * T.SEG_COUNT + s]


func attractiveness(k: int, s: int) -> float:
	var v := value(k, s)
	if v <= 0.0:
		return 0.0
	var presence := 1.0 + T.MARKETING_PRESENCE * sqrt(maxf(0.0, marketing[k]) / 1000.0)
	var elasticity: float = T.SEG_PRICE_ELASTICITY[s]
	return v * (0.45 + rep[k] / 100.0) * (1.0 + hype[k] / 50.0) * presence * pow(price[k * T.SEG_COUNT + s], -elasticity)


func customers_in(s: int) -> float:
	var total := 0.0
	for k in count():
		total += customers[k * T.SEG_COUNT + s]
	return total


func customers_of(k: int) -> float:
	var total := 0.0
	for s in T.SEG_COUNT:
		total += customers[k * T.SEG_COUNT + s]
	return total


func revenue_week(k: int) -> float:
	var r := 0.0
	for s in T.SEG_COUNT:
		r += customers[k * T.SEG_COUNT + s] * base_price[s] * price[k * T.SEG_COUNT + s]
	return r * 12.0 / 52.0


func add_customers(k: int, s: int, amount: float) -> void:
	var i := k * T.SEG_COUNT + s
	customers[i] = maxf(0.0, customers[i] + amount)


## One week for every rival. Returns news items ({"text", "kind"}) for the ticker.
func tick(rng: RandomNumberGenerator, week: int, your_features: float, you_launched: bool, your_launch_week: int, climate: float, your_price: PackedFloat64Array) -> Array[Dictionary]:
	var news: Array[Dictionary] = []
	for k in count():
		if alive[k] == 0:
			if respawn_week[k] >= 0 and week >= respawn_week[k] and newcomers < T.NEW_RIVALS.size():
				_respawn(k, rng, your_features)
				news.append({"text": "OUT OF STEALTH: %s LAUNCHES WITH $4M AND A MANIFESTO" % names[k].to_upper(), "kind": "rival"})
			continue
		var shout := names[k].to_upper()
		if active[k] == 0:
			if you_launched and week >= your_launch_week + enter_delay[k]:
				active[k] = 1
				features[k] = maxf(features[k], your_features * 0.6)
				news.append({"text": "%s ENTERS THE MARKET WITH A SUSPICIOUSLY FAMILIAR PRODUCT" % shout, "kind": "rival"})
			continue
		# Product
		# Revenue buys engineers: a rival that sells well also ships faster.
		var vel := velocity[k] * (1.0 + 0.5 * aggression[k]) * (0.6 + 0.4 * quality[k] / 100.0) * (1.0 + sqrt(maxf(0.0, revenue_week(k)) / 15000.0))
		var target_quality := 55.0
		if styles[k] == T.RIVAL_COPYCAT:
			var target := your_features * 0.92 + 3.0
			features[k] += vel * clampf((target - features[k]) / 6.0, 0.1, 2.0)
		elif styles[k] == T.RIVAL_INCUMBENT:
			features[k] += vel * 0.6
			target_quality = 72.0
		else:
			features[k] += vel
			target_quality = 46.0
		quality[k] = clampf(quality[k] + (target_quality - quality[k]) * 0.06 + rng.randfn(0.0, 1.2), 10.0, 95.0)
		rep[k] = clampf(rep[k] + ((25.0 + 0.5 * quality[k]) - rep[k]) * 0.02, 0.0, 100.0)
		hype[k] *= 0.82
		aggression[k] *= 0.985
		# Money
		var revenue := revenue_week(k)
		if styles[k] == T.RIVAL_COPYCAT:
			marketing[k] = 800.0 + 0.12 * revenue
		elif styles[k] == T.RIVAL_INCUMBENT:
			marketing[k] = 4000.0 + 0.06 * revenue
		else:
			marketing[k] = clampf(cash[k] * 0.005, 2000.0, 15000.0) * (1.0 + aggression[k])
		var total_load := 0.0
		for s in T.SEG_COUNT:
			total_load += customers[k * T.SEG_COUNT + s] * float(T.SEG_LOAD[s])
		var burn := burn_base[k] * (1.0 + total_load / 3000.0) + marketing[k]
		cash[k] += revenue - burn
		# Churn of their own customers
		for s in T.SEG_COUNT:
			var base_churn: float = T.SEG_BASE_CHURN[s]
			customers[k * T.SEG_COUNT + s] *= 1.0 - base_churn * (1.4 - 0.8 * quality[k] / 100.0)
		# Moves
		if rng.randf() < 0.02 + 0.02 * aggression[k]:
			hype[k] += 20.0 + 15.0 * aggression[k]
			rep[k] = minf(100.0, rep[k] + 1.0)
			news.append({"text": "%s LAUNCHES A NEW VERSION; KEYNOTE FEATURES A FOG MACHINE" % shout, "kind": "rival"})
		if styles[k] == T.RIVAL_COPYCAT and rng.randf() < 0.05:
			var cut := false
			for s in T.SEG_COUNT:
				var i := k * T.SEG_COUNT + s
				if your_price[s] < price[i] + 0.05:
					price[i] = maxf(0.55, your_price[s] - 0.1)
					cut = true
			if cut:
				news.append({"text": "%s CUTS PRICES AGAIN AND CALLS IT 'DEMOCRATISING'" % shout, "kind": "rival"})
		if rng.randf() < 0.004 + 0.012 * (1.0 - quality[k] / 100.0):
			quality[k] = maxf(10.0, quality[k] - 6.0)
			rep[k] = maxf(0.0, rep[k] - 4.0)
			for s in T.SEG_COUNT:
				customers[k * T.SEG_COUNT + s] *= 0.97
			news.append({"text": "%s IS DOWN FOR HOURS; ITS STATUS PAGE SAYS 'ALL GOOD'" % shout, "kind": "rival"})
		# Funding and death
		var wants_money := cash[k] < 0.0 or (styles[k] == T.RIVAL_BLITZ and cash[k] < 1500000.0 and rng.randf() < 0.06)
		if wants_money:
			if rng.randf() < 0.45 + 0.4 * climate - 0.1 * rounds[k]:
				var amount: float = T.RIVAL_ROUND_CASH[mini(rounds[k], T.RIVAL_ROUND_CASH.size() - 1)]
				cash[k] += amount
				rounds[k] += 1
				aggression[k] += 0.35
				news.append({"text": "%s RAISES $%dM TO 'DOUBLE DOWN ON EVERYTHING'" % [shout, int(amount / 1000000.0)], "kind": "rival"})
			elif cash[k] < 0.0:
				alive[k] = 0
				respawn_week[k] = week + rng.randi_range(int(T.RIVAL_RESPAWN_WEEKS[0]), int(T.RIVAL_RESPAWN_WEEKS[1]))
				for s in T.SEG_COUNT:
					customers[k * T.SEG_COUNT + s] = 0.0
				news.append({"text": "%s SHUTS DOWN; FAREWELL POST THANKS 'THE JOURNEY'" % shout, "kind": "rival"})
	return news


## A newcomer takes the slot of a rival that shut down, so the market never goes quiet.
func _respawn(k: int, rng: RandomNumberGenerator, your_features: float) -> void:
	var def: Dictionary = T.NEW_RIVALS[newcomers]
	newcomers += 1
	var style: int = def["style"]
	var template: Dictionary = T.RIVALS[style]
	names[k] = str(def["name"])
	taglines[k] = str(def["tagline"])
	styles[k] = style
	alive[k] = 1
	active[k] = 1
	respawn_week[k] = -1
	features[k] = maxf(8.0, your_features * rng.randf_range(0.5, 0.8))
	velocity[k] = float(template["velocity"]) * rng.randf_range(1.0, 1.3)
	quality[k] = float(template["quality"])
	rep[k] = 30.0
	cash[k] = 4000000.0
	marketing[k] = 0.0
	hype[k] = 30.0
	aggression[k] = 0.3
	burn_base[k] = float(template["burn"])
	rounds[k] = 1
	for s in T.SEG_COUNT:
		var i := k * T.SEG_COUNT + s
		customers[i] = 0.0
		price[i] = float(template["price"][s])
		focus[i] = float(template["focus"][s])


func to_dict() -> Dictionary:
	return {
		"names": Array(names), "taglines": Array(taglines), "styles": Array(styles), "alive": Array(alive),
		"active": Array(active), "enter_delay": Array(enter_delay), "features": Array(features),
		"velocity": Array(velocity), "quality": Array(quality), "rep": Array(rep), "cash": Array(cash),
		"marketing": Array(marketing), "hype": Array(hype), "aggression": Array(aggression),
		"burn_base": Array(burn_base), "rounds": Array(rounds), "customers": Array(customers),
		"price": Array(price), "focus": Array(focus), "base_price": Array(base_price),
		"respawn_week": Array(respawn_week), "newcomers": newcomers,
	}


func from_dict(d: Dictionary) -> void:
	names = PackedStringArray(d["names"])
	taglines = PackedStringArray(d["taglines"])
	styles = PackedInt32Array(d["styles"])
	alive = PackedInt32Array(d["alive"])
	active = PackedInt32Array(d["active"])
	enter_delay = PackedInt32Array(d["enter_delay"])
	features = PackedFloat64Array(d["features"])
	velocity = PackedFloat64Array(d["velocity"])
	quality = PackedFloat64Array(d["quality"])
	rep = PackedFloat64Array(d["rep"])
	cash = PackedFloat64Array(d["cash"])
	marketing = PackedFloat64Array(d["marketing"])
	hype = PackedFloat64Array(d["hype"])
	aggression = PackedFloat64Array(d["aggression"])
	burn_base = PackedFloat64Array(d["burn_base"])
	rounds = PackedInt32Array(d["rounds"])
	customers = PackedFloat64Array(d["customers"])
	price = PackedFloat64Array(d["price"])
	focus = PackedFloat64Array(d["focus"])
	base_price = PackedFloat64Array(d["base_price"])
	respawn_week = PackedInt32Array(d["respawn_week"])
	newcomers = int(d["newcomers"])
