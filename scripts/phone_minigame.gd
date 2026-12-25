extends Control

signal phone_closed

var active: bool = false
var score: int = 0
var basket_x: float = 130.0
var items: Array[Dictionary] = []
var spawn_timer: float = 0.0
var sfx_node: Node = null

const SCREEN_W := 260.0
const SCREEN_H := 360.0

@onready var score_label: Label = $PhoneBody/Screen/ScoreLabel
@onready var play_area: Control = $PhoneBody/Screen/PlayArea


func open_phone(sfx: Node = null) -> void:
	sfx_node = sfx
	active = true
	visible = true
	score = 0
	basket_x = SCREEN_W * 0.5
	items.clear()
	spawn_timer = 0.2
	_update_score()
	play_area.queue_redraw()


func close_phone() -> void:
	if not active:
		return
	active = false
	visible = false
	phone_closed.emit()


func _process(delta: float) -> void:
	if not active:
		return

	var move_dir := Input.get_axis("move_left", "move_right")
	basket_x = clampf(basket_x + move_dir * 210.0 * delta, 28.0, SCREEN_W - 28.0)

	spawn_timer -= delta
	if spawn_timer <= 0.0:
		spawn_timer = randf_range(0.55, 0.95)
		items.append({
			"x": randf_range(24.0, SCREEN_W - 24.0),
			"y": -14.0,
			"speed": randf_range(125.0, 195.0),
			"gold": randf() < 0.28,
		})

	var basket_y := SCREEN_H - 32.0
	var i := items.size() - 1
	while i >= 0:
		var it: Dictionary = items[i]
		var ny := float(it["y"]) + float(it["speed"]) * delta
		it["y"] = ny
		if absf(ny - basket_y) < 20.0 and absf(float(it["x"]) - basket_x) < 34.0:
			score += 5 if bool(it["gold"]) else 1
			_update_score()
			if sfx_node and sfx_node.has_method("play"):
				sfx_node.call("play", "catch")
			items.remove_at(i)
		elif ny > SCREEN_H + 20.0:
			items.remove_at(i)
		i -= 1

	play_area.queue_redraw()


func _update_score() -> void:
	score_label.text = "🍎 Урожай-Аркада  |  Очки: %d" % score
