## The news ticker along the bottom: the latest headlines, scrolling.
extends Control

const CompanySim := preload("res://src/sim/company_sim.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")

const SPEED := 70.0
const LABEL_W := 190.0

var sim: CompanySim
var _offset := 0.0
var _text := ""
var _text_w := 1.0
var _count := -1


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func _process(delta: float) -> void:
	_offset += SPEED * delta
	queue_redraw()


func _rebuild() -> void:
	_count = sim.news.size()
	var parts := PackedStringArray()
	for i in range(sim.news.size() - 1, maxi(-1, sim.news.size() - 9), -1):
		var item: Dictionary = sim.news[i]
		parts.append("%s  %s" % [Fmt.date(int(item["week"])), str(item["text"])])
	_text = "        /        ".join(parts) + "        /        "
	_text_w = maxf(1.0, Fonts.body_medium().get_string_size(_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
	_offset = 0.0


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.INK)
	if sim == null:
		return
	if _count != sim.news.size():
		_rebuild()
	var f := Fonts.body_medium()
	var x := LABEL_W + 16.0 - fmod(_offset, _text_w)
	while x < size.x:
		draw_string(f, Vector2(x, size.y * 0.5 + 6), _text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, P.BONE)
		x += _text_w
	draw_rect(Rect2(0, 0, LABEL_W, size.y), P.ORANGE)
	draw_string(Fonts.head(), Vector2(14, size.y * 0.5 + 8), "THE STANDUP", HORIZONTAL_ALIGNMENT_LEFT, -1, 22, P.INK)
