## Event cards as a front page: "THE STANDUP". Headline, story, a pixel-art picture and three
## choices (keys 1, 2, 3). The clock waits until one is chosen.
extends Control

signal chosen(k: int)

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const EventDeck := preload("res://src/sim/event_deck.gd")
const Fmt := preload("res://src/sim/fmt.gd")
const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")
const UI := preload("res://src/ui/ui.gd")
const PX := preload("res://src/ui/pixel_art.gd")

var sim: CompanySim
var _paper: PanelContainer
var _content: VBoxContainer
var _shadow: ColorRect
var _anim := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = P.DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var holder := Control.new()
	center.add_child(holder)
	_shadow = ColorRect.new()
	_shadow.color = P.INK
	holder.add_child(_shadow)
	_paper = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = P.PAPER
	sb.border_color = P.INK
	sb.set_border_width_all(3)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 18
	sb.content_margin_bottom = 22
	_paper.add_theme_stylebox_override("panel", sb)
	holder.add_child(_paper)
	_content = UI.vbox(10)
	_content.custom_minimum_size.x = 960
	_paper.add_child(_content)
	_paper.resized.connect(func() -> void:
		holder.custom_minimum_size = _paper.size + Vector2(14, 14)
		_shadow.position = Vector2(14, 14)
		_shadow.size = _paper.size)


func _process(delta: float) -> void:
	if _anim < 1.0:
		_anim = minf(1.0, _anim + delta * 5.0)
		var e := 1.0 - pow(1.0 - _anim, 3.0)
		_paper.position.y = (1.0 - e) * 60.0
		_paper.modulate.a = e


func show_card() -> void:
	if not sim.has_pending_card():
		return
	_anim = 0.0
	UI.clear(_content)
	var card := sim.pending_card
	var id := str(card["id"])
	var def := EventDeck.get_def(id)
	var ctx: Dictionary = card["ctx"]
	var kind := str(def.get("kind", "system"))

	var top := UI.hbox(12)
	top.add_child(UI.caps("VOL. %d  /  NO. %d" % [Fmt.year_of(sim.week), sim.week], 11, P.INK_SOFT))
	top.add_child(UI.spacer())
	top.add_child(UI.caps(Fmt.date(sim.week) + "  /  " + sim.company_name.to_upper() + " EDITION", 11, P.INK_SOFT))
	top.add_child(UI.spacer())
	top.add_child(UI.caps("PRICE: ONE STANDUP", 11, P.INK_SOFT))
	_content.add_child(top)
	var mast := UI.display("THE STANDUP", 92, P.INK)
	mast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_content.add_child(mast)
	_content.add_child(UI.block(P.INK, 0, 5))
	_content.add_child(UI.block(P.INK, 0, 1))

	var tag_row := UI.hbox(10)
	var kc: Color = P.KIND_COLORS.get(kind, P.INK)
	tag_row.add_child(UI.tag(str(P.KIND_LABELS.get(kind, kind.to_upper())), kc, P.INK if kc == P.ORANGE else P.BONE, 12))
	if bool(def.get("featured", false)):
		tag_row.add_child(UI.tag("EXCLUSIVE", P.INK, P.BONE, 12))
	tag_row.add_child(UI.caps("A DECISION IS NEEDED BEFORE MONDAY", 11, P.INK_SOFT))
	_content.add_child(tag_row)

	var headline := UI.label(sim.render(str(def["headline"]), ctx), Fonts.head(), 44, P.INK)
	headline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	headline.custom_minimum_size.x = 900
	headline.add_theme_constant_override("line_spacing", -6)
	_content.add_child(headline)

	var story := UI.hbox(26)
	var deck := UI.para(sim.render(str(def.get("deck", "")), ctx), 18, P.INK, Fonts.body())
	deck.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	deck.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	story.add_child(deck)
	var pic := UI.vbox(4)
	var tex := TextureRect.new()
	tex.texture = ImageTexture.create_from_image(_vignette(kind, ctx))
	tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tex.custom_minimum_size = Vector2(240, 150)
	tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode = TextureRect.STRETCH_SCALE
	var frame := UI.panel("Card", tex)
	pic.add_child(frame)
	pic.add_child(UI.caps(_caption(kind, ctx), 10, P.INK_SOFT))
	story.add_child(pic)
	_content.add_child(story)
	_content.add_child(UI.block(P.INK, 0, 2))

	var choices: Array = def["choices"]
	for k in choices.size():
		_content.add_child(_choice(k, choices[k], ctx))
	_content.add_child(UI.caps("PRESS 1, 2 OR 3.  SOME CHOICES COME BACK WEEKS LATER AS A FOLLOW-UP HEADLINE.", 11, P.INK_SOFT))


func _choice(k: int, c: Dictionary, ctx: Dictionary) -> Button:
	var b := Button.new()
	b.theme_type_variation = "ChipButton"
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 66)
	b.pressed.connect(func() -> void: chosen.emit(k))
	var h := UI.hbox(14)
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(h)
	h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_KEEP_SIZE, 0)
	var num := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = P.INK
	num.add_theme_stylebox_override("panel", sb)
	num.custom_minimum_size = Vector2(62, 0)
	num.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var nl := UI.display(str(k + 1), 40, P.BONE)
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	num.add_child(nl)
	h.add_child(num)
	var v := UI.vbox(0)
	v.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(UI.label(sim.render(str(c["label"]), ctx), Fonts.head(), 21, P.INK))
	var bits := PackedStringArray()
	var hint := sim.render(str(c.get("hint", "")), ctx)
	if not hint.is_empty():
		bits.append(hint)
	var now := sim.effect_summary(c.get("now", {}))
	if not now.is_empty():
		bits.append(now)
	if not (c.get("later", []) as Array).is_empty():
		bits.append("consequences later")
	v.add_child(UI.label("  /  ".join(bits), Fonts.body_medium(), 14, P.INK_SOFT))
	h.add_child(v)
	return b


func _caption(kind: String, ctx: Dictionary) -> String:
	var subject := sim.staff.index_of(int(ctx.get("subject", -1)))
	if subject >= 0:
		return "PICTURED: " + sim.staff.names[subject].to_upper()
	var rival := int(ctx.get("rival", -1))
	if rival >= 0:
		return "PICTURED: " + sim.rivals.names[rival].to_upper() + " HQ"
	match kind:
		"chaos":
			return "PICTURED: THE AGENT, UNREPENTANT"
		"money", "system":
			return "PICTURED: THE MONEY, BRIEFLY"
		"macro":
			return "PICTURED: THE ECONOMY"
	return "PICTURED: THE OFFICE, " + Fmt.date(sim.week)


## A small pixel picture for the story: the person involved, the robot, a rival tower or money.
func _vignette(kind: String, ctx: Dictionary) -> Image:
	var img := Image.create(40, 25, false, Image.FORMAT_RGBA8)
	img.fill(PX.BONE_D)
	PX.rect(img, 0, 18, 40, 7, PX.BONE_DD)
	var subject := sim.staff.index_of(int(ctx.get("subject", -1)))
	var rival := int(ctx.get("rival", -1))
	if subject >= 0:
		var s := sim.staff
		PX.blit(img, PX.chair(), 15, 9)
		PX.blit(img, PX.person(s.looks[subject], s.roles[subject], s.traits[subject], s.is_founder(subject), 1, s.morale[subject] < 35.0), 14, 5)
		PX.blit(img, PX.desk(2), 6, 9)
		if s.agent[subject] == 1 or kind == "chaos":
			PX.blit(img, PX.robot(sim.effective_agent_tier(), true), 28, 6)
	elif rival >= 0:
		PX.rect(img, 14, 2, 12, 16, PX.INK)
		for y in range(4, 17, 3):
			for x in range(16, 25, 3):
				PX.rect(img, x, y, 2, 1, PX.ORANGE if (x + y) % 2 == 0 else PX.BONE)
		PX.text(img, 4, 19, sim.rivals.names[rival].left(8), PX.INK)
	elif kind == "chaos":
		PX.blit(img, PX.desk(3), 9, 9)
		var big := PX.robot(2, true).duplicate() as Image
		big.resize(12, 16, Image.INTERPOLATE_NEAREST)
		PX.blit(img, big, 22, 2)
	elif kind == "money" or kind == "system" or kind == "macro":
		for k in 5:
			PX.rect(img, 8 + k * 6, 16 - k * 3, 5, 2 + k * 3, PX.GREEN if k % 2 == 0 else PX.ORANGE)
		PX.text(img, 4, 19, "$$$", PX.INK)
	else:
		var n := sim.hist_mrr.size()
		PX.whiteboard(img, Rect2i(4, 2, 32, 17), sim.hist_mrr.slice(maxi(0, n - 52), n), "MRR")
	return img
