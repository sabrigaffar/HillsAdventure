extends Button
## Realistic metallic arcade pedal (Gas / Brake) that tilts & glows when pressed.

var is_gas := true
var _press_anim := 0.0


func _ready() -> void:
	flat = true
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(148, 158)
	add_theme_font_size_override("font_size", 22)
	add_theme_color_override("font_color", Color.WHITE)
	add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	add_theme_constant_override("outline_size", 4)


func set_pressed_visual(active: bool) -> void:
	_press_anim = 1.0 if active else 0.0
	queue_redraw()


func _draw() -> void:
	var pad := 10.0 + _press_anim * 5.0
	var rect := Rect2(Vector2(pad, pad), size - Vector2(pad * 2.0, pad * 2.0))
	var base_col := Color("#2a323c") if _press_anim < 0.5 else (Color("#2e7d32") if is_gas else Color("#b71c1c"))
	var rim_col := Color("#66bb6a") if is_gas else Color("#ef5350")
	if _press_anim > 0.5:
		rim_col = Color("#ffeb3b") if is_gas else Color("#ff8a80")

	# Shadow
	draw_rect(Rect2(rect.position + Vector2(0, 6.0 - _press_anim * 4.0), rect.size), Color(0, 0, 0, 0.45))
	# Metallic plate
	draw_rect(rect, base_col)
	draw_rect(rect, rim_col, false, 4.0)

	# Metallic grip tread ribs
	var ribs := 5
	for i in ribs:
		var y := rect.position.y + 18.0 + float(i) * ((rect.size.y - 54.0) / float(ribs - 1))
		draw_line(Vector2(rect.position.x + 14.0, y), Vector2(rect.end.x - 14.0, y), Color(1, 1, 1, 0.28), 4.0)
		draw_line(Vector2(rect.position.x + 14.0, y + 3.0), Vector2(rect.end.x - 14.0, y + 3.0), Color(0, 0, 0, 0.45), 2.5)
