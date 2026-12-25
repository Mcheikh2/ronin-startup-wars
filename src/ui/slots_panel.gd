## Save and load slots (three manual slots plus the autosave when loading).
extends Control

const P := preload("res://src/ui/palette.gd")
const UI := preload("res://src/ui/ui.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const SaveCodec := preload("res://src/sim/save_codec.gd")

var main  # the game controller
var saving := false
var note := ""  # shown under the slots when the panel opens (why a load just failed)
var _box: VBoxContainer
var _first: Button
var _note: Label


func _ready() -> void:
	_box = UI.sheet(self, 760, "SAVE GAME" if saving else "LOAD GAME", "VERSIONED JSON IN USER://SAVES")
	_build()


func _build() -> void:
	UI.clear(_box)
	_first = null
	var slots: Array = ["slot_1", "slot_2", "slot_3"]
	if not saving:
		slots.append("autosave")
	for slot: String in slots:
		_box.add_child(_slot_row(slot))
	_note = UI.para(note, 15, P.ORANGE_DARK)
	_box.add_child(_note)
	var back := UI.button("BACK  ESC", main.close_overlay, "InkButton")
	back.size_flags_horizontal = Control.SIZE_SHRINK_END
	_box.add_child(back)
	if _first == null:
		_first = back
	_first.grab_focus.call_deferred()


func _slot_row(slot: String) -> Control:
	var path := SaveCodec.slot_path(slot)
	var info := SaveCodec.describe(path)
	var card := UI.panel("SoftPanel")
	var h := UI.hbox(16)
	card.add_child(h)
	var title := UI.label(slot.replace("_", " ").to_upper(), Fonts.head(), 22, P.INK)
	title.custom_minimum_size.x = 130
	h.add_child(title)
	var v := UI.vbox(2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if info.is_empty():
		v.add_child(UI.caps("EMPTY", 12, P.INK_FAINT))
	elif info.has("broken"):
		v.add_child(UI.caps("UNREADABLE FILE", 12, P.ORANGE_DARK))
	else:
		v.add_child(UI.label(str(info["company"]), Fonts.body_medium(), 18, P.INK))
		v.add_child(UI.caps("%s  /  CASH %s  /  SAVED %s" % [Fmt.date(int(info["week"])), Fmt.money(float(info["cash"])), str(info["saved_at"]).replace("T", " ")], 10, P.INK_SOFT))
	h.add_child(v)
	var b: Button
	if saving:
		b = UI.button("SAVE HERE", _save_slot.bind(slot), "GreenButton")
	else:
		b = UI.button("LOAD", _load_slot.bind(slot), "GreenButton")
		b.disabled = info.is_empty() or info.has("broken")
	b.custom_minimum_size.x = 140
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(b)
	if _first == null and not b.disabled:
		_first = b
	return card


func _save_slot(slot: String) -> void:
	var why: String = main.save_to(slot)
	if why.is_empty():
		main.audio.play("cash")
		_build()
	else:
		_note.text = why


func _load_slot(slot: String) -> void:
	var why: String = main.load_from(slot)
	if not why.is_empty():
		_note.text = why


func focus_first() -> void:
	if _first != null:
		_first.grab_focus()
