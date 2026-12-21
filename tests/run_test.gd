extends SceneTree

const Run = preload("res://game/run.gd")

var failures: int = 0

func _initialize() -> void:
	_placement()
	_projectiles()
	_archer_retarget(0)
	_archer_retarget(2)
	_archer_retarget(0, false)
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

func _archer_retarget(slot: int, same_lane: bool = true) -> void:
	var run := _fresh()
	var archer := run.at(2, 1)
	run.allies.assign([archer])
	run.move(archer.id, 2, slot)
	archer.level = 1
	run.launch()
	run._spawn_index = Run.WAVES[run.wave].size()
	var knight := run._fighter("knight", archer.lane, -1)
	var hound := run._fighter("hound", archer.lane, -1)
	hound.x = archer.x + (780.0 if slot == 0 else 665.0)
	knight.x = hound.x - 18.0
	run.enemies.assign([knight, hound])

	var shots: Array[Vector3] = []
	var events: Array[Dictionary] = []
	var record := func(event: Dictionary) -> void:
		if event["kind"] == "shot":
			shots.append(Vector3(run.elapsed, event["offset"], event["lane"]))
		elif event["kind"] == "hit":
			events.append(event)
	run.battle_event.connect(record)

	for tick in 90:
		run.tick()
		if hound.hp == 0:
			break
	var scenario := "Позиция %d, рыцарь на %s линии" % [slot, "той же" if same_lane else "соседней"]
	_check(hound.hp == 0 and knight.hp == knight.max_hp and hound.x < knight.x
		and events.size() == 2 and events[0]["damage"] == 26 and events[1]["damage"] == 19,
		"%s. Гончая должна обогнать рыцаря и погибнуть от первой пары стрел." % scenario)
	_check(archer.target_id == hound.id and archer.attack > 0.0 and archer.attack < Run.RELEASE,
		"%s. В момент гибели гончей лучник уже натягивает тетиву следующего залпа." % scenario)
	var death_time := run.elapsed
	if not same_lane:
		knight.lane += 1
	var release_time := 0.0
	while run.elapsed < 2.20:
		run.tick()
		if is_equal_approx(archer.attack, Run.RELEASE):
			release_time = run.elapsed
	run.battle_event.disconnect(record)
	print("%s: гибель гончей %.3f с, RELEASE %.3f с, стрел %d, HP рыцаря %d." %
		[scenario, death_time, release_time, shots.size(), knight.hp])
	if same_lane:
		_check(shots.size() == 4 and knight.hp == knight.max_hp - 26 - 19,
			"%s. Второй залп должен выйти и обе стрелы должны попасть в рыцаря." % scenario)
		_check(events.size() == 4 and events[1].get("target_kind") == "hound"
			and events[2].get("target_kind") == "knight" and events[3].get("target_kind") == "knight",
			"%s. События попадания сообщают фактический архетип цели." % scenario)
		if shots.size() == 4:
			_check(is_equal_approx(shots[2].x, release_time)
				and absf(shots[2].x - shots[0].x - run.archer_interval) <= Run.STEP
				and is_equal_approx(shots[3].x - shots[2].x, shots[1].x - shots[0].x)
				and shots[2].y == -9.0 and shots[3].y == 9.0
				and shots[2].z == archer.lane and shots[3].z == archer.lane,
				"%s. У залпа должны сохраниться интервал, задержка и направление." % scenario)
	else:
		_check(shots.size() == 2 and knight.hp == knight.max_hp,
			"%s. Подготовленный залп не стреляет в пустую или чужую линию." % scenario)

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
