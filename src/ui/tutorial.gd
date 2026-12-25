## Tutorial memos ("from future you"). Six short memos introduce the screen at the start; a few
## more appear once when something happens for the first time. Each memo points at the part of
## the screen it talks about and holds the clock until it is read.
extends Control

const T := preload("res://src/sim/tuning.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const UI := preload("res://src/ui/ui.gd")

var screen  # GameScreen
var enabled := true
var _queue: Array[String] = []
var _seen := {}
var _current := ""
var _memo: PanelContainer
var _target: Control
var _intro_total := 0
var _intro_index := 0

const INTRO := ["welcome", "split", "launch", "numbers", "tabs", "goal"]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func start() -> void:
	if not enabled or screen.sim.week > 0:
		return
	_intro_total = INTRO.size()
	for id: String in INTRO:
		_queue.append(id)
	_next_in_queue()


func is_open() -> bool:
	return _memo != null


func next() -> void:
	_close_memo()
	_next_in_queue()


func skip_all() -> void:
	_queue.clear()
	enabled = false
	_close_memo()


func on_event(kind: String) -> void:
	if not enabled:
		return
	if kind == "launched" and screen.sim.launches == 1:
		_offer("launched")


func on_week() -> void:
	if not enabled:
		return
	var sim = screen.sim
	if sim.launched and sim.runway_weeks() < 16.0 and sim.week > 8:
		_offer("runway")
	if sim.incidents_total > 0:
		_offer("incident")
	if sim.headcount() >= sim.desks() and sim.week > 12:
		_offer("desks")
	if not sim.launched and sim.pending >= T.MVP_FEATURES:
		_offer("ready")


func _offer(id: String) -> void:
	if _seen.has(id) or _queue.has(id) or _current == id:
		return
	_queue.append(id)
	if _memo == null:
		_next_in_queue()


func _next_in_queue() -> void:
	if _queue.is_empty():
		_current = ""
		queue_redraw()
		return
	var id: String = _queue.pop_front()
	_seen[id] = true
	_current = id
	if INTRO.has(id):
		_intro_index = INTRO.find(id) + 1
	_show(id)


func _content(id: String) -> Array:
	var sim = screen.sim
	match id:
		"welcome":
			return [screen.speed_box, "WELCOME TO WEEK ONE", "You are the founder: one engineer, one laptop and %s in the bank. Time moves in weeks. Space starts and pauses the clock, N plays a single week, + and - change the speed." % Fmt.money(sim.cash)]
		"split":
			return [screen.work_panel, "WHAT THE ENGINEERS DO", "Every week the engineers split their time. Features grow the product. Bugs, debt and operations keep it standing. Drag the dividers or pick a preset. Crunch is faster, until it is not."]
		"launch":
			return [screen.launch_box, "NOBODY PAYS FOR A PLAN", "Built features wait here until you launch (L). The first launch needs %d. Customers only see what has shipped." % int(T.MVP_FEATURES)]
		"numbers":
			return [screen.kpi_row, "THE SIX NUMBERS", "Revenue, customers, costs, quality, debt and reputation, each with its last half-year underneath. A tile turns orange when it needs you."]
		"tabs":
			return [screen.tab_strip, "EVERYTHING ELSE", "Keys 1 to 7. Hire in TEAM, set prices and campaigns in MARKET, raise money or sell in MONEY, run servers and AI agents in OPS. The office moves in COMPANY."]
		"goal":
			return [screen.top_bar, "HOW THIS ENDS", "Win with %s in annual recurring revenue, or sell when your own stake is worth %s, before the end of year five. Lose when the cash runs out. B opens the board deck at any time." % [Fmt.money(T.ARR_TARGET), Fmt.money(T.EXIT_STAKE_TARGET)]]
		"ready":
			return [screen.launch_box, "IT IS READY", "The %d features of a first version are built. Launch (L) and the first customers can find you. Waiting longer makes a bigger launch, but no money comes in meanwhile." % int(T.MVP_FEATURES)]
		"launched":
			return [screen.tab_strip, "FIRST CUSTOMERS", "You are live. Watch churn in MARKET (4) and bugs in PRODUCT (2). The first hire is in TEAM (3); the kitchen table has one free seat."]
		"runway":
			return [screen.top_bar, "RUNWAY IS SHORT", "Less than sixteen weeks of cash left at this burn. Raise in MONEY (5), cut costs, or ship something people pay for."]
		"incident":
			return [screen.kpi_row, "PRODUCTION IS ON FIRE", "Incidents cost customers and reputation. Operations time, firefighters and a Safe server plan lower the odds. Debt, bugs and Autopilot agents raise them."]
		"desks":
			return [screen.tab_strip, "OUT OF DESKS", "Every desk is taken. A bigger office is in COMPANY (1): it costs a fit-out and more rent, and the team likes it."]
	return [null, "", ""]


func _show(id: String) -> void:
	var c := _content(id)
	_target = c[0]
	_memo = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = P.PAPER
	sb.border_color = P.INK
	sb.set_border_width_all(3)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 0
	sb.content_margin_bottom = 18
	_memo.add_theme_stylebox_override("panel", sb)
	_memo.mouse_filter = Control.MOUSE_FILTER_STOP
	var v := UI.vbox(10)
	v.custom_minimum_size.x = 420
	_memo.add_child(v)
	var strip := PanelContainer.new()
	var ssb := StyleBoxFlat.new()
	ssb.bg_color = P.ORANGE
	ssb.content_margin_left = 22
	ssb.content_margin_right = 22
	ssb.content_margin_top = 6
	ssb.content_margin_bottom = 6
	ssb.expand_margin_left = 22
	ssb.expand_margin_right = 22
	strip.add_theme_stylebox_override("panel", ssb)
	var label := "MEMO %d / %d" % [_intro_index, _intro_total] if INTRO.has(id) else "MEMO"
	var sh := UI.hbox(8)
	sh.add_child(UI.caps(label, 12, P.INK))
	sh.add_child(UI.spacer())
	sh.add_child(UI.caps("FROM: FUTURE YOU", 12, P.INK))
	strip.add_child(sh)
	v.add_child(strip)
	v.add_child(UI.head(str(c[1]), 28))
	var body := UI.para(str(c[2]), 17, P.INK, Fonts.body())
	v.add_child(body)
	var row := UI.hbox(8)
	var ok := UI.game_button("NEXT  ENTER" if not _queue.is_empty() else "GOT IT  ENTER", next, "PrimaryButton")
	row.add_child(ok)
	row.add_child(UI.spacer())
	var skip := UI.game_button("SKIP ALL MEMOS", skip_all, "FlatButton")
	row.add_child(skip)
	v.add_child(row)
	add_child(_memo)
	_place.call_deferred()
	queue_redraw()


func _place() -> void:
	if _memo == null:
		return
	_memo.reset_size()
	var msize := _memo.size
	var pos := Vector2((size.x - msize.x) * 0.5, (size.y - msize.y) * 0.5)
	if _target != null and is_instance_valid(_target):
		var r := _target_rect()
		if r.get_center().x < size.x * 0.5:
			pos.x = minf(r.end.x + 30.0, size.x - msize.x - 24.0)
		else:
			pos.x = maxf(24.0, r.position.x - msize.x - 30.0)
		pos.y = clampf(r.get_center().y - msize.y * 0.5, 80.0, size.y - msize.y - 60.0)
		if r.size.x > size.x * 0.6:
			pos.x = (size.x - msize.x) * 0.5
			pos.y = clampf(r.end.y + 30.0, 80.0, size.y - msize.y - 60.0)
	_memo.position = pos
	queue_redraw()


func _target_rect() -> Rect2:
	var gr := _target.get_global_rect()
	return Rect2(gr.position - get_global_rect().position, gr.size)


func _close_memo() -> void:
	if _memo != null:
		_memo.queue_free()
		_memo = null
	_target = null
	queue_redraw()


func _draw() -> void:
	if _memo == null:
		return
	if _target == null or not is_instance_valid(_target):
		draw_rect(Rect2(Vector2.ZERO, size), P.DIM)
		return
	var r := _target_rect().grow(8.0)
	# Dim everything except the target, then frame it in orange.
	draw_rect(Rect2(0, 0, size.x, r.position.y), P.DIM)
	draw_rect(Rect2(0, r.end.y, size.x, size.y - r.end.y), P.DIM)
	draw_rect(Rect2(0, r.position.y, r.position.x, r.size.y), P.DIM)
	draw_rect(Rect2(r.end.x, r.position.y, size.x - r.end.x, r.size.y), P.DIM)
	draw_rect(r, P.ORANGE, false, 5.0)
