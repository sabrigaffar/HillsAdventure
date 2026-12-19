extends "res://scripts/game.gd"
const BOOK := preload("res://scripts/contracts.gd")
const PILOT := preload("res://scripts/rival_driver.gd")
const ART := preload("res://scripts/vehicle_art.gd")
const WEATHER := preload("res://scripts/expedition_weather.gd")
const PERSONAL_GHOST := preload("res://scripts/personal_ghost.gd")
const HAZARDS := preload("res://scripts/regional_hazards.gd")
var entry := {}
var job := {}
var kit := {}
var quote := {}
var checkpoints: Array = []
var visited := 0
var marker: Node2D
var tow_car: Vehicle
var cable: Line2D
var crates: Node2D
var cargo_kg := 0.0
var cargo_health := 100.0
var damage_taken := 0.0
var towing := false
var repairs := 0
var repair_button: Button
var rival: PILOT
var supplies := 0
var result := {}
var finish_reason := "retired"
var objective_met := false
var secured := false
var inspected := false
var delivery_health := 0.0
var tow_peak := 0.0
var timing_splits: Array = []
var personal_ghost: PERSONAL_GHOST
var ghost_switch: CheckButton
var trace: Array = []
var trace_clock := -1.0
var hazard_markers: Node2D
var hazard_seen := {}
var skill_rank := 0

func _ready() -> void:
	entry = Career.data().active.duplicate(true)
	if entry.is_empty():
		set_process(false)
		set_physics_process(false)
		get_tree().call_deferred("change_scene_to_file", "res://scenes/operations.tscn")
		return
	job = Career.active_job()
	kit = entry.kit
	quote = Career.quote(job, kit)
	cargo_kg = quote.cargo
	repairs = kit.kits
	damage = entry.start_damage
	skill_rank = int(entry.get("skill_rank", 0))
	checkpoints = BOOK.checkpoint_fractions(job.kind)
	super._ready()
	fuel = fuel_max * float(kit.fill) / 100.0
	free_tow = false
	_update_load()
	if job.kind == "race":
		_route_chosen = true
		_start_rival()
	if cargo_kg > 0:
		crates = _build_crates()
		vehicle.chassis.add_child(crates)
		crates.position = Vector2(-43, -16)
	_update_marker()
	if job.weather != "clear":
		var weather_layer := CanvasLayer.new()
		weather_layer.layer = 2
		add_child(weather_layer)
		var effect := WEATHER.new()
		effect.weather = job.weather
		weather_layer.add_child(effect)
	repair_button = Button.new()
	repair_button.name = "FieldRepair"
	repair_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	repair_button.offset_left = 26
	repair_button.offset_right = 204
	repair_button.offset_top = -238
	repair_button.offset_bottom = -186
	_style_button(repair_button, 19)
	repair_button.pressed.connect(field_repair)
	get_node("HUD").add_child(repair_button)
	var retry := _over_panel.find_child("Retry", true, false) as Button
	retry.text = I18n.t("daily") if bool(entry.get("daily", false)) else (I18n.t("prepare") if entry.tour < 0 else I18n.t("competition"))
	_build_hazard_markers()
	_load_personal_ghost()
	_capture_trace(true)
	_show_toast(BOOK.goal(job))

func _driving_stage() -> Dictionary:
	var road := BOOK.road(job)
	road["race"] = job.kind == "race"
	return road

func _driving_car() -> String:
	return kit.vehicle

func _tune(key: String) -> int:
	return 0 if _fixed_equipment() else SaveManager.get_level(key, _driving_car())

func _levels() -> Dictionary:
	return {"brakes": _tune("brakes"), "drive": _tune("drive"), "gears": _tune("gears"), "armor": _tune("armor")}

func _configure_vehicle() -> void:
	vehicle.configure_drive(kit, job.weather, damage, _levels())
	vehicle.skill_grip = 1.0 + skill_rank * 0.012
	vehicle.brake_power *= 1.0 + skill_rank * 0.01
	vehicle.apply_cosmetic(str(kit.get("cosmetic", "stock")))

func _update_load() -> void:
	var tools_mass := float(Career.RIG_KG[kit.rig]) + repairs * 12.0
	vehicle.set_payload(tools_mass + fuel * 0.45 + cargo_kg, float(quote.overload) if cargo_kg > 0 else 0.0)
	vehicle.wear_factor = 1.0 - damage * 0.0024

func _start_rival() -> void:
	var car := VEHICLE_SCRIPT.new()
	add_child(car)
	car.z_index = vehicle.z_index - 1
	car.modulate = Color("#a1d4e8")
	car.setup(kit.vehicle, _tune("engine"), _tune("tires"), _tune("suspension"), stage.friction, vehicle.chassis.position, terrain)
	car.configure_drive(kit, job.weather, damage, _levels())
	car.set_dust_color(stage.dust)
	terrain.rival_chassis = car.chassis
	rival = PILOT.new()
	var n := mini(5, int(job.region) + (int(entry.heat) if entry.tour >= 0 else 0))
	rival.setup(car, n, fuel_max, fuel, float(Career.RIG_KG[kit.rig]) + repairs * 12.0,
		DIFFICULTY.ai_pace_scale(int(job.region), int(entry.heat), _difficulty_mode()),
		DIFFICULTY.ai_margin_scale(int(job.region), int(entry.heat), _difficulty_mode()))
	rival.damage = damage
	rival.fuel_scale = DIFFICULTY.fuel_multiplier(int(job.region), _difficulty_mode())
	rival.impact_scale = DIFFICULTY.impact_multiplier(int(job.region), _difficulty_mode())
	car.set_payload(rival.gear_mass + fuel * 0.45, 0.0)
	var nameplate := Label.new()
	nameplate.text = BOOK.tr_pair(rival.style[0], rival.style[1])
	nameplate.position = Vector2(-60, -125)
	nameplate.add_theme_color_override("font_outline_color", Color("#193540"))
	nameplate.add_theme_constant_override("outline_size", 5)
	car.chassis.add_child(nameplate)

func _build_crates() -> Node2D:
	var boxes := Node2D.new()
	for i in 2:
		var rect := Polygon2D.new()
		rect.polygon = PackedVector2Array([Vector2(-12,-19), Vector2(12,-19), Vector2(12,0), Vector2(-12,0)])
		rect.position.x = i * 25
		rect.color = Color("#bf854d")
		boxes.add_child(rect)
		var tie := Line2D.new()
		tie.points = PackedVector2Array([Vector2(-8,-18), Vector2(8,-2), Vector2(8,-18), Vector2(-8,-2)])
		tie.width = 2.5
		tie.default_color = Color("#f9db8b")
		rect.add_child(tie)
	return boxes

func _marker_action() -> String:
	if job.kind == "survey": return "marker"
	if job.kind == "technical": return "timing_gate"
	if job.kind == "freight": return "inspect_cargo"
	if job.kind == "finale": return ["unload", "hook", "secure_tow"][mini(visited, 2)]
	return "hook"

func _next_m() -> float:
	return float(terrain.course.length_m) * float(checkpoints[visited]) if visited < checkpoints.size() else -1.0

func _update_marker() -> void:
	if is_instance_valid(marker):
		marker.queue_free()
		marker = null
	if visited >= checkpoints.size(): return
	marker = Node2D.new()
	var x := START_X + _next_m() * PX_PER_METER
	marker.position = Vector2(x, terrain.height_at(x))
	marker.z_index = 1
	add_child(marker)
	var post := Line2D.new()
	post.points = PackedVector2Array([Vector2(0,-104), Vector2.ZERO])
	post.width = 5
	post.default_color = Color("#503d2a")
	marker.add_child(post)
	var flag := Polygon2D.new()
	flag.polygon = PackedVector2Array([Vector2(0,-104),Vector2(48,-98),Vector2(35,-83),Vector2(0,-87)])
	flag.color = Color("#fac66c")
	marker.add_child(flag)
	if _marker_action() == "hook":
		var wreck := ART.build_parked(VEHICLES.get_vehicle("buggy"))
		wreck.scale = Vector2.ONE * 0.73
		wreck.position = Vector2(75, -35)
		wreck.rotation = 0.10
		marker.add_child(wreck)
	elif _marker_action() == "unload":
		var stock := _build_crates()
		stock.position.x = 45
		marker.add_child(stock)

func _take_damage(amount: float) -> void:
	var before := damage
	super._take_damage(amount)
	damage_taken += damage - before
	if cargo_kg > 0:
		var fragility := (0.65 if kit.rig == "freight" else 1.0) * (1.0 + float(quote.overload))
		cargo_health = maxf(0, cargo_health - amount * fragility * DIFFICULTY.impact_multiplier(int(job.region), _difficulty_mode()) * (1.0 - skill_rank * 0.025) * (0.85 if inspected else 1.0))

func field_repair() -> void:
	if repairs <= 0 or damage <= 0 or _state != "playing" or get_tree().paused: return
	repairs -= 1
	damage = maxf(0.0, damage - (32.0 + skill_rank * 2.0))
	elapsed += 4.0
	_update_load()
	_show_toast(I18n.t("repair_kit"))

func _physics_process(delta: float) -> void:
	if entry.is_empty() or _state != "playing": return
	var m := terrain.metres(vehicle.chassis.position.x)
	_tick_hazards(delta, m)
	_capture_trace()
	if personal_ghost != null: personal_ghost.follow(elapsed)
	if rival != null:
		rival.tick(delta, elapsed + delta)
		while supplies < terrain.course.stations.size() and m >= terrain.course.stations[supplies]:
			fuel = minf(fuel_max, fuel + fuel_max * (0.46 - 0.017 * terrain.course.rank))
			supplies += 1
	if damage >= 100:
		_game_over("breakdown")
		return
	_update_load()
	if towing and not _pull_tow():
		_game_over("tow_lost")
		return
	if visited < checkpoints.size() and m >= _next_m():
		if job.kind in ["survey", "technical"]:
			if job.kind == "technical": timing_splits.append(elapsed)
			visited += 1
			_update_marker()
			_show_toast("%s  %d / %d" % [I18n.t("timing_gate" if job.kind == "technical" else "marker"), visited, checkpoints.size()])
		else:
			_hold("service")
			_choice_title.text = I18n.t(_marker_action())
			_choice_info.text = BOOK.goal(job)
			if _marker_action() == "inspect_cargo": _choice_info.text = I18n.t("inspection_desc")
			elif _marker_action() == "secure_tow": _choice_info.text = I18n.t("secure_desc")
			_first_choice.text = I18n.t(_marker_action())
			_second_choice.text = I18n.t("skip_inspection") if job.kind == "freight" or _marker_action() == "secure_tow" else I18n.t("retire")
			return
	super._physics_process(delta)

func _choose(first: bool) -> void:
	if _state != "service":
		var fork := _state == "fork"
		var recovering := _state == "rescue"
		super._choose(first)
		if fork:
			_update_marker()
			_build_hazard_markers()
			_load_personal_ghost()
		if recovering and towing and _state == "playing":
			tow_car.recover_at(vehicle.chassis.position.x - 184.0)
		return
	var action := _marker_action()
	if not first and action not in ["inspect_cargo", "secure_tow"]:
		_game_over("retired")
		return
	if action in ["inspect_cargo", "secure_tow"]:
		if first:
			elapsed += 3.0
			if action == "inspect_cargo":
				inspected = true
				cargo_health = minf(100, cargo_health + 8.0)
			else: secured = true
		visited += 1
		_update_marker()
		_resume_drive()
		return
	elapsed += 4.0
	if action == "unload":
		if cargo_health < 55:
			_game_over("objective")
			return
		delivery_health = cargo_health
		cargo_kg = 0
		crates.hide()
	else:
		towing = true
		tow_car = VEHICLE_SCRIPT.new()
		add_child(tow_car)
		var x := vehicle.chassis.position.x - 184.0
		tow_car.setup("buggy", 0, 0, 0, vehicle.stage_friction, Vector2(x, terrain.height_at(x) - 72), terrain)
		tow_car.prepare_for_tow(job.kg)
		tow_car.set_dust_color(stage.dust)
		cable = Line2D.new()
		cable.default_color = Color("#694e33")
		cable.width = 4
		add_child(cable)
	visited += 1
	_update_marker()
	_update_load()
	_held_velocity = Vector2.ZERO
	_held_spin = 0.0
	_resume_drive()

func _pull_tow() -> bool:
	var hitch := vehicle.chassis.to_global(Vector2(-64, 4))
	var eye := tow_car.chassis.to_global(Vector2(65, 4))
	var span := hitch - eye
	cable.points = PackedVector2Array([hitch, eye])
	tow_peak = maxf(tow_peak, span.length())
	if span.length() > 470.0 + skill_rank * 9.0 + (35.0 if secured else 0.0) or tow_car.off_edge or tow_car.is_upside_down(): return false
	if span.length() > 56:
		var along := span.normalized()
		var speed := (vehicle.chassis.linear_velocity - tow_car.chassis.linear_velocity).dot(along)
		var tension := clampf((span.length() - 56) * 118.0 + speed * 9.0, 0, 12000.0)
		var pull := along * tension
		vehicle.chassis.apply_force(-pull, hitch - vehicle.chassis.position)
		tow_car.chassis.apply_force(pull, eye - tow_car.chassis.position)
	return true

func _open_fork() -> void:
	super._open_fork()
	if bool(entry.get("daily", false)):
		_choice_info.text = I18n.t("fork_hint") + "\n" + I18n.t("daily_fixed_reward")
		return
	var amount := roundi(float(job.reward) * Career.ROUTE_BONUS_RATE)
	var paid: bool = bool(Career.data().route_claims.has(str(job.id)))
	_choice_info.text = BOOK.tr_pair(BOOK.REGIONS[job.region][3], BOOK.REGIONS[job.region][4]) + "\n"
	_choice_info.text += BOOK.tr_pair("المختصر أقصر وأشد وعورة. أول إكمال ناجح يمنح +%d (35%% من الأجر).", "The shortcut is shorter and rougher. Its first successful clear pays +%d (35%% of the fee).") % amount
	if paid: _choice_info.text += "\n" + BOOK.tr_pair("صُرفت مكافأة المختصر لهذا العقد.", "The shortcut reward for this contract was already claimed.")

func _request_rescue(reason: String) -> void:
	if DIFFICULTY.rescue_limit(_difficulty_mode()) == 0:
		_game_over("failed_" + reason)
		return
	super._request_rescue(reason)

func _hold(next_state: String) -> void:
	super._hold(next_state)
	if repair_button != null: repair_button.hide()
	if towing:
		tow_car.chassis.freeze = true
		tow_car.set_physics_process(false)
	if rival != null and not rival.finished and not rival.retired: rival.stop()

func _resume_drive() -> void:
	super._resume_drive()
	if towing:
		tow_car.chassis.freeze = false
		tow_car.set_physics_process(true)
	if rival != null and not rival.finished and not rival.retired:
		rival.car.controls_enabled = true
		rival.car.chassis.freeze = false
		rival.car.set_physics_process(true)

func _goal_caption() -> String:
	return BOOK.goal(job)

func _toggle_pause() -> void:
	super._toggle_pause()
	if get_tree().paused:
		_pause_goals.text = BOOK.goal(job)
		if int(entry.tour) >= 0: _pause_goals.text += "\n" + I18n.t("fixed_perks")
		else:
			_pause_goals.text += "\n" + BOOK.optional_goals(job)
			if not bool(entry.get("daily", false)): _pause_goals.text += "\n" + BOOK.challenge_brief(job)
		_pause_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		_pause_panel.offset_left = -420
		_pause_panel.offset_right = 420
		_pause_panel.offset_top = -300
		_pause_panel.offset_bottom = 300

func _update_hud() -> void:
	super._update_hud()
	if entry.is_empty(): return
	_hud_coins.text = I18n.t(job.kind)
	var warning: Dictionary = HAZARDS.upcoming(job, float(terrain.course.length_m), terrain.metres(vehicle.chassis.position.x))
	if not warning.is_empty():
		_road_info.text += "\n%s  ·  %d m" % [I18n.t(HAZARDS.name_key(int(job.region))), int(warning.distance)]
	if cargo_kg > 0:
		_road_info.text += BOOK.tr_pair("\nسلامة الحمولة %d%%", "\nCargo integrity %d%%") % roundi(cargo_health)
	if visited < checkpoints.size():
		_road_info.text += "\n%s  ·  %d m" % [I18n.t(_marker_action()), maxi(0, ceili(_next_m() - terrain.metres(vehicle.chassis.position.x)))]
	elif towing:
		_road_info.text += BOOK.tr_pair("\nالونش متصل", "\nTow attached")
	if rival != null:
		var gap := roundi((vehicle.chassis.position.x - rival.car.chassis.position.x) / PX_PER_METER)
		_road_info.text += BOOK.tr_pair("\nفارق السباق  %+d م", "\nRace gap  %+d m") % gap if not rival.retired else BOOK.tr_pair("\nالمنافس انسحب", "\nOpponent retired")
	if repair_button != null:
		repair_button.visible = _state == "playing" and repairs > 0
		repair_button.disabled = damage < 1.0
		repair_button.text = "%s  ×%d" % [I18n.t("repair_kit"), repairs]

func _score_challenges() -> void:
	match job.kind:
		"survey": objective_met = visited == checkpoints.size()
		"freight": objective_met = cargo_health >= 55
		"rescue", "finale": objective_met = towing and visited == checkpoints.size()
		"race": objective_met = rival.retired or not rival.finished
		"technical":
			if visited < checkpoints.size():
				objective_met = false
				return
			match int(job.region):
				0: objective_met = fuel_used <= BOOK.fuel_limit(job)
				1, 5: objective_met = flips == 0
				2, 4: objective_met = damage_taken <= 22
				3: objective_met = elapsed <= float(job.clock) and rescues == 0

func _bank_pending() -> void:
	# Contract awards are committed with the result in a single player-save transaction.
	pass

func _settle_run() -> bool:
	if _settled or entry.is_empty(): return false
	result = Career.finish(entry.token, objective_met, {"time": elapsed, "fuel": fuel_used, "damage": damage, "damage_taken": damage_taken,
		"rescues": rescues, "flips": flips, "route": terrain.course.route, "fuel_left": fuel / fuel_max * 100.0,
		"cargo_health": cargo_health, "delivery_health": delivery_health, "visited": visited, "secured": secured,
		"towing": towing, "tow_peak": tow_peak, "race_gap": _race_gap(), "trace": trace}, finish_reason)
	_settled = not result.is_empty()
	if not _settled and SaveManager.changed_elsewhere:
		_settled = true
		SaveManager.load_game()
	return _settled

func _game_over(reason: String) -> void:
	if _state == "over": return
	finish_reason = reason
	if reason == "stage_complete":
		finish_reason = "finish" if objective_met else ("opponent" if rival != null else "objective")
	_capture_trace(true)
	if personal_ghost != null: personal_ghost.hide()
	if ghost_switch != null: ghost_switch.hide()
	if rival != null: rival.stop()
	if towing:
		tow_car.chassis.freeze = true
		tow_car.set_physics_process(false)
	super._game_over(finish_reason)
	if repair_button != null: repair_button.hide()
	if result.is_empty():
		_over_title.text = I18n.t("save_error")
		_over_stats.text = ""
		return
	_over_title.text = I18n.t("finish") if objective_met else I18n.t(finish_reason)
	var lines := PackedStringArray([job.title, "%d m   ·   %.1f s   ·   %s %.1f" % [distance_m, elapsed, I18n.t("fuel"), fuel_used]])
	if entry.tour >= 0:
		if finish_reason in ["finish", "opponent"]:
			lines.append(BOOK.tr_pair("نقاط الجولة  %d", "Heat points  %d") % (3 if objective_met else 1))
	elif objective_met:
		lines.append(BOOK.tr_pair("النجوم %d/5   ·   الأجر +%d   ·   السمعة +%d", "Stars %d/5   ·   Credits +%d   ·   Reputation +%d") % [result.stars, result.reward, result.rep])
		var names := [I18n.t("clock"), I18n.t("careful"), I18n.t("economy"), I18n.t("upright")]
		var details := PackedStringArray()
		for i in names.size():
			details.append(("%s  " % ("✓" if result.secondary[i] else "·")) + str(names[i]))
		lines.append("   ".join(details))
		if not bool(entry.get("daily", false)) and job.slot == 5 and job.region < 5 and Career.region_open(job.region + 1):
			lines.append(BOOK.tr_pair("فُتحت منطقة ", "Unlocked  ") + BOOK.region_name(job.region + 1))
		elif not bool(entry.get("daily", false)) and job.slot == 5 and job.region == 5: lines.append(I18n.t("grand"))
	else:
		lines.append(BOOK.tr_pair("تكلفة الاستعادة  %d", "Recovery charge  %d") % result.fee)
	if int(result.get("xp_gain", 0)) > 0:
		lines.append("%s  XP +%d  ·  %s %d/%d" % [I18n.t(str(result.skill)), int(result.xp_gain), I18n.t("rank"), int(result.rank), Career.MAX_SKILL_RANK])
	if not timing_splits.is_empty():
		var split_labels := PackedStringArray()
		for split in timing_splits: split_labels.append("%.1f s" % float(split))
		lines.append(I18n.t("timing_gate") + "  ·  " + "  /  ".join(split_labels))
	for key in ["route_bonus", "difficulty_bonus", "challenge_bonus", "mastery_bonus", "streak_bonus", "milestone_bonus", "cup_bonus"]:
		if int(result.get(key, 0)) > 0: lines.append("%s  +%d" % [I18n.t(key), int(result[key])])
	if int(result.get("record_breaks", 0)) > 0: lines.append("%s  %d" % [I18n.t("record_breaks"), result.record_breaks])
	if entry.tour >= 0: lines.append("%s  +%d" % [I18n.t("cash"), result.reward])
	_over_stats.text = "\n".join(lines)
	_over_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_over_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_over_panel.offset_left = -420
	_over_panel.offset_right = 420
	_over_panel.offset_top = -310
	_over_panel.offset_bottom = 310

func _restart_drive() -> void:
	if _state == "over" and not _settled and not _settle_run(): return
	Career.page = "competition" if entry.tour >= 0 else ("daily" if bool(entry.get("daily", false)) else "prepare")
	Career.region = job.region
	Career.slot = job.slot
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/operations.tscn")

func _return_menu() -> void:
	if _state == "over" and not _settled and not _settle_run(): return
	Career.page = "competition" if entry.tour >= 0 else ("daily" if bool(entry.get("daily", false)) else "contracts")
	if objective_met and entry.tour < 0 and not bool(entry.get("daily", false)): Career.select_next()
	super._return_menu()

func _exit_tree() -> void:
	if not entry.is_empty() and not _settled:
		_settle_run()
	super._exit_tree()


func _fixed_equipment() -> bool:
	return int(entry.get("tour", -1)) >= 0 or bool(entry.get("daily", false))

func _difficulty_mode() -> String:
	return str(entry.get("assistance", "standard"))

func _progression_fuel_factor() -> float:
	return 1.0 - skill_rank * 0.015

func _progression_damage_factor() -> float:
	return 1.0 - skill_rank * 0.02

func _race_gap() -> float:
	return (vehicle.chassis.position.x - rival.car.chassis.position.x) / PX_PER_METER if rival != null else 0.0

func _capture_trace(force: bool = false) -> void:
	if vehicle == null or trace.size() >= Career.GHOST_MAX_SAMPLES: return
	if not force and elapsed - trace_clock < Career.GHOST_SAMPLE_INTERVAL: return
	if elapsed <= trace_clock: return
	trace_clock = elapsed
	trace.append([elapsed, vehicle.chassis.position.x, vehicle.chassis.position.y,
		vehicle.chassis.rotation, vehicle.roll.angle, (float(vehicle.wheel_lengths[0]) + float(vehicle.wheel_lengths[1])) * 0.5])

func _load_personal_ghost() -> void:
	var enabled := ghost_switch == null or ghost_switch.button_pressed
	if personal_ghost != null:
		remove_child(personal_ghost)
		personal_ghost.queue_free()
		personal_ghost = null
	var key := Career.ghost_key(job, kit, _difficulty_mode(), terrain.course.route, _fixed_equipment(), skill_rank)
	var samples: Array = Career.personal_ghost(key)
	if samples.size() >= 2:
		personal_ghost = PERSONAL_GHOST.new()
		personal_ghost.z_index = vehicle.z_index - 1
		add_child(personal_ghost)
		personal_ghost.setup(samples, str(kit.vehicle))
		personal_ghost.visible = enabled
		personal_ghost.follow(elapsed)
	if ghost_switch == null:
		ghost_switch = CheckButton.new()
		ghost_switch.name = "PersonalGhost"
		ghost_switch.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		ghost_switch.offset_left = -330
		ghost_switch.offset_right = -14
		ghost_switch.offset_top = 84
		ghost_switch.offset_bottom = 130
		ghost_switch.add_theme_font_size_override("font_size", 17)
		ghost_switch.button_pressed = true
		ghost_switch.toggled.connect(func(on: bool) -> void:
			if personal_ghost != null: personal_ghost.visible = on)
		get_node("HUD").add_child(ghost_switch)
	ghost_switch.text = I18n.t("personal_ghost") if personal_ghost != null else I18n.t("ghost_recording")
	ghost_switch.disabled = personal_ghost == null

func _build_hazard_markers() -> void:
	if hazard_markers != null:
		remove_child(hazard_markers)
		hazard_markers.queue_free()
	hazard_markers = Node2D.new()
	hazard_markers.z_index = 1
	add_child(hazard_markers)
	for zone in HAZARDS.zones(job, float(terrain.course.length_m)):
		var x := START_X + float(zone.start) * PX_PER_METER
		var marker_x := x - 24.0 * PX_PER_METER
		var post := Line2D.new()
		post.points = PackedVector2Array([Vector2(marker_x, terrain.height_at(marker_x)), Vector2(marker_x, terrain.height_at(marker_x) - 92)])
		post.default_color = Color("#f8bd62")
		post.width = 5
		hazard_markers.add_child(post)
		var caption := Label.new()
		caption.text = I18n.t(HAZARDS.name_key(int(job.region)))
		caption.position = Vector2(marker_x - 90, terrain.height_at(marker_x) - 128)
		caption.add_theme_font_size_override("font_size", 19)
		caption.add_theme_color_override("font_color", Color("#ffe2a2"))
		caption.add_theme_color_override("font_outline_color", Color("#28353e"))
		caption.add_theme_constant_override("outline_size", 6)
		hazard_markers.add_child(caption)
		var stripe := Line2D.new()
		for offset in range(0, ceili(float(zone.width) * PX_PER_METER), 32):
			var px := x + offset
			stripe.add_point(Vector2(px, terrain.height_at(px) - 3))
		stripe.default_color = Color(0.96, 0.66, 0.26, 0.55) if job.region != 4 else Color(0.47, 0.85, 0.96, 0.65)
		stripe.width = 8
		hazard_markers.add_child(stripe)

func _tick_hazards(delta: float, metres: float) -> void:
	var warning: Dictionary = HAZARDS.upcoming(job, float(terrain.course.length_m), metres)
	if not warning.is_empty():
		var key := "%s/%s" % [terrain.course.route, warning.index]
		if not hazard_seen.has(key):
			hazard_seen[key] = true
			_show_toast(I18n.t(HAZARDS.name_key(int(job.region))) + "  ·  " + I18n.t("hazard_slow"))
	_apply_hazard_to(vehicle, metres, delta)
	if rival != null and not rival.retired and not rival.finished:
		_apply_hazard_to(rival.car, terrain.metres(rival.car.chassis.position.x), delta)

func _apply_hazard_to(driver: Vehicle, metres: float, delta: float) -> void:
	driver.hazard_grip = 1.0
	driver.hazard_drag = 1.0
	var zone: Dictionary = HAZARDS.active_zone(job, float(terrain.course.length_m), metres)
	if zone.is_empty(): return
	var response: Dictionary = HAZARDS.response(int(job.region), _difficulty_mode())
	driver.hazard_grip = float(response.grip)
	driver.hazard_drag = float(response.drag)
	var speed := driver.speed_ms()
	if driver.wheel_contact[0] or driver.wheel_contact[1]:
		var gust := sin((metres - float(zone.start)) * 0.28 + float(job.seed % 11))
		driver.roll.speed += float(response.wind) * gust * delta * clampf(speed / 10.0, 0.2, 1.4)
		if int(job.region) in [0, 2, 3] and speed > float(response.safe_speed):
			var severity := (speed - float(response.safe_speed)) * delta * (0.35 if job.region == 0 else 0.65)
			if driver == vehicle: _take_damage(severity)
			elif rival != null: rival.damage += severity * rival.impact_scale / driver.protection
