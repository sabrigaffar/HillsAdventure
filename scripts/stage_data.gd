extends RefCounted
## 15 Endless environments with escalating difficulty, distinct gravity/friction,
## star difficulty ratings, and unlock progression.

static func get_stage(stage_id: String) -> Dictionary:
	for stage: Dictionary in all_stages():
		if str(stage["id"]) == stage_id:
			return stage
	return all_stages()[0]


static func all_stages() -> Array:
	var stages := [
		{
			"id": "hills", "stars": 1, "cost": 0,
			"name_key": "stage_hills", "desc_key": "stage_hills_desc",
			"sky_top": Color("#e68c67"), "sky_bottom": Color("#ffdfa2"), "sun": Color(1.0, 0.80, 0.35),
			"mount_far": Color("#b58f91"), "mount_near": Color("#697f78"),
			"ground": Color(0.42, 0.30, 0.18), "ground_top": Color(0.32, 0.68, 0.28),
			"decor": "tree", "dust": Color(0.72, 0.68, 0.55, 0.75),
			"amp": 95.0, "freq": 0.0016, "gravity": 980.0, "friction": 1.0,
		},
		{
			"id": "beach", "stars": 1, "cost": 0,
			"name_key": "stage_beach", "desc_key": "stage_beach_desc",
			"sky_top": Color("#1e90d6"), "sky_bottom": Color("#9ce8ff"), "sun": Color("#fff176"),
			"mount_far": Color("#4db6ac"), "mount_near": Color("#26a69a"),
			"ground": Color("#d4a45a"), "ground_top": Color("#ffe082"),
			"decor": "tree", "dust": Color(0.95, 0.86, 0.62, 0.82),
			"amp": 115.0, "freq": 0.0014, "gravity": 980.0, "friction": 0.86,
		},
		{
			"id": "desert", "stars": 2, "cost": 250,
			"name_key": "stage_desert", "desc_key": "stage_desert_desc",
			"sky_top": Color(0.35, 0.68, 0.95), "sky_bottom": Color(0.78, 0.90, 0.98), "sun": Color(1.0, 0.92, 0.55),
			"mount_far": Color(0.85, 0.60, 0.40), "mount_near": Color(0.72, 0.46, 0.28),
			"ground": Color(0.78, 0.56, 0.28), "ground_top": Color(0.96, 0.80, 0.48),
			"decor": "cactus", "dust": Color(0.90, 0.78, 0.55, 0.8),
			"amp": 150.0, "freq": 0.0012, "gravity": 980.0, "friction": 0.78,
		},
		{
			"id": "highway", "stars": 2, "cost": 450,
			"name_key": "stage_highway", "desc_key": "stage_highway_desc",
			"sky_top": Color("#090b1a"), "sky_bottom": Color("#1d1438"), "sun": Color("#ff2e93"),
			"mount_far": Color("#231c42"), "mount_near": Color("#151129"),
			"ground": Color("#1e232e"), "ground_top": Color("#00e5ff"),
			"decor": "rock", "dust": Color(0.0, 0.90, 1.0, 0.55),
			"amp": 85.0, "freq": 0.0011, "gravity": 1000.0, "friction": 1.25,
		},
		{
			"id": "snow", "stars": 3, "cost": 600,
			"name_key": "stage_snow", "desc_key": "stage_snow_desc",
			"sky_top": Color(0.18, 0.24, 0.46), "sky_bottom": Color(0.58, 0.68, 0.88), "sun": Color(0.95, 0.93, 0.85),
			"mount_far": Color(0.48, 0.52, 0.68), "mount_near": Color(0.34, 0.38, 0.52),
			"ground": Color(0.42, 0.46, 0.58), "ground_top": Color(0.94, 0.96, 1.0),
			"decor": "pine", "dust": Color(0.95, 0.96, 1.0, 0.8),
			"amp": 180.0, "freq": 0.0011, "gravity": 1020.0, "friction": 1.02,
		},
		{
			"id": "jungle", "stars": 3, "cost": 750,
			"name_key": "stage_jungle", "desc_key": "stage_jungle_desc",
			"sky_top": Color("#1b4d3e"), "sky_bottom": Color("#76b885"), "sun": Color("#ffe082"),
			"mount_far": Color("#2a634b"), "mount_near": Color("#173b2d"),
			"ground": Color("#3e2b1d"), "ground_top": Color("#2e7d32"),
			"decor": "tree", "dust": Color(0.42, 0.30, 0.20, 0.82),
			"amp": 145.0, "freq": 0.0015, "gravity": 980.0, "friction": 0.80,
		},
		{
			"id": "moon", "stars": 3, "cost": 900,
			"name_key": "stage_moon", "desc_key": "stage_moon_desc",
			"sky_top": Color("#05070f"), "sky_bottom": Color("#131a2e"), "sun": Color("#4fc3f7"),
			"mount_far": Color("#383d4a"), "mount_near": Color("#4e5566"),
			"ground": Color("#5d6473"), "ground_top": Color("#9ba3b5"),
			"decor": "rock", "dust": Color(0.75, 0.78, 0.85, 0.65),
			"amp": 175.0, "freq": 0.0014, "gravity": 265.0, "friction": 0.95,
		},
		{
			"id": "mars", "stars": 4, "cost": 1150,
			"name_key": "stage_mars", "desc_key": "stage_mars_desc",
			"sky_top": Color("#2b0d09"), "sky_bottom": Color("#a83e25"), "sun": Color("#ffcc80"),
			"mount_far": Color("#7a2c1c"), "mount_near": Color("#541d12"),
			"ground": Color("#7d331d"), "ground_top": Color("#d4623b"),
			"decor": "rock", "dust": Color(0.88, 0.42, 0.25, 0.78),
			"amp": 185.0, "freq": 0.0013, "gravity": 470.0, "friction": 0.90,
		},
		{
			"id": "volcano", "stars": 5, "cost": 1500,
			"name_key": "stage_volcano", "desc_key": "stage_volcano_desc",
			"sky_top": Color("#1c0707"), "sky_bottom": Color("#8c1d0f"), "sun": Color("#ff6d00"),
			"mount_far": Color("#421411"), "mount_near": Color("#260c0a"),
			"ground": Color("#2b2424"), "ground_top": Color("#ff5722"),
			"decor": "rock", "dust": Color(1.0, 0.38, 0.12, 0.75),
			"amp": 210.0, "freq": 0.0015, "gravity": 1020.0, "friction": 1.08,
		},
	]
	var routes := [
		["dunes", 1, 360, 295, "cactus", "#558ead", "#ffdf9c", "#ce874b", "#875536", "#aa713c", "#f6cc79", 120.0, 500, 2],
		["quarry", 2, 450, 365, "rock", "#677c98", "#f1d9b8", "#988971", "#625e61", "#69574e", "#ba9f84", 165.0, 700, 3],
		["marsh", 3, 540, 440, "tree", "#456c78", "#d3dfb3", "#718d79", "#466559", "#4e4037", "#798657", 105.0, 950, 3],
		["glacier", 4, 630, 515, "pine", "#344569", "#c8e7ef", "#8295ac", "#616f8f", "#61788b", "#d7f5fc", 130.0, 1250, 4],
		["ledge", 5, 740, 605, "rock", "#925c61", "#ffce94", "#af7968", "#835954", "#79534c", "#d19b71", 155.0, 1600, 4],
		["trestle", 6, 860, 690, "tree", "#567e89", "#f7d3a3", "#879684", "#5a746e", "#6a584b", "#a0a174", 135.0, 1900, 5],
	]
	for r in routes:
		var expedition: Dictionary = stages[0].duplicate()
		var id: String = r[0]
		expedition.merge({
			"id": id, "name_key": "stage_" + id, "desc_key": "stage_" + id + "_desc",
			"rank": r[1], "length_m": r[2], "short_m": r[3], "decor": r[4],
			"sky_top": Color(r[5]), "sky_bottom": Color(r[6]), "mount_far": Color(r[7]),
			"mount_near": Color(r[8]), "ground": Color(r[9]), "ground_top": Color(r[10]),
			"dust": Color(r[10]), "amp": r[11], "cost": r[12], "stars": r[13],
		}, true)
		stages.append(expedition)
	return stages
