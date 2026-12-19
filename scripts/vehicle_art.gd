extends RefCounted
## VehicleArt HD: Loads semi-realistic metallic PNG sprites for all 12 vehicles,
## 3 realistic 3D-shaded wheel/rim styles, and bobbing driver helmet sprite,
## layered with dynamic headlights, exhaust flames, engine upgrades, & hybrid mods.

const STEEL_COLOR := Color("#8c96a4")
const CHROME_COLOR := Color("#dce4ed")
const DARK_METAL := Color("#23272e")

const BODY_META := {
	"jeep": {"driver": Vector2(-6, -38), "exhaust": Vector2(-72, 6), "hood": Vector2(48, -22), "roof_y": -55.0, "rear_x": -74.0, "head": Vector2(70, -12)},
	"motocross": {"driver": Vector2(-6, -42), "exhaust": Vector2(-46, -10), "hood": Vector2(16, -24), "roof_y": -48.0, "rear_x": -56.0, "head": Vector2(46, -26)},
	"buggy": {"driver": Vector2(-10, -24), "exhaust": Vector2(-72, -12), "hood": Vector2(-36, -14), "roof_y": -48.0, "rear_x": -80.0, "head": Vector2(74, -10)},
	"tractor": {"driver": Vector2(0, -47), "exhaust": Vector2(54, -68), "hood": Vector2(52, -30), "roof_y": -70.0, "rear_x": -66.0, "head": Vector2(72, -20)},
	"rally": {"driver": Vector2(-6, -31), "exhaust": Vector2(-82, 8), "hood": Vector2(54, -18), "roof_y": -46.0, "rear_x": -84.0, "head": Vector2(79, -6)},
	"pickup": {"driver": Vector2(12, -35), "exhaust": Vector2(-78, 8), "hood": Vector2(58, -18), "roof_y": -52.0, "rear_x": -80.0, "head": Vector2(74, -11)},
	"crawler": {"driver": Vector2(-6, -39), "exhaust": Vector2(-74, -4), "hood": Vector2(54, -26), "roof_y": -58.0, "rear_x": -76.0, "head": Vector2(72, -16)},
	"monster": {"driver": Vector2(12, -48), "exhaust": Vector2(-78, -6), "hood": Vector2(56, -34), "roof_y": -66.0, "rear_x": -82.0, "head": Vector2(76, -22)},
	"trophy": {"driver": Vector2(12, -39), "exhaust": Vector2(-80, 0), "hood": Vector2(54, -28), "roof_y": -58.0, "rear_x": -84.0, "head": Vector2(80, -14)},
	"formula": {"driver": Vector2(-4, -20), "exhaust": Vector2(-84, 4), "hood": Vector2(22, -16), "roof_y": -34.0, "rear_x": -88.0, "head": Vector2(84, 2)},
	"lunar": {"driver": Vector2(4, -36), "exhaust": Vector2(-80, -4), "hood": Vector2(36, -24), "roof_y": -54.0, "rear_x": -82.0, "head": Vector2(74, -8)},
	"tank": {"driver": Vector2(-6, -58), "exhaust": Vector2(-84, -8), "hood": Vector2(40, -26), "roof_y": -68.0, "rear_x": -88.0, "head": Vector2(78, -10)},
}


static func circle_points(radius: float, count: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in count:
		var a := TAU * float(i) / float(count)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


static func _poly(parent: Node, pts: PackedVector2Array, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = color
	parent.add_child(p)
	return p


static func _rail(parent: Node, points: PackedVector2Array, color: Color, width: float) -> void:
	var tube := Line2D.new()
	tube.points = points
	tube.width = width
	tube.default_color = color
	tube.antialiased = true
	tube.begin_cap_mode = Line2D.LINE_CAP_ROUND
	tube.end_cap_mode = Line2D.LINE_CAP_ROUND
	parent.add_child(tube)


static func _add_engine_upgrade(root: Node2D, engine_lvl: int, exhaust_pos: Vector2, hood_pos: Vector2) -> void:
	if engine_lvl <= 0:
		return
	var len_x := 14.0 + engine_lvl * 3.0
	_rail(root, PackedVector2Array([exhaust_pos, exhaust_pos + Vector2(-len_x, -6.0 - engine_lvl * 1.5)]), CHROME_COLOR, 4.5)
	if engine_lvl >= 3:
		_poly(root, PackedVector2Array([
			hood_pos + Vector2(-14, 0), hood_pos + Vector2(10, 0),
			hood_pos + Vector2(14, -10), hood_pos + Vector2(-6, -12),
		]), DARK_METAL)
		_poly(root, PackedVector2Array([
			hood_pos + Vector2(8, -2), hood_pos + Vector2(14, -2),
			hood_pos + Vector2(14, -9), hood_pos + Vector2(8, -9),
		]), Color("#ff5252") if engine_lvl >= 5 else Color("#ffab40"))


static func _add_modular_parts(root: Node2D, mods: Dictionary, roof_y: float, rear_x: float, head_pos: Vector2) -> void:
	var beam := Polygon2D.new()
	beam.name = "HeadlightBeam"
	beam.position = head_pos
	beam.polygon = PackedVector2Array([
		Vector2(0, -5), Vector2(360, -85), Vector2(360, 75), Vector2(0, 7),
	])
	beam.color = Color(1.0, 0.96, 0.72, 0.0)
	beam.z_index = -1
	root.add_child(beam)

	var flame := Polygon2D.new()
	flame.name = "ExhaustFlame"
	flame.position = Vector2(rear_x - 8.0, 2.0)
	flame.polygon = PackedVector2Array([
		Vector2(0, -6), Vector2(-42, 0), Vector2(0, 6),
	])
	flame.color = Color("#ff9100")
	flame.visible = false
	root.add_child(flame)

	if str(mods.get("roof", "none")) == "glider":
		var glider := Node2D.new()
		glider.name = "GliderWing"
		glider.position = Vector2(-6.0, roof_y - 6.0)
		root.add_child(glider)
		_rail(glider, PackedVector2Array([Vector2(-8, 6), Vector2(-4, -10), Vector2(6, -10), Vector2(10, 6)]), DARK_METAL, 3.5)
		_poly(glider, PackedVector2Array([
			Vector2(-48, -12), Vector2(42, -16), Vector2(34, -8), Vector2(-42, -5),
		]), Color("#29b6f6"))
		_poly(glider, PackedVector2Array([
			Vector2(-46, -12), Vector2(40, -16), Vector2(38, -12), Vector2(-44, -9),
		]), Color("#e1f5fe"))

	if str(mods.get("rear", "none")) == "jet":
		var jet := Node2D.new()
		jet.name = "JetNozzle"
		jet.position = Vector2(rear_x, -6.0)
		root.add_child(jet)
		_poly(jet, PackedVector2Array([
			Vector2(10, -10), Vector2(-18, -13), Vector2(-24, -8), Vector2(-24, 8), Vector2(-18, 13), Vector2(10, 10),
		]), DARK_METAL)
		_poly(jet, PackedVector2Array([
			Vector2(6, -6), Vector2(-14, -8), Vector2(-14, -3), Vector2(6, -2),
		]), CHROME_COLOR)
		_poly(jet, PackedVector2Array([
			Vector2(-24, -7), Vector2(-28, -9), Vector2(-28, 9), Vector2(-24, 7),
		]), Color("#00e5ff"))
		flame.position = Vector2(rear_x - 28.0, -6.0)


static func build_body(spec: Dictionary, upgrades: Dictionary = {}, mods: Dictionary = {}) -> Node2D:
	var root := Node2D.new()
	root.name = "Art"
	var body_id := String(spec["body"])
	var meta: Dictionary = BODY_META.get(body_id, BODY_META["jeep"])
	var eng_lvl := int(upgrades.get("engine", 0))

	# 1. Bobbing Driver Head (behind window glass for closed cabs, on top for open vehicles)
	var head := Node2D.new()
	head.name = "DriverHead"
	head.position = (meta["driver"] as Vector2) + Vector2(0, 6)
	var head_spr := Sprite2D.new()
	var head_tex := load("res://assets/vehicles/driver_head.png") as Texture2D
	if head_tex != null:
		head_spr.texture = head_tex
		head_spr.scale = Vector2(0.42, 0.42)
		head_spr.position = Vector2(0, -8)
		head_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	head.add_child(head_spr)
	var open_top := body_id in ["motocross", "buggy", "formula", "tank"]
	if not open_top:
		root.add_child(head)

	# 2. Semi-Realistic Metallic PNG Vehicle Body Sprite
	var spr := Sprite2D.new()
	spr.name = "BodySprite"
	var body_tex := load("res://assets/vehicles/%s.png" % body_id) as Texture2D
	if body_tex != null:
		spr.texture = body_tex
		spr.scale = Vector2(0.5, 0.5)
		spr.position = Vector2.ZERO
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	if spec.has("cosmetic_tint"):
		spr.modulate = Color.WHITE.lerp((spec["cosmetic_tint"] as Color).lightened(0.25), 0.52)
	root.add_child(spr)

	if open_top:
		root.add_child(head)

	# 3. Engine Upgrades & Modular Parts
	_add_engine_upgrade(root, eng_lvl, meta["exhaust"] as Vector2, meta["hood"] as Vector2)
	_add_modular_parts(root, mods, float(meta["roof_y"]), float(meta["rear_x"]), meta["head"] as Vector2)
	return root


static func build_wheel(radius: float, tire_lvl: int = 0, wheel_mod: String = "stock") -> Node2D:
	var root := Node2D.new()
	root.name = "WheelArt"
	var r := radius * (1.0 + tire_lvl * 0.030)
	var style := wheel_mod if wheel_mod in ["monster", "slick"] else "stock"
	var tex := load("res://assets/vehicles/wheel_%s.png" % style) as Texture2D
	var spr := Sprite2D.new()
	if tex != null:
		spr.texture = tex
		var s := r / 120.0
		spr.scale = Vector2(s, s)
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	root.add_child(spr)
	return root


static func build_parked(spec: Dictionary, upgrades: Dictionary = {}, mods: Dictionary = {}) -> Node2D:
	var data := preload("res://scripts/vehicle_data.gd")
	var root := Node2D.new()
	var tire_lvl := int(upgrades.get("tires", 0))
	var susp_lvl := int(upgrades.get("suspension", 0))
	var wheel_mod := str(mods.get("wheels", "stock"))
	var spring_col := Color("#ff5252") if susp_lvl >= 3 else (Color("#ffca28") if susp_lvl >= 1 else STEEL_COLOR)
	for axle in 2:
		var anchor: Vector2 = data.wheel_anchor(spec, axle)
		var lift := susp_lvl * 1.8
		var center := anchor + Vector2.DOWN * (data.rest_length(spec, axle, wheel_mod) - 5.0 + lift)
		_rail(root, PackedVector2Array([anchor, center]), DARK_METAL, 6.0)
		var coils := PackedVector2Array()
		for k in 6:
			var t := float(k) / 5.0
			var p := anchor.lerp(center, t)
			var side := (-6.0 if k % 2 == 0 else 6.0) if (k > 0 and k < 5) else 0.0
			coils.append(p + Vector2(side, 0))
		_rail(root, coils, spring_col, 2.8)
		var wheel := build_wheel(data.wheel_radius(spec, axle, wheel_mod), tire_lvl, wheel_mod)
		wheel.name = "Wheel%d" % axle
		wheel.position = center
		root.add_child(wheel)
	root.add_child(build_body(spec, upgrades, mods))
	return root
