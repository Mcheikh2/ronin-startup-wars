## The final edition: how the company ended, in a newspaper, with the numbers that led there.
extends Control

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const UI := preload("res://src/ui/ui.gd")
const Chart := preload("res://src/ui/chart.gd")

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
	top.add_child(UI.caps("VOL. %d  /  NO. %d" % [sim.year(), sim.week], 12, P.INK_SOFT))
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
	vv.add_child(UI.spacer(false))
	vv.add_child(UI.caps("%s  /  %s" % [str(sim.market()["name"]).to_upper(), str(T.TRAIT_NAMES[sim.founder_trait]).to_upper() + " FOUNDER"], 12, verdict[3]))
	cols.add_child(verdict_box)

	var stats := UI.grid(3, 26, 14)
	stats.custom_minimum_size.x = 520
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
	cols.add_child(stats)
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


func _replay() -> void:
	main.start_game(sim.seed_value, sim.market_index, sim.company_name, sim.founder_trait, false)


func focus_first() -> void:
	if _first != null:
		_first.grab_focus()
