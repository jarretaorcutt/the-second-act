extends Node3D
## Set dressing for every chapter, built in code and entirely visual: galleries
## and a chandelier in the theatre, beams and ledgers in Mr. Wilde's rooms, bare
## trees in the churchyard, a vault over the nave, ruins in the lake, lantern
## strings and spires in Carcosa. Tall pieces go in the first-person root, so
## they never hide the board. The chapter's "mood" is in data/omens.json.
var lamps: Array[OmniLight3D] = []
var energies: Array[float] = []
var elapsed := 0.0
var dust: GPUParticles3D
var warm: StandardMaterial3D
var bronze: StandardMaterial3D
var iron: StandardMaterial3D
var velvet: StandardMaterial3D
var stone: StandardMaterial3D
var layout: Array = []
var width := 0.0
var depth := 0.0
var sq := 1.5
var wall_h := 9.0

func _material(tint: Color, metallic: float = 0.0, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	m.metallic = metallic
	m.roughness = 0.76
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = tint
		m.emission_energy_multiplier = glow
	return m

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: Material) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = mat
	node.position = pos
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	var node := _mesh(parent, b, pos, mat)
	if size.x * size.y * size.z > 0.8:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return node

func _column(parent: Node3D, radius: float, height: float, pos: Vector3, mat: Material, top: float = -1.0) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = top if top >= 0.0 else radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 10
	c.rings = 1
	var node := _mesh(parent, c, pos, mat)
	if height > 3.0:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	return node

## mood: the chapter's record; layout: its drawing (empty for the theatre);
## wall_h: how high its walls and pillars stand.
func build(world: Node3D, tall: Node3D, mood: Dictionary, p_layout: Array, size_m: Vector2, stage: float, p_sq: float, p_wall_h: float) -> void:
	layout = p_layout
	width = size_m.x
	depth = size_m.y
	sq = p_sq
	wall_h = p_wall_h
	warm = _material(Color(0.96, 0.42, 0.20), 0.0, 2.0)
	bronze = _material(Color(0.46, 0.29, 0.16), 0.72)
	iron = _material(Color(0.16, 0.13, 0.19), 0.52)
	velvet = _material(Color(0.25, 0.055, 0.09))
	stone = _material(Color(0.29, 0.25, 0.29))
	match String(mood.get("kind", "")):
		"theatre": _theatre(tall, stage)
		"rooms": _rooms(tall)
		"churchyard": _churchyard(tall)
		"nave": _nave(tall)
		"shore": _shore(tall)
		"court": _court(tall)
	for child in world.get_children():
		if child is OmniLight3D:
			lamps.append(child)
			energies.append(child.light_energy)
	_motes(tall, mood)


func _theatre(tall: Node3D, stage: float) -> void:
	# Side galleries: deep cornices, fluted columns and cast-iron balustrades.
	for side_x in [0.0, width]:
		var inward := 1.0 if side_x == 0.0 else -1.0
		var rail_x: float = float(side_x) + inward * 1.15
		_box(tall, Vector3(1.65, 0.28, depth - stage - 1.0), Vector3(float(side_x) + inward * 0.65, 4.6, (stage + depth) / 2.0), stone)
		for rail_y in [4.8, 5.7]:
			_box(tall, Vector3(0.14, 0.12, depth - stage - 1.0), Vector3(rail_x, rail_y, (stage + depth) / 2.0), bronze)
		for j in range(1, 25):
			var z := lerpf(stage + 0.65, depth - 0.65, float(j) / 25.0)
			_column(tall, 0.065, 0.85, Vector3(rail_x, 5.25, z), iron, 0.04)
		for j in range(4):
			var z := lerpf(stage + 1.0, depth - 1.0, float(j) / 3.0)
			var x: float = float(side_x) + inward * 0.32
			_column(tall, 0.24, 7.1, Vector3(x, 4.2, z), Tex.material("gilt"), 0.18)
			for y in [0.9, 4.5, 7.7]:
				_box(tall, Vector3(0.6, 0.18, 0.6), Vector3(x, y, z), bronze)
	# Proscenium: sculptural nested frame, pleated side curtains and tiebacks.
	for i in range(3):
		var inset := 0.3 + i * 0.32
		var top_y := 8.45 - i * 0.32
		_box(tall, Vector3(width - inset * 2.0, 0.19, 0.28), Vector3(width / 2.0, top_y, stage + 0.08 + i * 0.06), bronze)
		for x in [inset, width - inset]:
			_box(tall, Vector3(0.19, top_y - 2.5, 0.28), Vector3(x, (top_y + 2.5) / 2.0, stage + 0.08 + i * 0.06), bronze)
	for side_x in [0.0, width]:
		var inward := 1.0 if side_x == 0.0 else -1.0
		for j in range(9):
			var x: float = float(side_x) + inward * (0.75 + j * 0.19)
			var h := 6.5 - j * 0.20
			_column(tall, 0.16, h, Vector3(x, 8.1 - h / 2.0, stage - 0.37), velvet, 0.12)
		_box(tall, Vector3(1.6, 0.11, 0.36), Vector3(float(side_x) + inward * 1.45, 3.4, stage - 0.32), bronze)
	_chandelier(tall, Vector3(width / 2.0, 7.25, (stage + depth) * 0.5), [0.7, 1.55], 1.7)
	# Seat armrests provide individual silhouettes instead of undivided benches.
	for row in range(8, 19):
		for col in range(1, 16):
			if col == 7 or col == 8 or col == 9:
				continue
			_box(self, Vector3(0.10, 0.10, 0.76), Vector3(col * sq, 0.56, row * sq + 0.65), bronze)
	# Inlaid aisle borders and subtle ornamental stage lip, below tactical markers.
	for x in [7.0 * sq + 0.10, 9.0 * sq - 0.10]:
		_box(self, Vector3(0.045, 0.012, depth - stage), Vector3(x, 0.03, (depth + stage) / 2.0), bronze)
	for j in range(1, 16):
		_box(self, Vector3(0.08, 0.45, 0.055), Vector3(j * sq, 0.48, stage + 0.035), bronze)


# --- The other five chapters -------------------------------------------------------

## A round bar from a to b.
func _bar(parent: Node3D, a: Vector3, b: Vector3, radius: float, mat: Material, tip: float = -1.0) -> void:
	var node := _column(parent, radius, a.distance_to(b), (a + b) / 2.0, mat, tip)
	var up := (b - a).normalized()
	var side := up.cross(Vector3.FORWARD if absf(up.dot(Vector3.FORWARD)) < 0.9 else Vector3.RIGHT).normalized()
	node.basis = Basis(side, up, side.cross(up))


## A pointed arch springing from a and b, rising `rise` above them.
func _arch(parent: Node3D, a: Vector3, b: Vector3, rise: float, radius: float, mat: Material) -> void:
	var top := (a + b) / 2.0 + Vector3(0, rise, 0)
	for foot: Vector3 in [a, b]:
		var last := foot
		for i in range(1, 7):
			var t := i / 6.0
			var flat := foot.lerp(top, t)
			var p := Vector3(flat.x, foot.y + rise * sin(t * PI / 2.0), flat.z)
			_bar(parent, last, p, radius, mat)
			last = p


func _chandelier(tall: Node3D, center: Vector3, radii: Array, drop: float) -> void:
	_column(tall, 0.035, drop, center + Vector3(0, drop / 2.0, 0), iron)
	for radius: float in radii:
		var ring := TorusMesh.new()
		ring.inner_radius = radius - 0.045
		ring.outer_radius = radius + 0.045
		ring.rings = 24
		ring.ring_segments = 8
		_mesh(tall, ring, center, bronze)
		var count := 8 if radius < 1.0 else 14
		for j in count:
			var angle := TAU * float(j) / count
			var p := center + Vector3(cos(angle), 0.0, sin(angle)) * radius
			_column(tall, 0.06, 0.27, p + Vector3(0, 0.15, 0), stone)
			_glow(tall, p + Vector3(0, 0.35, 0), 0.045, warm)


func _glow(parent: Node3D, pos: Vector3, radius: float, mat: Material) -> void:
	var flame := SphereMesh.new()
	flame.radius = radius
	flame.height = radius * 3.0
	flame.radial_segments = 6
	flame.rings = 3
	_mesh(parent, flame, pos, mat)


func _at(x: float, y: float, height: float = 0.0) -> Vector3:
	return Vector3((x + 0.5) * sq, height, (y + 0.5) * sq)


func _char(x: int, y: int) -> String:
	return Layout.at(layout, Vector2i(x, y))


func _pillars() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in layout.size():
		for x in String(layout[y]).length():
			if _char(x, y) == "o":
				out.append(Vector2i(x, y))
	return out


func _capitals(tall: Node3D, height: float, mat: Material) -> void:
	for p in _pillars():
		_box(tall, Vector3(1.0, 0.16, 1.0), _at(p.x, p.y, 1.5), mat)
		_box(tall, Vector3(1.0, 0.18, 1.0), _at(p.x, p.y, height), mat)
		_box(tall, Vector3(1.2, 0.14, 1.2), _at(p.x, p.y, height + 0.16), mat)


## Runs a moulding along every wall face that looks onto the room.
func _moulding(tall: Node3D, height: float, thick: float, jut: float, mat: Material) -> void:
	for y in layout.size():
		for x in String(layout[y]).length():
			if _char(x, y) != "#":
				continue
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				if _char(x + d.x, y + d.y) in ["#", " "]:
					continue
				var along := Vector3(sq, thick, jut) if d.x == 0 else Vector3(jut, thick, sq)
				_box(tall, along, _at(x, y, height) + Vector3(d.x, 0, d.y) * (sq / 2.0 + jut / 2.0), mat)


func _rooms(tall: Node3D) -> void:
	var oak := _material(Color(0.24, 0.15, 0.10))
	_moulding(tall, wall_h - 0.10, 0.20, 0.14, oak)
	_moulding(tall, 1.50, 0.10, 0.07, oak)
	for y in range(2, layout.size(), 3):
		_box(tall, Vector3(width, 0.22, 0.26), Vector3(width / 2.0, wall_h - 0.10, (y + 0.5) * sq), oak)
	_chandelier(tall, _at(7.0, 13.0, 2.75) + Vector3(sq / 2.0, 0, 0), [0.55], 0.8)
	# Shelves of ledgers along both sides of the study: every name he has repaired.
	var spines: Array[StandardMaterial3D] = [_material(Color(0.30, 0.09, 0.10)), _material(Color(0.14, 0.19, 0.17)), _material(Color(0.33, 0.24, 0.15)), _material(Color(0.17, 0.16, 0.25))]
	for side in [0, 1]:
		var face := sq if side == 0 else width - sq
		var into := 1.0 if side == 0 else -1.0
		for row in range(2, 9):
			var z := (row + 0.5) * sq
			for shelf: float in [1.75, 2.35]:
				_box(tall, Vector3(0.30, 0.05, sq * 0.94), Vector3(face + into * 0.15, shelf, z), oak)
				for i in 8:
					var n: int = (row * 7 + i * 3 + side * 5 + int(shelf * 4.0)) % 11
					if n == 0:
						continue
					var tall_by: float = 0.30 + 0.02 * n
					_box(tall, Vector3(0.20, tall_by, 0.13), Vector3(face + into * 0.14, shelf + 0.025 + tall_by / 2.0, z - 0.58 + i * 0.165), spines[n % 4])


func _tree(tall: Node3D, at: Vector3, height: float, turn: float, mat: Material) -> void:
	var crown := at + Vector3(0.25 * cos(turn), height * 0.5, 0.25 * sin(turn))
	_bar(tall, at, crown, 0.24, mat, 0.16)
	for i in 5:
		var a := turn + TAU * i / 5.0
		var reach := 1.1 + 0.25 * float((i * 3) % 4)
		var elbow := crown + Vector3(cos(a) * reach, height * (0.20 + 0.05 * (i % 3)), sin(a) * reach)
		_bar(tall, crown, elbow, 0.11, mat, 0.07)
		for k in [-1.0, 0.2, 1.1]:
			var b: float = a + k * 0.7
			_bar(tall, elbow, elbow + Vector3(cos(b) * 0.9, 0.5 + 0.35 * absf(k), sin(b) * 0.9), 0.05, mat, 0.015)


func _churchyard(tall: Node3D) -> void:
	var bark := _material(Color(0.13, 0.12, 0.17))
	var block := _material(Color(0.24, 0.25, 0.33))
	for i in 6:
		_tree(tall, Vector3(-1.9 - (i % 2) * 1.3, 0, 5.0 + i * 4.6), 5.6 + (i % 3), i * 1.3, bark)
		_tree(tall, Vector3(width + 1.9 + (i % 2) * 1.3, 0, 6.5 + i * 4.4), 5.4 + ((i + 1) % 3), 2.0 + i * 1.7, bark)
	# The church front: buttresses, a string course and a pointed doorway.
	var front := 2.0 * sq
	for x in [0.4, 5.0, 10.0, 14.6]:
		_box(tall, Vector3(0.7, 5.6, 0.6), Vector3((x + 0.5) * sq, 4.2, front + 0.25), block)
		_box(tall, Vector3(0.5, 1.6, 0.35), Vector3((x + 0.5) * sq, 7.7, front + 0.15), block)
	_box(tall, Vector3(width, 0.22, 0.3), Vector3(width / 2.0, 6.6, front + 0.1), block)
	_arch(tall, Vector3(width / 2.0 - 1.9, 3.2, front + 0.2), Vector3(width / 2.0 + 1.9, 3.2, front + 0.2), 2.2, 0.14, block)
	# Posts for the street lamps that were only lights before.
	for x in [1.0, 14.0]:
		_column(tall, 0.07, 3.0, _at(x, 18.0, 1.5) + Vector3(0, 0, 0.5), iron, 0.05)
		_box(tall, Vector3(0.34, 0.06, 0.34), _at(x, 18.0, 3.55), iron)


func _nave(tall: Node3D) -> void:
	var rib := _material(Color(0.33, 0.31, 0.42))
	var spring := 5.4
	_capitals(tall, spring, rib)
	_moulding(tall, spring + 0.1, 0.2, 0.16, rib)
	var piers := _pillars()
	for p in piers:
		for q in piers:
			var a := _at(p.x, p.y, spring + 0.2)
			var b := _at(q.x, q.y, spring + 0.2)
			if q.y == p.y and q.x > p.x:
				_arch(tall, a, b, 4.1, 0.15, rib)
			elif q.x == p.x and q.y == p.y + 6:
				_arch(tall, a, b, 2.6, 0.12, rib)
		# Half ribs out to the side walls.
		var wall_x := sq if p.x < 8 else width - sq
		_bar(tall, _at(p.x, p.y, spring + 0.2), Vector3(wall_x, spring + 2.2, (p.y + 0.5) * sq), 0.10, rib)
	for y in [7.0, 13.0]:
		_chandelier(tall, _at(7.0, y, 5.2) + Vector3(sq / 2.0, 0, 0), [0.6, 1.2], 4.6)


func _shore(tall: Node3D) -> void:
	# What is left of a drowned colonnade, far out, and mooring posts nearer in.
	var drowned := _material(Color(0.20, 0.25, 0.30))
	var post := _material(Color(0.13, 0.12, 0.13))
	var heights := [4.6, 2.1, 5.4, 3.2, 6.0, 1.5, 3.9, 5.0]
	for i in heights.size():
		var h: float = heights[i]
		var at := Vector3(-3.0 + i * 4.3, h / 2.0 - 0.1, -4.2 - 1.4 * (i % 3))
		_column(tall, 0.42, h, at, drowned, 0.34)
		if h > 3.5:
			_box(tall, Vector3(1.05, 0.24, 1.05), at + Vector3(0, h / 2.0 + 0.1, 0), drowned)
	_arch(tall, Vector3(5.6, 5.4, -7.0), Vector3(14.2, 5.4, -5.6), 2.4, 0.26, drowned)
	for i in 7:
		var x := 1.2 + i * 3.6
		var lean := Vector3(0.12 * ((i % 3) - 1), 1.3 + 0.3 * (i % 2), 0.08)
		_bar(tall, Vector3(x, 0, 3.2 + 0.7 * (i % 3)), Vector3(x, 0, 3.2 + 0.7 * (i % 3)) + lean, 0.09, post, 0.07)


func _court(tall: Node3D) -> void:
	var pale := _material(Color(0.50, 0.40, 0.52))
	var far := _material(Color(0.25, 0.18, 0.32))
	var lit := _material(Color(0.98, 0.55, 0.42), 0.0, 1.6)
	_capitals(tall, wall_h - 0.5, pale)
	_moulding(tall, wall_h - 0.1, 0.25, 0.2, pale)
	var piers := _pillars()
	# Arcades down both sides, and strings of lanterns across the court.
	for p in piers:
		for q in piers:
			if p.x == q.x and p.x in [1, 14] and q.y - p.y == 4:
				_arch(tall, _at(p.x, p.y, 4.4), _at(q.x, q.y, 4.4), 2.4, 0.13, pale)
	for y in [5, 8, 12, 16]:
		var a := _at(1, y, 5.6)
		var b := _at(14, y, 5.6)
		var last := a
		for i in range(1, 15):
			var t := i / 14.0
			var p := a.lerp(b, t) - Vector3(0, 1.1 * sin(t * PI), 0)
			_bar(tall, last, p, 0.02, iron)
			if i < 14:
				_glow(tall, p - Vector3(0, 0.16, 0), 0.07, lit)
			last = p
	# Towers behind the walls, with lights in windows that have no one at them.
	for i in 9:
		var h := 15.0 + 5.0 * ((i * 5) % 4)
		var side := i % 3
		var base := Vector3(1.0 + i * 2.8, 0, -7.0) if side == 0 else Vector3(-6.0 if side == 1 else width + 6.0, 0, 3.0 + i * 2.6)
		_column(tall, 1.15, h, base + Vector3(0, h / 2.0, 0), far, 0.75)
		_column(tall, 1.05, 4.0, base + Vector3(0, h + 2.0, 0), far, 0.02)
		for k in 4:
			var toward := Vector3(0, 0, 1) if side == 0 else Vector3(1 if side == 1 else -1, 0, 0)
			_glow(tall, base + toward * 1.02 + Vector3(0, 8.6 + k * 1.9, 0), 0.10, lit)


# --- Motes and flicker ---------------------------------------------------------------

## Dust, mist or spray, whatever hangs in this chapter's air. No shadows, no physics.
func _motes(tall: Node3D, mood: Dictionary) -> void:
	dust = GPUParticles3D.new()
	dust.amount = 100
	dust.lifetime = 12.0
	dust.preprocess = 12.0
	dust.visibility_aabb = AABB(Vector3(-width / 2.0, -4, -depth / 2.0), Vector3(width, 8, depth))
	dust.position = Vector3(width / 2.0, minf(3.5, wall_h / 2.0 + 0.3), depth / 2.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(width * 0.40, minf(2.0, wall_h / 2.0 - 0.4), depth * 0.40)
	var drift: Array = mood.get("drift", [0.25, 1.0, 0.12])
	pm.direction = Vector3(float(drift[0]), float(drift[1]), float(drift[2]))
	pm.spread = 40
	pm.initial_velocity_min = 0.04
	pm.initial_velocity_max = 0.14
	pm.gravity = Vector3.ZERO
	dust.process_material = pm
	var mote := SphereMesh.new()
	mote.radius = 0.018
	mote.height = 0.036
	mote.radial_segments = 4
	mote.rings = 2
	var tint: Array = mood.get("motes", [0.63, 0.50, 0.36])
	mote.material = _material(Color(float(tint[0]), float(tint[1]), float(tint[2])), 0.0, 0.45)
	dust.draw_pass_1 = mote
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tall.add_child(dust)


func set_eyes(eyes: bool) -> void:
	if dust != null:
		dust.emitting = eyes

func _process(delta: float) -> void:
	elapsed += delta
	for i in lamps.size():
		if is_instance_valid(lamps[i]):
			lamps[i].light_energy = energies[i] * (1.0 + 0.12 * sin(elapsed * (2.3 + i * 0.17) + i) + 0.045 * sin(elapsed * 9.0 + i * 2.1))
