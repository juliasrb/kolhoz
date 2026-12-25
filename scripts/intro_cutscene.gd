extends Node

signal cutscene_finished

@export var treehouse_path: NodePath
@export var boy_path: NodePath
@export var phone_path: NodePath
@export var player_path: NodePath
@export var intro_camera_path: NodePath
@export var intro_ui_path: NodePath
@export var gameplay_hud_path: NodePath

var _advance_requested: bool = false
var _skip_requested: bool = false
var _is_typing: bool = false
var _finished: bool = false
var _active_tween: Tween = null

@onready var treehouse: Node3D = get_node(treehouse_path)
@onready var boy: Node3D = get_node(boy_path)
@onready var phone: RigidBody3D = get_node(phone_path)
@onready var player: CharacterBody3D = get_node(player_path)
@onready var intro_camera: Camera3D = get_node(intro_camera_path)
@onready var intro_ui: CanvasLayer = get_node(intro_ui_path)
@onready var gameplay_hud: CanvasLayer = get_node(gameplay_hud_path)

@onready var torso_pivot: Node3D = boy.get_node("Pelvis/TorsoPivot")
@onready var neck_pivot: Node3D = boy.get_node("Pelvis/TorsoPivot/NeckPivot")
@onready var shoulder_left: Node3D = boy.get_node("Pelvis/TorsoPivot/ShoulderLeft")
@onready var shoulder_right: Node3D = boy.get_node("Pelvis/TorsoPivot/ShoulderRight")
@onready var hand_socket: Marker3D = boy.get_node("Pelvis/TorsoPivot/ShoulderRight/HandRightSocket")
@onready var hip_left: Node3D = boy.get_node("Pelvis/HipLeft")
@onready var hip_right: Node3D = boy.get_node("Pelvis/HipRight")
@onready var blanket: MeshInstance3D = treehouse.get_node("Furniture/Bed/Blanket")

@onready var phone_screen: MeshInstance3D = phone.get_node("ScreenMesh")
@onready var phone_crack: Node3D = phone.get_node("CrackOverlay")
@onready var phone_light: OmniLight3D = phone.get_node("ScreenLight")

@onready var thought_panel: Control = intro_ui.get_node("ThoughtPanel")
@onready var speaker_label: Label = intro_ui.get_node("ThoughtPanel/Margin/VBox/SpeakerLabel")
@onready var thought_label: RichTextLabel = intro_ui.get_node("ThoughtPanel/Margin/VBox/ThoughtText")
@onready var continue_label: Label = intro_ui.get_node("ThoughtPanel/Margin/VBox/ContinueHint")
@onready var top_bar: ColorRect = intro_ui.get_node("TopBar")
@onready var bottom_bar: ColorRect = intro_ui.get_node("BottomBar")


func _ready() -> void:
	player.set_controls_enabled(false)
	gameplay_hud.visible = false
	intro_ui.visible = true
	thought_panel.visible = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	_setup_initial_pose()
	intro_camera.make_current()
	_run_cutscene()


func _unhandled_input(event: InputEvent) -> void:
	if _finished:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_TAB:
			_skip_requested = true
			_advance_requested = true
			get_viewport().set_input_as_handled()
			return
		if event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_E]:
			_on_user_advance()
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_on_user_advance()
		get_viewport().set_input_as_handled()


func _on_user_advance() -> void:
	if _is_typing:
		_is_typing = false
	else:
		_advance_requested = true


func _th_pos(local_pos: Vector3) -> Vector3:
	return treehouse.to_global(local_pos)


func _set_camera_local(local_pos: Vector3, local_target: Vector3, fov_deg: float = 55.0) -> void:
	intro_camera.global_position = _th_pos(local_pos)
	intro_camera.fov = fov_deg
	intro_camera.look_at(_th_pos(local_target), Vector3.UP)


func _tween_camera_local(local_pos: Vector3, local_target: Vector3, duration: float, fov_deg: float = 55.0) -> Tween:
	var target_xform := Transform3D()
	target_xform.origin = _th_pos(local_pos)
	target_xform = target_xform.looking_at(_th_pos(local_target), Vector3.UP)

	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(intro_camera, "global_transform", target_xform, duration)
	tw.tween_property(intro_camera, "fov", fov_deg, duration)
	return tw


func _setup_initial_pose() -> void:
	# Boy starts lying on his back on the bed in the treehouse
	boy.visible = true
	boy.global_position = _th_pos(Vector3(-1.85, 0.08, -0.15))
	boy.rotation = Vector3(0.0, 0.0, 0.0)

	torso_pivot.rotation = Vector3(deg_to_rad(84.0), 0.0, 0.0)
	neck_pivot.rotation = Vector3(deg_to_rad(-10.0), 0.0, 0.0)
	hip_left.rotation = Vector3(deg_to_rad(88.0), 0.0, 0.0)
	hip_right.rotation = Vector3(deg_to_rad(88.0), 0.0, 0.0)
	shoulder_left.rotation = Vector3(deg_to_rad(75.0), 0.0, deg_to_rad(8.0))
	shoulder_right.rotation = Vector3(deg_to_rad(75.0), 0.0, deg_to_rad(-8.0))

	# Phone starts resting on the bedside nightstand
	phone.freeze = true
	phone.linear_velocity = Vector3.ZERO
	phone.angular_velocity = Vector3.ZERO
	phone.global_position = _th_pos(Vector3(-0.95, 0.58, 0.35))
	phone.rotation_degrees = Vector3(0.0, -25.0, 0.0)
	phone_crack.visible = false
	phone_light.light_energy = 0.0
	_set_phone_screen_color(Color(0.04, 0.05, 0.07), Color(0.0, 0.0, 0.0))

	# Shot 1: cozy morning view inside the treehouse framing bed, window & boy
	_set_camera_local(Vector3(1.15, 1.62, -1.65), Vector3(-1.45, 0.78, -0.05), 56.0)


func _set_phone_screen_color(albedo: Color, emission: Color) -> void:
	var mat := phone_screen.get_active_material(0) as StandardMaterial3D
	if mat == null:
		mat = StandardMaterial3D.new()
		phone_screen.set_surface_override_material(0, mat)
	mat.albedo_color = albedo
	if emission.r > 0.01 or emission.g > 0.01 or emission.b > 0.01:
		mat.emission_enabled = true
		mat.emission = emission
	else:
		mat.emission_enabled = false


func _wait_seconds(duration: float) -> void:
	var elapsed := 0.0
	while elapsed < duration and not _skip_requested:
		await get_tree().process_frame
		elapsed += get_process_delta_time()


func _show_thought(title: String, message: String, auto_hold_seconds: float) -> void:
	if _skip_requested:
		return

	speaker_label.text = title
	thought_label.text = message
	thought_label.visible_characters = 0
	continue_label.visible = false
	thought_panel.visible = true
	thought_panel.modulate.a = 1.0

	_is_typing = true
	_advance_requested = false

	var total_chars := thought_label.get_total_character_count()
	var chars_per_sec := 34.0
	var shown := 0.0

	while _is_typing and not _skip_requested:
		await get_tree().process_frame
		shown += get_process_delta_time() * chars_per_sec
		var count := int(shown)
		thought_label.visible_characters = count
		if count >= total_chars:
			_is_typing = false

	thought_label.visible_characters = -1
	continue_label.visible = true

	var waited := 0.0
	while waited < auto_hold_seconds and not _advance_requested and not _skip_requested:
		await get_tree().process_frame
		waited += get_process_delta_time()


func _hide_thought() -> void:
	thought_panel.visible = false


func _run_cutscene() -> void:
	# Small morning pause while lying in bed
	await _wait_seconds(0.8)

	# Step 1: Boy wakes up, sits up in bed, pushes blanket back slightly
	if not _skip_requested:
		_active_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_active_tween.tween_property(torso_pivot, "rotation:x", deg_to_rad(4.0), 1.2)
		_active_tween.tween_property(neck_pivot, "rotation:x", deg_to_rad(0.0), 1.0)
		_active_tween.tween_property(shoulder_left, "rotation:x", deg_to_rad(10.0), 1.1)
		_active_tween.tween_property(shoulder_right, "rotation:x", deg_to_rad(10.0), 1.1)
		_active_tween.tween_property(blanket, "scale:z", 0.65, 1.0)
		_active_tween.tween_property(blanket, "position:z", -0.55, 1.0)
		await _wait_seconds(1.25)

	# Step 2: Swings legs over the edge of the bed and stands up on the wooden floor
	if not _skip_requested:
		_active_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_active_tween.tween_property(boy, "rotation:y", deg_to_rad(-90.0), 0.75)
		_active_tween.tween_property(boy, "global_position", _th_pos(Vector3(-1.42, 0.04, -0.15)), 0.75)
		_active_tween.tween_property(hip_left, "rotation:x", deg_to_rad(55.0), 0.75)
		_active_tween.tween_property(hip_right, "rotation:x", deg_to_rad(55.0), 0.75)
		await _wait_seconds(0.8)

	if not _skip_requested:
		_tween_camera_local(Vector3(0.75, 1.48, -1.25), Vector3(-0.85, 1.05, -0.05), 0.9, 52.0)
		_active_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(boy, "global_position", _th_pos(Vector3(-0.88, 0.0, -0.15)), 0.85)
		_active_tween.tween_property(hip_left, "rotation:x", 0.0, 0.85)
		_active_tween.tween_property(hip_right, "rotation:x", 0.0, 0.85)
		_active_tween.tween_property(shoulder_left, "rotation:x", 0.0, 0.85)
		_active_tween.tween_property(shoulder_right, "rotation:x", 0.0, 0.85)
		await _wait_seconds(0.95)

	# Step 3: Thought 1 — "Надо бы поиграть в телефон"
	await _show_thought(
		"💭 Мысли мальчика",
		"«Надо бы поиграть в телефон»",
		2.8
	)
	_hide_thought()

	# Step 4: Turns toward nightstand, picks up phone, tries to turn it on — it's broken!
	if not _skip_requested:
		_tween_camera_local(Vector3(0.28, 1.38, 0.62), Vector3(-0.72, 1.08, 0.02), 0.8, 46.0)
		_active_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_active_tween.tween_property(boy, "rotation:y", deg_to_rad(-45.0), 0.45)
		_active_tween.tween_property(shoulder_right, "rotation:x", deg_to_rad(68.0), 0.45)
		await _wait_seconds(0.45)

	# Attach phone to boy's right hand and hold it up in front of him
	if not _skip_requested:
		phone.reparent(hand_socket, false)
		phone.position = Vector3(0.0, -0.04, -0.04)
		phone.rotation_degrees = Vector3(-65.0, 180.0, 0.0)

		_active_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		_active_tween.tween_property(boy, "rotation:y", deg_to_rad(-90.0), 0.5)
		_active_tween.tween_property(shoulder_right, "rotation", Vector3(deg_to_rad(68.0), deg_to_rad(16.0), 0.0), 0.5)
		_active_tween.tween_property(shoulder_left, "rotation", Vector3(deg_to_rad(52.0), deg_to_rad(-16.0), 0.0), 0.5)
		_active_tween.tween_property(neck_pivot, "rotation:x", deg_to_rad(16.0), 0.5)
		await _wait_seconds(0.55)

	# Phone tries to turn on: flickers red/broken crack, boy taps & shakes it, screen dies completely
	if not _skip_requested:
		phone_crack.visible = true
		for i in range(3):
			_set_phone_screen_color(Color(0.85, 0.15, 0.12), Color(0.95, 0.15, 0.10))
			phone_light.light_color = Color(1.0, 0.2, 0.15)
			phone_light.light_energy = 1.1
			await _wait_seconds(0.11)
			_set_phone_screen_color(Color(0.03, 0.03, 0.04), Color(0.0, 0.0, 0.0))
			phone_light.light_energy = 0.0
			await _wait_seconds(0.10)

		# Boy shakes the dead phone & shakes head in frustration
		var shake_tw := create_tween().set_trans(Tween.TRANS_SINE)
		shake_tw.tween_property(shoulder_right, "rotation:x", deg_to_rad(82.0), 0.12)
		shake_tw.tween_property(shoulder_right, "rotation:x", deg_to_rad(60.0), 0.12)
		shake_tw.tween_property(shoulder_right, "rotation:x", deg_to_rad(78.0), 0.12)
		shake_tw.tween_property(shoulder_right, "rotation:x", deg_to_rad(66.0), 0.12)
		await _wait_seconds(0.55)

		await _show_thought(
			"📵 Сломанный телефон",
			"[i]Экран покрыт трещинами, мигнул и погас — телефон совсем не работает, сломался.[/i]",
			2.4
		)
		_hide_thought()

	# Step 5: Camera frames boy + open treehouse window; boy winds up and throws the phone out!
	if not _skip_requested:
		_tween_camera_local(Vector3(-1.55, 1.55, -1.20), Vector3(1.85, 1.22, -0.10), 0.55, 58.0)
		_active_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_active_tween.tween_property(neck_pivot, "rotation:x", 0.0, 0.35)
		_active_tween.tween_property(shoulder_left, "rotation", Vector3(deg_to_rad(15.0), 0.0, 0.0), 0.35)
		# Wind-up arm back overhead
		_active_tween.tween_property(shoulder_right, "rotation", Vector3(deg_to_rad(185.0), deg_to_rad(-10.0), 0.0), 0.45)
		await _wait_seconds(0.5)

	if not _skip_requested:
		# Swing arm forward toward the open window to throw!
		var throw_tw := create_tween().set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
		throw_tw.tween_property(shoulder_right, "rotation", Vector3(deg_to_rad(78.0), deg_to_rad(4.0), 0.0), 0.18)
		await _wait_seconds(0.10)

		# Release phone as physics RigidBody3D flying out the open +X window!
		_launch_phone_out_window()
		await _wait_seconds(1.25)

		# Lower arm back to relaxed stance
		var relax_tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE)
		relax_tw.tween_property(shoulder_right, "rotation", Vector3.ZERO, 0.5)
		relax_tw.tween_property(shoulder_left, "rotation", Vector3.ZERO, 0.5)
		_tween_camera_local(Vector3(-1.35, 1.52, 0.75), Vector3(2.2, 0.85, -1.5), 1.1, 55.0)
		await _wait_seconds(0.4)
	else:
		_launch_phone_out_window()

	# Step 6: Thought 2 — earning 100 rubles for a new phone, go ask Uncle Vanya!
	await _show_thought(
		"💭 Мысли мальчика",
		"«Как бы заработать на новый телефон? Он стоит всего 100 рублей. Надо бы на какую-то работу устроиться. Пойду спрошу у дяди Вани»",
		6.5
	)
	_hide_thought()

	await _finish_cutscene()


func _launch_phone_out_window() -> void:
	if phone.get_parent() != treehouse.get_parent():
		phone.reparent(treehouse.get_parent(), true)
	phone_crack.visible = true
	phone_light.light_energy = 0.0
	_set_phone_screen_color(Color(0.03, 0.03, 0.04), Color(0.0, 0.0, 0.0))

	# Position cleanly aimed toward the open +X window so even on skip it lands outside
	if _skip_requested:
		phone.global_position = _th_pos(Vector3(3.6, 1.2, -0.1))
	else:
		phone.global_position = _th_pos(Vector3(-0.35, 1.38, -0.12))

	phone.continuous_cd = true
	phone.freeze = false
	var throw_dir_world := (treehouse.global_transform.basis * Vector3(7.4, 2.3, -0.2)).normalized()
	phone.linear_velocity = throw_dir_world * 7.8
	phone.angular_velocity = Vector3(6.0, 9.0, -11.0)


func _finish_cutscene() -> void:
	if _finished:
		return
	_finished = true
	if _active_tween and _active_tween.is_running():
		_active_tween.kill()

	thought_panel.visible = false

	# Place player right where the boy stood inside the treehouse, facing the exit doorway (-Z)
	player.global_position = _th_pos(Vector3(-0.65, 0.05, -0.15))
	player.rotation = Vector3.ZERO
	player.look_in_direction(treehouse.global_rotation.y, deg_to_rad(-4.0))

	boy.visible = false

	if not _skip_requested:
		var cam_target: Camera3D = player.get_node("Neck/Camera3D")
		var end_tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		end_tw.tween_property(intro_camera, "global_transform", cam_target.global_transform, 0.55)
		end_tw.tween_property(intro_camera, "fov", cam_target.fov, 0.55)
		end_tw.tween_property(top_bar, "modulate:a", 0.0, 0.45)
		end_tw.tween_property(bottom_bar, "modulate:a", 0.0, 0.45)
		await end_tw.finished

	intro_ui.visible = false
	gameplay_hud.visible = true
	player.set_controls_enabled(true)
	cutscene_finished.emit()
