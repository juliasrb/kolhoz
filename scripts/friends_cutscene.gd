extends Node

signal friends_scene_finished

@export var treehouse_path: NodePath
@export var boy_path: NodePath
@export var player_path: NodePath
@export var cutscene_camera_path: NodePath
@export var friends_group_path: NodePath
@export var sfx_path: NodePath

var running: bool = false
var completed: bool = false
var _advance_requested: bool = false

@onready var treehouse: Node3D = get_node(treehouse_path)
@onready var boy: Node3D = get_node(boy_path)
@onready var player: CharacterBody3D = get_node(player_path)
@onready var cam: Camera3D = get_node(cutscene_camera_path)
@onready var friends_group: Node3D = get_node(friends_group_path)
@onready var kolya: Node3D = friends_group.get_node("Kolya")
@onready var sfx: Node = get_node_or_null(sfx_path)

@onready var phone_on_desk: Node3D = treehouse.get_node("Furniture/CozyDecor/PhoneOnDesk")
@onready var shoulder_left: Node3D = boy.get_node("Pelvis/TorsoPivot/ShoulderLeft")
@onready var shoulder_right: Node3D = boy.get_node("Pelvis/TorsoPivot/ShoulderRight")
@onready var hip_left: Node3D = boy.get_node("Pelvis/HipLeft")
@onready var hip_right: Node3D = boy.get_node("Pelvis/HipRight")
@onready var torso_pivot: Node3D = boy.get_node("Pelvis/TorsoPivot")
@onready var neck_pivot: Node3D = boy.get_node("Pelvis/TorsoPivot/NeckPivot")


func _unhandled_input(event: InputEvent) -> void:
	if not running:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_TAB]:
			_advance_requested = true
			get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_advance_requested = true
		get_viewport().set_input_as_handled()


func _wait_or_advance(seconds: float) -> void:
	var el := 0.0
	_advance_requested = false
	while el < seconds and not _advance_requested:
		await get_tree().process_frame
		el += get_process_delta_time()


func play_scene(hud: CanvasLayer, portraits: Dictionary) -> void:
	if running or completed:
		return
	running = true

	var dlg_panel: PanelContainer = hud.get_node("DialoguePanel")
	var spk_lbl: Label = hud.get_node("DialoguePanel/Margin/HBox/VBox/SpeakerLabel")
	var dlg_txt: RichTextLabel = hud.get_node("DialoguePanel/Margin/HBox/VBox/DialogueText")
	var port_rect: TextureRect = hud.get_node_or_null("DialoguePanel/Margin/HBox/PortraitRect")
	var prompt_panel: Control = hud.get_node("InteractPromptPanel")

	prompt_panel.visible = false
	dlg_panel.visible = false
	player.call("set_controls_enabled", false)
	player.call("set_phone_in_hand_visible", false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	# Reset BoyActor to standing upright pose inside the treehouse doorway
	torso_pivot.rotation = Vector3.ZERO
	neck_pivot.rotation = Vector3.ZERO
	hip_left.rotation = Vector3.ZERO
	hip_right.rotation = Vector3.ZERO
	shoulder_left.rotation = Vector3.ZERO
	shoulder_right.rotation = Vector3(deg_to_rad(55.0), 0.0, 0.0)
	boy.visible = true
	boy.global_position = treehouse.to_global(Vector3(0.15, 0.0, -1.1))
	boy.rotation = Vector3(0.0, deg_to_rad(-135.0), 0.0)

	# Shot 1: Inside our cozy treehouse — Misha walks to his desk and places the new phone on the tabletop!
	cam.global_position = treehouse.to_global(Vector3(-0.35, 1.55, -0.35))
	cam.fov = 54.0
	cam.look_at(treehouse.to_global(Vector3(1.85, 0.92, 1.65)), Vector3.UP)
	cam.make_current()

	var walk_desk := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	walk_desk.tween_property(boy, "global_position", treehouse.to_global(Vector3(1.22, 0.0, 1.10)), 1.1)
	walk_desk.tween_property(boy, "rotation:y", deg_to_rad(-145.0), 0.7)
	if sfx and sfx.has_method("play_footstep"):
		sfx.call("play_footstep", "wood", false)
	await _wait_or_advance(0.55)
	if sfx and sfx.has_method("play_footstep"):
		sfx.call("play_footstep", "wood", false)
	await _wait_or_advance(0.60)

	# Reach out arm and place the shiny new smartphone onto the desk!
	var put_tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	put_tw.tween_property(shoulder_right, "rotation:x", deg_to_rad(78.0), 0.35)
	await _wait_or_advance(0.35)

	phone_on_desk.visible = true
	if sfx and sfx.has_method("play_footstep"):
		sfx.call("play_footstep", "wood", false)

	var lower_arm := create_tween().set_trans(Tween.TRANS_SINE)
	lower_arm.tween_property(shoulder_right, "rotation:x", 0.0, 0.35)
	await _wait_or_advance(0.75)

	# Shot 2: Cut to the sunny yard where Misha walks up to chubby Kolya & friends!
	var yard_meet_pos := friends_group.to_global(Vector3(0.0, 0.0, 2.35))
	var yard_start_pos := friends_group.to_global(Vector3(-1.4, 0.0, 4.1))
	boy.global_position = yard_start_pos
	boy.rotation = Vector3(0.0, deg_to_rad(-18.0), 0.0)

	cam.global_position = friends_group.to_global(Vector3(2.35, 1.52, 2.85))
	cam.fov = 52.0
	cam.look_at(friends_group.to_global(Vector3(-0.15, 1.05, 0.55)), Vector3.UP)

	var walk_yard := create_tween().set_parallel(true).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	walk_yard.tween_property(boy, "global_position", yard_meet_pos, 1.15)
	walk_yard.tween_property(boy, "rotation:y", deg_to_rad(0.0), 1.0)
	if sfx and sfx.has_method("play_footstep"):
		sfx.call("play_footstep", "grass", false)
	await _wait_or_advance(0.55)
	if sfx and sfx.has_method("play_footstep"):
		sfx.call("play_footstep", "grass", false)
	await _wait_or_advance(0.65)

	# Shot 3: Misha waves to the boys and says: "Братки, я купил новый телефон!"
	var wave_tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	wave_tw.tween_property(shoulder_right, "rotation", Vector3(deg_to_rad(125.0), 0.0, deg_to_rad(-15.0)), 0.35)

	dlg_panel.visible = true
	spk_lbl.text = "Миша"
	spk_lbl.modulate = Color(0.62, 0.85, 1.0)
	dlg_txt.text = "«Братки, я купил новый телефон!»"
	dlg_txt.visible_characters = -1
	if port_rect and portraits.has("misha"):
		port_rect.texture = portraits["misha"]

	var d1 := 2.4
	if sfx and sfx.has_method("play_vo"):
		d1 = maxf(1.8, float(sfx.call("play_vo", "friends_misha_brag", "misha")))
	await _wait_or_advance(d1 + 0.5)

	var arm_down := create_tween().set_trans(Tween.TRANS_SINE)
	arm_down.tween_property(shoulder_right, "rotation", Vector3.ZERO, 0.35)

	# Shot 4: Close-medium angle on chubby Kolya ("Коля, такой пузатый") grinning & saying: "Классно!"
	cam.global_position = friends_group.to_global(Vector3(-0.75, 1.32, 1.85))
	cam.fov = 46.0
	cam.look_at(kolya.global_position + Vector3(0.0, 1.02, 0.0), Vector3.UP)

	spk_lbl.text = "Коля"
	spk_lbl.modulate = Color(1.0, 0.78, 0.42)
	dlg_txt.text = "«Классно!»"
	if port_rect and portraits.has("kolya"):
		port_rect.texture = portraits["kolya"]

	var d2 := 1.6
	if sfx and sfx.has_method("play_vo"):
		d2 = maxf(1.4, float(sfx.call("play_vo", "friends_kolya_cool", "kolya")))
	await _wait_or_advance(d2 + 0.8)

	if sfx and sfx.has_method("stop_voice"):
		sfx.call("stop_voice")
	dlg_panel.visible = false

	# Handoff back to Misha first-person player standing right in front of Kolya & friends in the yard!
	boy.visible = false
	player.global_position = yard_meet_pos + Vector3(0.0, 0.05, 0.25)
	player.rotation = Vector3.ZERO
	player.call("look_in_direction", friends_group.global_rotation.y, deg_to_rad(-4.0))
	player.call("set_controls_enabled", true)

	running = false
	completed = true
	friends_scene_finished.emit()
