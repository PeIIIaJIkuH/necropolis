extends Node

const RATE: int = 16000
const WAV_RATE: int = 32000
const VOICES: int = 16
const RESERVED_SHOT_VOICES: int = 2
const WAV_GROUPS := {
	"metal": 3, "hide": 3, "bone": 3, "bow": 3,
	"fall_armor": 1, "fall_hound": 1, "fall_bone": 1,
	"lift": 1, "drop": 1, "return": 1,
}
const VOLUME_DB := {
	"shot": -10.0, "hit": -11.0, "death": -9.0,
	"lift": -12.0, "drop": -11.0, "move": -14.0, "return": -12.0,
	"start": -11.0, "breach": -11.0, "rite": -11.0,
}

static var _crypt: AudioStreamWAV

var muted: bool = false
var _ambient: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _samples: Dictionary = {}
var _next_variant: Dictionary = {}

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		_prepare_audio()

func _prepare_audio() -> void:
	_load_effects()
	_samples["start"] = [_render("start", 0.85)]
	_samples["breach"] = [_render("breach", 0.62)]
	_samples["rite"] = [_render("rite", 0.9)]
	if _crypt == null:
		_crypt = _render("crypt", 8.0, true)
	_ambient = AudioStreamPlayer.new()
	_ambient.stream = _crypt
	_ambient.volume_db = -13.0
	add_child(_ambient)
	_ambient.play()
	_ambient.stream_paused = muted
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_voices.append(player)

func _load_effects() -> void:
	for group in WAV_GROUPS:
		var variants: Array[AudioStreamWAV] = []
		var count: int = WAV_GROUPS[group]
		for i in range(1, count + 1):
			var stem: String = group if count == 1 else "%s_%d" % [group, i]
			var stream := _load_wav("res://audio/%s.wav" % stem)
			if stream != null:
				variants.append(stream)
		if not variants.is_empty():
			_samples[group] = variants
			_next_variant[group] = randi_range(0, variants.size() - 1)

func _load_wav(path: String) -> AudioStreamWAV:
	var stream: AudioStreamWAV
	# A checkout can have .import files before it has an import cache.
	if FileAccess.file_exists(path):
		stream = AudioStreamWAV.load_from_file(path)
	elif ResourceLoader.exists(path, "AudioStreamWAV"):
		# ResourceLoader.exists() also accepts an orphaned import sidecar.
		var sidecar := path + ".import"
		if FileAccess.file_exists(sidecar):
			var config := ConfigFile.new()
			if config.load(sidecar) != OK:
				return null
			var imported: String = config.get_value("remap", "path", "")
			if not imported.is_empty() and not FileAccess.file_exists(imported):
				return null
		stream = ResourceLoader.load(path, "AudioStreamWAV") as AudioStreamWAV
	if stream == null:
		return null
	if stream.stereo or stream.mix_rate != WAV_RATE or stream.format != AudioStreamWAV.FORMAT_16_BITS or stream.get_length() <= 0.0:
		push_warning("Expected a nonempty mono PCM16 WAV at 32 kHz: " + path)
		return null
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return stream

func _exit_tree() -> void:
	shutdown()

func shutdown() -> void:
	if _ambient != null:
		_ambient.stop()
		_ambient.stream = null
	for player in _voices:
		player.stop()
		player.stream = null
	_samples.clear()
	_next_variant.clear()

func toggle() -> void:
	muted = not muted
	if _ambient != null:
		_ambient.stream_paused = muted
	if muted:
		clear()
	else:
		play("move")

func clear() -> void:
	for player in _voices:
		player.stop()

func play(kind: String, target_kind: String = "") -> void:
	if muted:
		return
	var group := _sample_group(kind, target_kind)
	if not _samples.has(group):
		return

	var player: AudioStreamPlayer
	var active := 0
	for i in _voices.size():
		var voice := _voices[i]
		if voice.playing:
			active += 1
		elif player == null and (kind == "shot" or i < VOICES - RESERVED_SHOT_VOICES):
			player = voice
	# Keep playing voices intact, including two shots requested in the same frame.
	if player == null:
		return

	var variants: Array = _samples[group]
	var index: int = _next_variant.get(group, 0)
	_next_variant[group] = (index + 1) % variants.size()
	player.stream = variants[index]
	player.pitch_scale = randf_range(0.98, 1.02)
	player.set_meta("base_volume_db", VOLUME_DB[kind])
	# Reduce the sum as overlapping attacks build up. Keep the gain until the next attack.
	var stack_db := -linear_to_db(maxf(1.0, (active + 1) / 1.5))
	player.volume_db = float(player.get_meta("base_volume_db")) + stack_db
	for voice in _voices:
		if voice.playing:
			voice.volume_db = float(voice.get_meta("base_volume_db")) + stack_db
	player.play()

func _sample_group(kind: String, target_kind: String) -> String:
	match kind:
		"hit":
			match target_kind:
				"knight", "guard": return "metal"
				"hound": return "hide"
				_: return "bone"
		"death":
			match target_kind:
				"knight", "guard": return "fall_armor"
				"hound": return "fall_hound"
				_: return "fall_bone"
		"shot": return "bow"
		"move": return "drop"
		"start", "breach", "rite", "lift", "drop", "return": return kind
		_: return ""

static func _render(kind: String, duration: float, loop: bool = false) -> AudioStreamWAV:
	var count := int(duration * RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 171
	var wind := 0.0
	for i in count:
		var t := float(i) / RATE
		var noise := random.randf_range(-1.0, 1.0)
		wind = lerpf(wind, noise, 0.014)
		var remaining := 1.0 - t / duration
		var attack := minf(t * 130.0, 1.0)
		var sample := 0.0
		match kind:
			"crypt":
				var cycle := t / duration * TAU
				var pulse := (0.75 + 0.25 * cos(cycle * 3.0))
				sample = (0.27 * sin(TAU * 42.0 * t + 0.25 * sin(cycle)) +
					0.16 * sin(TAU * 63.0 * t) + 0.08 * sin(TAU * 84.0 * t - sin(cycle))) * pulse
				sample += wind * 1.35 * pow(sin(cycle * 0.5), 2.0)
				var drip := fposmod(t + 0.20, 2.0)
				sample += 0.095 * sin(TAU * 540.0 * drip) * exp(-22.0 * drip) * minf(drip * 70.0, 1.0)
			"start", "breach":
				sample = (sin(TAU * (62.0 - 15.0 * t) * t) * 0.56 +
					sin(TAU * 126.0 * t) * 0.21 + noise * exp(-18.0 * t) * 0.12) * attack * pow(remaining, 1.8)
			"rite":
				var frequency := 246.0
				sample = (sin(TAU * frequency * t) * 0.34 + sin(TAU * frequency * 1.5 * t) * 0.19 +
					sin(TAU * frequency * 2.01 * t) * 0.09) * attack * pow(remaining, 2.1)
		data.encode_s16(i * 2, int(clampf(sample, -1.0, 1.0) * 28000))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = data
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = count
	return stream
