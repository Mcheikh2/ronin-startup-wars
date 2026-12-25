## One key figure with its last half-year as a sparkline. Turns orange when it needs attention.
extends Control

const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")

var caption := ""
var value_text := ""
var delta_text := ""
var delta_good := true
var history := PackedFloat64Array()
var alert := false
var hint := ""


func _ready() -> void:
	custom_minimum_size = Vector2(120, 112)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP


func set_values(new_value: String, new_delta: String, good: bool, new_history: PackedFloat64Array, is_alert: bool) -> void:
	value_text = new_value
	delta_text = new_delta
	delta_good = good
	history = new_history
	alert = is_alert
	tooltip_text = hint
	queue_redraw()


func _draw() -> void:
	var bg := P.ORANGE if alert else P.PAPER
	draw_rect(Rect2(Vector2.ZERO, size), bg)
	draw_rect(Rect2(Vector2(1, 1), size - Vector2(2, 2)), P.INK, false, 2.0)
	draw_string(Fonts.caps(), Vector2(12, 22), caption.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 11, P.INK)
	var value_size := 26 if value_text.length() <= 7 else 21
	draw_string(Fonts.num(), Vector2(12, 54), value_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, value_size, P.INK)
	if not delta_text.is_empty():
		var c := P.GREEN if delta_good else (P.INK if alert else P.ORANGE_DARK)
		draw_string(Fonts.body_medium(), Vector2(12, 74), delta_text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 13, c)
	# Sparkline along the bottom
	var n := history.size()
	if n >= 2:
		var area := Rect2(12, size.y - 30, size.x - 24, 20)
		var lo := history[0]
		var hi := history[0]
		for v in history:
			lo = minf(lo, v)
			hi = maxf(hi, v)
		if hi - lo < 1e-9:
			hi = lo + 1.0
		var pts := PackedVector2Array()
		for i in n:
			pts.append(Vector2(area.position.x + area.size.x * float(i) / float(n - 1), area.end.y - (history[i] - lo) / (hi - lo) * area.size.y))
		draw_polyline(pts, P.INK, 2.0)
		draw_rect(Rect2(pts[n - 1] - Vector2(3, 3), Vector2(6, 6)), P.INK if alert else P.ORANGE)
