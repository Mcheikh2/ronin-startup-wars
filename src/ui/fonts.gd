## Font cuts made from the two bundled variable fonts (both SIL OFL 1.1, see THIRD_PARTY_NOTICES.md).
## Archivo carries the poster headlines (heavy, condensed); Space Grotesk carries text and numbers.
## Variation axes are set with OpenType tags as integers: Godot ignores the string keys "wght"/"wdth".
extends RefCounted

const ARCHIVO_PATH := "res://assets/fonts/Archivo-Variable.ttf"
const GROTESK_PATH := "res://assets/fonts/SpaceGrotesk-Variable.ttf"

static var _files := {}
static var _cache := {}


static func _file(path: String) -> Font:
	if not _files.has(path):
		var f: Font = load(path)
		if f == null:
			var ff := FontFile.new()
			ff.load_dynamic_font(path)
			f = ff
		_files[path] = f
	return _files[path]


static func _cut(path: String, weight: int, width: int, spacing: int) -> FontVariation:
	var key := "%s|%d|%d|%d" % [path, weight, width, spacing]
	if _cache.has(key):
		return _cache[key]
	var ts := TextServerManager.get_primary_interface()
	var fv := FontVariation.new()
	fv.base_font = _file(path)
	var axes := {ts.name_to_tag("wght"): weight}
	if path == ARCHIVO_PATH:
		axes[ts.name_to_tag("wdth")] = width
	fv.variation_opentype = axes
	fv.spacing_glyph = spacing
	_cache[key] = fv
	return fv


## Huge condensed poster type: titles, mastheads, giant numbers.
static func display() -> FontVariation:
	return _cut(ARCHIVO_PATH, 900, 62, 0)


## Headlines and panel titles.
static func head() -> FontVariation:
	return _cut(ARCHIVO_PATH, 800, 75, 0)


## Small spaced capitals for labels above values.
static func caps() -> FontVariation:
	return _cut(ARCHIVO_PATH, 700, 100, 1)


## Buttons and tabs.
static func button() -> FontVariation:
	return _cut(ARCHIVO_PATH, 700, 88, 0)


static func body() -> FontVariation:
	return _cut(GROTESK_PATH, 400, 100, 0)


static func body_medium() -> FontVariation:
	return _cut(GROTESK_PATH, 500, 100, 0)


## Figures: cash, MRR, counters.
static func num() -> FontVariation:
	return _cut(GROTESK_PATH, 700, 100, 0)
