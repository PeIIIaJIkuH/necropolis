extends SceneTree

const Run = preload("res://game/run.gd")

var failures: int = 0

func _initialize() -> void:
	_placement()
	_projectiles()
	_contact()
	_rituals()
	_campaign()
	if failures == 0:
		print("Костяной дозор: все проверки пройдены.")
	quit(1 if failures else 0)

func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func _fresh() -> Run:
	var run := Run.new()
	run.reset()
	return run

func _finish(run: Run) -> void:
	for tick in 3600:
		if run.phase != Run.Phase.BATTLE:
			return
		run.tick()
	_check(false, "Бой не завершился за 60 игровых секунд.")

func _placement() -> void:
	var run := _fresh()
	var sword := run.at(1, 2)
	var guard := run.at(2, 2)
	_check(run.move(sword.id, 2, 2), "Занятые клетки должны обмениваться.")
	_check(run.at(1, 2) == guard and run.at(2, 2) == sword, "Обмен должен сохранять личности.")
	_check(run.move(guard.id, 0, 1) and run.at(1, 2) == null, "Переход освобождает исходную клетку.")
	_check(is_equal_approx(guard.x, Run.SLOT_X[1]), "При переходе меняется координата отрисовки.")
	_check(not run.move(guard.id, 5, 1), "Клетка за пределами поля недоступна.")
	run.launch()
	_check(not run.move(guard.id, 1, 2), "Расстановка во время боя заблокирована.")

func _projectiles() -> void:
	var run := _fresh()
	var events: Array[String] = []
	run.battle_event.connect(func(event: Dictionary) -> void: events.append(event["kind"]))
	run.launch()
	for tick in 180:
		run.tick()
		if not run.arrows.is_empty():
			break
	_check(not run.arrows.is_empty(), "Лучник должен выпустить стрелу.")
	_check(events.count("shot") == 1 and not events.has("hit"), "При выпуске стрелы урона ещё нет.")
	_check(is_equal_approx(run.at(2, 1).attack, Run.RELEASE), "Стрела выпускается в фазе 0.55.")
	for tick in 180:
		run.tick()
		if events.has("hit"):
			break
	_check(events.has("hit"), "Стрела должна нанести урон при попадании.")
	for enemy in run.enemies:
		if enemy.lane == 1:
			_check(enemy.hp == enemy.max_hp, "На соседней линии стрела не наносит урона.")

func _contact() -> void:
	var run := _fresh()
	var guard := run.at(2, 2)
	run.allies.erase(run.at(2, 1))
	guard.max_hp = 1000
	guard.hp = guard.max_hp
	run.launch()
	var simultaneous := false
	var approached := false
	for tick in 430:
		run.tick()
		var attackers := 0
		for enemy in run.enemies:
			if enemy.lane != guard.lane:
				continue
			approached = approached or enemy.moving
			if enemy.attack > 0.0:
				attackers += 1
				_check(is_equal_approx(enemy.x, guard.x + Run.CONTACT), "Гончая атакует у первого бойца.")
				_check(not enemy.moving, "При контакте гончая перестаёт бежать.")
		if attackers >= 2:
			simultaneous = true
			break
	_check(approached, "На подходе гончая должна бежать.")
	_check(simultaneous and guard.hp < guard.max_hp, "Несколько гончих могут одновременно драться с одним бойцом.")

func _rituals() -> void:
	var run := _fresh()
	_check(not run.perform_ritual("upgrade", 3), "Обряд доступен только после волны.")
	run.launch()
	_finish(run)
	_check(run.allies.all(func(unit: Run.Fighter) -> bool: return unit.hp == unit.max_hp),
		"Выжившие полностью восстанавливают здоровье.")
	_check(not run.perform_ritual("raise", 99) and run.phase == Run.Phase.RITUAL,
		"Несуществующая цель не расходует обряд.")
	_check(run.perform_ritual("upgrade", 3), "Обряд применяет усиление к выбранному лучнику.")
	var archer := run.at(2, 1)
	_check(archer.level == 1 and archer.max_hp == 80 and run.at(2, 2).level == 0,
		"Усиление относится только к выбранному бойцу.")
	_check(not run.perform_ritual("recruit", 0, "guard"), "Доступен ровно один обряд.")
	run.move(1, 0, 2)
	run.move(2, 4, 2)
	var shots: Array[float] = []
	run.battle_event.connect(func(event: Dictionary) -> void:
		if event["kind"] == "shot":
			shots.append(event["offset"]))
	run.launch()
	_finish(run)
	_check(shots.size() >= 2 and shots[0] < 0.0 and shots[1] > 0.0,
		"Усиленный лучник стреляет двумя различимыми снарядами.")

	# Place the upgraded archer in front of a knight to exercise death and identity retention.
	run.perform_ritual("recruit", 0, "guard")
	run.move(archer.id, 3, 2)
	archer.hp = 1
	run.archer_interval = 5.0
	run.move(1, 1, 2)
	run.move(2, 1, 1)
	run.move(run.allies.back().id, 2, 2)
	run.launch()
	_finish(run)
	_check(run.find_fighter(run.graves, archer.id) == archer, "Погибший попадает в кладбище со своим ID.")
	_check(run.perform_ritual("raise", archer.id), "Воскрешение выбранного погибшего.")
	_check(run.find_fighter(run.allies, archer.id) == archer and archer.level == 1 and archer.hp == 80,
		"Воскресший сохраняет личность и усиление и возвращается с полным здоровьем.")

func _campaign() -> void:
	var static_run := _fresh()
	for i in Run.WAVES.size():
		static_run.launch()
		_finish(static_run)
		if static_run.phase != Run.Phase.RITUAL:
			break
		if i == 1:
			_check(static_run.health == 33, "Четыре прорыва отнимают 52 здоровья, оно не восстанавливается.")
		static_run.perform_ritual("upgrade", 3)
	_check(static_run.phase == Run.Phase.DEFEAT and static_run.health == 0,
		"Стартовый строй проигрывает без перестановки.")

	var run := _fresh()
	var sword := run.at(1, 2)
	var guard := run.at(2, 2)
	var archer := run.at(2, 1)
	run.launch()
	_finish(run)
	_check(run.health == 85, "Стартовый строй удерживает первую волну.")
	run.perform_ritual("upgrade", archer.id)
	run.move(sword.id, 0, 2)
	run.move(guard.id, 4, 2)
	run.launch()
	_finish(run)
	_check(run.health == 85, "При перестановке вторая волна не наносит урон алтарю.")
	run.perform_ritual("recruit", 0, "guard")
	var second_guard: Run.Fighter = run.allies.back()
	run.move(sword.id, 1, 2)
	run.move(guard.id, 3, 2)
	run.move(archer.id, 3, 1)
	run.move(second_guard.id, 2, 2)
	run.launch()
	_finish(run)
	_check(run.health == 72, "Прорыв третьей волны сохраняется в здоровье некроманта.")
	run.perform_ritual("recruit", 0, "archer")
	run.move(guard.id, 4, 2)
	run.move(archer.id, 2, 1)
	run.move(run.allies.back().id, 0, 1)
	run.launch()
	_finish(run)
	_check(run.phase == Run.Phase.VICTORY and run.health > 0, "Победный сценарий должен завершить все волны.")
	run.reset()
	_check(run.phase == Run.Phase.PLAN and run.wave == 0 and run.health == 85 and run.allies.size() == 3
		and run.graves.is_empty() and run.enemies.is_empty() and run.arrows.is_empty(),
		"Повтор возвращает исходный состав, здоровье и чистое поле.")
