## The synthesised sound, checked in numbers: no clipping, no DC offset, a music loop without a seam,
## and no click where a note or a noise burst stops.
extends RefCounted

const Synth := preload("res://src/audio/synth.gd")

## The 16-bit value to_wav() writes for full scale (1.0).
const FULL := 32000.0
## Headroom: no effect and no part of the music may come closer to full scale than this.
const PEAK_LIMIT := 0.9
const DC_LIMIT := 0.005
## Below this a step to silence is inaudible (about -60 dB). The ends measured before the fix were
## 0.003 to 0.096 of full scale.
const SILENT := 0.001
const EFFECTS := ["click", "tick", "typewriter", "cash", "alarm", "launch", "hire", "lose", "win", "paper"]

var t


func test_effects_do_not_clip_and_have_no_dc_offset() -> void:
	var fx: Dictionary = Synth.effects()
	t.eq(fx.size(), EFFECTS.size(), "every effect is synthesised, and no others")
	for effect: String in EFFECTS:
		t.check(fx.has(effect), "effect %s is synthesised" % effect)
		if not fx.has(effect):
			continue
		var wav: AudioStreamWAV = fx[effect]
		var m := _measure(wav)
		t.eq(m["clamped"], 0, "%s: no sample clipped at full scale" % effect)
		t.check(m["peak"] <= PEAK_LIMIT, "%s: peak %.3f of full scale leaves headroom" % [effect, m["peak"]])
		t.check(absf(m["dc"]) < DC_LIMIT, "%s: DC offset %.5f of full scale is below %.3f" % [effect, m["dc"], DC_LIMIT])
		t.eq(wav.loop_mode, AudioStreamWAV.LOOP_DISABLED, "%s plays once" % effect)
		t.eq(m["last"], 0, "%s ends in silence" % effect)


func test_music_loops_without_a_seam() -> void:
	var music: AudioStreamWAV = Synth.music()
	var m := _measure(music)
	t.eq(music.loop_mode, AudioStreamWAV.LOOP_FORWARD, "the music loops")
	t.eq(music.loop_begin, 0, "the loop starts at the first sample")
	t.eq(music.loop_end, m["samples"], "the loop ends at the last sample")
	t.eq(m["clamped"], 0, "music: no sample clipped at full scale")
	t.check(m["peak"] <= PEAK_LIMIT, "music: peak %.3f of full scale leaves headroom" % m["peak"])
	t.check(absf(m["dc"]) < DC_LIMIT, "music: DC offset %.5f of full scale is below %.3f" % [m["dc"], DC_LIMIT])
	# Where the loop wraps, the last sample is followed by the first: both are near silence.
	t.check(absf(m["first"]) / FULL < SILENT and absf(m["last"]) / FULL < SILENT,
		"music: the loop's ends are silent (first %d, last %d)" % [m["first"], m["last"]])
	t.check(absf(m["last"] - m["first"]) / FULL < SILENT, "music: no step where the loop wraps")


func test_every_note_and_noise_burst_ends_in_silence() -> void:
	# Each note shape, with a length and decay the effects and the music use.
	var notes := [
		["alarm square", 660.0, 0.17, 0.32, "square", 3.0],
		["hire triangle", 987.8, 0.25, 0.3, "triangle", 8.0],
		["lose triangle", 392.0, 0.5, 0.3, "triangle", 4.0],
		["win bell", 1046.5, 1.0, 0.25, "bell", 3.0],
		["music keys", 349.2, 0.913, 0.055, "keys", 2.2],
		["music bass", 130.8, 0.587, 0.12, "triangle", 2.0],
		["music kick", 58.0, 0.18, 0.18, "sine", 18.0],
	]
	for n: Array in notes:
		var length: float = n[2]
		var count := int(length * Synth.RATE)
		var b := PackedFloat32Array()
		b.resize(count + 50)
		Synth._note(b, 0.0, n[1], length, n[3], n[4], n[5])
		t.check(_loudest(b, 0, count) > 0.01, "%s: the note sounds" % n[0])
		t.check(absf(b[count - 1]) < SILENT,
			"%s: the note fades out before it stops (last sample %.4f of full scale, then silence)" % [n[0], absf(b[count - 1])])
		t.eq(_loudest(b, count, b.size()), 0.0, "%s: nothing after the note" % n[0])
	# Noise bursts: the typewriter's keys, the music's hi-hat and the paper rustle.
	var bursts := [["typewriter key", 0.04, 0.55, 90.0, 10], ["hi-hat", 0.05, 0.05, 60.0, 7], ["paper", 0.22, 0.25, 18.0, 99]]
	for n: Array in bursts:
		var length: float = n[1]
		var count := int(length * Synth.RATE)
		var b := PackedFloat32Array()
		b.resize(count + 50)
		Synth._noise(b, 0.0, length, n[2], n[3], n[4])
		t.check(_loudest(b, 0, count) > 0.01, "%s: the burst sounds" % n[0])
		t.check(absf(b[count - 1]) < SILENT,
			"%s: the burst fades out before it stops (last sample %.4f of full scale)" % [n[0], absf(b[count - 1])])
	# A note longer than the buffer it is written into stops at the buffer's end: faded there too.
	var short := PackedFloat32Array()
	short.resize(int(0.1 * Synth.RATE))
	Synth._note(short, 0.0, 440.0, 0.5, 0.3, "triangle", 1.0)
	t.check(absf(short[short.size() - 1]) < SILENT,
		"a note cut by the end of its buffer fades out there (last sample %.4f of full scale)" % absf(short[short.size() - 1]))


## Samples, peak and DC offset (as fractions of full scale), clipped samples, and the first and last
## 16-bit values of a synthesised stream.
func _measure(wav: AudioStreamWAV) -> Dictionary:
	var data := wav.data
	var n := data.size() >> 1  # two bytes a sample
	var peak := 0
	var clamped := 0
	var total := 0.0
	for i in n:
		var v := data.decode_s16(i * 2)
		peak = maxi(peak, absi(v))
		if absi(v) >= int(FULL):
			clamped += 1
		total += v
	return {
		"samples": n,
		"peak": peak / FULL,
		"clamped": clamped,
		"dc": total / maxi(n, 1) / FULL,
		"first": data.decode_s16(0) if n > 0 else 0,
		"last": data.decode_s16((n - 1) * 2) if n > 0 else 0,
	}


func _loudest(b: PackedFloat32Array, from: int, to: int) -> float:
	var loudest := 0.0
	for i in range(from, to):
		loudest = maxf(loudest, absf(b[i]))
	return loudest
