extends SceneTree

const MAIN = preload("res://main.tscn")
const Run = preload("res://game/run.gd")
const Watch = preload("res://game/watch.gd")
const HUD = preload("res://game/watch_hud.gd")
const Camp = preload("res://game/watch_camp.gd")
const Intel = preload("res://game/watch_intel.gd")
const BATTLE_TICK_LIMIT := 3600

var failed := false

func _initialize() -> void:
	call_deferred("_run_test")

func _run_test() -> void:
	var watch := MAIN.instantiate() as Watch
	watch.run_seed = 37
	root.add_child(watch)
	watch.set_physics_process(false)
	await process_frame
	if not _check(watch.primary != null and watch.run != null, "Главная сцена должна создать HUD и модель."):
		quit(1)
		return
	_check_controls(watch)
	_check_catalog_layout(watch)
	_check_wipe(watch)
	if not failed:
		print("Костяной дозор: кнопки, ритуалы, магазин, обе развязки и повторный забег проверены.")
	quit(1 if failed else 0)

func _check(condition: bool, description: String) -> bool:
	if not condition:
		failed = true
		push_error(description)
	return condition

func _click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	for down in [true, false]:
		var event := InputEventMouseButton.new()
		event.position = at
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = down
		root.push_input(event, true)

func _press(button: Button) -> void:
	_click(button.get_rect().get_center())

func _finish_battle(watch: Watch) -> bool:
	if not _check(watch.run.phase == Run.Phase.BATTLE and watch.primary.disabled,
			"Кнопка запуска должна начать бой и стать недоступной."):
		return false
	for tick in BATTLE_TICK_LIMIT:
		watch._physics_process(Run.STEP)
		if watch.run.phase != Run.Phase.BATTLE:
			return true
	return _check(false, "Бой не завершился за 60 игровых секунд.")

func _gift(watch: Watch, archer: Run.Fighter) -> void:
	watch.run.gifts_offered.assign(["volley", "poison", "vamp"])
	watch._sync()
	_press(watch.camp.tabs[Camp.Page.GIFTS])
	_press(watch.camp.cards[0])
	var guard := watch.run.at(2, 2)
	_click(Vector2(guard.x, watch._lane_y(2)))
	_check(watch.camp.apply.disabled and not watch.camp.apply.tooltip_text.is_empty(),
		"Классовый дар требует подходящую цель и объясняет причину отказа.")
	_click(Vector2(archer.x, watch._lane_y(archer.lane)))
	_press(watch.camp.apply)
	_check(watch.run.gifts_offered.is_empty() and not watch.primary.disabled,
		"Назначение дара должно открыть выход из лагеря.")

func _check_controls(watch: Watch) -> void:
	var run := watch.run
	var original_waves := run.waves.duplicate(true)
	var original_boss := run.boss_kind
	_press(watch.mute)
	_check(watch.sound.muted, "Кнопка звука выключает звук.")
	_press(watch.intel.boss)
	_check(watch.intel.overlay.visible and watch.intel.boss.tooltip_text.contains("60% урона стрел"),
		"Подсказка о боссе доступна с начала забега.")
	_press(watch.intel.boss)
	var archer := run.at(2, 1)
	_click(Vector2(archer.x, watch._lane_y(2)))
	_check(watch.selected == archer.id, "Первый клик выделяет лучника.")
	_click(Vector2(Run.SLOT_X[0], watch._lane_y(2)))
	_check(run.at(2, 0) == archer and run.at(2, 1) == null and watch.selected == 0,
		"Второй клик переставляет лучника и снимает выделение.")

	run.waves[0] = []
	_press(watch.primary)
	if not _finish_battle(watch):
		return
	_check(run.phase == Run.Phase.RITUAL and watch.primary.disabled and run.souls == 5,
		"После боя лагерь требует бесплатный дар и начисляет души.")
	_press(watch.primary)
	_check(run.phase == Run.Phase.RITUAL, "Недоступная кнопка выхода не срабатывает.")
	_press(watch.camp.tabs[Camp.Page.RITES])
	_press(watch.camp.rites[2])
	_click(Vector2(archer.x, watch._lane_y(2)))
	_press(watch.camp.apply)
	_check(archer.level == 1 and not archer.gifts.has("volley") and run.souls == 3,
		"Усиление покупается до дара и не даёт вторую стрелу.")
	_press(watch.camp.rites[1])
	_press(watch.camp.cards[0])
	_press(watch.camp.apply)
	_check(run.allies.size() == 4 and run.souls == 0 and watch.camp.apply.disabled,
		"Призыв расходует души и блокируется при пустом кошельке.")
	_gift(watch, archer)
	_press(watch.primary)
	_press(watch.camp_button)
	_check(run.phase == Run.Phase.RITUAL and run.souls == 0 and run.gifts_offered.is_empty(),
		"Возврат в лагерь сохраняет состояние награды и кошелька.")
	_press(watch.primary)

	run.waves[1] = []
	var sword := run.at(1, 2)
	_press(watch.primary)
	run._hit(sword, sword.hp)
	if not _finish_battle(watch):
		return
	_check(run.phase == Run.Phase.RITUAL and run.shop.size() == 5 and run.wave == 2,
		"После второй волны открывается магазин.")
	_press(watch.camp.tabs[Camp.Page.RITES])
	_press(watch.camp.rites[0])
	_press(watch.camp.cards[0])
	_press(watch.camp.apply)
	_check(sword in run.allies and run.souls == 3, "Воскрешение возвращает того же бойца.")
	_visit_shop(watch, archer)
	_gift(watch, archer)
	_check(archer.gifts["volley"] == 3, "Повторные дары складываются у одного лучника.")
	watch.intel.inspected_id = archer.id
	watch.intel.update_inspection(watch)
	_check(watch.intel.gift_hints[0].tooltip_text.replace("\n", " ").contains(Run.GIFTS["volley"]["desc"]),
		"У приобретённого дара доступно полное описание.")

	_press(watch.primary)
	run.health = 1
	run.waves[2] = [[0.0, 4, "hound"]]
	_press(watch.primary)
	if not _finish_battle(watch):
		return
	_check(run.phase == Run.Phase.DEFEAT and not watch.primary.disabled,
		"После поражения доступна кнопка нового забега.")
	_press(watch.primary)
	_check(run.phase == Run.Phase.PLAN and run.wave == 0 and run.health == run.max_health
		and run.allies.size() == 3 and run.at(2, 1).gifts.is_empty() and run.relics.is_empty()
		and run.souls == 0 and watch.effects.is_empty() and watch.sound.muted
		and run.seed_value == 37 and run.waves == original_waves and run.boss_kind == original_boss,
		"Новый забег восстанавливает начальное состояние и воспроизводит явно заданный сид.")
	run.wave = 7
	run.boss_kind = "giant"
	run.waves[7] = [[0.0, 2, "giant"]]
	watch._sync()
	_check(watch.intel.lanes.filter(func(lane: Control) -> bool: return lane.visible).size() == 1
		and watch.intel.lanes[2].tooltip_text.contains("все пять линий"),
		"Великан получает одну сводку об угрозе на всех линиях.")
	run.boss_kind = "elder"
	run.waves[7] = [[0.0, 2, "militia"], [8.0, 2, "elder"]]
	watch._sync()
	var lane_hint: String = watch.intel.lanes[2].tooltip_text
	_check(lane_hint.contains("Ополченец · броня") and lane_hint.contains("Староста · броня")
		and lane_hint.contains("60% урона стрел"), "Прогноз объясняет броню защищённых врагов.")
	run.waves[7] = []
	_press(watch.primary)
	if not _finish_battle(watch):
		return
	_check(run.phase == Run.Phase.VICTORY and not watch.primary.disabled,
		"После восьмой волны доступен повторный забег и при победе.")
	_press(watch.primary)
	_check(run.wave == 0 and run.phase == Run.Phase.PLAN, "Кнопка победы начинает новый забег.")
	_check(HUD.souls(1) == "1 душа" and HUD.souls(2) == "2 души"
		and HUD.souls(5) == "5 душ" and HUD.souls(11) == "11 душ"
		and HUD.souls(22) == "22 души" and HUD.souls(114) == "114 душ", "Цены склоняются правильно.")

func _visit_shop(watch: Watch, archer: Run.Fighter) -> void:
	var run := watch.run
	run.souls = 27
	watch._sync()
	_press(watch.camp.tabs[Camp.Page.SHOP])
	_press(watch.camp.reroll)
	_check(run.souls == 26 and run.reroll_cost == 2 and watch.camp.reroll.text.ends_with("2 души"),
		"Обновление витрины стоит одну душу и удваивает следующую цену.")
	run.shop.assign([
		{"type": "gift", "key": "volley", "gift": "", "price": 3, "sold": false},
		{"type": "rare", "key": "guard", "gift": "thorns", "price": 6, "sold": false},
		{"type": "relic", "key": "tooth", "gift": "", "price": 7, "sold": false},
	])
	watch._sync()
	_press(watch.camp.cards[0])
	_check(String(watch.camp.cards[0].get_meta("tooltip_title")).contains("3 души") and watch.camp.apply.disabled,
		"Стоимость и эффект видны до покупки, для дара нужна цель.")
	_click(Vector2(archer.x, watch._lane_y(archer.lane)))
	_press(watch.camp.apply)
	_check(run.shop[0]["sold"] and watch.camp.apply.disabled, "Проданный товар повторно не купить.")
	_press(watch.camp.cards[1])
	_press(watch.camp.apply)
	_check(run.allies.back().rare and run.allies.back().gifts.get("thorns") == 1,
		"Редкий боец прибывает со своим даром.")
	_press(watch.camp.cards[2])
	_press(watch.camp.apply)
	_check(run.relics == ["tooth"] and run.gifts_offered.size() == 4 and run.souls == 10,
		"Зуб мудрости сразу добавляет четвёртый дар, души списываются за покупки.")
	_press(watch.intel.relics)
	_check(watch.intel.relic_hints[0].visible and watch.intel.relic_hints[0].tooltip_text.replace("\n", " ").contains(Run.RELICS["tooth"]["desc"]),
		"У полученной реликвии доступно полное описание.")
	_press(watch.intel.relics)


func _measure(watch: Watch, value: String, area: Rect2, size: int, min_size: int) -> int:
	var original := watch.hud.layout_paragraph(value, area.size.x, size)
	var lines := original.get_line_count()
	var fitted := watch.hud.fit_paragraph(value, area, size, min_size)
	_check(fitted.get_size().y <= area.size.y and fitted.max_lines_visible == -1,
		"Полный текст не помещается (%d строк): %s" % [lines, value])
	return lines

func _check_catalog_layout(watch: Watch) -> void:
	var camp := watch.camp
	var run := Run.new()
	run.reset(37)
	run.phase = Run.Phase.RITUAL
	var detail_lines := 0
	var relic_lines := 0
	for key in Run.GIFTS:
		var gift: Dictionary = Run.GIFTS[key]
		var kind: String = gift["kind"]
		run.gifts_offered.assign([key])
		camp.page = Camp.Page.GIFTS
		var item := camp._item(run, 0)
		_check(item["tag"] == Run.NAMES.get(kind, "Любой"), "Карточка дара показывает класс.")
		detail_lines = maxi(detail_lines, _measure(watch, item["detail"], Camp.DETAIL, 14, 13))
		camp.page = Camp.Page.SHOP
		run.shop.assign([{"type": "gift", "key": key, "gift": "", "price": 3, "sold": false}])
		detail_lines = maxi(detail_lines, _measure(watch, camp._item(run, 0)["detail"], Camp.DETAIL, 14, 13))
		if not kind.is_empty():
			run.shop.assign([{"type": "rare", "key": kind, "gift": key, "price": 7, "sold": false}])
			detail_lines = maxi(detail_lines, _measure(watch, camp._item(run, 0)["detail"], Camp.DETAIL, 14, 13))
	for key in Run.RELICS:
		run.shop.assign([{"type": "relic", "key": key, "gift": "", "price": 10, "sold": false}])
		detail_lines = maxi(detail_lines, _measure(watch, camp._item(run, 0)["detail"], Camp.DETAIL, 14, 13))
		var area := Rect2(0, 0, Intel.RELIC_TEXT_WIDTH, Intel.RELIC_TEXT_HEIGHT)
		relic_lines = maxi(relic_lines, _measure(watch, Run.RELICS[key]["desc"], area, 14, 13))
	for compact in [false, true]:
		_measure(watch, Intel.GIANT_SUMMARY, watch.intel.giant_text_area(compact), 15, 15)
	print("Каталог до ограничения строк: лагерь и торговец до %d, справка реликвий до %d." %
		[detail_lines, relic_lines])

func _check_wipe(watch: Watch) -> void:
	watch._restart()
	var run := watch.run
	var archer := run.at(2, 1)
	run.wave = 6
	run.boss_kind = "giant"
	run.waves[6] = []
	run.waves[7] = [[0.0, 2, "giant"]]
	_press(watch.primary)
	for unit in run.allies.duplicate():
		run._hit(unit, unit.hp)
	if not _finish_battle(watch):
		return
	if not _check(run.allies.is_empty() and not run.graves.is_empty() and watch.primary.disabled,
			"После гибели всего строя лагерь должен предложить восстановление."):
		return
	_check(watch.intel.lanes[2].get_rect() == watch.intel.giant_card(true),
		"Подсказка Великана должна совпадать с его पлашкой в лагере.")
	for key in Run.GIFTS:
		archer.gifts[key] = 2
	for i in 3:
		run.graves.append(run._fighter("sword", 0, 0))
	_check(watch.camp.page == Camp.Page.RITES and watch.camp.rite == 0,
		"При гибели всех открывается кладбище.")
	watch._sync()
	var index := run.graves.find(archer)
	var card := watch.camp.cards[index]
	_check(String(card.get_meta("tooltip_title")).contains("Даров %d" % (Run.GIFTS.size() * 2)) and card.tooltip_text.contains("Яд ×2\nВампиризм ×2"),
		"На карточке погибшего видно число даров и список при наведении.")
	_press(card)
	_check(watch.camp.previous.visible and not watch.camp.apply.disabled,
		"Кладбище с несколькими страницами позволяет вернуть бойца.")
	_measure(watch, watch.camp._detail(run), Camp.PAGED_DETAIL, 14, 13)
	_measure(watch, watch.camp._status(run), Camp.STATUS, 13, 12)
	_press(watch.camp.tabs[Camp.Page.GIFTS])
	_measure(watch, watch.camp._detail(run), Camp.DETAIL, 14, 13)
	_measure(watch, watch.camp._status(run), Camp.STATUS, 13, 12)
	_check(watch.camp.apply.disabled and not watch.camp.apply.tooltip_text.is_empty(),
		"При пустом строе статус дара объясняет, как вернуться к выбору.")
	_press(watch.camp.tabs[Camp.Page.RITES])
	_press(card)
	_press(watch.camp.apply)
	_check(archer in run.allies and not run.gifts_offered.is_empty() and watch.primary.disabled,
		"После воскрешения появляется обязательный выбор дара.")
