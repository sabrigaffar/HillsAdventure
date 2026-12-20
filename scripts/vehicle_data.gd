extends RefCounted
## Vehicle specifications, tuning curves, and Modular Garage Builder catalog.

const MOD_CATALOG := {
	"wheels": {
		"stock": {"cost": 0, "ar": "عجلات المصنع", "en": "Stock Wheels"},
		"monster": {"cost": 450, "ar": "عجلات وحشية", "en": "Monster Wheels"},
		"slick": {"cost": 380, "ar": "عجلات سباق", "en": "Racing Slicks"},
	},
	"roof": {
		"none": {"cost": 0, "ar": "بدون جناح", "en": "No Wing"},
		"glider": {"cost": 650, "ar": "جناح طيران شراعي", "en": "Glider Wing"},
	},
	"rear": {
		"none": {"cost": 0, "ar": "عادي", "en": "Stock Rear"},
		"jet": {"cost": 750, "ar": "محرك نفاث خلفي", "en": "Jet Thruster"},
	},
}

static func get_vehicle(vehicle_id: String) -> Dictionary:
	for v: Dictionary in all_vehicles():
		if str(v["id"]) == vehicle_id:
			return v
	return all_vehicles()[0]


static func all_vehicles() -> Array:
	return [
		{
			"id": "jeep",
			"name_key": "vehicle_jeep",
			"desc_key": "vehicle_jeep_desc",
			"cost": 0,
			"color": Color(0.85, 0.22, 0.16),
			"color_dark": Color(0.62, 0.13, 0.10),
			"color_light": Color(0.95, 0.42, 0.32),
			"mass": 6.0,
			"track": 61.0, "cg": 38.0, "corner": 1.0, "air": 1.0,
			"engine_force": 13500.0,
			"top_speed": 820.0,
			"grip": 1.0,
			"travel": 28.0,
			"frequency": 15.0,
			"rear_anchor": Vector2(-58, 8),
			"front_anchor": Vector2(58, 8),
			"rear_radius": 30.0,
			"front_radius": 30.0,
			"body": "jeep",
		},
		{
			"id": "motocross", "body": "motocross",
			"name_key": "vehicle_motocross", "desc_key": "vehicle_motocross_desc",
			"cost": 350,
			"color": Color("#ff5722"), "color_dark": Color("#bf360c"), "color_light": Color("#ff9e80"),
			"mass": 3.4, "engine_force": 11800.0, "top_speed": 960.0, "grip": 1.15,
			"track": 52.0, "cg": 34.0, "corner": 0.85, "air": 1.85,
			"travel": 34.0, "frequency": 14.5,
			"rear_anchor": Vector2(-52, 10), "front_anchor": Vector2(54, 10),
			"rear_radius": 28.0, "front_radius": 28.0,
		},
		{
			"id": "buggy", "body": "buggy",
			"air_balance": 0.72,
			"name_key": "vehicle_buggy", "desc_key": "vehicle_buggy_desc",
			"cost": 550,
			"color": Color("#36c7b8"), "color_dark": Color("#17696e"), "color_light": Color("#95f4da"),
			"mass": 4.6, "engine_force": 12900.0, "top_speed": 910.0, "grip": 1.12,
			"track": 69.0, "cg": 31.0, "corner": 0.93, "air": 1.20,
			"travel": 32.0, "frequency": 13.8,
			"rear_anchor": Vector2(-64, 6), "front_anchor": Vector2(65, 6),
			"rear_radius": 29.0, "front_radius": 27.0,
		},
		{
			"id": "tractor",
			"name_key": "vehicle_tractor",
			"desc_key": "vehicle_tractor_desc",
			"cost": 950,
			"color": Color(0.95, 0.72, 0.05),
			"color_dark": Color(0.70, 0.50, 0.02),
			"color_light": Color(1.0, 0.85, 0.30),
			"mass": 7.5,
			"track": 65.0, "cg": 43.0, "corner": 0.87, "air": 0.78,
			"engine_force": 21500.0,
			"top_speed": 650.0,
			"grip": 1.35,
			"travel": 27.0,
			"frequency": 15.5,
			"rear_anchor": Vector2(-56, 6),
			"front_anchor": Vector2(60, 10),
			"rear_radius": 38.0,
			"front_radius": 24.0,
			"body": "tractor",
		},
		{
			"id": "rally", "body": "rally",
			"name_key": "vehicle_rally", "desc_key": "vehicle_rally_desc",
			"cost": 1400,
			"color": Color("#e7e8d8"), "color_dark": Color("#485464"), "color_light": Color("#ffffff"),
			"mass": 5.8, "engine_force": 18500.0, "top_speed": 1130.0, "grip": 1.08,
			"track": 57.0, "cg": 34.0, "corner": 1.38, "air": 1.02,
			"travel": 23.0, "frequency": 17.3,
			"rear_anchor": Vector2(-60, 6), "front_anchor": Vector2(62, 6),
			"rear_radius": 26.0, "front_radius": 26.0,
		},
		{
			"id": "pickup",
			"name_key": "vehicle_pickup",
			"desc_key": "vehicle_pickup_desc",
			"cost": 1750,
			"color": Color(0.16, 0.42, 0.85),
			"color_dark": Color(0.10, 0.28, 0.62),
			"color_light": Color(0.35, 0.60, 0.95),
			"mass": 6.5,
			"track": 61.0, "cg": 40.0, "corner": 1.04, "air": 0.88,
			"engine_force": 17200.0,
			"top_speed": 990.0,
			"grip": 0.98,
			"travel": 29.0,
			"frequency": 14.5,
			"rear_anchor": Vector2(-62, 8),
			"front_anchor": Vector2(62, 8),
			"rear_radius": 32.0,
			"front_radius": 32.0,
			"body": "pickup",
		},
		{
			"id": "crawler", "body": "crawler",
			"name_key": "vehicle_crawler", "desc_key": "vehicle_crawler_desc",
			"cost": 2100,
			"color": Color("#ad81db"), "color_dark": Color("#534269"), "color_light": Color("#e2bcfb"),
			"mass": 7.2, "engine_force": 23500.0, "top_speed": 700.0, "grip": 1.52,
			"track": 77.0, "cg": 33.0, "corner": 0.78, "air": 0.82,
			"travel": 35.0, "frequency": 15.4,
			"rear_anchor": Vector2(-65, 6), "front_anchor": Vector2(65, 6),
			"rear_radius": 38.0, "front_radius": 38.0,
		},
		{
			"id": "monster", "body": "monster",
			"air_balance": 1.45,
			"name_key": "vehicle_monster", "desc_key": "vehicle_monster_desc",
			"cost": 2800,
			"color": Color("#76ff03"), "color_dark": Color("#33691e"), "color_light": Color("#ccff90"),
			"mass": 8.4, "engine_force": 27500.0, "top_speed": 940.0, "grip": 1.62,
			"track": 82.0, "cg": 42.0, "corner": 0.82, "air": 0.92,
			"travel": 42.0, "frequency": 13.5,
			"rear_anchor": Vector2(-66, 12), "front_anchor": Vector2(66, 12),
			"rear_radius": 44.0, "front_radius": 44.0,
		},
		{
			"id": "trophy", "body": "trophy",
			"name_key": "vehicle_trophy", "desc_key": "vehicle_trophy_desc",
			"cost": 2400,
			"color": Color("#ff6f00"), "color_dark": Color("#b23c00"), "color_light": Color("#ffd180"),
			"mass": 6.4, "engine_force": 24800.0, "top_speed": 1160.0, "grip": 1.38,
			"track": 72.0, "cg": 34.0, "corner": 1.12, "air": 1.05,
			"travel": 44.0, "frequency": 13.0,
			"rear_anchor": Vector2(-68, 8), "front_anchor": Vector2(68, 8),
			"rear_radius": 36.0, "front_radius": 36.0,
		},
		{
			"id": "formula", "body": "formula",
			"air_balance": 0.65,
			"name_key": "vehicle_formula", "desc_key": "vehicle_formula_desc",
			"cost": 3200,
			"color": Color("#e53935"), "color_dark": Color("#8e0000"), "color_light": Color("#ff8a80"),
			"mass": 4.9, "engine_force": 26500.0, "top_speed": 1380.0, "grip": 1.48,
			"track": 74.0, "cg": 24.0, "corner": 1.55, "air": 0.90,
			"travel": 19.0, "frequency": 19.5,
			"rear_anchor": Vector2(-68, 8), "front_anchor": Vector2(72, 8),
			"rear_radius": 27.0, "front_radius": 24.0,
		},
		{
			"id": "lunar", "body": "lunar",
			"name_key": "vehicle_lunar", "desc_key": "vehicle_lunar_desc",
			"cost": 3600,
			"color": Color("#cfd8dc"), "color_dark": Color("#546e7a"), "color_light": Color("#ffffff"),
			"mass": 5.4, "engine_force": 21000.0, "top_speed": 980.0, "grip": 1.58,
			"track": 78.0, "cg": 28.0, "corner": 0.92, "air": 1.35,
			"travel": 38.0, "frequency": 14.0,
			"rear_anchor": Vector2(-72, 10), "front_anchor": Vector2(72, 10),
			"rear_radius": 32.0, "front_radius": 32.0,
		},
		{
			"id": "tank", "body": "tank",
			"air_balance": 1.65,
			"name_key": "vehicle_tank", "desc_key": "vehicle_tank_desc",
			"cost": 4200,
			"color": Color("#556b2f"), "color_dark": Color("#2e3b18"), "color_light": Color("#8fa85b"),
			"mass": 10.5, "engine_force": 34000.0, "top_speed": 780.0, "grip": 1.95,
			"track": 88.0, "cg": 26.0, "corner": 0.72, "air": 0.65,
			"travel": 28.0, "frequency": 15.0,
			"rear_anchor": Vector2(-68, 12), "front_anchor": Vector2(68, 12),
			"rear_radius": 34.0, "front_radius": 34.0,
		},
	]


static func wheel_radius(spec: Dictionary, axle: int, wheel_mod: String = "stock") -> float:
	var base: float = float(spec["rear_radius"]) if axle == 0 else float(spec["front_radius"])
	if wheel_mod == "monster":
		return maxf(base * 1.24, 38.0)
	elif wheel_mod == "slick":
		return maxf(base * 0.90, 23.0)
	return base


static func wheel_anchor(spec: Dictionary, axle: int) -> Vector2:
	return spec["rear_anchor"] if axle == 0 else spec["front_anchor"]


static func rest_length(spec: Dictionary, axle: int, wheel_mod: String = "stock") -> float:
	var r0 := wheel_radius(spec, 0, wheel_mod)
	var r1 := wheel_radius(spec, 1, wheel_mod)
	var mean_radius := (r0 + r1) * 0.5
	var lift := 8.0 if wheel_mod == "monster" else (-3.0 if wheel_mod == "slick" else 0.0)
	return float(spec["travel"]) + mean_radius - wheel_radius(spec, axle, wheel_mod) + 8.0 + lift - wheel_anchor(spec, axle).y


static func tuned_stat(spec: Dictionary, key: String, level: int) -> float:
	match key:
		"gears": return 1.0 + 0.065 * level
		"drive": return 1.0 + 0.07 * level
		"brakes": return 1.0 + 0.14 * level
		"armor": return 1.0 + 0.18 * level
		"engine": return float(spec["engine_force"]) * (1.0 + 0.22 * level)
		"tires": return float(spec["grip"]) * (1.0 + 0.18 * level)
		"suspension": return float(spec["frequency"]) * (1.0 + 0.055 * level)
		"tank": return 100.0 * (1.0 + 0.35 * level)
	return 0.0
