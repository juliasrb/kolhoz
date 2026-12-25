extends Node3D

@export var character_id: String = "vanya"
@export var track_player: bool = true

var mouth_open_amount: float = 0.0

var _sfx: Node = null
var _player: Node3D = null
var _neck: Node3D = null
var _torso: Node3D = null
var _mouth_cavity: Node3D = null
var _upper_lip: Node3D = null
var _lower_lip: Node3D = null
var _eyelid_l: Node3D = null
var _eyelid_r: Node3D = null
var _brow_l: Node3D = null
var _brow_r: Node3D = null

var _upper_lip_base_y: float = 0.0
var _lower_lip_base_y: float = 0.0
var _brow_base_y: float = 0.0
var _torso_base_y: float = 0.0

var _time: float = 0.0
var _blink_timer: float = 2.5
var _blink_phase: float = -1.0


func _ready() -> void:
	_time = float(character_id.hash() % 100) * 0.13
	_blink_timer = randf_range(1.8, 4.2)

	_neck = find_child("NeckPivot", true, false) as Node3D
	_torso = find_child("TorsoPivot", true, false) as Node3D
	_mouth_cavity = find_child("MouthCavity", true, false) as Node3D
	_upper_lip = find_child("UpperLip", true, false) as Node3D
	_lower_lip = find_child("LowerLip", true, false) as Node3D
	_eyelid_l = find_child("EyelidLeft", true, false) as Node3D
	_eyelid_r = find_child("EyelidRight", true, false) as Node3D
	_brow_l = find_child("BrowLeft", true, false) as Node3D
	_brow_r = find_child("BrowRight", true, false) as Node3D

	if _upper_lip:
		_upper_lip_base_y = _upper_lip.position.y
	if _lower_lip:
		_lower_lip_base_y = _lower_lip.position.y
	if _brow_l:
		_brow_base_y = _brow_l.position.y
	if _torso:
		_torso_base_y = _torso.position.y


func _resolve_scene_refs() -> void:
	if _sfx == null and get_tree() and get_tree().current_scene:
		_sfx = get_tree().current_scene.get_node_or_null("SFX")
	elif _sfx == null and get_tree() and get_tree().root.has_node("Main/SFX"):
		_sfx = get_tree().root.get_node("Main/SFX")

	if _player == null and get_tree() and get_tree().current_scene:
		_player = get_tree().current_scene.get_node_or_null("Player") as Node3D
	elif _player == null and get_tree() and get_tree().root.has_node("Main/Player"):
		_player = get_tree().root.get_node("Main/Player") as Node3D


func _process(delta: float) -> void:
	_time += delta
	_resolve_scene_refs()

	# 1. Real-time Lip-Sync Mouth Animation when this character is speaking
	var target_open := 0.0
	var is_speaking := false
	if _sfx and String(_sfx.get("current_speaker_id")) == character_id:
		is_speaking = true
		if _sfx.has_method("get_voice_mouth_open"):
			target_open = float(_sfx.call("get_voice_mouth_open"))

	mouth_open_amount = lerpf(mouth_open_amount, target_open, minf(1.0, delta * 22.0))
	_apply_mouth_pose(mouth_open_amount, is_speaking)

	# 2. Natural Eyelid Blinking
	_update_blinking(delta)

	# 3. Gentle Breathing & Looking toward Misha when nearby (for village NPCs)
	if track_player:
		if _torso:
			_torso.position.y = _torso_base_y + sin(_time * 1.9) * 0.009
		_update_head_tracking(delta, is_speaking)


func _apply_mouth_pose(open_val: float, speaking: bool) -> void:
	if _mouth_cavity:
		_mouth_cavity.visible = open_val > 0.04
		var width_mod := 0.85 + 0.25 * sin(_time * 11.0)
		_mouth_cavity.scale = Vector3(width_mod, clampf(0.12 + open_val * 1.15, 0.1, 1.35), 1.0)

	if _upper_lip:
		_upper_lip.position.y = _upper_lip_base_y + open_val * 0.0035
	if _lower_lip:
		_lower_lip.position.y = _lower_lip_base_y - open_val * 0.0145

	if _brow_l and _brow_r:
		var brow_lift := (0.0045 * open_val + 0.002 * sin(_time * 5.0)) if speaking else 0.0
		_brow_l.position.y = lerpf(_brow_l.position.y, _brow_base_y + brow_lift, minf(1.0, get_process_delta_time() * 12.0))
		_brow_r.position.y = _brow_l.position.y


func _update_blinking(delta: float) -> void:
	if _eyelid_l == null or _eyelid_r == null:
		return

	if _blink_phase < 0.0:
		_blink_timer -= delta
		if _blink_timer <= 0.0:
			_blink_phase = 0.0
			_blink_timer = randf_range(2.6, 5.4)
	else:
		_blink_phase += delta / 0.15
		var close_amt := sin(clampf(_blink_phase, 0.0, 1.0) * PI)
		_eyelid_l.scale.y = lerpf(0.18, 1.05, close_amt)
		_eyelid_r.scale.y = _eyelid_l.scale.y
		if _blink_phase >= 1.0:
			_blink_phase = -1.0
			_eyelid_l.scale.y = 0.18
			_eyelid_r.scale.y = 0.18


func _update_head_tracking(delta: float, speaking: bool) -> void:
	if _neck == null:
		return

	var target_yaw := 0.0
	var target_pitch := 0.0

	if _player and global_position.distance_to(_player.global_position) < 5.5:
		var local_p := to_local(_player.global_position + Vector3(0.0, 1.48, 0.0))
		# Character faces -Z in local space
		if local_p.z < -0.15:
			target_yaw = clampf(atan2(-local_p.x, -local_p.z), deg_to_rad(-40.0), deg_to_rad(40.0))
			var horiz_d := Vector2(local_p.x, local_p.z).length()
			target_pitch = clampf(atan2(local_p.y - 1.55, maxf(horiz_d, 0.5)), deg_to_rad(-18.0), deg_to_rad(18.0))

	if speaking:
		# Subtle natural speaking head nod
		target_pitch += sin(_time * 6.4) * deg_to_rad(2.4)
		target_yaw += cos(_time * 4.1) * deg_to_rad(1.8)

	_neck.rotation.y = lerpf(_neck.rotation.y, target_yaw, minf(1.0, delta * 5.0))
	_neck.rotation.x = lerpf(_neck.rotation.x, target_pitch, minf(1.0, delta * 6.0))
