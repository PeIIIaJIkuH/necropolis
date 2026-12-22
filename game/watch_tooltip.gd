extends Control

const HUD = preload("res://game/watch_hud.gd")
const DELAY := 0.45
const PADDING := Vector2(12, 9)
const MAX_WIDTH := 252.0
const EDGE := 8.0
const GAP := 5.0
const OFFSET := 12.0
const BODY_SIZE := 14
const TITLE_SIZE := 15
const BACKGROUND := Color("#1b1421")
const RIM := Color("#9b784d")

# The HUD owns the hover timer and position. Keep native tooltips suppressed
# while retaining tooltip_text on each source.
class TargetButton extends Button:
	func _get_tooltip(_at_position: Vector2) -> String:
		return ""

class TargetZone extends Control:
	func _get_tooltip(_at_position: Vector2) -> String:
		return ""

var _font: Font = ThemeDB.fallback_font
var _bold := FontVariation.new()
var _heading: TextParagraph
var _body: TextParagraph
var _source: Control
var _pointer := Vector2.ZERO
var _anchor := Vector2.ZERO
var _has_pointer := false
var _remaining := DELAY
var _visible_text := ""
var _visible_title := ""
var _blocked_buttons: Dictionary[int, bool] = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# At fractional window scales, nearest filtering drops strokes from small type.
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	z_index = 40
	_bold.base_font = _font
	_bold.variation_embolden = 0.48
	hide()

static func title(control: Control, value: String) -> void:
	control.set_meta(&"tooltip_title", value)

func forget() -> void:
	_source = null
	_has_pointer = false
	_remaining = DELAY
	hide()

func handle(event: InputEvent) -> bool:
	if event is InputEventMouseMotion:
		_pointer = make_input_local(event).position + position
		_has_pointer = true
		if not visible and _pointer.distance_squared_to(_anchor) > 36.0:
			_anchor = _pointer
			_remaining = DELAY
	if not event is InputEventMouseButton:
		return false
	var index := int(event.button_index)
	if _blocked_buttons.erase(index) and not event.pressed:
		return true
	if not event.pressed:
		return false
	var point: Vector2 = make_input_local(event).position + position
	var blocked := visible and get_rect().has_point(point)
	forget()
	if blocked and index not in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN,
			MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
		_blocked_buttons[index] = true
	return blocked

func update_hover(delta: float) -> void:
	if not _has_pointer:
		return
	var candidate := get_viewport().gui_get_hovered_control()
	if visible and get_rect().has_point(_pointer) and is_instance_valid(_source):
		if _source.is_visible_in_tree() and _source.tooltip_text == _visible_text:
			return
	if not (candidate is TargetButton or candidate is TargetZone):
		candidate = null
	if candidate != _source:
		_source = candidate
		_anchor = _pointer
		_remaining = DELAY
		hide()
	if candidate == null or candidate.tooltip_text.is_empty():
		hide()
		return
	_remaining -= delta
	if _remaining > 0.0:
		return
	var heading: String = candidate.get_meta(&"tooltip_title", "")
	var description := candidate.tooltip_text
	if not visible or heading != _visible_title or description != _visible_text:
		_present(heading, description)
	else:
		_place()

func _measure(value: String, font: Font, font_size: int) -> float:
	var width := 0.0
	for line in value.split("\n"):
		width = maxf(width, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return width

func _paragraph(value: String, font: Font, font_size: int, width: float) -> TextParagraph:
	var block := TextParagraph.new()
	block.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	block.width = width
	block.add_string(value, font, font_size)
	return block

func _present(heading: String, description: String) -> void:
	_visible_title = heading
	_visible_text = description
	var width := minf(MAX_WIDTH, maxf(_measure(heading, _bold, TITLE_SIZE),
		_measure(description, _font, BODY_SIZE)) + PADDING.x * 2)
	var inner_width := width - PADDING.x * 2
	_heading = _paragraph(heading, _bold, TITLE_SIZE, inner_width) if not heading.is_empty() else null
	_body = _paragraph(description, _font, BODY_SIZE, inner_width)
	size = Vector2(width, 2 * PADDING.y + _body.get_size().y + _title_offset()).ceil()
	_place()
	show()
	queue_redraw()

func _title_offset() -> float:
	return _heading.get_size().y + GAP if _heading != null else 0.0

func _place() -> void:
	var board := get_parent() as CanvasItem
	var to_local := board.get_global_transform_with_canvas().affine_inverse()
	var viewport := to_local * get_viewport_rect()
	var bounds := viewport.grow(-EDGE)
	# Leave the whole column free so the cursor can go straight to the next item.
	var target := _source.get_rect()
	var origin := target.get_center() - size * 0.5
	if target.position.y < 80.0:
		origin.y = maxf(87.0, target.end.y + OFFSET)
	elif target.end.y > 610.0:
		origin.y = target.position.y - size.y - OFFSET
	elif target.position.x - OFFSET - size.x >= bounds.position.x:
		origin.x = target.position.x - OFFSET - size.x
	else:
		origin.x = target.end.x + OFFSET
	position = origin.clamp(bounds.position, (bounds.end - size).max(bounds.position)).floor()

func _draw() -> void:
	var box := Rect2(Vector2.ZERO, size)
	var hud: HUD = get_parent().hud
	hud.plate(self, box, BACKGROUND, RIM, 7)
	if _heading != null:
		_heading.draw(get_canvas_item(), PADDING, HUD.GOLD)
	if _body != null:
		_body.draw(get_canvas_item(), PADDING + Vector2(0, _title_offset()), HUD.BONE)
