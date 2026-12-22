extends RefCounted

const Run = preload("res://game/run.gd")
const HUD = preload("res://game/watch_hud.gd")
const Tooltip = preload("res://game/watch_tooltip.gd")
const FORECAST_X := 1019
const CAMP_X := 582
const GIANT_SUMMARY := "Общая цель для всех линий. Броня гасит 60% урона стрел."
const RELIC_TEXT_WIDTH := 593.0
const RELIC_TEXT_HEIGHT := 44.0
const RELIC_ROW_HEIGHT := 67
const INTEL_X := 576
const INTEL_WIDTH := 677
const ARMOR_HINT := "Броня гасит 60% урона стрел. Яд и удары наносят полный урон."
const GIANT_HINT := "Одна цель на все пять линий. Бьёт по красному ряду. Потеряв половину здоровья, бьёт чаще. Прорыв смертелен."
const ELDER_HINT := "Сначала посылает подкрепление. Таймер покажет, когда он сам выйдет на поле. Прорыв смертелен."

var boss: Button
var relics: Button
var overlay: Control
var lanes: Array[Control] = []
var panel := ""
var inspected_id := 0
var gift_hints: Array[Control] = []
var relic_hints: Array[Control] = []

func setup(view) -> void:
	boss = view._button("", Rect2(811, 12, 144, 28), _toggle.bind(view, "boss"))
	relics = view._button("", Rect2(811, 42, 144, 28), _toggle.bind(view, "relics"))
	for lane in Run.LANES:
		var hint := Tooltip.TargetZone.new()
		hint.mouse_filter = Control.MOUSE_FILTER_STOP
		view.add_child(hint)
		lanes.append(hint)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.hide()
	view.add_child(overlay)
	for key in Run.GIFTS:
		gift_hints.append(_tooltip_zone(view))
	for key in Run.RELICS:
		relic_hints.append(_tooltip_zone(view))

func _tooltip_zone(view) -> Control:
	var hint := Tooltip.TargetZone.new()
	hint.mouse_filter = Control.MOUSE_FILTER_STOP
	hint.hide()
	view.add_child(hint)
	return hint

func reset() -> void:
	panel = ""
	inspected_id = 0
	for hint in relic_hints:
		hint.hide()
	if overlay != null:
		overlay.hide()

func _toggle(view, value: String) -> void:
	panel = "" if panel == value else value
	view._sync()

func _hint(run: Run) -> String:
	return GIANT_HINT if run.boss_kind == "giant" else ELDER_HINT

func _forecast_visible(run: Run) -> bool:
	return run.phase in [Run.Phase.PLAN, Run.Phase.RITUAL]

func _arrivals(run: Run, lane: int) -> Array:
	return run.waves[run.wave].filter(func(entry: Array) -> bool: return int(entry[1]) == lane)

func _giant_forecast(run: Run) -> bool:
	return run.boss_kind == "giant" and run.wave == run.waves.size() - 1

func giant_card(compact: bool) -> Rect2:
	return Rect2(CAMP_X, 469, 246, 126) if compact else Rect2(FORECAST_X, 294, 232, 126)

func giant_text_area(compact: bool) -> Rect2:
	var card := giant_card(compact)
	return Rect2(card.position + Vector2(13, 40), card.size - Vector2(26, 51))

func sync(view) -> void:
	var run: Run = view.run
	boss.text = "Босс · %s" % Run.NAMES[run.boss_kind]
	boss.tooltip_text = "%s\n\n%s" % [_hint(run), ARMOR_HINT]
	Tooltip.title(boss, Run.NAMES[run.boss_kind])
	relics.text = "Реликвии · %d" % run.relics.size()
	relics.tooltip_text = "Эффекты собранных реликвий"
	var compact := run.phase == Run.Phase.RITUAL
	for lane in lanes.size():
		var hint := lanes[lane]
		hint.visible = _forecast_visible(run) and (not _giant_forecast(run) or lane == 2)
		if not hint.visible:
			continue
		hint.position = Vector2(CAMP_X if compact else FORECAST_X, view._lane_y(lane) - 36)
		hint.size = Vector2(246 if compact else 232, 73)
		if _giant_forecast(run):
			var card := giant_card(compact)
			hint.position = card.position
			hint.size = card.size
			hint.tooltip_text = boss.tooltip_text
			Tooltip.title(hint, Run.NAMES["giant"])
			continue
		var rows: Array[String] = []
		var armored := false
		for entry: Array in _arrivals(run, lane):
			var has_armor: bool = entry[2] in Run.ARMORED
			armored = armored or has_armor
			rows.append("%.2f с · %s%s" % [entry[0], Run.NAMES[entry[2]], " · броня" if has_armor else ""])
		Tooltip.title(hint, "Линия %d" % (lane + 1))
		hint.tooltip_text = "\n".join(rows) if not rows.is_empty() else "В этой волне линия свободна."
		if armored:
			hint.tooltip_text += "\n\n" + ARMOR_HINT
	overlay.visible = not panel.is_empty()
	overlay.position = Vector2(INTEL_X, 87)
	overlay.size = Vector2(INTEL_WIDTH, _panel_height(run))
	for i in relic_hints.size():
		var hint := relic_hints[i]
		hint.visible = panel == "relics" and i < run.relics.size()
		if hint.visible:
			var relic: Dictionary = Run.RELICS[run.relics[i]]
			hint.position = Vector2(INTEL_X + 18, 130 + i * RELIC_ROW_HEIGHT)
			hint.size = Vector2(INTEL_WIDTH - 36, RELIC_ROW_HEIGHT - 1)
			Tooltip.title(hint, relic["name"])
			hint.tooltip_text = relic["desc"]

func draw_controls(view) -> void:
	view.hud.control(view, boss, "", view.time, false, panel == "boss")
	view.hud.control(view, relics, "", view.time, false, panel == "relics")
	if view.run.phase != Run.Phase.RITUAL:
		view.hud.plate(view, Rect2(24, 546, 126, 40), Color("#251e29"), HUD.BRASS, 9, 0.72)
		view.hud.icon(view, "flame", Vector2(43, 566), HUD.TEAL)
		view._label("Души · %d" % view.run.souls, 57, 571, 15, HUD.TEAL)

func draw_forecast(view) -> void:
	var run: Run = view.run
	if not _forecast_visible(run):
		return
	var compact := run.phase == Run.Phase.RITUAL
	var hud: HUD = view.hud
	var x := CAMP_X if compact else FORECAST_X
	var width := 246 if compact else 232
	if _giant_forecast(run):
		var card := giant_card(compact)
		var top := card.position.y
		view.art.draw_actor(view, "giant", Vector2(675 if compact else 780, 369), view.time, 0.0, 0.0)
		hud.plate(view, card, Color("#29212b"), HUD.BLOOD.darkened(0.43), 10, 0.60)
		hud.icon(view, "guard", Vector2(x + 23, top + 25), HUD.TEAL)
		view._label("Великан · 5 линий", x + 39, top + 30, 19, HUD.GOLD, true)
		hud.paragraph(view, GIANT_SUMMARY, giant_text_area(compact), 15, HUD.BONE)
		return
	for lane in Run.LANES:
		var arrivals := _arrivals(run, lane)
		var y: float = view._lane_y(lane)
		if arrivals.is_empty():
			view._label("Линия %d · тихо" % (lane + 1), x + 15, y + 5, 13, HUD.ASH)
			continue
		var defended := false
		for slot in Run.SLOTS:
			defended = defended or run.at(lane, slot) != null
		var hue := HUD.GOLD if defended else HUD.BLOOD
		var damage := 0
		var lethal := false
		var counts: Dictionary = {}
		for i in arrivals.size():
			var kind: String = arrivals[i][2]
			var is_boss := kind in ["giant", "elder"]
			lethal = lethal or is_boss
			if not is_boss:
				damage += int(Run.STATS[kind][5])
			counts[kind] = int(counts.get(kind, 0)) + 1
			if not compact:
				var actor_x := 972.0 - (arrivals.size() - 1 - i) * 79.0
				view.art.draw_actor(view, kind, Vector2(actor_x, y + 31),
					view.time + i * 0.31, 0.0, 0.0)
		hud.plate(view, Rect2(x, y - 36, width, 73), Color("#29212b"), hue.darkened(0.43), 10, 0.60)
		view._label("Линия %d · %d" % [lane + 1, arrivals.size()], x + 13, y - 14, 14, hue)
		if not defended or lethal:
			hud.icon(view, "heart", Vector2(x + width - 66, y - 19), HUD.BLOOD, 1)
			view._label("Риск" if lethal else "−%d" % damage, x + width - 54, y - 14, 14, HUD.BLOOD)
		var index := 0
		for kind: String in counts:
			var label_x := x + 13 + (index % 2) * 112
			var baseline := y + 4 + (index / 2) * 13
			if kind in Run.ARMORED:
				hud.icon(view, "guard", Vector2(label_x + 4, baseline - 4), HUD.TEAL, 1)
				label_x += 12
			view._label("%d × %s" % [counts[kind], Run.NAMES[kind]], label_x, baseline, 12, HUD.BONE)
			index += 1

func draw_warning(view) -> void:
	var run: Run = view.run
	if run.phase != Run.Phase.BATTLE:
		return
	if run.boss_lane >= 0:
		var y: float = view._lane_y(run.boss_lane)
		var pulse := 0.16 + 0.08 * sin(view.time * 15.0)
		view.draw_rect(Rect2(141, y - 42, 1110, 84), Color(HUD.BLOOD, pulse))
		for edge in [y - 42, y + 42]:
			view.draw_line(Vector2(141, edge), Vector2(1250, edge), HUD.BLOOD, 2)
		view.hud.plate(view, Rect2(895, y - 19, 301, 36), Color("#401f29"), HUD.BLOOD, 9)
		view._center("Удар великана · линия %d" % (run.boss_lane + 1), 1045, y + 4, 17, HUD.BLOOD)
	if run.elder_lane >= 0:
		var y: float = view._lane_y(run.elder_lane)
		view.art.draw_actor(view, "elder", Vector2(1181, y + 31), view.time, 0.0, 0.0)
		view.draw_rect(Rect2(1125, y - 44, 124, 79), Color("#110e1799"))
		view.hud.plate(view, Rect2(1017, y - 24, 149, 49), Color("#29212b"), HUD.BRASS, 9)
		view._center("Командует", 1091, y - 4, 14, HUD.GOLD)
		view._center("Выход через %.1f с" % run.elder_eta, 1091, y + 14, 13, HUD.ASH)

func draw_boss(view) -> void:
	if view.run.phase != Run.Phase.BATTLE:
		return
	for unit: Run.Fighter in view.run.enemies:
		if unit.kind not in ["giant", "elder"]:
			continue
		view.hud.plate(view, Rect2(401, 628, 478, 61), Color("#2d202b"), HUD.BLOOD.darkened(0.35), 10)
		view._label(Run.NAMES[unit.kind], 420, 652, 17, HUD.BONE, true)
		view._center("%d / %d" % [unit.hp, unit.max_hp], 807, 652, 14, HUD.BLOOD)
		var bar := Rect2(420, 662, 440, 12)
		view.draw_rect(bar, Color("#4b2d3b"))
		bar.size.x *= clampf(float(unit.hp) / unit.max_hp, 0.0, 1.0)
		view.draw_rect(bar, HUD.BLOOD)
		view.draw_line(Vector2(640, 661), Vector2(640, 675), HUD.INK, 2)
		var at: Vector2 = view._feet(unit)
		if unit.poison > 0:
			view.hud.icon(view, "poison", Vector2(614, 647), Color("#b9e780"))
		if unit.stun > 0:
			view.hud.icon(view, "stun", Vector2(640, 647), HUD.GOLD)
		if unit.kind == "elder":
			view.hud.gem(view, at + Vector2(30, -18), HUD.BLOOD, true, view.time)
		return

func _panel_height(run: Run) -> int:
	return maxi(102, 53 + run.relics.size() * RELIC_ROW_HEIGHT) if panel == "relics" else 164

func draw_inspection(view) -> void:
	var run: Run = view.run
	var hud: HUD = view.hud
	if not panel.is_empty():
		hud.plate(view, Rect2(INTEL_X, 87, INTEL_WIDTH, _panel_height(run)), Color("#221c29"), HUD.BRASS, 14, 0.9)
		var title: String = Run.NAMES[run.boss_kind] if panel == "boss" else "Реликвии забега"
		view._label(title, INTEL_X + 20, 122, 27, HUD.GOLD, true)
		if panel == "boss":
			hud.paragraph(view, _hint(run), Rect2(INTEL_X + 21, 133, 629, 78), 16, HUD.BONE)
			hud.icon(view, "guard", Vector2(INTEL_X + 30, 223), HUD.TEAL)
			view._label(ARMOR_HINT, INTEL_X + 48, 228, 15, HUD.TEAL)
		elif run.relics.is_empty():
			view._label("Реликвии можно купить у торговца после волн 2, 5 и 7.", INTEL_X + 21, 162, 16, HUD.ASH)
		else:
			for i in run.relics.size():
				var relic: Dictionary = Run.RELICS[run.relics[i]]
				var y := 149 + i * RELIC_ROW_HEIGHT
				hud.icon(view, "relic", Vector2(INTEL_X + 30, y - 5), HUD.GOLD)
				view._label(relic["name"], INTEL_X + 50, y, 16, HUD.TEAL)
				hud.paragraph(view, relic["desc"], Rect2(INTEL_X + 50, y + 5, RELIC_TEXT_WIDTH, RELIC_TEXT_HEIGHT), 14, HUD.BONE, 13)
		return
	var unit := _inspected(view)
	if unit == null:
		return
	var x := 15
	var y := 92
	var height := 79 + unit.gifts.size() * 21
	hud.plate(view, Rect2(x, y, 155, height), Color("#221c29"), HUD.GOLD if unit.rare else HUD.BRASS, 10, 0.8)
	view._label("%s №%d" % [Run.NAMES[unit.kind], unit.id], x + 10, y + 22, 14, HUD.BONE)
	var rarity := " · Редкий" if unit.rare else ""
	view._label("%d/%d HP%s" % [unit.hp, unit.max_hp, rarity], x + 10, y + 43, 13,
		HUD.GOLD if unit.rare else HUD.TEAL)
	if unit.gifts.is_empty():
		view._label("Даров пока нет", x + 10, y + 63, 13, HUD.ASH)
	for key in unit.gifts:
		view._label("%s ×%d" % [Run.GIFTS[key]["name"], unit.gifts[key]], x + 10, y + 63, 12, HUD.BONE)
		y += 21

func _inspected(view) -> Run.Fighter:
	var run: Run = view.run
	if not panel.is_empty() or view.lift.held_id != 0 or run.phase in [Run.Phase.VICTORY, Run.Phase.DEFEAT]:
		return null
	return run.find_fighter(run.allies, inspected_id)

func update_inspection(view) -> void:
	if view.hover_cell.x >= 0:
		var hovered: Run.Fighter = view.run.at(view.hover_cell.x, view.hover_cell.y)
		if hovered != null:
			inspected_id = hovered.id
	var unit := _inspected(view)
	var keys: Array = unit.gifts.keys() if unit != null else []
	for i in gift_hints.size():
		var hint := gift_hints[i]
		hint.visible = i < keys.size()
		if hint.visible:
			var gift: Dictionary = Run.GIFTS[keys[i]]
			hint.position = Vector2(20, 139 + i * 21)
			hint.size = Vector2(145, 21)
			Tooltip.title(hint, "%s ×%d" % [gift["name"], unit.gifts[keys[i]]])
			hint.tooltip_text = gift["desc"]
