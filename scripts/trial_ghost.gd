extends Node2D
## Recorded v2 Jeep at full throttle on the fixed course. Every 32 px we store
## body height, pitch in radians, and the two real strut lengths from that run.
const TRACE := preload("res://scenes/trial_jeep_trace.tres")
const FIRST_X := 280.0
const STEP_X := 32.0
const INK := Color("#214754")
const LIGHT := Color("#bdf5fa")
var _outline := PackedVector2Array([
	Vector2(-77, 8), Vector2(-77, -17), Vector2(-43, -21), Vector2(-29, -53),
	Vector2(19, -53), Vector2(38, -24), Vector2(71, -18), Vector2(78, 5),
	Vector2(56, 14), Vector2(-50, 14), Vector2(-77, 8),
])
var _poses: PackedVector4Array = TRACE.get_meta("poses")
var _lengths := Vector2.ZERO


func follow_position(x: float) -> void:
	var index := clampf((x - FIRST_X) / STEP_X, 0.0, _poses.size() - 1.0)
	var i := floori(index)
	var pose := _poses[i].lerp(_poses[mini(i + 1, _poses.size() - 1)], index - i)
	global_position = Vector2(x, pose.x)
	rotation = pose.y
	_lengths = Vector2(pose.z, pose.w)
	queue_redraw()


func _draw() -> void:
	draw_polyline(_outline, INK, 3.5, true)
	draw_polyline(_outline, LIGHT, 1.6, true)
	for i in 2:
		var anchor := Vector2(-58 if i == 0 else 58, 8)
		var center := anchor + Vector2.DOWN * _lengths[i]
		draw_line(anchor, center, LIGHT, 2.0, true)
		draw_arc(center, 30.0, 0.0, TAU, 28, INK, 3.4, true)
		draw_arc(center, 30.0, 0.0, TAU, 28, LIGHT, 1.6, true)
