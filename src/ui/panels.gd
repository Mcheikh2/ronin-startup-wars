## Contents of the seven tabs. Each builder fills a VBox from the current company state; buttons
## call CompanySim actions through screen.act(), which reports the reason when an action is refused.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const UI := preload("res://src/ui/ui.gd")
const PX := preload("res://src/ui/pixel_art.gd")
const Chart := preload("res://src/ui/chart.gd")

const STYLE_NAMES := ["COPYCAT", "INCUMBENT", "BLITZ"]

var screen  # GameScreen
var sim: CompanySim
var _armed_fire := -1
var _armed_until := 0

static var _portraits := {}

## Tabs that are built once and then updated in place (update_in_place()). Rebuilding every control
## of a 28-person team tab, or of 80 headlines, took tens of milliseconds plus a long layout frame;
## at the fast clock speeds that was a visible hitch once a second (docs/PERFORMANCE.md).
const TEAM_TAB := 2
const NEWS_TAB := 6
## Headlines the news tab shows, newest first.
const NEWS_SHOWN := 80
## The news rows start after the heading and its rule.
const NEWS_FIRST_ROW := 2

var _live_tab := -1
var _live_box: VBoxContainer
var _live_anchor: Control  # the view's first control: gone once the box is cleared for another tab
# Team tab
var _team_note: Label
var _team_figures: Array[Label] = []
var _team_rows_box: VBoxContainer
var _team_rows := {}  # uid -> {"card", "founder", "status", "skill", "morale", "burnout", "pay", "wants", "rest", "fire"}
var _cand_grid: GridContainer
var _cand_keys := PackedStringArray()
var _cand_hires: Array[Button] = []
var _cand_empty: Label
# News tab
var _news_note: Label
var _news_rows: Array[Control] = []  # newest first
var _news_last := -1  # index in sim.news of the newest row shown


# --- Shared pieces -----------------------------------------------------------------------------------

func _section(box: VBoxContainer, title: String, note: String = "") -> void:
	var h := UI.hbox(10)
	var l := UI.label(title, Fonts.head(), 22, P.INK)
	h.add_child(l)
	if not note.is_empty():
		var n := UI.caps(note, 11, P.INK_SOFT)
		n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(n)
	box.add_child(h)
	box.add_child(UI.block(P.INK, 0, 2))


func _figures(box: Control, items: Array, value_size: int = 22) -> void:
	var g := UI.grid(items.size(), 18, 4)
	for it: Array in items:
		var color: Color = it[2] if it.size() > 2 else P.INK
		g.add_child(UI.figure(it[0], it[1], value_size, color))
	box.add_child(g)


func _meter_row(box: Control, caption: String, value01: float, text: String, color: Color = P.ORANGE) -> void:
	var h := UI.hbox(10)
	var c := UI.caps(caption, 11, P.INK)
	c.custom_minimum_size.x = 130
	h.add_child(c)
	var m := UI.meter(value01, color, 14)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(m)
	var t := UI.label(text, Fonts.num(), 15, P.INK)
	t.custom_minimum_size.x = 150
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(t)
	box.add_child(h)


func _stepper(box: Control, caption: String, value_text: String, minus: Callable, plus: Callable, tip: String = "") -> void:
	var h := UI.hbox(8)
	var c := UI.caps(caption, 11, P.INK)
	c.custom_minimum_size.x = 150
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(c)
	h.add_child(UI.game_button("-", func() -> void: screen.act(minus), "ChipButton", 40))
	var v := UI.label(value_text, Fonts.num(), 18, P.INK)
	v.custom_minimum_size.x = 120
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(v)
	h.add_child(UI.game_button("+", func() -> void: screen.act(plus), "ChipButton", 40))
	if not tip.is_empty():
		var tl := UI.para(tip, 13, P.INK_SOFT)
		tl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(tl)
	box.add_child(h)


func _chips(box: Control, caption: String, labels: Array, selected: int, on_pick: Callable, tips: Array = []) -> void:
	var h := UI.hbox(6)
	var c := UI.caps(caption, 11, P.INK)
	c.custom_minimum_size.x = 150
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(c)
	for k in labels.size():
		var b := UI.game_button(str(labels[k]), func() -> void: screen.act(on_pick.bind(k)), "ChipButton")
		b.toggle_mode = true
		b.set_pressed_no_signal(k == selected)
		if k < tips.size():
			b.tooltip_text = str(tips[k])
		h.add_child(b)
	box.add_child(h)


func _line(box: Control, text: String, color: Color = P.INK_SOFT, font_size: int = 14) -> void:
	box.add_child(UI.para(text, font_size, color))


## Brings the team or news tab up to date without rebuilding it, when `box` holds that tab's view.
## Returns false when it does not (another tab, or nothing built yet): the caller builds the tab.
func update_in_place(box: VBoxContainer, tab: int) -> bool:
	if tab != _live_tab or box != _live_box or not is_instance_valid(_live_anchor) or _live_anchor.get_parent() != box:
		return false
	if tab == TEAM_TAB:
		_team_update()
	elif tab == NEWS_TAB:
		_news_update()
	else:
		return false
	return true


## Drops the references of a view whose box is about to be cleared.
func forget_live() -> void:
	_live_tab = -1
	_live_box = null
	_live_anchor = null
	_team_rows.clear()
	_team_figures.clear()
	_cand_hires.clear()
	_cand_keys = PackedStringArray()
	_news_rows.clear()
	_news_last = -1


func _go_live(box: VBoxContainer, tab: int) -> void:
	_live_tab = tab
	_live_box = box
	_live_anchor = box.get_child(0) as Control


## A section heading like _section(), whose note can change: returns the note's label.
func _live_section(box: VBoxContainer, title: String) -> Label:
	var h := UI.hbox(10)
	h.add_child(UI.label(title, Fonts.head(), 22, P.INK))
	var n := UI.caps("", 11, P.INK_SOFT)
	n.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(n)
	box.add_child(h)
	box.add_child(UI.block(P.INK, 0, 2))
	return n


# Setters that touch a control only when its value really changes, so an update in place lays out
# only what moved.
static func _set_text(l: Label, text: String) -> void:
	if l.text != text:
		l.text = text


## Small capitals that disappear when there is nothing to say.
static func _set_caps(l: Label, text: String) -> void:
	_set_text(l, text.to_upper())
	l.visible = not text.is_empty()


static func _set_color(l: Label, color: Color) -> void:
	if l.get_theme_color("font_color") != color:
		l.add_theme_color_override("font_color", color)


static func _set_meter(m: Control, value01: float) -> void:
	var meter := m as UI.Meter
	var v := clampf(value01, 0.0, 1.0)
	if meter.value != v:
		meter.value = v
		meter.queue_redraw()


static func portrait(looks: int, role: int, trait_id: int, founder: bool) -> ImageTexture:
	var key := "%d|%d|%d|%s" % [looks, role, trait_id, founder]
	if not _portraits.has(key):
		var img := Image.create(14, 14, false, Image.FORMAT_RGBA8)
		img.fill(PX.BONE_D)
		PX.blit(img, PX.person(looks, role, trait_id, founder, 0, false), 1, 1)
		_portraits[key] = ImageTexture.create_from_image(img)
	return _portraits[key]


func _portrait_rect(looks: int, role: int, trait_id: int, founder: bool, px_size: int = 56) -> TextureRect:
	var r := TextureRect.new()
	r.texture = portrait(looks, role, trait_id, founder)
	r.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	r.custom_minimum_size = Vector2(px_size, px_size)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return r


func _role_color(role: int) -> Color:
	match role:
		T.ROLE_GROWTH:
			return P.ORANGE_DARK
		T.ROLE_SUPPORT:
			return P.INK_SOFT
	return P.GREEN


func _price_step(seg: int, delta: int) -> void:
	sim.set_price_step(seg, sim.price_step[seg] + delta)


func _marketing_step(delta: int) -> void:
	sim.set_marketing_step(sim.marketing_step + delta)


func _seats_step(delta: int) -> void:
	sim.set_agent_seats(sim.agent_seats + delta)


# --- 1 Company --------------------------------------------------------------------------------------

func company(box: VBoxContainer) -> void:
	_section(box, "GOALS", "BEFORE THE END OF YEAR FIVE")
	_meter_row(box, "ARR", sim.arr() / T.ARR_TARGET, "%s / %s" % [Fmt.money(sim.arr()), Fmt.money(T.ARR_TARGET)], P.ORANGE)
	_meter_row(box, "YOUR STAKE", sim.stake_value() / T.EXIT_STAKE_TARGET, "%s / %s" % [Fmt.money(sim.stake_value()), Fmt.money(T.EXIT_STAKE_TARGET)], P.GREEN)
	_meter_row(box, "TIME", float(sim.week) / T.MAX_WEEKS, "%s of Y5 W52" % Fmt.date(sim.week), P.INK)
	_line(box, "Win by reaching %s in annual recurring revenue, or by selling the company when your own stake is worth %s. Cash below zero ends it." % [Fmt.money(T.ARR_TARGET), Fmt.money(T.EXIT_STAKE_TARGET)])

	_section(box, "LAST WEEK'S MONEY")
	var breakdown: Dictionary = sim.last.get("breakdown", sim.cost_breakdown())
	var revenue: float = sim.last.get("revenue", sim.weekly_revenue())
	var biggest := revenue
	for v: float in breakdown.values():
		biggest = maxf(biggest, v)
	biggest = maxf(biggest, 1.0)
	_money_bar(box, "REVENUE", revenue, revenue / biggest, P.GREEN)
	for key: String in breakdown.keys():
		var v: float = breakdown[key]
		if v <= 0.5 and key == "Token overage":
			continue
		_money_bar(box, key.to_upper(), -v, v / biggest, P.ORANGE if key == "Token overage" else P.INK)
	var net := revenue - float(sim.last.get("costs", sim.weekly_costs()))
	var nl := UI.hbox(10)
	nl.add_child(UI.caps("NET", 12, P.INK))
	nl.add_child(UI.spacer())
	nl.add_child(UI.num(("+" if net >= 0.0 else "") + Fmt.money(net), 22, P.GREEN if net >= 0.0 else P.ORANGE_DARK))
	box.add_child(nl)

	_section(box, "OFFICE", "%d OF %d DESKS USED" % [sim.headcount(), sim.desks()])
	var cur: Dictionary = T.OFFICES[sim.office_tier]
	_figures(box, [["NOW", str(cur["name"])], ["RENT / WEEK", Fmt.money(float(cur["rent"]))], ["DESKS", str(int(cur["desks"]))]], 18)
	if sim.office_tier < T.OFFICES.size() - 1:
		var nxt: Dictionary = T.OFFICES[sim.office_tier + 1]
		var card := UI.panel("SoftPanel")
		var v := UI.vbox(6)
		card.add_child(v)
		v.add_child(UI.caps("NEXT: " + str(nxt["name"]).to_upper(), 12, P.INK))
		_figures(v, [["DESKS", str(int(nxt["desks"]))], ["RENT / WEEK", Fmt.money(float(nxt["rent"]))], ["FIT-OUT", Fmt.money(float(nxt["fitout"]))], ["MORALE", "%+d" % int(float(nxt["morale"]) - float(cur["morale"]))]], 18)
		var why := sim.office_block_reason()
		var b := UI.game_button("MOVE IN", func() -> void: screen.act(sim.upgrade_office, "cash"), "GreenButton")
		b.disabled = not why.is_empty()
		b.tooltip_text = why
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		v.add_child(b)
		box.add_child(card)


func _money_bar(box: Control, caption: String, amount: float, share: float, color: Color) -> void:
	var h := UI.hbox(10)
	var c := UI.caps(caption, 11, P.INK)
	c.custom_minimum_size.x = 140
	h.add_child(c)
	var m := UI.meter(share, color, 10)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(m)
	var t := UI.label(("+" if amount > 0.0 else "") + Fmt.money(amount), Fonts.num(), 15, P.INK)
	t.custom_minimum_size.x = 100
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(t)
	box.add_child(h)


# --- 2 Product ---------------------------------------------------------------------------------------

func product(box: VBoxContainer) -> void:
	_section(box, "THE PRODUCT", "%s  %s" % [sim.product_name.to_upper(), sim.version_label().to_upper()])
	var cap: float = sim.last.get("capacity", 0.0)
	var made: float = sim.last.get("features_made", 0.0)
	_figures(box, [["SHIPPED", "%d features" % int(sim.features)], ["READY", "%.1f" % sim.pending], ["BUILT / WEEK", "%.1f" % made], ["ENGINEERING", "%.1f pts" % cap]])
	_section(box, "HEALTH")
	_meter_row(box, "QUALITY", sim.quality() / 100.0, "%d / 100" % int(sim.quality()), P.GREEN)
	_meter_row(box, "CODE HEALTH", sim.code_quality() / 100.0, "%d / 100" % int(sim.code_quality()), P.GREEN)
	_meter_row(box, "OPEN BUGS", clampf(sim.bug_density(), 0.0, 1.0), "%d (%.2f per feature)" % [int(sim.bugs), sim.bug_density()], P.ORANGE)
	_meter_row(box, "TECH DEBT", clampf(sim.debt_ratio(), 0.0, 1.0), "%d pts (ratio %.2f)" % [int(sim.debt), sim.debt_ratio()], P.INK)
	var drag := 1.0 - sim.debt_velocity()
	_line(box, "Debt makes every engineer %d%% slower and adds bugs and incidents. Cowboys and Autopilot agents write the most; perfectionists the least." % int(drag * 100.0))
	_line(box, "Each open bug per feature adds churn: Indie %s, Teams %s, Enterprise %s per week." % [Fmt.pct(T.SEG_BUG_CHURN[0] * sim.bug_density(), 1), Fmt.pct(T.SEG_BUG_CHURN[1] * sim.bug_density(), 1), Fmt.pct(T.SEG_BUG_CHURN[2] * sim.bug_density(), 1)])

	_section(box, "FIT WITH EACH SEGMENT", "SHIPPED FEATURES THEY EXPECT")
	for s in T.SEG_COUNT:
		var req: float = T.SEG_FEATURE_REQ[s]
		var note := "%d / %d" % [int(sim.features), int(req)]
		if sim.features < req * T.SEG_MIN_FIT:
			note += "  (ignored below %d)" % int(req * T.SEG_MIN_FIT)
		_meter_row(box, str(T.SEG_NAMES[s]).to_upper(), clampf(sim.features / req, 0.0, 1.0), note, P.SEGMENT[s])
	_line(box, "Enterprise also wants growth people to sell, a reputation above 45, and ideally an audit (it happens through events).")

	_section(box, "RELEASES")
	_figures(box, [["LAUNCHES", str(sim.launches)], ["HYPE", "%d" % int(sim.hype)], ["LAST", Fmt.date(sim.last_launch_week) if sim.launched else "never"]])
	var why := sim.can_launch()
	var b := UI.game_button("LAUNCH %.1f FEATURES  (L)" % sim.pending, screen.do_launch, "PrimaryButton")
	b.disabled = not why.is_empty()
	b.tooltip_text = why
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(b)
	if not why.is_empty():
		_line(box, why, P.INK_SOFT)


# --- 3 Team ------------------------------------------------------------------------------------------

## Builds the team tab once; _team_update() then keeps it current (one row per person, by uid).
func team(box: VBoxContainer) -> void:
	_team_note = _live_section(box, "THE TEAM")
	var figures := UI.grid(4, 18, 4)
	_team_figures.clear()
	for caption: String in ["PAYROLL / WEEK", "MORALE", "BURNOUT", "LEFT SO FAR"]:
		var f := UI.figure(caption, "", 22)
		figures.add_child(f)
		_team_figures.append(f.get_child(1) as Label)
	box.add_child(figures)
	_team_rows_box = UI.vbox(14)
	box.add_child(_team_rows_box)
	_team_rows.clear()

	_section(box, "CANDIDATES", "NEW FACES EVERY %d WEEKS" % T.CANDIDATE_REFRESH_WEEKS)
	_cand_grid = UI.grid(2, 8, 8)
	_cand_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_cand_grid)
	_cand_keys = PackedStringArray()
	_cand_hires.clear()
	_cand_empty = UI.para("Nobody is waiting. Post a job ad, or wait for the next batch.", 14, P.INK_SOFT)
	box.add_child(_cand_empty)
	var ad := UI.game_button("POST A JOB AD  (%s)" % Fmt.money(T.JOB_AD_COST), func() -> void: screen.act(sim.post_job_ad), "ChipButton")
	ad.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.add_child(ad)
	_go_live(box, TEAM_TAB)
	_team_update()


## Puts the company's current team into the tab: figures, a row per person in team order (rows of
## people who left are dropped, new people get a row), and the candidates.
func _team_update() -> void:
	var s := sim.staff
	_set_text(_team_note, "%d OF %d DESKS" % [sim.headcount(), sim.desks()])
	var morale := s.average(s.morale)
	var burn := s.average(s.burnout)
	_set_text(_team_figures[0], Fmt.money(sim.salaries_week()))
	_set_text(_team_figures[1], "%d" % int(morale))
	_set_color(_team_figures[1], P.ORANGE_DARK if morale < 45.0 else P.INK)
	_set_text(_team_figures[2], "%d" % int(burn))
	_set_color(_team_figures[2], P.ORANGE_DARK if burn > 60.0 else P.INK)
	_set_text(_team_figures[3], str(sim.departures))
	var here := {}
	for i in s.count():
		var uid := s.uids[i]
		here[uid] = true
		var row: Dictionary = _team_rows.get(uid, {})
		if row.is_empty():
			row = _person_row(i)
			_team_rows[uid] = row
			_team_rows_box.add_child(row["card"])
		var card: Control = row["card"]
		if card.get_index() != i:
			_team_rows_box.move_child(card, i)
		_person_row_update(row, i)
	for uid: int in _team_rows.keys():
		if not here.has(uid):
			var gone: Control = _team_rows[uid]["card"]
			_team_rows_box.remove_child(gone)
			gone.queue_free()
			_team_rows.erase(uid)
	# New candidate cards only when the list changed (every few weeks, after a hire or a job ad).
	var c := sim.candidates
	var keys := PackedStringArray()
	for k in c.count():
		keys.append("%s|%d" % [c.names[k], c.looks[k]])
	if keys != _cand_keys:
		UI.clear(_cand_grid)
		_cand_hires.clear()
		for k in c.count():
			_cand_grid.add_child(_candidate_card(k))
		_cand_keys = keys
	for k in _cand_hires.size():
		_hire_state(_cand_hires[k], k)
	_cand_empty.visible = c.count() == 0


## One person's row. What can change is kept in the returned dictionary for _person_row_update().
func _person_row(i: int) -> Dictionary:
	var s := sim.staff
	var founder := s.is_founder(i)
	var row := {"founder": founder}
	var card := UI.panel("SoftPanel")
	row["card"] = card
	var h := UI.hbox(10)
	card.add_child(h)
	h.add_child(_portrait_rect(s.looks[i], s.roles[i], s.traits[i], founder, 52))
	var info := UI.vbox(2)
	info.custom_minimum_size.x = 186
	var title := UI.label(s.names[i], Fonts.head(), 18, P.INK)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(title)
	var tags := HFlowContainer.new()
	tags.add_theme_constant_override("h_separation", 4)
	tags.add_theme_constant_override("v_separation", 4)
	tags.add_child(UI.tag("FOUNDER" if founder else str(T.ROLE_NAMES[s.roles[i]]).to_upper(), P.INK if founder else _role_color(s.roles[i])))
	var trait_tag := UI.tag(str(T.TRAIT_NAMES[s.traits[i]]).to_upper(), P.BONE_DEEP, P.INK)
	trait_tag.tooltip_text = str(T.TRAIT_BLURBS[s.traits[i]])
	trait_tag.mouse_filter = Control.MOUSE_FILTER_STOP
	tags.add_child(trait_tag)
	info.add_child(tags)
	var status := UI.caps("", 10, P.ORANGE_DARK)
	status.visible = false
	info.add_child(status)
	row["status"] = status
	h.add_child(info)
	var bars := UI.vbox(3)
	bars.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for part: Array in [["skill", "SKILL", P.INK], ["morale", "MORALE", P.GREEN], ["burnout", "BURNOUT", P.ORANGE]]:
		var m := _mini_meter(part[1], 0.0, part[2])
		bars.add_child(m)
		row[part[0]] = m.get_child(1)
	h.add_child(bars)
	var right := UI.vbox(4)
	right.custom_minimum_size.x = 136
	if founder:
		right.add_child(UI.caps("PAID IN EQUITY", 10, P.INK_SOFT))
		var stake := UI.num("", 16)
		right.add_child(stake)
		row["pay"] = stake
	else:
		var pay := UI.num("", 15)
		right.add_child(pay)
		row["pay"] = pay
		var wants := UI.caps("", 10, P.ORANGE_DARK)
		wants.visible = false
		right.add_child(wants)
		row["wants"] = wants
		var buttons := UI.hbox(4)
		# At the fast clock speeds this tab can be up to a second old, and people may have left
		# since: the buttons find their person by uid when pressed, never by the row's old index.
		var uid := s.uids[i]
		var raise := UI.game_button("RAISE", func() -> void: screen.act(func() -> String: return sim.give_raise(sim.staff.index_of(uid))), "ChipButton")
		raise.tooltip_text = "Pay +10% or what they expect, whichever is more"
		buttons.add_child(raise)
		var off := UI.game_button("REST", func() -> void: screen.act(func() -> String: return sim.give_time_off(sim.staff.index_of(uid))), "ChipButton")
		off.tooltip_text = "A week off: -15 burnout, no output this week"
		buttons.add_child(off)
		row["rest"] = off
		right.add_child(buttons)
		var fire := UI.game_button("LET GO", _on_fire.bind(uid), "ChipButton")
		fire.tooltip_text = "Severance: %d weeks of salary. The team takes it badly." % int(T.SEVERANCE_WEEKS)
		right.add_child(fire)
		row["fire"] = fire
	h.add_child(right)
	return row


## Shows person i (whose row this is) as they are this week.
func _person_row_update(row: Dictionary, i: int) -> void:
	var s := sim.staff
	var founder: bool = row["founder"]
	var status := ""
	if s.leave[i] > 0:
		status = "On leave, %d wk" % s.leave[i]
	elif s.agent[i] == 1:
		status = "Supervising an AI agent"
	elif not founder and s.tenure[i] < int(T.RAMP_WEEKS):
		status = "Still ramping up"
	_set_caps(row["status"], status)
	_set_meter(row["skill"], s.skill[i])
	_set_meter(row["morale"], s.morale[i] / 100.0)
	_set_meter(row["burnout"], s.burnout[i] / 100.0)
	if founder:
		_set_text(row["pay"], Fmt.pct(sim.ownership, 1))
		return
	_set_text(row["pay"], "%s / yr" % Fmt.money(s.salary[i]))
	var gap := s.expect[i] - s.salary[i]
	_set_caps(row["wants"], ("WANTS %s" % Fmt.money(s.expect[i])) if gap > 500.0 else "")
	(row["rest"] as Button).disabled = s.leave[i] > 0
	var armed := _armed_fire == s.uids[i] and Time.get_ticks_msec() < _armed_until
	var fire := row["fire"] as Button
	var fire_text := "SURE? LET GO" if armed else "LET GO"
	if fire.text != fire_text:
		fire.text = fire_text


func _on_fire(uid: int) -> void:
	if _armed_fire == uid and Time.get_ticks_msec() < _armed_until:
		_armed_fire = -1
		var i := sim.staff.index_of(uid)
		screen.act(sim.fire.bind(i))
		return
	_armed_fire = uid
	_armed_until = Time.get_ticks_msec() + 4000
	screen.refresh()


## Hires the candidate a card showed, found by name and looks; "" when hired, otherwise why not.
func _hire_shown(who_name: String, who_looks: int) -> String:
	var s := sim.candidates
	for k in s.count():
		if s.names[k] == who_name and s.looks[k] == who_looks:
			return sim.hire(k)
	return "%s is no longer looking: the candidates have changed" % who_name


func _mini_meter(caption: String, value01: float, color: Color) -> Control:
	var h := UI.hbox(6)
	var c := UI.caps(caption, 9, P.INK_SOFT)
	c.custom_minimum_size.x = 58
	h.add_child(c)
	var m := UI.meter(value01, color, 8)
	m.custom_minimum_size.x = 56
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(m)
	return h


## A candidate's card; its HIRE button is listed in _cand_hires, in candidate order.
func _candidate_card(c: int) -> Control:
	var s := sim.candidates
	var card := UI.panel("Card")
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(4)
	card.add_child(v)
	var top := UI.hbox(10)
	top.add_child(_portrait_rect(s.looks[c], s.roles[c], s.traits[c], false, 48))
	var info := UI.vbox(2)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var cname := UI.label(s.names[c], Fonts.head(), 17, P.INK)
	cname.clip_text = true
	cname.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	info.add_child(cname)
	info.add_child(UI.caps(str(T.ROLE_NAMES[s.roles[c]]), 10, _role_color(s.roles[c])))
	info.add_child(UI.caps(str(T.TRAIT_NAMES[s.traits[c]]), 10, P.INK_SOFT))
	top.add_child(info)
	v.add_child(top)
	v.add_child(UI.para(str(T.TRAIT_BLURBS[s.traits[c]]), 13, P.INK_SOFT))
	v.add_child(_mini_meter("SKILL", s.skill[c], P.INK))
	var row := UI.hbox(8)
	row.add_child(UI.num("%s / yr" % Fmt.money(s.salary[c]), 15))
	row.add_child(UI.spacer())
	# The candidates are replaced every few weeks, and this card may be up to a second old at the
	# fast clock speeds: the button hires the person on the card or nobody, never whoever now has
	# the card's place in the list.
	var who_name := s.names[c]
	var who_looks := s.looks[c]
	var hire := UI.game_button("HIRE", func() -> void: screen.act(func() -> String: return _hire_shown(who_name, who_looks), "hire"), "GreenButton")
	_hire_state(hire, c)
	_cand_hires.append(hire)
	row.add_child(hire)
	v.add_child(row)
	return card


## Whether candidate c can be hired now (a free desk, cash for the fee), shown on their HIRE button.
func _hire_state(hire: Button, c: int) -> void:
	var fee := sim.candidates.salary[c] / 52.0 * T.HIRE_FEE_WEEKS
	var why := ""
	if sim.headcount() >= sim.desks():
		why = "No free desk: move to a bigger office first"
	elif sim.cash < fee:
		why = "Not enough cash for the hiring fee"
	hire.disabled = not why.is_empty()
	hire.tooltip_text = why if not why.is_empty() else "Hiring fee %s, then salary weekly" % Fmt.money(fee)


# --- 4 Market ----------------------------------------------------------------------------------------

func market(box: VBoxContainer) -> void:
	_section(box, "CUSTOMERS", "PER SEGMENT, THIS WEEK")
	var won: PackedFloat64Array = sim.last.get("won", PackedFloat64Array([0.0, 0.0, 0.0]))
	var lost: PackedFloat64Array = sim.last.get("lost", PackedFloat64Array([0.0, 0.0, 0.0]))
	var g := UI.grid(5, 14, 6)
	for head in ["SEGMENT", "CUSTOMERS  WON / LOST", "CHURN / WK", "PRICE / MO", ""]:
		g.add_child(UI.caps(head, 10, P.INK_SOFT))
	for s in T.SEG_COUNT:
		var name_box := UI.hbox(6)
		name_box.add_child(UI.block(P.SEGMENT[s], 12, 12))
		name_box.add_child(UI.label(str(T.SEG_NAMES[s]).to_upper(), Fonts.head(), 17, P.INK))
		g.add_child(name_box)
		var count_box := UI.hbox(10)
		count_box.add_child(UI.num(Fmt.count(sim.customers[s]), 18))
		var flow := UI.label("+%s / -%s" % [Fmt.count(won[s]), Fmt.count(lost[s])], Fonts.num(), 13, P.INK_SOFT)
		flow.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		count_box.add_child(flow)
		g.add_child(count_box)
		var churn := sim.churn_rate(s) if sim.launched else 0.0
		g.add_child(UI.label(Fmt.pct(churn, 1), Fonts.num(), 15, P.ORANGE_DARK if churn > 0.03 else P.INK))
		var price := sim.base_price[s] * sim.price_mult(s)
		g.add_child(UI.label(Fmt.money(price), Fonts.num(), 15, P.INK))
		var ph := UI.hbox(2)
		ph.add_child(UI.game_button("-", func() -> void: screen.act(_price_step.bind(s, -1)), "ChipButton", 34))
		ph.add_child(UI.game_button("+", func() -> void: screen.act(_price_step.bind(s, 1)), "ChipButton", 34))
		g.add_child(ph)
	box.add_child(g)
	_line(box, "Higher prices bring revenue but fewer Indie buyers and more churn. Enterprise barely notices.")

	_section(box, "MARKETING")
	var spend: float = T.MARKETING_STEPS[sim.marketing_step]
	_stepper(box, "WEEKLY BUDGET", Fmt.money(spend), _marketing_step.bind(-1), _marketing_step.bind(1), "Presence x%.2f with Indie buyers" % sim.marketing_presence(0))
	_figures(box, [["REPUTATION", "%d" % int(sim.reputation)], ["HYPE", "%d" % int(sim.hype)], ["GROWTH PEOPLE", str(sim.staff.count_role(T.ROLE_GROWTH))]], 18)
	for id in T.CAMPAIGNS.size():
		box.add_child(_campaign_row(id))

	_section(box, "RIVALS", "EACH RUNS ITS OWN COMPANY")
	for k in sim.rivals.count():
		box.add_child(_rival_card(k))


func _campaign_row(id: int) -> Control:
	var def: Dictionary = T.CAMPAIGNS[id]
	var h := UI.hbox(10)
	var name_box := UI.vbox(0)
	name_box.custom_minimum_size.x = 200
	name_box.add_child(UI.label(str(def["name"]).to_upper(), Fonts.head(), 16, P.INK))
	var boost: Array = def["boost"]
	name_box.add_child(UI.caps("%d WK  /  INDIE %+d%%  TEAMS %+d%%  ENT %+d%%" % [int(def["weeks"]), int(float(boost[0]) * 100.0), int(float(boost[1]) * 100.0), int(float(boost[2]) * 100.0)], 9, P.INK_SOFT))
	h.add_child(name_box)
	h.add_child(UI.spacer())
	var idx := sim.campaign_ids.find(id)
	if idx >= 0:
		h.add_child(UI.tag("RUNNING, %d WK LEFT" % (sim.campaign_until[idx] - sim.week), P.GREEN))
	else:
		var why := sim.campaign_block_reason(id)
		var b := UI.game_button("START  %s" % Fmt.money(float(def["cost"])), func() -> void: screen.act(sim.start_campaign.bind(id), "cash"), "ChipButton")
		b.disabled = not why.is_empty()
		b.tooltip_text = why
		h.add_child(b)
	return h


func _rival_card(k: int) -> Control:
	var r := sim.rivals
	var card := UI.panel("SoftPanel")
	var v := UI.vbox(4)
	card.add_child(v)
	var top := UI.hbox(8)
	top.add_child(UI.label(r.names[k].to_upper(), Fonts.head(), 18, P.INK if r.alive[k] == 1 else P.INK_FAINT))
	top.add_child(UI.tag(STYLE_NAMES[clampi(r.styles[k], 0, 2)], P.ORANGE_DARK if r.styles[k] == T.RIVAL_BLITZ else P.INK))
	if r.alive[k] == 0:
		top.add_child(UI.tag("SHUT DOWN", P.INK_FAINT))
	elif not r.is_in_market(k):
		top.add_child(UI.tag("NOT IN THE MARKET YET", P.BONE_DEEP, P.INK))
	v.add_child(top)
	v.add_child(UI.para(r.taglines[k], 13, P.INK_SOFT))
	if r.alive[k] == 1:
		var quality_label := "%d" % int(r.quality[k])
		_figures(v, [["CUSTOMERS", Fmt.count(r.customers_of(k))], ["FEATURES", "%d" % int(r.features[k])], ["QUALITY", quality_label], ["CASH", Fmt.money(r.cash[k])]], 15)
	return card


# --- 5 Money -----------------------------------------------------------------------------------------

func money(box: VBoxContainer) -> void:
	_section(box, "MONEY")
	var runway := sim.runway_weeks()
	_figures(box, [["CASH", Fmt.money(sim.cash)], ["NET / WEEK", Fmt.money(sim.weekly_revenue() - sim.weekly_costs())], ["RUNWAY", "profitable" if runway >= 999.0 else "%d wk" % int(runway), P.ORANGE_DARK if runway < 12.0 else P.INK]])
	var chart := Chart.new()
	chart.custom_minimum_size = Vector2(0, 150)
	var n := sim.hist_cash.size()
	var from := maxi(0, n - 104)
	chart.first_week = from
	chart.set_data([sim.hist_cash.slice(from, n)], [P.INK], PackedStringArray(["Cash, last two years"]))
	chart.fill_first = true
	box.add_child(chart)

	_section(box, "OWNERSHIP", "VALUATION %s" % Fmt.money(sim.valuation()))
	var cap := CapBar.new()
	cap.ownership = sim.ownership
	cap.custom_minimum_size = Vector2(0, 34)
	box.add_child(cap)
	_figures(box, [["YOU OWN", Fmt.pct(sim.ownership, 1)], ["YOUR STAKE", Fmt.money(sim.stake_value())], ["GROWTH / QUARTER", Fmt.signed_pct(sim.growth_rate_q())], ["BOARD PRESSURE", "%d" % int(sim.pressure), P.ORANGE_DARK if sim.pressure > 60.0 else P.INK]], 18)
	if not sim.investors.is_empty():
		_line(box, "Investors: " + ", ".join(sim.investors))

	var r := sim.next_round()
	if r.is_empty():
		_section(box, "FUNDING", "ALL ROUNDS RAISED")
	else:
		_section(box, "FUNDING", "NEXT: " + str(r["name"]).to_upper())
		if sim.raising_weeks > 0:
			_line(box, "Pitching: answers in %d week(s). A term sheet arrives as a card if investors bite." % sim.raising_weeks, P.INK, 15)
		else:
			var pre := sim.valuation()
			var steps := PackedStringArray()
			for d: float in T.DILUTION_STEPS:
				steps.append("%d%%" % int(d * 100.0))
			_line(box, "Selling more of the company raises more cash. Estimates at today's valuation:", P.INK, 14)
			var g := UI.grid(T.DILUTION_STEPS.size(), 8, 6)
			for k in T.DILUTION_STEPS.size():
				var d: float = T.DILUTION_STEPS[k]
				var amount := pre * d / (1.0 - d)
				var why := sim.raise_block_reason()
				var b := UI.game_button("SELL %d%%\n~%s" % [int(d * 100.0), Fmt.money(amount)], func() -> void: screen.act(sim.start_raise.bind(k)), "ChipButton")
				b.disabled = not why.is_empty()
				b.tooltip_text = why if not why.is_empty() else "Pitch for %d weeks; chance depends on valuation and the climate" % T.RAISE_WEEKS
				b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				g.add_child(b)
			g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			box.add_child(g)
			var why_all := sim.raise_block_reason()
			if not why_all.is_empty():
				_line(box, why_all, P.ORANGE_DARK)
	_section(box, "SELL THE COMPANY")
	if sim.shopping_weeks > 0:
		_line(box, "Bankers are talking to buyers: %d week(s) left." % sim.shopping_weeks, P.INK, 15)
	else:
		var why := sim.shop_block_reason()
		var b := UI.game_button("HIRE BANKERS  (%d WEEKS)" % T.SHOP_WEEKS, func() -> void: screen.act(sim.shop_company), "InkButton")
		b.disabled = not why.is_empty()
		b.tooltip_text = why
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.add_child(b)
		_line(box, why if not why.is_empty() else "An offer arrives as a card. Sell when your %s stake clears %s to win." % [Fmt.pct(sim.ownership), Fmt.money(T.EXIT_STAKE_TARGET)])


class CapBar extends Control:
	var ownership := 1.0

	func _draw() -> void:
		var w := size.x * ownership
		draw_rect(Rect2(0, 0, w, size.y), P.ORANGE)
		draw_rect(Rect2(w, 0, size.x - w, size.y), P.GREEN)
		draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), P.INK, false, 2.0)
		var f := Fonts.caps()
		draw_string(f, Vector2(10, size.y * 0.5 + 5), "FOUNDER %s" % Fmt.pct(ownership, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, P.INK)
		if ownership < 0.85:
			draw_string(f, Vector2(w + 10, size.y * 0.5 + 5), "INVESTORS %s" % Fmt.pct(1.0 - ownership, 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, P.BONE)


# --- 6 Ops -------------------------------------------------------------------------------------------

func ops(box: VBoxContainer) -> void:
	_section(box, "SERVERS", "THEY SCALE WITH CUSTOMERS")
	_figures(box, [["SERVERS", str(sim.servers)], ["COST / WEEK", Fmt.money(sim.server_cost_week())], ["INCIDENTS SO FAR", str(sim.incidents_total)]])
	_chips(box, "PLAN", ["LEAN", "BALANCED", "SAFE"], sim.server_plan, sim.set_server_plan, ["Run servers hot: cheapest, overloads under hype", "Room to breathe", "Plenty of headroom: most expensive, fewest overloads"])
	_meter_row(box, "UTILISATION", clampf(sim.utilization, 0.0, 1.0), Fmt.pct(sim.utilization), P.ORANGE if sim.utilization > 0.85 else P.INK)
	_meter_row(box, "OPS COVERAGE", clampf(sim.ops_coverage, 0.0, 1.0), Fmt.pct(minf(sim.ops_coverage, 9.99)), P.GREEN)
	_meter_row(box, "INCIDENT RISK", clampf(sim.incident_chance / 0.3, 0.0, 1.0), "%s / week" % Fmt.pct(sim.incident_chance, 1), P.ORANGE)
	_line(box, "Operations time in the split and firefighters lower the risk. Debt, bugs, hot servers and Autopilot agents raise it.")

	_section(box, "AI AGENTS", "SEATS FOR YOUR ENGINEERS")
	var tips := []
	for k in 3:
		tips.append("%s a seat per month, +%d%% output, %dM tokens a week" % [Fmt.money(T.AGENT_SEAT_MONTH[k]), int(T.AGENT_BOOST[k] * 100.0), int(T.AGENT_TOKENS_WEEK[k])])
	_chips(box, "AUTONOMY", ["ASSIST", "PAIR", "AUTOPILOT"], sim.agent_tier, sim.set_agent_tier, tips)
	if sim.has_mod("agent_cap"):
		_line(box, "Production keys taken away: agents stay in Assist for %d more week(s)." % sim.mod_weeks_left("agent_cap"), P.ORANGE_DARK)
	var engineers := sim.staff.count_role(T.ROLE_ENGINEER)
	_stepper(box, "SEATS", "%d" % sim.agent_seats, _seats_step.bind(-1), _seats_step.bind(1), "%d engineers can supervise one each" % engineers)
	var budget_labels := []
	for m: float in T.TOKEN_BUDGET_STEPS:
		budget_labels.append("%dM" % int(m))
	_chips(box, "TOKENS / MONTH", budget_labels, sim.token_budget_step, sim.set_token_budget_step)
	var budget := sim.token_budget()
	_meter_row(box, "USED THIS MONTH", clampf(sim.tokens_used / maxf(budget, 0.001), 0.0, 1.0) if budget > 0.0 else (1.0 if sim.tokens_used > 0.0 else 0.0), "%.1fM of %dM" % [sim.tokens_used, int(budget)], P.ORANGE)
	var auto := CheckBox.new()
	auto.text = "Auto top-up at %dx the price when the budget runs out" % int(T.TOKEN_OVERAGE_MULT)
	auto.focus_mode = Control.FOCUS_NONE
	auto.button_pressed = sim.auto_topup
	auto.toggled.connect(func(on: bool) -> void: screen.act(sim.set_auto_topup.bind(on)))
	box.add_child(auto)
	_figures(box, [["AGENTS COST / WEEK", Fmt.money(sim.agent_cost_week())], ["WORKING", "yes" if sim.agents_working() else "no", P.INK if sim.agents_working() else P.ORANGE_DARK], ["CHAOS / SEAT", Fmt.pct(T.AGENT_CHAOS[sim.effective_agent_tier()], 1)]], 16)
	_line(box, "Agents add output to the engineer who supervises them, spend tokens, write more debt at higher autonomy, and now and then do something nobody asked for.")


# --- 7 News ------------------------------------------------------------------------------------------

func news(box: VBoxContainer) -> void:
	_news_note = _live_section(box, "THE STANDUP ARCHIVE")
	_news_rows.clear()
	_news_last = -1
	_go_live(box, NEWS_TAB)
	_news_update()


## Adds the headlines that came in since the last update at the top and drops the oldest rows, so
## the tab always shows the newest NEWS_SHOWN. Headlines never change once written.
func _news_update() -> void:
	_set_text(_news_note, "%d HEADLINES, %d DECISIONS" % [sim.news.size(), sim.decisions.size()])
	var n := sim.news.size()
	var oldest := maxi(0, n - NEWS_SHOWN)
	var at := 0
	for i in range(n - 1, maxi(_news_last, oldest - 1), -1):
		var row := _news_row(i)
		_live_box.add_child(row)
		_live_box.move_child(row, NEWS_FIRST_ROW + at)
		_news_rows.insert(at, row)
		at += 1
	_news_last = n - 1
	while _news_rows.size() > n - oldest:
		var gone: Control = _news_rows.pop_back()
		_live_box.remove_child(gone)
		gone.queue_free()


func _news_row(i: int) -> Control:
	var item: Dictionary = sim.news[i]
	var h := UI.hbox(10)
	var d := UI.caps(Fmt.date(int(item["week"])), 11, P.INK_SOFT)
	d.custom_minimum_size.x = 64
	h.add_child(d)
	var kind := str(item["kind"])
	var t := UI.tag(str(P.KIND_LABELS.get(kind, kind.to_upper())), P.KIND_COLORS.get(kind, P.INK), P.BONE if P.KIND_COLORS.get(kind, P.INK) != P.ORANGE else P.INK, 10)
	t.custom_minimum_size.x = 96
	h.add_child(t)
	var l := UI.para(str(item["text"]), 14, P.INK, Fonts.body_medium())
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	return h
