## The board deck (key B): the company on one poster. Big numbers, four charts from the real
## weekly history, market share against the rivals, and the story so far in headlines.
extends Control

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const UI := preload("res://src/ui/ui.gd")
const Chart := preload("res://src/ui/chart.gd")

const STORY_KINDS := ["launch", "money", "incident", "company", "rival", "chaos", "people"]

var main  # the game controller
var sim: CompanySim


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = P.BONE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var root := UI.vbox(0)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	var band := UI.panel("InkPanel")
	var bh := UI.hbox(24)
	band.add_child(bh)
	bh.add_child(UI.display("BOARD DECK", 78, P.BONE))
	var who := UI.vbox(0)
	who.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	who.add_child(UI.label(sim.company_name.to_upper(), Fonts.head(), 26, P.ORANGE))
	who.add_child(UI.caps("%s  /  %s  /  %s  /  PRIVATE AND CONFIDENTIAL (MOSTLY)" % [Fmt.date(sim.week), sim.product_name.to_upper(), str(sim.market()["name"]).to_upper()], 12, P.BONE_DEEP))
	bh.add_child(who)
	bh.add_child(UI.spacer())
	var close := UI.game_button("CLOSE  B / ESC", main.close_overlay, "PrimaryButton")
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bh.add_child(close)
	root.add_child(band)

	var body := UI.hbox(16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(UI.margin(body, 20, 16, 20, 10))
	(body.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(_numbers())
	var charts := UI.grid(2, 14, 14)
	charts.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	charts.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(charts)
	var n := sim.hist_mrr.size()
	var launch_marks := PackedInt32Array()
	for item: Dictionary in sim.news:
		if str(item["kind"]) == "launch":
			launch_marks.append(int(item["week"]))
	var mrr := _chart("MONTHLY RECURRING REVENUE", "ORANGE TICKS: LAUNCHES")
	var mrr_chart: Chart = mrr.get_meta("chart")
	mrr_chart.set_data([sim.hist_mrr], [P.ORANGE], PackedStringArray())
	mrr_chart.fill_first = true
	mrr_chart.markers = launch_marks
	if sim.mrr() > T.ARR_TARGET / 12.0 * 0.25:
		mrr_chart.target = T.ARR_TARGET / 12.0
		mrr_chart.target_label = "GOAL: %s MRR" % Fmt.money(T.ARR_TARGET / 12.0)
	charts.add_child(mrr)
	var cust := _chart("CUSTOMERS BY SEGMENT", "")
	var seg := []
	for s in 3:
		var column := PackedFloat64Array()
		column.resize(n)
		for i in n:
			column[i] = sim.hist_cust[i * 3 + s]
		seg.append(column)
	var cust_chart: Chart = cust.get_meta("chart")
	cust_chart.stacked = true
	cust_chart.format = "count"
	cust_chart.set_data(seg, P.SEGMENT, PackedStringArray(T.SEG_NAMES))
	charts.add_child(cust)
	var cash := _chart("CASH IN THE BANK", "ORANGE LINE: ZERO")
	var cash_chart: Chart = cash.get_meta("chart")
	cash_chart.set_data([sim.hist_cash], [P.INK], PackedStringArray())
	cash_chart.fill_first = true
	charts.add_child(cash)
	var share := _card("MARKET SHARE NOW", "YOU AGAINST THE RIVALS")
	var bars := ShareBars.new()
	bars.sim = sim
	bars.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(share.get_meta("box") as VBoxContainer).add_child(bars)
	charts.add_child(share)

	root.add_child(_story())


func _card(title: String, note: String) -> PanelContainer:
	var card := UI.panel("Card")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(6)
	card.add_child(v)
	var h := UI.hbox(10)
	h.add_child(UI.label(title, Fonts.head(), 20, P.INK))
	h.add_child(UI.spacer())
	h.add_child(UI.caps(note, 10, P.INK_SOFT))
	v.add_child(h)
	card.set_meta("box", v)
	return card


func _chart(title: String, note: String) -> PanelContainer:
	var card := _card(title, note)
	var c := Chart.new()
	c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c.custom_minimum_size = Vector2(300, 150)
	(card.get_meta("box") as VBoxContainer).add_child(c)
	card.set_meta("chart", c)
	return card


func _numbers() -> Control:
	var col := UI.vbox(12)
	col.custom_minimum_size.x = 400
	var arr := UI.panel("OrangePanel")
	var av := UI.vbox(2)
	arr.add_child(av)
	av.add_child(UI.caps("ANNUAL RECURRING REVENUE", 12, P.INK))
	av.add_child(UI.display(Fmt.money(sim.arr()), 104, P.INK))
	var m := UI.meter(sim.arr() / T.ARR_TARGET, P.INK, 12)
	av.add_child(m)
	av.add_child(UI.caps("%s OF THE %s GOAL" % [Fmt.pct(minf(sim.arr() / T.ARR_TARGET, 9.99)), Fmt.money(T.ARR_TARGET)], 11, P.INK))
	col.add_child(arr)
	var stake := UI.panel("GreenPanel")
	var sv := UI.vbox(2)
	stake.add_child(sv)
	sv.add_child(UI.caps("YOUR STAKE IF SOLD TODAY", 12, P.BONE))
	sv.add_child(UI.label(Fmt.money(sim.stake_value()), Fonts.display(), 64, P.BONE))
	sv.add_child(UI.caps("YOU OWN %s OF A %s COMPANY.  EXIT GOAL %s" % [Fmt.pct(sim.ownership, 1), Fmt.money(sim.valuation()), Fmt.money(T.EXIT_STAKE_TARGET)], 11, P.GREEN_TINT))
	col.add_child(stake)
	var grid_card := UI.panel("Card")
	var g := UI.grid(2, 24, 12)
	grid_card.add_child(g)
	var runway := sim.runway_weeks()
	var peak_team := 0
	for t in sim.hist_team:
		peak_team = maxi(peak_team, t)
	g.add_child(UI.figure("RUNWAY", "profitable" if runway >= 999.0 else "%d weeks" % int(runway), 24, P.ORANGE_DARK if runway < 12.0 else P.INK))
	g.add_child(UI.figure("CUSTOMERS", Fmt.count(sim.total_customers()), 24))
	g.add_child(UI.figure("TEAM", "%d (peak %d)" % [sim.headcount(), peak_team], 24))
	g.add_child(UI.figure("CHURN / WEEK", Fmt.pct(sim.average_churn(), 1), 24))
	g.add_child(UI.figure("QUALITY", "%d / 100" % int(sim.quality()), 24))
	g.add_child(UI.figure("GROWTH / QTR", Fmt.signed_pct(sim.growth_rate_q()), 24))
	g.add_child(UI.figure("RAISED", "%d rounds" % sim.rounds_done, 24))
	g.add_child(UI.figure("INCIDENTS", str(sim.incidents_total), 24))
	col.add_child(grid_card)
	return col


func _story() -> Control:
	var band := UI.panel("InkPanel")
	band.custom_minimum_size.y = 150
	var v := UI.vbox(8)
	band.add_child(v)
	var h := UI.hbox(12)
	h.add_child(UI.label("THE STORY SO FAR", Fonts.head(), 22, P.ORANGE))
	h.add_child(UI.caps("%d HEADLINES, %d DECISIONS, %d LAUNCHES" % [sim.news.size(), sim.decisions.size(), sim.launches], 11, P.BONE_DEEP))
	v.add_child(h)
	var picks: Array[Dictionary] = []
	for i in range(sim.news.size() - 1, -1, -1):
		var item: Dictionary = sim.news[i]
		if STORY_KINDS.has(str(item["kind"])):
			picks.push_front(item)
			if picks.size() >= 5:
				break
	var row := UI.hbox(16)
	v.add_child(row)
	for item in picks:
		var col := UI.vbox(4)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var top := UI.hbox(6)
		top.add_child(UI.block(P.ORANGE, 10, 10))
		top.add_child(UI.caps(Fmt.date(int(item["week"])), 11, P.ORANGE))
		col.add_child(top)
		col.add_child(UI.para(str(item["text"]), 14, P.BONE, Fonts.body_medium()))
		row.add_child(col)
	return band


## Horizontal bars per segment: your share, each rival's, and the part nobody has won yet.
class ShareBars extends Control:
	var sim: CompanySim

	func _ready() -> void:
		custom_minimum_size = Vector2(300, 150)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var f := Fonts.caps()
		# Legend first, wrapped into as many rows as the width needs, along the bottom.
		var entries := [["YOU", P.ORANGE]]
		for k in sim.rivals.count():
			entries.append([sim.rivals.names[k].to_upper(), P.RIVAL[k % P.RIVAL.size()]])
		entries.append(["NOT BUYING YET", P.BONE_DARK])
		var spots: Array[Vector2] = []
		var lx := 0.0
		var row := 0
		for e: Array in entries:
			var ew := 30.0 + f.get_string_size(str(e[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			if lx > 0.0 and lx + ew > size.x:
				lx = 0.0
				row += 1
			spots.append(Vector2(lx, row))
			lx += ew
		var legend_h := (row + 1) * 18.0
		for i in entries.size():
			var e: Array = entries[i]
			var ly := size.y - legend_h + spots[i].y * 18.0 + 12.0
			draw_rect(Rect2(spots[i].x, ly - 10, 12, 12), e[1])
			draw_rect(Rect2(spots[i].x, ly - 10, 12, 12), P.INK, false, 1.0)
			draw_string(f, Vector2(spots[i].x + 18, ly), str(e[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, P.INK)
		# One bar per segment: name, your share as a number, then the whole market as a bar.
		var rows := T.SEG_COUNT
		var label_w := 100.0
		var pct_w := 64.0
		# The rows share the height above the legend evenly; each bar sits in the middle of its row.
		var pitch := (size.y - legend_h - 12.0) / rows
		var bar_h := clampf(pitch - 18.0, 14.0, 40.0)
		for s in rows:
			var y := s * pitch + (pitch - bar_h) * 0.5
			draw_string(f, Vector2(0, y + bar_h * 0.5 + 5), str(T.SEG_NAMES[s]).to_upper(), HORIZONTAL_ALIGNMENT_LEFT, label_w, 12, P.INK)
			var total := maxf(1.0, sim.tam[s])
			draw_string(Fonts.num(), Vector2(label_w, y + bar_h * 0.5 + 7), Fmt.pct(sim.customers[s] / total, 1), HORIZONTAL_ALIGNMENT_RIGHT, pct_w - 10.0, 17, P.ORANGE_DARK)
			var x := label_w + pct_w
			var w := size.x - x
			var mine := sim.customers[s] / total * w
			draw_rect(Rect2(x, y, w, bar_h), P.BONE_DARK)
			draw_rect(Rect2(x, y, mine, bar_h), P.ORANGE)
			var rx := x + mine
			for k in sim.rivals.count():
				var rw := sim.rivals.customers[k * T.SEG_COUNT + s] / total * w
				draw_rect(Rect2(rx, y, rw, bar_h), P.RIVAL[k % P.RIVAL.size()])
				rx += rw
			draw_rect(Rect2(x, y, w, bar_h), P.INK, false, 2.0)
