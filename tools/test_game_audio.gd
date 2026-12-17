# godot --headless --script tools/test_game_audio.gd
extends SceneTree

const Audio := preload("res://scripts/audio/jk_audio.gd")
const Movement := preload("res://scripts/audio/movement_audio.gd")
var failed := false


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failed = true


func run() -> void:
	# Same collision structure as the OBJ converter, with three surfaces sharing a body.
	var model := MeshInstance3D.new()
	var mesh := ArrayMesh.new()
	for i in 3:
		var x := i * 3.0
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3(x-1,0,-1), Vector3(x+1,0,-1), Vector3(x,0,1)])
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		mesh.surface_set_name(i, ["fdeck", "sand", "temple"][i])
	model.mesh = mesh
	root.add_child(model)
	model.create_trimesh_collision()
	var pawn := CharacterBody3D.new()
	root.add_child(pawn)
	await physics_frame
	await physics_frame
	for i in 3:
		pawn.position.x = i * 3.0
		var kind := Movement.floor_kind(pawn, false)
		check(kind == ["metal","earth","hard"][i], "Unexpected surface %d: %s" % [i, kind])
		check(Movement.floor_kind(pawn, true) == "water", "Wet floor override")

	# Exercise exact catalog lookup in isolation from the user's extracted files.
	var temp := "user://audio_fixture_%d.wav" % Time.get_ticks_usec()
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_8_BITS
	wav.mix_rate = 11025
	wav.data = PackedByteArray([0, 1, 2, 3])
	check(wav.save_to_wav(temp) == OK, "Fixture WAV")
	Audio._indexed = true
	Audio._library["expl_06.wav"] = temp
	var clip := Audio.load_wav("explosion.wav")
	check(clip != null and clip.mix_rate == 11025 and clip.data.size() == 4, "Catalog beats alias")
	check(Audio.load_wav("explosion.wav") == clip, "Stream cache")
	check(Audio.load_wav("step_rock.wav") != null, "Fallback footstep")
	check(Audio.load_wav("nonexistent_sample.wav") == null, "Missing optional sound")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	# A cached stand-in lets us check event selection without original audio.
	var player = preload("res://scenes/player/jk_player.tscn").instantiate()
	player.name = "1"
	root.add_child(player)
	player.set_physics_process(false)
	for name in ["walkmetaldry01.wav", "runmetaldry02.wav", "stroke1.wav", "ltsaberbodyhit01.wav", "ltsaberhit01.wav", "ltsaberhit02.wav"]:
		Audio._cache[name + "|false"] = clip.duplicate()
	for i in range(1, 9):
		Audio._cache["ltsaberswing%02d.wav|false" % i] = clip.duplicate()
	player._stride("metal", false)
	check(player._step_player.stream == Audio.load_wav("walkmetaldry01.wav"), "Walk left")
	player._stride("metal", true)
	check(player._step_player.stream == Audio.load_wav("runmetaldry02.wav"), "Run right")
	player._stride("swim", false)
	check(player._step_player.stream == Audio.load_wav("stroke1.wav"), "Swim left")
	player._sync_saber_swing(0)
	var first: AudioStream = player._sfx_player.stream
	player._sync_saber_swing(1)
	check(first != null and player._sfx_player.stream != first, "Consecutive swings differ")
	player._rpc_hitmarker(false, "body")
	check(player._contact_player.stream == Audio.load_wav("ltsaberbodyhit01.wav"), "Body contact")
	player._rpc_hitmarker(false, "clash")
	check(player._contact_player.stream in [Audio.load_wav("ltsaberhit01.wav"), Audio.load_wav("ltsaberhit02.wav")], "Clash")
	player.queue_free()
	model.queue_free()
	pawn.queue_free()
	await create_timer(0.3).timeout
	await process_frame
	if not failed:
		print("PASS: material lookup, wet override, exact samples, cache and fallback")
	quit(1 if failed else 0)
