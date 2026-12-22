extends RefCounted

const Court := preload("res://art/crypt_court.gd")
const Sprites := preload("res://art/crypt_sprites.gd")
const Villagers := preload("res://art/crypt_villagers.gd")
const Giant := preload("res://art/crypt_giant.gd")
const Gait := preload("res://art/crypt_gait.gd")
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
const BONES := Color("#f0d8bb")
const BONE_LIGHT := Color("#fff4d6")
const BONE_SHADE := Color("#b89ab1")
const SOCKET := Color("#2c2235")
const SCARF := Color("#c74957")
const HOOD := Color("#715182")
const ALLIES := ["sword", "archer", "guard"]
const BOW_TIP := Vector2i(26, -19)
const BOW_RELEASE := 0.55
const BOW_SECOND_DELAY := 0.115
const BOW_HOLD_PHASE := BOW_RELEASE + BOW_SECOND_DELAY / 0.48
const KNIGHT_DARK := Color("#211926")
const KNIGHT_MAIL := Color("#494459")
const KNIGHT_STEEL := Color("#787989")
const KNIGHT_EDGE := Color("#b6b5be")
const KNIGHT_CLOTH := Color("#862e45")

var _court: ImageTexture
var _portraits := {}
var _legs := {}
var _guard_shield: Array[ImageTexture]
var _skulls := {}
var _jaws := {}
var _ribcage: Array[ImageTexture]
var _pelvis: Array[ImageTexture]
var _knight_shield: Array[ImageTexture]
var _arena_time := 0.0
var _gait_tracks: Dictionary[int, Gait] = {}
var _hound_stance: Array[ImageTexture]
var _hound_body: Array[ImageTexture]
var _ghost: Array[ImageTexture]
var _glow: ImageTexture
var _mist: ImageTexture
var _villagers := Villagers.new()
var _giant := Giant.new()


func draw_arena(canvas: CanvasItem, time: float) -> void:
	_arena_time = time
	_villagers.prune(time)
	for key in _gait_tracks.keys():
		if time - _gait_tracks[key].last_seen > 0.40:
			_gait_tracks.erase(key)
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


func draw_actor(canvas: CanvasItem, kind: String, feet: Vector2, time: float, attack: float,
		hurt: float, moving: bool = false, actor_id: int = 0, recoil_age: float = -1.0) -> void:
	if kind not in KINDS and kind not in Villagers.KINDS and kind != "giant":
		return
	_setup(canvas)
	var phase := clampf(attack, 0.0, 1.0)
	var wind := smoothstep(0.0, 0.46, phase) * (1.0 - smoothstep(0.47, 0.55, phase))
	var strike := smoothstep(0.46, 0.55, phase) * (1.0 - smoothstep(0.55, 0.90, phase))
	var flash := clampf(hurt, 0.0, 1.0)
	var idle := sin(time * (3.4 if kind == "hound" else 2.5) + feet.x * 0.037 + feet.y * 0.021)
	var origin := _snap(feet)
	var gait := _enemy_gait(kind, actor_id, feet.x, moving)
	if kind == "giant":
		origin.x = snappedf(feet.x, 4.0)
		_giant.draw(self, canvas, origin, time, wind, strike, flash, gait)
		return
	var shadow_width := 61.0 if kind in ["hound", "necromancer"] else 48.0
	_halo(canvas, origin + Vector2(1, 1), Vector2(shadow_width + 23, 22), INK, 0.65)
	_halo(canvas, origin + Vector2(2, 1), Vector2(shadow_width, 11), Color("#100e19"), 0.7)
	if kind in Villagers.KINDS:
		_villagers.draw(self, canvas, kind, origin, time, phase, wind, strike, flash, gait, actor_id)
		return
	if kind == "hound":
		_hound(canvas, origin, idle, wind, strike, flash, time, gait)
		return
	_cache_actor(kind)
	if kind == "knight":
		_knight(canvas, origin, idle, wind, strike, flash, gait)
		return
	var chest := Vector2i(roundi(strike * 3.0 - wind * 2.0), -roundi((idle + 1.0) * 0.7 + wind))
	if kind in ALLIES:
		_skeleton(canvas, origin, kind, chest, time, phase, wind, strike, flash, recoil_age)
		return
	var legs: Array[ImageTexture] = _legs[kind]
	var torso: Array[ImageTexture] = _portraits[kind]
	# The lower sprite extends behind the moving waist. Its sole stays at the same anchor.
	_sprite(canvas, legs, origin, Vector2i(-15, -legs[0].get_height()), 1, flash)
	var torso_at := chest + Vector2i(-15, -17 - torso[0].get_height())
	_sprite(canvas, torso, origin, torso_at, 1, flash)
	_staff(canvas, origin, chest, time, wind, strike, flash)


func draw_lifted(canvas: CanvasItem, kind: String, grip: Vector2, time: float, swing: float) -> void:
	if kind not in ALLIES:
		return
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
	var chest := Vector2i(5, 9)
	_skeleton_cloth(canvas, Vector2.ZERO, kind, chest, time * 2.5, 0.7)
	for side: int in [-1, 1]:
		var kick := sin(time * 21.0 + (PI if side < 0 else 0.0))
		var hip := chest + Vector2i(side * 4, 10)
		var knee := hip + Vector2i(side * (3 + roundi(3 * kick)), 5 - roundi(kick * 3))
		var ankle := knee + Vector2i(roundi(kick * 5), 5 + roundi(kick * 2))
		_bone_leg(canvas, Vector2.ZERO, hip, knee, ankle, kick, side > 0, 0.0)
	var rear_wave := sin(time * 16.0 + 1.6)
	var rear := Vector2i(-11 - roundi(rear_wave * 3), 4 - roundi(rear_wave * 7))
	_bone_arm(canvas, Vector2.ZERO, chest + Vector2i(-5, 1), Vector2i(-7, 13), rear, false, 0.0)
	_skeleton_body(canvas, Vector2.ZERO, kind, chest, time, 0.0, 0.0, true)
	var wave := sin(time * 17.0)
	var hand := Vector2i(17 + roundi(wave * 3.0), 13 - roundi(wave * 9.0))
	if kind == "guard":
		hand += Vector2i(4, 3)
	_bone_arm(canvas, Vector2.ZERO, chest + Vector2i(5, 2), Vector2i(12, 18 - roundi(wave * 4.0)),
		hand, true, 0.0)
	if kind == "guard":
		canvas.draw_set_transform_matrix(body * Transform2D(rear_wave * 0.3, Vector2(rear) * 2.0))
		_sprite(canvas, _guard_shield, Vector2.ZERO, Vector2i(-18, -10), 1, 0.0)
		_shield_grip(canvas, Vector2.ZERO, Vector2i.ZERO, 0.0)
	canvas.draw_set_transform_matrix(body * Transform2D(wave * 0.46, Vector2(hand) * 2.0))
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
	if _portraits.has(kind) or _skulls.has(kind):
		return
	var painter := Sprites.new()
	if kind in ALLIES:
		_skulls[kind] = painter.bake(Sprites.SKULLS[kind], Sprites.SKELETON_PALETTE)
		_jaws[kind] = painter.bake(Sprites.JAWS[kind], Sprites.SKELETON_PALETTE)
		if _ribcage.is_empty():
			_ribcage = painter.bake(Sprites.RIBCAGE, Sprites.SKELETON_PALETTE)
			_pelvis = painter.bake(Sprites.PELVIS, Sprites.SKELETON_PALETTE)
		if kind == "guard":
			_guard_shield = painter.bake(Sprites.GUARD_SHIELD, Sprites.GUARD_SHIELD_PALETTE)
		return
	_portraits[kind] = painter.bake(Sprites.BODIES[kind], Sprites.PALETTES[kind], kind == "knight")
	if kind == "knight":
		_knight_shield = painter.bake(Sprites.KNIGHT_SHIELD, Sprites.PALETTES[kind], true)
	else:
		var rows: Array = Sprites.LEGS[kind]
		var seam: String = rows[0]
		# Inset the underlap so it cannot add an outline beyond the upper costume.
		var first := seam.length() - seam.lstrip(".").length()
		var last := seam.rstrip(".").length()
		var overlap := seam.substr(first + 2, last - first - 4)
		var join := ".".repeat(first + 2) + overlap + ".".repeat(seam.length() - last + 2)
		_legs[kind] = painter.bake([join, join, join] + rows, Sprites.PALETTES[kind])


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


func arrow_release_tip(feet: Vector2) -> Vector2:
	return _snap(feet) + Vector2(BOW_TIP) * 2.0 + Vector2.ONE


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


func _skeleton(canvas: CanvasItem, origin: Vector2, kind: String, body: Vector2i, time: float,
		phase: float, wind: float, strike: float, flash: float, recoil_age: float) -> void:
	var gag := kind == "archer" and recoil_age >= 0.0 and recoil_age < 0.65
	var surprise := 1.0 - smoothstep(0.48, 0.65, recoil_age) if gag else 0.0
	var chest := body + Vector2i(0, -20)
	if gag:
		chest = Vector2i(roundi(-2.0 * surprise), -20 - roundi(surprise))
	_skeleton_cloth(canvas, origin, kind, chest, time, wind + strike)
	var spread := 6 if kind == "guard" else 4
	var hips := chest + Vector2i(0, 11)
	_bone_leg(canvas, origin, hips + Vector2i(-3, 1), Vector2i(-spread, -6), Vector2i(-spread - 1, -3),
		0.0, false, flash)
	_bone_leg(canvas, origin, hips + Vector2i(3, 1), Vector2i(spread - 1 + roundi(strike * 2), -6),
		Vector2i(spread, -3), 0.0, true, flash)
	match kind:
		"sword":
			var boast := roundi(2.0 * sin(time * 3.8))
			_bone_arm(canvas, origin, chest + Vector2i(-4, 1), chest + Vector2i(-9, 5),
				chest + Vector2i(-7, 8 - boast), false, flash)
	_skeleton_body(canvas, origin, kind, chest, time, flash, surprise, false, wind)
	match kind:
		"sword":
			_blade(canvas, origin, 1, chest + Vector2i(5, 0), wind, strike, flash, false)
		"guard":
			_spear(canvas, origin, chest + Vector2i(6, 1), wind, strike, flash)
			var grip := chest + Vector2i(-5 - roundi(strike * 2 - wind), 4 - roundi(wind * 2))
			_bone_arm(canvas, origin, chest + Vector2i(-5, 1), chest + Vector2i(-10, 6), grip, true, flash)
			_sprite(canvas, _guard_shield, origin, grip + Vector2i(-18, -11), 1, flash)
			_shield_grip(canvas, origin, grip, flash)
		"archer":
			_bow(canvas, origin, chest, time, phase, flash, recoil_age if gag else -1.0)


func _shield_grip(canvas: CanvasItem, origin: Vector2, grip: Vector2i, flash: float) -> void:
	_dot(canvas, origin, grip, 4, INK, 1)
	_line(canvas, origin, grip + Vector2i(-2, -1), grip + Vector2i(1, 0), 2, BONES.lerp(EDGE, flash), 1)
	_dot(canvas, origin, grip + Vector2i(-2, -1), 1, BONE_LIGHT, 1)
	_dot(canvas, origin, grip + Vector2i(-1, 1), 1, BONE_SHADE, 1)


func _skeleton_cloth(canvas: CanvasItem, origin: Vector2, kind: String, chest: Vector2i,
		time: float, effort: float) -> void:
	var sway := sin(time * 6.1)
	match kind:
		"sword":
			var knot := chest + Vector2i(-4, -2)
			var fold := chest + Vector2i(-10, roundi(sway) - 2)
			var tip := chest + Vector2i(-17 - roundi(effort * 2.0), roundi(sway * 2.0 - effort * 5.0))
			_line(canvas, origin, knot, fold, 5, INK, 1)
			_line(canvas, origin, fold, tip, 5, INK, 1)
			_line(canvas, origin, knot, fold, 3, SCARF.lightened(0.25), 1)
			_line(canvas, origin, fold, tip, 3, SCARF, 1)
			_line(canvas, origin, fold, tip + Vector2i(3, 4), 2, SCARF.darkened(0.25), 1)
		"archer":
			var hem := chest + Vector2i(-10, 5 + roundi(sway))
			_line(canvas, origin, chest + Vector2i(-7, -7), hem, 7, INK, 1)
			_line(canvas, origin, chest + Vector2i(-7, -7), hem, 5, HOOD.darkened(0.24), 1)
			_line(canvas, origin, chest + Vector2i(-7, -6), hem + Vector2i(-1, -1), 2, HOOD, 1)


func _skeleton_body(canvas: CanvasItem, origin: Vector2, kind: String, chest: Vector2i, time: float,
		flash: float, surprise: float, lifted: bool, effort: float = 0.0) -> void:
	var bob := roundi(sin(time * 4.1 + 1.8) * 0.58)
	var head := chest + Vector2i(-9 - roundi(surprise * 2.0), -18 + bob)
	if kind == "guard":
		head += Vector2i(0, -1)
	_line(canvas, origin, chest + Vector2i(1, -6), chest + Vector2i(1, 2), 3, BONE_SHADE, 1)
	_sprite(canvas, _ribcage, origin, chest + Vector2i(-7, 0), 1, flash)
	_sprite(canvas, _pelvis, origin, chest + Vector2i(-5, 9), 1, flash)
	if kind == "sword":
		_line(canvas, origin, chest + Vector2i(-6, -1), chest + Vector2i(4, -2), 3, SCARF, 1)
		_dot(canvas, origin, chest + Vector2i(-5, -2), 3, SCARF.lightened(0.22), 1)
	elif kind == "archer":
		_dot(canvas, origin, chest + Vector2i(-5, 0), 3, HOOD.lightened(0.14), 1)
	else:
		_dot(canvas, origin, chest + Vector2i(-5, 0), 4, Color("#557987"), 1)
	var jaw_y := roundi(surprise * 3.0 + effort + (1.6 if lifted else 0.0)
		+ maxf(0.0, sin(time * (14.0 if lifted else 4.5)) * 0.85))
	var jaw := head + Vector2i(4 if kind != "archer" else 6, (15 if kind == "guard" else 14) + jaw_y)
	_sprite(canvas, _skulls[kind], origin, head, 1, flash)
	var hinge := jaw - Vector2i(0, jaw_y + 2)
	if jaw_y > 0:
		canvas.draw_rect(Rect2(origin + Vector2((hinge + Vector2i(2, 1)) * 2),
			Vector2(2 * (10 if kind != "archer" else 8), 2 * (jaw_y + 1))), SOCKET)
	_line(canvas, origin, hinge + Vector2i(1, 0), jaw + Vector2i(1, 2), 2, BONE_SHADE, 1)
	_sprite(canvas, _jaws[kind], origin, jaw, 1, flash)
	var blink := fposmod(time + (0.8 if kind == "archer" else 0.0), 3.7) > 3.59
	if not blink or lifted or surprise > 0.1:
		var left_eye := Vector2i(6, 8)
		var right_eye := Vector2i(14, 8)
		if kind == "guard":
			left_eye = Vector2i(9, 10)
			right_eye = Vector2i(15, 9)
		elif kind == "archer":
			left_eye = Vector2i(9, 7)
			right_eye = Vector2i(15, 8)
		var glance := Vector2i(-1 if surprise > 0.3 else roundi(sin(time * 2.1) * 0.68), 0)
		_dot(canvas, origin, head + left_eye + glance, 1, MINT.lerp(EDGE, flash), 1)
		_dot(canvas, origin, head + right_eye + glance, 1, MINT.lerp(EDGE, flash), 1)


func _bone_segment(canvas: CanvasItem, origin: Vector2, start: Vector2i, end: Vector2i,
		lit: bool, flash: float) -> void:
	var rim := (BONES if lit else BONE_SHADE).lerp(EDGE, flash)
	_line(canvas, origin, start, end, 4, INK, 1)
	_line(canvas, origin, start, end, 2, rim, 1)
	_dot(canvas, origin, start, 3, rim, 1)
	_dot(canvas, origin, end, 3, rim, 1)
	if lit:
		_line(canvas, origin, start - Vector2i(1, 0), end - Vector2i(1, 0), 1, BONE_LIGHT, 1)


func _bone_forearm(canvas: CanvasItem, origin: Vector2, elbow: Vector2i, hand: Vector2i,
		lit: bool, flash: float) -> void:
	_bone_segment(canvas, origin, elbow, hand, lit, flash)
	var finger := Vector2i(1 if hand.x >= elbow.x else -1, 1)
	_dot(canvas, origin, hand, 3, INK, 1)
	_dot(canvas, origin, hand, 2, BONES.lerp(EDGE, flash), 1)
	_dot(canvas, origin, hand + finger, 1, BONE_LIGHT, 1)


func _bone_arm(canvas: CanvasItem, origin: Vector2, shoulder: Vector2i, elbow: Vector2i,
		hand: Vector2i, lit: bool, flash: float) -> void:
	_bone_segment(canvas, origin, shoulder, elbow, lit, flash)
	_bone_forearm(canvas, origin, elbow, hand, lit, flash)


func _bone_leg(canvas: CanvasItem, origin: Vector2, hip: Vector2i, knee: Vector2i,
		ankle: Vector2i, kick: float, lit: bool, flash: float) -> void:
	var toe := ankle + Vector2i(3, 1 + roundi(kick * 1.8))
	_bone_segment(canvas, origin, hip, knee, lit, flash)
	_bone_segment(canvas, origin, knee, ankle, lit, flash)
	_dot(canvas, origin, knee, 4, INK, 1)
	_dot(canvas, origin, knee, 3, BONES.lerp(EDGE, flash), 1)
	_dot(canvas, origin, knee - Vector2i(1, 1), 1, BONE_LIGHT, 1)
	_bone_segment(canvas, origin, ankle, toe, lit, flash)
	_dot(canvas, origin, toe, 1, BONE_LIGHT, 1)


func _bow(canvas: CanvasItem, origin: Vector2, chest: Vector2i, time: float, phase: float,
		flash: float, recoil_age: float) -> void:
	var gag := recoil_age >= 0.0
	var settle := smoothstep(0.48, 0.65, recoil_age) if gag else 0.0
	var aim := (1.0 - settle) if gag else smoothstep(0.0, 0.24, phase) * (1.0 - smoothstep(0.72, 1.0, phase))
	var pull := 0.0 if gag else smoothstep(0.08, 0.44, phase) * (1.0 - smoothstep(BOW_RELEASE, 0.58, phase))
	var brace := smoothstep(0.33, 0.44, phase) * (1.0 - smoothstep(BOW_HOLD_PHASE, 0.94, phase))
	if gag:
		brace = 1.0 - smoothstep(BOW_SECOND_DELAY, 0.23, recoil_age)
	var tremble := roundi(sin(time * 58.0) * pull * pull * (1.0 - brace))
	var hand_at := chest + Vector2i(13 + roundi(9.0 * aim), 7 - roundi(10.0 * aim) + tremble)
	var grip := Vector2i(Vector2(hand_at).lerp(Vector2(BOW_TIP - Vector2i(8, 0)), brace).round())
	var front_elbow := chest + Vector2i(10, 6 - roundi(aim * 6.0))
	var front_shoulder := chest + Vector2i(5, 1)
	var shoulder := chest + Vector2i(-4, 1)
	var elbow := chest + Vector2i(-9 - roundi(pull * 5.0), 7 - roundi(aim * 8.0))
	var catching_hand := grip
	if gag:
		# Hook the bow against the hip to free the forward hand for the catch.
		var tuck := smoothstep(0.16, 0.30, recoil_age) * (1.0 - smoothstep(0.49, 0.60, recoil_age))
		grip = Vector2i(Vector2(grip).lerp(Vector2(chest + Vector2i(10, 7)), tuck).round())
		var forearm := _archer_recoil(canvas, origin, shoulder, elbow, recoil_age, settle, flash)
		var catch_weight := smoothstep(0.21, 0.34, recoil_age) * (1.0 - smoothstep(0.48, 0.56, recoil_age))
		var reach := Vector2i(maxi(chest.x - 17, forearm.x), forearm.y + 2)
		catching_hand = Vector2i(Vector2(grip).lerp(Vector2(reach), catch_weight).round())
		front_elbow = Vector2i(Vector2(front_elbow).lerp(Vector2(chest + Vector2i(1, 7)), catch_weight).round())
		if tuck > 0.18:
			_dot(canvas, origin, grip, 3, HOOD, 1)
	_bone_arm(canvas, origin, front_shoulder, front_elbow, catching_hand, true, flash)
	var top := grip + Vector2i(-4 - roundi(pull * 4.0), -12)
	var bottom := grip + Vector2i(-4 - roundi(pull * 4.0), 12)
	var nock := grip + Vector2i(-4 - roundi(pull * 24.0), 0)
	var string_at := grip + Vector2i(-4, 0) if gag else nock
	_line(canvas, origin, top, string_at, 1, Color("#cfbbc5"), 1)
	_line(canvas, origin, string_at, bottom, 1, Color("#cfbbc5"), 1)
	var stave := [top, grip + Vector2i(0, -9), grip + Vector2i(3, -5), grip + Vector2i(4, 0),
		grip + Vector2i(3, 5), grip + Vector2i(0, 9), bottom]
	for i in stave.size() - 1:
		_line(canvas, origin, stave[i], stave[i + 1], 3, INK, 1)
		_line(canvas, origin, stave[i], stave[i + 1], 1, BRONZE.lerp(EDGE, flash), 1)
	if not gag or catching_hand.distance_squared_to(grip) < 4:
		_dot(canvas, origin, grip, 2, BONE_LIGHT, 1)
	var loaded := (recoil_age < BOW_SECOND_DELAY) if gag else (phase > 0.03 and phase < BOW_RELEASE)
	if loaded:
		var tip := grip + Vector2i(8, 0)
		_line(canvas, origin, string_at, tip, 1, BRONZE, 1)
		_dot(canvas, origin, tip, 1, SILVER, 1)

	if not gag:
		var hand := Vector2i(Vector2(chest + Vector2i(1, 9)).lerp(Vector2(nock), aim).round())
		_bone_arm(canvas, origin, shoulder, elbow, hand, false, flash)
	var release_glow := 0.0
	if gag:
		var since_shot := recoil_age if recoil_age < BOW_SECOND_DELAY else recoil_age - BOW_SECOND_DELAY
		release_glow = 1.0 - smoothstep(0.0, 0.075, since_shot)
	elif phase >= BOW_RELEASE:
		release_glow = 1.0 - smoothstep(BOW_RELEASE, 0.66, phase)
	if release_glow > 0.0:
		_spark(canvas, origin + Vector2.ONE, BOW_TIP, CREAM, release_glow, 1)


func _archer_recoil(canvas: CanvasItem, origin: Vector2, shoulder: Vector2i,
		elbow: Vector2i, age: float, settle: float, flash: float) -> Vector2i:
	var toss := smoothstep(0.0, 0.17, age) * (1.0 - smoothstep(0.23, 0.48, age))
	var socket := elbow + Vector2i(-roundi(toss * 4.0), roundi(toss * 3.0))
	_bone_segment(canvas, origin, shoulder, socket, false, flash)
	var joint := socket + Vector2i(-roundi(toss * 17.0), -roundi(toss * 12.0))
	var forearm := Vector2(9, -3).rotated(-toss * 2.0).lerp(Vector2(10, 2), settle)
	var hand := joint + Vector2i(forearm.round())
	_bone_forearm(canvas, origin, joint, hand, true, flash)
	if age < 0.48:
		var axis := forearm.normalized()
		for spread in [-0.93, -0.13, 0.72]:
			var tip := hand + Vector2i((axis.rotated(spread) * (4.0 if spread < 0.0 else 3.5)).round())
			_line(canvas, origin, hand, tip, 3, INK, 1)
			_line(canvas, origin, hand, tip, 1, BONE_LIGHT, 1)
	if age < 0.10:
		_spark(canvas, origin, socket, MINT, 1.0 - age / 0.10, 1)
	elif age >= 0.48 and age < 0.61:
		_spark(canvas, origin, socket, BONE_LIGHT, 1.0 - (age - 0.48) / 0.13, 1)
		var tick := roundi((age - 0.48) * 42.0)
		_line(canvas, origin, socket + Vector2i(-5 - tick, -6 - tick),
			socket + Vector2i(-8 - tick, -9 - tick), 1, MINT, 1)
	return joint + Vector2i((forearm * 0.56).round())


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
	_bone_arm(canvas, origin, shoulder, shoulder + Vector2i(4, 5), hand, true, flash)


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
	if heavy:
		_arm(canvas, origin, shoulder, shoulder + Vector2i(4, 6), hand,
			Color("#78657b"), Color("#ac8e91"), facing, flash)
	else:
		_bone_arm(canvas, origin, shoulder, shoulder + Vector2i(4, 6), hand, true, flash)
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


func _enemy_gait(kind: String, actor_id: int, x: float, moving: bool) -> Gait:
	if kind not in Villagers.KINDS and kind not in ["knight", "giant", "hound"]:
		return null
	if actor_id == 0:
		return Gait.new(kind, x, _arena_time) if moving else null
	var gait: Gait = _gait_tracks.get(actor_id)
	if gait != null and (gait.kind != kind or _arena_time < gait.last_seen or absf(gait.last_position - x) > 80.0):
		_gait_tracks.erase(actor_id)
		gait = null
	if gait == null:
		if not moving:
			return null
		gait = Gait.new(kind, x, _arena_time)
		_gait_tracks[actor_id] = gait
	gait.update(x, _arena_time, moving)
	return gait


func _knight(canvas: CanvasItem, origin: Vector2, idle: float, wind: float, strike: float,
		flash: float, gait: Gait) -> void:
	var phase := gait.phase if gait != null else 0.0
	var weight := gait.weight if gait != null else 0.0
	var transfer := cos(phase * TAU * 2.0)
	var carry := sin(phase * TAU - 0.85) * weight
	var body := Vector2i(roundi(2.3 * weight - 2.0 * wind + 3.0 * strike),
		roundi(lerpf(-(idle + 1.0) * 0.55, transfer * 1.2, weight) + wind - 0.7 * strike))
	var back := gait.foot(1) if gait != null else Vector2i(5, 0)
	var front := gait.foot(0) if gait != null else Vector2i(-5, 0)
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
	var drag := sin(phase * TAU * 2.0 - 1.05) * weight
	var shield := body + Vector2i(-2 + roundi(strike * 4.0 + carry * 1.7),
		-24 + roundi(wind * 2.0 + drag * 1.4))
	_sprite(canvas, _knight_shield, origin, shield, -1, flash)


func _knight_leg(canvas: CanvasItem, origin: Vector2, hip: Vector2i, step: Vector2i,
		near: bool, flash: float) -> void:
	# The knight's artwork is authored facing right and mirrored by _line.
	var ankle := Vector2i(-step.x, -3 + step.y)
	var knee := Gait.knee(Vector2i(-hip.x, hip.y), Vector2i(-ankle.x, ankle.y), -step.y)
	knee.x = -knee.x
	var toe := ankle + Vector2i(4, 1)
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
		flash: float, time: float, gait: Gait) -> void:
	if _hound_stance.is_empty():
		var painter := Sprites.new()
		var palette: String = Sprites.PALETTES["hound"]
		_hound_stance = painter.bake(Sprites.HOUND_BODY + Sprites.HOUND_STANCE, palette, true)
		_hound_body = painter.bake(Sprites.HOUND_BODY, palette, true)
	var frames := _hound_stance
	var height := frames[0].get_height() + roundi(idle * 0.65 - wind * 2.0 + strike)
	var shift := roundi(strike * 8.0 - wind * 3.0)
	if gait != null:
		height += roundi(1.4 * cos(gait.phase * TAU * 2.0) * gait.weight)
		for paw in range(4):
			var front := paw % 2 == 0
			var near := paw >= 2
			var hip := Vector2i((-5 if front else 6) - shift, 12 - height)
			var foot := gait.foot(paw) + Vector2i(0, -2)
			_hound_leg(canvas, origin, hip, foot, front, near, flash)
		frames = _hound_body
	_sprite(canvas, frames, origin, Vector2i(-19 + shift, -height), -1, flash, 1.0,
		height if gait == null else 0)
	var eye := Vector2i(9 + shift, -height + 8)
	_halo(canvas, origin + Vector2(-eye.x * 2, eye.y * 2), Vector2(28, 19), JADE, 0.27)
	_dot(canvas, origin, eye, 1, MINT.lerp(CREAM, sin(time * 5.1) * 0.25 + strike * 0.5), -1)
	if strike > 0.7:
		_line(canvas, origin, Vector2i(15 + shift, -13), Vector2i(23 + shift, -9), 1,
			Color(MINT, strike * 0.4), -1)


func _hound_leg(canvas: CanvasItem, origin: Vector2, hip: Vector2i, paw: Vector2i,
		front: bool, near: bool, flash: float) -> void:
	var knee := (hip + paw) / 2 + Vector2i(2 if front else -3, -1)
	var shade := Color("#201926").lerp(EDGE, flash * 0.44)
	var fur := (Color("#766177") if near else Color("#4d3e55")).lerp(EDGE, flash * 0.67)
	_line(canvas, origin, hip, knee, 6 if not front else 5, shade, 1)
	_line(canvas, origin, knee, paw, 4, shade, 1)
	_line(canvas, origin, hip, knee, 4 if not front else 3, fur, 1)
	_line(canvas, origin, knee, paw, 2, fur, 1)
	_line(canvas, origin, paw + Vector2i(1, 0), paw + Vector2i(-2, 0), 3, shade, 1)
	_line(canvas, origin, paw, paw + Vector2i(-2, 0), 1, fur, 1)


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
