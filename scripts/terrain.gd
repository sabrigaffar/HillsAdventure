class_name Terrain
extends Node2D
## Terrain v2: endless procedural hills from FastNoiseLite.
## Built in chunks (64 segments x 32px). Each chunk has a collision polygon,
## a ground fill Polygon2D, a top strip, surface details, decorations and
## pickups. Old chunks behind the camera are freed to keep the node count small.
## The height function is lightly smoothed (3-point average) so crests are
## rounded — a sharp knife-edge crest is what could beach a car.

signal pickup_collected(kind: String)

const SEG := 32.0
const CHUNK_SEGS := 64
const CHUNK_W := SEG * CHUNK_SEGS
const PICKUP_SCRIPT := preload("res://scripts/pickup.gd")
const COURSE := preload("res://scripts/survival_course.gd")

var stage: Dictionary = {}
var noise: FastNoiseLite
var chunks := {}
var course: COURSE
var rival_chassis: RigidBody2D
# Distance in metres and elevation in pixels on the repeatable practice course.
const TRIAL_PROFILE := [
	Vector2(-20, 0), Vector2(9, 0), Vector2(26, 195), Vector2(31, 195),
	Vector2(47, -18), Vector2(54, -18), Vector2(58, 24), Vector2(64, -16),
	Vector2(69, 10), Vector2(76, 0), Vector2(83, 38), Vector2(89, 130),
	Vector2(92, 101), Vector2(100, -42), Vector2(110, 0), Vector2(128, 95),
	Vector2(146, -85), Vector2(165, 82), Vector2(180, 0), Vector2(206, 0),
]
const TRIAL_START_X := 200.0
const PIXELS_PER_METRE := 50.0
var _collected_masks := {}


func setup(p_stage: Dictionary, seed_value: int) -> void:
	stage = p_stage
	noise = FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise.frequency = 1.0
	noise.seed = seed_value
	if stage.get("contract", false) and stage.has("rank"):
		course = COURSE.new(stage, seed_value)


func choose_route(branch: String) -> void:
	if course == null or branch == course.route:
		return
	course.select(branch)
	# The decision is made before chunk 2. Only replace road ahead of the car.
	for idx in chunks.keys():
		if idx >= 2:
			var old: Node = chunks[idx]
			remove_child(old)
			old.queue_free()
			chunks.erase(idx)


func metres(x: float) -> float:
	return (x - TRIAL_START_X) / PIXELS_PER_METRE


func gap_at(x: float) -> bool:
	return course != null and course.is_gap(metres(x))


func _raw_height(x: float) -> float:
	var dist_m := maxf(0.0, (x - TRIAL_START_X) / PIXELS_PER_METRE)
	var tier := dist_m / 250.0
	var amp_scale := 0.58 + minf(1.35, tier * 0.16)
	var freq_scale := 1.0 + minf(0.55, tier * 0.05)
	var amp: float = float(stage["amp"]) * amp_scale
	var freq: float = float(stage["freq"]) * freq_scale
	var n1 := noise.get_noise_1d(x * freq)
	var n2 := noise.get_noise_1d(x * freq * 3.4 + 100.0)
	var n3 := noise.get_noise_1d(x * freq * 7.2 + 240.0)
	var rough := minf(0.22, tier * 0.025)
	return n1 * amp + n2 * amp * (0.25 + rough * 0.4) + n3 * amp * rough


func _trial_height(x: float) -> float:
	var metres := (x - TRIAL_START_X) / PIXELS_PER_METRE
	for i in range(1, TRIAL_PROFILE.size()):
		var a: Vector2 = TRIAL_PROFILE[i - 1]
		var b: Vector2 = TRIAL_PROFILE[i]
		if metres <= b.x:
			return -lerpf(a.y, b.y, smoothstep(a.x, b.x, metres))
	return 0.0


func _feature_chunk(idx: int) -> bool:
	return idx >= 1 and idx % 3 == 1 and stage["id"] != "trial"


func surface_at(x: float) -> String:
	if course != null:
		return course.surface(metres(x))
	if _feature_chunk(floori(x / CHUNK_W)):
		var offset := fposmod(x, CHUNK_W)
		if offset >= 600.0 and offset <= 1520.0:
			match stage["id"]:
				"desert", "dunes", "beach": return "soft_sand"
				"snow", "glacier": return "ice"
				"marsh", "jungle": return "mud"
				"quarry", "volcano", "mars": return "scree"
				"ledge": return "shale"
				"trestle": return "planks"
	return stage["decor"]


func height_at(x: float) -> float:
	if course != null:
		return -course.elevation(metres(x))
	if stage["id"] == "trial":
		return _trial_height(x)
	# 3-point smoothing rounds the crests; flat start for the first 600px.
	var h := (_raw_height(x - SEG) + 2.0 * _raw_height(x) + _raw_height(x + SEG)) * 0.25
	var start_blend := clampf((x - 600.0) / 1200.0, 0.0, 1.0)
	h *= start_blend
	if stage["id"] == "hills" and _feature_chunk(floori(x / CHUNK_W)):
		var offset := fposmod(x, CHUNK_W)
		var ramp := smoothstep(450.0, 930.0, offset) * (1.0 - smoothstep(960.0, 1280.0, offset))
		h += 116.0 * ramp
	return -h


func ensure_chunks(cam_x: float) -> void:
	var first := int(floor((cam_x - 2200.0) / CHUNK_W))
	var last := int(floor((cam_x + 3200.0) / CHUNK_W))
	var rival_idx := floori(rival_chassis.position.x / CHUNK_W) if is_instance_valid(rival_chassis) else first
	if is_instance_valid(rival_chassis):
		for idx in range(rival_idx - 1, rival_idx + 3):
			if not chunks.has(idx): chunks[idx] = _build_chunk(idx)
	for idx in range(first, last + 1):
		if not chunks.has(idx):
			chunks[idx] = _build_chunk(idx)
	# Free chunks far behind.
	var to_free: Array = []
	for idx in chunks.keys():
		if (idx < first - 1 or idx > last + 1) and (not is_instance_valid(rival_chassis) or idx < rival_idx - 1 or idx > rival_idx + 2):
			to_free.append(idx)
	for idx in to_free:
		(chunks[idx] as Node).queue_free()
		chunks.erase(idx)


func _build_chunk(idx: int) -> StaticBody2D:
	var body := StaticBody2D.new()
	body.name = "Chunk%d" % idx
	body.collision_layer = 1
	body.collision_mask = 0
	add_child(body)
	var start_x := float(idx) * CHUNK_W
	var surface := PackedVector2Array()
	for i in CHUNK_SEGS + 1:
		var x := start_x + float(i) * SEG
		surface.append(Vector2(x, height_at(x)))
	# Split the solid ground at actual openings in the exposed routes.
	var span := PackedVector2Array()
	for i in CHUNK_SEGS:
		var mid := (surface[i].x + surface[i + 1].x) * 0.5
		var bridge: bool = course != null and surface_at(mid) == "planks"
		if gap_at(mid) or bridge:
			_ground_span(body, span)
			span = PackedVector2Array()
			if bridge and not gap_at(mid):
				_bridge_board(body, surface[i], surface[i + 1], i)
		else:
			if span.is_empty():
				span.append(surface[i])
			span.append(surface[i + 1])
	_ground_span(body, span)
	var chunk_rng := RandomNumberGenerator.new()
	chunk_rng.seed = int(noise.seed) + idx * 131
	_add_surface_detail(body, start_x, chunk_rng)
	_add_decor(body, start_x, chunk_rng)
	if course != null:
		_expedition_objects(body, start_x)
	else:
		_add_feature_markings(body, start_x, idx)
		_add_pickups(body, start_x, idx, chunk_rng)
	return body


func _ground_span(body: StaticBody2D, surface: PackedVector2Array) -> void:
	if surface.size() < 2:
		return
	var poly := PackedVector2Array(surface)
	poly.append(Vector2(surface[-1].x, 3000.0))
	poly.append(Vector2(surface[0].x, 3000.0))
	var col := CollisionPolygon2D.new()
	col.polygon = poly
	body.add_child(col)
	# Ground fill.
	var fill := Polygon2D.new()
	fill.polygon = poly
	fill.color = stage["ground"]
	body.add_child(fill)
	# Strata follow the same sampled road across chunk boundaries.
	for layer in 2:
		var seam := PackedVector2Array()
		var depth := 46.0 + layer * 60.0
		for pt in surface:
			seam.append(pt + Vector2(0, depth + 11.0 * sin(pt.x * 0.003 + layer)))
		for i in range(surface.size() - 1, -1, -1):
			var pt := surface[i]
			seam.append(pt + Vector2(0, depth + 8.0 + 14.0 * sin(pt.x * 0.003 + layer)))
		_poly(body, seam, Color(stage["ground"]).lightened(0.09 + layer * 0.025))
	# Top strip (grass / sand / snow cap).
	var strip := PackedVector2Array(surface)
	for i in range(surface.size() - 1, -1, -1):
		strip.append(surface[i] + Vector2(0, 18))
	var strip_poly := Polygon2D.new()
	strip_poly.polygon = strip
	strip_poly.color = stage["ground_top"]
	body.add_child(strip_poly)


func _bridge_board(body: StaticBody2D, a: Vector2, b: Vector2, index: int) -> void:
	var points := PackedVector2Array([a, b, b + Vector2(0, 15), a + Vector2(0, 15)])
	var plank := CollisionPolygon2D.new()
	plank.polygon = points
	body.add_child(plank)
	_poly(body, points, Color("#a8794f") if index % 3 else Color("#826247"))
	var rail := Color("#715545")
	_poly(body, PackedVector2Array([a + Vector2(0,-25), b + Vector2(0,-25), b + Vector2(0,-22), a + Vector2(0,-22)]), rail)
	if index % 4 == 0:
		_poly(body, PackedVector2Array([a + Vector2(-3,-33), a + Vector2(3,-33), a + Vector2(6,130), a + Vector2(-1,130)]), rail)
		_poly(body, PackedVector2Array([a + Vector2(0,104), b + Vector2(65,16), b + Vector2(71,16), a + Vector2(4,111)]), rail)


func _expedition_objects(body: StaticBody2D, start_x: float) -> void:
	var a := metres(start_x)
	var b := metres(start_x + CHUNK_W)
	for coin in course.coins:
		if stage.has("contract"): break
		if coin.x >= a and coin.x < b:
			var x := TRIAL_START_X + coin.x * PIXELS_PER_METRE
			_spawn_pickup(body, "coin", Vector2(x, height_at(x) - coin.y))
	for m in course.stations:
		if m >= a and m < b:
			var x := TRIAL_START_X + m * PIXELS_PER_METRE
			if stage.get("race", false):
				_sign(body, x, "fuel")
			else:
				_spawn_pickup(body, "fuel", Vector2(x, height_at(x) - 64.0))
	for m in [float(COURSE.FORK_M), float(course.length_m)]:
		if stage.get("race", false) and m == COURSE.FORK_M: continue
		if m >= a and m < b:
			_sign(body, TRIAL_START_X + m * PIXELS_PER_METRE, "finish" if m == course.length_m else "fork")
	for f in course.features:
		var ahead := float(f.m) - 15.0
		if ahead >= a and ahead < b:
			_sign(body, TRIAL_START_X + ahead * PIXELS_PER_METRE, course.surface(float(f.m)))
	# Draw the road material on the same segments sampled by the tires.
	for i in CHUNK_SEGS:
		var x := start_x + i * SEG
		var kind := surface_at(x + SEG * 0.5)
		if gap_at(x + SEG * 0.5):
			continue
		var inks := {"mud": "#534137", "ice": "#93dbe8", "soft_sand": "#dca15c", "scree": "#8d736a", "shale": "#ac7965", "planks": "#936747"}
		if not inks.has(kind):
			continue
		var left := Vector2(x, height_at(x))
		var right := Vector2(x + SEG, height_at(x + SEG))
		_poly(body, PackedVector2Array([left, right, right + Vector2.DOWN * 12, left + Vector2.DOWN * 12]), Color(inks[kind]))
		if kind == "mud" and i % 3 == 0:
			_poly(body, PackedVector2Array([left + Vector2(2,3), right + Vector2(-3,2), right + Vector2(-8,5), left + Vector2(8,6)]), Color("#8b9480"))
			if i % 2 == 0:
				_poly(body, PackedVector2Array([left, left + Vector2(-7,-23), left + Vector2(-1,-11), left + Vector2(4,-29), left + Vector2(3,0)]), Color("#697547"))
		if kind == "shale" and i % 7 == 0:
			_poly(body, PackedVector2Array([left, left + Vector2(5,0), left + Vector2(5,-31), left + Vector2(0,-31)]), Color("#57483e"))
			_poly(body, PackedVector2Array([left + Vector2(0,-30), left + Vector2(16,-26), left + Vector2(0,-20)]), Color("#f3c46e"))
		if kind == "planks":
			_poly(body, PackedVector2Array([left, left + Vector2(3,0), left + Vector2(4,14), left + Vector2(0,14)]), Color("#483d35"))
			if i % 5 == 0:
				_poly(body, PackedVector2Array([left + Vector2(0,12), left + Vector2(7,12), left + Vector2(-1,80), left + Vector2(-8,80)]), Color("#594737"))


func _add_surface_detail(body: StaticBody2D, start_x: float, rng: RandomNumberGenerator) -> void:
	# Small tufts / pebbles / snow dots sitting on the surface.
	var kind: String = stage["decor"]
	var count := rng.randi_range(6, 10)
	for i in count:
		var x := start_x + rng.randf_range(40.0, CHUNK_W - 40.0)
		if gap_at(x) or (course != null and surface_at(x) == "planks"):
			continue
		var y := height_at(x)
		var dot := Polygon2D.new()
		match kind:
			"tree":
				# Grass tuft: 3 little blades.
				dot.polygon = PackedVector2Array([
					Vector2(-7, 0), Vector2(-3, -12), Vector2(0, 0),
					Vector2(3, -14), Vector2(6, 0),
				])
				dot.color = Color(0.22, 0.55, 0.20)
			"cactus":
				# Pebble.
				dot.polygon = PackedVector2Array([
					Vector2(-8, 0), Vector2(-5, -6), Vector2(4, -7), Vector2(8, 0),
				])
				dot.color = Color(0.62, 0.44, 0.26)
			"pine":
				# Snow sparkle dot.
				dot.polygon = PackedVector2Array([
					Vector2(-4, 0), Vector2(0, -5), Vector2(4, 0), Vector2(0, 4),
				])
				dot.color = Color(1, 1, 1, 0.9)
			_:
				dot.polygon = PackedVector2Array([
					Vector2(-6, 0), Vector2(0, -8), Vector2(6, 0),
				])
				dot.color = Color(0.5, 0.5, 0.5)
		dot.position = Vector2(x, y)
		body.add_child(dot)


func _add_decor(body: StaticBody2D, start_x: float, rng: RandomNumberGenerator) -> void:
	var kind: String = stage["decor"]
	var count := rng.randi_range(2, 4)
	for i in count:
		var x := start_x + rng.randf_range(80.0, CHUNK_W - 80.0)
		if gap_at(x) or (course != null and surface_at(x) == "planks"):
			continue
		var y := height_at(x)
		var decor := Node2D.new()
		decor.position = Vector2(x, y)
		match kind:
			"tree":
				_make_tree(decor, rng)
			"cactus":
				_make_cactus(decor, rng)
			"pine":
				_make_pine(decor, rng)
			_:
				_make_rock(decor, rng)
		body.add_child(decor)


func _poly(parent: Node, pts: PackedVector2Array, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = color
	parent.add_child(p)
	return p


func _disc(parent: Node, center: Vector2, radius: float, color: Color, count: int = 18) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in count:
		var a := TAU * float(i) / float(count)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	return _poly(parent, pts, color)


func _make_tree(parent: Node2D, rng: RandomNumberGenerator) -> void:
	var s := rng.randf_range(0.8, 1.3)
	# Trunk.
	_poly(parent, PackedVector2Array([
		Vector2(-5 * s, 0), Vector2(5 * s, 0), Vector2(4 * s, -26 * s), Vector2(-4 * s, -26 * s),
	]), Color(0.45, 0.30, 0.16))
	# Round canopy: 3 overlapping circles, light on top.
	_disc(parent, Vector2(0, -44 * s), 22 * s, Color(0.16, 0.45, 0.18))
	_disc(parent, Vector2(-16 * s, -32 * s), 15 * s, Color(0.20, 0.55, 0.22))
	_disc(parent, Vector2(16 * s, -32 * s), 15 * s, Color(0.20, 0.55, 0.22))
	_disc(parent, Vector2(-6 * s, -50 * s), 12 * s, Color(0.30, 0.68, 0.28))


func _make_pine(parent: Node2D, rng: RandomNumberGenerator) -> void:
	var s := rng.randf_range(0.9, 1.4)
	_poly(parent, PackedVector2Array([
		Vector2(-5 * s, 0), Vector2(5 * s, 0), Vector2(4 * s, -14 * s), Vector2(-4 * s, -14 * s),
	]), Color(0.40, 0.28, 0.15))
	# 3 stacked snowy triangles.
	var tiers := [
		[46.0, -14.0, 34.0], [36.0, -34.0, 26.0], [25.0, -52.0, 18.0],
	]
	for t in tiers:
		var w: float = t[0] * s
		var y: float = t[1] * s
		var h: float = t[2] * s
		_poly(parent, PackedVector2Array([
			Vector2(-w / 2.0, y), Vector2(w / 2.0, y), Vector2(0, y - h),
		]), Color(0.14, 0.38, 0.22))
		# Snow cap on the tip.
		_poly(parent, PackedVector2Array([
			Vector2(-w * 0.16, y - h * 0.62), Vector2(w * 0.16, y - h * 0.62), Vector2(0, y - h),
		]), Color(0.95, 0.97, 1.0))


func _make_cactus(parent: Node2D, rng: RandomNumberGenerator) -> void:
	var s := rng.randf_range(0.85, 1.25)
	var green := Color(0.20, 0.55, 0.25)
	var green_light := Color(0.30, 0.68, 0.32)
	# Main column.
	_poly(parent, PackedVector2Array([
		Vector2(-8 * s, 0), Vector2(8 * s, 0), Vector2(8 * s, -52 * s), Vector2(-8 * s, -52 * s),
	]), green)
	# Arms.
	_poly(parent, PackedVector2Array([
		Vector2(-8 * s, -26 * s), Vector2(-20 * s, -26 * s), Vector2(-20 * s, -40 * s),
		Vector2(-13 * s, -40 * s), Vector2(-13 * s, -32 * s), Vector2(-8 * s, -32 * s),
	]), green)
	_poly(parent, PackedVector2Array([
		Vector2(8 * s, -34 * s), Vector2(20 * s, -34 * s), Vector2(20 * s, -48 * s),
		Vector2(13 * s, -48 * s), Vector2(13 * s, -40 * s), Vector2(8 * s, -40 * s),
	]), green_light)
	# Flower on top.
	if rng.randf() < 0.5:
		_disc(parent, Vector2(0, -56 * s), 5 * s, Color(0.95, 0.45, 0.55), 10)


func _make_rock(parent: Node2D, _rng: RandomNumberGenerator) -> void:
	_poly(parent, PackedVector2Array([
		Vector2(-22, 0), Vector2(22, 0), Vector2(14, -24),
		Vector2(-4, -32), Vector2(-18, -14),
	]), Color(0.42, 0.42, 0.46))
	_poly(parent, PackedVector2Array([
		Vector2(-4, -32), Vector2(14, -24), Vector2(8, -8), Vector2(-6, -12),
	]), Color(0.58, 0.58, 0.62))


func _add_feature_markings(body: Node2D, start_x: float, idx: int) -> void:
	if stage["id"] == "trial":
		var finish := TRIAL_START_X + float(stage["length_m"]) * PIXELS_PER_METRE
		if finish >= start_x and finish < start_x + CHUNK_W:
			_sign(body, finish, "finish")
		return
	if not _feature_chunk(idx):
		return
	var kind := surface_at(start_x + 900.0)
	_sign(body, start_x + 400.0, kind)
	if kind != "soft_sand" and kind != "ice":
		return
	var band := PackedVector2Array()
	var depth := 12.0
	for i in range(20, 47):
		var x := start_x + i * SEG
		band.append(Vector2(x, height_at(x)))
	for i in range(46, 19, -1):
		var x := start_x + i * SEG
		band.append(Vector2(x, height_at(x) + depth))
	var ice := kind == "ice"
	_poly(body, band, Color("#88cedc") if ice else Color("#be803e"))
	for i in range(22, 45, 3):
		var x := start_x + i * SEG
		var a := Vector2(x, height_at(x) + 5.0)
		var b := Vector2(x + 20.0, height_at(x + 20.0) + 4.0)
		_poly(body, PackedVector2Array([a, b, b + Vector2(-4, 3), a + Vector2(-5, 2)]),
			Color("#dbf9ff") if ice else Color("#e7ac61"))


func _sign(body: Node2D, x: float, kind: String) -> void:
	var sign_node := Node2D.new()
	sign_node.position = Vector2(x, height_at(x))
	body.add_child(sign_node)
	_poly(sign_node, PackedVector2Array([Vector2(-3, 0), Vector2(3, 0), Vector2(3, -62), Vector2(-3, -62)]), Color("#684c3b"))
	if kind == "finish":
		for row in 3:
			for column in 6:
				var a := Vector2(column * 8, -72 + row * 8)
				_poly(sign_node, PackedVector2Array([a, a + Vector2(8, 0), a + Vector2(8, 8), a + Vector2(0, 8)]),
					Color.WHITE if (row + column) % 2 == 0 else Color("#243245"))
		return
	var center := Vector2(0, -63)
	var diamond := PackedVector2Array([Vector2(0,-18), Vector2(18,0), Vector2(0,18), Vector2(-18,0)])
	_poly(sign_node, diamond, Color("#38384a")).position = center
	var face := _poly(sign_node, diamond, Color("#9ce6f1") if kind == "ice" else Color("#ffd16e"))
	face.position = center
	face.scale = Vector2(0.83, 0.83)
	var symbol := Line2D.new()
	symbol.width = 3
	symbol.default_color = Color("#483c44")
	symbol.position = center
	if kind == "ice":
		symbol.points = PackedVector2Array([Vector2(-7,6), Vector2(0,1), Vector2(-3,-2), Vector2(6,-7)])
	elif kind == "soft_sand":
		symbol.points = PackedVector2Array([Vector2(-9,3), Vector2(-5,-3), Vector2(0,3), Vector2(5,-3), Vector2(9,2)])
	else:
		symbol.points = PackedVector2Array([Vector2(-8,4), Vector2(5,-5), Vector2(5,5)])
	sign_node.add_child(symbol)


func _add_pickups(body: StaticBody2D, start_x: float, idx: int, rng: RandomNumberGenerator) -> void:
	if stage["id"] == "hills" and _feature_chunk(idx):
		for j in 5:
			var x := start_x + 940.0 + j * 64.0
			var y := height_at(start_x + 940.0) - 76.0 - sin(j * PI / 5.0) * 62.0
			_spawn_pickup(body, "coin", Vector2(x, y))
	if idx <= 0:
		return
	# Coin arc: 5 coins in a small parabola above the ground.
	if rng.randf() < 0.85:
		var cx := start_x + rng.randf_range(300.0, CHUNK_W - 300.0)
		var cy := height_at(cx)
		for j in 5:
			var off := float(j - 2) * 44.0
			var pos := Vector2(cx + off, cy - 70.0 - (2.0 - absf(float(j - 2))) * 26.0)
			_spawn_pickup(body, "coin", pos)
	# Distance signs every 100m (with gold highlight on 500m milestones)
	var start_m := int(floor((start_x - TRIAL_START_X) / PIXELS_PER_METRE))
	var end_m := int(floor((start_x + CHUNK_W - TRIAL_START_X) / PIXELS_PER_METRE))
	var first_sign := ((start_m / 100) + 1) * 100
	var sm := first_sign
	while sm <= end_m:
		if sm >= 100:
			var sx := TRIAL_START_X + float(sm) * PIXELS_PER_METRE
			_spawn_distance_sign(body, sx, sm)
		sm += 100
	# Breakable supply crate every 2 chunks
	if idx % 2 == 1:
		var bx := start_x + rng.randf_range(500.0, CHUNK_W - 450.0)
		_spawn_pickup(body, "crate", Vector2(bx, height_at(bx) - 24.0))
	# Power-ups (Magnet or Shield) every 4 chunks
	if idx % 4 == 2:
		var px := start_x + rng.randf_range(600.0, CHUNK_W - 500.0)
		var pkind := "magnet" if (idx % 8 == 2) else "shield"
		_spawn_pickup(body, pkind, Vector2(px, height_at(px) - 72.0))
	# Boost ramp every 3 chunks
	if idx % 3 == 2:
		var rx := start_x + rng.randf_range(700.0, CHUNK_W - 600.0)
		_spawn_pickup(body, "ramp", Vector2(rx, height_at(rx) - 14.0))
	# Fuel canisters (gradually spaced further apart as difficulty escalates)
	var station := idx % 3 == 0 if idx <= 15 else ((idx - 15) % 4 == 0 if idx <= 35 else (idx - 35) % 5 == 0)
	if station:
		var fx := start_x + rng.randf_range(400.0, CHUNK_W - 400.0)
		_spawn_pickup(body, "fuel", Vector2(fx, height_at(fx) - 60.0))


func _spawn_pickup(body: StaticBody2D, kind: String, pos: Vector2) -> void:
	var chunk_id := floori(pos.x / CHUNK_W)
	var slot := int(body.get_meta("pickup_count", 0))
	body.set_meta("pickup_count", slot + 1)
	var bit := 1 << slot
	if (int(_collected_masks.get(chunk_id, 0)) & bit) != 0:
		return
	var p: Area2D = PICKUP_SCRIPT.new()
	p.setup(kind, pos)
	p.collected.connect(_on_pickup_collected.bind(chunk_id, bit))
	body.add_child(p)


func _on_pickup_collected(kind: String, chunk_id: int, bit: int) -> void:
	_collected_masks[chunk_id] = int(_collected_masks.get(chunk_id, 0)) | bit
	pickup_collected.emit(kind)

func _spawn_distance_sign(body: StaticBody2D, x: float, m: int) -> void:
	var holder := Node2D.new()
	holder.position = Vector2(x, height_at(x))
	body.add_child(holder)
	var is_major := (m % 500 == 0)
	_poly(holder, PackedVector2Array([Vector2(-3, 0), Vector2(3, 0), Vector2(3, -72), Vector2(-3, -72)]), Color("#5d4037"))
	var plate_col := Color("#ffb300") if is_major else Color("#eceff1")
	_poly(holder, PackedVector2Array([Vector2(-34, -92), Vector2(34, -92), Vector2(34, -64), Vector2(-34, -64)]), plate_col)
	var lbl := Label.new()
	lbl.text = "%dm" % m
	lbl.position = Vector2(-32, -90)
	lbl.custom_minimum_size = Vector2(64, 26)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 18)
	lbl.add_theme_color_override("font_color", Color("#1a232e"))
	holder.add_child(lbl)
