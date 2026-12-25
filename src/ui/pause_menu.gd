## Esc during a game: the clock stops. Resume, save, load, settings, controls, quit.
extends Control

const P := preload("res://src/ui/palette.gd")
const UI := preload("res://src/ui/ui.gd")
const Fmt := preload("res://src/sim/fmt.gd")

var main  # the game controller
var _first: Button


func _ready() -> void:
	var sim = main.sim
	var subtitle := ""
	if sim != null:
		subtitle = "%s  /  %s" % [sim.company_name.to_upper(), Fmt.date(sim.week)]
	var box := UI.sheet(self, 600, "PAUSED", subtitle)
	_item(box, "RESUME", "Esc", main.close_overlay)
	_item(box, "SAVE GAME", "F5 saves to slot 1", func() -> void: main.open_slots(true))
	_item(box, "LOAD GAME", "F9 loads slot 1", func() -> void: main.open_slots(false))
	_item(box, "SETTINGS", "", main.open_settings)
	_item(box, "CONTROLS", "F1", main.open_help)
	_item(box, "QUIT TO MENU", "Autosaves first", main.show_menu)
	_item(box, "QUIT TO DESKTOP", "Autosaves first", main.quit_game)
	_first.grab_focus.call_deferred()


func _item(box: Control, text: String, sub: String, callback: Callable) -> void:
	var b := Button.new()
	b.theme_type_variation = "MenuItem"
	b.text = text
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size", 30)
	b.custom_minimum_size.y = 58
	b.pressed.connect(func() -> void:
		main.audio.play("click")
		callback.call())
	box.add_child(b)
	if not sub.is_empty():
		var l := UI.caps(sub.to_upper(), 11, P.INK_SOFT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		b.add_child(l)
		l.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT, Control.PRESET_MODE_MINSIZE, 16)
	if _first == null:
		_first = b


func focus_first() -> void:
	if _first != null:
		_first.grab_focus()
