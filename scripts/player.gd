extends CharacterBody3D

@export var move_speed: float = 5.5
@export var water_move_speed: float = 3.4
@export var jump_velocity: float = 4.8
@export var mouse_sensitivity: float = 0.0025

var controls_enabled: bool = true
var in_water: bool = false
var water_surface_y: float = -0.08

@onready var neck: Node3D = $Neck
@onready var camera: Camera3D = $Neck/Camera3D
@onready var body_mesh: MeshInstance3D = $BodyMesh


func _ready() -> void:
	body_mesh.visible = false
	set_controls_enabled(controls_enabled)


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
		# Realistic wading & swimming physics
		if not is_on_floor():
			velocity += get_gravity() * 0.22 * delta
			velocity.y = maxf(velocity.y, -2.0)

		if Input.is_action_pressed("jump"):
			if submerge_depth > 0.45:
				velocity.y = move_toward(velocity.y, 2.7, 11.0 * delta)
			elif is_on_floor() and Input.is_action_just_pressed("jump"):
				velocity.y = jump_velocity * 0.85
	else:
		if not is_on_floor():
			velocity += get_gravity() * delta

		if Input.is_action_just_pressed("jump") and is_on_floor():
			velocity.y = jump_velocity

	var cur_speed := water_move_speed if actively_in_water else move_speed
	var input_dir := Input.get_vector("move_left", "move_right", "move_forward", "move_backward")
	var direction := (neck.global_transform.basis * Vector3(input_dir.x, 0.0, input_dir.y)).normalized()

	if direction:
		velocity.x = direction.x * cur_speed
		velocity.z = direction.z * cur_speed
	else:
		velocity.x = move_toward(velocity.x, 0.0, cur_speed)
		velocity.z = move_toward(velocity.z, 0.0, cur_speed)

	move_and_slide()
