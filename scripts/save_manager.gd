extends Node
## Wallet, individual vehicle tuning and v1/v2 shared-upgrade migration.

const CATALOG := preload("res://scripts/vehicle_data.gd")
const STAGES := preload("res://scripts/stage_data.gd")
const SAVE_PATH := "user://save.cfg"
const HEADER := "; Hills Adventure 5 SHA256 "
const MAX_LEVEL := 5
const UPGRADE_COSTS := {
	"gears": [85, 195, 380, 660, 980],
	"drive": [95, 225, 470, 760, 1180],
	"brakes": [55, 140, 285, 520, 790],
	"armor": [75, 165, 330, 585, 880],
	"engine": [90, 230, 500, 900, 1600],
	"tires": [70, 190, 400, 750, 1200],
	"tank": [65, 175, 350, 620, 1050],
	"suspension": [65, 175, 350, 620, 1050],
}

var save_path := SAVE_PATH
var coins := 0
var upgrades_by_vehicle := {}
var legacy_levels := {}
var vehicles_owned := {"jeep": true}
var stages_owned := {"hills": true, "desert": true}
var selected_vehicle := "jeep"
var language := "ar"
var selected_stage := "hills"
var best_distance := {}
var expeditions := {}
var total_runs := 0
var career := {}
var recovered_backup := false
var disk_digest := ""
var changed_elsewhere := false


func _ready() -> void:
	if OS.has_feature("editor") and "--verification" in OS.get_cmdline_user_args():
		var fixture_root := ProjectSettings.globalize_path("res://.verification/user")
		DirAccess.make_dir_recursive_absolute(fixture_root)
		save_path = fixture_root.path_join("bootstrap.cfg")
		load_game()
		return
	if not FileAccess.file_exists(save_path) and not FileAccess.file_exists(save_path + ".bak"):
		var legacy := OS.get_user_data_dir().get_base_dir().path_join("Hills Adventure/save.cfg")
		if OS.get_name() in ["Windows", "Linux", "macOS"] and import_legacy(legacy):
			return
	load_game()


func import_legacy(path: String) -> bool:
	var cfg := ConfigFile.new()
	if not FileAccess.file_exists(path) or cfg.load(path) != OK or not cfg.has_section_key("player", "coins"):
		return false
	_read_player(cfg)
	return save_game()


func load_game() -> void:
	changed_elsewhere = false
	if save_path == SAVE_PATH:
		disk_digest = FileAccess.get_sha256(save_path) if FileAccess.file_exists(save_path) else ""
	var cfg := _read_checked(save_path)
	recovered_backup = false
	if cfg == null:
		cfg = _read_checked(save_path + ".bak")
		recovered_backup = cfg != null
	if cfg == null:
		return
	_read_player(cfg)


func _read_checked(path: String) -> ConfigFile:
	if not FileAccess.file_exists(path):
		return null
	var cfg := ConfigFile.new()
	var raw := FileAccess.get_file_as_string(path)
	if not raw.begins_with(HEADER):
		return cfg if save_path != SAVE_PATH and cfg.parse(raw) == OK else null
	var end := raw.find("\n")
	if end != HEADER.length() + 64: return null
	var body := raw.substr(end + 1)
	if body.sha256_text() != raw.substr(HEADER.length(), 64): return null
	return cfg if cfg.parse(body) == OK else null


func _read_player(cfg: ConfigFile) -> void:
	var saved: Variant = cfg.get_value("career", "progress", {})
	career = saved.duplicate(true) if saved is Dictionary else {}
	coins = maxi(0, int(cfg.get_value("player", "coins", 0)))
	total_runs = maxi(0, int(cfg.get_value("player", "total_runs", 0)))
	language = str(cfg.get_value("player", "language", "ar"))
	selected_stage = str(cfg.get_value("player", "selected_stage", "hills"))
	selected_vehicle = str(cfg.get_value("player", "selected_vehicle", "jeep"))
	expeditions.clear()
	for key in cfg.get_section_keys("expeditions") if cfg.has_section("expeditions") else []:
		var record = cfg.get_value("expeditions", key)
		if record is Dictionary:
			expeditions[key] = record
	for key in UPGRADE_COSTS:
		legacy_levels[key] = clampi(int(cfg.get_value("upgrades", key, 0)), 0, MAX_LEVEL)
	for spec in CATALOG.all_vehicles():
		var id: String = spec["id"]
		vehicles_owned[id] = id == "jeep" or bool(cfg.get_value("vehicles", id, false))
		var levels := {}
		for key in UPGRADE_COSTS:
			levels[key] = clampi(int(cfg.get_value("tuning_" + id, key, legacy_levels[key])), 0, MAX_LEVEL)
		upgrades_by_vehicle[id] = levels
	for stage in STAGES.all_stages():
		var id: String = stage["id"]
		best_distance[id] = maxi(0, int(cfg.get_value("best", id, 0)))
		var free_stage := int(stage.get("cost", 0)) <= 0
		stages_owned[id] = free_stage or bool(cfg.get_value("stages", id, false))
	if not best_distance.has(selected_stage):
		selected_stage = "hills"
	if not owns_vehicle(selected_vehicle):
		selected_vehicle = "jeep"


func save_game() -> bool:
	if save_path != SAVE_PATH: return _write_player()
	var path := ProjectSettings.globalize_path(save_path)
	var latch := path + ".writing"
	if DirAccess.make_dir_absolute(latch) != OK:
		# A killed process can leave the short-lived transaction directory behind.
		var age := Time.get_unix_time_from_system() - FileAccess.get_modified_time(latch)
		if age < 30.0 or DirAccess.remove_absolute(latch) != OK or DirAccess.make_dir_absolute(latch) != OK:
			return false
	var current := FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""
	changed_elsewhere = current != disk_digest
	var written := not changed_elsewhere and _write_player()
	if written: disk_digest = FileAccess.get_sha256(path)
	DirAccess.remove_absolute(latch)
	return written


func _write_player() -> bool:
	var cfg := ConfigFile.new()
	cfg.set_value("player", "coins", coins)
	cfg.set_value("player", "language", language)
	cfg.set_value("player", "selected_stage", selected_stage)
	cfg.set_value("player", "selected_vehicle", selected_vehicle)
	cfg.set_value("player", "total_runs", total_runs)
	for key in legacy_levels:
		cfg.set_value("upgrades", key, legacy_levels[key])
	for vid in vehicles_owned:
		cfg.set_value("vehicles", vid, owns_vehicle(vid))
	for vid in upgrades_by_vehicle:
		for key in upgrades_by_vehicle[vid]:
			cfg.set_value("tuning_" + str(vid), key, upgrades_by_vehicle[vid][key])
	for id in best_distance:
		cfg.set_value("best", id, best_distance[id])
	for sid in stages_owned:
		cfg.set_value("stages", sid, owns_stage(sid))
	for course in expeditions:
		cfg.set_value("expeditions", course, expeditions[course])
	cfg.set_value("career", "progress", career)
	var path := ProjectSettings.globalize_path(save_path)
	# Verify the exact serialized bytes before parsing. Re-encoding a parsed float
	# can produce a different decimal representation for the same value.
	var body := cfg.encode_to_text()
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null: return false
	var written := file.store_string(HEADER + body.sha256_text() + "\n" + body)
	file.close()
	var err := OK if written else ERR_FILE_CANT_WRITE
	if err == OK and _read_checked(path + ".tmp") == null:
		err = ERR_FILE_CORRUPT
	if err == OK and _read_checked(path) != null:
		err = DirAccess.copy_absolute(path, path + ".bak.tmp")
		if err == OK:
			err = DirAccess.rename_absolute(path + ".bak.tmp", path + ".bak")
	if err == OK:
		err = DirAccess.rename_absolute(path + ".tmp", path)
	if err != OK:
		push_error("Could not save player progress: " + error_string(err))
	return err == OK


func get_level(key: String, vehicle_id: String = "") -> int:
	var id := selected_vehicle if vehicle_id.is_empty() else vehicle_id
	var levels: Dictionary = upgrades_by_vehicle.get(id, {})
	return int(levels.get(key, legacy_levels.get(key, 0)))


func upgrade_cost(key: String) -> int:
	var level := get_level(key)
	if not UPGRADE_COSTS.has(key) or level >= MAX_LEVEL:
		return -1
	return UPGRADE_COSTS[key][level]


func can_buy(key: String) -> bool:
	var cost := upgrade_cost(key)
	return owns_vehicle(selected_vehicle) and cost >= 0 and coins >= cost


func buy_upgrade(key: String) -> bool:
	if not can_buy(key):
		return false
	var cost := upgrade_cost(key)
	var old_level := get_level(key)
	coins -= cost
	var levels: Dictionary = upgrades_by_vehicle.get(selected_vehicle, {})
	levels[key] = get_level(key) + 1
	upgrades_by_vehicle[selected_vehicle] = levels
	if save_game(): return true
	coins += cost
	levels[key] = old_level
	return false


func owns_vehicle(id: String) -> bool:
	return bool(vehicles_owned.get(id, false))


func vehicle_cost(id: String) -> int:
	var spec := CATALOG.get_vehicle(id)
	return int(spec["cost"]) if spec["id"] == id else -1


func buy_vehicle(id: String) -> bool:
	var cost := vehicle_cost(id)
	if cost < 0 or owns_vehicle(id) or coins < cost:
		return false
	var previous := selected_vehicle
	coins -= cost
	vehicles_owned[id] = true
	selected_vehicle = id
	if save_game(): return true
	coins += cost
	vehicles_owned[id] = false
	selected_vehicle = previous
	return false


func select_vehicle(id: String) -> void:
	if owns_vehicle(id):
		selected_vehicle = id
		save_game()


func add_coins(amount: int) -> void:
	if amount > 0:
		coins += amount
		save_game()


func pay_rescue(cost: int) -> bool:
	if cost < 0 or coins < cost:
		return false
	coins -= cost
	if save_game(): return true
	coins += cost
	return false


func record_run(stage_id: String, distance_m: int, earned: int = 0, finish: Dictionary = {}) -> bool:
	total_runs += 1
	coins += maxi(0, earned)
	if not finish.is_empty():
		var key: String = stage_id + "/" + str(finish.route)
		var previous: Dictionary = expeditions.get(key, {})
		var medals: Array = previous.get("medals", []).duplicate()
		for medal in finish.medals:
			if not medals.has(medal):
				medals.append(medal)
		expeditions[key] = {"time": minf(previous.get("time", INF), finish.time),
			"medals": medals, "finishes": int(previous.get("finishes", 0)) + 1}
	var is_best := distance_m > get_best(stage_id)
	if is_best:
		best_distance[stage_id] = distance_m
	save_game()
	return is_best


func get_best(stage_id: String) -> int:
	return int(best_distance.get(stage_id, 0))

func owns_stage(id: String) -> bool:
	var spec := STAGES.get_stage(id)
	if int(spec.get("cost", 0)) <= 0:
		return true
	return bool(stages_owned.get(id, false))


func stage_cost(id: String) -> int:
	var spec := STAGES.get_stage(id)
	return int(spec.get("cost", 0)) if str(spec.get("id", "")) == id else -1


func buy_stage(id: String) -> bool:
	var cost := stage_cost(id)
	if cost < 0 or owns_stage(id) or coins < cost:
		return false
	coins -= cost
	stages_owned[id] = true
	selected_stage = id
	if save_game():
		return true
	coins += cost
	stages_owned[id] = false
	return false

func get_mod(slot: String) -> String:
	var eq: Dictionary = career.get("mods_equipped", {"wheels": "stock", "roof": "none", "rear": "none"})
	if not (eq is Dictionary):
		eq = {"wheels": "stock", "roof": "none", "rear": "none"}
	return str(eq.get(slot, "stock" if slot == "wheels" else "none"))


func owns_mod(slot: String, mod_id: String) -> bool:
	if mod_id in ["stock", "none"]:
		return true
	var owned: Array = career.get("mods_owned", [])
	return (slot + ":" + mod_id) in owned


func buy_or_equip_mod(slot: String, mod_id: String) -> bool:
	var table: Dictionary = CATALOG.MOD_CATALOG.get(slot, {})
	if not table.has(mod_id):
		return false
	if not owns_mod(slot, mod_id):
		var cost: int = int(table[mod_id]["cost"])
		if coins < cost:
			return false
		coins -= cost
		var owned: Array = career.get("mods_owned", [])
		if not (owned is Array):
			owned = []
		owned.append(slot + ":" + mod_id)
		career["mods_owned"] = owned
	var eq: Dictionary = career.get("mods_equipped", {"wheels": "stock", "roof": "none", "rear": "none"})
	if not (eq is Dictionary):
		eq = {"wheels": "stock", "roof": "none", "rear": "none"}
	eq[slot] = mod_id
	career["mods_equipped"] = eq
	return save_game()


func get_equipped_mods() -> Dictionary:
	return {
		"wheels": get_mod("wheels"),
		"roof": get_mod("roof"),
		"rear": get_mod("rear"),
	}


func get_quick_missions() -> Array:
	var list = career.get("quick_missions", [])
	if not (list is Array) or list.size() < 3:
		list = [
			{"type": "flips", "target": 2, "progress": 0, "reward": 180},
			{"type": "coins", "target": 300, "progress": 0, "reward": 200},
			{"type": "dist", "target": 350, "progress": 0, "reward": 250},
		]
		career["quick_missions"] = list
	return list


func advance_mission(m_type: String, delta_val: int, absolute_mode: bool = false) -> Array:
	var list := get_quick_missions()
	var completed: Array = []
	for i in list.size():
		var m: Dictionary = list[i]
		if str(m.get("type", "")) != m_type:
			continue
		if absolute_mode:
			m["progress"] = maxi(int(m["progress"]), delta_val)
		else:
			m["progress"] = int(m["progress"]) + delta_val
		if int(m["progress"]) >= int(m["target"]):
			var rew: int = int(m["reward"])
			completed.append({"type": m_type, "target": int(m["target"]), "reward": rew})
			# Auto-refresh into a harder mission
			m["progress"] = 0
			if m_type == "flips":
				m["target"] = int(m["target"]) + 2
				m["reward"] = rew + 75
			elif m_type == "coins":
				m["target"] = int(m["target"]) + 350
				m["reward"] = rew + 100
			else:
				m["target"] = int(m["target"]) + 250
				m["reward"] = rew + 120
	career["quick_missions"] = list
	return completed


func save_stage_ghost(stage_id: String, dist_m: int, trace: Array) -> void:
	if trace.size() < 3:
		return
	var map: Dictionary = career.get("stage_ghosts", {})
	if not (map is Dictionary):
		map = {}
	var prev: Dictionary = map.get(stage_id, {})
	if dist_m > int(prev.get("dist", 0)):
		map[stage_id] = {"dist": dist_m, "vehicle": selected_vehicle, "trace": trace}
		career["stage_ghosts"] = map


func get_stage_ghost(stage_id: String) -> Dictionary:
	var map: Dictionary = career.get("stage_ghosts", {})
	if map is Dictionary and map.has(stage_id):
		return map[stage_id]
	return {}
