extends Node

var _players: Array[AudioStreamPlayer] = []
var _streams: Dictionary = {}


func _ready() -> void:
	for i in range(4):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_players.append(p)

	_streams["blip"] = _make_tone([520.0, 660.0], 0.055, 0.35, false)
	_streams["task"] = _make_tone([440.0, 554.37, 659.25], 0.08, 0.45, false)
	_streams["coin"] = _make_tone([587.33, 783.99, 1046.5], 0.10, 0.50, false)
	_streams["splash"] = _make_tone([240.0, 180.0, 140.0], 0.09, 0.40, true)
	_streams["catch"] = _make_tone([698.46, 880.0], 0.05, 0.40, false)


func play(sound_name: String) -> void:
	if not _streams.has(sound_name):
		return
	for p in _players:
		if not p.playing:
			p.stream = _streams[sound_name]
			p.play()
			return
	_players[0].stream = _streams[sound_name]
	_players[0].play()


func _make_tone(freqs: Array, note_len: float, amp: float, add_noise: bool) -> AudioStreamWAV:
	var rate := 22050
	var samples_per_note := int(float(rate) * note_len)
	var total_samples := samples_per_note * freqs.size()
	var buf := PackedByteArray()
	buf.resize(total_samples * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	var phase := 0.0

	for i in range(total_samples):
		var note_idx := mini(i / samples_per_note, freqs.size() - 1)
		var local_t := float(i % samples_per_note) / float(samples_per_note)
		var env := (1.0 - local_t) * minf(local_t * 14.0, 1.0)
		var freq := float(freqs[note_idx])
		phase += TAU * freq / float(rate)
		var sig := sin(phase) * 0.75 + sin(phase * 2.0) * 0.25
		if add_noise:
			sig = sig * 0.35 + rng.randf_range(-1.0, 1.0) * 0.65
		var val := clampi(int(sig * env * amp * 32767.0), -32767, 32767)
		buf.encode_s16(i * 2, val)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.stereo = false
	wav.data = buf
	return wav
