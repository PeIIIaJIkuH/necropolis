extends SceneTree

const Run = preload("res://game/run.gd")
const Watch = preload("res://game/watch.gd")
const TOLERANCE := 0.001

var failures := 0

func _initialize() -> void:
	var watch := Watch.new()
	for slot in Run.SLOTS:
		_trajectory(watch, slot, 0)
		_trajectory(watch, slot, 1)
	watch.sound.free()
	watch.free()
	if failures == 0:
		print("Траектория стрелы: тетива, первые такты и разведение проверены во всех трёх слотах.")
	quit(1 if failures else 0)

func _trajectory(watch: Watch, slot: int, volley: int) -> void:
	var run := Run.new()
	var archer := run._fighter("archer", slot + 1, slot)
	archer.level = 2
	if volley > 0:
		archer.gifts["volley"] = volley
	run.allies.append(archer)
	var knight := run._fighter("knight", archer.lane, -1)
	run._release(archer, knight)
	var arrows := run.arrows.duplicate()
	# Both visual paths must survive the shooter's removal, including the delayed arrow.
	run._hit(archer, archer.hp)

	var feet := Vector2(archer.x, watch._lane_y(archer.lane) + 31.0)
	var bow_tip := watch.art.arrow_release_tip(feet)
	var start_x := archer.x + 18.0
	var step_x := Run.ARROW_SPEED * Run.STEP
	var previous_tips: Array[Vector2] = []
	var first_ticks: Array[int] = []
	var flight_ticks: Array[int] = []
	var context := "Клетка %d, копий дара %d" % [slot + 1, volley]
	_check(arrows.size() == volley + 1, context, "состав залпа")
	for arrow: Run.Arrow in arrows:
		_check(is_equal_approx(arrow.x, start_x), context, "физическая точка старта")
		_check(watch._arrow_tip(arrow).distance_to(bow_tip) < TOLERANCE, context,
			"в нулевой точке оба наконечника совпадают с тетивой")
		previous_tips.append(bow_tip)
		first_ticks.append(0)
		flight_ticks.append(0)

	for tick in range(1, 26):
		run._tick_arrows()
		for i in arrows.size():
			var arrow: Run.Arrow = arrows[i]
			if arrow.delay >= 0.0:
				_check(is_equal_approx(arrow.x, start_x), context, "отложенная стрела остаётся на старте")
				continue
			if first_ticks[i] == 0:
				first_ticks[i] = tick
			flight_ticks[i] += 1
			var tip := watch._arrow_tip(arrow)
			var dx := tip.x - previous_tips[i].x
			_check(dx > step_x * 0.65 and dx <= step_x + TOLERANCE, context,
				"видимый наконечник каждый такт продвигается вперёд")
			_check(absf(arrow.x - start_x - flight_ticks[i] * step_x) < TOLERANCE, context,
				"физическая скорость полёта")
			if flight_ticks[i] == 1:
				_check(dx > step_x * 0.95, context, "первый такт виден без паузы или отскока назад")
			if volley == 0 or flight_ticks[i] <= 2:
				_check(absf(tip.y - bow_tip.y) < TOLERANCE, context, "высота у тетивы сохраняется")
			else:
				var direction := -1.0 if i == 0 else 1.0
				var separation := (tip.y - bow_tip.y) * direction
				var previous_separation := (previous_tips[i].y - bow_tip.y) * direction
				_check(separation >= previous_separation - TOLERANCE
					and separation > 0.0 and separation <= 9.0 + TOLERANCE, context,
					"двойные стрелы плавно расходятся после двух тактов")
			previous_tips[i] = tip

	for i in arrows.size():
		var offset := 0.0 if volley == 0 else (-9.0 if i == 0 else 9.0)
		var expected := Vector2(arrows[i].x, bow_tip.y + offset)
		_check(previous_tips[i].distance_to(expected) < TOLERANCE, context,
			"после перехода видимый X совпадает с физическим, а высота стабилизируется")
	if first_ticks.size() == 2:
		_check(first_ticks[0] == 1 and first_ticks[1] == 7, context, "задержка второй стрелы")

func _check(condition: bool, context: String, description: String) -> void:
	if not condition:
		failures += 1
		push_error("%s: %s." % [context, description])
