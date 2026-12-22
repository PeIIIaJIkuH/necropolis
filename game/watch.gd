extends Node2D

const Run = preload("res://game/run.gd")
const Art = preload("res://art/crypt_art.gd")
const WatchAudio = preload("res://game/watch_audio.gd")
const Mixer = preload("res://game/watch_mixer.gd")
const HUD = preload("res://game/watch_hud.gd")
const Tooltip = preload("res://game/watch_tooltip.gd")
const Camp = preload("res://game/watch_camp.gd")
const Intel = preload("res://game/watch_intel.gd")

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
@export_range(0.50, 2.0, 0.01, "suffix:s") var archer_interval: float = 0.98
@export_range(0.65, 1.45, 0.01) var enemy_speed_multiplier: float = 1.0
@export_range(40, 150, 1) var necromancer_health: int = 85
@export var run_seed: int = -1

var run := Run.new()
var art := Art.new()
var sound := WatchAudio.new()
var mixer: Mixer
var lift := preload("res://game/lift.gd").new()
var hud := HUD.new()
var tooltip: Tooltip
var camp := Camp.new()
var intel := Intel.new()
var contact_offsets: Dictionary[int, float] = {}
var _recoil_volley_counts: Dictionary[int, int] = {}
var _recoil_actor_id := 0
var _recoil_started := 0.0

var time: float = 0.0
var selected: int = 0
var hover_cell := Vector2i(-1, -1)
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
var camp_button: Button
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
	camp_button = _button("В лагерь", Rect2(738, 637, 189, 45), _open_camp)
	camp.setup(self)
	intel.setup(self)
	tooltip = Tooltip.new()
	add_child(tooltip)
	mixer = Mixer.new()
	mixer.setup(self)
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
	var button := Tooltip.TargetButton.new()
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
	tooltip.forget()
	lift.cancel(self)
	launch_time = -10.0
	rite_time = -10.0
	run.max_health = necromancer_health
	run.archer_interval = archer_interval
	run.enemy_speed_scale = enemy_speed_multiplier
	run.reset(run_seed)
	contact_offsets.clear()
	_reset_recoil()
	effects.clear()
	sound.clear()
	selected = 0
	camp.open(run)
	intel.reset()
	necro_hurt = 0.0
	resolution_time = 0.0
	breached = 0
	wave_health = run.health
	last_health = run.health
	health_trace = run.health
	_sync()

func _toggle_sound() -> void:
	sound.toggle()
	mixer.queue_redraw()
	_sync()

func _open_camp() -> void:
	if lift.held_id == 0 and run.open_camp():
		lift.cancel(self)
		selected = 0
		camp.open(run)
		sound.play("move")
		_sync()

func _confirm() -> void:
	match run.phase:
		Run.Phase.PLAN:
			if lift.held_id != 0 or not run.launch():
				return
			lift.cancel(self)
			selected = 0
			intel.reset()
			launch_time = time
			breached = 0
			wave_health = run.health
			last_health = run.health
			sound.play("start")
		Run.Phase.RITUAL:
			if not camp.required(run) and run.finish_ritual():
				sound.play("move")
		Run.Phase.VICTORY, Run.Phase.DEFEAT:
			_restart()
	_sync()

func _sync() -> void:
	mute.tooltip_text = "Включить звук" if sound.muted else "Выключить звук"
	mute.accessibility_name = mute.tooltip_text
	mute.tooltip_text += "\nПКМ — громкость"
	primary.disabled = false
	match run.phase:
		Run.Phase.PLAN:
			primary.text = "Начать волну"
			primary.disabled = lift.held_id != 0
			primary.tooltip_text = "Враги пойдут по отмеченным линиям"
		Run.Phase.BATTLE:
			primary.text = "Идёт бой"
			primary.disabled = true
			primary.tooltip_text = "Расстановка и лагерь снова доступны после боя."
		Run.Phase.RITUAL:
			primary.text = "К расстановке"
			primary.disabled = camp.required(run)
			primary.tooltip_text = camp.leave_hint(run)
		Run.Phase.VICTORY, Run.Phase.DEFEAT:
			primary.text = "Новый забег"
			primary.tooltip_text = "Начни с первой волны"
	camp_button.visible = run.phase == Run.Phase.PLAN and run.wave > 0
	camp_button.disabled = lift.held_id != 0
	camp_button.tooltip_text = "Вернись к обрядам%s." % (" и торговцу" if not run.shop.is_empty() else "")
	camp.sync(run)
	intel.sync(self)
	queue_redraw()

func _notification(what: int) -> void:
	if not is_node_ready():
		return
	if what in [NOTIFICATION_WM_MOUSE_EXIT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		tooltip.forget()
	if what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		lift.cancel(self)

func _input(event: InputEvent) -> void:
	if not closing and not mixer.is_open() and (tooltip.handle(event) or lift.handle(self, event)):
		get_viewport().set_input_as_handled()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			tooltip.forget()
			selected = 0
			intel.reset()
		if event.keycode == KEY_M:
			_toggle_sound()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			selected = 0
		elif event.button_index == MOUSE_BUTTON_LEFT and run.phase != Run.Phase.PLAN:
			_click(_cell(make_input_local(event).position))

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
	intel.inspected_id = unit.id if unit != null else 0
	if run.phase == Run.Phase.RITUAL and unit != null:
		camp.select_target(self, unit.id)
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
		camp.open(run)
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
	intel.update_inspection(self)
	if lift.held_id == 0 and not mixer.is_open():
		tooltip.update_hover(delta)
	else:
		tooltip.forget()
	necro_hurt = maxf(0.0, necro_hurt - delta * 2.5)
	for i in range(effects.size() - 1, -1, -1):
		if time - float(effects[i]["start"]) > 0.75:
			effects.remove_at(i)
	queue_redraw()

func _battle_event(event: Dictionary) -> void:
	event = event.duplicate()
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
	intel.draw_forecast(self)
	intel.draw_warning(self)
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
	intel.draw_boss(self)
	if run.phase == Run.Phase.RITUAL:
		camp.draw(self)
	elif run.phase in [Run.Phase.VICTORY, Run.Phase.DEFEAT]:
		_draw_ending()
	_draw_controls()
	intel.draw_inspection(self)

func _actor_order(a: Run.Fighter, b: Run.Fighter) -> bool:
	return a.id < b.id if a.lane == b.lane else a.lane < b.lane

func _feet(unit: Run.Fighter) -> Vector2:
	return Vector2(unit.x + contact_offsets.get(unit.id, 0.0),
		369.0 if unit.kind == "giant" else _lane_y(unit.lane) + 31.0)

func _draw_board() -> void:
	var planning := run.phase == Run.Phase.PLAN
	var improving := run.phase == Run.Phase.RITUAL and camp.wants_target(run)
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
			var active := unit != null and unit.id == (selected if planning else camp.target)
			var hovering := lift.held_id == 0 and hover_cell == Vector2i(lane, slot)
			var tint := Color(0.34, 0.72, 0.65, 0.10) if selected > 0 or improving else Color(0.7, 0.6, 0.42, 0.045)
			var edge := Color(0.57, 0.77, 0.68, 0.43) if selected > 0 or improving else Color(0.76, 0.63, 0.42, 0.24)
			if improving and not camp.accepts(run, unit.id):
				tint = Color(BLOOD, 0.08)
				edge = Color(BLOOD, 0.45)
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
	if unit.kind in ["giant", "elder"]:
		return
	var ally := unit.slot >= 0
	var width := 45.0 if ally else 35.0
	var y := feet.y + 2.0
	draw_rect(Rect2(feet.x - width * 0.5 - 1, y - 1, width + 2, 5), DARK)
	draw_rect(Rect2(feet.x - width * 0.5, y, width, 3), Color("#564252"))
	draw_rect(Rect2(feet.x - width * 0.5, y, width * float(unit.hp) / unit.max_hp, 3),
		TEAL if ally else BLOOD)
	if ally and run.phase != Run.Phase.BATTLE:
		_center("%s%s" % [Run.NAMES[unit.kind], " +%d" % unit.level if unit.level else ""],
			feet.x, y + 20, 14, GOLD if unit.rare else (TEAL if unit.level else BONE))
	if unit.rare:
		_diamond(feet.x - width * 0.5 - 9, y + 2, 5, GOLD)
	if unit.poison > 0:
		hud.icon(self, "poison", feet + Vector2(-12, -65), Color("#b9e780"), 2)
	if unit.stun > 0:
		hud.icon(self, "stun", feet + Vector2(12, -65), GOLD, 2)

func _draw_effects() -> void:
	var launch_age := time - launch_time
	if run.phase == Run.Phase.BATTLE and launch_age < 0.85:
		var alpha := 1.0 - launch_age / 0.85
		var attack_lanes: Dictionary = {}
		for entry: Array in run.waves[run.wave]:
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
	var first_gem_x := 435
	var gem_spacing := 21
	hud.plate(self, Rect2(416, 13, 388, 55), Color("#201a25"), Color("#624934"), 13, 0.72)
	draw_rect(Rect2(first_gem_x, 38, (run.waves.size() - 1) * gem_spacing, 3), Color("#6d4c33"))
	for i in run.waves.size():
		var x := first_gem_x + i * gem_spacing
		var hue := TEAL if i < run.wave else (HUD.GOLD if i == run.wave else Color("#5e4560"))
		if run.phase == Run.Phase.VICTORY:
			hue = TEAL
		hud.gem(self, Vector2(x, 39), hue, i == run.wave, time)
		if i + 1 in Run.SHOP_AFTER:
			_diamond(x, 56, 3, GOLD)
	_center("ВОЛНА %d / %d" % [run.wave + 1, run.waves.size()], 696, 32, 12, GOLD)
	_center(Run.WAVE_NAMES[run.wave], 696, 54, 16, BONE, true)

func _draw_health_header() -> void:
	var hue := BLOOD if run.health <= run.max_health / 3.0 else TEAL
	hud.icon(self, "heart", Vector2(977, 30), hue, 2)
	_label("Некромант", 991, 34, 14, BONE)
	var value := "%d / %d" % [run.health, run.max_health]
	var width := hud.sans.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	_label(value, 1177 - width, 35, 17, hue)
	var box := Rect2(966, 42, 215, 19)
	hud.plate(self, box, Color("#211925"), Color("#92714f"), 7)
	var lumen := Rect2(974, 47, 199, 9)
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
	var glyph := "grid"
	var heading := "Расстановка"
	var detail := "Перетащи бойца или выбери клетки"
	var instruction := "Наведи на прогноз, чтобы увидеть очередь."
	var note := "Сердце показывает урон от прорыва."
	match run.phase:
		Run.Phase.PLAN:
			if lift.held_id != 0 or selected != 0:
				glyph = "hand"
				instruction = "Отпусти бойца на клетке" if lift.held_id != 0 else "Выбери клетку"
				note = "Занятая клетка меняет бойцов местами."
		Run.Phase.BATTLE:
			glyph = "guard"
			heading = "Оборона"
			detail = "Прорывов через строй · %d" % breached
			instruction = "Потеряно здоровья · %d" % (wave_health - run.health) if breached else ""
			note = ""
		Run.Phase.RITUAL:
			glyph = "raise"
			heading = "Перед волной %d" % (run.wave + 1)
			detail = "%s · Кладбище %d" % ["Строй погиб" if run.allies.is_empty() else "Строй исцелён", run.graves.size()]
			instruction = camp.leave_hint(run)
			note = "Торговец в лагере." if not run.shop.is_empty() else "Торговец приходит после волн 2, 5 и 7."
		_:
			glyph = "skull"
			heading = "Дозор окончен"
			detail = "Акт «Недовольные соседи»"
			instruction = ""
			note = ""
	hud.medallion(self, Vector2(57, 662), glyph, HUD.GOLD, 21)
	_label(heading, 89, 655, 29, HUD.GOLD, true)
	_label(detail, 90, 678, 14, BONE)
	var divider := 387
	draw_line(Vector2(divider, 633), Vector2(divider, 689), BORDER)
	_diamond(divider, 662, 3, HUD.BRASS)
	var width := 317 if camp_button.visible else 518
	hud.paragraph(self, instruction, Rect2(407, 638, width, 36), 14, GOLD, 13)
	hud.paragraph(self, note, Rect2(407, 674, width, 31), 13, ASH)

func _draw_controls() -> void:
	hud.control(self, mute, "silent" if sound.muted else "speaker", time)
	hud.control(self, primary, "guard" if run.phase == Run.Phase.BATTLE else "flame", time, true)
	hud.control(self, camp_button, "raise", time)
	intel.draw_controls(self)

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
	_center("Все восемь волн отражены" if win else "Оборона прорвана на волне %d" % (run.wave + 1),
		640, 371, 19, accent)
	_center("В строю: %d    ·    На кладбище: %d" % [run.allies.size(), run.graves.size()],
		640, 410, 17, ASH)

	_center("Номер забега · %d" % run.seed_value, 640, 438, 13, ASH)
