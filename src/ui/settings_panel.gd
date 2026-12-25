## Settings: volumes, window mode, resolution, interface size, memos and autosave.
## Every change applies at once and is written to user://settings.cfg.
extends Control

const P := preload("res://src/ui/palette.gd")
const UI := preload("res://src/ui/ui.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const Settings := preload("res://src/game/settings.gd")

var main  # the game controller
var _first: Control
var master_slider: HSlider
var window_option: OptionButton
var resolution_option: OptionButton
var scale_option: OptionButton


func _ready() -> void:
	var s = main.settings
	var box := UI.sheet(self, 760, "SETTINGS", "SAVED TO USER://SETTINGS.CFG")
	box.add_child(UI.head("SOUND", 22))
	box.add_child(UI.block(P.INK, 0, 2))
	master_slider = _slider(box, "MASTER", s.master, func(v: float) -> void: s.master = v)
	_first = master_slider
	_slider(box, "MUSIC", s.music, func(v: float) -> void: s.music = v)
	_slider(box, "EFFECTS", s.sfx, func(v: float) -> void: s.sfx = v)
	box.add_child(UI.gap(6))
	box.add_child(UI.head("DISPLAY", 22))
	box.add_child(UI.block(P.INK, 0, 2))
	window_option = _option(box, "WINDOW", Settings.WINDOW_MODES, s.window_mode, func(i: int) -> void: s.window_mode = i)
	var res_labels := []
	var res_index := 1
	for k in Settings.RESOLUTIONS.size():
		var r: Vector2i = Settings.RESOLUTIONS[k]
		res_labels.append("%d x %d" % [r.x, r.y])
		if r == s.resolution:
			res_index = k
	resolution_option = _option(box, "WINDOW SIZE", res_labels, res_index, func(i: int) -> void: s.resolution = Settings.RESOLUTIONS[i])
	var scale_labels := []
	var scale_index := Settings.UI_SCALES.size() - 1
	for k in Settings.UI_SCALES.size():
		scale_labels.append("%d%%" % int(Settings.UI_SCALES[k] * 100.0))
		if absf(float(Settings.UI_SCALES[k]) - float(s.ui_scale)) < 0.01:
			scale_index = k
	scale_option = _option(box, "INTERFACE SIZE", scale_labels, scale_index, func(i: int) -> void: s.ui_scale = Settings.UI_SCALES[i])
	if main.capture_mode:
		box.add_child(UI.para("Capture run: display changes are shown but not applied, so the screenshots keep their size.", 13, P.INK_FAINT))
	box.add_child(UI.gap(6))
	box.add_child(UI.head("GAME", 22))
	box.add_child(UI.block(P.INK, 0, 2))
	_check(box, "Tutorial memos in new games", s.tutorial, func(on: bool) -> void: s.tutorial = on)
	_check(box, "Autosave every 13 weeks and when leaving a game", s.autosave, func(on: bool) -> void: s.autosave = on)
	box.add_child(UI.gap(6))
	var back := UI.button("BACK  ESC", main.close_overlay, "InkButton")
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_child(back)
	_first.grab_focus.call_deferred()


func _row(box: Control, caption: String) -> HBoxContainer:
	var h := UI.hbox(14)
	var c := UI.caps(caption, 12, P.INK)
	c.custom_minimum_size.x = 170
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(c)
	box.add_child(h)
	return h


func _slider(box: Control, caption: String, value: float, setter: Callable) -> HSlider:
	var h := _row(box, caption)
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 100.0
	sl.step = 5.0
	sl.value = value * 100.0
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	sl.custom_minimum_size.y = 28
	h.add_child(sl)
	var v := UI.label("%d%%" % int(value * 100.0), Fonts.num(), 17, P.INK)
	v.custom_minimum_size.x = 60
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(v)
	sl.value_changed.connect(func(x: float) -> void:
		setter.call(x / 100.0)
		v.text = "%d%%" % int(x)
		main.apply_settings())
	sl.drag_ended.connect(func(_changed: bool) -> void: main.audio.play("click"))
	return sl


func _option(box: Control, caption: String, labels: Array, selected: int, setter: Callable) -> OptionButton:
	var h := _row(box, caption)
	var o := OptionButton.new()
	for l in labels:
		o.add_item(str(l))
	o.select(selected)
	o.custom_minimum_size.x = 300
	o.item_selected.connect(func(i: int) -> void:
		setter.call(i)
		main.audio.play("click")
		main.apply_settings())
	h.add_child(o)
	return o


func _check(box: Control, text: String, value: bool, setter: Callable) -> void:
	var c := CheckBox.new()
	c.text = text
	c.button_pressed = value
	c.toggled.connect(func(on: bool) -> void:
		setter.call(on)
		main.audio.play("click")
		main.apply_settings())
	box.add_child(c)


func focus_first() -> void:
	if _first != null:
		_first.grab_focus()
