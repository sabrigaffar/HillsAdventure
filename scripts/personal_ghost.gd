extends Node2D
## Bounded, non-colliding replay of a compatible personal best.
const ART := preload("res://scripts/vehicle_art.gd")
const CARS := preload("res://scripts/vehicle_data.gd")
var samples: Array = []
var cursor := 0
var model: Node2D

func setup(trace: Array, vehicle_id: String) -> void:
	samples = trace
	model = ART.build_parked(CARS.get_vehicle(vehicle_id))
	model.modulate = Color(0.55, 0.96, 1.0, 0.32)
	add_child(model)
	var tag := Label.new()
	tag.text = I18n.t("personal_ghost")
	tag.position = Vector2(-70, -123)
	tag.add_theme_font_size_override("font_size", 17)
	tag.modulate = Color("#a5edf1")
	add_child(tag)
	visible = samples.size() >= 2

func follow(clock: float) -> void:
	if samples.size() < 2: hide(); return
	while cursor < samples.size() - 2 and float(samples[cursor + 1][0]) <= clock:
		cursor += 1
	var a: Array = samples[cursor]
	var b: Array = samples[mini(cursor + 1, samples.size() - 1)]
	var weight := clampf((clock - float(a[0])) / maxf(0.001, float(b[0]) - float(a[0])), 0, 1)
	position = Vector2(lerpf(float(a[1]), float(b[1]), weight), lerpf(float(a[2]), float(b[2]), weight))
	rotation = lerp_angle(float(a[3]), float(b[3]), weight)
	model.scale.y = maxf(0.18, absf(cos(lerpf(float(a[4]), float(b[4]), weight))))
