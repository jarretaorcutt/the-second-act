extends Node3D
## Technical spike: one graybox playhouse, three views of the same world, and the
## rules engine supplying every number on screen.
## Keys: 1 first person, 2 tactical, 3 map, Esc frees the mouse.
## Run with  -- --screenshot  to save a PNG of each view to screenshots/ and quit.
## All art here is placeholder. The yellow square on the curtain only marks where
## the art director's Sign design will go.

const SQ := Grid.SQUARE_M
const COLS := 16
const ROWS := 20
const STAGE_ROWS := 5
const STAGE_H := 1.2
const EYE_H := 1.6
const WALL_H := 12.0
const EXPLORE_RADIUS_SQUARES := 8

enum Mode { FIRST_PERSON, TACTICAL, MAP }

var mode: Mode = Mode.TACTICAL
var db: RulesDB
var dice := Dice.new(7)
var party: Array[Creature] = []
var foes: Array[Creature] = []
var tokens := {}
var log_lines: Array[String] = []
var screenshot_mode := false

var env: Environment
var cam_fp: Camera3D
var cam_tac: Camera3D
var cam_map: Camera3D
var walls_root: Node3D
var grid_lines: MeshInstance3D
var flank_line: MeshInstance3D
var fog_of_war: MeshInstance3D
var hud_top: Label
var hud_party: Label
var hud_log: Label
var yaw := 0.15
var pitch := 0.04
var fp_pos := Vector3.ZERO

var width_m := COLS * SQ
var depth_m := ROWS * SQ
var stage_m := STAGE_ROWS * SQ


func _ready() -> void:
	screenshot_mode = OS.get_cmdline_user_args().has("--screenshot")
	db = RulesDB.load_default()
	_build_environment()
	_build_playhouse()
	_spawn_creatures()
	_build_grid()
	_build_fog_of_war()
	_build_cameras()
	_build_hud()
	_run_demo_exchange()
	_set_mode(Mode.TACTICAL)
	if screenshot_mode:
		_capture_all.call_deferred()


# --- World ---------------------------------------------------------------

func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.015, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.40, 0.36)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.volumetric_fog_density = 0.02
	env.volumetric_fog_length = 40.0
	env.volumetric_fog_albedo = Color(0.8, 0.76, 0.62)
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.84, 0.45)
	spot.light_energy = 9.0
	spot.spot_range = 22.0
	spot.spot_angle = 38.0
	spot.shadow_enabled = true
	add_child(spot)
	spot.look_at_from_position(Vector3(width_m / 2, 10.0, stage_m + 5.0), Vector3(width_m / 2, STAGE_H, stage_m * 0.4))
	for p in [Vector3(0.8, 4.0, 13.0), Vector3(width_m - 0.8, 4.0, 13.0), Vector3(0.8, 4.0, 24.0), Vector3(width_m - 0.8, 4.0, 24.0)]:
		var lamp := OmniLight3D.new()
		lamp.light_color = Color(0.95, 0.68, 0.42)
		lamp.light_energy = 1.6
		lamp.omni_range = 9.0
		lamp.position = p
		add_child(lamp)


func _mat(color: Color, unshaded: bool = false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = 0.85
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if color.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m


func _box(parent: Node, size: Vector3, center: Vector3, color: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(color)
	mi.position = center
	parent.add_child(mi)
	return mi


func _build_playhouse() -> void:
	var wood := Color(0.17, 0.11, 0.07)
	var boards := Color(0.26, 0.18, 0.10)
	var plaster := Color(0.21, 0.20, 0.18)
	var velvet := Color(0.34, 0.08, 0.08)
	var ochre := Color(0.46, 0.36, 0.11)
	var gilt := Color(0.42, 0.34, 0.17)
	_box(self, Vector3(width_m + 2, 0.2, depth_m + 2), Vector3(width_m / 2, -0.1, depth_m / 2), wood)
	_box(self, Vector3(width_m, STAGE_H, stage_m), Vector3(width_m / 2, STAGE_H / 2, stage_m / 2), boards)
	_box(self, Vector3(width_m - 2.4, 7.5, 0.3), Vector3(width_m / 2, STAGE_H + 3.75, 1.0), ochre)
	# Placeholder only: marks where the art director's Sign goes.
	var sign_mesh := QuadMesh.new()
	sign_mesh.size = Vector2(1.2, 1.2)
	var sign_mi := MeshInstance3D.new()
	sign_mi.mesh = sign_mesh
	var sign_mat := _mat(Color(1.0, 0.86, 0.2), true)
	sign_mi.material_override = sign_mat
	sign_mi.position = Vector3(width_m / 2, STAGE_H + 4.6, 1.17)
	add_child(sign_mi)
	# Seats: rows 8-18, with an aisle in columns 7 and 8.
	for row in range(8, ROWS - 1):
		var z := (row + 0.5) * SQ
		for block in [[0.6, 7.0 * SQ - 0.2], [9.0 * SQ + 0.2, width_m - 0.6]]:
			var x0: float = block[0]
			var x1: float = block[1]
			_box(self, Vector3(x1 - x0, 0.45, 0.6), Vector3((x0 + x1) / 2, 0.225, z), velvet)
			_box(self, Vector3(x1 - x0, 0.6, 0.12), Vector3((x0 + x1) / 2, 0.75, z + 0.36), velvet.darkened(0.25))
	# Walls and proscenium go in one node so the overhead views can cut them away.
	walls_root = Node3D.new()
	add_child(walls_root)
	_box(walls_root, Vector3(0.4, WALL_H, depth_m + 1.2), Vector3(-0.2, WALL_H / 2, depth_m / 2), plaster)
	_box(walls_root, Vector3(0.4, WALL_H, depth_m + 1.2), Vector3(width_m + 0.2, WALL_H / 2, depth_m / 2), plaster)
	_box(walls_root, Vector3(width_m + 0.8, WALL_H, 0.4), Vector3(width_m / 2, WALL_H / 2, depth_m + 0.2), plaster)
	_box(walls_root, Vector3(width_m + 0.8, WALL_H, 0.4), Vector3(width_m / 2, WALL_H / 2, -0.2), plaster)
	_box(walls_root, Vector3(1.2, 9.0, 0.8), Vector3(0.6, 4.5, stage_m), gilt)
	_box(walls_root, Vector3(1.2, 9.0, 0.8), Vector3(width_m - 0.6, 4.5, stage_m), gilt)
	_box(walls_root, Vector3(width_m, 1.6, 0.8), Vector3(width_m / 2, 9.0, stage_m), gilt)


func _floor_y(sq: Vector2i) -> float:
	return STAGE_H if sq.y < STAGE_ROWS else 0.0


func _center_of(c: Creature) -> Vector3:
	var n := float(c.space_squares)
	return Vector3((c.position.x + n / 2.0) * SQ, _floor_y(c.position), (c.position.y + n / 2.0) * SQ)


# --- Creatures -------------------------------------------------------------

func _spawn_creatures() -> void:
	var spots := {"warden": Vector2i(7, 11), "archivist": Vector2i(8, 14), "understudy": Vector2i(7, 9)}
	var colors := {"warden": Color(0.35, 0.5, 0.78), "archivist": Color(0.56, 0.4, 0.78), "understudy": Color(0.34, 0.66, 0.42)}
	for id in db.party:
		var r := HeroBuilder.build(db, id, HeroBuilder.default_choices(db, id))
		var c: Creature = r["creature"]
		c.position = spots[id]
		party.append(c)
		_token(c, colors[id], true)
	var foe_spots := [["cult_acolyte", Vector2i(7, 10)], ["cult_acolyte", Vector2i(5, 3)], ["cult_acolyte", Vector2i(10, 3)], ["cloaker", Vector2i(12, 1)]]
	var n := 0
	for entry in foe_spots:
		var c := db.make_monster(String(entry[0]), entry[1])
		if c.id == "cult_acolyte":
			n += 1
			c.name = "%s %d" % [c.name, n]
		foes.append(c)
		_token(c, Color(0.08, 0.08, 0.1) if c.id == "cloaker" else Color(0.58, 0.26, 0.2), false)


func _token(c: Creature, color: Color, is_hero: bool) -> void:
	var root := Node3D.new()
	var size_scale := 0.6 if c.size == "small" else 1.0
	var cap := CapsuleMesh.new()
	cap.radius = 0.28 * size_scale * c.space_squares
	cap.height = 1.75 * size_scale if c.space_squares == 1 else 2.4
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = cap
	body.material_override = _mat(color)
	body.position.y = cap.height / 2.0
	root.add_child(body)
	var base := CylinderMesh.new()
	base.top_radius = 0.42 * SQ * c.space_squares
	base.bottom_radius = base.top_radius
	base.height = 0.03
	var ring := MeshInstance3D.new()
	ring.name = "Ring"
	ring.mesh = base
	ring.material_override = _mat(Color(0.25, 0.55, 1.0, 0.55) if is_hero else Color(1.0, 0.3, 0.2, 0.55), true)
	ring.position.y = 0.03
	root.add_child(ring)
	var label := Label3D.new()
	label.name = "Label"
	label.text = c.name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.no_depth_test = true
	label.font_size = 56
	label.pixel_size = 0.011
	label.outline_size = 14
	label.modulate = Color(0.95, 0.9, 0.75)
	label.position = Vector3(0.0, 0.12, 0.62 * SQ * c.space_squares)
	root.add_child(label)
	root.position = _center_of(c)
	add_child(root)
	tokens[c] = root


func _refresh_tokens() -> void:
	for c in tokens:
		var root: Node3D = tokens[c]
		var body: MeshInstance3D = root.get_node("Body")
		if (c as Creature).hp <= 0:
			body.rotation_degrees.z = 90.0
			body.position.y = 0.3
			(root.get_node("Ring") as MeshInstance3D).material_override = _mat(Color(0.5, 0.5, 0.5, 0.4), true)


# --- Grid, flanking line, fog of war ------------------------------------------

func _line(im: ImmediateMesh, a: Vector3, b: Vector3) -> void:
	im.surface_add_vertex(a)
	im.surface_add_vertex(b)


func _build_grid() -> void:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES, _mat(Color(0.95, 0.85, 0.45, 0.4), true))
	for r in ROWS:
		for col in COLS:
			var y := _floor_y(Vector2i(col, r)) + 0.04
			var x0 := col * SQ
			var x1 := x0 + SQ
			var z0 := r * SQ
			var z1 := z0 + SQ
			_line(im, Vector3(x0, y, z0), Vector3(x1, y, z0))
			_line(im, Vector3(x0, y, z0), Vector3(x0, y, z1))
			if col == COLS - 1:
				_line(im, Vector3(x1, y, z0), Vector3(x1, y, z1))
			if r == ROWS - 1:
				_line(im, Vector3(x0, y, z1), Vector3(x1, y, z1))
	im.surface_end()
	grid_lines = MeshInstance3D.new()
	grid_lines.mesh = im
	add_child(grid_lines)
	# Show the flank the rules engine found: the Understudy and the Warden on
	# opposite sides of the first cultist.
	var im2 := ImmediateMesh.new()
	im2.surface_begin(Mesh.PRIMITIVE_LINES, _mat(Color(1.0, 0.9, 0.2), true))
	var rogue := party[2]
	var fighter := party[0]
	if Grid.is_flanking(rogue, fighter, foes[0]):
		_line(im2, _center_of(rogue) + Vector3(0, 0.08, 0), _center_of(fighter) + Vector3(0, 0.08, 0))
	im2.surface_end()
	flank_line = MeshInstance3D.new()
	flank_line.mesh = im2
	add_child(flank_line)


func _explored(sq: Vector2i) -> bool:
	for c in party:
		if Grid.distance_squares(c.position, sq) <= EXPLORE_RADIUS_SQUARES:
			return true
	return false


func _build_fog_of_war() -> void:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES, _mat(Color(0.03, 0.035, 0.06, 0.94), true))
	var y := WALL_H + 0.5
	for r in ROWS:
		for col in COLS:
			if _explored(Vector2i(col, r)):
				continue
			var a := Vector3(col * SQ, y, r * SQ)
			var b := a + Vector3(SQ, 0, 0)
			var c := a + Vector3(SQ, 0, SQ)
			var d := a + Vector3(0, 0, SQ)
			for v in [a, b, c, a, c, d]:
				im.surface_add_vertex(v)
	im.surface_end()
	fog_of_war = MeshInstance3D.new()
	fog_of_war.mesh = im
	add_child(fog_of_war)


# --- Cameras and modes --------------------------------------------------------

func _build_cameras() -> void:
	cam_fp = Camera3D.new()
	cam_fp.fov = 72.0
	cam_fp.near = 0.05
	add_child(cam_fp)
	fp_pos = _center_of(party[0]) + Vector3(0, EYE_H, 0)
	cam_tac = Camera3D.new()
	cam_tac.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam_tac.size = 30.0
	add_child(cam_tac)
	cam_tac.look_at_from_position(Vector3(width_m / 2, 32.0, depth_m / 2 + 24.0), Vector3(width_m / 2, 0.0, depth_m / 2 - 1.0))
	cam_map = Camera3D.new()
	cam_map.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam_map.size = depth_m + 3.0
	cam_map.position = Vector3(width_m / 2, 60.0, depth_m / 2)
	cam_map.rotation_degrees = Vector3(-90, 0, 0)
	add_child(cam_map)


func _set_mode(m: Mode) -> void:
	mode = m
	cam_fp.current = m == Mode.FIRST_PERSON
	cam_tac.current = m == Mode.TACTICAL
	cam_map.current = m == Mode.MAP
	var overhead := m != Mode.FIRST_PERSON
	grid_lines.visible = overhead
	flank_line.visible = m == Mode.TACTICAL
	fog_of_war.visible = m == Mode.MAP
	walls_root.scale = Vector3(1, 0.06 if overhead else 1.0, 1)
	env.volumetric_fog_enabled = m == Mode.FIRST_PERSON
	env.ambient_light_energy = 1.4 if m == Mode.MAP else 0.55
	for c in tokens:
		var root: Node3D = tokens[c]
		(root.get_node("Label") as Node3D).visible = overhead
		(root.get_node("Ring") as Node3D).visible = overhead
		var cr := c as Creature
		root.visible = true
		if m == Mode.MAP and foes.has(cr) and not _explored(cr.position):
			root.visible = false
	(tokens[party[0]] as Node3D).visible = overhead
	if m == Mode.FIRST_PERSON and not screenshot_mode:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	else:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_update_hud()


func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		match key.keycode:
			KEY_1:
				_set_mode(Mode.FIRST_PERSON)
			KEY_2:
				_set_mode(Mode.TACTICAL)
			KEY_3:
				_set_mode(Mode.MAP)
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		return
	var motion := event as InputEventMouseMotion
	if motion != null and mode == Mode.FIRST_PERSON and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= motion.relative.x * 0.003
		pitch = clampf(pitch - motion.relative.y * 0.003, -1.4, 1.4)
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and mode == Mode.FIRST_PERSON:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(delta: float) -> void:
	if mode == Mode.FIRST_PERSON:
		var dir := Vector3.ZERO
		if Input.is_key_pressed(KEY_W):
			dir.z -= 1.0
		if Input.is_key_pressed(KEY_S):
			dir.z += 1.0
		if Input.is_key_pressed(KEY_A):
			dir.x -= 1.0
		if Input.is_key_pressed(KEY_D):
			dir.x += 1.0
		if dir != Vector3.ZERO:
			fp_pos += dir.normalized().rotated(Vector3.UP, yaw) * 3.0 * delta
		fp_pos.x = clampf(fp_pos.x, 0.4, width_m - 0.4)
		fp_pos.z = clampf(fp_pos.z, 0.4, depth_m - 0.4)
		fp_pos.y = (STAGE_H if fp_pos.z < stage_m else 0.0) + EYE_H
		cam_fp.position = fp_pos
		cam_fp.rotation = Vector3(pitch, yaw, 0.0)
	_update_hud()


# --- Rules demo and HUD ------------------------------------------------------

func _run_demo_exchange() -> void:
	var fighter := party[0]
	var wizard := party[1]
	var rogue := party[2]
	var cultist := foes[0]
	_log("Seeded dice (seed 7). Every roll below comes from the rules engine.")
	_log_attack(Combat.attack(rogue, cultist, rogue.main_weapon, dice, {"allies": [fighter]}))
	if cultist.hp > 0:
		_log_attack(Combat.attack(fighter, cultist, fighter.main_weapon, dice, {"allies": [rogue]}))
	var fb := Spellcasting.cast_area_damage(db, wizard, "fireball", [foes[1], foes[2]], dice)
	_log("%s casts fireball (%s = %d, Reflex DC %d)" % [wizard.name, fb["dice"], fb["rolled"], fb["dc"]])
	for res in fb["results"]:
		var s: Dictionary = res["save"]
		_log("   %s: Reflex %d vs %d, %s, takes %d" % [res["target"], s["total"], s["dc"], "saved" if s["success"] else "failed", res["damage"]])
	var ep := rogue.sanity.episode("0/1d4", dice, int(rogue.saves["will"]))
	_log("%s sees the shape behind the curtain: Sanity check %s, loses %d (now %d)" % [rogue.name, "passed" if ep["check_passed"] else "failed", ep["lost"], rogue.sanity.current])
	_refresh_tokens()


func _log_attack(r: Dictionary) -> void:
	var s := "%s attacks %s: d20 %d %+d = %d vs AC %d" % [r["attacker"], r["target"], r["roll"], r["bonus"], r["total"], r["ac"]]
	if not bool(r["hit"]):
		_log(s + ", miss")
		return
	s += ", hit"
	if bool(r["crit"]):
		s += " (critical)"
	if bool(r["flanked"]):
		s += " (flanking +2)"
	s += " for %d" % int(r["damage"])
	if int(r["sneak_damage"]) > 0:
		s += ", including sneak attack %dd6 = %d" % [r["sneak_dice"], r["sneak_damage"]]
	_log(s)


func _log(line: String) -> void:
	log_lines.append(line)
	print(line)


func _panel(layer: CanvasLayer, preset: Control.LayoutPreset, font_size: int, grow_left: bool, grow_up: bool) -> Label:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.0, 0.0, 0.0, 0.62)
	sb.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", sb)
	var label := Label.new()
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(390, 0)
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", Color(0.94, 0.89, 0.74))
	panel.add_child(label)
	layer.add_child(panel)
	panel.set_anchors_and_offsets_preset(preset, Control.PRESET_MODE_MINSIZE, 12)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if grow_left else Control.GROW_DIRECTION_END
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN if grow_up else Control.GROW_DIRECTION_END
	return label


func _build_hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	hud_top = _panel(layer, Control.PRESET_TOP_LEFT, 17, false, false)
	hud_party = _panel(layer, Control.PRESET_BOTTOM_LEFT, 14, false, true)
	hud_log = _panel(layer, Control.PRESET_TOP_RIGHT, 14, true, false)


func _update_hud() -> void:
	if hud_top == null:
		return
	var names := {Mode.FIRST_PERSON: "FIRST PERSON (WASD + mouse)", Mode.TACTICAL: "TACTICAL", Mode.MAP: "MAP (fog of war)"}
	hud_top.text = "THE SECOND ACT (working title): technical spike, graybox art\nView: %s\n[1] First person   [2] Tactical   [3] Map   [Esc] free mouse\n%d FPS   Godot %s   Forward+" % [
		names[mode], Engine.get_frames_per_second(), Engine.get_version_info()["string"]]
	var sheet: Array[String] = []
	for c in party:
		sheet.append(c.summary())
	hud_party.text = "\n".join(PackedStringArray(sheet))
	hud_log.text = "Combat log\n" + "\n".join(PackedStringArray(log_lines))


# --- Screenshots ---------------------------------------------------------------

func _capture_all() -> void:
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../screenshots").simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	var files := {Mode.FIRST_PERSON: "spike_1_first_person.png", Mode.TACTICAL: "spike_2_tactical.png", Mode.MAP: "spike_3_map.png"}
	for m in [Mode.TACTICAL, Mode.MAP, Mode.FIRST_PERSON]:
		_set_mode(m)
		for i in 90:
			await get_tree().process_frame
		_update_hud()
		await RenderingServer.frame_post_draw
		print("%s: %d FPS" % [String(files[m]), Engine.get_frames_per_second()])
		var img := get_viewport().get_texture().get_image()
		var path := out_dir.path_join(String(files[m]))
		img.save_png(path)
		print("Saved %s" % path)
	get_tree().quit()
