extends Node

const RATE: int = 16000
const VOICES: int = 8

var muted: bool = false
var _ambient: AudioStreamPlayer
var _voices: Array[AudioStreamPlayer] = []
var _samples: Dictionary = {}
var _cursor: int = 0

func _ready() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_ambient = AudioStreamPlayer.new()
	_ambient.stream = _render("crypt", 8.0, true)
	_ambient.volume_db = -13.0
	add_child(_ambient)
	_ambient.play()
	for i in VOICES:
		var player := AudioStreamPlayer.new()
		player.volume_db = -11.0
		add_child(player)
		_voices.append(player)
	for kind in ["move", "start", "shot", "hit", "breach", "rite", "death", "lift", "drop", "return"]:
		var duration: float = {"move": 0.15, "start": 0.85, "shot": 0.19, "hit": 0.22,
			"breach": 0.62, "rite": 0.9, "death": 0.38, "lift": 0.26, "drop": 0.18, "return": 0.24}[kind]
		_samples[kind] = _render(kind, duration)

func _exit_tree() -> void:
	shutdown()

func shutdown() -> void:
	if _ambient != null:
		_ambient.stop()
		_ambient.stream = null
	for player in _voices:
		player.stop()
		player.stream = null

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

func play(kind: String) -> void:
	if muted or not _samples.has(kind):
		return
	var player := _voices[_cursor]
	_cursor = (_cursor + 1) % _voices.size()
	player.stream = _samples[kind]
	player.pitch_scale = randf_range(0.91, 1.08)
	player.play()

func _render(kind: String, duration: float, loop: bool = false) -> AudioStreamWAV:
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
			"shot":
				sample = (0.45 * noise + 0.44 * sin(TAU * (960.0 - 2180.0 * t) * t)) * attack * pow(remaining, 2.0)
			"hit", "death":
				sample = (noise * 0.52 + sin(TAU * 93.0 * t) * 0.46 +
					sin(TAU * 614.0 * t) * exp(-40.0 * t) * 0.22) * attack * pow(remaining, 4.0)
			"start", "breach":
				sample = (sin(TAU * (62.0 - 15.0 * t) * t) * 0.56 +
					sin(TAU * 126.0 * t) * 0.21 + noise * exp(-18.0 * t) * 0.12) * attack * pow(remaining, 1.8)
			"lift", "return":
				var direction := 1.0 if kind == "lift" else -1.0
				var chirp := TAU * (490.0 * t + direction * 670.0 * t * t)
				sample = (sin(chirp) * 0.32 + sin(chirp * 1.51) * 0.16 +
					noise * exp(-37.0 * t) * 0.24) * attack * pow(remaining, 1.8)
			"drop":
				sample = (sin(TAU * 170.0 * t) * 0.55 + sin(TAU * 422.0 * t) * 0.16 +
					noise * exp(-31.0 * t) * 0.32) * attack * pow(remaining, 3.2)
			"move", "rite":
				var frequency := 370.0 if kind == "move" else 246.0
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
