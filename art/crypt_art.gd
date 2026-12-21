extends RefCounted

const Court := preload("res://art/crypt_court.gd")
const Sprites := preload("res://art/crypt_sprites.gd")
const KINDS := ["archer", "guard", "sword", "knight", "hound", "necromancer"]
const INK := Color("#191426")
const LEATHER := Color("#71566a")
const BRONZE := Color("#ca9b70")
const SILVER := Color("#b8bbd0")
const EDGE := Color("#f2e7d8")
const MINT := Color("#8ae8d2")
const JADE := Color("#4b9f96")
const WARM := Color("#e09654")
const CREAM := Color("#fff0b4")
const KNIGHT_STRIDE := 64.0
const KNIGHT_SUPPORT := 0.64
const KNIGHT_SETTLE := 0.14
const KNIGHT_DARK := Color("#211926")
const KNIGHT_MAIL := Color("#494459")
const KNIGHT_STEEL := Color("#787989")
const KNIGHT_EDGE := Color("#b6b5be")
const KNIGHT_CLOTH := Color("#862e45")

class KnightTrack:
	var last_draw: float
	var last_step: float
	var x: float

var _court: ImageTexture
var _portraits := {}
var _legs := {}
var _guard_shield: Array[ImageTexture]
var _knight_shield: Array[ImageTexture]
var _arena_time := 0.0
var _knight_tracks: Dictionary[int, KnightTrack] = {}
var _hound_frames: Array[Array] = []
var _ghost: Array[ImageTexture]
var _glow: ImageTexture
var _mist: ImageTexture


func draw_arena(canvas: CanvasItem, time: float) -> void:
	_arena_time = time
	for key in _knight_tracks.keys():
		if time - _knight_tracks[key].last_draw > 0.40:
			_knight_tracks.erase(key)
	_setup(canvas)
	if _court == null:
		_court = Court.new().bake()
	canvas.draw_texture_rect(_court, Rect2(0, 0, 1280, 720), false)
	for i in range(Court.LAMPS.size()):
		var at := Vector2(Court.LAMPS[i]) * 2.0 + Vector2(0, -20)
		_flame(canvas, at, time, i * 2.17, 1.0)
	for i in range(Court.ALTAR_CANDLES.size()):
		var at := Vector2(Court.ALTAR_CANDLES[i]) * 2.0 + Vector2(0, -10)
		_flame(canvas, at, time, i * 1.63, 0.52)
	_halo(canvas, Vector2(90, 354), Vector2(183, 79), JADE, 0.28 + sin(time * 2.4) * 0.06)
	for i in 6:
		var age := fposmod(time * 0.69 + i * 0.31, 1.0)
		var at := _snap(Vector2(32 + i * 22 + sin(age * TAU + i) * 7, 375 - age * 38))
		canvas.draw_rect(Rect2(at, Vector2(2, 3)), Color(MINT, 0.58 * sin(age * PI)))
	_spirit(canvas, Vector2(52, 272), time, 0.3)
	_spirit(canvas, Vector2(128, 434), time, 2.5)
	_spirit(canvas, Vector2(1048, 565), time, 4.1)
	for i in range(6):
		var x := 326.0 + i * 135.0 + sin(time * 0.21 + i * 2.3) * 45.0
		var y := 595.0 - (i % 3) * 14.0 + sin(time * 0.43 + i) * 6.0
		_mist_bank(canvas, Vector2(x, y), Vector2(240, 21 + i % 3 * 6), 0.15)
	_mist_bank(canvas, Vector2(47 + sin(time * 0.24) * 20, 221),
		Vector2(151, 35), 0.12)
	_mist_bank(canvas, Vector2(1010 + sin(time * 0.19) * 34, 87),
		Vector2(255, 22), 0.15)


# Moving enables the hound's gallop and the knight's walk.
func draw_actor(canvas: CanvasItem, kind: String, feet: Vector2, time: float, attack: float,
		hurt: float, moving: bool = false) -> void:
	if kind not in KINDS:
		return
	_setup(canvas)
	var phase := clampf(attack, 0.0, 1.0)
	var wind := smoothstep(0.0, 0.46, phase) * (1.0 - smoothstep(0.47, 0.55, phase))
	var strike := smoothstep(0.46, 0.55, phase) * (1.0 - smoothstep(0.55, 0.90, phase))
	var flash := clampf(hurt, 0.0, 1.0)
	var idle := sin(time * (3.4 if kind == "hound" else 2.5) + feet.x * 0.037 + feet.y * 0.021)
	var origin := _snap(feet)
	var shadow_width := 61.0 if kind in ["hound", "necromancer"] else 48.0
	_halo(canvas, origin + Vector2(1, 1), Vector2(shadow_width + 23, 22), INK, 0.65)
	_halo(canvas, origin + Vector2(2, 1), Vector2(shadow_width, 11), Color("#100e19"), 0.7)
	if kind == "hound":
		_hound(canvas, origin, idle, wind, strike, flash, time, moving)
		return
	_cache_actor(kind)
	if kind == "knight":
		_knight(canvas, origin, feet, time, idle, wind, strike, flash, moving)
		return

	var body_x := int(round(strike * 3.0 - wind * 2.0))
	var body_y := -int(round((idle + 1.0) * 0.7 + wind))
	var legs: Array[ImageTexture] = _legs[kind]
	var torso: Array[ImageTexture] = _portraits[kind]
	var tall := kind == "necromancer"
	var hem := 17 if tall else 9
	var left := -15 if tall else -11
	var top := -hem - torso[0].get_height() + body_y
	var torso_at := Vector2i(left + body_x, top)
	var chest := Vector2i(body_x, body_y)
	# The lower sprite extends behind the moving waist. Its sole stays at the same anchor.
	_sprite(canvas, legs, origin, Vector2i(-10 if not tall else -15, -legs[0].get_height()), 1, flash)
	_sprite(canvas, torso, origin, torso_at, 1, flash)
	match kind:
		"archer":
			_bow(canvas, origin, chest, phase, wind, strike, flash)
		"guard":
			_spear(canvas, origin, chest + Vector2i(3, -20), wind, strike, flash)
			var shield_at := chest + Vector2i(-1 + roundi(strike * 3 - wind * 2),
				-25 - roundi(wind * 3) + roundi(strike * 2))
			_sprite(canvas, _guard_shield, origin, shield_at, 1, flash)
		"sword":
			_blade(canvas, origin, 1, chest + Vector2i(4, -20), wind, strike, flash, false)
		"necromancer":
			_staff(canvas, origin, chest, time, wind, strike, flash)


func draw_lifted(canvas: CanvasItem, kind: String, grip: Vector2, time: float, swing: float) -> void:
	_setup(canvas)
	_cache_actor(kind)
	var wobble := sin(time * 8.4) * 0.16 + sin(time * 15.0) * 0.04
	var anchor := _snap(grip + Vector2(0, sin(time * 11.0) * 2.0))
	_halo(canvas, anchor + Vector2(-9, -18), Vector2(139, 119), JADE, 0.40)
	for i in 5:
		var step := fposmod(time * 1.4 + i * 0.2, 1.0)
		var spark := anchor + Vector2(-42.0 + i * 18 + sin(step * TAU + i) * 8, -15 - step * 52)
		canvas.draw_rect(Rect2(_snap(spark), Vector2(3, 3)), Color(MINT, sin(step * PI) * 0.65))
	_grasp(canvas, anchor, false)
	var body := Transform2D(swing + wobble, Vector2.ONE * 1.18, 0.0, anchor)
	canvas.draw_set_transform_matrix(body)
	var sleeve := Color("#a65065") if kind == "sword" else Color("#687f99") if kind == "guard" else Color("#89718a")
	for side: int in [-1, 1]:
		var kick := sin(time * 21.0 + (PI if side < 0 else 0.0))
		var hip := Vector2i(side * 4, 13)
		var knee := hip + Vector2i(side * (3 + roundi(3 * kick)), 7 - roundi(kick * 3))
		var ankle := knee + Vector2i(roundi(kick * 5), 6 + roundi(kick * 2))
		var toe := ankle + Vector2i(4, roundi(kick * 2))
		_line(canvas, Vector2.ZERO, hip, knee, 6, INK, 1)
		_line(canvas, Vector2.ZERO, knee, ankle, 5, INK, 1)
		_line(canvas, Vector2.ZERO, hip, knee, 4, sleeve.darkened(0.38), 1)
		_line(canvas, Vector2.ZERO, knee, ankle, 2, sleeve.lightened(0.18), 1)
		_dot(canvas, Vector2.ZERO, knee, 3, sleeve, 1)
		_line(canvas, Vector2.ZERO, ankle, toe, 4, INK, 1)
		_line(canvas, Vector2.ZERO, ankle, toe, 2, Color("#988087"), 1)
	var rear_wave := sin(time * 16.0 + 1.6)
	var rear := Vector2i(-15 - roundi(rear_wave * 3), 3 - roundi(rear_wave * 8))
	_arm(canvas, Vector2.ZERO, Vector2i(-4, 2), Vector2i(-12, 8), rear, sleeve.darkened(0.25), EDGE, 1, 0.0)
	_sprite(canvas, _portraits[kind], Vector2.ZERO, Vector2i(-10, -11), 1, 0.0)
	var wave := sin(time * 17.0)
	var hand := Vector2i(14 + roundi(wave * 3.0), 9 - roundi(wave * 9.0))
	_arm(canvas, Vector2.ZERO, Vector2i(3, 1), Vector2i(10, 10 - roundi(wave * 4.0)),
		hand, sleeve, EDGE, 1, 0.0)
	if kind == "guard":
		canvas.draw_set_transform_matrix(body * Transform2D(rear_wave * 0.3, Vector2(rear) * 2.0))
		_sprite(canvas, _guard_shield, Vector2.ZERO, Vector2i(-7, -9), 1, 0.0)
	canvas.draw_set_transform_matrix(body * Transform2D(wave * 0.6, Vector2(hand) * 2.0))
	_lift_weapon(canvas, kind)
	canvas.draw_set_transform(Vector2.ZERO)
	_grasp(canvas, anchor, true)


func _lift_weapon(canvas: CanvasItem, kind: String) -> void:
	var zero := Vector2i.ZERO
	match kind:
		"sword":
			var base := Vector2i(2, -3)
			var tip := Vector2i(14, -17)
			_line(canvas, Vector2.ZERO, base, tip, 5, INK, 1)
			_line(canvas, Vector2.ZERO, base, tip, 3, SILVER, 1)
			_line(canvas, Vector2.ZERO, base - Vector2i(1, 1), tip, 1, EDGE, 1)
			_line(canvas, Vector2.ZERO, Vector2i(-2, -6), Vector2i(5, 0), 2, BRONZE, 1)
			_dot(canvas, Vector2.ZERO, Vector2i(-2, 3), 2, BRONZE, 1)
		"guard":
			_line(canvas, Vector2.ZERO, Vector2i(-6, 13), Vector2i(6, -18), 3, INK, 1)
			_line(canvas, Vector2.ZERO, Vector2i(-6, 13), Vector2i(6, -18), 1, BRONZE, 1)
			_line(canvas, Vector2.ZERO, Vector2i(6, -15), Vector2i(9, -24), 4, SILVER, 1)
			_line(canvas, Vector2.ZERO, Vector2i(6, -15), Vector2i(9, -24), 1, EDGE, 1)
		"archer":
			_line(canvas, Vector2.ZERO, Vector2i(-2, -12), Vector2i(-2, 12), 1, EDGE, 1)
			var stave := [Vector2i(-2, -12), Vector2i(2, -9), Vector2i(4, -4), zero,
				Vector2i(4, 4), Vector2i(2, 9), Vector2i(-2, 12)]
			for i in stave.size() - 1:
				_line(canvas, Vector2.ZERO, stave[i], stave[i + 1], 3, INK, 1)
				_line(canvas, Vector2.ZERO, stave[i], stave[i + 1], 1, BRONZE, 1)
	_dot(canvas, Vector2.ZERO, zero, 2, EDGE, 1)


func _grasp(canvas: CanvasItem, origin: Vector2, front: bool) -> void:
	var shade := Color("#446d65")
	var half_tone := Color("#a3bb9b")
	var bone := Color("#efe8be")
	if not front:
		var cuff := PackedVector2Array([Vector2(-56, -49), Vector2(-45, -57), Vector2(-31, -51),
			Vector2(-19, -34), Vector2(-29, -19), Vector2(-44, -25)])
		for i in cuff.size():
			cuff[i] += origin
		canvas.draw_colored_polygon(cuff, Color("#252032"))
		_line(canvas, origin, Vector2i(-24, -25), Vector2i(-15, -15), 12, INK, 1)
		_line(canvas, origin, Vector2i(-24, -25), Vector2i(-15, -15), 9, shade, 1)
		_line(canvas, origin, Vector2i(-23, -26), Vector2i(-11, -16), 6, half_tone, 1)
		_line(canvas, origin, Vector2i(-24, -24), Vector2i(-18, -30), 3, BRONZE, 1)
		_bone_finger(canvas, origin, [Vector2i(-16, -16), Vector2i(-13, -9), Vector2i(-7, -4)], shade, half_tone)
		_bone_finger(canvas, origin, [Vector2i(-12, -18), Vector2i(-7, -15), Vector2i(-2, -9)],
			shade, half_tone)
		return
	_bone_finger(canvas, origin, [Vector2i(-11, -19), Vector2i(0, -19), Vector2i(5, -12),
		Vector2i(4, -4), Vector2i(0, 0)], shade, bone)
	_bone_finger(canvas, origin, [Vector2i(-19, -15), Vector2i(-13, -7), Vector2i(-8, -1),
		Vector2i(-2, 1)], shade, bone)
	_dot(canvas, origin, Vector2i(1, 0), 1, Color("#e3ffcf"), 1)


func _bone_finger(canvas: CanvasItem, origin: Vector2, joints: Array[Vector2i], shade: Color, bone: Color) -> void:
	for i in joints.size() - 1:
		var width := 5 if i == 0 else 4
		_line(canvas, origin, joints[i], joints[i + 1], width, INK, 1)
		_line(canvas, origin, joints[i], joints[i + 1], width - 2, shade, 1)
		_line(canvas, origin, joints[i] + Vector2i(0, -1), joints[i + 1] + Vector2i(0, -1),
			1, bone, 1)
		_dot(canvas, origin, joints[i], 2, bone, 1)


func _setup(canvas: CanvasItem) -> void:
	if canvas.texture_filter != CanvasItem.TEXTURE_FILTER_NEAREST:
		canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if _glow != null:
		return
	_glow = _soft_texture(Vector2i(48, 32), false)
	_mist = _soft_texture(Vector2i(90, 14), true)
	_ghost = Sprites.new().bake(Sprites.GHOST, Sprites.GHOST_PALETTE)


func _cache_actor(kind: String) -> void:
	if _portraits.has(kind):
		return
	var painter := Sprites.new()
	_portraits[kind] = painter.bake(Sprites.BODIES[kind], Sprites.PALETTES[kind], kind == "knight")
	if Sprites.LEGS.has(kind):
		var rows: Array = Sprites.LEGS[kind]
		var seam: String = rows[0]
		# Inset the underlap so it cannot add an outline beyond the upper costume.
		var first := seam.length() - seam.lstrip(".").length()
		var last := seam.rstrip(".").length()
		var overlap := seam.substr(first + 2, last - first - 4)
		var join := ".".repeat(first + 2) + overlap + ".".repeat(seam.length() - last + 2)
		_legs[kind] = painter.bake([join, join, join] + rows, Sprites.PALETTES[kind])
	match kind:
		"guard":
			_guard_shield = painter.bake(Sprites.GUARD_SHIELD, Sprites.GUARD_SHIELD_PALETTE)
		"knight":
			_knight_shield = painter.bake(Sprites.KNIGHT_SHIELD, Sprites.PALETTES[kind], true)


func _soft_texture(size: Vector2i, mist: bool) -> ImageTexture:
	var im := Image.create(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in range(size.y):
		for x in range(size.x):
			var p := Vector2((x + 0.5) * 2.0 / size.x - 1.0, (y + 0.5) * 2.0 / size.y - 1.0)
			var opacity := pow(maxf(0.0, 1.0 - p.length_squared()), 2.7)
			if mist:
				opacity *= 0.58 + sin(x * 0.29 + y * 0.73) * 0.25 + sin(x * 0.79) * 0.13
				opacity = floorf(opacity * 12.0) / 12.0
			im.set_pixel(x, y, Color(1, 1, 1, opacity))
	return ImageTexture.create_from_image(im)


func _snap(point: Vector2) -> Vector2:
	return (point / 2.0).round() * 2.0


func _halo(canvas: CanvasItem, center: Vector2, size: Vector2, color: Color, alpha: float) -> void:
	canvas.draw_texture_rect(_glow, Rect2(_snap(center - size * 0.5), size), false,
		Color(color, alpha))


func _mist_bank(canvas: CanvasItem, center: Vector2, size: Vector2, alpha: float) -> void:
	canvas.draw_texture_rect(_mist, Rect2(_snap(center - size * 0.5), size), false,
		Color("#9a91b6", alpha))


func _flame(canvas: CanvasItem, at: Vector2, time: float, seed: float, scale: float) -> void:
	var flicker := sin(time * 10.0 + seed) * 0.65 + sin(time * 23.0 + seed * 4.0) * 0.35
	_halo(canvas, at, Vector2(124, 68) * scale, WARM, 0.15 + 0.047 * flicker)
	_halo(canvas, at, Vector2(42, 39) * scale, WARM, 0.22 + 0.05 * flicker)
	var tip := Vector2i(roundi(flicker * 1.6), -roundi(4.0 * scale + flicker))
	_line(canvas, at, Vector2i(0, -1), tip, 2 if scale > 0.7 else 1, Color("#f3a354"), 1)
	_dot(canvas, at, Vector2i(0, -2), 1, CREAM, 1)
	_dot(canvas, at, tip, 1, Color("#ffe1a1"), 1)
	if sin(time * 3.0 + seed) > 0.55:
		var y := -3 - floori(fposmod(time * 5.0 + seed, 6.0))
		_dot(canvas, at, Vector2i(roundi(flicker), y), 1, Color(WARM, 0.55), 1)


func _spirit(canvas: CanvasItem, at: Vector2, time: float, phase: float) -> void:
	var center := _snap(at + Vector2(sin(time * 0.71 + phase) * 8.0,
		sin(time * 1.15 + phase) * 9.0))
	var opacity := 0.46 + sin(time * 1.7 + phase) * 0.10
	_halo(canvas, center, Vector2(79, 56), JADE, opacity * 0.70)
	_sprite(canvas, _ghost, center, Vector2i(-8, -11), 1, 0.0, opacity)
	for i in range(3):
		var step := fposmod(time * 4.0 + phase + i * 4.0, 12.0)
		var pos := Vector2i(roundi(sin(step * 0.6 + i) * 8.0), 9 - int(step))
		_dot(canvas, center, pos, 1, Color(MINT, (1.0 - step / 12.0) * 0.55), 1)


func _sprite(canvas: CanvasItem, frames: Array[ImageTexture], origin: Vector2, offset: Vector2i,
		facing: int, flash: float, opacity: float = 1.0, height: int = 0) -> void:
	var base: ImageTexture = frames[0]
	var width := base.get_width() * 2
	var left := offset.x * 2 if facing == 1 else -offset.x * 2 - width
	var sprite_height := base.get_height() if height == 0 else height
	var rect := Rect2(origin + Vector2(left, offset.y * 2), Vector2(width, sprite_height * 2))
	canvas.draw_texture_rect(base, rect, false, Color(1, 1, 1, opacity))
	if flash > 0.0:
		canvas.draw_texture_rect(frames[1], rect, false, Color(1, 1, 1, flash * opacity))


func _dot(canvas: CanvasItem, origin: Vector2, at: Vector2i, width: int, color: Color,
		facing: int) -> void:
	var x := at.x - (width >> 1)
	if facing == -1:
		x = -x - width
	var size := Vector2.ONE * (2 * width)
	canvas.draw_rect(Rect2(origin + Vector2(x * 2, (at.y - (width >> 1)) * 2), size), color)


func _line(canvas: CanvasItem, origin: Vector2, a: Vector2i, b: Vector2i, width: int,
		color: Color, facing: int) -> void:
	var x := a.x
	var y := a.y
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if a.x < b.x else -1
	var sy := 1 if a.y < b.y else -1
	var error := dx + dy
	while true:
		_dot(canvas, origin, Vector2i(x, y), width, color, facing)
		if x == b.x and y == b.y:
			break
		var twice := 2 * error
		if twice >= dy:
			error += dy
			x += sx
		if twice <= dx:
			error += dx
			y += sy


func _arm(canvas: CanvasItem, origin: Vector2, shoulder: Vector2i, elbow: Vector2i,
		hand: Vector2i, sleeve: Color, glove: Color, facing: int, flash: float) -> void:
	var shade := INK.lerp(EDGE, flash * 0.48)
	var fabric := sleeve.lerp(EDGE, flash * 0.67)
	_line(canvas, origin, shoulder, elbow, 6, shade, facing)
	_line(canvas, origin, elbow, hand, 5, shade, facing)
	_line(canvas, origin, shoulder, elbow, 4, fabric, facing)
	_line(canvas, origin, elbow, hand, 3, fabric.darkened(0.12), facing)
	_line(canvas, origin, shoulder + Vector2i(0, -1), elbow + Vector2i(0, -1),
		1, fabric.lightened(0.26), facing)
	_dot(canvas, origin, hand, 3, glove.lerp(EDGE, flash * 0.68), facing)
	_dot(canvas, origin, hand + Vector2i(0, -1), 1, glove.lightened(0.32), facing)


func _bow(canvas: CanvasItem, origin: Vector2, chest: Vector2i, phase: float,
		wind: float, strike: float, flash: float) -> void:
	var aim := smoothstep(0.0, 0.29, phase) * (1.0 - smoothstep(0.74, 1.0, phase))
	var pull := smoothstep(0.11, 0.545, phase) * (1.0 - smoothstep(0.545, 0.575, phase))
	var grip := chest + Vector2i(11 + roundi(8 * aim - 4 * strike), -17 - roundi(9 * aim))
	var top := grip + Vector2i(-3 - roundi(wind * 3), -13)
	var bottom := grip + Vector2i(-3 - roundi(wind * 3), 13)
	var nock := grip + Vector2i(-4 - roundi(pull * 13) + roundi(strike * 2), 0)
	var shoulder := chest + Vector2i(2, -23)
	_arm(canvas, origin, shoulder, shoulder + Vector2i(5, 5), grip,
		Color("#68516e"), Color("#d1a986"), 1, flash)
	_line(canvas, origin, top, nock, 1, Color("#b5a6a9"), 1)
	_line(canvas, origin, nock, bottom, 1, Color("#b5a6a9"), 1)
	var stave := [top, grip + Vector2i(1, -9), grip + Vector2i(2, -5), grip,
		grip + Vector2i(2, 5), grip + Vector2i(1, 9), bottom]
	for i in range(stave.size() - 1):
		_line(canvas, origin, stave[i], stave[i + 1], 3, INK, 1)
		_line(canvas, origin, stave[i], stave[i + 1], 1,
			BRONZE.lerp(EDGE, flash * 0.66), 1)
	_dot(canvas, origin, top, 2, Color("#9b7f86"), 1)
	_dot(canvas, origin, bottom, 2, Color("#9b7f86"), 1)
	if phase > 0.03 and phase < 0.55:
		_line(canvas, origin, nock, grip + Vector2i(7, 0), 1, BRONZE, 1)
		_dot(canvas, origin, grip + Vector2i(7, 0), 2, SILVER, 1)
	var rear := Vector2i(roundi(lerpf(chest.x - 3, nock.x, aim)), roundi(lerpf(-15 + chest.y,
		nock.y, aim)))
	_arm(canvas, origin, shoulder + Vector2i(-5, -1), rear + Vector2i(-3, 5), rear,
		Color("#89718a"), Color("#cea27c"), 1, flash)
	if phase >= 0.55 and phase < 0.66:
		var flare := 1.0 - smoothstep(0.55, 0.66, phase)
		_spark(canvas, origin, grip + Vector2i(7, 0), CREAM, flare, 1)


func _spear(canvas: CanvasItem, origin: Vector2, shoulder: Vector2i, wind: float,
		strike: float, flash: float) -> void:
	var hand := shoulder + Vector2i(6 + roundi(strike * 13 - wind * 5), 3)
	var angle := lerpf(-1.2, -0.08, maxf(wind * 0.62, strike))
	var direction := Vector2.from_angle(angle)
	var tip := hand + Vector2i((direction * 21).round())
	var base := hand - Vector2i((direction * 12).round())
	var socket := tip - Vector2i((direction * 6).round())
	_line(canvas, origin, base, socket, 3, INK, 1)
	_line(canvas, origin, base, socket, 1, BRONZE.lerp(EDGE, flash * 0.64), 1)
	_line(canvas, origin, socket, tip, 5, INK, 1)
	_line(canvas, origin, socket, tip, 3, SILVER.lerp(EDGE, flash), 1)
	_line(canvas, origin, socket, tip, 1, EDGE, 1)
	_dot(canvas, origin, tip + Vector2i(direction.round()), 1, EDGE, 1)
	_arm(canvas, origin, shoulder, shoulder + Vector2i(4, 5), hand,
		Color("#687a91"), Color("#a69a92"), 1, flash)


func _blade(canvas: CanvasItem, origin: Vector2, facing: int, shoulder: Vector2i, wind: float,
		strike: float, flash: float, heavy: bool, carry: float = 0.0) -> void:
	var hand := shoulder + Vector2i(7 - roundi(wind * 7) + roundi(strike * 11 + carry * 2.0),
		3 - roundi(wind * 9 + strike * 4))
	var angle := -0.71 - wind * 1.96 + strike * 0.79 + carry * 0.23
	var axis := Vector2.from_angle(angle)
	var crossbar := axis.orthogonal()
	var base := hand + Vector2i((axis * 3).round())
	var tip := hand + Vector2i((axis * (21.0 if heavy else 19.0)).round())
	var inner := tip - Vector2i((axis * 2).round())
	_arm(canvas, origin, shoulder, shoulder + Vector2i(4, 6), hand,
		Color("#78657b"), Color("#ac8e91"), facing, flash)
	_line(canvas, origin, base, inner, 6 if heavy else 5, INK, facing)
	_line(canvas, origin, base, inner, 4 if heavy else 3, SILVER.lerp(EDGE, flash), facing)
	_line(canvas, origin, base + Vector2i(0, -1), tip, 1, EDGE, facing)
	var cross := Vector2i((crossbar * 3).round())
	_line(canvas, origin, base - cross, base + cross, 2, INK, facing)
	_line(canvas, origin, base - cross, base + cross, 1, BRONZE, facing)
	_dot(canvas, origin, hand - Vector2i((axis * 3).round()), 2, BRONZE, facing)
	if strike > 0.7:
		var lighter := Color(EDGE, (strike - 0.7) * 1.5)
		_line(canvas, origin, tip + Vector2i(-5, -9), tip + Vector2i(3, -4), 1, lighter, facing)
		_line(canvas, origin, tip + Vector2i(3, -4), tip + Vector2i(4, 2), 1, lighter, facing)


func _knight(canvas: CanvasItem, origin: Vector2, feet: Vector2, time: float, idle: float,
		wind: float, strike: float, flash: float, moving: bool) -> void:
	# The scene uses a constant time offset per fighter. Keep that fighter's landing pose
	# through the strike, so the feet cannot snap into a different stance when the walk ends.
	var key := roundi((time - _arena_time) * 1000.0)
	var track: KnightTrack = _knight_tracks.get(key)
	if moving:
		if track == null:
			track = KnightTrack.new()
			_knight_tracks[key] = track
		track.last_step = _arena_time
		track.x = feet.x
	var walked := track != null and absf(track.x - feet.x) <= 12.0
	var weight := 0.0
	if walked:
		track.last_draw = _arena_time
		weight = 1.0 - smoothstep(0.0, KNIGHT_SETTLE, _arena_time - track.last_step)
	var gait := fposmod(-feet.x / KNIGHT_STRIDE, 1.0)
	var transfer := cos(gait * TAU * 2.0)
	var carry := sin(gait * TAU - 0.85) * weight
	var body := Vector2i(roundi(2.3 * weight - 2.0 * wind + 3.0 * strike),
		roundi(lerpf(-(idle + 1.0) * 0.55, transfer * 1.2, weight) + wind - 0.7 * strike))
	var back := Vector3(-5, 0, 0)
	var front := Vector3(5, 0, 0)
	if walked:
		back = _knight_step(fposmod(gait + 0.5, 1.0), -1.2)
		front = _knight_step(gait, 1.2)
		back *= Vector3(1.0, weight, weight)
		front *= Vector3(1.0, weight, weight)
	_knight_leg(canvas, origin, body + Vector2i(-4, -11), back, false, flash)
	_knight_leg(canvas, origin, body + Vector2i(5, -11), front, true, flash)

	var crest := body + Vector2i(3, -33)
	var trail := Vector2i(-8 - roundi(weight * 4.0), -4 + roundi(carry * 2.0 + wind * 3.0))
	var fold := crest + Vector2i(-4, -5)
	_line(canvas, origin, crest, fold, 5, KNIGHT_DARK, -1)
	_line(canvas, origin, fold, crest + trail, 5, KNIGHT_DARK, -1)
	_line(canvas, origin, crest, fold, 3, KNIGHT_CLOTH.lightened(0.15), -1)
	_line(canvas, origin, fold, crest + trail, 3, KNIGHT_CLOTH, -1)
	_line(canvas, origin, fold + Vector2i(0, -1), crest + trail + Vector2i(0, -1), 1, Color("#c46068"), -1)

	_blade(canvas, origin, -1, body + Vector2i(-5, -20), wind, strike, flash, true, -carry)
	_sprite(canvas, _portraits["knight"], origin, body + Vector2i(-11, -37), -1, flash)
	var drag := sin(gait * TAU * 2.0 - 1.05) * weight
	var shield := body + Vector2i(-2 + roundi(strike * 4.0 + carry * 1.7),
		-24 + roundi(wind * 2.0 + drag * 1.4))
	_sprite(canvas, _knight_shield, origin, shield, -1, flash)


func _knight_step(phase: float, stagger: float) -> Vector3:
	# During support the foot travels backwards by the exact distance the torso covers.
	var reach := KNIGHT_STRIDE * KNIGHT_SUPPORT * 0.25
	if phase <= KNIGHT_SUPPORT:
		var planted := phase / KNIGHT_SUPPORT
		return Vector3(lerpf(reach, -reach, planted) + stagger, 0, -smoothstep(0.78, 1.0, planted))
	var swing := (phase - KNIGHT_SUPPORT) / (1.0 - KNIGHT_SUPPORT)
	var lift := sin(swing * PI)
	return Vector3(lerpf(-reach, reach, smoothstep(0.0, 1.0, swing)) + stagger,
		lift * 4.6, lerpf(-1.0, 1.0, swing) * lift)


func _knight_leg(canvas: CanvasItem, origin: Vector2, hip: Vector2i, step: Vector3,
		near: bool, flash: float) -> void:
	var ankle := Vector2i(roundi(step.x), -3 - roundi(step.y))
	var knee := Vector2i(roundi((hip.x + ankle.x) * 0.5 + 2.0 + step.y * 0.75),
		roundi((hip.y + ankle.y) * 0.5 - step.y * 0.23))
	var toe := ankle + Vector2i(4, 1 + roundi(step.z))
	var heel := ankle + Vector2i(-2, 1)
	var mail := KNIGHT_MAIL.lerp(EDGE, flash * 0.55)
	var plate := (KNIGHT_STEEL if near else KNIGHT_MAIL).lerp(EDGE, flash * 0.65)
	var edge := (KNIGHT_EDGE if near else KNIGHT_STEEL).lerp(EDGE, flash * 0.65)
	_line(canvas, origin, hip, knee, 6, KNIGHT_DARK, -1)
	_line(canvas, origin, knee, ankle, 5, KNIGHT_DARK, -1)
	_line(canvas, origin, hip, knee, 4, mail, -1)
	_line(canvas, origin, knee, ankle, 3, plate, -1)
	_line(canvas, origin, knee + Vector2i(1, 0), ankle + Vector2i(1, 0), 1, edge, -1)
	_dot(canvas, origin, knee, 4, KNIGHT_DARK, -1)
	_dot(canvas, origin, knee, 3, plate, -1)
	_dot(canvas, origin, knee + Vector2i(1, -1), 1, edge, -1)
	_line(canvas, origin, heel, toe, 3, KNIGHT_DARK, -1)
	_line(canvas, origin, heel + Vector2i(0, -1), toe + Vector2i(0, -1), 1, edge, -1)


func _hound(canvas: CanvasItem, origin: Vector2, idle: float, wind: float, strike: float,
		flash: float, time: float, moving: bool) -> void:
	if _hound_frames.is_empty():
		var painter := Sprites.new()
		var palette: String = Sprites.PALETTES["hound"]
		_hound_frames.append(painter.bake(Sprites.HOUND_BODY + Sprites.HOUND_STANCE, palette, true))
		for legs: Array in Sprites.HOUND_GALLOP:
			_hound_frames.append(painter.bake(Sprites.HOUND_BODY + legs, palette, true))
	var frames: Array[ImageTexture] = _hound_frames[0]
	var height := frames[0].get_height() + roundi(idle * 0.65 - wind * 2.0 + strike)
	if moving:
		var stride := floori(fposmod(time * 3.0, 1.0) * Sprites.HOUND_GALLOP.size())
		frames = _hound_frames[1 + stride]
		var lift := 1 if stride == 0 else 0
		origin.y -= lift * 2
	var shift := roundi(strike * 8.0 - wind * 3.0)
	_sprite(canvas, frames, origin, Vector2i(-19 + shift, -height), -1, flash, 1.0, height)
	var eye := Vector2i(9 + shift, -height + 8)
	_halo(canvas, origin + Vector2(-eye.x * 2, eye.y * 2), Vector2(28, 19), JADE, 0.27)
	_dot(canvas, origin, eye, 1, MINT.lerp(CREAM, sin(time * 5.1) * 0.25 + strike * 0.5), -1)
	if strike > 0.7:
		_line(canvas, origin, Vector2i(15 + shift, -13), Vector2i(23 + shift, -9), 1,
			Color(MINT, strike * 0.4), -1)


func _staff(canvas: CanvasItem, origin: Vector2, chest: Vector2i, time: float, wind: float,
		strike: float, flash: float) -> void:
	var shoulder := chest + Vector2i(7, -35)
	var hand := shoulder + Vector2i(8 + roundi(strike * 6 - wind * 3), 7)
	var head := hand + Vector2i(roundi(strike * 6 - wind * 4), -20)
	var ferrule := hand + Vector2i(-3, 25)
	_line(canvas, origin, ferrule, head, 4, INK, 1)
	_line(canvas, origin, ferrule, head, 2, Color("#806275").lerp(EDGE, flash * 0.66), 1)
	_line(canvas, origin, ferrule, ferrule + Vector2i(0, -4), 1, BRONZE, 1)
	_arm(canvas, origin, shoulder, shoulder + Vector2i(4, 9), hand,
		Color("#65477d"), Color("#77b6a5"), 1, flash)
	for side in [-1, 1]:
		var notch := head + Vector2i(side * 3, 3)
		var crook := head + Vector2i(side * 5, -2)
		_line(canvas, origin, head + Vector2i(0, 6), notch, 3, INK, 1)
		_line(canvas, origin, notch, crook, 3, INK, 1)
		_line(canvas, origin, notch, crook, 1, BRONZE, 1)
		_dot(canvas, origin, crook + Vector2i(0, -1), 1, CREAM, 1)
	_halo(canvas, origin + Vector2(head * 2), Vector2(55, 64) * (1.0 + strike * 0.54),
		JADE, 0.44 + sin(time * 3.7) * 0.09 + strike * 0.28)
	_dot(canvas, origin, head, 5, Color("#2e786f"), 1)
	_dot(canvas, origin, head, 3, JADE, 1)
	_dot(canvas, origin, head + Vector2i(0, -1), 2, MINT, 1)
	_dot(canvas, origin, head + Vector2i(0, -2), 1, Color("#e0ffe0"), 1)
	for i in range(4):
		var angle := time * 2.6 + TAU * i / 4.0
		var orbit := Vector2(cos(angle) * (8.0 + strike * 6.0), sin(angle) * 5.0)
		_dot(canvas, origin, head + Vector2i(orbit.round()), 1,
			Color(MINT, 0.48 + sin(angle) * 0.27), 1)
	if strike > 0.68:
		_spark(canvas, origin, head, MINT, strike, 1)


func _spark(canvas: CanvasItem, origin: Vector2, at: Vector2i, tint: Color, power: float,
		facing: int) -> void:
	_halo(canvas, origin + Vector2(at.x * facing, at.y) * 2.0,
		Vector2(50, 39), tint, power * 0.55)
	for axis in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1)]:
		var end: Vector2i = at + axis * (2 + roundi(power * 4.0))
		_line(canvas, origin, at + axis * 2, end, 1, Color(tint, power), facing)
	_dot(canvas, origin, at, 2, Color(EDGE, power), facing)
