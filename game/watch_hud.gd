extends RefCounted

const FONT_PATH := "res://fonts/PixelifySans.ttf"
const GOLD := Color("#e8b970")
const BONE := Color("#f5e5c5")
const ASH := Color("#bdb1bd")
const TEAL := Color("#8be6d0")
const BLOOD := Color("#f29285")
const INK := Color("#110e17")
const BRASS := Color("#806045")
const ICONS := {
	"skull": ["..aaaaa..", ".abbbbba.", "abbbbbbbc", "ab.bbb.bc", "ab.b.b.bc", ".abbbbbc.", "..a.a.c..", "..acccc.."],
	"sword": [".......ab", "......abb", ".....abc.", "....abc..", "a..abc...", ".aabc....", "..aa.....", ".aa.a....", "aa......."],
	"guard": ["aaaaaaaaa", "abbbbbbbc", "abbbabbcc", ".abbabcc.", ".aabacc..", "..abcc...", "...ac....", "....c...."],
	"archer": ["..aaa....", ".ab..c...", "ab...c...", "abaaaaaaa", "ab...c...", ".ab..c...", "..aaa...."],
	"hound": ["..a...a..", "..aa.ab..", "..abbbb..", ".ab.abba.", "abbbbbbc.", "abbbc.c..", ".acc....."],
	"flame": [".....a...", "....ab...", "..a.abb..", "..ababba.", ".abbbbbb.", ".abbabbc.", "..acacc..", "...ccc..."],
	"grid": ["aaa.aaa", "aba.aca", "aaa.aaa", ".......", "aaa.aaa", "aca.aca", "aaa.aaa"],
	"hand": ["..aa.....", "..aa.....", "..aa.....", "..aa.a.a.", "a.aaaaaaa", "aaabbbbaa", ".aabbbba.", "..aaaaaa."],
	"heart": [".aa...aa.", "abba.abba", "abbbbbbbc", ".abbbbcc.", "..abccc..", "...acc...", "....c...."],
	"speaker": ["....a....", "...aa.a..", "aaaab..a.", "abbab..a.", "aaaab..a.", "...aa.a..", "....a...."],
	"silent": ["....a....", "...aa.a.a", "aaaab..a.", "abbab..a.", "aaaab.a.a", "...aa....", "....a...."],
	"chevron": ["aa.....", "..aa...", "....aa.", ".....aa", "....aa.", "..aa...", "aa....."],
	"raise": ["...aaa...", "..aabaa..", "..a.a.a..", "...aaa...", "....a....", "..aaaaa..", ".accccc..", "accccccca"],
	"relic": ["...aaa...", "..abcca..", ".abbbcca.", "abbaaacca", ".abbbcca.", "..abcca..", "...aaa..."],
	"poison": ["....a....", "...aba...", "...aba...", "..abbba..", ".abbbbca.", ".abbbbca.", "..accca.."],
	"stun": ["....a....", "....a....", ".a..a..a.", "..aaaaa..", "aaaaaaaac", "..aaaaa..", ".a..a..a.", "....c...."],
}

var accent: Font = ThemeDB.fallback_font
var sans: Font = ThemeDB.fallback_font
var grain: Texture2D
var sheen: Texture2D
var halo: Texture2D
var stamp: Font

func _init() -> void:
	var pixel: FontFile
	# The .import sidecar can be present before the imported font data exists.
	if FileAccess.file_exists(FONT_PATH):
		pixel = FontFile.new()
		pixel.data = FileAccess.get_file_as_bytes(FONT_PATH)
	elif ResourceLoader.exists(FONT_PATH, "FontFile"):
		pixel = ResourceLoader.load(FONT_PATH, "FontFile") as FontFile
	if pixel != null:
		pixel.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
		pixel.hinting = TextServer.HINTING_LIGHT
		pixel.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
		pixel.allow_system_fallback = false
		pixel.fallbacks = [sans]
		accent = pixel
	var thick := FontVariation.new()
	thick.base_font = accent
	thick.variation_embolden = 0.65
	stamp = thick

	var pixels := Image.create_empty(640, 232, false, Image.FORMAT_RGBA8)
	var random := RandomNumberGenerator.new()
	random.seed = 72819
	for y in pixels.get_height():
		for x in pixels.get_width():
			var glint := random.randf()
			var hue := Color("#d8b790") if glint > 0.52 else Color("#080710")
			hue.a = random.randf_range(0.0, 0.038)
			pixels.set_pixel(x, y, hue)
	for i in 650:
		var x := random.randi_range(0, 628)
		var y := random.randi_range(0, 230)
		for length in random.randi_range(2, 7):
			pixels.set_pixel(x + length, y, Color("#0d0a121b"))
			pixels.set_pixel(x + length, y + 1, Color("#dcad7b17"))
	grain = ImageTexture.create_from_image(pixels)

	var reflection := Image.create_empty(192, 128, false, Image.FORMAT_RGBA8)
	for y in reflection.get_height():
		for x in reflection.get_width():
			var u := float(x) / 191
			var v := float(y) / 127
			var light := exp(-v * 5.5) * (0.56 + 0.44 * sin(u * PI))
			var shade := pow(v, 1.7) * (0.73 + 0.27 * cos(u * PI))
			var hue := Color("#f6cc9b") if light > shade else Color("#0a0712")
			hue.a = absf(light - shade) * 0.24
			reflection.set_pixel(x, y, hue)
	sheen = ImageTexture.create_from_image(reflection)

	var lightmap := Image.create_empty(192, 192, false, Image.FORMAT_RGBA8)
	for y in lightmap.get_height():
		for x in lightmap.get_width():
			var radius := Vector2(x - 95.5, y - 95.5).length() / 95.5
			lightmap.set_pixel(x, y, Color(1, 1, 1, pow(maxf(0, 1.0 - radius * radius), 3.2)))
	halo = ImageTexture.create_from_image(lightmap)

func text_at(c: CanvasItem, value: String, p: Vector2, size: int, hue: Color,
		pixel: bool = false, centered: bool = false) -> void:
	var font := accent if pixel else sans
	if centered:
		p.x = roundf(p.x - font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x * 0.5)
	if pixel:
		c.draw_string(font, p + Vector2(2, 2), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(INK, hue.a * 0.9))
	c.draw_string(font, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, hue)

func facet(c: CanvasItem, r: Rect2, cut: float, fill: Color) -> void:
	var p := r.position
	var e := r.end
	c.draw_colored_polygon(PackedVector2Array([
		p + Vector2(cut, 0), Vector2(e.x - cut, p.y), Vector2(e.x, p.y + cut),
		e - Vector2(0, cut), e - Vector2(cut, 0), Vector2(p.x + cut, e.y),
		Vector2(p.x, e.y - cut), p + Vector2(0, cut),
	]), fill)

func plate(c: CanvasItem, r: Rect2, fill: Color, rim: Color = BRASS, cut: float = 10.0,
		texture_strength: float = 0.0) -> void:
	facet(c, Rect2(r.position + Vector2(0, 3), r.size), cut, Color("#090710"))
	facet(c, r, cut, rim.darkened(0.42))
	facet(c, r.grow(-1), cut - 1, rim)
	facet(c, r.grow(-3), maxf(1, cut - 2), fill.darkened(0.32))
	facet(c, r.grow(-5), maxf(1, cut - 4), fill)
	if texture_strength > 0 and r.size.x > 2 * cut + 4:
		var surface := Rect2(r.position + Vector2(cut - 2, 5), r.size - Vector2(cut * 2 - 4, 10))
		var slice := (surface.size * 0.5).floor()
		c.draw_texture_rect(sheen, surface, false)
		c.draw_texture_rect_region(grain, surface, Rect2(Vector2.ZERO, slice),
			Color(1, 1, 1, texture_strength))
		c.draw_line(r.position + Vector2(cut, 2), r.position + Vector2(2, cut), rim.lightened(0.24), 2)
		c.draw_line(r.end - Vector2(cut, 2), r.end - Vector2(2, cut), rim.darkened(0.33), 2)
	c.draw_rect(Rect2(r.position + Vector2(cut + 2, 1), Vector2(r.size.x - cut * 2 - 4, 1)), rim.lightened(0.26))
	c.draw_rect(Rect2(r.position + Vector2(cut + 2, r.size.y - 2), Vector2(r.size.x - cut * 2 - 4, 1)), rim.darkened(0.47))

func rivet(c: CanvasItem, p: Vector2, hue: Color = BRASS) -> void:
	facet(c, Rect2(p - Vector2(4, 4), Vector2(8, 9)), 2, INK)
	facet(c, Rect2(p - Vector2(3, 3), Vector2(6, 6)), 1, hue)
	c.draw_rect(Rect2(p - Vector2(2, 2), Vector2(3, 1)), hue.lightened(0.46))
	c.draw_rect(Rect2(p, Vector2(2, 2)), hue.darkened(0.45))

func icon(c: CanvasItem, name: String, p: Vector2, hue: Color, scale: int = 2) -> void:
	var rows: Array = ICONS[name]
	var origin := (p - Vector2(rows[0].length(), rows.size()) * scale * 0.5).floor()
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			var shade: String = row[x]
			if shade != ".":
				var color := hue.darkened(0.52) if shade == "c" else hue
				if shade == "a":
					color = hue.lightened(0.30)
				c.draw_rect(Rect2(origin + Vector2(x, y) * scale, Vector2.ONE * scale), color)

func medallion(c: CanvasItem, p: Vector2, name: String, hue: Color, radius: float = 24) -> void:
	var area := Rect2(p - Vector2.ONE * radius, Vector2.ONE * radius * 2)
	plate(c, area, Color("#302534"), BRASS.lightened(0.12), radius * 0.54)
	facet(c, area.grow(-7), radius * 0.40, INK)
	facet(c, area.grow(-9), radius * 0.33, Color("#211b28"))
	icon(c, name, p, hue, 3 if radius >= 21 else 2)

func glow(c: CanvasItem, p: Vector2, radius: float, hue: Color, strength: float) -> void:
	var size := Vector2.ONE * radius * 2
	c.draw_texture_rect(halo, Rect2(p - size * 0.5, size), false, Color(hue, strength * 0.24))

func gem(c: CanvasItem, p: Vector2, hue: Color, lit: bool, t: float) -> void:
	var box := Rect2(p - Vector2(10, 10), Vector2(20, 20))
	if lit:
		glow(c, p, 27, hue, 1.1 + sin(t * 3.5) * 0.35)
	facet(c, box, 6, INK)
	facet(c, box.grow(-1), 5, BRASS)
	facet(c, box.grow(-3), 4, hue.darkened(0.66))
	c.draw_colored_polygon(PackedVector2Array([
		p + Vector2(-4, -5), p + Vector2(3, -5), p + Vector2(6, -1),
		p + Vector2(-1, 5), p + Vector2(-5, 2),
	]), hue)
	c.draw_rect(Rect2(p + Vector2(-3, -4), Vector2(5, 2)), hue.lightened(0.48))

func control(c: CanvasItem, b: Button, glyph: String, t: float, main: bool = false,
		selected: bool = false) -> void:
	if not b.visible:
		return
	var r := b.get_rect()
	var down := b.is_pressed()
	var hot := b.is_hovered() or b.has_focus()
	var p := r.get_center()
	var rim := BRASS
	var fill := Color("#29222e")
	var ink := BONE
	if main and not b.disabled:
		rim = Color("#f3bc5e") if hot else Color("#d6984b")
		fill = Color("#f7c972") if hot else Color("#e5ad59")
		var flame := 1.20 + sin(t * 4.0) * 0.36
		for offset in [-82, 0, 82]:
			glow(c, Vector2(p.x + offset, r.position.y + 4), 58, Color("#f4a330"), flame)
		ink = Color("#200f18")
	elif selected or hot:
		rim = TEAL.darkened(0.43) if selected else GOLD.darkened(0.20)
		fill = Color("#303038")
	if b.disabled:
		rim = Color("#5d4a46")
		fill = Color("#271f2a")
		ink = Color("#aa9ba7")
	facet(c, r, 12 if main else 8, Color("#0c0910"))
	var face := r.grow(-2)
	face.position.y += 5 if down else 0
	face.size.y -= 6 if not down else 7
	if main and not b.disabled:
		facet(c, face.grow(1), 12, Color("#704222"))
	plate(c, face, fill, rim, 10 if main else 7, 0.15 if main else 0.35)
	p.y = face.get_center().y
	if main and not b.disabled:
		var seam := Vector2(face.position.x + 14, face.position.y + 6)
		c.draw_rect(Rect2(seam, Vector2(face.size.x - 28, 2)), Color("#ffe6a0") if hot else Color("#f4ca81"))
		c.draw_rect(Rect2(seam + Vector2(0, face.size.y - 15), Vector2(face.size.x - 28, 2)), Color("#925526"))
		for i in 7:
			var cycle := fposmod(t * (0.55 + i * 0.045) + i * 0.157, 1.0)
			var spark := Vector2(face.position.x + 15 + i * (face.size.x - 30) / 6.0, face.position.y + 7 - cycle * 19).floor()
			c.draw_rect(Rect2(spark, Vector2.ONE * (2 if i % 2 == 0 else 3)), Color(GOLD.lightened(0.30), sin(cycle * PI) * 0.74))
	if not glyph.is_empty():
		var glyph_x := p.x if b.text.is_empty() else face.position.x + (25 if main else 19)
		icon(c, glyph, Vector2(glyph_x, p.y), ink, 2)
	if not b.text.is_empty():
		if main:
			var label_at := Vector2(p.x + 2, p.y + 8)
			if b.disabled:
				text_at(c, b.text, label_at, 23, ink, true, true)
			else:
				_engraved(c, b.text, label_at, ink)
				icon(c, "chevron", Vector2(face.end.x - 21, p.y), ink, 1)
		elif glyph.is_empty():
			text_at(c, b.text, p + Vector2(0, 5), 16, ink, false, true)
		else:
			text_at(c, b.text, Vector2(face.position.x + 35, p.y + 5), 15, ink)

func _engraved(c: CanvasItem, value: String, p: Vector2, hue: Color) -> void:
	var size := 27
	var width := stamp.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	p.x = roundf(p.x - width * 0.5)
	c.draw_string(stamp, p + Vector2(1, 2), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color("#ffe1a2"))
	c.draw_string(stamp, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, hue)

func layout_paragraph(value: String, width: float, size: int) -> TextParagraph:
	var block := TextParagraph.new()
	block.width = width
	block.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
	block.add_string(value, sans, size)
	return block

func fit_paragraph(value: String, area: Rect2, size: int, min_size: int) -> TextParagraph:
	var block := layout_paragraph(value, area.size.x, size)
	while size > min_size and block.get_size().y > area.size.y:
		size -= 1
		block = layout_paragraph(value, area.size.x, size)
	return block

func paragraph(c: CanvasItem, value: String, area: Rect2, size: int, hue: Color, min_size: int = 0) -> void:
	if value.is_empty():
		return
	var block := fit_paragraph(value, area, size, min_size if min_size > 0 else size)
	block.draw(c.get_canvas_item(), area.position, hue)

static func souls(amount: int) -> String:
	var ending := "душ"
	if amount % 100 < 11 or amount % 100 > 14:
		match amount % 10:
			1: ending = "душа"
			2, 3, 4: ending = "души"
	return "%d %s" % [amount, ending]

static func wrap_tooltip(value: String) -> String:
	var result: Array[String] = []
	for source in value.split("\n"):
		var line := ""
		for word in source.split(" ", false):
			if not line.is_empty() and line.length() + word.length() > 72:
				result.append(line)
				line = ""
			if not line.is_empty():
				line += " "
			line += word
		result.append(line)
	return "\n".join(result)
