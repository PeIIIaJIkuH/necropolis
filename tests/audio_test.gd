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
	_check(is_equal_approx(sound._ambient.volume_db, -18.0), "Ambient player must run at -18 dB.")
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
		["move", "", "drop"], ["return", "", "return"], ["start", "", "start"],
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
	var levels := {"shot": -7.5, "hit": -7.5, "death": -7.5, "pop": -9.0, "snap": -8.5}
	for kind in levels:
		sound.clear()
		sound.play(kind)
		_check(is_equal_approx(first.volume_db, levels[kind]), "Unexpected solo level for " + kind)

	sound.clear()
	var shots: Array[AudioStream] = []
	for i in 4:
		sound.play("shot")
		shots.append(sound._voices[i].stream)
		_check(sound._voices[i].playing, "Same-frame shots must play on independent voices.")
		if i == 1:
			_check(is_equal_approx(first.volume_db, -7.5), "A double shot should keep its attack level.")
	_check(shots[0] != shots[1] and shots[0] != shots[2] and shots[1] != shots[2] and shots[0] == shots[3],
		"Use each bow variant once per cycle.")
	_check(first.volume_db < WatchAudio.VOLUME_DB["shot"], "Overlapping voices must attenuate.")
	sound.play("shot")
	_check(first.volume_db > -13.0, "Five overlapping voices should lose less than 5.5 dB.")

	sound.clear()
	for i in WatchAudio.VOICES:
		sound.play("hit")
	sound.play("shot")
	sound.play("shot")
	for i in range(WatchAudio.VOICES - WatchAudio.RESERVED_SHOT_VOICES, WatchAudio.VOICES):
		_check(sound._voices[i].playing and sound._voices[i].stream in sound._samples["bow"],
			"Reserve space for two shots in a dense fight.")
	var peak_sum := 0.0
	for voice in sound._voices:
		peak_sum += db_to_linear(voice.volume_db - 3.0)
	_check(peak_sum <= 0.85, "A full stack of mastered samples must leave headroom for ambience.")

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
	# Let the audio mixer dispose of the stopped playbacks before exiting.
	await create_timer(0.15).timeout
	if failures == 0:
		print("Audio tests passed.")
	quit(int(failures > 0))

func _check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)
