extends Node

const Audio := preload("res://scripts/audio/jk_audio.gd")
const Movement := preload("res://scripts/audio/movement_audio.gd")

# Literal catalog spellings, including the two different Lightning abbreviations.
const FORCE := {
	"jump": ["forcejump01.wav", "forcejump02.wav"],
	"speed": ["forcespeed01.wav", "forcespeed02.wav"],
	"seeing": ["forcesee01.wav", "forcesee02.wav"],
	"pull": ["forcepull01.wav"],
	"healing": ["forcehealing01.wav"],
	"persuasion": ["forcepersuas01.wav", "forcepersuas02.wav"],
	"absorb": ["forceabsorb02.wav"],
	"protection": ["forceprotect01.wav", "forceprotect02.wav"],
	"blinding": ["forceblind01.wav"],
	"throw": ["forcethrow01.wav"],
	"grip": ["forcegrip01.wav"],
	"destruction": ["forcedestruct01.wav"],
	"deadly_sight": ["forcedsight01.wav", "forcedsight02.wav"],
	"lightning": ["forcelightnin01.wav", "forcelitning02.wav"],
}
const SUPPLY := {
	"sequencer": "thermclick01.wav", "repeater": "powerpu1.wav",
	"thermal": "thermclick01.wav", "detonator": "crpickup01.wav",
	"bacta": "bactapu1.wav", "health": "helthpu1.wav", "shield": "forcefieldon01.wav",
	"fullshield": "forcefieldon01.wav",
	"energy": "nrgpu1.wav", "concussion": "powerpu1.wav", "crossbow": "powerpu1.wav", "power": "powerpu1.wav", "rail": "crpickup01.wav",
	"bryar": "pistout1.wav", "rifle": "trprout.wav",
}
const PAIN := {
	"impact": ["kyljpd.wav","kylgtsb.wav","kylgtsc.wav","kylgtlc.wav"],
	"energy": ["kyljpa.wav","kylgtsa.wav","kylgtsc.wav","kylgtlb.wav"],
	"magic": ["kyljpa.wav","kylgtsb.wav","kylgtsc.wav","kylgtlc.wav"],
	"fire": ["kyljpd.wav","kylgtsa.wav","kylgtsb.wav","kylgtla.wav"],
}
const OTHER := ["railchargefire01.wav","railchargearm01.wav","railchargeattach.wav","railchargeempty01.wav","expl_07.wav",
	"bactause01.wav","bcfire01.wav","bcfire02.wav","kshieldhit01.wav","kbodyhit01.wav","i00ic19z.wav","i00ic21z.wav","kylgnb.wav",
	"concuss5.wav","concuss1.wav","ion_pressure.wav","expl_09.wav",
	"activate01.wav","forcedestruct02.wav","fsout1.wav",
	"i00ky106.wav","lvrclik1.wav","lvrclik2.wav","activate02.wav"]

var pawn
var local := false
var channels := {}
var _previous := Vector3.ZERO
var _travel := 0.0
var _foot := 0
var _hurt_delay := 0.0
var _depth_time := 0.0
var _hum: AudioStreamPlayer3D
var _reverb: AudioEffectReverb
var _filter: AudioEffectLowPassFilter
var _secondary_sound := ""
var _bus := -1
var _dive := 0.0


func _ready() -> void:
	pawn = get_parent()
	local = pawn.is_multiplayer_authority()
	_previous = pawn.global_position
	if local:
		_secondary_sound = _select_secondary()
		Audio.load_wav("bcchargeup.wav", true)
		Audio.load_wav("railchargefly01.wav", true)
		for group in FORCE.values() + PAIN.values() + [SUPPLY.values(), OTHER]:
			for sound in group:
				Audio.load_wav(sound)
		_bus = AudioServer.get_bus_index("SFX")
		if _bus >= 0 and AudioServer.get_bus_effect_count(_bus) >= 2:
			_reverb = AudioServer.get_bus_effect(_bus, 0) as AudioEffectReverb
			_filter = AudioServer.get_bus_effect(_bus, 1) as AudioEffectLowPassFilter
	else:
		_hum = _spatial(pawn, 14)
		_hum.stream = Audio.load_wav("saber_hum.wav", true)
		_hum.volume_db = -14


static func _spatial(parent: Node, distance: float) -> AudioStreamPlayer3D:
	var source := AudioStreamPlayer3D.new()
	source.bus = &"SFX"
	source.max_distance = distance
	source.unit_size = 4.0
	source.max_db = 0.0
	parent.add_child(source)
	return source


static func at(parent: Node, pos: Vector3, name: String, gain: float) -> void:
	var clip := Audio.load_wav(name)
	if clip == null:
		return
	var source := _spatial(parent, 32)
	source.global_position = pos
	source.stream = clip
	source.volume_db = gain
	source.finished.connect(source.queue_free)
	source.play()


func play(channel: String, sound: String, gain := -5.0, fallback := "", pitch := 1.0, loop := false) -> void:
	if not local and pawn._force.concealed_from_viewer():
		return
	var clip := Audio.load_wav(sound, loop)
	if clip == null and fallback != "":
		clip = Audio.load_wav(fallback, loop)
	if clip == null:
		return
	if not channels.has(channel):
		if local:
			var speaker := AudioStreamPlayer.new()
			speaker.bus = &"SFX"
			add_child(speaker)
			channels[channel] = speaker
		else:
			var speaker := _spatial(pawn, 22 if channel == "feet" else 45)
			speaker.position.y = 0.15 if channel == "feet" else 1.2
			channels[channel] = speaker
	var voice = channels[channel]
	voice.stream = clip
	voice.volume_db = gain
	voice.pitch_scale = pitch
	voice.play()


static func _select_secondary() -> String:
	var cue := Audio.secondary_cue()
	var clip := Audio.load_wav(cue)
	if clip != null:
		var samples := clip.data
		if samples.count(0) < samples.size():
			return cue
	return "ion_pressure.wav"


func concussion(focused: bool, impact: bool, point: Vector3) -> void:
	if not local and pawn._force.concealed_from_viewer():
		return
	if focused:
		if _secondary_sound.is_empty():
			_secondary_sound = _select_secondary()
		play("concussion_alt", _secondary_sound, -2.0)
		return
	play("weapon", Audio.CONCUSSION_FIRE, -2.0)
	if impact:
		# exp_conc.snd emits a separate positional sound on creation.
		at(pawn, point, "expl_09.wav", -3.0)


func cast(pid: String) -> void:
	if not FORCE.has(pid) or (pid == "persuasion" and not local):
		return
	var fallback: String = {"jump":"force_jump.wav","speed":"force_speed.wav","throw":"force_throw.wav",
		"destruction":"explosion.wav","lightning":"saber_swing.wav","grip":"saber_off.wav"}.get(pid, "saber_on.wav")
	play("force", FORCE[pid].pick_random(), -5.0, fallback)


func hurt(shielded: bool, kind: String) -> void:
	if _hurt_delay > 0.0:
		return
	_hurt_delay = 0.25
	if shielded:
		play("armor", "kshieldhit01.wav", -7.0)
	if kind in PAIN:
		play("voice", PAIN[kind].pick_random(), -7.0, "kbodyhit01.wav")


func death() -> void:
	if _hum:
		_hum.stop()
	for voice in channels.values():
		voice.stop()
	var sound := "kylgnb.wav" if pawn.is_submerged else ("i00ic19z.wav" if pawn.character_id == "bear" else "i00ic21z.wav")
	play("voice", sound, -4.0, "land_hard.wav")


func respawn() -> void:
	_hurt_delay = 0.0
	_depth_time = 0.0
	_previous = pawn.global_position
	_travel = 0.0
	play("voice", "activate01.wav", -6.0, "saber_on.wav")


func _physics_process(delta: float) -> void:
	_hurt_delay = maxf(0, _hurt_delay - delta)
	if local:
		_listener(delta)
		return
	var displacement: Vector3 = pawn.global_position - _previous
	_previous = pawn.global_position
	if pawn.is_dead:
		return
	if pawn._force.concealed_from_viewer():
		if _hum.playing:
			_hum.stop()
		for voice in channels.values():
			if voice.playing:
				voice.stop()
		return
	var active: bool = pawn.current_weapon == 1 and pawn.saber_active
	if active and _hum.stream and not _hum.playing:
		_hum.play()
	elif not active and _hum.playing:
		_hum.stop()
	# Use replicated travel, avoiding packets for each footfall or stroke.
	if displacement.length_squared() > 16 or pawn._current_anim not in ["Running","Walking","Swim_Forward"]:
		_travel = 0.0
		return
	var swim: bool = pawn._current_anim == "Swim_Forward"
	_travel += displacement.length() if swim else Vector2(displacement.x, displacement.z).length()
	if _travel < (3.0 if swim else pawn.base_speed * 0.34):
		return
	_travel = 0
	var kind: String = "swim" if swim else pawn._ground_sound()
	var index := _foot + (2 if pawn._current_anim == "Running" else 0)
	_foot = 1 - _foot
	play("feet", Movement.STEPS[kind][index], -7.0)


func _listener(delta: float) -> void:
	var underwater: bool = pawn.is_submerged and not pawn.is_dead
	if underwater:
		_depth_time += delta
	else:
		if _depth_time > 4.0 and not pawn.is_dead:
			play("voice", "i00ky106.wav", -9.0)
		_depth_time = 0.0
	if not _filter or not _reverb:
		return
	var cover: float = pawn.camera.get_meta("audio_cover", 0.0)
	var previous := _dive
	_dive = move_toward(_dive, 1.0 if underwater else 0.0, delta * 5)
	var wet := lerpf(0.03, 0.23, cover) * (1.0 - _dive)
	if not is_equal_approx(_reverb.wet, wet):
		_reverb.wet = wet
	if previous == _dive:
		return
	_filter.cutoff_hz = 20000.0 * pow(0.065, _dive)
	if previous == 0 or _dive == 0:
		AudioServer.set_bus_effect_enabled(_bus, 1, _dive > 0.0)


func _exit_tree() -> void:
	if _reverb and _filter:
		_reverb.wet = 0.0
		_filter.cutoff_hz = 20000
		AudioServer.set_bus_effect_enabled(_bus, 1, false)
