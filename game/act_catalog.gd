extends RefCounted

const CLASSES: Array[String] = ["sword", "guard", "archer"]
const GIFTS := {
	"poison": {"name": "Яд", "kind": "", "desc": "Каждое прямое попадание добавляет цели 2 урона в секунду до конца боя за каждую копию дара."},
	"vamp": {"name": "Вампиризм", "kind": "", "desc": "Лечение на 25% нанесённого прямого урона за каждую копию."},
	"rage": {"name": "Ярость", "kind": "", "desc": "+50% к скорости атак за каждую копию, пока у бойца меньше половины здоровья."},
	"execute": {"name": "Палач", "kind": "", "desc": "+100% к прямому урону за каждую копию по цели, у которой меньше 30% здоровья."},
	"bones": {"name": "Гремучие кости", "kind": "", "desc": "Когда боец погибает, все враги на его линии получают по 30 урона за каждую копию."},
	"reform": {"name": "Самосборка", "kind": "", "desc": "После гибели боец мгновенно встаёт с 30% здоровья. Каждая копия срабатывает один раз за волну."},
	"volley": {"name": "Доп. стрела", "kind": "archer", "desc": "Каждая копия даёт ещё одну стрелу с 72% урона. Стрелы выходят с интервалом 0,115 с."},
	"pierce": {"name": "Пробивание", "kind": "archer", "desc": "За каждую копию стрела пробивает ещё одну цель на траектории, нанося 60% урона дополнительным целям."},
	"cleave": {"name": "Рассечение", "kind": "sword", "desc": "Мечник задевает всех врагов в радиусе удара. Каждая копия после первой добавляет 50% урона вторичным целям."},
	"reach": {"name": "Длинная рука", "kind": "sword", "desc": "+1 клетка дальности удара за каждую копию. Можно бить через союзника."},
	"thorns": {"name": "Шипы", "kind": "guard", "desc": "Получив удар, щитоносец наносит нападающему 8 урона за каждую копию."},
	"stun": {"name": "Оглушающий удар", "kind": "guard", "desc": "Каждый третий полученный удар оглушает врагов в контакте на 0,8 с за каждую копию."},
}
const RELICS := {
	"rat": {"name": "Чумная крыса", "desc": "Когда отравленный враг погибает, его яд переходит к ближайшему врагу на той же линии."},
	"bell": {"name": "Погребальный звон", "desc": "Гибель союзника ускоряет атаки армии на 40% на 3 с. Следующая гибель обновляет время действия."},
	"trio": {"name": "Братская могила", "desc": "Если на старте волны на линии стоят три разных класса, каждый из них наносит на 30% больше урона до конца боя."},
	"solo": {"name": "Последний герой", "desc": "Боец, который стоит один на линии на старте волны, получает +50% здоровья и урона до конца боя."},
	"purse": {"name": "Проклятый кошель", "desc": "На старте волны каждые две накопленные души дают каждому бойцу +1 к урону до конца боя, максимум +5."},
	"tooth": {"name": "Зуб мудрости", "desc": "В лагере теперь четыре дара на выбор. Если бесплатный дар ещё доступен, новая возможность появляется сразу."},
}

static func offers(rng: RandomNumberGenerator, owned_relics: Array[String]) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var gifts := GIFTS.keys()
	for i in 2:
		var gift: String = _draw(gifts, rng)
		result.append(_offer("gift", gift, "", rng.randi_range(3, 5)))

	var classes := CLASSES.duplicate()
	for i in 2:
		var kind: String = _draw(classes, rng)
		var innate: Array[String] = []
		for gift: String in GIFTS:
			if GIFTS[gift]["kind"] == kind:
				innate.append(gift)
		result.append(_offer("rare", kind, _draw(innate, rng), rng.randi_range(6, 8)))

	var relics := RELICS.keys()
	for relic in owned_relics:
		relics.erase(relic)
	var sold_out := relics.is_empty()
	var relic: String = owned_relics[0] if sold_out else _draw(relics, rng)
	result.append(_offer("relic", relic, "", rng.randi_range(7, 10), sold_out))
	return result

static func _draw(pool: Array, rng: RandomNumberGenerator) -> Variant:
	return pool.pop_at(rng.randi_range(0, pool.size() - 1))

static func _offer(type: String, key: String, gift: String, price: int, sold: bool = false) -> Dictionary:
	return {"type": type, "key": key, "gift": gift, "price": price, "sold": sold}
