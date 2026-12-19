extends RefCounted
## Roadbook coordinates are metres from the start. Geometry, signs, collisions,
## pickup placement and challenge denominators all read the same route.

const FORK_M := 38
const SPLIT_M := 78.0
const HOME_STRETCH := 46.0
const CHALLENGES := ["upright", "economy", "collector", "clock", "careful"]
var stage: Dictionary
var route := "safe"
var length_m: int
var rank: int
var seed_value: int
var features: Array[Dictionary] = []
var stations := PackedFloat32Array()
var coins := PackedVector2Array() # x = metres, y = collectible height above road
var _noise := FastNoiseLite.new()


func _init(spec: Dictionary, road_seed: int) -> void:
	stage = spec
	rank = stage.rank
	seed_value = road_seed
	_noise.seed = road_seed
	_noise.frequency = 0.025
	_noise.fractal_octaves = 2
	select("safe")


func select(branch: String) -> void:
	route = branch
	length_m = stage.short_m if route == "risk" else stage.length_m
	features.clear()
	stations.clear()
	coins.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var m := SPLIT_M + 22.0
	while m < length_m - HOME_STRETCH - 18.0:
		var scale_factor := (1.0 if route == "risk" else 0.50) * rng.randf_range(0.86, 1.12)
		features.append({"m": m, "scale": scale_factor, "sign": -1 if features.size() % 2 else 1})
		m += rng.randf_range(47.0, 63.0) if route == "risk" else rng.randf_range(60.0, 78.0)
	var gap := 70.0 + rank * 18.0
	m = gap
	while m < length_m - 16.0:
		# Place supplies on the approach, clear of jump lips and openings.
		for feature in features:
			if absf(m - float(feature.m)) < 14.0:
				m = float(feature.m) + 15.0
		if m >= length_m - 4.0:
			break
		stations.append(m)
		gap += 7.0 + rank * 0.7
		m += gap
	var groups := [18, 58]
	groups.append_array(range(86, length_m - 5, 33 if route == "risk" else 40))
	for group in groups:
		for j in 4:
			coins.append(Vector2(group + j * 1.15, 57.0 + sin(j * PI / 3.0) * 20.0))
	for f in features:
		for j in 3:
			coins.append(Vector2(float(f.m) - 1.0 + j * 1.35, 86.0 + j * 5.0))


func elevation(m: float) -> float:
	# A common station coordinate joins the two roads continuously at both ends.
	var station := m
	if m > SPLIT_M:
		var ratio := (float(stage.length_m) - HOME_STRETCH - SPLIT_M) / (length_m - HOME_STRETCH - SPLIT_M)
		station = SPLIT_M + (m - SPLIT_M) * ratio if m < length_m - HOME_STRETCH else float(stage.length_m) + m - length_m
	var h := float(stage.amp) * _noise.get_noise_1d(station) * smoothstep(8.0, 26.0, m)
	for f in features:
		var d := m - float(f.m)
		if absf(d) > 22.0:
			continue
		var k := float(f.scale)
		match stage.id:
			"valley":
				h += 55.0 * k * sin(d * 0.13) * _band(d, 19)
			"dunes":
				h += 166.0 * k * smoothstep(-16, 0, d) * (1.0 - smoothstep(0, 7, d))
			"quarry":
				h += k * (225.0 * smoothstep(-11, -1, d) * (1.0 - smoothstep(3, 16, d)) + 18.0 * sin(d * 1.5) * _band(d, 8))
			"marsh":
				h -= 92.0 * k * _band(d, 12)
				h += 17.0 * k * sin(d * 1.2) * _band(d, 9)
			"glacier":
				h += 144.0 * k * sin(d * 0.21) * _band(d, 17)
			"ledge":
				h += 175.0 * k * smoothstep(-15, -1, d) * (1.0 - smoothstep(1, 11, d))
			"trestle":
				h += 128.0 * k * smoothstep(-12, -2, d) * (1.0 - smoothstep(1, 8, d))
				h -= 13.0 * k * _band(d - 6.5, 4.0)
		if route == "risk" and stage.id in ["ledge", "trestle"]:
			# The far bank is lower. A rolling car clears the opening, while
			# crawling off the broken lip drops the front axle into it.
			h -= 67.0 * smoothstep(0.3, 2.6, d) * (1.0 - smoothstep(5.0, 15.0, d))
	return h


func _band(d: float, width: float) -> float:
	return 1.0 - smoothstep(width * 0.5, width, absf(d))


func surface(m: float) -> String:
	for f in features:
		if absf(m - float(f.m)) < 13:
			match stage.id:
				"dunes": return "soft_sand"
				"quarry": return "scree"
				"marsh": return "mud"
				"glacier":
					# Windblown grit on steep uphill faces gives a stalled car
					# an exit. The rest of the cambered bend remains glazed.
					return "frost" if elevation(m + 0.65) - elevation(m - 0.65) > 19.0 else "ice"
				"ledge": return "planks" if stage.get("contract", false) and int(f.sign) < 0 else "shale"
				"trestle": return "planks"
	return {"valley": "loam", "dunes": "sand", "quarry": "rock", "marsh": "loam", "glacier": "frost",
		"ledge": "rock", "trestle": "loam"}[stage.id]


func bend(m: float) -> Vector2:
	# x = cross slope (rad), y = signed road curvature (1 / physics pixel).
	for f in features:
		var d := m - float(f.m)
		if absf(d) >= 18.0:
			continue
		var lateral := float(f.sign) * float(f.scale) * _band(d, 18)
		var severity := 1.0 if stage.id in ["ledge", "glacier"] else 0.50
		return Vector2(-0.24 * lateral, 0.0016 * lateral) * severity
	return Vector2.ZERO


func is_gap(m: float) -> bool:
	if route != "risk" or stage.id not in ["ledge", "trestle"]:
		return false
	for f in features:
		var d := m - float(f.m)
		if d > 0.3 and d < (3.1 if stage.id == "trestle" else 2.7):
			return true
	return false


func road_half_width(m: float) -> float:
	if stage.id == "ledge" and stage.get("contract", false) and surface(m) == "planks":
		return 86.0 if route == "risk" else 124.0
	if stage.id == "ledge" and surface(m) == "shale":
		return 72.0 if route == "risk" else 112.0
	if stage.id == "trestle" and surface(m) == "planks":
		return 84.0 if route == "risk" else 126.0
	return INF


func next_station(m: float) -> float:
	for stop in stations:
		if stop > m + 0.5:
			return stop
	return -1.0


func goals() -> Dictionary:
	return {"upright": 0, "economy": roundi(length_m * (0.179 + rank * 0.006)),
		"collector": ceili(coins.size() * 0.72), "clock": roundi(length_m / (11.0 + rank * 0.15) + 5.0), "careful": 12}


func reward(key: String) -> int:
	return (9 + 4 * rank + (5 if route == "risk" else 0)) * (2 if key in ["economy", "clock"] else 1)
