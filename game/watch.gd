extends Node2D

const Run = preload("res://game/run.gd")
const Art = preload("res://art/crypt_art.gd")
const WatchAudio = preload("res://game/watch_audio.gd")

const GOLD := Color("#d8ae68")
const BONE := Color("#f0e4c8")
const ASH := Color("#b9acb8")
const TEAL := Color("#82e1ca")
const BLOOD := Color("#f18a7d")
const DARK := Color("#17131f")
const BORDER := Color("#685240")
const PURPLE := Color("#382747")
const RITUAL_NAMES: Array[String] = ["Воскресить", "Призвать", "Усилить"]
const RECRUITS: Array[String] = ["sword", "guard", "archer"]

@export_range(0.50, 2.0, 0.01, "suffix:s") var archer_interval: float = 0.98
@export_range(0.65, 1.45, 0.01) var enemy_speed_multiplier: float = 1.0
@export_range(40, 150, 1) var necromancer_health: int = 85

var run := Run.new()
var art := Art.new()
var sound := WatchAudio.new()
var serif := SystemFont.new()
var sans: Font = ThemeDB.fallback_font

var time: float = 0.0
var selected: int = 0
var hover_cell := Vector2i(-1, -1)
var rite: int = 1
var rite_target: int = 0
var rite_page: int = 0
var recruit: String = ""
var effects: Array[Dictionary] = []
var breached: int = 0
var wave_health: int = 0
var necro_hurt: float = 0.0
var resolution_time: float = 0.0
var closing: bool = false
var primary: Button
var mute: Button
var tabs: Array[Button] = []
var choices: Array[Button] = []
var prev_choice: Button
var next_choice: Button
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	serif.font_names = PackedStringArray(["DejaVu Serif", "Georgia", "Liberation Serif", "Noto Serif"])
	serif.font_weight = 700
	add_child(sound)
	primary = _button("", Rect2(1005, 628, 244, 53), _confirm, true)
	mute = _button("♫", Rect2(1197, 23, 51, 39), _toggle_sound)
	prev_choice = _button("‹", Rect2(1045, 505, 82, 34), _page_choices.bind(-1))
	next_choice = _button("›", Rect2(1152, 505, 82, 34), _page_choices.bind(1))
	for i in 3:
		tabs.append(_button(RITUAL_NAMES[i], Rect2(457 + 172 * i, 628, 160, 42),
			_select_rite.bind(i)))
	for i in 4:
		choices.append(_button("", Rect2(1045, 209 + 69 * i, 189, 53), _choose_option.bind(i)))
	run.battle_event.connect(_battle_event)
	_restart()
	get_tree().auto_accept_quit = false
	get_tree().root.close_requested.connect(_close)

func _close() -> void:
	if closing:
		return
	closing = true
	set_process_unhandled_input(false)
	set_physics_process(false)
	sound.shutdown()
	# Give the audio mixer a frame to retire the stopped streams before shutdown.
	await get_tree().create_timer(0.12).timeout
	get_tree().quit()

func _button(value: String, area: Rect2, handler: Callable, main: bool = false) -> Button:
	var button := Button.new()
	button.text = value
	button.position = area.position
	button.size = area.size
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", sans)
	button.add_theme_font_size_override("font_size", 20 if main else 16)
	button.add_theme_color_override("font_color", DARK if main else BONE)
	button.add_theme_color_override("font_hover_color", DARK if main else TEAL)
	button.add_theme_color_override("font_pressed_color", DARK if main else BONE)
	button.add_theme_color_override("font_disabled_color", ASH)
	var styles := {
		"normal": _style(GOLD if main else Color("#292131"), BORDER),
		"hover": _style(Color("#f1d095") if main else PURPLE, TEAL),
		"pressed": _style(TEAL if main else Color("#342f43"), TEAL),
		"disabled": _style(Color("#27202b"), Color("#534353")),
		"focus": _style(Color(0, 0, 0, 0), TEAL),
	}
	for state: String in styles:
		button.add_theme_stylebox_override(state, styles[state])
	button.pressed.connect(handler)
	add_child(button)
	return button

func _style(fill: Color, edge: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = edge
	style.set_border_width_all(1)
	style.border_width_bottom = 3
	style.set_corner_radius_all(4)
	style.content_margin_left = 8.0
	style.content_margin_right = 8.0
	return style

func _restart() -> void:
	run.max_health = necromancer_health
	run.archer_interval = archer_interval
	run.enemy_speed_scale = enemy_speed_multiplier
	run.reset()
	effects.clear()
	sound.clear()
	selected = 0
	rite_target = 0
	recruit = ""
	necro_hurt = 0.0
	resolution_time = 0.0
	breached = 0
	wave_health = run.health
	_sync()

func _toggle_sound() -> void:
	sound.toggle()
	_sync()

func _select_rite(index: int) -> void:
	rite = index
	rite_target = 0
	rite_page = 0
	recruit = ""
	sound.play("move")
	_sync()

func _page_choices(change: int) -> void:
	rite_page += change
	_sync()

func _choose_option(index: int) -> void:
	if rite == 0:
		rite_target = run.graves[rite_page * choices.size() + index].id
	else:
		recruit = RECRUITS[index]
	sound.play("move")
	_sync()

func _confirm() -> void:
	match run.phase:
		Run.Phase.PLAN:
			selected = 0
			breached = 0
			wave_health = run.health
			run.launch()
			sound.play("start")
		Run.Phase.RITUAL:
			var action: String = ["raise", "recruit", "upgrade"][rite]
			if run.perform_ritual(action, rite_target, recruit):
				sound.play("rite")
		Run.Phase.VICTORY, Run.Phase.DEFEAT:
			_restart()
	_sync()

func _sync() -> void:
	var ritual := run.phase == Run.Phase.RITUAL
	mute.text = "×" if sound.muted else "♫"
	mute.tooltip_text = "Включить звук" if sound.muted else "Выключить звук"
	primary.disabled = false
	match run.phase:
		Run.Phase.PLAN:
			primary.text = "Начать волну   ›"
			primary.tooltip_text = "Враги пойдут по отмеченным линиям"
		Run.Phase.BATTLE:
			primary.text = "Идёт бой"
			primary.disabled = true
			primary.tooltip_text = ""
		Run.Phase.RITUAL:
			primary.text = "Свершить обряд   ›"
			primary.disabled = rite_target == 0 if rite != 1 else recruit.is_empty()
			primary.tooltip_text = "Один обряд перед следующей волной"
		Run.Phase.VICTORY, Run.Phase.DEFEAT:
			primary.text = "Новый забег   ↻"
			primary.tooltip_text = "Начать с первой волны"
	for i in tabs.size():
		var tab := tabs[i]
		tab.visible = ritual
		tab.disabled = (i == 0 and run.graves.is_empty()) or (i == 2 and run.allies.is_empty())
		tab.text = "%s%s" % ["◆ " if i == rite else "", RITUAL_NAMES[i]]
		if i == 0:
			tab.tooltip_text = "Погибших в кладбище: %d" % run.graves.size()
		elif i == 1:
			tab.tooltip_text = "Добавить нового бойца в строй"
		else:
			tab.tooltip_text = "Усилить выбранного бойца"
	for i in choices.size():
		var option := choices[i]
		var grave_index := rite_page * choices.size() + i
		option.visible = ritual and ((rite == 0 and grave_index < run.graves.size()) or (rite == 1 and i < RECRUITS.size()))
		if not option.visible:
			continue
		var kind: String
		var mark: bool
		if rite == 0:
			var unit := run.graves[grave_index]
			kind = unit.kind
			mark = rite_target == unit.id
			option.text = "%s%s №%d%s" % ["◆ " if mark else "", Run.NAMES[kind], unit.id,
				" +%d" % unit.level if unit.level else ""]
		else:
			kind = RECRUITS[i]
			mark = recruit == kind
			option.text = "%s%s" % ["◆ " if mark else "", Run.NAMES[kind]]
		option.tooltip_text = _role(kind)
	prev_choice.visible = ritual and rite == 0 and run.graves.size() > choices.size()
	next_choice.visible = prev_choice.visible
	prev_choice.disabled = rite_page == 0
	next_choice.disabled = (rite_page + 1) * choices.size() >= run.graves.size()
	queue_redraw()

func _role(kind: String) -> String:
	match kind:
		"sword": return "Сильный удар в ближнем бою"
		"guard": return "Больше здоровья, держит передний край"
		_: return "Стреляет вдоль своей линии"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			selected = 0
		if event.keycode == KEY_M:
			_toggle_sound()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			selected = 0
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_click(_cell(get_local_mouse_position()))

func _cell(point: Vector2) -> Vector2i:
	var lane := roundi((point.y - 138.0) / 100.0)
	if lane < 0 or lane >= Run.LANES or absf(point.y - _lane_y(lane)) > 42.0:
		return Vector2i(-1, -1)
	for slot in Run.SLOTS:
		if absf(point.x - Run.SLOT_X[slot]) <= 58.0:
			return Vector2i(lane, slot)
	return Vector2i(-1, -1)

func _click(cell: Vector2i) -> void:
	if cell.x < 0:
		return
	var unit := run.at(cell.x, cell.y)
	if run.phase == Run.Phase.RITUAL and rite == 2 and unit != null:
		rite_target = unit.id
		sound.play("move")
		_sync()
	elif run.phase == Run.Phase.PLAN:
		if selected == 0:
			if unit != null:
				selected = unit.id
				sound.play("move")
		else:
			if unit == null or selected != unit.id:
				run.move(selected, cell.x, cell.y)
				sound.play("move")
			selected = 0

func _physics_process(_delta: float) -> void:
	if run.phase != Run.Phase.BATTLE:
		return
	run.tick()
	if run.phase == Run.Phase.BATTLE:
		return
	resolution_time = time
	if run.phase == Run.Phase.RITUAL:
		_select_rite(0 if not run.graves.is_empty() else 1)
	if run.phase == Run.Phase.VICTORY:
		sound.play("rite")
	_sync()

func _process(delta: float) -> void:
	time += delta
	hover_cell = _cell(get_local_mouse_position())
	necro_hurt = maxf(0.0, necro_hurt - delta * 2.5)
	for i in range(effects.size() - 1, -1, -1):
		if time - float(effects[i]["start"]) > 0.75:
			effects.remove_at(i)
	queue_redraw()

func _battle_event(event: Dictionary) -> void:
	var kind: String = event["kind"]
	if kind == "breach":
		breached += 1
		necro_hurt = 1.0
		sound.play("breach")
	elif kind == "shot":
		sound.play("shot")
		return
	else:
		sound.play("death" if event["fatal"] else "hit")
	event["start"] = time
	event["seed"] = rng.randi_range(0, 200)
	effects.append(event)

func _lane_y(lane: int) -> float:
	return 138.0 + 100.0 * lane

func _label(value: String, x: float, y: float, size: int, color: Color = BONE, title: bool = false) -> void:
	var font: Font = serif if title else sans
	draw_string(font, Vector2(x, y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _center(value: String, x: float, y: float, size: int, color: Color = BONE, title: bool = false) -> void:
	var font: Font = serif if title else sans
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_label(value, x - width * 0.5, y, size, color, title)

func _diamond(x: float, y: float, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([Vector2(x, y - radius), Vector2(x + radius, y),
		Vector2(x, y + radius), Vector2(x - radius, y)]), color)

func _frame(rect: Rect2, fill: Color, edge: Color = BORDER) -> void:
	draw_rect(rect, fill)
	draw_rect(rect, edge, false, 1.0)
	for corner in [rect.position, Vector2(rect.end.x, rect.position.y),
			Vector2(rect.position.x, rect.end.y), rect.end]:
		_diamond(corner.x, corner.y, 3.0, edge)

func _draw() -> void:
	art.draw_arena(self, time)
	_draw_board()
	_draw_forecast()
	art.draw_actor(self, "necromancer", Vector2(90, 385), time, 0.0, necro_hurt)
	var on_field: Array[Run.Fighter] = []
	on_field.append_array(run.allies)
	on_field.append_array(run.enemies)
	on_field.sort_custom(_actor_order)
	var feet_by_id: Dictionary = {}
	for unit in on_field:
		var feet := _feet(unit)
		feet_by_id[unit.id] = feet
		var moving := run.phase == Run.Phase.BATTLE and unit.kind == "hound" and unit.moving
		art.draw_actor(self, unit.kind, feet, time + unit.id * 0.23, unit.attack, unit.hurt, moving)
	_draw_arrows()
	for unit in on_field:
		_draw_health(unit, feet_by_id[unit.id])
	_draw_effects()
	_draw_hud()
	if run.phase == Run.Phase.RITUAL:
		_draw_ritual()
	elif run.phase in [Run.Phase.VICTORY, Run.Phase.DEFEAT]:
		_draw_ending()

func _actor_order(a: Run.Fighter, b: Run.Fighter) -> bool:
	return _feet(a).y < _feet(b).y

func _feet(unit: Run.Fighter) -> Vector2:
	var offset := Vector2.ZERO
	if unit.slot < 0:
		# Slight formation stagger keeps contacting enemies individually readable.
		var rank := 0
		for other in run.enemies:
			if other == unit:
				break
			if other.lane == unit.lane and absf(other.x - unit.x) < 46.0:
				rank += 1
		offset = Vector2(rank * 15, rank * 7)
	return Vector2(unit.x, _lane_y(unit.lane) + 31.0) + offset

func _draw_board() -> void:
	var planning := run.phase == Run.Phase.PLAN
	var improving := run.phase == Run.Phase.RITUAL and rite == 2
	if not planning and not improving:
		return
	for lane in Run.LANES:
		_center(str(lane + 1), 155, _lane_y(lane) + 5, 15, GOLD, true)
		for slot in Run.SLOTS:
			var unit := run.at(lane, slot)
			if improving and unit == null:
				continue
			var x := Run.SLOT_X[slot]
			var y := _lane_y(lane)
			var active := unit != null and unit.id == (selected if planning else rite_target)
			var hovering := hover_cell == Vector2i(lane, slot)
			var tint := Color(0.34, 0.72, 0.65, 0.10) if selected > 0 or improving else Color(0.7, 0.6, 0.42, 0.045)
			var edge := Color(0.57, 0.77, 0.68, 0.43) if selected > 0 or improving else Color(0.76, 0.63, 0.42, 0.24)
			if active or hovering:
				edge = GOLD if active else TEAL
				tint = Color(edge, 0.22)
			_frame(Rect2(x - 57, y - 41, 114, 82), tint, edge)
			if active:
				_diamond(x, y - 38, 5, GOLD)
			elif unit == null and selected > 0:
				_diamond(x, y + 5, 3, edge)

func _draw_forecast() -> void:
	if run.phase != Run.Phase.PLAN:
		return
	var schedule: Array = Run.WAVES[run.wave]
	for lane in Run.LANES:
		var counts := {"hound": 0, "knight": 0}
		var arrivals: Array[String] = []
		for entry: Array in schedule:
			if int(entry[1]) == lane:
				counts[entry[2]] += 1
				arrivals.append(String(entry[2]))
		var y := _lane_y(lane)
		var total := arrivals.size()
		for i in total:
			var x := 975.0 - (total - 1 - i) * 87.0
			art.draw_actor(self, arrivals[i], Vector2(x, y + 31), time + i * 0.31, 0.0, 0.0)
		var defended := false
		for slot in Run.SLOTS:
			defended = defended or run.at(lane, slot) != null
		var hue := GOLD if defended else BLOOD
		var edge := Color(hue, 0.62) if total else Color(BORDER, 0.48)
		_frame(Rect2(1057, y - 30, 189, 61), Color("#201925") if total else Color(0.09, 0.07, 0.12, 0.76), edge)
		_label("‹", 1069, y + 8, 27, hue if total else ASH)
		if total == 0:
			_label("Тихо", 1104, y + 6, 16, ASH)
			continue
		var line_y := y + 6 if counts["hound"] == 0 or counts["knight"] == 0 else y - 3
		if counts["hound"] > 0:
			_hound_icon(Vector2(1104, line_y - 6), hue)
			_label("%d × Гончая" % counts["hound"], 1120, line_y, 15)
			line_y += 19
		if counts["knight"] > 0:
			_shield_icon(Vector2(1104, line_y - 6), hue)
			_label("%d × Рыцарь" % counts["knight"], 1120, line_y, 15)
		if not defended:
			var breach_damage := int(counts["hound"]) * int(Run.STATS["hound"][5])
			breach_damage += int(counts["knight"]) * int(Run.STATS["knight"][5])
			_center("−%d" % breach_damage, 1226, y + 5, 13, BLOOD, true)

func _hound_icon(p: Vector2, color: Color) -> void:
	draw_polyline(PackedVector2Array([p + Vector2(-7, 4), p + Vector2(-4, -5),
		p + Vector2(1, -1), p + Vector2(7, 0), p + Vector2(3, 5), p + Vector2(-7, 4)]), color, 1.5, true)

func _shield_icon(p: Vector2, color: Color) -> void:
	draw_polyline(PackedVector2Array([p + Vector2(-5, -5), p + Vector2(5, -5),
		p + Vector2(4, 2), p + Vector2(0, 6), p + Vector2(-4, 2), p + Vector2(-5, -5)]), color, 1.5, true)

func _draw_arrows() -> void:
	for arrow in run.arrows:
		if arrow.delay >= 0.0:
			continue
		var tip := Vector2(arrow.x, _lane_y(arrow.lane) - 7.0 + arrow.offset)
		var tail := tip - Vector2(48.0, 0.0)
		draw_line(tail, tip, Color(TEAL, 0.2), 7.0, true)
		draw_line(tip - Vector2(29.0, 0.0), tip, TEAL, 2.0, true)
		draw_line(tip - Vector2(8.0, -3.0), tip, BONE, 2.0, true)
		draw_line(tip - Vector2(8.0, 3.0), tip, BONE, 2.0, true)

func _draw_health(unit: Run.Fighter, feet: Vector2) -> void:
	var ally := unit.slot >= 0
	var width := 45.0 if ally else 35.0
	var y := feet.y + 4.0
	draw_rect(Rect2(feet.x - width * 0.5 - 1, y - 1, width + 2, 6), DARK)
	draw_rect(Rect2(feet.x - width * 0.5, y, width, 4), Color("#564252"))
	draw_rect(Rect2(feet.x - width * 0.5, y, width * float(unit.hp) / unit.max_hp, 4),
		TEAL if ally else BLOOD)
	if ally and run.phase != Run.Phase.BATTLE:
		_center("%s%s" % [Run.NAMES[unit.kind], " +%d" % unit.level if unit.level else ""],
			feet.x, y + 23, 14, TEAL if unit.level else BONE)
	elif ally and unit.level:
		_diamond(feet.x + 29, y + 2, 4, TEAL)

func _draw_effects() -> void:
	for effect in effects:
		var age := time - float(effect["start"])
		var breach: bool = effect["kind"] == "breach"
		var p := Vector2(float(effect["x"]), 323.0 if breach else _lane_y(int(effect["lane"])))
		var color := BLOOD if breach or not effect.get("enemy", false) else GOLD
		for i in 8:
			var angle := i * TAU / 8.0 + float(effect["seed"])
			var d := Vector2.from_angle(angle)
			var particle := p + d * age * (60.0 + 14.0 * i) + Vector2(0, age * age * 77)
			var alpha := maxf(0.0, 1.0 - age * 2.7)
			draw_line(particle, particle - d * (3.0 + i), Color(color, alpha), 2.0, true)
		if not breach:
			_center(str(effect["damage"]), p.x + 12, p.y - 26 - age * 33, 16,
				Color(color, 1.0 - age / 0.75), true)
		else:
			draw_arc(p, 24 + age * 90, 0.0, TAU, 32, Color(BLOOD, maxf(0.0, 0.8 - age)), 2.0, true)

func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, 1280, 83), DARK)
	draw_rect(Rect2(0, 606, 1280, 114), DARK)
	draw_line(Vector2(0, 81), Vector2(1280, 81), BORDER, 2.0)
	draw_line(Vector2(0, 606), Vector2(1280, 606), BORDER, 2.0)
	_diamond(37, 42, 19, BORDER)
	_diamond(37, 42, 15, Color("#282034"))
	_shield_icon(Vector2(37, 42), GOLD)
	_label("Костяной дозор", 68, 51, 29, BONE, true)

	var wave_x := 455.0
	for i in Run.WAVES.size():
		var x := wave_x + i * 29.0
		if i < Run.WAVES.size() - 1:
			draw_line(Vector2(x, 42), Vector2(x + 29, 42), BORDER)
		_diamond(x, 42, 10, GOLD if i == run.wave else BORDER)
		_diamond(x, 42, 7, TEAL if i < run.wave else (GOLD if i == run.wave else PURPLE))
	_label("Волна %d / %d" % [run.wave + 1, Run.WAVES.size()], 576, 31, 14, GOLD)
	_label(Run.WAVE_NAMES[run.wave], 576, 56, 21, BONE, true)

	var health_color := BLOOD if run.health <= run.max_health / 3.0 else TEAL
	_label("Некромант", 938, 31, 15, BONE)
	_label("%d / %d" % [run.health, run.max_health], 1087, 31, 15, health_color, true)
	_frame(Rect2(938, 45, 202, 10), Color("#352837"))
	draw_rect(Rect2(940, 47, 198.0 * run.health / run.max_health, 6), health_color)
	_diamond(932, 50, 3, health_color)
	_diamond(1146, 50, 3, health_color)

	var heading: String
	var detail: String
	var instruction := ""
	match run.phase:
		Run.Phase.PLAN:
			heading = "Расстановка"
			detail = "Выберите бойца, затем клетку"
			instruction = "Красная рамка показывает урон от прорыва по открытой линии"
			var unit := run.find_fighter(run.allies, selected)
			if unit != null:
				detail = "%s №%d  ·  выберите клетку" % [Run.NAMES[unit.kind], unit.id]
				instruction = "Занятая клетка меняет бойцов местами  ·  Esc отменяет выбор"
			elif hover_cell.x >= 0:
				unit = run.at(hover_cell.x, hover_cell.y)
				if unit != null:
					instruction = "%s  ·  %d здоровья  ·  %s" % [
						Run.NAMES[unit.kind], unit.max_hp, _role(unit.kind)]
		Run.Phase.BATTLE:
			heading = "Оборона"
			detail = "Прорывов через строй: %d" % breached
			instruction = "Щиты держат передний край. Стрелы летят вдоль ряда."
		Run.Phase.RITUAL:
			heading = "Один обряд"
			detail = "Кладбище: %d  ·  Выжившие исцелены" % run.graves.size()
			instruction = ["Верните погибшего с его улучшениями.", "Выберите нового бойца. В следующей волне его можно переставить.",
				"Выберите бойца на поле. Он получит +16 здоровья и +5 урона."][rite]
		_:
			heading = "Дозор окончен"
			detail = "Прорывов в этой волне: %d" % breached
	_label(heading, 33, 647, 25, GOLD, true)
	_label(detail, 34, 677, 16, BONE)
	if run.phase == Run.Phase.RITUAL:
		_label(instruction, 458, 695, 14, ASH)
	elif not instruction.is_empty():
		draw_line(Vector2(385, 631), Vector2(385, 682), BORDER)
		_label(instruction, 409, 658, 16, ASH)

func _draw_ritual() -> void:
	_frame(Rect2(1019, 117, 239, 437), Color("#1d1626"), GOLD)
	_frame(Rect2(1027, 125, 223, 421), Color("#241b30"), BORDER)
	var title: String = ["Кладбище", "Призыв", "Усиление"][rite]
	_center(title, 1138, 161, 22, BONE, true)
	draw_line(Vector2(1050, 176), Vector2(1227, 176), BORDER)
	_diamond(1138, 176, 5, GOLD)
	if rite == 0:
		_center("Кого вернуть в строй?", 1138, 197, 15, ASH)
		var chosen := run.find_fighter(run.graves, rite_target)
		if chosen != null:
			_center("Все улучшения сохранятся", 1138, 480, 14, TEAL)
			_center("Встанет на линию %d" % (run.ritual_slot().x + 1), 1138, 498, 14, ASH)
	elif rite == 1:
		_center("Кого призвать в строй?", 1138, 197, 15, ASH)
		if not recruit.is_empty():
			_center("Встанет на линию %d" % (run.ritual_slot().x + 1), 1138, 443, 14, TEAL)
			if recruit == "archer":
				_center("Стреляет вдоль ряда", 1138, 468, 14, ASH)
			elif recruit == "guard":
				_center("144 здоровья", 1138, 468, 14, ASH)
			else:
				_center("27 урона в ближнем бою", 1138, 468, 14, ASH)
	else:
		_center("Укажите бойца на поле", 1138, 209, 15, ASH)
		var unit := run.find_fighter(run.allies, rite_target)
		if unit != null:
			_center("%s №%d" % [Run.NAMES[unit.kind], unit.id], 1138, 257, 19, TEAL, true)
		_center("+16 здоровья", 1138, 302, 16)
		_center("+5 урона", 1138, 331, 16)
		if unit == null or unit.kind == "archer":
			_center("Двойной выстрел", 1138, 402, 17, GOLD, true)
			_center("Первое усиление лучника", 1138, 430, 14, ASH)
	if run.health < wave_health:
		_center("Потеряно здоровья: %d" % (wave_health - run.health), 1138, 573, 15, BLOOD)

func _draw_ending() -> void:
	var win := run.phase == Run.Phase.VICTORY
	var alpha := clampf((time - resolution_time) * 3.0 + 0.25, 0.25, 1.0)
	var accent := TEAL if win else BLOOD
	draw_rect(Rect2(0, 83, 1280, 523), Color(0.06, 0.04, 0.08, 0.66 * alpha))
	_frame(Rect2(397, 215, 486, 246), Color("#211828"), accent)
	_frame(Rect2(406, 224, 468, 228), Color("#261c30"), BORDER)
	_diamond(640, 265, 17, BORDER)
	_diamond(640, 265, 12, accent)
	_center("Дозор устоял" if win else "Некромант пал", 640, 331, 40, BONE, true)
	_center("Все четыре волны отражены" if win else "Оборона прорвана на волне %d" % (run.wave + 1),
		640, 371, 19, accent)
	_center("В строю: %d    ·    На кладбище: %d" % [run.allies.size(), run.graves.size()],
		640, 410, 17, ASH)
