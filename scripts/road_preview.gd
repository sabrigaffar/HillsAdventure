extends Control
## Elevation sampled from the same seeded safe road as the mission.
const COURSE := preload("res://scripts/survival_course.gd")
const BOOK := preload("res://scripts/contracts.gd")
const ART := preload("res://scripts/vehicle_art.gd")
const CARS := preload("res://scripts/vehicle_data.gd")
var road: Dictionary
var profile: PackedFloat32Array
var car: Node2D

func setup(job: Dictionary, vehicle_id: String) -> void:
	road = BOOK.road(job)
	var course := COURSE.new(road, job.seed)
	for i in 97:
		profile.append(course.elevation(course.length_m * i / 96.0))
	custom_minimum_size.y = 155
	clip_contents = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	car = ART.build_parked(CARS.get_vehicle(vehicle_id))
	car.scale = Vector2.ONE * 0.6
	add_child(car)
	resized.connect(queue_redraw)

func _draw() -> void:
	if profile.is_empty(): return
	draw_rect(Rect2(Vector2.ZERO, size), road.sky_bottom)
	draw_circle(Vector2(size.x * 0.76, size.y * 0.24), 17, Color(road.sun, 0.85))
	for layer in 2:
		var ridge := PackedVector2Array([Vector2(0, size.y)])
		for i in 49:
			var x := i / 48.0
			var phase := float(road.rank) * 0.67 + layer
			var y := 0.37 + layer * 0.13 + 0.14 * sin(x * 17 + phase) + 0.052 * cos(x * 34 - phase) + 0.028 * sin(x * 60 + phase)
			ridge.append(Vector2(x * size.x, y * size.y))
		ridge.append(size)
		draw_colored_polygon(ridge, road.mount_far if layer == 0 else road.mount_near)
	var soil := PackedVector2Array([Vector2(0, size.y)])
	var line := PackedVector2Array()
	for i in profile.size():
		var p := Vector2(i * size.x / 96.0, size.y * 0.81 - profile[i] * 0.065)
		line.append(p)
		soil.append(p)
	soil.append(size)
	draw_colored_polygon(soil, road.ground)
	draw_polyline(line, road.ground_top, 4, true)
	car.position = line[22] - Vector2(0, 31)

