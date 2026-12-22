extends RefCounted
class_name JKAudioLoader

# Pure GDScript zero-import .WAV loader (works on Godot 4.3 through 4.7+ with zero .import lag!).
# Reads standard RIFF PCM 8-bit & 16-bit mono/stereo WAV files extracted by tools/extract_jk_sounds.py.

static var _cache: Dictionary = {}


const ROOT := "res://assets/audio/jk/"
const ORIGINALS := {
	"td_arm.wav": "thermclick01.wav", "td_beep.wav": "thermclick02.wav",
	"td_throw.wav": "thermalthrow01.wav", "td_bounce.wav": "thermal1.wav",
	"explosion.wav": "expl_06.wav", "force_throw.wav": "forcethrow01.wav",
	"rifle_fire.wav": "trprsht1.wav", "bryar_fire.wav": "pistol-1.wav",
	"weapon_swap.wav": "putweaponaway01.wav",
	"saber_on.wav": "ltsaberon01.wav", "saber_off.wav": "ltsaberoff01.wav",
	"saber_hum.wav": "ltsaberlp01.wav", "saber_swing.wav": "ltsaberswing01.wav",
}
static var _library := {}
static var _indexed := false
const CONCUSSION_FIRE := "concuss5.wav"
static var _secondary := CONCUSSION_FIRE


static func _index_library() -> void:
	if _indexed:
		return
	_indexed = true
	var path := ROOT + "library/catalog.json"
	if not FileAccess.file_exists(path):
		return
	var data = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or not data.get("files") is Array:
		return
	var cue := str(data.get("concussion_secondary", "")).to_lower()
	var selection := ROOT + "library/secondary.txt"
	if FileAccess.file_exists(selection):
		var preferred := FileAccess.get_file_as_string(selection).strip_edges().to_lower()
		if preferred.is_valid_filename() and preferred.ends_with(".wav"):
			cue = preferred
	if cue.is_valid_filename() and cue.ends_with(".wav"):
		_secondary = cue
	for row in data.files:
		if not row is Dictionary:
			continue
		var name := str(row.get("source", "")).get_file().to_lower()
		var file := str(row.get("file", ""))
		if name.ends_with(".wav") and file.is_valid_filename() and file.ends_with(".wav") and not _library.has(name):
			_library[name] = ROOT + "library/" + file


static func secondary_cue() -> String:
	_index_library()
	return _secondary if _library.has(_secondary) else CONCUSSION_FIRE


static func load_wav(filename: String, loop: bool = false) -> AudioStreamWAV:
	var key := "%s|%s" % [filename, loop]
	if _cache.has(key):
		return _cache[key]
	_index_library()
	var source: String = ORIGINALS.get(filename, filename)
	var wav: AudioStreamWAV
	if _library.has(source):
		wav = _decode(_library[source], loop)
	if wav == null and FileAccess.file_exists(ROOT + filename):
		wav = _decode(ROOT + filename, loop)
	if wav == null:
		wav = _synth_fallback(filename, loop)
	_cache[key] = wav
	return wav


static func _decode(path: String, loop: bool) -> AudioStreamWAV:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	var bytes := f.get_buffer(f.get_length())
	if bytes.size() < 44:
		return null
	if bytes.slice(0, 4).get_string_from_ascii() != "RIFF" or bytes.slice(8, 12).get_string_from_ascii() != "WAVE":
		return null

	var channels: int = 1
	var sample_rate: int = 22050
	var bits_per_sample: int = 16
	var pcm_data := PackedByteArray()

	var pos: int = 12
	while pos + 8 <= bytes.size():
		var chunk_id := bytes.slice(pos, pos + 4).get_string_from_ascii()
		var chunk_sz: int = bytes.decode_u32(pos + 4)
		pos += 8
		if pos + chunk_sz > bytes.size():
			chunk_sz = bytes.size() - pos
		if chunk_id == "fmt " and chunk_sz >= 16:
			if bytes.decode_u16(pos) != 1:
				return null
			channels = bytes.decode_u16(pos + 2)
			sample_rate = bytes.decode_u32(pos + 4)
			bits_per_sample = bytes.decode_u16(pos + 14)
		elif chunk_id == "data":
			pcm_data = bytes.slice(pos, pos + chunk_sz)
		pos += chunk_sz + (chunk_sz % 2)

	if pcm_data.is_empty() or channels not in [1, 2] or bits_per_sample not in [8, 16] or sample_rate <= 0:
		return null

	var wav := AudioStreamWAV.new()
	wav.mix_rate = sample_rate
	wav.stereo = (channels >= 2)
	if bits_per_sample == 8:
		# Classic 1997 JK 8-bit WAVs are unsigned [0..255]; Godot FORMAT_8_BITS expects signed [-128..127]!
		var signed_buf := PackedByteArray()
		signed_buf.resize(pcm_data.size())
		for i in range(pcm_data.size()):
			signed_buf[i] = (pcm_data[i] + 128) & 0xFF
		if loop:
			var frames := signed_buf.size() / maxi(1, channels)
			var fade := mini(256, frames / 4)
			for f_idx in range(fade):
				var gain := float(f_idx) / float(maxi(1, fade))
				for c in range(channels):
					var i0 := f_idx * channels + c
					var i1 := (frames - 1 - f_idx) * channels + c
					var s0 := signed_buf[i0] if signed_buf[i0] < 128 else signed_buf[i0] - 256
					var s1 := signed_buf[i1] if signed_buf[i1] < 128 else signed_buf[i1] - 256
					signed_buf[i0] = int(round(float(s0) * gain)) & 0xFF
					signed_buf[i1] = int(round(float(s1) * gain)) & 0xFF
		wav.format = AudioStreamWAV.FORMAT_8_BITS
		wav.data = signed_buf
	else:
		var out16 := pcm_data.duplicate()
		if loop:
			var frames := out16.size() / maxi(2, channels * 2)
			var fade := mini(256, frames / 4)
			for f_idx in range(fade):
				var gain := float(f_idx) / float(maxi(1, fade))
				for c in range(channels):
					var b0 := (f_idx * channels + c) * 2
					var b1 := ((frames - 1 - f_idx) * channels + c) * 2
					out16.encode_s16(b0, int(round(float(out16.decode_s16(b0)) * gain)))
					out16.encode_s16(b1, int(round(float(out16.decode_s16(b1)) * gain)))
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.data = out16

	if loop:
		var bytes_per_frame: int = maxi(1, (bits_per_sample / 8) * channels)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / bytes_per_frame

	return wav


static func _synth_fallback(filename: String, loop: bool) -> AudioStreamWAV:
	# Pure-GDScript Star Wars synthesizer fallback so lightsaber, footsteps, landings,
	# weapon swaps & explosion sounds ALWAYS work even if an OG .WAV wasn't extracted yet!
	var supported := [
		"beep1.wav", "lgclick1.wav", "ion_pressure.wav", "concuss1.wav", "concuss5.wav", "expl_09.wav",
		"saber_on.wav", "saber_off.wav", "saber_hum.wav", "saber_swing.wav",
		"explosion.wav", "step_rock.wav", "land_soft.wav", "land_hard.wav", "weapon_swap.wav",
		"td_arm.wav", "td_beep.wav", "td_bounce.wav", "td_throw.wav"
	]
	if filename not in supported:
		return null

	var sr: int = 22050
	var dur: float = 0.55
	if filename == "beep1.wav":
		dur = 0.065
	elif filename == "lgclick1.wav":
		dur = 0.14
	elif filename == "saber_hum.wav":
		dur = 1.0 # exact integer cycles of 82Hz / 164Hz for clickless loop
	elif filename == "saber_on.wav":
		dur = 0.65
	elif filename == "saber_off.wav":
		dur = 0.48
	elif filename == "saber_swing.wav":
		dur = 0.36
	elif filename in ["explosion.wav", "expl_09.wav"]:
		dur = 1.35
	elif filename in ["concuss5.wav", "concuss1.wav"]:
		dur = 0.58 if filename == "concuss5.wav" else 0.34
	elif filename == "step_rock.wav":
		dur = 0.14
	elif filename == "land_soft.wav":
		dur = 0.22
	elif filename == "land_hard.wav":
		dur = 0.38
	elif filename == "weapon_swap.wav":
		dur = 0.16
	elif filename == "td_arm.wav":
		dur = 0.22
	elif filename == "td_beep.wav":
		dur = 0.11
	elif filename == "td_bounce.wav":
		dur = 0.15
	elif filename == "td_throw.wav":
		dur = 0.20

	var n: int = int(sr * dur)
	var buf := PackedByteArray()
	buf.resize(n * 2)
	var phase1: float = 0.0
	var phase2: float = 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 42

	for i in range(n):
		var t: float = float(i) / float(sr)
		var u: float = float(i) / float(max(1, n - 1))
		var s: float = 0.0

		if filename == "beep1.wav":
			s = sin(TAU * (850.0 + 85.0 * u) * t) * sin(PI * u) * 0.42
		elif filename == "ion_pressure.wav":
			# Descending pressure sweep with six attacks spaced like the visual rings.
			var pulse := minf(floor(t / 0.038), 5.0)
			var age := t - pulse * 0.038
			var attack := (1.0 - exp(-age * 900.0)) * exp(-age * 52.0)
			var freq := 96.0 + 630.0 * exp(-t * 12.0)
			phase1 += TAU * freq / sr
			phase2 += TAU * (freq * 1.98 + 11.0) / sr
			var tone := sin(phase1) * 0.54 + sin(phase2) * 0.24
			var air := rng.randf_range(-1.0, 1.0) * 0.14 * attack
			s = (tone * (0.5 + 0.6 * attack) + air) * (1.0 - exp(-t * 800.0)) * pow(1.0 - u, 1.6)
		elif filename in ["concuss5.wav", "concuss1.wav"]:
			var focused := filename == "concuss1.wav"
			var freq := 165.0 + 1660.0 * exp(-u * 8.0) if focused else 62.0 + 420.0 * exp(-u * 14.0)
			phase1 += TAU * freq / sr
			var pulse := sin(phase1) * 0.62 + sin(phase1 * 2.04) * 0.22
			var snap := rng.randf_range(-1.0, 1.0) * exp(-u * 28.0)
			s = (pulse * exp(-u * 4.0) + snap * 0.45) * (1.0 - u)
		elif filename == "lgclick1.wav":
			var tap := rng.randf_range(-1.0, 1.0) * exp(-u * 60.0)
			s = tap * 0.45 + sin(TAU * 435.0 * t) * exp(-u * 6.0) * 0.65
			s += sin(TAU * 870.0 * t) * sin(PI * u) * 0.18
		elif filename == "saber_hum.wav":
			# Classic twin-oscillator Jedi lightsaber idle hum (82 Hz + 164 Hz + subtle 4 Hz pulse)
			var pulse := 0.86 + 0.14 * sin(TAU * 4.0 * t)
			s = (sin(TAU * 82.0 * t) * 0.42 + sin(TAU * 164.0 * t) * 0.24 + sin(TAU * 246.0 * t) * 0.10) * pulse * 0.45
		elif filename == "saber_on.wav":
			# Iconic snap-hiss ignition: crisp plasma crackle + rising twin-harmonic hum!
			var env := clampf(u * 12.0, 0.0, 1.0) * (1.0 - maxf(0.0, (u - 0.65) / 0.35))
			var freq := lerpf(58.0, 92.0, pow(u, 0.45))
			phase1 += TAU * freq / float(sr)
			phase2 += TAU * (freq * 2.02) / float(sr)
			var hiss := rng.randf_range(-1.0, 1.0) * exp(-t * 9.5) * 0.65
			s = ((sin(phase1) * 0.55 + sin(phase2) * 0.32) * env + hiss) * 0.65
		elif filename == "saber_off.wav":
			# Smooth falling lightsaber power-down retract
			var env := (1.0 - u) * (1.0 - u * 0.3)
			var freq := lerpf(92.0, 38.0, u)
			phase1 += TAU * freq / float(sr)
			phase2 += TAU * (freq * 1.98) / float(sr)
			s = (sin(phase1) * 0.55 + sin(phase2) * 0.28) * env * 0.6
		elif filename == "saber_swing.wav":
			# Classic Doppler "vwoom!" lightsaber slash swoosh
			var bell := sin(u * PI)
			var freq := 84.0 + 78.0 * pow(bell, 1.4)
			phase1 += TAU * freq / float(sr)
			phase2 += TAU * (freq * 2.03) / float(sr)
			var air := rng.randf_range(-1.0, 1.0) * bell * 0.16
			s = ((sin(phase1) * 0.55 + sin(phase2) * 0.35) * bell + air) * 0.72
		elif filename in ["explosion.wav", "expl_09.wav"]:
			# Punchy Star Wars Thermal Detonator blast: sharp plasma crack + deep seismic shockwave + debris rumble
			var shock_env := exp(-t * 2.8)
			var sub_freq := lerpf(118.0, 22.0, pow(u, 0.55))
			phase1 += TAU * sub_freq / float(sr)
			var crack := rng.randf_range(-1.0, 1.0) * exp(-t * 18.0) * 0.85
			var roar := rng.randf_range(-1.0, 1.0) * exp(-t * 3.4) * 0.52
			var metallic := sin(TAU * lerpf(420.0, 85.0, u) * t) * exp(-t * 11.0) * 0.24
			s = (sin(phase1) * 0.82 * shock_env + crack + roar + metallic) * 0.92
		elif filename == "step_rock.wav":
			# Crisp desert boot step on sandy sandstone (low heel thud + dry grit crunch)
			var thud := sin(TAU * lerpf(115.0, 52.0, u) * t) * exp(-t * 32.0) * 0.42
			var grit := rng.randf_range(-1.0, 1.0) * exp(-t * 24.0) * 0.28
			s = (thud + grit) * 0.72
		elif filename == "land_soft.wav":
			# Weighty two-boot landing thud on canyon rock
			var thud := sin(TAU * lerpf(105.0, 42.0, u) * t) * exp(-t * 18.0) * 0.65
			var grit := rng.randf_range(-1.0, 1.0) * exp(-t * 16.0) * 0.32
			s = (thud + grit) * 0.82
		elif filename == "land_hard.wav":
			# Heavy high-fall drop impact + sliding gravel crunch
			var thud := sin(TAU * lerpf(88.0, 28.0, pow(u, 0.7)) * t) * exp(-t * 10.5) * 0.85
			var crunch := rng.randf_range(-1.0, 1.0) * exp(-t * 9.0) * 0.48
			s = (thud + crunch) * 0.92
		elif filename == "weapon_swap.wav":
			# Tactile metallic blaster/hilt draw click + cloth slide
			var slide := rng.randf_range(-1.0, 1.0) * sin(u * PI) * 0.14
			var click := 0.0
			if u > 0.55:
				var cu := (u - 0.55) / 0.45
				click = sin(TAU * lerpf(920.0, 480.0, cu) * (t - dur * 0.55)) * exp(-cu * 14.0) * 0.45
			s = (slide + click) * 0.75
		elif filename == "td_arm.wav":
			# Iconic Star Wars Thermal Detonator thumb-switch click + rising armed electronic chirp!
			var sw_click := sin(TAU * 1150.0 * t) * exp(-t * 55.0) * 0.55
			var chirp := 0.0
			if u > 0.25:
				var cu := (u - 0.25) / 0.75
				var f := lerpf(980.0, 1760.0, cu)
				phase1 += TAU * f / float(sr)
				chirp = (sin(phase1) * 0.52 + sin(phase1 * 1.5) * 0.22) * sin(cu * PI)
			s = (sw_click + chirp) * 0.72
		elif filename == "td_beep.wav":
			# Classic OG Thermal Detonator pulsing high-tech warning beep
			var env := sin(u * PI)
			s = (sin(TAU * 1480.0 * t) * 0.55 + sin(TAU * 2220.0 * t) * 0.28) * env * 0.65
		elif filename == "td_bounce.wav":
			# Hollow titanium sphere metallic clink on canyon stone
			var ring := (sin(TAU * 1340.0 * t) * 0.45 + sin(TAU * 2180.0 * t) * 0.30 + sin(TAU * 620.0 * t) * 0.25) * exp(-t * 28.0)
			var tap := rng.randf_range(-1.0, 1.0) * exp(-t * 50.0) * 0.30
			s = (ring + tap) * 0.80
		elif filename == "td_throw.wav":
			# Snappy overhand throw air whoosh
			var bell := sin(u * PI)
			var f := lerpf(260.0, 110.0, u)
			phase1 += TAU * f / float(sr)
			var air := rng.randf_range(-1.0, 1.0) * bell * 0.38
			s = (sin(phase1) * bell * 0.25 + air) * 0.72

		var sample_i16 := int(clampf(s, -0.98, 0.98) * 32767.0)
		buf.encode_s16(i * 2, sample_i16)

	var wav := AudioStreamWAV.new()
	wav.mix_rate = sr
	wav.stereo = false
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.data = buf
	if loop:
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = n
	return wav
