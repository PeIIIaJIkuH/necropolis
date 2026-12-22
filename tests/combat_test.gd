extends SceneTree

const Battle = preload("res://game/battle.gd")

var failures := 0

func _initialize() -> void:
	_hunter()
	_arrows_and_poison()
	_delayed_volley()
	_armor()
	_poison_ticks()
	_melee()
	_guard()
	_formation_and_transfer()
	_tempo()
	_giant()
	_elder()
	_stunned_boss("giant")
	_stunned_boss("elder")
	for kind in ["giant", "elder"]:
		_boss_breach(kind)
	if failures == 0:
		print("Боевые проверки пройдены.")
	quit(1 if failures else 0)

func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func _battle(schedule: Array = []) -> Battle:
	var battle := Battle.new()
	battle._reset_battle()
	battle.allies.clear()
	battle.waves = [schedule]
	return battle

func _add(battle: Battle, kind: String, lane: int, slot: int, x: float = Battle.ENTRY_X) -> Battle.Fighter:
	var unit := battle._fighter(kind, lane, slot)
	if slot < 0:
		unit.x = x
		battle.enemies.append(unit)
	else:
		battle.allies.append(unit)
	return unit

func _ticks(battle: Battle, count: int) -> void:
	for tick in count:
		battle.tick()

func _resolve(battle: Battle, limit: int) -> void:
	for tick in limit:
		if battle.phase != Battle.Phase.BATTLE:
			return
		battle.tick()
	_check(false, "Бой превысил лимит тактов.")

func _hunter() -> void:
	var battle := _battle([[0.0, 1, "hunter"]])
	var sword := _add(battle, "sword", 1, 2)
	var back := _add(battle, "guard", 1, 1)
	var shots: Array[float] = []
	var strikes: Array[float] = []
	var record_attack := func(event: Dictionary) -> void:
		if event.kind == "shot":
			shots.append(event.x - sword.x)
		if event.kind == "hit" and event.target_id == sword.id:
			strikes.append(battle.enemies[0].x - sword.x)
	battle.battle_event.connect(record_attack)
	battle.launch()
	_resolve(battle, 700)
	battle.battle_event.disconnect(record_attack)
	_check(shots == [Battle.HUNTER_RANGE], "Охотник должен выстрелить ровно один раз со 135 px.")
	_check(strikes.size() >= 2 and is_equal_approx(strikes[1], Battle.CONTACT),
		"После засады охотник должен атаковать в обычном контакте.")
	_check(battle.phase == Battle.Phase.VICTORY and battle.health == 85 and back.hp == back.max_hp,
		"Мечник способен отбить охотника без лучника.")

	battle = _battle([[0.0, 1, "hunter"]])
	var empty_lane_shots: Array[Dictionary] = []
	battle.battle_event.connect(func(event: Dictionary) -> void:
		if event.kind == "shot":
			empty_lane_shots.append(event)
	)
	battle.launch()
	_resolve(battle, 700)
	_check(battle.health == 70 and empty_lane_shots.is_empty(),
		"Охотник на пустой линии прорывается без выстрела.")

func _arrows_and_poison() -> void:
	var battle := _battle()
	var bow := _add(battle, "archer", 2, 2)
	bow.level = 1
	var first := _add(battle, "knight", 2, -1, 550.0)
	battle._release(bow, first)
	_check(battle.arrows.size() == 1 and battle.arrows[0].damage == 26,
		"Уровень прибавляет 5 урона и сохраняет одну стрелу.")
	battle.arrows.clear()
	bow.level = 0
	bow.hp = 20
	bow.gifts = {"volley": 1, "pierce": 2, "poison": 2, "vamp": 1, "execute": 1}
	first.hp = 20
	var second := _add(battle, "knight", 2, -1, 550.0)
	var third := _add(battle, "knight", 2, -1, 580.0)
	var fourth := _add(battle, "knight", 2, -1, 600.0)
	var shots: Array[Dictionary] = []
	battle.battle_event.connect(func(event: Dictionary) -> void:
		if event.kind == "shot":
			shots.append(event)
	)
	battle._release(bow, first)
	_check(battle.arrows.size() == 2 and battle.arrows[0].offset == -9.0
		and battle.arrows[1].offset == 9.0 and battle.arrows[1].delay == 0.115,
		"Один дар залпа сохраняет разведение и задержку.")
	battle._tick_arrows()
	_check(shots.size() == 1 and shots[0].upgraded_volley_start, "Первая стрела сразу даёт событие залпа.")
	for tick in 5:
		battle._tick_arrows()
	_check(shots.size() == 1, "Вторая стрела ещё ждёт.")
	battle._tick_arrows()
	_check(shots.size() == 2 and not shots[1].upgraded_volley_start, "Вторая стрела стартует на седьмом такте.")
	for tick in 20:
		battle._tick_arrows()
	_check(first.hp == 0 and second.hp == 54 and third.hp == 60 and fourth.hp == 73,
		"Обе стрелы применяют пробивание к разным целям по траектории.")
	_check(second.poison == 8 and third.poison == 8 and fourth.poison == 4 and bow.hp == 39,
		"Залп и пробивание накладывают яд и лечат вампиризмом.")
	for tick in 60:
		battle._can_act(second)
	_check(second.hp == 46 and second.poison == 8 and bow.hp == 39,
		"Тики яда идут с заданным уроном в секунду и не запускают прямые эффекты.")
	battle.relics = ["rat"]
	battle._hit(second, second.hp)
	_check(third.poison == 16 and fourth.poison == 4, "Крыса передаёт яд ближайшему живому врагу линии.")

func _delayed_volley() -> void:
	var battle := _battle()
	var bow := _add(battle, "archer", 4, 2)
	bow.gifts = {"volley": 2, "pierce": 1, "poison": 1}
	var giant := _add(battle, "giant", 2, -1, 570.0)
	battle._release(bow, giant)
	_check(battle.arrows.size() == 3, "Каждая копия залпа добавляет одну стрелу.")
	battle._hit(bow, bow.hp)
	for tick in 30:
		battle._tick_arrows()
	_check(giant.hp == giant.max_hp - 20 and giant.poison == 6,
		"Стрелы продолжают залп после гибели лучника и попадают в Великана по одному разу.")

func _armor() -> void:
	_check(Battle.ARMORED == ["militia", "giant", "elder"], "Интерфейс получает список бронированных врагов.")
	for kind in ["militia", "giant", "elder", "knight"]:
		var battle := _battle()
		var bow := _add(battle, "archer", 2, 2)
		var sword := _add(battle, "sword", 2, 1)
		sword.gifts = {"reach": 1}
		bow.gifts = {"poison": 1, "pierce": 1}
		var target := _add(battle, kind, 2, -1, 560.0)
		var armored: bool = kind != "knight"
		_check(bow.max_hp == 48, "У лучника 48 HP.")
		battle._release(bow, target)
		for tick in 8:
			battle._tick_arrows()
		var arrow_damage := 8 if armored else 21
		_check(target.max_hp - target.hp == arrow_damage and target.poison == 2,
			"%s: броня уменьшает только урон стрелы." % kind)
		var first := _add(battle, "knight", 2, -1, 540.0)
		battle._fire(bow, 6, 0.0, 0.0)
		for tick in 8:
			battle._tick_arrows()
		arrow_damage += 2 if armored else 4
		_check(first.max_hp - first.hp == 6 and target.max_hp - target.hp == arrow_damage,
			"%s: броня применяется после округления урона пробивания." % kind)
		battle._fire(bow, 1, 0.0, 0.0)
		for tick in 8:
			battle._tick_arrows()
		arrow_damage += 1
		_check(target.max_hp - target.hp == arrow_damage, "%s: стрела наносит минимум 1 урон." % kind)
		for tick in 60:
			battle._can_act(target)
		target.x = 549.0
		battle._release(sword, target)
		_check(target.max_hp - target.hp == arrow_damage + 6 + 27,
			"%s: яд и меч наносят полный урон." % kind)

func _poison_ticks() -> void:
	var battle := _battle()
	var foe := _add(battle, "giant", 2, -1)
	var target_id := foe.id
	var damage: Array[int] = []
	battle.battle_event.connect(func(event: Dictionary) -> void:
		if event.kind == "hit" and event.target_id == target_id:
			damage.append(event.damage)
	)
	foe.poison = 120
	for tick in 30:
		battle._can_act(foe)
	foe.poison += 120
	for tick in 29:
		battle._can_act(foe)
	_check(damage.is_empty() and foe.hp == foe.max_hp, "Яд не создаёт событий внутри секундного интервала.")
	battle._can_act(foe)
	_check(damage == [180] and foe.hp == foe.max_hp - 180, "Тик учитывает DPS до и после добавления стаков.")
	for tick in 60:
		battle._can_act(foe)
	_check(damage == [180, 240] and foe.hp == foe.max_hp - 420, "Большой стак создаёт один удар в секунду.")

func _melee() -> void:
	var battle := _battle()
	var sword := _add(battle, "sword", 0, 1)
	_add(battle, "guard", 0, 2)
	var primary := _add(battle, "knight", 0, -1, 549.0)
	var secondary := _add(battle, "knight", 0, -1, 549.0)
	var elsewhere := _add(battle, "knight", 1, -1, 549.0)
	_check(battle._enemy_for(sword) == null, "Меч без дара не достаёт через союзника.")
	sword.gifts = {"reach": 1, "cleave": 2, "poison": 1}
	_check(battle._enemy_for(sword) == primary, "Длинная рука достаёт через один слот.")
	battle._release(sword, primary)
	_check(primary.hp == 55 and secondary.hp == 41 and elsewhere.hp == 82
		and primary.poison == 2 and secondary.poison == 2, "Рассечение усиливает только вторичные цели линии.")

func _guard() -> void:
	var battle := _battle()
	var guard := _add(battle, "guard", 2, 2)
	guard.hp = 70
	guard.gifts = {"thorns": 2, "stun": 2, "poison": 1, "vamp": 1, "execute": 1}
	var foe := _add(battle, "elder", 2, -1, 549.0)
	foe.hp = 90
	var neighbor := _add(battle, "knight", 2, -1, 549.0)
	var far := _add(battle, "knight", 2, -1, 700.0)
	for hit in 3:
		battle._hit(guard, 10, foe)
	_check(foe.hp == 10 and foe.poison == 6 and guard.hp == 60,
		"Шипы складываются и активируют Палача, Яд и Вампиризм.")
	_check(is_equal_approx(foe.stun, 1.6) and is_equal_approx(neighbor.stun, 1.6) and far.stun == 0.0,
		"Каждый третий удар оглушает всех в контакте на 0.8с за копию.")

func _formation_and_transfer() -> void:
	var battle := _battle()
	battle.waves.append([])
	battle.relics = ["solo", "trio", "purse", "bell"]
	battle.souls = 12
	var solo := _add(battle, "sword", 0, 2)
	var archer := _add(battle, "archer", 2, 0)
	var guard := _add(battle, "guard", 2, 1)
	var sword := _add(battle, "sword", 2, 2)
	guard.gifts = {"bones": 2, "reform": 1}
	guard.rare = true
	guard.level = 1
	guard.max_hp += 16
	guard.hp = guard.max_hp
	archer.gifts = {"volley": 1}
	battle.launch()
	_check(solo.hp == 135 and battle._attack_damage(solo) == 48
		and battle._attack_damage(sword) == 42 and battle._attack_damage(archer) == 34,
		"На старте фиксируются бонусы одиночки и трёх классов, кошель ограничен +5.")
	var foe := _add(battle, "elder", 2, -1, 549.0)
	var remote := _add(battle, "knight", 4, -1, 549.0)
	battle._hit(guard, guard.hp)
	_check(guard.hp == 48 and guard in battle.allies and battle.graves.is_empty()
		and foe.hp == 205 and remote.hp == 82 and battle._bell_time == 3.0,
		"Смерть запускает кости и звон перед мгновенной самосборкой.")
	battle._hit(guard, guard.hp)
	_check(guard in battle.graves and foe.hp == 145 and sword.damage_scale == 1.3,
		"Лимит самосборки исчерпан, бонус состава держится после потери бойца.")
	battle._hit(foe, foe.hp)
	battle._hit(remote, remote.hp)
	solo.hp = 1
	solo.stun = 2.0
	battle._fire(archer, 1, 1.0, 0.0)
	battle.tick()
	_check(battle.phase == Battle.Phase.RITUAL and battle.wave == 0 and battle.arrows.is_empty()
		and solo.hp == 90 and solo.stun == 0.0 and sword.damage_scale == 1.0 and battle._bell_time == 0.0,
		"Завершение волны лечит, очищает снаряды и бонусы, оставляет индекс подклассу.")
	_check(guard.hp == 0 and guard.max_hp == 160 and guard.rare and guard.level == 1
		and guard.gifts == {"bones": 2, "reform": 1} and guard.reforms_used == 0,
		"Могила хранит личность, улучшение и дары, очищая счётчики волны.")
	battle.graves.erase(guard)
	battle._ready(guard)
	battle.allies.append(guard)
	battle.phase = Battle.Phase.PLAN
	battle.wave = 1
	battle.launch()
	_check(solo.hp == 135 and solo.max_hp == 135 and guard.hp == 160, "В следующей волне бонус не накапливается.")
	battle._hit(guard, guard.hp)
	_check(guard.hp == 48, "Самосборка снова доступна после воскрешения и перехода.")
	battle.tick()
	_check(battle.phase == Battle.Phase.VICTORY, "Последняя волна заканчивает забег.")
	battle._reset_battle()
	_check(battle.phase == Battle.Phase.PLAN and battle.wave == 0 and battle.allies.size() == 3
		and battle.relics.is_empty() and battle.souls == 0 and battle.graves.is_empty(),
		"Сброс возвращает стартовых бойцов и очищает состояние забега.")

func _tempo() -> void:
	var battle := _battle()
	var sword := _add(battle, "sword", 1, 2)
	sword.gifts = {"rage": 2}
	sword.hp = 44
	sword.cooldown = 1.0
	battle._bell_time = 3.0
	battle._act(sword, null, battle.enemies)
	_check(is_equal_approx(sword.cooldown, 1.0 - Battle.STEP * 2.4),
		"Две копии Ярости и звон ускоряют бойца одновременно.")
	sword.hp = 45
	sword.cooldown = 1.0
	battle._act(sword, null, battle.enemies)
	_check(is_equal_approx(sword.cooldown, 1.0 - Battle.STEP * 1.4), "На половине HP действует только звон.")

func _giant() -> void:
	var battle := _battle([[0.0, 2, "giant"]])
	var defenders: Array[Battle.Fighter] = []
	for lane in Battle.LANES:
		var kind := "archer" if lane == 4 else "guard"
		var defender := _add(battle, kind, lane, lane % Battle.SLOTS)
		defender.gifts = {"thorns": 1, "poison": 1} if kind == "guard" else {"pierce": 2}
		defenders.append(defender)
	var back := _add(battle, "sword", 1, 0)
	battle.launch()
	battle.tick()
	var giant := battle.enemies[0]
	giant.x = Battle.SLOT_X[2] + Battle.CONTACT
	battle.tick()
	_check(battle.enemies.size() == 1 and giant.max_hp == 1850 and battle.boss_lane == 0,
		"Великан имеет общее здоровье и начинает замах по первому занятому ряду.")
	for defender in defenders:
		_check(battle._enemy_for(defender) == giant, "Передний боец любого ряда может атаковать Великана.")
	_check(battle._enemy_for(back) == null, "Боец за союзником в другом слоте не получает бесплатную дальность.")
	_ticks(battle, 60)
	_check(defenders[0].hp == 94 and defenders[1].hp == 144 and giant.poison >= 2,
		"Первый удар бьёт объявленный ряд и принимает его шипы и яд.")
	var first_start := 0
	for tick in 150:
		battle.tick()
		if battle.boss_lane == 1:
			first_start = tick
			break
	_check(first_start > 0, "После первого удара Великан наводится на следующий ряд.")
	_ticks(battle, 50)
	_check(defenders[1].hp == 94 and back.hp == 40, "Удар Великана задевает всех бойцов выбранного ряда.")
	giant.hp = 900
	giant.cooldown = 1.0
	giant.attack_time = 0.0
	battle._act(giant, null, battle.allies)
	_check(giant.cooldown < 1.0 - Battle.STEP, "При HP ниже половины Великан ускоряется.")

func _elder() -> void:
	var battle := _battle([[0.0, 0, "peasant"], [0.5, 3, "hound"], [8.0, 4, "elder"]])
	_add(battle, "sword", 0, 2)
	_add(battle, "archer", 3, 2)
	var defender := _add(battle, "sword", 4, 2)
	defender.gifts = {"poison": 3, "execute": 2, "vamp": 3}
	defender.level = 2
	battle.launch()
	_ticks(battle, 120)
	_check(battle._spawn_index == 2 and battle.elder_lane == 4 and is_equal_approx(battle.elder_eta, 6.0),
		"Староста виден по своему ряду и отсчёту до выхода после подкреплений.")
	_ticks(battle, 360)
	var elder: Battle.Fighter
	for enemy in battle.enemies:
		if enemy.kind == "elder":
			elder = enemy
	_check(elder != null and elder.max_hp == 265 and battle._attack_damage(elder) == 24
		and battle.elder_lane == -1 and battle.elder_eta == 0.0,
		"Староста входит в бой как цель только по истечении отсчёта.")
	_resolve(battle, 900)
	_check(battle.phase == Battle.Phase.VICTORY and battle.health == 85, "Старосту можно победить в бою.")

func _stunned_boss(kind: String) -> void:
	var battle := _battle([[0.0, 2, kind]])
	var sword := _add(battle, "sword", 2, 2)
	sword.gifts = {"execute": 2, "poison": 2}
	battle.launch()
	battle.tick()
	var boss := battle.enemies[0]
	boss.x = sword.x + Battle.CONTACT
	battle.tick()
	var windup := boss.attack
	_check(windup > 0.0, "Босс начал замах перед оглушением.")
	boss.stun = INF
	_ticks(battle, 100)
	_check(boss.attack == windup and sword.hp == sword.max_hp and boss.hp < boss.max_hp,
		"Оглушение замораживает начатый удар и сохраняет уязвимость босса.")
	_resolve(battle, 2400)
	_check(battle.phase == Battle.Phase.VICTORY and boss.hp == 0 and battle.boss_lane == -1,
		"Бессрочный стан не мешает убить босса.")

func _boss_breach(kind: String) -> void:
	var battle := _battle([[0.0, 2, kind]])
	battle.max_health = 150
	battle.health = 150
	battle.launch()
	_resolve(battle, 900)
	_check(battle.phase == Battle.Phase.DEFEAT and battle.health == 0 and battle.boss_lane == -1,
		"Прорыв любого босса смертелен при любом запасе здоровья.")
