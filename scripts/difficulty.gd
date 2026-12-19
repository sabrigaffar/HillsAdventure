class_name DifficultyRules
extends RefCounted
## Data-driven tuning for campaign and competition runs.
## Standard intentionally matches the existing balance. Expert adds pressure while
## keeping its existing no-rescue rule for contract drives.

const PROFILES := {
	"standard": {
		"ai_pace": 1.0,
		"ai_region": 0.0,
		"ai_heat": 0.0,
		"ai_margin": 1.0,
		"ai_margin_region": 0.0,
		"ai_margin_heat": 0.0,
		"fuel": 1.0,
		"impact": 1.0,
		"impact_region": 0.0,
		"rescue_cost": 1.0,
		"rescue_limit": 2,
		"wedge_time": 1.0,
	},
	"professional": {
		"ai_pace": 1.08,
		"ai_region": 0.003,
		"ai_heat": 0.004,
		"ai_margin": 1.04,
		"ai_margin_region": 0.003,
		"ai_margin_heat": 0.002,
		"fuel": 1.06,
		"impact": 1.10,
		"impact_region": 0.0,
		"rescue_cost": 1.10,
		"rescue_limit": 1,
		"wedge_time": 0.95,
	},
	"expert": {
		"ai_pace": 1.12,
		"ai_region": 0.006,
		"ai_heat": 0.006,
		"ai_margin": 1.06,
		"ai_margin_region": 0.004,
		"ai_margin_heat": 0.003,
		"fuel": 1.12,
		"impact": 1.20,
		"impact_region": 0.0,
		"rescue_cost": 1.20,
		"rescue_limit": 0,
		"wedge_time": 0.85,
	},
}

static func mode() -> String:
	var selected := "standard"
	if not is_instance_valid(Career):
		return selected
	var state: Dictionary = Career.data()
	var active: Dictionary = state.get("active", {})
	if not active.is_empty():
		selected = str(active.get("assistance", state.get("assistance", selected)))
	else:
		selected = str(state.get("assistance", selected))
	return selected if PROFILES.has(selected) else "standard"

static func profile(selected: String = "") -> Dictionary:
	var key := selected if not selected.is_empty() else mode()
	return PROFILES.get(key, PROFILES["standard"])

static func ai_pace_scale(region: int, heat: int, selected: String = "") -> float:
	var p := profile(selected)
	return float(p["ai_pace"]) + maxi(0, region) * float(p["ai_region"]) + maxi(0, heat) * float(p["ai_heat"])

static func ai_margin_scale(region: int, heat: int, selected: String = "") -> float:
	var p := profile(selected)
	return float(p["ai_margin"]) + maxi(0, region) * float(p["ai_margin_region"]) + maxi(0, heat) * float(p["ai_margin_heat"])

static func fuel_multiplier(region: int = 0, selected: String = "") -> float:
	var p := profile(selected)
	var key := selected if not selected.is_empty() else mode()
	var rank_pressure: float = 1.0 + maxi(0, region) * 0.006 if key in ["professional", "expert"] else 1.0
	return float(p["fuel"]) * rank_pressure

static func impact_multiplier(region: int = 0, selected: String = "") -> float:
	var p := profile(selected)
	return float(p["impact"]) * (1.0 + maxi(0, region) * float(p["impact_region"]))

static func rescue_cost_multiplier(selected: String = "") -> float:
	return float(profile(selected)["rescue_cost"])

static func rescue_limit(selected: String = "") -> int:
	return int(profile(selected)["rescue_limit"])

static func wedge_timeout(base: float, selected: String = "") -> float:
	return base * float(profile(selected)["wedge_time"])


static func label(selected: String = "") -> String:
	match selected if not selected.is_empty() else mode():
		"professional": return I18n.t("professional")
		"expert": return I18n.t("expert")
		_: return I18n.t("standard")
