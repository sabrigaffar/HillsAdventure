class_name Pickup
extends Area2D
## Procedural pickups & interactive road items:
## coin, fuel, breakable supply crate, coin magnet, shield, and boost ramp.

signal collected(kind: String)

var kind: String = "coin"
var _base_y: float = 0.0
var _t: float = 0.0
var _taken: bool = false
var _magnetized: bool = false


func setup(p_kind: String, p_pos: Vector2) -> void:
	kind = p_kind
	position = p_pos
	_base_y = p_pos.y
	collision_layer = 8
	collision_mask = 6
	monitoring = true
	monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 30.0 if kind == "coin" else (54.0 if kind in ["crate", "ramp"] else 38.0)
	shape.shape = circle
	add_child(shape)
	_build_visual()


func _poly(parent: Node, pts: PackedVector2Array, color: Color) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = pts
	p.color = color
	parent.add_child(p)
	return p


func _disc(parent: Node, center: Vector2, radius: float, color: Color, count: int = 24) -> Polygon2D:
	var pts := PackedVector2Array()
	for i in count:
		var a := TAU * float(i) / float(count)
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	return _poly(parent, pts, color)


func _star_points(radius_outer: float, radius_inner: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var r := radius_outer if i % 2 == 0 else radius_inner
		var a := -PI / 2.0 + TAU * float(i) / 10.0
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


func _build_visual() -> void:
	match kind:
		"coin":
			_disc(self, Vector2(0, 1), 26.5, Color("#714622"))
			_disc(self, Vector2.ZERO, 24.0, Color(0.88, 0.62, 0.08))
			_disc(self, Vector2.ZERO, 20.0, Color(1.0, 0.82, 0.25))
			_poly(self, _star_points(12.0, 5.0), Color(0.95, 0.68, 0.10))
			_poly(self, PackedVector2Array([
				Vector2(-9, -11), Vector2(1, -13), Vector2(-2, -3), Vector2(-11, -3),
			]), Color(1, 1, 1, 0.55))
		"crate":
			# Breakable wooden & steel supply crate
			_poly(self, PackedVector2Array([Vector2(-24, -24), Vector2(24, -24), Vector2(24, 24), Vector2(-24, 24)]), Color("#8d5a2b"))
			_poly(self, PackedVector2Array([Vector2(-20, -20), Vector2(20, -20), Vector2(20, 20), Vector2(-20, 20)]), Color("#b87c41"))
			var cross := Line2D.new()
			cross.points = PackedVector2Array([Vector2(-20, -20), Vector2(20, 20), Vector2(20, -20), Vector2(-20, 20)])
			cross.width = 4.0
			cross.default_color = Color("#5d3818")
			add_child(cross)
			_poly(self, _star_points(11.0, 5.0), Color("#ffd54f"))
		"magnet":
			# Glowing U-shaped Coin Magnet power-up
			_disc(self, Vector2.ZERO, 28.0, Color(1.0, 0.25, 0.45, 0.28), 20)
			_poly(self, PackedVector2Array([
				Vector2(-16, -14), Vector2(-8, -14), Vector2(-8, 6), Vector2(8, 6), Vector2(8, -14), Vector2(16, -14),
				Vector2(16, 14), Vector2(-16, 14),
			]), Color("#e53935"))
			_poly(self, PackedVector2Array([Vector2(-16, -18), Vector2(-8, -18), Vector2(-8, -10), Vector2(-16, -10)]), Color("#eceff1"))
			_poly(self, PackedVector2Array([Vector2(8, -18), Vector2(16, -18), Vector2(16, -10), Vector2(8, -10)]), Color("#eceff1"))
		"shield":
			# Glowing cyan Shield bubble power-up
			_disc(self, Vector2.ZERO, 30.0, Color(0.0, 0.90, 1.0, 0.30), 22)
			_poly(self, PackedVector2Array([
				Vector2(0, -20), Vector2(18, -12), Vector2(14, 10), Vector2(0, 22), Vector2(-14, 10), Vector2(-18, -12),
			]), Color("#00e5ff"))
			_poly(self, PackedVector2Array([
				Vector2(0, -14), Vector2(12, -8), Vector2(9, 7), Vector2(0, 15), Vector2(-9, 7), Vector2(-12, -8),
			]), Color("#e0f7fa"))
		"ramp":
			# Glowing yellow Boost Ramp pad
			_poly(self, PackedVector2Array([Vector2(-46, 14), Vector2(46, 14), Vector2(46, -16)]), Color("#ffab00"))
			_poly(self, PackedVector2Array([Vector2(-38, 12), Vector2(40, 12), Vector2(40, -10)]), Color("#ffe57f"))
			var chev := Line2D.new()
			chev.points = PackedVector2Array([Vector2(-8, 4), Vector2(16, -4), Vector2(4, 10)])
			chev.width = 4.0
			chev.default_color = Color("#d84315")
			add_child(chev)
		_:
			# Red jerry can
			_poly(self, PackedVector2Array([
				Vector2(-18, -22), Vector2(10, -22), Vector2(18, -12),
				Vector2(18, 20), Vector2(-18, 20),
			]), Color(0.85, 0.15, 0.12))
			_poly(self, PackedVector2Array([
				Vector2(-18, -16), Vector2(10, -16), Vector2(10, -12), Vector2(-18, -12),
			]), Color(0.95, 0.35, 0.28))
			_poly(self, PackedVector2Array([Vector2(-3, -8), Vector2(3, -8), Vector2(3, 14), Vector2(-3, 14)]), Color(0.70, 0.10, 0.08))
			_poly(self, PackedVector2Array([Vector2(-12, 0), Vector2(12, 0), Vector2(12, 6), Vector2(-12, 6)]), Color(0.70, 0.10, 0.08))
			_poly(self, PackedVector2Array([Vector2(-14, -22), Vector2(-4, -22), Vector2(-4, -30), Vector2(-14, -30)]), Color(0.15, 0.15, 0.15))
			_poly(self, PackedVector2Array([Vector2(2, -22), Vector2(14, -22), Vector2(14, -28), Vector2(2, -28)]), Color(0.15, 0.15, 0.15))


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	area_entered.connect(_on_area_entered)
	_t = randf() * TAU
	if kind == "coin":
		add_to_group("coins")
	elif kind == "fuel":
		add_to_group("fuel_cans")


func pull_toward(target_pos: Vector2, delta: float) -> void:
	if _taken or kind != "coin":
		return
	_magnetized = true
	global_position = global_position.move_toward(target_pos, 920.0 * delta)
	_base_y = position.y


func _process(delta: float) -> void:
	_t += delta
	if not _magnetized and kind not in ["crate", "ramp"]:
		position.y = _base_y + sin(_t * 2.2) * 5.0
	if kind == "coin":
		scale.x = 0.75 + 0.25 * absf(cos(_t * 1.8))
	elif kind in ["magnet", "shield"]:
		var pulse := 1.0 + 0.08 * sin(_t * 5.0)
		scale = Vector2(pulse, pulse)


func _on_area_entered(_area: Area2D) -> void:
	_on_body_entered(null)


func _on_body_entered(_body: Node2D) -> void:
	if _taken:
		return
	_taken = true
	collected.emit(kind)
	if kind == "crate":
		# Shatter into flying wooden splinters!
		var p := CPUParticles2D.new()
		p.global_position = global_position
		p.emitting = true
		p.one_shot = true
		p.explosiveness = 0.92
		p.amount = 18
		p.lifetime = 0.55
		p.spread = 180.0
		p.initial_velocity_min = 120.0
		p.initial_velocity_max = 280.0
		p.gravity = Vector2(0, 520)
		p.scale_amount_min = 4.0
		p.scale_amount_max = 8.0
		p.color = Color("#c48845")
		get_parent().add_child(p)
		get_tree().create_timer(0.7).timeout.connect(p.queue_free)
		queue_free()
		return
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.6, 1.6), 0.08)
	tween.tween_property(self, "modulate:a", 0.0, 0.12)
	tween.tween_callback(queue_free)
