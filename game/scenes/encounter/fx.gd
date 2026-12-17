class_name Fx
extends Node3D
## Draws the fight's effects in the 3D world, so they show on the board and in
## first person alike: rune circles, projectiles, beams, area effects, hit
## sparks, weapon smears, falls and lingering auras. Particle sizes are in
## texels (one screen pixel on the board). Looks come from data/fx.json; the
## palette post-process snaps every colour to the game's palette.

const TEXEL := Grid.SQUARE_M / 32.0

var style: Dictionary = {}
var speed := 1.0
var _pal: Dictionary = {}
var _quad: QuadMesh
var _tex: Dictionary = {}


func setup(p_style: Dictionary, p_speed: float) -> void:
	style = p_style
	speed = p_speed
	_pal = (load("res://art/pal.gd") as Script).get_script_constant_map()
	_quad = QuadMesh.new()
	_quad.size = Vector2(TEXEL, TEXEL)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = false
	m.render_priority = 20
	_quad.material = m


func color(name: String, fallback: Color = Color.WHITE) -> Color:
	var v: Variant = _pal.get(name)
	return v if v is Color else fallback


func element(el: String) -> Dictionary:
	var els: Dictionary = style.get("elements", {})
	return els.get(el, els.get("arcane", {}))


func _secs(s: float) -> float:
	return s / speed


# --- Particles ---------------------------------------------------------------------------

## A one-shot (or, with `continuous`, a steady) particle emitter from a preset in
## fx.json, coloured from `core` (bright, at birth) to `tint` (fading out).
func particles(at: Vector3, preset: String, tint: Color, core: Color, opts: Dictionary = {}) -> CPUParticles3D:
	var d: Dictionary = (style.get("particles", {}) as Dictionary).get(preset, {})
	var p := CPUParticles3D.new()
	var continuous := bool(opts.get("continuous", false))
	p.amount = maxi(1, int(float(d.get("amount", 20)) * float(opts.get("scale", 1.0))))
	p.lifetime = float(d.get("life", 0.8))
	p.speed_scale = speed
	p.one_shot = not continuous
	p.explosiveness = 0.0 if continuous else 0.85
	p.randomness = 0.5
	p.lifetime_randomness = 0.4
	p.local_coords = bool(opts.get("local", false))
	var dir: Vector3 = opts.get("dir", _vec(d.get("dir", [0, 1, 0])))
	p.direction = dir if dir.length() > 0.001 else Vector3.UP
	p.spread = float(opts.get("spread", d.get("spread", 180.0)))
	var sp: Array = d.get("speed", [1, 2])
	var vs := float(opts.get("velocity_scale", 1.0))
	p.initial_velocity_min = float(sp[0]) * vs
	p.initial_velocity_max = float(sp[1]) * vs
	p.gravity = _vec(d.get("gravity", [0, 0, 0]))
	p.damping_min = float(d.get("damping", 0.0))
	p.damping_max = float(d.get("damping", 0.0))
	var size: Array = d.get("size", [1, 2])
	var grow := float(opts.get("grow", 1.0))
	p.scale_amount_min = float(size[0]) * grow
	p.scale_amount_max = float(size[1]) * grow
	var box: Vector3 = opts.get("box", Vector3.ZERO)
	if box != Vector3.ZERO:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		p.emission_box_extents = box
	elif opts.has("radius") or d.has("radius"):
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = float(opts.get("radius", d.get("radius", 0.3)))
	p.mesh = _quad
	var g := Gradient.new()
	g.set_color(0, core)
	g.set_color(1, Color(tint, 0.0))
	g.add_point(0.35, tint)
	p.color_ramp = g
	var parent: Node3D = opts.get("parent", self)
	parent.add_child(p)
	if parent == self:
		p.global_position = at
	else:
		p.position = at
	p.emitting = true
	if not continuous:
		p.finished.connect(p.queue_free)
	return p


static func _vec(a: Variant) -> Vector3:
	if a is Array and (a as Array).size() == 3:
		return Vector3(float(a[0]), float(a[1]), float(a[2]))
	return Vector3.ZERO


func light(at: Vector3, tint: Color, energy: float, seconds: float, reach: float = 6.0) -> void:
	var l := OmniLight3D.new()
	l.light_color = tint
	l.light_energy = energy
	l.omni_range = reach
	add_child(l)
	l.global_position = at
	var tw := create_tween()
	tw.tween_property(l, "light_energy", 0.0, _secs(seconds))
	tw.tween_callback(l.queue_free)


func _light_color(el: String) -> Color:
	var lc: Array = element(el).get("light", [0.7, 0.5, 1.0])
	return Color(float(lc[0]), float(lc[1]), float(lc[2]))


# --- Textures made in code ------------------------------------------------------------------

func _texture(key: String) -> ImageTexture:
	if _tex.has(key):
		return _tex[key]
	var img: Image
	match key:
		"rune":
			img = _rune_image(48)
		"crescent":
			img = _crescent_image(26)
		"disc":
			img = _disc_image(32)
		_:
			var n := int(key.trim_prefix("dot"))
			img = Image.create(n, n, false, Image.FORMAT_RGBA8)
			img.fill(Color.WHITE)
	var t := ImageTexture.create_from_image(img)
	_tex[key] = t
	return t


static func _rune_image(n: int) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := (n - 1) / 2.0
	for y in n:
		for x in n:
			var dx := x - c
			var dy := y - c
			var d := sqrt(dx * dx + dy * dy)
			var a := atan2(dy, dx)
			var on := absf(d - c) < 0.75 or absf(d - c * 0.72) < 0.6
			var k := fposmod(a, TAU / 8.0)
			if d > c * 0.72 and d < c and (k < 0.06 or k > TAU / 8.0 - 0.06):
				on = true
			var g := fposmod(a + TAU / 16.0, TAU / 8.0)
			if absf(d - c * 0.86) < 1.3 and absf(g - TAU / 16.0) < 0.09:
				on = true
			if absf(d - c * 0.35) < 0.6 and fposmod(a, TAU / 3.0) < 1.4:
				on = true
			if on:
				img.set_pixel(x, y, Color.WHITE)
	return img


## A filled circle whose rim is dithered, for the hot core of a burst.
static func _disc_image(n: int) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := n / 2.0
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - c, y + 0.5 - c).length() / c
			if d < 0.72 or (d < 0.86 and (x + y) % 2 == 0) or (d < 1.0 and x % 2 == 0 and y % 2 == 0):
				img.set_pixel(x, y, Color.WHITE)
	return img


static func _crescent_image(n: int) -> Image:
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n / 2.0, n / 2.0)
	var cut := c + Vector2(-3.5, 2.5)
	for y in n:
		for x in n:
			var p := Vector2(x + 0.5, y + 0.5)
			var d1 := p.distance_to(c)
			var d2 := p.distance_to(cut)
			if d1 < n / 2.0 - 0.5 and d2 > n / 2.0 - 2.5:
				var edge := clampf((d2 - (n / 2.0 - 2.5)) / 3.0, 0.3, 1.0)
				img.set_pixel(x, y, Color(1, 1, 1, edge))
	return img


func _sprite(tex: Texture2D, flat: bool, tint: Color) -> Sprite3D:
	var s := Sprite3D.new()
	s.texture = tex
	s.pixel_size = TEXEL
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.modulate = tint
	s.render_priority = 15
	s.transparent = true
	if flat:
		s.axis = Vector3.AXIS_Y
		s.no_depth_test = true
	else:
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	add_child(s)
	return s


# --- Casting -------------------------------------------------------------------------------

## A rune circle turning under the caster, motes rising, a glow.
func rune(feet: Vector3, el: String) -> void:
	var es := element(el)
	var tint := color(String(es.get("color", "PURP3")))
	var s := _sprite(_texture("rune"), true, Color(tint, 0.0))
	s.global_position = feet + Vector3(0, 0.04, 0)
	var tw := create_tween().set_parallel(true)
	tw.tween_property(s, "modulate:a", 1.0, _secs(0.12))
	tw.tween_property(s, "rotation:y", PI * 0.6, _secs(0.6))
	tw.chain().tween_property(s, "modulate:a", 0.0, _secs(0.3))
	tw.chain().tween_callback(s.queue_free)
	particles(feet + Vector3(0, 0.2, 0), "motes", tint, color(String(es.get("core", "BONE"))), {"radius": 0.6, "scale": 0.8})
	light(feet + Vector3(0, 1.0, 0), _light_color(el), 3.0, 0.6, 4.0)


# --- Things that fly ---------------------------------------------------------------------------

## One or more projectiles from `from` to `to`, staggered; returns when the last lands.
func projectiles(from: Vector3, to: Vector3, kind: String, el: String, count: int = 1, miss: bool = false) -> void:
	var n := clampi(count, 1, 8)
	for i in n:
		var aim := to
		if miss:
			var side := (to - from).cross(Vector3.UP).normalized()
			aim = to + side * (0.6 if i % 2 == 0 else -0.6) + (to - from).normalized() * 1.5
		if i < n - 1:
			_fly(from, aim, kind, el, i)
			await get_tree().create_timer(_secs(0.07)).timeout
		else:
			await _fly(from, aim, kind, el, i)


func _fly(from: Vector3, to: Vector3, kind: String, el: String, index: int) -> void:
	var d: Dictionary = (style.get("projectiles", {}) as Dictionary).get(kind, {})
	var es := element(el)
	var tint := color(String(es.get("color", "BONE")), color("BONE"))
	var core := color(String(es.get("core", "BONE")), color("BONE"))
	var head: Node3D
	if d.has("length"):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(TEXEL * float(d.get("size", 2)), TEXEL * float(d.get("size", 2)), float(d["length"]))
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = color("BONE_SHADE")
		bm.material = m
		mi.mesh = bm
		add_child(mi)
		head = mi
	else:
		var px := int(d.get("size", 3))
		head = _sprite(_texture("dot%d" % px), false, core)
		var glow := OmniLight3D.new()
		glow.light_color = _light_color(el)
		glow.light_energy = 2.0
		glow.omni_range = 2.5
		head.add_child(glow)
	head.global_position = from
	var trail: CPUParticles3D = null
	if d.has("trail"):
		trail = particles(from, String(d["trail"]), tint, core, {"continuous": true, "scale": 0.5, "velocity_scale": 0.3, "radius": 0.05})
	var dist := from.distance_to(to)
	var secs := _secs(clampf(dist / float(d.get("speed", 20.0)), 0.08, 0.9))
	var arc := float(d.get("arc", 0.0)) * clampf(dist / 8.0, 0.3, 1.5)
	var wobble := float(d.get("wobble", 0.0))
	var side := (to - from).cross(Vector3.UP).normalized()
	var phase := float(index) * 1.7
	var step := func(u: float) -> void:
		var p := from.lerp(to, u) + Vector3.UP * arc * 4.0 * u * (1.0 - u)
		if wobble > 0.0:
			p += side * sin(u * PI * 2.0 + phase) * wobble * (1.0 - u)
		if head is MeshInstance3D and p.distance_to(to) > 0.01:
			head.look_at_from_position(p, to, Vector3.UP)
		else:
			head.global_position = p
		if trail != null:
			trail.global_position = p
	var tw := create_tween()
	tw.tween_method(step, 0.0, 1.0, secs)
	await tw.finished
	head.queue_free()
	if trail != null:
		trail.emitting = false
		get_tree().create_timer(trail.lifetime / speed + 0.2).timeout.connect(trail.queue_free)


## A ray: a bright line that flickers for a moment.
func beam(from: Vector3, to: Vector3, el: String) -> void:
	var es := element(el)
	var tint := color(String(es.get("color", "PURP3")))
	var core := color(String(es.get("core", "BONE")))
	var len := from.distance_to(to)
	var parts: Array[MeshInstance3D] = []
	for layer in [[4.0, tint, 0.55], [2.0, core, 1.0]]:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(TEXEL * float(layer[0]), TEXEL * float(layer[0]), len)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(layer[1] as Color, float(layer[2]))
		bm.material = m
		mi.mesh = bm
		add_child(mi)
		mi.look_at_from_position(from.lerp(to, 0.5), to, Vector3.UP)
		parts.append(mi)
	light(to, _light_color(el), 4.0, 0.35, 4.0)
	for i in 4:
		for mi in parts:
			mi.scale = Vector3(randf_range(0.6, 1.3), randf_range(0.6, 1.3), 1.0)
		await get_tree().create_timer(_secs(0.05)).timeout
	for mi in parts:
		mi.queue_free()


## A jagged bolt along a path of points, redrawn a few times.
func bolt(points: Array[Vector3], el: String) -> void:
	var es := element(el)
	var core := color(String(es.get("core", "BONE")))
	var tint := color(String(es.get("color", "BLUE3")))
	var mi := MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	mi.material_override = m
	add_child(mi)
	for flick in 5:
		var im := ImmediateMesh.new()
		for strand in 3:
			im.surface_begin(Mesh.PRIMITIVE_LINE_STRIP)
			for i in points.size():
				var jag := Vector3.ZERO if i == 0 or i == points.size() - 1 else \
					Vector3(randf_range(-0.35, 0.35), randf_range(-0.2, 0.3), randf_range(-0.35, 0.35))
				im.surface_set_color(core if strand == 0 else tint)
				im.surface_add_vertex(points[i] + jag + Vector3(TEXEL * strand, 0, 0))
			im.surface_end()
		mi.mesh = im
		await get_tree().create_timer(_secs(0.06)).timeout
	mi.queue_free()


# --- Areas ------------------------------------------------------------------------------------

## The look of an area power. `centers` are the covered squares' centres at the
## floor; `origin` is the user's chest.
func area(kind: String, centers: Array[Vector3], origin: Vector3, el: String, preset: String) -> void:
	if centers.is_empty():
		return
	var es := element(el)
	var tint := color(String(es.get("color", "PURP3")))
	var core := color(String(es.get("core", "BONE")))
	var mid := Vector3.ZERO
	var lo := centers[0]
	var hi := centers[0]
	for p in centers:
		mid += p
		lo = Vector3(minf(lo.x, p.x), 0, minf(lo.z, p.z))
		hi = Vector3(maxf(hi.x, p.x), 0, maxf(hi.z, p.z))
	mid /= centers.size()
	var half := (hi - lo) / 2.0 + Vector3(0.5, 0, 0.5) * Grid.SQUARE_M
	# Particle counts follow the area's size, so a 40-ft burst is not a 5-ft one.
	var big := clampf(centers.size() / 4.0, 1.0, 12.0)
	match kind:
		"explode":
			_bloom(mid + Vector3(0, 1.0, 0), minf(half.x, half.z), core, tint)
			particles(mid + Vector3(0, 0.8, 0), preset, tint, core, {"scale": big, "box": half * 0.75, "velocity_scale": 1.4, "grow": 1.4})
			particles(mid + Vector3(0, 0.6, 0), "smoke", color("SHADOW"), color("DUSK"), {"scale": big * 0.5, "box": half * 0.7, "grow": 1.5})
			light(mid + Vector3(0, 2.0, 0), _light_color(el), 12.0, 0.8, 14.0)
		"fall":
			particles(mid + Vector3(0, 6.5, 0), preset, tint, core, {"scale": big * 0.8, "box": Vector3(half.x, 0.2, half.z), "grow": 1.3})
			await get_tree().create_timer(_secs(0.4)).timeout
			particles(mid + Vector3(0, 0.2, 0), String(es.get("particles", "frost")), tint, core, {"scale": big * 0.8, "box": Vector3(half.x, 0.1, half.z)})
			light(mid + Vector3(0, 3.0, 0), _light_color(el), 5.0, 1.0, 12.0)
		"spray":
			var dir := (mid + Vector3(0, 0.8, 0) - origin).normalized()
			var reach := clampf(origin.distance_to(mid) / 6.0, 0.6, 2.5)
			particles(origin, preset, tint, core, {"scale": big * 0.6, "dir": dir, "spread": 32.0, "velocity_scale": reach, "grow": 1.3})
			particles(origin, String(es.get("particles", "frost")), tint, core, {"scale": big * 0.6, "dir": dir, "spread": 28.0, "velocity_scale": reach * 2.2})
			light(origin.lerp(mid, 0.5), _light_color(el), 6.0, 0.8, 10.0)
		"bolt":
			var far := centers[0]
			for p in centers:
				if p.distance_to(origin) > far.distance_to(origin):
					far = p
			var pts: Array[Vector3] = []
			var n := maxi(3, centers.size())
			for i in n + 1:
				pts.append(origin.lerp(far + Vector3(0, 0.9, 0), float(i) / n))
			for i in centers.size():
				particles(centers[i] + Vector3(0, 0.8, 0), preset, tint, core, {"scale": 0.5})
			light(origin.lerp(far, 0.5) + Vector3(0, 1.5, 0), _light_color(el), 10.0, 0.5, 16.0)
			await bolt(pts, el)
			return
		"ring":
			var reach := 0.0
			for p in centers:
				reach = maxf(reach, Vector2(p.x - origin.x, p.z - origin.z).length())
			var s := _sprite(Sprites.ring(64), true, Color(tint, 0.9))
			s.global_position = Vector3(origin.x, 0.06, origin.z)
			s.scale = Vector3.ONE * 0.1
			var full := (reach + Grid.SQUARE_M) / (64.0 * TEXEL / 2.0)
			var tw := create_tween().set_parallel(true)
			tw.tween_property(s, "scale", Vector3.ONE * full, _secs(0.8)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
			tw.tween_property(s, "modulate:a", 0.0, _secs(0.8)).set_delay(_secs(0.25))
			tw.chain().tween_callback(s.queue_free)
			particles(Vector3(origin.x, 0.8, origin.z), preset, tint, core, {"scale": 2.0, "radius": reach * 0.6, "velocity_scale": 1.5})
			light(Vector3(origin.x, 2.0, origin.z), _light_color(el), 6.0, 1.0, reach + 4.0)
	await get_tree().create_timer(_secs(0.3)).timeout


# --- Bodies ---------------------------------------------------------------------------------

## The hot heart of a burst: a disc that swells and burns out, white-hot then
## the element's colour.
func _bloom(at: Vector3, radius: float, core: Color, tint: Color) -> void:
	var full := radius * 2.0 / (32.0 * TEXEL)
	for layer in [[core, 0.0, 0.7], [tint, 0.08, 1.0]]:
		var s := _sprite(_texture("disc"), false, layer[0] as Color)
		s.global_position = at
		s.scale = Vector3.ONE * full * 0.15
		var tw := create_tween()
		tw.tween_interval(_secs(float(layer[1])))
		tw.tween_property(s, "scale", Vector3.ONE * full * float(layer[2]), _secs(0.18)).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(s, "modulate:a", 0.0, _secs(0.3))
		tw.tween_callback(s.queue_free)


## Sparks, blood or ichor where something is struck, thrown away from the striker.
func impact(at: Vector3, tint: Color, preset: String, from: Variant, big: bool = false) -> void:
	var dir := Vector3.UP
	if from is Vector3:
		dir = ((at - (from as Vector3)) * Vector3(1, 0, 1)).normalized() + Vector3(0, 0.6, 0)
	particles(at, preset, tint, tint.lightened(0.35), {"dir": dir, "scale": 2.0 if big else 1.0})


## A crescent smear where a blade or claw passes.
func swing(at: Vector3, toward_right: bool, tint: Color) -> void:
	var s := _sprite(_texture("crescent"), false, Color(tint, 0.9))
	s.flip_h = not toward_right
	s.global_position = at
	var tw := create_tween().set_parallel(true)
	tw.tween_property(s, "scale", Vector3.ONE * 1.25, _secs(0.14))
	tw.tween_property(s, "modulate:a", 0.0, _secs(0.14))
	tw.chain().tween_callback(s.queue_free)


## Squashes a body into the floor before it is swapped for the fallen sprite.
func fall(body: Sprite3D, feet: Vector3) -> void:
	var from := body.scale
	var tw := create_tween().set_parallel(true)
	tw.tween_property(body, "scale", Vector3(from.x * 1.3, from.y * 0.25, from.z), _secs(0.2)).set_ease(Tween.EASE_IN)
	tw.tween_property(body, "position:y", body.position.y * 0.3, _secs(0.2)).set_ease(Tween.EASE_IN)
	await tw.finished
	body.scale = from
	particles(feet + Vector3(0, 0.15, 0), "dust", color("SLATE2"), color("MIST"), {"radius": 0.4})


## Lingering effects shown on a token: one emitter per aura in fx.json whose key
## the creature's effects have. Returns the auras now showing.
func sync_auras(root: Node3D, c: Creature) -> Array[Dictionary]:
	var showing: Array[Dictionary] = []
	var want := {}
	for a in style.get("auras", []):
		var aura: Dictionary = a
		for e in c.effects:
			var v: Variant = (e as Dictionary).get(String(aura["key"]))
			if v != null and not (v is bool and not v) and not ((v is int or v is float) and float(v) == 0.0):
				want[String(aura["key"])] = aura
				break
	if c.hp <= 0:
		want.clear()
	for child in root.get_children():
		if child.name.begins_with("Aura_") and not want.has(String(child.name).trim_prefix("Aura_")):
			child.queue_free()
	for key in want:
		var aura: Dictionary = want[key]
		showing.append(aura)
		if root.has_node("Aura_" + String(key)):
			continue
		var tint := color(String(aura.get("color", "PURP3")))
		var p := particles(Vector3(0, 1.0, 0), String(aura["particles"]), tint, tint.lightened(0.3),
			{"continuous": true, "parent": root, "local": key != "extra_attack"})
		p.name = "Aura_" + String(key)
	return showing
