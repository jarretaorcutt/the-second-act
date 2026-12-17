class_name StageArt
extends RefCounted
## The Arcady's stage, drawn in code: the gilt proscenium, the house curtain,
## and Carcosa seen through it (the lake of Hali, the twin suns going down,
## the towers, the King walking on the water). The boot splash, the title,
## the chapter loading card and the curtain call all come from this one set,
## so the game opens, loads and ends on the same stage.
##
## Colours are palette colours, or blends of two that the palette pass
## (art/post.gdshader) dithers. Everything takes the view it is drawn in, so the
## same stage fits a landscape screen and a portrait one.

const LOGO := "THE SECOND ACT"

static var _titles := {}


## The proscenium opening for a view.
static func opening(view: Rect2) -> Rect2:
	var wide := view.size.x > view.size.y
	var side := roundf(view.size.x * (0.075 if wide else 0.045))
	var top := roundf(view.size.y * (0.05 if wide else 0.045))
	var apron := roundf(view.size.y * (0.17 if wide else 0.14))
	return Rect2(view.position.x + side, view.position.y + top, view.size.x - side * 2, view.size.y - top - apron)


## The horizon line of the vista inside an opening.
static func horizon(r: Rect2) -> float:
	return roundf(r.position.y + r.size.y * (0.62 if r.size.x > r.size.y else 0.56))


## Where the King stands on the water (his feet).
static func king_spot(r: Rect2) -> Vector2:
	var hy := horizon(r)
	if r.size.x > r.size.y:
		return Vector2(roundf(r.position.x + r.size.x * 0.8), roundf(hy + (r.end.y - hy) * 0.62))
	return Vector2(roundf(r.position.x + r.size.x * 0.5), roundf(hy + (r.end.y - hy) * 0.5))


# --- Colour helpers ------------------------------------------------------------------

## A colour along evenly spaced stops.
static func ramp(stops: Array, u: float) -> Color:
	var n := stops.size() - 1
	var f := clampf(u, 0.0, 1.0) * n
	var i := mini(int(f), n - 1)
	return (stops[i] as Color).lerp(stops[i + 1], f - i)


## A filled disc drawn row by row, so its edge is whole pixels.
static func disc(ci: CanvasItem, c: Vector2, rad: float, color: Color) -> void:
	var r := int(ceil(rad))
	for y in range(-r, r + 1):
		var w := sqrt(maxf(0.0, rad * rad - (y + 0.5) * (y + 0.5)))
		if w >= 0.5:
			ci.draw_rect(Rect2(roundf(c.x - w), roundf(c.y + y), roundf(w * 2), 1), color)


## A disc with a bite taken out of it (a crescent), row by row.
static func crescent(ci: CanvasItem, c: Vector2, rad: float, bite: Vector2, bite_r: float, color: Color) -> void:
	var r := int(ceil(rad))
	for y in range(-r, r + 1):
		var yy := y + 0.5
		var w := sqrt(maxf(0.0, rad * rad - yy * yy))
		if w < 0.5:
			continue
		var a := c.x - w
		var b := c.x + w
		var by := c.y + yy - bite.y
		if absf(by) < bite_r:
			var bw := sqrt(bite_r * bite_r - by * by)
			var ba := bite.x - bw
			var bb := bite.x + bw
			if ba > a:
				ci.draw_rect(Rect2(roundf(a), roundf(c.y + y), roundf(minf(ba, b) - a), 1), color)
			if bb < b:
				ci.draw_rect(Rect2(roundf(maxf(bb, a)), roundf(c.y + y), roundf(b - maxf(bb, a)), 1), color)
		else:
			ci.draw_rect(Rect2(roundf(a), roundf(c.y + y), roundf(b - a), 1), color)


# --- The vista -----------------------------------------------------------------------

## Carcosa through the opening `r`. Options: "king" (default true) draws the
## King on the water, "fallen" his empty robe and crown instead, "dim" darkens
## the whole (0..1).
static func vista(ci: CanvasItem, r: Rect2, t: float, opts: Dictionary = {}) -> void:
	var wide := r.size.x > r.size.y
	var hy := horizon(r)
	# Sky: night at the top, the dusk the suns leave along the horizon.
	var sky := [Pal.VOID, Pal.INK, Pal.PURP0, Pal.DUSK, Pal.VEL1, Pal.VEL2]
	var y := r.position.y
	while y < hy:
		ci.draw_rect(Rect2(r.position.x, y, r.size.x, 2), ramp(sky, pow((y - r.position.y) / (hy - r.position.y), 1.35)))
		y += 2
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	# Pale stars high up, and the black stars lower, where the dusk is.
	for i in (90 if wide else 110):
		var p := Vector2(r.position.x + rng.randf() * r.size.x, r.position.y + rng.randf() * (hy - r.position.y) * 0.5)
		var tw := 0.5 + 0.5 * sin(t * rng.randf_range(0.6, 1.8) + i)
		ci.draw_rect(Rect2(p.floor(), Vector2.ONE), Color(Pal.MIST if i % 4 else Pal.BONE, 0.35 + 0.6 * tw))
	for i in 34:
		var p := Vector2(r.position.x + rng.randf() * r.size.x, r.position.y + (0.5 + rng.randf() * 0.42) * (hy - r.position.y))
		if sin(t * 0.5 + i * 1.7) > -0.7:
			ci.draw_rect(Rect2(p.floor(), Vector2(2, 2)), Pal.VOID)
	# The strange moons.
	var moon := Vector2(r.position.x + r.size.x * (0.13 if wide else 0.24), r.position.y + r.size.y * (0.36 if wide else 0.38))
	var mr := roundf(minf(r.size.x, r.size.y) * 0.075)
	disc(ci, moon, mr + 9, Color(Pal.PURP1, 0.35))
	disc(ci, moon, mr + 4, Color(Pal.PEARL0, 0.45))
	disc(ci, moon, mr, Pal.DUSK)
	crescent(ci, moon, mr, moon + Vector2(mr * 0.5, -mr * 0.25), mr * 0.9, Pal.BONE_SHADE)
	crescent(ci, moon + Vector2(-1, 0), mr * 0.82, moon + Vector2(mr * 0.38, -mr * 0.3), mr * 0.85, Pal.BONE)
	var moon2 := moon + Vector2(mr * 2.4, -mr * 1.6)
	disc(ci, moon2, mr * 0.28 + 2, Color(Pal.PURP1, 0.4))
	disc(ci, moon2, mr * 0.28, Pal.PEARL1)
	# Cloud waves breaking along the lower sky.
	for k in 4:
		var base := r.position.y + (hy - r.position.y) * (0.52 + k * 0.11)
		var pts := PackedVector2Array()
		var x := r.position.x - 8.0
		while x <= r.end.x + 8.0:
			pts.append(Vector2(x, roundf(base + sin(x * 0.011 + t * (0.12 + k * 0.03) + k * 2.1) * 5.0 + sin(x * 0.033 + k) * 2.0)))
			x += 8.0
		ci.draw_polyline(pts, Color(Pal.PURP1 if k % 2 == 0 else Pal.DUSK, 0.75), 2.0)
	# The twin suns, half gone behind the lake.
	var suns := [Vector2(r.position.x + r.size.x * (0.7 if wide else 0.3), hy + 3), Vector2(r.position.x + r.size.x * (0.77 if wide else 0.7), hy + 5)]
	var sun_r := [roundf(r.size.y * (0.055 if wide else 0.034)), roundf(r.size.y * (0.036 if wide else 0.024))]
	for i in 2:
		disc(ci, suns[i], sun_r[i] * 2.4, Color(Pal.VEL2, 0.3))
		disc(ci, suns[i], sun_r[i] * 1.6, Color(Pal.VEL3, 0.45))
		disc(ci, suns[i], sun_r[i] + 2, Pal.VEL4)
		disc(ci, suns[i], sun_r[i], Pal.BONE_SHADE)
		disc(ci, suns[i] + Vector2(-1, -1), sun_r[i] * 0.65, Pal.BONE)
	# Carcosa: towers on the far shore, behind the moon.
	_towers(ci, r, hy, t, wide)
	# The lake of Hali.
	var lake := [Pal.VEL1, Pal.DUSK, Pal.SHADOW, Pal.INK, Pal.VOID]
	y = hy
	while y < r.end.y:
		ci.draw_rect(Rect2(r.position.x, y, r.size.x, 2), ramp(lake, pow((y - hy) / (r.end.y - hy), 0.8)))
		y += 2
	ci.draw_rect(Rect2(r.position.x, hy, r.size.x, 1), Pal.VEL3)
	# The suns on the water.
	for i in 2:
		var s: Vector2 = suns[i]
		for k in 16:
			var dy := 3.0 + k * (2.0 + k * 0.45)
			if hy + dy > r.end.y - 2:
				break
			var flick := 0.55 + 0.45 * sin(t * 2.3 + k * 1.9 + i * 3.0)
			var w := roundf(sun_r[i] * (1.5 - k * 0.07) * flick)
			ci.draw_rect(Rect2(roundf(s.x - w / 2.0 + sin(t + k) * 2.0), roundf(hy + dy), w, 1 if k > 5 else 2), Color(Pal.BONE_SHADE if k < 4 else Pal.VEL4, 0.9 - k * 0.05))
	# Cloud waves on the lake, wider as they come near.
	for k in 7:
		var f := float(k + 1) / 7.0
		var base := hy + (r.end.y - hy) * pow(f, 1.6) - 2.0
		var amp := 1.5 + f * 5.0
		var pts := PackedVector2Array()
		var x := r.position.x - 16.0
		while x <= r.end.x + 16.0:
			pts.append(Vector2(x, roundf(base + sin(x * (0.02 - f * 0.01) + t * (0.3 + k * 0.05) + k) * amp)))
			x += 12.0
		ci.draw_polyline(pts, Color(Pal.SLATE1 if k % 2 == 0 else Pal.DUSK, 0.55 + f * 0.4), 1.0 if k < 3 else 2.0)
	var spot := king_spot(r)
	if bool(opts.get("king", true)):
		king(ci, spot, t)
	elif bool(opts.get("fallen", false)):
		var tex := Sprites.texture("king_in_yellow_fallen")
		var sz := tex.get_size() * 2
		ci.draw_texture_rect(tex, Rect2((spot - Vector2(sz.x / 2, sz.y)).round(), sz), false, Color(0.82, 0.78, 0.74))
	var dim := float(opts.get("dim", 0.0))
	if dim > 0.0:
		ci.draw_rect(r, Color(Pal.VOID, dim))


static func _towers(ci: CanvasItem, r: Rect2, hy: float, t: float, wide: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1895
	var spans := [[0.0, 0.36, 1.0], [0.84, 1.0, 0.55]] if wide else [[0.0, 0.42, 0.85], [0.62, 1.0, 0.7]]
	for span in spans:
		var x := r.position.x + r.size.x * float(span[0])
		var x_end := r.position.x + r.size.x * float(span[1])
		var tall := r.size.y * (0.3 if wide else 0.2) * float(span[2])
		# A long wall first, then the towers on it.
		ci.draw_rect(Rect2(x, hy - 7, x_end - x, 7), Pal.SHADOW)
		while x < x_end:
			var w := roundf(rng.randf_range(6, 20))
			var h := roundf(tall * rng.randf_range(0.25, 1.0))
			if absf(x - (r.position.x + r.size.x * 0.11)) < 40 and wide:
				h = roundf(tall * 1.15)
			var col := Pal.INK if rng.randf() < 0.55 else Pal.SHADOW
			ci.draw_rect(Rect2(x, hy - h, w, h), col)
			match rng.randi() % 4:
				0:
					ci.draw_colored_polygon(PackedVector2Array([Vector2(x - 1, hy - h), Vector2(x + w + 1, hy - h), Vector2(x + w / 2.0, hy - h - w * 1.8)]), col)
				1:
					disc(ci, Vector2(x + w / 2.0, hy - h), w / 2.0 + 1, col)
					ci.draw_rect(Rect2(x + floorf(w / 2.0), hy - h - w / 2.0 - 7, 1, 7), col)
				2:
					for b in int(w / 4):
						ci.draw_rect(Rect2(x + b * 4, hy - h - 3, 2, 3), col)
				_:
					ci.draw_rect(Rect2(x + floorf(w / 2.0) - 1, hy - h - 14, 2, 14), col)
			for wi in rng.randi_range(0, 3):
				var wy := hy - roundf(h * rng.randf_range(0.2, 0.85))
				var lit := sin(t * 0.3 + wi * 2.0 + x) > -0.8
				if lit:
					ci.draw_rect(Rect2(x + roundf(rng.randf_range(1, maxf(1, w - 3))), wy, 2, 2), Pal.BRASS2 if wi % 2 == 0 else Pal.VEL3)
			x += w + roundf(rng.randf_range(-2, 10))


## The King in Yellow standing on the water, his tatters moving, his
## reflection under him.
static func king(ci: CanvasItem, feet: Vector2, t: float, scale_by: int = 2) -> void:
	var tex := Sprites.texture("king_in_yellow")
	var sz := tex.get_size()
	var bob := roundf(sin(t * 0.8) * 1.5)
	var top_left := Vector2(roundf(feet.x - sz.x * scale_by / 2.0), feet.y - sz.y * scale_by + bob)
	# Reflection: the sprite upside down, broken by the waves.
	for i in int(sz.y):
		var row := int(sz.y) - 1 - i
		var dy := feet.y + 1 + i * scale_by * 0.55
		var dx := roundf(sin(t * 2.0 + i * 0.6) * (1.0 + i * 0.04) * scale_by)
		var a := 0.42 * (1.0 - float(i) / sz.y)
		ci.draw_texture_rect_region(tex, Rect2(top_left.x + dx, roundf(dy), sz.x * scale_by, scale_by), Rect2(0, row, sz.x, 1), Color(0.7, 0.55, 0.5, a))
	# The tatters, trailing on a wind from the lake.
	for k in 5:
		var hx := top_left.x + (14 + k * 9) * scale_by
		var hy := feet.y - 6 * scale_by + bob
		var pts := PackedVector2Array()
		for s in 4:
			pts.append(Vector2(roundf(hx + s * 4 * scale_by + sin(t * 3.0 + k + s) * 2.0), roundf(hy + s * 1.5 * scale_by + sin(t * 2.2 + k * 1.3 + s) * 2.0)))
		ci.draw_polyline(pts, Pal.KING0 if k % 2 else Pal.KING1, float(scale_by))
	ci.draw_texture_rect(tex, Rect2(top_left, sz * scale_by), false)


# --- The proscenium --------------------------------------------------------------------

## The house curtain in the opening `r`: `open` 0 is closed, 1 is drawn back
## and tied at the sides. `banded` keeps to the five velvet colours, for a
## curtain drawn where the palette pass will not dither it.
static func curtain(ci: CanvasItem, r: Rect2, open: float, t: float, banded: bool = false) -> void:
	var o := clampf(open, 0.0, 1.0)
	var half := lerpf(r.size.x / 2.0 + 2.0, r.size.x * 0.085, o)
	var waist := o * 0.55
	var sway := sin(t * 0.7) * 0.2 + (1.0 - absf(o * 2.0 - 1.0)) * sin(t * 6.0) * 0.15
	var vel := [Pal.VEL0, Pal.VEL1, Pal.VEL2, Pal.VEL3, Pal.VEL4]
	for side in 2:
		var cols := int(ceil(half / 2.0))
		for i in cols:
			var u := (i + 0.5) / cols
			var s := 0.5 + 0.5 * sin(u * 7.0 * TAU + sway + side * 1.3)
			s = s * 0.8 + 0.12 * sin(u * 19.0 * TAU + side) + 0.1
			if u > 0.97:
				s = 0.95
			var col: Color = vel[clampi(int(roundf(s * 4.0)), 0, 4)] if banded else ramp(vel, clampf(s, 0.0, 1.0))
			var x := r.position.x + i * 2.0 if side == 0 else r.end.x - (i + 1) * 2.0
			# Tied back: the cloth hangs from its full width at the top, is
			# drawn in to the rope at 60% of the height, and flares out below.
			# A column near the inner edge is missing between ya and yb.
			var top := r.position.y
			var bottom := r.end.y
			var k := (1.0 - u) / waist if waist > 0.0 else 9.0
			if k < 1.0:
				var ya := 0.6 * pow(k, 2.0 / 3.0)
				var yb := minf(1.0, 0.6 + 0.4 * (1.0 - k) / 0.7)
				var a := roundf(r.position.y + r.size.y * ya)
				var b := roundf(r.position.y + r.size.y * yb)
				if a > top:
					ci.draw_rect(Rect2(x, top, 2, a - top), col)
				if b < bottom:
					ci.draw_rect(Rect2(x, b, 2, bottom - b), col)
			else:
				ci.draw_rect(Rect2(x, top, 2, bottom - top), col)
		# Gold hem along the bottom.
		var hx := r.position.x if side == 0 else r.end.x - half
		ci.draw_rect(Rect2(roundf(hx), r.end.y - 4, roundf(half), 2), Pal.BRASS2)
		ci.draw_rect(Rect2(roundf(hx), r.end.y - 2, roundf(half), 2), Pal.BRASS1)
		if o > 0.05:
			var wy := roundf(r.position.y + r.size.y * 0.6)
			var inner := r.position.x + half * (1.0 - waist) + 2.0 if side == 0 else r.end.x - half * (1.0 - waist) - 2.0
			var x0 := r.position.x if side == 0 else inner
			var x1 := inner if side == 0 else r.end.x
			ci.draw_rect(Rect2(roundf(x0), wy - 2, roundf(x1 - x0), 4), Pal.BRASS3)
			ci.draw_rect(Rect2(roundf(x0), wy - 2, roundf(x1 - x0), 1), Pal.BRASS4)
			var tx := roundf(inner + (-3 if side == 0 else 1))
			ci.draw_rect(Rect2(tx, wy + 2, 2, 10), Pal.BRASS2)
			ci.draw_rect(Rect2(tx - 2, wy + 10, 6, 8), Pal.BRASS3)
			ci.draw_rect(Rect2(tx - 2, wy + 17, 6, 1), Pal.BRASS1)
	# Shade at the top, and the footlights' warmth at the bottom.
	var span := Rect2(r.position.x, r.position.y, r.size.x, r.size.y)
	for b in 10:
		ci.draw_rect(Rect2(span.position.x, span.position.y + b * 4, span.size.x, 4), Color(Pal.VOID, 0.32 - b * 0.03))


## Everything round the opening: the wall, the gilt molding, the swagged
## valance with its fringe, the apron with the footlights. `lights` dims the
## footlights (0..1).
static func frame(ci: CanvasItem, view: Rect2, r: Rect2, t: float, lights: float = 1.0) -> void:
	# The wall of the house.
	ci.draw_rect(Rect2(view.position, Vector2(view.size.x, r.position.y - view.position.y)), Pal.INK)
	ci.draw_rect(Rect2(view.position.x, r.position.y, r.position.x - view.position.x, r.size.y), Pal.INK)
	ci.draw_rect(Rect2(r.end.x, r.position.y, view.end.x - r.end.x, r.size.y), Pal.INK)
	for side in 2:
		var px := view.position.x + 10 if side == 0 else r.end.x + 14
		var pw := r.position.x - view.position.x - 24
		if pw > 10:
			ci.draw_rect(Rect2(px, r.position.y + 20, pw, r.size.y - 40), Pal.SHADOW)
			ci.draw_rect(Rect2(px + 3, r.position.y + 23, pw - 6, r.size.y - 46), Pal.INK)
			ci.draw_rect(Rect2(px, r.position.y + 20, pw, 1), Pal.BRASS0)
	# Valance: swagged velvet across the top, with a gold fringe.
	var vh := roundf(r.size.y * (0.085 if r.size.x > r.size.y else 0.05))
	var swags := 7 if r.size.x > r.size.y else 4
	var sw := r.size.x / swags
	var x := r.position.x
	while x < r.end.x:
		var f := fmod(x - r.position.x, sw) / sw
		var sag := sin(f * PI) * vh * 0.55
		var fold := 0.5 + 0.5 * sin(f * TAU * 3.0)
		var col := ramp([Pal.VEL1, Pal.VEL2, Pal.VEL3], fold)
		var h := roundf(vh + sag)
		ci.draw_rect(Rect2(x, r.position.y, 2, h), col)
		ci.draw_rect(Rect2(x, r.position.y + h, 2, 2), Pal.BRASS3)
		if int(x) % 4 == 0:
			ci.draw_rect(Rect2(x, r.position.y + h + 2, 1, 3 + int(x) % 3), Pal.BRASS2)
		x += 2.0
	for i in swags + 1:
		var tx := roundf(r.position.x + i * sw)
		ci.draw_rect(Rect2(tx - 2, r.position.y + vh - 2, 4, 4), Pal.BRASS4)
		ci.draw_rect(Rect2(tx - 1, r.position.y + vh + 2, 2, 6), Pal.BRASS2)
		ci.draw_rect(Rect2(tx - 3, r.position.y + vh + 7, 6, 9), Pal.BRASS3)
		ci.draw_rect(Rect2(tx - 3, r.position.y + vh + 15, 6, 1), Pal.BRASS1)
	# The gilt molding round the opening.
	var bands := [[Pal.BRASS0, 2], [Pal.BRASS2, 3], [Pal.BRASS4, 1], [Pal.BRASS3, 2], [Pal.BRASS1, 2], [Pal.BRASS0, 2]]
	var g := 12.0
	for b in bands:
		var w := float(b[1])
		var o := Rect2(r.position - Vector2(g, g), r.size + Vector2(g, g) * 2)
		ci.draw_rect(Rect2(o.position, Vector2(o.size.x, w)), b[0])
		ci.draw_rect(Rect2(o.position.x, o.position.y, w, o.size.y), b[0])
		ci.draw_rect(Rect2(o.end.x - w, o.position.y, w, o.size.y), b[0])
		g -= w
	for c in [r.position + Vector2(-6, -6), Vector2(r.end.x + 6, r.position.y - 6)]:
		disc(ci, c, 7, Pal.BRASS1)
		disc(ci, c, 5, Pal.BRASS3)
		disc(ci, c, 2, Pal.BRASS0)
		ci.draw_rect(Rect2(c + Vector2(-2, -4), Vector2(2, 1)), Pal.BRASS4)
	# The cartouche over the opening: the second act.
	var cart := Vector2(roundf(r.position.x + r.size.x / 2.0), r.position.y - 4)
	disc(ci, cart, 17, Pal.BRASS0)
	disc(ci, cart, 15, Pal.BRASS2)
	disc(ci, cart, 12, Pal.BRASS3)
	disc(ci, cart + Vector2(0, 1), 10, Pal.BRASS1)
	for i in 2:
		ci.draw_rect(Rect2(cart.x - 5 + i * 7, cart.y - 6, 3, 12), Pal.BRASS4)
		ci.draw_rect(Rect2(cart.x - 6 + i * 7, cart.y - 6, 5, 1), Pal.BRASS4)
		ci.draw_rect(Rect2(cart.x - 6 + i * 7, cart.y + 5, 5, 1), Pal.BRASS4)
	# The apron: boards, the lip, the footlights, the pit.
	var floor_top := r.end.y + 2
	var apron := view.end.y - floor_top
	ci.draw_rect(Rect2(view.position.x, floor_top, view.size.x, apron), Pal.WOOD1)
	var ly := floor_top
	var step := 4.0
	while ly < floor_top + apron * 0.55:
		ci.draw_rect(Rect2(view.position.x, roundf(ly), view.size.x, 1), Pal.WOOD0)
		var off := fmod(ly * 13.0, 60.0)
		var sx := view.position.x - off
		while sx < view.end.x:
			ci.draw_rect(Rect2(roundf(sx), roundf(ly), 1, roundf(step)), Pal.WOOD0)
			sx += 60.0
		ly += step
		step += 1.5
	var lip := roundf(floor_top + apron * 0.55)
	ci.draw_rect(Rect2(view.position.x, lip, view.size.x, 2), Pal.BRASS2)
	ci.draw_rect(Rect2(view.position.x, lip + 2, view.size.x, 1), Pal.BRASS0)
	ci.draw_rect(Rect2(view.position.x, lip + 3, view.size.x, view.end.y - lip - 3), Pal.VOID)
	for i in range(0, int(view.size.x / 64.0) + 1):
		var lx := view.position.x + 32 + i * 64
		var flick := 0.9 + 0.1 * sin(t * 9.0 + i * 2.7)
		disc(ci, Vector2(lx, lip - 4), 18, Color(Pal.FIRE3, 0.08 * lights * flick))
		disc(ci, Vector2(lx, lip - 4), 9, Color(Pal.PARCH, 0.14 * lights * flick))
		ci.draw_rect(Rect2(lx - 6, lip - 2, 12, 4), Pal.BRASS1)
		ci.draw_rect(Rect2(lx - 3, lip - 5, 6, 3), Pal.BONE if lights > 0.5 else Pal.SLATE2)
	ci.draw_rect(Rect2(r.position.x, r.end.y, r.size.x, 2), Pal.BRASS1)


## The house curtain's light from the footlights, laid over a closed curtain.
static func footlight_glow(ci: CanvasItem, r: Rect2, lights: float = 1.0) -> void:
	for b in 12:
		ci.draw_rect(Rect2(r.position.x, r.end.y - (b + 1) * 5, r.size.x, 5), Color(Pal.FIRE3, (0.13 - b * 0.011) * lights))


# --- Lettering -------------------------------------------------------------------------

## Display lettering for `text` (capitals): the pixel font doubled twice, in
## gilt with a dark outline and a drop shadow. Cached.
static func title_texture(text: String) -> ImageTexture:
	var key := text.to_upper()
	if _titles.has(key):
		return _titles[key]
	var glyphs: Array = []
	var width := 0
	for ch in PixelFont.clean(key):
		if ch == " " or not PixelFont.GLYPHS.has(ch):
			glyphs.append({"w": 20, "rows": []})
			width += 20
			continue
		var rows := String(PixelFont.GLYPHS[ch]).split(" ")
		var w := rows[0].length()
		var d1 := PixelFont._double(rows, w)
		var d2 := PixelFont._double(PackedStringArray(d1), w * 2)
		glyphs.append({"w": w * 4, "rows": d2})
		width += w * 4 + 6
	var pad := 4
	var h := 28
	var mask := PackedByteArray()
	var mw := width + pad * 2 + 3
	var mh := h + pad * 2 + 3
	mask.resize(mw * mh)
	var x := pad
	for g in glyphs:
		var rows: Array = g["rows"]
		for ry in mini(rows.size(), h):
			var row := String(rows[ry])
			for rx in row.length():
				if row[rx] == "#":
					mask[(pad + ry) * mw + x + rx] = 1
		x += int(g["w"]) + (6 if not rows.is_empty() else 0)
	# Outline (2) and drop shadow (1) round the letters.
	var layer := PackedByteArray()
	layer.resize(mw * mh)
	for py in mh:
		for px in mw:
			if mask[py * mw + px] != 1:
				continue
			if px + 3 < mw and py + 3 < mh and layer[(py + 3) * mw + px + 3] == 0:
				layer[(py + 3) * mw + px + 3] = 1
			for dy in range(-2, 3):
				for dx in range(-2, 3):
					if absi(dx) + absi(dy) <= 3:
						var qx := px + dx
						var qy := py + dy
						if qx >= 0 and qy >= 0 and qx < mw and qy < mh:
							layer[qy * mw + qx] = 2
	var img := Image.create_empty(mw, mh, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var fill := [Pal.BONE, Pal.BRASS4, Pal.BRASS4, Pal.BRASS3, Pal.BRASS3, Pal.BRASS2, Pal.BRASS2]
	for py in mh:
		for px in mw:
			var i := py * mw + px
			if mask[i] == 1:
				var u := float(py - pad) / h
				var c: Color = fill[clampi(int(u * fill.size()), 0, fill.size() - 1)]
				if mask[i - mw] == 0:
					c = Pal.BONE
				elif mask[i + mw] == 0:
					c = Pal.BRASS1
				elif mask[i - 1] == 0 and u > 0.5:
					c = Pal.BRASS1
				img.set_pixel(px, py, c)
			elif layer[i] == 2:
				img.set_pixel(px, py, Pal.VOID)
			elif layer[i] == 1:
				img.set_pixel(px, py, Pal.VEL0)
	var tex := ImageTexture.create_from_image(img)
	_titles[key] = tex
	return tex


## Draws display lettering centred on `center_top`, at a whole-number scale.
static func title(ci: CanvasItem, text: String, center_top: Vector2, scale_by: int = 2, alpha: float = 1.0) -> void:
	var tex := title_texture(text)
	var sz := tex.get_size() * scale_by
	ci.draw_texture_rect(tex, Rect2(Vector2(roundf(center_top.x - sz.x / 2.0), roundf(center_top.y)), sz), false, Color(1, 1, 1, alpha))


## The size display lettering takes at a scale.
static func title_size(text: String, scale_by: int = 2) -> Vector2:
	return title_texture(text).get_size() * scale_by


## Plain text in the pixel font (small, or the doubled font when `big`),
## centred on `center_top`, with a one-pixel shadow.
static func text_c(ci: CanvasItem, center_top: Vector2, text: String, color: Color, big: bool = false) -> void:
	var t := PixelFont.clean(text)
	var s := 2 if big else 1
	var w := PixelFont.width(t) * s
	var f := PixelFont.font_hi() if big else PixelFont.font()
	var base := Vector2(roundf(center_top.x - w / 2.0), center_top.y + 7 * s)
	ci.draw_string(f, base + Vector2(1, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelFont.SIZE * s, Pal.VOID)
	ci.draw_string(f, base, t, HORIZONTAL_ALIGNMENT_LEFT, -1, PixelFont.SIZE * s, color)


## A gilt rule with a lozenge in the middle, under a title.
static func rule(ci: CanvasItem, center: Vector2, half_width: float) -> void:
	ci.draw_rect(Rect2(roundf(center.x - half_width), center.y, roundf(half_width * 2), 1), Pal.BRASS2)
	ci.draw_rect(Rect2(roundf(center.x - half_width * 0.6), center.y + 2, roundf(half_width * 1.2), 1), Pal.BRASS1)
	for i in 4:
		ci.draw_rect(Rect2(center.x - i - 1, center.y - 3 + i, (i + 1) * 2, 1), Pal.BRASS4)
		ci.draw_rect(Rect2(center.x - i - 1, center.y + 4 - i, (i + 1) * 2, 1), Pal.BRASS3)


# --- Whole pictures --------------------------------------------------------------------

## The closed curtain with the title on it: the boot splash, and the first
## frame of the title screen.
static func splash(ci: CanvasItem, view: Rect2, t: float) -> void:
	var r := opening(view)
	vista(ci, r, t)
	curtain(ci, r, 0.0, t)
	footlight_glow(ci, r)
	frame(ci, view, r, t)
	logo(ci, view, 0.0)


## The theatre bill and the title, placed for how far the curtain is open:
## centred on the closed curtain, risen to the top once it is open.
static func logo(ci: CanvasItem, view: Rect2, open: float, alpha: float = 1.0) -> void:
	var r := opening(view)
	var wide := view.size.x > view.size.y
	var e := ease(clampf(open, 0.0, 1.0), -2.0)
	var scale_by := 2 if wide else 1
	var sz := title_size(LOGO, scale_by)
	var closed_y := r.position.y + r.size.y * 0.42 - sz.y / 2.0
	var open_y := r.position.y + r.size.y * (0.11 if wide else 0.08)
	var y := roundf(lerpf(closed_y, open_y, e))
	var cx := roundf(view.position.x + view.size.x / 2.0)
	text_c(ci, Vector2(cx, y - 16), "THE ARCADY THEATRE  -  NEW YORK  -  1920", Color(Pal.PARCH, alpha))
	title(ci, LOGO, Vector2(cx, y), scale_by, alpha)
	rule(ci, Vector2(cx, y + sz.y + 6), minf(sz.x * 0.45, 220.0))
	if not wide and open < 0.5:
		text_c(ci, Vector2(cx, y + sz.y + 16), "THE KING IN YELLOW", Color(Pal.PARCH, alpha))
