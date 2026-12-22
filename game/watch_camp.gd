extends RefCounted

const Run = preload("res://game/run.gd")
const HUD = preload("res://game/watch_hud.gd")
const Tooltip = preload("res://game/watch_tooltip.gd")
const PANEL := Rect2(839, 89, 416, 507)
const ACTIONS := ["raise", "recruit", "upgrade"]
const CLASSES := ["sword", "guard", "archer"]
const ROWS := 5
const DETAIL := Rect2(862, 429, 369, 77)
const PAGED_DETAIL := Rect2(862, 462, 369, 44)
const STATUS := Rect2(862, 507, 369, 37)

enum Page { GIFTS, RITES, SHOP }

var page := Page.GIFTS
var rite := 1
var choice := -1
var target := 0
var grave_page := 0
var tabs: Array[Button] = []
var rites: Array[Button] = []
var cards: Array[Button] = []
var previous: Button
var next: Button
var apply: Button
var reroll: Button

func setup(view) -> void:
	var pages := ["Дар", "Обряды", "Торговец"]
	var names := ["Воскресить", "Призвать", "Усилить"]
	for i in pages.size():
		tabs.append(view._button(pages[i], Rect2(855 + i * 129, 135, 126, 39),
			_set_page.bind(view, i)))
		rites.append(view._button("%s · %d" % [names[i], Run.COSTS[ACTIONS[i]]],
			Rect2(855 + i * 129, 182, 126, 35), _set_rite.bind(view, i)))
	for i in ROWS:
		cards.append(view._button("", Rect2(855, 224 + i * 41, 384, 37),
			_pick.bind(view, i)))
	previous = view._button("‹", Rect2(1139, 430, 46, 30), _turn.bind(view, -1))
	next = view._button("›", Rect2(1193, 430, 46, 30), _turn.bind(view, 1))
	apply = view._button("", Rect2(855, 544, 384, 39), _apply.bind(view))
	reroll = view._button("", Rect2(855, 180, 384, 36), _reroll.bind(view))

func open(run: Run) -> void:
	page = Page.RITES if run.gifts_offered.is_empty() or run.allies.is_empty() else Page.GIFTS
	rite = 0 if run.allies.is_empty() and not run.graves.is_empty() else 1
	_clear_choice()

func _clear_choice() -> void:
	choice = -1
	target = 0
	grave_page = 0

func _set_page(view, index: int) -> void:
	page = index
	_clear_choice()
	view.sound.play("move")
	view._sync()

func _set_rite(view, index: int) -> void:
	rite = index
	_clear_choice()
	view.sound.play("move")
	view._sync()

func _turn(view, change: int) -> void:
	grave_page += change
	choice = -1
	view._sync()

func _pick(view, index: int) -> void:
	choice = index
	if wants_target(view.run) and not accepts(view.run, target):
		target = 0
	view.sound.play("move")
	view._sync()

func select_target(view, id: int) -> void:
	if wants_target(view.run):
		target = id
		view.sound.play("move")
		view._sync()

func wants_target(run: Run) -> bool:
	if page == Page.RITES:
		return rite == 2
	if page == Page.GIFTS:
		return choice >= 0 and choice < run.gifts_offered.size()
	return choice >= 0 and choice < run.shop.size() and run.shop[choice]["type"] == "gift"

func accepts(run: Run, id: int) -> bool:
	var unit := run.find_fighter(run.allies, id)
	if unit == null or unit.hp <= 0:
		return false
	if page == Page.RITES:
		return rite == 2
	var key: String = run.gifts_offered[choice] if page == Page.GIFTS else run.shop[choice]["key"]
	var kind: String = Run.GIFTS[key]["kind"]
	return kind.is_empty() or unit.kind == kind

func required(run: Run) -> bool:
	return not run.gifts_offered.is_empty() or run.allies.is_empty()

func leave_hint(run: Run) -> String:
	if run.allies.is_empty():
		return "Верни бойца из могилы или призови нового, чтобы продолжить."
	if not run.gifts_offered.is_empty():
		return "Выбери бесплатный дар и назначь его бойцу."
	return "Расставь бойцов. В лагерь можно вернуться до начала боя."

func _apply(view) -> void:
	var run: Run = view.run
	if run.phase != Run.Phase.RITUAL or apply.disabled:
		return
	var success := false
	match page:
		Page.GIFTS:
			success = run.take_gift(run.gifts_offered[choice], target)
		Page.SHOP:
			success = run.buy(choice, target if wants_target(run) else 0)
		Page.RITES:
			var id := target
			if rite == 0:
				id = run.graves[grave_page * ROWS + choice].id
			success = run.perform_ritual(ACTIONS[rite], id, CLASSES[choice] if rite == 1 else "")
	if success:
		view.rite_time = view.time
		view.sound.play("rite")
		if page == Page.GIFTS or (page == Page.RITES and rite == 0):
			choice = -1
			grave_page = mini(grave_page, maxi(0, run.graves.size() - 1) / ROWS)
	view._sync()

func _reroll(view) -> void:
	if view.run.reroll():
		_clear_choice()
		view.sound.play("rite")
	view._sync()

func _count(run: Run) -> int:
	match page:
		Page.GIFTS: return run.gifts_offered.size()
		Page.SHOP: return run.shop.size()
	if rite == 0:
		return clampi(run.graves.size() - grave_page * ROWS, 0, ROWS)
	return CLASSES.size() if rite == 1 else 0

func _gift_desc(key: String) -> String:
	var gift: Dictionary = Run.GIFTS[key]
	var kind: String = gift["kind"]
	return "%s. %s" % [Run.NAMES.get(kind, "Любой боец"), gift["desc"]]

func _item(run: Run, index: int) -> Dictionary:
	if page == Page.GIFTS:
		var key := run.gifts_offered[index]
		var gift: Dictionary = Run.GIFTS[key]
		return {"title": gift["name"], "detail": gift["desc"],
			"tag": Run.NAMES.get(gift["kind"], "Любой"), "icon": "flame", "sold": false}
	if page == Page.RITES:
		var unit := run.graves[grave_page * ROWS + index] if rite == 0 else null
		var kind: String = unit.kind if unit != null else CLASSES[index]
		var title: String = Run.NAMES[kind]
		var detail := "Здоровье %d · урон %d" % [Run.STATS[kind][0], Run.STATS[kind][1]]
		var tag := HUD.souls(Run.COSTS[ACTIONS[rite]])
		var gifts: Array[String] = []
		if unit != null:
			title += " №%d%s" % [unit.id, " · редкий" if unit.rare else ""]
			detail = "Вернётся с %d здоровья, дарами и усилениями." % unit.max_hp
			var count := 0
			for key in unit.gifts:
				count += int(unit.gifts[key])
				gifts.append("%s ×%d" % [Run.GIFTS[key]["name"], unit.gifts[key]])
			if count > 0:
				tag = "Даров %d · %s" % [count, tag]
		return {"title": title, "detail": detail, "tag": tag, "icon": kind, "sold": false,
			"gifts": "\n".join(gifts)}
	var offer := run.shop[index]
	var key: String = offer["key"]
	var title: String
	var detail: String
	var icon: String
	match offer["type"]:
		"gift":
			title = Run.GIFTS[key]["name"]
			detail = _gift_desc(key)
			icon = "flame"
		"rare":
			title = "Редкий · %s" % Run.NAMES[key]
			var gift: Dictionary = Run.GIFTS[offer["gift"]]
			detail = "Врождённый дар «%s». %s" % [gift["name"], gift["desc"]]
			icon = key
		_:
			title = Run.RELICS[key]["name"]
			detail = "Реликвия на весь забег. %s" % Run.RELICS[key]["desc"]
			icon = "relic"
	return {"title": title, "detail": detail, "tag": "Продано" if offer["sold"] else HUD.souls(offer["price"]),
		"icon": icon, "sold": offer["sold"]}

func _target_hint(run: Run) -> String:
	if not wants_target(run):
		return ""
	var unit := run.find_fighter(run.allies, target)
	if unit == null:
		return "Выбери бойца на поле."
	if not accepts(run, target):
		return "%s №%d не может принять этот дар." % [Run.NAMES[unit.kind], unit.id]
	return "Цель · %s №%d" % [Run.NAMES[unit.kind], unit.id]

func _blocked(run: Run) -> String:
	if page == Page.GIFTS:
		if run.allies.is_empty():
			return "Сначала верни в строй хотя бы одного бойца."
		if run.gifts_offered.is_empty():
			return "Дар этой волны уже получен."
		if choice < 0:
			return "Выбери один из предложенных даров."
		if not run.can_give(run.gifts_offered[choice], target):
			return _target_hint(run) if not accepts(run, target) else "Этот дар сейчас недоступен."
	elif page == Page.SHOP:
		if choice < 0:
			return "Выбери товар, чтобы увидеть его эффект."
		var offer := run.shop[choice]
		if offer["sold"]:
			return "Этот товар уже продан."
		if run.souls < int(offer["price"]):
			return "Не хватает душ."
		if wants_target(run) and not accepts(run, target):
			return _target_hint(run)
		if offer["type"] == "rare" and run.ritual_slot().x < 0:
			return "В строю нет свободной клетки."
		if not run.can_buy(choice, target if wants_target(run) else 0):
			return "Оставь души на восстановление строя."
	else:
		if rite == 0 and run.graves.is_empty():
			return "На кладбище пока никого нет."
		if rite != 2 and run.ritual_slot().x < 0:
			return "В строю нет свободной клетки."
		if run.souls < int(Run.COSTS[ACTIONS[rite]]):
			return "Не хватает душ."
		if rite == 2 and not accepts(run, target):
			return "Выбери бойца на поле." if not run.allies.is_empty() else "Сначала восстанови строй."
		if rite != 2 and choice < 0:
			return "Выбери, кого вернуть." if rite == 0 else "Выбери, кого призвать."
	return ""

func sync(run: Run) -> void:
	var active := run.phase == Run.Phase.RITUAL
	var hints := ["Назначь бойцу дар за прошедшую волну.", "Воскреси, призови или усиль бойца.",
		"Купи дар, редкого бойца или реликвию."]
	for i in tabs.size():
		tabs[i].visible = active
		tabs[i].disabled = i == Page.SHOP and run.shop.is_empty()
		tabs[i].tooltip_text = "Приходит после волн 2, 5 и 7." if tabs[i].disabled else hints[i]
		rites[i].visible = active and page == Page.RITES
		rites[i].tooltip_text = ["Верни бойца вместе с его дарами.", "Добавь нового бойца.",
			"+16 к здоровью и +5 к урону."][i]
	for i in cards.size():
		var card := cards[i]
		card.visible = active and i < _count(run)
		if card.visible:
			var item := _item(run, i)
			card.accessibility_name = "%s · %s" % [item["title"], item["tag"]]
			Tooltip.title(card, card.accessibility_name)
			card.tooltip_text = item["detail"]
			var gifts: String = item.get("gifts", "")
			if not gifts.is_empty():
				card.tooltip_text += "\n\n" + gifts
	previous.visible = active and page == Page.RITES and rite == 0 and run.graves.size() > ROWS
	next.visible = previous.visible
	previous.disabled = grave_page == 0
	previous.tooltip_text = "Предыдущая страница кладбища."
	next.disabled = (grave_page + 1) * ROWS >= run.graves.size()
	next.tooltip_text = "Следующая страница кладбища."
	reroll.visible = active and page == Page.SHOP
	reroll.text = "А под прилавком? · %s" % HUD.souls(run.reroll_cost)
	reroll.disabled = not active or not run.can_reroll()
	reroll.tooltip_text = "Обнови всю витрину. Следующее обновление стоит вдвое дороже."
	if reroll.disabled:
		reroll.tooltip_text = "Не хватает душ." if run.souls < run.reroll_cost else "Оставь души на восстановление строя."
	apply.visible = active
	if not active:
		return
	var why := _blocked(run)
	apply.disabled = not why.is_empty()
	apply.tooltip_text = _status(run)
	match page:
		Page.GIFTS: apply.text = "Дар уже получен" if run.gifts_offered.is_empty() and not run.allies.is_empty() else "Назначить дар"
		Page.SHOP: apply.text = "Купить"
		_: apply.text = ["Воскресить", "Призвать", "Усилить"][rite]

func draw(view) -> void:
	var run: Run = view.run
	var hud: HUD = view.hud
	hud.plate(view, PANEL, Color("#29212e"), HUD.BRASS, 16, 0.86)
	view._label("Лагерь" if page != Page.SHOP else "Торговец костями", 858, 122, 28, HUD.BONE, true)
	view._label("Души · %d" % run.souls, 1135, 119, 17, HUD.TEAL)
	for i in tabs.size():
		hud.control(view, tabs[i], "", view.time, false, page == i)
		hud.control(view, rites[i], "", view.time, false, rite == i)
	hud.control(view, reroll, "", view.time)
	if page == Page.GIFTS and choice < 0 and not run.gifts_offered.is_empty():
		view._label("Один бесплатный дар по итогам боя", 862, 209, 14, HUD.ASH)
	for i in _count(run):
		var card := cards[i]
		var item := _item(run, i)
		hud.control(view, card, "", view.time, false, choice == i)
		var hue := HUD.ASH if item["sold"] else HUD.BONE
		var y := card.position.y + 20
		hud.icon(view, item["icon"], Vector2(874, y - 3), HUD.ASH if item["sold"] else HUD.GOLD)
		view._label(item["title"], 893, y + 2, 16, hue)
		var tag: String = item["tag"]
		var tag_width := hud.sans.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		view._label(tag, 1224 - tag_width, y + 2, 14, HUD.ASH if item["sold"] else HUD.GOLD)
	hud.control(view, previous, "", view.time)
	hud.control(view, next, "", view.time)
	var detail_area := PAGED_DETAIL if previous.visible else DETAIL
	var detail := _detail(run)
	var status := _status(run)
	hud.paragraph(view, detail, detail_area, 14, HUD.BONE, 13)
	hud.paragraph(view, status, STATUS, 13, HUD.GOLD, 12)
	hud.control(view, apply, "", view.time, false, not apply.disabled)

func _status(run: Run) -> String:
	var blocked := _blocked(run)
	if not blocked.is_empty():
		return blocked
	if wants_target(run):
		return _target_hint(run)
	if page == Page.SHOP and run.shop[choice]["type"] == "relic":
		return "Эффект на весь забег."
	return "Свободная клетка на линии %d." % (run.ritual_slot().x + 1)

func _detail(run: Run) -> String:
	if page == Page.RITES and rite == 2:
		return "Каждое усиление даёт +16 к здоровью и +5 к урону."
	if choice >= 0 and choice < _count(run):
		return _item(run, choice)["detail"]
	if page == Page.GIFTS and run.allies.is_empty():
		return "Выбор даров появится, когда в строю снова будет боец."
	return ""
