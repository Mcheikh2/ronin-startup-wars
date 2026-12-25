## Small flat icons drawn into Images (no icon files ship with the game).
extends RefCounted

const P := preload("res://src/ui/palette.gd")

static var _cache := {}


## 0 pause, 1 play, 2 fast, 3 fastest.
static func speed(kind: int) -> ImageTexture:
	var key := "speed%d" % kind
	if _cache.has(key):
		return _cache[key]
	var img := Image.create(26, 16, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	if kind == 0:
		img.fill_rect(Rect2i(7, 1, 4, 14), P.INK)
		img.fill_rect(Rect2i(15, 1, 4, 14), P.INK)
	else:
		var count := kind
		var w := 8
		var total := count * w
		var x0 := (26 - total) >> 1
		for c in count:
			for row in 16:
				var half := absi(row - 7) if row < 8 else absi(row - 8)
				var span := w - int(half * w / 8.0)
				if span > 0:
					img.fill_rect(Rect2i(x0 + c * w, row, span, 1), P.INK)
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
