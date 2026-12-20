class_name SoundBank
extends RefCounted
## Generates lightweight procedural AudioStreamWAV SFX and chill looping background music
## so audio works out-of-the-box without external asset files.

const SAMPLE_RATE := 22050
const GUARD_FRAMES := 16
const PAD_FREQS: Array[float] = [261.63, 293.66, 329.63, 392.00, 440.00, 523.25]


static func build_all() -> Dictionary:
	var bank := {
		&"tap": _make_chirp(560.0, 740.0, 0.065, 0.32),
		&"undo": _make_chirp(440.0, 290.0, 0.07, 0.26),
		&"hint": _make_soft_ding(698.46, 0.16, 0.14),
		&"wrong": _make_chirp(235.0, 145.0, 0.22, 0.34),
		&"boss": _make_chime([440.0, 554.37, 659.25], 0.11, 0.30),
		&"win_fanfare": _make_chime([523.25, 659.25, 783.99, 1046.5], 0.11, 0.32),
		&"firework_pop": _make_cheerful_popup(),
		&"voice_cue": _make_chime([659.25, 880.0], 0.09, 0.24),
		&"chill_bgm": _make_chill_bgm_loop(),
	}
	var notes := build_pad_note_streams()
	for i: int in range(notes.size()):
		bank[StringName("pad_%d" % i)] = notes[i]
	return bank


static func build_pad_note_streams() -> Array[AudioStreamWAV]:
	var streams: Array[AudioStreamWAV] = []
	for freq: float in PAD_FREQS:
		streams.append(_make_soft_ding(freq, 0.28, 0.30))
	return streams


static func _make_soft_ding(freq: float, duration: float, volume: float) -> AudioStreamWAV:
	var count := maxi(1, int(SAMPLE_RATE * duration))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	for i: int in range(count):
		var t := float(i) / float(count)
		var attack := clampf(float(i) / 300.0, 0.0, 1.0)
		var decay := pow(1.0 - t, 2.4)
		var sample := clampf(sin(TAU * freq * (float(i) / float(SAMPLE_RATE))) * attack * decay * volume, -1.0, 1.0)
		pcm.encode_s16(i * 2, roundi(sample * 32767.0))
	return _wrap_wav(pcm)


static func _make_chirp(freq_start: float, freq_end: float, duration: float, volume: float) -> AudioStreamWAV:
	var count := maxi(1, int(SAMPLE_RATE * duration))
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var phase := 0.0
	for i: int in range(count):
		var t := float(i) / float(count)
		var freq := lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(t * PI) * (1.0 - t * 0.3)
		var sample := clampf(sin(phase) * env * volume, -1.0, 1.0)
		pcm.encode_s16(i * 2, roundi(sample * 32767.0))
	return _wrap_wav(pcm)


static func _make_chime(notes: Array[float], note_sec: float, volume: float) -> AudioStreamWAV:
	var per_note := maxi(1, int(SAMPLE_RATE * note_sec))
	var tail := maxi(1, int(SAMPLE_RATE * 0.14))
	var total := per_note * notes.size() + tail
	var pcm := PackedByteArray()
	pcm.resize(total * 2)

	for n_idx: int in range(notes.size()):
		var freq: float = notes[n_idx]
		var start_i := n_idx * per_note
		var dur_i := per_note + tail
		for k: int in range(dur_i):
			var idx := start_i + k
			if idx >= total:
				break
			var local_t := float(k) / float(dur_i)
			var attack := clampf(float(k) / 140.0, 0.0, 1.0)
			var decay := pow(1.0 - local_t, 1.8)
			var wave := sin(TAU * freq * (float(k) / float(SAMPLE_RATE)))
			var overtone := 0.25 * sin(TAU * freq * 2.0 * (float(k) / float(SAMPLE_RATE)))
			var existing := float(pcm.decode_s16(idx * 2)) / 32767.0
			var mixed := clampf(existing + (wave + overtone) * attack * decay * volume, -1.0, 1.0)
			pcm.encode_s16(idx * 2, roundi(mixed * 32767.0))
	return _wrap_wav(pcm)


static func _make_cheerful_popup() -> AudioStreamWAV:
	# Playful bubble pop (380Hz -> 980Hz) layered with a bright sparkle triad
	var total := int(SAMPLE_RATE * 0.34)
	var pcm := PackedByteArray()
	pcm.resize(total * 2)

	var pop_len := int(SAMPLE_RATE * 0.055)
	var phase := 0.0
	for i: int in range(pop_len):
		var t := float(i) / float(pop_len)
		var freq := lerpf(380.0, 1020.0, t * t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env := sin(t * PI)
		var sample := clampf(sin(phase) * env * 0.34, -1.0, 1.0)
		pcm.encode_s16(i * 2, roundi(sample * 32767.0))

	var sparkles: Array[float] = [1046.5, 1318.5, 1567.98, 2093.0]
	var step := int(SAMPLE_RATE * 0.045)
	var note_dur := int(SAMPLE_RATE * 0.16)
	for s_idx: int in range(sparkles.size()):
		var freq: float = sparkles[s_idx]
		var start_i := int(SAMPLE_RATE * 0.03) + s_idx * step
		for k: int in range(note_dur):
			var idx := start_i + k
			if idx >= total:
				break
			var local_t := float(k) / float(note_dur)
			var attack := clampf(float(k) / 80.0, 0.0, 1.0)
			var decay := pow(1.0 - local_t, 2.2)
			var wave := sin(TAU * freq * (float(k) / float(SAMPLE_RATE)))
			var existing := float(pcm.decode_s16(idx * 2)) / 32767.0
			var mixed := clampf(existing + wave * attack * decay * 0.20, -1.0, 1.0)
			pcm.encode_s16(idx * 2, roundi(mixed * 32767.0))
	return _wrap_wav(pcm)


static func _make_chill_bgm_loop() -> AudioStreamWAV:
	# 4-bar cozy marimba & warm pad progression (Cmaj7 -> Am7 -> Fmaj7 -> G6) over 8.0 seconds.
	var total_sec := 8.0
	var total := int(SAMPLE_RATE * total_sec)
	var pcm := PackedByteArray()
	pcm.resize(total * 2)

	var bar_sec := 2.0
	var bar_samples := int(SAMPLE_RATE * bar_sec)
	var chords: Array[Array] = [
		[261.63, 329.63, 392.00, 493.88], # Cmaj7
		[220.00, 261.63, 329.63, 392.00], # Am7
		[174.61, 220.00, 261.63, 329.63], # Fmaj7
		[196.00, 246.94, 293.66, 329.63], # G6
	]
	# Gentle kalimba/marimba melody (16 half-second steps across 4 bars)
	var melody: Array[float] = [
		523.25, 659.25, 783.99, 659.25,
		523.25, 587.33, 659.25, 0.0,
		440.00, 523.25, 659.25, 523.25,
		587.33, 493.88, 392.00, 0.0,
	]

	for b: int in range(4):
		var b_start := b * bar_samples
		var notes: Array = chords[b]
		for k: int in range(bar_samples):
			var idx := b_start + k
			if idx >= total:
				break
			var bt := float(k) / float(bar_samples)
			var pad_env := sin(bt * PI)
			var sec_t := float(k) / float(SAMPLE_RATE)
			var chord_sum := 0.0
			for f_val: Variant in notes:
				chord_sum += sin(TAU * float(f_val) * sec_t)
			var pad := (chord_sum / float(notes.size())) * pad_env * 0.13
			var existing := float(pcm.decode_s16(idx * 2)) / 32767.0
			pcm.encode_s16(idx * 2, roundi(clampf(existing + pad, -1.0, 1.0) * 32767.0))

	var step_samples := int(SAMPLE_RATE * 0.5)
	var pluck_len := int(SAMPLE_RATE * 0.45)
	for m_idx: int in range(melody.size()):
		var freq: float = melody[m_idx]
		if freq <= 0.0:
			continue
		var m_start := m_idx * step_samples
		for k: int in range(pluck_len):
			var idx := m_start + k
			if idx >= total:
				break
			var lt := float(k) / float(pluck_len)
			var attack := clampf(float(k) / 110.0, 0.0, 1.0)
			var decay := pow(1.0 - lt, 2.0)
			var wave := sin(TAU * freq * (float(k) / float(SAMPLE_RATE)))
			var existing := float(pcm.decode_s16(idx * 2)) / 32767.0
			var mixed := clampf(existing + wave * attack * decay * 0.14, -1.0, 1.0)
			pcm.encode_s16(idx * 2, roundi(mixed * 32767.0))

	# Append seamless wrap-around guard frames so cubic resamplers never read past buffer end.
	pcm.resize((total + GUARD_FRAMES) * 2)
	for g: int in range(GUARD_FRAMES):
		var src_sample := pcm.decode_s16(g * 2)
		pcm.encode_s16((total + g) * 2, src_sample)

	var wav := _wrap_wav(pcm, false)
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = total - 1
	return wav


static func _wrap_wav(pcm: PackedByteArray, add_guard_tail: bool = true) -> AudioStreamWAV:
	var final_pcm := pcm
	if add_guard_tail:
		var base_len := pcm.size()
		final_pcm = pcm.duplicate()
		final_pcm.resize(base_len + GUARD_FRAMES * 2)
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = final_pcm
	return wav
