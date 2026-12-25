extends Node

@export var player_path: NodePath
@export var uncle_vanya_path: NodePath
@export var baba_lena_path: NodePath
@export var garden_path: NodePath
@export var water_area_path: NodePath
@export var hud_path: NodePath
@export var intro_cutscene_path: NodePath

var money: int = 0
var target_money: int = 100

var vanya_talked: bool = false
var vanya_paid: bool = false
var mold_cleaned: bool = false
var plants_planted: bool = false
var garden_watered: bool = false

var wheat_picked: bool = false
var lena_paid: bool = false
var celebration_shown: bool = false

var gameplay_active: bool = false
var dialogue_open: bool = false
var _dialogue_lines: Array[Dictionary] = []
var _dialogue_index: int = 0
var _dialogue_callback: Callable = Callable()

var _current_target_id: String = ""

@onready var player: CharacterBody3D = get_node(player_path)
@onready var uncle_vanya: Node3D = get_node(uncle_vanya_path)
@onready var baba_lena: Node3D = get_node(baba_lena_path)
@onready var garden: Node3D = get_node(garden_path)
@onready var water_area: Area3D = get_node(water_area_path)
@onready var hud: CanvasLayer = get_node(hud_path)
@onready var intro_cutscene: Node = get_node(intro_cutscene_path)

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
@onready var prompt_panel: PanelContainer = hud.get_node("InteractPromptPanel")
@onready var prompt_label: Label = hud.get_node("InteractPromptPanel/PromptLabel")
@onready var underwater_tint: ColorRect = hud.get_node("UnderwaterTint")

@onready var dialogue_panel: PanelContainer = hud.get_node("DialoguePanel")
@onready var speaker_label: Label = hud.get_node("DialoguePanel/Margin/VBox/SpeakerLabel")
@onready var dialogue_text: RichTextLabel = hud.get_node("DialoguePanel/Margin/VBox/DialogueText")


func _ready() -> void:
	prompt_panel.visible = false
	dialogue_panel.visible = false
	underwater_tint.visible = false

	new_plants.visible = false
	wet_patches.visible = false
	_set_garden_labels_visible(false)

	water_area.body_entered.connect(_on_water_body_entered)
	water_area.body_exited.connect(_on_water_body_exited)

	if intro_cutscene and intro_cutscene.has_signal("cutscene_finished"):
		intro_cutscene.connect("cutscene_finished", _on_intro_finished)
	else:
		gameplay_active = true

	_update_hud()


func _on_intro_finished() -> void:
	gameplay_active = true
	_update_hud()


func _on_water_body_entered(body: Node3D) -> void:
	if body == player and player.has_method("enter_water"):
		# Pond water surface sits at world y = -0.10
		player.call("enter_water", -0.10)


func _on_water_body_exited(body: Node3D) -> void:
	if body == player and player.has_method("exit_water"):
		player.call("exit_water")


func _set_garden_labels_visible(vis: bool) -> void:
	mold_label.visible = vis and not mold_cleaned
	plant_label.visible = vis and not plants_planted
	water_label.visible = vis and not garden_watered
	wheat_label.visible = vis and not wheat_picked


func _process(_delta: float) -> void:
	if player.has_method("is_camera_underwater"):
		underwater_tint.visible = bool(player.call("is_camera_underwater"))

	if not gameplay_active or dialogue_open:
		prompt_panel.visible = false
		return

	_update_interaction_target()


func _update_interaction_target() -> void:
	var ppos := player.global_position
	var best_id := ""
	var best_dist := 999.0
	var best_prompt := ""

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
			"id": "mold",
			"pos": mold_spot.global_position,
			"radius": 3.2,
			"prompt": "[E] Убрать плесень с грядок",
			"enabled": vanya_talked and not mold_cleaned,
		},
		{
			"id": "plant",
			"pos": plant_spot.global_position,
			"radius": 3.2,
			"prompt": "[E] Засадить пустые места новыми растениями",
			"enabled": vanya_talked and not plants_planted,
		},
		{
			"id": "water",
			"pos": water_spot.global_position,
			"radius": 3.2,
			"prompt": "[E] Полить огород из бочки",
			"enabled": vanya_talked and not garden_watered,
		},
		{
			"id": "wheat",
			"pos": wheat_spot.global_position,
			"radius": 3.4,
			"prompt": "[E] Сорвать немного пшеницы для бабы Лены",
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


func _is_garden_work_done() -> bool:
	return mold_cleaned and plants_planted and garden_watered


func _unhandled_input(event: InputEvent) -> void:
	if not gameplay_active:
		return

	if dialogue_open:
		if event is InputEventKey and event.pressed and not event.echo:
			if event.physical_keycode in [KEY_E, KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
				_advance_dialogue()
				get_viewport().set_input_as_handled()
				return
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_advance_dialogue()
			get_viewport().set_input_as_handled()
			return
		return

	if event.is_action_pressed("interact") and _current_target_id != "":
		_trigger_interaction(_current_target_id)
		get_viewport().set_input_as_handled()


func _trigger_interaction(target_id: String) -> void:
	match target_id:
		"vanya":
			_interact_uncle_vanya()
		"lena":
			_interact_baba_lena()
		"mold":
			_do_clean_mold()
		"plant":
			_do_plant_seedlings()
		"water":
			_do_water_garden()
		"wheat":
			_do_pick_wheat()


func _interact_uncle_vanya() -> void:
	if not vanya_talked:
		var lines: Array[Dictionary] = [
			{
				"speaker": "Мальчик",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Привет, дядя Ваня. Слушай, у меня тут телефон сломался, а телефон стоит в ближайшем магазине 100 рублей. Подскажешь, как мне накопить?»",
			},
			{
				"speaker": "Дядя Ваня",
				"color": Color(0.65, 0.92, 0.58),
				"text": "«Накопить легко. Поработай у кого-нибудь в деревне. Например, у меня тут огород весь уже в плесени. Помоги, пожалуйста, милок. А я тебе и дам денег.»",
			},
			{
				"speaker": "Дядя Ваня",
				"color": Color(0.65, 0.92, 0.58),
				"text": "«Всего лишь полить, добавить новые растения в пустые места и это всё засадить. И ещё я помню, баба Лена печёт хлеб, ей нужна пшеница. Я разрешаю тебе сорвать немного и отдать ей.»",
			},
			{
				"speaker": "Мальчик",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«А сколько денег ты мне дашь?»",
			},
			{
				"speaker": "Дядя Ваня",
				"color": Color(0.65, 0.92, 0.58),
				"text": "«Ну, думаю, где-то 70 рублей.»",
			},
		]
		_start_dialogue(lines, _on_vanya_intro_done)
	elif not vanya_paid and _is_garden_work_done():
		var pay_lines: Array[Dictionary] = [
			{
				"speaker": "Мальчик",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Дядя Ваня, я всё сделал: плесень убрал, новые растения в пустые места посадил и весь огород полил!»",
			},
			{
				"speaker": "Дядя Ваня",
				"color": Color(0.65, 0.92, 0.58),
				"text": "«Вот спасибо, милок! Огород теперь чистый да свежий. Держи свои 70 рублей, честно заработал!»",
			},
		]
		_start_dialogue(pay_lines, _on_vanya_reward)
	elif not vanya_paid:
		var todo: PackedStringArray = []
		if not mold_cleaned:
			todo.append("убрать плесень")
		if not plants_planted:
			todo.append("засадить пустые места")
		if not garden_watered:
			todo.append("полить грядки")
		var reminder: Array[Dictionary] = [
			{
				"speaker": "Дядя Ваня",
				"color": Color(0.65, 0.92, 0.58),
				"text": "«Заходи в калитку на огород, милок! Осталось ещё: %s. И не забудь сорвать немного пшеницы для бабы Лены — её синяя изба сразу за моим огородом.»" % ", ".join(todo),
			},
		]
		_start_dialogue(reminder)
	else:
		var after_lines: Array[Dictionary] = [
			{
				"speaker": "Дядя Ваня",
				"color": Color(0.65, 0.92, 0.58),
				"text": "«Спасибо за помощь с огородом! Если ещё не отнёс пшеницу бабе Лене — её дом сразу за восточной калиткой огорода.»" if not lena_paid else "«Ну что, накопил все 100 рублей? Ай да молодец!»",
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
		_update_hud()
		_check_goal_reached()


func _interact_baba_lena() -> void:
	if not vanya_talked:
		var pre_lines: Array[Dictionary] = [
			{
				"speaker": "Баба Лена",
				"color": Color(1.0, 0.78, 0.58),
				"text": "«Здравствуй, внучок! Я тут печь растопила, хлеб собираюсь печь. Поговори сперва с дядей Ваней у его избы — он вроде помощника по хозяйству искал.»",
			},
		]
		_start_dialogue(pre_lines)
	elif not lena_paid and not wheat_picked:
		var need_wheat_lines: Array[Dictionary] = [
			{
				"speaker": "Баба Лена",
				"color": Color(1.0, 0.78, 0.58),
				"text": "«Здравствуй, внучок! Мне для хлеба пшеница ой как нужна. Сорви немного золотой пшеницы на огороде дяди Вани и приноси мне!»",
			},
		]
		_start_dialogue(need_wheat_lines)
	elif not lena_paid and wheat_picked:
		var lena_lines: Array[Dictionary] = [
			{
				"speaker": "Мальчик",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Здравствуйте, баба Лена. Слушайте, мне дядя Ваня сказал, что вы печёте хлеб. И сказал принести немного пшеницы с его огорода.»",
			},
			{
				"speaker": "Баба Лена",
				"color": Color(1.0, 0.78, 0.58),
				"text": "«Спасибо, внучок. Давай я тебе дам 30 рублей. Я слышала ваш разговор с дядей Ваней и знаю, что тебе ещё нужно где-то 30 рублей. Так что держи.»",
			},
		]
		_start_dialogue(lena_lines, _on_lena_reward)
	else:
		var thanks_lines: Array[Dictionary] = [
			{
				"speaker": "Баба Лена",
				"color": Color(1.0, 0.78, 0.58),
				"text": "«Спасибо за пшеницу, внучок! Славный хлебушек получится. Беги за обновкой, как накопишь все 100 рублей!»",
			},
		]
		_start_dialogue(thanks_lines)


func _on_lena_reward() -> void:
	if not lena_paid:
		lena_paid = true
		money += 30
		_update_hud()
		_check_goal_reached()


func _do_clean_mold() -> void:
	mold_cleaned = true
	mold_visuals.visible = false
	mold_label.visible = false
	_update_hud()
	_check_garden_just_finished()


func _do_plant_seedlings() -> void:
	plants_planted = true
	empty_holes.visible = false
	new_plants.visible = true
	plant_label.visible = false
	_update_hud()
	_check_garden_just_finished()


func _do_water_garden() -> void:
	garden_watered = true
	dry_patches.visible = false
	wet_patches.visible = true
	water_label.visible = false
	_update_hud()
	_check_garden_just_finished()


func _do_pick_wheat() -> void:
	wheat_picked = true
	wheat_bundle.visible = false
	wheat_label.visible = false
	_update_hud()


func _check_garden_just_finished() -> void:
	if _is_garden_work_done() and not vanya_paid:
		var done_lines: Array[Dictionary] = [
			{
				"speaker": "💭 Мысли мальчика",
				"color": Color(0.62, 0.85, 1.0),
				"text": "«Отлично! Плесень убрал, пустые места засадил и весь огород полил. Пойду скажу дяде Ване и заберу 70 рублей!»",
			},
		]
		_start_dialogue(done_lines)


func _check_goal_reached() -> void:
	if money >= target_money and not celebration_shown:
		celebration_shown = true
		var win_lines: Array[Dictionary] = [
			{
				"speaker": "💭 Мысли мальчика",
				"color": Color(0.98, 0.88, 0.38),
				"text": "«Ура! У меня ровно %d рублей! Теперь хватит на новый телефон за 100 рублей!»" % money,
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


func _advance_dialogue() -> void:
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
	var task_text := ""
	if money >= target_money:
		task_text = "🎉 Цель выполнена: Накоплено 100 ₽ на новый телефон!"
	elif not vanya_talked:
		task_text = "📋 Цель: Поговорить с дядей Ваней у избы"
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
				parts.append("Сорвать пшеницу")
			else:
				parts.append("Отнести пшеницу бабе Лене (30 ₽)")
		task_text = "📋 " + "  •  ".join(parts)

	var inv := "  |  🌾 Пшеница" if (wheat_picked and not lena_paid) else ""
	quest_label.text = "%s   |   💰 Деньги: %d / %d ₽%s" % [task_text, money, target_money, inv]
