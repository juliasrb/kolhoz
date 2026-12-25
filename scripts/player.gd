extends CharacterBody3D

signal health_changed(current: int, maximum: int)
signal player_damaged

@export var move_speed: float = 5.5
@export var sprint_speed: float = 8.6
@export var water_move_speed: float = 3.6
@export var jump_velocity: float = 4.8
@export var mouse_sensitivity: float = 0.0025

var max_health: int = 100
var health: int = 100
var underwater_breath: float = 8.0
var max_breath: float = 8.0

var controls_enabled: bool = true
var in_water: bool = false
var in_boat: bool = false
var water_surface_y: float = -0.10
var has_new_phone: bool = false

var _bob_time: float = 0.0
var _last_bob_step: int = 0
var _water_step_timer: float = 0.0
var _drown_tick: float = 0.0
var _max_fall_vy: float = 0.0
var _base_neck_y: float = 1.6
var _held_phone_node: Node3D = null
var _held_wheat_node: Node3D = null
var _sfx: Node = null

var _shadow_rig: Node3D = null
var _sh_arm_l: Node3D = null
var _sh_arm_r: Node3D = null
var _sh_leg_l: Node3D = null
var _sh_leg_r: Node3D = null

# First-person working hands rig ("чтобы это делал руками")
var _hand_work_mode: String = ""
var _hand_work_time: float = 0.0
var _hands_root: Node3D = null
var _fp_hand_l: Node3D = null
var _fp_hand_r: Node3D = null
var _fp_watering_can: Node3D = null
var _fp_water_drops: Array[Node3D] = []
var _fp_seedling: Node3D = null
var _saved_phone_vis: bool = false
var _saved_wheat_vis: bool = false

@onready var neck: Node3D = $Neck
@onready var camera: Camera3D = $Neck/Camera3D
@onready var body_mesh: MeshInstance3D = $BodyMesh


func _ready() -> void:
	body_mesh.visible = false
	_base_neck_y = neck.position.y
	_sfx = get_parent().get_node_or_null("SFX")
	_create_player_shadow_rig()
	_create_held_phone_visual()
	_create_held_wheat_visual()
	_create_first_person_working_hands()
	set_controls_enabled(controls_enabled)


func take_damage(amount: int) -> void:
	if amount <= 0:
		return
	health = maxi(0, health - amount)
	if _sfx and _sfx.has_method("play"):
		_sfx.call("play", "hurt")
	player_damaged.emit()
	health_changed.emit(health, max_health)

	if health <= 0:
		# Respawn safely at the foot of Misha's treehouse stairs with full health
		health = max_health
		underwater_breath = max_breath
		in_water = false
		velocity = Vector3.ZERO
		global_position = Vector3(-7.0, 0.15, -3.8)
		health_changed.emit(health, max_health)


func heal(amount: int) -> bool:
	if health >= max_health or amount <= 0:
		return false
	health = mini(max_health, health + amount)
	if _sfx and _sfx.has_method("play"):
		_sfx.call("play", "heal")
	health_changed.emit(health, max_health)
	return true


func _add_shadow_part(parent: Node3D, r: float, h: float, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	var cap := CapsuleMesh.new()
	cap.radius = r
	cap.height = h
	mi.mesh = cap
	parent.add_child(mi)
	return mi


func _create_player_shadow_rig() -> void:
	_shadow_rig = Node3D.new()
	_shadow_rig.name = "PlayerShadowRig"
	add_child(_shadow_rig)

	_add_shadow_part(_shadow_rig, 0.14, 0.30, Vector3(0.0, 1.56, 0.0))
	_add_shadow_part(_shadow_rig, 0.17, 0.62, Vector3(0.0, 1.12, 0.0))

	_sh_arm_l = Node3D.new()
	_sh_arm_l.position = Vector3(-0.23, 1.36, 0.0)
	_shadow_rig.add_child(_sh_arm_l)
	_add_shadow_part(_sh_arm_l, 0.055, 0.52, Vector3(0.0, -0.22, 0.0))

	_sh_arm_r = Node3D.new()
	_sh_arm_r.position = Vector3(0.23, 1.36, 0.0)
	_shadow_rig.add_child(_sh_arm_r)
	_add_shadow_part(_sh_arm_r, 0.055, 0.52, Vector3(0.0, -0.22, 0.0))

	_sh_leg_l = Node3D.new()
	_sh_leg_l.position = Vector3(-0.10, 0.84, 0.0)
	_shadow_rig.add_child(_sh_leg_l)
	_add_shadow_part(_sh_leg_l, 0.072, 0.84, Vector3(0.0, -0.40, 0.0))

	_sh_leg_r = Node3D.new()
	_sh_leg_r.position = Vector3(0.10, 0.84, 0.0)
	_shadow_rig.add_child(_sh_leg_r)
	_add_shadow_part(_sh_leg_r, 0.072, 0.84, Vector3(0.0, -0.40, 0.0))


func _create_first_person_working_hands() -> void:
	_hands_root = Node3D.new()
	_hands_root.name = "FirstPersonWorkingHands"
	_hands_root.visible = false
	camera.add_child(_hands_root)

	var skin_mat := StandardMaterial3D.new()
	skin_mat.albedo_color = Color(0.96, 0.78, 0.64)
	skin_mat.roughness = 0.62

	var sleeve_mat := StandardMaterial3D.new()
	sleeve_mat.albedo_color = Color(0.22, 0.52, 0.86)
	sleeve_mat.roughness = 0.78

	for side_i in range(2):
		var sx := -1.0 if side_i == 0 else 1.0
		var hnode := Node3D.new()
		hnode.name = "FPHandLeft" if side_i == 0 else "FPHandRight"
		hnode.position = Vector3(sx * 0.21, -0.24, -0.42)
		_hands_root.add_child(hnode)

		# Forearm reaching from lower screen corner toward center
		var arm_mi := MeshInstance3D.new()
		arm_mi.position = Vector3(sx * 0.05, -0.09, 0.19)
		arm_mi.rotation_degrees = Vector3(68.0, sx * -14.0, 0.0)
		var arm_cap := CapsuleMesh.new()
		arm_cap.radius = 0.044
		arm_cap.height = 0.34
		arm_cap.material = skin_mat
		arm_mi.mesh = arm_cap
		hnode.add_child(arm_mi)

		# Blue t-shirt cuff near camera edge
		var cuff_mi := MeshInstance3D.new()
		cuff_mi.position = Vector3(sx * 0.08, -0.15, 0.31)
		cuff_mi.rotation_degrees = Vector3(68.0, sx * -14.0, 0.0)
		var cuff_cap := CapsuleMesh.new()
		cuff_cap.radius = 0.054
		cuff_cap.height = 0.14
		cuff_cap.material = sleeve_mat
		cuff_mi.mesh = cuff_cap
		hnode.add_child(cuff_mi)

		# Sculpted palm
		var palm_mi := MeshInstance3D.new()
		var palm_sp := SphereMesh.new()
		palm_sp.radius = 0.052
		palm_sp.height = 0.104
		palm_sp.material = skin_mat
		palm_mi.mesh = palm_sp
		palm_mi.scale = Vector3(0.95, 0.58, 1.15)
		hnode.add_child(palm_mi)

		# Thumb + 4 Fingers!
		var thumb_mi := MeshInstance3D.new()
		thumb_mi.position = Vector3(-sx * 0.046, 0.005, -0.02)
		thumb_mi.rotation_degrees = Vector3(75.0, sx * 32.0, 0.0)
		var t_cap := CapsuleMesh.new()
		t_cap.radius = 0.014
		t_cap.height = 0.058
		t_cap.material = skin_mat
		thumb_mi.mesh = t_cap
		hnode.add_child(thumb_mi)

		for fi in range(4):
			var fx := lerpf(-0.030, 0.030, float(fi) / 3.0)
			var f_mi := MeshInstance3D.new()
			f_mi.position = Vector3(fx, -0.004, -0.058)
			f_mi.rotation_degrees = Vector3(72.0, 0.0, 0.0)
			var f_cap := CapsuleMesh.new()
			f_cap.radius = 0.011
			f_cap.height = 0.064
			f_cap.material = skin_mat
			f_mi.mesh = f_cap
			hnode.add_child(f_mi)

		if side_i == 0:
			_fp_hand_l = hnode
		else:
			_fp_hand_r = hnode

	# Prop 1: Green Seedling held between hands when planting ("plant")
	_fp_seedling = Node3D.new()
	_fp_seedling.name = "FPSeedling"
	_fp_seedling.position = Vector3(0.0, -0.22, -0.52)
	_fp_seedling.visible = false
	_hands_root.add_child(_fp_seedling)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.24, 0.68, 0.22)
	var stem_mi := MeshInstance3D.new()
	var stem_cm := CylinderMesh.new()
	stem_cm.top_radius = 0.012
	stem_cm.bottom_radius = 0.016
	stem_cm.height = 0.14
	stem_cm.material = leaf_mat
	stem_mi.mesh = stem_cm
	_fp_seedling.add_child(stem_mi)
	for lx in [-0.04, 0.04]:
		var l_mi := MeshInstance3D.new()
		l_mi.position = Vector3(lx, 0.05, 0.0)
		l_mi.scale = Vector3(1.3, 0.4, 0.8)
		var lsp := SphereMesh.new()
		lsp.radius = 0.038
		lsp.height = 0.076
		lsp.material = leaf_mat
		l_mi.mesh = lsp
		_fp_seedling.add_child(l_mi)

	# Prop 2: 3D Metal Watering Can + Streaming Water Droplets when watering ("water")
	_fp_watering_can = Node3D.new()
	_fp_watering_can.name = "FPWateringCan"
	_fp_watering_can.position = Vector3(0.0, -0.24, -0.55)
	_fp_watering_can.visible = false
	_hands_root.add_child(_fp_watering_can)

	var metal_mat := StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.56, 0.64, 0.70)
	metal_mat.metallic = 0.45
	metal_mat.roughness = 0.35

	var can_body := MeshInstance3D.new()
	can_body.rotation_degrees = Vector3(-34.0, 0.0, 0.0)
	var can_cm := CylinderMesh.new()
	can_cm.top_radius = 0.095
	can_cm.bottom_radius = 0.11
	can_cm.height = 0.22
	can_cm.material = metal_mat
	can_body.mesh = can_cm
	_fp_watering_can.add_child(can_body)

	var spout := MeshInstance3D.new()
	spout.position = Vector3(0.0, -0.02, -0.17)
	spout.rotation_degrees = Vector3(-68.0, 0.0, 0.0)
	var sp_cm := CylinderMesh.new()
	sp_cm.top_radius = 0.028
	sp_cm.bottom_radius = 0.018
	sp_cm.height = 0.22
	sp_cm.material = metal_mat
	spout.mesh = sp_cm
	_fp_watering_can.add_child(spout)

	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.30, 0.76, 1.0, 0.85)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.roughness = 0.1
	_fp_water_drops.clear()
	for di in range(8):
		var d_mi := MeshInstance3D.new()
		var dsp := SphereMesh.new()
		dsp.radius = 0.016
		dsp.height = 0.042
		dsp.material = drop_mat
		d_mi.mesh = dsp
		_fp_watering_can.add_child(d_mi)
		_fp_water_drops.append(d_mi)


func start_hand_work(mode: String) -> void:
	_hand_work_mode = mode
	_hand_work_time = 0.0
	_saved_phone_vis = _held_phone_node != null and _held_phone_node.visible
	_saved_wheat_vis = _held_wheat_node != null and _held_wheat_node.visible
	if _held_phone_node:
		_held_phone_node.visible = false
	if _held_wheat_node:
		_held_wheat_node.visible = false

	_hands_root.visible = true
	_fp_watering_can.visible = (mode == "water")
	_fp_seedling.visible = (mode == "plant")


func stop_hand_work() -> void:
	_hand_work_mode = ""
	if _hands_root:
		_hands_root.visible = false
	if _held_phone_node:
		_held_phone_node.visible = _saved_phone_vis
	if _held_wheat_node:
		_held_wheat_node.visible = _saved_wheat_vis


func _process(delta: float) -> void:
	# Animate Underwater Oxygen / Breath
	if is_camera_underwater() and not in_boat:
		underwater_breath = maxf(0.0, underwater_breath - delta)
		if underwater_breath <= 0.0:
			_drown_tick += delta
			if _drown_tick >= 1.25:
				_drown_tick = 0.0
				take_damage(8)
	else:
		underwater_breath = minf(max_breath, underwater_breath + delta * 3.0)
		_drown_tick = 0.0

	# Animate First-Person 3D Working Hands!
	if _hand_work_mode == "" or _hands_root == null or not _hands_root.visible:
		return

	_hand_work_time += delta
	var t := _hand_work_time

	match _hand_work_mode:
		"mold":
			# Vigorous two-handed scrubbing & plucking mold off the garden bed
			_fp_hand_l.position = Vector3(-0.18 + sin(t * 9.5) * 0.06, -0.22 + cos(t * 9.5) * 0.035, -0.44 + sin(t * 9.5) * 0.07)
			_fp_hand_r.position = Vector3(0.18 - sin(t * 9.5) * 0.06, -0.22 - cos(t * 9.5) * 0.035, -0.44 - sin(t * 9.5) * 0.07)
			_fp_hand_l.rotation_degrees = Vector3(18.0 + sin(t * 9.5) * 16.0, 12.0, 10.0)
			_fp_hand_r.rotation_degrees = Vector3(18.0 - sin(t * 9.5) * 16.0, -12.0, -10.0)
		"plant":
			# Digging soil scoop + placing green seedling + patting soil around roots
			var cyc := fmod(t * 1.4, 1.0)
			var plunge := sin(cyc * PI)
			_fp_hand_l.position = Vector3(-0.14 + plunge * 0.03, -0.20 - plunge * 0.09, -0.44 - plunge * 0.07)
			_fp_hand_r.position = Vector3(0.14 - plunge * 0.03, -0.20 - plunge * 0.09, -0.44 - plunge * 0.07)
			_fp_hand_l.rotation_degrees = Vector3(24.0 * plunge, 15.0, 0.0)
			_fp_hand_r.rotation_degrees = Vector3(24.0 * plunge, -15.0, 0.0)
			_fp_seedling.position = Vector3(0.0, -0.20 - plunge * 0.09, -0.50 - plunge * 0.06)
		"water":
			# Both hands holding & sweeping the tilted 3D watering can while droplets stream out!
			var sway := sin(t * 2.4) * 0.14
			_fp_watering_can.position = Vector3(sway, -0.22 + sin(t * 4.8) * 0.015, -0.54)
			_fp_watering_can.rotation_degrees = Vector3(0.0, -sway * 45.0, 0.0)
			_fp_hand_l.position = Vector3(sway - 0.12, -0.23, -0.48)
			_fp_hand_r.position = Vector3(sway + 0.12, -0.21, -0.46)
			_fp_hand_l.rotation_degrees = Vector3(10.0, 22.0, 0.0)
			_fp_hand_r.rotation_degrees = Vector3(10.0, -22.0, 0.0)
			for di in range(_fp_water_drops.size()):
				var dp := fmod(t * 3.2 + float(di) * 0.14, 1.0)
				var spread := (float(di % 3) - 1.0) * 0.035 * dp
				_fp_water_drops[di].position = Vector3(spread, -0.08 - dp * 0.34, -0.28 - dp * 0.18)
		"wheat":
			# Gathering wide golden stalks inward with both arms & tying sheaf
			var reach := 0.5 + 0.5 * sin(t * 5.2)
			_fp_hand_l.position = Vector3(-0.26 + reach * 0.14, -0.22, -0.42 - reach * 0.08)
			_fp_hand_r.position = Vector3(0.26 - reach * 0.14, -0.22, -0.42 - reach * 0.08)
			_fp_hand_l.rotation_degrees = Vector3(8.0, 28.0 * reach, 0.0)
			_fp_hand_r.rotation_degrees = Vector3(8.0, -28.0 * reach, 0.0)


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


func _create_held_wheat_visual() -> void:
	_held_wheat_node = Node3D.new()
	_held_wheat_node.name = "HeldWheatStack"
	_held_wheat_node.position = Vector3(-0.27, -0.26, -0.42)
	_held_wheat_node.rotation_degrees = Vector3(22.0, 16.0, -14.0)
	_held_wheat_node.visible = false
	camera.add_child(_held_wheat_node)

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(0.95, 0.79, 0.22)
	gold_mat.roughness = 0.72

	var band_mat := StandardMaterial3D.new()
	band_mat.albedo_color = Color(0.80, 0.20, 0.16)

	var stalks := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.075
	cm.bottom_radius = 0.095
	cm.height = 0.34
	cm.material = gold_mat
	stalks.mesh = cm
	_held_wheat_node.add_child(stalks)

	var ribbon := MeshInstance3D.new()
	var rm := CylinderMesh.new()
	rm.top_radius = 0.082
	rm.bottom_radius = 0.082
	rm.height = 0.04
	rm.material = band_mat
	ribbon.mesh = rm
	_held_wheat_node.add_child(ribbon)


func equip_new_phone() -> void:
	has_new_phone = true
	if _held_phone_node and _hand_work_mode == "":
		_held_phone_node.visible = true
	_saved_phone_vis = true


func set_phone_in_hand_visible(vis: bool) -> void:
	_saved_phone_vis = vis
	if _held_phone_node and _hand_work_mode == "":
		_held_phone_node.visible = vis


func set_carrying_wheat(carrying: bool) -> void:
	_saved_wheat_vis = carrying
	if _held_wheat_node and _hand_work_mode == "":
		_held_wheat_node.visible = carrying


func enter_boat() -> void:
	in_boat = true
	_max_fall_vy = 0.0
	velocity = Vector3.ZERO
	neck.position.y = 1.15
	if _shadow_rig:
		_sh_leg_l.rotation.x = deg_to_rad(75.0)
		_sh_leg_r.rotation.x = deg_to_rad(75.0)


func exit_boat(exit_world_pos: Vector3) -> void:
	in_boat = false
	in_water = false
	_max_fall_vy = 0.0
	velocity = Vector3.ZERO
	global_position = exit_world_pos
	neck.position.y = _base_neck_y
	if _shadow_rig:
		_sh_leg_l.rotation.x = 0.0
		_sh_leg_r.rotation.x = 0.0


func set_controls_enabled(enabled: bool) -> void:
	controls_enabled = enabled
	set_physics_process(enabled)
	if _shadow_rig:
		_shadow_rig.visible = enabled or (_hand_work_mode != "")
	if enabled:
		camera.make_current()
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		velocity = Vector3.ZERO


func enter_water(surface_y: float) -> void:
	if in_boat:
		return
	in_water = true
	_max_fall_vy = 0.0
	water_surface_y = surface_y
	if velocity.y < -2.0:
		velocity.y *= 0.35


func exit_water() -> void:
	in_water = false


func is_camera_underwater() -> bool:
	return (not in_boat) and in_water and camera.global_position.y < water_surface_y


func look_in_direction(yaw_radians: float, pitch_radians: float = 0.0) -> void:
	neck.rotation.y = yaw_radians
	camera.rotation.x = clampf(pitch_radians, deg_to_rad(-80.0), deg_to_rad(80.0))
	if _shadow_rig:
		_shadow_rig.rotation.y = yaw_radians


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
		if _shadow_rig:
			_shadow_rig.rotation.y = neck.rotation.y


func _physics_process(delta: float) -> void:
	if not controls_enabled or in_boat:
		return

	var submerge_depth := water_surface_y - global_position.y
	var actively_in_water := in_water and submerge_depth > 0.12
	var was_on_floor := is_on_floor()

	if actively_in_water:
		_max_fall_vy = 0.0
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
			_max_fall_vy = minf(_max_fall_vy, velocity.y)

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

	if not was_on_floor and is_on_floor() and not actively_in_water:
		_emit_step(_detect_floor_surface(), true)
		if _max_fall_vy < -10.5:
			var dmg := clampi(int((absf(_max_fall_vy) - 9.8) * 11.0), 10, 55)
			take_damage(dmg)
		_max_fall_vy = 0.0
	elif is_on_floor():
		_max_fall_vy = 0.0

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

	if _shadow_rig:
		_shadow_rig.rotation.y = neck.rotation.y
		var swing_amp := clampf(horiz_speed / move_speed, 0.0, 1.35) * deg_to_rad(28.0)
		var sw := sin(_bob_time) * swing_amp
		_sh_arm_l.rotation.x = sw
		_sh_arm_r.rotation.x = -sw
		_sh_leg_l.rotation.x = -sw
		_sh_leg_r.rotation.x = sw

	if _held_phone_node and _held_phone_node.visible:
		_held_phone_node.position.y = -0.24 + sin(_bob_time * 0.5) * 0.008
	if _held_wheat_node and _held_wheat_node.visible:
		_held_wheat_node.position.y = -0.26 + cos(_bob_time * 0.5) * 0.008
