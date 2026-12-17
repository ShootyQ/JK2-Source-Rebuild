extends RefCounted

const FILE := "user://characters.json"
const TITLES := ["Uninitiated", "Initiate", "Learner", "Apprentice", "Journeyman",
	"Charge", "Disciple", "Jedi Master", "Jedi Lord"]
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
	{"name": "Bear", "model": "bear", "saber": "bear", "rank": 2},
	{"name": "Carlson", "model": "carlson", "saber": "carlson", "rank": 2},
]


static func rank_text(rank: int) -> String:
	return "%d – %s" % [rank, TITLES[rank]]


static func clean(value: String) -> String:
	return value.strip_edges().left(20).replace("\n", " ").replace("\r", " ").replace("\t", " ")


# Only public fields cross the network. The host validates the IDs before spawning.
func public_data() -> Dictionary:
	var entry := entries[selected]
	return {"nickname": nickname, "model": entry.model, "saber": entry.saber, "rank": entry.rank}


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
			valid.append({"name": title, "model": row.model, "saber": row.saber,
				"rank": clampi(str(row.get("rank", 1)).to_int(), 0, 8)})
	if valid.is_empty():
		return
	entries = valid
	selected = clampi(str(data.get("selected", 0)).to_int(), 0, entries.size() - 1)
	nickname = clean(str(data.get("nickname", "")))
	if nickname.is_empty():
		nickname = "Jedi"
