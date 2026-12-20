extends Control
## Main Menu Realism Edition:
## - Slide-Down Settings Drawer directly beneath the Gear button (⚙)
## - Visual Stage Gallery with live scenic cards, difficulty stars & instant unlock
## - Swipeable 12-vehicle showcase with cinematic wheel-spin, smoke & headlight flash

const STAGE_DATA := preload("res://scripts/stage_data.gd")
const BACKGROUND_SCRIPT := preload("res://scripts/background.gd")
const VEHICLE_DATA := preload("res://scripts/vehicle_data.gd")
const VEHICLE_ART := preload("res://scripts/vehicle_art.gd")
const SHOWCASE_FX := preload("res://scripts/showcase_fx.gd")
const STAGE_PREVIEW := preload("res://scripts/stage_card_preview.gd")

var _background: GameBackground
var _background_anchor: Node2D
var _hill_layer: Node2D
var _ground_fill: Polygon2D
var _ground_strata: Polygon2D
var _ground_strip: Polygon2D
var _decor_layer: Node2D
var _car_shadow: Polygon2D
var _vehicle_holder: Node2D
var _vehicle_base_x := 0.0
var _vehicle_base_y := 0.0
var _idle_t := 0.0
var _anim_tween: Tween

var _swipe_active := false
var _swipe_start_x := 0.0

var _coins_label: Label
var _title_label: Label
var _subtitle_label: Label
var _settings_btn: Button

var _vehicle_name: Label
var _vehicle_status: Label
var _prev_car_btn: Button
var _next_car_btn: Button

var _stage_open_btn: Button
var _garage_btn: Button
var _play_btn: Button

# Slide-Down Settings Drawer
var _drawer_open := false
var _drawer_panel: PanelContainer
var _drawer_tween: Tween
var _sfx_lbl: Label
var _sfx_slider: HSlider
var _music_lbl: Label
var _music_slider: HSlider
var _lang_btn: Button
var _vibrate_btn: Button
var _lean_toggle_btn: Button
var _fx_btn: Button

# Visual Stage Gallery Overlay
var _gallery_overlay: ColorRect
var _gallery_title: Label
var _gallery_close_btn: Button
var _gallery_grid: GridContainer

var _stages: Array = []
var _vehicles: Array = []
var _stage_idx := 0
var _car_idx := 0


func _ready() -> void:
	Career.return_to = "classic"
	_stages = STAGE_DATA.all_stages()
	_vehicles = VEHICLE_DATA.all_vehicles()
	_sync_indices()

	_background_anchor = Node2D.new()
	add_child(_background_anchor)

	_build_ground_hill()
	_update_background()
	_build_ui()
	_apply_language()
	I18n.language_changed.connect(_apply_language)
	resized.connect(_on_resized)
	call_deferred("_on_resized")


func _sync_indices() -> void:
	_stage_idx = 0
	for i in _stages.size():
		if str(_stages[i]["id"]) == SaveManager.selected_stage:
			_stage_idx = i
			break
	SaveManager.selected_stage = str(_stages[_stage_idx]["id"])
	_car_idx = 0
	for i in _vehicles.size():
		if str(_vehicles[i]["id"]) == SaveManager.selected_vehicle:
			_car_idx = i
			break


func _on_resized() -> void:
	_layout_showcase()
	_position_drawer()


func _input(event: InputEvent) -> void:
	if _gallery_overlay != null and _gallery_overlay.visible:
		return
	if _drawer_open and _drawer_panel != null:
		if (event is InputEventMouseButton and event.pressed) or (event is InputEventScreenTouch and event.pressed):
			var pos: Vector2 = event.position
			if not _drawer_panel.get_global_rect().has_point(pos) and not _settings_btn.get_global_rect().has_point(pos):
				_toggle_drawer(false)
				return
		return
	if event is InputEventScreenTouch:
		if event.pressed and event.position.y > 110 and event.position.y < size.y - 130:
			_swipe_active = true
			_swipe_start_x = event.position.x
		elif not event.pressed and _swipe_active:
			_finish_swipe(event.position.x)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and event.position.y > 110 and event.position.y < size.y - 130:
			_swipe_active = true
			_swipe_start_x = event.position.x
		elif not event.pressed and _swipe_active:
			_finish_swipe(event.position.x)


func _finish_swipe(end_x: float) -> void:
	_swipe_active = false
	var dx := end_x - _swipe_start_x
	if absf(dx) >= 55.0:
		_cycle_car(-1 if dx > 0.0 else 1)


func _process(delta: float) -> void:
	_idle_t += delta
	if _background_anchor != null:
		_background_anchor.position.x += 26.0 * delta
	if _vehicle_holder != null and _vehicle_base_y > 0.0 and (_anim_tween == null or not _anim_tween.is_running()):
		_vehicle_holder.position.y = _vehicle_base_y + sin(_idle_t * 3.4) * 1.6


func _build_ground_hill() -> void:
	_hill_layer = Node2D.new()
	_hill_layer.z_index = 0
	add_child(_hill_layer)

	_decor_layer = Node2D.new()
	_hill_layer.add_child(_decor_layer)

	_ground_fill = Polygon2D.new()
	_hill_layer.add_child(_ground_fill)

	_ground_strata = Polygon2D.new()
	_hill_layer.add_child(_ground_strata)

	_ground_strip = Polygon2D.new()
	_hill_layer.add_child(_ground_strip)

	_car_shadow = Polygon2D.new()
	_car_shadow.polygon = VEHICLE_ART.circle_points(1.0, 24)
	_car_shadow.color = Color(0, 0, 0, 0.36)
	_hill_layer.add_child(_car_shadow)

	_vehicle_holder = Node2D.new()
	_vehicle_holder.z_index = 1
	add_child(_vehicle_holder)


func _style_arcade_btn(btn: Button, bg: Color, border: Color, font_size: int = 24, radius: int = 20) -> void:
	btn.add_theme_font_size_override("font_size", font_size)
	btn.add_theme_color_override("font_color", Color.WHITE)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", Color("#fff59d"))
	btn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	btn.add_theme_constant_override("outline_size", 4)

	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_color = border
	normal.border_width_top = 3
	normal.border_width_bottom = 7
	normal.border_width_left = 3
	normal.border_width_right = 3
	normal.shadow_color = Color(0, 0, 0, 0.40)
	normal.shadow_size = 7
	normal.shadow_offset = Vector2(0, 4)
	normal.set_corner_radius_all(radius)
	normal.content_margin_left = 18
	normal.content_margin_right = 18
	normal.content_margin_top = 8
	normal.content_margin_bottom = 8
	btn.add_theme_stylebox_override("normal", normal)

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.12)
	btn.add_theme_stylebox_override("hover", hover)

	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.10)
	pressed.border_width_bottom = 2
	pressed.shadow_size = 2
	btn.add_theme_stylebox_override("pressed", pressed)


func _attach_pop(btn: Button) -> void:
	btn.button_down.connect(func() -> void:
		btn.pivot_offset = btn.size * 0.5
		create_tween().tween_property(btn, "scale", Vector2(0.93, 0.93), 0.06)
	)
	btn.button_up.connect(func() -> void:
		create_tween().tween_property(btn, "scale", Vector2.ONE, 0.11).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	)


func _pill_style(bg: Color = Color(0.08, 0.11, 0.16, 0.84), border: Color = Color(1, 1, 1, 0.24)) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(2)
	s.shadow_color = Color(0, 0, 0, 0.42)
	s.shadow_size = 8
	s.set_corner_radius_all(22)
	s.content_margin_left = 18
	s.content_margin_right = 18
	s.content_margin_top = 7
	s.content_margin_bottom = 7
	return s


func _build_ui() -> void:
	var ui := CanvasLayer.new()
	ui.layer = 5
	add_child(ui)

	var root := MarginContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", 24)
	root.add_theme_constant_override("margin_right", 24)
	root.add_theme_constant_override("margin_top", 16)
	root.add_theme_constant_override("margin_bottom", 18)
	ui.add_child(root)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 8)
	root.add_child(main_vbox)

	# --- Top Bar: Coins | Stylized Logo | Settings Gear ---
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 12)
	main_vbox.add_child(top_bar)

	var coins_pill := PanelContainer.new()
	coins_pill.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	coins_pill.add_theme_stylebox_override("panel", _pill_style(Color(0.10, 0.13, 0.18, 0.88), Color("#ffca28")))
	top_bar.add_child(coins_pill)

	_coins_label = Label.new()
	_coins_label.add_theme_font_size_override("font_size", 26)
	_coins_label.add_theme_color_override("font_color", Color("#ffd54f"))
	_coins_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_coins_label.add_theme_constant_override("outline_size", 4)
	coins_pill.add_child(_coins_label)

	var logo_wrap := CenterContainer.new()
	logo_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_bar.add_child(logo_wrap)

	var logo_panel := PanelContainer.new()
	logo_panel.add_theme_stylebox_override("panel", _pill_style(Color(0.14, 0.08, 0.04, 0.72), Color("#ffca28")))
	logo_wrap.add_child(logo_panel)

	var logo_vbox := VBoxContainer.new()
	logo_vbox.add_theme_constant_override("separation", -4)
	logo_panel.add_child(logo_vbox)

	_title_label = Label.new()
	_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title_label.add_theme_font_size_override("font_size", 38)
	_title_label.add_theme_color_override("font_color", Color("#ffe761"))
	_title_label.add_theme_color_override("font_outline_color", Color("#3b1d0b"))
	_title_label.add_theme_constant_override("outline_size", 8)
	logo_vbox.add_child(_title_label)

	_subtitle_label = Label.new()
	_subtitle_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle_label.add_theme_font_size_override("font_size", 15)
	_subtitle_label.add_theme_color_override("font_color", Color("#ffe0b2"))
	logo_vbox.add_child(_subtitle_label)

	_settings_btn = Button.new()
	_settings_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_settings_btn.text = "⚙"
	_settings_btn.custom_minimum_size = Vector2(58, 54)
	_style_arcade_btn(_settings_btn, Color("#3a4c5e"), Color("#1e2833"), 28, 18)
	_attach_pop(_settings_btn)
	_settings_btn.pressed.connect(func() -> void: _toggle_drawer(not _drawer_open))
	top_bar.add_child(_settings_btn)

	# --- Middle Showcase: Always LTR so ◀ is Left and ▶ is Right ---
	var middle := HBoxContainer.new()
	middle.layout_direction = Control.LAYOUT_DIRECTION_LTR
	middle.size_flags_vertical = Control.SIZE_EXPAND_FILL
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	main_vbox.add_child(middle)

	_prev_car_btn = Button.new()
	_prev_car_btn.text = "◀"
	_prev_car_btn.custom_minimum_size = Vector2(68, 68)
	_prev_car_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_arcade_btn(_prev_car_btn, Color("#243547"), Color("#111b24"), 28, 34)
	_attach_pop(_prev_car_btn)
	_prev_car_btn.pressed.connect(_cycle_car.bind(-1))
	middle.add_child(_prev_car_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(spacer)

	_next_car_btn = Button.new()
	_next_car_btn.text = "▶"
	_next_car_btn.custom_minimum_size = Vector2(68, 68)
	_next_car_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_arcade_btn(_next_car_btn, Color("#243547"), Color("#111b24"), 28, 34)
	_attach_pop(_next_car_btn)
	_next_car_btn.pressed.connect(_cycle_car.bind(1))
	middle.add_child(_next_car_btn)

	# --- Car Nameplate neatly placed above the bottom dock ---
	var car_pill_wrap := CenterContainer.new()
	main_vbox.add_child(car_pill_wrap)
	var car_pill := PanelContainer.new()
	car_pill.add_theme_stylebox_override("panel", _pill_style(Color(0.08, 0.11, 0.16, 0.80), Color(1, 1, 1, 0.22)))
	car_pill_wrap.add_child(car_pill)

	var car_row := HBoxContainer.new()
	car_row.add_theme_constant_override("separation", 14)
	car_pill.add_child(car_row)

	_vehicle_name = Label.new()
	_vehicle_name.add_theme_font_size_override("font_size", 24)
	_vehicle_name.add_theme_color_override("font_color", Color.WHITE)
	car_row.add_child(_vehicle_name)

	_vehicle_status = Label.new()
	_vehicle_status.add_theme_font_size_override("font_size", 18)
	_vehicle_status.add_theme_color_override("font_color", Color("#ffd54f"))
	car_row.add_child(_vehicle_status)

	# --- Bottom Dock: Visual Track Selector Button | Garage | Big PLAY ---
	var bottom_bar := HBoxContainer.new()
	bottom_bar.add_theme_constant_override("separation", 16)
	main_vbox.add_child(bottom_bar)

	_stage_open_btn = Button.new()
	_stage_open_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_open_btn.custom_minimum_size = Vector2(320, 84)
	_style_arcade_btn(_stage_open_btn, Color("#1f4e6b"), Color("#102c3d"), 23, 22)
	_attach_pop(_stage_open_btn)
	_stage_open_btn.pressed.connect(_open_stage_gallery)
	bottom_bar.add_child(_stage_open_btn)

	_garage_btn = Button.new()
	_garage_btn.custom_minimum_size = Vector2(210, 84)
	_style_arcade_btn(_garage_btn, Color("#e88e1a"), Color("#995707"), 28, 22)
	_attach_pop(_garage_btn)
	_garage_btn.pressed.connect(_open_garage)
	bottom_bar.add_child(_garage_btn)

	_play_btn = Button.new()
	_play_btn.custom_minimum_size = Vector2(265, 84)
	_style_arcade_btn(_play_btn, Color("#26b348"), Color("#126b27"), 36, 22)
	_attach_pop(_play_btn)
	_play_btn.pressed.connect(_on_play_pressed)
	bottom_bar.add_child(_play_btn)

	_build_settings_drawer(ui)
	_build_stage_gallery(ui)


# ------------------------------------------------------------------ Slide-Down Settings Drawer

func _build_settings_drawer(ui: CanvasLayer) -> void:
	_drawer_panel = PanelContainer.new()
	_drawer_panel.custom_minimum_size = Vector2(340, 0)
	_drawer_panel.add_theme_stylebox_override("panel", _pill_style(Color(0.09, 0.13, 0.19, 0.96), Color("#ffca28")))
	_drawer_panel.visible = false
	_drawer_panel.z_index = 20
	ui.add_child(_drawer_panel)

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	_drawer_panel.add_child(box)

	var s := Career.data()

	_sfx_lbl = Label.new()
	_sfx_lbl.add_theme_font_size_override("font_size", 18)
	_sfx_lbl.add_theme_color_override("font_color", Color("#e0e6ed"))
	box.add_child(_sfx_lbl)

	_sfx_slider = HSlider.new()
	_sfx_slider.min_value = 0.0
	_sfx_slider.max_value = 1.0
	_sfx_slider.step = 0.05
	_sfx_slider.value = float(s.get("sfx_vol", 1.0))
	_sfx_slider.value_changed.connect(func(v: float) -> void:
		Career.data()["sfx_vol"] = v
		SaveManager.save_game()
		_refresh_drawer_labels()
	)
	box.add_child(_sfx_slider)

	_music_lbl = Label.new()
	_music_lbl.add_theme_font_size_override("font_size", 18)
	_music_lbl.add_theme_color_override("font_color", Color("#e0e6ed"))
	box.add_child(_music_lbl)

	_music_slider = HSlider.new()
	_music_slider.min_value = 0.0
	_music_slider.max_value = 1.0
	_music_slider.step = 0.05
	_music_slider.value = float(s.get("music_vol", 0.85))
	_music_slider.value_changed.connect(func(v: float) -> void:
		Career.data()["music_vol"] = v
		SaveManager.save_game()
		_refresh_drawer_labels()
	)
	box.add_child(_music_slider)

	_lang_btn = Button.new()
	_lang_btn.custom_minimum_size = Vector2(0, 44)
	_style_arcade_btn(_lang_btn, Color("#2f6e8f"), Color("#194054"), 19, 14)
	_lang_btn.pressed.connect(func() -> void: I18n.toggle_language())
	box.add_child(_lang_btn)

	_vibrate_btn = Button.new()
	_vibrate_btn.custom_minimum_size = Vector2(0, 44)
	_style_arcade_btn(_vibrate_btn, Color("#3a4d5c"), Color("#1e2933"), 18, 14)
	_vibrate_btn.pressed.connect(func() -> void:
		var d := Career.data()
		d["vibrate_on"] = not bool(d.get("vibrate_on", true))
		SaveManager.save_game()
		_refresh_drawer_labels()
	)
	box.add_child(_vibrate_btn)

	_lean_toggle_btn = Button.new()
	_lean_toggle_btn.custom_minimum_size = Vector2(0, 44)
	_style_arcade_btn(_lean_toggle_btn, Color("#3a4d5c"), Color("#1e2933"), 18, 14)
	_lean_toggle_btn.pressed.connect(func() -> void:
		var d := Career.data()
		d["show_lean"] = not bool(d.get("show_lean", false))
		SaveManager.save_game()
		_refresh_drawer_labels()
	)
	box.add_child(_lean_toggle_btn)

	_fx_btn = Button.new()
	_fx_btn.custom_minimum_size = Vector2(0, 44)
	_style_arcade_btn(_fx_btn, Color("#3a4d5c"), Color("#1e2933"), 18, 14)
	_fx_btn.pressed.connect(func() -> void:
		var d := Career.data()
		d["fx_high"] = not bool(d.get("fx_high", true))
		SaveManager.save_game()
		_refresh_drawer_labels()
	)
	box.add_child(_fx_btn)


func _position_drawer() -> void:
	if _drawer_panel == null or _settings_btn == null:
		return
	var btn_rect := _settings_btn.get_global_rect()
	var w := 340.0
	var x := clampf(btn_rect.end.x - w if btn_rect.position.x > size.x * 0.5 else btn_rect.position.x, 16.0, maxf(16.0, size.x - w - 16.0))
	var y := btn_rect.end.y + 8.0
	_drawer_panel.position = Vector2(x, y)


func _toggle_drawer(open: bool) -> void:
	_drawer_open = open
	_position_drawer()
	if _drawer_tween != null:
		_drawer_tween.kill()
	if open:
		_drawer_panel.visible = true
		_drawer_panel.modulate.a = 0.0
		var target_y := _drawer_panel.position.y
		_drawer_panel.position.y = target_y - 26.0
		_drawer_tween = create_tween().set_parallel(true)
		_drawer_tween.tween_property(_drawer_panel, "position:y", target_y, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_drawer_tween.tween_property(_drawer_panel, "modulate:a", 1.0, 0.16)
	else:
		var start_y := _drawer_panel.position.y
		_drawer_tween = create_tween().set_parallel(true)
		_drawer_tween.tween_property(_drawer_panel, "position:y", start_y - 20.0, 0.14)
		_drawer_tween.tween_property(_drawer_panel, "modulate:a", 0.0, 0.14)
		_drawer_tween.chain().tween_callback(func() -> void: _drawer_panel.visible = false)


func _refresh_drawer_labels() -> void:
	var d := Career.data()
	_sfx_lbl.text = "%s: %d%%" % [I18n.t("sfx_vol"), roundi(float(d.get("sfx_vol", 1.0)) * 100.0)]
	_music_lbl.text = "%s: %d%%" % [I18n.t("music_vol"), roundi(float(d.get("music_vol", 0.85)) * 100.0)]
	_lang_btn.text = I18n.t("language")
	_vibrate_btn.text = "%s: %s" % [I18n.t("vibrate_opt"), I18n.t("on" if bool(d.get("vibrate_on", true)) else "off")]
	_lean_toggle_btn.text = "%s: %s" % [I18n.t("lean_controls"), I18n.t("on" if bool(d.get("show_lean", false)) else "off")]
	_fx_btn.text = "%s: %s" % [I18n.t("fx_quality"), I18n.t("fx_high" if bool(d.get("fx_high", true)) else "fx_light")]


# ------------------------------------------------------------------ Visual Stage Gallery

func _build_stage_gallery(ui: CanvasLayer) -> void:
	_gallery_overlay = ColorRect.new()
	_gallery_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gallery_overlay.color = Color(0.04, 0.06, 0.10, 0.86)
	_gallery_overlay.visible = false
	_gallery_overlay.z_index = 25
	ui.add_child(_gallery_overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	_gallery_overlay.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var top := HBoxContainer.new()
	vbox.add_child(top)

	_gallery_title = Label.new()
	_gallery_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gallery_title.add_theme_font_size_override("font_size", 34)
	_gallery_title.add_theme_color_override("font_color", Color("#ffe761"))
	top.add_child(_gallery_title)

	_gallery_close_btn = Button.new()
	_gallery_close_btn.custom_minimum_size = Vector2(130, 50)
	_style_arcade_btn(_gallery_close_btn, Color("#c94a38"), Color("#7d271c"), 22, 16)
	_gallery_close_btn.pressed.connect(func() -> void: _gallery_overlay.hide())
	top.add_child(_gallery_close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(scroll)

	_gallery_grid = GridContainer.new()
	_gallery_grid.columns = 3
	_gallery_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gallery_grid.add_theme_constant_override("h_separation", 14)
	_gallery_grid.add_theme_constant_override("v_separation", 14)
	scroll.add_child(_gallery_grid)


func _open_stage_gallery() -> void:
	if _drawer_open:
		_toggle_drawer(false)
	_rebuild_stage_gallery()
	_gallery_overlay.show()


func _rebuild_stage_gallery() -> void:
	for c in _gallery_grid.get_children():
		c.queue_free()
	for i in _stages.size():
		var st: Dictionary = _stages[i]
		var sid := str(st["id"])
		var owned := SaveManager.owns_stage(sid)
		var selected := (i == _stage_idx)

		var card := PanelContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var border_col := Color("#ffd54f") if selected else (Color(1, 1, 1, 0.22) if owned else Color(0.45, 0.48, 0.54, 0.45))
		card.add_theme_stylebox_override("panel", _pill_style(Color(0.11, 0.16, 0.22, 0.96), border_col))
		_gallery_grid.add_child(card)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 6)
		card.add_child(vb)

		var preview := STAGE_PREVIEW.new()
		preview.setup(st)
		vb.add_child(preview)

		var title_row := HBoxContainer.new()
		vb.add_child(title_row)

		var nm := Label.new()
		nm.text = ("" if owned else "🔒 ") + I18n.t(st["name_key"])
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.add_theme_font_size_override("font_size", 21)
		nm.add_theme_color_override("font_color", Color.WHITE)
		title_row.add_child(nm)

		var star_count := int(st.get("stars", 2))
		var stars_lbl := Label.new()
		stars_lbl.text = "★".repeat(star_count)
		stars_lbl.add_theme_font_size_override("font_size", 17)
		stars_lbl.add_theme_color_override("font_color", Color("#ffca28"))
		title_row.add_child(stars_lbl)

		var desc := Label.new()
		desc.text = I18n.t(st["desc_key"])
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.add_theme_font_size_override("font_size", 14)
		desc.add_theme_color_override("font_color", Color("#b0bec5"))
		vb.add_child(desc)

		var meta := Label.new()
		var best_m := SaveManager.get_best(sid)
		meta.text = "%s: %d %s  ·  ∞" % [I18n.t("best"), best_m, I18n.t("m")]
		meta.add_theme_font_size_override("font_size", 15)
		meta.add_theme_color_override("font_color", Color("#ffd54f"))
		vb.add_child(meta)

		var action := Button.new()
		action.custom_minimum_size = Vector2(0, 44)
		var idx := i
		if selected and owned:
			action.text = "✓ " + I18n.t("selected")
			_style_arcade_btn(action, Color("#26b348"), Color("#126b27"), 19, 14)
			action.disabled = true
		elif owned:
			action.text = I18n.t("select")
			_style_arcade_btn(action, Color("#1f6f96"), Color("#0f3f57"), 19, 14)
			action.pressed.connect(func() -> void:
				_select_stage_index(idx)
				_gallery_overlay.hide()
			)
		else:
			var scost := SaveManager.stage_cost(sid)
			action.text = "🔓 ★ %d" % scost
			_style_arcade_btn(action, Color("#e88e1a"), Color("#995707"), 19, 14)
			action.disabled = SaveManager.coins < scost
			action.pressed.connect(func() -> void:
				if SaveManager.buy_stage(sid):
					_select_stage_index(idx)
					_rebuild_stage_gallery()
			)
		vb.add_child(action)


func _select_stage_index(idx: int) -> void:
	_stage_idx = idx
	SaveManager.selected_stage = str(_stages[_stage_idx]["id"])
	SaveManager.save_game()
	_update_background()
	_refresh_all(0)


# ------------------------------------------------------------------ Showcase & Visuals

func _hill_y_at(t: float, vh: float) -> float:
	return vh * 0.72 - sin(t * PI) * 52.0 + sin(t * TAU * 1.5) * 6.0


func _layout_showcase() -> void:
	var vr := get_viewport().get_visible_rect().size if get_viewport() != null else size
	var vw := maxf(size.x, vr.x)
	var vh := maxf(size.y, vr.y)
	if _background != null:
		_background._ensure_viewport_size()
	if vw <= 0.0 or vh <= 0.0:
		return
	var stage: Dictionary = _stages[_stage_idx]

	var surface := PackedVector2Array()
	var steps := 48
	for i in steps + 1:
		var t := float(i) / float(steps)
		surface.append(Vector2(t * vw, _hill_y_at(t, vh)))

	var fill_poly := PackedVector2Array(surface)
	fill_poly.append(Vector2(vw, vh + 20.0))
	fill_poly.append(Vector2(0.0, vh + 20.0))
	_ground_fill.polygon = fill_poly
	_ground_fill.color = stage["ground"]

	var strata := PackedVector2Array()
	for pt in surface:
		strata.append(pt + Vector2(0, 48.0))
	for i in range(surface.size() - 1, -1, -1):
		strata.append(surface[i] + Vector2(0, 72.0))
	_ground_strata.polygon = strata
	_ground_strata.color = Color(stage["ground"]).lightened(0.09)

	var strip_poly := PackedVector2Array(surface)
	for i in range(surface.size() - 1, -1, -1):
		strip_poly.append(surface[i] + Vector2(0, 22.0))
	_ground_strip.polygon = strip_poly
	_ground_strip.color = stage["ground_top"]

	for c in _decor_layer.get_children():
		c.queue_free()
	var kind: String = str(stage["decor"])
	for frac: float in [0.14, 0.26, 0.74, 0.87]:
		var px: float = vw * frac
		var py: float = _hill_y_at(frac, vh) + 4.0
		_spawn_prop(Vector2(px, py), kind, 1.15 if frac < 0.3 else 0.95)

	var spec: Dictionary = _vehicles[_car_idx]
	var car_scale := 1.32
	var wm := SaveManager.get_mod("wheels")
	var ground_offset: float = VEHICLE_DATA.wheel_anchor(spec, 0).y + VEHICLE_DATA.rest_length(spec, 0, wm) - 5.0 + VEHICLE_DATA.wheel_radius(spec, 0, wm)
	var crest_y := _hill_y_at(0.5, vh)
	_vehicle_base_x = vw * 0.5
	_vehicle_base_y = crest_y - ground_offset * car_scale + 4.0
	_vehicle_holder.position = Vector2(_vehicle_base_x, _vehicle_base_y)
	_vehicle_holder.scale = Vector2.ONE * car_scale

	_car_shadow.position = Vector2(_vehicle_base_x, crest_y + 3.0)
	_car_shadow.scale = Vector2(98.0, 9.0)


func _spawn_prop(pos: Vector2, kind: String, s: float) -> void:
	var n := Node2D.new()
	n.position = pos
	_decor_layer.add_child(n)
	match kind:
		"cactus":
			_p(n, [Vector2(-7*s,0), Vector2(7*s,0), Vector2(7*s,-54*s), Vector2(-7*s,-54*s)], Color(0.20, 0.55, 0.25))
			_p(n, [Vector2(-7*s,-26*s), Vector2(-20*s,-26*s), Vector2(-20*s,-42*s), Vector2(-13*s,-42*s), Vector2(-13*s,-32*s), Vector2(-7*s,-32*s)], Color(0.20, 0.55, 0.25))
			_p(n, [Vector2(7*s,-34*s), Vector2(20*s,-34*s), Vector2(20*s,-50*s), Vector2(13*s,-50*s), Vector2(13*s,-40*s), Vector2(7*s,-40*s)], Color(0.28, 0.65, 0.30))
		"pine":
			_p(n, [Vector2(-5*s,0), Vector2(5*s,0), Vector2(4*s,-16*s), Vector2(-4*s,-16*s)], Color(0.38, 0.26, 0.14))
			_p(n, [Vector2(-26*s,-14*s), Vector2(26*s,-14*s), Vector2(0,-58*s)], Color(0.14, 0.38, 0.24))
			_p(n, [Vector2(-20*s,-36*s), Vector2(20*s,-36*s), Vector2(0,-74*s)], Color(0.18, 0.45, 0.28))
			_p(n, [Vector2(-8*s,-58*s), Vector2(8*s,-58*s), Vector2(0,-74*s)], Color(0.95, 0.98, 1.0))
		"rock":
			_p(n, [Vector2(-26*s,0), Vector2(26*s,0), Vector2(16*s,-28*s), Vector2(-6*s,-38*s), Vector2(-22*s,-16*s)], Color(0.42, 0.42, 0.46))
			_p(n, [Vector2(-6*s,-38*s), Vector2(16*s,-28*s), Vector2(10*s,-8*s), Vector2(-8*s,-12*s)], Color(0.58, 0.58, 0.62))
		_:
			_p(n, [Vector2(-6*s,0), Vector2(6*s,0), Vector2(5*s,-30*s), Vector2(-5*s,-30*s)], Color(0.44, 0.29, 0.16))
			var c1 := Polygon2D.new()
			c1.polygon = VEHICLE_ART.circle_points(24.0 * s, 16)
			c1.position = Vector2(0, -48 * s)
			c1.color = Color(0.18, 0.48, 0.20)
			n.add_child(c1)
			var c2 := Polygon2D.new()
			c2.polygon = VEHICLE_ART.circle_points(16.0 * s, 14)
			c2.position = Vector2(-15 * s, -36 * s)
			c2.color = Color(0.24, 0.58, 0.25)
			n.add_child(c2)


func _p(parent: Node, pts: Array, col: Color) -> void:
	var poly := Polygon2D.new()
	poly.polygon = PackedVector2Array(pts)
	poly.color = col
	parent.add_child(poly)


func _update_background() -> void:
	if _background != null:
		_background.queue_free()
	_background = BACKGROUND_SCRIPT.new()
	add_child(_background)
	_background.setup(_stages[_stage_idx], _background_anchor)


func _vehicle_upgrades(vid: String) -> Dictionary:
	return {
		"engine": SaveManager.get_level("engine", vid),
		"tires": SaveManager.get_level("tires", vid),
		"suspension": SaveManager.get_level("suspension", vid),
	}


func _refresh_vehicle_art(slide_dir: int = 0) -> void:
	for child in _vehicle_holder.get_children():
		child.queue_free()
	var spec: Dictionary = _vehicles[_car_idx].duplicate(true)
	var vid := str(spec["id"])
	var cos_id := str(Career.data().selected_cosmetic)
	var catalog: Dictionary = Career.cosmetic_catalog()
	if cos_id != "stock" and catalog.has(cos_id):
		var tint: Color = catalog[cos_id].tint
		spec["cosmetic_tint"] = tint
	var parked := VEHICLE_ART.build_parked(spec, _vehicle_upgrades(vid), SaveManager.get_equipped_mods())
	var owned := SaveManager.owns_vehicle(vid)
	parked.modulate = Color.WHITE if owned else Color(0.55, 0.58, 0.65, 0.92)
	_vehicle_holder.add_child(parked)
	_layout_showcase()
	if slide_dir != 0:
		if _anim_tween != null:
			_anim_tween.kill()
		_anim_tween = SHOWCASE_FX.play_entrance(self, _vehicle_holder, vid, slide_dir, _vehicle_base_x, _vehicle_base_y, 1.32)


func _cycle_car(dir: int) -> void:
	_car_idx = posmod(_car_idx + dir, _vehicles.size())
	var vid := str(_vehicles[_car_idx]["id"])
	if SaveManager.owns_vehicle(vid):
		SaveManager.select_vehicle(vid)
	_refresh_all(dir)


func _on_play_pressed() -> void:
	var stage: Dictionary = _stages[_stage_idx]
	var sid := str(stage["id"])
	if not SaveManager.owns_stage(sid):
		_open_stage_gallery()
		return
	var spec: Dictionary = _vehicles[_car_idx]
	var vid := str(spec["id"])
	if SaveManager.owns_vehicle(vid):
		SaveManager.selected_stage = sid
		SaveManager.select_vehicle(vid)
		get_tree().change_scene_to_file("res://scenes/game.tscn")
	elif SaveManager.buy_vehicle(vid):
		_refresh_all(0)
	else:
		_open_garage()


func _open_garage() -> void:
	Career.return_to = "classic"
	get_tree().change_scene_to_file("res://scenes/upgrades.tscn")


func _refresh_all(slide_dir: int = 0) -> void:
	_coins_label.text = "★ %d" % SaveManager.coins
	var spec: Dictionary = _vehicles[_car_idx]
	var vid := str(spec["id"])
	var car_owned := SaveManager.owns_vehicle(vid)

	var stage: Dictionary = _stages[_stage_idx]
	var sid := str(stage["id"])
	var stage_owned := SaveManager.owns_stage(sid)

	_vehicle_name.text = I18n.t(spec["name_key"])
	if car_owned:
		_vehicle_status.text = "·  " + I18n.t(spec["desc_key"])
	else:
		_vehicle_status.text = "·  🔒 %d" % SaveManager.vehicle_cost(vid)

	var stars_txt := "★".repeat(int(stage.get("stars", 2)))
	var best_m := SaveManager.get_best(sid)
	_stage_open_btn.text = "🗺  %s  (%s)  ·  %d %s" % [I18n.t(stage["name_key"]), stars_txt, best_m, I18n.t("m")]

	if not stage_owned:
		var scost := SaveManager.stage_cost(sid)
		_play_btn.text = "🔓 %d" % scost
		_style_arcade_btn(_play_btn, Color("#e88e1a") if SaveManager.coins >= scost else Color("#55606e"), Color("#995707") if SaveManager.coins >= scost else Color("#2c343d"), 28, 22)
	elif not car_owned:
		var vcost := SaveManager.vehicle_cost(vid)
		_play_btn.text = "%s (%d)" % [I18n.t("buy"), vcost]
		_style_arcade_btn(_play_btn, Color("#e88e1a") if SaveManager.coins >= vcost else Color("#55606e"), Color("#995707") if SaveManager.coins >= vcost else Color("#2c343d"), 28, 22)
	else:
		_play_btn.text = I18n.t("play")
		_style_arcade_btn(_play_btn, Color("#26b348"), Color("#126b27"), 36, 22)

	_refresh_vehicle_art(slide_dir)


func _apply_language() -> void:
	layout_direction = Control.LAYOUT_DIRECTION_RTL if I18n.lang == "ar" else Control.LAYOUT_DIRECTION_LTR
	_title_label.text = I18n.t("title")
	_subtitle_label.text = I18n.t("subtitle")
	_garage_btn.text = I18n.t("garage")
	_gallery_title.text = "🗺  " + I18n.t("choose_stage")
	_gallery_close_btn.text = I18n.t("close")
	_refresh_drawer_labels()
	_refresh_all(0)
