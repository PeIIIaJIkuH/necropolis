extends RefCounted

const Run = preload("res://game/run.gd")
const DRAG_PIXELS := 8.0
const NO_CELL := Vector2i(-1, -1)
const GOLD := Color("#ffe0a1")
const TEAL := Color("#88edcb")
const RETURN := Color("#f3a08a")
const IMPACT_TIME := 0.36

var held_id: int = 0
var _pressed := false
var _consume_release := false
var _moved := false
var _source := NO_CELL
var _press_screen := Vector2.ZERO
var _pointer := Vector2.ZERO
var _unit: Run.Fighter
var _swing := 0.0
var _swing_target := 0.0
var _age := 0.0
var _impact_age := IMPACT_TIME
var _impact := Vector2.ZERO
var _impact_color := TEAL

func handle(view, event: InputEvent) -> bool:
	if view.run.phase != Run.Phase.PLAN and _pressed:
		cancel(view)
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if not event.pressed and _consume_release:
			_consume_release = false
			return true
		if event.pressed:
			_consume_release = false
	if view.run.phase != Run.Phase.PLAN:
		return false
	if _pressed and ((event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE)
			or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT)):
		cancel(view)
		return true
	if event is InputEventMouseMotion and _pressed:
		_track(view, event)
		return true
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return false
	if event.pressed:
		var local := _local_position(view, event)
		var cell: Vector2i = view._cell(local)
		if cell == NO_CELL:
			return false
		_pressed = true
		_source = cell
		_press_screen = _screen_position(view, event.position)
		_pointer = local
		_unit = view.run.at(cell.x, cell.y)
		return true
	if not _pressed:
		return false
	_track(view, event)
	if held_id != 0:
		var cell: Vector2i = view._cell(_pointer)
		var swapped: bool = cell != _source and cell != NO_CELL and view.run.at(cell.x, cell.y) != null
		if cell != NO_CELL and view.run.move(held_id, cell.x, cell.y):
			_impact_at(view, cell, GOLD if swapped else TEAL)
			view.selected = 0
			view.sound.play("drop")
		else:
			_impact_at(view, _source, RETURN)
			view.sound.play("return")
		_clear_gesture()
		view._sync()
	else:
		var click_cell := _source
		var short_click := not _moved
		_clear_gesture()
		if short_click:
			view._click(click_cell)
	return true

func cancel(view) -> void:
	if not _pressed:
		_impact_age = IMPACT_TIME
		return
	var was_held := held_id != 0
	_consume_release = true
	if was_held and view.run.phase == Run.Phase.PLAN:
		_impact_at(view, _source, RETURN)
		view.sound.play("return")
	else:
		_impact_age = IMPACT_TIME
	_clear_gesture()
	if was_held:
		view._sync()

func update(view, delta: float) -> void:
	if view.run.phase != Run.Phase.PLAN:
		if _pressed or _impact_age < IMPACT_TIME:
			cancel(view)
		return
	_impact_age = minf(_impact_age + delta, IMPACT_TIME)
	if held_id != 0:
		_age += delta
		_swing = lerpf(_swing, _swing_target, 1.0 - exp(-delta * 15.0))
		_swing_target *= exp(-delta * 8.0)

func draw_target(view) -> void:
	if view.run.phase != Run.Phase.PLAN:
		return
	if held_id != 0:
		var cell: Vector2i = view._cell(_pointer)
		var feet := _feet(view, _source)
		var color := RETURN
		if cell != NO_CELL:
			feet = _feet(view, cell)
			color = TEAL if cell == _source or view.run.at(cell.x, cell.y) == null else GOLD
		var bounds := Rect2(feet + Vector2(-55, -70), Vector2(110, 79))
		view.draw_rect(bounds, Color(color, 0.10))
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var p: Vector2 = bounds.get_center() + bounds.size * corner * 0.5
			view.draw_line(p, p - Vector2(corner.x * 20, 0), color, 3.0)
			view.draw_line(p, p - Vector2(0, corner.y * 13), color, 3.0)
		if color == GOLD:
			for direction in [-1, 1]:
				var tip := feet + Vector2(direction * 41, -20 + direction * 5)
				view.draw_line(tip, tip - Vector2(direction * 13, 0), color, 2.0)
				view.draw_line(tip, tip + Vector2(-direction * 5, -4), color, 2.0)
				view.draw_line(tip, tip + Vector2(-direction * 5, 4), color, 2.0)
	if _impact_age < IMPACT_TIME:
		var progress := _impact_age / IMPACT_TIME
		var radius := 24.0 + progress * 29.0
		var points := PackedVector2Array()
		for i in 25:
			points.append(_impact + Vector2.from_angle(i * TAU / 24.0) * Vector2(radius, radius * 0.26))
		view.draw_polyline(points, Color(_impact_color, (1.0 - progress) * 0.8), 2.0)
		for i in 9:
			var offset := Vector2.from_angle(i * TAU / 9.0 + 0.32)
			var p := _impact + offset * Vector2(radius + 4.0, radius * 0.28)
			p.y -= sin(progress * PI) * (5 + i % 3 * 7)
			view.draw_rect(Rect2(p.round(), Vector2(4, 3)), Color(_impact_color, 1.0 - progress))

func draw_held(view, canvas: CanvasItem = null) -> void:
	if held_id == 0 or view.run.phase != Run.Phase.PLAN:
		return
	var layer: CanvasItem = view if canvas == null else canvas
	# Keep the hanging pose inside the frame. The hit test still uses the actual pointer.
	var grip := (_pointer - Vector2(0, 38)).clamp(Vector2(75, 74), Vector2(1158, 632))
	if layer != view:
		grip = layer.get_global_transform_with_canvas().affine_inverse() * (
			view.get_global_transform_with_canvas() * grip)
	view.art.draw_lifted(layer, _unit.kind, grip, _age, _swing)

func _track(view, event: InputEventMouse) -> void:
	var next := _local_position(view, event)
	if held_id != 0:
		_swing_target = clampf((next.x - _pointer.x) * 0.018, -0.32, 0.32)
	_pointer = next
	if not _moved:
		_moved = _past_threshold(view, event.position)
	if held_id == 0 and _unit != null and _moved:
		held_id = _unit.id
		_age = 0.0
		_swing = 0.0
		_swing_target = 0.0
		view.sound.play("lift")
		view._sync()

func _clear_gesture() -> void:
	_pressed = false
	_moved = false
	held_id = 0
	_unit = null
	_source = NO_CELL

func _past_threshold(view, position: Vector2) -> bool:
	return _press_screen.distance_squared_to(_screen_position(view, position)) >= DRAG_PIXELS * DRAG_PIXELS

func _screen_position(view, position: Vector2) -> Vector2:
	return view.get_viewport().get_screen_transform().basis_xform(position)

func _local_position(view, event: InputEventMouse) -> Vector2:
	return view.make_input_local(event).position

func _feet(view, cell: Vector2i) -> Vector2:
	return Vector2(Run.SLOT_X[cell.y], view._lane_y(cell.x) + 31.0)

func _impact_at(view, cell: Vector2i, color: Color) -> void:
	_impact = _feet(view, cell)
	_impact_age = 0.0
	_impact_color = color
