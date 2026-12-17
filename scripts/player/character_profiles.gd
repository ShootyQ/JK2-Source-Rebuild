extends RefCounted

const FILE := "user://characters.json"
const TITLES := ["Uninitiated", "Initiate", "Learner", "Apprentice", "Journeyman",
	"Charge", "Disciple", "Jedi Master", "Jedi Lord"]
const DARK_TITLES := ["Uninitiated", "Initiate", "Learner", "Apprentice", "Journeyman",
	"Charge", "Disciple", "Primarch", "Dark Lord"]

# Canonical 1997 JK: Dark Forces II Force Power catalog (1-4 Stars per power)
const POWERS := {
	# Neutral (unlocked Rank 1)
	"jump": {
		"label": "Jump", "side": "neutral", "unlock": 1, "cost": 20, "icon": "jump",
		"desc": "Force-boosted leap (20F). Higher stars increase jump height.",
	},
	"speed": {
		"label": "Speed", "side": "neutral", "unlock": 1, "cost": 20, "icon": "speed",
		"desc": "Run & swim faster (20F). Duration: 8s / 10.5s / 13s / 15.5s.",
	},
	"pull": {
		"label": "Pull", "side": "neutral", "unlock": 1, "cost": 20, "icon": "pull",
		"desc": "Yank enemy & stagger weapon (20F). Range: 10m / 15m / 20m / 25m.",
	},
	"seeing": {
		"label": "Seeing", "side": "neutral", "unlock": 1, "cost": 30, "icon": "seeing",
		"desc": "Night vision, reveals Persuasion & blocks Blinding (30F). 10s-25s.",
	},
	# Light Side (unlocked Ranks 4-8)
	"healing": {
		"label": "Healing", "side": "light", "unlock": 4, "cost": 200, "icon": "healing",
		"desc": "Instant self-heal (200F). Restores +20 / +40 / +60 / +80 HP.",
	},
	"persuasion": {
		"label": "Persuasion", "side": "light", "unlock": 5, "cost": 250, "icon": "persuasion",
		"desc": "Turn invisible to enemies (250F). Duration: 10s / 20s / 30s / 40s.",
	},
	"blinding": {
		"label": "Blinding", "side": "light", "unlock": 6, "cost": 100, "icon": "blinding",
		"desc": "White-out enemy vision (100F). 20m-50m range, 5s / 8s / 12s / 16s.",
	},
	"absorb": {
		"label": "Absorb", "side": "light", "unlock": 7, "cost": 200, "icon": "absorb",
		"desc": "Convert 25%-100% Force dmg to Force & block Pull (200F). 5s-20s.",
	},
	"protection": {
		"label": "Protection", "side": "light", "unlock": 8, "cost": 300, "icon": "absorb",
		"desc": "Rank 8 Light Ultimate (300F): +200 shield & deflects blaster bolts. Requires 16 Light★, 0 Neutral★.",
	},
	# Dark Side (unlocked Ranks 4-8)
	"throw": {
		"label": "Throw", "side": "dark", "unlock": 4, "cost": 30, "icon": "throw",
		"desc": "Hurl canyon debris at target (30F). 40m range, damage scales with stars.",
	},
	"grip": {
		"label": "Grip", "side": "dark", "unlock": 5, "cost": 50, "icon": "grip",
		"desc": "Choke & immobilize target (50F). 10m range, 2s-5s (15 / 50 / 105 / 180 dmg).",
	},
	"lightning": {
		"label": "Lightning", "side": "dark", "unlock": 6, "cost": 40, "icon": "lightning",
		"desc": "Channel Sith lightning (40/35/30/25F per tick). 10m range, ~40 DPS.",
	},
	"destruction": {
		"label": "Destruction", "side": "dark", "unlock": 7, "cost": 200, "icon": "destruction",
		"desc": "Explosive dark Force orb (200F). 35 / 50 / 65 / 80 AoE dmg + knockback.",
	},
	"deadly_sight": {
		"label": "Deadly Sight", "side": "dark", "unlock": 8, "cost": 300, "icon": "destruction",
		"desc": "Rank 8 Dark Ultimate (300F): Burns all enemies in sight (40m-70m). Requires 16 Dark★, 0 Neutral★.",
	},
}

const LIGHT_CORE := ["healing", "persuasion", "blinding", "absorb"]
const DARK_CORE := ["throw", "grip", "lightning", "destruction"]
const NEUTRAL_CORE := ["jump", "speed", "pull", "seeing"]

const MODELS := {
	"bear": {"label": "Bear", "model": "res://assets/models/characters/bearm000.glb", "idle": "Idle_03",
		"fp_arms": "res://assets/models/characters/bearm000_fp_arms.glb",
		"palm_bind": Vector3(-0.795, 1.450, 0.053)},
	"carlson": {"label": "Carlson", "model": "res://assets/models/characters/carlson_model.glb", "idle": "Idle_6",
		"fp_arms": "res://assets/models/characters/carlson_fp_arms.glb",
		"palm_bind": Vector3(-0.795, 1.505, -0.055)},
}
const SABERS := {
	"bear": {"label": "Bear", "hilt": "res://assets/models/weapons/bearm000_saber.glb", "color": Color(0.68, 0.20, 1.0)},
	"carlson": {"label": "ShootyQ", "hilt": "res://assets/models/weapons/shootyq_saber.glb", "color": Color(0.18, 1.0, 0.36)},
}

var nickname := "Jedi"
var selected := 0
var entries: Array[Dictionary] = [
	{"name": "Bear", "model": "bear", "saber": "bear", "rank": 2, "powers": {"jump": 2, "speed": 2, "pull": 1, "seeing": 1}},
	{"name": "Carlson", "model": "carlson", "saber": "carlson", "rank": 2, "powers": {"jump": 2, "speed": 2, "pull": 1, "seeing": 1}},
]


static func rank_text(rank: int, powers: Dictionary = {}) -> String:
	var r := clampi(rank, 0, TITLES.size() - 1)
	var use_dark := (r >= 7 and side_stars(powers, "dark") > side_stars(powers, "light"))
	var title: String = String(DARK_TITLES[r] if use_dark else TITLES[r])
	return "%d – %s" % [r, title]


static func clean(value: String) -> String:
	return value.strip_edges().left(20).replace("\n", " ").replace("\r", " ").replace("\t", " ")


static func stars_budget(rank: int) -> int:
	return clampi(rank, 0, 8) * 3


static func spent_stars(powers: Dictionary) -> int:
	var total := 0
	for k in powers.keys():
		if POWERS.has(k):
			total += clampi(int(powers[k]), 0, 4)
	return total


static func side_stars(powers: Dictionary, side: String) -> int:
	var total := 0
	for k in powers.keys():
		if POWERS.has(k) and String(POWERS[k]["side"]) == side:
			total += clampi(int(powers[k]), 0, 4)
	return total


static func can_increment_power(rank: int, powers: Dictionary, power_id: String) -> String:
	if not POWERS.has(power_id):
		return "Unknown power."
	var info: Dictionary = POWERS[power_id]
	var cur := int(powers.get(power_id, 0))
	if cur >= 4:
		return "Already at max (4 stars)."
	if spent_stars(powers) >= stars_budget(rank):
		return "No stars remaining."
	var req_rank := int(info["unlock"])
	if rank < req_rank:
		return "Requires Rank %d (%s)." % [req_rank, TITLES[req_rank]]

	var side := String(info["side"])
	# OG JK: DF2 Rule — Rank 7 & 8 cannot mix Light and Dark Side powers!
	if rank >= 7:
		if side == "light" and side_stars(powers, "dark") > 0:
			return "Rank 7–8 cannot mix Light & Dark powers."
		if side == "dark" and side_stars(powers, "light") > 0:
			return "Rank 7–8 cannot mix Light & Dark powers."

	# OG JK: DF2 Rule — Rank 8 Ultimates require 4★ in all 4 core powers of that side & 0 Neutral stars!
	if power_id == "protection":
		if side_stars(powers, "neutral") > 0 or side_stars(powers, "dark") > 0:
			return "Protection requires 0 Neutral & 0 Dark stars."
		for pid in LIGHT_CORE:
			if int(powers.get(pid, 0)) < 4:
				return "Protection requires 4★ in all 4 Light powers first."
	elif power_id == "deadly_sight":
		if side_stars(powers, "neutral") > 0 or side_stars(powers, "light") > 0:
			return "Deadly Sight requires 0 Neutral & 0 Light stars."
		for pid in DARK_CORE:
			if int(powers.get(pid, 0)) < 4:
				return "Deadly Sight requires 4★ in all 4 Dark powers first."
	elif side == "neutral" and (int(powers.get("protection", 0)) > 0 or int(powers.get("deadly_sight", 0)) > 0):
		return "Cannot take Neutral powers with Protection or Deadly Sight."

	return ""


static func sanitize_powers(rank: int, raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not (raw is Dictionary):
		return out
	var budget := stars_budget(rank)
	var spent := 0
	var order: Array[String] = ["jump", "speed", "pull", "seeing", "healing", "persuasion", "blinding", "absorb", "throw", "grip", "lightning", "destruction", "protection", "deadly_sight"]
	for pid in order:
		if not raw.has(pid):
			continue
		var want := clampi(str(raw[pid]).to_int(), 0, 4)
		for _i in range(want):
			if spent >= budget:
				break
			if can_increment_power(rank, out, pid).is_empty():
				out[pid] = int(out.get(pid, 0)) + 1
				spent += 1
			else:
				break
	return out


# Only public fields cross the network. The host validates the IDs and star allocations before spawning.
func public_data() -> Dictionary:
	var entry := entries[selected]
	var p: Dictionary = sanitize_powers(entry.rank, entry.get("powers", {}))
	return {"nickname": nickname, "model": entry.model, "saber": entry.saber, "rank": entry.rank, "powers": p}


func save(path := FILE) -> Error:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"nickname": nickname, "selected": selected, "entries": entries}))
	file.flush()
	return file.get_error()


func restore(path := FILE) -> void:
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("entries") is Array:
		return
	var valid: Array[Dictionary] = []
	for row in data.entries:
		if not row is Dictionary or not MODELS.has(row.get("model")) or not SABERS.has(row.get("saber")):
			continue
		var title := clean(str(row.get("name", "")))
		if not title.is_empty():
			var r := clampi(str(row.get("rank", 1)).to_int(), 0, 8)
			var p := sanitize_powers(r, row.get("powers", {}))
			valid.append({"name": title, "model": row.model, "saber": row.saber, "rank": r, "powers": p})
	if valid.is_empty():
		return
	entries = valid
	selected = clampi(str(data.get("selected", 0)).to_int(), 0, entries.size() - 1)
	nickname = clean(str(data.get("nickname", "")))
	if nickname.is_empty():
		nickname = "Jedi"
