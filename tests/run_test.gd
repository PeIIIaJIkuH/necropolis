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
	_generation()
	_rituals()
	_shop()
	_wipe()
	_capacity()
	_progression()
	if failures == 0:
		print("Костяной дозор: все проверки пройдены.")
	quit(1 if failures else 0)

func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func _fresh(run_seed: int = 42) -> Run:
	var run := Run.new()
	run.reset(run_seed)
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
	run.waves[0] = [[0.0, 1, "hound"], [0.0, 2, "hound"]]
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
	archer.gifts["volley"] = 1
	run.launch()
	run._spawn_index = run.waves[run.wave].size()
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
	for tick in 132:
		if run.phase != Run.Phase.BATTLE or run.elapsed >= 2.20:
			break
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
	run.waves[0] = [[0.0, 2, "hound"], [0.62, 2, "hound"], [1.24, 2, "hound"]]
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

func _generation() -> void:
	var bosses := {}
	var schedules := {}
	var ordinary_kinds := {}
	for run_seed in range(-2, 64):
		if run_seed == -1:
			continue
		var run := _fresh(run_seed)
		var same := _fresh(run_seed)
		_check(run.seed_value == run_seed and run.waves == same.waves and run.boss_kind == same.boss_kind,
			"Явный сид воспроизводит расписание и босса.")
		bosses[run.boss_kind] = true
		schedules[str(run.waves)] = true
		_check(run.waves.size() == Run.WAVE_NAMES.size() and run.waves.size() == 8, "В акте восемь волн.")
		for index in 8:
			var lane_sizes := {}
			var previous := -1.0
			for entry: Array in run.waves[index]:
				var time: float = entry[0]
				var lane: int = entry[1]
				_check(time >= 0.0 and time >= previous and lane >= 0 and lane < Run.LANES,
					"У записей волны корректные время, порядок и линия.")
				previous = time
				lane_sizes[lane] = lane_sizes.get(lane, 0) + 1
				if index < 7:
					ordinary_kinds[entry[2]] = true
			if index < 7:
				var counts: Array = [[2], [3], [3], [4], [4], [4, 5], [5]][index]
				_check(lane_sizes.size() in counts and lane_sizes.values().max() <= 5,
					"Обычная волна укладывается в число линий и врагов на линии.")
			elif run.boss_kind == "giant":
				_check(run.waves[index] == [[0.0, 2, "giant"]], "Великан выходит один по центру.")
			else:
				var last: Array = run.waves[index].back()
				_check(last[2] == "elder" and absf(last[0] - 8.0) <= 0.21 and lane_sizes.size() in [3, 4, 5]
					and lane_sizes.values().max() <= 4,
					"Подкрепление старосты видно в прогнозе, сам староста выходит последним.")
		_hold_first_wave(run)
	_check(bosses.has_all(["giant", "elder"]) and schedules.size() >= 60, "Сиды дают разнообразные волны и обоих боссов.")
	_check(ordinary_kinds.size() == 4 and ordinary_kinds.has_all(["peasant", "hound", "militia", "hunter"]),
		"В акте встречаются все четыре обычных противника.")

func _hold_first_wave(run: Run) -> void:
	var pressure := {}
	for entry: Array in run.waves[0]:
		pressure[entry[1]] = pressure.get(entry[1], 0) + 1
		_check(entry[2] in ["hound", "peasant"], "В первой волне только слабые враги.")
	var lanes := pressure.keys()
	lanes.sort_custom(func(a: int, b: int) -> bool: return pressure[a] < pressure[b])
	_check(pressure[lanes[0]] == 1 and pressure[lanes[1]] in [2, 3], "Первая волна делится на слабую и сильную линии.")
	run.move(1, lanes[0], 2)
	run.move(2, lanes[1], 2)
	run.move(3, lanes[1], 1)
	run.launch()
	_finish(run)
	_check(run.health == 85 and run.allies.size() == 3 and run.wave == 1 and run.souls == 5,
		"При расстановке по прогнозу первая волна проходит без потерь, сид %d." % run.seed_value)

func _rituals() -> void:
	var run := _fresh()
	var archer := run.at(2, 1)
	_check(not run.open_camp() and not run.perform_ritual("upgrade", archer.id), "До первого боя лагерь закрыт.")
	run._wave_cleared()
	_check(not run.launch() and not run.finish_ritual(), "Нужно вручить дар перед выходом из лагеря.")
	_check(run.gifts_offered.size() == 3 and not run.take_gift("unknown", archer.id)
		and not run.take_gift(run.gifts_offered[0], 999), "Недоступные подарки и цели отклоняются.")
	_check(not run.perform_ritual("raise", 999) and not run.perform_ritual("recruit", 0, "hound")
		and run.souls == 5, "Неверные обряды не расходуют души.")
	_check(run.perform_ritual("upgrade", archer.id) and archer.level == 1
		and archer.max_hp == Run.STATS["archer"][0] + 16
		and archer.hp == archer.max_hp and not archer.gifts.has("volley") and run.souls == 3,
		"Улучшение за две души влияет только на выбранного бойца, без дополнительной стрелы.")
	var slot := run.ritual_slot()
	_check(run.perform_ritual("recruit", 0, "guard") and run.at(slot.x, slot.y).kind == "guard"
		and run.souls == 0 and not run.perform_ritual("upgrade", archer.id), "Призыв стоит три души и занимает свободную клетку.")
	var gift := run.gifts_offered[0]
	var target := _recipient(run, gift)
	target.gifts[gift] = 1
	_check(run.take_gift(gift, target.id) and run.gifts_offered.is_empty() and target.gifts[gift] == 2
		and not run.take_gift(gift, target.id), "Один бесплатный дар складывается с уже имеющимся.")
	_check(run.finish_ritual() and run.open_camp() and run.gifts_offered.is_empty()
		and run.souls == 0 and run.wave == 1, "Возврат в лагерь сохраняет выбор, души и волну.")

	# An upgrade increases projectile damage even without the volley gift.
	run.finish_ritual()
	run.waves[1] = [[0.0, archer.lane, "knight"]]
	var shots: Array[Dictionary] = []
	run.battle_event.connect(func(event: Dictionary) -> void:
		if event["kind"] == "shot":
			shots.append(event)
	)
	archer.gifts.clear()
	run.launch()
	for tick in 110:
		run.tick()
	_check(shots.size() >= 2 and shots.all(func(event: Dictionary) -> bool: return event["offset"] == 0.0),
		"Лучник без дара выпускает одиночные стрелы даже после улучшения.")

func _shop() -> void:
	var run := _fresh()
	run._wave_cleared()
	_check(run.shop.is_empty() and not run.can_reroll(), "После первой волны торговца нет.")
	run._wave_cleared()
	_check_shop(run)
	var before := run.shop.duplicate(true)
	run.souls = 30
	_check(run.reroll() and run.reroll_cost == 2 and run.souls == 29 and run.shop != before,
		"Первый реролл меняет витрину за одну душу.")
	_check(run.reroll() and run.reroll_cost == 4 and run.souls == 27, "Цена реролла удваивается.")
	_check_shop(run)
	var purchased := run.shop[0]
	var recipient := _recipient(run, purchased["key"])
	var expected := run.souls - int(purchased["price"])
	_check(not run.buy(-1) and not run.buy(99) and not run.buy(0, 999) and run.souls == 27,
		"Неверные индексы и цели не меняют состояние.")
	_check(run.buy(0, recipient.id) and recipient.gifts[purchased["key"]] == 1 and purchased["sold"]
		and run.souls == expected and not run.buy(0, recipient.id), "Дар продаётся один раз по объявленной цене.")
	var rare := run.shop[2]
	var slot := run.ritual_slot()
	expected = run.souls - int(rare["price"])
	_check(run.buy(2), "Редкий боец доступен при свободном месте.")
	var unit := run.at(slot.x, slot.y)
	_check(unit != null and unit.rare and unit.kind == rare["key"] and unit.gifts[rare["gift"]] == 1
		and run.souls == expected, "Редкий боец приходит с врождённым классовым даром.")

	run.shop[4]["key"] = "tooth"
	var choices := run.gifts_offered.duplicate()
	expected = run.souls - int(run.shop[4]["price"])
	_check(run.buy(4) and run.souls == expected and "tooth" in run.relics
		and run.gifts_offered.size() == 4 and run.gifts_offered.slice(0, 3) == choices
		and not run.buy(4), "Зуб мудрости дополняет текущий выбор одной новой возможностью.")
	_check_choices(run, 4)
	run.souls = 50
	_check(run.reroll() and run.shop[4]["key"] != "tooth", "Купленная реликвия исчезает из будущих витрин.")
	var gift := run.gifts_offered[0]
	run.take_gift(gift, _recipient(run, gift).id)
	before = run.shop.duplicate(true)
	var budget := run.souls
	_check(run.finish_ritual() and not run.buy(2) and not run.reroll() and run.open_camp()
		and run.shop == before and run.reroll_cost == 8 and run.souls == budget,
		"Между лагерем и планом сохраняются витрина и цена реролла.")
	run._wave_cleared()
	_check(run.shop.is_empty(), "Витрина закрывается вне торгового визита.")
	run._wave_cleared()
	run._wave_cleared()
	_check_shop(run)
	_check(run.reroll_cost == 1 and run.shop[4]["key"] != "tooth", "Новый визит сбрасывает цену реролла.")
	_check_choices(run, 4)

func _wipe() -> void:
	var run := _fresh()
	run.wave = 1
	var fallen := run.allies[1]
	fallen.level = 1
	fallen.max_hp += 16
	fallen.gifts["thorns"] = 2
	for unit in run.allies:
		unit.hp = 0
		run.graves.append(unit)
	run.allies.clear()
	run._wave_cleared()
	_check(run.gifts_offered.is_empty() and not run.finish_ritual(), "При вайпе сначала нужно вернуть бойца.")
	run.souls = int(run.shop[4]["price"])
	_check(not run.buy(4), "Реликвия не может лишить пустую армию денег на воскрешение.")
	run.souls = 5
	_check(run.reroll() and run.reroll() and run.souls == 2 and not run.can_reroll(),
		"При вайпе реролл оставляет две души на воскрешение.")
	_check(run.perform_ritual("raise", fallen.id) and run.souls == 0 and run.allies.front() == fallen
		and fallen.level == 1 and fallen.hp == 160 and fallen.gifts["thorns"] == 2,
		"Воскрешение сохраняет объект бойца, улучшение и количество даров.")
	_check_choices(run, 3)

func _capacity() -> void:
	var run := _fresh()
	run.wave = 1
	run._wave_cleared()
	run.souls = 100
	run.shop[0]["key"] = "volley"
	_check(not run.can_buy(0, run.at(1, 2).id) and not run.buy(0, run.at(1, 2).id)
		and run.souls == 100 and not run.shop[0]["sold"], "Классовый дар нельзя купить для бойца другого класса.")
	for recruit in range(Run.LANES * Run.SLOTS - 3):
		_check(run.perform_ritual("recruit", 0, "sword"), "Призыв возможен, пока на поле есть место.")
	var budget := run.souls
	_check(run.ritual_slot() == Vector2i(-1, -1) and not run.can_buy(2) and not run.buy(2)
		and not run.perform_ritual("recruit", 0, "guard") and run.souls == budget and not run.shop[2]["sold"],
		"На полном поле покупка бойца и призыв отклоняются без расхода душ.")

func _check_shop(run: Run) -> void:
	_check(run.shop.size() == 5, "У торговца пять предложений.")
	if run.shop.size() != 5:
		return
	for index in 5:
		var offer := run.shop[index]
		var expected_type: String = ["gift", "gift", "rare", "rare", "relic"][index]
		var min_price: int = [3, 3, 6, 6, 7][index]
		var max_price: int = [5, 5, 8, 8, 10][index]
		_check(offer.has_all(["type", "key", "gift", "price", "sold"]) and offer["type"] == expected_type
			and offer["price"] >= min_price and offer["price"] <= max_price and not offer["sold"],
			"В предложении заполнены поля и указана цена своего диапазона.")
		if expected_type == "rare":
			_check(Run.GIFTS[offer["gift"]]["kind"] == offer["key"], "Врождённый дар соответствует классу.")
		else:
			_check(offer["gift"].is_empty(), "Поле врождённого дара нужно только редким бойцам.")
	_check(run.shop[0]["key"] != run.shop[1]["key"] and run.shop[2]["key"] != run.shop[3]["key"],
		"В одной витрине разные подарки и классы.")

func _check_choices(run: Run, count: int) -> void:
	var unique := {}
	for gift in run.gifts_offered:
		unique[gift] = true
		_check(_recipient(run, gift) != null, "У каждого бесплатного дара есть живой совместимый получатель.")
	_check(run.gifts_offered.size() == count and unique.size() == count, "Свободный выбор состоит из разных даров.")

func _recipient(run: Run, gift: String) -> Run.Fighter:
	var kind: String = Run.GIFTS[gift]["kind"]
	for unit in run.allies:
		if unit.hp > 0 and (kind.is_empty() or unit.kind == kind):
			return unit
	return null

func _progression() -> void:
	var run := _fresh()
	var same := _fresh()
	var forecast := run.waves.duplicate(true)
	for index in 8:
		# Empty schedules exercise the campaign transition through the actual battle tick.
		run.waves[index] = []
		same.waves[index] = []
		_check(run.launch() and same.launch(), "Волну можно запустить из расстановки.")
		_check(run.shop.is_empty(), "В бою витрина закрыта.")
		run.tick()
		same.tick()
		if index == 7:
			break
		_check(run.wave == index + 1 and run.phase == Run.Phase.RITUAL and run.souls == (index + 1) * 5,
			"После обычной волны индекс сдвигается и начисляются пять душ.")
		_check((not run.shop.is_empty()) == ((index + 1) in [2, 5, 7]), "Торговец приходит после волн 2, 5 и 7.")
		_check(run.gifts_offered == same.gifts_offered and run.shop == same.shop,
			"Одинаковый сид и состав дают одинаковые дары и витрину.")
		_check_choices(run, 3)
		for model: Run in [run, same]:
			var gift := model.gifts_offered[0]
			_check(model.take_gift(gift, _recipient(model, gift).id) and model.finish_ritual(),
				"Один бесплатный дар открывает расстановку.")
	_check(run.phase == Run.Phase.VICTORY and run.wave == 7 and run.souls == 35 and not run.open_camp(),
		"Восьмая волна завершает забег без нового лагеря.")
	run.relics.append("tooth")
	run.reset(42)
	_check(run.phase == Run.Phase.PLAN and run.wave == 0 and run.health == 85 and run.allies.size() == 3
		and run.graves.is_empty() and run.enemies.is_empty() and run.arrows.is_empty()
		and run.souls == 0 and run.shop.is_empty() and run.gifts_offered.is_empty() and run.relics.is_empty()
		and run.reroll_cost == 1 and run.waves == forecast and run.allies[0].gifts.is_empty(),
		"Повтор с тем же сидом возвращает исходные поле, экономику и расписание.")
