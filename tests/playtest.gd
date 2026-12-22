extends SceneTree

const Run = preload("res://game/run.gd")

const STYLES := ["range", "melee", "company", "fixed"]
const BOSSES := ["giant", "elder"]
const BATTLE_TICKS := 7200
const RANGED_GIFTS := ["volley", "reach", "reform", "cleave", "thorns", "vamp",
	"pierce", "poison", "rage", "bones", "stun", "execute"]
const MELEE_GIFTS := ["cleave", "reach", "thorns", "vamp", "reform", "bones",
	"rage", "poison", "stun", "execute", "volley", "pierce"]

var failed := false

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var count := 4
	if not args.is_empty():
		if args.size() != 1 or not args[0].is_valid_int() or int(args[0]) < 1:
			push_error("Ожидается одно положительное целое число сидов после --.")
			quit(1)
			return
		count = int(args[0])

	var beaten := {}
	for style: String in STYLES:
		var attempts := {"giant": 0, "elder": 0}
		var wins := {"giant": 0, "elder": 0}
		for run_seed in range(1, count + 1):
			var run := Run.new()
			run.reset(run_seed)
			var boss := run.boss_kind
			if boss not in BOSSES:
				_error(style, run, "Неизвестный босс.")
				continue
			attempts[boss] += 1
			if _play(run, style):
				wins[boss] += 1
				beaten[boss] = true
		print("%s  %d/%d  giant %d/%d  elder %d/%d" % [
			style, wins["giant"] + wins["elder"], attempts["giant"] + attempts["elder"],
			wins["giant"], attempts["giant"], wins["elder"], attempts["elder"],
		])
	for boss: String in BOSSES:
		if not beaten.has(boss):
			push_error("Ни одна стратегия не победила босса %s." % boss)
			failed = true
	quit(1 if failed else 0)

func _play(run: Run, style: String) -> bool:
	for index in Run.WAVE_NAMES.size():
		if index > 0 and not _camp(run, style):
			return _error(style, run, "Не удалось завершить лагерь.")
		if not _deploy(run, style) or not run.launch():
			return _error(style, run, "Не удалось расставить бойцов или запустить бой.")
		for tick in BATTLE_TICKS:
			run.tick()
			if run.phase != Run.Phase.BATTLE:
				break
		match run.phase:
			Run.Phase.VICTORY:
				return true
			Run.Phase.DEFEAT:
				return false
			Run.Phase.RITUAL:
				continue
			Run.Phase.BATTLE:
				return _error(style, run, "Бой не завершился за %d тактов." % BATTLE_TICKS)
			_:
				return _error(style, run, "Неожиданная фаза после боя.")
	return _error(style, run, "Последняя волна не завершила забег.")

func _error(style: String, run: Run, message: String) -> bool:
	failed = true
	push_error("%s, сид %d, босс %s, волна %d. %s" % [
		style, run.seed_value, run.boss_kind, run.wave + 1, message,
	])
	return false

func _strength(unit: Run.Fighter) -> float:
	var strength := unit.level * 0.55
	for copies: int in unit.gifts.values():
		strength += copies * 0.73
	return strength

func _stronger(a: Run.Fighter, b: Run.Fighter) -> bool:
	return _strength(a) > _strength(b)

func _deploy(run: Run, style: String) -> bool:
	if style == "fixed":
		return true
	var pressure := {}
	if run.wave == 7 and run.boss_kind == "giant":
		for lane in Run.LANES:
			pressure[lane] = 1
	else:
		for entry: Array in run.waves[run.wave]:
			var lane: int = entry[1]
			pressure[lane] = pressure.get(lane, 0) + Run.STATS[entry[2]][0]
	var lanes := pressure.keys()
	lanes.sort_custom(func(a: int, b: int) -> bool: return pressure[a] > pressure[b])

	var front: Array[Run.Fighter] = []
	var back: Array[Run.Fighter] = []
	for unit in run.allies:
		if unit.kind == "archer" or (unit.gifts.has("reach") and front.size() >= lanes.size()):
			back.append(unit)
		else:
			front.append(unit)
	front.sort_custom(_stronger)
	back.sort_custom(_stronger)

	var slots := [0, 0, 0, 0, 0]
	for unit in front + back:
		var choice := -1
		var value := -1.0
		for lane: int in lanes:
			if slots[lane] >= Run.SLOTS:
				continue
			var rank: float = 10000 if slots[lane] == 0 else pressure[lane] / pow(2.1, slots[lane])
			if rank > value:
				value = rank
				choice = lane
		if choice < 0:
			break
		if not run.move(unit.id, choice, Run.SLOTS - 1 - slots[choice]):
			return false
		slots[choice] += 1
	return true

func _camp(run: Run, style: String) -> bool:
	var dead := run.graves.duplicate()
	dead.sort_custom(_stronger)
	for unit in dead:
		if run.souls < 2:
			break
		if _strength(unit) > 0 or run.allies.size() < 4 or style in ["melee", "company"]:
			run.perform_ritual("raise", unit.id)

	if style == "company" and not run.shop.is_empty():
		for index in [4, 2, 3]:
			if run.buy(index):
				break

	var want := "archer"
	var company_classes := ["archer", "sword", "guard"]
	if style == "melee":
		want = "guard" if run.allies.size() % 3 == 1 else "sword"
	elif style == "company":
		want = company_classes[run.allies.size() % 3]
	var limit := 10 if style == "company" else 14
	while run.allies.size() < limit and run.souls >= 3:
		if not run.perform_ritual("recruit", 0, want):
			break
		if style == "company":
			want = company_classes[run.allies.size() % 3]

	var gifts := MELEE_GIFTS if style == "melee" else RANGED_GIFTS
	var preferred := "sword" if style == "melee" else "archer"
	var units := run.allies.duplicate()
	units.sort_custom(func(a: Run.Fighter, b: Run.Fighter) -> bool:
		return _strength(a) + (10 if a.kind == preferred else 0) > _strength(b) + (10 if b.kind == preferred else 0))
	for gift: String in gifts:
		if gift not in run.gifts_offered:
			continue
		for unit in units:
			if run.take_gift(gift, unit.id):
				break
		if run.gifts_offered.is_empty():
			break

	if not units.is_empty() and (run.allies.size() >= limit or run.wave == 7):
		var index := 0
		while run.souls >= 2:
			if not run.perform_ritual("upgrade", units[index % units.size()].id):
				break
			index += 1
	return run.finish_ritual()
