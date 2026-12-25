## The founder at the kitchen table, typing, with a robot helper: pixel art drawn from code and
## scaled up with nearest filtering. The menu shows a fixed founder; the setup screen shows the
## founder the chosen seed will make.
extends Control

const T := preload("res://src/sim/tuning.gd")
const PX := preload("res://src/ui/pixel_art.gd")

const W := 64
const H := 40

var looks := 4127
var trait_id: int = T.Trait.NIGHT_OWL
## Founders wear ink in the office. On an ink background that hides the body, so the menu turns it off.
var ink_shirt := true
## Where the picture sits across the control: 0.0 left, 1.0 right. It always rests on the bottom.
var align := 1.0
var max_scale := 8
var _frame := 0
var _accum := 0.0
var _tex: ImageTexture


func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_render()


func set_person(new_looks: int, new_trait: int) -> void:
	looks = new_looks
	trait_id = new_trait
	_render()


func _process(delta: float) -> void:
	_accum += delta
	if _accum > 0.22:
		_accum = 0.0
		_frame += 1
		_render()


func _render() -> void:
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	PX.blit(img, PX.plant(true), 2, 20)
	PX.blit(img, PX.chair(), 25, 18)
	var typing := 1 + _frame % 2 if _frame % 5 != 0 else 0
	PX.blit(img, PX.person(looks, T.ROLE_ENGINEER, trait_id, ink_shirt, typing, false), 24, 12)
	PX.rect(img, 10, 26, 44, 3, PX.WOOD)
	PX.rect(img, 10, 29, 44, 1, PX.WOOD_D)
	PX.rect(img, 13, 29, 3, 11, PX.WOOD_D)
	PX.rect(img, 48, 29, 3, 11, PX.WOOD_D)
	PX.blit(img, PX.laptop(), 18, 21)
	PX.rect(img, 40, 23, 3, 3, PX.PAPER)
	PX.px(img, 43, 24, PX.PAPER)
	PX.blit(img, PX.robot(1, _frame % 3 == 0), 46, 13 + int(_frame / 2.0) % 2)
	if _tex == null:
		_tex = ImageTexture.create_from_image(img)
	else:
		_tex.update(img)
	queue_redraw()


func _draw() -> void:
	if _tex == null:
		return
	var s := clampf(floorf(minf(size.x / W, size.y / H)), 1.0, float(max_scale))
	var w := Vector2(W, H) * s
	draw_texture_rect(_tex, Rect2(Vector2(floorf((size.x - w.x) * align), size.y - w.y), w), false)
