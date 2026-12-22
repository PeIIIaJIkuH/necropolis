extends RefCounted

const Sprites := preload("res://art/crypt_sprites.gd")
const KINDS := ["militia", "peasant", "hunter", "elder"]
# Ink, boot, skin shade / light, hair, three cloth values, trim, metal, steel, ivory.
const PALETTES := {
	"militia": "211824 4f3434 b47152 e6ab73 513033 563747 934b50 c27859 d3a469 5d596a 9598a3 f9d7a5",
	"peasant": "211824 5a3a33 b36c4b edb17a 7b4735 564542 8f774c c0a061 e4bd73 595760 a8abb2 f8d5a3",
	"hunter": "1d1923 3e3236 a1644b d49666 493234 283838 40625a 638275 bc995f 5a646c a2aaab e1ba8f",
	"elder": "251827 56353f b77459 f1b78b 92818b 49293f 7d3855 ad5367 e3ad60 695064 d4babb ffdfad",
}
const BODIES := {
	"militia": [
		".........1111111...",
		".......11aaaaaab1..",
		"......1abbbbbbbba1.",
		".....1abbbbbbaaab1.",
		".....1aaabaaaaaab1.",
		"....1aabaaaaaaabaa1",
		"...1111111aaaaaaab1",
		"....1433411aaaabb1.",
		"...14413441aaaaab1.",
		"...13444441aabbb1..",
		"....1335551abb11...",
		".....15531ab11.....",
		".....1668711.......",
		"....16778876611....",
		"...167888877aa1....",
		"...17788887abbb1...",
		"...16778877aaaa1...",
		"...16778777aab1....",
		"....1677777aab1....",
		"....16787666a1.....",
		"....1722229921.....",
		"...16777766661.....",
		"...11111111111.....",
	],
	"peasant": [
		"........11111......",
		"......119999811....",
		".....19999988881...",
		"....199998888881...",
		"..11999888888111...",
		".199998888888881...",
		".11111111111111....",
		"...14434143551.....",
		"..144134443551.....",
		"..134444443551.....",
		"...1345333551......",
		"....13335551.......",
		".....1867711.......",
		"....188877761......",
		"...18888877661.....",
		"...18898887661.....",
		"....1889877761.....",
		"....1889876761.....",
		"....1888876761.....",
		"....1677777661.....",
		"....1222222911.....",
		"....1677666661.....",
		"....1111111111.....",
	],
	"hunter": [
		".........11111.....",
		".......118888711...",
		"......1888877761...",
		".....188877777761..",
		"....1887777777761..",
		"...188771167777761.",
		"..1881114516777761.",
		"..1111443416777761.",
		"...144134411677761.",
		"...134443335167761.",
		"....13335555167761.",
		".....155555116761..",
		".....188811177661..",
		"....1888877777661..",
		"...1888877787661...",
		"...1788777987661...",
		"...1778779227661...",
		"....17779227761....",
		"....17792277761....",
		"....1722277761.....",
		"....1222292221.....",
		"....1777666661.....",
		"....1111111111.....",
	],
	"elder": [
		".......11111111.....",
		".....118888888711...",
		"....1888887887771...",
		"...188888788877761..",
		"...188888888877761..",
		"..1999999c99999991..",
		"..1111111111111111..",
		"...144b41555551.....",
		"..1441344445551.....",
		"..134444443b551.....",
		"...1bb5bb55551......",
		"....1cbbbb551.......",
		"....19cbbb51911.....",
		"...1899cb5199971....",
		"...18979999887761...",
		"...18978879877761...",
		"...18978879877661...",
		"...18979879877661...",
		"...18978879877761...",
		"...19999999999991...",
		"...1877877787761....",
		"..188787777877761...",
		"..189787979877761...",
		"..189787777877761...",
		".18897879778777661..",
		".18897877778777661..",
		".19999999999999991..",
		".11111111111111111..",
	],
}
const SHIELD := [
	".....111111.....",
	"...1129992211...",
	"..129886887621..",
	".12998868876421.",
	".29898868876421.",
	"1298988688764421",
	"1288988778764421",
	"128898abbb764421",
	"128898bcba764421",
	"128898abbb764421",
	"1288988aaa764421",
	"1288988688764421",
	".28988868876421.",
	".28898868876421.",
	"..288886887421..",
	"...2888687621...",
	"....28868721....",
	".....299221.....",
	"......1111......",
]
const SHIELD_PALETTE := "211824 673e37 b47152 754938 513033 865338 9b6141 b77c50 d9a065 5d596a 9896a0 e4d4b7"

# A hunter keeps the bow out through its first attack's recovery.
class Ambush:
	var last_seen: float
	var x: float
	var attacking := false
	var spent := false

var _bodies := {}
var _shield: Array[ImageTexture]
var _ambushes: Dictionary[int, Ambush] = {}


func draw(art, canvas: CanvasItem, kind: String, origin: Vector2, time: float, phase: float,
		wind: float, strike: float, flash: float, moving: bool, actor_id: int) -> void:
	if not _bodies.has(kind):
		_bodies[kind] = Sprites.new().bake(BODIES[kind], PALETTES[kind])
	if _shield.is_empty() and kind == "militia":
		_shield = Sprites.new().bake(SHIELD, SHIELD_PALETTE)
	var gait := fposmod(-origin.x / 64.0, 1.0)
	var sway := sin(gait * TAU) if moving else 0.0
	var bob := roundi(cos(gait * TAU * 2.0)) if moving else roundi(sin(time * 3.0) * 0.6)
	var body := Vector2i(roundi(wind * 2.0 - strike * 3.0), bob)
	var palette: String = PALETTES[kind]
	var colored := palette.split(" ")
	var ink := Color(colored[0]).lerp(art.EDGE, flash * 0.44)
	var leather := Color(colored[1]).lerp(art.EDGE, flash * 0.67)
	var sleeve := Color(colored[6]).lerp(art.EDGE, flash * 0.67)
	var skin := Color(colored[3]).lerp(art.EDGE, flash * 0.67)
	var boots := Color(colored[5]).lerp(art.EDGE, flash * 0.67)
	for side: int in [-1, 1]:
		var step: Vector3 = art._knight_step(fposmod(gait + (0.5 if side < 0 else 0.0), 1.0), side * 1.2)
		if not moving:
			step = Vector3(side * 5.0 - strike * 2.0, 0, 0)
		var ankle := Vector2i(roundi(step.x), -3 - roundi(step.y))
		var hip := body + Vector2i(side * 4, -13)
		var knee := (ankle + hip) / 2 + Vector2i(-2, -roundi(step.y * 0.5))
		art._line(canvas, origin, hip, knee, 6, ink, 1)
		art._line(canvas, origin, knee, ankle, 5, ink, 1)
		var trouser := boots if side < 0 else boots.lightened(0.19)
		art._line(canvas, origin, hip, knee, 4, trouser, 1)
		art._line(canvas, origin, knee, ankle, 3, leather, 1)
		var toe := ankle + Vector2i(-4, 1 + roundi(step.z))
		art._line(canvas, origin, ankle + Vector2i(2, 1), toe, 3, ink, 1)
		art._line(canvas, origin, ankle, toe - Vector2i(0, 1), 1, leather.lightened(0.32), 1)

	var ambush := false
	if kind == "hunter":
		ambush = _has_bow(art._arena_time, origin.x, phase, actor_id)
		if not ambush:
			_bow(art, canvas, origin, body + Vector2i(8, -25), 0.0, flash)
	var height := 38 if kind in ["militia", "elder"] else 35
	art._sprite(canvas, _bodies[kind], origin, body + Vector2i(-11, -height), 1, flash)
	match kind:
		"militia":
			var hand := body + Vector2i(4 + roundi(7.0 * wind - 17.0 * strike + sway * 2.0),
				-23 - roundi(8.0 * wind + 2.0 * strike))
			var tip := hand + Vector2i(roundi(-7 + 14 * wind - 10 * strike), roundi(-5 - 10 * wind + 4 * strike))
			_staff(art, canvas, origin, hand + Vector2i(1, 3), tip, 3, flash)
			art._line(canvas, origin, tip, Vector2i(Vector2(tip).lerp(Vector2(hand), 0.4).round()), 5, ink, 1)
			art._line(canvas, origin, tip, Vector2i(Vector2(tip).lerp(Vector2(hand), 0.4).round()), 3, Color("#815548").lerp(art.EDGE, flash), 1)
			art._arm(canvas, origin, body + Vector2i(0, -23), hand + Vector2i(4, 4),
				hand, sleeve, skin, 1, flash)
			var shield_at := body + Vector2i(-15 - roundi(strike * 2.0 - sway),
				-24 + roundi(wind * 2.0 + sway))
			art._sprite(canvas, _shield, origin, shield_at, 1, flash)
		"peasant":
			var hand := body + Vector2i(-6 + roundi(wind * 6.0 - strike * 6.0), -17)
			var axis := Vector2(-0.42, -0.91).lerp(Vector2(0.18, -0.98), wind).lerp(Vector2(-1, -0.02), strike).normalized()
			var point := hand + Vector2i((axis * 13.0).round())
			var side := Vector2i(Vector2(-axis.y, axis.x).round())
			var tine := Vector2i((axis * 6.0).round())
			_staff(art, canvas, origin, hand - Vector2i((axis * 11.0).round()), point, 3, flash)
			art._line(canvas, origin, point - side * 3, point + side * 3, 3, ink, 1)
			art._line(canvas, origin, point - side * 3, point + side * 3, 1, art.SILVER, 1)
			for prong in [-3, 0, 3]:
				var base: Vector2i = point + side * prong
				art._line(canvas, origin, base, base + tine, 3, ink, 1)
				art._line(canvas, origin, base, base + tine, 1, art.SILVER.lerp(art.EDGE, flash), 1)
			art._arm(canvas, origin, body + Vector2i(2, -21), body + Vector2i(3, -14),
				hand, sleeve, skin, 1, flash)
			art._dot(canvas, origin, hand - Vector2i((axis * 6.0).round()), 3, skin, 1)
		"hunter":
			var hand := body + Vector2i(-7 + roundi(wind * 8.0 - strike * 8.0 + sway * 2.0), -18)
			if ambush:
				hand = body + Vector2i(-13, -21)
				_bow(art, canvas, origin, hand, wind, flash)
				var draw_hand := hand + Vector2i(4 + roundi(wind * 6.0), 0)
				art._arm(canvas, origin, body + Vector2i(3, -23), body + Vector2i(5, -19),
					draw_hand, sleeve.darkened(0.2), skin, 1, flash)
				if phase <= art.BOW_RELEASE:
					var shaft := -7 - roundi(strike * 9.0)
					art._line(canvas, origin, draw_hand + Vector2i(-roundi(strike * 12.0), 0),
						hand + Vector2i(shaft, 0), 1, art.EDGE, 1)
			else:
				art._line(canvas, origin, body + Vector2i(4, -27), body + Vector2i(11, -24),
					2, leather.lightened(0.28), 1)
				art._dot(canvas, origin, body + Vector2i(7, -25), 1, art.BRONZE, 1)
				var tip := hand + Vector2i(roundi(-7 + wind * 12), roundi(3 - wind * 12 - strike * 5))
				art._line(canvas, origin, hand, tip, 4, ink, 1)
				art._line(canvas, origin, hand, tip, 2, art.SILVER.lerp(art.EDGE, flash), 1)
				art._dot(canvas, origin, tip, 1, art.EDGE, 1)
			art._arm(canvas, origin, body + Vector2i(1, -22), body + Vector2i(-2, -17),
				hand, sleeve, skin, 1, flash)
		"elder":
			var hand := body + Vector2i(-12 + roundi(wind * 5.0 - strike * 4.0), -19 - roundi(wind * 5.0))
			var head := hand + Vector2i(roundi(2.0 + wind * 9.0 - strike * 9.0), -16 + roundi(strike * 10.0))
			var base := hand + Vector2i(roundi(-2 - wind * 8.0 + strike * 9.0), 16 - roundi(strike * 8.0))
			_staff(art, canvas, origin, base, head, 4, flash)
			art._dot(canvas, origin, head, 7, ink, 1)
			art._dot(canvas, origin, head, 5, Color("#d3a661").lerp(art.EDGE, flash), 1)
			art._dot(canvas, origin, head + Vector2i(-1, -1), 2, art.CREAM, 1)
			art._arm(canvas, origin, body + Vector2i(-3, -22), body + Vector2i(-4, -16),
				hand, sleeve, skin, 1, flash)
			art._dot(canvas, origin, hand + Vector2i(2, 1), 2, art.BRONZE, 1)


func _staff(art, canvas: CanvasItem, origin: Vector2, base: Vector2i, tip: Vector2i,
		width: int, flash: float) -> void:
	art._line(canvas, origin, base, tip, width, art.INK.lerp(art.EDGE, flash * 0.44), 1)
	art._line(canvas, origin, base, tip, width - 2, art.BRONZE.lerp(art.EDGE, flash * 0.67), 1)


func _bow(art, canvas: CanvasItem, origin: Vector2, hand: Vector2i, pull: float, flash: float) -> void:
	var point := hand + Vector2i(4 + roundi(6.0 * pull), 0)
	var previous := hand + Vector2i(4, -8)
	art._line(canvas, origin, previous, point, 1, art.EDGE, 1)
	art._line(canvas, origin, point, hand + Vector2i(4, 8), 1, art.EDGE, 1)
	for joint in [Vector2i(0, -5), Vector2i(-1, 0), Vector2i(0, 5), Vector2i(4, 8)]:
		_staff(art, canvas, origin, previous, hand + joint, 3, flash)
		previous = hand + joint


func _has_bow(time: float, x: float, phase: float, actor_id: int) -> bool:
	if actor_id == 0:
		return false
	var track: Ambush = _ambushes.get(actor_id)
	if track == null or absf(x - track.x) > 96.0 or time < track.last_seen:
		track = Ambush.new()
		_ambushes[actor_id] = track
	track.last_seen = time
	track.x = x
	if phase == 0.0 and track.attacking:
		track.spent = true
	track.attacking = phase > 0.0
	return track.attacking and not track.spent


func prune(time: float) -> void:
	for id in _ambushes.keys():
		if time - _ambushes[id].last_seen > 0.40:
			_ambushes.erase(id)
