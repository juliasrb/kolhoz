extends Control

@onready var controller: Control = $"../../.."


func _draw() -> void:
	# Sky & grass background inside phone game
	draw_rect(Rect2(0, 0, 260, 310), Color(0.14, 0.24, 0.38))
	draw_rect(Rect2(0, 310, 260, 50), Color(0.22, 0.46, 0.20))

	var items: Array = controller.get("items")
	for it in items:
		var pos := Vector2(float(it["x"]), float(it["y"]))
		if bool(it["gold"]):
			draw_circle(pos, 11.0, Color(0.98, 0.82, 0.20))
			draw_circle(pos + Vector2(-3, -3), 3.5, Color(1.0, 0.96, 0.72))
		else:
			draw_circle(pos, 10.0, Color(0.90, 0.22, 0.18))
			draw_rect(Rect2(pos.x - 1.5, pos.y - 14.0, 3.0, 5.0), Color(0.32, 0.68, 0.24))

	var bx := float(controller.get("basket_x"))
	var by := 328.0
	draw_rect(Rect2(bx - 26.0, by - 8.0, 52.0, 16.0), Color(0.76, 0.52, 0.24))
	draw_rect(Rect2(bx - 30.0, by - 11.0, 60.0, 5.0), Color(0.88, 0.64, 0.32))
