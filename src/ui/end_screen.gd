## The final edition: how the company ended, in a newspaper, with the numbers that led there.
extends Control

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const UI := preload("res://src/ui/ui.gd")
const Chart := preload("res://src/ui/chart.gd")
const EventDeck := preload("res://src/sim/event_deck.gd")

## Lines in the verdict block's timeline, and stories under the figures.
const MAX_MILESTONES := 8
const MAX_STORIES := 2

var main  # the game controller
var sim: CompanySim
var _first: Button


func _headline() -> String:
	var who := sim.company_name.to_upper()
	match sim.outcome:
		CompanySim.Outcome.WIN_ARR:
			return "%s PASSES %s A YEAR. THE FOUNDER SLEEPS FOR THE FIRST TIME SINCE YEAR ONE" % [who, Fmt.money(T.ARR_TARGET)]
		CompanySim.Outcome.WIN_EXIT:
			return "%s SOLD FOR %s. THE FOUNDER'S STAKE: %s" % [who, Fmt.money(sim.exit_price), Fmt.money(sim.exit_price * sim.ownership)]
		CompanySim.Outcome.EXIT_SMALL:
			return "%s SOLD FOR %s; THE FOUNDER'S SHARE IS SMALLER THAN THE PRESS RELEASE" % [who, Fmt.money(sim.exit_price)]
		CompanySim.Outcome.BANKRUPT:
			return "%s RUNS OUT OF MONEY IN %s. THE DOMAIN NAME IS FOR SALE" % [who, Fmt.date(sim.week)]
	return "FIVE YEARS IN, %s IS STILL HERE. NOBODY IS SURE IF THAT COUNTS" % who


func _verdict() -> Array:
	match sim.outcome:
		CompanySim.Outcome.WIN_ARR:
			return ["YOU WON", "Ten million a year in recurring revenue.", P.GREEN, P.BONE]
		CompanySim.Outcome.WIN_EXIT:
			return ["YOU WON", "Sold, with your stake above %s." % Fmt.money(T.EXIT_STAKE_TARGET), P.GREEN, P.BONE]
		CompanySim.Outcome.EXIT_SMALL:
			return ["SOLD", "Your stake ended below the %s goal." % Fmt.money(T.EXIT_STAKE_TARGET), P.INK, P.BONE]
		CompanySim.Outcome.BANKRUPT:
			return ["BANKRUPT", "Cash went below zero.", P.ORANGE, P.INK]
	return ["TIME", "Five years passed without a win.", P.INK, P.BONE]


func _ready() -> void:
	var root := UI.vbox(10)
	root.set_anchor_and_offset(SIDE_LEFT, 0.0, 48)
	root.set_anchor_and_offset(SIDE_TOP, 0.0, 26)
	root.set_anchor_and_offset(SIDE_RIGHT, 1.0, -48)
	root.set_anchor_and_offset(SIDE_BOTTOM, 1.0, -30)
	add_child(root)
	var top := UI.hbox(12)
	top.add_child(UI.caps("VOL. %d  /  NO. %d" % [Fmt.year_of(sim.week), sim.week], 12, P.INK_SOFT))
	top.add_child(UI.spacer())
	top.add_child(UI.tag("FINAL EDITION", P.ORANGE, P.INK, 14))
	top.add_child(UI.spacer())
	top.add_child(UI.caps(Fmt.date(sim.week) + "  /  SEED %d" % sim.seed_value, 12, P.INK_SOFT))
	root.add_child(top)
	var mast := UI.display("THE STANDUP", 120, P.INK)
	mast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(mast)
	root.add_child(UI.block(P.INK, 0, 6))
	root.add_child(UI.block(P.INK, 0, 1))
	var head := UI.label(_headline(), Fonts.head(), 46, P.INK)
	head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	head.add_theme_constant_override("line_spacing", -6)
	root.add_child(head)

	var cols := UI.hbox(22)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)
	var verdict := _verdict()
	var verdict_box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = verdict[2]
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	verdict_box.add_theme_stylebox_override("panel", sb)
	verdict_box.custom_minimum_size.x = 380
	var vv := UI.vbox(6)
	verdict_box.add_child(vv)
	vv.add_child(UI.display(str(verdict[0]), 110, verdict[3]))
	vv.add_child(UI.para(str(verdict[1]), 20, verdict[3], Fonts.body_medium()))
	var road := milestones()
	if not road.is_empty():
		vv.add_child(UI.gap(8))
		vv.add_child(UI.block(verdict[3], 0, 2))
		vv.add_child(UI.caps("THE ROAD HERE", 12, verdict[3]))
		var rows := UI.grid(2, 12, 5)
		vv.add_child(rows)
		for m: Dictionary in road:
			var when := UI.num(Fmt.date(int(m["week"])), 13, verdict[3])
			when.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
			rows.add_child(when)
			var what := UI.caps(str(m["text"]), 11, verdict[3])
			what.clip_text = true
			what.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			what.custom_minimum_size.x = 120
			rows.add_child(what)
	vv.add_child(UI.spacer(false))
	vv.add_child(UI.caps("%s  /  %s" % [str(sim.market()["name"]).to_upper(), str(T.TRAIT_NAMES[sim.founder_trait]).to_upper() + " FOUNDER"], 12, verdict[3]))
	cols.add_child(verdict_box)

	var mid := UI.vbox(10)
	mid.custom_minimum_size.x = 520
	var stats := UI.grid(3, 26, 14)
	var peak_mrr := 0.0
	for v in sim.hist_mrr:
		peak_mrr = maxf(peak_mrr, v)
	var peak_team := 0
	for t in sim.hist_team:
		peak_team = maxi(peak_team, t)
	var rivals_dead := 0
	for k in sim.rivals.count():
		if sim.rivals.alive[k] == 0:
			rivals_dead += 1
	for f: Array in [
		["WEEKS", str(sim.week)], ["FINAL ARR", Fmt.money(sim.arr())], ["PEAK MRR", Fmt.money(peak_mrr)],
		["CUSTOMERS", Fmt.count(sim.total_customers())], ["PEAK TEAM", str(peak_team)], ["LAUNCHES", str(sim.launches)],
		["INCIDENTS", str(sim.incidents_total)], ["ROUNDS RAISED", str(sim.rounds_done)], ["YOU OWNED", Fmt.pct(sim.ownership, 1)],
		["DECISIONS", str(sim.decisions.size())], ["PEOPLE WHO LEFT", str(sim.departures)], ["RIVALS OUTLIVED", str(rivals_dead + sim.rivals.newcomers)],
	]:
		stats.add_child(UI.figure(f[0], f[1], 30))
	mid.add_child(stats)
	var stories := also_in_this_edition()
	if not stories.is_empty():
		mid.add_child(UI.spacer(false))
		mid.add_child(UI.block(P.INK, 0, 2))
		mid.add_child(UI.caps("ALSO IN THIS EDITION", 12, P.INK))
		for item: Dictionary in stories:
			var story := UI.vbox(2)
			story.add_child(UI.caps(Fmt.date(int(item["week"])), 11, P.INK_SOFT))
			var hl := UI.label(str(item["text"]), Fonts.head(), 20, P.INK)
			hl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			hl.custom_minimum_size.x = 200
			story.add_child(hl)
			mid.add_child(story)
	cols.add_child(mid)
	var chart_card := UI.panel("Card")
	chart_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cv := UI.vbox(6)
	chart_card.add_child(cv)
	cv.add_child(UI.label("MRR, WEEK BY WEEK", Fonts.head(), 20, P.INK))
	var c := Chart.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(300, 200)
	c.fill_first = true
	c.set_data([sim.hist_mrr], [P.ORANGE])
	cv.add_child(c)
	cols.add_child(chart_card)

	var buttons := UI.hbox(10)
	var again := UI.button("NEW COMPANY", main.show_setup, "PrimaryButton")
	again.add_theme_font_size_override("font_size", 22)
	buttons.add_child(again)
	_first = again
	buttons.add_child(UI.button("SAME SEED, SAME MARKET", _replay))
	buttons.add_child(UI.button("BOARD DECK", main.open_board))
	buttons.add_child(UI.spacer())
	buttons.add_child(UI.button("MAIN MENU", main.show_menu, "InkButton"))
	root.add_child(buttons)
	_first.grab_focus.call_deferred()


## The company's road in a few lines: the founding, the first launch, each move and round, the end.
func milestones() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var who := sim.company_name.to_upper() + " "
	var launched := false
	for item: Dictionary in sim.news:
		var text := str(item["text"])
		var kind := str(item["kind"])
		var line := ""
		if kind == "company" and text.begins_with("FIVE YEARS IN"):
			line = "STILL HERE AFTER FIVE YEARS"
		elif kind == "company":
			line = text.trim_prefix(who).trim_prefix("IS ").replace(" IN ANNUAL RECURRING REVENUE", " ARR")
			if line.contains(". "):
				line = line.left(line.find(". "))
		elif kind == "launch" and not launched:
			launched = true
			line = "FIRST LAUNCH: " + text.trim_prefix(who + "SHIPS ")
		elif kind == "money" and text.begins_with(who + "RAISES "):
			line = text.trim_prefix(who)
			var cut := line.find(" FROM ")
			if cut > 0:
				line = line.left(cut)
		elif kind == "money" and text.contains(" BUYS " + who):
			var buyer := text.left(text.find(" BUYS "))
			line = "SOLD TO %s%s" % [buyer, text.substr(text.rfind(" FOR "))]
		if not line.is_empty():
			out.append({"week": int(item["week"]), "text": line})
	if out.size() > MAX_MILESTONES:
		# Keep the first two and the ending, and pick the rest evenly across the years between.
		var kept: Array[Dictionary] = [out[0], out[1]]
		var middle: Array = out.slice(2, out.size() - 1)
		var slots := MAX_MILESTONES - 3
		for k in slots:
			kept.append(middle[int(float(k) * middle.size() / slots)])
		kept.append(out[out.size() - 1])
		out = kept
	return out


## Headlines of the cards the company answered, the six exclusives first, newest first.
func also_in_this_edition() -> Array[Dictionary]:
	var featured: Array[Dictionary] = []
	var others: Array[Dictionary] = []
	var seen := {}
	for k in range(sim.decisions.size() - 1, -1, -1):
		var d: Dictionary = sim.decisions[k]
		var def := EventDeck.get_def(str(d["id"]))
		if def.is_empty() or str(def.get("kind", "")) == "system" or seen.has(str(d["id"])):
			continue
		var item := _headline_of(int(d["week"]), str(def["kind"]), str(def["headline"]))
		if item.is_empty():
			continue
		seen[str(d["id"])] = true
		if bool(def.get("featured", false)):
			featured.append(item)
		else:
			others.append(item)
	var out: Array[Dictionary] = []
	for group: Array[Dictionary] in [featured, others]:
		for item in group:
			if out.size() < MAX_STORIES:
				out.append(item)
	return out


## The news line a card printed: same week, same kind, and every fixed part of its template.
func _headline_of(week: int, kind: String, template: String) -> Dictionary:
	var parts := PackedStringArray()
	var rest := template
	while true:
		var open := rest.find("{")
		if open < 0:
			parts.append(rest)
			break
		parts.append(rest.left(open))
		var close := rest.find("}", open)
		if close < 0:
			break
		rest = rest.substr(close + 1)
	for item: Dictionary in sim.news:
		if int(item["week"]) != week or str(item["kind"]) != kind:
			continue
		var text := str(item["text"])
		var ok := true
		for part in parts:
			if not part.strip_edges().is_empty() and not text.contains(part.strip_edges()):
				ok = false
				break
		if ok:
			return item
	return {}


func _replay() -> void:
	main.start_game(sim.seed_value, sim.market_index, sim.company_name, sim.founder_trait, false)


func focus_first() -> void:
	if _first != null:
		_first.grab_focus()
