class_name Tex
## Pixel textures for the playhouse, generated in code. 32 x 32 pixels is one
## 5-ft square (1.5 m), the same density as the 32 x 48 sprites; materials map
## them in world space so every surface has the same pixel size.
## On walls the texture runs upright from the floor: a box from 0 to h metres
## shows the bottom h / 1.5 of the texture, which is why the stage front keeps
## its brass lip a third of the way down.

const PX := 32
const BAYER := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
const WOOD := [Pal.WOOD0, Pal.WOOD1, Pal.WOOD2, Pal.WOOD3, Pal.WOOD4, Pal.WOOD5]
const VEL := [Pal.VEL0, Pal.VEL1, Pal.VEL2, Pal.VEL3, Pal.VEL4]
const BRASS := [Pal.BRASS0, Pal.BRASS1, Pal.BRASS2, Pal.BRASS3, Pal.BRASS4]
const KING := [Pal.KING0, Pal.KING1, Pal.KING2, Pal.KING3]

## Ramps for the campaign's locations, darkest first.
const BOARD := [Pal.WOOD0, Pal.WOOD1, Pal.WOOD2, Pal.WOOD3, Pal.WOOD4]
const SCUFF := [Pal.WOOD0, Pal.WOOD1, Pal.BRASS0, Pal.BRASS1, Pal.BRASS2]
const PLASTER := [Pal.SEPIA, Pal.BRASS1, Pal.BRASS2, Pal.PARCH_DARK, Pal.BONE_SHADE, Pal.PARCH]
const DARKWOOD := [Pal.VOID, Pal.WOOD0, Pal.WOOD1, Pal.WOOD2, Pal.WOOD3, Pal.WOOD4]
const IRON := [Pal.VOID, Pal.INK, Pal.STEEL0, Pal.STEEL1, Pal.STEEL2, Pal.STEEL3, Pal.STEEL4]
const SLATE := [Pal.VOID, Pal.INK, Pal.SLATE1, Pal.SLATE2, Pal.SLATE3, Pal.MIST]
const EARTH := [Pal.VOID, Pal.WOOD0, Pal.WOOD1, Pal.SEPIA, Pal.BRASS1, Pal.BRASS2]
const LIME := [Pal.SHADOW, Pal.STONE0, Pal.STONE1, Pal.BONE_SHADE, Pal.BONE]
const MUD := [Pal.VOID, Pal.INK, Pal.MOLD0, Pal.MOLD1, Pal.MOLD2]
const PEARL := [Pal.VOID, Pal.PURP0, Pal.PEARL0, Pal.PEARL1, Pal.PEARL2, Pal.BONE]

## Material names by encounter, in contact-sheet order.
const SETS := {
	"the_house": ["floor", "stage", "carpet_l", "carpet_r", "cushion", "seat_back", "wainscot", "wallpaper", "gilt", "curtain", "drape", "stage_front", "banner"],
	"the_repairer": ["boards", "plaster", "papers", "desk", "iron_safe", "armour_rack"],
	"the_churchyard": ["grass", "gravel", "grave_dirt", "headstone", "church_stone", "iron_fence"],
	"the_court_of_the_dragon": ["flagstone", "nave_wall", "pew", "pillar_stone", "altar", "stained_glass", "organ_pipes"],
	"the_lake_of_hali": ["shore_mud", "black_water", "wet_rock", "reeds", "hali_sky"],
	"carcosa": ["carcosa_paving", "carcosa_wall", "carcosa_dais", "rubble", "masque_drape", "carcosa_sky"],
}
## Lit only by themselves (albedo black, the texture as emission).
const EMISSIVE := ["stained_glass", "hali_sky", "carcosa_sky"]
## Cut out where the texture is clear, and seen from both sides.
const CUTOUT := ["iron_fence", "reeds"]
## Wide pictures, not tiles: mapped once over the mesh's own UVs (0..1), the
## bottom row being the horizon. They wrap left to right, so they also suit
## a cylinder around the set.
const SKIES := ["hali_sky", "carcosa_sky"]

## A damask motif, mirrored left to right. # is the pattern, + its shadow.
const DAMASK := [
	".......##.......",
	"......#..#......",
	"......#..#......",
	".....#.##.#.....",
	"..##.#.##.#.##..",
	".#..##.##.##..#.",
	".#...#.##.#...#.",
	"..#...####...#..",
	"...##..##..##...",
	".....##..##.....",
	"...##..##..##...",
	"..#...#..#...#..",
	"..#..#....#..#..",
	"...##......##...",
	"................",
	"................",
]

## How each surface takes the light when `cinematic` is on.
const POLISHED := ["floor", "stage", "wainscot", "boards", "desk", "pew", "carcosa_paving", "carcosa_dais"]
const METAL := ["gilt", "iron_safe", "armour_rack", "organ_pipes"]
const WET := ["black_water", "wet_rock"]
const STONE := ["headstone", "church_stone", "flagstone", "nave_wall", "pillar_stone", "altar", "carcosa_wall", "rubble", "gravel", "grave_dirt"]
const GRAINED := ["floor", "stage", "wainscot", "boards", "desk", "pew"]
const WOVEN := ["carpet_l", "carpet_r", "curtain", "drape", "cushion", "seat_back", "masque_drape"]

static var _cache := {}
## Set by the encounter scene: finer grain, relief and sheen on every surface.
## Off, the original textures (and the contact sheets) are unchanged.
static var cinematic := false


static func _img(w: int = PX, h: int = PX) -> Image:
	var img := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	return img


static func _rng(seed_value: int) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = seed_value
	return r


## A color from a ramp at a fractional step, ordered-dithered between steps.
static func _ramp_at(ramp: Array, level: float, x: int, y: int) -> Color:
	var l := clampf(level, 0.0, ramp.size() - 1.0)
	var i := int(floor(l))
	var t: float = (BAYER[(y % 4) * 4 + (x % 4)] + 0.5) / 16.0
	if l - i > t and i + 1 < ramp.size():
		i += 1
	return ramp[i]


static func _step(ramp: Array, i: int) -> Color:
	return ramp[clampi(i, 0, ramp.size() - 1)]


static func get_image(tex_name: String) -> Image:
	if _cache.has(tex_name):
		return _cache[tex_name]
	var img: Image
	match tex_name:
		"floor": img = _planks(false)
		"stage": img = _planks(true)
		"carpet_l": img = _carpet(false)
		"carpet_r": img = _carpet(true)
		"cushion": img = _cushion()
		"seat_back": img = _seat_back()
		"wainscot": img = _wainscot()
		"wallpaper": img = _wallpaper()
		"gilt": img = _gilt()
		"curtain": img = _curtain(VEL, 31)
		"drape": img = _curtain([Pal.VOID, Pal.INK, Pal.SHADOW, Pal.DUSK, Pal.SLATE1], 33)
		"stage_front": img = _stage_front()
		"banner": img = _banner()
		"boards": img = _boards()
		"plaster": img = _plaster()
		"papers": img = _papers()
		"desk": img = _desk()
		"iron_safe": img = _iron_safe()
		"armour_rack": img = _armour_rack()
		"grass": img = _grass()
		"gravel": img = _gravel()
		"grave_dirt": img = _grave_dirt()
		"headstone": img = _headstone()
		"church_stone": img = _church_stone()
		"iron_fence": img = _iron_fence()
		"flagstone": img = _flagstone()
		"nave_wall": img = _nave_wall()
		"pew": img = _pew()
		"pillar_stone": img = _pillar_stone()
		"altar": img = _altar()
		"stained_glass": img = _stained_glass()
		"organ_pipes": img = _organ_pipes()
		"shore_mud": img = _shore_mud()
		"black_water": img = _black_water()
		"wet_rock": img = _wet_rock()
		"reeds": img = _reeds()
		"hali_sky": img = _hali_sky()
		"carcosa_paving": img = _carcosa_paving()
		"carcosa_wall": img = _carcosa_wall()
		"carcosa_dais": img = _carcosa_dais()
		"rubble": img = _rubble()
		"masque_drape": img = _masque_drape()
		"carcosa_sky": img = _carcosa_sky()
		_: img = _img()
	_cache[tex_name] = img
	return img


static func texture(tex_name: String) -> ImageTexture:
	var key := "t:" + tex_name
	if not _cache.has(key):
		_cache[key] = ImageTexture.create_from_image(get_image(tex_name))
	return _cache[key]


## Nearest-filtered material that tiles once per square in world space.
## Names in EMISSIVE glow with their own colours (tint scales the glow), names
## in CUTOUT are alpha-scissored and two-sided, and SKIES use the mesh's UVs.
static func material(tex_name: String, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var key := "m:%s:%s:%s" % [tex_name, tint.to_html(), str(cinematic)]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture(tex_name)
	m.albedo_color = tint
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_triplanar_sharpness = 40.0
	m.uv1_scale = Vector3.ONE / 1.5
	m.roughness = 1.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	if tex_name in SKIES:
		m.uv1_triplanar = false
		m.uv1_world_triplanar = false
		m.uv1_scale = Vector3.ONE
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.disable_receive_shadows = true
	if tex_name in EMISSIVE:
		m.albedo_color = Color.BLACK
		m.emission_enabled = true
		m.emission_texture = m.albedo_texture
		m.emission = tint
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_energy_multiplier = 1.0
	if tex_name in CUTOUT:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.5
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Emissive panes, skies and cut-outs keep their drawn look.
	if cinematic and tex_name != "banner" and not (tex_name in EMISSIVE or tex_name in SKIES or tex_name in CUTOUT):
		m.albedo_texture = _detail_texture(tex_name)
		m.normal_enabled = true
		m.normal_texture = _relief_texture(tex_name)
		m.normal_scale = 0.32 if tex_name in POLISHED or tex_name in METAL or tex_name in STONE else 0.16
		m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
		m.roughness = 0.94
		if tex_name in WET:
			m.roughness = 0.35
		elif tex_name in POLISHED:
			m.roughness = 0.68
		elif tex_name in METAL:
			m.roughness = 0.48
			m.metallic = 0.42
	_cache[key] = m
	return m


## Floorboards (or stage boards, running the other way): eight boards a
## square, each with a lit edge, a dark seam, grain streaks, the odd knot and
## a butt joint with a nail either side.
static func _planks(stage: bool) -> Image:
	var r := _rng(11 if stage else 7)
	var img := _img()
	var tones := [3, 3, 4, 3] if stage else [2, 2, 3, 2]
	var seam := 1 if stage else 0
	for plank in 8:
		var tone: int = tones[r.randi() % tones.size()]
		var joint := r.randi_range(2, 29)
		var streaks: Array = []
		for s in 3:
			streaks.append([r.randi_range(1, 2), r.randi_range(0, PX - 1), r.randi_range(5, 15)])
		var knot := r.randi_range(4, 27) if r.randf() < 0.35 else -10
		var lit_edge := r.randf() < 0.6
		for a in PX:
			for b in 4:
				var lv := tone
				if b == 3:
					lv = seam
				elif b == 0 and lit_edge:
					lv = tone + 1
				else:
					for st in streaks:
						if b == int(st[0]) and posmod(a - int(st[1]), PX) < int(st[2]):
							lv = tone - 1
					if absi(a - knot) <= 1 and b >= 1:
						lv = tone - (2 if a == knot else 1)
				if a == joint and b < 3:
					lv = seam
				var c := _step(WOOD, lv)
				if stage:
					img.set_pixel(plank * 4 + b, a, c)
				else:
					img.set_pixel(a, plank * 4 + b, c)
		for nail in [joint - 1, joint + 1]:
			var at := Vector2i(posmod(nail, PX), plank * 4 + 1)
			if stage:
				at = Vector2i(at.y, at.x)
			img.set_pixelv(at, Pal.BRASS2)
	return img


## One half of the aisle runner: worn velvet pile with a lozenge pattern and
## a twisted brass braid along the outer edge.
static func _carpet(right: bool) -> Image:
	var r := _rng(21)
	var img := _img()
	for y in PX:
		for x in PX:
			var e := (PX - 1 - x) if right else x
			var c: Color = Pal.VEL2
			if e == 0:
				c = Pal.VEL0
			elif e == 1:
				c = Pal.VEL1
			elif e == 2 or e == 6:
				c = Pal.BRASS0
			elif e <= 5:
				var twist := posmod(y + (e - 3) * 2, 6)
				c = Pal.BRASS3 if twist < 2 else (Pal.BRASS2 if twist < 4 else Pal.BRASS1)
			elif e == 7:
				c = Pal.VEL1
			else:
				var fx := e - 8
				var fy := y % 16
				var d := absi(fx - 12) + absi(fy - 8)
				var n := r.randf()
				if d == 6:
					c = Pal.VEL3
				elif d == 5 or d == 7:
					c = Pal.VEL1
				elif d == 0:
					c = Pal.BRASS2
				elif d <= 2:
					c = Pal.VEL3 if (fx + fy) % 2 == 0 else Pal.VEL2
				elif n < 0.09:
					c = Pal.VEL1
				elif n > 0.975:
					c = Pal.VEL3
			img.set_pixel(x, y, c)
	return img


## Seat cushions, two seats a square: piped top, button tufts, darker toward the floor.
static func _cushion() -> Image:
	var img := _img()
	for y in PX:
		for x in PX:
			var sx := x % 16
			var c: Color
			if sx == 0:
				c = Pal.WOOD1
			elif sx == 1:
				c = Pal.WOOD3
			else:
				var lv := 3
				if y == 0 or y == 23:
					lv = 4
				elif y == 1 or y == 24:
					lv = 1
				elif sx == 2:
					lv = 4
				elif sx >= 14:
					lv = 2
				if y >= 28:
					lv -= 1
				if y == 31:
					lv = 0
				for b in [Vector2i(8, 9), Vector2i(8, 17)]:
					var d := absi(sx - b.x) + absi(y - b.y)
					if d == 0:
						lv = 0
					elif d == 1:
						lv = 1
					elif d == 2 and (y < b.y or sx < b.x):
						lv = 4
				c = _step(VEL, lv)
			img.set_pixel(x, y, c)
	return img


## Chesterfield seat backs: diamond tufting under a wooden rail.
static func _seat_back() -> Image:
	var img := _img()
	for y in PX:
		for x in PX:
			var sx := x % 16
			var c: Color
			var rail := y % 16
			if y >= 12 and y <= 15 or y <= 3:
				var k := rail % 4 if y <= 3 else y - 12
				c = [Pal.WOOD4, Pal.WOOD3, Pal.WOOD2, Pal.WOOD0][k]
			elif sx == 0:
				c = Pal.WOOD1
			else:
				var pu := posmod(sx + y, 8)
				var pv := posmod(sx - y, 8)
				var lv := 2
				if pu == 0 and pv == 0:
					c = Pal.VEL0
					img.set_pixel(x, y, c)
					continue
				if pu == 0 or pv == 0:
					lv = 1
				elif pv - pu >= 3:
					lv = 4
				elif pv - pu >= 0:
					lv = 3
				elif pu - pv >= 4:
					lv = 1
				if sx == 15:
					lv = mini(lv, 1)
				c = _step(VEL, lv)
			img.set_pixel(x, y, c)
	return img


## Raised wood panels: lit top and left bevels, dark bottom and right, grain in the field.
static func _wainscot() -> Image:
	var r := _rng(61)
	var img := _img()
	var grain: Array[int] = []
	for i in 6:
		grain.append(r.randi_range(6, 26))
	for y in PX:
		for x in PX:
			var lv := 1
			if x < 3 or y < 3:
				lv = 2 if (y == 0 or x == 0) else 1
				if y == 2 and x >= 2:
					lv = 0
			else:
				var dl := x - 3
				var dt := y - 3
				var dr := PX - 1 - x
				var db := PX - 1 - y
				var m := mini(mini(dl, dt), mini(dr, db))
				if m < 3:
					if m == dt:
						lv = 3
					elif m == dl:
						lv = 2
					else:
						lv = 0
				else:
					lv = 2 if grain.has(x) and r.randf() < 0.7 else 1
					if r.randf() < 0.04:
						lv = 0
			img.set_pixel(x, y, _step(WOOD, lv))
	return img


## Damask wallpaper: a mirrored motif on a half-drop repeat, with a fine
## shadow under the pattern so it reads as flocked.
static func _wallpaper() -> Image:
	var img := _img()
	var r := _rng(71)
	for y in PX:
		for x in PX:
			var c: Color = Pal.SHADOW
			if x % 16 == 15 and y % 2 == 0:
				c = Pal.DUSK
			elif r.randf() < 0.03:
				c = Pal.INK
			img.set_pixel(x, y, c)
	for origin in [Vector2i(0, 0), Vector2i(16, 16)]:
		for my in 16:
			for mx in 16:
				if String(DAMASK[my])[mx] != "#":
					continue
				var p := Vector2i(posmod(origin.x + mx, PX), posmod(origin.y + my, PX))
				img.set_pixelv(p, Pal.VEL1)
				var s := Vector2i(posmod(p.x + 1, PX), posmod(p.y + 1, PX))
				if img.get_pixelv(s) != Pal.VEL1:
					img.set_pixelv(s, Pal.VEL0)
	return img


## Carved and gilded scrollwork with a row of beads.
static func _gilt() -> Image:
	var img := _img()
	for y in PX:
		for x in PX:
			var lv := 1
			var by := y % 16
			if by >= 13:
				var bead := x % 4
				lv = 0 if by == 13 or by == 15 and bead == 0 else (3 if bead == 1 and by == 14 else (4 if bead == 1 else 2))
				if bead == 0:
					lv = 0
			else:
				var wave := 3.0 * sin((y + x * 0.3) * 0.42)
				var t := posmod(int(floor(x + wave)), 8)
				match t:
					0: lv = 3
					1: lv = 4 if y % 6 == 0 else 3
					2: lv = 2
					3: lv = 2
					5: lv = 0
					_: lv = 1
			img.set_pixel(x, y, _step(BRASS, lv))
	return img


## Hanging velvet: two folds a square, shaded with ordered dithering.
static func _curtain(ramp: Array, seed_value: int) -> Image:
	var r := _rng(seed_value)
	var img := _img()
	var streak: Array[float] = []
	for x in PX:
		streak.append(r.randf_range(-0.25, 0.25))
	for y in PX:
		for x in PX:
			var f := 0.5 + 0.5 * sin(TAU * (x + 0.5) / 16.0 + 0.6)
			var lv := 0.35 + pow(f, 1.5) * 3.5 + streak[x]
			img.set_pixel(x, y, _ramp_at(ramp, lv, x, y))
	return img


## The stage's front panel: a brass lip (a third of the way down, where the
## top of the 1.125 m stage falls), then dark raised panels with a rosette.
static func _stage_front() -> Image:
	var img := _img()
	for y in PX:
		for x in PX:
			var lv := 1
			var c: Color
			if y == 8:
				c = Pal.BRASS3
			elif y == 9:
				c = Pal.BRASS2
			elif y == 10:
				c = Pal.BRASS0
			elif y < 8:
				c = Pal.WOOD1
			else:
				var dl := x - 2
				var dt := y - 13
				var dr := PX - 3 - x
				var db := PX - 3 - y
				var m := mini(mini(dl, dt), mini(dr, db))
				if m < 0:
					lv = 1 if (x % 16 != 0) else 0
				elif m < 2:
					lv = 2 if (m == dt or m == dl) else 0
				else:
					lv = 1
				c = _step(WOOD, lv)
				var d := Vector2(x + 0.5, y + 0.5).distance_to(Vector2(16, 22))
				if d < 1.6:
					c = Pal.BRASS3 if x < 16 and y < 22 else Pal.BRASS2
				elif d < 2.6:
					c = Pal.BRASS1
				elif d < 3.3:
					c = Pal.WOOD0
			img.set_pixel(x, y, c)
	return img


## The yellow banner where the Sign will hang. Reserved yellow lives here.
## The empty roundel is a placeholder: the Sign itself is commissioned art.
static func _banner() -> Image:
	var r := _rng(41)
	var w := 32
	var h := 64
	var img := _img(w, h)
	var tatter: Array[int] = []
	for x in w:
		tatter.append(52 + r.randi_range(0, 4) + (6 if x % 7 == 3 else 0) + (3 if x % 5 == 1 else 0))
	for y in h:
		for x in w:
			if y > tatter[x]:
				continue
			var f := 0.5 + 0.5 * sin(TAU * (x + 0.5) / 16.0 + 1.1)
			var c := _ramp_at(KING, 0.5 + f * 2.4, x, y)
			if y <= 1:
				c = Pal.BRASS3 if y == 0 else Pal.BRASS1
			elif y <= 4:
				c = Pal.KING0 if y == 4 else Pal.KING1
			elif x == 0 or x == w - 1:
				c = Pal.KING0
			elif y >= tatter[x] - 1:
				c = Pal.KING0
			img.set_pixel(x, y, c)
	for i in 5:
		var hx := r.randi_range(3, 28)
		var hy := r.randi_range(44, 52)
		img.set_pixel(hx, hy, Color(0, 0, 0, 0))
	var center := Vector2(15.5, 26.5)
	for y in h:
		for x in w:
			var d := Vector2(x, y).distance_to(center)
			if d > 9.0 and d < 10.4:
				img.set_pixel(x, y, Pal.KING0)
			elif absf(d - 8.0) < 0.5 and (x + y) % 2 == 0:
				img.set_pixel(x, y, Pal.KING1)
	return img


# --- Helpers for the campaign's locations ------------------------------------------

## A hash of a lattice point, in [0, 1).
static func _hash(x: int, y: int, s: int) -> float:
	var h: int = (x * 374761393 + y * 668265263 + s * 1103515245) & 0xFFFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
	h = h ^ (h >> 16)
	return float(h & 0xFFFFFF) / 16777216.0


## Smooth value noise on cells of cw x ch pixels that tiles every w x h pixels.
static func _vnoise(x: float, y: float, cw: float, ch: float, s: int, w: int = PX, h: int = PX) -> float:
	var nx := maxi(1, roundi(w / cw))
	var ny := maxi(1, roundi(h / ch))
	var fx := x / cw
	var fy := y / ch
	var ix := floori(fx)
	var iy := floori(fy)
	var tx := fx - ix
	var ty := fy - iy
	tx = tx * tx * (3.0 - 2.0 * tx)
	ty = ty * ty * (3.0 - 2.0 * ty)
	var x0 := posmod(ix, nx)
	var x1 := posmod(ix + 1, nx)
	var y0 := posmod(iy, ny)
	var y1 := posmod(iy + 1, ny)
	var top := lerpf(_hash(x0, y0, s), _hash(x1, y0, s), tx)
	var bottom := lerpf(_hash(x0, y1, s), _hash(x1, y1, s), tx)
	return lerpf(top, bottom, ty)


## Three octaves of tiling value noise, about 0..1; the largest cells are cw x ch.
static func _fbm(x: float, y: float, s: int, cw: float = 16.0, ch: float = 16.0, w: int = PX, h: int = PX) -> float:
	return (0.55 * _vnoise(x, y, cw, ch, s, w, h)
		+ 0.3 * _vnoise(x, y, cw / 2.0, ch / 2.0, s + 7, w, h)
		+ 0.15 * _vnoise(x, y, cw / 4.0, ch / 4.0, s + 13, w, h))


## The shortest offset between two points on a w x h torus.
static func _wrap_d(d: Vector2, w: int = PX, h: int = PX) -> Vector2:
	return Vector2(d.x - w * roundf(d.x / w), d.y - h * roundf(d.y / h))


## Points scattered over a w x h torus, no two closer than min_d.
static func _scatter(r: RandomNumberGenerator, n: int, min_d: float, w: int = PX, h: int = PX) -> Array[Vector2]:
	var pts: Array[Vector2] = []
	var tries := 0
	while pts.size() < n and tries < n * 300:
		tries += 1
		var p := Vector2(r.randf() * w, r.randf() * h)
		var ok := true
		for q in pts:
			if _wrap_d(p - q, w, h).length() < min_d:
				ok = false
				break
		if ok:
			pts.append(p)
	return pts


## Voronoi cells on a tiling w x h image: [cell index per pixel, and the gap
## between the nearest and second-nearest point, which is 0 on a border].
static func _cell_map(pts: Array[Vector2], w: int = PX, h: int = PX, squash: Vector2 = Vector2.ONE) -> Array:
	var ids := PackedInt32Array()
	var gaps := PackedFloat32Array()
	ids.resize(w * h)
	gaps.resize(w * h)
	for y in h:
		for x in w:
			var p := Vector2(x + 0.5, y + 0.5)
			var d1 := 1e9
			var d2 := 1e9
			var best := 0
			for i in pts.size():
				var d := (_wrap_d(p - pts[i], w, h) * squash).length()
				if d < d1:
					d2 = d1
					d1 = d
					best = i
				elif d < d2:
					d2 = d
			ids[y * w + x] = best
			gaps[y * w + x] = d2 - d1
	return [ids, gaps]


## How squarely a tiling height field faces the light from the upper left:
## positive where the ground rises toward the lower right.
static func _facing(hf: PackedFloat32Array, x: int, y: int, w: int = PX, h: int = PX) -> float:
	return hf[posmod(y + 1, h) * w + posmod(x + 1, w)] - hf[posmod(y - 1, h) * w + posmod(x - 1, w)]


## Coursed blocks. courses: [height, [widths summing to PX], offset], top
## down. Returns [block id, pixels from its left, top, right, bottom edge].
static func _block_at(x: int, y: int, courses: Array) -> Array:
	var top := 0
	for ci in courses.size():
		var c: Array = courses[ci]
		var ch: int = c[0]
		if y < top + ch:
			var lx := posmod(x - int(c[2]), PX)
			var left := 0
			var widths: Array = c[1]
			for bi in widths.size():
				var bw: int = widths[bi]
				if lx < left + bw:
					return [ci * 8 + bi, lx - left, y - top, left + bw - 1 - lx, top + ch - 1 - y]
				left += bw
		top += ch
	return [0, 0, 0, 0, 0]


## Sets a pixel, wrapping the coordinates so shapes run across the seams.
static func _put(img: Image, x: int, y: int, c: Color) -> void:
	img.set_pixel(posmod(x, img.get_width()), posmod(y, img.get_height()), c)


## Casts a one-pixel shadow to the lower right of everything drawn on a layer,
## then lays the layer over the image.
static func _lay(img: Image, layer: Image, shadow: Color) -> void:
	var w := img.get_width()
	var h := img.get_height()
	for y in h:
		for x in w:
			if layer.get_pixel(x, y).a > 0.5:
				img.set_pixel(x, y, layer.get_pixel(x, y))
			elif layer.get_pixel(posmod(x - 1, w), posmod(y - 1, h)).a > 0.5:
				img.set_pixel(x, y, shadow)


# --- Chapter II: Mr. Wilde's rooms above the armourer's shop ------------------------

## Worn floorboards: five boards of uneven width running up the square, dark
## gaps, a lit left edge, grain, a butt joint each, nails along two joists,
## and grey bare wood where feet have scuffed the stain away.
static func _boards() -> Image:
	var r := _rng(101)
	var img := _img()
	var x0 := 0
	for bw: int in [6, 7, 6, 7, 6]:
		var tone := 2.0 if r.randf() < 0.65 else 2.5
		var joint := r.randi_range(0, PX - 1)
		var streaks: Array[Vector3i] = []
		for s in 3:
			streaks.append(Vector3i(r.randi_range(1, bw - 2), r.randi_range(0, PX - 1), r.randi_range(6, 18)))
		var knot := Vector2(r.randi_range(2, bw - 3) + 0.5, r.randi_range(0, PX - 1) + 0.5)
		var has_knot := r.randf() < 0.5
		for y in PX:
			for bx in bw:
				var x := x0 + bx
				var wear := _fbm(x, y, 3, 8.0, 32.0)
				var ramp: Array = SCUFF if wear > 0.58 else BOARD
				var lv := tone
				if bx == bw - 1:
					lv = 0.0
				elif bx == 0:
					lv = tone + 1.0
				else:
					for st in streaks:
						if bx == st.x and posmod(y - st.y, PX) < st.z:
							lv -= 0.75
					var kd := Vector2(bx + 0.5 - knot.x, _wrap_d(Vector2(0, y + 0.5 - knot.y)).y).length()
					if has_knot and kd < 1.0:
						lv = tone - 1.5
					elif has_knot and kd < 2.0:
						lv -= 0.5
					if wear > 0.66:
						lv += 0.5
				var dj := posmod(y - joint, PX)
				if bx < bw - 1 and dj == 0:
					lv = 0.0
				elif bx < bw - 1 and dj == 1:
					lv = tone + 1.0
				img.set_pixel(x, y, _ramp_at(ramp, lv, x, y))
		for ny: int in [7, 23]:
			if absi(posmod(ny - joint + 16, PX) - 16) > 1:
				img.set_pixel(x0 + 1, ny, Pal.SLATE1)
				img.set_pixel(x0 + bw - 3, ny, Pal.SLATE1)
		x0 += bw
	return img


## Cracked, stained plaster: dingy cream with two tide-marked water stains and
## fine branching cracks, each dark with its lower-right lip catching the light.
static func _plaster() -> Image:
	var r := _rng(111)
	var img := _img()
	var stain := PackedByteArray()
	stain.resize(PX * PX)
	var stains := [Vector3(7.0, 6.0, 7.0), Vector3(24.0, 25.0, 4.5)]
	for y in PX:
		for x in PX:
			var p := Vector2(x + 0.5, y + 0.5)
			for s: Vector3 in stains:
				var d := _wrap_d(p - Vector2(s.x, s.y))
				var reach := s.z * (0.55 + 0.9 * _vnoise(x, y, 4.0, 4.0, 42 + int(s.z)))
				if Vector2(d.x * 1.15, d.y * 0.75).length() < reach:
					stain[y * PX + x] = 1
	for y in PX:
		for x in PX:
			var i := y * PX + x
			var lv := 3.6 + (_fbm(x, y, 41, 4.0, 4.0) - 0.5) * 1.1
			if stain[i] == 1:
				lv = 3.0
				for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if stain[posmod(y + o.y, PX) * PX + posmod(x + o.x, PX)] == 0:
						lv = 2.0
			img.set_pixel(x, y, _ramp_at(PLASTER, lv, x, y))
	var crack := PackedByteArray()
	crack.resize(PX * PX)
	var walks: Array = [[Vector2i(18, 12), 1, 14], [Vector2i(27, 20), -1, 10], [Vector2i(5, 22), 1, 8]]
	var k := 0
	while k < walks.size():
		var p: Vector2i = walks[k][0]
		var drift: int = walks[k][1]
		for step in int(walks[k][2]):
			crack[posmod(p.y, PX) * PX + posmod(p.x, PX)] = 1
			if r.randf() < 0.5:
				p.x += drift
			else:
				p.y += 1
			if r.randf() < 0.2:
				drift = -drift
			if k < 3 and step == 5:
				walks.append([p, -drift, 5])
		k += 1
	for y in PX:
		for x in PX:
			if crack[y * PX + x] == 0:
				continue
			img.set_pixel(x, y, Pal.SEPIA)
			var rx := posmod(x + 1, PX)
			if crack[y * PX + rx] == 0:
				img.set_pixel(rx, y, Pal.PARCH)
	return img


## Wilde's papers over the floor: loose sheets of close writing, two shut
## ledgers and an open one, each casting a shadow on the worn boards.
static func _papers() -> Image:
	var r := _rng(121)
	var img := _boards()
	var spots := _scatter(r, 8, 9.0)
	for k in spots.size():
		var kind := "open" if k == 3 else ("ledger" if k == 1 or k == 6 else "sheet")
		var hs := Vector2(r.randf_range(3.5, 4.5), r.randf_range(4.5, 5.5))
		if kind == "ledger":
			hs = Vector2(4.5, 6.0)
		elif kind == "open":
			hs = Vector2(7.0, 4.5)
		var ang := r.randf_range(-0.6, 0.6)
		var cs := cos(ang)
		var sn := sin(ang)
		for pass_i in 2:
			var c := spots[k] + (Vector2(1, 1) if pass_i == 0 else Vector2.ZERO)
			for y in PX:
				for x in PX:
					var d := _wrap_d(Vector2(x + 0.5, y + 0.5) - c)
					var u := d.x * cs + d.y * sn
					var v := -d.x * sn + d.y * cs
					if absf(u) > hs.x or absf(v) > hs.y:
						continue
					if pass_i == 0:
						img.set_pixel(x, y, Pal.WOOD0)
					else:
						img.set_pixel(x, y, _paper_px(kind, u, v, hs, k))
	return img


## One pixel of a sheet, ledger or open ledger at (u, v) from its centre.
static func _paper_px(kind: String, u: float, v: float, hs: Vector2, k: int) -> Color:
	var ui := floori(u + hs.x)
	var vi := floori(v + hs.y)
	var w := floori(hs.x * 2.0)
	var h := floori(hs.y * 2.0)
	if kind == "ledger":
		var cover := [Pal.VEL0, Pal.VEL1, Pal.VEL2, Pal.VEL3] if k == 1 else [Pal.GREEN0, Pal.GREEN1, Pal.GREEN2, Pal.GREEN3]
		if ui >= w - 1 or vi >= h - 1:
			return Pal.PARCH_DARK
		if (ui >= w - 3) and (vi <= 1 or vi >= h - 3):
			return Pal.BRASS2
		if ui <= 1:
			return cover[0]
		if ui == 2 or vi == 0:
			return cover[3]
		if vi >= 2 and vi <= 3 and ui >= 4 and ui <= w - 4:
			return Pal.PARCH
		return cover[2] if (ui + vi) % 5 != 0 else cover[1]
	var base: Color = Pal.BONE if k % 3 == 0 or kind == "open" else Pal.PARCH
	if ui == 0 or vi == 0:
		return Pal.BONE if kind == "sheet" else Pal.VEL2
	if ui >= w - 1 or vi >= h - 1:
		return Pal.PARCH_DARK if kind == "sheet" else Pal.VEL0
	if kind == "open":
		var mid := floori(hs.x)
		if ui == mid:
			return Pal.BRASS1
		if ui == mid - 1:
			return Pal.PARCH_DARK
		if ui == 3 or ui == mid + 3:
			return Pal.VEL3 if vi % 2 == 1 else base
		if vi % 2 == 0 and ui % 4 != 0 and _hash(ui, vi, 125 + k) < 0.5:
			return Pal.SLATE2
		return base
	if vi % 2 == 0 and vi >= 2 and vi <= h - 2 and ui >= 2 and ui <= w - 2 and _hash(ui, vi, 120 + k) < 0.65:
		return Pal.SLATE2
	return base


## A dark desk top: polished wood framing a green leather writing panel with a
## tooled gilt line, the recess lit on its lower right, and an old ink blot.
static func _desk() -> Image:
	var img := _img()
	var leather := [Pal.INK, Pal.GREEN0, Pal.GREEN1, Pal.GREEN2]
	for y in PX:
		for x in PX:
			var lv := 2.6 + (_fbm(x, y, 131, 32.0, 4.0) - 0.5) * 2.0
			var c := _ramp_at(DARKWOOD, lv, x, y)
			var ix := x - 4
			var iy := y - 4
			if ix >= -1 and ix <= 24 and iy >= -1 and iy <= 24:
				if ix == -1 or iy == -1:
					c = Pal.VOID
				elif ix == 24 or iy == 24:
					c = Pal.WOOD3
				else:
					var lt := 1.5 + (_fbm(x, y, 132, 4.0, 4.0) - 0.5) * 1.2
					if ix == 0 or iy == 0:
						lt -= 0.8
					c = _ramp_at(leather, lt, x, y)
					var gl := mini(mini(ix, iy), mini(23 - ix, 23 - iy))
					if gl == 2:
						c = Pal.BRASS2 if (ix == 2 or ix == 21) and (iy == 2 or iy == 21) else Pal.BRASS1
			img.set_pixel(x, y, c)
	for p in [Vector2i(18, 17), Vector2i(19, 17), Vector2i(17, 18), Vector2i(18, 18), Vector2i(19, 18), Vector2i(20, 18), Vector2i(18, 19), Vector2i(19, 19), Vector2i(21, 20), Vector2i(16, 16)]:
		img.set_pixelv(p, Pal.VOID)
	return img


## The face of the old iron safe: a riveted door in a dark iron frame, a
## green-painted panel with a gilt pinstripe, a brass combination dial, a
## lever handle, a keyhole, and rust creeping up from the floor.
static func _iron_safe() -> Image:
	var img := _img()
	var brass := BRASS
	for y in PX:
		for x in PX:
			var m := mini(mini(x, y), mini(PX - 1 - x, PX - 1 - y))
			var c: Color
			if m == 0:
				c = Pal.STEEL1 if (x == 0 or y == 0) and x < PX - 1 and y < PX - 1 else Pal.VOID
			elif m == 1:
				c = Pal.VOID
			elif m == 2:
				c = Pal.STEEL2 if (x == 2 or y == 2) and x < PX - 2 and y < PX - 2 else Pal.INK
			elif m <= 4:
				c = _ramp_at(IRON, 2.5 + (_fbm(x, y, 141, 4.0, 4.0) - 0.5) * 1.2, x, y)
				if y > 24 and _fbm(x, y, 143, 4.0, 4.0) > 0.5:
					c = Pal.FIRE0 if (x + y) % 2 == 0 else Pal.SEPIA
			elif m == 5:
				c = Pal.BRASS1 if (x == 5 or y == 5) else Pal.BRASS0
			else:
				c = _ramp_at([Pal.VOID, Pal.GREEN0, Pal.GREEN1], 1.4 + (_fbm(x, y, 142, 8.0, 8.0) - 0.5) * 0.9, x, y)
				if x == 6 or y == 6:
					c = Pal.VOID
			img.set_pixel(x, y, c)
	for k in range(3, 29, 5):
		for rv in [Vector2i(k, 3), Vector2i(k, 28), Vector2i(3, k), Vector2i(28, k)]:
			img.set_pixelv(rv, Pal.STEEL3)
			img.set_pixelv(rv + Vector2i(1, 1), Pal.VOID)
	var dial := Vector2(12.0, 13.0)
	var hub := Vector2(23.0, 13.0)
	for y in PX:
		for x in PX:
			var p := Vector2(x + 0.5, y + 0.5)
			var d := p - dial
			var dl := d.length()
			var lit := -(d.x + d.y) / maxf(dl, 0.001) * 0.7
			if dl < 1.6:
				img.set_pixel(x, y, _step(IRON, 4 + (1 if d.x + d.y < 0 else -1)))
			elif dl < 4.2:
				img.set_pixel(x, y, _ramp_at(IRON, 3.4 - (d.x + d.y) * 0.12, x, y))
			elif dl < 6.0:
				var tick := dl > 5.1 and posmod(floori((d.angle() + PI) / TAU * 24.0), 2) == 0
				img.set_pixel(x, y, Pal.BRASS0 if tick else _ramp_at(brass, 2.2 + lit * 1.6, x, y))
			elif dl < 7.0 and d.x + d.y > 2.0:
				img.set_pixel(x, y, Pal.VOID)
			var hd := p - hub
			if hd.length() < 2.3:
				img.set_pixel(x, y, _ramp_at(brass, 2.4 - (hd.x + hd.y) * 0.5, x, y))
	for y in range(9, 12):
		img.set_pixel(12, y, Pal.BRASS3)
	img.set_pixel(12, 6, Pal.BRASS4)
	for y in range(15, 22):
		img.set_pixel(22, y, Pal.BRASS3)
		img.set_pixel(23, y, Pal.BRASS1)
		img.set_pixel(24, y, Pal.VOID)
	for p in [Vector2i(22, 22), Vector2i(23, 22)]:
		img.set_pixelv(p, Pal.BRASS2)
	img.set_pixel(24, 22, Pal.VOID)
	img.set_pixel(23, 23, Pal.VOID)
	img.set_pixel(22, 23, Pal.VOID)
	for y in range(20, 25):
		for x in range(11, 14):
			var c: Color = Pal.BRASS2
			if x == 11 or y == 20:
				c = Pal.BRASS3
			elif x == 13 or y == 24:
				c = Pal.BRASS0
			img.set_pixel(x, y, c)
	img.set_pixel(12, 21, Pal.VOID)
	img.set_pixel(12, 22, Pal.VOID)
	img.set_pixel(12, 23, Pal.VOID)
	return img


## The armourer's wares on a wall rack: a pegged rail over a dark backboard, a
## closed helm with its T-slit, a breastplate with a central ridge, a hanging
## longsword, a flanged mace and a round buckler, all lit from the upper left.
static func _armour_rack() -> Image:
	var img := _img()
	for y in PX:
		for x in PX:
			var lv := 2.2 + (_fbm(x, y, 151, 4.0, 32.0) - 0.5) * 0.8
			if x % 8 == 7:
				lv = 1.0
			elif x % 8 == 0:
				lv = 2.7
			img.set_pixel(x, y, _ramp_at(DARKWOOD, lv, x, y))
	var layer := _img()
	# The helm: a domed skull over straight cheeks, lit on the left.
	for y in range(5, 17):
		for x in range(1, 12):
			var p := Vector2(x + 0.5, y + 0.5)
			var inside := (p - Vector2(6.5, 10.0)).length() < 5.0 if y < 10 else (x >= 2 and x <= 10)
			if not inside:
				continue
			var lv := 4.6 - (x - 1) * 0.3 - (0.0 if y < 10 else 0.4)
			if y < 10 and (p - Vector2(4.0, 7.0)).length() < 1.2:
				lv = 6.0
			if x == 10 or y == 16:
				lv = 1.5
			if (y == 12 and x >= 3 and x <= 9) or (x == 6 and y >= 12 and y <= 15):
				lv = 0.0
			layer.set_pixel(x, y, _ramp_at(IRON, lv, x, y))
	# The breastplate: neck and arm openings, waist, a fauld of two lames.
	for y in range(5, 21):
		for x in range(12, 22):
			var hw := 5.0
			if y >= 14 and y <= 17:
				hw = 4.0
			var dx := x + 0.5 - 17.0
			if absf(dx) > hw:
				continue
			if y <= 6 and absf(dx) < 2.0:
				continue
			if y >= 7 and y <= 9 and absf(dx) > 4.0:
				continue
			var lv := 5.0 - (x - 12) * 0.32
			if x == 16:
				lv += 1.0
			elif x == 17:
				lv -= 0.8
			if y == 18 or y == 20 or absf(dx) > hw - 1.0 and x > 17:
				lv -= 1.4
			layer.set_pixel(x, y, _ramp_at(IRON, lv, x, y))
	for p in [Vector2i(13, 4), Vector2i(14, 3), Vector2i(20, 4), Vector2i(19, 3)]:
		layer.set_pixelv(p, Pal.WOOD2)
	# The longsword, point down.
	for y in range(4, 29):
		var row: Array = []
		if y <= 5:
			row = [[27, Pal.BRASS3], [28, Pal.BRASS1]]
		elif y <= 9:
			row = [[27, Pal.WOOD2 if y % 2 == 0 else Pal.WOOD3], [28, Pal.WOOD1]]
		elif y == 10:
			for x in range(24, 32):
				row.append([x, Pal.BRASS3 if x < 28 else Pal.BRASS2])
		elif y < 27:
			row = [[27, Pal.STEEL4 if y < 14 else Pal.STEEL3], [28, Pal.STEEL1]]
		elif y == 27:
			row = [[27, Pal.STEEL2], [28, Pal.STEEL0]]
		else:
			row = [[27, Pal.STEEL1]]
		for e in row:
			layer.set_pixel(int(e[0]), y, e[1])
	# The mace, head down from a hook under the helm.
	for y in range(18, 23):
		layer.set_pixel(5, y, Pal.WOOD3)
		layer.set_pixel(6, y, Pal.WOOD1)
	for y in range(22, 30):
		for x in range(1, 11):
			var d := Vector2(x + 0.5, y + 0.5) - Vector2(6.0, 25.8)
			var flange := (absf(d.x) < 0.6 and absf(d.y) < 4.2) or (absf(d.y) < 0.6 and absf(d.x) < 4.2)
			if d.length() < 2.9 or flange:
				layer.set_pixel(x, y, _ramp_at(IRON, 3.6 - (d.x + d.y) * 0.45, x, y))
	# The buckler: a steel round with a raised boss.
	for y in range(21, 31):
		for x in range(12, 23):
			var d := Vector2(x + 0.5, y + 0.5) - Vector2(17.5, 25.5)
			var dl := d.length()
			if dl < 4.8:
				var lv := 3.0 - (d.x + d.y) * 0.18
				if dl > 3.9:
					lv = 4.6 if d.x + d.y < 0 else 1.6
				elif dl < 1.6:
					lv = 5.6 if d.x + d.y < 0 else 2.0
				layer.set_pixel(x, y, _ramp_at(IRON, lv, x, y))
	_lay(img, layer, Pal.VOID)
	for x in PX:
		img.set_pixel(x, 0, Pal.WOOD4)
		img.set_pixel(x, 1, Pal.WOOD3)
		img.set_pixel(x, 2, Pal.WOOD1)
		if img.get_pixel(x, 3).a > 0.0 and layer.get_pixel(x, 3).a < 0.5:
			img.set_pixel(x, 3, Pal.VOID)
	for px: int in [6, 16, 27]:
		img.set_pixel(px, 3, Pal.WOOD3)
		img.set_pixel(px, 4, Pal.WOOD2)
	img.set_pixel(5, 17, Pal.STEEL2)
	img.set_pixel(6, 17, Pal.STEEL0)
	return img


# --- Chapter III: the churchyard at night -----------------------------------------

## Dead grass at night: near-black ground of mould greens under short blades,
## grey-olive at the tip where the moon finds them, a third of them dead straw.
static func _grass() -> Image:
	var r := _rng(201)
	var img := _img()
	for y in PX:
		for x in PX:
			img.set_pixel(x, y, _ramp_at([Pal.VOID, Pal.INK, Pal.MOLD0, Pal.MOLD1], 0.9 + _fbm(x, y, 202, 8.0, 8.0) * 1.6, x, y))
	var blades: Array[Vector4] = []
	for i in 150:
		blades.append(Vector4(r.randi_range(0, PX - 1), r.randi_range(0, PX - 1), r.randi_range(2, 5), r.randf_range(-2.0, 2.0)))
	blades.sort_custom(func(a: Vector4, b: Vector4) -> bool: return a.y < b.y)
	for i in blades.size():
		var b := blades[i]
		var dead := _hash(i, 0, 203) < 0.3
		var n := int(b.z)
		for t in n:
			var f := float(t) / n
			var c: Color
			if t == n - 1:
				c = Pal.BRASS1 if dead else Pal.MOLD2
			elif t == 0:
				c = Pal.WOOD1 if dead else Pal.MOLD0
			else:
				c = Pal.SEPIA if dead else Pal.MOLD1
			_put(img, int(b.x + roundf(b.w * f * f)), int(b.y) - t, c)
		_put(img, int(b.x) + 1, int(b.y), Pal.INK)
	return img


## The gravel path: small stones, each lit on its upper left and casting a
## shadow to the lower right, packed over dark grit.
static func _gravel() -> Image:
	var r := _rng(211)
	var img := _img()
	for y in PX:
		for x in PX:
			img.set_pixel(x, y, _ramp_at([Pal.VOID, Pal.INK, Pal.SHADOW, Pal.DUSK], 1.2 + _fbm(x, y, 212, 8.0, 8.0) * 1.4, x, y))
	var stones := _scatter(r, 70, 3.0)
	stones.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	for s in stones:
		var rx := r.randf_range(1.1, 2.0)
		var ry := r.randf_range(0.9, 1.6)
		var tone := r.randf_range(2.2, 3.4)
		for dy in range(-3, 4):
			for dx in range(-3, 4):
				var px := floori(s.x) + dx
				var py := floori(s.y) + dy
				var d := Vector2(px + 0.5, py + 0.5) - s
				var e := (d.x / rx) * (d.x / rx) + (d.y / ry) * (d.y / ry)
				var es := ((d.x - 1.0) / rx) * ((d.x - 1.0) / rx) + ((d.y - 1.0) / ry) * ((d.y - 1.0) / ry)
				if e <= 1.0:
					var lit := -(d.x / rx + d.y / ry) * 0.9
					_put(img, px, py, _ramp_at(SLATE, tone + lit, posmod(px, PX), posmod(py, PX)))
				elif es <= 1.0:
					_put(img, px, py, Pal.VOID)
	return img


## Turned grave earth: lumpy clods of all sizes heaped on loose crumbly soil,
## each lit on its upper left and shadowed below, a few stones and a root.
static func _grave_dirt() -> Image:
	var r := _rng(221)
	var img := _img()
	for y in PX:
		for x in PX:
			var lv := 1.2 + _fbm(x, y, 222, 4.0, 4.0) * 1.2
			if _hash(x, y, 224) < 0.06:
				lv += 1.0
			img.set_pixel(x, y, _ramp_at(EARTH, lv, x, y))
	var clods := _scatter(r, 15, 6.0)
	clods.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.y < b.y)
	for c in clods:
		var rad := r.randf_range(2.4, 4.6)
		var squash := r.randf_range(0.7, 0.95)
		var tone := r.randf_range(2.5, 3.1)
		var ph := r.randf() * TAU
		for pass_i in 2:
			var off := Vector2(1.2, 1.4) if pass_i == 0 else Vector2.ZERO
			for dy in range(-6, 7):
				for dx in range(-6, 7):
					var px := floori(c.x) + dx
					var py := floori(c.y) + dy
					var d := Vector2(px + 0.5, py + 0.5) - c - off
					d.y /= squash
					var reach := rad * (0.82 + 0.22 * sin(d.angle() * 3.0 + ph) + 0.12 * sin(d.angle() * 5.0 - ph))
					if d.length() > reach:
						continue
					if pass_i == 0:
						_put(img, px, py, Pal.VOID)
						continue
					var lit := -(d.x + d.y) / (reach * 1.2)
					var lv := tone + lit * 1.5 + (_hash(px, py, 225) - 0.5) * 0.35
					if d.length() > reach - 1.0 and lit < -0.2:
						lv -= 0.6
					_put(img, px, py, _ramp_at(EARTH, lv, posmod(px, PX), posmod(py, PX)))
	for k in 3:
		var p := Vector2i(r.randi_range(0, PX - 1), r.randi_range(0, PX - 1))
		_put(img, p.x, p.y, Pal.SLATE2)
		_put(img, p.x + 1, p.y, Pal.SLATE1)
		_put(img, p.x + 1, p.y + 1, Pal.VOID)
	var p := Vector2i(r.randi_range(0, PX - 1), r.randi_range(0, PX - 1))
	for t in 8:
		_put(img, p.x, p.y, Pal.WOOD3)
		_put(img, p.x, p.y + 1, Pal.VOID)
		p.x += 1
		if r.randf() < 0.35:
			p.y += -1 if r.randf() < 0.5 else 1
	return img


## Weathered granite: speckled grey, rain-streaked from above, spotted with
## small crusts of pale lichen, with a carved cross and worn lines of lettering.
static func _headstone() -> Image:
	var r := _rng(231)
	var img := _img()
	var streaks: Array[Vector3i] = []
	for k in 7:
		streaks.append(Vector3i(r.randi_range(0, PX - 1), r.randi_range(0, PX - 1), r.randi_range(8, 20)))
	for y in PX:
		for x in PX:
			var lv := 3.0 + (_fbm(x, y, 232, 16.0, 16.0) - 0.5) * 1.0
			for st in streaks:
				var dy := posmod(y - st.y, PX)
				if x == st.x and dy < st.z:
					lv -= 0.8 * (1.0 - float(dy) / st.z)
			var h := _hash(x, y, 233)
			if h < 0.1:
				lv = minf(lv, 2.0)
			elif h < 0.15:
				lv = 4.0
			elif h < 0.17:
				lv = 1.0
			img.set_pixel(x, y, _ramp_at(SLATE, lv, x, y))
	var crusts := _scatter(r, 9, 6.0)
	for c in crusts:
		var size := r.randi_range(2, 5)
		var p := Vector2i(floori(c.x), floori(c.y))
		for k in size:
			var c2: Color = Pal.BONE_SHADE if k == 0 else (Pal.MOLD2 if r.randf() < 0.6 else Pal.BONE_SHADE)
			_put(img, p.x, p.y, c2)
			p += [Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 1)][r.randi_range(0, 3)]
		_put(img, p.x + 1, p.y + 1, Pal.MOLD1)
	var cut := PackedByteArray()
	cut.resize(PX * PX)
	for y in range(4, 12):
		cut[y * PX + 16] = 1
	for x in range(13, 20):
		cut[6 * PX + x] = 1
	for line: Vector3i in [Vector3i(15, 9, 23), Vector3i(18, 11, 21), Vector3i(21, 10, 22)]:
		var x := line.y
		while x <= line.z:
			var word := r.randi_range(2, 4)
			for t in word:
				if x + t <= line.z:
					cut[line.x * PX + x + t] = 1
			x += word + 1
	for y in PX:
		for x in PX:
			if cut[y * PX + x] == 0:
				continue
			img.set_pixel(x, y, Pal.INK)
			if cut[y * PX + x + 1] == 0:
				img.set_pixel(x + 1, y, Pal.SLATE3)
			if cut[(y + 1) * PX + x] == 0:
				img.set_pixel(x, y + 1, Pal.SLATE3)
	return img


## The church wall: rough-hewn blocks of cold grey stone in uneven courses, lit
## on their top and left edges, with dark joints and moss in the bed joints.
static func _church_stone() -> Image:
	var img := _img()
	var courses := [[8, [12, 9, 11], 3], [8, [10, 13, 9], 9], [8, [14, 8, 10], 1], [8, [9, 12, 11], 6]]
	for y in PX:
		for x in PX:
			var b := _block_at(x, y, courses)
			var dl: int = b[1]
			var dt: int = b[2]
			var dr: int = b[3]
			var db: int = b[4]
			var lv := 2.6 + _hash(b[0], 1, 241) * 0.8 + (_fbm(x, y, 242, 8.0, 8.0) - 0.5) * 1.2
			if _hash(x, y, 244) < 0.05:
				lv -= 1.0
			var joint := dt == 0 or dl == 0 or (dt == 1 and dl == 1) or (dt == 1 and dr == 0) or (db == 0 and dl == 1)
			if joint:
				var moss := dt == 0 and _fbm(x, y, 243, 8.0, 8.0) > 0.52
				img.set_pixel(x, y, Pal.MOLD1 if moss and (x % 2 == 0) else (Pal.MOLD0 if moss else Pal.INK))
				continue
			if dt == 1:
				lv += 0.9
			elif dl == 1:
				lv += 0.5
			if db == 0:
				lv -= 0.9
			elif dr == 0:
				lv -= 0.6
			img.set_pixel(x, y, _ramp_at(SLATE, lv, x, y))
	return img


## Wrought-iron railings, cut out: four bars a square with spearhead finials,
## a top and a bottom rail, black iron with a cold lit edge on the left.
static func _iron_fence() -> Image:
	var img := _img()
	for bar: int in [3, 11, 19, 27]:
		for y in range(7, PX):
			img.set_pixel(bar, y, Pal.STEEL1)
			img.set_pixel(bar + 1, y, Pal.INK)
		var head := [[0, 1, 0], [-1, 2, 0], [-2, 3, 1], [-1, 2, 1], [0, 1, 2]]
		for k in head.size():
			var row: Array = head[k]
			for x in range(bar + int(row[0]), bar + int(row[1]) + 1):
				var c: Color = Pal.STEEL2 if x == bar + int(row[0]) else (Pal.INK if x == bar + int(row[1]) else Pal.STEEL0)
				if k == 4:
					c = Pal.STEEL1 if x == bar else Pal.VOID
				img.set_pixel(x, 2 + k, c)
		img.set_pixel(bar, 6, Pal.STEEL1)
		img.set_pixel(bar + 1, 6, Pal.VOID)
		img.set_pixel(bar - 1, 17, Pal.STEEL1)
		img.set_pixel(bar + 2, 17, Pal.INK)
	for x in PX:
		for rail: int in [9, 26]:
			img.set_pixel(x, rail, Pal.STEEL2)
			img.set_pixel(x, rail + 1, Pal.STEEL0)
			img.set_pixel(x, rail + 2, Pal.VOID)
	return img


# --- Chapter IV: the church of St. Barnabé ------------------------------------------

## The nave floor: big square flags of worn limestone in staggered rows, dark
## joints, edges bevelled to the light, hollows polished pale by feet, a crack.
static func _flagstone() -> Image:
	var r := _rng(301)
	var img := _img()
	var courses := [[16, [16, 16], 3], [16, [16, 16], 11]]
	for y in PX:
		for x in PX:
			var b := _block_at(x, y, courses)
			var dl: int = b[1]
			var dt: int = b[2]
			var dr: int = b[3]
			var db: int = b[4]
			var centre := minf(minf(dl, dr), minf(dt, db)) / 7.5
			var lv := 1.6 + _hash(b[0], 3, 302) * 0.7 + centre * 0.6 + (_fbm(x, y, 303, 8.0, 8.0) - 0.5) * 0.9
			if dt == 0 or dl == 0:
				lv = 0.2
			elif (dt == 1 and dl == 1) or (dt == 1 and dr == 0) or (db == 0 and dl == 1):
				lv = 0.9
			elif dt == 1 or dl == 1:
				lv += 0.8
			elif db == 0 or dr == 0:
				lv -= 0.6
			if _hash(x, y, 304) < 0.025:
				lv -= 0.9
			img.set_pixel(x, y, _ramp_at(LIME, lv, x, y))
	var p := Vector2i(7, 20)
	for k in 10:
		var b := _block_at(p.x, p.y, courses)
		if int(b[1]) > 0 and int(b[2]) > 0:
			_put(img, p.x, p.y, Pal.SHADOW)
			_put(img, p.x + 1, p.y, Pal.STONE1)
		p.x += 1
		if r.randf() < 0.5:
			p.y += 1 if r.randf() < 0.7 else -1
	return img


## The nave's dressed limestone: regular ashlar with a smooth drafted margin
## round each block, a tooled face, fine joints, and old soot streaks.
static func _nave_wall() -> Image:
	var img := _img()
	var courses := [[8, [16, 16], 0], [8, [16, 16], 8], [8, [16, 16], 0], [8, [16, 16], 8]]
	for y in PX:
		for x in PX:
			var b := _block_at(x, y, courses)
			var dl: int = b[1]
			var dt: int = b[2]
			var dr: int = b[3]
			var db: int = b[4]
			var lv := 2.1 + _hash(b[0], 5, 311) * 0.5
			lv -= maxf(0.0, _fbm(x, y, 312, 8.0, 32.0) - 0.55) * 2.5
			var m := mini(mini(dl, dt), mini(dr, db))
			if dt == 0 or dl == 0:
				lv = 0.7
			elif dt == 1:
				lv += 0.8
			elif db == 0:
				lv -= 0.5
			elif m <= 1:
				lv += 0.35
			elif posmod(x + 2 * y, 4) == 0 and _hash(x, y, 313) < 0.6:
				lv -= 0.45
			img.set_pixel(x, y, _ramp_at(LIME, lv, x, y))
	return img


## Dark oak pews: a lit top rail, two linenfold panels a square between
## stiles, and the seat's front edge along the bottom.
static func _pew() -> Image:
	var img := _img()
	for y in PX:
		for x in PX:
			var sx := x % 16
			var lv := 2.0
			if y <= 3:
				lv = [4.3, 3.3, 2.5, 0.5][y]
			elif y >= 28:
				lv = [3.8, 2.6, 2.0, 0.5][y - 28]
			elif sx <= 2:
				lv = [3.1, 2.4, 1.8][sx]
			elif sx == 3 or y == 4 or y == 27:
				lv = 0.8
			elif y == 5 or y == 26:
				lv = 1.6 if y == 5 else 3.0
			else:
				var fold := (sx - 4) % 4
				lv = [3.3, 2.5, 1.0, 1.8][fold]
				if y == 6 or y == 25:
					lv = [2.0, 3.4, 2.6, 1.2][fold] - (0.4 if y == 25 else 0.0)
			lv += (_fbm(x, y, 321, 4.0, 16.0) - 0.5) * 0.5
			img.set_pixel(x, y, _ramp_at(DARKWOOD, lv, x, y))
	return img


## A column's fluted limestone: four flutes a square, each a sharp lit arris
## and a hollow shadowed on its left, with a drum joint every half square.
static func _pillar_stone() -> Image:
	var img := _img()
	var flute := [3.5, 1.3, 1.6, 2.0, 2.4, 2.8, 3.1, 2.7]
	for y in PX:
		for x in PX:
			var lv: float = flute[x % 8]
			var dy := y % 16
			if dy == 0:
				lv = 0.5
			elif dy == 1:
				lv += 0.5
			lv += (_fbm(x, y, 331, 8.0, 8.0) - 0.5) * 0.7
			if _hash(x, y, 332) < 0.03:
				lv -= 0.8
			img.set_pixel(x, y, _ramp_at(LIME, lv, x, y))
	return img


## The altar on the raised choir: a white linen top cloth over a violet
## frontal with a silver cross, braid and fringe, above a moulded stone base.
static func _altar() -> Image:
	var img := _img()
	var violet := [Pal.VOID, Pal.PURP0, Pal.PURP1, Pal.PURP2, Pal.PURP3]
	for y in PX:
		for x in PX:
			var fold := 0.5 + 0.5 * sin(TAU * (x + 0.5) / 16.0 + 0.6)
			var c: Color
			if y <= 2:
				c = [Pal.BONE, Pal.BONE, Pal.BONE_SHADE][y]
				if y > 0 and fold < 0.25:
					c = Pal.BONE_SHADE if y == 1 else Pal.STONE1
			elif y == 3 or y == 16:
				c = Pal.STEEL3 if x % 2 == 0 else Pal.STEEL2
			elif y == 4 or y == 17:
				c = Pal.PURP0
			elif y <= 15:
				c = _ramp_at(violet, 1.3 + fold * 1.9, x, y)
				var cx := x % 16
				var on_cross := (cx >= 7 and cx <= 8 and y >= 6 and y <= 14) or (y >= 8 and y <= 9 and cx >= 4 and cx <= 11)
				if on_cross:
					c = Pal.STEEL3 if (cx == 7 or y == 8) and not (y == 9 and cx != 7) else Pal.STEEL2
			elif y <= 19:
				c = Pal.PURP2 if x % 2 == 0 else (Pal.PURP0 if y == 18 else Pal.VOID)
				if x % 2 == 0 and y == 19:
					c = Pal.PURP1
			elif y == 20:
				c = Pal.VOID
			else:
				var lv := 2.2 + (_fbm(x, y, 341, 8.0, 8.0) - 0.5) * 0.8
				if y == 21 or y == 29:
					lv = 3.3
				elif y == 22:
					lv = 2.7
				elif y == 23 or y == 31:
					lv = 0.6
				elif x % 16 == 0:
					lv = 0.6
				elif x % 16 == 1:
					lv += 0.6
				c = _ramp_at(LIME, lv, x, y)
			img.set_pixel(x, y, c)
	return img


## A window of St. Barnabé: a leaded roundel a square, ruby boss, violet
## quatrefoil and green leaves on deep blue inside a ring of red, with blue and
## violet quarries and a teal jewel where four roundels meet. No yellow glass.
static func _stained_glass() -> Image:
	var img := _img()
	var ids := PackedInt32Array()
	var lead := PackedByteArray()
	ids.resize(PX * PX)
	lead.resize(PX * PX)
	for y in PX:
		for x in PX:
			ids[y * PX + x] = _glass_piece(x, y)
	for y in PX:
		for x in PX:
			var id := ids[y * PX + x]
			lead[y * PX + x] = 1 if ids[y * PX + posmod(x + 1, PX)] != id or ids[posmod(y + 1, PX) * PX + x] != id else 0
	for y in PX:
		for x in PX:
			var i := y * PX + x
			if lead[i] == 1:
				img.set_pixel(x, y, Pal.VOID)
				continue
			var id := ids[i]
			var ramp: Array
			var base := 2.0
			if id == 1:
				ramp = [Pal.VEL1, Pal.VEL2, Pal.VEL3, Pal.VEL4]
				base = 2.6
			elif id < 6:
				ramp = [Pal.PURP0, Pal.PURP1, Pal.PURP2, Pal.PURP3]
				base = 2.4
			elif id < 10:
				ramp = [Pal.GREEN0, Pal.GREEN1, Pal.GREEN2, Pal.GREEN3]
				base = 2.3
			elif id < 20:
				ramp = [Pal.BLUE0, Pal.BLUE1, Pal.BLUE2, Pal.BLUE3]
				base = 1.6
			elif id < 30:
				ramp = [Pal.VEL1, Pal.VEL2, Pal.VEL3, Pal.VEL4]
				base = 2.0
			elif id == 30:
				ramp = [Pal.TEAL0, Pal.TEAL1, Pal.TEAL2, Pal.COLD2]
				base = 1.8
			elif (id - 31) % 3 == 0:
				ramp = [Pal.PURP0, Pal.PURP1, Pal.PURP2, Pal.PURP3]
				base = 1.4
			else:
				ramp = [Pal.BLUE0, Pal.BLUE1, Pal.BLUE2, Pal.BLUE3]
				base = 1.3
			var near := lead[y * PX + posmod(x - 1, PX)] == 1 or lead[posmod(y - 1, PX) * PX + x] == 1
			var lv := base + (_fbm(x, y, 351, 4.0, 8.0) - 0.5) * 1.4 - (0.7 if near else 0.0)
			img.set_pixel(x, y, _ramp_at(ramp, lv, x, y))
	return img


## Which piece of glass a pixel of the window belongs to.
static func _glass_piece(x: int, y: int) -> int:
	var p := Vector2(x + 0.5, y + 0.5) - Vector2(16, 16)
	var r := p.length()
	if r < 2.3:
		return 1
	for k in 4:
		if (p - Vector2.from_angle(k * PI / 2.0) * 4.7).length() < 2.9:
			return 2 + k
	for k in 4:
		var a := PI / 4.0 + k * PI / 2.0
		var q := (p - Vector2.from_angle(a) * 7.2).rotated(-a)
		if (q.x / 2.7) * (q.x / 2.7) + (q.y / 1.5) * (q.y / 1.5) < 1.0:
			return 6 + k
	if r < 10.5:
		return 10 + (0 if p.x < 0 else 1) + (0 if p.y < 0 else 2)
	if r < 13.0:
		return 20 + posmod(floori((p.angle() + PI / 8.0) / (PI / 4.0)), 8)
	var q := _wrap_d(Vector2(x + 0.5, y + 0.5))
	if absf(q.x) + absf(q.y) < 4.5:
		return 30
	return 31 + (0 if q.x < 0 else 1) + (0 if q.y < 0 else 2)


## A wall of organ pipes: eight tin pipes a square, cylinders lit on the left,
## each mouth (a black slot over a bright lip) set along a shallow V, and a
## coned foot standing in a dark wooden toe board.
static func _organ_pipes() -> Image:
	var img := _img()
	for y in PX:
		for x in PX:
			img.set_pixel(x, y, _ramp_at(DARKWOOD, 0.6 + _fbm(x, y, 361, 4.0, 16.0) * 0.8, x, y))
	var cols := [Pal.STEEL2, Pal.STEEL4, Pal.STEEL2, Pal.STEEL0]
	for i in 8:
		var x0 := i * 4
		var mouth := 12 + absi(i * 2 - 7)
		var foot := mouth + 4
		var dark := i % 2 == 1
		for y in 28:
			for k in 4:
				var x := x0 + k
				var c: Color = cols[k]
				if dark and k < 3:
					c = [Pal.STEEL1, Pal.STEEL3, Pal.STEEL1][k]
				if y >= foot:
					var half := lerpf(2.0, 0.6, float(y - foot) / (27 - foot))
					if absf(k + 0.5 - 2.0) > half:
						continue
				elif y == mouth - 1 and (k == 1 or k == 2):
					c = Pal.STEEL1
				elif y == mouth and (k == 1 or k == 2):
					c = Pal.VOID
				elif y == mouth + 1 and (k == 1 or k == 2):
					c = Pal.VOID
				elif y == mouth + 2 and (k == 1 or k == 2):
					c = Pal.STEEL4
				img.set_pixel(x, y, c)
	for x in PX:
		img.set_pixel(x, 28, Pal.WOOD3)
		img.set_pixel(x, 29, Pal.WOOD2)
		img.set_pixel(x, 30, Pal.WOOD1)
		img.set_pixel(x, 31, Pal.WOOD0)
	for i in 8:
		img.set_pixel(i * 4 + 1, 28, Pal.VOID)
		img.set_pixel(i * 4 + 2, 28, Pal.WOOD0)
	return img


# --- Chapter V: the shore of the Lake of Hali ---------------------------------------

## The shore of Hali: black silt in broken ripple marks left by the cloud-waves,
## grey-violet on the lit crests, black water in the troughs with a glint of
## the sky's teal, and a few dark pebbles.
static func _shore_mud() -> Image:
	var r := _rng(401)
	var img := _img()
	var silt := [Pal.VOID, Pal.INK, Pal.SHADOW, Pal.DUSK, Pal.SLATE1, Pal.SLATE2]
	var hf := PackedFloat32Array()
	hf.resize(PX * PX)
	for y in PX:
		for x in PX:
			var wob := 1.4 * sin(TAU * x / PX + 0.8) + (_fbm(x, y, 402, 16.0, 16.0) - 0.5) * 7.0
			var ripple := 0.5 + 0.5 * sin(TAU * (y + wob) / 8.0)
			var fade := _fbm(x, y, 407, 16.0, 8.0)
			hf[y * PX + x] = ripple * (0.3 + fade) + (_fbm(x, y, 406, 4.0, 4.0) - 0.5) * 0.45
	for y in PX:
		for x in PX:
			var h := hf[y * PX + x]
			var lit := _facing(hf, x, y)
			var lv := 2.3 + (h - 0.5) * 1.4 + lit * 2.0
			var c := _ramp_at(silt, lv, x, y)
			if h < 0.1:
				c = Pal.VOID
				if _hash(x, y, 403) < 0.06:
					c = Pal.TEAL0
			elif lit > 0.55 and _hash(x, y, 404) < 0.2:
				c = Pal.SLATE3 if _hash(x, y, 405) < 0.85 else Pal.TEAL1
			img.set_pixel(x, y, c)
	for k in 5:
		var p := Vector2i(r.randi_range(0, PX - 1), r.randi_range(0, PX - 1))
		_put(img, p.x, p.y, Pal.SLATE2)
		_put(img, p.x + 1, p.y, Pal.SLATE1)
		_put(img, p.x + 1, p.y + 1, Pal.VOID)
	return img


## Black water of Hali: near-black with a slow grey swell, crossed by the pale,
## broken streaks of the cloud-waves, a faint wash of foam under each.
static func _black_water() -> Image:
	var r := _rng(411)
	var img := _img()
	var water := [Pal.VOID, Pal.INK, Pal.STEEL0, Pal.SLATE1, Pal.SLATE2, Pal.SLATE3, Pal.MIST, Pal.BONE]
	for y in PX:
		for x in PX:
			img.set_pixel(x, y, _ramp_at(water, 0.3 + _fbm(x, y, 412, 16.0, 8.0) * 1.8, x, y))
	for k in 5:
		var y0 := (k + r.randf_range(0.1, 0.9)) * PX / 5.0
		var amp := r.randf_range(0.6, 1.6)
		var freq := r.randi_range(1, 2)
		var ph := r.randf() * TAU
		for x in PX:
			var y := floori(y0 + amp * sin(TAU * freq * x / PX + ph))
			var bright := _vnoise(x, k * 7, 8.0, 8.0, 413 + k)
			if bright < 0.38:
				continue
			_put(img, x, y, _ramp_at(water, 3.2 + (bright - 0.38) * 9.0, x, posmod(y, PX)))
			if bright > 0.5:
				_put(img, x, y + 1, Pal.SLATE1 if (x + y) % 2 == 0 else Pal.STEEL0)
	return img


## Wet rock: dark rounded stones of every size jammed together, lit on their
## upper left, glistening with points of pale sky, black weed in the cracks.
static func _wet_rock() -> Image:
	var r := _rng(421)
	var img := _img()
	var pts: Array[Vector3] = []
	for p in _scatter(r, 4, 13.0):
		pts.append(Vector3(p.x, p.y, r.randf_range(4.0, 6.0)))
	for p in _scatter(r, 14, 4.0):
		var near := false
		for q in pts:
			if _wrap_d(p - Vector2(q.x, q.y)).length() < q.z + 1.5:
				near = true
		if not near:
			pts.append(Vector3(p.x, p.y, r.randf_range(0.0, 1.5)))
	var ids := PackedInt32Array()
	var gaps := PackedFloat32Array()
	var hf := PackedFloat32Array()
	ids.resize(PX * PX)
	gaps.resize(PX * PX)
	hf.resize(PX * PX)
	for y in PX:
		for x in PX:
			var p := Vector2(x + 0.5, y + 0.5)
			var d1 := 1e9
			var d2 := 1e9
			var best := 0
			for i in pts.size():
				var d := _wrap_d(p - Vector2(pts[i].x, pts[i].y)).length() - pts[i].z
				if d < d1:
					d2 = d1
					d1 = d
					best = i
				elif d < d2:
					d2 = d
			var i := y * PX + x
			ids[i] = best
			gaps[i] = d2 - d1
			hf[i] = sqrt(minf(gaps[i], 6.0) / 6.0) * (1.0 + pts[best].z * 0.08) + _fbm(x, y, 422, 8.0, 8.0) * 0.2
	var rock := [Pal.VOID, Pal.INK, Pal.STEEL0, Pal.SLATE1, Pal.SLATE2, Pal.SLATE3]
	for y in PX:
		for x in PX:
			var i := y * PX + x
			var lit := _facing(hf, x, y)
			var lv := 2.2 + _hash(ids[i], 0, 423) * 0.8 + lit * 3.0 + (hf[i] - 0.6) * 0.8
			var c := _ramp_at(rock, lv, x, y)
			if gaps[i] < 0.8:
				c = Pal.VOID
			elif gaps[i] < 1.7 and _fbm(x, y, 424, 4.0, 4.0) > 0.45:
				c = Pal.MOLD0 if (x + y) % 2 == 0 else Pal.INK
			elif lit > 0.2 and _hash(x, y, 425) < 0.45:
				c = Pal.MIST if _hash(x, y, 426) < 0.8 else Pal.BONE
			img.set_pixel(x, y, c)
	return img


## Dead reeds at the water's edge, cut out: stalks rising from the bottom edge,
## leaves bending away, a few dark seed heads; paler toward the tips.
static func _reeds() -> Image:
	var r := _rng(431)
	var img := _img()
	for k in 13:
		var bx := floori(k * PX / 13.0) + r.randi_range(0, 1)
		var top := r.randi_range(3, 14)
		var lean := r.randf_range(-3.0, 3.0)
		var dead := r.randf() < 0.5
		var ramp := [Pal.WOOD0, Pal.BRASS0, Pal.BRASS1, Pal.BRASS2] if dead else [Pal.INK, Pal.MOLD0, Pal.MOLD1, Pal.MOLD2]
		var tip_x := bx
		for y in range(top, PX):
			var f := float(PX - 1 - y) / (PX - 1 - top)
			var x := bx + roundi(lean * f * f)
			if y == top:
				tip_x = x
			_put(img, x, y, _ramp_at(ramp, 0.6 + f * 2.6, posmod(x, PX), y))
		if k % 3 == 0:
			for y in range(top + 2, top + 7):
				var f := float(PX - 1 - y) / (PX - 1 - top)
				var x := bx + roundi(lean * f * f)
				_put(img, x, y, Pal.WOOD2)
				_put(img, x + 1, y, Pal.WOOD0)
			_put(img, tip_x, top + 1, Pal.SEPIA)
		for leaf in 2:
			var ly := r.randi_range(top + 6, 29)
			var dir := -1 if r.randf() < 0.5 else 1
			var f0 := float(PX - 1 - ly) / (PX - 1 - top)
			var lx := float(bx + roundi(lean * f0 * f0))
			var length := r.randi_range(5, 9)
			for t in range(1, length):
				var x := roundi(lx + dir * t * 0.7)
				var y := ly - t + floori(t * t * 0.09)
				_put(img, x, y, _ramp_at(ramp, 1.2 + float(t) / length * 1.8, posmod(x, PX), posmod(y, PX)))
	return img


## The sky over Hali, 128 x 64, wrapping left to right, its bottom row the far
## shore. Low dark clouds in ragged banks, lit wrongly from beneath: their
## bellies rimmed in teal (one bank, low on the left, in dull rose) as if the
## suns had gone down under the lake; a sick glow on the horizon, and far off
## against it the towers of Carcosa.
static func _hali_sky() -> Image:
	var w := 128
	var h := 64
	var img := _img(w, h)
	var sky := [Pal.VOID, Pal.INK, Pal.SHADOW, Pal.DUSK, Pal.SLATE1, Pal.TEAL0]
	for y in h:
		for x in w:
			var t := float(y) / (h - 1)
			img.set_pixel(x, y, _ramp_at(sky, 0.3 + pow(t, 2.0) * 4.9, x, y))
	# [bottom row, thickness, seed], from the horizon up: nearer banks are
	# drawn later, over the ones behind them.
	var banks := [Vector3(58.0, 3.0, 701), Vector3(53.0, 4.0, 702), Vector3(46.0, 6.0, 703), Vector3(38.0, 7.0, 704), Vector3(28.0, 10.0, 705), Vector3(15.0, 12.0, 706), Vector3(4.0, 12.0, 707)]
	var teal := [Pal.SHADOW, Pal.TEAL0, Pal.TEAL1, Pal.TEAL2]
	var rose := [Pal.SHADOW, Pal.VEL1, Pal.VEL3, Pal.ROSE]
	for bi in banks.size():
		var bank: Vector3 = banks[bi]
		var s := int(bank.z)
		for x in w:
			var cov := 0.65 * _vnoise(x, 0, 16.0, 8.0, s, w, h) + 0.35 * _vnoise(x, 0, 8.0, 8.0, s + 1, w, h)
			if cov < 0.42:
				continue
			var body := minf(1.0, (cov - 0.42) / 0.3)
			var bottom := bank.x + (_vnoise(x, 0, 8.0, 8.0, s + 2, w, h) - 0.5) * 2.5
			var top := bottom - bank.y * sqrt(body) - 1.0
			var glow := (0.35 + 0.65 * body) * (0.55 + 0.45 * _vnoise(x, 0, 8.0, 8.0, s + 3, w, h))
			var ramp: Array = rose if (bi == 3 or bi == 4) and x > 4 and x < 58 else teal
			for y in range(maxi(0, floori(top)), mini(h - 3, ceili(bottom))):
				var fy := y + 0.5
				if fy < top or fy > bottom:
					continue
				var under := bottom - fy
				var lv := glow * 3.4 - under * 0.75
				var c: Color = Pal.INK if bi >= 4 else Pal.SHADOW
				if lv > 0.2:
					c = _ramp_at(ramp, lv, x, y)
				elif fy - top < 1.0 and bi >= 4:
					c = Pal.SHADOW
				img.set_pixel(x, y, c)
	for y in range(h - 3, h):
		for x in w:
			img.set_pixel(x, y, [Pal.TEAL1 if x % 7 != 3 else Pal.TEAL0, Pal.INK, Pal.VOID][y - (h - 3)])
	var towers := [[78, 7, 2], [81, 12, 1], [83, 5, 2], [86, 16, 2], [89, 9, 1], [91, 13, 2], [94, 6, 1], [96, 10, 1]]
	for tw in towers:
		for k in tw[1]:
			for j in tw[2]:
				img.set_pixel(int(tw[0]) + j, h - 3 - k, Pal.VOID)
		img.set_pixel(int(tw[0]), h - 4 - int(tw[1]), Pal.VOID)
	for x in range(76, 99):
		img.set_pixel(x, h - 3, Pal.VOID)
	return img


# --- Chapter VI: Carcosa -------------------------------------------------------------

## Carcosa's paving: great irregular slabs of pale ancient stone, close-fitted,
## violet in the joints and shadows, worn smooth and finely cracked.
static func _carcosa_paving() -> Image:
	var r := _rng(501)
	var img := _img()
	var pts := _scatter(r, 6, 11.0)
	var cm := _cell_map(pts)
	var ids: PackedInt32Array = cm[0]
	var gaps: PackedFloat32Array = cm[1]
	var hf := PackedFloat32Array()
	hf.resize(PX * PX)
	for i in PX * PX:
		hf[i] = minf(gaps[i], 3.0) / 3.0
	for y in PX:
		for x in PX:
			var i := y * PX + x
			var lv := 3.5 + _hash(ids[i], 0, 502) * 0.7 + _facing(hf, x, y) * 1.6 + (_fbm(x, y, 503, 8.0, 8.0) - 0.5) * 0.8
			if gaps[i] < 0.7:
				lv = 1.0
			img.set_pixel(x, y, _ramp_at(PEARL, lv, x, y))
	for k in 2:
		var p := Vector2i(r.randi_range(0, PX - 1), r.randi_range(0, PX - 1))
		var drift := 1 if k == 0 else -1
		for step in 10:
			_put(img, p.x, p.y, Pal.PEARL0)
			if r.randf() < 0.5:
				p.x += drift
			else:
				p.y += 1
	return img


## The towers' masonry: tall narrow blocks of the same pale stone, old, the
## corners worn round, black stains weeping down from every bed joint.
static func _carcosa_wall() -> Image:
	var img := _img()
	var courses := [[16, [7, 9, 8, 8], 2], [16, [9, 7, 8, 8], 6]]
	for y in PX:
		for x in PX:
			var b := _block_at(x, y, courses)
			var dl: int = b[1]
			var dt: int = b[2]
			var dr: int = b[3]
			var db: int = b[4]
			var lv := 3.2 + _hash(b[0], 7, 511) * 0.7 + (_fbm(x, y, 512, 8.0, 8.0) - 0.5) * 0.7
			var weep := _vnoise(x, 0, 2.0, 32.0, 513 + b[0]) * (1.0 - dt / 15.0)
			if weep > 0.45:
				lv -= (weep - 0.45) * 7.0
			if dt == 0 or dl == 0:
				lv = 0.9
			elif (dt == 1 and dl == 1) or (db == 0 and dr == 0) or (dt == 1 and dr == 0) or (db == 0 and dl == 1):
				lv = 1.6
			elif dt == 1:
				lv += 0.9
			elif dl == 1:
				lv += 0.6
			elif db == 0:
				lv -= 0.8
			elif dr == 0:
				lv -= 0.7
			img.set_pixel(x, y, _ramp_at(PEARL, lv, x, y))
	return img


## The raised court: pale stone inlaid with a lattice of violet lines, the
## lozenges alternately pale and dusk-tinted, each holding a small teal or rose
## inlay; the lattice bevelled to the light.
static func _carcosa_dais() -> Image:
	var img := _img()
	for y in PX:
		for x in PX:
			var u := posmod(x + y, 16)
			var v := posmod(x - y, 16)
			var odd := posmod(floori((x + y) / 16.0) + floori((x - y) / 16.0), 2) == 1
			var lv := (3.4 if odd else 4.1) + (_fbm(x, y, 521, 8.0, 8.0) - 0.5) * 0.6
			var c: Color
			if u == 0 or v == 0:
				c = Pal.PURP0
			else:
				if u == 1 or v == 15:
					lv += 0.8
				elif u == 15 or v == 1:
					lv -= 1.0
				c = _ramp_at(PEARL, lv, x, y)
				var dd := absi(u - 8) + absi(v - 8)
				if dd <= 2:
					c = (Pal.TEAL1 if odd else Pal.ROSE) if dd < 2 else (Pal.TEAL0 if odd else Pal.VEL3)
			img.set_pixel(x, y, c)
	return img


## Fallen Carcosan stone: broken pale blocks and chips with flat lit tops and
## sharp facets, bright on the upper left and dark on the lower right, lying in
## violet dust and their own black shadows.
static func _rubble() -> Image:
	var r := _rng(531)
	var img := _img()
	for y in PX:
		for x in PX:
			img.set_pixel(x, y, _ramp_at([Pal.VOID, Pal.PURP0, Pal.PEARL0], 1.0 + _fbm(x, y, 532, 8.0, 8.0) * 1.1, x, y))
	var chunks := _scatter(r, 8, 9.0)
	for k in 9:
		chunks.append(Vector2(r.randf() * PX, r.randf() * PX))
	var light := Vector2(-1, -1).normalized()
	for ci in chunks.size():
		var ch := chunks[ci]
		var small := ci >= 8
		var a := r.randf_range(0.9, 1.7) if small else r.randf_range(3.2, 5.6)
		var b := r.randf_range(0.8, 1.4) if small else r.randf_range(2.4, 3.8)
		var rot := r.randf() * PI
		var cut := Vector2.from_angle(r.randf() * TAU)
		var tone := r.randf_range(2.9, 3.4)
		var ax := Vector2.from_angle(rot)
		var ay := ax.orthogonal()
		for pass_i in 2:
			for dy in range(-7, 8):
				for dx in range(-7, 8):
					var px := floori(ch.x) + dx
					var py := floori(ch.y) + dy
					var d := Vector2(px + 0.5, py + 0.5) - ch - (Vector2(1.6, 1.6) if pass_i == 0 else Vector2.ZERO)
					var u := d.dot(ax) / a
					var v := d.dot(ay) / b
					if maxf(absf(u), absf(v)) > 1.0 or Vector2(u, v).dot(cut) > 0.75:
						continue
					if pass_i == 0:
						_put(img, px, py, Pal.VOID)
						continue
					var lv := tone + 1.0
					if Vector2(u, v).dot(cut) > 0.45:
						lv = tone + Vector2(cut.x * a, cut.y * b).normalized().dot(light) * 1.8
					elif maxf(absf(u), absf(v)) > 0.55 or small:
						var n := ax * signf(u) if absf(u) > absf(v) else ay * signf(v)
						lv = tone + n.dot(light) * 1.8
					_put(img, px, py, _step(PEARL, roundi(lv)))
	return img


## Hangings for the masque: heavy silk in a harlequin of violet shot with rose
## and deep teal, two folds a square, pale seams that only catch on the folds.
static func _masque_drape() -> Image:
	var r := _rng(541)
	var img := _img()
	var silk := [Pal.VOID, Pal.PURP0, Pal.PURP1, Pal.PURP2, Pal.ROSE, Pal.PEARL2]
	var teal := [Pal.VOID, Pal.INK, Pal.TEAL0, Pal.TEAL1, Pal.TEAL2]
	var streak: Array[float] = []
	for x in PX:
		streak.append(r.randf_range(-0.25, 0.25))
	for y in PX:
		for x in PX:
			var f := 0.5 + 0.5 * sin(TAU * (x + 0.5) / 16.0 + 0.6)
			var lv := 0.5 + pow(f, 1.4) * 3.8 + streak[x]
			var u := posmod(2 * x + y, 32)
			var v := posmod(2 * x - y, 32)
			var parity := posmod(floori((2 * x + y) / 32.0) + floori((2 * x - y) / 32.0), 2)
			var c := _ramp_at(teal if parity == 1 else silk, lv - (0.9 if parity == 1 else 0.0), x, y)
			if u == 0 or v == 0:
				c = Pal.PEARL2 if f > 0.6 else (Pal.PEARL1 if f > 0.3 else Pal.PURP1)
			img.set_pixel(x, y, c)
	return img


## The sky over Carcosa, 128 x 64, wrapping left to right, its bottom row the
## horizon: not night but a violet day paling to rose, two suns low (a great
## pale one and a small red one, neither yellow), thin lit cloud, and black
## stars standing in the daylight, the largest with a dark halo.
static func _carcosa_sky() -> Image:
	var r := _rng(551)
	var w := 128
	var h := 64
	var img := _img(w, h)
	var ramp := [Pal.PURP1, Pal.PURP2, Pal.PURP3, Pal.PEARL2, Pal.ROSE, Pal.SKIN4, Pal.BONE]
	var sun_a := Vector2(44.0, 51.0)
	var sun_b := Vector2(64.0, 56.0)
	for y in h:
		for x in w:
			var t := float(y) / (h - 1)
			var p := Vector2(x + 0.5, y + 0.5)
			var da := _wrap_d(p - sun_a, w, h * 4).length()
			var db := _wrap_d(p - sun_b, w, h * 4).length()
			var lv := 0.3 + pow(t, 1.1) * 3.9
			lv += maxf(0.0, 1.0 - da / 30.0) * 1.5 + maxf(0.0, 1.0 - db / 12.0) * 0.8
			var wisp := _vnoise(x, y, 32.0, 4.0, 552, w, h) * 0.7 + _vnoise(x, y, 8.0, 2.0, 553, w, h) * 0.3
			if wisp > 0.62 and y > 24:
				lv += (wisp - 0.62) * 6.0
			var c := _ramp_at(ramp, lv, x, y)
			if da < 6.5:
				c = Pal.BONE if da < 5.2 else (Pal.SKIN4 if da < 6.0 else Pal.ROSE)
			if db < 3.4:
				c = Pal.ROSE if db < 1.6 else (Pal.VEL4 if db < 2.7 else Pal.VEL3)
			img.set_pixel(x, y, c)
	var stars := _scatter(r, 46, 6.0, w, 44)
	for si in stars.size():
		var s := stars[si]
		var x := floori(s.x)
		var y := floori(s.y)
		if _wrap_d(Vector2(x, y) - sun_a, w, h * 4).length() < 10.0:
			continue
		if si % 5 == 0:
			for o in [Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
				_put(img, x + o.x, y + o.y, Pal.PURP0)
			for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				_put(img, x + o.x, y + o.y, Pal.VOID)
		elif si % 3 == 0:
			_put(img, x + 1, y, Pal.PURP0)
			_put(img, x, y + 1, Pal.PURP0)
		img.set_pixel(x, y, Pal.VOID)
	return img


## Aged parchment for the map: speckled, darker toward the edges, torn border.
static func parchment(w: int, h: int) -> ImageTexture:
	var key := "parch:%dx%d" % [w, h]
	if _cache.has(key):
		return _cache[key]
	var r := _rng(51)
	var img := _img(w, h)
	var stains: Array[Vector3] = []
	for i in 6:
		stains.append(Vector3(r.randf_range(0.1, 0.9) * w, r.randf_range(0.1, 0.9) * h, r.randf_range(10.0, 26.0)))
	for y in h:
		for x in w:
			var edge := mini(mini(x, y), mini(w - 1 - x, h - 1 - y))
			var tear := 1 + int(3.0 * absf(sin(x * 0.37 + y * 0.17)) + 2.0 * absf(sin(x * 1.3 - y * 0.9)))
			if edge < tear:
				continue
			var c: Color = Pal.PARCH
			var n := r.randf()
			var stain := 0.0
			for st in stains:
				var wobble := 1.0 + 0.25 * sin(atan2(y - st.y, x - st.x) * 5.0 + st.z)
				stain = maxf(stain, 1.0 - Vector2(x - st.x, y - st.y).length() / (st.z * wobble))
			if edge < tear + 2:
				c = Pal.SEPIA if edge == tear else Pal.PARCH_DARK
			elif edge < tear + 7 and (x + y) % 2 == 0:
				c = Pal.PARCH_DARK
			elif n < 0.04 or (stain > 0.0 and stain < 0.18 and n < 0.6) or (stain > 0.0 and n < stain * 0.35):
				c = Pal.PARCH_DARK
			elif n > 0.992:
				c = Pal.BRASS2
			img.set_pixel(x, y, c)
	var t := ImageTexture.create_from_image(img)
	_cache[key] = t
	return t


## Every texture, one row per location (SETS order). A square tile is shown
## twice, one above the other, so its vertical seam can be checked.
static func contact_sheet(scale: int) -> Image:
	var rows: Array = SETS.values()
	var width := 0
	for names: Array in rows:
		var w := 3
		for n: String in names:
			w += get_image(n).get_width() + 3
		width = maxi(width, w)
	var sheet := Image.create_empty(width, rows.size() * (2 * PX + 3) + 3, false, Image.FORMAT_RGBA8)
	sheet.fill(Pal.INK)
	var y := 3
	for names: Array in rows:
		var x := 3
		for n: String in names:
			var img := get_image(n)
			sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, y))
			if img.get_height() <= PX:
				sheet.blend_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(x, y + PX))
			x += img.get_width() + 3
		y += 2 * PX + 3
	sheet.resize(sheet.get_width() * scale, sheet.get_height() * scale, Image.INTERPOLATE_NEAREST)
	return sheet


# Higher-frequency microdetail inside each original texel, rather than replacing
# the authored motifs. Texture phase is deterministic and independent of dice.
static func _detail_texture(tex_name: String) -> ImageTexture:
	var key := "detail:" + tex_name
	if _cache.has(key):
		return _cache[key]
	var source := get_image(tex_name)
	var w := source.get_width() * 2
	var h := source.get_height() * 2
	var out := Image.create_empty(w, h, false, Image.FORMAT_RGBA8)
	var rng := _rng(203 + absi(tex_name.hash()) % 100000)
	for y in h:
		for x in w:
			var c := source.get_pixel(x >> 1, y >> 1)
			var grain := rng.randf_range(-0.045, 0.045)
			if tex_name in GRAINED:
				grain += 0.035 * sin(float(y if tex_name == "stage" else x) * 0.47 + sin(float(x + y) * 0.23))
			elif tex_name in WOVEN:
				grain += 0.018 if (x + y) % 2 == 0 else -0.018
			out.set_pixel(x, y, Color(clampf(c.r + grain, 0.0, 1.0), clampf(c.g + grain, 0.0, 1.0), clampf(c.b + grain, 0.0, 1.0), c.a))
	var t := ImageTexture.create_from_image(out)
	_cache[key] = t
	return t

static func _height_at(img: Image, x: int, y: int) -> float:
	var c := img.get_pixel(posmod(x, img.get_width()), posmod(y, img.get_height()))
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114

# Tileable normal map from the low-frequency relief of the original image.
# Sampling wraps across tile boundaries, so the normal map does not add seams.
static func _relief_texture(tex_name: String) -> ImageTexture:
	var key := "relief:" + tex_name
	if _cache.has(key):
		return _cache[key]
	var source := get_image(tex_name)
	var out := Image.create_empty(source.get_width(), source.get_height(), false, Image.FORMAT_RGBA8)
	for y in source.get_height():
		for x in source.get_width():
			var dx := _height_at(source, x + 1, y) - _height_at(source, x - 1, y)
			var dy := _height_at(source, x, y + 1) - _height_at(source, x, y - 1)
			var n := Vector3(-dx * 2.2, dy * 2.2, 1.0).normalized()
			out.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	var t := ImageTexture.create_from_image(out)
	_cache[key] = t
	return t
