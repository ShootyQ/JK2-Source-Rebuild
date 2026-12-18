# godot --headless --script tools/test_characters.gd
extends SceneTree

const Profiles := preload("res://scripts/player/character_profiles.gd")
const Editor := preload("res://scripts/ui/character_editor.gd")

# Never touch a developer's own roster.
class TestProfiles extends Profiles:
	func save(_path := FILE) -> Error:
		return super.save("user://test_characters.json")


func _initialize() -> void:
	run.call_deferred()


func run() -> void:
	var profiles := TestProfiles.new()
	var editor := Editor.new()
	root.add_child(editor)
	editor.open(profiles)
	editor._name.text = "ShootyQ"
	editor._edit(true)
	editor._name.text = "Force 8"
	editor._shift_rank(-2)
	editor._next()
	for child in editor._canvas.get_children():
		if child is Button and child.text == "›" and (child.position.x < 600 or child.position.x > 1600):
			child.pressed.emit()
	editor._show_page(Editor.Page.POWERS)
	var icons := {}
	for child in editor._canvas.get_children():
		if child is TextureRect and child.texture and child.texture.resource_path.begins_with("res://assets/ui/powers/"):
			icons[child.texture.resource_path] = true
	if icons.size() != 14:
		fail("Expected fourteen distinct Force power icons")
		return
	editor._show_page(Editor.Page.GEAR)
	editor._save()
	var check := Profiles.new()
	check.restore("user://test_characters.json")
	if check.entries.size() != 3 or check.entries[check.selected].name != "Force 8" or check.public_data() != {
		"nickname": "ShootyQ", "rank": 8, "model": "bear", "saber": "carlson", "powers": {}, "pack": "sparkle"}:
		fail("Failed to save independent character, saber, nickname and rank")
		return
	editor._edit(false)
	editor._name.text = "Renamed"
	editor._next()
	editor._save()
	if profiles.entries.size() != 3 or profiles.entries[2].name != "Renamed":
		fail("Failed to edit in place")
		return
	editor._edit(false)
	editor._name.text = "Cancelled"
	editor._show_page(Editor.Page.LIST)
	if profiles.entries[2].name != "Renamed":
		fail("Cancelled edit changed saved data")
		return
	editor._remove()
	check.restore("user://test_characters.json")
	if check.entries.size() != 2 or check.selected != 1:
		fail("Removal did not persist")
		return
	editor.queue_free()
	await process_frame
	var lobby := preload("res://scenes/main.tscn").instantiate()
	root.add_child(lobby)
	for rank in 9:
		var data := check.public_data()
		data.rank = rank
		data.saber = "bear"
		data.pack = "reaper"
		var player: Node = lobby._make_player({"id": 1, "profile": data, "spawn": Transform3D.IDENTITY})
		root.add_child(player)
		if player.pack_id != "reaper" or player.max_mana != rank * 50 or player.force_mana != player.max_mana \
				or player.mana_regen_rate != 0.5 * rank or player.force_stars != 3 * rank \
				or player.player_name != "ShootyQ" or player.character_id != "carlson" \
				or player.saber_color != Profiles.SABERS.bear.color:
			fail("Spawn mismatch at rank %d" % rank)
			return
		player.free()
	lobby.queue_free()
	await create_timer(0.4).timeout
	print("PASS: private configurations, selection, edit, cancel, removal, mixed presets and all nine ranks")
	quit()


func fail(message: String) -> void:
	push_error(message)
	quit(1)
