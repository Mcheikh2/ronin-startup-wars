## Controls and a one-screen summary of how the company works.
extends Control

const T := preload("res://src/sim/tuning.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const P := preload("res://src/ui/palette.gd")
const UI := preload("res://src/ui/ui.gd")
const Fonts := preload("res://src/ui/fonts.gd")

var main  # the game controller

const KEYS := [
	["SPACE", "Start or pause the clock"],
	["N  or  .", "Play exactly one week"],
	["+  /  -", "Faster / slower"],
	["1 - 7", "Tabs: company, product, team, market, money, ops, news"],
	["1  2  3", "Choose on an event card"],
	["L", "Launch the ready features"],
	["B", "Board deck"],
	["F5  /  F9", "Quick save / quick load (slot 1)"],
	["ESC", "Pause menu; closes any open panel"],
	["F1  or  H", "This sheet"],
]


func _ready() -> void:
	var box := UI.sheet(self, 980, "CONTROLS", "MOUSE WORKS EVERYWHERE TOO")
	var cols := UI.hbox(30)
	box.add_child(cols)
	var keys := UI.vbox(6)
	keys.custom_minimum_size.x = 430
	cols.add_child(keys)
	for k: Array in KEYS:
		var h := UI.hbox(12)
		var key := UI.tag(str(k[0]), P.INK, P.BONE, 13)
		key.custom_minimum_size.x = 110
		h.add_child(key)
		h.add_child(UI.label(str(k[1]), Fonts.body_medium(), 16, P.INK))
		keys.add_child(h)
	var how := UI.vbox(8)
	how.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(how)
	how.add_child(UI.head("HOW IT WORKS", 22))
	for line in [
		"Engineers make features, fix bugs, pay down debt or run operations, as you split their week.",
		"Features only reach customers when you launch. Each segment wants a different number of them.",
		"Debt slows everyone and breeds bugs and incidents. Bugs and incidents drive churn.",
		"Customers bring revenue every month; salaries, rent, servers, agents and marketing cost every week.",
		"Rivals run their own companies in the same market and take customers that you do not.",
		"Win: %s ARR, or sell when your stake is worth %s, before the end of year five." % [Fmt.money(T.ARR_TARGET), Fmt.money(T.EXIT_STAKE_TARGET)],
	]:
		how.add_child(UI.para("- " + str(line), 15, P.INK))
	var back := UI.button("CLOSE  ESC", main.close_overlay, "InkButton")
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_child(back)
	back.grab_focus.call_deferred()
