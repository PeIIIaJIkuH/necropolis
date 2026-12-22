extends SceneTree

const WatchAudio = preload("res://game/watch_audio.gd")

var failures := 0

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	if DisplayServer.get_name() != "headless":
		push_error("Run the audio test with --headless.")
		quit(1)
		return
	var sound := WatchAudio.new()
	root.add_child(sound)
	var config_before := FileAccess.get_sha256(WatchAudio.MIX_PATH) if FileAccess.file_exists(WatchAudio.MIX_PATH) else ""
	_check(sound.get_child_count() == 0, "Normal headless startup must skip audio setup.")
	sound.play("shot")

	# Exercise the players explicitly on Godot's headless Dummy audio driver.
	sound._prepare_audio()
	for group in WatchAudio.WAV_GROUPS:
		var variants: Array = sound._samples.get(group, [])
		_check(variants.size() == WatchAudio.WAV_GROUPS[group], "Missing WAV variants for " + group)
	if failures > 0:
		sound.shutdown()
		await create_timer(0.15).timeout
		quit(1)
		return
	_check(sound.get_level("battle") == 55 and sound.get_level("ui") == 55
		and sound.get_level("ambient") == 0, "Use quiet defaults in headless mode.")
	_check(not sound._ambient.playing, "Wind must be silent by default.")
	_check(sound._ambient.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "Ambience must loop.")

	var cases := [
		["hit", "knight", "metal"], ["hit", "guard", "metal"], ["hit", "militia", "metal"],
		["hit", "hound", "hide"], ["hit", "sword", "bone"], ["hit", "", "bone"],
		["death", "knight", "fall_armor"], ["death", "guard", "fall_armor"],
		["death", "militia", "fall_armor"], ["death", "peasant", "fall_armor"],
		["death", "hunter", "fall_armor"], ["death", "elder", "fall_armor"],
		["death", "giant", "fall_armor"],
		["death", "hound", "fall_hound"], ["death", "", "fall_bone"],
		["shot", "", "bow"], ["lift", "", "lift"], ["drop", "", "drop"],
		["move", "", "move"], ["return", "", "return"], ["start", "", "start"],
		["breach", "", "breach"], ["rite", "", "rite"],
		["pop", "", "pop"], ["snap", "", "snap"],
	]
	var first: AudioStreamPlayer = sound._voices[0]
	for entry in cases:
		sound.clear()
		sound.play(entry[0], entry[1])
		_check(first.playing and first.stream in sound._samples.get(entry[2], []), "Unexpected stream for %s." % [entry])
		_check(first.pitch_scale >= 0.97999 and first.pitch_scale <= 1.02001, "Pitch outside ±2%.")
	_check(WatchAudio.VOLUME_DB["move"] < WatchAudio.VOLUME_DB["drop"], "Move must be quieter than drop.")
	var levels := {"shot": -7.5, "hit": -7.5, "death": -7.5, "breach": -11.0,
		"pop": -9.0, "snap": -8.5}
	for kind in levels:
		sound.clear()
		sound.play(kind)
		_check(is_equal_approx(first.volume_linear, 0.55 * db_to_linear(levels[kind])),
			"Unexpected solo level for " + kind)
	_check(WatchAudio.VOLUME_DB["move"] <= -18.0 and WatchAudio.VOLUME_DB["lift"] < -12.0,
		"Frequent UI sounds use softer gains.")

	sound.clear()
	sound.play("move")
	sound.play("death")
	sound.set_level("ui", 0)
	_check(is_zero_approx(first.volume_linear) and sound._voices[1].volume_linear > 0.0,
		"UI changes apply immediately without muting battle.")
	sound.clear()
	sound.play("move")
	_check(not first.playing, "A zero level suppresses new sounds in that channel.")
	sound.set_level("ui", 130)
	_check(sound.get_level("ui") == 100, "Levels clamp to 0–100.")
	sound.set_level("battle", 0)
	for cue in ["start", "hit", "shot", "death", "breach", "pop", "snap"]:
		sound.play(cue)
	_check(not first.playing, "Muting battle silences the launch and the archer gag too.")
	sound.play("lift")
	_check(first.playing, "The UI stays audible with the battle muted.")
	sound.set_level("battle", 55)
	sound.set_level("ambient", 100)
	_check(sound._ambient.playing, "Turning up the background starts the wind.")

	sound.clear()
	sound.play("shot")
	var solo_gain := first.volume_linear
	var first_shot := first.stream
	var second_at := Time.get_ticks_msec() + 115
	while Time.get_ticks_msec() < second_at:
		await process_frame
	var second_index: int = sound._next_variant["bow"]
	sound.play("shot")
	var second: AudioStreamPlayer = sound._voices[1] if first.playing and first.stream == first_shot else first
	_check(second.playing and second.stream == sound._samples["bow"][second_index]
		and is_equal_approx(second.volume_linear, solo_gain),
		"The second shot after 115 ms keeps its full attack and rotates the sample.")

	for kind in ["hit", "shot"]:
		sound.clear()
		sound.play(kind)
		solo_gain = first.volume_linear
		for i in 10:
			sound.play(kind)
		_check(first.playing and sound._voices[1].playing and sound._voices[2].playing,
			"Rapid repeats retain audible voices for " + kind)
		_check(sound._voices[1].volume_linear < solo_gain * 0.6 and not sound._voices[3].playing,
			"Rapid repeats attenuate and limit overlap for " + kind)

	sound.clear()
	sound.set_level("battle", 100)
	for i in WatchAudio.VOICES:
		sound.play("pop")
	sound.play("shot")
	sound.play("shot")
	for i in range(WatchAudio.VOICES - WatchAudio.RESERVED_SHOT_VOICES, WatchAudio.VOICES):
		_check(sound._voices[i].playing and sound._voices[i].stream in sound._samples["bow"],
			"Reserve space for two shots in a dense mix.")
	var peak_sum := _peak(sound._ambient.stream) * sound._ambient.volume_linear
	for voice in sound._voices:
		if voice.playing:
			peak_sum += _peak(voice.stream) * voice.volume_linear
	_check(peak_sum < 1.0, "Even sample peaks aligned with the wind must stay below full scale.")
	sound.toggle()
	sound.play("shot")
	_check(sound.muted and sound._ambient.stream_paused, "Mute must pause ambience.")
	for voice in sound._voices:
		_check(not voice.playing, "Mute must clear voices and suppress new events.")
	sound.toggle()
	_check(not sound.muted and not sound._ambient.stream_paused and first.playing, "Unmute must resume audio.")
	sound.shutdown()
	sound.play("shot")
	_check(sound._ambient.stream == null, "Shutdown must release the ambient player stream.")
	for voice in sound._voices:
		_check(not voice.playing and voice.stream == null, "Shutdown must release voice streams.")
	var config_after := FileAccess.get_sha256(WatchAudio.MIX_PATH) if FileAccess.file_exists(WatchAudio.MIX_PATH) else ""
	_check(config_before == config_after, "Headless level changes must not write the user config.")
	# Let the audio mixer dispose of the stopped playbacks before exiting.
	await create_timer(0.15).timeout
	if failures == 0:
		print("Audio tests passed.")
	quit(int(failures > 0))

func _peak(stream: AudioStreamWAV) -> float:
	if stream.format != AudioStreamWAV.FORMAT_16_BITS:
		return 1.0
	var peak := 0
	var data := stream.data
	for offset in range(0, data.size(), 2):
		peak = maxi(peak, absi(data.decode_s16(offset)))
	return peak / 32768.0

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
