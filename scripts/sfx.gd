extends Node

var current_speaker_id: String = ""

var _sfx_players: Array[AudioStreamPlayer] = []
var _step_player: AudioStreamPlayer
var _voice_player: AudioStreamPlayer
var _work_player: AudioStreamPlayer
var _ambience_player: AudioStreamPlayer

var _voice_bus_idx: int = -1
var _vo_elapsed: float = 0.0
var _streams: Dictionary = {}
var _step_banks: Dictionary = {}
var _vo_cache: Dictionary = {}
var _last_step_idx: int = -1


func _ready() -> void:
	_voice_bus_idx = AudioServer.get_bus_index("Voice")
	if _voice_bus_idx == -1:
		AudioServer.add_bus()
		_voice_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_voice_bus_idx, "Voice")
		AudioServer.set_bus_send(_voice_bus_idx, "Master")

	for i in range(4):
		var p := AudioStreamPlayer.new()
		p.volume_db = -8.0
		add_child(p)
		_sfx_players.append(p)

	_step_player = AudioStreamPlayer.new()
	_step_player.volume_db = -6.5
	add_child(_step_player)

	_voice_player = AudioStreamPlayer.new()
	_voice_player.volume_db = -1.5
	_voice_player.bus = "Voice"
	_voice_player.finished.connect(_on_voice_finished)
	add_child(_voice_player)

	_work_player = AudioStreamPlayer.new()
	_work_player.volume_db = -4.5
	add_child(_work_player)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.volume_db = -15.5
	add_child(_ambience_player)

	_step_banks["wood"] = _load_bank("res://assets/audio/step_wood_%d.wav", 4)
	_step_banks["grass"] = _load_bank("res://assets/audio/step_grass_%d.wav", 4)
	_step_banks["dirt"] = _load_bank("res://assets/audio/step_dirt_%d.wav", 4)
	_step_banks["water"] = _load_bank("res://assets/audio/step_water_%d.wav", 3)

	_streams["blip"] = _make_tone([520.0, 660.0], 0.04, 0.22, false)
	_streams["task"] = _make_tone([440.0, 554.37, 659.25], 0.08, 0.42, false)
	_streams["coin"] = _make_tone([587.33, 783.99, 1046.5], 0.10, 0.48, false)
	_streams["splash"] = _step_banks["water"][0] if not (_step_banks["water"] as Array).is_empty() else _make_tone([200.0, 140.0], 0.1, 0.4, true)
	_streams["catch"] = _make_tone([698.46, 880.0], 0.05, 0.38, false)

	for extra_wav in ["work_mold", "work_plant", "work_water", "work_wheat", "hurt", "heal"]:
		var wpath := "res://assets/audio/%s.wav" % extra_wav
		if ResourceLoader.exists(wpath):
			_streams[extra_wav] = load(wpath)

	if ResourceLoader.exists("res://assets/audio/ambience_summer.wav"):
		_ambience_player.stream = load("res://assets/audio/ambience_summer.wav")
		_ambience_player.play()


func _process(delta: float) -> void:
	if is_vo_playing():
		_vo_elapsed += delta
	elif current_speaker_id != "":
		current_speaker_id = ""


func _on_voice_finished() -> void:
	current_speaker_id = ""


func _infer_speaker(vo_id: String) -> String:
	if vo_id.begins_with("vanya_"):
		return "vanya"
	if vo_id.begins_with("lena_"):
		return "lena"
	if vo_id.begins_with("seller_"):
		return "seller"
	if vo_id.begins_with("kolya_") or vo_id.begins_with("friends_kolya"):
		return "kolya"
	return "misha"


func play_vo(vo_id: String, speaker_id: String = "") -> float:
	stop_voice()
	if vo_id == "":
		return 0.0
	if not _vo_cache.has(vo_id):
		var path := "res://assets/audio/vo/%s.ogg" % vo_id
		if not ResourceLoader.exists(path):
			return 0.0
		_vo_cache[vo_id] = load(path)
	var stream := _vo_cache[vo_id] as AudioStream
	if stream == null:
		return 0.0

	current_speaker_id = speaker_id if speaker_id != "" else _infer_speaker(vo_id)
	_vo_elapsed = 0.0
	_voice_player.stream = stream
	_voice_player.pitch_scale = 1.0
	_voice_player.play()
	return stream.get_length()


func play_work_sound(work_key: String) -> void:
	stop_work_sound()
	if _streams.has(work_key):
		_work_player.stream = _streams[work_key]
		_work_player.play()


func stop_work_sound() -> void:
	if _work_player and _work_player.playing:
		_work_player.stop()


func get_voice_mouth_open() -> float:
	if not is_vo_playing():
		return 0.0

	var syll := 0.55 + 0.45 * sin(_vo_elapsed * 17.5) * cos(_vo_elapsed * 7.2)
	if _voice_bus_idx >= 0:
		var db := AudioServer.get_bus_peak_volume_left_db(_voice_bus_idx, 0)
		if db > -75.0:
			var env := clampf(inverse_lerp(-40.0, -7.0, db), 0.0, 1.0)
			return clampf(env * (0.45 + 0.65 * syll), 0.0, 1.0)

	return clampf(syll, 0.08, 0.95)


func is_vo_playing() -> bool:
	return _voice_player != null and _voice_player.playing


func stop_voice() -> void:
	current_speaker_id = ""
	if _voice_player and _voice_player.playing:
		_voice_player.stop()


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
