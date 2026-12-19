extends RefCounted
## A deterministic warning zone and physical exposure per contract region.
static func name_key(region: int) -> String:
	return ["hazard_ruts", "hazard_gust", "hazard_scree", "hazard_water", "hazard_black_ice", "hazard_crosswind"][clampi(region, 0, 5)]

static func zones(job: Dictionary, length_m: float) -> Array:
	var result := []
	var count := 1 if int(job.region) == 0 else 2
	for index in count:
		var fraction := 0.56 if count == 1 else (0.44 if index == 0 else 0.76)
		result.append({"start": maxf(60, length_m * fraction), "width": 10.0 + int(job.region) * 1.2, "index": index})
	return result

static func active_zone(job: Dictionary, length_m: float, metres: float) -> Dictionary:
	for zone in zones(job, length_m):
		if metres >= float(zone.start) and metres <= float(zone.start) + float(zone.width): return zone
	return {}

static func upcoming(job: Dictionary, length_m: float, metres: float) -> Dictionary:
	for zone in zones(job, length_m):
		var distance := float(zone.start) - metres
		if distance >= -float(zone.width) and distance <= 30.0:
			var result: Dictionary = zone.duplicate()
			result.distance = maxi(0, ceili(distance))
			return result
	return {}

static func response(region: int, selected: String) -> Dictionary:
	var scale_factor := 1.0 if selected == "standard" else (1.12 if selected == "professional" else 1.25)
	var responses := [
		{"grip": 0.94, "drag": 1.20, "wind": 0.0, "safe_speed": 12.0},
		{"grip": 0.95, "drag": 1.12, "wind": 0.16, "safe_speed": 12.0},
		{"grip": 0.82, "drag": 1.30, "wind": 0.0, "safe_speed": 9.0},
		{"grip": 0.87, "drag": 1.65, "wind": 0.0, "safe_speed": 9.0},
		{"grip": 0.74, "drag": 1.02, "wind": 0.10, "safe_speed": 8.0},
		{"grip": 0.94, "drag": 1.08, "wind": 0.23, "safe_speed": 9.0}]
	var result: Dictionary = responses[clampi(region, 0, 5)].duplicate()
	result.grip = maxf(0.60, 1.0 - (1.0 - float(result.grip)) * scale_factor)
	result.drag = 1.0 + (float(result.drag) - 1.0) * scale_factor
	result.wind = float(result.wind) * scale_factor
	return result
