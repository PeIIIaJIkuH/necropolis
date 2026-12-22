extends PanelContainer

const HUD = preload("res://game/watch_hud.gd")
const WIDTH := 352.0
const GAP := 8.0
const DARK := Color("#17131f")
const CHANNELS := {"battle": "Бой", "ui": "Интерфейс", "ambient": "Фон"}

var _hud: HUD
var _speaker: Button
var _sound: Node
var _sliders: Dictionary[String, HSlider] = {}
var _dismissed_buttons: int = 0

func setup(view) -> void:
	_hud = view.hud
	_speaker = view.mute
	_sound = view.sound
	hide()
	z_index = 20
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_force_pass_scroll_events = false

	var frame := StyleBoxEmpty.new()
	frame.content_margin_left = 18
	frame.content_margin_right = 18
	frame.content_margin_top = 51
	frame.content_margin_bottom = 16
	add_theme_stylebox_override("panel", frame)

	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 8)
	add_child(rows)
	var sliders := Theme.new()
	sliders.set_stylebox("slider", "HSlider", _bar(Color("#403341")))
	sliders.set_stylebox("grabber_area", "HSlider", _bar(HUD.TEAL.darkened(0.26)))
	sliders.set_stylebox("grabber_area_highlight", "HSlider", _bar(HUD.TEAL))
	sliders.set_icon("grabber", "HSlider", _handle(HUD.GOLD))
	sliders.set_icon("grabber_highlight", "HSlider", _handle(HUD.BONE))

	for channel in CHANNELS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		rows.add_child(row)

		var caption := Label.new()
		caption.text = CHANNELS[channel]
		caption.custom_minimum_size.x = 104
		caption.add_theme_color_override("font_color", HUD.BONE)
		row.add_child(caption)

		var slider := HSlider.new()
		slider.theme = sliders
		slider.custom_minimum_size.y = 24
		slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slider.accessibility_name = caption.text
		slider.max_value = 100
		slider.step = 1
		slider.scrollable = false
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(slider)
		_sliders[channel] = slider

		var value := Label.new()
		value.custom_minimum_size.x = 48
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.add_theme_color_override("font_color", HUD.TEAL)
		row.add_child(value)

		slider.value = _sound.get_level(channel)
		value.text = "%d%%" % slider.value
		slider.value_changed.connect(_level_changed.bind(channel, value))

	custom_minimum_size.x = WIDTH
	view.add_child(self)
	_speaker.gui_input.connect(_speaker_input)
	_speaker.item_rect_changed.connect(_place)
	_place()

func _bar(color: Color) -> StyleBoxFlat:
	var bar := StyleBoxFlat.new()
	bar.bg_color = color
	bar.content_margin_top = 4
	bar.content_margin_bottom = 4
	bar.border_color = HUD.INK
	bar.set_border_width_all(1)
	return bar

func _handle(color: Color) -> Texture2D:
	var gem := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		var inset := maxi(0, absi(2 * y - 15) / 2 - 3)
		for x in range(inset, 16 - inset):
			var edge := mini(mini(y, 15 - y), mini(x, 15 - x) - inset)
			var shade := color.lightened(0.4) if y < 5 else color.darkened(0.3) if y >= 11 else color
			gem.set_pixel(x, y, HUD.INK if edge < 2 else shade)
	return ImageTexture.create_from_image(gem)

func _draw() -> void:
	_hud.plate(self, Rect2(Vector2.ZERO, size), DARK, HUD.BRASS.lightened(0.18), 10, 0.42)
	_hud.icon(self, "silent" if _sound.muted else "speaker", Vector2(27, 26), HUD.GOLD)
	_hud.text_at(self, "Громкость", Vector2(45, 32), 21, HUD.GOLD, true)
	_hud.text_at(self, "M · Включить" if _sound.muted else "M · Выключить",
		Vector2(WIDTH - 74, 31), 14, HUD.BONE, false, true)
	draw_line(Vector2(17, 44), Vector2(WIDTH - 17, 44), HUD.BRASS)

func is_open() -> bool:
	return is_visible_in_tree()

func _place() -> void:
	position = _speaker.position + Vector2(_speaker.size.x - WIDTH, _speaker.size.y + GAP)

func _speaker_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		_speaker.accept_event()
		for channel in _sliders:
			_sliders[channel].value = _sound.get_level(channel)
		show()
		queue_redraw()

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index != MOUSE_BUTTON_NONE:
		var mask: int = 1 << (event.button_index - 1)
		var dismissed := (_dismissed_buttons & mask) != 0
		_dismissed_buttons &= ~mask
		if not event.pressed and dismissed:
			get_viewport().set_input_as_handled()
			return
		if is_open() and event.pressed and not Rect2(Vector2.ZERO, size).has_point(make_input_local(event).position):
			if event.button_index == MOUSE_BUTTON_LEFT and _speaker.get_rect().has_point(event.position):
				return
			if event.button_index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
					MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
				_dismissed_buttons |= mask
				hide()
			get_viewport().set_input_as_handled()
	elif is_open() and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		hide()
		get_viewport().set_input_as_handled()

func _level_changed(percent: float, channel: String, value: Label) -> void:
	value.text = "%d%%" % percent
	_sound.set_level(channel, int(percent))
