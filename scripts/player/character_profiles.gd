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
		"desc": "Tap for full height or hold up to 2 seconds for control (20F).",
	},
	"speed": {
		"label": "Speed", "side": "neutral", "unlock": 1, "cost": 20, "icon": "speed",
		"desc": "Run & swim faster (20F). Duration: 8s / 10.5s / 13s / 15.5s.",
	},
	"pull": {
		"label": "Pull", "side": "neutral", "unlock": 1, "cost": 20, "icon": "pull",
		"desc": "Disarm a blaster or pull a marked item (20F). Range: 10m / 15m / 20m / 25m.",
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
		"label": "Protection", "side": "light", "unlock": 8, "cost": 300, "icon": "protection",
		"desc": "16 Light stars unlock +200 shields and bolt deflection for 50s. Uses up to 300F.",
	},
	# Dark Side (unlocked Ranks 4-8)
	"throw": {
		"label": "Throw", "side": "dark", "unlock": 4, "cost": 30, "icon": "throw",
		"desc": "Hurl canyon debris at target (30F). 40m range. Stars widen the cone.",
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
		"label": "Deadly Sight", "side": "dark", "unlock": 8, "cost": 300, "icon": "deadly_sight",
		"desc": "Rank 8 Dark Ultimate (300F): Burns all enemies in sight (40m-70m). Unlocks at 16 Dark stars.",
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
const PACKS := {
	"outlander": "Outlander", "sparkle": "Sparkle", "orbit": "Orbit",
	"reaper": "Reaper", "bubbles": "Bubbles", "chomper": "Chomper",
}

static func pack_id(value) -> String:
	return value if value is String and PACKS.has(value) else "outlander"


static func pack_texture(id: String) -> Texture2D:
	return load("res://assets/ui/packs/%s.png" % pack_id(id))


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


# Ultimates are derived on every save, restore and spawn, including on the host.
const ULTIMATES := {"light": "protection", "dark": "deadly_sight"}
const STANDARD := NEUTRAL_CORE + LIGHT_CORE + DARK_CORE


static func spent_stars(powers: Dictionary) -> int:
	var total := 0
	for pid in STANDARD:
		total += clampi(int(powers.get(pid, 0)), 0, 4)
	return total


static func side_stars(powers: Dictionary, side: String) -> int:
	var total := 0
	for pid in STANDARD:
		if POWERS[pid].side == side:
			total += clampi(int(powers.get(pid, 0)), 0, 4)
	return total


static func lock_reason(rank: int, powers: Dictionary, pid: String) -> String:
	if not POWERS.has(pid):
		return "Unknown power."
	var info: Dictionary = POWERS[pid]
	if pid not in STANDARD:
		return "Earn this bonus at rank 8 with 16 %s stars." % String(info.side).capitalize()
	if rank < info.unlock:
		return "Requires rank %d or higher." % info.unlock
	if info.side != "neutral":
		var opposite := "dark" if info.side == "light" else "light"
		if side_stars(powers, opposite) > 0:
			return "Refund all %s stars to switch sides. Neutral stars stay assigned." % opposite.capitalize()
	return ""


static func can_increment_power(rank: int, powers: Dictionary, pid: String) -> String:
	var reason := lock_reason(rank, powers, pid)
	if not reason.is_empty():
		return reason
	if int(powers.get(pid, 0)) >= 4:
		return "Already at four stars."
	if spent_stars(powers) >= stars_budget(rank):
		return "No stars remaining."
	return ""


static func sanitize_powers(rank: int, raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not raw is Dictionary:
		return out
	var remaining := stars_budget(rank)
	for pid in STANDARD:
		if not raw.has(pid) or not lock_reason(rank, out, pid).is_empty():
			continue
		var value = raw[pid]
		if not (value is float or value is int) or not is_finite(float(value)):
			continue
		var amount := clampi(int(value), 0, mini(4, remaining))
		if amount > 0:
			out[pid] = amount
			remaining -= amount
	if rank == 8:
		for side in ULTIMATES:
			if side_stars(out, side) == 16:
				out[ULTIMATES[side]] = 4
	return out


# Only public fields cross the network. The host validates the IDs and star allocations before spawning.
func public_data() -> Dictionary:
	var entry := entries[selected]
	var p: Dictionary = sanitize_powers(entry.rank, entry.get("powers", {}))
	return {"nickname": nickname, "model": entry.model, "saber": entry.saber, "pack": pack_id(entry.get("pack")), "rank": entry.rank, "powers": p}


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
	var alternatives: Array[Dictionary] = []
	var names := {}
	for row in data.entries:
		if not row is Dictionary or not MODELS.has(row.get("model")) or not SABERS.has(row.get("saber")):
			continue
		var title := clean(str(row.get("name", "")))
		if not title.is_empty():
			var r := clampi(str(row.get("rank", 1)).to_int(), 0, 8)
			var raw = row.get("powers", {})
			var entry := {"name": title, "model": row.model, "saber": row.saber, "pack": pack_id(row.get("pack")),
				"rank": r, "powers": sanitize_powers(r, raw)}
			valid.append(entry)
			names[title.to_lower()] = true
			# Older ranks 4–6 allowed mixed builds. Keep both choices and the original indices.
			if raw is Dictionary and side_stars(entry.powers, "light") > 0:
				var dark: Dictionary = raw.duplicate()
				for pid in LIGHT_CORE:
					dark.erase(pid)
				var other := sanitize_powers(r, dark)
				if side_stars(other, "dark") > 0:
					var alt := entry.duplicate(true)
					alt.powers = other
					alternatives.append(alt)
	for alt in alternatives:
		var suffix := " (Dark)"
		var counter := 1
		while names.has((alt.name.left(20 - suffix.length()) + suffix).to_lower()):
			counter += 1
			suffix = " (Dark %d)" % counter
		alt.name = alt.name.left(20 - suffix.length()) + suffix
		names[alt.name.to_lower()] = true
		valid.append(alt)
	if valid.is_empty():
		return
	entries = valid
	selected = clampi(str(data.get("selected", 0)).to_int(), 0, entries.size() - 1)
	nickname = clean(str(data.get("nickname", "")))
	if nickname.is_empty():
		nickname = "Jedi"
