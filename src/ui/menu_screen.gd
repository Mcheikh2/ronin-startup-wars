## The main menu: a Swiss poster on the left, a numbered menu on the right.
extends Control

const T := preload("res://src/sim/tuning.gd")
const SaveCodec := preload("res://src/sim/save_codec.gd")
const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const UI := preload("res://src/ui/ui.gd")
const PX := preload("res://src/ui/pixel_art.gd")
const Fmt := preload("res://src/sim/fmt.gd")

var main  # the game controller (src/game/main.gd), untyped to avoid a preload cycle
var _first: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var poster := Poster.new()
	poster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(poster)

	# Left: the poster type
	var left := UI.vbox(0)
	left.set_anchor_and_offset(SIDE_LEFT, 0.0, 64)
	left.set_anchor_and_offset(SIDE_TOP, 0.0, 56)
	left.set_anchor_and_offset(SIDE_RIGHT, 0.56, -40)
	left.set_anchor_and_offset(SIDE_BOTTOM, 1.0, -40)
	add_child(left)
	left.add_child(UI.caps("RONIN LABS  /  A SOFTWARE COMPANY MANAGEMENT SIM", 13, P.BONE_DEEP))
	left.add_child(UI.gap(22))
	left.add_child(UI.display("RONIN:", 60, P.ORANGE))
	var title := UI.display("STARTUP", 196, P.BONE)
	title.add_theme_constant_override("line_spacing", -40)
	left.add_child(title)
	var wars := UI.display("WARS", 196, P.ORANGE)
	left.add_child(wars)
	left.add_child(UI.gap(12))
	var tagline := UI.para("Start as one developer at a kitchen table. Hire people with opinions, ship features, pay down debt, survive the Friday deploy, and reach $10M ARR before year five.", 20, P.BONE, Fonts.body_medium())
	tagline.custom_minimum_size.x = 520
	tagline.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left.add_child(tagline)

	var hero := Hero.new()
	hero.set_anchor_and_offset(SIDE_LEFT, 0.56, -430)
	hero.set_anchor_and_offset(SIDE_RIGHT, 0.56, -46)
	hero.set_anchor_and_offset(SIDE_TOP, 1.0, -300)
	hero.set_anchor_and_offset(SIDE_BOTTOM, 1.0, -60)
	add_child(hero)

	# Right: the menu
	var right := UI.vbox(0)
	right.set_anchor_and_offset(SIDE_LEFT, 0.56, 70)
	right.set_anchor_and_offset(SIDE_RIGHT, 1.0, -70)
	right.set_anchor_and_offset(SIDE_TOP, 0.0, 290)
	right.set_anchor_and_offset(SIDE_BOTTOM, 1.0, -40)
	add_child(right)
	right.add_child(UI.caps("MENU", 13, P.INK_SOFT))
	right.add_child(UI.gap(6))
	right.add_child(UI.block(P.INK, 0, 4))
	var n := 1
	if main.has_autosave():
		var info := SaveCodec.describe(SaveCodec.slot_path("autosave"))
		var sub := "%s, %s" % [str(info.get("company", "?")), Fmt.date(int(info.get("week", 0)))] if not info.is_empty() else ""
		_item(right, n, "CONTINUE", sub, _on_continue)
		n += 1
	_item(right, n, "NEW COMPANY", "Pick a market, a founder and a seed", main.show_setup)
	n += 1
	_item(right, n, "LOAD", "Three slots and the autosave", func() -> void: main.open_slots(false))
	n += 1
	_item(right, n, "SETTINGS", "Sound, window, interface size", main.open_settings)
	n += 1
	_item(right, n, "QUIT", "", main.quit_game)
	right.add_child(UI.spacer(false))
	var rec = main.records
	var record_line := "NO COMPANIES FOUNDED YET"
	if int(rec.games) > 0:
		var founded := "1 COMPANY FOUNDED" if int(rec.games) == 1 else "%d COMPANIES FOUNDED" % int(rec.games)
		record_line = "%s  /  %d WON  /  BEST ARR %s" % [founded, int(rec.wins), Fmt.money(float(rec.best_arr))]
	right.add_child(UI.caps(record_line, 13, P.INK))
	right.add_child(UI.gap(6))
	right.add_child(UI.caps("V%s  /  GODOT 4.5.1  /  TYPE: ARCHIVO, SPACE GROTESK (OFL)  /  CODE MIT, ART CC BY 4.0" % T.GAME_VERSION, 11, P.INK_FAINT))
	if _first != null:
		_first.grab_focus.call_deferred()


func _item(parent: Control, n: int, text: String, sub: String, callback: Callable) -> void:
	var b := Button.new()
	b.theme_type_variation = "MenuItem"
	b.text = "%02d   %s" % [n, text]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y = 76
	b.pressed.connect(func() -> void:
		main.audio.play("click")
		callback.call())
	parent.add_child(b)
	if not sub.is_empty():
		var l := UI.caps(sub.to_upper(), 12, P.INK_SOFT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 18)
	if _first == null:
		_first = b


func focus_first() -> void:
	if _first != null:
		_first.grab_focus()


func _on_continue() -> void:
	main.load_from("autosave")


## Flat poster shapes behind the type: the ink field, the orange sun, the green floor.
class Poster extends Control:
	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var split := size.x * 0.56
		draw_rect(Rect2(0, 0, size.x, size.y), P.BONE)
		draw_rect(Rect2(0, 0, split, size.y), P.INK)
		draw_circle(Vector2(split, 168), 118, P.ORANGE)
		draw_rect(Rect2(split - 118, 168, 118, 118), P.INK)
		draw_rect(Rect2(0, size.y - 60, split, 60), P.GREEN)
		draw_rect(Rect2(split, 0, 10, size.y), P.ORANGE)
		for i in 6:
			draw_rect(Rect2(size.x - 64 - i * 18, 64, 10, 120 - i * 18), P.INK)


## The founder at the kitchen table, typing, with a robot helper. Pixel art, nearest filtering.
class Hero extends Control:
	var _frame := 0
	var _accum := 0.0
	var _tex: ImageTexture

	func _ready() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_render()

	func _process(delta: float) -> void:
		_accum += delta
		if _accum > 0.22:
			_accum = 0.0
			_frame += 1
			_render()

	func _render() -> void:
		var img := Image.create(64, 40, false, Image.FORMAT_RGBA8)
		img.fill(Color(0, 0, 0, 0))
		PX.blit(img, PX.plant(true), 2, 20)
		PX.blit(img, PX.chair(), 25, 18)
		var typing := 1 + _frame % 2 if _frame % 5 != 0 else 0
		PX.blit(img, PX.person(4127, 0, T.Trait.NIGHT_OWL, true, typing, false), 24, 12)
		PX.rect(img, 10, 26, 44, 3, PX.WOOD)
		PX.rect(img, 10, 29, 44, 1, PX.WOOD_D)
		PX.rect(img, 13, 29, 3, 11, PX.WOOD_D)
		PX.rect(img, 48, 29, 3, 11, PX.WOOD_D)
		PX.blit(img, PX.laptop(), 18, 21)
		PX.rect(img, 40, 23, 3, 3, PX.PAPER)
		PX.px(img, 43, 24, PX.PAPER)
		PX.blit(img, PX.robot(1, _frame % 3 == 0), 46, 13 + int(_frame / 2.0) % 2)
		if _tex == null:
			_tex = ImageTexture.create_from_image(img)
		else:
			_tex.update(img)
		queue_redraw()

	func _draw() -> void:
		if _tex == null:
			return
		var s := floorf(minf(size.x / 64.0, size.y / 40.0))
		var w := Vector2(64, 40) * s
		draw_texture_rect(_tex, Rect2(size - w, w), false)
