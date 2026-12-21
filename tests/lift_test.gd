extends SceneTree

const MAIN = preload("res://main.tscn")
const Run = preload("res://game/run.gd")
const SWORD := Vector2(512, 238)
const GUARD := Vector2(512, 338)
const ARCHER := Vector2(376, 338)
const EMPTY := Vector2(240, 138)
const GAP := Vector2(308, 138)
const BUTTON := Vector2(1135, 650)

var watch
var lift
var failures := 0

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	root.size = Vector2i(1280, 720)
	await process_frame
	watch = MAIN.instantiate()
	root.add_child(watch)
	if not _require_lift():
		return
	lift = watch.lift
	var sword: Run.Fighter = watch.run.at(1, 2)
	var guard: Run.Fighter = watch.run.at(2, 2)
	var archer: Run.Fighter = watch.run.at(2, 1)

	_check(_button(SWORD, true), "Клетка должна перехватить нажатие.")
	_motion(SWORD + Vector2(5, 5))
	_check(lift.held_id == 0 and watch.selected == 0, "Движение меньше 8 px сохраняет короткий клик.")
	_button(SWORD + Vector2(5, 5), false)
	_check(watch.selected == sword.id, "Короткий клик выделяет бойца.")
	_click(GUARD)
	_check(watch.run.at(2, 2) == sword and watch.run.at(1, 2) == guard and watch.selected == 0,
		"Два коротких клика меняют бойцов местами.")

	_button(SWORD, true)
	_motion(SWORD + Vector2(8, 0))
	_check(lift.held_id == guard.id and watch.run.at(1, 2) == guard, "Подъём начинается на 8 px и не меняет модель.")
	watch._confirm()
	_check(watch.run.phase == Run.Phase.PLAN, "Запуск волны заблокирован при захвате.")
	_motion(ARCHER)
	_check(watch.run.at(2, 1) == archer, "Наведение на занятую клетку не переставляет бойцов.")
	_check(_button(ARCHER, false), "Активный жест перехватывает отпускание.")
	_check(watch.run.at(2, 1) == guard and watch.run.at(1, 2) == archer and lift.held_id == 0,
		"Бросок в занятую клетку меняет бойцов местами.")
	_drag(SWORD, EMPTY)
	_check(watch.run.at(0, 0) == archer and watch.run.at(1, 2) == null, "Бросок в пустую клетку перемещает бойца.")

	for invalid in [GAP, BUTTON, Vector2(-50, -50)]:
		_button(EMPTY, true)
		_motion(invalid)
		_check(_button(invalid, false) and lift.held_id == 0 and watch.run.at(0, 0) == archer,
			"Отпускание между клетками, над кнопкой и за пределами окна возвращает бойца.")

	for reason in ["escape", "right", "focus", "phase"]:
		_button(EMPTY, true)
		_motion(SWORD)
		match reason:
			"escape":
				var key := InputEventKey.new()
				key.keycode = KEY_ESCAPE
				key.pressed = true
				_check(lift.handle(watch, key), "Esc перехватывается при захвате.")
			"right":
				_check(_button(SWORD, true, MOUSE_BUTTON_RIGHT), "ПКМ перехватывается при захвате.")
			"focus":
				watch.notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
			"phase":
				watch.run.phase = Run.Phase.RITUAL
				lift.update(watch, 0.02)
		_check(lift.held_id == 0 and _button(SWORD, false) and watch.run.at(0, 0) == archer,
			"Отмена (%s) должна вернуть бойца и поглотить последующее отпускание." % reason)

	_check(not _button(EMPTY, true) and not _button(EMPTY, false), "В обряде события остаются сцене.")
	watch.run.phase = Run.Phase.PLAN
	_check(not _button(BUTTON, true) and not _button(BUTTON, false), "Кнопка доступна без активного жеста.")
	root.size = Vector2i(640, 360)
	await process_frame
	_button(EMPTY, true)
	_motion(EMPTY + Vector2(14, 0))
	_check(lift.held_id == 0, "Масштаб 0.5: 14 координат поля соответствуют 7 px.")
	_motion(EMPTY + Vector2(16, 0))
	_check(lift.held_id == archer.id, "Масштаб 0.5: 16 координат поля соответствуют 8 px.")
	watch._restart()
	_check(lift.held_id == 0 and _button(EMPTY, false), "Перезапуск отменяет текущий жест.")
	if failures == 0:
		print("Перетаскивание, клики, обмен, отмена и масштабирование проверены.")
	quit(0 if failures == 0 else 1)

func _require_lift() -> bool:
	if "lift" in watch:
		return true
	push_error("Сцена должна подключить lift.gd.")
	quit(1)
	return false

func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func _button(p: Vector2, pressed: bool, index: MouseButton = MOUSE_BUTTON_LEFT) -> bool:
	var event := InputEventMouseButton.new()
	event.position = watch.get_global_transform_with_canvas() * p
	event.button_index = index
	event.pressed = pressed
	return lift.handle(watch, event)

func _motion(p: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = watch.get_global_transform_with_canvas() * p
	event.button_mask = MOUSE_BUTTON_MASK_LEFT
	_check(lift.handle(watch, event), "Движение перехватывается внутри жеста.")

func _click(p: Vector2) -> void:
	_button(p, true)
	_button(p, false)

func _drag(from: Vector2, to: Vector2) -> void:
	_button(from, true)
	_motion(to)
	_button(to, false)
