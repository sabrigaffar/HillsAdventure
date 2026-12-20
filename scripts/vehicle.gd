class_name Vehicle
extends Node2D
## Per-axle spring, contact patch and road forces move the same rigid chassis the player sees.

signal landed(air_seconds: float, angle_error: float, impact_speed: float)
signal overturned(axis: String)
signal body_impact(severity: float)

const VEHICLE_ART := preload("res://scripts/vehicle_art.gd")
const DATA := preload("res://scripts/vehicle_data.gd")
const ROLL := preload("res://scripts/axle_roll.gd")
const CHASSIS := preload("res://scripts/chassis.gd")
const MAX_ANGULAR_VEL := 7.5
const DROOP := 9.0
# Tire grip and rolling resistance at a wheel patch.
const MATERIALS := {
	"soft_sand": Vector2(0.68, 8.0), "sand": Vector2(0.89, 5.0),
	"scree": Vector2(0.88, 5.2), "rock": Vector2(1.14, 4.1),
	"mud": Vector2(0.62, 10.0), "loam": Vector2(0.90, 4.8),
	"ice": Vector2(0.27, 0.8), "frost": Vector2(0.68, 2.3),
	"shale": Vector2(0.77, 4.7), "planks": Vector2(0.82, 3.3),
}

var chassis: RigidBody2D
var terrain: Terrain
var gas_pressed := false
var brake_pressed := false
var lean_input := 0.0
var roll: ROLL
var engine_rpm := 800.0
var _engine_level: int
var _tires_level: int
var _suspension_level: int
var _driver_head: Node2D
var _head_angle := 0.0
var _head_vel := 0.0
var _mods := {"wheels": "stock", "roof": "none", "rear": "none"}
var _headlight_beam: Polygon2D
var _exhaust_flame: Polygon2D
var _glider_wing: Node2D
var _shield_bubble: Polygon2D
var _scrape_sparks: CPUParticles2D
var nitro_active := false
var shield_active := false
var _body_art: Node2D
var _deck: Polygon2D
var _hull_shape: CollisionPolygon2D
var _original_hull: PackedVector2Array
var _last_roll_step := -1000
var _pitch_tipped := false
var _roll_tipped := false
var _previous_velocity := Vector2.ZERO
var _previous_body_contact := false
var hull_contact := false
var off_edge := false
var powered := true
var controls_enabled := true
var reads_player_input := true
var tire_type := "all"
var equipment := ""
var brake_power := 1.0
var drive_grip := 1.0
var hazard_grip := 1.0
var hazard_drag := 1.0
var skill_grip := 1.0
var short_gears := 1.0
var protection := 1.0
var base_inertia := 0.0
var wear_factor := 1.0
var stage_friction := 1.0
var dust_color := Color("#c3ae90")
var wheel_contact := [false, false]
var wheel_air_time := 0.0
var wheel_lengths := [0.0, 0.0]
var wheel_hits := [Vector2.ZERO, Vector2.ZERO]
var wheel_load := [0.0, 0.0]
var road_angle := 0.0
var _seen_ground := false
var _spec: Dictionary
var _wheels: Array[Node2D] = []
var _struts: Array[Line2D] = []
var _dust: Array[CPUParticles2D] = []
var _spin := [0.0, 0.0]
var _spring_k: float
var _spring_c: float
var _engine_force: float
var _top_speed: float
var _grip: float
var _droop: float
var _upside_time := 0.0
var _shadow: Polygon2D
var _tracks := PackedVector2Array()
var _last_track: Array = [null, null]


func setup(id: String, engine: int, tires: int, suspension: int, friction: float, spawn: Vector2, road: Terrain = null) -> void:
	_spec = DATA.get_vehicle(id)
	_engine_level = engine
	_tires_level = tires
	_suspension_level = suspension
	_mods = SaveManager.get_equipped_mods() if is_instance_valid(SaveManager) else {"wheels": "stock", "roof": "none", "rear": "none"}
	roll = ROLL.new(_spec, suspension)
	terrain = road
	stage_friction = friction
	_engine_force = DATA.tuned_stat(_spec, "engine", engine)
	_top_speed = float(_spec["top_speed"]) * (1.0 + 0.06 * engine) * (1.14 if str(_mods.get("wheels", "stock")) == "slick" else 1.0)
	_grip = DATA.tuned_stat(_spec, "tires", tires) * (1.22 if str(_mods.get("wheels", "stock")) == "monster" else 1.0)
	_droop = DROOP + 0.7 * suspension
	var frequency := DATA.tuned_stat(_spec, "suspension", suspension)
	var axle_mass := float(_spec["mass"]) * 0.5
	_spring_k = axle_mass * frequency * frequency
	_spring_c = 2.0 * axle_mass * frequency * (0.62 + 0.018 * suspension)
	_shadow = Polygon2D.new()
	_shadow.polygon = VEHICLE_ART.circle_points(1.0, 28)
	add_child(_shadow)
	_shadow.hide()
	_build_chassis(spawn)
	base_inertia = chassis.inertia
	_build_wheels()


func configure_drive(kit: Dictionary, weather: String, wear: float, levels: Dictionary) -> void:
	tire_type = kit.get("tires", "all")
	equipment = kit.get("rig", "")
	brake_power = DATA.tuned_stat(_spec, "brakes", levels.brakes)
	short_gears = DATA.tuned_stat(_spec, "gears", levels.gears)
	drive_grip = DATA.tuned_stat(_spec, "drive", levels.drive)
	protection = DATA.tuned_stat(_spec, "armor", levels.armor)
	wear_factor = 1.0 - clampf(wear, 0, 100) * 0.0024
	stage_friction *= float({"rain": 0.87, "snow": 0.9, "dust": 0.95}.get(weather, 1.0))
	if equipment == "climb":
		short_gears *= 1.22
		_top_speed *= 0.90
	elif equipment == "sport":
		_top_speed *= 1.08
		brake_power *= 1.12


func apply_cosmetic(id: String) -> void:
	var catalog: Dictionary = Career.cosmetic_catalog()
	if id == "stock" or not catalog.has(id): return
	var tint: Color = catalog[id].tint
	var body_spr := _body_art.get_node_or_null("BodySprite") as Sprite2D
	if body_spr != null:
		body_spr.modulate = Color.WHITE.lerp(tint.lightened(0.25), 0.52)
	_deck.color = tint.darkened(0.23)
	var stripe := Polygon2D.new()
	stripe.polygon = PackedVector2Array([Vector2(-44,-12), Vector2(44,-12), Vector2(35,-5), Vector2(-44,-5)])
	stripe.color = Color("#f7e9be") if id in ["veteran", "champion"] else tint.lightened(0.40)
	_body_art.add_child(stripe)
	if id in ["veteran", "champion"]:
		var badge := Label.new()
		badge.text = "V" if id == "veteran" else "1"
		badge.position = Vector2(-15, -32)
		badge.add_theme_font_size_override("font_size", 23)
		badge.modulate = Color("#fff1ae")
		_body_art.add_child(badge)
	set_dust_color(tint.lightened(0.35))


func set_payload(kg: float, overload: float) -> void:
	var mass := float(_spec.mass) + maxf(0, kg) / 350.0
	chassis.mass = mass
	chassis.inertia = base_inertia * mass / float(_spec.mass)
	chassis.center_of_mass = Vector2(-minf(6, kg / 130), 44.0 - roll.cg_height - minf(6.0, overload * 6.0))


func prepare_for_tow(kg: float) -> void:
	var mass := maxf(1.0, kg / 180.0)
	var scale_factor := mass / chassis.mass
	chassis.mass = mass
	chassis.inertia *= scale_factor
	_spring_k *= scale_factor
	_spring_c *= scale_factor
	chassis.collision_layer = 4
	reads_player_input = false
	controls_enabled = false
	powered = false


func _build_chassis(spawn: Vector2) -> void:
	var body := CHASSIS.new()
	body.road = terrain
	chassis = body
	chassis.name = "Chassis"
	chassis.position = spawn
	chassis.mass = float(_spec["mass"])
	chassis.can_sleep = false
	chassis.continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	chassis.contact_monitor = true
	chassis.max_contacts_reported = 4
	chassis.linear_damp = 0.05
	chassis.angular_damp = 0.48
	var wheelbase: float = _spec["front_anchor"].x - _spec["rear_anchor"].x
	chassis.inertia = chassis.mass * wheelbase * wheelbase * 0.115
	chassis.collision_layer = 2
	chassis.collision_mask = 1
	chassis.center_of_mass_mode = RigidBody2D.CENTER_OF_MASS_MODE_CUSTOM
	chassis.center_of_mass = Vector2(0, 44.0 - roll.cg_height)
	var mat := PhysicsMaterial.new()
	mat.friction = 0.3
	mat.bounce = 0.0
	chassis.physics_material_override = mat
	add_child(chassis)
	# Narrow belly (x -44..44) with high clearance: the belly cannot
	# beach on a crest between the wheels.
	var col := CollisionPolygon2D.new()
	col.polygon = PackedVector2Array([
		Vector2(-60, 12), Vector2(-60, -20), Vector2(-44, -26),
		Vector2(-30, -52), Vector2(24, -52), Vector2(38, -26),
		Vector2(60, -22), Vector2(60, 12), Vector2(44, 16), Vector2(-44, 16),
	])
	var roof_scale: float = {"buggy": 0.82, "rally": 0.82, "tractor": 1.18}.get(_spec["body"], 1.0)
	var hull := col.polygon
	for i in hull.size():
		if hull[i].y < 0.0:
			hull[i].y *= roof_scale
	col.polygon = hull
	_original_hull = hull
	_hull_shape = col
	body.hull = col
	chassis.add_child(col)
	_deck = Polygon2D.new()
	_deck.color = Color(_spec.color).darkened(0.23)
	chassis.add_child(_deck)
	_body_art = VEHICLE_ART.build_body(_spec, {"engine": _engine_level, "tires": _tires_level, "suspension": _suspension_level}, _mods)
	chassis.add_child(_body_art)
	_driver_head = _body_art.get_node_or_null("DriverHead")
	_headlight_beam = _body_art.get_node_or_null("HeadlightBeam")
	_exhaust_flame = _body_art.get_node_or_null("ExhaustFlame")
	_glider_wing = _body_art.get_node_or_null("GliderWing")
	_shield_bubble = Polygon2D.new()
	_shield_bubble.polygon = VEHICLE_ART.circle_points(92.0, 32)
	_shield_bubble.color = Color(0.15, 0.90, 1.0, 0.22)
	_shield_bubble.visible = false
	chassis.add_child(_shield_bubble)
	_scrape_sparks = CPUParticles2D.new()
	_scrape_sparks.emitting = false
	_scrape_sparks.amount = 18
	_scrape_sparks.lifetime = 0.28
	_scrape_sparks.local_coords = false
	_scrape_sparks.direction = Vector2(-1, -0.6)
	_scrape_sparks.spread = 45.0
	_scrape_sparks.initial_velocity_min = 90.0
	_scrape_sparks.initial_velocity_max = 220.0
	_scrape_sparks.gravity = Vector2(0, 380)
	_scrape_sparks.scale_amount_min = 2.5
	_scrape_sparks.scale_amount_max = 4.5
	_scrape_sparks.color = Color("#ffea00")
	chassis.add_child(_scrape_sparks)


func _build_wheels() -> void:
	var puff := _soft_circle_texture()
	var axles := Node2D.new()
	chassis.add_child(axles)
	chassis.move_child(axles, 0)
	for i in 2:
		var strut := Line2D.new()
		strut.width = 6
		strut.antialiased = true
		strut.default_color = Color("#80919b")
		axles.add_child(strut)
		_struts.append(strut)
		var wm := str(_mods.get("wheels", "stock"))
		var wheel := VEHICLE_ART.build_wheel(DATA.wheel_radius(_spec, i, wm), _tires_level, wm)
		axles.add_child(wheel)
		_wheels.append(wheel)
		wheel_lengths[i] = DATA.rest_length(_spec, i, str(_mods.get("wheels", "stock"))) + _droop
		_position_wheel(i, chassis.to_global(DATA.wheel_anchor(_spec, i)), Vector2.DOWN)
		var dust := CPUParticles2D.new()
		dust.amount = 14
		dust.lifetime = 0.38
		dust.local_coords = false
		dust.direction = Vector2(-1, -0.5)
		dust.spread = 32
		dust.initial_velocity_min = 35
		dust.initial_velocity_max = 140
		dust.gravity = Vector2(0, 170)
		dust.scale_amount_min = 0.28
		dust.scale_amount_max = 0.72
		dust.texture = puff
		dust.emitting = false
		dust.color = Color(dust_color, 0.54)
		add_child(dust)
		_dust.append(dust)
	move_child(chassis, -1)


static func _soft_circle_texture() -> Texture2D:
	# Small radial-gradient disc so dust reads as soft puffs, not squares.
	var size := 32
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	for y in size:
		for x in size:
			var d := Vector2(x - size / 2.0, y - size / 2.0).length() / (size / 2.0)
			var a := clampf(1.0 - d, 0.0, 1.0)
			img.set_pixel(x, y, Color(1, 1, 1, a * a))
	return ImageTexture.create_from_image(img)


func _position_wheel(i: int, anchor: Vector2, axis: Vector2) -> void:
	var center: Vector2 = anchor + axis * float(wheel_lengths[i])
	_wheels[i].global_position = center
	var flatten := maxf(0.20, absf(cos(roll.angle)))
	var frame := Transform2D(chassis.rotation, center)
	var ellipse := Transform2D(Vector2.RIGHT, Vector2.DOWN * flatten, Vector2.ZERO)
	_wheels[i].global_transform = frame * ellipse * Transform2D(_spin[i] - chassis.rotation, Vector2.ZERO)
	_struts[i].points = PackedVector2Array([chassis.to_local(anchor), chassis.to_local(center)])


func _wheel_step(i: int, delta: float, gas: bool, brake: bool) -> void:
	var cosine := cos(roll.angle)
	var wm := str(_mods.get("wheels", "stock"))
	var radius := DATA.wheel_radius(_spec, i, wm) * maxf(0.18, absf(cosine))
	var rest := DATA.rest_length(_spec, i, wm) * maxf(0.20, absf(cosine))
	var reach := rest + _droop
	var axis := Vector2.DOWN.rotated(chassis.rotation) * (1.0 if cosine >= 0.0 else -1.0)
	var local_anchor := DATA.wheel_anchor(_spec, i)
	local_anchor.y = local_anchor.y * cosine + roll.half_track * absf(sin(roll.angle))
	var anchor := chassis.to_global(local_anchor)
	var query := PhysicsRayQueryParameters2D.create(anchor, anchor + axis * (reach + radius * 2.0), 1, [chassis.get_rid()])
	var hit := get_world_2d().direct_space_state.intersect_ray(query)
	var normal: Vector2 = hit.get("normal", -axis)
	var hit_pos: Vector2 = hit.get("position", anchor)
	var alignment := -axis.dot(normal)
	# The ray goes to the road. Travel is measured to the centre of the circular tire.
	var length_now := (hit_pos - anchor).dot(axis) - radius / maxf(0.5, alignment)
	var touching := cosine > 0.24 and not hit.is_empty() and alignment > 0.5 and length_now <= reach
	wheel_contact[i] = touching
	if not touching:
		wheel_load[i] = 0.0
		wheel_lengths[i] = move_toward(wheel_lengths[i], reach, 180.0 * delta)
		_spin[i] += chassis.linear_velocity.dot(Vector2.RIGHT.rotated(chassis.rotation)) / radius * delta
		_dust[i].emitting = false
		_last_track[i] = null
		_position_wheel(i, anchor, axis)
		return
	var min_length := maxf(3.0, rest - 23.0)
	wheel_lengths[i] = clampf(length_now, min_length, reach)
	var center_of_mass := chassis.to_global(chassis.center_of_mass)
	var arm := anchor - center_of_mass
	var anchor_speed := chassis.linear_velocity + Vector2(-arm.y, arm.x) * chassis.angular_velocity
	# A rising road compresses the spring even when the chassis is travelling horizontally.
	var compression_rate := -anchor_speed.dot(normal) / alignment
	var load_force := _spring_k * (rest - length_now) + _spring_c * compression_rate
	load_force += _spring_k * 2.0 * maxf(0.0, min_length - length_now)
	load_force = clampf(load_force, 0.0, chassis.mass * 4400.0)
	chassis.apply_force(normal * load_force, anchor - chassis.global_position)
	wheel_load[i] = load_force
	# Perpendicular projection gives the actual rubber contact on a sloped surface.
	var contact: Vector2 = anchor + axis * length_now - normal * radius
	wheel_hits[i] = contact
	road_angle = normal.angle() + PI * 0.5
	var tangent := Vector2(-normal.y, normal.x)
	var slip_arm := contact - center_of_mass
	var patch_speed := chassis.linear_velocity + Vector2(-slip_arm.y, slip_arm.x) * chassis.angular_velocity
	var speed := patch_speed.dot(tangent)
	var surface := terrain.surface_at(contact.x) if terrain != null else ""
	var material := material_response(surface)
	var traction := stage_friction * _grip * material.x * roll.width_factor * drive_grip
	var resistance := material.y
	var limit := load_force * 1.55 * traction
	var drive := 0.0
	if brake:
		if speed > 24.0:
			drive = -minf(20000.0, speed * 120.0) * brake_power
		elif powered and speed > -280.0:
			drive = -_engine_force * 0.38
	elif gas:
		drive = _engine_force * 0.62 * clampf((_top_speed - speed) / (_top_speed * 0.16), 0.0, 1.0)
		drive *= wear_factor * lerpf(short_gears, 1.0, clampf(absf(speed) / _top_speed, 0, 1))
	var rolling := -speed * resistance * chassis.mass / 6.0
	var force := clampf(drive + rolling, -limit, limit)
	# A short lever transfers weight under power and braking while keeping hill starts controllable.
	var climb := smoothstep(0.48, 0.92, -road_angle)
	var leverage := (0.26 + 0.68 * climb) * roll.cg_height / 38.0
	var drive_point := center_of_mass.lerp(contact, leverage)
	chassis.apply_force(tangent * force, drive_point - chassis.global_position)
	_spin[i] += speed / radius * delta
	_position_wheel(i, anchor, axis)
	var slipping := absf(drive + rolling) > limit * 0.94 and absf(drive) > 200.0
	var dust := _dust[i]
	dust.global_position = contact
	dust.emitting = load_force > 0.0 and absf(speed) > 115.0 and (slipping or surface == "soft_sand")
	if surface == "pine" or surface == "ice":
		_track(i, contact)
	else:
		_last_track[i] = null


func _track(i: int, point: Vector2) -> void:
	if _last_track[i] == null:
		_last_track[i] = point
		return
	var previous: Vector2 = _last_track[i]
	if point.distance_squared_to(previous) < 225.0:
		return
	if point.distance_squared_to(previous) < 4900.0:
		_tracks.append(to_local(previous) + Vector2(0, 2))
		_tracks.append(to_local(point) + Vector2(0, 2))
		if _tracks.size() > 160:
			_tracks = _tracks.slice(2)
		queue_redraw()
	_last_track[i] = point


func _draw() -> void:
	if _tracks.size() >= 2:
		draw_multiline(_tracks, Color(0.22, 0.37, 0.49, 0.55), 3.0, true)


func _physics_process(delta: float) -> void:
	if chassis == null:
		return
	var gas := controls_enabled and powered and (gas_pressed or (reads_player_input and Input.is_action_pressed("gas")))
	var brake := controls_enabled and (brake_pressed or (reads_player_input and Input.is_action_pressed("brake")))
	_wheel_step(0, delta, gas, brake)
	_wheel_step(1, delta, gas, brake)
	hull_contact = chassis.get_contact_count() > 0
	if hull_contact and not _previous_body_contact:
		var impact_speed := (chassis.linear_velocity - _previous_velocity).length()
		if impact_speed > 95.0:
			body_impact.emit(clampf(impact_speed / 450.0, 0.1, 1.0))
	_previous_body_contact = hull_contact

	# Responsive air pitch balance: tuned per weight class (matches Godot 2D: gas raises nose CCW, brake lowers nose CW)
	var grounded: bool = bool(wheel_contact[0]) or bool(wheel_contact[1])
	if controls_enabled and not grounded:
		var balance_dir := lean_input
		if brake:
			balance_dir += 1.0
		if gas:
			balance_dir -= 1.0
		balance_dir = clampf(balance_dir, -1.25, 1.25)

		var air_stat := float(_spec.get("air", 1.0))
		var air_balance := float(_spec.get("air_balance", 1.0))
		var heavy_boost := 1.35 if chassis.mass >= 8.0 else (0.78 if chassis.mass <= 5.2 else 1.0)
		var max_spin := 5.8 if chassis.mass >= 8.0 else 4.2
		var damp_rate := 3.2 if chassis.mass >= 8.0 else 4.6

		if absf(balance_dir) > 0.01:
			var base_torque := 8.5 + 0.23 * _suspension_level
			var pitch_torque := chassis.inertia * base_torque * air_stat * air_balance * heavy_boost * balance_dir
			chassis.apply_torque(pitch_torque)
			chassis.angular_velocity = clampf(chassis.angular_velocity, -max_spin, max_spin)
		else:
			chassis.angular_velocity = lerpf(chassis.angular_velocity, 0.0, 1.0 - exp(-damp_rate * delta))

	# Modular Nitro / Jet Thruster physics & Exhaust Flame
	if nitro_active and controls_enabled:
		var jet_mult := 1.48 if str(_mods.get("rear", "none")) == "jet" else 1.0
		var thrust_dir := Vector2.RIGHT.rotated(chassis.rotation)
		chassis.apply_central_force(thrust_dir * (chassis.mass * 1950.0 * jet_mult))
	if _exhaust_flame != null:
		var show_flame := nitro_active or (gas and _engine_level >= 2 and absf(chassis.linear_velocity.x) > 120.0)
		_exhaust_flame.visible = show_flame
		if show_flame:
			var fscale := randf_range(0.85, 1.45) * (1.8 if nitro_active else 0.75)
			_exhaust_flame.scale = Vector2(fscale, randf_range(0.7, 1.25))
			_exhaust_flame.color = Color("#00e5ff") if (nitro_active and str(_mods.get("rear", "none")) == "jet") else (Color("#40c4ff") if nitro_active else Color("#ff9100"))
	# Modular Glider Wing: deploys in air & cushions descent
	if _glider_wing != null:
		var gliding := (not grounded) and wheel_air_time > 0.16 and chassis.linear_velocity.y > 40.0
		var target_sx := 1.45 if gliding else 0.72
		_glider_wing.scale.x = lerpf(_glider_wing.scale.x, target_sx, 1.0 - exp(-9.0 * delta))
		if gliding:
			var lift := clampf(chassis.linear_velocity.y * 16.0, 0.0, chassis.mass * 720.0)
			chassis.apply_central_force(Vector2(chassis.mass * 120.0, -lift))
	if _shield_bubble != null:
		_shield_bubble.visible = shield_active
	if _scrape_sparks != null:
		_scrape_sparks.emitting = (hull_contact and chassis.linear_velocity.length() > 120.0) or nitro_active
	# Driver head bobble physics
	if _driver_head != null:
		var accel_x := (chassis.linear_velocity.x - _previous_velocity.x) / maxf(0.001, delta)
		var target_rot := clampf(-accel_x * 0.00045 - chassis.angular_velocity * 0.14, -0.55, 0.55)
		_head_vel += ((target_rot - _head_angle) * 65.0 - _head_vel * 7.5) * delta
		_head_angle = clampf(_head_angle + _head_vel * delta, -0.65, 0.65)
		_driver_head.rotation = _head_angle
	_previous_velocity = chassis.linear_velocity
	var pitch := wrapf(chassis.rotation, -PI, PI)
	if absf(pitch) > PI * 0.53 and not _pitch_tipped:
		_pitch_tipped = true
		overturned.emit("front" if pitch > 0 else "back")
	if absf(pitch) < PI * 0.34:
		_pitch_tipped = false
	if absf(roll.angle) > PI * 0.46 and not _roll_tipped:
		_roll_tipped = true
		overturned.emit("side")
	if absf(roll.angle) < PI * 0.30:
		_roll_tipped = false
	var tipped := absf(pitch) > 1.98 or absf(roll.angle) > 1.25
	var resting_wrong := tipped and (hull_contact or _hull_near_road()) and absf(chassis.angular_velocity) < 2.0 and absf(roll.speed) < 2.0
	_upside_time = _upside_time + delta if resting_wrong else maxf(0.0, _upside_time - 3.0 * delta)
	var reverse := brake and chassis.linear_velocity.x < 20.0
	var throttle := gas or (powered and reverse)
	var speed_fraction := clampf(absf(chassis.linear_velocity.x) / _top_speed, 0.0, 1.1)
	var rpm_target := 800.0 + 2050.0 * speed_fraction + (2500.0 if throttle else 0.0) + (550.0 if throttle and not grounded else 0.0)
	engine_rpm = lerpf(engine_rpm, rpm_target if powered else 0.0, 1.0 - exp(-6.0 * delta))
	if wheel_contact[0] and wheel_contact[1]:
		road_angle = (wheel_hits[1] - wheel_hits[0]).angle()
		if minf(wheel_load[0], wheel_load[1]) > 1.0:
			var error := angle_difference(chassis.rotation, road_angle)
			var assist := 1.0 - 0.85 * smoothstep(0.48, 0.86, absf(road_angle))
			var follow := clampf((74.0 + 4.0 * _suspension_level) * error - 2.9 * chassis.angular_velocity, -20.0, 20.0) * assist
			chassis.apply_torque(chassis.inertia * follow)
	if grounded:
		if _seen_ground and wheel_air_time >= 0.24:
			var normal := Vector2.UP.rotated(road_angle)
			landed.emit(wheel_air_time, absf(angle_difference(chassis.rotation, road_angle)), maxf(0.0, -chassis.linear_velocity.dot(normal)))
		_seen_ground = true
		wheel_air_time = 0.0
	else:
		wheel_air_time += delta
	chassis.angular_velocity = clampf(chassis.angular_velocity, -MAX_ANGULAR_VEL, MAX_ANGULAR_VEL)
	if terrain != null:
		var center := chassis.global_position
		var ground_y := terrain.height_at(center.x)
		var fade := clampf(1.0 - (ground_y - center.y - 45.0) / 220.0, 0.0, 1.0)
		_shadow.visible = fade > 0.0 and ground_y >= center.y
		_shadow.global_position = Vector2(center.x, ground_y + 2.0)
		_shadow.rotation = atan2(terrain.height_at(center.x + 24.0) - terrain.height_at(center.x - 24.0), 48.0)
		_shadow.scale = Vector2(46.0 + fade * 23.0, 3.0 + fade * 3.0)
		_shadow.color = Color(0.13, 0.12, 0.15, 0.32 * fade)


func set_dust_color(c: Color) -> void:
	dust_color = c
	for dust in _dust:
		(dust as CPUParticles2D).color = Color(c, 0.54)


func speed_ms() -> float:
	return chassis.linear_velocity.length() / 50.0


func speed_kmh() -> float:
	return speed_ms() * 3.6


func body_angle_deg() -> float:
	# Chassis rotation wrapped to [-180, 180].
	var a := rad_to_deg(chassis.rotation)
	while a > 180.0:
		a -= 360.0
	while a < -180.0:
		a += 360.0
	return a


func is_upside_down() -> bool:
	return _upside_time > 0.82


func _hull_near_road() -> bool:
	if terrain == null or absf(chassis.linear_velocity.y) > 85.0:
		return false
	for vertex in _hull_shape.polygon:
		var point := chassis.to_global(vertex)
		if not terrain.gap_at(point.x) and absf(point.y - terrain.height_at(point.x)) < 4.5:
			return true
	return false


func material_response(surface: String) -> Vector2:
	var value: Vector2 = MATERIALS.get(surface, Vector2(1.0, 4.0))
	if tire_type != "all":
		var family: String = {"sand": "sand", "soft_sand": "sand", "mud": "mud", "loam": "mud",
			"scree": "rock", "shale": "rock", "rock": "rock", "ice": "ice", "frost": "ice"}.get(surface, "")
		value *= Vector2(1.28, 0.80) if tire_type == family else Vector2(0.92, 1.09)
	if _spec.id == "buggy" and surface in ["sand", "soft_sand"]:
		value *= Vector2(1.23, 0.68)
	elif _spec.id == "crawler" and surface in ["rock", "scree", "shale"]:
		value *= Vector2(1.23, 0.85)
	return value * Vector2(hazard_grip * skill_grip, hazard_drag)


func fuel_rate(surface: String, throttle: bool) -> float:
	var mass_factor := pow(chassis.mass / 6.0, 0.62)
	var load_factor := 0.32 + engine_rpm / 2800.0
	if throttle:
		load_factor += material_response(surface).y * 0.115 + maxf(0.0, -sin(road_angle)) * 2.0
	return load_factor * mass_factor / (1.0 + 0.045 * _engine_level) if powered else 0.0


func _project_roll() -> void:
	var step := roundi(rad_to_deg(roll.angle) / 2.0)
	if step == _last_roll_step:
		return
	_last_roll_step = step
	var ang := deg_to_rad(step * 2.0)
	var c := cos(ang)
	var side := roll.half_track * sin(ang)
	_body_art.scale.y = c if absf(c) > 0.025 else 0.025
	_body_art.position.y = side
	var roof := -43.0 * c
	_deck.polygon = PackedVector2Array([Vector2(-36, roof - side), Vector2(24, roof - side),
		Vector2(24, roof + side), Vector2(-36, roof + side)])
	var outline := PackedVector2Array()
	for p in _original_hull:
		outline.append(Vector2(p.x, p.y * c + side))
		outline.append(Vector2(p.x, p.y * c - side))
	var hull := Geometry2D.convex_hull(outline)
	hull.resize(hull.size() - 1)
	_hull_shape.polygon = hull


func recover_at(x: float) -> void:
	var slope := atan2(terrain.height_at(x + 35.0) - terrain.height_at(x - 35.0), 70.0)
	chassis.position = Vector2(x, terrain.height_at(x) - 90.0)
	chassis.rotation = slope
	PhysicsServer2D.body_set_state(chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, chassis.global_transform)
	chassis.reset_physics_interpolation()
	chassis.linear_velocity = Vector2.ZERO
	chassis.angular_velocity = 0.0
	roll.angle = 0.0
	roll.speed = 0.0
	roll.width_factor = 1.0
	roll.offset = 0.0
	roll.drift_speed = 0.0
	off_edge = false
	_pitch_tipped = false
	_roll_tipped = false
	_upside_time = 0.0
	_seen_ground = false
	wheel_air_time = 0.0
	_previous_velocity = Vector2.ZERO
	_previous_body_contact = false
	hull_contact = false
	_last_track = [null, null]
	_project_roll()


func is_stalled() -> bool:
	return speed_ms() < 0.4


func set_night_intensity(alpha: float) -> void:
	if _headlight_beam != null:
		_headlight_beam.color = Color(1.0, 0.96, 0.72, clampf(alpha * 0.34, 0.0, 0.36))
