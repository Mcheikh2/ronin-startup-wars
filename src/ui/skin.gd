## Builds the game's Theme in code: flat blocks, square corners, two-pixel ink rules, orange focus.
## No textures are loaded; the few icons (check boxes, slider grabber, option arrow) are drawn
## into small Images here.
extends RefCounted

const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")

static var _theme: Theme


static func theme() -> Theme:
	if _theme == null:
		_theme = _build()
	return _theme


static func box(bg: Color, border: Color = P.INK, border_width: int = 2, pad_h: int = 14, pad_v: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_width)
	sb.set_corner_radius_all(0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = false
	return sb


static func flat(bg: Color, pad: int = 0) -> StyleBoxFlat:
	var sb := box(bg, bg, 0, pad, pad)
	return sb


static func _focus() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = P.ORANGE
	sb.set_border_width_all(3)
	sb.expand_margin_left = 3
	sb.expand_margin_right = 3
	sb.expand_margin_top = 3
	sb.expand_margin_bottom = 3
	return sb


static func _icon(w: int, h: int, painter: Callable) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	painter.call(img)
	return ImageTexture.create_from_image(img)


static func _build() -> Theme:
	var t := Theme.new()
	t.default_font = Fonts.body()
	t.default_font_size = 17

	t.set_color("font_color", "Label", P.INK)

	# --- Buttons: bone block with ink rule; hover inverts; pressed goes orange --------------------
	_button_type(t, "Button", P.BONE, P.INK, P.INK, P.BONE)
	t.set_font("font", "Button", Fonts.button())
	t.set_font_size("font_size", "Button", 16)

	t.set_type_variation("PrimaryButton", "Button")
	_button_type(t, "PrimaryButton", P.ORANGE, P.INK, P.INK, P.ORANGE)

	t.set_type_variation("GreenButton", "Button")
	_button_type(t, "GreenButton", P.GREEN, P.BONE, P.INK, P.BONE)

	t.set_type_variation("InkButton", "Button")
	_button_type(t, "InkButton", P.INK, P.BONE, P.ORANGE, P.INK)

	t.set_type_variation("FlatButton", "Button")
	var flat_normal := box(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 10, 6)
	var flat_hover := box(P.BONE_DARK, P.BONE_DARK, 0, 10, 6)
	for state in ["normal", "disabled"]:
		t.set_stylebox(state, "FlatButton", flat_normal)
	for state in ["hover", "pressed", "hover_pressed"]:
		t.set_stylebox(state, "FlatButton", flat_hover)
	t.set_color("font_hover_color", "FlatButton", P.INK)
	t.set_color("font_pressed_color", "FlatButton", P.INK)
	t.set_color("font_hover_pressed_color", "FlatButton", P.INK)

	# Menu items: big type on a rule; hover fills orange.
	t.set_type_variation("MenuItem", "Button")
	var mi_normal := box(Color(0, 0, 0, 0), P.INK, 0, 14, 10)
	mi_normal.border_width_bottom = 2
	var mi_hover := box(P.ORANGE, P.INK, 0, 14, 10)
	mi_hover.border_width_bottom = 2
	var mi_pressed := box(P.INK, P.INK, 0, 14, 10)
	mi_pressed.border_width_bottom = 2
	t.set_stylebox("normal", "MenuItem", mi_normal)
	t.set_stylebox("hover", "MenuItem", mi_hover)
	t.set_stylebox("pressed", "MenuItem", mi_pressed)
	t.set_stylebox("hover_pressed", "MenuItem", mi_pressed)
	t.set_stylebox("disabled", "MenuItem", mi_normal)
	var mi_focus := box(P.ORANGE, P.INK, 0, 14, 10)
	mi_focus.border_width_bottom = 2
	mi_focus.draw_center = false
	mi_focus.border_color = P.ORANGE
	mi_focus.set_border_width_all(4)
	t.set_stylebox("focus", "MenuItem", mi_focus)
	t.set_font("font", "MenuItem", Fonts.head())
	t.set_font_size("font_size", "MenuItem", 38)
	t.set_color("font_color", "MenuItem", P.INK)
	t.set_color("font_hover_color", "MenuItem", P.INK)
	t.set_color("font_focus_color", "MenuItem", P.INK)
	t.set_color("font_pressed_color", "MenuItem", P.BONE)
	t.set_color("font_hover_pressed_color", "MenuItem", P.BONE)
	t.set_color("font_disabled_color", "MenuItem", P.BONE_DEEP)
	t.set_constant("h_separation", "MenuItem", 18)

	# Tabs: toggle buttons in a strip. Selected = ink block.
	t.set_type_variation("TabButton", "Button")
	t.set_stylebox("normal", "TabButton", box(P.BONE_DARK, P.INK, 2, 8, 8))
	t.set_stylebox("hover", "TabButton", box(P.PAPER, P.INK, 2, 8, 8))
	t.set_stylebox("pressed", "TabButton", box(P.INK, P.INK, 2, 8, 8))
	t.set_stylebox("hover_pressed", "TabButton", box(P.INK, P.INK, 2, 8, 8))
	t.set_stylebox("disabled", "TabButton", box(P.BONE_DARK, P.BONE_DEEP, 2, 8, 8))
	t.set_color("font_color", "TabButton", P.INK)
	t.set_color("font_hover_color", "TabButton", P.INK)
	t.set_color("font_pressed_color", "TabButton", P.BONE)
	t.set_color("font_hover_pressed_color", "TabButton", P.BONE)
	t.set_font_size("font_size", "TabButton", 14)

	# Chips: small toggles for choices inside panels (presets, tiers, plans).
	t.set_type_variation("ChipButton", "Button")
	t.set_stylebox("normal", "ChipButton", box(P.PAPER, P.INK, 2, 10, 5))
	t.set_stylebox("hover", "ChipButton", box(P.BONE_DARK, P.INK, 2, 10, 5))
	t.set_stylebox("pressed", "ChipButton", box(P.ORANGE, P.INK, 2, 10, 5))
	t.set_stylebox("hover_pressed", "ChipButton", box(P.ORANGE, P.INK, 2, 10, 5))
	t.set_stylebox("disabled", "ChipButton", box(P.BONE_DARK, P.BONE_DEEP, 2, 10, 5))
	t.set_color("font_color", "ChipButton", P.INK)
	t.set_color("font_hover_color", "ChipButton", P.INK)
	t.set_color("font_pressed_color", "ChipButton", P.INK)
	t.set_color("font_hover_pressed_color", "ChipButton", P.INK)
	t.set_color("font_disabled_color", "ChipButton", P.INK_FAINT)
	t.set_font_size("font_size", "ChipButton", 14)

	# --- Panels --------------------------------------------------------------------------------
	t.set_stylebox("panel", "PanelContainer", box(P.BONE, P.INK, 2, 16, 14))
	t.set_type_variation("Card", "PanelContainer")
	t.set_stylebox("panel", "Card", box(P.PAPER, P.INK, 2, 16, 14))
	t.set_type_variation("InkPanel", "PanelContainer")
	t.set_stylebox("panel", "InkPanel", box(P.INK, P.INK, 0, 16, 10))
	t.set_type_variation("OrangePanel", "PanelContainer")
	t.set_stylebox("panel", "OrangePanel", box(P.ORANGE, P.INK, 2, 16, 12))
	t.set_type_variation("GreenPanel", "PanelContainer")
	t.set_stylebox("panel", "GreenPanel", box(P.GREEN, P.INK, 2, 16, 12))
	t.set_type_variation("SoftPanel", "PanelContainer")
	t.set_stylebox("panel", "SoftPanel", box(P.BONE_DARK, P.BONE_DARK, 0, 12, 10))
	t.set_type_variation("BarePanel", "PanelContainer")
	t.set_stylebox("panel", "BarePanel", flat(Color(0, 0, 0, 0)))

	# --- Text input ----------------------------------------------------------------------------
	t.set_stylebox("normal", "LineEdit", box(P.PAPER, P.INK, 2, 12, 8))
	t.set_stylebox("focus", "LineEdit", box(P.PAPER, P.ORANGE, 3, 12, 8))
	t.set_stylebox("read_only", "LineEdit", box(P.BONE_DARK, P.INK_FAINT, 2, 12, 8))
	t.set_font("font", "LineEdit", Fonts.body_medium())
	t.set_font_size("font_size", "LineEdit", 20)
	t.set_color("font_color", "LineEdit", P.INK)
	t.set_color("caret_color", "LineEdit", P.ORANGE)
	t.set_color("selection_color", "LineEdit", P.ORANGE_TINT)
	t.set_color("font_placeholder_color", "LineEdit", P.INK_FAINT)
	t.set_constant("caret_width", "LineEdit", 3)

	# --- Sliders -------------------------------------------------------------------------------
	var track := StyleBoxFlat.new()
	track.bg_color = P.INK
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", track)
	var filled := StyleBoxFlat.new()
	filled.bg_color = P.ORANGE
	filled.content_margin_top = 3
	filled.content_margin_bottom = 3
	t.set_stylebox("grabber_area", "HSlider", filled)
	t.set_stylebox("grabber_area_highlight", "HSlider", filled)
	var grab := _icon(20, 20, func(img: Image) -> void:
		img.fill_rect(Rect2i(0, 0, 20, 20), P.INK)
		img.fill_rect(Rect2i(3, 3, 14, 14), P.BONE))
	var grab_hi := _icon(20, 20, func(img: Image) -> void:
		img.fill_rect(Rect2i(0, 0, 20, 20), P.INK)
		img.fill_rect(Rect2i(3, 3, 14, 14), P.ORANGE))
	t.set_icon("grabber", "HSlider", grab)
	t.set_icon("grabber_highlight", "HSlider", grab_hi)
	t.set_icon("grabber_disabled", "HSlider", grab)
	t.set_stylebox("focus", "HSlider", _focus())

	# --- Check boxes and switches --------------------------------------------------------------
	var unchecked := _icon(22, 22, func(img: Image) -> void:
		img.fill_rect(Rect2i(0, 0, 22, 22), P.INK)
		img.fill_rect(Rect2i(2, 2, 18, 18), P.PAPER))
	var checked := _icon(22, 22, func(img: Image) -> void:
		img.fill_rect(Rect2i(0, 0, 22, 22), P.INK)
		img.fill_rect(Rect2i(2, 2, 18, 18), P.ORANGE)
		img.fill_rect(Rect2i(6, 6, 10, 10), P.INK))
	for type_name in ["CheckBox", "CheckButton"]:
		t.set_icon("unchecked", type_name, unchecked)
		t.set_icon("checked", type_name, checked)
		t.set_icon("unchecked_disabled", type_name, unchecked)
		t.set_icon("checked_disabled", type_name, checked)
		var none := flat(Color(0, 0, 0, 0), 4)
		for state in ["normal", "pressed", "hover", "hover_pressed", "disabled"]:
			t.set_stylebox(state, type_name, none)
		t.set_stylebox("focus", type_name, _focus())
		t.set_font("font", type_name, Fonts.body_medium())
		t.set_font_size("font_size", type_name, 17)
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			t.set_color(c, type_name, P.INK)
		t.set_constant("h_separation", type_name, 10)

	# --- Option buttons and their popups -------------------------------------------------------
	_button_type(t, "OptionButton", P.PAPER, P.INK, P.INK, P.BONE)
	t.set_font("font", "OptionButton", Fonts.body_medium())
	t.set_font_size("font_size", "OptionButton", 17)
	var arrow := _icon(14, 10, func(img: Image) -> void:
		for row in 7:
			img.fill_rect(Rect2i(row, row + 1, 14 - row * 2, 1), P.INK))
	t.set_icon("arrow", "OptionButton", arrow)
	t.set_constant("arrow_margin", "OptionButton", 10)
	t.set_stylebox("panel", "PopupMenu", box(P.PAPER, P.INK, 2, 6, 6))
	t.set_stylebox("hover", "PopupMenu", box(P.ORANGE, P.ORANGE, 0, 6, 4))
	t.set_font("font", "PopupMenu", Fonts.body_medium())
	t.set_font_size("font_size", "PopupMenu", 17)
	t.set_color("font_color", "PopupMenu", P.INK)
	t.set_color("font_hover_color", "PopupMenu", P.INK)
	t.set_constant("v_separation", "PopupMenu", 8)
	t.set_icon("radio_checked", "PopupMenu", _icon(12, 12, func(img: Image) -> void:
		img.fill_rect(Rect2i(2, 2, 8, 8), P.INK)))
	t.set_icon("radio_unchecked", "PopupMenu", _icon(12, 12, func(_img: Image) -> void:
		pass))

	# --- Scrolling -----------------------------------------------------------------------------
	var scroll_track := flat(P.BONE_DARK)
	scroll_track.content_margin_left = 4
	scroll_track.content_margin_right = 4
	var scroll_grab := flat(P.INK)
	scroll_grab.content_margin_left = 4
	scroll_grab.content_margin_right = 4
	var scroll_grab_hi := flat(P.ORANGE)
	t.set_stylebox("scroll", "VScrollBar", scroll_track)
	t.set_stylebox("grabber", "VScrollBar", scroll_grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", scroll_grab_hi)
	t.set_stylebox("grabber_pressed", "VScrollBar", scroll_grab_hi)
	t.set_stylebox("scroll", "HScrollBar", scroll_track)
	t.set_stylebox("grabber", "HScrollBar", scroll_grab)
	t.set_stylebox("grabber_highlight", "HScrollBar", scroll_grab_hi)
	t.set_stylebox("grabber_pressed", "HScrollBar", scroll_grab_hi)
	t.set_stylebox("panel", "ScrollContainer", flat(Color(0, 0, 0, 0)))

	# --- Progress bars -------------------------------------------------------------------------
	t.set_stylebox("background", "ProgressBar", box(P.BONE_DARK, P.INK, 2, 0, 0))
	t.set_stylebox("fill", "ProgressBar", box(P.ORANGE, P.INK, 2, 0, 0))
	t.set_type_variation("GreenBar", "ProgressBar")
	t.set_stylebox("fill", "GreenBar", box(P.GREEN, P.INK, 2, 0, 0))

	# --- Tooltips ------------------------------------------------------------------------------
	t.set_stylebox("panel", "TooltipPanel", box(P.INK, P.INK, 0, 12, 8))
	t.set_color("font_color", "TooltipLabel", P.BONE)
	t.set_font("font", "TooltipLabel", Fonts.body_medium())
	t.set_font_size("font_size", "TooltipLabel", 15)

	# --- Separators ----------------------------------------------------------------------------
	var rule := StyleBoxLine.new()
	rule.color = P.INK
	rule.thickness = 2
	t.set_stylebox("separator", "HSeparator", rule)
	t.set_constant("separation", "HSeparator", 12)
	return t


static func _button_type(t: Theme, type_name: String, bg: Color, fg: Color, hover_bg: Color, hover_fg: Color) -> void:
	t.set_stylebox("normal", type_name, box(bg, P.INK, 2, 16, 9))
	t.set_stylebox("hover", type_name, box(hover_bg, P.INK, 2, 16, 9))
	t.set_stylebox("pressed", type_name, box(P.ORANGE if hover_bg != P.ORANGE else P.INK, P.INK, 2, 16, 9))
	t.set_stylebox("hover_pressed", type_name, box(P.ORANGE if hover_bg != P.ORANGE else P.INK, P.INK, 2, 16, 9))
	t.set_stylebox("disabled", type_name, box(P.BONE_DARK, P.BONE_DEEP, 2, 16, 9))
	t.set_stylebox("focus", type_name, _focus())
	t.set_color("font_color", type_name, fg)
	t.set_color("font_hover_color", type_name, hover_fg)
	t.set_color("font_focus_color", type_name, fg)
	t.set_color("font_pressed_color", type_name, P.INK if hover_bg != P.ORANGE else P.ORANGE)
	t.set_color("font_hover_pressed_color", type_name, P.INK if hover_bg != P.ORANGE else P.ORANGE)
	t.set_color("font_disabled_color", type_name, P.INK_FAINT)
