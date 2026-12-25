## Small builders for the controls every screen uses, so screens read as layout, not boilerplate.
extends RefCounted

const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")


static func label(text: String, font: Font = null, font_size: int = 17, color: Color = P.INK) -> Label:
	var l := Label.new()
	l.text = text
	if font != null:
		l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Wrapped paragraph text.
static func para(text: String, font_size: int = 16, color: Color = P.INK_SOFT, font: Font = null) -> Label:
	var l := label(text, font if font != null else Fonts.body(), font_size, color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 40
	return l


## Small spaced capitals used as a caption above a value.
static func caps(text: String, font_size: int = 12, color: Color = P.INK_SOFT) -> Label:
	return label(text.to_upper(), Fonts.caps(), font_size, color)


static func head(text: String, font_size: int = 28, color: Color = P.INK) -> Label:
	return label(text, Fonts.head(), font_size, color)


static func display(text: String, font_size: int = 64, color: Color = P.INK) -> Label:
	return label(text, Fonts.display(), font_size, color)


static func num(text: String, font_size: int = 24, color: Color = P.INK) -> Label:
	return label(text, Fonts.num(), font_size, color)


static func button(text: String, callback: Callable, variation: String = "", min_width: int = 0) -> Button:
	var b := Button.new()
	b.text = text
	if not variation.is_empty():
		b.theme_type_variation = variation
	if min_width > 0:
		b.custom_minimum_size.x = min_width
	b.pressed.connect(callback)
	return b


## A button that keeps keyboard focus away (used inside the live game screen, where keys are hotkeys).
static func game_button(text: String, callback: Callable, variation: String = "", min_width: int = 0) -> Button:
	var b := button(text, callback, variation, min_width)
	b.focus_mode = Control.FOCUS_NONE
	return b


static func hbox(separation: int = 8) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", separation)
	return b


static func vbox(separation: int = 8) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", separation)
	return b


static func grid(columns: int, h_sep: int = 12, v_sep: int = 8) -> GridContainer:
	var g := GridContainer.new()
	g.columns = columns
	g.add_theme_constant_override("h_separation", h_sep)
	g.add_theme_constant_override("v_separation", v_sep)
	return g


static func panel(variation: String = "", child: Control = null) -> PanelContainer:
	var p := PanelContainer.new()
	if not variation.is_empty():
		p.theme_type_variation = variation
	if child != null:
		p.add_child(child)
	return p


static func margin(child: Control, left: int, top: int, right: int, bottom: int) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_bottom", bottom)
	m.add_child(child)
	return m


static func spacer(horizontal: bool = true) -> Control:
	var c := Control.new()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if horizontal:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		c.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return c


static func gap(px: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(px, px)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## A solid block, for rules and colour bars.
static func block(color: Color, w: float = 0.0, h: float = 2.0) -> ColorRect:
	var r := ColorRect.new()
	r.color = color
	r.custom_minimum_size = Vector2(w, h)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func fill(node: Control) -> Control:
	node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return node


static func clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()


## Caption + value stacked, the basic "figure" of every panel.
static func figure(caption: String, value: String, value_size: int = 24, value_color: Color = P.INK) -> VBoxContainer:
	var v := vbox(0)
	v.add_child(caps(caption))
	v.add_child(num(value, value_size, value_color))
	return v


## A flat horizontal meter: value 0..1, ink frame.
static func meter(value: float, color: Color = P.ORANGE, height: int = 12, width: int = 0) -> Control:
	var m := Meter.new()
	m.value = clampf(value, 0.0, 1.0)
	m.color = color
	m.custom_minimum_size = Vector2(width, height)
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL if width == 0 else Control.SIZE_SHRINK_BEGIN
	return m


## A tag: coloured block with small capitals.
static func tag(text: String, bg: Color, fg: Color = P.BONE, font_size: int = 11) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	p.add_child(caps(text, font_size, fg))
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


## A modal sheet: dims the screen and centres a paper panel with an ink title band.
## Returns the content box.
static func sheet(parent: Control, width: int, title: String, subtitle: String = "") -> VBoxContainer:
	parent.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = P.DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	parent.add_child(center)
	var outer := vbox(0)
	outer.custom_minimum_size.x = width
	center.add_child(outer)
	var band := panel("InkPanel")
	var bh := hbox(16)
	band.add_child(bh)
	bh.add_child(display(title, 64, P.BONE))
	if not subtitle.is_empty():
		var sub := caps(subtitle, 12, P.ORANGE)
		sub.size_flags_vertical = Control.SIZE_SHRINK_END
		sub.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		bh.add_child(sub)
	outer.add_child(band)
	var body := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = P.PAPER
	sb.border_color = P.INK
	sb.set_border_width_all(3)
	sb.content_margin_left = 26
	sb.content_margin_right = 26
	sb.content_margin_top = 18
	sb.content_margin_bottom = 22
	body.add_theme_stylebox_override("panel", sb)
	outer.add_child(body)
	var content := vbox(10)
	body.add_child(content)
	return content


class Meter extends Control:
	var value: float = 0.0
	var color: Color = P.ORANGE
	var marker: float = -1.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, P.BONE_DARK)
		if value > 0.0:
			draw_rect(Rect2(Vector2.ZERO, Vector2(size.x * value, size.y)), color)
		if marker >= 0.0:
			var x := size.x * clampf(marker, 0.0, 1.0)
			draw_rect(Rect2(x - 1, -3, 3, size.y + 6), P.INK)
		draw_rect(r, P.INK, false, 2.0)
