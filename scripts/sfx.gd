extends Node

var _sfx_players: Array[AudioStreamPlayer] = []
var _step_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer

var _streams: Dictionary = {}
var _step_banks: Dictionary = {}
var _voice_banks: Dictionary = {}
var _last_step_idx: int = -1
var _last_voice_idx: int = -1


func _ready() -> void:
	for i in range(4):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_sfx_players.append(p)

	_step_player = AudioStreamPlayer.new()
	_step_player.volume_db = -6.5
	add_child(_step_player)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.volume_db = -7.5
	add_child(_voice_player)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.volume_db = -14.5
	add_child(_ambience_player)

	# Load realistic WAV footstep banks
	_step_banks["wood"] = _load_bank("res://assets/audio/step_wood_%d.wav", 4)
	_step_banks["grass"] = _load_bank("res://assets/audio/step_grass_%d.wav", 4)
	_step_banks["dirt"] = _load_bank("res://assets/audio/step_dirt_%d.wav", 4)
	_step_banks["water"] = _load_bank("res://assets/audio/step_water_%d.wav", 3)

	# Load realistic vocal-formant character speech banks
	_voice_banks["misha"] = _load_bank("res://assets/audio/voice_misha_%d.wav", 6)
	_voice_banks["vanya"] = _load_bank("res://assets/audio/voice_vanya_%d.wav", 6)
	_voice_banks["lena"] = _load_bank("res://assets/audio/voice_lena_%d.wav", 6)
	_voice_banks["seller"] = _load_bank("res://assets/audio/voice_seller_%d.wav", 6)

	# Synthesized UI & reward chimes
	_streams["blip"] = _make_tone([520.0, 660.0], 0.045, 0.28, false)
	_streams["task"] = _make_tone([440.0, 554.37, 659.25], 0.08, 0.42, false)
	_streams["coin"] = _make_tone([587.33, 783.99, 1046.5], 0.10, 0.48, false)
	_streams["splash"] = _step_banks["water"][0] if not (_step_banks["water"] as Array).is_empty() else _make_tone([200.0, 140.0], 0.1, 0.4, true)
	_streams["catch"] = _make_tone([698.46, 880.0], 0.05, 0.38, false)

	if ResourceLoader.exists("res://assets/audio/ambience_summer.wav"):
		_ambience_player.stream = load("res://assets/audio/ambience_summer.wav")
		_ambience_player.play()


func _load_bank(pattern: String, count: int) -> Array[AudioStream]:
	var arr: Array[AudioStream] = []
	for i in range(count):
		var path := pattern % i
		if ResourceLoader.exists(path):
			var st := load(path) as AudioStream
			if st:
				arr.append(st)
	return arr


func play_footstep(surface: String, sprinting: bool = false) -> void:
	var bank: Array = _step_banks.get(surface, _step_banks.get("grass", []))
	if bank.is_empty():
		return
	var idx := randi() % bank.size()
	if bank.size() > 1 and idx == _last_step_idx:
		idx = (idx + 1) % bank.size()
	_last_step_idx = idx

	_step_player.stream = bank[idx]
	_step_player.pitch_scale = randf_range(0.94, 1.10) * (1.06 if sprinting else 1.0)
	_step_player.volume_db = -4.5 if sprinting else -7.0
	_step_player.play()


func play_voice(voice_id: String) -> void:
	var bank: Array = _voice_banks.get(voice_id, [])
	if bank.is_empty():
		return
	if _voice_player.playing:
		return
	var idx := randi() % bank.size()
	if bank.size() > 1 and idx == _last_voice_idx:
		idx = (idx + 1) % bank.size()
	_last_voice_idx = idx

	_voice_player.stream = bank[idx]
	_voice_player.pitch_scale = randf_range(0.94, 1.07)
	_voice_player.play()


func stop_voice() -> void:
	if _voice_player and _voice_player.playing:
		_voice_player.stop()


func play(sound_name: String) -> void:
	if not _streams.has(sound_name):
		return
	for p in _sfx_players:
		if not p.playing:
			p.stream = _streams[sound_name]
			p.play()
			return
	_sfx_players[0].stream = _streams[sound_name]
	_sfx_players[0].play()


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
