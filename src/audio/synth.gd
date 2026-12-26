## Procedural sound: every effect and the music loop are synthesised into AudioStreamWAV buffers
## at start-up. No audio files ship with the game.
extends RefCounted

const RATE := 22050
## Every note and noise burst fades out over its last RELEASE samples (3 ms). Notes used to stop
## while still ringing, a step to silence of up to 0.096 of full scale (the alarm's square notes),
## which is heard as a click at the end of the note.
const RELEASE := 66


static func to_wav(samples: PackedFloat32Array, loop: bool = false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = RATE
	wav.stereo = false
	wav.data = data
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = samples.size()
	return wav


static func _buffer(seconds: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(seconds * RATE))
	return b


static func _note(buf: PackedFloat32Array, start: float, freq: float, length: float, amp: float, shape: String, decay: float) -> void:
	var s0 := int(start * RATE)
	# A note that would run past the end of the buffer ends with it, faded out like any other.
	var count := mini(int(length * RATE), buf.size() - s0)
	var fade_from := count - RELEASE
	var phase := 0.0
	var step := freq / RATE
	for i in count:
		var idx := s0 + i
		var t := float(i) / RATE
		# Before the release, rel is exactly 1.0: those samples are the same as they always were.
		var rel := 1.0 if i < fade_from else float(count - 1 - i) / RELEASE
		var env := exp(-t * decay) * minf(1.0, float(i) / 40.0) * rel
		var v := 0.0
		match shape:
			"square":
				v = 1.0 if phase < 0.5 else -1.0
				v *= 0.5
			"triangle":
				v = 4.0 * absf(phase - 0.5) - 1.0
			"bell":
				v = sin(TAU * phase) + 0.35 * sin(TAU * phase * 2.76) + 0.2 * sin(TAU * phase * 5.4)
				v *= 0.6
			"keys":
				v = sin(TAU * phase) + 0.25 * sin(TAU * phase * 2.0) + 0.1 * sin(TAU * phase * 3.0)
				v *= 0.7
			_:
				v = sin(TAU * phase)
		buf[idx] += v * env * amp
		phase = fmod(phase + step, 1.0)


static func _noise(buf: PackedFloat32Array, start: float, length: float, amp: float, decay: float, seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var s0 := int(start * RATE)
	var count := mini(int(length * RATE), buf.size() - s0)
	var fade_from := count - RELEASE
	var last := 0.0
	for i in count:
		var idx := s0 + i
		var t := float(i) / RATE
		var white := rng.randf_range(-1.0, 1.0)
		last = last * 0.35 + white * 0.65
		var rel := 1.0 if i < fade_from else float(count - 1 - i) / RELEASE
		buf[idx] += (white - last) * exp(-t * decay) * amp * rel


static func midi(note: int) -> float:
	return 440.0 * pow(2.0, (note - 69) / 12.0)


## A dictionary of named effects.
static func effects() -> Dictionary:
	var out := {}
	var b := _buffer(0.06)
	_note(b, 0.0, 1320.0, 0.05, 0.35, "square", 70.0)
	_noise(b, 0.0, 0.01, 0.2, 200.0, 1)
	out["click"] = to_wav(b)

	b = _buffer(0.12)
	_note(b, 0.0, 740.0, 0.1, 0.35, "sine", 45.0)
	_note(b, 0.0, 1110.0, 0.08, 0.15, "sine", 60.0)
	out["tick"] = to_wav(b)

	b = _buffer(0.5)
	for k in 6:
		_noise(b, k * 0.07 + (0.015 if k % 2 == 1 else 0.0), 0.04, 0.55, 90.0, 10 + k)
		_note(b, k * 0.07, 180.0 + k * 9.0, 0.03, 0.18, "square", 120.0)
	out["typewriter"] = to_wav(b)

	b = _buffer(0.9)
	_note(b, 0.0, midi(84), 0.8, 0.35, "bell", 5.0)
	_note(b, 0.12, midi(88), 0.75, 0.35, "bell", 5.0)
	out["cash"] = to_wav(b)

	b = _buffer(0.8)
	for k in 4:
		_note(b, k * 0.18, 660.0 if k % 2 == 0 else 880.0, 0.17, 0.32, "square", 3.0)
	out["alarm"] = to_wav(b)

	b = _buffer(0.9)
	var arp := [72, 76, 79, 84]
	for k in arp.size():
		_note(b, k * 0.09, midi(arp[k]), 0.5, 0.3, "triangle", 6.0)
	_note(b, 0.36, midi(91), 0.5, 0.18, "bell", 6.0)
	out["launch"] = to_wav(b)

	b = _buffer(0.4)
	_note(b, 0.0, midi(76), 0.18, 0.3, "triangle", 10.0)
	_note(b, 0.1, midi(83), 0.25, 0.3, "triangle", 8.0)
	out["hire"] = to_wav(b)

	b = _buffer(1.4)
	var down := [67, 63, 60, 55]
	for k in down.size():
		_note(b, k * 0.22, midi(down[k]), 0.5, 0.3, "triangle", 4.0)
	out["lose"] = to_wav(b)

	b = _buffer(1.6)
	var up := [60, 64, 67, 72, 76, 79, 84]
	for k in up.size():
		_note(b, k * 0.08, midi(up[k]), 0.7, 0.22, "triangle", 4.0)
	_note(b, 0.56, midi(84), 1.0, 0.25, "bell", 3.0)
	out["win"] = to_wav(b)

	b = _buffer(0.25)
	_noise(b, 0.0, 0.22, 0.25, 18.0, 99)
	out["paper"] = to_wav(b)
	return out


## A twenty-second office loop: soft electric-piano chords, walking bass, brushed hi-hats.
static func music() -> AudioStreamWAV:
	var bpm := 92.0
	var beat := 60.0 / bpm
	var bars := 8
	var seconds := beat * 4.0 * bars
	var b := _buffer(seconds)
	# Fmaj7 - Em7 - Dm7 - Cmaj7, twice; the second time ending on G7sus.
	var chords := [[53, 57, 60, 64], [52, 55, 59, 62], [50, 53, 57, 60], [48, 52, 55, 59],
		[53, 57, 60, 64], [52, 55, 59, 62], [50, 53, 57, 60], [55, 60, 62, 65]]
	var bass := [41, 40, 38, 36, 41, 40, 38, 43]
	for bar in bars:
		var t0 := bar * 4.0 * beat
		var chord: Array = chords[bar]
		for hit in [0.0, 1.5, 2.5]:
			for n: int in chord:
				_note(b, t0 + hit * beat, midi(n), beat * 1.4, 0.055, "keys", 2.2)
		var root: int = bass[bar]
		_note(b, t0, midi(root), beat * 1.8, 0.16, "triangle", 1.5)
		_note(b, t0 + 2.0 * beat, midi(root + 7), beat * 0.9, 0.12, "triangle", 2.0)
		_note(b, t0 + 3.0 * beat, midi(root + 5 if bar % 2 == 0 else root + 4), beat * 0.9, 0.12, "triangle", 2.0)
		for k in 8:
			_noise(b, t0 + k * beat * 0.5 + beat * 0.25, 0.05, 0.05 if k % 2 == 1 else 0.03, 60.0, bar * 16 + k)
		_note(b, t0, 58.0, 0.18, 0.18, "sine", 18.0)
		_note(b, t0 + 2.0 * beat, 58.0, 0.18, 0.14, "sine", 18.0)
	# Gentle fade at both ends of the buffer to keep the loop seamless
	var fade := int(0.01 * RATE)
	for i in fade:
		var g := float(i) / fade
		b[i] *= g
		b[b.size() - 1 - i] *= g
	return to_wav(b, true)
