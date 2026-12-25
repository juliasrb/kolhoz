extends StaticBody3D

# Note: In WoodenRowboat mesh layout, length (2.8m) runs along local X (+X/-X) and width (1.3m) along local Z!
# Let's define local -X as the boat's forward bow (pointing out from the East pier into the open lake!).

var occupied: bool = false
var forward_speed: float = 0.0
var turn_speed: float = 0.0

var _rider: CharacterBody3D = null
var _sfx: Node = null
var _oar_left: Node3D = null
var _oar_right: Node3D = null
var _wave_time: float = 0.0
var _row_phase: float = 0.0
var _stroke_timer: float = 0.0


func _ready() -> void:
	_build_oars()


func _build_oars() -> void:
	if has_node("OarLeft"):
		_oar_left = get_node("OarLeft")
		_oar_right = get_node("OarRight")
		return

	var oar_mat := StandardMaterial3D.new()
	oar_mat.albedo_color = Color(0.68, 0.48, 0.26)
	oar_mat.roughness = 0.78

	# Gunwales are at local z = -0.65 (starboard/right when facing -X) and z = +0.65 (port/left when facing -X)
	for side_i in range(2):
		var sz := 1.0 if side_i == 0 else -1.0
		var pivot := Node3D.new()
		pivot.name = "OarLeft" if side_i == 0 else "OarRight"
		pivot.position = Vector3(0.05, 0.28, sz * 0.62)
		add_child(pivot)

		var shaft := MeshInstance3D.new()
		shaft.position = Vector3(0.0, -0.10, sz * 0.55)
		shaft.rotation_degrees = Vector3(sz * 72.0, 0.0, 0.0)
		var cm := CylinderMesh.new()
		cm.top_radius = 0.024
		cm.bottom_radius = 0.024
		cm.height = 1.65
		cm.material = oar_mat
		shaft.mesh = cm
		pivot.add_child(shaft)

		var blade := MeshInstance3D.new()
		blade.position = Vector3(0.0, -0.32, sz * 1.28)
		blade.rotation_degrees = Vector3(sz * 72.0, 0.0, 0.0)
		var bm := BoxMesh.new()
		bm.size = Vector3(0.14, 0.46, 0.025)
		bm.material = oar_mat
		blade.mesh = bm
		pivot.add_child(blade)

	_oar_left = get_node("OarLeft")
	_oar_right = get_node("OarRight")


func board_boat(player_node: CharacterBody3D, sfx_node: Node) -> void:
	occupied = true
	_rider = player_node
	_sfx = sfx_node
	forward_speed = 0.0
	turn_speed = 0.0
	set_collision_layer_value(1, false)
	if _rider.has_method("enter_boat"):
		_rider.call("enter_boat")
	_rider.global_position = to_global(Vector3(0.25, 0.32, 0.0))
	if _sfx and _sfx.has_method("play_footstep"):
		_sfx.call("play_footstep", "wood", false)


func disembark() -> Vector3:
	occupied = false
	forward_speed = 0.0
	turn_speed = 0.0
	set_collision_layer_value(1, true)

	var pond := get_parent() as Node3D
	var exit_world := global_position + Vector3(0.0, 0.5, 0.0)
	if pond:
		# If close to the East wooden pier (local x: 12..23, z: -9.5), step right onto the pier!
		if position.distance_to(Vector3(15.0, 0.0, -9.5)) < 7.5:
			exit_world = pond.to_global(Vector3(16.8, 0.35, -9.5))
		else:
			# Otherwise step safely onto the nearest dry lake shore!
			var d_east := 23.0 - position.x
			var d_west := position.x - (-23.0)
			var d_south := position.z - (-18.0)
			var d_north := 18.0 - position.z
			var min_d := minf(minf(d_east, d_west), minf(d_south, d_north))
			if min_d == d_east:
				exit_world = pond.to_global(Vector3(24.2, 0.15, clampf(position.z, -16.0, 16.0)))
			elif min_d == d_west:
				exit_world = pond.to_global(Vector3(-24.2, 0.15, clampf(position.z, -16.0, 16.0)))
			elif min_d == d_south:
				exit_world = pond.to_global(Vector3(clampf(position.x, -21.0, 21.0), 0.15, -19.2))
			else:
				exit_world = pond.to_global(Vector3(clampf(position.x, -21.0, 21.0), 0.15, 19.2))

	if _rider and _rider.has_method("exit_boat"):
		_rider.call("exit_boat", exit_world)
	if _sfx and _sfx.has_method("play_footstep"):
		_sfx.call("play_footstep", "wood", false)
	_rider = null
	return exit_world


func _physics_process(delta: float) -> void:
	_wave_time += delta

	var thrust_in := 0.0
	var steer_in := 0.0
	if occupied:
		thrust_in = Input.get_axis("move_backward", "move_forward")
		steer_in = Input.get_axis("move_right", "move_left")

	if occupied and (absf(thrust_in) > 0.05 or absf(steer_in) > 0.05):
		forward_speed = move_toward(forward_speed, thrust_in * 5.4, 4.6 * delta)
		turn_speed = move_toward(turn_speed, steer_in * 1.45, 3.8 * delta)
		_row_phase += delta * 5.2
		_stroke_timer += delta
		if _stroke_timer >= 0.62:
			_stroke_timer = 0.0
			if _sfx and _sfx.has_method("play_footstep"):
				_sfx.call("play_footstep", "water", false)
	else:
		forward_speed = move_toward(forward_speed, 0.0, 2.2 * delta)
		turn_speed = move_toward(turn_speed, 0.0, 3.2 * delta)

	rotation.y += turn_speed * delta

	# Local -X is the boat's forward bow direction
	var bow_dir := -transform.basis.x
	bow_dir.y = 0.0
	if bow_dir.length_squared() > 0.001:
		bow_dir = bow_dir.normalized()

	var next_pos := position + bow_dir * (forward_speed * delta)

	# Keep rowboat smoothly inside the deep/wading water bounds of the 46x36 lake (-20.2..+20.2, -15.2..+15.2)
	next_pos.x = clampf(next_pos.x, -20.2, 20.2)
	next_pos.z = clampf(next_pos.z, -15.2, 15.2)

	# Prevent overlapping the wooden pier box (local x > 11.6, z in [-11.3, -7.7])
	if next_pos.x > 11.6 and next_pos.z > -11.3 and next_pos.z < -7.7:
		if position.z >= -7.7:
			next_pos.z = -7.68
		elif position.z <= -11.3:
			next_pos.z = -11.32
		else:
			next_pos.x = 11.58

	next_pos.y = -0.02 + sin(_wave_time * 2.1) * 0.022
	position = next_pos

	# Gentle wave pitch & steering roll
	rotation.z = sin(_wave_time * 1.8) * deg_to_rad(1.4)
	rotation.x = lerpf(rotation.x, turn_speed * deg_to_rad(3.2), delta * 5.0)

	# Animate rowing oars!
	if _oar_left and _oar_right:
		if occupied and (absf(thrust_in) > 0.05 or absf(steer_in) > 0.05):
			var sweep := sin(_row_phase) * deg_to_rad(28.0)
			var dip := cos(_row_phase) * deg_to_rad(14.0)
			_oar_left.rotation = Vector3(dip, sweep, 0.0)
			_oar_right.rotation = Vector3(-dip, -sweep, 0.0)
		else:
			_oar_left.rotation = _oar_left.rotation.lerp(Vector3.ZERO, delta * 5.0)
			_oar_right.rotation = _oar_right.rotation.lerp(Vector3.ZERO, delta * 5.0)

	if occupied and _rider:
		_rider.global_position = to_global(Vector3(0.25, 0.32, 0.0))
