## Pixel art drawn from code: people, desks, robots, props, office rooms and a 3x5 pixel font.
## Every sprite is built once into a small Image and cached; the office view blits them.
## Nothing here is loaded from disk.
extends RefCounted

const T := preload("res://src/sim/tuning.gd")

const INK := Color("#141414")
const INK_SOFT := Color("#46423B")
const BONE := Color("#EEE8DA")
const BONE_D := Color("#DED5C1")
const BONE_DD := Color("#C7BBA2")
const PAPER := Color("#F8F4EA")
const ORANGE := Color("#FF5A1F")
const ORANGE_D := Color("#C9400F")
const GREEN := Color("#0F4D3A")
const GREEN_M := Color("#2F7A5C")
const GREEN_L := Color("#9DBBA5")
const GREEN_T := Color("#C8D9CB")
const WOOD := Color("#C08A55")
const WOOD_D := Color("#8A5A32")
const GREY := Color("#8A8478")
const GREY_D := Color("#5E5A52")
const BRICK := Color("#B95E3E")
const BRICK_D := Color("#9C4A2E")
const CLEAR := Color(0, 0, 0, 0)

const SKIN := [Color("#F3D3B5"), Color("#E2B28A"), Color("#C68B5E"), Color("#94613D"), Color("#5F3C25")]
const HAIR := [Color("#141414"), Color("#5A3A22"), Color("#D8B04A"), Color("#B5532A"), Color("#A39E92"), Color("#2F7A5C")]
const ROLE_SHIRTS := [
	[Color("#0F4D3A"), Color("#2F7A5C"), Color("#1D3B31")],   # engineers: greens
	[Color("#FF5A1F"), Color("#E0743C"), Color("#C9400F")],   # growth: oranges
	[Color("#8A8478"), Color("#5E5A52"), Color("#B3AA98")],   # support: warm greys
]

const CELL_W := 26
const CELL_H := 24

static var _cache := {}

# --- 3x5 pixel font --------------------------------------------------------------------------------
const GLYPHS := {
	"A": "010101111101101", "B": "110101110101110", "C": "011100100100011", "D": "110101101101110",
	"E": "111100110100111", "F": "111100110100100", "G": "011100101101011", "H": "101101111101101",
	"I": "111010010010111", "J": "001001001101010", "K": "101101110101101", "L": "100100100100111",
	"M": "101111111101101", "N": "110101101101101", "O": "010101101101010", "P": "110101110100100",
	"Q": "010101101110011", "R": "110101110101101", "S": "011100010001110", "T": "111010010010010",
	"U": "101101101101111", "V": "101101101101010", "W": "101101111111101", "X": "101101010101101",
	"Y": "101101010010010", "Z": "111001010100111", "0": "111101101101111", "1": "010110010010111",
	"2": "110001010100111", "3": "110001010001110", "4": "101101111001001", "5": "111100110001110",
	"6": "011100111101111", "7": "111001010010010", "8": "111101111101111", "9": "111101111001110",
	".": "000000000000010", "$": "011100010001110", "!": "010010010000010", "-": "000000111000000",
	"+": "000010111010000", "%": "101001010100101", "/": "001001010100100", ":": "000010000010000",
	"'": "010010000000000", " ": "000000000000000",
}


static func text_width(s: String) -> int:
	return maxi(0, s.length() * 4 - 1)


static func text(img: Image, x: int, y: int, s: String, color: Color) -> void:
	var cx := x
	for ch in s.to_upper():
		var g: String = GLYPHS.get(ch, GLYPHS[" "])
		for i in 15:
			if g[i] == "1":
				px(img, cx + i % 3, y + int(i / 3.0), color)
		if ch == "$":
			# The S alone reads as a letter at 3x5; the stem through the top and bottom makes it money.
			px(img, cx + 1, y - 1, color)
			px(img, cx + 1, y + 5, color)
		cx += 4


# --- Drawing helpers -------------------------------------------------------------------------------

static func px(img: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < img.get_width() and y < img.get_height():
		img.set_pixel(x, y, c)


static func rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	if w <= 0 or h <= 0:
		return
	img.fill_rect(Rect2i(x, y, w, h), c)


static func frame(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	rect(img, x, y, w, 1, c)
	rect(img, x, y + h - 1, w, 1, c)
	rect(img, x, y, 1, h, c)
	rect(img, x + w - 1, y, 1, h, c)


static func disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r + r:
				px(img, cx + x, cy + y, c)


static func blit(dst: Image, src: Image, x: int, y: int) -> void:
	dst.blend_rect(src, Rect2i(0, 0, src.get_width(), src.get_height()), Vector2i(x, y))


static func _new(w: int, h: int) -> Image:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(CLEAR)
	return img


## Cheap deterministic hash for per-person and per-frame variation.
static func hash01(a: int, b: int = 0) -> float:
	var h := (a * 374761393 + b * 668265263) & 0x7fffffff
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7fffffff
	return float(h % 10007) / 10007.0


# --- People ----------------------------------------------------------------------------------------

## A seated person seen from the front, 12x14. `typing` lifts one hand; the desk hides the rest.
static func person(looks: int, role: int, trait_id: int, founder: bool, typing: int, sad: bool) -> Image:
	var key := "p|%d|%d|%d|%s|%d|%s" % [looks, role, trait_id, founder, typing, sad]
	if _cache.has(key):
		return _cache[key]
	var img := _new(12, 14)
	var skin: Color = SKIN[looks % SKIN.size()]
	var skin_d := skin.darkened(0.25)
	var hair: Color = HAIR[int(looks / 5.0) % HAIR.size()]
	var style := int(looks / 30.0) % 6
	var shirts: Array = ROLE_SHIRTS[clampi(role, 0, 2)]
	var shirt: Color = shirts[int(looks / 180.0) % 3]
	if founder:
		shirt = INK
	var shirt_d := shirt.darkened(0.3) if shirt != INK else INK_SOFT
	if trait_id == T.Trait.NINE_TO_FIVER:
		shirt = PAPER
		shirt_d = BONE_DD

	# Torso and arms
	rect(img, 3, 10, 6, 1, shirt)
	rect(img, 2, 11, 8, 3, shirt)
	rect(img, 1, 11, 1, 3, shirt_d)
	rect(img, 10, 11, 1, 3, shirt_d)
	# Typing hands: one hand pops above the desk edge
	if typing == 1:
		px(img, 1, 10, skin)
	elif typing == 2:
		px(img, 10, 10, skin)
	# Neck
	rect(img, 5, 9, 2, 1, skin_d)
	if founder:
		rect(img, 4, 9, 4, 1, INK)
	# Head
	rect(img, 3, 3, 6, 6, skin)
	# Hair styles
	match style:
		0:  # short
			rect(img, 3, 2, 6, 2, hair)
			px(img, 3, 4, hair)
			px(img, 8, 4, hair)
		1:  # long
			rect(img, 3, 1, 6, 3, hair)
			rect(img, 2, 2, 1, 7, hair)
			rect(img, 9, 2, 1, 7, hair)
		2:  # bun
			rect(img, 3, 2, 6, 2, hair)
			rect(img, 5, 0, 2, 2, hair)
		3:  # buzz
			rect(img, 3, 2, 6, 1, hair)
		4:  # curly
			rect(img, 2, 1, 8, 3, hair)
			px(img, 2, 0, hair)
			px(img, 5, 0, hair)
			px(img, 8, 0, hair)
			px(img, 2, 4, hair)
			px(img, 9, 4, hair)
		5:  # side fringe
			rect(img, 3, 2, 6, 2, hair)
			rect(img, 3, 4, 3, 1, hair)
	# Face
	px(img, 4, 5, INK)
	px(img, 7, 5, INK)
	if sad:
		rect(img, 5, 8, 2, 1, skin_d.darkened(0.3))
	else:
		rect(img, 5, 7, 2, 1, skin_d)
	# Trait accessories
	match trait_id:
		T.Trait.PERFECTIONIST:
			rect(img, 3, 5, 6, 1, INK)
			px(img, 4, 5, PAPER)
			px(img, 7, 5, PAPER)
		T.Trait.COWBOY:
			rect(img, 3, 0, 6, 3, WOOD_D)
			rect(img, 1, 2, 10, 1, WOOD_D)
			rect(img, 3, 2, 6, 1, WOOD)
		T.Trait.MENTOR:
			rect(img, 2, 11, 3, 3, BONE_DD)
			rect(img, 7, 11, 3, 3, BONE_DD)
		T.Trait.NIGHT_OWL:
			var hood := shirt_d
			rect(img, 2, 1, 8, 2, hood)
			rect(img, 2, 3, 1, 7, hood)
			rect(img, 9, 3, 1, 7, hood)
			px(img, 4, 6, skin_d)
			px(img, 7, 6, skin_d)
		T.Trait.PROMPT_WHISPERER:
			rect(img, 3, 1, 6, 1, INK)
			rect(img, 2, 4, 1, 3, ORANGE)
			rect(img, 9, 4, 1, 3, ORANGE)
		T.Trait.FIREFIGHTER:
			rect(img, 2, 0, 8, 3, ORANGE)
			rect(img, 1, 3, 10, 1, ORANGE_D)
			px(img, 5, 1, BONE)
			px(img, 6, 1, BONE)
		T.Trait.NINE_TO_FIVER:
			rect(img, 5, 10, 2, 4, shirts[0] if role != 1 else ORANGE)
		T.Trait.HYPE_MACHINE:
			rect(img, 3, 5, 6, 1, INK)
			px(img, 3, 12, PAPER)
			px(img, 6, 11, PAPER)
			px(img, 8, 13, PAPER)
	_cache[key] = img
	return img


## A robot agent buddy, 6x8. Eye colour shows the autonomy tier.
static func robot(tier: int, blink: bool) -> Image:
	var key := "r|%d|%s" % [tier, blink]
	if _cache.has(key):
		return _cache[key]
	var img := _new(6, 8)
	var eye: Color = [GREEN_M, INK, ORANGE][clampi(tier, 0, 2)]
	px(img, 2, 0, ORANGE if blink else ORANGE_D)
	px(img, 2, 1, INK)
	rect(img, 0, 2, 6, 5, INK)
	rect(img, 1, 3, 4, 3, PAPER)
	px(img, 1, 4, eye)
	px(img, 4, 4, eye)
	rect(img, 2, 7, 2, 1, INK_SOFT)
	_cache[key] = img
	return img


## Desk with a monitor seen from behind, 22x15; the desk top sits at row 8 of the image.
static func desk(variant: int) -> Image:
	var key := "d|%d" % variant
	if _cache.has(key):
		return _cache[key]
	var img := _new(22, 15)
	var top: Color = [WOOD, PAPER, BONE_DD, GREY, PAPER][clampi(variant, 0, 4)]
	var panel: Color = [WOOD_D, BONE_DD, GREY_D, GREY_D, GREEN][clampi(variant, 0, 4)]
	# Monitor back and stand
	rect(img, 1, 0, 8, 6, INK)
	rect(img, 2, 1, 6, 4, INK_SOFT)
	rect(img, 4, 6, 2, 2, INK)
	# Desk
	rect(img, 0, 8, 22, 2, top)
	rect(img, 0, 10, 22, 5, panel)
	rect(img, 0, 10, 22, 1, panel.darkened(0.25))
	frame(img, 0, 8, 22, 7, INK)
	_cache[key] = img
	return img


static func laptop() -> Image:
	if _cache.has("laptop"):
		return _cache["laptop"]
	var img := _new(8, 6)
	rect(img, 0, 0, 8, 5, GREY_D)
	frame(img, 0, 0, 8, 5, INK)
	px(img, 4, 2, ORANGE)
	rect(img, 0, 5, 8, 1, INK)
	_cache["laptop"] = img
	return img


static func chair() -> Image:
	if _cache.has("chair"):
		return _cache["chair"]
	var img := _new(10, 8)
	rect(img, 0, 0, 10, 8, INK_SOFT)
	frame(img, 0, 0, 10, 8, INK)
	_cache["chair"] = img
	return img


static func plant(tall: bool) -> Image:
	var key := "plant|%s" % tall
	if _cache.has(key):
		return _cache[key]
	var h := 16 if tall else 10
	var img := _new(9, h)
	var pot_y := h - 4
	rect(img, 2, pot_y, 5, 4, ORANGE_D)
	rect(img, 2, pot_y, 5, 1, ORANGE)
	var leaves := [[4, 0], [3, 1], [5, 1], [2, 2], [6, 2], [4, 2], [1, 3], [7, 3], [3, 3], [5, 3]]
	if tall:
		for i in range(0, pot_y - 3):
			px(img, 4, 3 + i, GREEN)
		leaves.append_array([[2, 6], [6, 7], [1, 7], [7, 9], [3, 9]])
	for p: Array in leaves:
		var lx: int = p[0]
		var ly: int = p[1] + (0 if tall else 2)
		px(img, lx, ly, GREEN_M if (lx + ly) % 2 == 0 else GREEN)
	_cache[key] = img
	return img


static func dog(frame_index: int) -> Image:
	var key := "dog|%d" % (frame_index % 2)
	if _cache.has(key):
		return _cache[key]
	var img := _new(12, 8)
	var fur := WOOD
	rect(img, 2, 3, 7, 3, fur)        # body
	rect(img, 8, 1, 3, 3, fur)        # head
	px(img, 11, 2, INK)               # nose
	px(img, 9, 2, INK)                # eye
	px(img, 8, 0, WOOD_D)             # ear
	rect(img, 2, 6, 1, 2, WOOD_D)     # legs
	rect(img, 7, 6, 1, 2, WOOD_D)
	px(img, 1, 2 + frame_index % 2, WOOD_D)   # wagging tail
	px(img, 0, 1 + frame_index % 2, WOOD_D)
	rect(img, 6, 3, 1, 1, ORANGE)     # collar
	_cache[key] = img
	return img


static func espresso() -> Image:
	if _cache.has("espresso"):
		return _cache["espresso"]
	var img := _new(10, 12)
	rect(img, 0, 0, 10, 12, GREY_D)
	frame(img, 0, 0, 10, 12, INK)
	rect(img, 2, 2, 6, 2, ORANGE)
	rect(img, 3, 6, 4, 3, INK)
	px(img, 4, 9, PAPER)
	_cache["espresso"] = img
	return img


# --- Rooms -----------------------------------------------------------------------------------------

## Static background of an office tier at a given canvas size. Returns {"image", "wall", "board", "rack"}.
static func room(tier: int, w: int, h: int) -> Dictionary:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var wall_h := int(h * (0.34 if tier < 3 else 0.3))
	var board := Rect2i()
	var rack_at := Vector2i(w - 22, wall_h - 18)
	match tier:
		0:
			_kitchen(img, w, h, wall_h)
			rack_at = Vector2i(w - 40, wall_h - 10)
		1:
			_cowork(img, w, h, wall_h)
			board = Rect2i(int(w * 0.36), 6, 34, 20)
		2:
			_loft(img, w, h, wall_h)
			board = Rect2i(int(w * 0.40), 7, 44, 24)
		3:
			_printworks(img, w, h, wall_h)
			board = Rect2i(int(w * 0.40), 10, 56, 30)
		_:
			_tower(img, w, h, wall_h)
			board = Rect2i(int(w * 0.38), 12, 80, 40)
	return {"image": img, "wall": wall_h, "board": board, "rack": rack_at}


static func _floor_checker(img: Image, w: int, h: int, y0: int, a: Color, b: Color, s: int) -> void:
	rect(img, 0, y0, w, h - y0, a)
	for y in range(y0, h, s):
		for x in range(0, w, s):
			if (int(x / float(s)) + int(y / float(s))) % 2 == 0:
				rect(img, x, y, s, s, b)


static func _floor_planks(img: Image, w: int, h: int, y0: int, base: Color, line: Color) -> void:
	rect(img, 0, y0, w, h - y0, base)
	var row := 0
	for y in range(y0 + 4, h, 5):
		rect(img, 0, y, w, 1, line)
		var off := (row * 13) % 29
		for x in range(off, w, 29):
			rect(img, x, y - 4, 1, 4, line)
		row += 1


static func _window(img: Image, x: int, y: int, w: int, h: int, sun: bool) -> void:
	rect(img, x, y, w, h, PAPER)
	if sun:
		disc(img, x + w - 9, y + h - 6, 5, ORANGE)
		rect(img, x, y + h - 3, w, 3, GREEN_L)
	frame(img, x, y, w, h, INK)
	rect(img, x + (w >> 1), y, 1, h, INK)
	rect(img, x, y + (h >> 1), w, 1, INK)


static func _skirting(img: Image, w: int, wall_h: int, c: Color) -> void:
	rect(img, 0, wall_h, w, 2, c)
	rect(img, 0, wall_h + 2, w, 1, INK)


static func _kitchen(img: Image, w: int, h: int, wall_h: int) -> void:
	rect(img, 0, 0, w, wall_h, BONE)
	for x in range(0, w, 7):
		rect(img, x, 0, 1, wall_h, BONE_D)
	for y in range(0, wall_h, 7):
		rect(img, 0, y, w, 1, BONE_D)
	_skirting(img, w, wall_h, WOOD_D)
	_floor_checker(img, w, h, wall_h + 3, BONE_D, BONE_DD, 6)
	# Window with curtains
	_window(img, 18, 5, 38, 22, true)
	rect(img, 14, 3, 4, 27, ORANGE)
	rect(img, 56, 3, 4, 27, ORANGE)
	rect(img, 12, 3, 50, 2, INK)
	# Counter, kettle, fridge
	var cx := w - 78
	rect(img, cx, wall_h - 12, 46, 12, WOOD)
	rect(img, cx, wall_h - 12, 46, 2, WOOD_D)
	frame(img, cx, wall_h - 12, 46, 12, INK)
	rect(img, cx + 6, wall_h - 19, 6, 7, INK)
	px(img, cx + 12, wall_h - 17, INK)
	rect(img, cx + 22, wall_h - 16, 4, 4, ORANGE)
	var fx := w - 26
	rect(img, fx, 4, 20, wall_h + 10, PAPER)
	frame(img, fx, 4, 20, wall_h + 10, INK)
	rect(img, fx, 18, 20, 1, INK)
	rect(img, fx + 16, 8, 1, 7, INK)
	rect(img, fx + 16, 22, 1, 9, INK)
	rect(img, fx + 4, 8, 4, 4, ORANGE)
	rect(img, fx + 9, 9, 4, 4, GREEN_L)
	rect(img, fx + 5, 22, 4, 4, BONE_DD)
	# Clock
	disc(img, 72, 13, 6, INK)
	disc(img, 72, 13, 4, PAPER)
	rect(img, 72, 10, 1, 4, INK)
	rect(img, 72, 13, 3, 1, ORANGE)


static func _cowork(img: Image, w: int, h: int, wall_h: int) -> void:
	rect(img, 0, 0, w, wall_h, BONE_D)
	rect(img, 0, wall_h - 6, w, 6, GREEN)
	_skirting(img, w, wall_h, GREEN)
	_floor_planks(img, w, h, wall_h + 3, WOOD, WOOD_D)
	_window(img, 6, 5, 26, 18, true)
	_window(img, w - 70, 5, 26, 18, false)
	# Sign board
	var sx := w - 40
	rect(img, sx, 6, 34, 11, INK)
	text(img, sx + 3, 9, "COWORK", ORANGE)
	# Bean bag
	rect(img, 4, h - 12, 14, 8, ORANGE)
	rect(img, 6, h - 14, 10, 3, ORANGE)
	frame(img, 4, h - 12, 14, 8, ORANGE_D)


static func _loft(img: Image, w: int, h: int, wall_h: int) -> void:
	rect(img, 0, 0, w, wall_h, BRICK)
	for y in range(0, wall_h, 4):
		rect(img, 0, y, w, 1, BRICK_D)
		var off := 0 if int(y / 4.0) % 2 == 0 else 5
		for x in range(off, w, 10):
			rect(img, x, y, 1, 4, BRICK_D)
	_skirting(img, w, wall_h, INK)
	_floor_planks(img, w, h, wall_h + 3, WOOD_D, Color("#6E4526"))
	for wx: int in [8, w - 48]:
		rect(img, wx, 9, 30, 26, PAPER)
		disc(img, wx + 15, 9, 15, PAPER)
		rect(img, wx + 22, 26, 7, 9, GREEN_L)
		frame(img, wx, 9, 30, 26, INK)
		rect(img, wx + 15, 0, 1, 35, INK)
		rect(img, wx, 21, 30, 1, INK)
	# The old bakery sign, between the whiteboard (see room()) and the right window, clear of the
	# office name plate in the top left corner.
	var board_end := int(w * 0.40) + 44
	var gap := w - 48 - board_end
	if gap >= 34:
		var sx := board_end + int((gap - 30) / 2.0)
		rect(img, sx, 4, 30, 9, PAPER)
		text(img, sx + 2, 6, "BREAD", ORANGE_D)


static func _printworks(img: Image, w: int, h: int, wall_h: int) -> void:
	rect(img, 0, 0, w, wall_h, BONE_DD)
	for x in range(0, w, 24):
		rect(img, x, 0, 3, wall_h, GREEN)
	rect(img, 0, 0, w, 4, GREEN)
	_skirting(img, w, wall_h, GREEN)
	_floor_checker(img, w, h, wall_h + 3, Color("#B9AF99"), Color("#B1A68F"), 12)
	rect(img, 0, h - 5, w, 2, ORANGE)
	for i in 4:
		var wx := 10 + i * 30
		if wx + 22 > int(w * 0.38):
			break
		rect(img, wx, 8, 22, wall_h - 14, PAPER)
		for gy in range(8, wall_h - 6, 6):
			rect(img, wx, gy, 22, 1, INK)
		for gx in range(wx, wx + 23, 7):
			rect(img, gx, 8, 1, wall_h - 14, INK)
		frame(img, wx, 8, 22, wall_h - 14, INK)
	# The old press, kept as furniture
	var px0 := w - 60
	rect(img, px0, wall_h - 22, 30, 22, INK)
	disc(img, px0 + 8, wall_h - 12, 6, ORANGE)
	disc(img, px0 + 8, wall_h - 12, 2, INK)
	rect(img, px0 + 18, wall_h - 18, 9, 3, GREY)
	text(img, int(w * 0.40) + 62, 12, "PRINT", INK)
	text(img, int(w * 0.40) + 62, 18, "WORKS", ORANGE_D)


static func _tower(img: Image, w: int, h: int, wall_h: int) -> void:
	rect(img, 0, 0, w, wall_h, PAPER)
	disc(img, w - 60, 18, 10, ORANGE)
	var x := 0
	var i := 0
	while x < w:
		var bw := 10 + int(hash01(i, 7) * 18.0)
		var bh := 14 + int(hash01(i, 11) * float(wall_h - 16))
		var shade := GREEN if i % 3 == 0 else (INK_SOFT if i % 3 == 1 else GREY_D)
		rect(img, x, wall_h - bh, bw, bh, shade)
		for wy in range(wall_h - bh + 3, wall_h - 2, 4):
			for wx in range(x + 2, x + bw - 2, 4):
				if hash01(wx, wy) > 0.45:
					px(img, wx, wy, BONE)
		x += bw + 2
		i += 1
	for mx in range(0, w, 40):
		rect(img, mx, 0, 2, wall_h, INK)
	rect(img, 0, 0, w, 3, INK)
	_skirting(img, w, wall_h, INK)
	_floor_checker(img, w, h, wall_h + 3, GREEN_T, Color("#BFD1C2"), 8)


## Server rack with blinking lights: one light per server, up to 24 per rack.
static func rack(img: Image, x: int, y: int, servers: int, frame_index: int, hot: bool, alarm: bool) -> void:
	var racks := clampi(int(ceil(servers / 24.0)), 1, 3)
	for r in racks:
		var rx := x - r * 14
		var lights := clampi(servers - r * 24, 0, 24)
		# The cabinet is as tall as its servers need and stands on the floor line (y + 26).
		var h := clampi(4 + int(ceil(lights / 3.0)) * 3, 8, 26)
		var ry := y + 26 - h
		rect(img, rx, ry, 12, h, INK)
		frame(img, rx, ry, 12, h, INK_SOFT)
		for k in lights:
			var lx := rx + 2 + (k % 3) * 3
			var ly := ry + 2 + int(k / 3.0) * 3
			var on := hash01(k + r * 31, frame_index) > 0.25
			var c := GREEN_M
			if alarm and frame_index % 2 == 0:
				c = ORANGE
			elif hot:
				c = ORANGE if on else ORANGE_D
			elif not on:
				c = GREEN
			rect(img, lx, ly, 2, 1, c)


## Whiteboard with the real MRR history drawn on it.
static func whiteboard(img: Image, r: Rect2i, values: PackedFloat64Array, label_text: String) -> void:
	if r.size.x <= 0:
		return
	rect(img, r.position.x, r.position.y, r.size.x, r.size.y, PAPER)
	frame(img, r.position.x, r.position.y, r.size.x, r.size.y, INK)
	rect(img, r.position.x, r.end.y, r.size.x, 1, GREY)
	text(img, r.position.x + 3, r.position.y + 3, label_text, INK)
	var n := values.size()
	if n < 2:
		return
	var top := 0.0
	for v in values:
		top = maxf(top, v)
	if top <= 0.0:
		return
	var gx := r.position.x + 3
	var gy := r.position.y + 10
	var gw := r.size.x - 6
	var gh := r.size.y - 13
	var last_y := -1
	for i in gw:
		var idx := int(float(i) / float(maxi(1, gw - 1)) * float(n - 1))
		var yy := gy + gh - 1 - int(values[idx] / top * float(gh - 1))
		if last_y >= 0:
			var a := mini(last_y, yy)
			var b := maxi(last_y, yy)
			rect(img, gx + i, a, 1, b - a + 1, ORANGE)
		else:
			px(img, gx + i, yy, ORANGE)
		last_y = yy


## Desk positions (top-left of each cell) for n desks inside the floor rectangle.
static func desk_cells(n: int, floor_rect: Rect2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if n <= 0:
		return out
	var cols := clampi(int(floor_rect.size.x / float(CELL_W)), 1, n)
	var rows := int(ceil(n / float(cols)))
	var gw := cols * CELL_W
	var gh := rows * CELL_H
	var x0 := floor_rect.position.x + ((floor_rect.size.x - gw) >> 1)
	var y0 := floor_rect.position.y + maxi(0, (floor_rect.size.y - gh) >> 1)
	for i in n:
		var c := i % cols
		var r := int(i / float(cols))
		out.append(Vector2i(x0 + c * CELL_W + 2, y0 + r * CELL_H))
	return out
