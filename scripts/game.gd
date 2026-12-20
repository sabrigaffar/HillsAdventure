extends Node2D
## Game Apex: Endless escalating Hill Climb physics, Nitro Boost, Time Rewind (#2),
## Giant Boulder & Tornado Chase Events (#3), Dynamic Reactive Audio (#6),
## Day/Night Cycle with Headlights, Crates, Magnet, Shield, Boost Ramps,
## Personal Best Ghost, Quick Missions, Realistic Pedals, and Slow-Mo Game Over.

const STAGE_DATA := preload("res://scripts/stage_data.gd")
const TERRAIN_SCRIPT := preload("res://scripts/terrain.gd")
const VEHICLE_SCRIPT := preload("res://scripts/vehicle.gd")
const BACKGROUND_SCRIPT := preload("res://scripts/background.gd")
const AUDIO := preload("res://scripts/drive_audio.gd")
const VEHICLES := preload("res://scripts/vehicle_data.gd")
const DIFFICULTY := preload("res://scripts/difficulty.gd")
const RPM_GAUGE := preload("res://scripts/rpm_gauge.gd")
const PEDAL_SCRIPT := preload("res://scripts/metallic_pedal.gd")
const WEATHER_SCRIPT := preload("res://scripts/expedition_weather.gd")
const GHOST_SCRIPT := preload("res://scripts/personal_ghost.gd")

const MILESTONE_M := 100
const MILESTONE_COINS := 25
const PX_PER_METER := 50.0
const START_X := 200.0
const REWIND_MAX_FRAMES := 170

var stage: Dictionary = {}
var terrain: Terrain
var vehicle: Vehicle
var camera: Camera2D
var _bg: GameBackground
var _weather_fx: Control

var fuel_max: float = 100.0
var fuel: float = 100.0
var coins_run: int = 0
var distance_m: int = 0
var max_x: float = START_X
var score: int = 0

var bonus_coins := 0
var _banked_coins := 0
var _last_milestone := 0
var _last_reward_x := -1000.0
var _settled := false
var _audio: AUDIO
var _toast_tween: Tween
var _landing_shake := 0.0
var _state := "playing"
var elapsed := 0.0
var fuel_used := 0.0
var damage := 0.0
var flips := 0
var rescues := 0
var free_tow := true
var paid_rescues := 0
var _reason := ""
var _service_outcome := ""
var _cost := 0
var _route_chosen := false
var _safe_x := START_X
var _wedged_time := 0.0
var _held_velocity := Vector2.ZERO
var _held_spin := 0.0
var _finish := {}
var _challenge_lines := PackedStringArray()
var _warning_level := 0

# Stunts, Nitro, Power-ups, Rewind (#2), Chase Events (#3), Ghost
var _air_rot_accum := 0.0
var _last_pitch := 0.0
var _was_airborne := false
var _low_fuel_beep_t := 0.0
var _stunt_combo := 0
var _stunt_combo_timer := 0.0

var nitro_charge := 45.0
var _nitro_held := false
var _magnet_timer := 0.0
var _shield_active := false

var _rewind_frames: Array = []
var _rewind_charges := 1
var _rewinding := false
var _rewind_steps_left := 0
var _rewind_overlay: ColorRect
var _rewind_btn: Button
var _nitro_btn: Button
var _nitro_bar: ProgressBar

var _next_chase_m := 480
var _boulder: Node2D
var _boulder_x := 0.0
var _boulder_end_m := 0
var _tornado: Node2D
var _tornado_x := 0.0

var _prev_best_m := 0
var _best_flag_passed := false
var _best_flag: Node2D
var _ghost_node: Node2D
var _ghost_trace: Array = []
var _ghost_clock := -1.0

var _low_fuel_vignette: ColorRect
var _fuel_ahead_lbl: Label
var _powerup_lbl: Label

# HUD nodes
var _fuel_caption: Label
var _road_info: Label
var _lean_bar: HBoxContainer
var _lean_buttons := {}
var _choice_panel: PanelContainer
var _choice_title: Label
var _choice_info: Label
var _first_choice: Button
var _second_choice: Button
var _hud_top: HBoxContainer
var _hud_fuel: ProgressBar
var _hud_coins: Label
var _hud_dist: Label
var _hud_speed: Label
var _pause_button: Button
var _toast: Label
var _over_panel: PanelContainer
var _over_title: Label
var _over_stats: Label
var _pause_panel: PanelContainer
var _pause_goals: Label
var _gas_pedal: Button
var _brake_pedal: Button
var _rpm_gauge: Control
var _touches := {}


func _driving_stage() -> Dictionary:
	return STAGE_DATA.get_stage(SaveManager.selected_stage)

func _driving_car() -> String:
	return SaveManager.selected_vehicle

func _tune(key: String) -> int:
	return SaveManager.get_level(key, _driving_car())

func _configure_vehicle() -> void:
	vehicle.configure_drive({}, "clear", 0, {"brakes": _tune("brakes"), "drive": _tune("drive"), "gears": _tune("gears"), "armor": _tune("armor")})
	vehicle.apply_cosmetic(str(Career.data().selected_cosmetic))

func _progression_fuel_factor() -> float:
	return 1.0

func _progression_damage_factor() -> float:
	return 1.0

func _difficulty_mode() -> String:
	return "standard"


func _ready() -> void:
	Engine.time_scale = 1.0
	stage = _driving_stage()
	PhysicsServer2D.area_set_param(
		get_viewport().get_world_2d().space,
		PhysicsServer2D.AREA_PARAM_GRAVITY, float(stage["gravity"])
	)
	fuel_max = VEHICLES.tuned_stat(VEHICLES.get_vehicle(_driving_car()), "tank", _tune("tank"))
	fuel = fuel_max

	terrain = TERRAIN_SCRIPT.new()
	terrain.setup(stage, int(stage["seed"]) if stage.has("seed") else randi())
	add_child(terrain)
	terrain.pickup_collected.connect(_on_pickup_collected)
	terrain.ensure_chunks(START_X)

	var spawn := Vector2(START_X, terrain.height_at(START_X) - 94.0)
	vehicle = VEHICLE_SCRIPT.new()
	add_child(vehicle)
	vehicle.setup(
		_driving_car(),
		_tune("engine"),
		_tune("tires"),
		_tune("suspension"),
		float(stage["friction"]),
		spawn, terrain
	)
	vehicle.set_dust_color(stage["dust"])
	_configure_vehicle()
	vehicle.landed.connect(_on_landed)
	vehicle.overturned.connect(func(_axis: String) -> void:
		if _state == "playing":
			flips += 1
	)
	vehicle.body_impact.connect(func(severity: float) -> void:
		if _state == "playing":
			_take_damage(severity)
	)

	_audio = AUDIO.new()
	add_child(_audio)

	camera = Camera2D.new()
	camera.position = vehicle.chassis.position + Vector2(140, -60)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	add_child(camera)
	camera.make_current()

	_bg = BACKGROUND_SCRIPT.new()
	add_child(_bg)
	_bg.setup(stage, camera)

	# Dynamic Weather Layer (activates smoothly at longer distances)
	var w_layer := CanvasLayer.new()
	w_layer.layer = 2
	add_child(w_layer)
	_weather_fx = WEATHER_SCRIPT.new()
	_weather_fx.weather = "clear"
	w_layer.add_child(_weather_fx)

	# Personal Best Flag & Ghost on endless stages
	_prev_best_m = SaveManager.get_best(str(stage["id"]))
	if not stage.has("contract") and _prev_best_m >= 20:
		_spawn_best_flag(_prev_best_m)
		var gdata := SaveManager.get_stage_ghost(str(stage["id"]))
		var gtrace = gdata.get("trace", [])
		if gtrace is Array and gtrace.size() >= 3:
			_ghost_node = GHOST_SCRIPT.new()
			_ghost_node.z_index = vehicle.z_index - 1
			add_child(_ghost_node)
			_ghost_node.setup(gtrace, str(gdata.get("vehicle", _driving_car())))

	_build_hud()
	_show_toast(I18n.t("tap_hint"))


func _vibrate(ms: int) -> void:
	if not bool(Career.data().get("vibrate_on", true)):
		return
	if OS.has_feature("mobile") or OS.get_name() == "Android":
		Input.vibrate_handheld(ms)


func _physics_process(delta: float) -> void:
	if _state == "rewinding":
		_step_rewind()
		return
	if _state != "playing":
		return
	elapsed += delta
	terrain.ensure_chunks(camera.global_position.x)
	var car_x := vehicle.chassis.global_position.x
	if car_x > max_x:
		max_x = car_x
	distance_m = int((max_x - START_X) / PX_PER_METER)

	# Record Time Rewind buffer (#2)
	_record_rewind_frame()

	# Record & follow Personal Best Ghost
	if not stage.has("contract"):
		if elapsed - _ghost_clock >= 0.25 and _ghost_trace.size() < 900:
			_ghost_clock = elapsed
			_ghost_trace.append([elapsed, car_x, vehicle.chassis.position.y, vehicle.chassis.rotation, vehicle.roll.angle, 28.0])
		if _ghost_node != null:
			_ghost_node.follow(elapsed)

	# Quick Mission: Distance check
	_check_mission_rewards(SaveManager.advance_mission("dist", distance_m, true))

	# 100m / 500m Milestone Rewards
	var milestone := floori(float(distance_m) / MILESTONE_M)
	if not stage.has("contract") and milestone > _last_milestone:
		var earned := (milestone - _last_milestone) * MILESTONE_COINS
		if milestone % 5 == 0:
			earned += 125
		_last_milestone = milestone
		bonus_coins += earned
		_spawn_floating_text(I18n.t("distance_reward") % [milestone * MILESTONE_M, earned], Color("#ffd54f"))

	# Best Flag Celebration
	if not _best_flag_passed and _prev_best_m >= 20 and distance_m > _prev_best_m and not stage.has("contract"):
		_best_flag_passed = true
		bonus_coins += 200
		_audio.stunt()
		_vibrate(60)
		_spawn_floating_text(I18n.t("new_record_bonus") % 200, Color("#ffd54f"))

	score = distance_m + (coins_run + bonus_coins) * 10

	# Day/Night Cycle & Headlights (cycles smoothly every ~450m)
	var night_wave := 0.5 - 0.5 * cos(float(distance_m) / 450.0 * PI)
	var night_alpha := smoothstep(0.35, 0.85, night_wave)
	if _bg != null:
		_bg.set_night_factor(night_alpha)
	vehicle.set_night_intensity(1.0 if str(stage["id"]) in ["moon", "highway", "volcano"] else night_alpha)

	# Dynamic Weather past 350m
	if _weather_fx != null and not stage.has("contract"):
		var target_w := "clear"
		if distance_m >= 350 and (distance_m / 300) % 2 == 1:
			var sid := str(stage["id"])
			if sid in ["desert", "dunes", "mars", "volcano"]:
				target_w = "dust"
			elif sid in ["snow", "glacier"]:
				target_w = "snow"
			elif sid != "moon":
				target_w = "rain"
		_weather_fx.weather = target_w

	# Power-ups: Magnet pulls nearby coins
	if _magnet_timer > 0.0:
		_magnet_timer = maxf(0.0, _magnet_timer - delta)
		for node in get_tree().get_nodes_in_group("coins"):
			if node is Pickup:
				var c_node := node as Pickup
				if c_node.global_position.distance_to(vehicle.chassis.global_position) < 340.0:
					c_node.pull_toward(vehicle.chassis.global_position, delta)
	vehicle.shield_active = _shield_active

	# Dynamic Chase / Boss Events (#3): Boulder & Tornado every ~500m
	if not stage.has("contract"):
		_tick_chase_events(delta, car_x)

	# Stunt Combo decay
	if _stunt_combo_timer > 0.0:
		_stunt_combo_timer -= delta
		if _stunt_combo_timer <= 0.0:
			_stunt_combo = 0

	# Stunt & Flip Tracking
	var grounded_now: bool = vehicle.wheel_contact[0] or vehicle.wheel_contact[1]
	if not grounded_now:
		if not _was_airborne:
			_was_airborne = true
			_air_rot_accum = 0.0
			_last_pitch = vehicle.chassis.rotation
		else:
			_air_rot_accum += angle_difference(_last_pitch, vehicle.chassis.rotation)
			_last_pitch = vehicle.chassis.rotation
			if absf(_air_rot_accum) >= TAU * 0.85:
				var is_back := _air_rot_accum < 0.0
				_air_rot_accum = 0.0
				if not stage.has("contract"):
					_stunt_combo = mini(_stunt_combo + 1, 5)
					_stunt_combo_timer = 4.5
					var flip_bonus := 150 * _stunt_combo
					bonus_coins += flip_bonus
					nitro_charge = minf(100.0, nitro_charge + 38.0)
					if _stunt_combo % 2 == 0 and _rewind_charges < 3:
						_rewind_charges += 1
					_audio.stunt()
					_vibrate(45)
					var label_txt := "%s  +%d" % [I18n.t("backflip" if is_back else "frontflip"), flip_bonus]
					if _stunt_combo > 1:
						label_txt += "  (%s)" % (I18n.t("combo_x") % _stunt_combo)
					_spawn_floating_text(label_txt, Color("#ffeb3b"))
					_check_mission_rewards(SaveManager.advance_mission("flips", 1))
	else:
		_was_airborne = false

	# Nitro active handling
	var want_nitro := _nitro_held and nitro_charge > 2.0
	vehicle.nitro_active = want_nitro
	if want_nitro:
		nitro_charge = maxf(0.0, nitro_charge - 32.0 * delta)
		_landing_shake = maxf(_landing_shake, 1.4)
		if nitro_charge <= 0.5:
			_nitro_held = false

	if _rpm_gauge != null:
		_rpm_gauge.update_values(vehicle.engine_rpm, vehicle.speed_kmh())

	# Reactive Audio (#6)
	var throttle := vehicle.gas_pressed or Input.is_action_pressed("gas") or ((vehicle.brake_pressed or Input.is_action_pressed("brake")) and vehicle.chassis.linear_velocity.x < 20.0)
	_audio.update_engine(vehicle.engine_rpm / 5200.0, throttle, vehicle.road_angle, delta, not grounded_now, want_nitro)

	# Fuel consumption & Low Fuel pulse
	var consumed := minf(fuel, vehicle.fuel_rate(terrain.surface_at(car_x), throttle) * delta)
	fuel -= consumed
	fuel_used += consumed
	if fuel / fuel_max <= 0.20:
		_low_fuel_beep_t += delta
		if _low_fuel_beep_t >= 1.0:
			_low_fuel_beep_t = 0.0
			_audio.warn_fuel()
		if _low_fuel_vignette != null:
			var pulse := 0.22 + 0.16 * sin(elapsed * 8.0)
			_low_fuel_vignette.color = Color(0.92, 0.10, 0.10, pulse)
	elif _low_fuel_vignette != null:
		_low_fuel_vignette.color = Color(0.92, 0.10, 0.10, 0.0)

	# End Conditions (No Windows 95 Rescue Popup -> Direct Cinematic Slow-Mo Crash!)
	if fuel <= 0.0:
		_trigger_slowmo_end("out_of_fuel")
		return
	if vehicle.is_upside_down():
		if _shield_active:
			_consume_shield_save()
		else:
			_trigger_slowmo_end("flipped")
			return
	if vehicle.chassis.position.y > terrain.height_at(car_x) + 150.0:
		_trigger_slowmo_end("flipped")
		return

	# Dynamic Camera Follow & Zoom
	var look := clampf(vehicle.chassis.linear_velocity.x * 0.25, -120.0, 260.0)
	var lead_x := vehicle.chassis.global_position.x + 100.0 + look
	var road_y := terrain.height_at(lead_x)
	camera.position = Vector2(lead_x, lerpf(vehicle.chassis.global_position.y - 60.0, road_y - 94.0, 0.38))
	_landing_shake = move_toward(_landing_shake, 0.0, delta * 18.0)
	camera.offset.y = sin(_landing_shake * 4.0) * _landing_shake

	var speed_fac := clampf((vehicle.speed_kmh() - 28.0) / 88.0, 0.0, 1.0)
	var air_h := maxf(0.0, terrain.height_at(car_x) - vehicle.chassis.global_position.y - 90.0)
	var air_fac := clampf(air_h / 250.0, 0.0, 1.0)
	var target_zoom := lerpf(1.0, 0.76, maxf(speed_fac * 0.78, air_fac))
	var z_now := lerpf(camera.zoom.x, target_zoom, 1.0 - exp(-3.2 * delta))
	camera.zoom = Vector2(z_now, z_now)


# ------------------------------------------------------------------ Time Rewind (#2)

func _record_rewind_frame() -> void:
	_rewind_frames.append({
		"pos": vehicle.chassis.position,
		"rot": vehicle.chassis.rotation,
		"lin": vehicle.chassis.linear_velocity,
		"ang": vehicle.chassis.angular_velocity,
		"fuel": fuel,
		"roll_a": vehicle.roll.angle,
		"roll_s": vehicle.roll.speed,
	})
	if _rewind_frames.size() > REWIND_MAX_FRAMES:
		_rewind_frames.pop_front()


func trigger_rewind() -> void:
	if _rewind_charges <= 0 or _rewind_frames.size() < 20 or _state not in ["playing", "slowmo"]:
		return
	Engine.time_scale = 1.0
	_rewind_charges -= 1
	_state = "rewinding"
	_rewind_steps_left = mini(_rewind_frames.size() - 1, 130)
	_release_pedals()
	vehicle.controls_enabled = false
	vehicle.chassis.freeze = true
	vehicle.set_physics_process(false)
	_audio.rewind_whoosh()
	_vibrate(50)
	if _rewind_overlay != null:
		_rewind_overlay.show()
	_spawn_floating_text(I18n.t("rewinding"), Color("#40c4ff"))


func _step_rewind() -> void:
	# Step backward 3 recorded frames per physics tick for fast cinematic rewind
	for k in 3:
		if _rewind_steps_left <= 0 or _rewind_frames.size() <= 1:
			break
		_rewind_frames.pop_back()
		_rewind_steps_left -= 1
	var snap: Dictionary = _rewind_frames[-1]
	vehicle.chassis.position = snap["pos"]
	vehicle.chassis.rotation = snap["rot"]
	PhysicsServer2D.body_set_state(vehicle.chassis.get_rid(), PhysicsServer2D.BODY_STATE_TRANSFORM, vehicle.chassis.global_transform)
	vehicle.chassis.reset_physics_interpolation()
	vehicle.roll.angle = snap["roll_a"]
	vehicle.roll.speed = snap["roll_s"]
	fuel = maxf(fuel, float(snap["fuel"]))
	camera.position = vehicle.chassis.global_position + Vector2(100, -60)

	if _rewind_steps_left <= 0 or _rewind_frames.size() <= 1:
		if _rewind_overlay != null:
			_rewind_overlay.hide()
		_state = "playing"
		vehicle.chassis.freeze = false
		vehicle.chassis.linear_velocity = Vector2(maxf(80.0, (snap["lin"] as Vector2).x * 0.5), -60.0)
		vehicle.chassis.angular_velocity = 0.0
		vehicle.chassis.rotation = 0.0
		vehicle.roll.angle = 0.0
		vehicle.controls_enabled = true
		vehicle.set_physics_process(true)


# ------------------------------------------------------------------ Dynamic Chase Events (#3)

func _tick_chase_events(delta: float, car_x: float) -> void:
	if _boulder == null and _tornado == null and distance_m >= _next_chase_m:
		var use_boulder := ((_next_chase_m / 480) % 2 == 1)
		_next_chase_m += 520
		if use_boulder:
			_spawn_boulder(car_x)
		else:
			_spawn_tornado(car_x)

	if _boulder != null:
		var chase_spd := clampf(vehicle.chassis.linear_velocity.x * 0.92 + 125.0, 240.0, 760.0)
		_boulder_x += chase_spd * delta
		var by := terrain.height_at(_boulder_x) - 56.0
		_boulder.position = Vector2(_boulder_x, by)
		_boulder.rotation += chase_spd / 58.0 * delta
		_landing_shake = maxf(_landing_shake, 1.1)
		if _boulder_x >= car_x - 76.0:
			# Boulder hits car!
			_vibrate(90)
			if _shield_active:
				_consume_shield_save()
			else:
				vehicle.chassis.apply_central_impulse(Vector2(360.0, -320.0))
			_boulder.queue_free()
			_boulder = null
		elif distance_m >= _boulder_end_m or car_x - _boulder_x > 760.0:
			bonus_coins += 250
			_audio.stunt()
			_spawn_floating_text(I18n.t("boulder_escaped") % 250, Color("#ffd54f"))
			_boulder.queue_free()
			_boulder = null

	if _tornado != null:
		_tornado.scale.x = 0.85 + 0.25 * sin(elapsed * 16.0)
		if absf(car_x - _tornado_x) < 110.0:
			# Lift car into the sky for crazy flip opportunities!
			vehicle.chassis.apply_central_force(Vector2(vehicle.chassis.mass * 380.0, -vehicle.chassis.mass * 2400.0))
			vehicle.chassis.apply_torque(-vehicle.chassis.inertia * 5.0)
		if car_x > _tornado_x + 380.0:
			_tornado.queue_free()
			_tornado = null


func _spawn_boulder(car_x: float) -> void:
	_boulder_x = car_x - 360.0
	_boulder_end_m = distance_m + 180
	_boulder = Node2D.new()
	_boulder.z_index = 3
	var pts := PackedVector2Array()
	for i in 12:
		var a := TAU * float(i) / 12.0
		var r := 58.0 + (8.0 if i % 2 == 0 else -5.0)
		pts.append(Vector2(cos(a), sin(a)) * r)
	var rock := Polygon2D.new()
	rock.polygon = pts
	rock.color = Color("#5d4037")
	_boulder.add_child(rock)
	var hi := Polygon2D.new()
	hi.polygon = PackedVector2Array([Vector2(-24, -36), Vector2(18, -42), Vector2(28, -8), Vector2(-12, -10)])
	hi.color = Color("#8d6e63")
	_boulder.add_child(hi)
	add_child(_boulder)
	_spawn_floating_text(I18n.t("boulder_warn"), Color("#ff5252"))
	_vibrate(70)


func _spawn_tornado(car_x: float) -> void:
	_tornado_x = car_x + 760.0
	var ty := terrain.height_at(_tornado_x)
	_tornado = Node2D.new()
	_tornado.position = Vector2(_tornado_x, ty)
	_tornado.z_index = 2
	var funnel := Polygon2D.new()
	funnel.polygon = PackedVector2Array([Vector2(-16, 0), Vector2(16, 0), Vector2(88, -260), Vector2(-88, -260)])
	funnel.color = Color(0.75, 0.88, 0.96, 0.45)
	_tornado.add_child(funnel)
	var core := Polygon2D.new()
	core.polygon = PackedVector2Array([Vector2(-6, 0), Vector2(6, 0), Vector2(40, -260), Vector2(-40, -260)])
	core.color = Color(0.95, 0.98, 1.0, 0.55)
	_tornado.add_child(core)
	add_child(_tornado)
	_spawn_floating_text(I18n.t("tornado_warn"), Color("#80d8ff"))


func _consume_shield_save() -> void:
	_shield_active = false
	vehicle.shield_active = false
	vehicle.recover_at(vehicle.chassis.position.x)
	vehicle.chassis.linear_velocity = Vector2(240.0, -220.0)
	_audio.shield_bounce()
	_vibrate(70)
	_spawn_floating_text(I18n.t("shield_saved"), Color("#00e5ff"))


func _trigger_slowmo_end(reason: String) -> void:
	if _state != "playing":
		return
	_state = "slowmo"
	_release_pedals()
	vehicle.controls_enabled = false
	_audio.stop_engine()
	_vibrate(90)
	Engine.time_scale = 0.35
	var timer := get_tree().create_timer(0.60, true, false, true)
	timer.timeout.connect(func() -> void:
		Engine.time_scale = 1.0
		if _state == "slowmo":
			_game_over(reason)
	)


func _check_mission_rewards(completed: Array) -> void:
	for item in completed:
		var m: Dictionary = item
		var rew := int(m["reward"])
		bonus_coins += rew
		_audio.stunt()
		_spawn_floating_text(I18n.t("mission_done") % rew, Color("#69f0ae"))


# ------------------------------------------------------------------ Input & Pickups

func _input(event: InputEvent) -> void:
	if _gas_pedal == null or _state != "playing" or get_tree().paused:
		return
	if event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION:
		if _gas_pedal.get_global_rect().has_point(event.position) or _brake_pedal.get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
		elif _lean_bar.visible and _lean_bar.get_global_rect().has_point(event.position):
			get_viewport().set_input_as_handled()
		return
	if not (event is InputEventScreenTouch or event is InputEventScreenDrag):
		return
	var point: Vector2 = event.position
	var pedal := ""
	if _gas_pedal.get_global_rect().has_point(point):
		pedal = "gas"
	elif _brake_pedal.get_global_rect().has_point(point):
		pedal = "brake"
	elif _nitro_btn != null and _nitro_btn.visible and _nitro_btn.get_global_rect().has_point(point):
		pedal = "nitro"
	elif _lean_bar.visible:
		for key in _lean_buttons:
			if _lean_buttons[key].get_global_rect().has_point(point):
				pedal = key
	var finger: int = event.index
	if not _touches.has(finger) and (pedal.is_empty() or event is InputEventScreenDrag):
		return
	if event is InputEventScreenTouch and not event.pressed:
		_touches.erase(finger)
	else:
		_touches[finger] = pedal
	var pressed := _touches.values()
	vehicle.gas_pressed = pressed.has("gas")
	vehicle.brake_pressed = pressed.has("brake")
	_nitro_held = pressed.has("nitro")
	vehicle.lean_input = float(pressed.has("right")) - float(pressed.has("left"))
	_gas_pedal.set_pressed_visual(vehicle.gas_pressed)
	_brake_pedal.set_pressed_visual(vehicle.brake_pressed)
	get_viewport().set_input_as_handled()


func _release_pedals() -> void:
	_touches.clear()
	vehicle.gas_pressed = false
	vehicle.brake_pressed = false
	_nitro_held = false
	vehicle.nitro_active = false
	vehicle.lean_input = 0.0
	if _gas_pedal != null:
		_gas_pedal.set_pressed_visual(false)
	if _brake_pedal != null:
		_brake_pedal.set_pressed_visual(false)


func _process(_delta: float) -> void:
	if _state == "playing":
		_update_hud()


func _on_landed(airtime: float, error: float, impact: float) -> void:
	if _state != "playing":
		return
	_audio.landing(impact)
	_landing_shake = clampf(impact / 115.0, 0.0, 4.5)
	if impact > 360.0:
		_vibrate(35)
	var roughness := maxf(0.0, impact - 320.0) * 0.038 + maxf(0.0, error - 0.38) * 8.0
	_take_damage(roughness / (1.0 + 0.12 * vehicle._suspension_level))
	var x := vehicle.chassis.global_position.x
	if not stage.has("contract") and airtime >= 0.65 and x > _last_reward_x + 140.0:
		_last_reward_x = x
		var air_bonus := roundi(airtime * 45.0)
		bonus_coins += air_bonus
		nitro_charge = minf(100.0, nitro_charge + 24.0)
		_audio.stunt()
		_spawn_floating_text("%s  +%d" % [I18n.t("air_time"), air_bonus], Color("#80d8ff"))
	elif not stage.has("contract") and airtime >= 0.32 and error <= deg_to_rad(18.0) and impact < 560.0 and x > _last_reward_x + 160.0:
		_last_reward_x = x
		var earned := 25 + mini(50, floori(airtime * 25.0))
		bonus_coins += earned
		nitro_charge = minf(100.0, nitro_charge + 16.0)
		_spawn_floating_text(I18n.t("clean_landing") % earned, Color("#ffd54f"))


func _take_damage(amount: float) -> void:
	damage = clampf(damage + amount / vehicle.protection, 0.0, 100.0)


func _on_pickup_collected(kind: String) -> void:
	if _state != "playing":
		return
	match kind:
		"coin":
			var val := 5 if distance_m < 250 else (25 if distance_m < 600 else (100 if distance_m < 1200 else 500))
			coins_run += val
			_audio.coin()
			_check_mission_rewards(SaveManager.advance_mission("coins", val))
		"crate":
			var reward := 120
			bonus_coins += reward
			nitro_charge = minf(100.0, nitro_charge + 45.0)
			fuel = minf(fuel_max, fuel + fuel_max * 0.25)
			_audio.crate_smash()
			_vibrate(55)
			_landing_shake = maxf(_landing_shake, 2.5)
			_spawn_floating_text(I18n.t("crate_smash") % reward, Color("#ffab40"))
		"magnet":
			_magnet_timer = 11.0
			_audio.stunt()
			_vibrate(40)
			_spawn_floating_text(I18n.t("magnet_on"), Color("#ff5252"))
		"shield":
			_shield_active = true
			vehicle.shield_active = true
			_audio.shield_bounce()
			_vibrate(40)
			_spawn_floating_text(I18n.t("shield_on"), Color("#00e5ff"))
		"ramp":
			vehicle.chassis.apply_central_impulse(Vector2(420.0, -480.0))
			nitro_charge = minf(100.0, nitro_charge + 25.0)
			_audio.stunt()
			_vibrate(50)
			_spawn_floating_text(I18n.t("boost_ramp"), Color("#ffe57f"))
		_:
			fuel = minf(fuel_max, fuel + fuel_max * 0.65)
			vehicle.powered = true
			_audio.fuel_refill()
			_vibrate(35)
			_spawn_floating_text(I18n.t("fuel_refill"), Color("#4caf50"))


# ------------------------------------------------------------------ HUD & Panels

func _style_button(btn: Button, font_size: int = 24) -> void:
	_style_colored_btn(btn, Color("#3a4d5c"), Color("#1e2933"), font_size)


func _style_colored_btn(btn: Button, bg: Color, border: Color, font_size: int = 26) -> void:
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	btn.add_theme_constant_override("outline_size", 4)
	var n := StyleBoxFlat.new()
	n.bg_color = bg
	n.border_color = border
	n.border_width_top = 2
	n.border_width_bottom = 6
	n.border_width_left = 2
	n.border_width_right = 2
	n.set_corner_radius_all(18)
	n.content_margin_left = 18
	n.content_margin_right = 18
	n.content_margin_top = 8
	n.content_margin_bottom = 8
	btn.add_theme_stylebox_override("normal", n)
	var h := n.duplicate() as StyleBoxFlat
	h.bg_color = bg.lightened(0.12)
	btn.add_theme_stylebox_override("hover", h)
	var p := n.duplicate() as StyleBoxFlat
	p.bg_color = bg.darkened(0.10)
	p.border_width_bottom = 2
	btn.add_theme_stylebox_override("pressed", p)


func _build_hud() -> void:
	var hud := CanvasLayer.new()
	hud.name = "HUD"
	hud.layer = 5
	add_child(hud)
	var hud_root := Control.new()
	hud_root.name = "HudRoot"
	hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud_root.layout_direction = Control.LAYOUT_DIRECTION_LTR
	hud.add_child(hud_root)

	# Low-fuel pulsing vignette
	_low_fuel_vignette = ColorRect.new()
	_low_fuel_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_low_fuel_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_low_fuel_vignette.color = Color(0.92, 0.10, 0.10, 0.0)
	hud.add_child(_low_fuel_vignette)

	# Time Rewind cyan ripple overlay
	_rewind_overlay = ColorRect.new()
	_rewind_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rewind_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rewind_overlay.color = Color(0.15, 0.65, 1.0, 0.24)
	_rewind_overlay.hide()
	hud.add_child(_rewind_overlay)

	# Top Bar
	var top := HBoxContainer.new()
	_hud_top = top
	top.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top.offset_left = 14
	top.offset_right = -14
	top.offset_top = 12
	top.offset_bottom = 66
	top.add_theme_constant_override("separation", 10)
	hud.add_child(top)

	var fuel_box := VBoxContainer.new()
	_fuel_caption = Label.new()
	_fuel_caption.text = I18n.t("fuel")
	_fuel_caption.add_theme_font_size_override("font_size", 19)
	_fuel_caption.add_theme_color_override("font_color", Color.WHITE)
	_fuel_caption.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_fuel_caption.add_theme_constant_override("outline_size", 4)
	fuel_box.add_child(_fuel_caption)

	_hud_fuel = ProgressBar.new()
	_hud_fuel.min_value = 0
	_hud_fuel.max_value = 100
	_hud_fuel.value = 100
	_hud_fuel.custom_minimum_size = Vector2(215, 24)
	_hud_fuel.show_percentage = false
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = Color(0, 0, 0, 0.58)
	bg_style.set_corner_radius_all(8)
	_hud_fuel.add_theme_stylebox_override("background", bg_style)
	var fill_style := StyleBoxFlat.new()
	fill_style.bg_color = Color(0.95, 0.55, 0.10)
	fill_style.set_corner_radius_all(8)
	_hud_fuel.add_theme_stylebox_override("fill", fill_style)
	fuel_box.add_child(_hud_fuel)
	top.add_child(fuel_box)

	# Nitro charge mini bar next to fuel
	var nitro_box := VBoxContainer.new()
	var n_lbl := Label.new()
	n_lbl.text = I18n.t("nitro")
	n_lbl.add_theme_font_size_override("font_size", 18)
	n_lbl.add_theme_color_override("font_color", Color("#40c4ff"))
	n_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	n_lbl.add_theme_constant_override("outline_size", 4)
	nitro_box.add_child(n_lbl)
	_nitro_bar = ProgressBar.new()
	_nitro_bar.min_value = 0
	_nitro_bar.max_value = 100
	_nitro_bar.value = nitro_charge
	_nitro_bar.custom_minimum_size = Vector2(130, 22)
	_nitro_bar.show_percentage = false
	_nitro_bar.add_theme_stylebox_override("background", bg_style.duplicate())
	var n_fill := StyleBoxFlat.new()
	n_fill.bg_color = Color("#00e5ff")
	n_fill.set_corner_radius_all(8)
	_nitro_bar.add_theme_stylebox_override("fill", n_fill)
	nitro_box.add_child(_nitro_bar)
	top.add_child(nitro_box)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)

	_hud_coins = _make_hud_label(top, "★ 0")
	_hud_dist = _make_hud_label(top, "0 m")
	_hud_speed = _make_hud_label(top, "0 km/h")

	# Rewind Button in Top Bar
	_rewind_btn = Button.new()
	_rewind_btn.text = "⏪ ×1"
	_rewind_btn.custom_minimum_size = Vector2(96, 52)
	_style_colored_btn(_rewind_btn, Color("#0288d1"), Color("#01579b"), 20)
	_rewind_btn.pressed.connect(trigger_rewind)
	top.add_child(_rewind_btn)

	_pause_button = Button.new()
	_pause_button.text = "II"
	_pause_button.process_mode = Node.PROCESS_MODE_ALWAYS
	_pause_button.shortcut = Shortcut.new()
	_pause_button.shortcut.events = InputMap.action_get_events("pause_game")
	_pause_button.custom_minimum_size = Vector2(60, 52)
	_style_colored_btn(_pause_button, Color("#3a4d5c"), Color("#1e2933"), 22)
	_pause_button.pressed.connect(_toggle_pause)
	top.add_child(_pause_button)

	# Realistic Metallic Pedals
	_gas_pedal = PEDAL_SCRIPT.new()
	_gas_pedal.is_gas = true
	_gas_pedal.text = I18n.t("gas")
	_gas_pedal.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_gas_pedal.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_gas_pedal.offset_left = -172
	_gas_pedal.offset_right = -24
	_gas_pedal.offset_top = -180
	_gas_pedal.offset_bottom = -22
	_gas_pedal.button_down.connect(func() -> void: vehicle.gas_pressed = true; _gas_pedal.set_pressed_visual(true))
	_gas_pedal.button_up.connect(func() -> void: vehicle.gas_pressed = false; _gas_pedal.set_pressed_visual(false))
	hud.add_child(_gas_pedal)

	_brake_pedal = PEDAL_SCRIPT.new()
	_brake_pedal.is_gas = false
	_brake_pedal.text = I18n.t("brake")
	_brake_pedal.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_brake_pedal.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_brake_pedal.offset_left = 24
	_brake_pedal.offset_right = 172
	_brake_pedal.offset_top = -180
	_brake_pedal.offset_bottom = -22
	_brake_pedal.button_down.connect(func() -> void: vehicle.brake_pressed = true; _brake_pedal.set_pressed_visual(true))
	_brake_pedal.button_up.connect(func() -> void: vehicle.brake_pressed = false; _brake_pedal.set_pressed_visual(false))
	hud.add_child(_brake_pedal)

	# Nitro Boost Button above Gas Pedal
	_nitro_btn = Button.new()
	_nitro_btn.text = "🔥 " + I18n.t("nitro")
	_nitro_btn.layout_direction = Control.LAYOUT_DIRECTION_LTR
	_nitro_btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_nitro_btn.offset_left = -168
	_nitro_btn.offset_right = -28
	_nitro_btn.offset_top = -244
	_nitro_btn.offset_bottom = -190
	_style_colored_btn(_nitro_btn, Color("#00b0ff"), Color("#01579b"), 21)
	_nitro_btn.button_down.connect(func() -> void: _nitro_held = true)
	_nitro_btn.button_up.connect(func() -> void: _nitro_held = false)
	hud.add_child(_nitro_btn)

	# Optional Lean Bar (hidden unless enabled in settings)
	_lean_bar = HBoxContainer.new()
	_lean_bar.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_lean_bar.offset_left = -110
	_lean_bar.offset_right = 110
	_lean_bar.offset_top = -205
	_lean_bar.offset_bottom = -152
	_lean_bar.alignment = BoxContainer.ALIGNMENT_CENTER
	hud.add_child(_lean_bar)
	for key: String in ["left", "right"]:
		var btn := Button.new()
		btn.text = I18n.t("lean_" + key)
		btn.custom_minimum_size = Vector2(106, 46)
		_style_button(btn, 18)
		var direction := -1.0 if key == "left" else 1.0
		btn.button_down.connect(func() -> void: vehicle.lean_input = direction)
		btn.button_up.connect(func() -> void: vehicle.lean_input = 0.0)
		_lean_buttons[key] = btn
		_lean_bar.add_child(btn)
	_lean_bar.visible = bool(Career.data().get("show_lean", false))

	# RPM Gauge at bottom center
	_rpm_gauge = RPM_GAUGE.new()
	_rpm_gauge.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_rpm_gauge.offset_left = -69
	_rpm_gauge.offset_right = 69
	_rpm_gauge.offset_top = -148
	_rpm_gauge.offset_bottom = -10
	hud.add_child(_rpm_gauge)

	# Next Fuel Indicator (right side mid-screen)
	_fuel_ahead_lbl = Label.new()
	_fuel_ahead_lbl.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	_fuel_ahead_lbl.offset_left = -150
	_fuel_ahead_lbl.offset_right = -18
	_fuel_ahead_lbl.offset_top = -24
	_fuel_ahead_lbl.offset_bottom = 24
	_fuel_ahead_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_fuel_ahead_lbl.add_theme_font_size_override("font_size", 24)
	_fuel_ahead_lbl.add_theme_color_override("font_color", Color("#ff5252"))
	_fuel_ahead_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_fuel_ahead_lbl.add_theme_constant_override("outline_size", 5)
	_fuel_ahead_lbl.hide()
	hud.add_child(_fuel_ahead_lbl)

	# Active Power-up Status (top-left under fuel)
	_powerup_lbl = Label.new()
	_powerup_lbl.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_powerup_lbl.position = Vector2(18, 76)
	_powerup_lbl.add_theme_font_size_override("font_size", 20)
	_powerup_lbl.add_theme_color_override("font_color", Color("#00e5ff"))
	_powerup_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_powerup_lbl.add_theme_constant_override("outline_size", 4)
	hud.add_child(_powerup_lbl)

	_road_info = Label.new()
	_road_info.hide()
	hud.add_child(_road_info)

	_toast = Label.new()
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.offset_top = 82
	_toast.offset_left = -320
	_toast.offset_right = 320
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_toast.add_theme_font_size_override("font_size", 23)
	_toast.add_theme_color_override("font_color", Color.WHITE)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_toast.add_theme_constant_override("outline_size", 5)
	hud.add_child(_toast)

	_build_over_panel(hud)
	_build_pause_panel(hud)


func _make_hud_label(parent: Control, text: String) -> Label:
	var plate := PanelContainer.new()
	plate.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.11, 0.16, 0.82)
	style.border_color = Color(1, 1, 1, 0.18)
	style.set_border_width_all(2)
	style.set_corner_radius_all(14)
	style.content_margin_left = 12
	style.content_margin_right = 12
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	plate.add_theme_stylebox_override("panel", style)
	parent.add_child(plate)
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color.WHITE)
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	plate.add_child(label)
	return label


func _update_hud() -> void:
	_hud_fuel.value = fuel / fuel_max * 100.0
	var percent := ceili(_hud_fuel.value)
	var warning := 2 if percent <= 10 else (1 if percent <= 25 else 0)
	var caption := I18n.t(["fuel", "fuel_low", "fuel_critical"][warning])
	_fuel_caption.text = "%s  %d%%" % [caption, percent]
	var tint: Color = [Color("#f7b554"), Color("#ffd75e"), Color("#ff5252")][warning]
	(_hud_fuel.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = tint
	_fuel_caption.modulate = tint if warning > 0 else Color.WHITE
	_warning_level = warning

	_nitro_bar.value = nitro_charge
	_nitro_btn.visible = nitro_charge >= 12.0
	_rewind_btn.text = "⏪ ×%d" % _rewind_charges
	_rewind_btn.disabled = _rewind_charges <= 0 or _rewind_frames.size() < 20

	_hud_coins.text = "★ %d" % (coins_run + bonus_coins)
	_hud_dist.text = "%d %s" % [distance_m, I18n.t("m")]
	_hud_speed.text = "%d %s" % [int(vehicle.speed_kmh()), I18n.t("kmh")]

	# Active power-ups text
	var p_parts := PackedStringArray()
	if _magnet_timer > 0.0:
		p_parts.append("🧲 %.0fs" % ceilf(_magnet_timer))
	if _shield_active:
		p_parts.append("🛡")
	_powerup_lbl.text = "   ".join(p_parts)

	# Next Fuel Can Indicator (within 75m ahead)
	var nearest_fuel_m := INF
	var car_x := vehicle.chassis.global_position.x
	for node in get_tree().get_nodes_in_group("fuel_cans"):
		if node is Node2D:
			var dx := (node as Node2D).global_position.x - car_x
			if dx > 80.0 and dx < 3800.0:
				nearest_fuel_m = minf(nearest_fuel_m, dx / PX_PER_METER)
	if nearest_fuel_m < 75.0:
		_fuel_ahead_lbl.text = I18n.t("fuel_ahead") % ceili(nearest_fuel_m)
		_fuel_ahead_lbl.show()
	else:
		_fuel_ahead_lbl.hide()


func _spawn_best_flag(best_m: int) -> void:
	var fx := START_X + float(best_m) * PX_PER_METER
	var fy := terrain.height_at(fx)
	_best_flag = Node2D.new()
	_best_flag.position = Vector2(fx, fy)
	_best_flag.z_index = 2
	add_child(_best_flag)
	var pole := Line2D.new()
	pole.points = PackedVector2Array([Vector2.ZERO, Vector2(0, -110)])
	pole.width = 5.0
	pole.default_color = Color("#ffd54f")
	_best_flag.add_child(pole)
	var banner := Polygon2D.new()
	banner.polygon = PackedVector2Array([Vector2(0, -110), Vector2(78, -96), Vector2(0, -82)])
	banner.color = Color("#ff5252")
	_best_flag.add_child(banner)
	var lbl := Label.new()
	lbl.text = "%s %dm" % [I18n.t("best_flag"), best_m]
	lbl.position = Vector2(-42, -142)
	lbl.add_theme_font_size_override("font_size", 20)
	lbl.add_theme_color_override("font_color", Color("#ffe761"))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl.add_theme_constant_override("outline_size", 5)
	_best_flag.add_child(lbl)


func _spawn_floating_text(text: String, color: Color = Color("#ffe57f")) -> void:
	var hud := get_node_or_null("HUD")
	if hud == null:
		return
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl.offset_left = -260
	lbl.offset_right = 260
	lbl.offset_top = 135
	lbl.add_theme_font_size_override("font_size", 30)
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	lbl.add_theme_constant_override("outline_size", 6)
	hud.add_child(lbl)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(lbl, "offset_top", 62.0, 1.05).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(lbl, "modulate:a", 0.0, 0.45).set_delay(0.6)
	tw.chain().tween_callback(lbl.queue_free)


func _show_toast(text: String) -> void:
	_toast.text = text
	_toast.modulate.a = 1.0
	if _toast_tween != null:
		_toast_tween.kill()
	_toast_tween = create_tween()
	_toast_tween.tween_interval(1.65)
	_toast_tween.tween_property(_toast, "modulate:a", 0.0, 0.35)


func _panel_style() -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.09, 0.13, 0.19, 0.95)
	style.border_color = Color("#ffca28")
	style.set_border_width_all(3)
	style.shadow_color = Color(0, 0, 0, 0.55)
	style.shadow_size = 14
	style.set_corner_radius_all(26)
	style.content_margin_left = 36
	style.content_margin_right = 36
	style.content_margin_top = 24
	style.content_margin_bottom = 24
	return style


func _build_over_panel(hud: CanvasLayer) -> void:
	_over_panel = PanelContainer.new()
	_over_panel.set_anchors_preset(Control.PRESET_CENTER)
	_over_panel.offset_left = -270
	_over_panel.offset_right = 270
	_over_panel.offset_top = -225
	_over_panel.offset_bottom = 225
	_over_panel.add_theme_stylebox_override("panel", _panel_style())
	_over_panel.visible = false
	hud.add_child(_over_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	_over_panel.add_child(vbox)
	_over_title = Label.new()
	_over_title.add_theme_font_size_override("font_size", 34)
	_over_title.add_theme_color_override("font_color", Color("#ffd54f"))
	_over_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_over_title)
	_over_stats = Label.new()
	_over_stats.add_theme_font_size_override("font_size", 22)
	_over_stats.add_theme_color_override("font_color", Color.WHITE)
	_over_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_over_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_over_stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_over_stats)
	var retry_btn := Button.new()
	retry_btn.text = I18n.t("retry")
	_style_colored_btn(retry_btn, Color("#26b348"), Color("#126b27"), 28)
	retry_btn.pressed.connect(_restart_drive)
	retry_btn.name = "Retry"
	vbox.add_child(retry_btn)
	var garage_btn := Button.new()
	garage_btn.text = I18n.t("garage")
	_style_colored_btn(garage_btn, Color("#e88e1a"), Color("#995707"), 26)
	garage_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/upgrades.tscn"))
	vbox.add_child(garage_btn)
	var menu_btn := Button.new()
	menu_btn.text = I18n.t("menu")
	_style_colored_btn(menu_btn, Color("#3a4d5c"), Color("#1e2933"), 24)
	menu_btn.pressed.connect(_return_menu)
	vbox.add_child(menu_btn)


func _build_pause_panel(hud: CanvasLayer) -> void:
	_pause_panel = PanelContainer.new()
	_pause_panel.set_anchors_preset(Control.PRESET_CENTER)
	_pause_panel.offset_left = -250
	_pause_panel.offset_right = 250
	_pause_panel.offset_top = -220
	_pause_panel.offset_bottom = 220
	_pause_panel.add_theme_stylebox_override("panel", _panel_style())
	_pause_panel.visible = false
	_pause_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	hud.add_child(_pause_panel)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(vbox)
	var title := Label.new()
	title.text = I18n.t("pause")
	title.add_theme_font_size_override("font_size", 34)
	title.add_theme_color_override("font_color", Color("#ffd54f"))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	_pause_goals = Label.new()
	_pause_goals.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_goals.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_goals.add_theme_font_size_override("font_size", 18)
	_pause_goals.add_theme_color_override("font_color", Color("#cfd8dc"))
	_pause_goals.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_child(_pause_goals)
	var resume_btn := Button.new()
	resume_btn.text = I18n.t("resume")
	_style_colored_btn(resume_btn, Color("#26b348"), Color("#126b27"), 26)
	resume_btn.pressed.connect(_toggle_pause)
	vbox.add_child(resume_btn)
	var restart_btn := Button.new()
	restart_btn.text = I18n.t("restart")
	_style_colored_btn(restart_btn, Color("#e88e1a"), Color("#995707"), 26)
	restart_btn.pressed.connect(_restart_drive)
	vbox.add_child(restart_btn)
	var menu_btn := Button.new()
	menu_btn.text = I18n.t("menu")
	_style_colored_btn(menu_btn, Color("#3a4d5c"), Color("#1e2933"), 24)
	menu_btn.pressed.connect(_return_menu)
	vbox.add_child(menu_btn)


func _format_missions() -> String:
	var lines := PackedStringArray()
	for item in SaveManager.get_quick_missions():
		var m: Dictionary = item
		var key := "mission_" + str(m["type"])
		lines.append("• " + (I18n.t(key) % [int(m["target"]), int(m["progress"]), int(m["target"])]))
	return "
".join(lines)


func _return_menu() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _restart_drive() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func _toggle_pause() -> void:
	if _state != "playing":
		return
	_release_pedals()
	get_tree().paused = not get_tree().paused
	if get_tree().paused:
		_bank_pending()
		_pause_goals.text = _format_missions()
	_pause_panel.visible = get_tree().paused


func _game_over(reason: String) -> void:
	if _state == "over":
		return
	_state = "over"
	Engine.time_scale = 1.0
	_release_pedals()
	vehicle.controls_enabled = false
	vehicle.chassis.freeze = true
	vehicle.set_physics_process(false)
	_audio.stop_engine()
	_hud_top.hide()
	_gas_pedal.hide()
	_brake_pedal.hide()
	_nitro_btn.hide()
	_toast.hide()
	_lean_bar.hide()
	_fuel_ahead_lbl.hide()
	_powerup_lbl.hide()
	_low_fuel_vignette.hide()
	if _rpm_gauge != null:
		_rpm_gauge.hide()

	var is_new_best := _settle_run()
	_over_title.text = I18n.t(reason)
	_over_panel.visible = true

	# Cinematic animated count-up of Distance & Coins!
	var total_coins := coins_run + bonus_coins
	var tw := create_tween()
	tw.tween_method(func(p: float) -> void:
		var d := roundi(float(distance_m) * p)
		var c := roundi(float(total_coins) * p)
		var sc := d + c * 10
		var txt := "%s  %d %s
%s  ★ %d
%s  %d" % [
			I18n.t("distance"), d, I18n.t("m"),
			I18n.t("coins"), c,
			I18n.t("score"), sc,
		]
		if is_new_best and p >= 0.99:
			txt += "
🏆 " + I18n.t("new_best")
		_over_stats.text = txt
	, 0.0, 1.0, 0.75).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _bank_pending() -> void:
	var earned := coins_run + bonus_coins
	if not _settled and earned > _banked_coins:
		SaveManager.add_coins(earned - _banked_coins)
		_banked_coins = earned


func _settle_run() -> bool:
	if _settled:
		return false
	_settled = true
	if not stage.has("contract") and distance_m > _prev_best_m:
		SaveManager.save_stage_ghost(str(stage["id"]), distance_m, _ghost_trace)
	return SaveManager.record_run(stage["id"], distance_m, coins_run + bonus_coins - _banked_coins, _finish)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and is_node_ready():
		_bank_pending()
		_release_pedals()


func _exit_tree() -> void:
	Engine.time_scale = 1.0
	if not stage.is_empty() and not _settled and (distance_m > 0 or coins_run + bonus_coins > 0):
		_settle_run()
	PhysicsServer2D.area_set_param(
		get_viewport().get_world_2d().space,
		PhysicsServer2D.AREA_PARAM_GRAVITY, 980.0
	)
