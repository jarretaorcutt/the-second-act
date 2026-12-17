class_name PixelFont
## A hand-made bitmap font, 7-pixel capitals with descenders, drawn in code.
## Each glyph is written as rows of '#' and '.', separated by spaces; rows are
## counted from the top of the capitals, rows 7 and 8 sit below the baseline.
## Use font size 8 for 1x, 16 for 2x (whole-number scaling only).

const SIZE := 8
const ASCENT := 8
const DESCENT := 2

const GLYPHS := {
	"A": ".###. #...# #...# ##### #...# #...# #...#",
	"B": "####. #...# #...# ####. #...# #...# ####.",
	"C": ".###. #...# #.... #.... #.... #...# .###.",
	"D": "####. #...# #...# #...# #...# #...# ####.",
	"E": "##### #.... #.... ####. #.... #.... #####",
	"F": "##### #.... #.... ####. #.... #.... #....",
	"G": ".###. #...# #.... #.### #...# #...# .####",
	"H": "#...# #...# #...# ##### #...# #...# #...#",
	"I": "### .#. .#. .#. .#. .#. ###",
	"J": "..### ...#. ...#. ...#. #..#. #..#. .##..",
	"K": "#...# #..#. #.#.. ##... #.#.. #..#. #...#",
	"L": "#.... #.... #.... #.... #.... #.... #####",
	"M": "#...# ##.## #.#.# #.#.# #...# #...# #...#",
	"N": "#...# ##..# #.#.# #..## #...# #...# #...#",
	"O": ".###. #...# #...# #...# #...# #...# .###.",
	"P": "####. #...# #...# ####. #.... #.... #....",
	"Q": ".###. #...# #...# #...# #.#.# #..#. .##.#",
	"R": "####. #...# #...# ####. #.#.. #..#. #...#",
	"S": ".#### #.... #.... .###. ....# ....# ####.",
	"T": "##### ..#.. ..#.. ..#.. ..#.. ..#.. ..#..",
	"U": "#...# #...# #...# #...# #...# #...# .###.",
	"V": "#...# #...# #...# #...# #...# .#.#. ..#..",
	"W": "#...# #...# #...# #.#.# #.#.# #.#.# .#.#.",
	"X": "#...# #...# .#.#. ..#.. .#.#. #...# #...#",
	"Y": "#...# #...# .#.#. ..#.. ..#.. ..#.. ..#..",
	"Z": "##### ....# ...#. ..#.. .#... #.... #####",
	"a": "..... ..... .###. ....# .#### #...# .####",
	"b": "#.... #.... ####. #...# #...# #...# ####.",
	"c": ".... .... .### #... #... #... .###",
	"d": "....# ....# .#### #...# #...# #...# .####",
	"e": "..... ..... .###. #...# ##### #.... .###.",
	"f": "..## .#.. #### .#.. .#.. .#.. .#..",
	"g": "..... ..... .#### #...# #...# #...# .#### ....# .###.",
	"h": "#.... #.... ####. #...# #...# #...# #...#",
	"i": "# . # # # # #",
	"j": "..# ... ..# ..# ..# ..# ..# ..# ##.",
	"k": "#... #... #..# #.#. ##.. #.#. #..#",
	"l": "#. #. #. #. #. #. .#",
	"m": "..... ..... ##.#. #.#.# #.#.# #.#.# #.#.#",
	"n": "..... ..... ####. #...# #...# #...# #...#",
	"o": "..... ..... .###. #...# #...# #...# .###.",
	"p": "..... ..... ####. #...# #...# #...# ####. #.... #....",
	"q": "..... ..... .#### #...# #...# #...# .#### ....# ....#",
	"r": ".... .... #.## ##.. #... #... #...",
	"s": ".... .... .### #... .##. ...# ###.",
	"t": ".#. .#. ### .#. .#. .#. ..#",
	"u": "..... ..... #...# #...# #...# #...# .####",
	"v": "..... ..... #...# #...# #...# .#.#. ..#..",
	"w": "..... ..... #...# #...# #.#.# #.#.# .#.#.",
	"x": "..... ..... #...# .#.#. ..#.. .#.#. #...#",
	"y": "..... ..... #...# #...# #...# #...# .#### ....# .###.",
	"z": "..... ..... ##### ...#. ..#.. .#... #####",
	"0": ".###. #...# #..## #.#.# ##..# #...# .###.",
	"1": ".#. ##. .#. .#. .#. .#. ###",
	"2": ".###. #...# ....# ...#. ..#.. .#... #####",
	"3": "####. ....# ....# .###. ....# ....# ####.",
	"4": "...#. ..##. .#.#. #..#. ##### ...#. ...#.",
	"5": "##### #.... ####. ....# ....# #...# .###.",
	"6": ".###. #.... #.... ####. #...# #...# .###.",
	"7": "##### ....# ...#. ..#.. .#... .#... .#...",
	"8": ".###. #...# #...# .###. #...# #...# .###.",
	"9": ".###. #...# #...# .#### ....# ....# .###.",
	".": ". . . . . . #",
	",": ".. .. .. .. .. .# .# #.",
	":": ". . # . . . #",
	";": ".. .. .# .. .. .. .# #.",
	"!": "# # # # # . #",
	"?": ".###. #...# ....# ...#. ..#.. ..... ..#..",
	"'": "# #",
	"\"": "#.# #.#",
	"-": ".... .... .... ####",
	"+": "..... ..#.. ..#.. ##### ..#.. ..#..",
	"=": ".... .... #### .... ####",
	"/": "....# ...#. ...#. ..#.. .#... .#... #....",
	"(": ".# #. #. #. #. #. .#",
	")": "#. .# .# .# .# .# #.",
	"[": "## #. #. #. #. #. ##",
	"]": "## .# .# .# .# .# ##",
	"%": "##..# ##..# ...#. ..#.. .#... #..## #..##",
	"#": ".#.#. ##### .#.#. .#.#. ##### .#.#.",
	"*": "..... #.#.# .###. ##### .###. #.#.#",
	"<": "... ..# .#. #.. .#. ..#",
	">": "... #.. .#. ..# .#. #..",
	"_": "..... ..... ..... ..... ..... ..... ..... #####",
	"&": ".##.. #..#. #.#.. .#... #.#.# #..#. .##.#",
	"|": "# # # # # # # # #",
	"^": "..#.. .#.#. #...#",
}

## Characters the font lacks, mapped to ones it has.
const SUBSTITUTE := {"—": "-", "–": "-", "’": "'", "‘": "'", "“": "\"", "”": "\"", "…": "...", "×": "x", "·": "-",
	"é": "e", "è": "e", "ê": "e", "ë": "e", "É": "E", "à": "a", "â": "a", "ï": "i", "î": "i", "ô": "o", "ü": "u", "ç": "c"}

static var _font: FontFile
static var _font_hi: FontFile


static func clean(text: String) -> String:
	var out := text
	for k in SUBSTITUTE:
		out = out.replace(k, SUBSTITUTE[k])
	return out


static func font() -> FontFile:
	if _font != null:
		return _font
	var keys: Array = GLYPHS.keys()
	keys.append(" ")
	var height := 9
	var atlas_w := 0
	var widths := {}
	for k in keys:
		var w := 3 if k == " " else String(GLYPHS[k]).split(" ")[0].length()
		widths[k] = w
		atlas_w += w + 1
	var img := Image.create_empty(atlas_w, height, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var f := FontFile.new()
	f.fixed_size = SIZE
	f.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_INTEGER_ONLY
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.allow_system_fallback = false
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	var key := Vector2i(SIZE, 0)
	f.set_cache_ascent(0, SIZE, ASCENT)
	f.set_cache_descent(0, SIZE, DESCENT)
	var x := 0
	var rects := {}
	for k in keys:
		var w: int = widths[k]
		if k != " ":
			var rows := String(GLYPHS[k]).split(" ")
			for ry in rows.size():
				var row := rows[ry]
				for rx in row.length():
					if row[rx] == "#":
						img.set_pixel(x + rx, ry, Color.WHITE)
		rects[k] = Rect2(x, 0, w, height)
		x += w + 1
	f.set_texture_image(0, key, 0, img)
	for k in keys:
		var cp := String(k).unicode_at(0)
		var r: Rect2 = rects[k]
		f.set_glyph_advance(0, SIZE, cp, Vector2(r.size.x + 1, 0))
		f.set_glyph_offset(0, key, cp, Vector2(0, -7))
		f.set_glyph_size(0, key, cp, r.size)
		f.set_glyph_uv_rect(0, key, cp, r)
		f.set_glyph_texture_idx(0, key, cp, 0)
	_font = f
	return f


## The same letters at twice the resolution, each glyph doubled with EPX so
## diagonals and curves come out smooth. Its fixed size is 16 and it scales:
## drawn at size 8 on a canvas layer scaled 2x, one glyph pixel lands on one
## screen pixel, and layout measures stay those of the 8-pixel font.
static func font_hi() -> FontFile:
	if _font_hi != null:
		return _font_hi
	var keys: Array = GLYPHS.keys()
	keys.append(" ")
	var big := SIZE * 2
	var height := 18
	var glyphs := {}
	var atlas_w := 0
	for k in keys:
		var w := 3 if k == " " else String(GLYPHS[k]).split(" ")[0].length()
		var rows: Array[String] = []
		if k != " ":
			rows = _double(String(GLYPHS[k]).split(" "), w)
		glyphs[k] = {"w": w * 2, "rows": rows}
		atlas_w += w * 2 + 2
	var img := Image.create_empty(atlas_w, height, false, Image.FORMAT_RGBA8)
	img.fill(Color(1, 1, 1, 0))
	var f := FontFile.new()
	f.fixed_size = big
	f.fixed_size_scale_mode = TextServer.FIXED_SIZE_SCALE_ENABLED
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.allow_system_fallback = false
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	var key := Vector2i(big, 0)
	f.set_cache_ascent(0, big, ASCENT * 2)
	f.set_cache_descent(0, big, DESCENT * 2)
	var x := 0
	var rects := {}
	for k in keys:
		var g: Dictionary = glyphs[k]
		var rows: Array[String] = g["rows"]
		for ry in rows.size():
			for rx in rows[ry].length():
				if rows[ry][rx] == "#":
					img.set_pixel(x + rx, ry, Color.WHITE)
		rects[k] = Rect2(x, 0, int(g["w"]), height)
		x += int(g["w"]) + 2
	f.set_texture_image(0, key, 0, img)
	for k in keys:
		var cp := String(k).unicode_at(0)
		var r: Rect2 = rects[k]
		f.set_glyph_advance(0, big, cp, Vector2(r.size.x + 2, 0))
		f.set_glyph_offset(0, key, cp, Vector2(0, -14))
		f.set_glyph_size(0, key, cp, r.size)
		f.set_glyph_uv_rect(0, key, cp, r)
		f.set_glyph_texture_idx(0, key, cp, 0)
	_font_hi = f
	return f


## EPX doubling of one glyph's rows of # and dots.
static func _double(rows: PackedStringArray, w: int) -> Array[String]:
	var h := rows.size()
	var get_px := func(x: int, y: int) -> String:
		if x < 0 or y < 0 or y >= h or x >= w or x >= rows[y].length():
			return "."
		return rows[y][x]
	var out: Array[String] = []
	for y in h:
		var top := ""
		var bottom := ""
		for x in w:
			var p: String = get_px.call(x, y)
			var a: String = get_px.call(x, y - 1)
			var b: String = get_px.call(x + 1, y)
			var c: String = get_px.call(x - 1, y)
			var d: String = get_px.call(x, y + 1)
			top += (a if c == a and c != d and a != b else p) + (b if a == b and a != c and b != d else p)
			bottom += (c if d == c and d != b and c != a else p) + (d if b == d and b != a and d != c else p)
		out.append(top)
		out.append(bottom)
	return out


## Pixel width of a line of text at 1x.
static func width(text: String) -> int:
	var w := 0
	for ch in clean(text):
		if ch == " ":
			w += 4
		elif GLYPHS.has(ch):
			w += String(GLYPHS[ch]).split(" ")[0].length() + 1
		else:
			w += 6
	return maxi(0, w - 1)
