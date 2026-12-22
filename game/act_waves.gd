extends RefCounted

# Each profile supplies the number of enemies on each occupied lane.
const PROFILES := [
	[],
	[[1, 2, 2], [1, 1, 3], [1, 2, 3]],
	[[2, 2, 3], [1, 3, 3], [2, 2, 4]],
	[[1, 2, 2, 4], [2, 2, 2, 3], [1, 2, 3, 4]],
	[[2, 2, 3, 4], [1, 3, 3, 4], [2, 3, 3, 4]],
	[[2, 3, 3, 5], [1, 2, 2, 3, 4], [2, 2, 2, 3, 4]],
	[[2, 2, 3, 4, 4], [1, 2, 3, 4, 5], [2, 3, 3, 3, 5]],
]
const BOSSES: Array[String] = ["giant", "elder"]

static func generate(seed_value: int, lane_count: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var boss := BOSSES[rng.randi_range(0, BOSSES.size() - 1)]
	var waves: Array = []
	for index in PROFILES.size():
		var lanes := _lanes(rng, lane_count)
		var schedule: Array = []
		if index == 0:
			schedule.append([0.0, lanes[0], _weak(rng)])
			for enemy in rng.randi_range(2, 3):
				var kind := "peasant" if enemy == 2 else _weak(rng)
				schedule.append([enemy * rng.randf_range(0.62, 0.95), lanes[1], kind])
		else:
			var variants: Array = PROFILES[index]
			var pressure: Array = variants[rng.randi_range(0, variants.size() - 1)]
			for lane_index in pressure.size():
				var time := 0.0 if lane_index == 0 else rng.randf_range(0.15, 1.1)
				for enemy in pressure[lane_index]:
					schedule.append([time, lanes[lane_index], _enemy(rng, index, enemy)])
					time += rng.randf_range(0.52, 1.25)
		schedule.sort_custom(_earlier)
		waves.append(schedule)
	waves.append(_boss_wave(rng, boss, lane_count))
	return {"boss": boss, "waves": waves}

static func _boss_wave(rng: RandomNumberGenerator, boss: String, lane_count: int) -> Array:
	if boss == "giant":
		return [[0.0, 2, "giant"]]
	var lanes := _lanes(rng, lane_count)
	var occupied := rng.randi_range(3, 5)
	var schedule: Array = []
	for index in occupied:
		var count := rng.randi_range(2, 3 if index == 0 else 4)
		var time := rng.randf_range(0.0, 0.7)
		for enemy in count:
			schedule.append([time, lanes[index], _enemy(rng, 6, enemy)])
			time += rng.randf_range(1.35, 1.95)
	schedule.sort_custom(_earlier)
	schedule.append([rng.randf_range(7.8, 8.2), lanes[0], boss])
	return schedule

static func _lanes(rng: RandomNumberGenerator, lane_count: int) -> Array:
	var lanes := range(lane_count)
	for index in range(lanes.size() - 1, 0, -1):
		var other := rng.randi_range(0, index)
		var lane: int = lanes[index]
		lanes[index] = lanes[other]
		lanes[other] = lane
	return lanes

static func _enemy(rng: RandomNumberGenerator, wave: int, index: int) -> String:
	var roll := rng.randi_range(0, 99)
	if index == 0 and roll < 28 + wave * 6:
		return "militia"
	if wave >= 2 and roll >= 65 and roll < 80 + wave * 2:
		return "hunter"
	return "peasant" if roll % 2 == 0 else "hound"

static func _weak(rng: RandomNumberGenerator) -> String:
	return "peasant" if rng.randi_range(0, 1) == 0 else "hound"

static func _earlier(a: Array, b: Array) -> bool:
	return a[0] < b[0]
