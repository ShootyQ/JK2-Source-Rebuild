extends RefCounted
class_name JKAudioLoader

# Pure GDScript zero-import .WAV loader (works on Godot 4.3 through 4.7+ with zero .import lag!).
# Reads standard RIFF PCM 8-bit & 16-bit mono/stereo WAV files extracted by tools/extract_jk_sounds.py.

static var _cache: Dictionary = {}


static func load_wav(filename: String, loop: bool = false) -> AudioStreamWAV:
	var key := "%s|%s" % [filename, str(loop)]
	if _cache.has(key):
		return _cache[key]

	var path := "res://assets/audio/jk/%s" % filename
	if not FileAccess.file_exists(path):
		return null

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
			channels = bytes.decode_u16(pos + 2)
			sample_rate = bytes.decode_u32(pos + 4)
			bits_per_sample = bytes.decode_u16(pos + 14)
		elif chunk_id == "data":
			pcm_data = bytes.slice(pos, pos + chunk_sz)
		pos += chunk_sz + (chunk_sz % 2)

	if pcm_data.is_empty():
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
		wav.format = AudioStreamWAV.FORMAT_8_BITS
		wav.data = signed_buf
	else:
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.data = pcm_data

	if loop:
		var bytes_per_frame: int = maxi(1, (bits_per_sample / 8) * channels)
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = wav.data.size() / bytes_per_frame

	_cache[key] = wav
	return wav
