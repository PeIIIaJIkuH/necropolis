extends SceneTree

const MAIN = preload("res://main.tscn")
const Run = preload("res://game/run.gd")
const Watch = preload("res://game/watch.gd")

var failed := false

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	var watch := MAIN.instantiate() as Watch
	if watch == null:
		_check(false, "Главная сцена должна создать BoneWatch.")
		quit(1)
		return
	root.add_child(watch)
	watch.mute.pressed.emit()
	var guard := watch.run.at(2, 2)
	watch.run.allies.assign([guard])
	watch.run.move(guard.id, 3, 2)
	guard.hp = 1000
	watch.run.wave = 2
	watch.run.waves[2] = [[0.0, 3, "knight"], [0.36, 3, "hound"]]
	watch._confirm()

	var knight: Run.Fighter
	var hound: Run.Fighter
	var hound_started_behind := false
	var passed_knight := false
	var x_error := 0.0
	var y_error := 0.0
	var contact_ticks := 0
	var largest_contact_step := 0.0
	var previous_offset := 0.0
	for tick in 430:
		watch._physics_process(Run.STEP)
		for enemy in watch.run.enemies:
			if enemy.lane != guard.lane:
				continue
			if enemy.kind == "knight":
				knight = enemy
			elif hound == null:
				hound = enemy
		if knight == null or hound == null:
			continue
		hound_started_behind = hound_started_behind or hound.x > knight.x
		if hound.moving and knight.moving:
			passed_knight = passed_knight or hound.x < knight.x
			for unit: Run.Fighter in [hound, knight]:
				var feet := watch._feet(unit)
				x_error = maxf(x_error, absf(feet.x - unit.x))
				y_error = maxf(y_error, absf(feet.y - watch._lane_y(unit.lane) - 31.0))
		var offset := watch._feet(hound).x - hound.x
		if is_equal_approx(knight.x, guard.x + Run.CONTACT) and is_equal_approx(knight.x, hound.x):
			contact_ticks += 1
			largest_contact_step = maxf(largest_contact_step, absf(offset - previous_offset))
		previous_offset = offset
		if contact_ticks >= 40:
			break

	print("Обгон: отклонение ног от модели X=%.1f px, Y=%.1f px. Контакт: шаг разведения %.1f px." %
		[x_error, y_error, largest_contact_step])
	_check(hound_started_behind and passed_knight, "Гончая должна обогнать рыцаря во время подхода.")
	_check(x_error < 0.001 and y_error < 0.001,
		"Бегущие враги держат координату модели и базовую линию.")
	_check(contact_ticks >= 40 and knight != null and hound != null, "Оба врага должны дойти до одного защитника.")
	if contact_ticks >= 40:
		var spread := watch._feet(hound).x - watch._feet(knight).x
		_check(spread >= 30.0 and largest_contact_step <= 3.0
			and is_equal_approx(watch._feet(hound).y, watch._feet(knight).y),
			"Контактная группа плавно разводится по горизонтали, без смещения по вертикали.")
		_check(not hound.moving and not knight.moving and is_equal_approx(hound.x, guard.x + Run.CONTACT),
			"Визуальное разведение не меняет коллизию и остановку шага при контакте.")

		watch.run.enemies.erase(knight)
		watch._physics_process(Run.STEP)
		var next_offset := watch._feet(hound).x - hound.x
		_check(next_offset < spread and next_offset >= spread - 3.0,
			"Уход рыцаря из группы не должен мгновенно переставлять гончую.")
		for tick in 40:
			watch._physics_process(Run.STEP)
		_check(is_equal_approx(watch._feet(hound).x, hound.x),
			"После освобождения места гончая плавно возвращается к координате модели.")

	quit(1 if failed else 0)

func _check(condition: bool, description: String) -> void:
	if not condition:
		failed = true
		push_error(description)
