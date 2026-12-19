extends Control
## Draws a crisp miniature scenic preview of a stage (sky, sun/stars, mountains, terrain).

var stage_spec: Dictionary = {}


func setup(spec: Dictionary) -> void:
	stage_spec = spec
	custom_minimum_size = Vector2(240, 108)
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()


func _draw() -> void:
	if stage_spec.is_empty():
		return
	var w := size.x
	var h := size.y
	if w <= 0.0 or h <= 0.0:
		return

	# Vertical sky gradient (6 bands for smooth look without texture overhead)
	var top_col: Color = stage_spec["sky_top"]
	var bot_col: Color = stage_spec["sky_bottom"]
	for i in 6:
		var t0 := float(i) / 6.0
		var t1 := float(i + 1) / 6.0
		draw_rect(Rect2(0, t0 * h, w, (t1 - t0) * h + 1.0), top_col.lerp(bot_col, (t0 + t1) * 0.5))

	# Stars on dark/space stages
	var sid := str(stage_spec["id"])
	if sid in ["moon", "mars", "highway", "snow", "glacier", "volcano"]:
		for i in 14:
			var sx := fmod(float(i) * 53.7 + 17.0, w)
			var sy := fmod(float(i) * 29.3 + 8.0, h * 0.45)
			draw_circle(Vector2(sx, sy), 1.4, Color(1, 1, 1, 0.75))

	# Sun / Moon / Planet glow
	var sun_col: Color = stage_spec["sun"]
	var sun_pos := Vector2(w * 0.78, h * 0.28)
	draw_circle(sun_pos, 20.0, Color(sun_col.r, sun_col.g, sun_col.b, 0.25))
	draw_circle(sun_pos, 12.0, sun_col)

	# Far & Near Mountains
	for layer in 2:
		var pts := PackedVector2Array([Vector2(0, h)])
		var phase := float(sid.hash() % 100) * 0.1 + float(layer) * 1.7
		for i in 25:
			var t := float(i) / 24.0
			var y := (0.48 + float(layer) * 0.14) * h + sin(t * 9.5 + phase) * 14.0 + cos(t * 18.0 - phase) * 6.0
			pts.append(Vector2(t * w, y))
		pts.append(Vector2(w, h))
		draw_colored_polygon(pts, stage_spec["mount_far"] if layer == 0 else stage_spec["mount_near"])

	# Foreground Rolling Road Silhouette + Top Strip
	var soil := PackedVector2Array([Vector2(0, h)])
	var crest := PackedVector2Array()
	var amp_factor := clampf(float(stage_spec.get("amp", 120.0)) / 180.0, 0.45, 1.25)
	for i in 25:
		var t := float(i) / 24.0
		var y := h * 0.78 - sin(t * TAU * 1.3) * 10.0 * amp_factor - cos(t * PI * 3.0) * 4.0
		var p := Vector2(t * w, y)
		crest.append(p)
		soil.append(p)
	soil.append(Vector2(w, h))
	draw_colored_polygon(soil, stage_spec["ground"])
	draw_polyline(crest, stage_spec["ground_top"], 5.0, true)
