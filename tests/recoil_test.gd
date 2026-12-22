extends SceneTree

const Run = preload("res://game/run.gd")
const Watch = preload("res://game/watch.gd")

class AudioProbe:
	extends "res://game/watch_audio.gd"

	var calls: Array[String] = []

	func play(kind: String, _target_kind: String = "") -> void:
		calls.append(kind)

var failed := false
var watch: Watch
var audio: AudioProbe
var archer: Run.Fighter
var knight: Run.Fighter

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	watch = Watch.new()
	watch.sound.free()
	audio = AudioProbe.new()
	watch.sound = audio
	root.add_child(watch)
	_frequency()
	_simultaneous_and_cleanup()
	_short_interval()
	if not failed:
		print("Отдача лучника: стрелок, частота, возврат руки и очистка проверены.")
	quit(1 if failed else 0)

func _start_battle() -> void:
	watch._restart()
	audio.calls.clear()
	archer = watch.run.at(2, 1)
	archer.gifts["volley"] = 1
	var guard := watch.run.at(2, 2)
	guard.hp = 10000
	archer.cooldown = 100.0
	watch.run.waves[watch.run.wave] = []
	watch._confirm()
	knight = watch.run._fighter("knight", archer.lane, -1)
	knight.hp = 10000
	knight.x = guard.x + Run.CONTACT
	watch.run.enemies.append(knight)

func _step(ticks: int = 1) -> void:
	for tick in ticks:
		watch._physics_process(Run.STEP)

func _frequency() -> void:
	_start_battle()
	var shots: Array[Dictionary] = []
	var record := func(event: Dictionary) -> void:
		if event["kind"] == "shot":
			shots.append(event)
	watch.run.battle_event.connect(record)
	for volley in range(1, 12):
		var show_recoil := volley in [1, 6, 11]
		watch.run._release(archer, knight)
		_step()
		_check(is_zero_approx(watch._recoil_age(archer)) if show_recoil else watch._recoil_age(archer) < 0,
			"Отдача начинается в момент первой стрелы залпов 1, 6 и 11.")
		_check(watch._recoil_age(knight) < 0.0, "Отдача принадлежит стрелку.")
		var snap_count := audio.calls.count("snap")
		_step(28)
		_check(audio.calls.count("snap") == snap_count, "До 0,48 с рука ещё не защёлкивается.")
		_step()
		_check(audio.calls.count("snap") == snap_count + int(show_recoil),
			"Первый такт после 0,48 с даёт один щелчок только для активной отдачи.")
		_step(11)
		_check(watch._recoil_age(archer) < 0.0, "После 0,65 с отдача закончилась.")
	watch.run.battle_event.disconnect(record)
	_check(audio.calls.count("pop") == 3 and audio.calls.count("snap") == 3 and shots.size() == 22,
		"Каждый показ даёт по одному pop и snap, а число стрел остаётся прежним.")
	if shots.size() == 22:
		for index in shots.size():
			_check(shots[index]["actor_id"] == archer.id
				and shots[index]["upgraded_volley_start"] == (index % 2 == 0),
				"Обе стрелы сохраняют ID, метка залпа есть только у первой.")

func _simultaneous_and_cleanup() -> void:
	_start_battle()
	var second := watch.run._fighter("archer", archer.lane, 0)
	second.gifts["volley"] = 1
	second.cooldown = 100.0
	watch.run.allies.append(second)
	watch.run._release(archer, knight)
	watch.run._release(second, knight)
	_step()
	_check(watch._recoil_age(archer) >= 0.0 and watch._recoil_age(second) < 0.0
		and audio.calls.count("pop") == 1, "Одновременный залп двух лучников даёт одну шутку.")
	watch.run._hit(archer, archer.hp)
	_check(watch._recoil_age(archer) < 0.0, "Гибель очищает отдачу сразу.")
	_step(41)
	_check(not audio.calls.has("snap"), "У погибшего лучника щелчка нет.")

	watch.run.enemies.clear()
	_step()
	_check(watch.run.phase == Run.Phase.RITUAL, "Убраны все враги, бой завершён.")
	for gift in watch.run.gifts_offered:
		if watch.run.take_gift(gift, second.id):
			break
	watch._confirm()
	watch.run.waves[watch.run.wave] = []
	watch._confirm()
	knight = watch.run._fighter("knight", second.lane, -1)
	watch.run.enemies.append(knight)
	second.cooldown = 100.0
	watch.run._release(second, knight)
	_step()
	_check(watch._recoil_age(second) >= 0.0, "На следующей волне первый залп снова даёт отдачу.")
	watch.run.enemies.clear()
	_step()
	_check(watch._recoil_age(second) < 0.0 and watch._recoil_volley_counts.is_empty(),
		"Конец боя сбрасывает активную отдачу и счётчики.")
	_start_battle()
	watch.run._release(archer, knight)
	_step()
	watch._restart()
	_check(watch._recoil_age(archer) < 0.0 and watch._recoil_volley_counts.is_empty(),
		"Новый забег сбрасывает отдачу и счётчики.")

func _short_interval() -> void:
	_start_battle()
	watch.run.archer_interval = 0.50
	archer.cooldown = 0.0
	for tick in 20:
		_step()
		if audio.calls.has("shot"):
			break
	_check(watch._recoil_age(archer) >= 0.0, "Первый реальный выпуск запускает отдачу.")
	_step(20)
	_check(archer.attack > 0.0 and archer.attack < Run.RELEASE and watch._recoil_age(archer) < 0.0,
		"Новое натяжение тетивы прерывает отдачу.")
	_step(25)
	_check(audio.calls.count("pop") == 1 and not audio.calls.has("snap"),
		"Прерванный возврат руки не щёлкает.")

func _check(condition: bool, description: String) -> void:
	if not condition:
		failed = true
		push_error(description)
