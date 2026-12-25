extends CharacterBody3D

@export var move_speed: float = 5.5
@export var sprint_speed: float = 8.6
@export var water_move_speed: float = 3.6
@export var jump_velocity: float = 4.8
@export var mouse_sensitivity: float = 0.0025

var controls_enabled: bool = true
var in_water: bool = false
var water_surface_y: float = -0.10
var has_new_phone: bool = false

var _bob_time: float = 0.0
var _base_neck_y: float = 1.6
var _held_phone_node: Node3D = null

@onready var neck: Node3D = $Neck
@onready var camera: Camera3D = $Neck/Camera3D
@onready var body_mesh: MeshInstance3D = $BodyMesh


func _ready() -> void:
	body_mesh.visible = false
	_base_neck_y = neck.position.y
	_create_held_phone_visual()
	set_controls_enabled(controls_enabled)


func _create_held_phone_visual() -> void:
	_held_phone_node = Node3D.new()
	_held_phone_node.name = "HeldNewPhone"
	_held_phone_node.position = Vector3(0.28, -0.24, -0.38)
	_held_phone_node.rotation_degrees = Vector3(14.0, -18.0, 6.0)
	_held_phone_node.visible = false
	camera.add_child(_held_phone_node)

	var body_mi := MeshInstance3D.new()
	var body_bm := BoxMesh.new()
	body_bm.size = Vector3(0.095, 0.18, 0.014)
	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.14, 0.34, 0.68)
	body_mat.metallic = 0.45
	body_mat.roughness = 0.25
	body_bm.material = body_mat
	body_mi.mesh = body_bm
	_held_phone_node.add_child(body_mi)

	var scr_mi := MeshInstance3D.new()
	scr_mi.position = Vector3(0.0, 0.0, 0.008)
	var scr_bm := BoxMesh.new()
	scr_bm.size = Vector3(0.082, 0.156, 0.002)
	var scr_mat := StandardMaterial3D.new()
	scr_mat.albedo_color = Color(0.22, 0.68, 0.96)
	scr_mat.emission_enabled = true
	scr_mat.emission = Color(0.18, 0.56, 0.88)
	scr_mat.roughness = 0.1
	scr_bm.material = scr_mat
	scr_mi.mesh = scr_bm
	_held_phone_node.add_child(scr_mi)


func equip_new_phone() -> void:
	has_new_phone = true
	if _held_phone_node:
		_held_phone_node.visible = true


func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	set_physics_process(enabled)
	if enabled:
		camera.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		velocity = Vector3.ZERO


func enter_water(surface_y: float) -> void:
	in_water = true
	water_surface_y = surface_y
	if velocity.y < -2.0:
		velocity.y *= 0.35


func exit_water() -> void:
	in_water = false


func is_camera_underwater() -> bool:
	return in_water and camera.global_position.y < water_surface_y


func look_in_direction(yaw_radians: float, pitch_radians: float = 0.0) -> void:
	neck.rotation.y = yaw_radians
	camera.rotation.x = clampf(pitch_radians, deg_to_rad(-80.0), deg_to_rad(80.0))


func _unhandled_input(event: InputEvent) -> void:
	if not controls_enabled:
		return

	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event.is_action_pressed("ui_cancel"):
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		else:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		neck.rotate_y(-event.relative.x * mouse_sensitivity)
		camera.rotate_x(-event.relative.y * mouse_sensitivity)
		camera.rotation.x = clampf(camera.rotation.x, deg_to_rad(-80.0), deg_to_rad(80.0))


func _physics_process(delta: float) -> void:
	if not controls_enabled:
		return

	var submerge_depth := water_surface_y - global_position.y
	var actively_in_water := in_water and submerge_depth > 0.12

	if actively_in_water:
		if not is_on_floor():
			velocity += get_gravity() * 0.22 * delta
			velocity.y = maxf(velocity.y, -2.0)

		if Input.is_action_pressed("jump"):
			if submerge_depth > 0.45:
				velocity.y = move_toward(velocity.y, 2.8, 11.0 * delta)
			elif is_on_floor() and Input.is_action_just_pressed("jump"):
				velocity.y = jump_velocity * 0.85
	else:
		if not is_on_floor():
			velocity += get_gravity() * delta

		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jump_velocity

	var sprinting := Input.is_action_pressed("sprint") and not actively_in_water
	var cur_speed := water_move_speed if actively_in_water else (sprint_speed if sprinting else move_speed)
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (neck.global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	if direction:
		velocity.x = direction.x * cur_speed
		velocity.z = direction.z * cur_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, cur_speed)
		velocity.z = move_toward(velocity.z, 0.0, cur_speed)

	move_and_slide()

	# Subtle realistic walking head-bob & held phone sway
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if is_on_floor() and horiz_speed > 0.4 and not actively_in_water:
		_bob_time += delta * horiz_speed * 2.1
		neck.position.y = _base_neck_y + sin(_bob_time) * 0.038
	else:
		neck.position.y = lerpf(neck.position.y, _base_neck_y, delta * 10.0)

	if _held_phone_node and _held_phone_node.visible:
		_held_phone_node.position.y = -0.24 + sin(_bob_time * 0.5) * 0.008
