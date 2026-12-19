extends RigidBody2D
## A rolling hull changes silhouette between physics ticks. Keep fast impacts
## with the sampled road skin within solver slop while retaining contact
## impulses for the next step. Deep/open ravines have no support here.

var road: Terrain
var hull: CollisionPolygon2D


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if road == null or hull == null or (state.linear_velocity.y < 95.0 and absf(state.angular_velocity) < 1.8):
		return
	var pose := state.transform
	var center_height := road.height_at(pose.origin.x) - pose.origin.y
	if center_height > 110.0 or center_height < -40.0:
		return
	var depth := 0.0
	for local in hull.polygon:
		var point := pose * local
		var left := floorf(point.x / Terrain.SEG) * Terrain.SEG
		if road.gap_at(left + Terrain.SEG * 0.5):
			continue
		var road_y := lerpf(road.height_at(left), road.height_at(left + Terrain.SEG), (point.x - left) / Terrain.SEG)
		depth = maxf(depth, point.y - road_y)
	if depth > 1.8 and depth < 34.0:
		pose.origin.y -= depth - 1.1
		state.transform = pose
