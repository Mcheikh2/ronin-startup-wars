## The live company: top bar, the office, key figures, the work split and launch, seven tabs,
## the news ticker, event cards and tutorial memos.
extends Control

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const UI := preload("res://src/ui/ui.gd")
const OfficeView := preload("res://src/ui/office_view.gd")
const KpiTile := preload("res://src/ui/kpi_tile.gd")
const SplitBar := preload("res://src/ui/split_bar.gd")
const Panels := preload("res://src/ui/panels.gd")
const CardOverlay := preload("res://src/ui/card_overlay.gd")
const Tutorial := preload("res://src/ui/tutorial.gd")
const Ticker := preload("res://src/ui/ticker.gd")
const Icons := preload("res://src/ui/icons.gd")
const EventDeck := preload("res://src/sim/event_deck.gd")

const TAB_NAMES := ["COMPANY", "PRODUCT", "TEAM", "MARKET", "MONEY", "OPS", "NEWS"]
## Width of the tab column; the office, numbers and work panel take the rest.
const RIGHT_COLUMN := 610
## While the clock runs fast, the weekly refresh brings the open tab up to date at most this often.
## A full rebuild of a big tab cost tens of milliseconds (see docs/PERFORMANCE.md; the team and news
## tabs are now updated in place instead); at four weeks a second nobody reads it anyway. Paused,
## stepping, at normal speed or after a click it is brought up to date at once.
const TAB_REBUILD_MSEC := 1000
const PRESETS := [
	["SHIP IT", [0.85, 0.05, 0.05, 0.05]],
	["BALANCED", [0.6, 0.15, 0.15, 0.1]],
	["CLEAN UP", [0.25, 0.25, 0.4, 0.1]],
	["FIREFIGHT", [0.2, 0.45, 0.1, 0.25]],
]

var main  # the game controller (src/game/main.gd), untyped to avoid a preload cycle
var sim: CompanySim
var tutorial_enabled := true
var office: OfficeView
var panels: Panels
var tab_index := 0

var _company: Label
var _product: Label
var _date: Label
var _year_meter: UI.Meter
var _cash: Label
var _runway: Label
var _burn: Label
var _speed_buttons: Array[Button] = []
var _kpis: Array[KpiTile] = []
var _split: SplitBar
var _crunch_buttons: Array[Button] = []
var _launch_button: Button
var _launch_label: Label
var _launch_meter: UI.Meter
var _launch_note: Label
var _tab_buttons: Array[Button] = []
var _tab_body: VBoxContainer
var _tab_scroll: ScrollContainer
var _ticker: Ticker
var _toast: PanelContainer
var _toast_label: Label
var _toast_time := 0.0
var _card: CardOverlay
var _tab_dirty := false
var _tab_built_msec := -100000
var _tutorial: Tutorial

## Controls the tutorial points at.
var top_bar: Control
var speed_box: Control
var kpi_row: Control
var work_panel: Control
var launch_box: Control
var tab_strip: Control


func _ready() -> void:
	panels = Panels.new()
	panels.screen = self
	panels.sim = sim
	var root := UI.vbox(0)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	root.add_child(_build_top_bar())
	var body := UI.hbox(16)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(UI.margin(body, 16, 14, 16, 12))
	(body.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL

	var left := UI.vbox(12)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.5
	body.add_child(left)
	office = OfficeView.new()
	office.sim = sim
	office.size_flags_vertical = Control.SIZE_EXPAND_FILL
	office.custom_minimum_size = Vector2(400, 260)
	left.add_child(office)
	left.add_child(_build_kpis())
	left.add_child(_build_work_panel())

	var right := UI.vbox(0)
	right.size_flags_horizontal = Control.SIZE_FILL
	right.custom_minimum_size.x = RIGHT_COLUMN
	body.add_child(right)
	right.add_child(_build_tabs())
	var card := UI.panel("Card")
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(card)
	_tab_scroll = ScrollContainer.new()
	# Tab content never widens the column: anything too wide is clipped (and the UI tests fail).
	_tab_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_tab_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_child(_tab_scroll)
	var gutter := MarginContainer.new()
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_theme_constant_override("margin_right", 16)
	_tab_scroll.add_child(gutter)
	_tab_body = UI.vbox(14)
	_tab_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_child(_tab_body)

	_ticker = Ticker.new()
	_ticker.sim = sim
	_ticker.custom_minimum_size.y = 40
	root.add_child(_ticker)

	_toast = UI.panel("InkPanel")
	_toast_label = UI.label("", Fonts.body_medium(), 17, P.BONE)
	_toast.add_child(_toast_label)
	_toast.visible = false
	add_child(_toast)

	_tutorial = Tutorial.new()
	_tutorial.screen = self
	_tutorial.enabled = tutorial_enabled
	add_child(_tutorial)
	open_tab(0)
	refresh()
	_tutorial.start.call_deferred()


# --- Building ---------------------------------------------------------------------------------------

func _build_top_bar() -> Control:
	var bar := UI.panel("InkPanel")
	bar.custom_minimum_size.y = 68
	top_bar = bar
	var h := UI.hbox(20)
	bar.add_child(h)
	var name_box := UI.vbox(0)
	name_box.custom_minimum_size.x = 340
	_company = UI.label("", Fonts.head(), 28, P.BONE)
	_company.clip_text = true
	_company.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_box.add_child(_company)
	_product = UI.caps("", 12, P.ORANGE)
	_product.clip_text = true
	_product.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_box.add_child(_product)
	h.add_child(name_box)

	var date_box := UI.vbox(2)
	date_box.custom_minimum_size.x = 150
	date_box.add_child(UI.caps("DATE", 11, P.BONE_DEEP))
	_date = UI.num("", 24, P.BONE)
	date_box.add_child(_date)
	_year_meter = UI.meter(0.0, P.ORANGE, 6, 140)
	date_box.add_child(_year_meter)
	h.add_child(date_box)

	var speeds := UI.hbox(4)
	speeds.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speed_box = speeds
	var group := ButtonGroup.new()
	var tips := ["Pause (Space)", "Play: one week every 1.2 s (Space, -)", "Fast: one week every 0.6 s (+)", "Fastest: one week every 0.25 s (+)"]
	for k in 4:
		var b := Button.new()
		b.theme_type_variation = "ChipButton"
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.icon = Icons.speed(k)
		b.custom_minimum_size = Vector2(46, 38)
		b.tooltip_text = tips[k]
		b.pressed.connect(_on_speed.bind(k))
		speeds.add_child(b)
		_speed_buttons.append(b)
	var step := UI.game_button("+1 WEEK", main.step_week, "ChipButton")
	step.tooltip_text = "Play exactly one week (N)"
	step.custom_minimum_size.y = 38
	speeds.add_child(step)
	h.add_child(speeds)

	h.add_child(UI.spacer())
	var cash_box := UI.vbox(0)
	cash_box.add_child(UI.caps("CASH", 11, P.BONE_DEEP))
	_cash = UI.num("", 28, P.BONE)
	cash_box.add_child(_cash)
	h.add_child(cash_box)
	var burn_box := UI.vbox(0)
	burn_box.add_child(UI.caps("NET PER WEEK", 11, P.BONE_DEEP))
	_burn = UI.num("", 22, P.BONE)
	burn_box.add_child(_burn)
	h.add_child(burn_box)
	var runway_box := UI.vbox(0)
	runway_box.add_child(UI.caps("RUNWAY", 11, P.BONE_DEEP))
	_runway = UI.num("", 22, P.BONE)
	runway_box.add_child(_runway)
	h.add_child(runway_box)
	var board := UI.game_button("BOARD DECK  B", main.open_board, "PrimaryButton")
	board.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	board.tooltip_text = "The signature screen: charts, cap table and the story so far"
	h.add_child(board)
	var menu := UI.game_button("MENU  ESC", main.open_pause, "ChipButton")
	menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(menu)
	return bar


func _build_kpis() -> Control:
	var row := UI.hbox(8)
	kpi_row = row
	var defs := [
		["MRR", "Monthly recurring revenue. Ten million a year (ARR) wins."],
		["CUSTOMERS", "Paying customers across Indie, Teams and Enterprise."],
		["COSTS / WEEK", "Salaries, rent, servers, agents, marketing."],
		["QUALITY", "What customers feel: bugs per feature and code health. Low quality drives churn."],
		["TECH DEBT", "Slows every engineer and raises bug and incident rates. Pay it down in the split."],
		["REPUTATION", "Brings customers and better candidates. Incidents and bad launches cost it."],
	]
	for d: Array in defs:
		var k := KpiTile.new()
		k.caption = d[0]
		k.hint = d[1]
		row.add_child(k)
		_kpis.append(k)
	return row


func _build_work_panel() -> Control:
	var card := UI.panel("Card")
	work_panel = card
	var h := UI.hbox(20)
	card.add_child(h)
	var split_box := UI.vbox(8)
	split_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(split_box)
	var title_row := UI.hbox(8)
	title_row.add_child(UI.caps("THIS WEEK THE ENGINEERS WORK ON", 12, P.INK))
	title_row.add_child(UI.spacer())
	title_row.add_child(UI.caps("PACE", 12, P.INK))
	split_box.add_child(title_row)
	_split = SplitBar.new()
	_split.changed.connect(func(values: PackedFloat64Array) -> void:
		sim.set_split(values)
		refresh())
	split_box.add_child(_split)
	var chips := UI.hbox(6)
	split_box.add_child(chips)
	for preset: Array in PRESETS:
		var b := UI.game_button(preset[0], _apply_preset.bind(PackedFloat64Array(preset[1])), "ChipButton")
		chips.add_child(b)
	chips.add_child(UI.spacer())
	var cgroup := ButtonGroup.new()
	var crunch_tips := ["Less output, burnout heals, a little less debt", "Standard weeks", "+20% output, burnout climbs fast, more debt"]
	for k in 3:
		var b := UI.game_button(str(T.CRUNCH_NAMES[k]).to_upper(), _on_crunch.bind(k), "ChipButton")
		b.toggle_mode = true
		b.button_group = cgroup
		b.tooltip_text = crunch_tips[k]
		chips.add_child(b)
		_crunch_buttons.append(b)

	var launch := UI.vbox(6)
	launch.custom_minimum_size.x = 250
	launch_box = launch
	h.add_child(launch)
	launch.add_child(UI.caps("NEXT RELEASE", 12, P.INK))
	_launch_label = UI.num("", 22)
	launch.add_child(_launch_label)
	_launch_meter = UI.meter(0.0, P.GREEN, 12)
	launch.add_child(_launch_meter)
	_launch_button = UI.game_button("LAUNCH  L", do_launch, "PrimaryButton")
	_launch_button.add_theme_font_override("font", Fonts.head())
	_launch_button.add_theme_font_size_override("font_size", 22)
	launch.add_child(_launch_button)
	_launch_note = UI.para("", 13, P.INK_SOFT)
	launch.add_child(_launch_note)
	return card


func _build_tabs() -> Control:
	var strip := UI.hbox(4)
	tab_strip = strip
	var group := ButtonGroup.new()
	for k in TAB_NAMES.size():
		var b := Button.new()
		b.theme_type_variation = "TabButton"
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.text = "%d %s" % [k + 1, TAB_NAMES[k]]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 40
		b.pressed.connect(open_tab.bind(k))
		strip.add_child(b)
		_tab_buttons.append(b)
	return strip


# --- Updating ---------------------------------------------------------------------------------------

## Brings every part of the screen up to date. `from_clock` is the weekly refresh of a running clock,
## which may leave the open tab for the next rebuild slot.
func refresh(from_clock: bool = false) -> void:
	if sim == null:
		return
	refresh_top()
	_refresh_kpis()
	_refresh_work()
	if from_clock and not main.paused and main.speed > 1 and Time.get_ticks_msec() - _tab_built_msec < TAB_REBUILD_MSEC:
		_tab_dirty = true
	else:
		_rebuild_tab()
	office.render()
	office.queue_redraw()
	_ticker.queue_redraw()


func refresh_top() -> void:
	_company.text = sim.company_name.to_upper()
	_product.text = "%s  /  %s  /  %s" % [sim.product_name.to_upper(), sim.version_label().to_upper(), str(sim.market()["name"]).to_upper()]
	_date.text = Fmt.date(sim.week)
	_year_meter.value = float(sim.week) / T.MAX_WEEKS
	_year_meter.queue_redraw()
	_cash.text = Fmt.money(sim.cash)
	var runway := sim.runway_weeks()
	_cash.add_theme_color_override("font_color", P.ORANGE if runway < 12.0 else P.BONE)
	var net := sim.weekly_revenue() - sim.weekly_costs()
	_burn.text = ("+" if net >= 0.0 else "") + Fmt.money(net)
	_burn.add_theme_color_override("font_color", P.GREEN_TINT if net >= 0.0 else P.ORANGE)
	_runway.text = "PROFITABLE" if runway >= 999.0 else "%d WEEKS" % int(runway)
	_runway.add_theme_color_override("font_color", P.ORANGE if runway < 12.0 else P.BONE)
	var active := 0 if main.paused else int(main.speed)
	for k in _speed_buttons.size():
		_speed_buttons[k].set_pressed_no_signal(k == active)


func _series(values: PackedFloat64Array, weeks: int = 26) -> PackedFloat64Array:
	var n := values.size()
	return values.slice(maxi(0, n - weeks), n)


func _delta(values: PackedFloat64Array, weeks: int = 4) -> float:
	var n := values.size()
	if n <= weeks:
		return 0.0
	return values[n - 1] - values[n - 1 - weeks]


func _refresh_kpis() -> void:
	var n := sim.hist_mrr.size()
	var customers := PackedFloat64Array()
	for i in n:
		customers.append(sim.hist_cust[i * 3] + sim.hist_cust[i * 3 + 1] + sim.hist_cust[i * 3 + 2])
	var quality_hist := PackedFloat64Array()
	for i in range(maxi(0, n - 26), n):
		var bugs := sim.hist_bugs[i]
		quality_hist.append(-bugs)
	var mrr_d := _delta(sim.hist_mrr)
	_kpis[0].set_values(Fmt.money(sim.mrr()), "%s in 4 wk" % _signed(mrr_d, true), mrr_d >= 0.0, _series(sim.hist_mrr), sim.launched and mrr_d < -100.0)
	var c_d := _delta(customers)
	_kpis[1].set_values(Fmt.count(sim.total_customers()), "%s%s in 4 wk" % ["+" if c_d >= 0.0 else "", Fmt.count(c_d)], c_d >= 0.0, _series(customers), sim.launched and c_d < -1.0)
	var costs := sim.weekly_costs()
	var cost_d := _delta(sim.hist_costs)
	_kpis[2].set_values(Fmt.money(costs), "%s in 4 wk" % _signed(cost_d, true), cost_d <= 0.0, _series(sim.hist_costs), sim.runway_weeks() < 12.0)
	var q := sim.quality()
	_kpis[3].set_values("%d / 100" % int(q), "%d open bugs" % int(sim.bugs), q >= 60.0, quality_hist, sim.launched and q < 45.0)
	var drag := 1.0 - sim.debt_velocity()
	_kpis[4].set_values("%d PTS" % int(sim.debt), "slows the team %d%%" % int(drag * 100.0), drag < 0.2, _series(sim.hist_debt), drag >= 0.3)
	var r_d := _delta(sim.hist_rep)
	_kpis[5].set_values("%d / 100" % int(sim.reputation), "%+.1f in 4 wk" % r_d, r_d >= 0.0, _series(sim.hist_rep), sim.reputation < 15.0)


func _signed(v: float, money: bool) -> String:
	var s := Fmt.money(v) if money else str(int(v))
	return ("+" + s) if v >= 0.0 else s


func _refresh_work() -> void:
	_split.set_values(sim.split)
	for k in 3:
		_crunch_buttons[k].set_pressed_no_signal(k == sim.crunch)
	var need := sim.launch_threshold()
	_launch_label.text = "%.1f / %d FEATURES" % [sim.pending, int(need)]
	_launch_meter.value = clampf(sim.pending / need, 0.0, 1.0)
	_launch_meter.queue_redraw()
	var why := sim.can_launch()
	_launch_button.disabled = not why.is_empty()
	_launch_button.tooltip_text = why if not why.is_empty() else "Ship %.1f features to customers" % sim.pending
	var made: float = sim.last.get("features_made", 0.0)
	if not sim.launched:
		_launch_note.text = "Nobody can buy %s until it launches. %.1f features per week right now." % [sim.product_name, made]
	elif why.is_empty():
		_launch_note.text = "Ready. Launching brings hype and new customers, plus the bugs that come with it."
	else:
		_launch_note.text = "%s. Building %.1f features per week." % [why, made]


func open_tab(k: int) -> void:
	tab_index = clampi(k, 0, TAB_NAMES.size() - 1)
	for i in _tab_buttons.size():
		_tab_buttons[i].set_pressed_no_signal(i == tab_index)
	_tab_scroll.scroll_vertical = 0
	_rebuild_tab()


## Brings the open tab up to date. The team and news tabs are updated in place once built (their
## rows are kept and changed); the others, and every tab when `full`, are built again from scratch.
func _rebuild_tab(full: bool = false) -> void:
	_tab_dirty = false
	_tab_built_msec = Time.get_ticks_msec()
	if not full and panels.update_in_place(_tab_body, tab_index):
		return
	var keep := _tab_scroll.scroll_vertical
	panels.forget_live()
	UI.clear(_tab_body)
	match tab_index:
		0:
			panels.company(_tab_body)
		1:
			panels.product(_tab_body)
		2:
			panels.team(_tab_body)
		3:
			panels.market(_tab_body)
		4:
			panels.money(_tab_body)
		5:
			panels.ops(_tab_body)
		6:
			panels.news(_tab_body)
	_restore_scroll.call_deferred(keep)


func _restore_scroll(value: int) -> void:
	_tab_scroll.scroll_vertical = value


# --- Actions -------------------------------------------------------------------------------------------

## Runs a sim action; a non-empty return value is a reason it could not happen.
func act(action: Callable, sound: String = "click") -> void:
	var why: Variant = action.call()
	if why is String and not (why as String).is_empty():
		toast(why)
		main.audio.play("tick")
	else:
		main.audio.play(sound)
	refresh()


func do_launch() -> void:
	var why := sim.launch()
	if not why.is_empty():
		toast(why)
		return
	main.audio.play("launch")
	office.popup("SHIPPED %s" % sim.version_label().to_upper(), P.ORANGE, "launch")
	refresh()
	_tutorial.on_event("launched")


func _apply_preset(values: PackedFloat64Array) -> void:
	sim.set_split(values)
	main.audio.play("click")
	refresh()


func _on_crunch(level: int) -> void:
	sim.set_crunch(level)
	main.audio.play("click")
	refresh()


func _on_speed(k: int) -> void:
	main.audio.play("click")
	if k == 0:
		main.paused = true
		refresh_top()
	else:
		main.set_speed(k)


func toast(text: String) -> void:
	_toast_label.text = text
	_toast.visible = true
	_toast.reset_size()
	_toast.position = Vector2(size.x - _toast.size.x - 24, size.y - _toast.size.y - 56)
	_toast_time = 3.0


func _process(delta: float) -> void:
	if _tab_dirty and (main.paused or main.speed <= 1 or Time.get_ticks_msec() - _tab_built_msec >= TAB_REBUILD_MSEC):
		_rebuild_tab()
	if _toast_time > 0.0:
		_toast_time -= delta
		if _toast_time <= 0.0:
			_toast.visible = false


# --- Cards, tutorial -------------------------------------------------------------------------------------

func show_card() -> void:
	if not sim.has_pending_card():
		return
	if _card == null:
		_card = CardOverlay.new()
		_card.sim = sim
		_card.chosen.connect(choose_card)
		add_child(_card)
		move_child(_card, _tutorial.get_index())
	_card.show_card()
	main.audio.play("typewriter")
	_tutorial.on_event("card")


func card_open() -> bool:
	return _card != null and is_instance_valid(_card) and sim.has_pending_card()


func choose_card(k: int) -> void:
	if not sim.has_pending_card():
		return
	var choices: Array = EventDeck.get_def(str(sim.pending_card["id"]))["choices"]
	if k < 0 or k >= choices.size():
		return
	var cash_before := sim.cash
	sim.resolve_card(k)
	main.audio.play("cash" if sim.cash > cash_before + 50000.0 else "paper")
	if sim.outcome != CompanySim.Outcome.NONE:
		_close_card()
		main.show_end()
		return
	if sim.has_pending_card():
		_card.show_card()
	else:
		_close_card()
	refresh()


func _close_card() -> void:
	if _card != null:
		_card.queue_free()
		_card = null


func tutorial_open() -> bool:
	return _tutorial != null and _tutorial.is_open()


func tutorial_next() -> void:
	_tutorial.next()


## True while something on this screen must be answered before time moves.
func blocking() -> bool:
	return card_open() or tutorial_open()


func after_week() -> void:
	_tutorial.on_week()
