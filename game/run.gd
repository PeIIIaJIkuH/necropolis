extends "res://game/battle.gd"

const Catalog = preload("res://game/act_catalog.gd")
const ActWaves = preload("res://game/act_waves.gd")

const WAVE_NAMES: Array[String] = [
	"Голодные следы", "Соседи у ворот", "Лесная засада", "Вилы и факелы",
	"Недовольные соседи", "Созыв ополчения", "У открытых ворот", "Последний дозор",
]
const GIFTS := Catalog.GIFTS
const RELICS := Catalog.RELICS
const COSTS := {"recruit": 3, "raise": 2, "upgrade": 2}
const SHOP_AFTER := [2, 5, 7]

var seed_value: int
var gifts_offered: Array[String] = []
var shop: Array[Dictionary] = []
var reroll_cost: int = 1
var _gift_taken: bool = false
var _gift_rng := RandomNumberGenerator.new()
var _shop_rng := RandomNumberGenerator.new()

func reset(run_seed: int = -1) -> void:
	_reset_battle()
	seed_value = run_seed
	if run_seed == -1:
		var rng := RandomNumberGenerator.new()
		rng.randomize()
		seed_value = rng.randi()
	var act := ActWaves.generate(seed_value, LANES)
	waves = act["waves"]
	boss_kind = act["boss"]
	souls = 0
	relics.clear()
	gifts_offered.clear()
	shop.clear()
	reroll_cost = 1
	_gift_taken = false

func _wave_cleared() -> void:
	souls += 5
	wave += 1
	phase = Phase.RITUAL
	_gift_taken = false
	gifts_offered.clear()
	_gift_rng.seed = seed_value ^ (wave * 0x9e3779b1)
	_fill_gifts()
	shop.clear()
	reroll_cost = 1
	if wave in SHOP_AFTER:
		_shop_rng.seed = seed_value ^ (wave * 0x85ebca77)
		shop = Catalog.offers(_shop_rng, relics)

func finish_ritual() -> bool:
	if phase != Phase.RITUAL or not _gift_taken:
		return false
	phase = Phase.PLAN
	return true

func open_camp() -> bool:
	if phase != Phase.PLAN or wave == 0:
		return false
	phase = Phase.RITUAL
	return true

func launch() -> bool:
	if not super.launch():
		return false
	shop.clear()
	return true

func ritual_slot() -> Vector2i:
	for slot in range(SLOTS - 1, -1, -1):
		for lane in [2, 1, 3, 0, 4]:
			if at(lane, slot) == null:
				return Vector2i(lane, slot)
	return Vector2i(-1, -1)

func perform_ritual(action: String, target_id: int = 0, kind: String = "") -> bool:
	if phase != Phase.RITUAL or not COSTS.has(action) or souls < COSTS[action]:
		return false
	var position := ritual_slot()
	match action:
		"raise":
			var unit := find_fighter(graves, target_id)
			if unit == null or position.x < 0:
				return false
			graves.erase(unit)
			_place(unit, position.x, position.y)
			_ready(unit)
			allies.append(unit)
		"recruit":
			if kind not in Catalog.CLASSES or position.x < 0:
				return false
			allies.append(_fighter(kind, position.x, position.y))
		"upgrade":
			var unit := find_fighter(allies, target_id)
			if unit == null or unit.hp <= 0:
				return false
			unit.level += 1
			unit.max_hp += 16
			unit.hp = unit.max_hp
	souls -= COSTS[action]
	if gifts_offered.is_empty():
		_fill_gifts()
	return true

func can_give(gift: String, target_id: int) -> bool:
	return phase == Phase.RITUAL and gift in gifts_offered and _can_receive(gift, target_id)

func take_gift(gift: String, target_id: int) -> bool:
	if not can_give(gift, target_id):
		return false
	_grant(find_fighter(allies, target_id), gift)
	_gift_taken = true
	gifts_offered.clear()
	return true

func can_buy(index: int, target_id: int = 0) -> bool:
	if phase != Phase.RITUAL or index < 0 or index >= shop.size():
		return false
	var offer := shop[index]
	if offer["sold"] or souls < offer["price"]:
		return false
	match offer["type"]:
		"gift":
			return _can_receive(offer["key"], target_id)
		"rare":
			return ritual_slot().x >= 0
		"relic":
			return offer["key"] not in relics and _can_spare(offer["price"])
	return false

func buy(index: int, target_id: int = 0) -> bool:
	if not can_buy(index, target_id):
		return false
	var offer := shop[index]
	var key: String = offer["key"]
	match offer["type"]:
		"gift":
			_grant(find_fighter(allies, target_id), key)
		"rare":
			var position := ritual_slot()
			var unit := _fighter(key, position.x, position.y)
			unit.rare = true
			_grant(unit, offer["gift"])
			allies.append(unit)
			if gifts_offered.is_empty():
				_fill_gifts()
		"relic":
			relics.append(key)
			if key == "tooth":
				_fill_gifts()
	souls -= offer["price"]
	offer["sold"] = true
	return true

func can_reroll() -> bool:
	return phase == Phase.RITUAL and not shop.is_empty() and _can_spare(reroll_cost)

func reroll() -> bool:
	if not can_reroll():
		return false
	souls -= reroll_cost
	reroll_cost *= 2
	shop = Catalog.offers(_shop_rng, relics)
	return true

func _fill_gifts() -> void:
	if _gift_taken:
		return
	var kinds: Array[String] = []
	for unit in allies:
		if unit.hp > 0:
			kinds.append(unit.kind)
	if kinds.is_empty():
		return
	var pool: Array[String] = []
	for gift: String in GIFTS:
		var kind: String = GIFTS[gift]["kind"]
		if (kind.is_empty() or kind in kinds) and gift not in gifts_offered:
			pool.append(gift)
	var count := 4 if "tooth" in relics else 3
	while gifts_offered.size() < count:
		gifts_offered.append(pool.pop_at(_gift_rng.randi_range(0, pool.size() - 1)))

func _can_receive(gift: String, target_id: int) -> bool:
	var unit := find_fighter(allies, target_id)
	if unit == null or unit.hp <= 0:
		return false
	var kind: String = GIFTS[gift]["kind"]
	return kind.is_empty() or unit.kind == kind

func _grant(unit: Fighter, gift: String) -> void:
	unit.gifts[gift] = unit.gifts.get(gift, 0) + 1

func _can_spare(price: int) -> bool:
	var living := allies.any(func(unit: Fighter) -> bool: return unit.hp > 0)
	var reserve := 0
	if not living:
		reserve = COSTS["recruit"] if graves.is_empty() else COSTS["raise"]
	return souls - price >= reserve
