extends Control
var weather := "clear"
var tick := 0.0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _process(delta: float) -> void:
	tick = fmod(tick + delta, 180.0)
	queue_redraw()

func _draw() -> void:
	var tint: Color = {"mist": Color("#c8dcd32b"), "rain": Color("#425b7230"),
		"snow": Color("#cbdae324"), "dust": Color("#dfb47a36")}.get(weather, Color.TRANSPARENT)
	draw_rect(Rect2(Vector2.ZERO, size), tint)
	if weather not in ["rain", "snow"]: return
	for i in 38:
		var speed := 230.0 if weather == "rain" else 48.0
		var x := fposmod(i * 193.0 - tick * (speed * 0.34 + i % 7), maxf(1, size.x))
		var y := fposmod(i * 139.0 + tick * (speed + i % 13), maxf(1, size.y))
		if weather == "snow": draw_circle(Vector2(x, y), 2, Color("#e3f1efab"))
		else: draw_line(Vector2(x, y), Vector2(x - 3, y + 10), Color("#bed4e091"), 1.4)

