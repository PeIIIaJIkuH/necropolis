extends RefCounted

signal battle_event(event: Dictionary)

enum Phase { PLAN, BATTLE, RITUAL, VICTORY, DEFEAT }

const TICKS_PER_SECOND: int = 60
const STEP: float = 1.0 / TICKS_PER_SECOND
const ENTRY_X: float = 1190.0
const BREACH_X: float = 157.0
const CONTACT: float = 37.0
const HUNTER_RANGE: float = 135.0
const RELEASE: float = 0.55
const ARROW_SPEED: float = 650.0
const ARROW_SPAWN_OFFSET: float = 18.0
const LANES: int = 5
const SLOTS: int = 3
const SLOT_X: Array[float] = [240.0, 376.0, 512.0]
const ARMORED := ["militia", "giant", "elder"]
const STATS: Dictionary = {
	"sword": [90, 27, 0.78, 0.40],
	"guard": [144, 15, 1.02, 0.48],
	"archer": [48, 21, 0.98, 0.48],
	"hound": [34, 13, 0.78, 0.36, 187.0, 13],
	"knight": [82, 20, 1.13, 0.54, 114.0, 23],
	"militia": [75, 20, 1.13, 0.54, 114.0, 21],
	"peasant": [27, 9, 1.08, 0.48, 132.0, 8],
	"hunter": [44, 14, 0.84, 0.38, 154.0, 15],
	"giant": [1850, 50, 1.96, 1.40, 112.0, 85],
	"elder": [265, 24, 1.05, 0.58, 128.0, 85],
}
const NAMES: Dictionary = {
	"sword": "Мечник", "guard": "Щитоносец", "archer": "Лучник",
	"hound": "Гончая", "knight": "Рыцарь", "militia": "Ополченец",
	"peasant": "Крестьянин", "hunter": "Охотник", "giant": "Великан", "elder": "Староста",
}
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
	var gifts: Dictionary = {}
	var rare: bool = false
	var poison: int = 0
	var stun: float = 0.0
	var poison_ticks: int = 0
	var poison_damage_ticks: int = 0
	var vamp_fraction: float = 0.0
	var received_hits: int = 0
	var reforms_used: int = 0
	var hp_bonus: int = 0
	var damage_scale: float = 1.0
	var ambush_used: bool = false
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
	var shooter: Fighter
	var pierce: int = 0
	var hit_ids: Array[int] = []
	var upgraded_volley_start: bool

var waves: Array = []
var boss_kind: String = ""
var boss_lane: int = -1
# The reserve commander is outside the combat roster until the timer expires.
var elder_lane: int = -1
var elder_eta: float = 0.0
var _last_boss_lane: int = -1
var _bell_time: float = 0.0
var relics: Array[String] = []
var souls: int = 0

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

func _reset_battle() -> void:
	phase = Phase.PLAN
	wave = 0
	health = max_health
	waves = []
	boss_kind = ""
	relics = []
	souls = 0
	_reset_wave_state()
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
	if phase != Phase.PLAN or wave < 0 or wave >= waves.size():
		return false
	elapsed = 0.0
	_spawn_index = 0
	_reset_wave_state()
	var schedule: Array = waves[wave]
	if not schedule.is_empty() and schedule.back()[2] == "elder":
		elder_lane = int(schedule.back()[1])
		elder_eta = float(schedule.back()[0])
	_apply_formation()
	phase = Phase.BATTLE
	return true

func _reset_wave_state() -> void:
	boss_lane = -1
	_last_boss_lane = -1
	elder_lane = -1
	elder_eta = 0.0
	_bell_time = 0.0

func _apply_formation() -> void:
	for lane in LANES:
		var formation := _lane_allies(lane)
		if "solo" in relics and formation.size() == 1:
			var unit := formation[0]
			unit.hp_bonus = roundi(unit.max_hp * 0.5)
			unit.max_hp += unit.hp_bonus
			unit.hp += unit.hp_bonus
			unit.damage_scale = 1.5
		if "trio" in relics and formation.size() == SLOTS:
			var kinds: Dictionary = {}
			for unit in formation:
				kinds[unit.kind] = true
			if kinds.size() == SLOTS:
				for unit in formation:
					unit.damage_scale = 1.3

func _ready(unit: Fighter) -> void:
	_clear_effects(unit)
	unit.hp = unit.max_hp

func _clear_effects(unit: Fighter) -> void:
	unit.max_hp -= unit.hp_bonus
	unit.hp_bonus = 0
	unit.damage_scale = 1.0
	unit.cooldown = 0.0
	unit.attack_time = 0.0
	unit.attack = 0.0
	unit.hurt = 0.0
	unit.target_id = 0
	unit.contact_id = 0
	unit.moving = false
	unit.poison = 0
	unit.poison_ticks = 0
	unit.poison_damage_ticks = 0
	unit.vamp_fraction = 0.0
	unit.stun = 0.0
	unit.received_hits = 0
	unit.reforms_used = 0
	unit.ambush_used = false

func _finish_battle() -> void:
	arrows.clear()
	_reset_wave_state()
	for ally in allies:
		_ready(ally)
	for grave in graves:
		_clear_effects(grave)
	for enemy in enemies:
		_clear_effects(enemy)

func tick() -> void:
	if phase != Phase.BATTLE:
		return
	elapsed += STEP
	_bell_time = maxf(0.0, _bell_time - STEP)
	elder_eta = maxf(0.0, elder_eta - STEP)
	var schedule: Array = waves[wave]
	while _spawn_index < schedule.size() and elapsed + 0.000001 >= float(schedule[_spawn_index][0]):
		var entry: Array = schedule[_spawn_index]
		var enemy := _fighter(String(entry[2]), int(entry[1]), -1)
		enemies.append(enemy)
		if enemy.kind == "elder":
			elder_lane = -1
			elder_eta = 0.0
		_spawn_index += 1
	for enemy: Fighter in enemies.duplicate():
		if _can_act(enemy):
			_advance(enemy)
		if phase == Phase.DEFEAT:
			return
	for ally: Fighter in allies.duplicate():
		if _can_act(ally):
			_act(ally, _enemy_for(ally), enemies)
	_tick_arrows()
	if _spawn_index == schedule.size() and enemies.is_empty():
		_finish_battle()
		if wave == waves.size() - 1:
			phase = Phase.VICTORY
		else:
			_wave_cleared()

func _wave_cleared() -> void:
	phase = Phase.RITUAL

func _can_act(unit: Fighter) -> bool:
	if unit.hp <= 0:
		return false
	unit.hurt = maxf(0.0, unit.hurt - STEP * 4.0)
	if unit.poison > 0:
		unit.poison_ticks += 1
		unit.poison_damage_ticks += unit.poison
		if unit.poison_ticks == TICKS_PER_SECOND:
			var damage := floori(float(unit.poison_damage_ticks) / TICKS_PER_SECOND)
			unit.poison_ticks = 0
			unit.poison_damage_ticks %= TICKS_PER_SECOND
			_hit(unit, damage)
	if unit.stun > 0.0:
		unit.stun = maxf(0.0, unit.stun - STEP)
		unit.moving = false
		return false
	return unit.hp > 0

func _advance(enemy: Fighter) -> void:
	var blocker := _front_ally(enemy.lane)
	if enemy.kind == "giant":
		for lane in LANES:
			var front := _front_ally(lane)
			if front != null and (blocker == null or front.x > blocker.x):
				blocker = front
	var distance := CONTACT
	if enemy.kind == "hunter" and not enemy.ambush_used:
		distance = HUNTER_RANGE
	var stop_x := blocker.x + distance if blocker != null else BREACH_X
	var previous_x := enemy.x
	enemy.x = move_toward(enemy.x, stop_x, float(STATS[enemy.kind][4]) * enemy_speed_scale * STEP)
	var reached_stop := enemy.x <= stop_x + 0.01
	enemy.moving = enemy.x != previous_x and not reached_stop
	enemy.contact_id = blocker.id if reached_stop and blocker != null and distance == CONTACT else 0
	if blocker == null and enemy.x <= BREACH_X:
		var boss := enemy.kind == "giant" or enemy.kind == "elder"
		health = 0 if boss else maxi(0, health - int(STATS[enemy.kind][5]))
		enemies.erase(enemy)
		battle_event.emit({"kind": "breach", "x": 93.0, "lane": enemy.lane})
		if health == 0:
			phase = Phase.DEFEAT
			_finish_battle()
		return
	var target := blocker if reached_stop else null
	if enemy.kind == "giant" and target != null and enemy.attack_time <= 0.0:
		target = _next_giant_target()
	_act(enemy, target, allies)

func _next_giant_target() -> Fighter:
	for step in range(1, LANES + 1):
		var target := _front_ally((_last_boss_lane + step) % LANES)
		if target != null:
			return target
	return null

func _front_ally(lane: int) -> Fighter:
	for slot in range(SLOTS - 1, -1, -1):
		var unit := at(lane, slot)
		if unit != null and unit.hp > 0:
			return unit
	return null

func _lane_allies(lane: int) -> Array[Fighter]:
	var formation: Array[Fighter] = []
	for unit in allies:
		if unit.lane == lane and unit.hp > 0:
			formation.append(unit)
	return formation

func _shares_lane(enemy: Fighter, lane: int) -> bool:
	return enemy.kind == "giant" or enemy.lane == lane

func _in_melee(unit: Fighter, target: Fighter) -> bool:
	if _touches_giant(unit, target):
		return true
	var reach := CONTACT
	if unit.kind == "sword":
		reach += (SLOT_X[1] - SLOT_X[0]) * int(unit.gifts.get("reach", 0))
	return absf(unit.x - target.x) <= reach + 0.01

func _touches_giant(unit: Fighter, target: Fighter) -> bool:
	if target.kind != "giant" or target.contact_id == 0:
		return false
	var front := _front_ally(unit.lane)
	return front == null or unit.slot >= front.slot

func _enemy_for(unit: Fighter) -> Fighter:
	var closest: Fighter
	for enemy in enemies:
		if enemy.hp <= 0 or not _shares_lane(enemy, unit.lane) or enemy.x < unit.x:
			continue
		var in_range := enemy.x - unit.x <= 850.0 if unit.kind == "archer" else _in_melee(unit, enemy)
		if in_range and (closest == null or enemy.x < closest.x):
			closest = enemy
	return closest

func _act(unit: Fighter, target: Fighter, opponents: Array[Fighter]) -> void:
	var speed := 1.0
	if unit.hp * 2 < unit.max_hp:
		speed += 0.5 * int(unit.gifts.get("rage", 0))
		if unit.kind == "giant":
			speed += 0.55
	if unit.slot >= 0 and _bell_time > 0.0:
		speed += 0.4
	var delta := STEP * speed
	unit.cooldown = maxf(0.0, unit.cooldown - delta)
	var stats: Array = STATS[unit.kind]
	if unit.attack_time > 0.0:
		var previous := unit.attack
		unit.attack_time += delta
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
		if unit.kind == "giant":
			boss_lane = target.lane
			_last_boss_lane = boss_lane

func _release(unit: Fighter, target: Fighter) -> void:
	if unit.kind == "giant":
		var lane := boss_lane
		boss_lane = -1
		if lane >= 0:
			for defender in _lane_allies(lane):
				_hit(defender, _attack_damage(unit), unit)
		return
	var ambush := unit.kind == "hunter" and not unit.ambush_used
	if ambush:
		unit.ambush_used = true
	if target == null or target.hp <= 0:
		return
	var damage := _attack_damage(unit)
	if unit.kind == "archer":
		var volley := int(unit.gifts.get("volley", 0))
		_fire(unit, damage, 0.0, -9.0 if volley > 0 else 0.0)
		for extra in volley:
			var offset := 9.0 if extra % 2 == 0 else -9.0
			_fire(unit, roundi(damage * 0.72), 0.115 * (extra + 1), offset)
	elif ambush and absf(unit.x - target.x) <= HUNTER_RANGE + 0.01:
		battle_event.emit({"kind": "shot", "x": unit.x, "lane": unit.lane, "offset": 0.0,
			"actor_id": unit.id, "upgraded_volley_start": false})
		_hit(target, damage, unit)
	elif _in_melee(unit, target):
		var cleave := int(unit.gifts.get("cleave", 0)) if unit.kind == "sword" else 0
		var secondary: Array[Fighter] = []
		if cleave > 0:
			for enemy in enemies:
				if enemy != target and _shares_lane(enemy, unit.lane) and _in_melee(unit, enemy):
					secondary.append(enemy)
		_hit(target, damage, unit)
		for enemy in secondary:
			_hit(enemy, roundi(damage * (1.0 + 0.5 * (cleave - 1))), unit)

func _attack_damage(unit: Fighter) -> int:
	var damage := int(STATS[unit.kind][1]) + unit.level * 5
	return _boost_damage(unit, damage)

func _boost_damage(unit: Fighter, damage: int) -> int:
	if unit.slot >= 0 and "purse" in relics:
		damage += mini(5, floori(souls / 2.0))
	return roundi(damage * unit.damage_scale)

func _fire(unit: Fighter, damage: int, delay: float, offset: float) -> void:
	var arrow := Arrow.new()
	arrow.x = unit.x + ARROW_SPAWN_OFFSET
	arrow.shooter_x = unit.x
	arrow.lane = unit.lane
	arrow.offset = offset
	arrow.damage = damage
	arrow.delay = delay
	arrow.actor_id = unit.id
	arrow.shooter = unit
	arrow.pierce = int(unit.gifts.get("pierce", 0))
	arrow.upgraded_volley_start = int(unit.gifts.get("volley", 0)) > 0 and delay == 0.0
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
		var target := _arrow_target(arrow, next_x)
		while target != null:
			var damage := arrow.damage if arrow.hit_ids.is_empty() else roundi(arrow.damage * 0.60)
			arrow.hit_ids.append(target.id)
			if target.kind in ARMORED:
				damage = maxi(1, roundi(damage * 0.40))
			_hit(target, damage, arrow.shooter)
			if arrow.hit_ids.size() > arrow.pierce:
				arrows.erase(arrow)
				break
			target = _arrow_target(arrow, next_x)
		if next_x > ENTRY_X + 40.0:
			arrows.erase(arrow)
		elif arrows.has(arrow):
			arrow.x = next_x

func _arrow_target(arrow: Arrow, next_x: float) -> Fighter:
	var target: Fighter
	for enemy in enemies:
		if not _shares_lane(enemy, arrow.lane) or enemy.id in arrow.hit_ids:
			continue
		if enemy.x < arrow.x - 12.0 or enemy.x > next_x + 12.0:
			continue
		if target == null or enemy.x < target.x:
			target = enemy
	return target

func _hit(unit: Fighter, damage: int, source: Fighter = null) -> void:
	if unit.hp <= 0 or damage <= 0:
		return
	var direct := source != null
	if direct:
		if unit.hp * 10 < unit.max_hp * 3:
			damage *= 1 + int(source.gifts.get("execute", 0))
		unit.poison += 2 * int(source.gifts.get("poison", 0))
		var vamp := int(source.gifts.get("vamp", 0))
		if vamp > 0 and source.hp > 0 and source.hp < source.max_hp:
			source.vamp_fraction += mini(damage, unit.hp) * 0.25 * vamp
			var healing := floori(source.vamp_fraction)
			source.hp = mini(source.max_hp, source.hp + healing)
			source.vamp_fraction = 0.0 if source.hp == source.max_hp else source.vamp_fraction - healing
	unit.hp = maxi(0, unit.hp - damage)
	unit.hurt = 1.0
	var fatal := unit.hp == 0
	battle_event.emit({"kind": "hit", "x": unit.x, "lane": unit.lane,
		"damage": damage, "fatal": fatal, "enemy": unit.slot < 0,
		"target_kind": unit.kind, "target_id": unit.id})
	if fatal:
		if unit.slot < 0:
			enemies.erase(unit)
		else:
			allies.erase(unit)
	if direct and unit.kind == "guard" and source.slot < 0:
		_guard_counter(unit, source)
	if fatal:
		if unit.slot < 0:
			_enemy_death(unit)
		else:
			_ally_death(unit)

func _guard_counter(unit: Fighter, source: Fighter) -> void:
	unit.received_hits += 1
	var stun := int(unit.gifts.get("stun", 0))
	if stun > 0 and unit.received_hits % 3 == 0:
		for enemy in enemies:
			if _shares_lane(enemy, unit.lane) and _in_melee(unit, enemy):
				enemy.stun = maxf(enemy.stun, 0.8 * stun)
	var thorns := int(unit.gifts.get("thorns", 0))
	if thorns > 0:
		_hit(source, _boost_damage(unit, 8 * thorns), unit)

func _enemy_death(unit: Fighter) -> void:
	if unit.kind == "giant":
		boss_lane = -1
	if unit.poison <= 0 or "rat" not in relics:
		return
	var nearest: Fighter
	var distance := INF
	for enemy in enemies:
		var gap := absf(enemy.x - unit.x)
		if _shares_lane(enemy, unit.lane) and gap < distance:
			nearest = enemy
			distance = gap
	if nearest != null:
		nearest.poison += unit.poison

func _ally_death(unit: Fighter) -> void:
	if "bell" in relics:
		_bell_time = 3.0
	var bones := int(unit.gifts.get("bones", 0))
	if bones > 0:
		for enemy: Fighter in enemies.duplicate():
			if _shares_lane(enemy, unit.lane):
				_hit(enemy, 30 * bones)
	if unit.reforms_used < int(unit.gifts.get("reform", 0)):
		unit.reforms_used += 1
		unit.hp = maxi(1, roundi(unit.max_hp * 0.30))
		unit.cooldown = 0.0
		unit.attack_time = 0.0
		unit.attack = 0.0
		unit.target_id = 0
		allies.append(unit)
	else:
		graves.append(unit)
