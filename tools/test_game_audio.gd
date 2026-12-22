# godot --headless --script tools/test_game_audio.gd
extends SceneTree

const Audio := preload("res://scripts/audio/jk_audio.gd")
const Mix := preload("res://scripts/audio/arena_audio.gd")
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
	for name in ["concuss5.wav", "concuss1.wav", "expl_09.wav"]:
		var backup := Audio._synth_fallback(name, false)
		check(backup != null and backup.data.count(0) < backup.data.size(), "Audible fallback " + name)
		Audio._library[name] = temp
		check(Audio.load_wav(name).mix_rate == 11025, "Original preferred " + name)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(temp))
	# A cached stand-in lets us check event selection without original audio.
	var player = preload("res://scenes/player/jk_player.tscn").instantiate()
	player.name = "1"
	root.add_child(player)
	player.set_physics_process(false)
	# Check actual SFX samples with an otherwise valid but silent local recording.
	var silent := AudioStreamWAV.new()
	var silence := PackedByteArray()
	silence.resize(22050)
	silent.data = silence
	check(player._arena_audio._secondary_sound == "concuss1.wav", "Original secondary selected")
	Audio._secondary = "concuss5.wav"
	check(Mix._select_secondary() == "concuss5.wav", "Weapon script overrides the default cue")
	Audio._secondary = "concuss1.wav"
	Audio._cache["concuss1.wav|false"] = silent
	player._arena_audio._secondary_sound = Mix._select_secondary()
	var capture := AudioEffectCapture.new()
	capture.buffer_length = 0.8
	var sfx := AudioServer.get_bus_index("SFX")
	var index := AudioServer.get_bus_effect_count(sfx)
	AudioServer.add_bus_effect(sfx, capture)
	await create_timer(0.1).timeout
	capture.clear_buffer()
	player._arena_audio.concussion(true, false, Vector3.ZERO)
	await create_timer(0.3).timeout
	var peak := 0.0
	for frame in capture.get_buffer(capture.get_frames_available()):
		peak = maxf(peak, absf(frame.x))
	AudioServer.remove_bus_effect(sfx, index)
	print("Secondary SFX peak with silent original: ", peak)
	check(peak > 0.02, "Secondary output reaches SFX even with a silent original")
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
	var mix = player._arena_audio
	for sounds in Mix.FORCE.values() + Mix.PAIN.values() + [Mix.SUPPLY.values(), Mix.OTHER]:
		for sound in sounds:
			Audio._cache[sound + "|false"] = clip.duplicate()
	check(Mix.FORCE.size() == 14, "Every Force power")
	for pid in Mix.FORCE:
		player._force._feedback(pid)
		var candidates: Array = Mix.FORCE[pid].map(func(s): return Audio.load_wav(s))
		check(mix.channels.force.stream in candidates, pid)
	for kind in Mix.SUPPLY:
		player._supply_received(kind, 1, kind)
		check(mix.channels.pickup.stream == Audio.load_wav(Mix.SUPPLY[kind]), kind)
	player.take_damage(15, 0, "Bryar Pistol")
	check(mix.channels.armor.stream == Audio.load_wav("kshieldhit01.wav"), "Shield hit")
	check(mix.channels.voice.stream in Mix.PAIN.energy.map(func(s): return Audio.load_wav(s)), "Energy damage")
	player.camera.set_meta("audio_cover", 1.0)
	mix._listener(0.25)
	check(mix._reverb.wet > 0.2, "Indoor reverb")
	player.is_submerged = true
	mix._listener(0.25)
	check(AudioServer.is_bus_effect_enabled(mix._bus, 1) and mix._filter.cutoff_hz < 1500, "Dive")
	player._rpc_on_killed("enemy", "Blaster")
	check(mix.channels.voice.stream == Audio.load_wav("kylgnb.wav"), "Underwater death")
	player._rpc_respawn(Vector3.ZERO, Vector3.ZERO)
	mix._listener(0.25)
	check(not AudioServer.is_bus_effect_enabled(mix._bus, 1), "Dry respawn")
	check(mix.channels.voice.stream == Audio.load_wav("activate01.wav"), "Respawn cue")
	var remote = preload("res://scenes/player/jk_player.tscn").instantiate()
	remote.name = "2"
	remote.set_multiplayer_authority(2)
	remote.get_node("MultiplayerSynchronizer").free()
	root.add_child(remote)
	remote.set_physics_process(false)
	remote._force._feedback("jump")
	await create_timer(0.08).timeout
	var spatial = remote._arena_audio.channels.force
	check(spatial is AudioStreamPlayer3D and spatial.bus == &"SFX", "Positional Force cast")
	remote._force.persuasion_timer = 1.0
	remote._arena_audio._physics_process(0.1)
	check(not spatial.playing, "Hidden player silenced")
	remote._arena_audio.play("weapon", "rifle_fire.wav", -3.0, "explosion.wav")
	check(not remote._arena_audio.channels.has("weapon"), "No hidden shots")
	remote.queue_free()
	var bus: int = mix._bus
	player.is_submerged = true
	mix._listener(0.25)
	player.queue_free()
	model.queue_free()
	pawn.queue_free()
	await create_timer(0.3).timeout
	check(not AudioServer.is_bus_effect_enabled(bus, 1), "Leaving underwater clears filter")
	await process_frame
	if not failed:
		print("PASS: material lookup, wet override, exact samples, cache, Force, supplies, damage, respawn, listener effects and concealment")
	quit(1 if failed else 0)
