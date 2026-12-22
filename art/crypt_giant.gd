extends RefCounted

const PIXEL := 4.0
const INK := Color("#241923")
const DARK_SKIN := Color("#82463e")
const SKIN_SHADE := Color("#ac6250")
const SKIN := Color("#d78a60")
const SKIN_LIGHT := Color("#efb181")
const SHIRT_SHADE := Color("#936759")
const SHIRT := Color("#cda780")
const SHIRT_LIGHT := Color("#eed1a2")
const DENIM_DARK := Color("#263240")
const DENIM_SHADE := Color("#364757")
const DENIM := Color("#4c6975")
const DENIM_LIGHT := Color("#6b8790")
const SEAM := Color("#b4a280")
const LEATHER := Color("#673e38")
const BOOT_LIGHT := Color("#9d6549")
const BRASS := Color("#e3ac64")
const HAIR := Color("#653737")
const RUSSET := Color("#a65b44")
const FLASH := Color("#fff1df")

# All coordinates use the same four-screen-pixel grid.
const HEAD := [
	[INK, [9,-13, 17,-17, 28,-17, 33,-13, 34,0, 30,9, 23,12, 10,11, 6,7, 3,7, 2,3, 6,0, 6,-8]],
	[SKIN_SHADE, [10,-11, 19,-14, 29,-13, 31,-6, 33,-3, 31,3, 29,3, 28,8, 22,10, 10,9, 7,6, 4,5, 4,3, 8,1, 8,-7]],
	[SKIN, [10,-11, 20,-13, 28,-10, 28,-4, 32,-4, 32,1, 28,2, 25,8, 16,9, 9,7, 7,4, 4,5, 4,3, 10,0]],
	[SKIN_LIGHT, [11,-9, 21,-10, 24,-7, 21,-3, 18,-1, 12,-1, 10,2, 6,4, 5,3, 10,0]],
	[HAIR, [6,-8, 7,-14, 13,-15, 12,-18, 20,-17, 25,-19, 30,-16, 33,-16, 33,-11, 35,-8, 33,-4, 28,-4, 27,1, 24,1, 24,-6, 21,-10, 18,-9, 19,-12, 13,-10, 12,-8]],
	[RUSSET, [8,-12, 13,-14, 15,-16, 20,-15, 25,-17, 29,-15, 24,-14, 19,-13, 14,-13, 11,-11]],
	[HAIR, [8,-4, 12,-6, 15,-5, 16,-3, 10,-3]],
	[HAIR, [18,-5, 22,-5, 24,-3, 19,-3]],
	[SHIRT_LIGHT, [10,-3, 15,-3, 15,-1, 10,-1]],
	[SHIRT_LIGHT, [18,-3, 22,-3, 22,-1, 18,-1]],
	[INK, [10,-3, 12,-3, 12,-1, 10,-1]],
	[INK, [18,-3, 20,-3, 20,-1, 18,-1]],
	[DARK_SKIN, [12,1, 16,0, 20,1, 23,4, 19,5, 16,3, 12,4, 8,4]],
	[HAIR, [10,5, 15,5, 20,4, 23,4, 20,7, 15,8, 11,7]],
	[SHIRT_LIGHT, [11,5, 15,5, 20,4, 19,6, 14,7, 12,7]],
	[SKIN_LIGHT, [28,-3, 31,-3, 31,-1, 29,-1, 29,1, 27,1]],
]
const BODY := [
	[INK, [5,-33, 12,-37, 24,-35, 30,-37, 37,-32, 39,-21, 36,-12, 39,-2, 38,10, 30,15, 12,15, 5,11, 2,3, 4,-8, 1,-19, 1,-27]],
	[SHIRT_SHADE, [5,-32, 12,-35, 24,-33, 31,-35, 36,-30, 37,-20, 34,-11, 35,0, 6,2, 6,-9, 3,-20, 3,-27]],
	[SHIRT, [5,-30, 11,-34, 17,-31, 23,-28, 27,-32, 32,-34, 35,-30, 36,-22, 31,-15, 26,-13, 11,-13, 5,-17, 3,-22]],
	[SHIRT_LIGHT, [7,-30, 13,-32, 16,-28, 22,-26, 21,-23, 12,-25, 7,-24, 4,-23, 5,-27]],
	[SKIN_SHADE, [14,-35, 27,-35, 27,-30, 23,-26, 19,-25, 14,-29, 12,-32]],
	[SKIN, [15,-34, 25,-34, 24,-30, 21,-28, 17,-30]],
	[DENIM_DARK, [6,-12, 9,-15, 30,-15, 34,-12, 37,-2, 36,9, 29,13, 13,13, 7,10, 4,3]],
	[DENIM, [8,-12, 12,-15, 29,-14, 32,-11, 34,-2, 33,7, 26,10, 12,10, 7,7, 6,2]],
	[DENIM_LIGHT, [9,-10, 14,-13, 26,-13, 29,-11, 27,-9, 14,-10, 11,-8, 8,-3]],
	[DENIM_SHADE, [7,1, 13,6, 27,7, 34,3, 33,8, 26,11, 12,10, 7,7]],
	[DENIM_DARK, [7,-34, 11,-35, 16,-12, 11,-9, 9,-13]],
	[DENIM_LIGHT, [8,-34, 10,-34, 14,-13, 12,-12]],
	[DENIM_DARK, [30,-35, 34,-34, 31,-11, 26,-11, 27,-17]],
	[DENIM_LIGHT, [31,-34, 33,-34, 30,-13, 28,-13]],
	[BRASS, [11,-14, 15,-14, 15,-11, 11,-11]],
	[BRASS, [27,-14, 31,-14, 31,-11, 27,-11]],
	[DENIM_DARK, [16,-7, 27,-7, 26,1, 23,3, 17,2]],
	[DENIM_LIGHT, [17,-6, 26,-6, 25,-1, 23,1, 18,0]],
	[SEAM, [17,-6, 26,-6, 26,-5, 17,-5]],
]
const FIST := [
	[INK, [-7,-4, -5,-8, 2,-9, 7,-7, 10,-3, 10,4, 6,9, -2,9, -6,6, -7,3]],
	[SKIN_SHADE, [-6,-3, -4,-7, 2,-8, 7,-6, 9,-3, 9,4, 5,8, -2,8, -5,6, -6,2]],
	[SKIN, [-6,-3, -4,-7, 1,-8, 6,-6, 7,-3, 6,1, 8,2, 8,4, 4,6, -3,6, -6,2]],
	[SKIN_LIGHT, [-6,-3, -4,-6, 0,-7, 4,-6, 4,-4, 0,-4, -2,-2, -5,-1]],
	[DARK_SKIN, [-6,0, -4,0, -3,2, 0,2, 0,3, -4,3]],
	[DARK_SKIN, [-2,-3, -1,-3, -1,0, -3,1, -3,0]],
	[DARK_SKIN, [-6,4, -2,4, -1,6, 3,6, 4,7, -2,7, -5,6]],
	[SKIN_LIGHT, [2,1, 5,0, 7,2, 6,4, 3,4, 2,3]],
]
const BOOT := [
	[INK, [-4,-7, 5,-7, 6,-3, 7,4, 5,7, -11,7, -13,5, -13,1, -11,-2, -5,-3]],
	[LEATHER, [-3,-6, 4,-6, 5,-2, 6,3, 4,5, -11,5, -12,4, -12,1, -10,-1, -4,-2]],
	[BOOT_LIGHT, [-11,1, -9,-1, -5,-1, -4,1, -6,3, -11,3]],
	[BOOT_LIGHT, [-3,-5, 4,-5, 5,-3, -3,-3]],
	[BRASS, [-4,-2, -1,-2, -1,0, -4,0]],
	[BOOT_LIGHT, [-11,5, 5,5, 4,6, -10,6]],
]

var _parts: Dictionary = {}


func draw(art, canvas: CanvasItem, origin: Vector2, time: float, wind: float, strike: float,
		flash: float, moving: bool) -> void:
	if _parts.is_empty():
		_parts = {
			"head": _bake(HEAD, Rect2i(2, -19, 34, 32)),
			"body": _bake(BODY, Rect2i(1, -37, 39, 53)),
			"fist": _bake(FIST, Rect2i(-7, -9, 18, 19)),
			"boot": _bake(BOOT, Rect2i(-13, -7, 21, 15)),
		}
	art._halo(canvas, origin + Vector2(66, 172), Vector2(174, 46), INK, 0.76)
	var gait := fposmod(-origin.x / 108.0, 1.0)
	var swing := sin(gait * TAU) if moving else 0.0
	var bob := 1.5 * cos(gait * TAU * 2.0) if moving else 0.6 * sin(time * 3.3)
	var trunk := Vector2i(roundi(wind * 3.0 - strike * 4.0), -10 + roundi(bob - 2.0 * wind + 3.0 * strike))
	var rear_step := _step(gait + 0.5) if moving else Vector2i.ZERO
	var front_step := _step(gait) if moving else Vector2i.ZERO
	_leg(canvas, origin, trunk + Vector2i(27, 3), Vector2i(28, 36) + rear_step, true, flash)
	_leg(canvas, origin, trunk + Vector2i(13, 3), Vector2i(16, 39) + front_step, false, flash)
	var rear_shoulder := trunk + Vector2i(32, -24)
	var rear_fist := Vector2i(33 + roundi(swing * 2.0), -5 - roundi(wind * 17.0 + strike * 7.0))
	_arm(canvas, origin, rear_shoulder, rear_shoulder + Vector2i(4, 11), rear_fist, true, flash)
	_part(canvas, origin, "body", trunk, flash)
	_part(canvas, origin, "head", trunk + Vector2i(-roundi(strike * 2.0), -31), flash)
	var shoulder := trunk + Vector2i(8, -21)
	var elbow := trunk + Vector2i(3 + roundi(wind * 16.0 + strike * 5.0), -11 - roundi(strike * 3.0))
	var fist := Vector2i(8 + roundi(wind * 25.0 - strike * 7.0 + swing * 3.0),
		-5 - roundi(wind * 21.0 + strike * 3.0))
	_arm(canvas, origin, shoulder, elbow, fist, false, flash)


func _step(phase: float) -> Vector2i:
	phase = fposmod(phase, 1.0)
	const SUPPORT := 0.67
	var reach := 108.0 * SUPPORT / (PIXEL * 2.0)
	if phase < SUPPORT:
		return Vector2i(roundi(lerpf(reach, -reach, phase / SUPPORT)), 0)
	var travel := (phase - SUPPORT) / (1.0 - SUPPORT)
	return Vector2i(roundi(lerpf(-reach, reach, smoothstep(0.0, 1.0, travel))),
		-roundi(sin(travel * PI) * 7.0))


func _leg(canvas: CanvasItem, origin: Vector2, hip: Vector2i, ankle: Vector2i,
		rear: bool, flash: float) -> void:
	var knee := (hip + ankle) / 2 + Vector2i(-2, -3)
	var cloth := DENIM_SHADE if rear else DENIM
	var light := DENIM if rear else DENIM_LIGHT
	_segment(canvas, origin, hip, knee, 17, INK, flash)
	_segment(canvas, origin, knee, ankle, 15, INK, flash)
	_segment(canvas, origin, hip, knee, 14, cloth, flash)
	_segment(canvas, origin, knee, ankle, 12, cloth, flash)
	_segment(canvas, origin, hip + Vector2i(-4, 2), knee + Vector2i(-4, 2), 2, light, flash)
	_segment(canvas, origin, knee + Vector2i(-3, 3), ankle + Vector2i(-3, -4), 2, light, flash)
	if not rear:
		_tile(canvas, origin, knee + Vector2i(0, 5), Vector2i(6, 7), DENIM_SHADE, flash)
		_tile(canvas, origin, knee + Vector2i(0, 4), Vector2i(5, 5), Color("#8e786b"), flash)
		_tile(canvas, origin, knee + Vector2i(-3, 2), Vector2i(2, 1), SEAM, flash)
		_tile(canvas, origin, knee + Vector2i(2, 5), Vector2i(2, 1), SEAM, flash)
	_part(canvas, origin, "boot", ankle, flash, 0.18 if rear else 0.0)


func _arm(canvas: CanvasItem, origin: Vector2, shoulder: Vector2i, elbow: Vector2i, fist: Vector2i,
		rear: bool, flash: float) -> void:
	var cuff := Vector2i(Vector2(shoulder).lerp(Vector2(elbow), 0.42).round())
	_segment(canvas, origin, shoulder, elbow, 13, INK, flash)
	_segment(canvas, origin, elbow, fist, 12, INK, flash)
	_segment(canvas, origin, shoulder, elbow, 10, DARK_SKIN if rear else SKIN_SHADE, flash)
	_segment(canvas, origin, elbow, fist, 9, SKIN_SHADE if rear else SKIN, flash)
	_segment(canvas, origin, elbow + Vector2i(-2, -2), fist + Vector2i(0, -2),
		4, SKIN if rear else SKIN_LIGHT, flash)
	_segment(canvas, origin, shoulder, cuff, 12, INK, flash)
	_segment(canvas, origin, shoulder, cuff, 9, SHIRT_SHADE if rear else SHIRT, flash)
	_segment(canvas, origin, shoulder + Vector2i(-2, -3), cuff + Vector2i(-2, -3),
		3, SHIRT if rear else SHIRT_LIGHT, flash)
	_part(canvas, origin, "fist", fist, flash, 0.18 if rear else 0.0)


func _tile(canvas: CanvasItem, origin: Vector2, center: Vector2i, size: Vector2i,
		color: Color, flash: float) -> void:
	var corner := center - size / 2
	canvas.draw_rect(Rect2(origin + Vector2(corner) * PIXEL, Vector2(size) * PIXEL),
		color.lerp(FLASH, flash * 0.67))


func _segment(canvas: CanvasItem, origin: Vector2, a: Vector2i, b: Vector2i,
		width: int, color: Color, flash: float) -> void:
	var steps := maxi(absi(a.x - b.x), absi(a.y - b.y))
	var size := Vector2i(width, width)
	for i in range(steps + 1):
		var point := Vector2i(Vector2(a).lerp(Vector2(b), float(i) / maxi(steps, 1)).round())
		_tile(canvas, origin, point, size, color, flash)


func _part(canvas: CanvasItem, origin: Vector2, key: String, at: Vector2i,
		flash: float, shade: float = 0.0) -> void:
	var data: Array = _parts[key]
	var bounds: Rect2i = data[0]
	var rect := Rect2(origin + Vector2(at + bounds.position) * PIXEL, Vector2(bounds.size) * PIXEL)
	canvas.draw_texture_rect(data[1], rect, false, Color.WHITE.darkened(shade))
	if flash > 0.0:
		canvas.draw_texture_rect(data[2], rect, false, Color(1, 1, 1, flash))


func _bake(layers: Array, bounds: Rect2i) -> Array:
	var base := Image.create(bounds.size.x, bounds.size.y, false, Image.FORMAT_RGBA8)
	var hurt := Image.create(bounds.size.x, bounds.size.y, false, Image.FORMAT_RGBA8)
	for layer: Array in layers:
		var color: Color = layer[0]
		var coords: Array = layer[1]
		var polygon := PackedVector2Array()
		for i in range(0, coords.size(), 2):
			polygon.append(Vector2(coords[i], coords[i + 1]))
		for y in bounds.size.y:
			for x in bounds.size.x:
				var sample := Vector2(bounds.position + Vector2i(x, y)) + Vector2(0.5, 0.5)
				if Geometry2D.is_point_in_polygon(sample, polygon):
					base.set_pixel(x, y, color)
					hurt.set_pixel(x, y, color.lerp(FLASH, 0.67))
	return [bounds, ImageTexture.create_from_image(base), ImageTexture.create_from_image(hurt)]
