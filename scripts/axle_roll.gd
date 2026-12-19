extends RefCounted
## Transverse rigid section of the side-view car. An outward force in a bend
## unloads the inside tires. Gravity acts about the outside tire, side or roof
## edge, depending on which part of the section is supporting the mass.

var angle := 0.0
var speed := 0.0
var half_track: float
var cg_height: float
var damping: float
var sensitivity: float
var width_factor := 1.0
var lateral_g := 0.0
var offset := 0.0
var drift_speed := 0.0


func _init(spec: Dictionary, suspension: int) -> void:
	half_track = spec.track * 0.5
	cg_height = spec.cg - suspension * 0.9
	damping = 2.8 + suspension * 0.22
	sensitivity = spec.corner


func step(dt: float, supported: bool, bend: Vector2, velocity: float, gravity: float, lean: float, impact: float) -> void:
	var bank := bend.x
	var rel := angle_difference(bank, angle)
	var s := sin(rel)
	var c := cos(rel)
	lateral_g = velocity * velocity * bend.y * sensitivity / gravity if supported else 0.0
	if supported:
		# Compliant tires round the upright equilibrium. Past the balance point
		# the gravity moment changes sign and the chassis falls onto its side.
		var depth := cg_height if c >= 0.0 else -26.0
		var width := half_track if c >= 0.0 else half_track * 0.78
		var gravity_arm := depth * s - width * clampf(s / 0.21, -1.0, 1.0) * c
		var inertia_per_kg := (half_track * half_track + cg_height * cg_height) * 0.72
		var acceleration := gravity * (gravity_arm + depth * c * (lateral_g - sin(bank))) / inertia_per_kg
		speed += (acceleration + lean * 6.4 - damping * speed) * dt
		if impact > 0:
			speed += clampf(impact / 410.0, 0.0, 2.4) * sin(rel - bank) * cg_height / half_track
	else:
		speed += (lean * 6.8 - 0.18 * speed) * dt
	speed = clampf(speed, -7.5, 7.5)
	angle = wrapf(angle + speed * dt, -PI, PI)
	width_factor = clampf(cos(rel) - absf(lateral_g) * 0.13, 0.0, 1.0)


func drift(dt: float, grip: float, steer: float, grounded: bool) -> void:
	if grounded:
		var slip := signf(lateral_g) * maxf(0.0, absf(lateral_g) - grip * 0.65)
		drift_speed += (slip * 280.0 + steer * 52.0 - offset * 2.4 - drift_speed * 2.7) * dt
	offset += drift_speed * dt
