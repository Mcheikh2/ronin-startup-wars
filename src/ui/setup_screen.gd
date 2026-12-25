## New company: name, market, founder trait and seed. Same seed and choices, same story.
extends Control

const T := preload("res://src/sim/tuning.gd")
const Names := preload("res://src/sim/names.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const UI := preload("res://src/ui/ui.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const FounderScene := preload("res://src/ui/founder_scene.gd")

var main  # the game controller (src/game/main.gd), untyped to avoid a preload cycle
var market := 0
var founder_trait: int = T.Trait.COWBOY
var _name_edit: LineEdit
var _seed_edit: LineEdit
var _tutorial: CheckBox
var _market_buttons: Array[Button] = []
var _trait_buttons: Array[Button] = []
var _start: Button
var _scene: FounderScene
var _founder_name: Label
var _founder_line: Label
var _money_line: Label
var _rivals_line: Label
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	var root := UI.vbox(18)
	root.set_anchor_and_offset(SIDE_LEFT, 0.0, 56)
	root.set_anchor_and_offset(SIDE_TOP, 0.0, 36)
	root.set_anchor_and_offset(SIDE_RIGHT, 1.0, -56)
	root.set_anchor_and_offset(SIDE_BOTTOM, 1.0, -36)
	add_child(root)

	var header := UI.hbox(24)
	root.add_child(header)
	var title := UI.display("NEW COMPANY", 104, P.INK)
	header.add_child(title)
	var intro := UI.para("Four decisions before week one. The seed makes a run repeatable: the same seed with the same choices tells the same story, down to the last headline.", 17, P.INK_SOFT)
	intro.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(intro)
	root.add_child(UI.block(P.INK, 0, 4))

	var cols := UI.hbox(36)
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(cols)

	# Column A: name, seed, start
	var a := UI.vbox(10)
	a.custom_minimum_size.x = 400
	cols.add_child(a)
	a.add_child(_step("01", "COMPANY NAME"))
	var name_row := UI.hbox(8)
	a.add_child(name_row)
	_name_edit = LineEdit.new()
	_name_edit.text = Names.company(_rng)
	_name_edit.max_length = 28
	_name_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name_edit.text_changed.connect(func(_t: String) -> void: _update_preview())
	name_row.add_child(_name_edit)
	name_row.add_child(UI.button("SHUFFLE", func() -> void:
		_name_edit.text = Names.company(_rng)
		_update_preview()))
	a.add_child(UI.gap(14))
	a.add_child(_step("04", "SEED"))
	var seed_row := UI.hbox(8)
	a.add_child(seed_row)
	_seed_edit = LineEdit.new()
	_seed_edit.text = str(_rng.randi_range(1, 999999))
	_seed_edit.max_length = 9
	_seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seed_edit.text_changed.connect(_on_seed_changed)
	seed_row.add_child(_seed_edit)
	seed_row.add_child(UI.button("RANDOM", func() -> void:
		_seed_edit.text = str(_rng.randi_range(1, 999999))
		_update_preview()))
	a.add_child(UI.para("Numbers only, up to nine digits.", 14, P.INK_FAINT))
	a.add_child(UI.gap(10))
	_tutorial = CheckBox.new()
	_tutorial.text = "Show the memos (tutorial)"
	_tutorial.button_pressed = bool(main.settings.tutorial)
	a.add_child(_tutorial)
	a.add_child(UI.gap(8))
	a.add_child(_build_preview())
	a.add_child(UI.spacer(false))
	_start = UI.button("START THE COMPANY", _on_start, "PrimaryButton")
	_start.custom_minimum_size.y = 72
	_start.add_theme_font_override("font", Fonts.head())
	_start.add_theme_font_size_override("font_size", 30)
	a.add_child(_start)
	var back := UI.button("BACK TO MENU  (ESC)", func() -> void: main.show_menu())
	a.add_child(back)

	# Column B: markets
	var b := UI.vbox(10)
	b.custom_minimum_size.x = 500
	cols.add_child(b)
	b.add_child(_step("02", "MARKET"))
	var group := ButtonGroup.new()
	for m in T.MARKETS.size():
		var btn := _market_card(m)
		btn.button_group = group
		btn.button_pressed = m == market
		btn.pressed.connect(func() -> void:
			market = m
			_update_preview()
			main.audio.play("click"))
		b.add_child(btn)
		_market_buttons.append(btn)

	# Column C: founder traits
	var c := UI.vbox(10)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(c)
	c.add_child(_step("03", "YOU, THE FOUNDER"))
	var g := UI.grid(2, 8, 8)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.add_child(g)
	var tgroup := ButtonGroup.new()
	for trait_id in T.TRAIT_COUNT:
		var btn := _trait_chip(trait_id)
		btn.button_group = tgroup
		btn.button_pressed = trait_id == founder_trait
		btn.pressed.connect(func() -> void:
			founder_trait = trait_id
			_update_preview()
			main.audio.play("click"))
		g.add_child(btn)
		_trait_buttons.append(btn)
	c.add_child(UI.para("Your trait shapes how you work: speed, debt, burnout, and which odd events find you.", 14, P.INK_FAINT))
	_update_preview()
	_start.grab_focus.call_deferred()


## Day one, as the chosen seed will play it: the founder, the money and the rivals.
func _build_preview() -> Control:
	var card := UI.panel("Card")
	var v := UI.vbox(6)
	card.add_child(v)
	v.add_child(UI.caps("DAY ONE, AS THIS SEED PLAYS IT", 11, P.INK_SOFT))
	var h := UI.hbox(14)
	v.add_child(h)
	_scene = FounderScene.new()
	_scene.custom_minimum_size = Vector2(FounderScene.W * 3, FounderScene.H * 3)
	_scene.max_scale = 3
	_scene.align = 0.0
	h.add_child(_scene)
	var who := UI.vbox(4)
	who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	who.size_flags_vertical = Control.SIZE_SHRINK_END
	h.add_child(who)
	_founder_name = UI.label("", Fonts.head(), 22, P.INK)
	_founder_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_founder_name.custom_minimum_size.x = 60
	who.add_child(_founder_name)
	_founder_line = UI.caps("", 11, P.ORANGE_DARK)
	who.add_child(_founder_line)
	_money_line = UI.caps("", 11, P.INK_SOFT)
	who.add_child(_money_line)
	_rivals_line = UI.para("", 14, P.INK_SOFT)
	v.add_child(_rivals_line)
	return card


func _update_preview() -> void:
	if _scene == null:
		return
	# The same call the START button makes, on a throwaway company: the preview is exact.
	var day_one := CompanySim.new()
	day_one.new_game(_seed_value(), market, _name_edit.text, founder_trait)
	_scene.set_person(day_one.staff.looks[0], day_one.staff.traits[0])
	_founder_name.text = day_one.staff.names[0].to_upper()
	_founder_line.text = "%s FOUNDER" % str(T.TRAIT_NAMES[founder_trait]).to_upper()
	_money_line.text = "%s IN THE BANK" % Fmt.money(day_one.cash).to_upper()
	var rival_names := PackedStringArray()
	for k in day_one.rivals.count():
		rival_names.append(day_one.rivals.names[k])
	_rivals_line.text = "Up against %s." % _and_list(rival_names)


static func _and_list(items: PackedStringArray) -> String:
	if items.is_empty():
		return "nobody yet"
	if items.size() == 1:
		return items[0]
	return ", ".join(items.slice(0, items.size() - 1)) + " and " + items[items.size() - 1]


func _seed_value() -> int:
	return int(_seed_edit.text) if not _seed_edit.text.is_empty() else 1


func _step(number: String, text: String) -> HBoxContainer:
	var h := UI.hbox(10)
	var n := UI.tag(number, P.INK, P.BONE, 13)
	h.add_child(n)
	h.add_child(UI.label(text, Fonts.head(), 22, P.INK))
	return h


func _market_card(m: int) -> Button:
	var def: Dictionary = T.MARKETS[m]
	var btn := Button.new()
	btn.theme_type_variation = "ChipButton"
	btn.toggle_mode = true
	btn.custom_minimum_size = Vector2(0, 150)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE, 14)
	v.add_child(UI.label(str(def["name"]).to_upper(), Fonts.head(), 26, P.INK))
	v.add_child(UI.label("%s: %s" % [def["product"], def["pitch"]], Fonts.body_medium(), 16, P.INK))
	var climate: float = def["climate"]
	var climate_text := "NEUTRAL"
	if climate > 0.1:
		climate_text = "HOT"
	elif climate < -0.1:
		climate_text = "COOL"
	var tam: Array = def["tam"]
	var price: Array = def["price"]
	var total := 0.0
	for x: float in tam:
		total += x
	var row := UI.hbox(22)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(UI.gap(4))
	v.add_child(row)
	row.add_child(_mini("START CASH", Fmt.money(float(def["cash"]))))
	row.add_child(_mini("BUYERS", Fmt.count(total)))
	row.add_child(_mini("PRICES / MONTH", "%s  %s  %s" % [Fmt.money(price[0]), Fmt.money(price[1]), Fmt.money(price[2])]))
	row.add_child(_mini("INVESTORS", climate_text))
	return btn


func _mini(caption: String, value: String) -> VBoxContainer:
	var v := UI.vbox(0)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(UI.caps(caption, 10, P.INK_SOFT))
	v.add_child(UI.num(value, 17))
	return v


func _trait_chip(trait_id: int) -> Button:
	var btn := Button.new()
	btn.theme_type_variation = "ChipButton"
	btn.toggle_mode = true
	btn.custom_minimum_size = Vector2(0, 96)
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := UI.vbox(2)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(v)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE, 12)
	v.add_child(UI.label(str(T.TRAIT_NAMES[trait_id]).to_upper(), Fonts.head(), 20, P.INK))
	var blurb := UI.para(str(T.TRAIT_BLURBS[trait_id]), 14, P.INK)
	v.add_child(blurb)
	return btn


func _on_seed_changed(text: String) -> void:
	var digits := ""
	for ch in text:
		if ch >= "0" and ch <= "9":
			digits += ch
	if digits != text:
		var caret := _seed_edit.caret_column
		_seed_edit.text = digits
		_seed_edit.caret_column = mini(caret, digits.length())
	_update_preview()


## Used by the tour to fill the form exactly as a player would.
func set_choices(company: String, market_index: int, trait_id: int, seed_value: int, tutorial: bool) -> void:
	_name_edit.text = company
	_seed_edit.text = str(seed_value)
	_tutorial.button_pressed = tutorial
	_market_buttons[market_index].button_pressed = true
	market = market_index
	_trait_buttons[trait_id].button_pressed = true
	founder_trait = trait_id
	_update_preview()


func _on_start() -> void:
	var seed_value := _seed_value()
	main.audio.play("launch")
	main.settings.tutorial = _tutorial.button_pressed
	main.start_game(seed_value, market, _name_edit.text, founder_trait, _tutorial.button_pressed)


func focus_first() -> void:
	_start.grab_focus()
