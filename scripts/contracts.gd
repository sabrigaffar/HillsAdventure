extends RefCounted
## Six authored roadbooks. Distances, loads and deadlines are shared by the briefing and the road.

const STAGES := preload("res://scripts/stage_data.gd")
const KINDS := ["survey", "freight", "rescue", "technical", "race", "finale"]
const RIGS := ["scout", "freight", "winch", "climb", "sport"]
const TIRES := ["all", "sand", "mud", "rock", "ice"]
const CAPACITY := {"jeep": 420, "buggy": 220, "pickup": 900, "tractor": 780, "rally": 270, "crawler": 560}
const REGIONS := [
	["valley", "وادي البداية", "Trailhead Valley", "تراب وتلال منخفضة", "Dirt and rolling hills", "jeep", "all"],
	["dunes", "بحر الكثبان", "Dune Sea", "رمال رخوة وقمم قصيرة", "Deep sand and sharp crests", "buggy", "sand"],
	["quarry", "المحجر الأسود", "Black Quarry", "ركام صخري ودرجات حادة", "Loose scree and rock steps", "crawler", "rock"],
	["marsh", "المستنقع الأخضر", "Green Marsh", "وحل ومجارٍ مائية", "Mud and water channels", "tractor", "mud"],
	["glacier", "المرتفعات الجليدية", "Ice Highlands", "جليد ومنعطفات مائلة", "Ice and banked turns", "rally", "ice"],
	["ledge", "حافة الوادي", "Canyon Rim", "حواف ضيقة وجسور متقطعة", "Narrow ledges and broken crossings", "crawler", "rock"],
]
# Local title, English title, long and short road lengths (m), cargo (kg), deadline (s), weather.
const BOOK := [
	[
		["علامات الوادي", "Mark the valley trail", 210, 175, 0, 40, "clear"],
		["مؤن المخيم", "Camp provisions", 245, 200, 140, 44, "clear"],
		["جيب عند البئر", "Jeep at the well", 270, 222, 170, 55, "mist"],
		["الخزان الأخير", "Last tank out", 285, 230, 0, 45, "clear"],
		["سباق البريد", "The mail run", 255, 207, 0, 38, "clear"],
		["تشغيل برج الاتصال", "Bring the relay online", 320, 257, 190, 62, "mist"],
	], [
		["آثار القافلة", "Caravan tracks", 295, 228, 0, 49, "clear"],
		["مياه الواحة", "Water for the oasis", 350, 277, 300, 60, "dust"],
		["سحب عربة الرمل", "Pull the sand buggy free", 325, 264, 235, 66, "clear"],
		["عبور قمة الهلال", "Over Crescent Dune", 310, 245, 0, 50, "dust"],
		["رالي السراب", "Mirage rally", 335, 260, 0, 48, "clear"],
		["قافلة الفجر", "The dawn convoy", 405, 325, 325, 79, "dust"],
	], [
		["مسح المصطبة", "Survey the upper bench", 345, 272, 0, 57, "clear"],
		["قطع الحفار", "Excavator spares", 405, 322, 460, 69, "clear"],
		["انتشال عربة المسح", "Recover the survey rig", 380, 305, 330, 74, "mist"],
		["صعود الدرج الحجري", "The stone staircase", 385, 310, 0, 64, "rain"],
		["كأس المحجر", "Quarry cup sprint", 365, 289, 0, 56, "clear"],
		["فتح ممر الكسارة", "Reopen the crusher pass", 465, 375, 395, 85, "rain"],
	], [
		["أعلام القصب", "Reed-bed markers", 395, 314, 0, 68, "mist"],
		["مضخات المصب", "Pumps for the outfall", 445, 357, 510, 78, "rain"],
		["نداء وسط الوحل", "Call from the mud flats", 420, 343, 390, 87, "rain"],
		["المجرى الضحل", "The shallow channel", 430, 335, 0, 66, "mist"],
		["دورة السد", "The levee sprint", 415, 328, 0, 63, "clear"],
		["إخلاء محطة الرصد", "Evacuate the field station", 505, 406, 430, 99, "rain"],
	], [
		["أوتاد خط الثلج", "Stake the snow line", 465, 370, 0, 78, "snow"],
		["أجهزة المرصد", "Observatory instruments", 500, 400, 300, 84, "mist"],
		["دورية تحت الجرف", "Patrol below the ice shelf", 485, 386, 365, 96, "snow"],
		["فرملة على الجليد", "The ice brake test", 470, 375, 0, 76, "snow"],
		["كأس الشفق", "Aurora sprint", 480, 383, 0, 74, "clear"],
		["إعادة وصل المرصد", "Reconnect the observatory", 560, 452, 370, 110, "snow"],
	], [
		["خريطة الجسور", "Chart the crossings", 520, 415, 0, 86, "mist"],
		["عوارض الجسر", "Bridge timbers", 555, 448, 610, 95, "clear"],
		["إنقاذ فريق الحافة", "Rescue the rim crew", 535, 432, 445, 106, "rain"],
		["المعبر الضيق", "The narrow crossing", 545, 435, 0, 86, "clear"],
		["سباق خط الأفق", "Skyline sprint", 530, 425, 0, 80, "clear"],
		["بعثة المنارة الأخيرة", "The last beacon expedition", 650, 525, 485, 122, "mist"],
	],
]
const DISPATCH := [
	[
		["مسؤول الاستكشاف ثبت ثلاث إشارات على طريق البئر. سجّل مواقعها ليخرج فريق التموين.", "The scout placed three beacons on the well road. Log their positions so the supply crew can leave."],
		["طباخ المخيم ينتظر الدقيق قبل وصول الفريق الليلي. الصناديق مثبتة خلف المقعد.", "The camp cook needs flour before the night crew arrives. The crates are behind your seat."],
		["أبلغت دورية المياه عن كسر في محور الجيب عند البئر. الورشة تنتظر عودته.", "The water patrol broke an axle by the well. The workshop is waiting for the jeep."],
		["يقيس المهندس الوقود اللازم لخط البريد؛ أمامك خزان تجريبي ومسار محدد.", "The engineer is budgeting fuel for the mail route. Run the measured course on its allowance."],
		["سائق البريد يعرف التلال جيداً. يريد قائد الفريق أسرع سائق لرحلة الفجر.", "The mail driver knows these hills. Operations needs the quicker driver for the dawn shift."],
		["من دون بطارية البرج يفقد الفريق الاتصال بالكثبان. أنزلها عند البرج وأعد عربة الفني.", "The crew needs the relay battery to reach the dunes. Drop it at the tower and tow the technician home."],
	], [
		["دفنت الرياح علامات القافلة. يتعقب الكشاف ثلاث قراءات خلف القمم.", "Wind buried the caravan trail. The scout needs three readings beyond the ridges."],
		["انقطع الإمداد عن الواحة. خزانات الماء ثقيلة وتأرجحها يضر الحوامل.", "The oasis supply line is down. The heavy water tanks put their mounts under stress."],
		["غرست عجلات الدليل في الرمل الرخو عند السفح. اقترب منه من طريق ثابت.", "The guide sank into soft sand at the foot of a dune. Reach him on firm ground."],
		["تحتاج القافلة مساراً فوق قمة الهلال تستطيع العربات قطعه وهي قائمة.", "The caravan needs an upright crossing over Crescent Dune before its wagons can follow."],
		["دليل الرمال يتحداك على الطريق المعلّم بين سرابين. السباق على المسار نفسه.", "The dune guide challenges you between two mirages on a marked course."],
		["قافلة الفجر تنتظر المضخة في الواحة وعربة الدليل خلف الكثيب الأخير.", "The dawn convoy needs the pump at the oasis and its guide recovered beyond the last dune."],
	], [
		["غيّر انهيار صغير مداخل المحجر. امسح المصاطب قبل إرسال الحفار.", "A rockfall shifted the quarry entrance. Survey the benches before the excavator goes in."],
		["توقّف الحفار. نقل المسننات فوق الصخور أسرع طريق لإعادة العمل.", "The excavator is down. Carry the replacement gears over the rock steps."],
		["فقدت عربة المسح قدرتها على الدفع أسفل المصطبة. أعِدها إلى منصة الصيانة.", "The survey rig lost drive under a rock bench. Recover it to the service pad."],
		["يريد المهندس فحص التعليق بعد الدرج الحجري. احمِ الهيكل عند الهبوط.", "The engineer will inspect the suspension after the stone steps. Keep landings clean."],
		["رسام طرق المحجر يقود ضدك على خط العربات القديم.", "The quarry route engineer is racing you along the old haul road."],
		["سلّم قطع الكسارة عند الغربال ثم أخرج عربة التركيب من ممر الصخور.", "Deliver the crusher parts at the screen, then tow the fitting crew out of the pass."],
	], [
		["ارتفع الماء ليلاً. تتبع أعلام القصب لتحديد الطريق الصالح للمضخات.", "Water rose overnight. Follow the reed flags to chart a route for the pumps."],
		["تحتاج بلدة المصب إلى مضخة التصريف قبل المطر التالي.", "The settlement downstream needs its drainage pump before the next rain."],
		["أرسلت الدورية آخر موقع لها من حوض الوحل. خذ الونش إلى نقطة النداء.", "The patrol's last call came from the mud basin. Bring the winch to their marker."],
		["نافذة العبور قصيرة بين دفعتين من الماء. اختبر المجرى قبل انغلاقه.", "There is a short window between surges. Test the channel before it closes."],
		["سائق الدورية يعرف أين ينتهي الطين الصلب. تسابقا على امتداد السد.", "The patrol driver knows where the firm mud ends. Race along the levee."],
		["محطة الرصد تُخلى قبل الفيضان. سلّم أدوات الفصل ثم اسحب عربة المراقبين.", "The field station is evacuating. Deliver the isolation tools and recover the observers' rig."],
	], [
		["غطى الثلج أعلام الصيف. سجّل أوتاد خط الثلج الثلاثة للبعثة التالية.", "Snow buried the summer flags. Log the three snow-line stakes for the next expedition."],
		["عدسات المرصد مثبتة في صناديق حساسة للصدمات. أبقِ الحمولة سليمة.", "The observatory lenses are packed in shock-sensitive cases. Keep them intact."],
		["دورية الطقس معطلة تحت الجرف. تحتاج سيارة السحب إلى تماسك على الجليد.", "The weather patrol is stranded below the shelf. The tow rig needs grip on ice."],
		["سيراجع المهندس الهيكل عند نهاية منحدرات الجليد لتحديد مسار النزول.", "The engineer will inspect the chassis after the icy descents before clearing the route."],
		["سائق المرتفعات حجز الطريق قبل عودة الثلوج. انطلقا من العلامة نفسها.", "The highland driver secured the course before the snow returns. Start from the same marker."],
		["هات وحدة الطاقة إلى المرصد ثم اسحب سيارة الفنيين إلى طريق العودة.", "Get the power unit to the observatory, then tow the technicians to the return road."],
	], [
		["انقطعت بعض ألواح الجسور. سجّل نقاط العبور قبل وصول شاحنة الأخشاب.", "Some bridge planks are missing. Mark the crossings before the timber truck arrives."],
		["الجسر التالي يحتاج عوارض كاملة الطول. راقب وزنها عند حواف الوادي.", "The next bridge needs full-length timbers. Mind their weight on the exposed rim."],
		["فريق الحافة عالق بعد آخر معبر. مدّ الكابل واحفظ للعربة مكاناً على الطريق.", "The rim crew is stranded beyond the crossing. Attach the cable and leave the rig road space."],
		["عاين قائد الفريق المعبر سيراً. دورك إثبات إمكانية قطعه على العجلات.", "Operations inspected the crossing on foot. Prove it can be driven upright."],
		["دعاك قائد الحافة إلى سباق خط الأفق قبل انطلاق بعثة المنارة.", "The rim captain calls for a skyline sprint before the beacon expedition leaves."],
		["سلّم مولد المنارة وأعد آخر عربة للفريق عبر الجسور. بعدها يفتح سجل البطولة الكبرى.", "Deliver the beacon generator and recover the last crew vehicle across the bridges to qualify for the grand championship."],
	],
]

static func tr_pair(ar: String, en: String) -> String:
	return ar if I18n.lang == "ar" else en

static func region_name(region: int) -> String:
	return tr_pair(REGIONS[region][1], REGIONS[region][2])

static func job(region: int, slot: int) -> Dictionary:
	if region < 0 or region >= BOOK.size() or slot < 0 or slot >= KINDS.size():
		return {}
	var row: Array = BOOK[region][slot]
	# Higher regions and multi-step jobs carry a small visible risk premium.
	# The premium is paid once on first completion and does not inflate replays.
	var risk_bonus := 4 + region * 3
	if KINDS[slot] in ["rescue", "finale"]:
		risk_bonus += 4
	if row[6] != "clear":
		risk_bonus += 2
	return {"id": "%s_%s" % [REGIONS[region][0], KINDS[slot]], "region": region, "slot": slot,
		"kind": KINDS[slot], "title": tr_pair(row[0], row[1]), "length": row[2], "short": row[3],
		"kg": row[4], "clock": row[5], "weather": row[6], "seed": 45161 + 137 * region + 29 * slot,
		"reward": 160 + region * 70 + slot * 36, "risk_bonus": risk_bonus,
		"brief": tr_pair(DISPATCH[region][slot][0], DISPATCH[region][slot][1])}

static func road(j: Dictionary) -> Dictionary:
	var id: String = REGIONS[j.region][0]
	var spec := STAGES.get_stage("hills" if id == "valley" else id).duplicate(true)
	spec.merge({"id": id, "rank": j.region + 1, "amp": 74.0 if id == "valley" else spec.amp,
		"length_m": j.length, "short_m": j.short, "seed": j.seed, "contract": true}, true)
	return spec

static func rig_for(slot: int) -> String:
	return ["scout", "freight", "winch", "climb", "sport", "winch"][slot]

static func rig_note(rig: String) -> String:
	match rig:
		"scout": return tr_pair("خريطة الاستطلاع تكشف طول المختصر قبل الانطلاق.", "Survey maps reveal shortcut length before departure.")
		"freight": return tr_pair("حمالة النقل تضيف 210 كجم للسعة وتحمي الصناديق من الصدمات.", "The freight rack adds 210 kg of capacity and cushions the crates.")
		"winch": return tr_pair("الونش يربط المركبة العالقة بكابل سحب. يوفره الفريق لعقود الإنقاذ.", "The winch connects the stranded rig by cable. Dispatch supplies it for recovery jobs.")
		"climb": return tr_pair("تروس التسلق تزيد العزم على الصعود وتخفض السرعة القصوى.", "Climbing gears add low-speed torque and reduce top speed.")
	return tr_pair("تجهيز السباق يرفع السرعة القصوى وقوة الفرملة.", "The racing setup increases top speed and braking force.")

static func goal(j: Dictionary) -> String:
	match j.kind:
		"survey": return tr_pair("سجّل إشارات المسح الثلاث ثم اعبر خط الوصول.", "Log three survey markers and reach the finish.")
		"freight": return tr_pair("سلّم %d كجم بسلامة لا تقل عن 55%%. يوجد فحص اختياري للأربطة في منتصف الطريق.", "Deliver %d kg with at least 55%% integrity. An optional cargo inspection is available midway.") % j.kg
		"rescue": return tr_pair("اربط المركبة عند علامة الإنقاذ واسحبها إلى النهاية.", "Attach the stranded vehicle at the rescue post and tow it to the finish.")
		"race": return tr_pair("اسبق المنافس على الطريق الموحد.", "Beat your opponent on the common course.")
		"finale": return tr_pair("أنزل الشحنة أولًا، ثم اربط الونش وأكمل السحب. فحص الكابل الأخير اختياري.", "Unload supplies, hook up the winch and finish the tow. The final cable inspection is optional.")
	var prefix := tr_pair("اعبر بوابتي التوقيت. ", "Pass both timing gates. ")
	match int(j.region):
		0: return prefix + tr_pair("أكمل باستهلاك لا يزيد عن %d وقود.", "Finish using at most %d units of fuel.") % fuel_limit(j)
		1, 5: return prefix + tr_pair("اعبر النهاية دون انقلاب.", "Cross the finish without rolling over.")
		2, 4: return prefix + tr_pair("الضرر الجديد لا يزيد عن 22%.", "Finish with at most 22% new damage.")
	return prefix + tr_pair("اعبر المجرى خلال %d ثانية دون إنقاذ.", "Cross the channel in %d seconds without recovery.") % j.clock

static func fuel_limit(j: Dictionary) -> int:
	return ceili(float(j.length) * 0.245)

static func optional_goals(j: Dictionary) -> String:
	return tr_pair("أهداف النجوم الإضافية  ·  زمن %d ث  ·  وقود %d  ·  ضرر جديد حتى 12%%  ·  دون انقلاب أو إنقاذ.",
		"Bonus stars  ·  Time %d s  ·  Fuel %d  ·  Up to 12%% new damage  ·  No rollovers or recovery.") % [j.clock, fuel_limit(j)]

static func checkpoint_fractions(kind: String) -> Array:
	match kind:
		"survey": return [0.36, 0.62, 0.83]
		"freight": return [0.50]
		"rescue": return [0.53]
		"technical": return [0.38, 0.72]
		"finale": return [0.32, 0.61, 0.82]
	return []

static func recommended_car(j: Dictionary) -> String:
	if j.kind == "freight": return "pickup"
	if j.kind == "rescue": return "tractor"
	if j.kind == "race": return "rally"
	return REGIONS[j.region][5]


static func specialist_pass(j: Dictionary, stats: Dictionary) -> bool:
	if int(stats.get("rescues", 0)) > 0: return false
	match str(j.kind):
		"survey": return int(stats.get("visited", 0)) >= 3 and float(stats.get("time", INF)) <= float(j.clock)
		"freight": return float(stats.get("cargo_health", 0.0)) >= 90.0
		"rescue": return bool(stats.get("towing", false)) and float(stats.get("tow_peak", INF)) <= 230.0
		"technical": return int(stats.get("visited", 0)) >= 2 and float(stats.get("damage_taken", INF)) <= 8.0
		"race": return float(stats.get("race_gap", -INF)) >= 8.0
		"finale": return bool(stats.get("secured", false)) and float(stats.get("delivery_health", 0.0)) >= 80.0
	return false

static func challenge_brief(j: Dictionary) -> String:
	var specialty := ""
	match str(j.kind):
		"survey": specialty = tr_pair("سجل الإشارات ضمن الزمن", "Log all beacons within the deadline")
		"freight": specialty = tr_pair("سلامة شحنة 90% أو أكثر", "Cargo integrity of at least 90%")
		"rescue": specialty = tr_pair("حافظ على امتداد الكابل دون 230 بكسل", "Keep cable span at or below 230 px")
		"technical": specialty = tr_pair("اعبر بوابتي التوقيت بضرر حتى 8%", "Pass both timing gates with at most 8% damage")
		"race": specialty = tr_pair("فز بفارق 8 أمتار", "Win by at least 8 metres")
		"finale": specialty = tr_pair("حمولة 80% مع فحص الكابل", "Deliver 80% cargo and inspect the cable")
	return tr_pair("تحديات إضافية: ضرر حتى 5% دون إنقاذ؛ احتياطي وقود 25% مع تحقيق حد الاستهلاك؛ ",
		"Extra challenges: at most 5% damage without recovery; 25% fuel reserve within the fuel budget; ") + specialty + tr_pair(". كل تحدٍ يمنح %d مرة واحدة.", ". Each challenge awards %d once.") % (24 + int(j.region) * 5)
