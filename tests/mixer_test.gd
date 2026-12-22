extends SceneTree

const Watch = preload("res://game/watch.gd")

var _failures := 0

func _initialize() -> void:
	call_deferred("_test")

func _test() -> void:
	var view := Watch.new()
	root.add_child(view)
	var mixer := view.mixer
	var speaker := view.mute.get_global_rect().get_center()
	_check(not mixer.is_open(), "Mixer starts closed.")
	_mouse(speaker, MOUSE_BUTTON_LEFT, true)
	_check(not mixer.is_open() and not view.sound.muted, "Holding the speaker leaves the mixer closed.")
	_mouse(speaker, MOUSE_BUTTON_LEFT, false)
	_check(view.sound.muted, "Left click still toggles mute.")
	_click(speaker, MOUSE_BUTTON_RIGHT)
	await process_frame
	_check(mixer.is_open() and view.sound.muted, "Right click opens the mixer and preserves mute.")

	var slider: HSlider = mixer._sliders["battle"]
	var slider_rect := slider.get_global_rect()
	_click(Vector2(slider_rect.position.x + slider_rect.size.x * 0.8, slider_rect.get_center().y), MOUSE_BUTTON_LEFT)
	_check(view.sound.get_level("battle") > 55, "Slider updates the battle level.")
	_check(view.selected == 0 and not view.lift._pressed, "Slider input stays off the board.")
	_key(KEY_M)
	_check(not view.sound.muted and mixer.is_open(), "M still toggles mute with the mixer open.")
	_key(KEY_ESCAPE)
	_check(not mixer.is_open(), "Escape closes the mixer.")

	_click(speaker, MOUSE_BUTTON_RIGHT)
	_click(speaker, MOUSE_BUTTON_LEFT)
	_check(view.sound.muted and mixer.is_open(), "Left click on the speaker always toggles mute.")
	_click(view.primary.get_rect().get_center(), MOUSE_BUTTON_LEFT)
	_check(not mixer.is_open() and view.run.phase == Watch.Run.Phase.PLAN,
		"Dismissing the panel must not start combat.")
	var archer := view.run.at(2, 1)
	var board := Vector2(archer.x, view._lane_y(archer.lane))
	_click(speaker, MOUSE_BUTTON_RIGHT)
	_click(board, MOUSE_BUTTON_LEFT)
	_check(not mixer.is_open() and view.selected == 0 and not view.lift._pressed,
		"Clicking outside closes the mixer and consumes the press and release.")
	_click(board, MOUSE_BUTTON_LEFT)
	_check(view.selected == archer.id, "With the mixer closed the board takes clicks again.")
	_mouse(board, MOUSE_BUTTON_LEFT, true)
	var drag := InputEventMouseMotion.new()
	drag.position = speaker
	drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	root.push_input(drag, true)
	_check(view.lift.held_id == archer.id, "The archer can be dragged over the speaker.")
	_click(speaker, MOUSE_BUTTON_RIGHT)
	_mouse(speaker, MOUSE_BUTTON_LEFT, false)
	_check(not mixer.is_open() and view.lift.held_id == 0 and view.run.at(2, 1) == archer,
		"A right click while dragging cancels the drag without opening the panel.")
	_click(speaker, MOUSE_BUTTON_RIGHT)
	_click(speaker, MOUSE_BUTTON_RIGHT)
	_check(not mixer.is_open(), "Right click on the speaker closes an open mixer.")
	if _failures == 0:
		print("Mixer tests passed.")
	quit(int(_failures > 0))

func _click(point: Vector2, button: MouseButton) -> void:
	_mouse(point, button, true)
	_mouse(point, button, false)

func _mouse(point: Vector2, button: MouseButton, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = point
	event.global_position = point
	event.button_index = button
	event.pressed = pressed
	root.push_input(event, true)

func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	root.push_input(event, true)

func _check(ok: bool, message: String) -> void:
	if not ok:
		_failures += 1
		push_error(message)
