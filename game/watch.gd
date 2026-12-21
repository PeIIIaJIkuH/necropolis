extends Node2D

const Run = preload("res://game/run.gd")
const Art = preload("res://art/crypt_art.gd")
const WatchAudio = preload("res://game/watch_audio.gd")
const HUD = preload("res://game/watch_hud.gd")

const GOLD := Color("#d8ae68")
const BONE := Color("#f0e4c8")
const ASH := Color("#b9acb8")
const TEAL := Color("#82e1ca")
const BLOOD := Color("#f18a7d")
const DARK := Color("#17131f")
const BORDER := Color("#685240")
const CONTACT_SPACING := 36.0
const CONTACT_SPREAD_SPEED := 108.0
const RECOIL_DURATION := 0.65
const RECOIL_SNAP_TIME := 0.48
const RECOIL_VOLLEY_INTERVAL := 5
const ARROW_BLEND_DISTANCE := 160.0
const ARROW_SPREAD_START := Run.ARROW_SPEED * Run.STEP * 2.0
const RITUAL_NAMES: Array[String] = ["Воскресить", "Призвать", "Усилить"]
const RECRUITS: Array[String] = ["sword", "guard", "archer"]

@export_range(0.50, 2.0, 0.01, "suffix:s") var archer_interval: float = 0.98
@export_range(0.65, 1.45, 0.01) var enemy_speed_multiplier: float = 1.0
@export_range(40, 150, 1) var necromancer_health: int = 85

var run := Run.new()
var art := Art.new()
var sound := WatchAudio.new()
var lift := preload("res://game/lift.gd").new()
var hud := HUD.new()
var contact_offsets: Dictionary[int, float] = {}
var _recoil_volley_counts: Dictionary[int, int] = {}
var _recoil_actor_id := 0
var _recoil_started := 0.0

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
var launch_time := -10.0
var rite_time := -10.0
var health_trace := 0.0
var last_health := 0
var held_overlay: Node2D
var primary: Button
var mute: Button
var tabs: Array[Button] = []
var choices: Array[Button] = []
var prev_choice: Button
var next_choice: Button
var rng := RandomNumberGenerator.new()

func _ready() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	held_overlay = Node2D.new()
	held_overlay.z_index = 10
	held_overlay.draw.connect(func() -> void: lift.draw_held(self, held_overlay))
	add_child(held_overlay)
	add_child(sound)
	primary = _button("", Rect2(944, 625, 303, 69), _confirm, true)
	mute = _button("", Rect2(1197, 22, 49, 43), _toggle_sound)
	prev_choice = _button("‹", Rect2(1045, 505, 82, 34), _page_choices.bind(-1))
	next_choice = _button("›", Rect2(1152, 505, 82, 34), _page_choices.bind(1))
	for i in 3:
		tabs.append(_button(RITUAL_NAMES[i], Rect2(354 + 185 * i, 627, 171, 43),
			_select_rite.bind(i)))
	for i in 4:
		choices.append(_button("", Rect2(1045, 212 + 61 * i, 189, 52), _choose_option.bind(i)))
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
	button.add_theme_font_override("font", hud.sans)
	button.add_theme_font_size_override("font_size", 18 if main else 15)
	for color_name: String in ["font_color", "font_hover_color", "font_pressed_color",
			"font_disabled_color", "font_focus_color", "font_hover_pressed_color"]:
		button.add_theme_color_override(color_name, Color.TRANSPARENT)
	for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
	button.pressed.connect(handler)
	add_child(button)
	return button

func _restart() -> void:
	lift.cancel(self)
	launch_time = -10.0
	rite_time = -10.0
	run.max_health = necromancer_health
	run.archer_interval = archer_interval
	run.enemy_speed_scale = enemy_speed_multiplier
	run.reset()
	contact_offsets.clear()
	_reset_recoil()
	effects.clear()
	sound.clear()
	selected = 0
	rite_target = 0
	recruit = ""
	necro_hurt = 0.0
	resolution_time = 0.0
	breached = 0
	wave_health = run.health
	last_health = run.health
	health_trace = run.health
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
			if lift.held_id != 0:
				return
			lift.cancel(self)
			selected = 0
			launch_time = time
			breached = 0
			wave_health = run.health
			run.launch()
			sound.play("start")
		Run.Phase.RITUAL:
			var action: String = ["raise", "recruit", "upgrade"][rite]
			if run.perform_ritual(action, rite_target, recruit):
				rite_time = time
				sound.play("rite")
		Run.Phase.VICTORY, Run.Phase.DEFEAT:
			_restart()
	_sync()

func _sync() -> void:
	var ritual := run.phase == Run.Phase.RITUAL
	mute.tooltip_text = "Включить звук" if sound.muted else "Выключить звук"
	mute.accessibility_name = mute.tooltip_text
	primary.disabled = false
	match run.phase:
		Run.Phase.PLAN:
			primary.text = "Начать волну"
			primary.disabled = lift.held_id != 0
			primary.tooltip_text = "Враги пойдут по отмеченным линиям"
		Run.Phase.BATTLE:
			primary.text = "Идёт бой"
			primary.disabled = true
			primary.tooltip_text = ""
		Run.Phase.RITUAL:
			primary.text = "Свершить обряд"
			primary.disabled = rite_target == 0 if rite != 1 else recruit.is_empty()
			primary.tooltip_text = "Один обряд перед следующей волной"
		Run.Phase.VICTORY, Run.Phase.DEFEAT:
			primary.text = "Новый забег"
			primary.tooltip_text = "Начни с первой волны"
	for i in tabs.size():
		var tab := tabs[i]
		tab.visible = ritual
		tab.disabled = (i == 0 and run.graves.is_empty()) or (i == 2 and run.allies.is_empty())
		tab.text = RITUAL_NAMES[i]
		if i == 0:
			tab.tooltip_text = "Погибших в кладбище: %d" % run.graves.size()
		elif i == 1:
			tab.tooltip_text = "Добавь нового бойца в строй"
		else:
			tab.tooltip_text = "Усиль выбранного бойца"
	for i in choices.size():
		var option := choices[i]
		var grave_index := rite_page * choices.size() + i
		option.visible = ritual and ((rite == 0 and grave_index < run.graves.size()) or (rite == 1 and i < RECRUITS.size()))
		if not option.visible:
			continue
		var kind: String
		if rite == 0:
			var unit := run.graves[grave_index]
			kind = unit.kind
			option.text = "%s №%d%s" % [Run.NAMES[kind], unit.id,
				" +%d" % unit.level if unit.level else ""]
		else:
			kind = RECRUITS[i]
			option.text = Run.NAMES[kind]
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

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT and is_node_ready():
		lift.cancel(self)

func _input(event: InputEvent) -> void:
	if not closing and lift.handle(self, event):
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			selected = 0
		if event.keycode == KEY_M:
			_toggle_sound()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			selected = 0
		elif event.button_index == MOUSE_BUTTON_LEFT and run.phase != Run.Phase.PLAN:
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
	var previous_time := run.elapsed
	run.tick()
	_update_contact_offsets()
	if run.phase == Run.Phase.BATTLE:
		_update_recoil(previous_time)
		return
	_reset_recoil()
	resolution_time = time
	if run.phase == Run.Phase.RITUAL:
		_select_rite(0 if not run.graves.is_empty() else 1)
	if run.phase == Run.Phase.VICTORY:
		sound.play("rite")
	_sync()

func _reset_recoil() -> void:
	_recoil_actor_id = 0
	_recoil_started = 0.0
	_recoil_volley_counts.clear()

func _start_recoil(event: Dictionary) -> void:
	if not event["upgraded_volley_start"]:
		return
	var actor_id: int = event["actor_id"]
	var prior_volleys: int = _recoil_volley_counts.get(actor_id, 0)
	_recoil_volley_counts[actor_id] = prior_volleys + 1
	if _recoil_actor_id != 0 or prior_volleys % RECOIL_VOLLEY_INTERVAL != 0:
		return
	_recoil_actor_id = actor_id
	_recoil_started = run.elapsed
	sound.play("pop")

func _recoil_age(unit: Run.Fighter) -> float:
	if unit.id != _recoil_actor_id or run.phase != Run.Phase.BATTLE:
		return -1.0
	# A fresh windup takes over from the previous shot's recovery.
	if unit.hp <= 0 or (unit.attack > 0.0 and unit.attack < Run.RELEASE):
		return -1.0
	var age := run.elapsed - _recoil_started
	return age if age <= RECOIL_DURATION else -1.0

func _update_recoil(previous_time: float) -> void:
	if _recoil_actor_id == 0:
		return
	var archer := run.find_fighter(run.allies, _recoil_actor_id)
	if archer == null or _recoil_age(archer) < 0.0:
		_recoil_actor_id = 0
		return
	var snap_time := _recoil_started + RECOIL_SNAP_TIME
	if previous_time < snap_time and run.elapsed >= snap_time:
		sound.play("snap")

func _update_contact_offsets() -> void:
	var ranks: Dictionary[int, int] = {}
	var offsets: Dictionary[int, float] = {}
	for enemy in run.enemies:
		var target_x := 0.0
		if enemy.contact_id != 0:
			var rank: int = ranks.get(enemy.contact_id, 0)
			ranks[enemy.contact_id] = rank + 1
			target_x = rank * CONTACT_SPACING
		var offset := move_toward(contact_offsets.get(enemy.id, 0.0), target_x, CONTACT_SPREAD_SPEED * Run.STEP)
		if offset != 0.0:
			offsets[enemy.id] = offset
	contact_offsets = offsets

func _process(delta: float) -> void:
	time += delta
	lift.update(self, delta)
	if run.phase == Run.Phase.PLAN:
		primary.disabled = lift.held_id != 0
	health_trace = move_toward(health_trace, float(run.health), delta * 36)
	held_overlay.queue_redraw()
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
		event["damage"] = last_health - run.health
		last_health = run.health
		sound.play("breach")
	elif kind == "shot":
		sound.play("shot")
		_start_recoil(event)
		return
	else:
		sound.play("death" if event["fatal"] else "hit", event["target_kind"])
		if event["fatal"] and not event["enemy"] and event["target_kind"] == "archer":
			var actor_id: int = event["target_id"]
			_recoil_volley_counts.erase(actor_id)
			if actor_id == _recoil_actor_id:
				_recoil_actor_id = 0
	event["start"] = time
	event["seed"] = rng.randi_range(0, 200)
	effects.append(event)

func _lane_y(lane: int) -> float:
	return 138.0 + 100.0 * lane

func _label(value: String, x: float, y: float, size: int, color: Color = BONE, title: bool = false) -> void:
	hud.text_at(self, value, Vector2(x, y), size, color, title)

func _center(value: String, x: float, y: float, size: int, color: Color = BONE, title: bool = false) -> void:
	hud.text_at(self, value, Vector2(x, y), size, color, title, true)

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
	lift.draw_target(self)
	_draw_forecast()
	art.draw_actor(self, "necromancer", Vector2(90, 385), time, 0.0, necro_hurt)
	var on_field: Array[Run.Fighter] = []
	on_field.append_array(run.allies)
	on_field.append_array(run.enemies)
	on_field.sort_custom(_actor_order)
	var feet_by_id: Dictionary = {}
	for unit in on_field:
		if unit.id == lift.held_id:
			continue
		var feet := _feet(unit)
		feet_by_id[unit.id] = feet
		var moving := run.phase == Run.Phase.BATTLE and unit.moving
		art.draw_actor(self, unit.kind, feet, time + unit.id * 0.23, unit.attack, unit.hurt,
			moving, unit.id, _recoil_age(unit))
	_draw_arrows()
	for unit in on_field:
		if feet_by_id.has(unit.id):
			_draw_health(unit, feet_by_id[unit.id])
	_draw_effects()
	_draw_hud()
	if run.phase == Run.Phase.RITUAL:
		_draw_ritual()
	elif run.phase in [Run.Phase.VICTORY, Run.Phase.DEFEAT]:
		_draw_ending()
	_draw_controls()

func _actor_order(a: Run.Fighter, b: Run.Fighter) -> bool:
	return a.id < b.id if a.lane == b.lane else a.lane < b.lane

func _feet(unit: Run.Fighter) -> Vector2:
	return Vector2(unit.x + contact_offsets.get(unit.id, 0.0), _lane_y(unit.lane) + 31.0)

func _draw_board() -> void:
	var planning := run.phase == Run.Phase.PLAN
	var improving := run.phase == Run.Phase.RITUAL and rite == 2
	if not planning and not improving:
		return
	for lane in Run.LANES:
		_center(str(lane + 1), 155, _lane_y(lane) + 5, 14, GOLD)
		for slot in Run.SLOTS:
			var unit := run.at(lane, slot)
			if improving and unit == null:
				continue
			var x := Run.SLOT_X[slot]
			var y := _lane_y(lane)
			var active := unit != null and unit.id == (selected if planning else rite_target)
			var hovering := lift.held_id == 0 and hover_cell == Vector2i(lane, slot)
			var tint := Color(0.34, 0.72, 0.65, 0.10) if selected > 0 or improving else Color(0.7, 0.6, 0.42, 0.045)
			var edge := Color(0.57, 0.77, 0.68, 0.43) if selected > 0 or improving else Color(0.76, 0.63, 0.42, 0.24)
			if active or hovering:
				edge = GOLD if active else TEAL
				tint = Color(edge, 0.22)
			_frame(Rect2(x - 57, y - 41, 114, 82), tint, edge)
			if active and lift.held_id == 0:
				for offset in [Vector2(-54, -38), Vector2(54, -38), Vector2(-54, 38), Vector2(54, 38)]:
					var corner := Vector2(x, y) + Vector2(offset)
					draw_line(corner, corner - Vector2(signf(offset.x) * 14, 0), HUD.GOLD, 3)
					draw_line(corner, corner - Vector2(0, signf(offset.y) * 12), HUD.GOLD, 3)
				hud.gem(self, Vector2(x, y - 38), HUD.GOLD, true, time)
			elif unit == null and selected > 0:
				_diamond(x, y + 5, 3, edge)

func _draw_forecast() -> void:
	if run.phase != Run.Phase.PLAN:
		return
	var schedule: Array = Run.WAVES[run.wave]
	draw_rect(Rect2(1256, 96, 7, 486), Color("#1a1420"))
	draw_rect(Rect2(1257, 96, 1, 486), Color("#6b533d"))
	draw_rect(Rect2(1261, 96, 1, 486), Color("#382a35"))
	hud.rivet(self, Vector2(1259, 96))
	hud.rivet(self, Vector2(1259, 582))
	for lane in Run.LANES:
		var hounds := 0
		var knights := 0
		var arrivals: Array[String] = []
		for entry: Array in schedule:
			if int(entry[1]) != lane:
				continue
			arrivals.append(String(entry[2]))
			if entry[2] == "hound":
				hounds += 1
			else:
				knights += 1
		var y := _lane_y(lane)
		var total := arrivals.size()
		if total == 0:
			draw_line(Vector2(1206, y), Vector2(1257, y), Color("#665446"))
			_diamond(1206, y, 2, Color("#817061"))
			_label("Тихо", 1161, y + 5, 13, Color("#b5a4a7"))
			continue
		for i in total:
			var x := 975.0 - (total - 1 - i) * 87.0
			art.draw_actor(self, arrivals[i], Vector2(x, y + 31), time + i * 0.31, 0.0, 0.0)
		var defended := false
		for slot in Run.SLOTS:
			defended = defended or run.at(lane, slot) != null
		var hue := HUD.GOLD if defended else HUD.BLOOD
		var rim := hue.darkened(0.49)
		draw_rect(Rect2(1237, y - 4, 23, 8), Color("#221821"))
		draw_rect(Rect2(1237, y - 4, 21, 1), rim)
		hud.plate(self, Rect2(1046, y - 30, 198, 60), Color("#29212b"), rim, 10, 0.72)
		hud.rivet(self, Vector2(1056, y), rim)
		hud.rivet(self, Vector2(1235, y), rim)
		var line_y := y - 5 if hounds > 0 and knights > 0 else y + 5
		if hounds > 0:
			hud.icon(self, "hound", Vector2(1076, line_y - 5), hue)
			_label("%d × Гончая" % hounds, 1091, line_y, 15)
			line_y += 20
		if knights > 0:
			hud.icon(self, "guard", Vector2(1076, line_y - 5), hue)
			_label("%d × Рыцарь" % knights, 1091, line_y, 15)
		if not defended:
			var damage := hounds * int(Run.STATS["hound"][5]) + knights * int(Run.STATS["knight"][5])
			hud.facet(self, Rect2(1188, y - 20, 40, 40), 6, Color("#3a2129"))
			hud.icon(self, "heart", Vector2(1208, y - 8), hue, 1)
			_center("−%d" % damage, 1208, y + 13, 14, hue)

func _draw_arrows() -> void:
	for arrow in run.arrows:
		if arrow.delay >= 0.0:
			continue
		var tip := _arrow_tip(arrow)
		var tail := tip - Vector2(48.0, 0.0)
		draw_line(tail, tip, Color(TEAL, 0.2), 7.0, true)
		draw_line(tip - Vector2(29.0, 0.0), tip, TEAL, 2.0, true)
		draw_line(tip - Vector2(8.0, -3.0), tip, BONE, 2.0, true)
		draw_line(tip - Vector2(8.0, 3.0), tip, BONE, 2.0, true)

func _arrow_tip(arrow: Run.Arrow) -> Vector2:
	var feet := Vector2(arrow.shooter_x, _lane_y(arrow.lane) + 31.0)
	var release_tip := art.arrow_release_tip(feet)
	var start_x := arrow.shooter_x + Run.ARROW_SPAWN_OFFSET
	var distance := arrow.x - start_x
	var alignment := smoothstep(0.0, ARROW_BLEND_DISTANCE, distance)
	var spread := smoothstep(ARROW_SPREAD_START, ARROW_BLEND_DISTANCE, distance)
	return Vector2(lerpf(release_tip.x + distance, arrow.x, alignment),
		release_tip.y + arrow.offset * spread)

func _draw_health(unit: Run.Fighter, feet: Vector2) -> void:
	var ally := unit.slot >= 0
	var width := 45.0 if ally else 35.0
	var y := feet.y + 2.0
	draw_rect(Rect2(feet.x - width * 0.5 - 1, y - 1, width + 2, 5), DARK)
	draw_rect(Rect2(feet.x - width * 0.5, y, width, 3), Color("#564252"))
	draw_rect(Rect2(feet.x - width * 0.5, y, width * float(unit.hp) / unit.max_hp, 3),
		TEAL if ally else BLOOD)
	if ally and run.phase != Run.Phase.BATTLE:
		_center("%s%s" % [Run.NAMES[unit.kind], " +%d" % unit.level if unit.level else ""],
			feet.x, y + 20, 14, TEAL if unit.level else BONE)
	elif ally and unit.level:
		_diamond(feet.x + 29, y + 2, 4, TEAL)

func _draw_effects() -> void:
	var launch_age := time - launch_time
	if run.phase == Run.Phase.BATTLE and launch_age < 0.85:
		var alpha := 1.0 - launch_age / 0.85
		var attack_lanes: Dictionary = {}
		for entry: Array in Run.WAVES[run.wave]:
			attack_lanes[int(entry[1])] = true
		for lane: int in attack_lanes:
			var p := Vector2(1256 - launch_age * 145, _lane_y(lane))
			hud.glow(self, p, 39, GOLD, alpha)
			for i in 3:
				var offset := Vector2(i * 10, 0)
				draw_line(p + Vector2(9, -11) + offset, p + offset, Color(GOLD, alpha * 0.58), 2)
				draw_line(p + offset, p + Vector2(9, 11) + offset, Color(GOLD, alpha * 0.58), 2)
	var rite_age := time - rite_time
	if rite_age < 0.75:
		var p := Vector2(90, 347)
		hud.glow(self, p, 70, TEAL, 1.0 - rite_age / 0.75)
		draw_arc(p, 20 + rite_age * 72, 0, TAU, 24, Color(TEAL, 0.65 - rite_age * 0.84), 2)
	var damage_labels: Array[Rect2] = []
	for index in range(effects.size() - 1, -1, -1):
		var effect := effects[index]
		var age := time - float(effect["start"])
		var breach: bool = effect["kind"] == "breach"
		var p := Vector2(float(effect["x"]), 323.0 if breach else _lane_y(int(effect["lane"])))
		var color := BLOOD if breach or not effect.get("enemy", false) else GOLD
		var flash := maxf(0, 1.0 - age * 4.7)
		hud.glow(self, p, 38 if breach else 21, color, flash * 1.55)
		for i in 8:
			var angle := i * TAU / 8.0 + float(effect["seed"])
			var d := Vector2.from_angle(angle)
			var particle := (p + d * age * (60.0 + 14.0 * i) + Vector2(0, age * age * 77)).floor()
			var alpha := maxf(0.0, 1.0 - age * 2.7)
			draw_rect(Rect2(particle, Vector2(5, 2) if i % 2 == 0 else Vector2(2, 4)), Color(color, alpha))
		var label_x: float = p.x + (27 if breach else (float(effect["seed"]) - 100) * 0.23)
		var font_size := 23 if breach else 16
		var value := "−%d" % effect["damage"]
		var width := hud.sans.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x + 6
		for shift: int in [0, -18, 18]:
			var baseline := maxf(p.y - 25 - age * 30 + shift, 103)
			var bounds := Rect2(label_x - width * 0.5, baseline - font_size, width, font_size + 3)
			if damage_labels.any(func(box: Rect2) -> bool: return box.intersects(bounds)):
				continue
			damage_labels.append(bounds)
			var fade := 1.0 - age / 0.75
			_center(value, label_x + 1, baseline + 1, font_size, Color(DARK, fade))
			_center(value, label_x, baseline, font_size, Color(color, fade))
			break
		if breach:
			draw_arc(p, 24 + age * 90, 0.0, TAU, 24, Color(BLOOD, maxf(0.0, 0.8 - age)), 2.0)

func _draw_hud() -> void:
	draw_rect(Rect2(0, 0, 1280, 83), Color("#0d0b13"))
	draw_rect(Rect2(0, 606, 1280, 114), Color("#0d0b13"))
	draw_rect(Rect2(0, 79, 1280, 2), Color("#59402f"))
	draw_rect(Rect2(0, 607, 1280, 2), Color("#725034"))
	hud.plate(self, Rect2(10, 5, 1260, 71), Color("#251e29"), HUD.BRASS, 16, 0.74)
	hud.plate(self, Rect2(10, 613, 1260, 98), Color("#29212b"), HUD.BRASS, 17, 0.80)
	for p in [Vector2(22, 41), Vector2(1258, 41), Vector2(23, 663), Vector2(1257, 663)]:
		hud.rivet(self, p)
	hud.medallion(self, Vector2(59, 40), "skull", BONE, 25)
	_label("Костяной дозор", 96, 51, 36, BONE, true)
	_draw_wave_header()
	_draw_health_header()
	_draw_console()

func _draw_wave_header() -> void:
	var first_gem_x := 452
	var gem_spacing := 37
	hud.plate(self, Rect2(424, 13, 434, 55), Color("#201a25"), Color("#624934"), 13, 0.72)
	draw_rect(Rect2(first_gem_x, 39, (Run.WAVES.size() - 1) * gem_spacing, 3), Color("#6d4c33"))
	for i in Run.WAVES.size():
		var hue := TEAL if i < run.wave else (HUD.GOLD if i == run.wave else Color("#4c394f"))
		hud.gem(self, Vector2(first_gem_x + i * gem_spacing, 40), hue, i == run.wave, time)
	_label("ВОЛНА  %d / %d" % [run.wave + 1, Run.WAVES.size()], 603, 33, 12, GOLD)
	_label(Run.WAVE_NAMES[run.wave], 602, 55, 24, BONE, true)

func _draw_health_header() -> void:
	var hue := BLOOD if run.health <= run.max_health / 3.0 else TEAL
	hud.icon(self, "heart", Vector2(919, 30), hue, 2)
	_label("Некромант", 936, 34, 14, BONE)
	var value := "%d / %d" % [run.health, run.max_health]
	var width := hud.sans.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	_label(value, 1169 - width, 35, 17, hue)
	var box := Rect2(908, 42, 270, 19)
	hud.plate(self, box, Color("#211925"), Color("#92714f"), 7)
	var lumen := Rect2(916, 47, 254, 9)
	var amount := floorf(lumen.size.x * run.health / run.max_health)
	var trace := floorf(lumen.size.x * health_trace / run.max_health)
	draw_rect(lumen, Color("#110e18"))
	if trace > amount:
		draw_rect(Rect2(lumen.position, Vector2(trace, 9)), Color("#a4534e"))
	if amount > 0:
		draw_rect(Rect2(lumen.position, Vector2(amount, 9)), hue.darkened(0.55))
		draw_rect(Rect2(lumen.position, Vector2(amount, 5)), hue.darkened(0.19))
		draw_rect(Rect2(lumen.position + Vector2(0, 1), Vector2(amount, 2)), hue.lightened(0.35))
		hud.glow(self, lumen.position + Vector2(amount, 4), 20, hue, 0.8)
	if necro_hurt > 0:
		hud.facet(self, box.grow(3), 8, Color(BLOOD, necro_hurt * 0.39))
		hud.glow(self, box.get_center(), 53, BLOOD, necro_hurt * 2.0)

func _draw_console() -> void:
	var heading := ""
	var detail := ""
	var instruction := ""
	var subtext := ""
	var glyph := "grid"
	match run.phase:
		Run.Phase.PLAN:
			heading = "Расстановка"
			detail = "Перетащи бойца или нажми на него"
			instruction = "Враги идут по отмеченным линиям"
			subtext = "Сердце на пластине показывает урон от прорыва"
			var unit := run.find_fighter(run.allies, lift.held_id if lift.held_id != 0 else selected)
			if unit != null:
				glyph = "hand"
				detail = "%s №%d" % [Run.NAMES[unit.kind], unit.id]
				instruction = "Отпусти бойца на клетке" if lift.held_id != 0 else "Выбери клетку"
				subtext = "На занятой клетке бойцы поменяются местами · Esc — отмена"
		Run.Phase.BATTLE:
			glyph = "guard"
			heading = "Оборона"
			detail = "Прорывов через строй: %d" % breached
			instruction = "Волна началась"
			if time - launch_time < 1.8:
				subtext = Run.WAVE_NAMES[run.wave]
			elif breached > 0:
				instruction = "Потеряно здоровья: %d" % (wave_health - run.health)
			else:
				instruction = ""
		Run.Phase.RITUAL:
			glyph = "raise"
			heading = "Один обряд"
			detail = "Кладбище: %d  ·  Строй исцелён" % run.graves.size()
			subtext = ["Верни погибшего с его улучшениями.", "Призови нового бойца в строй.",
				"Выбери бойца на поле. Он получит +16 здоровья и +5 урона."][rite]
		_:
			glyph = "skull"
			heading = "Дозор окончен"
			detail = "Прорывов в этой волне: %d" % breached
	hud.medallion(self, Vector2(57, 662), glyph, HUD.GOLD, 21)
	_label(heading, 89, 655, 30, HUD.GOLD, true)
	_label(detail, 90, 678, 14, BONE)
	var divider := 330 if run.phase == Run.Phase.RITUAL else 403
	draw_rect(Rect2(divider, 633, 1, 56), Color("#120e17"))
	draw_rect(Rect2(divider + 1, 634, 1, 54), Color("#785639"))
	_diamond(divider + 1, 661, 3, HUD.BRASS)
	if not instruction.is_empty():
		_label(instruction, 434, 654, 17, HUD.GOLD if necro_hurt == 0 else HUD.BLOOD)
	if not subtext.is_empty():
		_label(subtext, 357 if run.phase == Run.Phase.RITUAL else 435,
			691 if run.phase == Run.Phase.RITUAL else 679, 14, ASH)

func _draw_controls() -> void:
	hud.control(self, mute, "silent" if sound.muted else "speaker", time)
	hud.control(self, primary, "guard" if run.phase == Run.Phase.BATTLE else "flame", time, true)
	var emblems := ["raise", "flame", "sword"]
	for i in tabs.size():
		hud.control(self, tabs[i], emblems[i], time, false, i == rite)
	var unit_icons := {"sword": "sword", "guard": "guard", "archer": "archer"}
	for i in choices.size():
		if not choices[i].visible:
			continue
		var kind: String
		var active: bool
		if rite == 0:
			var unit := run.graves[rite_page * choices.size() + i]
			kind = unit.kind
			active = rite_target == unit.id
		else:
			kind = RECRUITS[i]
			active = recruit == kind
		hud.control(self, choices[i], unit_icons[kind], time, false, active)
	hud.control(self, prev_choice, "", time)
	hud.control(self, next_choice, "", time)

func _draw_ritual() -> void:
	hud.plate(self, Rect2(1019, 117, 239, 437), Color("#29212e"), HUD.BRASS, 16, 0.86)
	for p in [Vector2(1033, 132), Vector2(1244, 132), Vector2(1033, 540), Vector2(1244, 540)]:
		hud.rivet(self, p)
	var title: String = ["Кладбище", "Призыв", "Усиление"][rite]
	_center(title, 1138, 161, 28, BONE, true)
	draw_line(Vector2(1050, 176), Vector2(1227, 176), BORDER)
	hud.gem(self, Vector2(1138, 176), HUD.GOLD, false, time)
	if rite == 0:
		_center("Выбери, кого вернуть", 1138, 197, 15, ASH)
		var chosen := run.find_fighter(run.graves, rite_target)
		if chosen != null:
			_center("Все улучшения сохранятся", 1138, 480, 14, TEAL)
			_center("Встанет на линию %d" % (run.ritual_slot().x + 1), 1138, 498, 14, ASH)
	elif rite == 1:
		_center("Выбери, кого призвать", 1138, 197, 15, ASH)
		if not recruit.is_empty():
			_center("Встанет на линию %d" % (run.ritual_slot().x + 1), 1138, 443, 14, TEAL)
			if recruit == "archer":
				_center("Стреляет вдоль ряда", 1138, 468, 14, ASH)
			elif recruit == "guard":
				_center("144 здоровья", 1138, 468, 14, ASH)
			else:
				_center("27 урона в ближнем бою", 1138, 468, 14, ASH)
	else:
		_center("Укажи бойца на поле", 1138, 209, 15, ASH)
		var unit := run.find_fighter(run.allies, rite_target)
		if unit != null:
			_center("%s №%d" % [Run.NAMES[unit.kind], unit.id], 1138, 257, 18, TEAL)
		_center("+16 здоровья", 1138, 302, 16)
		_center("+5 урона", 1138, 331, 16)
		if unit == null or unit.kind == "archer":
			_center("Двойной выстрел", 1138, 402, 17, GOLD)
			_center("Первое усиление лучника", 1138, 430, 14, ASH)
	if run.health < wave_health:
		_center("Потеряно здоровья: %d" % (wave_health - run.health), 1138, 573, 15, BLOOD)

func _draw_ending() -> void:
	var win := run.phase == Run.Phase.VICTORY
	var alpha := clampf((time - resolution_time) * 3.0 + 0.25, 0.25, 1.0)
	var accent := TEAL if win else BLOOD
	draw_rect(Rect2(0, 83, 1280, 523), Color(0.06, 0.04, 0.08, 0.66 * alpha))
	hud.plate(self, Rect2(397, 208, 486, 253), Color("#2b2231"), HUD.BRASS, 20, 0.91)
	for p in [Vector2(415, 225), Vector2(865, 225), Vector2(415, 444), Vector2(865, 444)]:
		hud.rivet(self, p)
	hud.glow(self, Vector2(640, 264), 62, accent, 0.8 + alpha)
	hud.medallion(self, Vector2(640, 263), "guard" if win else "skull", accent, 29)
	for side in [-1, 1]:
		draw_line(Vector2(640 + side * 45, 263), Vector2(640 + side * 124, 263), HUD.BRASS)
		hud.gem(self, Vector2(640 + side * 130, 263), accent, win, time)
	_center("Дозор устоял" if win else "Некромант пал", 640, 336, 42, BONE, true)
	_center("Все четыре волны отражены" if win else "Оборона прорвана на волне %d" % (run.wave + 1),
		640, 371, 19, accent)
	_center("В строю: %d    ·    На кладбище: %d" % [run.allies.size(), run.graves.size()],
		640, 410, 17, ASH)
