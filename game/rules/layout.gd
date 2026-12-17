class_name Layout
extends RefCounted
## A location drawn as text, one character per 5-ft square, in an encounter's
## "layout" (data/encounters.json). The rules read which squares block, which
## are difficult terrain and which are raised; the scene reads the same
## characters to build the 3D set.
##
##   .  floor                     #  wall (blocks movement and sight)
##   o  pillar (blocks)           +  low obstacle: tomb, desk, safe, crate (blocks)
##   ,  difficult ground          ~  shallow water (difficult)
##   =  raised floor: stage, dais, altar (stepping on or off costs double)
##   ;  raised and difficult      ^  low obstacle on raised floor: an altar (blocks)
##   (space) nothing: outside the location (blocks)

const BLOCKS := "#o+^ "
const DIFFICULT := ",~;"
const RAISED := "=;^"


static func size_of(rows: Array) -> Vector2i:
	var w := 0
	for r in rows:
		w = maxi(w, String(r).length())
	return Vector2i(w, rows.size())


## The character at a square, or a space outside the drawing.
static func at(rows: Array, sq: Vector2i) -> String:
	if sq.y < 0 or sq.y >= rows.size() or sq.x < 0:
		return " "
	var row := String(rows[sq.y])
	return row[sq.x] if sq.x < row.length() else " "


## Fills the three square sets from the drawing.
static func read(rows: Array, blocked: Dictionary, difficult: Dictionary, raised: Dictionary) -> void:
	var size := size_of(rows)
	for y in size.y:
		for x in size.x:
			var sq := Vector2i(x, y)
			var ch := at(rows, sq)
			if BLOCKS.contains(ch):
				blocked[sq] = true
			if DIFFICULT.contains(ch):
				difficult[sq] = true
			if RAISED.contains(ch):
				raised[sq] = true


## Problems with a drawing, for the tests: ragged rows or unknown characters.
static func problems(rows: Array) -> Array[String]:
	var out: Array[String] = []
	var size := size_of(rows)
	for y in rows.size():
		var row := String(rows[y])
		if row.length() != size.x:
			out.append("row %d is %d wide, expected %d" % [y, row.length(), size.x])
		for ch in row:
			if not (".#o+,~=;^ ").contains(ch):
				out.append("row %d has unknown character '%s'" % [y, ch])
	return out
