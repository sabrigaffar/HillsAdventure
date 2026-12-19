extends Control
## Arcade circular RPM & Speed tachometer drawn procedurally.

var rpm_ratio := 0.0
var speed_kmh := 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(138, 138)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func update_values(rpm: float, speed: float) -> void:
	rpm_ratio = clampf(rpm / 5400.0, 0.0, 1.0)
	speed_kmh = maxf(0.0, speed)
	queue_redraw()


func _draw() -> void:
	var c := size * 0.5
	var r := minf(size.x, size.y) * 0.46
	draw_circle(c, r + 4.0, Color(0.08, 0.10, 0.13, 0.86))
	draw_arc(c, r + 2.0, 0.0, TAU, 36, Color(0.85, 0.88, 0.92, 0.35), 2.5, true)

	# Arc ticks from 140 deg to 400 deg
	var start_a := deg_to_rad(140.0)
	var span_a := deg_to_rad(260.0)
	draw_arc(c, r - 8.0, start_a, start_a + span_a, 28, Color(0.25, 0.29, 0.34, 0.8), 6.0, true)
	draw_arc(c, r - 8.0, start_a + span_a * 0.78, start_a + span_a, 10, Color(0.95, 0.28, 0.22, 0.9), 6.5, true)

	# Active RPM arc
	var active_a := start_a + span_a * rpm_ratio
	var col := Color("#39d353") if rpm_ratio < 0.65 else (Color("#ffca28") if rpm_ratio < 0.82 else Color("#ff5252"))
	if rpm_ratio > 0.02:
		draw_arc(c, r - 8.0, start_a, active_a, 24, col, 6.5, true)

	# Needle
	var tip := c + Vector2(cos(active_a), sin(active_a)) * (r - 12.0)
	draw_line(c, tip, Color("#ff6e40"), 3.5, true)
	draw_circle(c, 7.0, Color("#e0e6ed"))
	draw_circle(c, 3.5, Color("#222831"))

	# Digital speed readout
	var font := ThemeDB.fallback_font
	if font != null:
		var spd_txt := str(int(speed_kmh))
		draw_string(font, c + Vector2(-24, 34), spd_txt, HORIZONTAL_ALIGNMENT_CENTER, 48, 22, Color.WHITE)
		draw_string(font, c + Vector2(-24, 48), "KM/H", HORIZONTAL_ALIGNMENT_CENTER, 48, 11, Color(0.75, 0.82, 0.88))
