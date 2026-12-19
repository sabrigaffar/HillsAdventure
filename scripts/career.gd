extends Node
const BOOK := preload("res://scripts/contracts.gd")
const CARS := preload("res://scripts/vehicle_data.gd")
const RIG_COST := {"scout": 0, "freight": 12, "winch": 20, "climb": 12, "sport": 14}
const RIG_KG := {"scout": 18, "freight": 45, "winch": 75, "climb": 52, "sport": 10}
const HEATS := 3
const XP_PER_RANK := 8
const MAX_SKILL_RANK := 5
const RECORD_TIME_STEP := 0.25
const RECORD_FUEL_STEP := 0.5
const RECORD_DAMAGE_STEP := 1.0
const ROUTE_BONUS_RATE := 0.35
const DAILY_BASE_REWARD := 180
const CUP_PRIZE := 300
const GHOST_SAMPLE_INTERVAL := 0.20
const GHOST_MAX_SAMPLES := 1800
const GHOST_MAX_RECORDS := 24
const PERMITS := {"buggy": [0, 0], "pickup": [0, 1], "tractor": [0, 2], "rally": [0, 4], "crawler": [2, 0]}

var region := 0
var slot := 0
var page := "contracts"
var board_heat := 0
var selected_tour := 0
var last_result := {}
var return_to := "career"

func _ready() -> void:
	var s := data()
	for action in ["gas", "brake", "lean_left", "lean_right", "pause_game"]:
		var event := InputEventJoypadButton.new()
		event.button_index = {"gas": JOY_BUTTON_A, "brake": JOY_BUTTON_B, "lean_left": JOY_BUTTON_LEFT_SHOULDER, "lean_right": JOY_BUTTON_RIGHT_SHOULDER, "pause_game": JOY_BUTTON_START}[action]
		InputMap.action_add_event(action, event)
	select_next()

func data() -> Dictionary:
	var s := SaveManager.career
	var defaults := {"rep": 0, "records": {}, "damage": {}, "xp": {}, "tours": {}, "active": {},
		"daily_claims": {}, "daily_best": {}, "route_claims": {}, "challenge_claims": {}, "difficulty_claims": {},
		"cup_prizes": {}, "streak_rewards": {}, "ghosts": {}, "owned_cosmetics": ["stock"],
		"selected_cosmetic": "stock", "streak": 0, "longest": 0, "serial": 0, "failures": 0,
		"assistance": "standard"}
	for key in defaults:
		if not s.has(key): s[key] = defaults[key].duplicate(true) if defaults[key] is Dictionary else defaults[key]
	for key in ["records", "damage", "xp", "tours", "active", "daily_claims", "daily_best", "route_claims", "challenge_claims", "difficulty_claims", "cup_prizes", "streak_rewards", "ghosts"]:
		if not (s.get(key, {}) is Dictionary): s[key] = {}
	if not (s.get("owned_cosmetics", []) is Array): s.owned_cosmetics = ["stock"]
	if not s.owned_cosmetics.has("stock"): s.owned_cosmetics.push_front("stock")
	if str(s.selected_cosmetic) not in s.owned_cosmetics: s.selected_cosmetic = "stock"
	return s

func skill_for_job(j: Dictionary) -> String:
	if j.get("kind", "") != "technical":
		return str(j.get("kind", "general"))
	return ["economy", "sand", "climb", "mud", "ice", "climb"][clampi(int(j.get("region", 0)), 0, 5)]

func skill_level(skill: String) -> int:
	return clampi(int(data().xp.get(skill, 0)) / XP_PER_RANK, 0, MAX_SKILL_RANK)

func difficulty_reward_multiplier(selected: String) -> float:
	match selected:
		"professional": return 1.12
		"expert": return 1.24
		_: return 1.0

func period_key() -> String:
	return Time.get_date_string_from_system()

func daily_job() -> Dictionary:
	var key := period_key()
	var seed_value := absi(key.hash())
	var r := seed_value % BOOK.REGIONS.size()
	var n := (seed_value / 7) % BOOK.KINDS.size()
	var j := BOOK.job(r, n).duplicate(true)
	j.id = "daily_" + key
	j.seed += seed_value % 997
	j.reward = DAILY_BASE_REWARD + r * 24 + n * 12
	j.daily = true
	j.daily_key = key
	j.title = BOOK.tr_pair("تحدي اليوم  ·  " + j.title, "Daily challenge  ·  " + j.title)
	return j

func daily_kit(j: Dictionary) -> Dictionary:
	return {"vehicle": BOOK.recommended_car(j), "rig": BOOK.rig_for(j.slot), "tires": str(BOOK.REGIONS[j.region][6]),
		"fill": 100, "kits": 1, "cosmetic": str(data().selected_cosmetic)}

func cosmetic_catalog() -> Dictionary:
	return {"stock": {"cost": 0, "ar": "ألوان المصنع", "en": "Factory colors", "tint": Color.WHITE},
		"sunset": {"cost": 90, "ar": "غروب برتقالي", "en": "Sunset orange", "tint": Color("#e18c4e")},
		"oasis": {"cost": 120, "ar": "واحة فيروزية", "en": "Oasis teal", "tint": Color("#65c4b6")},
		"night": {"cost": 150, "ar": "ليل أزرق", "en": "Midnight blue", "tint": Color("#6e8fd2")},
		"ember": {"cost": 220, "ar": "شرارة حمراء", "en": "Ember red", "tint": Color("#d95d58")},
		"veteran": {"cost": -1, "ar": "شارة المخضرم", "en": "Veteran stripes", "tint": Color("#a4c66a")},
		"champion": {"cost": -1, "ar": "ذهب البطولة", "en": "Champion gold", "tint": Color("#edc65d")}}

func cosmetic_owned(id: String) -> bool:
	return data().owned_cosmetics.has(id)

func cosmetic_label(id: String) -> String:
	var item: Dictionary = cosmetic_catalog().get(id, cosmetic_catalog().stock)
	return BOOK.tr_pair(str(item.ar), str(item.en))

func buy_cosmetic(id: String) -> bool:
	var item: Dictionary = cosmetic_catalog().get(id, {})
	if item.is_empty() or cosmetic_owned(id): return false
	var cost := int(item.cost)
	if cost < 0 or SaveManager.coins < cost: return false
	var old := SaveManager.coins
	SaveManager.coins -= cost
	data().owned_cosmetics.append(id)
	if SaveManager.save_game(): return true
	SaveManager.coins = old
	data().owned_cosmetics.erase(id)
	return false

func select_cosmetic(id: String) -> bool:
	if not cosmetic_owned(id): return false
	var previous := str(data().selected_cosmetic)
	data().selected_cosmetic = id
	if SaveManager.save_game(): return true
	data().selected_cosmetic = previous
	return false

func personal_ghost(key: String) -> Array:
	var value: Dictionary = data().ghosts.get(key, {})
	return value.get("trace", []).duplicate(true)

func done(r: int, n: int) -> bool:
	return data().records.has(BOOK.job(r, n).id)

func region_open(r: int) -> bool:
	if r < 0 or r >= BOOK.REGIONS.size(): return false
	if r == 0: return true
	return done(r - 1, 5) and data().rep >= 14 * r

func unlocked(r: int, n: int) -> bool:
	if not region_open(r) or n < 0 or n >= BOOK.KINDS.size(): return false
	match n:
		0: return true
		1, 2: return done(r, 0)
		3, 4: return done(r, 1) or done(r, 2)
	return done(r, 0) and done(r, 1) and done(r, 2) and (done(r, 3) or done(r, 4)) and data().rep >= 14 * r + 9

func lock_reason(r: int, n: int) -> String:
	if not region_open(r):
		return BOOK.tr_pair("يتطلب إنهاء بعثة المنطقة السابقة وسمعة %d.", "Finish the previous regional expedition and earn %d reputation.") % (14 * r)
	match n:
		1, 2: return BOOK.tr_pair("أكمل عقد الاستكشاف أولاً.", "Complete the survey contract first.")
		3, 4: return BOOK.tr_pair("أكمل النقل أو الإنقاذ أولاً.", "Complete freight or rescue first.")
	return BOOK.tr_pair("أكمل المسح والنقل والإنقاذ، ثم الاختبار أو السباق. السمعة المطلوبة %d.", "Complete survey, freight and rescue, then the technical test or race. Required reputation %d.") % (14 * r + 9)

func select_next() -> void:
	var highest := 0
	for r in BOOK.REGIONS.size():
		if region_open(r): highest = r
	region = highest
	slot = 5
	for n in BOOK.KINDS.size():
		if unlocked(region, n) and not done(region, n):
			slot = n
			break

func defaults(j: Dictionary) -> Dictionary:
	var car := SaveManager.selected_vehicle
	return {"vehicle": car, "rig": BOOK.rig_for(j.slot), "tires": "all", "fill": 55, "kits": 0,
		"cosmetic": str(data().selected_cosmetic)}

func quote(j: Dictionary, kit: Dictionary) -> Dictionary:
	var car := str(kit.get("vehicle", ""))
	var rig := str(kit.get("rig", ""))
	var tires := str(kit.get("tires", ""))
	var fill := int(kit.get("fill", 0))
	var kits := int(kit.get("kits", -1))
	if car not in BOOK.CAPACITY or rig not in BOOK.RIGS or tires not in BOOK.TIRES or fill not in [55, 80, 100] or kits < 0 or kits > 2:
		return {"ok": false, "reason": "kit_invalid"}
	if j.kind in ["rescue", "finale"] and rig != "winch":
		return {"ok": false, "reason": "need_winch"}
	var raw_price := int(RIG_COST[rig]) + (10 if tires != "all" else 0) + (fill - 55) / 5 + kits * 14
	# The dispatcher loans the mandatory winch and the basic tank allowance, even after a failure.
	if rig == "winch" and j.kind in ["rescue", "finale"]: raw_price -= int(RIG_COST.winch)
	var skill_discount := mini(raw_price, skill_level(skill_for_job(j)) * 2)
	var streak_discount := mini(raw_price - skill_discount, 3 if int(data().streak) >= 3 else 0)
	var price := maxi(0, raw_price - skill_discount - streak_discount)
	var cargo := int(j.kg) if j.kind in ["freight", "finale"] else 0
	var capacity := int(BOOK.CAPACITY[car]) + (210 if rig == "freight" else 0)
	var tank := CARS.tuned_stat(CARS.get_vehicle(car), "tank", 0 if bool(j.get("daily", false)) else SaveManager.get_level("tank", car))
	var load_kg := float(RIG_KG[rig]) + tank * fill / 100.0 * 0.45 + kits * 12.0
	return {"ok": true, "cost": price, "cargo": cargo, "capacity": capacity, "load": load_kg,
		"skill_discount": skill_discount, "streak_discount": streak_discount,
		"risk_bonus": int(j.get("risk_bonus", 0)),
		"overload": maxf(0.0, (cargo - capacity) / float(capacity))}

func tour_open(tour: int) -> bool:
	if tour == 6: return done(5, 5)
	return tour >= 0 and region_open(tour) and done(tour, 0)

func vehicle_permit(car: String) -> bool:
	if SaveManager.owns_vehicle(car): return true
	var permit: Array = PERMITS.get(car, [])
	return not permit.is_empty() and done(permit[0], permit[1])

func permit_job(car: String) -> String:
	var permit: Array = PERMITS.get(car, [])
	return BOOK.job(permit[0], permit[1]).title if not permit.is_empty() else ""

func heat_open(tour: int, heat: int) -> bool:
	if not tour_open(tour) or heat < 0 or heat >= HEATS: return false
	return heat == 0 or data().tours.has("%d_%d" % [tour, heat - 1])

func heat_job(tour: int, heat: int) -> Dictionary:
	var r: int = [2, 4, 5][heat] if tour == 6 else tour
	var j := BOOK.job(r, 4)
	j.seed += (heat + 1) * 2017
	j.length += heat * 28
	j.short = j.length
	j.weather = ["clear", "mist", "rain"][heat]
	return j

func start(j: Dictionary, kit: Dictionary, tour: int = -1, heat: int = 0) -> bool:
	var s := data()
	if not s.active.is_empty() or j.is_empty(): return false
	var daily := bool(j.get("daily", false))
	if tour >= 0:
		if not heat_open(tour, heat): return false
		j = heat_job(tour, heat)
		kit = {"vehicle": ["jeep", "buggy", "rally"][heat], "rig": "sport", "tires": "all", "fill": 100, "kits": 0, "cosmetic": str(s.selected_cosmetic)}
	elif daily:
		j = daily_job()
		kit = daily_kit(j)
	else:
		if not unlocked(j.region, j.slot) or not SaveManager.owns_vehicle(kit.get("vehicle", "")): return false
		j = BOOK.job(j.region, j.slot)
	var q := quote(j, kit)
	if not q.ok: return false
	var fee: int = 0 if tour >= 0 or daily else q.cost
	if SaveManager.coins < fee: return false
	var old := s.duplicate(true)
	var former_coins := SaveManager.coins
	s.serial += 1
	var wear := float(s.damage.get(kit.vehicle, 0.0)) if tour < 0 and not daily else 0.0
	kit = kit.duplicate(true)
	kit.ghost_wear = roundi(wear)
	if not cosmetic_owned(str(kit.get("cosmetic", "stock"))): kit.cosmetic = "stock"
	s.active = {"token": str(s.serial), "pid": OS.get_process_id(), "region": j.region, "slot": j.slot, "tour": tour, "heat": heat,
		"daily": daily, "daily_key": str(j.get("daily_key", "")), "job": j.duplicate(true),
		"skill_rank": 0 if tour >= 0 or daily else skill_level(skill_for_job(j)),
		"kit": kit.duplicate(true), "cost": fee, "start_damage": wear,
		"risk_bonus": int(q.get("risk_bonus", 0)),
		"assistance": "expert" if tour >= 0 else (str(s.assistance) if str(s.assistance) in ["standard", "professional", "expert"] else "standard")}
	SaveManager.coins -= fee
	if not SaveManager.save_game():
		SaveManager.career = old
		SaveManager.coins = former_coins
		return false
	return_to = "career"
	last_result = {}
	return true

func active_job() -> Dictionary:
	var a: Dictionary = data().active
	if a.is_empty(): return {}
	if bool(a.get("daily", false)) and a.get("job", {}) is Dictionary and not a.job.is_empty(): return a.job.duplicate(true)
	return heat_job(a.tour, a.heat) if a.tour >= 0 else BOOK.job(a.region, a.slot)

func resume_contract() -> bool:
	var s := data()
	if s.active.is_empty(): return false
	var previous := s.duplicate(true)
	s.serial += 1
	s.active.token = str(s.serial)
	s.active.pid = OS.get_process_id()
	if not SaveManager.save_game():
		SaveManager.career = previous
		return false
	return_to = "career"
	return true

func finish(token: String, passed: bool, stats: Dictionary, reason: String) -> Dictionary:
	var s := data()
	var a: Dictionary = s.active
	if a.is_empty() or str(a.token) != token: return {}
	var old := s.duplicate(true)
	var former_coins := SaveManager.coins
	var j := active_job()
	var damage := clampf(float(stats.get("damage", a.start_damage)), 0, 100)
	var stars := 0
	var pay := 0
	var fame := 0
	var xp_gain := 0
	var record_breaks := 0
	var streak_bonus := 0
	var mastery_bonus := 0
	var route_bonus := 0
	var challenge_bonus := 0
	var difficulty_bonus := 0
	var cup_bonus := 0
	var milestone_bonus := 0
	var repair_cost := 0
	var time := maxf(0.0, float(stats.get("time", 0)))
	var used := maxf(0.0, float(stats.get("fuel", 0)))
	var added_damage := maxf(0.0, float(stats.get("damage_taken", maxf(0, damage - float(a.start_damage)))))
	var clean := int(stats.get("rescues", 0)) == 0 and int(stats.get("flips", 0)) == 0
	var secondary := [time <= float(j.clock), added_damage <= 12,
		used <= BOOK.fuel_limit(j), clean]
	var is_daily := bool(a.get("daily", false))
	var progression_run := false
	if a.tour >= 0:
		if reason in ["finish", "opponent"]:
			var key := "%d_%d" % [a.tour, a.heat]
			var previous: Dictionary = s.tours.get(key, {})
			var points := 3 if passed else 1
			pay = 40 * maxi(0, points - int(previous.get("points", 0)))
			s.tours[key] = {"points": maxi(points, int(previous.get("points", 0))),
				"time": minf(time, float(previous.get("time", INF))), "fuel": minf(used, float(previous.get("fuel", INF))),
				"damage": minf(damage, float(previous.get("damage", INF)))}
			var total := 0
			var completed := true
			for h in HEATS:
				var heat_record: Dictionary = s.tours.get("%d_%d" % [a.tour, h], {})
				completed = completed and not heat_record.is_empty()
				total += int(heat_record.get("points", 0))
			if completed and total > HEATS * 2 and not s.cup_prizes.has(str(a.tour)):
				cup_bonus = CUP_PRIZE + int(a.tour) * 75
				pay += cup_bonus
				s.cup_prizes[str(a.tour)] = true
				if not s.owned_cosmetics.has("champion"): s.owned_cosmetics.append("champion")
	elif passed and is_daily:
		stars = 1 + secondary.count(true)
		var daily_key := str(a.get("daily_key", j.id))
		var daily_record_key := daily_key + "/" + str(a.assistance)
		var best: Dictionary = s.daily_best.get(daily_record_key, {})
		progression_run = not s.daily_claims.has(daily_key)
		if progression_run:
			pay = roundi(float(j.reward) * difficulty_reward_multiplier(str(a.assistance))) + stars * 12
			s.daily_claims[daily_key] = true
			xp_gain = stars
			s.xp[skill_for_job(j)] = int(s.xp.get(skill_for_job(j), 0)) + xp_gain
			s.streak += 1
			s.longest = maxi(int(s.longest), int(s.streak))
		s.daily_best[daily_record_key] = {"time": minf(time, float(best.get("time", INF))),
			"stars": maxi(stars, int(best.get("stars", 0))), "vehicle": str(a.kit.vehicle)}
	elif passed:
		stars = 1 + secondary.count(true)
		var record: Dictionary = s.records.get(j.id, {})
		var first_clear := record.is_empty()
		var old_stars := int(record.get("stars", 0))
		var improved := maxi(0, stars - old_stars)
		var old_time := float(record.get("time", INF))
		var old_fuel := float(record.get("fuel", INF))
		var old_damage := float(record.get("damage", INF))
		if not first_clear:
			if time > 0.0 and time < old_time - RECORD_TIME_STEP: record_breaks += 1
			if used < old_fuel - RECORD_FUEL_STEP: record_breaks += 1
			if added_damage < old_damage - RECORD_DAMAGE_STEP: record_breaks += 1
		progression_run = first_clear or improved > 0 or record_breaks > 0
		pay = (int(j.reward) + int(j.get("risk_bonus", 0))) if first_clear else 0
		pay += improved * 12 + record_breaks * 8
		if str(stats.get("route", "safe")) == "risk" and j.kind != "race" and not s.route_claims.has(j.id):
			route_bonus = roundi(float(j.reward) * ROUTE_BONUS_RATE)
			s.route_claims[j.id] = true
		var target_premium := roundi(float(j.reward) * (difficulty_reward_multiplier(str(a.assistance)) - 1.0))
		var previous_premium := int(s.difficulty_claims.get(j.id, 0))
		difficulty_bonus = maxi(0, target_premium - previous_premium)
		if difficulty_bonus > 0: s.difficulty_claims[j.id] = target_premium
		var optional_pass := [added_damage <= 5.0 and clean,
			float(stats.get("fuel_left", 0.0)) >= 25.0 and used <= BOOK.fuel_limit(j),
			BOOK.specialist_pass(j, stats)]
		for index in optional_pass.size():
			var claim := "%s_%d" % [j.id, index]
			if optional_pass[index] and not s.challenge_claims.has(claim):
				challenge_bonus += 24 + int(j.region) * 5
				s.challenge_claims[claim] = true
		progression_run = progression_run or route_bonus + difficulty_bonus + challenge_bonus > 0
		pay += route_bonus + difficulty_bonus + challenge_bonus
		if progression_run:
			mastery_bonus = skill_level(skill_for_job(j)) * 3
			streak_bonus = mini(24, int(s.streak) * 3)
			pay += mastery_bonus + streak_bonus
			fame = (4 if first_clear else 0) + improved
			xp_gain = stars if first_clear or improved > 0 else 1
			s.xp[skill_for_job(j)] = int(s.xp.get(skill_for_job(j), 0)) + xp_gain
			s.streak += 1
			s.longest = maxi(int(s.longest), int(s.streak))
		s.records[j.id] = {"stars": maxi(stars, old_stars), "time": minf(time, old_time),
			"fuel": minf(used, old_fuel), "damage": minf(added_damage, old_damage),
			"finishes": int(record.get("finishes", 0)) + 1,
			"record_breaks": int(record.get("record_breaks", 0)) + record_breaks}
		s.rep += fame
	else:
		s.failures += 1
		s.streak = 0
		repair_cost = mini(SaveManager.coins, 8 + 3 * int(j.region) + ceili(added_damage * 0.3))
	if progression_run:
		for threshold in [3, 5, 10, 20]:
			if int(s.streak) >= threshold and not s.streak_rewards.has(str(threshold)):
				milestone_bonus += threshold * 15
				s.streak_rewards[str(threshold)] = true
		if int(s.streak) >= 5 and not s.owned_cosmetics.has("veteran"): s.owned_cosmetics.append("veteran")
		pay += milestone_bonus
	if passed: _store_personal_ghost(j, a, stats, time)
	if a.tour < 0 and not is_daily: s.damage[a.kit.vehicle] = minf(damage, 65.0)
	SaveManager.coins += pay - repair_cost
	s.active = {}
	if not SaveManager.save_game():
		SaveManager.career = old
		SaveManager.coins = former_coins
		return {}
	last_result = {"passed": passed, "stars": stars, "reward": pay, "rep": fame, "fee": repair_cost,
		"record_breaks": record_breaks, "xp_gain": xp_gain, "skill": skill_for_job(j), "rank": skill_level(skill_for_job(j)),
		"streak_bonus": streak_bonus, "mastery_bonus": mastery_bonus,
		"route_bonus": route_bonus, "challenge_bonus": challenge_bonus, "difficulty_bonus": difficulty_bonus,
		"cup_bonus": cup_bonus, "milestone_bonus": milestone_bonus,
		"reason": reason, "secondary": secondary, "title": j.title, "tour": a.tour, "heat": a.heat, "daily": is_daily}
	return last_result

func ghost_key(j: Dictionary, kit: Dictionary, selected: String, route: String, fixed: bool = false, rank_override: int = -1) -> String:
	var levels := PackedStringArray()
	for key in SaveManager.UPGRADE_COSTS:
		levels.append(str(0 if fixed else SaveManager.get_level(key, str(kit.vehicle))))
	var rank := rank_override if rank_override >= 0 else skill_level(skill_for_job(j))
	return "%s/%d/%s/%s/%s/%s/%s/%s/%s/%s/%d/%d" % [j.id, j.seed, str(kit.vehicle), selected, route,
		str(kit.rig), str(kit.tires), str(kit.fill), str(kit.kits), "".join(levels), 0 if fixed else rank, int(kit.get("ghost_wear", 0))]

func _store_personal_ghost(j: Dictionary, a: Dictionary, stats: Dictionary, time: float) -> void:
	var trace = stats.get("trace", [])
	if not (trace is Array) or trace.size() < 2 or trace.size() > GHOST_MAX_SAMPLES or time <= 0: return
	var previous_t := -1.0
	for sample in trace:
		if not (sample is Array) or sample.size() != 6: return
		for number in sample:
			if not (number is float or number is int) or not is_finite(float(number)): return
		if float(sample[0]) <= previous_t: return
		previous_t = float(sample[0])
	if absf(previous_t - time) > 0.30: return
	var route := str(stats.get("route", "safe"))
	var key := ghost_key(j, a.kit, str(a.assistance), route, int(a.tour) >= 0 or bool(a.get("daily", false)), int(a.get("skill_rank", 0)))
	var ghosts: Dictionary = data().ghosts
	var previous: Dictionary = ghosts.get(key, {})
	if time >= float(previous.get("time", INF)): return
	ghosts[key] = {"time": time, "trace": trace.duplicate(true)}
	while ghosts.size() > GHOST_MAX_RECORDS: ghosts.erase(ghosts.keys()[0])

func repair_vehicle(car: String) -> bool:
	var s := data()
	var wear := float(s.damage.get(car, 0))
	var charge := ceili(wear * 1.2)
	if wear <= 0 or not SaveManager.owns_vehicle(car) or SaveManager.coins < charge: return false
	SaveManager.coins -= charge
	s.damage[car] = 0.0
	if SaveManager.save_game(): return true
	SaveManager.coins += charge
	s.damage[car] = wear
	return false

