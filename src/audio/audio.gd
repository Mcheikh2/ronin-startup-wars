## Plays the synthesised effects on the SFX bus and the music loop on the Music bus.
## The buses are created here, so the project needs no bus layout file.
extends Node

const Synth := preload("res://src/audio/synth.gd")

var _fx := {}
var _players: Array[AudioStreamPlayer] = []
var _next := 0
var _music: AudioStreamPlayer
var _thread: Thread
var _music_stream: AudioStreamWAV


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	ensure_buses()
	_fx = Synth.effects()
	for i in 6:
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_players.append(p)
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.volume_db = -4.0
	add_child(_music)
	# The music loop takes a moment to synthesise; do it off the main thread. Headless runs
	# (tests, benchmarks) have no audio output, so they skip it.
	if DisplayServer.get_name() != "headless":
		_thread = Thread.new()
		_thread.start(_build_music)


static func ensure_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			AudioServer.add_bus()
			var idx := AudioServer.bus_count - 1
			AudioServer.set_bus_name(idx, bus_name)
			AudioServer.set_bus_send(idx, "Master")


func _build_music() -> void:
	var stream := Synth.music()
	call_deferred("_music_ready", stream)


func _music_ready(stream: AudioStreamWAV) -> void:
	_music_stream = stream
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
	_music.stream = stream
	_music.play()


func play(effect: String) -> void:
	if not _fx.has(effect):
		return
	var p := _players[_next]
	_next = (_next + 1) % _players.size()
	p.stream = _fx[effect]
	p.play()


func has_music() -> bool:
	return _music_stream != null


## Stops every sound. The audio server lets go of a stopped sound a few mix steps later, so call
## this a moment before quitting.
func stop_all() -> void:
	for p in _players:
		p.stop()
	if _music != null:
		_music.stop()


func _exit_tree() -> void:
	stop_all()
	if _thread != null and _thread.is_started():
		_thread.wait_to_finish()
