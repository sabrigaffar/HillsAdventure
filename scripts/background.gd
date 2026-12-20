class_name GameBackground
extends CanvasLayer
## Background v2: gradient sky, glowing sun, drifting clouds, two parallax
## mountain layers (snow-capped peaks for the snow stage, flat-top mesas
## for the desert), plus twinkling stars at dusk. All procedural — no images.
## Viewport-aware (landscape 1280x720) and follows a camera Node2D.

const MOUNT_W := 2600.0

var stage: Dictionary = {}
var follow: Node2D = null

var _sky: TextureRect
var _sun: Polygon2D
var _clouds: Array = []
var _stars: Array = []
var _far_a: Node2D
var _far_b: Node2D
var _near_a: Node2D
var _near_b: Node2D
var _time: float = 0.0
var _night_tint: ColorRect
var _night_alpha := 0.0
var _last_vp_size := Vector2.ZERO


func setup(p_stage: Dictionary, p_follow: Node2D) -> void:
	stage = p_stage
	follow = p_follow
	layer = -10
	_build()


func _viewport_size() -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return Vector2(1280.0, 720.0)
	var r := vp.get_visible_rect().size
	if r.x <= 10.0 or r.y <= 10.0:
		return Vector2(1280.0, 720.0)
	return r


func _build() -> void:
	var vp_size := _viewport_size()
	_last_vp_size = vp_size

	# Gradient sky.
	var grad := Gradient.new()
	grad.set_color(0, stage["sky_top"])
	grad.set_color(1, stage["sky_bottom"])
	grad.add_point(0.62, Color(stage["sky_bottom"]).lerp(stage["sky_top"], 0.28))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.width = 8
	tex.height = 512
	tex.fill = GradientTexture2D.FILL_LINEAR
	tex.fill_from = Vector2(0.5, 0)
	tex.fill_to = Vector2(0.5, 1)
	_sky = TextureRect.new()
	_sky.texture = tex
	_sky.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sky.size = vp_size
	_sky.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(_sky)

	# Stars (snow stage dusk only).
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	for i in 48:
		var star := Polygon2D.new()
		star.polygon = _circle_points(rng.randf_range(1.4, 3.2), 6)
		star.color = Color(1, 1, 1, rng.randf_range(0.5, 0.95))
		star.position = Vector2(rng.randf_range(0, vp_size.x), rng.randf_range(0, vp_size.y * 0.48))
		add_child(star)
		_stars.append(star)

	_night_tint = ColorRect.new()
	_night_tint.set_anchors_preset(Control.PRESET_FULL_RECT)
	_night_tint.size = vp_size
	_night_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_night_tint.color = Color(0.03, 0.05, 0.14, 0.0)
	add_child(_night_tint)

	# Sun with a soft glow, top-right.
	var sun_pos := Vector2(vp_size.x * 0.80, vp_size.y * 0.20)
	var halo_gradient := Gradient.new()
	halo_gradient.set_color(0, Color(stage["sun"], 0.55))
	halo_gradient.set_color(1, Color(stage["sun"], 0.0))
	var halo_texture := GradientTexture2D.new()
	halo_texture.gradient = halo_gradient
	halo_texture.fill = GradientTexture2D.FILL_RADIAL
	halo_texture.fill_from = Vector2(0.5, 0.5)
	halo_texture.fill_to = Vector2(0.99, 0.5)
	halo_texture.width = 240
	halo_texture.height = 240
	var halo := Sprite2D.new()
	halo.texture = halo_texture
	halo.position = sun_pos
	halo.scale = Vector2(1.65, 1.65)
	add_child(halo)

	_sun = Polygon2D.new()
	_sun.polygon = _circle_points(56.0, 28)
	_sun.color = stage["sun"]
	_sun.position = sun_pos
	add_child(_sun)

	# Clouds (skip on Moon and Mars).
	if stage["id"] not in ["moon", "mars"]:
		for i in 6:
			var cloud := _make_cloud(i)
			cloud.position = Vector2(float(i) * 230.0 + 30.0, 70.0 + float(i % 3) * 80.0)
			cloud.set_meta("speed", 7.0 + float(i % 3) * 4.0)
			add_child(cloud)
			_clouds.append(cloud)

	# Mountain layers (two copies each, tiled for wrapping).
	_far_a = _make_mountains(stage["mount_far"], 385.0, 40, false)
	_far_b = _make_mountains(stage["mount_far"], 385.0, 40, false)
	_near_a = _make_mountains(stage["mount_near"], 277.0, 80, true)
	_near_b = _make_mountains(stage["mount_near"], 277.0, 80, true)
	add_child(_far_a)
	add_child(_far_b)
	add_child(_near_a)
	add_child(_near_b)


func _make_cloud(index: int) -> Node2D:
	var cloud := Node2D.new()
	var silhouette := PackedVector2Array()
	var colors := PackedColorArray()
	var shade := Color(stage["sky_top"]).lerp(Color("#faeedf"), 0.66)
	for i in 41:
		var x := -1.0 + i / 20.0
		var contour := maxf(0.0, 1.0 - x * x)
		var crest := 0.40 + 0.60 * absf(sin(PI * (x * 1.28 + 0.22 * index)))
		silhouette.append(Vector2(x * 76.0, -20.0 * contour * crest))
		colors.append(Color("#fff4df"))
	for i in range(40, -1, -1):
		var x := -1.0 + i / 20.0
		silhouette.append(Vector2(x * 76.0, 2.0 + 10.0 * (1.0 - x * x)))
		colors.append(shade)
	var shape := Polygon2D.new()
	shape.polygon = silhouette
	shape.vertex_colors = colors
	cloud.add_child(shape)
	cloud.scale = Vector2.ONE * (0.72 + 0.24 * (index % 3))
	cloud.modulate.a = 0.58 if stage["id"] == "snow" else 0.82
	return cloud


func _make_mountains(color: Color, height: float, seed_offset: int, detailed: bool) -> Node2D:
	var root := Node2D.new()
	var bottom := _viewport_size().y
	var ridge := PackedVector2Array()
	var colors := PackedColorArray()
	var desert: bool = stage["id"] in ["desert", "dunes", "ledge"]
	for i in 81:
		var phase := float(i) / 80.0 * TAU
		var mass := 0.51 + 0.18 * cos(phase * 3.0 + seed_offset) + 0.11 * sin(phase * 7.0 + seed_offset)
		var crag := 0.14 * absf(sin(phase * 13.0))
		if desert:
			mass = minf(0.70, mass + crag * 1.7)
		else:
			mass += crag
		ridge.append(Vector2(MOUNT_W * i / 80.0, bottom - height * (mass + 0.36)))
		colors.append(color.lightened(0.13))
	var profile := ridge.duplicate()
	profile.append(Vector2(MOUNT_W, bottom + 220.0))
	profile.append(Vector2(0, bottom + 220.0))
	colors.append(color.darkened(0.14))
	colors.append(color.darkened(0.14))
	var range_shape := Polygon2D.new()
	range_shape.polygon = profile
	range_shape.vertex_colors = colors
	root.add_child(range_shape)
	for i in range(1, ridge.size() - 1):
		var crest := ridge[i]
		if crest.y > ridge[i - 1].y or crest.y >= ridge[i + 1].y:
			continue
		var right := ridge[i + 1]
		var face := Polygon2D.new()
		face.polygon = PackedVector2Array([crest, right, right + Vector2(26, 36), crest + Vector2(14, 23)])
		face.color = Color(color.darkened(0.22), 0.56)
		root.add_child(face)
		if detailed and stage["id"] in ["snow", "glacier"]:
			var cap := Polygon2D.new()
			cap.polygon = PackedVector2Array([crest.lerp(ridge[i - 1], 0.75), crest, crest.lerp(right, 0.86), crest + Vector2(6, 10), crest + Vector2(-2, 8), crest + Vector2(-12, 14)])
			cap.color = Color("#e0e6f3")
			root.add_child(cap)
	return root


func _circle_points(radius: float, count: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in count:
		var a := TAU * float(i) / float(count)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


func _ensure_viewport_size() -> void:
	var r := _viewport_size()
	if r == _last_vp_size:
		return
	_last_vp_size = r
	if _sky != null:
		_sky.size = r
	if _night_tint != null:
		_night_tint.size = r


func _process(delta: float) -> void:
	_ensure_viewport_size()
	_time += delta
	var cam_x := 0.0
	if follow != null:
		cam_x = follow.global_position.x
	# Mountains parallax with wrap-around.
	_set_layer(_far_a, _far_b, cam_x * 0.12)
	_set_layer(_near_a, _near_b, cam_x * 0.30)
	# Clouds drift slowly.
	var vw := _viewport_size().x
	for cloud in _clouds:
		cloud.position.x += float(cloud.get_meta("speed")) * delta
		if cloud.position.x > vw + 140.0:
			cloud.position.x = -160.0
	# Stars twinkle.
	var star_vis := 1.0 if stage["id"] in ["snow", "glacier", "moon", "highway", "mars"] else _night_alpha
	for i in _stars.size():
		var star := _stars[i] as Polygon2D
		var base := 0.55 + 0.35 * sin(_time * 1.7 + float(i) * 1.3)
		star.modulate.a = clampf(base * star_vis, 0.0, 1.0)


func _set_layer(a: Node2D, b: Node2D, offset: float) -> void:
	var base := -fposmod(offset, MOUNT_W)
	a.position = Vector2(base, 0)
	b.position = Vector2(base + MOUNT_W, 0)


func set_night_factor(alpha: float) -> void:
	if stage.get("id", "") in ["moon", "highway"]:
		_night_alpha = 1.0
		return
	_night_alpha = clampf(alpha, 0.0, 1.0)
	if _night_tint != null:
		_night_tint.color = Color(0.03, 0.05, 0.15, _night_alpha * 0.62)
