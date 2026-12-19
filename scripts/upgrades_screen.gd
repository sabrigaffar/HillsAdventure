extends Control
## Interactive Swipeable Garage + Modular Hybrid Builder (#1):
## - Swipe left/right to browse all 8 vehicles with cinematic entrance animations
## - Switch cleanly between "Upgrades" (6 visual cards) and "Hybrid Builder"
##   (mix & match Monster/Slick Wheels, Glider Wing, Jet Thruster on ANY car!)
## - Live stat bars, overhead spotlight, spark bursts, and engine rev audio.

const VEHICLE_DATA := preload("res://scripts/vehicle_data.gd")
const VEHICLE_ART := preload("res://scripts/vehicle_art.gd")
const SHOWCASE_FX := preload("res://scripts/showcase_fx.gd")
const UPGRADE_KEYS := ["engine", "suspension", "tires", "tank", "drive", "brakes"]

var _vehicles: Array = []
var _car_idx := 0
var _swipe_active := false
var _swipe_start_x := 0.0
var _anim_tween: Tween
var _car_base_x := 0.0
var _car_base_y := 0.0
var _tab_mode := "upgrades"

var _coins_label: Label
var _back_btn: Button
var _play_btn: Button
var _car_name_label: Label
var _car_desc_label: Label
var _swipe_hint_label: Label
var _car_action_btn: Button
var _car_holder: Node2D
var _spotlight: Polygon2D
var _sparks: CPUParticles2D
var _stage_area: Control
var _upgrades_tab_btn: Button
var _hybrid_tab_btn: Button
var _cards_row: HBoxContainer
var _hybrid_row: HBoxContainer
var _paint_row: HBoxContainer
var _dots_row: HBoxContainer
var _cards := {}
var _stat_bars := {}
var _rev_player: AudioStreamPlayer


func _ready() -> void:
	_vehicles = VEHICLE_DATA.all_vehicles()
	_sync_car_idx()
	_build_rev_audio()
	_build_ui()
	_apply_language()
	I18n.language_changed.connect(_apply_language)


func _build_rev_audio() -> void:
	_rev_player = AudioStreamPlayer.new()
	add_child(_rev_player)
	var samples := 7000
	var rate := 22050
	var bytes := PackedByteArray()
	bytes.resize(samples * 2)
	for i in samples:
		var t := float(i) / rate
		var f := float(i) / samples
		var freq := 75.0 + 180.0 * sin(f * PI)
		var v := (0.55 * sin(TAU * freq * t) + 0.25 * sin(TAU * freq * 2.0 * t)) * sin(f * PI)
		bytes.encode_s16(i * 2, roundi(clampf(v, -1.0, 1.0) * 26000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = bytes
	_rev_player.stream = wav
	_rev_player.volume_db = -14.0


func _play_rev(pitch: float = 1.0) -> void:
	if _rev_player != null:
		_rev_player.pitch_scale = pitch
		_rev_player.play()


func _sync_car_idx() -> void:
	_car_idx = 0
	for i in _vehicles.size():
		if str(_vehicles[i]["id"]) == SaveManager.selected_vehicle:
			_car_idx = i
			break


func _input(event: InputEvent) -> void:
	if _stage_area == null:
		return
	var rect := _stage_area.get_global_rect()
	if event is InputEventScreenTouch:
		if event.pressed and rect.has_point(event.position):
			_swipe_active = true
			_swipe_start_x = event.position.x
		elif not event.pressed and _swipe_active:
			_finish_swipe(event.position.x)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and rect.has_point(event.position):
			_swipe_active = true
			_swipe_start_x = event.position.x
		elif not event.pressed and _swipe_active:
			_finish_swipe(event.position.x)


func _finish_swipe(end_x: float) -> void:
	_swipe_active = false
	var dx := end_x - _swipe_start_x
	if absf(dx) >= 50.0:
		_cycle_car(-1 if dx > 0.0 else 1)


func _style_btn(btn: Button, bg: Color, border: Color, font_size: int = 21, radius: int = 16) -> void:
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.45))
	btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	btn.add_theme_constant_override("outline_size", 3)

	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.border_width_top = 2
	normal.border_width_bottom = 6
	normal.border_width_left = 2
	normal.border_width_right = 2
	normal.set_corner_radius_all(radius)
	normal.content_margin_left = 14
	normal.content_margin_right = 14
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.12)
	btn.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.12)
	pressed.border_width_bottom = 2
	btn.add_theme_stylebox_override("pressed", pressed)

	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color(0.24, 0.27, 0.31, 0.85)
	disabled.border_color = Color(0.14, 0.16, 0.19, 0.85)
	btn.add_theme_stylebox_override("disabled", disabled)


func _card_style(bg: Color = Color(0.12, 0.17, 0.23, 0.94), border: Color = Color(1, 1, 1, 0.16)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 6
	s.set_corner_radius_all(20)
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	return s


func _build_ui() -> void:
	var grad := Gradient.new()
	grad.set_color(0, Color("#0f1720"))
	grad.set_color(1, Color("#1f2f40"))
	var bg_tex := GradientTexture2D.new()
	bg_tex.gradient = grad
	bg_tex.fill = GradientTexture2D.FILL_LINEAR
	bg_tex.fill_from = Vector2(0.5, 0)
	bg_tex.fill_to = Vector2(0.5, 1)
	var bg := TextureRect.new()
	bg.texture = bg_tex
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 22)
	margin.add_theme_constant_override("margin_right", 22)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 14)
	add_child(margin)

	var root_vbox := VBoxContainer.new()
	root_vbox.add_theme_constant_override("separation", 8)
	margin.add_child(root_vbox)

	# --- Top Bar ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	root_vbox.add_child(top_bar)

	_back_btn = Button.new()
	_back_btn.custom_minimum_size = Vector2(124, 50)
	_style_btn(_back_btn, Color("#3a4d5c"), Color("#1e2933"), 22, 16)
	_back_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	top_bar.add_child(_back_btn)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(title_box)

	_car_name_label = Label.new()
	_car_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_car_name_label.add_theme_font_size_override("font_size", 28)
	_car_name_label.add_theme_color_override("font_color", Color("#ffe761"))
	title_box.add_child(_car_name_label)

	_car_desc_label = Label.new()
	_car_desc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_car_desc_label.add_theme_font_size_override("font_size", 15)
	_car_desc_label.add_theme_color_override("font_color", Color("#b8c9d9"))
	title_box.add_child(_car_desc_label)

	var coin_pill := PanelContainer.new()
	coin_pill.add_theme_stylebox_override("panel", _card_style(Color(0.09, 0.12, 0.17, 0.9), Color("#ffd54f")))
	top_bar.add_child(coin_pill)
	_coins_label = Label.new()
	_coins_label.add_theme_font_size_override("font_size", 24)
	_coins_label.add_theme_color_override("font_color", Color("#ffd54f"))
	coin_pill.add_child(_coins_label)

	_play_btn = Button.new()
	_play_btn.custom_minimum_size = Vector2(142, 50)
	_style_btn(_play_btn, Color("#26b348"), Color("#126b27"), 25, 16)
	_play_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/game.tscn"))
	top_bar.add_child(_play_btn)

	# --- Middle: Swipeable Spotlight Stage + Live Stats ---
	var stage_row := HBoxContainer.new()
	stage_row.layout_direction = Control.LAYOUT_DIRECTION_LTR
	stage_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_row.add_theme_constant_override("separation", 12)
	root_vbox.add_child(stage_row)

	var prev_btn := Button.new()
	prev_btn.text = "◀"
	prev_btn.custom_minimum_size = Vector2(62, 62)
	prev_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_btn(prev_btn, Color("#293c4f"), Color("#141f29"), 26, 31)
	prev_btn.pressed.connect(_cycle_car.bind(-1))
	stage_row.add_child(prev_btn)

	var stage_panel := PanelContainer.new()
	stage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_panel.add_theme_stylebox_override("panel", _card_style(Color(0.07, 0.11, 0.16, 0.90), Color(1, 1, 1, 0.14)))
	stage_row.add_child(stage_panel)

	var stage_vbox := VBoxContainer.new()
	stage_panel.add_child(stage_vbox)

	_stage_area = Control.new()
	_stage_area.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_area.clip_contents = true
	stage_vbox.add_child(_stage_area)

	_spotlight = Polygon2D.new()
	_spotlight.color = Color(1.0, 0.94, 0.72, 0.12)
	_stage_area.add_child(_spotlight)

	var deck := ColorRect.new()
	deck.color = Color("#263442")
	deck.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	deck.offset_top = -30
	_stage_area.add_child(deck)

	var stripe := ColorRect.new()
	stripe.color = Color("#ffca28")
	stripe.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	stripe.offset_top = -34
	stripe.offset_bottom = -29
	_stage_area.add_child(stripe)

	_car_holder = Node2D.new()
	_stage_area.add_child(_car_holder)

	_sparks = CPUParticles2D.new()
	_sparks.emitting = false
	_sparks.one_shot = true
	_sparks.explosiveness = 0.85
	_sparks.amount = 28
	_sparks.lifetime = 0.55
	_sparks.spread = 180.0
	_sparks.initial_velocity_min = 95.0
	_sparks.initial_velocity_max = 230.0
	_sparks.gravity = Vector2(0, 320)
	_sparks.scale_amount_min = 3.5
	_sparks.scale_amount_max = 6.5
	_sparks.color = Color("#ffd54f")
	_stage_area.add_child(_sparks)

	var stats_box := VBoxContainer.new()
	stats_box.position = Vector2(16, 10)
	stats_box.add_theme_constant_override("separation", 4)
	_stage_area.add_child(stats_box)
	for skey: String in ["power", "speed_stat", "grip_stat", "tank"]:
		var r := HBoxContainer.new()
		r.add_theme_constant_override("separation", 8)
		var l := Label.new()
		l.custom_minimum_size.x = 76
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color("#cfd8dc"))
		r.add_child(l)
		var pb := ProgressBar.new()
		pb.min_value = 0
		pb.max_value = 100
		pb.show_percentage = false
		pb.custom_minimum_size = Vector2(115, 10)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		var pbg := StyleBoxFlat.new()
		pbg.bg_color = Color(0, 0, 0, 0.55)
		pbg.set_corner_radius_all(5)
		pb.add_theme_stylebox_override("background", pbg)
		var pfill := StyleBoxFlat.new()
		pfill.bg_color = Color("#29b6f6")
		pfill.set_corner_radius_all(5)
		pb.add_theme_stylebox_override("fill", pfill)
		r.add_child(pb)
		stats_box.add_child(r)
		_stat_bars[skey] = {"lbl": l, "bar": pb}

	_swipe_hint_label = Label.new()
	_swipe_hint_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_swipe_hint_label.offset_left = -310
	_swipe_hint_label.offset_right = -14
	_swipe_hint_label.offset_top = 10
	_swipe_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_swipe_hint_label.add_theme_font_size_override("font_size", 14)
	_swipe_hint_label.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_stage_area.add_child(_swipe_hint_label)

	_stage_area.resized.connect(_position_car)

	# Stage Footer: Dots | Paint Swatches | Unlock Car | Mode Switcher (Upgrades / Hybrid Builder)
	var stage_footer := HBoxContainer.new()
	stage_footer.alignment = BoxContainer.ALIGNMENT_CENTER
	stage_footer.add_theme_constant_override("separation", 12)
	stage_vbox.add_child(stage_footer)

	_dots_row = HBoxContainer.new()
	_dots_row.add_theme_constant_override("separation", 5)
	stage_footer.add_child(_dots_row)

	_paint_row = HBoxContainer.new()
	_paint_row.add_theme_constant_override("separation", 6)
	stage_footer.add_child(_paint_row)

	_car_action_btn = Button.new()
	_car_action_btn.custom_minimum_size = Vector2(200, 42)
	_style_btn(_car_action_btn, Color("#e88e1a"), Color("#995707"), 20, 14)
	_car_action_btn.pressed.connect(_on_car_action)
	stage_footer.add_child(_car_action_btn)

	_upgrades_tab_btn = Button.new()
	_upgrades_tab_btn.custom_minimum_size = Vector2(148, 42)
	_upgrades_tab_btn.pressed.connect(_set_tab.bind("upgrades"))
	stage_footer.add_child(_upgrades_tab_btn)

	_hybrid_tab_btn = Button.new()
	_hybrid_tab_btn.custom_minimum_size = Vector2(168, 42)
	_hybrid_tab_btn.pressed.connect(_set_tab.bind("hybrid"))
	stage_footer.add_child(_hybrid_tab_btn)

	var next_btn := Button.new()
	next_btn.text = "▶"
	next_btn.custom_minimum_size = Vector2(62, 62)
	next_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_btn(next_btn, Color("#293c4f"), Color("#141f29"), 26, 31)
	next_btn.pressed.connect(_cycle_car.bind(1))
	stage_row.add_child(next_btn)

	# --- Bottom Dock A: 6 Visual Upgrade Cards ---
	_cards_row = HBoxContainer.new()
	_cards_row.add_theme_constant_override("separation", 10)
	_cards_row.custom_minimum_size.y = 222
	root_vbox.add_child(_cards_row)
	for key: String in UPGRADE_KEYS:
		_cards_row.add_child(_build_upgrade_card(key))

	# --- Bottom Dock B: Modular Hybrid Builder (#1) ---
	_hybrid_row = HBoxContainer.new()
	_hybrid_row.add_theme_constant_override("separation", 14)
	_hybrid_row.custom_minimum_size.y = 192
	_hybrid_row.hide()
	root_vbox.add_child(_hybrid_row)


func _set_tab(mode: String) -> void:
	_tab_mode = mode
	_cards_row.visible = (mode == "upgrades")
	_hybrid_row.visible = (mode == "hybrid")
	_refresh(0)


func _build_upgrade_card(key: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", _card_style(Color(0.13, 0.19, 0.26, 0.96), Color(1, 1, 1, 0.18)))

	var vbox := VBoxContainer.new()
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_theme_constant_override("separation", 6)
	panel.add_child(vbox)

	var icon_path := "res://assets/icons/%s.png" % key
	var icon_tex := load(icon_path) as Texture2D
	if icon_tex != null:
		var icon_wrap := CenterContainer.new()
		vbox.add_child(icon_wrap)
		var tr := TextureRect.new()
		tr.texture = icon_tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(62, 62)
		icon_wrap.add_child(tr)
	else:
		var icon_lbl := Label.new()
		icon_lbl.text = "★"
		icon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		icon_lbl.add_theme_font_size_override("font_size", 30)
		vbox.add_child(icon_lbl)

	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 19)
	title.add_theme_color_override("font_color", Color.WHITE)
	vbox.add_child(title)

	var seg_row := HBoxContainer.new()
	seg_row.alignment = BoxContainer.ALIGNMENT_CENTER
	seg_row.add_theme_constant_override("separation", 4)
	vbox.add_child(seg_row)
	var segs: Array = []
	for i in SaveManager.MAX_LEVEL:
		var seg := ColorRect.new()
		seg.custom_minimum_size = Vector2(22, 10)
		seg.color = Color(0.25, 0.30, 0.36)
		seg_row.add_child(seg)
		segs.append(seg)

	var lvl_lbl := Label.new()
	lvl_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lvl_lbl.add_theme_font_size_override("font_size", 15)
	lvl_lbl.add_theme_color_override("font_color", Color("#b8c9d9"))
	vbox.add_child(lvl_lbl)

	var buy_btn := Button.new()
	buy_btn.custom_minimum_size = Vector2(0, 42)
	_style_btn(buy_btn, Color("#26b348"), Color("#126b27"), 19, 14)
	buy_btn.pressed.connect(_on_buy_upgrade.bind(key))
	vbox.add_child(buy_btn)

	_cards[key] = {"title": title, "segs": segs, "lvl": lvl_lbl, "btn": buy_btn}
	return panel


func _rebuild_hybrid_cards() -> void:
	for c in _hybrid_row.get_children():
		c.queue_free()
	var slot_titles := {
		"wheels": "🛞 " + ("العجلات الهجينة" if I18n.lang == "ar" else "Wheel Kit"),
		"roof": "✈ " + ("جناح السقف" if I18n.lang == "ar" else "Roof Wing"),
		"rear": "🚀 " + ("الدفع الخلفي" if I18n.lang == "ar" else "Rear Thruster"),
	}
	for slot: String in ["wheels", "roof", "rear"]:
		var panel := PanelContainer.new()
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel", _card_style(Color(0.11, 0.17, 0.25, 0.96), Color("#00e5ff")))
		_hybrid_row.add_child(panel)

		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER
		vb.add_theme_constant_override("separation", 7)
		panel.add_child(vb)

		var header := Label.new()
		header.text = str(slot_titles[slot])
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header.add_theme_font_size_override("font_size", 21)
		header.add_theme_color_override("font_color", Color("#80d8ff"))
		vb.add_child(header)

		var options: Dictionary = VEHICLE_DATA.MOD_CATALOG[slot]
		var equipped := SaveManager.get_mod(slot)
		for mod_id: String in options.keys():
			var item: Dictionary = options[mod_id]
			var owned := SaveManager.owns_mod(slot, mod_id)
			var active := (equipped == mod_id)
			var btn := Button.new()
			btn.custom_minimum_size = Vector2(0, 40)
			var label_name := str(item["ar"] if I18n.lang == "ar" else item["en"])
			if active:
				btn.text = "✓ " + label_name
				_style_btn(btn, Color("#00acc1"), Color("#006064"), 18, 12)
				btn.disabled = true
			elif owned:
				btn.text = label_name
				_style_btn(btn, Color("#3a4d5c"), Color("#1e2933"), 18, 12)
			else:
				var cost := int(item["cost"])
				btn.text = "%s  (★ %d)" % [label_name, cost]
				_style_btn(btn, Color("#e88e1a"), Color("#995707"), 18, 12)
				btn.disabled = SaveManager.coins < cost
			btn.pressed.connect(func() -> void:
				if SaveManager.buy_or_equip_mod(slot, mod_id):
					_upgrade_celebration()
					_refresh(0)
			)
			vb.add_child(btn)


func _position_car() -> void:
	if _stage_area == null or _car_holder == null:
		return
	var w := _stage_area.size.x
	var h := _stage_area.size.y
	if w <= 0.0 or h <= 0.0:
		return
	_spotlight.polygon = PackedVector2Array([
		Vector2(w * 0.5 - 70.0, 0.0), Vector2(w * 0.5 + 70.0, 0.0),
		Vector2(w * 0.5 + 230.0, h - 30.0), Vector2(w * 0.5 - 230.0, h - 30.0),
	])
	var spec: Dictionary = _vehicles[_car_idx]
	var s := 1.24
	var wm := SaveManager.get_mod("wheels")
	var ground_offset: float = VEHICLE_DATA.wheel_anchor(spec, 0).y + VEHICLE_DATA.rest_length(spec, 0, wm) - 5.0 + VEHICLE_DATA.wheel_radius(spec, 0, wm)
	_car_base_x = w * 0.5
	_car_base_y = h - 32.0 - ground_offset * s
	_car_holder.scale = Vector2.ONE * s
	_car_holder.position = Vector2(_car_base_x, _car_base_y)
	_sparks.position = Vector2(_car_base_x, h - 60.0)


func _upgrade_celebration() -> void:
	_play_rev(1.18)
	_sparks.restart()
	_sparks.emitting = true
	if _anim_tween != null:
		_anim_tween.kill()
	_anim_tween = create_tween()
	_anim_tween.tween_property(_car_holder, "position:y", _car_base_y - 18.0, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_anim_tween.tween_property(_car_holder, "position:y", _car_base_y, 0.22).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func _cycle_car(dir: int) -> void:
	_car_idx = posmod(_car_idx + dir, _vehicles.size())
	var vid := str(_vehicles[_car_idx]["id"])
	if SaveManager.owns_vehicle(vid):
		SaveManager.select_vehicle(vid)
	_play_rev(0.92)
	_refresh(dir)


func _on_car_action() -> void:
	var vid := str(_vehicles[_car_idx]["id"])
	if SaveManager.owns_vehicle(vid):
		SaveManager.select_vehicle(vid)
	elif SaveManager.buy_vehicle(vid):
		_upgrade_celebration()
	_refresh(0)


func _on_buy_upgrade(key: String) -> void:
	if SaveManager.buy_upgrade(key):
		_upgrade_celebration()
	_refresh(0)


func _rebuild_dots_and_paints() -> void:
	for c in _dots_row.get_children():
		c.queue_free()
	for i in _vehicles.size():
		var dot := ColorRect.new()
		dot.custom_minimum_size = Vector2(18 if i == _car_idx else 8, 8)
		dot.color = Color("#ffd54f") if i == _car_idx else Color(1, 1, 1, 0.3)
		_dots_row.add_child(dot)

	for child in _paint_row.get_children():
		child.queue_free()
	var catalog: Dictionary = Career.cosmetic_catalog()
	for id in catalog:
		var item: Dictionary = catalog[id]
		var owned := Career.cosmetic_owned(str(id))
		var selected := str(Career.data().selected_cosmetic) == str(id)
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(32, 32)
		var col: Color = item.tint if str(id) != "stock" else Color("#d9534f")
		var border := Color.WHITE if selected else Color(0, 0, 0, 0.5)
		_style_btn(btn, col, border, 12, 16)
		btn.text = "✓" if selected else ("" if owned else "🔒")
		btn.pressed.connect(func() -> void:
			if owned:
				Career.select_cosmetic(str(id))
			elif int(item.cost) >= 0 and Career.buy_cosmetic(str(id)):
				Career.select_cosmetic(str(id))
			_upgrade_celebration()
			_refresh(0)
		)
		_paint_row.add_child(btn)


func _update_stat_bars(spec: Dictionary, vid: String) -> void:
	var eng_lvl := SaveManager.get_level("engine", vid)
	var tire_lvl := SaveManager.get_level("tires", vid)
	var tank_lvl := SaveManager.get_level("tank", vid)
	var wm := SaveManager.get_mod("wheels")
	var pwr := VEHICLE_DATA.tuned_stat(spec, "engine", eng_lvl) / 68000.0 * 100.0
	var spd := float(spec["top_speed"]) * (1.0 + 0.06 * eng_lvl) * (1.14 if wm == "slick" else 1.0) / 1800.0 * 100.0
	var grp := VEHICLE_DATA.tuned_stat(spec, "tires", tire_lvl) * (1.22 if wm == "monster" else 1.0) / 4.2 * 100.0
	var tnk := VEHICLE_DATA.tuned_stat(spec, "tank", tank_lvl) / 275.0 * 100.0
	var vals := {"power": pwr, "speed_stat": spd, "grip_stat": grp, "tank": tnk}
	for k: String in vals.keys():
		var entry: Dictionary = _stat_bars[k]
		(entry["lbl"] as Label).text = I18n.t(k)
		var bar := entry["bar"] as ProgressBar
		create_tween().tween_property(bar, "value", clampf(float(vals[k]), 5.0, 100.0), 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


func _refresh(slide_dir: int = 0) -> void:
	_coins_label.text = "★ %d" % SaveManager.coins
	var spec: Dictionary = _vehicles[_car_idx].duplicate(true)
	var vid := str(spec["id"])
	var owned := SaveManager.owns_vehicle(vid)
	_car_name_label.text = I18n.t(spec["name_key"])
	_car_desc_label.text = I18n.t(spec["desc_key"])

	_style_btn(_upgrades_tab_btn, Color("#00acc1") if _tab_mode == "upgrades" else Color("#2b3c4d"), Color("#006064") if _tab_mode == "upgrades" else Color("#16202a"), 18, 14)
	_style_btn(_hybrid_tab_btn, Color("#00acc1") if _tab_mode == "hybrid" else Color("#2b3c4d"), Color("#006064") if _tab_mode == "hybrid" else Color("#16202a"), 18, 14)

	for child in _car_holder.get_children():
		child.queue_free()
	var cos_id := str(Career.data().selected_cosmetic)
	var catalog: Dictionary = Career.cosmetic_catalog()
	if cos_id != "stock" and catalog.has(cos_id):
		var tint: Color = catalog[cos_id].tint
		spec["cosmetic_tint"] = tint
	var upgrades := {
		"engine": SaveManager.get_level("engine", vid),
		"tires": SaveManager.get_level("tires", vid),
		"suspension": SaveManager.get_level("suspension", vid),
	}
	var parked := VEHICLE_ART.build_parked(spec, upgrades, SaveManager.get_equipped_mods())
	parked.modulate = Color.WHITE if owned else Color(0.55, 0.58, 0.65, 0.9)
	_car_holder.add_child(parked)
	_position_car()
	if slide_dir != 0:
		if _anim_tween != null:
			_anim_tween.kill()
		_anim_tween = SHOWCASE_FX.play_entrance(self, _car_holder, vid, slide_dir, _car_base_x, _car_base_y, 1.24)

	_update_stat_bars(spec, vid)
	_rebuild_dots_and_paints()
	_rebuild_hybrid_cards()

	if owned:
		_car_action_btn.hide()
		_play_btn.disabled = false
	else:
		_car_action_btn.show()
		var cost := SaveManager.vehicle_cost(vid)
		_car_action_btn.text = "%s  ★ %d" % [I18n.t("buy"), cost]
		_car_action_btn.disabled = SaveManager.coins < cost
		_play_btn.disabled = true

	for key: String in UPGRADE_KEYS:
		var card: Dictionary = _cards[key]
		(card["title"] as Label).text = I18n.t(key)
		var lvl := SaveManager.get_level(key, vid)
		(card["lvl"] as Label).text = "%d / %d" % [lvl, SaveManager.MAX_LEVEL]
		var segs: Array = card["segs"]
		for i in segs.size():
			(segs[i] as ColorRect).color = Color("#ffca28") if i < lvl else Color(0.22, 0.27, 0.33)
		var btn := card["btn"] as Button
		if not owned:
			btn.text = "🔒"
			btn.disabled = true
		else:
			var cost := SaveManager.upgrade_cost(key)
			if cost < 0:
				btn.text = I18n.t("max_level")
				btn.disabled = true
			else:
				btn.text = "★ %d" % cost
				btn.disabled = SaveManager.coins < cost


func _apply_language() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_RTL if I18n.lang == "ar" else Control.LAYOUT_DIRECTION_LTR
	_back_btn.text = I18n.t("back")
	_play_btn.text = I18n.t("play")
	_swipe_hint_label.text = I18n.t("swipe_hint")
	_upgrades_tab_btn.text = "⚙ " + I18n.t("upgrades")
	_hybrid_tab_btn.text = "🔧 " + I18n.t("hybrid_mods")
	_refresh(0)
