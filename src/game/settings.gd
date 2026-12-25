## Player settings, kept in user://settings.cfg (a ConfigFile).
extends RefCounted

const DEFAULT_PATH := "user://settings.cfg"
const RESOLUTIONS := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)]
const WINDOW_MODES := ["Windowed", "Fullscreen", "Exclusive fullscreen"]
## Interface sizes. The screens are composed for a 1600 x 900 canvas; a size above 100% would
## shrink the canvas below that, so only smaller sizes (more room) are offered. The UI tests
## check every screen at every size listed here.
const UI_SCALES := [0.8, 0.9, 1.0]

var path := DEFAULT_PATH
var master := 0.8
var music := 0.5
var sfx := 0.8
var window_mode := 0
var resolution := Vector2i(1600, 900)
var ui_scale := 1.0
var tutorial := true
var autosave := true


func load_file() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	master = clampf(float(cfg.get_value("audio", "master", master)), 0.0, 1.0)
	music = clampf(float(cfg.get_value("audio", "music", music)), 0.0, 1.0)
	sfx = clampf(float(cfg.get_value("audio", "sfx", sfx)), 0.0, 1.0)
	window_mode = clampi(int(cfg.get_value("display", "window_mode", window_mode)), 0, WINDOW_MODES.size() - 1)
	var res: Variant = cfg.get_value("display", "resolution", resolution)
	if res is Vector2i:
		resolution = res
	ui_scale = clampf(float(cfg.get_value("display", "ui_scale", ui_scale)), float(UI_SCALES[0]), float(UI_SCALES[UI_SCALES.size() - 1]))
	tutorial = bool(cfg.get_value("game", "tutorial", tutorial))
	autosave = bool(cfg.get_value("game", "autosave", autosave))


func save_file() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", master)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "sfx", sfx)
	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("display", "resolution", resolution)
	cfg.set_value("display", "ui_scale", ui_scale)
	cfg.set_value("game", "tutorial", tutorial)
	cfg.set_value("game", "autosave", autosave)
	return cfg.save(path)


## Volume of each bus as linear 0..1 (the audio player converts to decibels).
func apply_audio() -> void:
	_set_bus("Master", master)
	_set_bus("Music", music)
	_set_bus("SFX", sfx)


func _set_bus(bus_name: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus_name)
	if idx < 0:
		return
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(linear, 0.0001)))
	AudioServer.set_bus_mute(idx, linear <= 0.001)


## Window mode and size. Skipped in headless runs and during screenshot capture, where the
## command line decides the window.
func apply_display(window: Window) -> void:
	window.content_scale_factor = ui_scale
	if DisplayServer.get_name() == "headless":
		return
	match window_mode:
		1:
			window.mode = Window.MODE_FULLSCREEN
		2:
			window.mode = Window.MODE_EXCLUSIVE_FULLSCREEN
		_:
			window.mode = Window.MODE_WINDOWED
			var screen := DisplayServer.screen_get_usable_rect(window.current_screen)
			var target := Vector2i(mini(resolution.x, screen.size.x), mini(resolution.y, screen.size.y))
			if window.size != target:
				window.size = target
				window.position = screen.position + (screen.size - target) / 2
