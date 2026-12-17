# godot --headless --script tools/test_force_stars.gd
extends SceneTree

const Profiles := preload("res://scripts/player/character_profiles.gd")
const Editor := preload("res://scripts/ui/character_editor.gd")
const FILE := "user://test_stars.json"
var failures := 0


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, description: String) -> void:
	if not ok:
		failures += 1
		push_error(description)


func click(editor: Editor, pid: String, mouse: MouseButton) -> void:
	var event := InputEventMouseButton.new()
	event.pressed = true
	event.button_index = mouse
	editor._canvas.get_node("Icon_" + pid).gui_input.emit(event)


func run() -> void:
	for rank in range(4, 9):
		check(not Profiles.can_increment_power(rank, {"healing": 1}, "throw").is_empty(), "Light lock")
		check(not Profiles.can_increment_power(rank, {"throw": 1}, "healing").is_empty(), "Dark lock")
	for side in Profiles.ULTIMATES:
		var bonus: String = Profiles.ULTIMATES[side]
		var build := {"jump": 4, "speed": 4}
		var core := Profiles.LIGHT_CORE if side == "light" else Profiles.DARK_CORE
		for pid in core:
			build[pid] = 4
		var result := Profiles.sanitize_powers(8, build)
		check(result.get(bonus) == 4 and Profiles.spent_stars(result) == 24, "Free bonus")
		check(Profiles.side_stars(result, side) == 16 and Profiles.side_stars(result, "neutral") == 8, "Side counts")
		check(Profiles.sanitize_powers(8, result) == result, "Host validation changed allocation")
		check(not Profiles.sanitize_powers(7, result).has(bonus), "Rank 7 bonus")
		result[core[0]] = 3
		check(not Profiles.sanitize_powers(8, result).has(bonus), "Unearned bonus")
	check(Profiles.sanitize_powers(1, {"jump": 99, "speed": 4, "grip": 4}) == {"jump": 3}, "Rank budget")
	var saved := Profiles.new()
	saved.entries[0].rank = 6
	saved.entries[0].powers = {"jump": 3, "healing": 1, "grip": 3}
	saved.entries[1].erase("powers")
	saved.save(FILE)
	var profiles := Profiles.new()
	profiles.restore(FILE)
	check(profiles.entries.size() == 3 and profiles.entries[0].powers == {"jump": 3, "healing": 1}
		and profiles.entries[2].powers == {"jump": 3, "grip": 3}, "Mixed legacy build")
	check(profiles.entries[1].powers.is_empty(), "Pre-allocation save")
	profiles.save(FILE)
	profiles.restore(FILE)
	check(profiles.entries.size() == 3, "Migration repeated")
	var editor := Editor.new()
	root.add_child(editor)
	editor.open(profiles)
	editor._edit(false)
	editor._shift_rank(-3)
	editor._next()
	check(editor._rank_confirm.visible and editor._draft.powers.has("healing"), "Rank warning")
	editor._rank_confirm.hide()
	editor._shift_rank(5)
	editor._show_page(Editor.Page.POWERS)
	click(editor, "healing", MOUSE_BUTTON_RIGHT)
	click(editor, "throw", MOUSE_BUTTON_LEFT)
	click(editor, "healing", MOUSE_BUTTON_LEFT)
	check(editor._draft.powers == {"jump": 3, "throw": 1}, "Refund, switch, lock")
	editor._adjust_power("throw", -1)
	for pid in Profiles.DARK_CORE:
		for star in 4:
			editor._adjust_power(pid, 1)
	check(editor._draft.powers.get("deadly_sight") == 4, "Editor bonus")
	click(editor, "jump", MOUSE_BUTTON_LEFT)
	check(editor._draft.powers.jump == 4 and editor._draft.powers.has("deadly_sight"), "Neutral after bonus")
	profiles.entries[0] = editor._draft
	profiles.save(FILE)
	profiles.restore(FILE)
	check(profiles.public_data().powers == editor._draft.powers, "Public build after reload")
	editor.free()
	if failures == 0:
		print("PASS: Force stars, legacy migration, rank warning, editor, bonuses and public profiles")
	quit(1 if failures else 0)
