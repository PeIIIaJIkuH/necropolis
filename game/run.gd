extends RefCounted

signal battle_event(event: Dictionary)

enum Phase { PLAN, BATTLE, RITUAL, VICTORY, DEFEAT }

const STEP: float = 1.0 / 60.0
const ENTRY_X: float = 1190.0
const BREACH_X: float = 157.0
const CONTACT: float = 37.0
const RELEASE: float = 0.55
const ARROW_SPEED: float = 650.0
const ARROW_SPAWN_OFFSET: float = 18.0
const LANES: int = 5
const SLOTS: int = 3
const SLOT_X: Array[float] = [240.0, 376.0, 512.0]
const STATS: Dictionary = {
	"sword": [90, 27, 0.78, 0.40],
	"guard": [144, 15, 1.02, 0.48],
	"archer": [64, 21, 0.98, 0.48],
	"hound": [34, 13, 0.78, 0.36, 187.0, 13],
	"knight": [82, 20, 1.13, 0.54, 114.0, 23],
}
const NAMES: Dictionary = {
	"sword": "Мечник", "guard": "Щитоносец", "archer": "Лучник",
	"hound": "Гончая", "knight": "Рыцарь",
}
# Each entry is [spawn in seconds, lane, kind].
const WAVES: Array = [
	[[0.0, 1, "hound"], [0.0, 2, "hound"], [0.62, 2, "hound"], [1.24, 2, "hound"]],
	[[0.0, 0, "hound"], [0.22, 2, "knight"], [0.45, 4, "hound"],
	 [0.64, 0, "hound"], [1.15, 4, "hound"]],
	[[0.0, 1, "hound"], [0.0, 3, "knight"], [0.36, 3, "hound"],
	 [0.53, 1, "hound"], [0.9, 2, "knight"], [1.35, 3, "hound"], [1.8, 1, "hound"]],
	[[0.0, 0, "knight"], [0.0, 2, "hound"], [0.0, 4, "knight"],
	 [0.42, 2, "hound"], [0.75, 4, "hound"], [1.05, 0, "hound"],
	 [1.35, 2, "knight"], [1.75, 4, "hound"], [2.1, 2, "hound"]],
]
const WAVE_NAMES: Array[String] = ["Голодные следы", "Расколотый строй", "Ночной натиск", "Последний дозор"]

class Fighter:
	var id: int
	var kind: String
	var lane: int
	var slot: int
	var x: float
	var moving: bool = false
	var contact_id: int = 0
	var hp: int
	var max_hp: int
	var level: int = 0
	var cooldown: float = 0.0
	var attack_time: float = 0.0
	var attack: float = 0.0
	var hurt: float = 0.0
	var target_id: int = 0

class Arrow:
	var x: float
	var shooter_x: float
	var lane: int
	var offset: float
	var damage: int
	var delay: float
	var actor_id: int
	var upgraded_volley_start: bool

var phase: Phase = Phase.PLAN
var wave: int = 0
var max_health: int = 85
var health: int = 85
var archer_interval: float = 0.98
var enemy_speed_scale: float = 1.0
var allies: Array[Fighter] = []
var enemies: Array[Fighter] = []
var graves: Array[Fighter] = []
var arrows: Array[Arrow] = []
var elapsed: float = 0.0
var _next_id: int = 1
var _spawn_index: int = 0

func reset() -> void:
	phase = Phase.PLAN
	wave = 0
	health = max_health
	_next_id = 1
	_spawn_index = 0
	elapsed = 0.0
	allies.clear()
	enemies.clear()
	graves.clear()
	arrows.clear()
	allies.append(_fighter("sword", 1, 2))
	allies.append(_fighter("guard", 2, 2))
	allies.append(_fighter("archer", 2, 1))

func _fighter(kind: String, lane: int, slot: int) -> Fighter:
	var unit := Fighter.new()
	unit.id = _next_id
	_next_id += 1
	unit.kind = kind
	unit.lane = lane
	unit.slot = slot
	unit.x = SLOT_X[slot] if slot >= 0 else ENTRY_X
	unit.max_hp = int(STATS[kind][0])
	unit.hp = unit.max_hp
	return unit

func at(lane: int, slot: int) -> Fighter:
	for unit in allies:
		if unit.lane == lane and unit.slot == slot:
			return unit
	return null

func find_fighter(roster: Array[Fighter], id: int) -> Fighter:
	for unit in roster:
		if unit.id == id:
			return unit
	return null

func move(id: int, lane: int, slot: int) -> bool:
	if phase != Phase.PLAN or lane < 0 or lane >= LANES or slot < 0 or slot >= SLOTS:
		return false
	var unit := find_fighter(allies, id)
	if unit == null:
		return false
	var other := at(lane, slot)
	if other != null:
		_place(other, unit.lane, unit.slot)
	_place(unit, lane, slot)
	return true

func _place(unit: Fighter, lane: int, slot: int) -> void:
	unit.lane = lane
	unit.slot = slot
	unit.x = SLOT_X[slot]

func launch() -> bool:
	if phase != Phase.PLAN:
		return false
	elapsed = 0.0
	_spawn_index = 0
	phase = Phase.BATTLE
	return true

func ritual_slot() -> Vector2i:
	# Fill the front first, starting with the central lanes.
	for slot in range(SLOTS - 1, -1, -1):
		for lane in [2, 1, 3, 0, 4]:
			if at(lane, slot) == null:
				return Vector2i(lane, slot)
	return Vector2i(-1, -1)

func perform_ritual(action: String, target_id: int = 0, kind: String = "") -> bool:
	if phase != Phase.RITUAL:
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
			if kind not in ["sword", "guard", "archer"] or position.x < 0:
				return false
			allies.append(_fighter(kind, position.x, position.y))
		"upgrade":
			var unit := find_fighter(allies, target_id)
			if unit == null:
				return false
			unit.level += 1
			unit.max_hp += 16
			unit.hp = unit.max_hp
		_:
			return false
	wave += 1
	phase = Phase.PLAN
	return true

func _ready(unit: Fighter) -> void:
	unit.hp = unit.max_hp
	unit.cooldown = 0.0
	unit.attack_time = 0.0
	unit.attack = 0.0
	unit.hurt = 0.0
	unit.target_id = 0

func tick() -> void:
	if phase != Phase.BATTLE:
		return
	elapsed += STEP
	var schedule: Array = WAVES[wave]
	while _spawn_index < schedule.size() and elapsed >= float(schedule[_spawn_index][0]):
		var entry: Array = schedule[_spawn_index]
		enemies.append(_fighter(String(entry[2]), int(entry[1]), -1))
		_spawn_index += 1
	for enemy: Fighter in enemies.duplicate():
		if enemy.hp <= 0:
			continue
		var blocker := _front_ally(enemy.lane)
		var stop_x := blocker.x + CONTACT if blocker != null else BREACH_X
		var previous_x := enemy.x
		enemy.x = move_toward(enemy.x, stop_x, float(STATS[enemy.kind][4]) * enemy_speed_scale * STEP)
		var reached_stop := enemy.x <= stop_x + 0.01
		enemy.moving = enemy.x != previous_x and not reached_stop
		enemy.contact_id = blocker.id if reached_stop and blocker != null else 0
		if blocker == null and enemy.x <= BREACH_X:
			health = maxi(0, health - int(STATS[enemy.kind][5]))
			enemies.erase(enemy)
			battle_event.emit({"kind": "breach", "x": 93.0, "lane": enemy.lane})
			if health == 0:
				phase = Phase.DEFEAT
				arrows.clear()
				return
		else:
			_act(enemy, blocker if reached_stop else null, allies)
	for ally: Fighter in allies.duplicate():
		if ally.hp > 0:
			_act(ally, _enemy_for(ally), enemies)
	_tick_arrows()
	if _spawn_index == schedule.size() and enemies.is_empty():
		arrows.clear()
		for ally in allies:
			_ready(ally)
		phase = Phase.VICTORY if wave == WAVES.size() - 1 else Phase.RITUAL

func _front_ally(lane: int) -> Fighter:
	for slot in range(SLOTS - 1, -1, -1):
		var unit := at(lane, slot)
		if unit != null and unit.hp > 0:
			return unit
	return null

func _enemy_for(unit: Fighter) -> Fighter:
	var closest: Fighter
	for enemy in enemies:
		if enemy.lane != unit.lane or enemy.x < unit.x:
			continue
		var reach := 850.0 if unit.kind == "archer" else CONTACT + 0.01
		if enemy.x - unit.x <= reach and (closest == null or enemy.x < closest.x):
			closest = enemy
	return closest

func _act(unit: Fighter, target: Fighter, opponents: Array[Fighter]) -> void:
	unit.hurt = maxf(0.0, unit.hurt - STEP * 4.0)
	unit.cooldown = maxf(0.0, unit.cooldown - STEP)
	var stats: Array = STATS[unit.kind]
	if unit.attack_time > 0.0:
		var previous := unit.attack
		unit.attack_time += STEP
		unit.attack = minf(1.0, unit.attack_time / float(stats[3]))
		if previous < RELEASE and unit.attack >= RELEASE:
			unit.attack = RELEASE
			var locked_target := find_fighter(opponents, unit.target_id)
			if locked_target == null and unit.kind == "archer":
				locked_target = target
			_release(unit, locked_target)
		if unit.attack_time >= float(stats[3]):
			unit.attack_time = 0.0
			unit.attack = 0.0
		return
	if target != null and unit.cooldown <= 0.0:
		unit.target_id = target.id
		unit.attack_time = STEP
		unit.attack = STEP / float(stats[3])
		unit.cooldown = archer_interval if unit.kind == "archer" else float(stats[2])

func _release(unit: Fighter, target: Fighter) -> void:
	if target == null:
		return
	var damage := int(STATS[unit.kind][1]) + unit.level * 5
	if unit.kind == "archer":
		_fire(unit, damage, 0.0, -9.0 if unit.level > 0 else 0.0)
		if unit.level > 0:
			_fire(unit, int(round(damage * 0.72)), 0.115, 9.0)
	elif absf(unit.x - target.x) <= CONTACT + 0.01:
		_hit(target, damage)

func _fire(unit: Fighter, damage: int, delay: float, offset: float) -> void:
	var arrow := Arrow.new()
	arrow.x = unit.x + ARROW_SPAWN_OFFSET
	arrow.shooter_x = unit.x
	arrow.lane = unit.lane
	arrow.offset = offset
	arrow.damage = damage
	arrow.delay = delay
	arrow.actor_id = unit.id
	arrow.upgraded_volley_start = unit.level > 0 and delay == 0.0
	arrows.append(arrow)

func _tick_arrows() -> void:
	for arrow: Arrow in arrows.duplicate():
		if arrow.delay >= 0.0:
			arrow.delay -= STEP
			if arrow.delay >= 0.0:
				continue
			battle_event.emit({"kind": "shot", "x": arrow.x, "lane": arrow.lane, "offset": arrow.offset,
				"actor_id": arrow.actor_id, "upgraded_volley_start": arrow.upgraded_volley_start})
		var next_x := arrow.x + ARROW_SPEED * STEP
		var target: Fighter
		for enemy in enemies:
			if enemy.lane == arrow.lane and enemy.x >= arrow.x - 12.0 and enemy.x <= next_x + 12.0:
				if target == null or enemy.x < target.x:
					target = enemy
		if target != null:
			_hit(target, arrow.damage)
			arrows.erase(arrow)
		elif next_x > ENTRY_X + 40.0:
			arrows.erase(arrow)
		else:
			arrow.x = next_x

func _hit(unit: Fighter, damage: int) -> void:
	unit.hp = maxi(0, unit.hp - damage)
	unit.hurt = 1.0
	battle_event.emit({"kind": "hit", "x": unit.x, "lane": unit.lane,
		"damage": damage, "fatal": unit.hp == 0, "enemy": unit.slot < 0,
		"target_kind": unit.kind, "target_id": unit.id})
	if unit.hp == 0:
		if unit.slot < 0:
			enemies.erase(unit)
		else:
			allies.erase(unit)
			graves.append(unit)
