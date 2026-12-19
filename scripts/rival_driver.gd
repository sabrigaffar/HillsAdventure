extends RefCounted
## Steers through the same wheel, suspension and terrain model as the player.
## Each opponent chooses a target pace and braking margin, independent of the player's position.
const STYLES := [
	["مرسال الوادي", "Valley courier", 0.62, 0.20], ["دليل الكثبان", "Dune guide", 0.70, 0.25],
	["مهندس المحجر", "Quarry engineer", 0.72, 0.29], ["دورية المستنقع", "Marsh patrol", 0.75, 0.24],
	["سائق الجليد", "Ice specialist", 0.79, 0.21], ["قائد الحافة", "Rim captain", 0.82, 0.30],
]
var car: Vehicle
var finished := false
var retired := false
var finish_time := INF
var fuel := 100.0
var tank := 100.0
var damage := 0.0
var supplied := 0
var style: Array
var still_time := 0.0
var gear_mass := 0.0
var pace_scale := 1.0
var margin_scale := 1.0
var fuel_scale := 1.0
var impact_scale := 1.0

func setup(driver: Vehicle, n: int, max_fuel: float, fill: float, gear: float, pace: float = 1.0, margin: float = 1.0) -> void:
	car = driver
	style = STYLES[clampi(n, 0, STYLES.size() - 1)]
	tank = max_fuel
	fuel = fill
	gear_mass = gear
	pace_scale = maxf(0.80, pace)
	margin_scale = maxf(0.85, margin)
	car.reads_player_input = false
	car.chassis.collision_layer = 4
	car.landed.connect(func(_air: float, error: float, impact: float) -> void:
		damage += impact_scale * (maxf(0, impact - 320.0) * 0.038 + maxf(0, error - 0.38) * 8.0) / (car.protection * (1 + 0.12 * car._suspension_level)))
	car.body_impact.connect(func(impact: float) -> void: damage += impact * impact_scale / car.protection)

func stop() -> void:
	car.controls_enabled = false
	car.set_physics_process(false)
	car.chassis.freeze = true

func tick(delta: float, clock: float) -> void:
	if finished or retired: return
	var road := car.terrain
	var m := road.metres(car.chassis.position.x)
	if m >= road.course.length_m:
		finish_time = clock
		finished = true
		stop()
		return
	fuel -= delta * car.fuel_rate(road.surface_at(car.chassis.position.x), car.gas_pressed) * fuel_scale
	while supplied < road.course.stations.size() and m >= road.course.stations[supplied]:
		fuel = minf(tank, fuel + tank * (0.46 - 0.017 * road.course.rank))
		supplied += 1
	car.set_payload(gear_mass + fuel * 0.45, 0)
	car.wear_factor = 1.0 - damage * 0.0024
	still_time = still_time + delta if absf(car.chassis.linear_velocity.x) < 12 else 0.0
	if fuel <= 0 or damage >= 100 or car.is_upside_down() or car.off_edge or still_time > 12 or car.chassis.position.y > road.height_at(car.chassis.position.x) + 120:
		retired = true
		stop()
		return
	steer(car, float(style[2]) * pace_scale, float(style[3]) * margin_scale)

static func steer(driver: Vehicle, pace: float, margin: float) -> void:
	var road := driver.terrain
	var m := road.metres(driver.chassis.position.x)
	var target := minf(driver._top_speed * pace, 900.0)
	for ahead in [0.0, 3.0, 7.0, 12.0]:
		var curve := absf(road.course.bend(m + ahead).y)
		if curve > 0.0001:
			target = minf(target, sqrt(margin * float(road.stage.gravity) / (curve * driver.roll.sensitivity)))
	driver.lean_input = clampf(-driver.roll.angle * 2.1 - driver.roll.speed * 0.3 - driver.roll.lateral_g * 0.52, -1, 1)
	if driver.wheel_air_time > 0.10:
		var x := driver.chassis.position.x + maxf(60, driver.chassis.linear_velocity.x * 0.18)
		var angle := atan2(road.height_at(x + 45) - road.height_at(x - 45), 90)
		var correction := angle_difference(driver.chassis.rotation, angle) - driver.chassis.angular_velocity * 0.32
		driver.gas_pressed = correction < -0.05
		driver.brake_pressed = correction > 0.05
	else:
		driver.gas_pressed = driver.chassis.linear_velocity.x < target
		driver.brake_pressed = driver.chassis.linear_velocity.x > target + 60

