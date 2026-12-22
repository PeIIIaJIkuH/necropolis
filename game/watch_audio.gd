extends Node

const AMBIENT_RATE: int = 16000
const AMBIENT_VOLUME_DB: float = -16.0
const WAV_RATE: int = 32000
const VOICES: int = 16
const RESERVED_SHOT_VOICES: int = 2
# Even full-scale PCM peaks can sum safely with the wind.
const EFFECT_PEAK_LIMIT := 0.82
const MIX_PATH := "user://mix.cfg"
const DEFAULT_LEVELS := {"battle": 55, "ui": 55, "ambient": 0}
const BATTLE_CUES := ["start", "hit", "shot", "death", "breach", "pop", "snap"]
const REPEAT_INTERVAL_MS := {"hit": 85, "shot": 100}
const REPEAT_VOICES := 3
const WAV_GROUPS := {
	"metal": 3, "hide": 3, "bone": 3, "bow": 3,
	"fall_armor": 1, "fall_hound": 1, "fall_bone": 1,
	"lift": 1, "drop": 1, "move": 1, "return": 1,
	"pop": 1, "snap": 1, "start": 1, "breach": 1, "rite": 1,
}
const VOLUME_DB := {
	"shot": -7.5, "hit": -7.5, "death": -7.5,
	"lift": -15.0, "drop": -13.0, "move": -18.0, "return": -14.0,
	"pop": -9.0, "snap": -8.5,
	"start": -11.0, "breach": -11.0, "rite": -11.0,
}

static var _wind: AudioStreamWAV

var muted: bool = false:
	set(value):
		muted = value
		_update_ambient()
		if muted:
			clear()

var _levels := DEFAULT_LEVELS.duplicate()
var _last_attack_ms: Dictionary[String, int] = {}
var _ambient: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _samples: Dictionary = {}
var _next_variant: Dictionary = {}

func _ready() -> void:
	if DisplayServer.get_name() != "headless":
		_load_levels()
		_prepare_audio()

func get_level(channel: String) -> int:
	return _levels.get(channel, 0)

func set_level(channel: String, percent: int) -> void:
	var level := clampi(percent, 0, 100)
	if not _levels.has(channel) or level == _levels[channel]:
		return
	_levels[channel] = level
	_update_ambient()
	_mix_voices()
	if DisplayServer.get_name() != "headless":
		var config := ConfigFile.new()
		for key in _levels:
			config.set_value("levels", key, _levels[key])
		var error := config.save(MIX_PATH)
		if error != OK:
			push_warning("Could not save audio levels: " + error_string(error))

func _load_levels() -> void:
	var config := ConfigFile.new()
	if config.load(MIX_PATH) != OK:
		return
	for key in DEFAULT_LEVELS:
		var value: Variant = config.get_value("levels", key, DEFAULT_LEVELS[key])
		if (value is int or value is float) and is_finite(float(value)):
			_levels[key] = roundi(clampf(float(value), 0.0, 100.0))

func _prepare_audio() -> void:
	_load_effects()
	if _wind == null:
		_wind = _render_ambient()
	_ambient = AudioStreamPlayer.new()
	_ambient.stream = _wind
	add_child(_ambient)
	_update_ambient()
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		_voices.append(player)

func _update_ambient() -> void:
	if _ambient == null or _ambient.stream == null:
		return
	var level := get_level("ambient")
	if level == 0:
		_ambient.stop()
		return
	_ambient.volume_db = AMBIENT_VOLUME_DB + linear_to_db(level / 100.0)
	if not muted and not _ambient.playing:
		_ambient.play()
	_ambient.stream_paused = muted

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
	var source_exists := FileAccess.file_exists(path)
	if source_exists:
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
	# Import can compress a PCM16 source (for example, to Godot's default QOA).
	if stream.stereo or stream.mix_rate != WAV_RATE or stream.get_length() <= 0.0 \
			or (source_exists and stream.format != AudioStreamWAV.FORMAT_16_BITS):
		push_warning("Expected a nonempty mono WAV at 32 kHz with a PCM16 source: " + path)
		return null
	stream.loop_mode = AudioStreamWAV.LOOP_DISABLED
	return stream

func _exit_tree() -> void:
	shutdown()

func shutdown() -> void:
	clear()
	if _ambient != null:
		_ambient.stop()
		_ambient.stream = null
	for player in _voices:
		player.stream = null
	_samples.clear()
	_next_variant.clear()

func toggle() -> void:
	muted = not muted
	if not muted:
		play("move")

func clear() -> void:
	for player in _voices:
		player.stop()
	_last_attack_ms.clear()

func play(kind: String, target_kind: String = "") -> void:
	if muted:
		return
	var group := _sample_group(kind, target_kind)
	var channel := "battle" if kind in BATTLE_CUES else "ui"
	if not _samples.has(group) or get_level(channel) == 0:
		return

	var now := Time.get_ticks_msec()
	var repeat_interval: int = REPEAT_INTERVAL_MS.get(kind, 0)
	var elapsed: int = now - _last_attack_ms.get(group, now - repeat_interval)
	var rapid_repeat := elapsed < repeat_interval
	var player: AudioStreamPlayer
	var matching := 0
	for i in _voices.size():
		var voice := _voices[i]
		if voice.playing:
			if voice.get_meta("group") == group:
				matching += 1
		elif player == null and (kind == "shot" or i < VOICES - RESERVED_SHOT_VOICES):
			player = voice
	if player == null or (rapid_repeat and matching >= REPEAT_VOICES):
		return
	if repeat_interval > 0:
		_last_attack_ms[group] = now

	var variants: Array = _samples[group]
	var index: int = _next_variant[group]
	_next_variant[group] = (index + 1) % variants.size()
	player.stream = variants[index]
	player.pitch_scale = randf_range(0.98, 1.02)
	var gain := db_to_linear(VOLUME_DB[kind])
	if rapid_repeat and matching > 0:
		gain *= lerpf(0.35, 1.0, float(elapsed) / repeat_interval)
	player.set_meta("gain", gain)
	player.set_meta("channel", channel)
	player.set_meta("group", group)
	_mix_voices(player)
	player.play()

func _mix_voices(incoming: AudioStreamPlayer = null) -> void:
	var gains: Dictionary[AudioStreamPlayer, float] = {}
	var total := 0.0
	for voice in _voices:
		if voice.playing or voice == incoming:
			var gain: float = voice.get_meta("gain") * get_level(voice.get_meta("channel")) / 100.0
			gains[voice] = gain
			total += gain
	var scale := EFFECT_PEAK_LIMIT / maxf(total, EFFECT_PEAK_LIMIT)
	for voice in gains:
		voice.volume_linear = gains[voice] * scale

func _sample_group(kind: String, target_kind: String) -> String:
	match kind:
		"hit":
			match target_kind:
				"knight", "guard", "militia": return "metal"
				"hound": return "hide"
				_: return "bone"
		"death":
			match target_kind:
				"knight", "guard", "militia", "peasant", "hunter", "elder", "giant": return "fall_armor"
				"hound": return "fall_hound"
				_: return "fall_bone"
		"shot": return "bow"
		_: return kind if VOLUME_DB.has(kind) else ""

static func _render_ambient() -> AudioStreamWAV:
	const DURATION := 8.0
	var count := int(DURATION * AMBIENT_RATE)
	var data := PackedByteArray()
	data.resize(count * 2)
	var random := RandomNumberGenerator.new()
	random.seed = 171
	var wind := 0.0
	var rumble := 0.0
	for i in count:
		var cycle := TAU * i / count
		wind = lerpf(wind, random.randf_range(-1.0, 1.0), 0.08)
		rumble = lerpf(rumble, wind, 0.004)
		var envelope := pow(sin(cycle * 0.5), 2.0) * (0.75 + 0.25 * sin(3.0 * cycle))
		var sample := (wind - rumble) * envelope * 0.35
		data.encode_s16(i * 2, roundi(sample * 32767))

	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = AMBIENT_RATE
	stream.data = data
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	stream.loop_end = count
	return stream
