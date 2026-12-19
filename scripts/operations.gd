extends Control
const BOOK := preload("res://scripts/contracts.gd")
const CARS := preload("res://scripts/vehicle_data.gd")
const PREVIEW := preload("res://scripts/road_preview.gd")
const DIFFICULTY := preload("res://scripts/difficulty.gd")
const HAZARDS := preload("res://scripts/regional_hazards.gd")
const INK := Color("#152d32")
const SHEET := Color("#203c40")
const TRACK := Color("#305154")
const LIGHT := Color("#f6f0dd")
const MUTED := Color("#b9d2cd")
const GOLD := Color("#ffcf79")
var frame: MarginContainer
var body: HBoxContainer
var kit := {}
var tour: int:
	get: return Career.selected_tour
	set(value): Career.selected_tour = value
var notice := ""

func _ready() -> void:
	I18n.language_changed.connect(render)
	render()

func word(ar: String, en: String) -> String:
	return BOOK.tr_pair(ar, en)

func box_style(color: Color, padding: int = 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(8)
	s.content_margin_left = padding + 3
	s.content_margin_right = padding + 3
	s.content_margin_top = padding * 0.65
	s.content_margin_bottom = padding * 0.65
	return s

func label(parent: Control, value: String, font_size: int = 20, color: Color = LIGHT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = value
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func button(parent: Control, value: String, callback: Callable, active: bool = false) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = 43
	b.add_theme_font_size_override("font_size", 20)
	b.add_theme_stylebox_override("normal", box_style(GOLD if active else TRACK, 6))
	b.add_theme_stylebox_override("hover", box_style(Color("#e1b766") if active else Color("#416667"), 6))
	b.add_theme_stylebox_override("pressed", box_style(Color("#849d91"), 6))
	b.add_theme_color_override("font_color", INK if active else LIGHT)
	b.add_theme_color_override("font_hover_color", INK if active else Color.WHITE)
	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func picker(parent: Control, entries: Array, selected: int, callback: Callable) -> OptionButton:
	var p := OptionButton.new()
	p.custom_minimum_size.y = 44
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_theme_font_size_override("font_size", 20)
	p.get_popup().add_theme_font_size_override("font_size", 20)
	for entry in entries: p.add_item(str(entry))
	p.select(clampi(selected, 0, maxi(0, entries.size() - 1)))
	p.item_selected.connect(callback)
	parent.add_child(p)
	return p

func column(ratio: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = ratio
	panel.add_theme_stylebox_override("panel", box_style(SHEET, 15))
	body.add_child(panel)
	var column_stack := VBoxContainer.new()
	panel.add_child(column_stack)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	column_stack.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 7)
	scroll.add_child(v)
	return v

func action_button(content: VBoxContainer, value: String, callback: Callable, active: bool = true) -> Button:
	var column_stack := content.get_parent().get_parent() as VBoxContainer
	return button(column_stack, value, callback, active)

func change_page(value: String) -> void:
	Career.page = value
	notice = ""
	render()

func render() -> void:
	if frame != null:
		remove_child(frame)
		frame.queue_free()
	if not has_node("Backdrop"):
		var bg := ColorRect.new()
		bg.name = "Backdrop"
		bg.color = INK
		bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		add_child(bg)
	layout_direction = Control.LAYOUT_DIRECTION_RTL if I18n.lang == "ar" else Control.LAYOUT_DIRECTION_LTR
	frame = MarginContainer.new()
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]: frame.add_theme_constant_override("margin_" + side, 26)
	for side in ["top", "bottom"]: frame.add_theme_constant_override("margin_" + side, 14)
	add_child(frame)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	frame.add_child(stack)
	var mast := HBoxContainer.new()
	mast.add_theme_constant_override("separation", 18)
	stack.add_child(mast)
	label(mast, word("مغامرة التلال ٥", "Hills Adventure 5"), 32, GOLD)
	if not Career.data().active.is_empty():
		var pending := Career.active_job()
		label(stack, pending.title, 27, GOLD)
		label(stack, word("عقد جارٍ محفوظ. استأنفه هنا من بداية الطريق بالتجهيز المدفوع، أو أغلق هذه النافذة للمتابعة في نافذة اللعبة الأخرى.", "An active contract is saved. Restart its road here with the paid loadout, or close this window to continue in the other game window."), 21, LIGHT, true)
		button(stack, I18n.t("resume"), func() -> void:
			if Career.resume_contract(): get_tree().change_scene_to_file("res://scenes/contract_drive.tscn")
			else: reload_career(), true)
		button(stack, I18n.t("retire"), func() -> void:
			var a: Dictionary = Career.data().active
			Career.finish(a.token, false, {"damage": a.start_damage}, "interrupted")
			reload_career())
		button(stack, word("إغلاق هذه النافذة", "Close this window"), get_tree().quit)
		return
	label(mast, word("البعثة الاستكشافية الكبرى", "Ultimate Expedition"), 22, MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(mast, word("متابعة المسيرة", "Continue career"), func() -> void: Career.select_next(); change_page("contracts"))
	label(mast, "%s  %d    ·    %s  %d" % [I18n.t("cash"), SaveManager.coins, I18n.t("reputation"), Career.data().rep], 21)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	stack.add_child(tabs)
	for key in ["contracts", "daily", "garage", "competition", "records", "settings"]:
		var action := change_page.bind(key)
		if key == "garage": action = open_garage
		var b := button(tabs, I18n.t(key), action, Career.page == key or (key == "contracts" and Career.page == "prepare"))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body = HBoxContainer.new()
	body.add_theme_constant_override("separation", 14)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if Career.last_result.get("reason", "") == "interrupted":
		label(stack, I18n.t("interrupted") + word("  ·  تكلفة الاستعادة %d", "  ·  Recovery charge %d") % int(Career.last_result.fee), 18, GOLD)
	elif SaveManager.recovered_backup:
		label(stack, word("استُعيد التقدم من النسخة الاحتياطية.", "Progress was restored from the backup save."), 18, GOLD)
	stack.add_child(body)
	match Career.page:
		"prepare": show_prep()
		"competition": show_tour()
		"daily": show_daily()
		"records": show_records()
		"settings": show_settings()
		_: show_contracts()

func open_garage() -> void:
	Career.return_to = "career"
	get_tree().change_scene_to_file("res://scenes/upgrades.tscn")

func reload_career() -> void:
	SaveManager.load_game()
	Career.select_next()
	change_page("contracts")

func region_labels() -> Array:
	var names := []
	for i in BOOK.REGIONS.size():
		names.append(BOOK.region_name(i) + ("" if Career.region_open(i) else word("  ·  مقفلة", "  ·  Locked")))
	return names

func show_contracts() -> void:
	var left := column(0.80)
	label(left, I18n.t("contracts"), 26, GOLD)
	picker(left, region_labels(), Career.region, func(i: int) -> void:
		Career.region = i
		Career.slot = 0
		render())
	for n in BOOK.KINDS.size():
		var j := BOOK.job(Career.region, n)
		var suffix := ""
		if Career.done(Career.region, n):
			suffix = "  ·  %d/5" % int(Career.data().records[j.id].stars)
		elif not Career.unlocked(Career.region, n):
			suffix = word("  ·  مقفل", "  ·  Locked")
		var b := button(left, j.title + suffix, select_job.bind(n), n == Career.slot)
		b.name = "Job%d" % n
	var right := column(1.5)
	var j := BOOK.job(Career.region, Career.slot)
	label(right, "%s   /   %s" % [BOOK.region_name(j.region), I18n.t(j.kind)], 17, MUTED)
	label(right, j.title, 31, LIGHT)
	var preview := PREVIEW.new()
	preview.setup(j, BOOK.recommended_car(j))
	right.add_child(preview)
	label(right, j.brief, 19, MUTED, true)
	label(right, BOOK.goal(j), 21, LIGHT, true)
	label(right, BOOK.optional_goals(j), 17, MUTED, true)
	label(right, BOOK.challenge_brief(j), 17, MUTED, true)
	label(right, word("الطريق %d م   ·   الطقس %s   ·   أجر العقد %d", "Road %d m   ·   Weather %s   ·   Contract fee %d") % [j.length, I18n.t(j.weather), j.reward], 19, GOLD, true)
	if Career.unlocked(j.region, j.slot):
		action_button(right, I18n.t("prepare"), prepare.bind(j), true).name = "Prepare"
	else:
		label(right, Career.lock_reason(j.region, j.slot), 18, GOLD, true)

func select_job(n: int) -> void:
	Career.slot = n
	render()

func prepare(j: Dictionary) -> void:
	kit = Career.defaults(j)
	if int(Career.quote(j, kit).get("cost", 0)) > SaveManager.coins: kit.rig = "scout"
	change_page("prepare")

func field(parent: VBoxContainer, key: String, values: Array, names: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)
	var title := label(row, I18n.t({"vehicle": "choose_vehicle", "fill": "fuel", "kits": "repairs"}.get(key, key)), 19, MUTED)
	title.custom_minimum_size.x = 112
	picker(row, names, values.find(kit[key]), func(i: int) -> void:
		kit[key] = values[i]
		notice = ""
		render())

func show_prep() -> void:
	var j := BOOK.job(Career.region, Career.slot)
	if kit.is_empty(): kit = Career.defaults(j)
	var left := column(1.0)
	label(left, I18n.t("prepare"), 26, GOLD)
	var ids := []
	var names := []
	for car in CARS.all_vehicles():
		if SaveManager.owns_vehicle(car.id):
			ids.append(car.id)
			names.append(I18n.t(car.name_key))
	field(left, "vehicle", ids, names)
	field(left, "rig", BOOK.RIGS, BOOK.RIGS.map(func(k): return I18n.t(k)))
	field(left, "tires", BOOK.TIRES, BOOK.TIRES.map(func(k): return I18n.t(k)))
	field(left, "fill", [55, 80, 100], ["55%", "80%", "100%"])
	field(left, "kits", [0, 1, 2], ["0", "1", "2"])
	label(left, BOOK.rig_note(kit.rig), 17, MUTED, true)
	var wear := float(Career.data().damage.get(kit.vehicle, 0))
	var repair_cost := ceili(wear * 1.2)
	label(left, word("ضرر المركبة %d%%", "Vehicle damage %d%%") % roundi(wear), 18, MUTED)
	if wear > 0:
		button(left, word("صيانة كاملة  ·  %d", "Full repair  ·  %d") % repair_cost, func() -> void: Career.repair_vehicle(kit.vehicle); render()).disabled = SaveManager.coins < repair_cost
	button(left, I18n.t("back"), change_page.bind("contracts"))
	var right := column(1.30)
	label(right, j.title, 29)
	label(right, DIFFICULTY.label() + "  ·  " + I18n.t(HAZARDS.name_key(int(j.region))), 17, GOLD, true)
	var preview := PREVIEW.new()
	preview.setup(j, kit.vehicle)
	right.add_child(preview)
	var area: Array = BOOK.REGIONS[j.region]
	label(right, "%s   ·   %s   ·   %d %s" % [word(area[3], area[4]), I18n.t(j.weather), j.length, I18n.t("m")], 19, MUTED, true)
	var survey_known: bool = Career.done(j.region, 0) or kit.rig == "scout" or j.kind == "race"
	var course := preload("res://scripts/survival_course.gd").new(BOOK.road(j), j.seed)
	var info := word("أول إمداد وقود عند %d م", "First fuel cache at %d m") % roundi(course.next_station(0))
	if j.kind == "race": info = word("مسار السباق موحد", "Common race route")
	elif survey_known: info += word("   ·   المختصر %d م", "   ·   Shortcut %d m") % j.short
	else: info += word("   ·   المختصر غير ممسوح", "   ·   Shortcut unsurveyed")
	label(right, info, 18, MUTED, true)
	label(right, BOOK.goal(j), 20, LIGHT, true)
	label(right, BOOK.optional_goals(j), 17, MUTED, true)
	label(right, BOOK.challenge_brief(j), 17, MUTED, true)
	label(right, word("المركبة المقترحة  ·  %s", "Recommended vehicle  ·  %s") % I18n.t(CARS.get_vehicle(BOOK.recommended_car(j)).name_key), 17, MUTED)
	var q := Career.quote(j, kit)
	if not q.ok:
		label(right, I18n.t(q.reason), 19, GOLD)
		return
	label(right, word("حمولة %d كجم   ·   سعة %d كجم   ·   تكلفة التجهيز %d", "Cargo %d kg   ·   Capacity %d kg   ·   Outfitting %d") % [j.kg, q.capacity, q.cost], 19, GOLD, true)
	if q.overload > 0: label(right, word("الحمولة الزائدة تبطئ التسلق وتزيد حساسية الشحنة.", "Excess cargo slows climbs and increases cargo damage."), 17, GOLD, true)
	show_estimate(right, j, q)
	if not notice.is_empty(): label(right, notice, 19, GOLD)
	var drive := action_button(right, I18n.t("dispatch") if q.cost <= SaveManager.coins else I18n.t("not_enough"), launch.bind(j, -1, 0), true)
	drive.name = "Dispatch"
	drive.disabled = q.cost > SaveManager.coins

func launch(j: Dictionary, cup: int, heat: int) -> void:
	if Career.start(j, kit, cup, heat):
		get_tree().change_scene_to_file("res://scenes/contract_drive.tscn")
	else:
		notice = I18n.t("save_error")
		render()

func show_tour() -> void:
	var left := column(0.9)
	label(left, I18n.t("competition"), 26, GOLD)
	var names := region_labels()
	names.append(I18n.t("grand"))
	picker(left, names, tour, func(i: int) -> void: tour = i; Career.board_heat = 0; render())
	var score := 0
	var opponent := 0
	for i in Career.HEATS:
		var record: Dictionary = Career.data().tours.get("%d_%d" % [tour, i], {})
		if not record.is_empty():
			score += int(record.points)
			opponent += 4 - int(record.points)
		var text := word("الجولة %d", "Heat %d") % (i + 1)
		if not record.is_empty(): text += "   ·   %.1f s" % float(record.time)
		button(left, text, select_heat.bind(i), i == Career.board_heat)
	label(left, word("الترتيب بالنقاط  ·  أنت %d  /  المنافس %d", "Standings  ·  You %d  /  Rival %d") % [score, opponent], 19, MUTED, true)
	if Career.data().tours.has("%d_2" % tour):
		label(left, word("فزت بالكأس", "You won the cup") if score > opponent else word("المنافس يتصدر الكأس", "Your rival leads the cup"), 23, GOLD)
	var right := column(1.4)
	label(right, I18n.t("grand") if tour == 6 else I18n.t("cup") + "  ·  " + BOOK.region_name(tour), 29)
	label(right, I18n.t("expert") + "  ·  " + I18n.t("fixed_perks"), 17, GOLD, true)
	label(right, word("جائزة الفوز بالكأس %d مرة واحدة مع طلاء البطولة", "Cup victory pays %d once and unlocks Champion paint") % (Career.CUP_PRIZE + tour * 75), 18, GOLD, true)
	var heat := Career.board_heat
	var j := Career.heat_job(tour, heat)
	var car: String = ["jeep", "buggy", "rally"][heat]
	var preview := PREVIEW.new()
	preview.setup(j, car)
	right.add_child(preview)
	label(right, "%s   ·   %d m   ·   %s" % [I18n.t(CARS.get_vehicle(car).name_key), j.length, I18n.t(j.weather)], 21, GOLD)
	label(right, word("مركبتان بتجهيز موحد على الطريق ذاته. الفوز يمنح ٣ نقاط والإنهاء في المركز الثاني يمنح نقطة. يُحتسب أفضل أداء لكل جولة.", "Both cars use the same stock equipment and course. A win earns three points, second place earns one. Your best result counts for each heat."), 20, MUTED, true)
	if Career.heat_open(tour, heat):
		action_button(right, I18n.t("dispatch"), launch.bind(j, tour, heat), true)
	else:
		label(right, word("أكمل البعثة الأخيرة لفتح البطولة الكبرى." , "Complete the final expedition to enter the grand championship.") if tour == 6 and not Career.tour_open(tour) else word("أكمل مسح المنطقة والجولة السابقة لفتح هذا السباق.", "Complete the regional survey and preceding heat to enter."), 19, GOLD, true)
	if not notice.is_empty(): label(right, notice, 19, GOLD)

func select_heat(n: int) -> void:
	Career.board_heat = n
	render()

func show_records() -> void:
	var left := column(0.8)
	var s := Career.data()
	label(left, I18n.t("records"), 26, GOLD)
	label(left, word("العقود المكتملة   %d / 36", "Contracts cleared   %d / 36") % s.records.size(), 22)
	label(left, word("أطول سلسلة نجاح   %d", "Longest clear streak   %d") % s.longest, 20, MUTED)
	label(left, word("محاولات غير مكتملة   %d", "Unfinished contracts   %d") % s.failures, 19, MUTED)
	label(left, I18n.t("skill_effect"), 17, MUTED, true)
	for skill in s.xp:
		label(left, "%s   ·   %s %d/%d   ·   XP %d" % [I18n.t(skill), I18n.t("rank"), Career.skill_level(skill), Career.MAX_SKILL_RANK, s.xp[skill]], 18)
	label(left, word("إنجازات التحدي %d  ·  أشباح محفوظة %d", "Challenge claims %d  ·  Saved ghosts %d") % [s.challenge_claims.size(), s.ghosts.size()], 17, GOLD, true)
	var right := column(1.4)
	label(right, word("السجلات الشخصية", "Personal records"), 26, GOLD)
	picker(right, region_labels(), Career.region, func(i: int) -> void: Career.region = i; render())
	for n in BOOK.KINDS.size():
		var j := BOOK.job(Career.region, n)
		var rec: Dictionary = s.records.get(j.id, {})
		label(right, j.title, 20)
		if rec.is_empty(): continue
		label(right, word("%d/5 نجوم   ·   %.1f ث   ·   وقود %.1f   ·   ضرر %.0f%%", "%d/5 stars   ·   %.1f s   ·   Fuel %.1f   ·   Damage %.0f%%") % [rec.stars, rec.time, rec.fuel, rec.damage], 17, MUTED)

func show_settings() -> void:
	var left := column(1)
	label(left, I18n.t("settings"), 26, GOLD)
	button(left, I18n.t("language"), I18n.toggle_language)
	label(left, I18n.t("assistance"), 20)
	var s := Career.data()
	var modes := ["standard", "professional", "expert"]
	picker(left, modes.map(func(mode): return I18n.t(mode)), modes.find(s.assistance), func(i: int) -> void:
		var previous := str(s.assistance)
		s.assistance = modes[i]
		if not SaveManager.save_game(): s.assistance = previous
		render())
	label(left, I18n.t("difficulty_desc"), 18, MUTED, true)
	for mode in modes:
		label(left, "%s  ·  %s +%d%%  ·  %s +%d%%  ·  %s %d" % [I18n.t(mode), I18n.t("base_fee"), roundi((Career.difficulty_reward_multiplier(mode) - 1) * 100), I18n.t("careful"), roundi((DIFFICULTY.impact_multiplier(0, mode) - 1) * 100), I18n.t("rescue"), DIFFICULTY.rescue_limit(mode)], 17, MUTED, true)
	button(left, I18n.t("classic"), func() -> void: Career.return_to = "classic"; get_tree().change_scene_to_file("res://scenes/main_menu.tscn"))
	var right := column(1.4)
	label(right, word("التحكم", "Controls"), 26, GOLD)
	label(right, I18n.t("tap_hint"), 21, LIGHT, true)
	label(right, word("D أو السهم الأيمن للبنزين، وA أو السهم الأيسر للفرامل. أوقف الرحلة مؤقتاً بمفتاح P. زر الإصلاح يستهلك قطعة واحدة.", "D or Right accelerates. A or Left brakes. P pauses the drive. Field repair consumes one kit."), 20, MUTED, true)
	label(right, word("يد التحكم: A للبنزين، B للفرامل، والكتفان للميل.", "Controller: A for gas, B for brake, shoulder buttons to lean."), 20, MUTED, true)


func show_daily() -> void:
	var j := Career.daily_job()
	kit = Career.daily_kit(j)
	var left := column(0.9)
	label(left, I18n.t("daily"), 28, GOLD)
	label(left, Career.period_key(), 22)
	label(left, I18n.t("daily_local"), 18, MUTED, true)
	label(left, I18n.t("daily_loan"), 20, LIGHT, true)
	label(left, I18n.t("fixed_perks"), 17, MUTED, true)
	label(left, DIFFICULTY.label(), 22, GOLD)
	var claimed: bool = bool(Career.data().daily_claims.has(str(j.daily_key)))
	label(left, I18n.t("daily_claimed" if claimed else "daily_available"), 18, GOLD, true)
	var best: Dictionary = Career.data().daily_best.get(str(j.daily_key) + "/" + str(Career.data().assistance), {})
	if not best.is_empty(): label(left, word("أفضل زمن محلي %.1f ث", "Local best %.1f s") % float(best.time), 22)
	var right := column(1.4)
	label(right, j.title, 28)
	var preview := PREVIEW.new()
	preview.setup(j, str(kit.vehicle))
	right.add_child(preview)
	label(right, BOOK.goal(j), 19, LIGHT, true)
	label(right, BOOK.optional_goals(j), 17, MUTED, true)
	label(right, I18n.t(HAZARDS.name_key(int(j.region))), 19, GOLD, true)
	label(right, word("جائزة اليوم حتى %d  ·  إعارة مجانية", "Today’s prize up to %d  ·  Free loan") % (roundi(float(j.reward) * Career.difficulty_reward_multiplier(str(Career.data().assistance))) + 60), 21, GOLD, true)
	action_button(right, I18n.t("dispatch"), launch.bind(j, -1, 0), true).name = "DailyDispatch"
	if not notice.is_empty(): label(right, notice, 18, GOLD, true)

func show_estimate(parent: VBoxContainer, j: Dictionary, q: Dictionary) -> void:
	var rank := Career.skill_level(Career.skill_for_job(j))
	label(parent, "%s %d/%d  ·  %s %d" % [I18n.t("rank"), rank, Career.MAX_SKILL_RANK, word("خصم تجهيز", "Outfit discount"), int(q.skill_discount) + int(q.streak_discount)], 17, MUTED, true)
	var multiplier := Career.difficulty_reward_multiplier(str(Career.data().assistance))
	var premium := roundi(float(j.reward) * (multiplier - 1.0))
	label(parent, word("مكافأة صعوبة حتى +%d  ·  أول مختصر ناجح +%d", "Difficulty premium up to +%d  ·  First successful shortcut +%d") % [premium, roundi(float(j.reward) * Career.ROUTE_BONUS_RATE) if j.kind != "race" else 0], 18, GOLD, true)
	var course := preload("res://scripts/survival_course.gd").new(BOOK.road(j), int(j.seed))
	var tank := CARS.tuned_stat(CARS.get_vehicle(str(kit.vehicle)), "tank", SaveManager.get_level("tank", str(kit.vehicle)))
	var expected := course.next_station(0) * (0.18 + int(j.region) * 0.009) * DIFFICULTY.fuel_multiplier(int(j.region))
	expected *= 1.0 + minf(0.35, float(q.cargo) / 1800.0)
	var allowance := tank * float(kit.fill) / 100.0
	label(parent, word("تقدير لأول إمداد: %.0f–%.0f وقود  ·  البداية %.0f", "Estimate to first cache: %.0f–%.0f fuel  ·  Starting %.0f") % [expected * 0.8, expected * 1.25, allowance], 17, GOLD if expected * 1.25 > allowance else MUTED, true)
	label(parent, word("الوقت التقريبي %d–%d ث  ·  حمولة معدات ووقود %.0f كجم", "Approximate time %d–%d s  ·  Equipment and fuel %.0f kg") % [roundi(float(j.clock) * 0.8), roundi(float(j.clock) * 1.2), float(q.load)], 17, MUTED, true)
	label(parent, I18n.t("reward_once"), 16, MUTED, true)
