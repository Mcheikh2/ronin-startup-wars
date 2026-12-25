## Line, area and stacked-area charts drawn with _draw from the simulation's packed history arrays.
extends Control

const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const T := preload("res://src/sim/tuning.gd")

var series: Array = []            # Array of PackedFloat64Array, same length
var colors: Array = []
var names: PackedStringArray = []
var stacked := false
var fill_first := false
var show_axis := true
var format := "money"             # money | count | pct | raw
var markers := PackedInt32Array() # sample indices to mark (launches)
var first_week := 0               # week of the first sample, for year labels
var line_width := 3.0
var target := -1.0                # optional dashed target line (e.g. the ARR goal)
var target_label := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func set_data(new_series: Array, new_colors: Array, new_names: PackedStringArray = PackedStringArray()) -> void:
	series = new_series
	colors = new_colors
	names = new_names
	queue_redraw()


func _fmt(v: float) -> String:
	match format:
		"count":
			return Fmt.count(v)
		"pct":
			return Fmt.pct(v)
		"raw":
			return str(int(round(v)))
	return Fmt.money(v)


func _draw() -> void:
	if series.is_empty():
		return
	var n: int = (series[0] as PackedFloat64Array).size()
	if n < 2:
		_draw_empty()
		return
	var left := 64.0 if show_axis else 2.0
	var bottom := 24.0 if show_axis else 2.0
	var top_pad := 8.0 if show_axis else 2.0
	var legend_h := 22.0 if names.size() > 0 and show_axis else 0.0
	var plot := Rect2(left, top_pad + legend_h, size.x - left - 4.0, size.y - bottom - top_pad - legend_h)
	if plot.size.x <= 4.0 or plot.size.y <= 4.0:
		return
	var lo := 0.0
	var hi := 0.0
	for k in series.size():
		var s: PackedFloat64Array = series[k]
		for i in n:
			var v := s[i]
			if stacked:
				v = 0.0
				for j in k + 1:
					v += (series[j] as PackedFloat64Array)[i]
			hi = maxf(hi, v)
			lo = minf(lo, v)
	if target > 0.0:
		hi = maxf(hi, target * 1.05)
	if hi - lo < 1e-9:
		hi = lo + 1.0
	hi *= 1.06
	var to_point := func(i: int, v: float) -> Vector2:
		return Vector2(plot.position.x + plot.size.x * float(i) / float(n - 1), plot.end.y - (v - lo) / (hi - lo) * plot.size.y)

	if show_axis:
		var f := Fonts.body_medium()
		for g in 4:
			var gv := lo + (hi - lo) * float(g) / 3.0
			var gy: float = (to_point.call(0, gv) as Vector2).y
			draw_line(Vector2(plot.position.x, gy), Vector2(plot.end.x, gy), P.BONE_DEEP if g > 0 else P.INK, 1.0 if g > 0 else 2.0)
			draw_string(f, Vector2(0, gy + 5), _fmt(gv), HORIZONTAL_ALIGNMENT_RIGHT, left - 8.0, 13, P.INK_SOFT)
		if lo < 0.0:
			var zy: float = (to_point.call(0, 0.0) as Vector2).y
			draw_line(Vector2(plot.position.x, zy), Vector2(plot.end.x, zy), P.ORANGE, 2.0)
		# Year ticks
		for i in n:
			var week := first_week + i
			# A year starts at each tick; week 260 is the end of the game, not the start of a sixth year.
			if week % T.WEEKS_PER_YEAR == 0 and week > 0 and week < T.MAX_WEEKS:
				var x: float = (to_point.call(i, lo) as Vector2).x
				draw_line(Vector2(x, plot.position.y), Vector2(x, plot.end.y), P.BONE_DEEP, 1.0)
				draw_string(Fonts.caps(), Vector2(x - 30, plot.end.y + 18), "Y%d" % int(week / 52.0 + 1.0), HORIZONTAL_ALIGNMENT_CENTER, 60, 11, P.INK_SOFT)
		# Legend
		var lx := plot.position.x
		for k in names.size():
			var c: Color = colors[k] if k < colors.size() else P.INK
			draw_rect(Rect2(lx, 4, 14, 14), c)
			draw_string(Fonts.caps(), Vector2(lx + 20, 16), names[k].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, P.INK)
			lx += 34.0 + Fonts.caps().get_string_size(names[k].to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	if target > 0.0 and target <= hi:
		var ty: float = (to_point.call(0, target) as Vector2).y
		var x := plot.position.x
		while x < plot.end.x:
			draw_line(Vector2(x, ty), Vector2(minf(x + 10.0, plot.end.x), ty), P.ORANGE, 2.0)
			x += 18.0
		if not target_label.is_empty():
			draw_string(Fonts.caps(), Vector2(plot.position.x + 6, ty - 6), target_label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, P.ORANGE_DARK)

	if stacked:
		var base := PackedFloat64Array()
		base.resize(n)
		for k in series.size():
			var s: PackedFloat64Array = series[k]
			var tops := PackedVector2Array()
			var bases := PackedVector2Array()
			for i in n:
				tops.append(to_point.call(i, base[i] + s[i]))
				bases.append(to_point.call(i, base[i]))
			var c: Color = colors[k] if k < colors.size() else P.INK
			_fill_band(tops, bases, c)
			draw_polyline(tops, P.INK, 1.0)
			for i in n:
				base[i] += s[i]
	else:
		for k in series.size():
			var s: PackedFloat64Array = series[k]
			var pts := PackedVector2Array()
			for i in n:
				pts.append(to_point.call(i, s[i]))
			var c: Color = colors[k] if k < colors.size() else P.INK
			if k == 0 and fill_first:
				var floor_line := PackedVector2Array()
				for i in n:
					floor_line.append(to_point.call(i, maxf(lo, 0.0)))
				_fill_band(pts, floor_line, Color(c, 0.18))
			draw_polyline(pts, c, line_width)
			var end: Vector2 = pts[n - 1]
			draw_rect(Rect2(end - Vector2(4, 4), Vector2(8, 8)), c)
	for m in markers:
		if m >= 0 and m < n:
			var mx: float = (to_point.call(m, lo) as Vector2).x
			draw_rect(Rect2(mx - 1, plot.end.y - 10, 3, 10), P.ORANGE)
	if show_axis:
		draw_line(Vector2(plot.position.x, plot.position.y), Vector2(plot.position.x, plot.end.y), P.INK, 2.0)


## Fills the band between two lines sampled at the same x positions with one quad per step (two
## triangles where the lines cross). A single polygon would fail to triangulate on flat stretches,
## where the band has no area, and where a line dips below its base.
func _fill_band(tops: PackedVector2Array, bases: PackedVector2Array, color: Color) -> void:
	var tri_colors := PackedColorArray([color, color, color])
	var quad_colors := PackedColorArray([color, color, color, color])
	var no_uvs := PackedVector2Array()
	for i in tops.size() - 1:
		var a := tops[i]
		var b := tops[i + 1]
		var c := bases[i + 1]
		var d := bases[i]
		var h0 := d.y - a.y
		var h1 := c.y - b.y
		if absf(h0) < 0.01 and absf(h1) < 0.01:
			continue
		if h0 * h1 < 0.0:
			var f := h0 / (h0 - h1)
			var cross := a.lerp(b, f)
			draw_primitive(PackedVector2Array([a, cross, d]), tri_colors, no_uvs)
			draw_primitive(PackedVector2Array([cross, b, c]), tri_colors, no_uvs)
		else:
			draw_primitive(PackedVector2Array([a, b, c, d]), quad_colors, no_uvs)


func _draw_empty() -> void:
	var f := Fonts.caps()
	draw_rect(Rect2(Vector2.ZERO, size), P.BONE_DARK)
	draw_string(f, Vector2(0, size.y * 0.5 + 4), "NOT ENOUGH WEEKS YET", HORIZONTAL_ALIGNMENT_CENTER, size.x, 11, P.INK_SOFT)
