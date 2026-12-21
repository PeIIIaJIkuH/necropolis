extends RefCounted

const INK := Color("#10101e")
const JOINT := Color("#171627")
const LAVENDER := Color("#484064")
const FLOOR := Color("#25243b")
const PAINT := Color("#302b46")
const LIGHT := Color("#665675")
const COLD := Color("#536779")
const TARNISH := Color("#71605e")
const BRASS := Color("#a17b5e")
const OCHRE := Color("#cf9362")
const STONE := [
	Color("#29263e"), Color("#2e2944"), Color("#312b48"), Color("#282741"),
	Color("#2c2a43"), Color("#322e48"), Color("#2a2940")
]
const GRASS := [Color("#29353d"), Color("#38444a"), Color("#454b55")]
const LAMPS := [Vector2i(105, 48), Vector2i(105, 102), Vector2i(105, 152),
	Vector2i(105, 202), Vector2i(105, 252), Vector2i(105, 302),
	Vector2i(524, 101), Vector2i(524, 251), Vector2i(633, 52), Vector2i(633, 290)]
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
	for lamp in LAMPS:
		_lantern(lamp)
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
	for row in range(22):
		var y := 40 + row * 12
		var x := -19 if row % 2 else 0
		while x < 640:
			var width := _rng.randi_range(17, 42)
			var base: Color = STONE[_rng.randi_range(0, STONE.size() - 1)]
			_box(x, y, width - 1, 11, base)
			_box(x + 1, y, width - 3, 1, base.lightened(0.075))
			_box(x + 2, y + 10, width - 2, 1, base.darkened(0.15))
			for i in range(5):
				var fleck_x := x + _rng.randi_range(2, width - 3)
				var fleck_y := y + _rng.randi_range(2, 9)
				_box(fleck_x, fleck_y, _rng.randi_range(1, 3), 1, base.lightened(0.045))
			x += width
	for i in range(34):
		var x := _rng.randi_range(278, 533)
		var y := _rng.randi_range(48, 298)
		_trace(Vector2i(x, y), Vector2i(x + 5, y + 2), JOINT)
		_trace(Vector2i(x + 5, y + 2), Vector2i(x + 8, y + 1), JOINT)
		if i % 4 == 0:
			_grass(Vector2i(x + 4, y + 1))
	for row in range(5):
		var y := 69 + row * 50
		_box(286, y - 18, 340, 1, Color("#343047"))
		_box(286, y + 19, 340, 1, Color("#201f32"))
		for x in range(305, 527, 34):
			_box(x - 3, y + 19, 7, 1, Color("#41374f"))
			_pixel(Vector2i(x, y + 18), LAVENDER)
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
		Vector2i(-28, 14)], Color("#4a405e"))
	_poly(at, [Vector2i(-25, -14), Vector2i(-21, -18), Vector2i(20, -18),
		Vector2i(24, -14), Vector2i(24, 12), Vector2i(20, 16), Vector2i(-21, 16),
		Vector2i(-25, 12)], Color("#34304a"))
	_box(x - 22, y - 20, 44, 1, Color("#645571"))
	_box(x - 24, y + 17, 48, 1, Color("#292339"))
	_box(x - 21, y - 15, 42, 1, Color("#423953"))
	_box(x - 21, y + 13, 42, 1, Color("#30283f"))
	for side in [-1, 1]:
		for end in [-1, 1]:
			var corner := Vector2i(x + side * 21, y + end * 13)
			_box(corner.x - 1, corner.y - 1, 3, 3, Color("#55506a"))
			_pixel(corner, TARNISH)
	_emblem(at + Vector2i(0, -1), column)
	for i in range(17):
		var fleck := Vector2i(_rng.randi_range(-21, 21), _rng.randi_range(-12, 12))
		if absi(fleck.x) > 13 or absi(fleck.y) > 9:
			_pixel(at + fleck, Color("#433b54"))
	var crack := at + Vector2i(_rng.randi_range(-20, 13), 14)
	_trace(crack, crack + Vector2i(4, -3), Color("#292437"))
	_trace(crack + Vector2i(4, -3), crack + Vector2i(6, -2), Color("#292437"))


func _emblem(at: Vector2i, column: int) -> void:
	var etch := Color("#494059")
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


func _lantern(at: Vector2i) -> void:
	var x := at.x
	var y := at.y
	_box(x - 6, y + 3, 13, 3, JOINT)
	_box(x - 5, y + 2, 11, 2, TARNISH.darkened(0.35))
	_box(x - 2, y - 5, 5, 7, BRASS.darkened(0.35))
	_box(x - 3, y - 6, 7, 1, BRASS)
	_box(x - 1, y - 7, 3, 1, OCHRE)
	_box(x - 1, y - 4, 3, 4, Color("#dd9860"))
	_pixel(at + Vector2i(0, -3), Color("#ffdfa0"))


func _candle(at: Vector2i) -> void:
	_box(at.x - 2, at.y, 5, 1, JOINT)
	_box(at.x - 1, at.y - 4, 2, 4, Color("#bb9b86"))
	_pixel(at + Vector2i(0, -5), Color("#ffbe77"))


func _grass(at: Vector2i) -> void:
	for i in range(5):
		var dx := _rng.randi_range(-5, 5)
		var dy := _rng.randi_range(2, 7)
		_trace(at + Vector2i(roundi(dx / 3.0), 0), at + Vector2i(dx, -dy), GRASS[i % 3])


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
