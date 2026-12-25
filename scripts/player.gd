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
var _last_bob_step: int = 0
var _water_step_timer: float = 0.0
var _base_neck_y: float = 1.6
var _held_phone_node: Node3D = null
var _sfx: Node = null

@onready var neck: Node3D = $Neck
@onready var camera: Camera3D = $Neck/Camera3D
@onready var body_mesh: MeshInstance3D = $BodyMesh


func _ready() -> void:
	body_mesh.visible = false
	_base_neck_y = neck.position.y
	_sfx = get_parent().get_node_or_null("SFX")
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


func _detect_floor_surface() -> String:
	for i in range(get_slide_collision_count()):
		var col := get_slide_collision(i)
		if col.get_normal().y > 0.55:
			var obj := col.get_collider() as Node
			while obj != null and obj != get_parent():
				var nm := obj.name
				if nm in ["Treehouse", "VillageShop", "WoodenPier", "WoodenRowboat", "PorchStep", "BalconyFloor", "StairsCollider"]:
					return "wood"
				if nm.begins_with("Slope") or nm == "DeepLakeBottom":
					return "dirt"
				obj = obj.get_parent()

	# Check dirt road & garden path zones by world coordinates
	var p := global_position
	if absf(p.z - (-20.5)) < 2.8 or (absf(p.x - 26.5) < 2.5 and p.z > -24.0 and p.z < 20.0):
		return "dirt"
	if (p.x > 6.0 and p.x < 22.0 and p.z > -3.5 and p.z < 11.5):
		return "dirt"
	if (p.x > -17.0 and p.x < -5.5 and p.z > -10.5 and p.z < -4.5):
		return "dirt"
	return "grass"


func _emit_step(surface: String, sprinting: bool) -> void:
	if _sfx == null:
		_sfx = get_parent().get_node_or_null("SFX")
	if _sfx and _sfx.has_method("play_footstep"):
		_sfx.call("play_footstep", surface, sprinting)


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
	var was_on_floor := is_on_floor()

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
			_emit_step(_detect_floor_surface(), true)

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

	# Landing thud on touching floor from a jump
	if not was_on_floor and is_on_floor() and not actively_in_water:
		_emit_step(_detect_floor_surface(), true)

	# Realistic walking head-bob & stride-synchronized surface footsteps
	var horiz_speed := Vector2(velocity.x, velocity.z).length()
	if actively_in_water and horiz_speed > 0.45:
		_water_step_timer += delta
		if _water_step_timer >= 0.52:
			_water_step_timer = 0.0
			_emit_step("water", false)
		neck.position.y = lerpf(neck.position.y, _base_neck_y, delta * 8.0)
	elif is_on_floor() and horiz_speed > 0.45:
		_bob_time += delta * horiz_speed * 2.05
		neck.position.y = _base_neck_y + sin(_bob_time) * 0.038
		var cur_step := int((_bob_time + PI * 0.5) / PI)
		if cur_step > _last_bob_step:
			_last_bob_step = cur_step
			_emit_step(_detect_floor_surface(), sprinting)
	else:
		neck.position.y = lerpf(neck.position.y, _base_neck_y, delta * 10.0)

	if _held_phone_node and _held_phone_node.visible:
		_held_phone_node.position.y = -0.24 + sin(_bob_time * 0.5) * 0.008
