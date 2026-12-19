extends RefCounted
## Cinematic vehicle entrance choreographer for Main Menu & Garage:
## Real wheel rotation, tire smoke puffs, exhaust backfire, headlight flash,
## and vehicle-specific suspension/wheelie choreography.

static func play_entrance(host: Node, holder: Node2D, vid: String, dir: int, base_x: float, base_y: float, base_scale: float) -> Tween:
	holder.rotation = 0.0
	holder.scale = Vector2(base_scale, base_scale)
	holder.position = Vector2(base_x + float(dir) * 290.0, base_y)

	var parked: Node2D = holder.get_child(0) if holder.get_child_count() > 0 else null
	var w0: Node2D = parked.get_node_or_null("Wheel0") if parked != null else null
	var w1: Node2D = parked.get_node_or_null("Wheel1") if parked != null else null
	var art: Node2D = parked.get_node_or_null("Art") if parked != null else null
	var beam: Polygon2D = art.get_node_or_null("HeadlightBeam") if art != null else null
	var flame: Polygon2D = art.get_node_or_null("ExhaustFlame") if art != null else null

	# Tire smoke / dust burst behind the vehicle
	var smoke := CPUParticles2D.new()
	smoke.position = Vector2(base_x, base_y + 38.0)
	smoke.emitting = true
	smoke.one_shot = true
	smoke.explosiveness = 0.72
	smoke.amount = 20
	smoke.lifetime = 0.55
	smoke.direction = Vector2(float(dir), -0.45)
	smoke.spread = 38.0
	smoke.initial_velocity_min = 65.0
	smoke.initial_velocity_max = 170.0
	smoke.gravity = Vector2(0, -35)
	smoke.scale_amount_min = 5.0
	smoke.scale_amount_max = 11.0
	smoke.color = Color(0.20, 0.22, 0.25, 0.65) if vid == "tractor" else Color(0.86, 0.84, 0.78, 0.52)
	holder.get_parent().add_child(smoke)
	host.get_tree().create_timer(0.75).timeout.connect(smoke.queue_free)

	var tw: Tween = host.create_tween()
	var spin_delta: float = -float(dir) * 8.5

	# Real wheel spin during slide-in
	if w0 != null:
		tw.parallel().tween_property(w0, "rotation", spin_delta, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	if w1 != null:
		tw.parallel().tween_property(w1, "rotation", spin_delta, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

	match vid:
		"formula":
			# Blistering F1 arrival + sharp aero nose dive + blue/orange exhaust pop
			tw.parallel().tween_property(holder, "position:x", base_x, 0.17).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "rotation", 0.12, 0.14)
			if flame != null:
				flame.visible = true
				flame.color = Color("#00e5ff")
				flame.scale = Vector2(1.7, 1.2)
			tw.tween_property(holder, "rotation", 0.0, 0.18).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		"tank":
			# Massive armored drop + heavy turret recoil shake
			holder.position.y = base_y - 68.0
			tw.parallel().tween_property(holder, "position:x", base_x, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "position:y", base_y, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(holder, "position:x", base_x - 16.0, 0.06)
			tw.tween_property(holder, "position:x", base_x, 0.20).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		"trophy":
			# Long-travel desert jump arrival with deep soft shock compression
			holder.position.y = base_y - 72.0
			tw.parallel().tween_property(holder, "position:x", base_x, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "position:y", base_y, 0.34).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "rotation", -0.18, 0.16)
			tw.tween_property(holder, "rotation", 0.0, 0.24).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		"lunar":
			# Slow low-gravity float-down touchdown
			holder.position.y = base_y - 60.0
			tw.parallel().tween_property(holder, "position:x", base_x, 0.38).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "position:y", base_y, 0.42).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		"rally":
			# High-speed drift brake dive + exhaust backfire flame!
			tw.parallel().tween_property(holder, "position:x", base_x, 0.22).set_trans(Tween.TRANS_QUART).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "rotation", 0.16, 0.18)
			if flame != null:
				flame.visible = true
				flame.color = Color("#ff6d00")
				flame.scale = Vector2(1.4, 1.1)
			tw.tween_property(holder, "rotation", 0.0, 0.22).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		"motocross":
			# Agile jump-in + high wheelie pop!
			holder.position.y = base_y - 55.0
			tw.parallel().tween_property(holder, "position:x", base_x, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "position:y", base_y, 0.26).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "rotation", -0.34, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(holder, "rotation", 0.0, 0.24).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		"monster":
			# Thunderous monster drop + heavy suspension squash!
			holder.position.y = base_y - 78.0
			tw.parallel().tween_property(holder, "position:x", base_x, 0.24).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "position:y", base_y, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			tw.tween_property(holder, "scale", Vector2(base_scale * 1.09, base_scale * 0.86), 0.09)
			tw.tween_property(holder, "scale", Vector2(base_scale, base_scale), 0.26).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
		"tractor":
			# Heavy torquey wheelie lift with dark diesel smoke
			tw.parallel().tween_property(holder, "position:x", base_x, 0.30).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.tween_property(holder, "rotation", -0.28, 0.19).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.tween_property(holder, "rotation", 0.0, 0.25).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		"buggy":
			# Sand-rail slide + wheelie kick
			tw.parallel().tween_property(holder, "position:x", base_x, 0.24).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "rotation", -0.22, 0.16)
			tw.tween_property(holder, "rotation", 0.0, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		"pickup":
			# Heavy thud + squash
			holder.position.y = base_y - 48.0
			tw.parallel().tween_property(holder, "position:x", base_x, 0.23).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "position:y", base_y, 0.30).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		_:
			# Jeep / Crawler off-road hop + suspension settle
			holder.position.y = base_y - 30.0
			tw.parallel().tween_property(holder, "position:x", base_x, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_property(holder, "position:y", base_y, 0.26).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

	# Hide backfire flame & flash headlights when settling
	if flame != null:
		tw.tween_callback(func() -> void:
			if is_instance_valid(flame):
				flame.visible = false
		)
	if beam != null:
		tw.tween_property(beam, "color", Color(1.0, 0.96, 0.72, 0.38), 0.09)
		tw.tween_property(beam, "color", Color(1.0, 0.96, 0.72, 0.0), 0.18)

	return tw
