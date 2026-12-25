## The office, drawn as pixel art into one Image and scaled up with nearest filtering.
## No node per person: every desk, person, robot and prop is blitted into the canvas 8 times a
## second. The room "zooms out" as the company moves to bigger offices (pixel scale 5 -> 2).
extends Control

const T := preload("res://src/sim/tuning.gd")
const CompanySim := preload("res://src/sim/company_sim.gd")
const PX := preload("res://src/ui/pixel_art.gd")
const P := preload("res://src/ui/palette.gd")
const Fonts := preload("res://src/ui/fonts.gd")

const SCALE_BY_TIER := [5, 5, 4, 3, 2]
const FPS := 8.0
const POPUP_SECONDS := 1.8
## Where each label lane starts, as fractions of the view (x centre, baseline).
const POPUP_LANES := [Vector2(0.5, 0.58), Vector2(0.27, 0.42), Vector2(0.73, 0.42)]

var sim: CompanySim
var animate := true

var _img: Image
var _tex: ImageTexture
var _room: Dictionary = {}
var _room_key := ""
var _scale := 4
var _origin := Vector2.ZERO
var _frame := 0
var _accum := 0.0
var _cells: Array[Vector2i] = []
var _popups: Array[Dictionary] = []
var _flash := 0.0


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(_on_resized)


func _on_resized() -> void:
	_room_key = ""
	render()


func _process(delta: float) -> void:
	var dirty := false
	if animate:
		_accum += delta
		if _accum >= 1.0 / FPS:
			_accum = 0.0
			_frame += 1
			render()
			dirty = true
	if not _popups.is_empty():
		for p in _popups:
			p["t"] = float(p["t"]) + delta
		var kept := _popups.filter(func(p: Dictionary) -> bool: return float(p["t"]) < POPUP_SECONDS)
		_popups.assign(kept)
		dirty = true
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - delta)
		dirty = true
	if dirty:
		queue_redraw()


## A short label that rises from the office, e.g. "+3 CUSTOMERS" or "INCIDENT". One label per
## kind is alive at a time (a newer one takes its place), each kind in its own lane, so fast weeks
## never stack labels on top of each other.
func popup(text: String, color: Color = P.ORANGE, kind: String = "") -> void:
	var key := kind if not kind.is_empty() else text
	for p in _popups:
		if str(p["kind"]) == key:
			p["text"] = text
			p["color"] = color
			p["t"] = 0.0
			queue_redraw()
			return
	var lane := 0
	var used := {}
	for p in _popups:
		used[int(p["lane"])] = true
	while used.has(lane) and lane < POPUP_LANES.size() - 1:
		lane += 1
	if used.has(lane):
		_popups.pop_front()
	_popups.append({"text": text, "color": color, "t": 0.0, "kind": key, "lane": lane})
	queue_redraw()


func flash() -> void:
	_flash = 1.2


func render() -> void:
	if sim == null or size.x < 40.0 or size.y < 40.0:
		return
	var tier := clampi(sim.office_tier, 0, T.OFFICES.size() - 1)
	_scale = SCALE_BY_TIER[tier]
	var cw := int(size.x / _scale)
	var ch := int(size.y / _scale)
	var key := "%d|%d|%d" % [tier, cw, ch]
	if key != _room_key:
		_room_key = key
		_room = PX.room(tier, cw, ch)
		_img = Image.create(cw, ch, false, Image.FORMAT_RGBA8)
		_tex = null
	_origin = Vector2((size.x - cw * _scale) * 0.5, (size.y - ch * _scale) * 0.5)
	var bg: Image = _room["image"]
	_img.blit_rect(bg, Rect2i(0, 0, cw, ch), Vector2i.ZERO)
	_draw_props(tier, cw, ch)
	_draw_people(tier, cw, ch)
	if _tex == null:
		_tex = ImageTexture.create_from_image(_img)
	else:
		_tex.update(_img)


func _recent_news(kind: String, weeks: int) -> bool:
	for i in range(sim.news.size() - 1, -1, -1):
		var item: Dictionary = sim.news[i]
		if int(item["week"]) < sim.week - weeks:
			return false
		if str(item["kind"]) == kind:
			return true
	return false


func _decided(id: String, choices: Array) -> bool:
	for d in sim.decisions:
		if str(d["id"]) == id and choices.has(int(d["choice"])):
			return true
	return false


func _draw_props(tier: int, cw: int, ch: int) -> void:
	var wall: int = _room["wall"]
	var board: Rect2i = _room["board"]
	# Whiteboard with the real MRR curve (last year)
	if board.size.x > 0:
		var n := sim.hist_mrr.size()
		var from := maxi(0, n - 52)
		PX.whiteboard(_img, board, sim.hist_mrr.slice(from, n), "MRR")
	elif sim.launched:
		# Kitchen: a sticky note with this month's MRR
		var note_x := 66
		PX.rect(_img, note_x, 22, 26, 9, P.ORANGE)
		PX.text(_img, note_x + 2, 24, _short_money(sim.mrr()), P.INK)
	# Servers
	if sim.launched:
		var rack: Vector2i = _room["rack"]
		var alarm := _recent_news("incident", 1)
		PX.rack(_img, rack.x, rack.y, maxi(1, sim.servers), _frame, sim.utilization > 0.85, alarm)
	# Plants by the walls
	var plants: int = [1, 2, 3, 4, 6][tier]
	for i in plants:
		var px_x := 2 + i * 9 if i % 2 == 0 else cw - 12 - (i - 1) * 9
		PX.blit(_img, PX.plant(tier >= 2 and i % 3 == 0), px_x, wall - (12 if tier >= 2 and i % 3 == 0 else 6))
	# Espresso machine if the team got the absurd one
	if _decided("coffee_machine", [0]):
		PX.blit(_img, PX.espresso(), clampi(board.end.x + 8, 4, cw - 14) if board.size.x > 0 else cw - 52, wall - 12)
	# Launch pennants for two weeks after a launch
	if sim.launched and sim.week - sim.last_launch_week <= 2:
		for x in range(0, cw, 8):
			var c := P.ORANGE if int(x / 8.0) % 2 == 0 else P.GREEN
			for k in 4:
				PX.rect(_img, x + k, 1 + k, 7 - k * 2, 1, c)
		var label := sim.version_label().to_upper()
		var lw := PX.text_width(label)
		PX.rect(_img, ((cw - lw) >> 1) - 3, 7, lw + 6, 9, P.INK)
		PX.text(_img, (cw - lw) >> 1, 9, label, P.ORANGE)
	# Crunch leaves pizza boxes by the wall
	if sim.crunch == 2:
		for k in 3:
			PX.rect(_img, 14, wall + 6 - k * 3, 12, 2, P.BONE if k % 2 == 0 else P.ORANGE)
			PX.rect(_img, 14, wall + 8 - k * 3, 12, 1, PX.INK)
	# The office dog, if it was allowed to stay
	if _decided("office_dog", [0, 2]):
		var span := maxi(20, cw - 40)
		var t := (_frame % (span * 2))
		var dx := 20 + (t if t < span else span * 2 - t)
		PX.blit(_img, PX.dog(_frame), dx, ch - 11)


func _short_money(v: float) -> String:
	if v >= 1000000.0:
		return "$%.1fM" % (v / 1000000.0)
	if v >= 1000.0:
		return "$%dK" % int(v / 1000.0)
	return "$%d" % int(v)


func _draw_people(tier: int, cw: int, ch: int) -> void:
	var wall: int = _room["wall"]
	var desks := sim.desks()
	var floor_rect := Rect2i(4, wall + 6, cw - 8, ch - wall - 9)
	_cells = PX.desk_cells(desks, floor_rect)
	var n := mini(sim.staff.count(), desks)
	var tier_agent := sim.effective_agent_tier()
	for d in desks:
		var cell := _cells[d]
		var x := cell.x
		var y := cell.y
		PX.blit(_img, PX.chair(), x + 9, y + 4)
		if d < n:
			var on_leave := sim.staff.leave[d] > 0
			if not on_leave:
				var looks := sim.staff.looks[d]
				var working := (int(_frame + looks) % 3) != 0
				var typing := 0
				if working:
					typing = 1 + int(_frame + looks) % 2
				var sad := sim.staff.morale[d] < 35.0
				var bob := 1 if PX.hash01(looks, int(_frame / 6.0)) > 0.85 else 0
				var img := PX.person(looks, sim.staff.roles[d], sim.staff.traits[d], sim.staff.is_founder(d), typing, sad)
				PX.blit(_img, img, x + 8, y + bob)
		if tier == 0:
			# The kitchen table: one long table, laptops instead of monitors
			PX.rect(_img, x - 2, y + 12, 26, 2, PX.WOOD)
			PX.rect(_img, x - 2, y + 14, 26, 1, PX.WOOD_D)
			PX.rect(_img, x + 1, y + 14, 2, 6, PX.WOOD_D)
			PX.rect(_img, x + 19, y + 14, 2, 6, PX.WOOD_D)
			PX.blit(_img, PX.laptop(), x + 3, y + 7)
		else:
			PX.blit(_img, PX.desk(tier), x, y + 4)
		if d < n:
			if sim.staff.leave[d] > 0:
				PX.rect(_img, x + 9, y + 6, 13, 7, P.PAPER)
				PX.frame(_img, x + 9, y + 6, 13, 7, PX.INK)
				PX.text(_img, x + 10, y + 7, "OUT", P.ORANGE)
			else:
				if sim.staff.agent[d] == 1:
					var bob2 := int(_frame / 2.0 + d) % 2
					PX.blit(_img, PX.robot(tier_agent, _frame % 4 == 0), x + 20, y + 2 + bob2)
				if sim.staff.burnout[d] >= 75.0:
					# Burnout: a rain cloud over the head, with a flicker of lightning.
					PX.rect(_img, x + 12, y - 8, 2, 1, PX.INK_SOFT)
					PX.rect(_img, x + 15, y - 9, 3, 2, PX.INK_SOFT)
					PX.rect(_img, x + 11, y - 7, 8, 1, PX.INK_SOFT)
					PX.rect(_img, x + 10, y - 6, 10, 2, PX.INK_SOFT)
					var drop := int(_frame + d) % 3
					PX.px(_img, x + 11 + drop * 3, y - 3, PX.INK_SOFT)
					if _frame % 4 < 2:
						PX.px(_img, x + 15, y - 4, P.ORANGE)
						PX.px(_img, x + 14, y - 3, P.ORANGE)
						PX.px(_img, x + 15, y - 2, P.ORANGE)
				if sim.crunch == 2:
					PX.rect(_img, x + 18, y + 10, 2, 2, P.PAPER)
					PX.px(_img, x + 18, y + 10, PX.INK)
				if sim.staff.is_founder(d) and tier > 0:
					PX.rect(_img, x + 19, y + 5, 1, 7, PX.INK)
					PX.rect(_img, x + 20, y + 5, 3, 2, P.ORANGE)


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), P.INK)
	if _tex != null:
		var r := Rect2(_origin, Vector2(_img.get_width(), _img.get_height()) * _scale)
		draw_texture_rect(_tex, r, false)
	if sim == null:
		return
	# Name plate
	var office: Dictionary = T.OFFICES[sim.office_tier]
	var title := str(office["name"]).to_upper()
	var info := "%d / %d DESKS" % [sim.staff.count(), sim.desks()]
	var f_head := Fonts.head()
	var f_caps := Fonts.caps()
	var tw := f_head.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	var iw := f_caps.get_string_size(info, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	draw_rect(Rect2(0, 0, tw + iw + 44, 34), P.INK)
	draw_string(f_head, Vector2(12, 24), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, P.BONE)
	draw_string(f_caps, Vector2(tw + 28, 22), info, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, P.ORANGE)
	# Incident flash: a hard orange frame, no glow
	if _flash > 0.0 and int(_flash * 6.0) % 2 == 0:
		draw_rect(Rect2(Vector2(3, 3), size - Vector2(6, 6)), P.ORANGE, false, 6.0)
	# Rising labels: a flat block with a hard ink offset, rising for a moment, then gone.
	for p in _popups:
		var t: float = p["t"]
		var txt: String = p["text"]
		var fsize := 22
		var w := Fonts.head().get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x + 24
		var lane: Vector2 = POPUP_LANES[int(p["lane"])]
		var x := clampf(size.x * lane.x - w * 0.5, 8.0, size.x - w - 8.0)
		var y := size.y * lane.y - minf(t, 0.6) * 40.0
		var c: Color = p["color"]
		draw_rect(Rect2(x + 4, y - 26, w, 34), P.INK)
		draw_rect(Rect2(x, y - 30, w, 34), c)
		draw_string(Fonts.head(), Vector2(x + 12, y - 5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, P.INK if c == P.ORANGE else P.BONE)


func _get_tooltip(at_position: Vector2) -> String:
	if sim == null or _cells.is_empty():
		return ""
	var p := (at_position - _origin) / float(_scale)
	for d in mini(sim.staff.count(), _cells.size()):
		var c := _cells[d]
		if Rect2(c.x, c.y - 2, PX.CELL_W, PX.CELL_H).has_point(p):
			var s := sim.staff
			var lines := PackedStringArray()
			lines.append("%s - %s, %s" % [s.names[d], T.ROLE_NAMES[s.roles[d]], T.TRAIT_NAMES[s.traits[d]]])
			lines.append("Skill %d   Morale %d   Burnout %d" % [int(s.skill[d] * 100.0), int(s.morale[d]), int(s.burnout[d])])
			if s.leave[d] > 0:
				lines.append("On leave for %d more week(s)" % s.leave[d])
			if s.agent[d] == 1:
				lines.append("Supervising an AI agent (%s)" % T.AGENT_TIER_NAMES[sim.effective_agent_tier()])
			return "\n".join(lines)
	return ""
