## The engineering time split: one bar, four blocks (features, bugs, debt, operations) and three
## draggable dividers. Emits `changed` with the new shares; the sim normalises them.
extends Control

signal changed(values: PackedFloat64Array)

const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")

const NAMES := ["FEATURES", "BUGS", "DEBT", "OPS"]
const COLORS := [P.GREEN, P.ORANGE, P.INK, P.BONE_DEEP]
const TEXT := [P.BONE, P.INK, P.BONE, P.INK]
const MIN_SHARE := 0.0

var values := PackedFloat64Array([0.8, 0.1, 0.05, 0.05])
var _drag := -1
var _hover := -1


func _ready() -> void:
	custom_minimum_size = Vector2(300, 58)
	mouse_filter = Control.MOUSE_FILTER_STOP
	tooltip_text = "Drag the dividers to split engineering time.\nFeatures grow the product; bugs, debt and operations keep it standing."


func set_values(v: PackedFloat64Array) -> void:
	if _drag >= 0:
		return
	values = v.duplicate()
	queue_redraw()


func _edges() -> PackedFloat64Array:
	var e := PackedFloat64Array()
	var acc := 0.0
	for k in 3:
		acc += values[k]
		e.append(acc * size.x)
	return e


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				_drag = _nearest_edge(mb.position.x)
			else:
				if _drag >= 0:
					_drag = -1
					changed.emit(values)
			accept_event()
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _drag >= 0:
			_move_edge(_drag, clampf(mm.position.x / maxf(size.x, 1.0), 0.0, 1.0))
			queue_redraw()
			accept_event()
		else:
			var h := _nearest_edge(mm.position.x)
			if h != _hover:
				_hover = h
				queue_redraw()
			mouse_default_cursor_shape = Control.CURSOR_HSIZE if _hover >= 0 else Control.CURSOR_ARROW


func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT and _drag < 0:
		_hover = -1
		queue_redraw()


func _nearest_edge(x: float) -> int:
	var e := _edges()
	var best := -1
	var best_d := 18.0
	for k in 3:
		var d := absf(e[k] - x)
		if d < best_d:
			best_d = d
			best = k
	return best


func _move_edge(k: int, at: float) -> void:
	# Edge k sits between block k and block k+1; keep the order of edges.
	var cum := PackedFloat64Array([0.0, 0.0, 0.0])
	var acc := 0.0
	for i in 3:
		acc += values[i]
		cum[i] = acc
	var lo := cum[k - 1] if k > 0 else 0.0
	var hi := cum[k + 1] if k < 2 else 1.0
	cum[k] = clampf(at, lo, hi)
	values[0] = cum[0]
	values[1] = cum[1] - cum[0]
	values[2] = cum[2] - cum[1]
	values[3] = 1.0 - cum[2]


func _draw() -> void:
	var x := 0.0
	var f := Fonts.caps()
	for k in 4:
		var w := values[k] * size.x
		if w > 0.5:
			draw_rect(Rect2(x, 0, w, size.y), COLORS[k])
			var label := "%s %d%%" % [NAMES[k], int(round(values[k] * 100.0))]
			var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			if lw + 12.0 < w:
				draw_string(f, Vector2(x + 8, size.y * 0.5 + 5), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TEXT[k])
			elif w > 28.0:
				draw_string(f, Vector2(x + 4, size.y * 0.5 + 5), "%d" % int(round(values[k] * 100.0)), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, TEXT[k])
		x += w
	draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), P.INK, false, 2.0)
	var e := _edges()
	for k in 3:
		var active := k == _drag or k == _hover
		var hx := e[k]
		draw_rect(Rect2(hx - 2, -4, 4, size.y + 8), P.INK)
		if active:
			draw_rect(Rect2(hx - 6, -6, 12, 12), P.ORANGE)
			draw_rect(Rect2(hx - 6, size.y - 6, 12, 12), P.ORANGE)
