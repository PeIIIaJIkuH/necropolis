extends RefCounted

const INK := Color("#11121b")
const JOINT := Color("#211e30")
const LAVENDER := Color("#484064")
const FLOOR := Color("#2c2c40")
const PAINT := Color("#302b46")
const LIGHT := Color("#665675")
const SHADOW := Color("#1b1d32")
const MOON := Color("#879dc4")
# Window projections share a light direction, with shorter pools at the far end.
const WINDOW_LIGHT := [
	Vector4(365, 169, 44, 126),
	Vector4(471, 165, 48, 139),
	Vector4(571, 161, 42, 116),
]
const TARNISH := Color("#71605e")
const BRASS := Color("#a17b5e")
const OCHRE := Color("#cf9362")
const STONE := [
	Color("#343952"), Color("#3c3853"), Color("#393e58"), Color("#333750"),
	Color("#383c53"), Color("#403c57"), Color("#363a51")
]
const GRASS := [Color("#293d41"), Color("#3d5352"), Color("#4c605c")]
const LAMPS := [Vector2i(88, 58), Vector2i(88, 103), Vector2i(88, 153),
	Vector2i(88, 203), Vector2i(88, 253), Vector2i(88, 297),
	Vector2i(512, 108), Vector2i(512, 208), Vector2i(616, 291)]
const ALTAR_CANDLES := [Vector2i(18, 179), Vector2i(22, 184), Vector2i(29, 188),
	Vector2i(62, 185), Vector2i(66, 179), Vector2i(72, 183)]

var _image: Image
var _rng := RandomNumberGenerator.new()


func bake() -> ImageTexture:
	_rng.seed = 84147
	_image = Image.create(640, 360, false, Image.FORMAT_RGBA8)
	_image.fill(INK)
	_sky()
	_pavement()
	_gallery()
	_west_wall()
	for row in range(5):
		for column in range(3):
			_slab(120 + column * 68, 69 + row * 50, column)
	_altar()
	_moonlight()
	_light(Vector2i(46, 169), Vector2i(63, 45), Color("#378882"), 0.65)
	_light(Vector2i(45, 180), Vector2i(37, 20), Color("#5ac6a6"), 0.53)
	for lamp: Vector2i in LAMPS:
		var spill := Vector2i(13 if lamp.x < 100 else -12, 4)
		_light(lamp + spill, Vector2i(67, 31), Color("#be7845"), 0.64)
		_light(lamp + Vector2i(spill.x / 2, 2), Vector2i(38, 20), Color("#f6af62"), 0.62)
	_courtyard_growth()
	for lamp: Vector2i in LAMPS:
		_candlestick(lamp)
	for candle in ALTAR_CANDLES:
		_candle(candle)
	_foreground()
	var texture := ImageTexture.create_from_image(_image)
	_image = null
	return texture


func _sky() -> void:
	for y in range(46):
		_box(0, y, 640, 1, Color("#131221").lerp(Color("#312741"), y / 45.0))
	_disc(Vector2i(465, 23), 15, Color("#4e4764"))
	_disc(Vector2i(465, 23), 13, Color("#746681"))
	_disc(Vector2i(462, 23), 12, Color("#958299"))
	_disc(Vector2i(470, 19), 11, Color("#514965"))
	_box(459, 23, 30, 2, Color("#342c46"))
	_box(446, 28, 27, 2, Color("#362e47"))
	for i in range(73):
		var pos := Vector2i(_rng.randi_range(4, 636), _rng.randi_range(2, 34))
		_pixel(pos, Color("#494259"))
	for i in range(25):
		var x := i * 28 - 11 + _rng.randi_range(0, 8)
		var y := _rng.randi_range(24, 35)
		var color := Color("#211d31")
		_box(x, y, 22, 25, color)
		_box(x + 4, y - 3, 14, 4, color)
		_box(x + 9, y - 7, 4, 8, color)
		_box(x + 10, y - 10, 2, 4, color)
		_box(x + 10, y + 4, 2, 5, Color("#41354f"))


func _pavement() -> void:
	_box(0, 41, 640, 264, FLOOR)
	var course_y := 40
	var course := 0
	while course_y < 304:
		var depth := (course_y - 40) / 264.0
		var height := roundi(lerpf(8.0, 17.0, depth))
		var x := -14 if course % 2 else 0
		while x < 640:
			var width := _rng.randi_range(18, 38) + roundi(depth * 13.0)
			var base: Color = STONE[_rng.randi_range(0, STONE.size() - 1)]
			_box(x, course_y, width - 1, height - 1, base)
			_box(x + 1, course_y, width - 3, 1, base.lightened(0.044))
			_box(x + 2, course_y + height - 2, width - 2, 1, base.darkened(0.11))
			for i in range(2):
				var fleck_x := x + _rng.randi_range(2, width - 3)
				var fleck_y := course_y + _rng.randi_range(2, height - 3)
				_box(fleck_x, fleck_y, _rng.randi_range(1, 3), 1, base.lightened(0.03))
			x += width
		course_y += height
		course += 1
	for i in range(22):
		var x := _rng.randi_range(278, 533)
		var y := _rng.randi_range(48, 298)
		_trace(Vector2i(x, y), Vector2i(x + 5, y + 2), JOINT)
		_trace(Vector2i(x + 5, y + 2), Vector2i(x + 8, y + 1), JOINT)
		if i % 4 == 0:
			_grass(Vector2i(x + 4, y + 1))
	for row in range(5):
		var y := 69 + row * 50
		_box(286, y - 18, 340, 1, Color("#3c3e56"))
		_box(286, y + 19, 340, 1, Color("#2d3046"))
		for x in [294, 505]:
			_poly(Vector2i(x, y), [Vector2i(-5, 0), Vector2i(0, -3), Vector2i(5, 0),
				Vector2i(0, 3)], Color("#39334f"))
			_pixel(Vector2i(x, y), Color("#524561"))
	_box(77, 49, 2, 249, Color("#45374f"))
	_box(79, 49, 1, 249, Color("#211b30"))
	for row in range(5):
		var y := 69 + row * 50
		_box(76, y - 10, 5, 21, Color("#292035"))
		for offset in [-11, 10]:
			_box(76, y + offset, 5, 2, BRASS.darkened(0.28))


func _gallery() -> void:
	_box(0, 35, 640, 7, JOINT)
	_box(0, 40, 640, 1, LAVENDER)
	_box(0, 42, 640, 3, INK)
	for x in range(-7, 641, 38):
		for step in range(5):
			var inset := step * 3
			var y := 35 - step * 3
			_box(x + inset, y, 4, 3, PAINT)
			_box(x + 29 - inset, y, 4, 3, PAINT)
			_pixel(Vector2i(x + inset + 1, y), LAVENDER)
			_pixel(Vector2i(x + 29 - inset, y), LAVENDER)
		_box(x + 13, 20, 7, 4, LAVENDER)
		_box(x + 15, 19, 3, 2, LIGHT.darkened(0.2))
		_box(x - 2, 34, 5, 5, PAINT)
		_box(x + 29, 34, 5, 5, PAINT)
		_box(x + 2, 41, 28, 1, Color("#3b324e"))
	for x in [32, 97, 274, 531, 630]:
		_pier(Vector2i(x, 47))


func _pier(at: Vector2i) -> void:
	var x := at.x
	var y := at.y
	_box(x - 8, y + 1, 21, 4, INK)
	_box(x - 8, y - 3, 16, 4, LAVENDER)
	_box(x - 6, y - 7, 12, 6, PAINT)
	_box(x - 5, y - 27, 10, 21, LAVENDER.darkened(0.16))
	_box(x - 4, y - 24, 2, 17, LIGHT.darkened(0.15))
	_box(x + 2, y - 24, 3, 17, JOINT)
	_box(x - 7, y - 29, 14, 4, PAINT)
	_box(x - 8, y - 30, 16, 1, LAVENDER)
	_box(x - 7, y - 4, 14, 1, LIGHT.darkened(0.15))


func _west_wall() -> void:
	_poly(Vector2i.ZERO, [Vector2i(0, 44), Vector2i(12, 53), Vector2i(13, 295),
		Vector2i(4, 305), Vector2i(0, 305)], Color("#201c31"))
	_box(12, 54, 2, 242, LAVENDER.darkened(0.2))
	_box(15, 55, 1, 238, JOINT)
	for y in range(62, 295, 17):
		_box(0, y, 13, 1, INK)
		_box(0, y + 1, 8, 1, PAINT)
	for pos in [Vector2i(16, 77), Vector2i(22, 126), Vector2i(8, 220),
			Vector2i(28, 263), Vector2i(36, 286), Vector2i(515, 291)]:
		_grass(pos)
		_grass(pos + Vector2i(5, 3))


func _slab(x: int, y: int, column: int) -> void:
	var at := Vector2i(x, y)
	_poly(at, [Vector2i(-29, -17), Vector2i(-25, -21), Vector2i(24, -21),
		Vector2i(28, -17), Vector2i(28, 16), Vector2i(24, 20), Vector2i(-25, 20),
		Vector2i(-29, 16)], INK)
	_poly(at, [Vector2i(-28, -16), Vector2i(-24, -20), Vector2i(23, -20),
		Vector2i(27, -16), Vector2i(27, 14), Vector2i(23, 18), Vector2i(-24, 18),
		Vector2i(-28, 14)], Color("#5e5973"))
	_poly(at, [Vector2i(-25, -14), Vector2i(-21, -18), Vector2i(20, -18),
		Vector2i(24, -14), Vector2i(24, 12), Vector2i(20, 16), Vector2i(-21, 16),
		Vector2i(-25, 12)], Color("#46445b"))
	_box(x - 22, y - 20, 44, 1, Color("#7b758f"))
	_box(x - 24, y + 17, 48, 1, Color("#282338"))
	_box(x - 21, y - 15, 42, 1, Color("#2e2d42"))
	_box(x - 21, y + 13, 42, 1, Color("#605872"))
	for side in [-1, 1]:
		for end in [-1, 1]:
			var corner := Vector2i(x + side * 21, y + end * 13)
			_box(corner.x - 1, corner.y - 1, 3, 3, Color("#55506a"))
			_pixel(corner, TARNISH)
	_emblem(at + Vector2i(0, 1), column, Color("#665d79"))
	_emblem(at, column, Color("#28293b"))
	for i in range(17):
		var fleck := Vector2i(_rng.randi_range(-21, 21), _rng.randi_range(-12, 12))
		if absi(fleck.x) > 13 or absi(fleck.y) > 9:
			_pixel(at + fleck, Color("#4b425f"))
	var crack := at + Vector2i(_rng.randi_range(-20, 13), 14)
	_trace(crack, crack + Vector2i(4, -3), Color("#292437"))
	_trace(crack + Vector2i(4, -3), crack + Vector2i(6, -2), Color("#292437"))


func _emblem(at: Vector2i, column: int, etch: Color) -> void:
	match column:
		0:
			# Laurel surrounding a Roman numeral.
			for sign_x in [-1, 1]:
				for i in range(4):
					var pos := at + Vector2i((9 - absi(i - 1)) * sign_x, i * 3 - 4)
					_trace(pos, pos + Vector2i(sign_x * 3, -2), etch)
					_pixel(pos + Vector2i(-sign_x, 1), etch)
			_box(at.x - 1, at.y - 5, 3, 1, etch)
			_box(at.x, at.y - 4, 1, 8, etch)
			_box(at.x - 1, at.y + 4, 3, 1, etch)
		1:
			# Eagle standard.
			for sign_x in [-1, 1]:
				_trace(at, at + Vector2i(sign_x * 11, -5), etch)
				for i in range(4):
					_trace(at + Vector2i(sign_x * (i * 2 + 3), -i - 1),
						at + Vector2i(sign_x * (i * 2 + 4), 3 - i), etch)
			_box(at.x, at.y - 5, 2, 13, etch)
			_box(at.x - 3, at.y + 7, 8, 1, etch)
		2:
			# Carved scutum with lightning marks.
			_trace(at + Vector2i(-5, -6), at + Vector2i(5, -6), etch)
			for sign_x in [-1, 1]:
				_trace(at + Vector2i(sign_x * 5, -6), at + Vector2i(sign_x * 4, 3), etch)
				_trace(at + Vector2i(sign_x * 4, 3), at + Vector2i(0, 7), etch)
			_trace(at + Vector2i(1, -4), at + Vector2i(-1, 0), etch)
			_trace(at + Vector2i(-1, 0), at + Vector2i(2, 0), etch)
			_trace(at + Vector2i(2, 0), at + Vector2i(-1, 4), etch)


func _altar() -> void:
	var at := Vector2i(45, 170)
	_poly(at, [Vector2i(-32, 9), Vector2i(-26, 0), Vector2i(24, 0), Vector2i(34, 10),
		Vector2i(34, 17), Vector2i(24, 23), Vector2i(-24, 23), Vector2i(-32, 17)], INK)
	for i in range(3):
		var w := 29 - 4 * i
		var y := 14 - i * 3
		_poly(at, [Vector2i(-w, y), Vector2i(-w + 7, y - 8), Vector2i(w - 7, y - 8),
			Vector2i(w, y), Vector2i(w - 6, y + 6), Vector2i(-w + 6, y + 6)],
			LAVENDER.darkened(0.18 - 0.04 * i))
		_box(at.x - w + 6, at.y + y + 4, w * 2 - 11, 1, LIGHT)
	_box(25, 166, 40, 9, JOINT)
	_box(22, 164, 46, 3, LAVENDER)
	_box(25, 165, 40, 1, LIGHT)
	_box(25, 174, 40, 1, LIGHT.darkened(0.2))
	_box(29, 168, 2, 6, TARNISH)
	_box(59, 168, 2, 6, TARNISH)
	_disc(Vector2i(45, 169), 4, Color("#273947"))
	_disc(Vector2i(45, 169), 2, Color("#5e9b96"))
	for y in [126, 213]:
		_pier(Vector2i(17, y + 9))


func _moonlight() -> void:
	for y in range(43, 304):
		var depth := (y - 43) / 261.0
		var far_wall := 1.0 - smoothstep(0.0, 0.37, depth)
		var foreground := smoothstep(0.78, 1.0, depth)
		for x in range(640):
			var px := float(x)
			var edge := smoothstep(0.59, 1.0, absf(px - 324.0) / 324.0)
			var shade := 0.16 + 0.32 * far_wall + 0.17 * foreground + edge * 0.34
			var source := _image.get_pixel(x, y)
			var stone := source.lerp(SHADOW, shade)
			var light := 0.0
			if x > 250:
				var projected_x := px + (y - 155.0) * 0.44
				for window: Vector4 in WINDOW_LIGHT:
					light = maxf(light, _window_light(projected_x, y, window))
			var relief := smoothstep(0.04, 0.34, source.get_luminance())
			_image.set_pixel(x, y, stone.lerp(MOON, light * relief * (1.0 - edge * 0.42)))


func _window_light(x: float, y: float, window: Vector4) -> float:
	var height := (y - window.y) / window.w
	if absf(height) >= 1.0:
		return 0.0
	var width := window.z * lerpf(0.73, 1.10, (height + 1.0) * 0.5)
	var offset := absf(x - window.x) / width
	# Two lancets meet at the apex. Broad penumbrae keep the tracery in the stone.
	var arch := smoothstep(-1.0, -0.31, height)
	var panel := 1.0 - smoothstep(0.54, 1.0, offset / maxf(0.05, arch))
	var mullion := lerpf(0.48, 1.0, smoothstep(0.045, 0.20, offset))
	var transom := lerpf(0.70, 1.0, smoothstep(0.015, 0.095, absf(height - 0.01)))
	var falloff := smoothstep(-0.91, -0.27, height) * (1.0 - smoothstep(0.24, 0.98, height))
	return panel * mullion * transom * falloff * 0.62


func _light(at: Vector2i, radius: Vector2i, tint: Color, intensity: float) -> void:
	var bounds := Rect2i(at - radius, radius * 2 + Vector2i.ONE).intersection(Rect2i(0, 43, 640, 260))
	for y in range(bounds.position.y, bounds.end.y):
		for x in range(bounds.position.x, bounds.end.x):
			var delta := Vector2(Vector2i(x, y) - at) / Vector2(radius)
			var energy := pow(maxf(0.0, 1.0 - delta.length_squared()), 2.4) * intensity
			if energy > 0.0:
				var stone := _image.get_pixel(x, y)
				# Inset joints retain their shadows as the stone catches the light.
				var reflectance := smoothstep(0.055, 0.38, stone.get_luminance())
				_image.set_pixel(x, y, stone.lerp(tint, energy * reflectance))


func _candlestick(at: Vector2i) -> void:
	var x := at.x
	var y := at.y
	_poly(at, [Vector2i(-4, 7), Vector2i(2, 5), Vector2i(16, 10), Vector2i(5, 11)], Color("#383038"))
	_box(x - 6, y + 6, 13, 2, INK)
	_box(x - 5, y + 5, 11, 2, Color("#8c6049"))
	_box(x - 4, y + 5, 7, 1, BRASS)
	_box(x - 2, y - 1, 5, 6, Color("#5c4240"))
	_box(x - 1, y - 1, 2, 7, OCHRE)
	_box(x - 4, y - 2, 9, 2, Color("#795039"))
	_box(x - 5, y - 3, 11, 1, Color("#dfab79"))
	_box(x - 2, y - 9, 5, 6, Color("#ac694a"))
	_box(x - 2, y - 9, 3, 6, Color("#e9be83"))
	_box(x - 3, y - 7, 1, 3, Color("#e9be83"))
	_pixel(at + Vector2i(0, -10), Color("#4e392e"))


func _candle(at: Vector2i) -> void:
	_box(at.x - 3, at.y, 7, 2, JOINT)
	_box(at.x - 2, at.y, 5, 1, BRASS)
	_box(at.x - 1, at.y - 4, 2, 4, Color("#bb9b86"))
	_pixel(at + Vector2i(0, -5), Color("#ffbe77"))


func _grass(at: Vector2i) -> void:
	for i in range(5):
		var dx := _rng.randi_range(-5, 5)
		var dy := _rng.randi_range(2, 7)
		_trace(at + Vector2i(roundi(dx / 3.0), 0), at + Vector2i(dx, -dy), GRASS[i % 3])


func _courtyard_growth() -> void:
	for at: Vector2i in [Vector2i(30, 112), Vector2i(61, 265), Vector2i(311, 94)]:
		_trace(at + Vector2i(-5, 0), at + Vector2i(5, 0), JOINT)
		_trace(at, at + Vector2i(1, -5), Color("#577666"))
		_trace(at + Vector2i(0, -2), at + Vector2i(-3, -3), Color("#456053"))
		_trace(at + Vector2i(1, -3), at + Vector2i(4, -4), Color("#637c63"))
		_box(at.x - 1, at.y - 6, 5, 2, Color("#be9652"))
		_box(at.x, at.y - 7, 3, 1, Color("#e4cb79"))
		_pixel(at + Vector2i(1, -6), Color("#f2d894"))

	var at := Vector2i(613, 198)
	_light(at + Vector2i(0, -3), Vector2i(12, 8), Color("#ce9867"), 0.27)
	_box(at.x - 6, at.y, 13, 1, JOINT)
	_box(at.x, at.y - 4, 2, 4, Color("#aa9994"))
	_box(at.x - 3, at.y - 6, 8, 2, Color("#a66e61"))
	_box(at.x - 1, at.y - 8, 4, 2, Color("#d39a76"))
	_pixel(at + Vector2i(1, -7), Color("#edd1a4"))
	_box(at.x + 6, at.y - 2, 1, 3, Color("#aa9994"))
	_box(at.x + 4, at.y - 3, 5, 2, Color("#a66e61"))
	_box(at.x + 5, at.y - 4, 3, 1, Color("#d39a76"))


func _foreground() -> void:
	_box(0, 304, 640, 56, Color("#181625"))
	_box(0, 303, 640, 2, JOINT)
	_box(0, 305, 640, 1, LAVENDER)
	for x in range(-6, 640, 19):
		_box(x, 306, 18, 4, PAINT)
		_box(x + 1, 306, 14, 1, LAVENDER.darkened(0.25))
		_pixel(Vector2i(x + 8, 308), TARNISH.darkened(0.3))
	for y in range(311, 360):
		_box(0, y, 640, 1, Color("#201b30").lerp(Color("#13121f"), (y - 311) / 49.0))
	for x in [6, 75, 540, 609, 633]:
		_poly(Vector2i(x, 358), [Vector2i(-9, 2), Vector2i(-7, -7), Vector2i(-2, -9),
			Vector2i(0, -20), Vector2i(3, -9), Vector2i(7, -6), Vector2i(9, 2)], INK)


func _disc(at: Vector2i, radius: int, color: Color) -> void:
	for y in range(-radius, radius + 1):
		var span := int(sqrt(float(radius * radius - y * y)))
		_box(at.x - span, at.y + y, span * 2 + 1, 1, color)


func _poly(at: Vector2i, points: Array[Vector2i], color: Color) -> void:
	var top := points[0].y
	var bottom := top
	for p in points:
		top = mini(top, p.y)
		bottom = maxi(bottom, p.y)
	for y in range(top, bottom + 1):
		var intersections: Array[float] = []
		for i in range(points.size()):
			var a := points[i]
			var b := points[(i + 1) % points.size()]
			if (a.y <= y and b.y > y) or (b.y <= y and a.y > y):
				intersections.append(lerpf(a.x, b.x, float(y - a.y) / (b.y - a.y)))
		intersections.sort()
		for i in range(0, intersections.size() - 1, 2):
			var left := ceili(intersections[i])
			var right := floori(intersections[i + 1])
			_box(at.x + left, at.y + y, right - left + 1, 1, color)


func _trace(from: Vector2i, to: Vector2i, color: Color) -> void:
	var delta := to - from
	var steps := maxi(absi(delta.x), absi(delta.y))
	for i in range(steps + 1):
		_pixel(Vector2i(Vector2(from).lerp(Vector2(to), float(i) / maxi(1, steps)).round()), color)


func _pixel(at: Vector2i, color: Color) -> void:
	if Rect2i(0, 0, 640, 360).has_point(at):
		_image.set_pixelv(at, color)


func _box(x: int, y: int, w: int, h: int, color: Color) -> void:
	if w > 0 and h > 0:
		_image.fill_rect(Rect2i(x, y, w, h).intersection(Rect2i(0, 0, 640, 360)), color)
