extends Node

@export var player_path: NodePath
@export var uncle_vanya_path: NodePath
@export var baba_lena_path: NodePath
@export var shop_path: NodePath
@export var garden_path: NodePath
@export var pond_path: NodePath
@export var treehouse_path: NodePath
@export var friends_group_path: NodePath
@export var friends_cutscene_path: NodePath
@export var hud_path: NodePath
@export var intro_cutscene_path: NodePath
@export var sfx_path: NodePath
@export var garden_work_duration: float = 5.0

const HERO_NAME := "Миша"

var money: int = 0
var target_money: int = 100

var vanya_talked: bool = false
var vanya_paid: bool = false
var mold_cleaned: bool = false
var plants_planted: bool = false
var garden_watered: bool = false

var wheat_picked: bool = false
var lena_paid: bool = false
var phone_bought: bool = false
var phone_placed_on_desk: bool = false
var celebration_shown: bool = false

var gameplay_active: bool = false
var dialogue_open: bool = false
var phone_game_open: bool = false
var working_task_id: String = ""
var work_elapsed: float = 0.0

var _dialogue_lines: Array[Dictionary] = []
var _dialogue_index: int = 0
var _dialogue_callback: Callable = Callable()

var _line_typing: bool = false
var _typed_chars: float = 0.0
var _chars_per_sec: float = 34.0
var _total_line_chars: int = 0
var _portraits: Dictionary = {}

var _current_target_id: String = ""
var _anim_time: float = 0.0
var _damage_flash_alpha: float = 0.0
var _fish_data: Array[Dictionary] = []

@onready var player: CharacterBody3D = get_node(player_path)
@onready var uncle_vanya: Node3D = get_node(uncle_vanya_path)
@onready var baba_lena: Node3D = get_node(baba_lena_path)
@onready var shop: Node3D = get_node(shop_path)
@onready var seller: Node3D = shop.get_node("Seller")
@onready var shop_phone_display: Node3D = shop.get_node("Interior/PhoneShowcase/PhoneDisplay")
@onready var shop_price_label: Label3D = shop.get_node("Interior/PhoneShowcase/PriceLabel")

@onready var garden: Node3D = get_node(garden_path)
@onready var pond: Node3D = get_node(pond_path)
@onready var water_area: Area3D = pond.get_node("WaterZone")
@onready var rowboat: StaticBody3D = pond.get_node("WoodenRowboat")
@onready var fish_school: Node3D = pond.get_node_or_null("FishSchool")

@onready var village_well: Node3D = get_parent().get_node_or_null("World/VillageScenery/VillageWell")
@onready var bread_table: Node3D = get_parent().get_node_or_null("World/BabaLenaBreadTable")

@onready var treehouse: Node3D = get_node(treehouse_path)
@onready var study_desk: Node3D = treehouse.get_node("Furniture/CozyDecor/StudyDesk")
@onready var desk_marker_label: Label3D = treehouse.get_node_or_null("Furniture/CozyDecor/DeskPhoneLabel")

@onready var friends_group: Node3D = get_node(friends_group_path)
@onready var kolya: Node3D = friends_group.get_node("Kolya")
@onready var friends_cutscene: Node = get_node(friends_cutscene_path)

@onready var hud: CanvasLayer = get_node(hud_path)
@onready var intro_cutscene: Node = get_node(intro_cutscene_path)
@onready var sfx: Node = get_node_or_null(sfx_path)

@onready var mold_spot: Node3D = garden.get_node("InteractiveTasks/MoldSpot")
@onready var mold_visuals: Node3D = mold_spot.get_node("MoldVisuals")
@onready var mold_label: Label3D = mold_spot.get_node("TaskLabel")

@onready var plant_spot: Node3D = garden.get_node("InteractiveTasks/PlantSpot")
@onready var empty_holes: Node3D = plant_spot.get_node("EmptyHoles")
@onready var new_plants: Node3D = plant_spot.get_node("NewPlants")
@onready var plant_label: Label3D = plant_spot.get_node("TaskLabel")

@onready var water_spot: Node3D = garden.get_node("InteractiveTasks/WaterSpot")
@onready var dry_patches: Node3D = water_spot.get_node("DrySoilPatches")
@onready var wet_patches: Node3D = water_spot.get_node("WetSoilPatches")
@onready var water_label: Label3D = water_spot.get_node("TaskLabel")

@onready var wheat_spot: Node3D = garden.get_node("InteractiveTasks/WheatSpot")
@onready var wheat_bundle: Node3D = wheat_spot.get_node("SheafVisual")
@onready var wheat_label: Label3D = wheat_spot.get_node("TaskLabel")

@onready var quest_label: Label = hud.get_node("QuestPanel/VBox/QuestLabel")
@onready var health_bar: ProgressBar = hud.get_node_or_null("QuestPanel/VBox/HealthRow/HealthBar")
@onready var health_label: Label = hud.get_node_or_null("QuestPanel/VBox/HealthRow/HealthValueLabel")
@onready var breath_label: Label = hud.get_node_or_null("QuestPanel/VBox/HealthRow/BreathLabel")
@onready var damage_flash: ColorRect = hud.get_node_or_null("DamageFlash")

@onready var work_panel: PanelContainer = hud.get_node_or_null("WorkProgressPanel")
@onready var work_title_label: Label = hud.get_node_or_null("WorkProgressPanel/VBox/WorkTitleLabel")
@onready var work_bar: ProgressBar = hud.get_node_or_null("WorkProgressPanel/VBox/WorkBar")
@onready var work_time_label: Label = hud.get_node_or_null("WorkProgressPanel/VBox/WorkTimeLabel")

@onready var prompt_panel: PanelContainer = hud.get_node("InteractPromptPanel")
@onready var prompt_label: Label = hud.get_node("InteractPromptPanel/PromptLabel")
@onready var underwater_tint: ColorRect = hud.get_node("UnderwaterTint")
@onready var crosshair: Control = hud.get_node_or_null("Crosshair")
@onready var phone_minigame: Control = hud.get_node_or_null("PhoneMinigame")

@onready var dialogue_panel: PanelContainer = hud.get_node("DialoguePanel")
@onready var speaker_label: Label = hud.get_node("DialoguePanel/Margin/HBox/VBox/SpeakerLabel")
@onready var dialogue_text: RichTextLabel = hud.get_node("DialoguePanel/Margin/HBox/VBox/DialogueText")
@onready var portrait_rect: TextureRect = hud.get_node_or_null("DialoguePanel/Margin/HBox/PortraitRect")


func _ready() -> void:
	prompt_panel.visible = false
	dialogue_panel.visible = false
	underwater_tint.visible = false
	if work_panel:
		work_panel.visible = false
	if damage_flash:
		damage_flash.visible = false
	if desk_marker_label:
		desk_marker_label.visible = false

	if player.has_signal("health_changed"):
		player.connect("health_changed", _on_player_health_changed)
	if player.has_signal("player_damaged"):
		player.connect("player_damaged", _on_player_damaged)

	if phone_minigame:
		phone_minigame.visible = false
		if phone_minigame.has_signal("phone_closed"):
			phone_minigame.connect("phone_closed", _on_phone_game_closed)

	if friends_cutscene and friends_cutscene.has_signal("friends_scene_finished"):
		friends_cutscene.connect("friends_scene_finished", _on_friends_scene_finished)

	for pid in ["misha", "vanya", "lena", "seller", "kolya"]:
		var ppath := "res://assets/textures/portrait_%s.png" % pid
		if ResourceLoader.exists(ppath):
			_portraits[pid] = load(ppath)

	new_plants.visible = false
	wet_patches.visible = false
	_set_garden_labels_visible(false)

	water_area.body_entered.connect(_on_water_body_entered)
	water_area.body_exited.connect(_on_water_body_exited)

	if fish_school:
		for i in range(fish_school.get_child_count()):
			var f := fish_school.get_child(i) as Node3D
			if f:
				_fish_data.append({
					"node": f,
					"center": f.position,
					"radius": 2.2 + float(i % 4) * 0.85,
					"speed": 0.55 + float(i % 3) * 0.22,
					"phase": float(i) * 1.1,
				})

	if intro_cutscene and intro_cutscene.has_signal("cutscene_finished"):
		intro_cutscene.connect("cutscene_finished", _on_intro_finished)
	else:
		gameplay_active = true

	_on_player_health_changed(int(player.get("health")), int(player.get("max_health")))
	_update_hud()


func _on_player_health_changed(cur: int, mx: int) -> void:
	if health_bar:
		health_bar.max_value = float(mx)
		health_bar.value = float(cur)
	if health_label:
		health_label.text = "❤️ Здоровье: %d / %d" % [cur, mx]


func _on_player_damaged() -> void:
	_damage_flash_alpha = 0.42
	if damage_flash:
		damage_flash.visible = true
		damage_flash.color.a = _damage_flash_alpha


func _play_sfx(sound_name: String) -> void:
	if sfx and sfx.has_method("play"):
		sfx.call("play", sound_name)


func _on_intro_finished() -> void:
	gameplay_active = true
	_update_hud()


func _on_water_body_entered(body: Node3D) -> void:
	if body == player and not bool(rowboat.get("occupied")) and player.has_method("enter_water"):
		player.call("enter_water", -0.10)
		_play_sfx("splash")


func _on_water_body_exited(body: Node3D) -> void:
	if body == player and player.has_method("exit_water"):
		player.call("exit_water")


func _set_garden_labels_visible(vis: bool) -> void:
	mold_label.visible = vis and not mold_cleaned
	plant_label.visible = vis and not plants_planted
	water_label.visible = vis and not garden_watered
	wheat_label.visible = vis and not wheat_picked


func _process(delta: float) -> void:
	_anim_time += delta
	_animate_world(delta)
	_process_dialogue_speech(delta)
	_process_damage_flash(delta)
	_process_breath_ui()

	if working_task_id != "":
		_process_garden_hand_work(delta)
		return

	if player.has_method("is_camera_underwater"):
		underwater_tint.visible = bool(player.call("is_camera_underwater"))

	var friends_running := friends_cutscene != null and bool(friends_cutscene.get("running"))

	if crosshair:
		crosshair.visible = gameplay_active and not dialogue_open and not phone_game_open and not friends_running

	if not gameplay_active or dialogue_open or phone_game_open or friends_running:
		if not friends_running:
			prompt_panel.visible = false
		return

	if phone_bought and not phone_placed_on_desk and not bool(rowboat.get("occupied")):
		if player.global_position.distance_to(study_desk.global_position) < 2.25:
			_start_home_and_friends_scene()
			return

	if bool(rowboat.get("occupied")):
		_current_target_id = "boat_exit"
		prompt_label.text = "🚣 В лодке: W/S — грести | A/D — поворот | [E] — выйти на пирс/берег"
		prompt_panel.visible = true
		return

	_update_interaction_target()


func _process_damage_flash(delta: float) -> void:
	if _damage_flash_alpha > 0.0:
		_damage_flash_alpha = maxf(0.0, _damage_flash_alpha - delta * 1.1)
		if damage_flash:
			damage_flash.color.a = _damage_flash_alpha
			if _damage_flash_alpha <= 0.005:
				damage_flash.visible = false


func _process_breath_ui() -> void:
	if breath_label == null:
		return
	var uw := player.has_method("is_camera_underwater") and bool(player.call("is_camera_underwater"))
	var br := float(player.get("underwater_breath"))
	var mx := float(player.get("max_breath"))
	if uw or br < mx - 0.1:
		breath_label.visible = true
		breath_label.text = "  |  🫧 Воздух: %.0f сек" % ceilf(br)
	else:
		breath_label.visible = false


# 5-SECOND REALISTIC GARDEN HAND-WORK SYSTEM ("задержку 5 секунд со звучкой, чтобы делал руками")
func _begin_garden_hand_work(task_id: String) -> void:
	working_task_id = task_id
	work_elapsed = 0.0
	prompt_panel.visible = false
	if crosshair:
		crosshair.visible = false

	# Face toward the target bed spot and tilt view slightly down so working 3D hands & bed are clearly visible!
	var spot_pos := Vector3.ZERO
	var title_txt := ""
	var work_sfx_key := ""
	var work_vo_key := ""

	match task_id:
		"mold":
			spot_pos = mold_spot.global_position
			title_txt = "🧤 Миша убирает сорняки руками..."
			work_sfx_key = "work_mold"
			work_vo_key = "work_vo_mold"
		"plant":
			spot_pos = plant_spot.global_position
			title_txt = "🌱 Миша сажает новые растения руками..."
			work_sfx_key = "work_plant"
			work_vo_key = "work_vo_plant"
			new_plants.visible = true
			for ch in new_plants.get_children():
				(ch as Node3D).visible = false
		"water":
			spot_pos = water_spot.global_position + Vector3(1.5, 0.0, 0.0)
			title_txt = "💧 Миша поливает грядки из лейки..."
			work_sfx_key = "work_water"
			work_vo_key = "work_vo_water"
			wet_patches.visible = true
			for ch in wet_patches.get_children():
				(ch as Node3D).scale = Vector3(0.05, 1.0, 0.05)
		"wheat":
			spot_pos = wheat_spot.global_position
			title_txt = "🌾 Миша собирает руками стог пшеницы..."
			work_sfx_key = "work_wheat"
			work_vo_key = "work_vo_wheat"

	var dir_to_spot := spot_pos - player.global_position
	if Vector2(dir_to_spot.x, dir_to_spot.z).length() > 0.15:
		var yaw := atan2(-dir_to_spot.x, -dir_to_spot.z)
		player.call("look_in_direction", yaw, deg_to_rad(-22.0))

	player.call("start_hand_work", task_id)
	player.call("set_controls_enabled", false)

	if sfx:
		if sfx.has_method("play_work_sound"):
			sfx.call("play_work_sound", work_sfx_key)
		if sfx.has_method("play_vo"):
			sfx.call("play_vo", work_vo_key, "misha")

	if work_panel:
		work_title_label.text = title_txt
		work_bar.max_value = garden_work_duration
		work_bar.value = 0.0
		work_time_label.text = "Осталось: %.1f сек" % garden_work_duration
		work_panel.visible = true


func _process_garden_hand_work(delta: float) -> void:
	work_elapsed += delta
	var ratio := clampf(work_elapsed / maxf(garden_work_duration, 0.05), 0.0, 1.0)

	if work_panel:
		work_bar.value = minf(work_elapsed, garden_work_duration)
		work_time_label.text = "Осталось: %.1f сек" % maxf(0.0, garden_work_duration - work_elapsed)

	# Progressive 3D transformation on the garden bed while Misha works with his hands!
	match working_task_id:
		"mold":
			var total_m := mold_visuals.get_child_count()
			var hidden_cnt := int(floor(ratio * float(total_m)))
			for i in range(total_m):
				(mold_visuals.get_child(i) as Node3D).visible = (i >= hidden_cnt)
		"plant":
			var total_p := new_plants.get_child_count()
			var shown_cnt := int(floor(ratio * float(total_p)))
			for i in range(total_p):
				(new_plants.get_child(i) as Node3D).visible = (i < shown_cnt)
			var total_h := empty_holes.get_child_count()
			var holes_hidden := int(floor(ratio * float(total_h)))
			for i in range(total_h):
				(empty_holes.get_child(i) as Node3D).visible = (i >= holes_hidden)
		"water":
			var s := clampf(0.05 + ratio * 0.95, 0.05, 1.0)
			for ch in wet_patches.get_children():
				(ch as Node3D).scale = Vector3(s, 1.0, s)

	if work_elapsed >= garden_work_duration:
		var finished_id := working_task_id
		working_task_id = ""
		if work_panel:
			work_panel.visible = false
		if sfx:
			if sfx.has_method("stop_work_sound"):
				sfx.call("stop_work_sound")
			if sfx.has_method("stop_voice"):
				sfx.call("stop_voice")
		player.call("stop_hand_work")
		player.call("set_controls_enabled", true)

		match finished_id:
			"mold":
				_finish_clean_mold()
			"plant":
				_finish_plant_seedlings()
			"water":
				_finish_water_garden()
			"wheat":
				_finish_pick_wheat()


func _process_dialogue_speech(delta: float) -> void:
	if not dialogue_open or not _line_typing:
		return

	_typed_chars += delta * _chars_per_sec
	var count := int(_typed_chars)
	dialogue_text.visible_characters = count

	if count >= _total_line_chars:
		_line_typing = false
		dialogue_text.visible_characters = -1


func _animate_world(delta: float) -> void:
	if shop_phone_display and shop_phone_display.visible:
		shop_phone_display.rotate_y(delta * 1.35)

	for fd in _fish_data:
		var fn := fd["node"] as Node3D
		var c := fd["center"] as Vector3
		var r := float(fd["radius"])
		var spd := float(fd["speed"])
		var ang := _anim_time * spd + float(fd["phase"])
		var next_pos := Vector3(c.x + cos(ang) * r, c.y + sin(_anim_time * 1.6 + float(fd["phase"])) * 0.08, c.z + sin(ang) * r)
		var tangent := Vector3(-sin(ang), 0.0, cos(ang))
		fn.position = next_pos
		if tangent.length_squared() > 0.01:
			fn.rotation.y = atan2(-tangent.x, -tangent.z)


func _update_interaction_target() -> void:
	var ppos := player.global_position
	var best_id := ""
	var best_dist := 999.0
	var best_prompt := ""
	var need_heal := int(player.get("health")) < int(player.get("max_health"))

	var candidates: Array[Dictionary] = [
		{
			"id": "vanya",
			"pos": uncle_vanya.global_position + Vector3(0.0, 1.0, 0.0),
			"radius": 3.5,
			"prompt": _get_vanya_prompt(),
			"enabled": true,
		},
		{
			"id": "lena",
			"pos": baba_lena.global_position + Vector3(0.0, 1.0, 0.0),
			"radius": 3.5,
			"prompt": "[E] Поговорить с бабой Леной",
			"enabled": true,
		},
		{
			"id": "seller",
			"pos": shop_phone_display.global_position,
			"radius": 3.4,
			"prompt": _get_seller_prompt(),
			"enabled": true,
		},
		{
			"id": "kolya",
			"pos": kolya.global_position + Vector3(0.0, 1.2, 0.0),
			"radius": 3.8,
			"prompt": "[E] Поговорить с Колей и ребятами",
			"enabled": true,
		},
		{
			"id": "boat_enter",
			"pos": rowboat.global_position + Vector3(0.0, 0.4, 0.0),
			"radius": 4.2,
			"prompt": "[E] Сесть в лодку и поплыть по озеру",
			"enabled": not bool(rowboat.get("occupied")),
		},
		{
			"id": "desk_phone",
			"pos": study_desk.global_position,
			"radius": 3.2,
			"prompt": "[E] Положить новый телефон на стол" if not phone_placed_on_desk else "[E] Поиграть в телефон за столом",
			"enabled": phone_bought,
		},
		{
			"id": "well_drink",
			"pos": village_well.global_position if village_well else Vector3(999, 999, 999),
			"radius": 2.9,
			"prompt": "[E] Попить студёной воды из колодца (+30 ❤️)" if need_heal else "[E] Колодец (здоровье полное: 100/100 ❤️)",
			"enabled": village_well != null,
		},
		{
			"id": "bread_eat",
			"pos": bread_table.global_position if bread_table else Vector3(999, 999, 999),
			"radius": 2.6,
			"prompt": "[E] Перекусить тёплым хлебом (+40 ❤️)",
			"enabled": bread_table != null and need_heal,
		},
		{
			"id": "mold",
			"pos": mold_spot.global_position,
			"radius": 3.2,
			"prompt": "[E] Убрать сорняки руками (5 сек)",
			"enabled": vanya_talked and not mold_cleaned,
		},
		{
			"id": "plant",
			"pos": plant_spot.global_position,
			"radius": 3.2,
			"prompt": "[E] Засадить пустые места руками (5 сек)",
			"enabled": vanya_talked and not plants_planted,
		},
		{
			"id": "water",
			"pos": water_spot.global_position,
			"radius": 3.2,
			"prompt": "[E] Полить огород из лейки (5 сек)",
			"enabled": vanya_talked and not garden_watered,
		},
		{
			"id": "wheat",
			"pos": wheat_spot.global_position,
			"radius": 3.4,
			"prompt": "[E] Собрать руками один стог пшеницы (5 сек)",
			"enabled": vanya_talked and not wheat_picked,
		},
	]

	for c in candidates:
		if not bool(c["enabled"]):
			continue
		var d := ppos.distance_to(c["pos"] as Vector3)
		if d <= float(c["radius"]) and d < best_dist:
			best_dist = d
			best_id = String(c["id"])
			best_prompt = String(c["prompt"])

	_current_target_id = best_id
	if best_id != "":
		prompt_label.text = best_prompt
		prompt_panel.visible = true
	else:
		prompt_panel.visible = false


func _get_vanya_prompt() -> String:
	if vanya_talked and not vanya_paid and _is_garden_work_done():
		return "[E] Сказать дяде Ване, что огород готов (забрать 70 ₽)"
	return "[E] Поговорить с дядей Ваней"


func _get_seller_prompt() -> String:
	if phone_bought:
		return "[E] Поговорить с продавцом"
	if money >= target_money:
		return "[E] Купить новый телефон у продавца (100 ₽)"
	return "[E] Спросить продавца про телефон за 100 ₽"


func _is_garden_work_done() -> bool:
	return mold_cleaned and plants_planted and garden_watered


func _unhandled_input(event: InputEvent) -> void:
	if not gameplay_active or working_task_id != "":
		return
	if friends_cutscene != null and bool(friends_cutscene.get("running")):
		return

	if phone_game_open:
		if event.is_action_pressed("toggle_phone") or event.is_action_pressed("ui_cancel"):
			if phone_minigame:
				phone_minigame.call("close_phone")
			get_viewport().set_input_as_handled()
		return

	if dialogue_open:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				_on_dialogue_key_or_click()
				get_viewport().set_input_as_handled()
				return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_on_dialogue_key_or_click()
			get_viewport().set_input_as_handled()
			return
		return

	if event.is_action_pressed("toggle_phone") and phone_bought and phone_minigame and not bool(rowboat.get("occupied")):
		_open_phone_game()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact"):
		if bool(rowboat.get("occupied")):
			rowboat.call("disembark")
			_current_target_id = ""
			get_viewport().set_input_as_handled()
			return
		elif _current_target_id != "":
			_trigger_interaction(_current_target_id)
			get_viewport().set_input_as_handled()


func _on_dialogue_key_or_click() -> void:
	if _line_typing:
		_line_typing = false
		dialogue_text.visible_characters = -1
	else:
		_advance_dialogue()


func _open_phone_game() -> void:
	phone_game_open = true
	prompt_panel.visible = false
	player.call("set_controls_enabled", false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_play_sfx("blip")
	phone_minigame.call("open_phone", sfx)


func _on_phone_game_closed() -> void:
	phone_game_open = false
	_play_sfx("blip")
	player.call("set_controls_enabled", true)


func _trigger_interaction(target_id: String) -> void:
	match target_id:
		"vanya":
			_interact_uncle_vanya()
		"lena":
			_interact_baba_lena()
		"seller":
			_interact_seller()
		"kolya":
			_interact_kolya()
		"boat_enter":
			rowboat.call("board_boat", player, sfx)
		"desk_phone":
			if not phone_placed_on_desk:
				_start_home_and_friends_scene()
			else:
				_open_phone_game()
		"well_drink":
			if not bool(player.call("heal", 30)):
				_play_sfx("splash")
		"bread_eat":
			player.call("heal", 40)
		"mold", "plant", "water", "wheat":
			_begin_garden_hand_work(target_id)


func _start_home_and_friends_scene() -> void:
	if phone_placed_on_desk:
		return
	phone_placed_on_desk = true
	if desk_marker_label:
		desk_marker_label.visible = false
	_update_hud()
	friends_cutscene.call("play_scene", hud, _portraits)


func _on_friends_scene_finished() -> void:
	_update_hud()


func _interact_kolya() -> void:
	if phone_placed_on_desk:
		var after_k: Array[Dictionary] = [
			{
				"speaker": "Коля",
				"voice": "kolya",
				"vo": "kolya_chat_after",
				"color": Color(1.0, 0.78, 0.42),
				"text": "«Классно! Крутой у тебя телефон, Миша! Дашь потом поиграть?»",
			},
		]
		_start_dialogue(after_k)
	elif phone_bought:
		var pre_desk: Array[Dictionary] = [
			{
				"speaker": HERO_NAME,
				"voice": "misha",
				"vo": "friends_misha_brag",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Братки, я купил новый телефон!»",
			},
			{
				"speaker": "Коля",
				"voice": "kolya",
				"vo": "friends_kolya_cool",
				"color": Color(1.0, 0.78, 0.42),
				"text": "«Классно!»",
			},
		]
		_start_dialogue(pre_desk)
	else:
		var before_k: Array[Dictionary] = [
			{
				"speaker": "Коля",
				"voice": "kolya",
				"vo": "kolya_chat_before",
				"color": Color(1.0, 0.78, 0.42),
				"text": "«Привет, Миша! Мы тут с пацанами во дворе гуляем. Слышали, у тебя телефон сломался?»",
			},
		]
		_start_dialogue(before_k)


func _interact_seller() -> void:
	if phone_bought:
		var bought_lines: Array[Dictionary] = [
			{
				"speaker": "Продавец",
				"voice": "seller",
				"vo": "seller_after",
				"color": Color(0.58, 0.94, 0.78),
				"text": "«Носи новый телефон с удовольствием, Миша! Нажми клавишу [F], чтобы включить на нём аркадную игру. Хорошего дня!»",
			},
		]
		_start_dialogue(bought_lines)
	elif money >= target_money:
		var buy_lines: Array[Dictionary] = [
			{
				"speaker": HERO_NAME,
				"voice": "misha",
				"vo": "seller_buy_1",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Можно мне вот этот телефон за 100 рублей?»",
			},
			{
				"speaker": "Продавец",
				"voice": "seller",
				"vo": "seller_buy_2",
				"color": Color(0.58, 0.94, 0.78),
				"text": "«Да, пожалуйста, держи. Твои 100 рублей.»",
			},
			{
				"speaker": HERO_NAME,
				"voice": "misha",
				"vo": "seller_buy_3",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Нате, держите.»",
			},
			{
				"speaker": "Продавец",
				"voice": "seller",
				"vo": "seller_buy_4",
				"color": Color(0.58, 0.94, 0.78),
				"text": "«Хорошего вам дня.»",
			},
			{
				"speaker": HERO_NAME,
				"voice": "misha",
				"vo": "seller_buy_5",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«До свидания.»",
			},
		]
		_start_dialogue(buy_lines, _on_phone_purchased)
	else:
		var need := target_money - money
		var seller_vo := "seller_need_100"
		var seller_txt := "«Да, Миша, новенький смартфон с игрой! Стоит 100 рублей. У тебя пока денег нет — подзаработай 100 ₽ в деревне и приходи!»"
		if money == 30:
			seller_vo = "seller_need_70"
			seller_txt = "«Да, Миша, новенький смартфон с игрой! Стоит 100 рублей. У тебя сейчас 30 ₽ — заработай ещё 70 ₽ в деревне и приходи!»"
		elif money == 70:
			seller_vo = "seller_need_30"
			seller_txt = "«Да, Миша, новенький смартфон с игрой! Стоит 100 рублей. У тебя сейчас 70 ₽ — заработай ещё 30 ₽ в деревне и приходи!»"
		elif money > 0:
			seller_txt = "«Да, Миша, новенький смартфон с игрой! Стоит 100 рублей. У тебя сейчас %d ₽ — заработай ещё %d ₽ в деревне и приходи!»" % [money, need]

		var browse_lines: Array[Dictionary] = [
			{
				"speaker": HERO_NAME,
				"voice": "misha",
				"vo": "seller_browse_misha",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Здравствуйте! Это тот самый новый телефон за 100 рублей?»",
			},
			{
				"speaker": "Продавец",
				"voice": "seller",
				"vo": seller_vo,
				"color": Color(0.58, 0.94, 0.78),
				"text": seller_txt,
			},
		]
		_start_dialogue(browse_lines)


func _on_phone_purchased() -> void:
	if phone_bought:
		return
	phone_bought = true
	money -= target_money
	_play_sfx("coin")
	if shop_phone_display:
		shop_phone_display.visible = false
	if shop_price_label:
		shop_price_label.text = "✅ ПРОДАНО"
		shop_price_label.modulate = Color(0.55, 0.95, 0.55)
	if desk_marker_label:
		desk_marker_label.visible = true
	if player.has_method("equip_new_phone"):
		player.call("equip_new_phone")
	_update_hud()

	var home_lines: Array[Dictionary] = [
		{
			"speaker": "💭 Мысли Миши",
			"voice": "misha",
			"vo": "misha_go_home",
			"color": Color(0.98, 0.88, 0.38),
			"text": "«Ура, у меня новый телефон! Пойду зайду к себе в домик, положу телефон на стол и похвастаюсь ребятам во дворе!»",
		},
	]
	call_deferred("_start_dialogue", home_lines)


func _interact_uncle_vanya() -> void:
	if not vanya_talked:
		var lines: Array[Dictionary] = [
			{
				"speaker": HERO_NAME,
				"voice": "misha",
				"vo": "vanya_intro_1",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Привет, дядя Ваня! Слушай, у меня тут телефон сломался, а телефон стоит в ближайшем магазине 100 рублей. Подскажешь, как мне накопить?»",
			},
			{
				"speaker": "Дядя Ваня",
				"voice": "vanya",
				"vo": "vanya_intro_2",
				"color": Color(0.65, 0.92, 0.58),
				"text": "«Накопить легко, Миша. Поработай у кого-нибудь в деревне. Например, у меня тут огород весь уже в сорняках. Помоги, пожалуйста, милок, а я тебе и дам денег.»",
			},
			{
				"speaker": "Дядя Ваня",
				"voice": "vanya",
				"vo": "vanya_intro_3",
				"color": Color(0.65, 0.92, 0.58),
				"text": "«Всего лишь полить, добавить новые растения в пустые места и это всё засадить. И ещё я помню, баба Лена печёт хлеб, ей нужна пшеница. Я разрешаю тебе собрать немного и отдать ей.»",
			},
			{
				"speaker": HERO_NAME,
				"voice": "misha",
				"vo": "vanya_intro_4",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«А сколько денег ты мне дашь?»",
			},
			{
				"speaker": "Дядя Ваня",
				"voice": "vanya",
				"vo": "vanya_intro_5",
				"color": Color(0.65, 0.92, 0.58),
				"text": "«Ну, думаю, где-то 70 рублей.»",
			},
		]
		_start_dialogue(lines, _on_vanya_intro_done)
	elif not vanya_paid and _is_garden_work_done():
		var pay_lines: Array[Dictionary] = [
			{
				"speaker": HERO_NAME,
				"voice": "misha",
				"vo": "vanya_pay_1",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Дядя Ваня, я всё сделал: сорняки убрал, новые растения в пустые места посадил и весь огород полил!»",
			},
			{
				"speaker": "Дядя Ваня",
				"voice": "vanya",
				"vo": "vanya_pay_2",
				"color": Color(0.65, 0.92, 0.58),
				"text": "«Вот спасибо, Миша! Огород теперь чистый да свежий. Держи свои 70 рублей, честно заработал!»",
			},
		]
		_start_dialogue(pay_lines, _on_vanya_reward)
	elif not vanya_paid:
		var todo: PackedStringArray = []
		if not mold_cleaned:
			todo.append("убрать сорняки")
		if not plants_planted:
			todo.append("засадить пустые места")
		if not garden_watered:
			todo.append("полить грядки")
		var reminder: Array[Dictionary] = [
			{
				"speaker": "Дядя Ваня",
				"voice": "vanya",
				"vo": "vanya_remind",
				"color": Color(0.65, 0.92, 0.58),
				"text": "«Заходи в калитку на огород, Миша! Закончи дела на грядках (%s) и собери один стог пшеницы с грядки для бабы Лены — её синяя изба сразу за моим огородом.»" % ", ".join(todo),
			},
		]
		_start_dialogue(reminder)
	else:
		var vo_id := "vanya_after_bought" if phone_bought else ("vanya_after_lena" if not lena_paid else "vanya_after_100")
		var msg := "«Вижу, уже с обновкой ходишь, Миша! Молодец, сам заработал!»" if phone_bought else ("«Спасибо за помощь с огородом! Если ещё не отнёс стог пшеницы бабе Лене — её дом сразу за восточной калиткой огорода.»" if not lena_paid else "«Все 100 рублей собрал? Беги в магазин слева от моей избы, покупай телефон!»")
		var after_lines: Array[Dictionary] = [
			{
				"speaker": "Дядя Ваня",
				"voice": "vanya",
				"vo": vo_id,
				"color": Color(0.65, 0.92, 0.58),
				"text": msg,
			},
		]
		_start_dialogue(after_lines)


func _on_vanya_intro_done() -> void:
	vanya_talked = true
	_set_garden_labels_visible(true)
	_update_hud()


func _on_vanya_reward() -> void:
	if not vanya_paid:
		vanya_paid = true
		money += 70
		_play_sfx("coin")
		_update_hud()
		_check_goal_reached()


func _interact_baba_lena() -> void:
	if not vanya_talked:
		var pre_lines: Array[Dictionary] = [
			{
				"speaker": "Баба Лена",
				"voice": "lena",
				"vo": "lena_pre",
				"color": Color(1.0, 0.78, 0.58),
				"text": "«Здравствуй, Мишенька! Я тут печь растопила, хлеб собираюсь печь. Поговори сперва с дядей Ваней у его избы — он вроде помощника по хозяйству искал.»",
			},
		]
		_start_dialogue(pre_lines)
	elif not lena_paid and not wheat_picked:
		var need_wheat_lines: Array[Dictionary] = [
			{
				"speaker": "Баба Лена",
				"voice": "lena",
				"vo": "lena_need_wheat",
				"color": Color(1.0, 0.78, 0.58),
				"text": "«Здравствуй, Мишенька! Мне для хлеба пшеница ой как нужна. Собери один стог пшеницы с новой грядки на огороде дяди Вани и приноси мне!»",
			},
		]
		_start_dialogue(need_wheat_lines)
	elif not lena_paid and wheat_picked:
		var lena_lines: Array[Dictionary] = [
			{
				"speaker": HERO_NAME,
				"voice": "misha",
				"vo": "lena_main_1",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Здравствуйте, баба Лена. Слушайте, мне дядя Ваня сказал, что вы печёте хлеб. И сказал принести немного пшеницы с его огорода.»",
			},
			{
				"speaker": "Баба Лена",
				"voice": "lena",
				"vo": "lena_main_2",
				"color": Color(1.0, 0.78, 0.58),
				"text": "«Спасибо, внучок. Давай я тебе дам 30 рублей. Я слышала ваш разговор с дядей Ваней и знаю, что тебе ещё нужно где-то 30 рублей. Так что держи.»",
			},
		]
		_start_dialogue(lena_lines, _on_lena_reward)
	else:
		var l_vo := "lena_bought" if phone_bought else "lena_thanks"
		var lmsg := "«Ох, какой красивый телефон купил, Мишенька! Рада за тебя!»" if phone_bought else "«Спасибо за пшеницу, внучок! Славный хлебушек получится. Беги в сельский магазин за новым телефоном!»"
		var thanks_lines: Array[Dictionary] = [
			{
				"speaker": "Баба Лена",
				"voice": "lena",
				"vo": l_vo,
				"color": Color(1.0, 0.78, 0.58),
				"text": lmsg,
			},
		]
		_start_dialogue(thanks_lines)


func _on_lena_reward() -> void:
	if not lena_paid:
		lena_paid = true
		money += 30
		if player.has_method("set_carrying_wheat"):
			player.call("set_carrying_wheat", false)
		_play_sfx("coin")
		_update_hud()
		_check_goal_reached()


func _finish_clean_mold() -> void:
	mold_cleaned = true
	mold_visuals.visible = false
	mold_label.visible = false
	_play_sfx("task")
	_update_hud()
	_check_garden_just_finished()


func _finish_plant_seedlings() -> void:
	plants_planted = true
	empty_holes.visible = false
	new_plants.visible = true
	for ch in new_plants.get_children():
		(ch as Node3D).visible = true
	plant_label.visible = false
	_play_sfx("task")
	_update_hud()
	_check_garden_just_finished()


func _finish_water_garden() -> void:
	garden_watered = true
	dry_patches.visible = false
	wet_patches.visible = true
	for ch in wet_patches.get_children():
		(ch as Node3D).scale = Vector3.ONE
	water_label.visible = false
	_play_sfx("task")
	_update_hud()
	_check_garden_just_finished()


func _finish_pick_wheat() -> void:
	wheat_picked = true
	wheat_bundle.visible = false
	wheat_label.visible = false
	if player.has_method("set_carrying_wheat"):
		player.call("set_carrying_wheat", true)
	_play_sfx("task")
	_update_hud()


func _check_garden_just_finished() -> void:
	if _is_garden_work_done() and not vanya_paid:
		var done_lines: Array[Dictionary] = [
			{
				"speaker": "💭 Мысли Миши",
				"voice": "misha",
				"vo": "misha_garden_done",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Отлично! Сорняки убрал, пустые места засадил и весь огород полил. Пойду скажу дяде Ване и заберу 70 рублей!»",
			},
		]
		_start_dialogue(done_lines)


func _check_goal_reached() -> void:
	if money >= target_money and not celebration_shown and not phone_bought:
		celebration_shown = true
		var win_lines: Array[Dictionary] = [
			{
				"speaker": "💭 Мысли Миши",
				"voice": "misha",
				"vo": "misha_goal_100",
				"color": Color(0.98, 0.88, 0.38),
				"text": "«Ура! Я накопил ровно 100 рублей! Побегу в деревенский магазин и куплю новый телефон за 100 рублей!»",
			},
		]
		call_deferred("_start_dialogue", win_lines)


func _start_dialogue(lines: Array[Dictionary], on_complete: Callable = Callable()) -> void:
	if lines.is_empty():
		return
	dialogue_open = true
	_dialogue_lines = lines
	_dialogue_index = 0
	_dialogue_callback = on_complete
	prompt_panel.visible = false
	player.call("set_controls_enabled", false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dialogue_panel.visible = true
	_show_current_dialogue_line()


func _show_current_dialogue_line() -> void:
	var entry: Dictionary = _dialogue_lines[_dialogue_index]
	speaker_label.text = String(entry["speaker"])
	speaker_label.modulate = entry.get("color", Color.WHITE) as Color
	dialogue_text.text = String(entry["text"])

	var portrait_id := String(entry.get("voice", "misha"))
	if portrait_rect and _portraits.has(portrait_id):
		portrait_rect.texture = _portraits[portrait_id]

	var vo_dur := 0.0
	var vo_id := String(entry.get("vo", ""))
	if vo_id != "" and sfx and sfx.has_method("play_vo"):
		vo_dur = float(sfx.call("play_vo", vo_id, portrait_id))

	_total_line_chars = dialogue_text.get_total_character_count()
	if vo_dur > 0.4:
		_chars_per_sec = clampf(float(_total_line_chars) / (vo_dur * 0.92), 16.0, 48.0)
	else:
		_chars_per_sec = 36.0

	dialogue_text.visible_characters = 0
	_typed_chars = 0.0
	_line_typing = true


func _advance_dialogue() -> void:
	if sfx and sfx.has_method("stop_voice"):
		sfx.call("stop_voice")
	_line_typing = false
	_dialogue_index += 1
	if _dialogue_index < _dialogue_lines.size():
		_show_current_dialogue_line()
	else:
		dialogue_open = false
		dialogue_panel.visible = false
		player.call("set_controls_enabled", true)
		var cb := _dialogue_callback
		_dialogue_callback = Callable()
		if cb.is_valid():
			cb.call()


func _update_hud() -> void:
	if phone_placed_on_desk:
		quest_label.text = "👦 %s  |  🎉 Друзья в восторге! [F] — играть в телефон, на озере ждёт лодка!" % HERO_NAME
		return

	if phone_bought:
		quest_label.text = "👦 %s  |  🏠 Зайти в свой домик на дереве и положить телефон на стол!  |  [F] — игра" % HERO_NAME
		return

	var task_text := ""
	if money >= target_money:
		task_text = "🏪 Купить телефон за 100 ₽ у продавца в магазине!"
	elif not vanya_talked:
		task_text = "📋 Поговорить с дядей Ваней у избы"
	else:
		var parts: PackedStringArray = []
		if not vanya_paid:
			if _is_garden_work_done():
				parts.append("Забрать 70 ₽ у дяди Вани")
			else:
				var done_cnt := int(mold_cleaned) + int(plants_planted) + int(garden_watered)
				parts.append("Огород (%d/3)" % done_cnt)
		if not lena_paid:
			if not wheat_picked:
				parts.append("Собрать 1 стог пшеницы с грядки")
			else:
				parts.append("Отнести стог пшеницы бабе Лене (30 ₽)")
		task_text = "📋 " + "  •  ".join(parts)

	var inv := "  |  🌾 Стог пшеницы" if (wheat_picked and not lena_paid) else ""
	quest_label.text = "👦 %s   |   %s   |   💰 %d / %d ₽%s" % [HERO_NAME, task_text, money, target_money, inv]
