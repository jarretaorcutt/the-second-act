class_name Grid
extends RefCounted
## Square-grid math. One square is 5 ft (1.524 m). Diagonals alternate 5 ft and
## 10 ft (SRD). A creature's position is its top-left square.

const SQUARE_FT := 5
const SQUARE_M := 1.524
const EPS := 0.000001


static func distance_squares(a: Vector2i, b: Vector2i) -> int:
	var dx := absi(a.x - b.x)
	var dy := absi(a.y - b.y)
	var diag := mini(dx, dy)
	var straight := maxi(dx, dy) - diag
	return straight + diag + floori(diag / 2.0)


static func distance_ft(a: Vector2i, b: Vector2i) -> int:
	return SQUARE_FT * distance_squares(a, b)


static func squares_of(c: Creature) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in c.space_squares:
		for x in c.space_squares:
			out.append(c.position + Vector2i(x, y))
	return out


## Shortest distance between any square of one creature and any square of another.
static func creature_distance_ft(a: Creature, b: Creature) -> int:
	var best := 1 << 30
	for sa in squares_of(a):
		for sb in squares_of(b):
			best = mini(best, distance_ft(sa, sb))
	return best


## Whether `c` threatens the square `sq`. Reach weapons skip adjacent squares
## unless the weapon says otherwise. A 10-ft reach also covers the square two
## diagonals away (an exception to diagonal counting; verify against the SRD).
static func reaches_square(c: Creature, sq: Vector2i) -> bool:
	if not c.can_threaten:
		return false
	var best_ft := 1 << 30
	var diag2 := false
	for s in squares_of(c):
		best_ft = mini(best_ft, distance_ft(s, sq))
		if absi(s.x - sq.x) == 2 and absi(s.y - sq.y) == 2:
			diag2 = true
	if best_ft == 0:
		return false
	var in_reach := best_ft <= c.reach_ft or (c.reach_ft == 10 and diag2)
	if not in_reach:
		return false
	if not c.threatens_adjacent and best_ft <= 5:
		return false
	return true


static func threatens(c: Creature, target: Creature) -> bool:
	for sq in squares_of(target):
		if reaches_square(c, sq):
			return true
	return false


## SRD flanking: both allies threaten the target, and a line between their centers
## passes through opposite borders (or corners) of the target's space. For big
## creatures any of their squares can be used.
static func is_flanking(attacker: Creature, ally: Creature, target: Creature) -> bool:
	if ally == attacker or ally == target or ally.hp <= 0:
		return false
	if not target.can_be_flanked:
		return false
	if target.special_abilities.has("improved_uncanny_dodge") and attacker.rogue_level() < target.rogue_level() + 4:
		return false
	if not threatens(attacker, target) or not threatens(ally, target):
		return false
	var bmin := Vector2(target.position)
	var bmax := bmin + Vector2(target.space_squares, target.space_squares)
	var half := Vector2(0.5, 0.5)
	for sa in squares_of(attacker):
		for sb in squares_of(ally):
			if _crosses_opposite_sides(Vector2(sa) + half, Vector2(sb) + half, bmin, bmax):
				return true
	return false


## Clips the segment to the box (Liang-Barsky), then checks whether it enters and
## leaves through opposite sides. A segment that only touches a corner does not count.
static func _crosses_opposite_sides(p0: Vector2, p1: Vector2, bmin: Vector2, bmax: Vector2) -> bool:
	var d := p1 - p0
	var t0 := 0.0
	var t1 := 1.0
	var p: Array[float] = [-d.x, d.x, -d.y, d.y]
	var q: Array[float] = [p0.x - bmin.x, bmax.x - p0.x, p0.y - bmin.y, bmax.y - p0.y]
	for i in 4:
		if absf(p[i]) < EPS:
			if q[i] < 0.0:
				return false
		else:
			var r := q[i] / p[i]
			if p[i] < 0.0:
				if r > t1:
					return false
				t0 = maxf(t0, r)
			else:
				if r < t0:
					return false
				t1 = minf(t1, r)
	if t1 - t0 < EPS:
		return false
	var a := _sides(p0 + d * t0, bmin, bmax)
	var b := _sides(p0 + d * t1, bmin, bmax)
	return (a.has("left") and b.has("right")) or (a.has("right") and b.has("left")) \
		or (a.has("top") and b.has("bottom")) or (a.has("bottom") and b.has("top"))


static func _sides(pt: Vector2, bmin: Vector2, bmax: Vector2) -> Array[String]:
	var out: Array[String] = []
	if absf(pt.x - bmin.x) < EPS:
		out.append("left")
	if absf(pt.x - bmax.x) < EPS:
		out.append("right")
	if absf(pt.y - bmin.y) < EPS:
		out.append("top")
	if absf(pt.y - bmax.y) < EPS:
		out.append("bottom")
	return out


## World-space center of a square (y up), for the 3D views.
static func to_world(sq: Vector2i, height: float = 0.0) -> Vector3:
	return Vector3((sq.x + 0.5) * SQUARE_M, height, (sq.y + 0.5) * SQUARE_M)
