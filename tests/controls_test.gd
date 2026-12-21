extends SceneTree

const MAIN = preload("res://main.tscn")
const Run = preload("res://game/run.gd")
const Watch = preload("res://game/watch.gd")
const BATTLE_TICK_LIMIT: int = 3600

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	var watch := MAIN.instantiate() as Watch
	if not _check(watch != null, "Главная сцена должна создать BoneWatch."):
		quit(1)
		return
	root.add_child(watch)
	var passed := _check_controls(watch)
	if passed:
		print("Костяной дозор: управление, обряд и повторный забег проверены.")
	quit(0 if passed else 1)

func _check(condition: bool, description: String) -> bool:
	if not condition:
		push_error(description)
	return condition

func _finish_battle(watch: Watch) -> bool:
	if not _check(watch.run.phase == Run.Phase.BATTLE and watch.primary.disabled,
			"Кнопка запуска должна начать бой и стать недоступной."):
		return false
	for tick in BATTLE_TICK_LIMIT:
		watch._physics_process(Run.STEP)
		if watch.run.phase != Run.Phase.BATTLE:
			return true
	return _check(false, "Бой не завершился за 60 игровых секунд.")

func _check_controls(watch: Watch) -> bool:
	watch.mute.pressed.emit()
	if not _check(watch.sound.muted, "Кнопка звука должна выключить звук."):
		return false
	var archer := watch.run.at(2, 1)
	if not _check(archer != null and archer.kind == "archer", "Лучник должен стоять в исходной клетке."):
		return false
	watch._click(Vector2i(2, 1))
	if not _check(watch.selected == archer.id, "Первый клик должен выделить лучника."):
		return false
	watch._click(Vector2i(2, 0))
	if not _check(watch.run.at(2, 0) == archer and watch.run.at(2, 1) == null and watch.selected == 0,
			"Второй клик должен переставить лучника и снять выделение."):
		return false

	watch.primary.pressed.emit()
	if not _finish_battle(watch):
		return false
	if not _check(watch.run.phase == Run.Phase.RITUAL and watch.primary.disabled,
			"После боя подтверждение обряда должно ждать выбора цели."):
		return false
	watch.tabs[2].pressed.emit()
	watch._click(Vector2i(2, 0))
	if not _check(watch.rite_target == archer.id and not watch.primary.disabled,
			"Клик по лучнику должен выбрать его целью усиления."):
		return false
	watch.primary.pressed.emit()
	if not _check(archer.level == 1 and watch.run.phase == Run.Phase.PLAN and watch.run.wave == 1,
			"Подтверждение должно усилить лучника и открыть подготовку к следующей волне."):
		return false

	for wave in range(1, Run.WAVES.size()):
		watch.primary.pressed.emit()
		if not _finish_battle(watch):
			return false
		if watch.run.phase != Run.Phase.RITUAL:
			break
		watch.tabs[1].pressed.emit()
		watch.choices[0].pressed.emit()
		if not _check(not watch.primary.disabled, "Выбор бойца должен разрешить призыв."):
			return false
		watch.primary.pressed.emit()
	if not _check(watch.run.phase == Run.Phase.DEFEAT and not watch.primary.disabled,
			"После поражения кнопка нового забега должна быть доступна."):
		return false
	watch.primary.pressed.emit()
	var new_archer := watch.run.at(2, 1)
	return _check(watch.run.phase == Run.Phase.PLAN and watch.run.wave == 0
			and watch.run.health == watch.run.max_health and watch.run.allies.size() == 3
			and new_archer != null and new_archer.kind == "archer" and new_archer.level == 0
			and watch.effects.is_empty() and watch.sound.muted,
		"Новый забег должен вернуть стартовое состояние и сохранить настройку звука.")
