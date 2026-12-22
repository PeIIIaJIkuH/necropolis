extends SceneTree

const Watch = preload("res://game/watch.gd")
const Run = preload("res://game/run.gd")
const Tooltip = preload("res://game/watch_tooltip.gd")
const Camp = preload("res://game/watch_camp.gd")

var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	root.content_scale_size = Vector2i(1280, 720)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	var watch := Watch.new()
	root.add_child(watch)
	watch.set_physics_process(false)
	if watch.primary == null:
		quit(1)
		return
	for pixels in [Vector2i(1280, 720), Vector2i(960, 540)]:
		root.size = pixels
		await process_frame
		_check(root.size == pixels, "Тест должен проверять оба размера окна.")
		await _check_hovers(watch, pixels)
	await _check_camp_hovers(watch)
	if not failed:
		print("Тултипы: реальные наведения, размеры, границы и защита от клика проверены.")
	quit(1 if failed else 0)

func _move(point: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = root.get_final_transform() * point
	root.push_input(event)

func _click(point: Vector2) -> void:
	for press in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = root.get_final_transform() * point
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = press
		root.push_input(event)

func _check(condition: bool, description: String) -> void:
	if not condition:
		failed = true
		push_error(description)

func _check_hovers(watch: Watch, pixels: Vector2i) -> void:
	var tip := watch.tooltip
	_move(Vector2(500, 470))
	await process_frame
	_move(watch.mute.get_rect().get_center())
	await process_frame
	_check(not tip.visible, "Плашка должна ждать задержки наведения.")
	await create_timer(Tooltip.DELAY + 0.1).timeout
	_check(tip.is_visible_in_tree(), "Подсказка динамика должна быть видимой после задержки.")
	var mute_size := tip.size
	_check(tip.size.x < 160 and Tooltip.BACKGROUND.a == 1.0, "Короткий тултип должен быть компактным и непрозрачным.")
	_check(watch.mute.get_tooltip(Vector2.ZERO).is_empty() and watch.mute.tooltip_text.ends_with("ПКМ — громкость")
		and not watch.mute.accessibility_name.contains("ПКМ"), "Нужна только одна подсказка, с клавишей в тексте.")
	_move(watch.intel.boss.get_rect().get_center())
	await create_timer(Tooltip.DELAY + 0.1).timeout
	_check(tip.is_visible_in_tree() and tip._visible_title == Run.NAMES[watch.run.boss_kind],
		"У босса должна быть отдельная подсказка с заголовком.")
	_check(tip.size.x >= 235 and tip.size.x <= 265 and tip._body.get_line_count() > 4,
		"Длинный текст должен переноситься по ширине шрифта.")
	_check(tip._body.max_lines_visible == -1, "Подсказку нельзя обрезать по числу строк.")
	print("%s: динамик %s, босс %s логических px." % [pixels, mute_size, tip.size])

	var probe := Tooltip.TargetZone.new()
	probe.position = Vector2(1260, 700)
	probe.size = Vector2(20, 20)
	probe.tooltip_text = watch.intel.boss.tooltip_text
	watch.add_child(probe)
	Tooltip.title(probe, "Проверка границы")
	_move(Vector2(1270, 711))
	await create_timer(Tooltip.DELAY + 0.1).timeout
	var screen := root.get_final_transform() * tip.get_global_rect()
	_check(tip.is_visible_in_tree() and Rect2(Vector2.ZERO, Vector2(pixels)).encloses(screen),
		"Плашка должна целиком поместиться у нижнего правого угла окна %s." % pixels)

	var location := tip.get_rect().get_center()
	var presses := [0]
	var behind := watch._button("", Rect2(location - Vector2(15, 15), Vector2(30, 30)),
		func() -> void: presses[0] += 1)
	_move(location)
	await process_frame
	_check(tip.is_visible_in_tree(), "Плашка сохраняется под курсором.")
	_click(location)
	_check(presses[0] == 0 and not tip.visible, "Клик по тултипу не должен пройти к фоновой кнопке.")
	_click(location)
	_check(presses[0] == 1, "После закрытия тултипа кнопка должна снова принимать клики.")
	behind.free()
	probe.free()
	await process_frame


func _hover(control: Control) -> void:
	_move(Vector2(3, 3))
	await process_frame
	await process_frame
	_move(control.get_rect().get_center())
	await create_timer(Tooltip.DELAY + 0.1).timeout

func _check_camp_hovers(watch: Watch) -> void:
	var run := watch.run
	var tip := watch.tooltip
	run.wave = 2
	run.phase = Run.Phase.RITUAL
	run.shop.assign([{"type": "rare", "key": "guard", "gift": "thorns", "price": 7, "sold": false}])
	watch.camp.page = Camp.Page.SHOP
	watch.camp.choice = 0
	watch._sync()
	await _hover(watch.camp.cards[0])
	_check(tip.visible and tip._visible_title.contains("Щитоносец")
		and tip._visible_text.contains(Run.GIFTS["thorns"]["desc"]),
		"Карточка торговца показывает полное описание редкого бойца.")
	_check(tip.get_rect().end.x < watch.camp.cards[0].position.x,
		"Описание товара не должно перекрывать соседние строки витрины.")
	await _hover(watch.camp.apply)
	_check(watch.camp.apply.disabled and tip.visible and tip._visible_text == "Не хватает душ.",
		"Недоступная кнопка показывает причину.")
	await _hover(watch.intel.lanes[0])
	_check(tip.visible and tip._visible_title == "Линия 1", "У прогноза линии свой тултип.")
	for lane in watch.intel.lanes:
		_check(not tip.get_rect().intersects(lane.get_rect()), "Подсказка не перекрывает список линий.")

	run.relics.assign(["tooth"])
	watch.intel._toggle(watch, "relics")
	await _hover(watch.intel.relic_hints[0])
	_check(tip.visible and tip._visible_text == Run.RELICS["tooth"]["desc"], "У реликвии есть полное описание.")
	watch.intel._toggle(watch, "relics")

	var archer := run.at(2, 1)
	archer.gifts["volley"] = 2
	watch.intel.inspected_id = archer.id
	watch.intel.update_inspection(watch)
	await _hover(watch.intel.gift_hints[0])
	_check(tip.visible and tip._visible_title.ends_with("×2"), "У дара бойца указано число копий.")

	run._hit(archer, archer.hp)
	watch.camp.page = Camp.Page.RITES
	watch.camp.rite = 0
	watch._sync()
	await _hover(watch.camp.cards[0])
	_check(tip.visible and tip._visible_text.contains("Доп. стрела ×2"),
		"На кладбище тултип перечисляет сохранённые дары бойца.")
