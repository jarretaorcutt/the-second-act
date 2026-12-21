extends Node3D
## One chapter's encounter, in pixel art drawn in code (see art/). Chapter I,
## "The House", has its theatre built by hand below; every other chapter's set
## is built from the text drawing in its encounter's "layout" and the
## materials and lights in its "set" (data/encounters.json, rules/layout.gd).
## The world renders at 960 x 540 (32 pixels to a 5-ft square) and is scaled
## up by whole pixels, 2x on a 1080p screen; a post pass
## snaps each frame to the game palette with ordered dithering, so the lit 3D
## theater and the hand-placed sprites read as one picture.
## Walk down the aisle in first person; when the audience stands, the fight
## plays out on the grid under the full turn rules (rules/battle.gd).
## Views: 1 first person, 2 board, 3 map. The HUD sits on the same pixel grid
## as the world: an 8-pixel font at one font pixel per pixel, and a smoothed
## double-resolution version of it for titles.
## Command line, after --:  --screenshot  save PNGs to screenshots/encounter_one and quit
##                           --demo        skip the walk-in, autoplay the fight at normal speed, quit after
##                           --showcase    play every kind of effect and sound in turn on the board, then quit
##                           --trailer     a one-minute scripted run for video (record with --write-movie)
##                           --portrait    render 540x960 for vertical video
##                           --mute        no sound;  --export-sounds DIR  write every sound as .wav and quit
##                          --autoplay    the heroes play themselves
##                          --seed N      fixed dice
##                          --encounter ID  play that encounter (default the_house; in a campaign, the chapter's)
##                          --shots       any encounter: save PNGs of each view to screenshots/chapters and quit
##                          --layout split|wide  which screen layout (otherwise the one last chosen)
##                          --classic     the plain look and no blessings or wards
##                          --wards       keep the wards lit when the heroes play themselves
##                          --omencheck   try a blessing and a ward by mouse, print what worked, quit
## Played with the mouse and the space bar: click the floor to walk, click a
## square or a foe to act, drag to look or to slide the board, Space to walk on,
## end a turn or go on after a fight. The keys still work as shortcuts.
## Two layouts: "split" (the stats on the left, the world in a tall frame on the
## right) and "wide" (the world on the left, the stats down the right side).

const Atmosphere := preload("res://art/atmosphere.gd")
const SQ := Grid.SQUARE_M
const TEXEL := SQ / 32.0
const PIX := TEXEL
const STAGE_H := 1.125
const EYE_H := 1.55
const WALL_H := 9.0
const LOW_WALL := 1.4
var encounter_id := "the_house"
var shots_mode := false
const EXPLORE_RADIUS := 8
const TAC_PITCH := 50.0
# The render size; --portrait swaps it to 540x960 for vertical video, with the
# side panel's contents drawn in bands above and below the board instead.
var RENDER := Vector2(960, 540)
var VIEW := RENDER
const PANEL_W := 232.0
var PANEL_X := 728.0
## The split layout's stats panel width; the world gets the rest (448 x 540).
const SPLIT_W := 512.0
const FP_FOV := 70.0
const DRAG_START := 5.0
## "split" or "wide"; see the header.
var arrange := "split"
## The recording and screenshot tools keep the original fixed look.
var classic := false
## Where the world shows, in render pixels.
var game_rect := Rect2(0, 0, 728, 540)
## Where the first-person view's centre sits on screen.
var fp_axis_x := 480.0
## How far the board has been slid, in metres (x across, y down the room).
var pan := Vector2.ZERO
var pan_tween: Tween
## Squares still to walk through while exploring.
var walk_path: Array[Vector2i] = []
var press_pos := Vector2.ZERO
var press_button := 0
var dragging := false
var map_origin := Vector2.ZERO
var map_cell := 22.0
var util_buttons: Array[Button] = []
var go_button: Button
var title_button: Button
## Two monitors: the world draws in world_window, the stats in the main one.
var screens := false
var world_window: Window
var world_host: Node
var world_vp: Viewport
var world_input: Control
var band_ctl: Control
var band_buttons: Array[Button] = []
var band_go: Button
var map_hover := Vector2i(-1, -1)
const BAND_H := 84.0
const HERO_COLOR := {"warden": Pal.BLUE2, "archivist": Pal.PURP3, "understudy": Pal.GREEN3}
const TAG := {"haste": "Haste", "invisible": "Invis", "panicked": "PANIC", "mirror_image": "Images",
	"stoneskin": "Stone", "shield": "Shield", "mage_armor": "Armor", "obscure_vision": "Shadow", "paralyzed": "HELD"}
const SHORT_SPELL := {"Greater Invisibility": "Gr. Invisible", "See Invisibility": "See Invisible"}

enum Mode { FIRST_PERSON, TACTICAL, MAP }
enum Phase { EXPLORE, COMBAT, OVER }

var db: RulesDB
var dice: Dice
var battle: Battle
var enc: Dictionary
var cols := 16
var rows := 20
var stage_rows := 5
var party: Array[Creature] = []
var hero_id := {}
var sprite_ids := {}
var tokens := {}
var mode: Mode = Mode.FIRST_PERSON
var phase: Phase = Phase.EXPLORE
var busy := false
var ev_index := 0
var autoplay := false
var screenshot_mode := false
var anim_speed := 1.0
var targeting := ""
var hover_sq := Vector2i(-1, -1)
var hover_corner := Vector2i(-1, -1)
var mouse_pos := Vector2.ZERO
var move_opts := {}
var explored := {}
var eye_owner: Creature = null
var clicks := 0
var click_misses := 0
var time := 0.0

var env: Environment
var cam_fp: Camera3D
var cam_tac: Camera3D
var tall_root: Node3D
var grid_lines: MeshInstance3D
var overlay: MeshInstance3D
var overlay_mat: StandardMaterial3D
var yaw := 0.0
var pitch := -0.04
var fp_pos := Vector3.ZERO
var shake := 0.0

var font: FontFile
var font_big: FontFile
var styles := {}
var overlay_ctl: Control
var side: Control
var map_ctl: Control
var fp_ctl: Control
var top_ctl: Control
var banner_ctl: Control
var tab_buttons: Array[Button] = []
var end_button: Button
var spells_button: Button
var power_button: Button
var spell_panel: Control
var spells_open := false
var show_help := false
var banner_title := ""
var banner_body := ""
var banner_tween: Tween
var msg_text := ""
var msg_time := 0.0
var tip_text := ""
var floaters: Array[Dictionary] = []
var sound: SoundBank
var fx: Fx
var fx_plan: FxPlan
var fx_style: Dictionary = {}
var demo_mode := false
var showcase_mode := false
var trailer_mode := false
var portrait := false
var portrait_ctl: Control
var caption_who := ""
var caption_who_color := Pal.BONE
var caption_what := ""
var caption_color := Pal.BONE
var hop := {}
var aura_mods := {}

## The chapter's blessings and wards (rules/omens.gd) and its set dressing.
var omens: Dictionary = {}
var blessings: Array = []
var blessing_taken := -1
## The lectern the company is walking to, or -1.
var blessing_goal := -1
var lecterns: Array[Node3D] = []
var ward_props := {}
var ward_color := Pal.PURP3
var atmosphere: Atmosphere
var post_material: ShaderMaterial
var cinematic := false

var width_m := 0.0
var depth_m := 0.0
var stage_m := 0.0


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	screenshot_mode = args.has("--screenshot")
	demo_mode = args.has("--demo")
	showcase_mode = args.has("--showcase")
	trailer_mode = args.has("--trailer")
	portrait = args.has("--portrait")
	if portrait:
		RENDER = Vector2(540, 960)
		VIEW = RENDER
		PANEL_X = RENDER.x
		get_tree().root.content_scale_size = Vector2i(RENDER)
		DisplayServer.window_set_size(Vector2i(RENDER))
	autoplay = args.has("--autoplay") or demo_mode
	var seed_value := randi()
	var at := args.find("--seed")
	if at >= 0 and at + 1 < args.size():
		seed_value = int(args[at + 1])
	shots_mode = args.has("--shots")
	if screenshot_mode:
		seed_value = 2
		anim_speed = 4.0
	if shots_mode:
		anim_speed = 4.0
		autoplay = true
	if Campaign.attract:
		autoplay = true
	classic = screenshot_mode or demo_mode or showcase_mode or trailer_mode or portrait
	cinematic = not classic and not args.has("--classic")
	Tex.cinematic = cinematic
	ScreenSetup.read_args()
	arrange = "wide" if classic else ScreenSetup.layout()
	if Reel.active and not classic:
		arrange = String(Reel.current().get("layout", "wide"))
	screens = arrange == "screens"
	if screens:
		# The world's window is tall; the stats keep the main window's 960 x 540.
		VIEW = Vector2(540, 960)
	db = RulesDB.load_default()
	dice = Dice.new(seed_value)
	var enc_at := args.find("--encounter")
	if Campaign.active:
		encounter_id = Campaign.encounter_id()
	elif enc_at >= 0 and enc_at + 1 < args.size():
		encounter_id = args[enc_at + 1]
	if not db.encounters.has(encounter_id):
		push_error("No encounter '%s'; playing the_house." % encounter_id)
		encounter_id = "the_house"
	enc = db.encounters[encounter_id]
	var layout: Array = enc.get("layout", [])
	var size := Layout.size_of(layout) if not layout.is_empty() else Vector2i(int(enc["cols"]), int(enc["rows"]))
	cols = size.x
	rows = size.y
	stage_rows = int(enc.get("stage_rows", 0))
	width_m = cols * SQ
	depth_m = rows * SQ
	stage_m = stage_rows * SQ
	for id in db.party:
		var built := HeroBuilder.build(db, id, HeroBuilder.default_choices(db, id))
		var h: Creature = built["creature"]
		party.append(h)
		hero_id[h] = String(id)
	var start: Array = enc["explore_start"]
	var formation: Array = enc["formation"]
	for i in party.size():
		var off: Array = formation[i]
		party[i].position = Vector2i(int(start[0]) + int(off[0]), mini(int(start[1]) + int(off[1]), rows - 1))
	if Campaign.active:
		Campaign.prepare_party(party, hero_id)
	battle = Battle.from_encounter(db, encounter_id, party, dice)
	omens = Omens.of(encounter_id)
	if cinematic and (not autoplay or args.has("--wards")):
		battle.enable_wards(omens.get("wards", {}))
		ward_color = _vec_color(omens.get("wards", {}).get("color"), Pal.PURP3)
		if not autoplay:
			blessings = omens.get("blessings", [])
	fx_style = FxPlan.load_style()
	fx_plan = FxPlan.create(battle, fx_style)
	fx = Fx.new()
	add_child(fx)
	fx.setup(fx_style, anim_speed)
	sound = SoundBank.new()
	add_child(sound)
	var export_at := args.find("--export-sounds")
	if export_at >= 0 and export_at + 1 < args.size():
		print("Wrote %d sounds to %s" % [sound.export_all(args[export_at + 1]), args[export_at + 1]])
		set_process(false)
		set_process_unhandled_input(false)
		get_tree().quit()
		return
	if args.has("--mute"):
		sound.set_muted(true)
	sound.ambience(_ambience("explore"), 4.0)
	font = PixelFont.font()
	font_big = PixelFont.font_hi()
	world_host = self
	world_vp = get_viewport()
	if screens:
		_make_world_window(args.has("--windowed"))
	tall_root = Node3D.new()
	add_child(tall_root)
	if layout.is_empty():
		_build_playhouse()
		_build_lights()
	else:
		_build_set(layout, enc.get("set", {}))
	if cinematic:
		_build_atmosphere(layout)
		_build_lecterns()
		_build_ward_props()
	_build_grid()
	_build_overlay_mesh()
	for c in battle.creatures:
		_make_token(c)
	_build_cameras()
	_build_post()
	_build_hud()
	_apply_arrange()
	_install_cursor()
	_set_mode(Mode.FIRST_PERSON)
	_show_banner("", String(enc.get("intro", "")), 9.0)
	get_tree().root.size_changed.connect(_fit_window)
	if args.has("--windowed"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	if not classic and not shots_mode and not Reel.active:
		ScreenSetup.place_main_window(not args.has("--windowed"))
	_fit_window()
	if (Campaign.active and not classic and not shots_mode and not args.has("--mousecheck") and not Reel.active) or args.has("--curtain"):
		_curtain_up.call_deferred()
	if screenshot_mode:
		_screenshot_tour.call_deferred()
	elif shots_mode:
		_shots.call_deferred()
	elif args.has("--mousecheck"):
		_mousecheck.call_deferred()
	elif args.has("--omencheck"):
		_omencheck.call_deferred()
	elif Reel.active:
		_reel.call_deferred()
	elif Campaign.attract:
		_attract.call_deferred()
	elif demo_mode:
		_demo.call_deferred()
	elif showcase_mode:
		_showcase.call_deferred()
	elif trailer_mode:
		_trailer.call_deferred()


## Whole-pixel scaling when the window is at least twice the render size,
## smooth scaling below that so a small window still shows everything.
func _fit_window() -> void:
	var size := Vector2(DisplayServer.window_get_size())
	var k := minf(size.x / RENDER.x, size.y / RENDER.y)
	get_tree().root.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if k >= 2.0 else Window.CONTENT_SCALE_STRETCH_FRACTIONAL
	_install_cursor()


# --- The house curtain -----------------------------------------------------------

var curtain_ctl: Control
var curtain_open := 0.0


## The curtain over the whole world view. The title closed it while the
## chapter loaded; it opens on the chapter, and closes again before the title
## comes back. It sits above the palette pass, so its folds are banded in the
## velvet colours rather than dithered.
func _curtain_layer() -> void:
	if curtain_ctl != null:
		return
	var layer := CanvasLayer.new()
	layer.layer = 20
	world_host.add_child(layer)
	curtain_ctl = Control.new()
	curtain_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	curtain_ctl.size = VIEW
	layer.add_child(curtain_ctl)
	curtain_ctl.draw.connect(func() -> void:
		var r := Rect2(Vector2.ZERO, VIEW)
		var t := Time.get_ticks_msec() / 1000.0
		StageArt.curtain(curtain_ctl, r, curtain_open, t, true)
		StageArt.footlight_glow(curtain_ctl, r, 1.0 - curtain_open))


func _set_curtain(v: float) -> void:
	curtain_open = v
	if curtain_ctl != null:
		curtain_ctl.queue_redraw()


func _curtain_up() -> void:
	_curtain_layer()
	_set_curtain(0.0)
	var tw := create_tween()
	tw.tween_interval(0.3)
	tw.tween_callback(func() -> void: sound.play("curtain"))
	tw.tween_method(_set_curtain, 0.0, 1.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	if curtain_ctl != null:
		curtain_ctl.get_parent().queue_free()
		curtain_ctl = null


func _curtain_down() -> void:
	_curtain_layer()
	sound.play("curtain")
	var tw := create_tween()
	tw.tween_method(_set_curtain, curtain_open if curtain_open > 0.0 else 1.0, 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	await RenderingServer.frame_post_draw


# --- Screen layout -------------------------------------------------------------

## The Layout button: one-screen layouts switch at once; to or from two
## screens the chapter's scene is rebuilt, so only while exploring.
func _toggle_arrange() -> void:
	if classic:
		return
	var next := ScreenSetup.next(arrange)
	if next == "screens" or arrange == "screens":
		if phase != Phase.EXPLORE or busy:
			ScreenSetup.save(next)
			_message("%s from the next chapter (or a retry)." % String(ScreenSetup.NAMES[next]))
			return
		ScreenSetup.save(next)
		get_tree().reload_current_scene()
		return
	arrange = next
	ScreenSetup.save(next)
	_apply_arrange()
	_message("Layout: %s." % String(ScreenSetup.NAMES[next]))


## True when the stats panel is the wide two-column one (split, two screens).
func _big_panel() -> bool:
	return (arrange == "split" or arrange == "screens") and not portrait


## Places the world's frame, the stats panel and its buttons for the layout.
func _apply_arrange() -> void:
	if portrait or screens:
		game_rect = Rect2(Vector2.ZERO, VIEW)
	elif arrange == "split":
		game_rect = Rect2(SPLIT_W, 0, VIEW.x - SPLIT_W, VIEW.y)
	else:
		game_rect = Rect2(0, 0, VIEW.x - PANEL_W, VIEW.y)
	PANEL_X = game_rect.end.x if arrange == "wide" else VIEW.x
	pan = Vector2.ZERO
	if side != null:
		var big := _big_panel()
		var h := RENDER.y
		side.position = Vector2.ZERO if big else Vector2(VIEW.x - PANEL_W, 0)
		side.size = Vector2(SPLIT_W if big else PANEL_W, h)
		var labels := ["Sound", "Help", "Layout"]
		for i in util_buttons.size():
			util_buttons[i].text = labels[i]
			if big:
				util_buttons[i].position = Vector2(PANEL_W + 1 + i * 68, 4)
			else:
				util_buttons[i].position = Vector2(4 + i * 76, h - 19)
			util_buttons[i].size = Vector2(64 if big else 72, 15)
			util_buttons[i].visible = not classic
		# With two screens the map lives on the stats screen, so only two views.
		for i in tab_buttons.size():
			tab_buttons[i].visible = not (screens and i == 2)
			tab_buttons[i].position = Vector2(4 + i * (114 if screens else 76), 4)
			tab_buttons[i].size = Vector2(110 if screens else 72, 15)
		spell_panel.position = Vector2(3, LOG_Y)
		spell_panel.size = Vector2(PANEL_W - 6, h - LOG_Y - 3 - (0.0 if big else 20.0))
		if screens:
			map_ctl.position = Vector2(SPLIT_W, 0)
			map_ctl.size = Vector2(RENDER.x - SPLIT_W, RENDER.y)
		else:
			map_ctl.position = game_rect.position
			map_ctl.size = game_rect.size
		world_input.position = Vector2.ZERO
		world_input.size = VIEW
	if cam_tac != null:
		_place_tac_camera()
		_place_fp_projection()
	if side != null:
		_update_hud()


## The frame the world is seen in for the current view: the recording tools'
## first person still fills the screen.
func _world_rect() -> Rect2:
	if classic and mode == Mode.FIRST_PERSON:
		return Rect2(Vector2.ZERO, VIEW)
	return game_rect


func _place_tac_camera() -> void:
	var cx := game_rect.get_center().x
	var target := Vector3(width_m / 2 + pan.x + (VIEW.x / 2 - cx) * PIX, 0.0, depth_m / 2 - 1.2 + pan.y)
	var back := Vector3(0, sin(deg_to_rad(TAC_PITCH)), cos(deg_to_rad(TAC_PITCH))) * 60.0
	cam_tac.look_at_from_position(target + back, target)


## First person looks out through the middle of the world's frame, not the
## middle of the screen: an off-centre frustum when the frame is to one side.
func _place_fp_projection() -> void:
	var r := Rect2(Vector2.ZERO, VIEW) if classic else game_rect
	fp_axis_x = r.get_center().x
	var shift := fp_axis_x - VIEW.x / 2.0
	if absf(shift) < 0.5:
		cam_fp.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam_fp.fov = _fp_fov()
		return
	cam_fp.projection = Camera3D.PROJECTION_FRUSTUM
	cam_fp.size = 2.0 * cam_fp.near * tan(deg_to_rad(_fp_fov()) / 2.0)
	cam_fp.frustum_offset = Vector2(-shift * cam_fp.size / VIEW.y, 0.0)


## A tall window sees more of the room above and below at the same width.
func _fp_fov() -> float:
	return 88.0 if screens else FP_FOV


## Two screens: the world's own full-screen window on the portrait monitor.
## It shares the main window's 3D world; the cameras, the palette pass and the
## world's overlays live in it, and its keys come back here.
func _make_world_window(windowed: bool) -> void:
	get_viewport().gui_embed_subwindows = false
	world_window = Window.new()
	world_window.visible = false
	world_window.title = "The Second Act"
	world_window.force_native = true
	world_window.content_scale_size = Vector2i(VIEW)
	world_window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	world_window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	world_window.audio_listener_enable_3d = true
	var scr := ScreenSetup.world_screen()
	var at := DisplayServer.screen_get_position(scr)
	var size := DisplayServer.screen_get_size(scr)
	var full := not windowed and ScreenSetup.two_available()
	if not full:
		# Testing on one screen: a smaller tall window at the screen's right edge.
		size = Vector2i(405, 720)
		at += Vector2i(DisplayServer.screen_get_size(scr).x - size.x - 40, 60)
	world_window.initial_position = Window.WINDOW_INITIAL_POSITION_ABSOLUTE
	world_window.position = at
	world_window.size = size
	world_window.close_requested.connect(func() -> void: get_tree().quit())
	world_window.window_input.connect(_on_world_window_input)
	world_window.size_changed.connect(_fit_world_window)
	add_child(world_window)
	world_window.visible = true
	if full:
		world_window.mode = Window.MODE_FULLSCREEN
	world_host = world_window
	world_vp = world_window
	_fit_world_window()


func _fit_world_window() -> void:
	if world_window == null:
		return
	var size := Vector2(world_window.size)
	var k := minf(size.x / VIEW.x, size.y / VIEW.y)
	world_window.content_scale_stretch = Window.CONTENT_SCALE_STRETCH_INTEGER if k >= 2.0 else Window.CONTENT_SCALE_STRETCH_FRACTIONAL


## Keys pressed while the world's window has focus.
func _on_world_window_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null:
		_on_key(key)


## How far the board may slide: enough to bring every square into a narrow frame.
func _pan_limit() -> Vector2:
	var half_view := game_rect.size.x / 2.0 * PIX
	return Vector2(maxf(SQ * 0.5, width_m / 2.0 - half_view + SQ * 0.5), SQ * 2.0)


func _set_pan(p: Vector2) -> void:
	var lim := _pan_limit()
	pan = Vector2(clampf(p.x, -lim.x, lim.x), clampf(p.y, -lim.y, lim.y))
	_place_tac_camera()
	_refresh_overlay()


## Slides the board so a creature whose turn it is stays in the frame.
func _follow(c: Creature) -> void:
	if c == null or dragging or not tokens.has(c):
		return
	var s := cam_tac.unproject_position(_center_of(c))
	var margin := 48.0
	if s.x >= game_rect.position.x + margin and s.x <= game_rect.end.x - margin and s.y >= 40.0 and s.y <= VIEW.y - 40.0:
		return
	var want := Vector2(_center_of(c).x - width_m / 2.0, pan.y)
	if s.y < 40.0 or s.y > VIEW.y - 40.0:
		want.y = _center_of(c).z - (depth_m / 2 - 1.2)
	if pan_tween != null:
		pan_tween.kill()
	pan_tween = create_tween()
	pan_tween.tween_method(_set_pan, pan, want, 0.35 / maxf(1.0, anim_speed * 0.5)).set_trans(Tween.TRANS_SINE)


# --- World -------------------------------------------------------------------

func _box(parent: Node, size: Vector3, center: Vector3, mat: Material, shadows: bool = true) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_playhouse() -> void:
	var aud := depth_m - stage_m
	var mid_z := stage_m + aud / 2.0
	_box(self, Vector3(width_m, 0.2, aud), Vector3(width_m / 2, -0.1, mid_z), Tex.material("floor"))
	_box(self, Vector3(SQ, 0.02, aud), Vector3(7.5 * SQ, 0.01, mid_z), Tex.material("carpet_l"))
	_box(self, Vector3(SQ, 0.02, aud), Vector3(8.5 * SQ, 0.01, mid_z), Tex.material("carpet_r"))
	for row in range(8, rows - 1):
		for block in [[0, 7], [9, 16]]:
			var x0: float = float(block[0]) * SQ
			var x1: float = float(block[1]) * SQ
			_box(self, Vector3(x1 - x0, 0.42, 0.8), Vector3((x0 + x1) / 2, 0.21, row * SQ + 0.55), Tex.material("cushion"))
			_box(self, Vector3(x1 - x0, 0.95, 0.2), Vector3((x0 + x1) / 2, 0.475, row * SQ + 1.3), Tex.material("seat_back"))
	_box(self, Vector3(width_m, STAGE_H, stage_m), Vector3(width_m / 2, STAGE_H / 2, stage_m / 2), Tex.material("stage_front"))
	_box(self, Vector3(width_m, 0.04, stage_m), Vector3(width_m / 2, STAGE_H - 0.01, stage_m / 2), Tex.material("stage"))
	_box(self, Vector3(width_m - 2.4, 7.5, 0.25), Vector3(width_m / 2, STAGE_H + 3.75, 0.55), Tex.material("curtain"))
	# The banner where the Sign will hang: the only saturated yellow in the room.
	var q := QuadMesh.new()
	q.size = Vector2(1.5, 3.0)
	var banner := MeshInstance3D.new()
	banner.mesh = q
	var bm := StandardMaterial3D.new()
	bm.albedo_texture = Tex.texture("banner")
	bm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	bm.alpha_scissor_threshold = 0.5
	bm.cull_mode = BaseMaterial3D.CULL_DISABLED
	# Unlit, so the stage light never bleaches the reserved yellow toward white.
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	banner.material_override = bm
	banner.position = Vector3(width_m / 2, STAGE_H + 3.9, 0.70)
	add_child(banner)
	for x in [0.6, width_m - 0.6]:
		_box(self, Vector3(1.2, 2.6, 0.8), Vector3(x, 1.3, stage_m), Tex.material("gilt"))
		_box(tall_root, Vector3(1.2, 6.6, 0.8), Vector3(x, 5.9, stage_m), Tex.material("gilt"), false)
	_box(tall_root, Vector3(width_m, 1.4, 0.8), Vector3(width_m / 2, 9.2, stage_m), Tex.material("gilt"), false)
	_box(tall_root, Vector3(width_m - 2.4, 1.8, 0.15), Vector3(width_m / 2, 7.6, stage_m - 0.25), Tex.material("curtain"), false)
	for xs in [-0.15, width_m + 0.15]:
		_box(self, Vector3(0.3, 1.5, depth_m + 0.6), Vector3(xs, 0.75, depth_m / 2), Tex.material("wainscot"))
		_box(tall_root, Vector3(0.3, WALL_H - 1.5, depth_m + 0.6), Vector3(xs, 1.5 + (WALL_H - 1.5) / 2, depth_m / 2), Tex.material("wallpaper"), false)
	_box(tall_root, Vector3(width_m + 0.6, 1.5, 0.3), Vector3(width_m / 2, 0.75, depth_m + 0.15), Tex.material("wainscot"), false)
	_box(tall_root, Vector3(width_m + 0.6, WALL_H - 1.5, 0.3), Vector3(width_m / 2, 1.5 + (WALL_H - 1.5) / 2, depth_m + 0.15), Tex.material("wallpaper"), false)
	_box(self, Vector3(width_m + 0.6, WALL_H, 0.3), Vector3(width_m / 2, WALL_H / 2, -0.15), Tex.material("drape"))
	_box(tall_root, Vector3(width_m + 0.6, 0.3, depth_m + 0.6), Vector3(width_m / 2, WALL_H + 0.15, depth_m / 2), Tex.material("wallpaper", Color(0.55, 0.55, 0.65)), false)


func _flame(parent: Node, pos: Vector3, scale_by: float) -> void:
	var f := Sprite3D.new()
	f.texture = Sprites.flame()
	f.pixel_size = TEXEL * scale_by
	f.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	f.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	f.shaded = false
	f.modulate = Color(1.7, 1.45, 1.2)
	f.position = pos
	parent.add_child(f)


func _build_lights() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Pal.VOID
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.36, 0.38, 0.56)
	env.ambient_light_energy = 0.6
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 0.9
	env.volumetric_fog_density = 0.03
	env.volumetric_fog_albedo = Color(0.6, 0.55, 0.55)
	env.volumetric_fog_length = 30.0
	_fallback_fog()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var spot := SpotLight3D.new()
	spot.light_color = Color(1.0, 0.84, 0.66)
	spot.light_energy = 7.0
	spot.spot_range = 24.0
	spot.spot_angle = 30.0
	spot.shadow_enabled = true
	add_child(spot)
	spot.look_at_from_position(Vector3(width_m / 2, 10.5, stage_m + 6.0), Vector3(width_m / 2, STAGE_H, stage_m * 0.45))
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.5, 0.56, 0.88)
	moon.light_energy = 0.5
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-62, 18, 0)
	add_child(moon)
	for xs in [0.12, width_m - 0.12]:
		var inward := 1.0 if xs < 1.0 else -1.0
		for z in [11.0, 17.5, 24.0]:
			_box(tall_root, Vector3(0.12, 0.35, 0.12), Vector3(xs, 2.25, z), Tex.material("gilt"), false)
			_flame(tall_root, Vector3(xs + 0.16 * inward, 2.6, z), 1.0)
			var lamp := OmniLight3D.new()
			lamp.light_color = Color(1.0, 0.56, 0.3)
			lamp.light_energy = 1.6
			lamp.omni_range = 7.5
			lamp.position = Vector3(xs + 0.6 * inward, 2.6, z)
			add_child(lamp)
	for i in 3:
		var foot := OmniLight3D.new()
		foot.light_color = Color(1.0, 0.6, 0.35)
		foot.light_energy = 1.2
		foot.omni_range = 5.0
		foot.position = Vector3(width_m * (i + 1) / 4.0, STAGE_H + 0.3, stage_m - 0.2)
		add_child(foot)
	for i in 9:
		_flame(self, Vector3(2.0 + i * 2.5, STAGE_H + 0.18, stage_m - 0.12), 0.6)


static func _vec_color(v: Variant, fallback: Color) -> Color:
	if v is Array and (v as Array).size() >= 3:
		var a: Array = v
		return Color(float(a[0]), float(a[1]), float(a[2]))
	return fallback


## Builds a chapter's set from its layout (see rules/layout.gd for the
## characters) and its "set" record: material names for each kind of square,
## wall height, a ceiling or a sky, the light, lamps and free-standing props.
## Low parts (floors, the first LOW_WALL metres of walls, furniture) show in
## every view; everything above sits in tall_root, seen only in first person,
## so the board stays a cutaway.
func _build_set(layout: Array, s: Dictionary) -> void:
	var wall_h := float(s.get("wall_h", 4.5))
	var floor_mat := Tex.material(String(s.get("floor", "floor")))
	var rough_mat := Tex.material(String(s.get("rough", s.get("floor", "floor"))))
	var water_mat := Tex.material(String(s.get("water", "black_water")))
	var raised_mat := Tex.material(String(s.get("raised", s.get("floor", "floor"))))
	var raised_side := Tex.material(String(s.get("raised_side", s.get("raised", s.get("floor", "floor")))))
	var wall_mat := Tex.material(String(s.get("wall", "wallpaper")))
	var wall_low := Tex.material(String(s.get("wall_low", s.get("wall", "wainscot"))))
	var pillar_mat := Tex.material(String(s.get("pillar", s.get("wall", "gilt"))))
	var obstacle_mat := Tex.material(String(s.get("obstacle", "desk")))
	var osz: Array = s.get("obstacle_size", [1.2, 0.9, 1.2])
	var obstacle_size := Vector3(float(osz[0]), float(osz[1]), float(osz[2]))
	for y in rows:
		# Floor: one slab per run of squares inside the drawing.
		var run_start := -1
		for x in cols + 1:
			var inside := x < cols and Layout.at(layout, Vector2i(x, y)) != " "
			if inside and run_start < 0:
				run_start = x
			elif not inside and run_start >= 0:
				var w := (x - run_start) * SQ
				_box(self, Vector3(w, 0.2, SQ), Vector3(run_start * SQ + w / 2.0, -0.1, (y + 0.5) * SQ), floor_mat, false)
				run_start = -1
		for x in cols:
			var sq := Vector2i(x, y)
			var ch := Layout.at(layout, sq)
			var ctr := Vector3((x + 0.5) * SQ, 0.0, (y + 0.5) * SQ)
			match ch:
				"#":
					_box(self, Vector3(SQ, LOW_WALL, SQ), ctr + Vector3(0, LOW_WALL / 2.0, 0), wall_low)
					_box(tall_root, Vector3(SQ, wall_h - LOW_WALL, SQ), ctr + Vector3(0, LOW_WALL + (wall_h - LOW_WALL) / 2.0, 0), wall_mat, false)
				"o":
					_box(self, Vector3(0.8, LOW_WALL, 0.8), ctr + Vector3(0, LOW_WALL / 2.0, 0), pillar_mat)
					_box(tall_root, Vector3(0.8, wall_h - LOW_WALL, 0.8), ctr + Vector3(0, LOW_WALL + (wall_h - LOW_WALL) / 2.0, 0), pillar_mat, false)
				"+":
					_box(self, obstacle_size, ctr + Vector3(0, obstacle_size.y / 2.0, 0), obstacle_mat)
				",":
					_box(self, Vector3(SQ, 0.04, SQ), ctr + Vector3(0, 0.02, 0), rough_mat, false)
				"~":
					_box(self, Vector3(SQ, 0.04, SQ), ctr + Vector3(0, 0.015, 0), water_mat, false)
				"=", ";", "^":
					_box(self, Vector3(SQ, STAGE_H - 0.04, SQ), ctr + Vector3(0, (STAGE_H - 0.04) / 2.0, 0), raised_side)
					_box(self, Vector3(SQ, 0.04, SQ), ctr + Vector3(0, STAGE_H - 0.02, 0), rough_mat if ch == ";" else raised_mat, false)
					if ch == "^":
						_box(self, obstacle_size, ctr + Vector3(0, STAGE_H + obstacle_size.y / 2.0, 0), Tex.material(String(s.get("raised_obstacle", s.get("obstacle", "desk")))))
	if s.has("ceiling"):
		_box(tall_root, Vector3(width_m, 0.3, depth_m), Vector3(width_m / 2, wall_h + 0.15, depth_m / 2), Tex.material(String(s["ceiling"]), Color(0.6, 0.6, 0.7)), false)
	if s.has("sky"):
		# A backdrop beyond the far edge, and one either side, seen in first person.
		var sky := StandardMaterial3D.new()
		sky.albedo_texture = Tex.texture(String(s["sky"]))
		sky.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		sky.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sky.cull_mode = BaseMaterial3D.CULL_DISABLED
		var far := 14.0
		for side_i in 3:
			var q := QuadMesh.new()
			q.size = Vector2(width_m + far * 2.0, 26.0) if side_i == 0 else Vector2(depth_m + far * 2.0, 26.0)
			var mi := MeshInstance3D.new()
			mi.mesh = q
			mi.material_override = sky
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			match side_i:
				0:
					mi.position = Vector3(width_m / 2, 9.0, -far)
				1:
					mi.position = Vector3(-far, 9.0, depth_m / 2)
					mi.rotation.y = PI / 2
				2:
					mi.position = Vector3(width_m + far, 9.0, depth_m / 2)
					mi.rotation.y = -PI / 2
			tall_root.add_child(mi)
	for p in s.get("props", []):
		var prop: Dictionary = p
		var at: Array = prop["at"]
		var sz: Array = prop.get("size", [1.0, 1.0, 1.0])
		var size := Vector3(float(sz[0]), float(sz[1]), float(sz[2]))
		var base := float(prop.get("y", 0.0))
		var mat := Tex.material(String(prop["mat"]))
		if bool(prop.get("unlit", false)):
			mat = mat.duplicate() as StandardMaterial3D
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		var pos := Vector3((float(at[0]) + 0.5) * SQ, base + size.y / 2.0, (float(at[1]) + 0.5) * SQ)
		_box(tall_root if bool(prop.get("tall", false)) else self, size, pos, mat, not bool(prop.get("unlit", false)))
	_build_set_lights(s)


## Volumetric fog only exists in Forward+. The browser build runs on the
## Compatibility renderer, so it gets ordinary depth fog in the same colour.
static func _has_volumetric_fog() -> bool:
	return RenderingServer.get_current_rendering_method() == "forward_plus"


func _fallback_fog() -> void:
	if _has_volumetric_fog():
		return
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	env.fog_light_color = env.volumetric_fog_albedo.darkened(0.55)
	env.fog_density = env.volumetric_fog_density * 0.6
	env.fog_sky_affect = 0.0
	env.fog_enabled = false


func _build_set_lights(s: Dictionary) -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = _vec_color(s.get("background"), Pal.VOID)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = _vec_color(s.get("ambient"), Color(0.36, 0.38, 0.56))
	env.ambient_light_energy = float(s.get("ambient_energy", 0.6))
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.glow_enabled = true
	env.glow_intensity = 0.4
	env.glow_bloom = 0.03
	env.glow_hdr_threshold = 0.9
	env.volumetric_fog_density = float(s.get("fog", 0.03))
	env.volumetric_fog_albedo = _vec_color(s.get("fog_color"), Color(0.6, 0.55, 0.55))
	env.volumetric_fog_length = 30.0
	_fallback_fog()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var m: Dictionary = s.get("moon", {})
	var moon := DirectionalLight3D.new()
	moon.light_color = _vec_color(m.get("color"), Color(0.5, 0.56, 0.88))
	moon.light_energy = float(m.get("energy", 0.6))
	moon.shadow_enabled = true
	var ang: Array = m.get("angle", [-62, 18])
	moon.rotation_degrees = Vector3(float(ang[0]), float(ang[1]), 0)
	add_child(moon)
	for l in s.get("lamps", []):
		var lamp_def: Array = l
		var h := float(lamp_def[2]) if lamp_def.size() > 2 else 2.2
		var pos := Vector3((float(lamp_def[0]) + 0.5) * SQ, h, (float(lamp_def[1]) + 0.5) * SQ)
		var lamp := OmniLight3D.new()
		lamp.light_color = _vec_color(lamp_def[3] if lamp_def.size() > 3 else null, Color(1.0, 0.56, 0.3))
		lamp.light_energy = float(lamp_def[4]) if lamp_def.size() > 4 else 1.6
		lamp.omni_range = float(lamp_def[5]) if lamp_def.size() > 5 else 7.5
		lamp.position = pos
		add_child(lamp)
		if lamp_def.size() <= 6 or bool(lamp_def[6]):
			_flame(tall_root if h > LOW_WALL else self, pos, 1.0)


func _floor_y(sq: Vector2i) -> float:
	return STAGE_H if sq.y < stage_rows or (battle != null and battle.raised.has(sq)) else 0.0


func _center_of(c: Creature) -> Vector3:
	return _center_at(c, c.position)


func _center_at(c: Creature, pos: Vector2i) -> Vector3:
	var n := float(c.space_squares)
	return Vector3((pos.x + n / 2.0) * SQ, _floor_y(pos), (pos.y + n / 2.0) * SQ)


func _sq_center(sq: Vector2i, lift: float = 0.0) -> Vector3:
	return Vector3((sq.x + 0.5) * SQ, _floor_y(sq) + lift, (sq.y + 0.5) * SQ)


# --- Tokens --------------------------------------------------------------------

## Creatures drawn by their own id in art/sprites.gd.
const OWN_SPRITES := ["cloaker", "ghoul", "ghast", "skum", "aboleth", "gibbering_mouther", "chaos_beast", "herald", "king_in_yellow"]


func _sprite_id(c: Creature) -> String:
	if c.side == "party":
		return String(hero_id[c])
	if OWN_SPRITES.has(c.id):
		return c.id
	var idx := battle.creatures.find(c)
	# In Carcosa the acolytes come to the masque as masquers.
	var look := String((enc.get("set", {}) as Dictionary).get("acolyte_sprite", "cultist"))
	if look != "cultist":
		return "%s_%d" % [look, idx % 4]
	return ("cultist_bow_%d" if c.ai == "ranged" else "cultist_%d") % idx


## What the hidden creature shows while it hides: another sprite (one that
## passes for human), or "" for nothing.
func _mask_sprite(c: Creature) -> String:
	if not battle.is_reveal(c) or not bool(c.memory.get("disguised", false)):
		return ""
	return String((enc.get("reveal", {}) as Dictionary).get("mask_sprite", ""))


func _is_down(c: Creature) -> bool:
	return c.hp <= 0 if c.side == "foes" else c.hp < 0


func _flat_sprite(tex: Texture2D, node_name: String, priority: int) -> Sprite3D:
	var s := Sprite3D.new()
	s.name = node_name
	s.texture = tex
	s.pixel_size = TEXEL
	s.axis = Vector3.AXIS_Y
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.shaded = false
	s.render_priority = priority
	return s


func _make_token(c: Creature) -> void:
	var root := Node3D.new()
	var sid := _sprite_id(c)
	sprite_ids[c] = sid
	var n := c.space_squares
	var shadow := _flat_sprite(Sprites.blob_shadow(24 * n, 12 * n), "Shadow", 4)
	shadow.position.y = 0.03
	root.add_child(shadow)
	var ring := _flat_sprite(Sprites.ring(30 * n), "Ring", 5)
	ring.no_depth_test = true
	ring.position.y = 0.05
	root.add_child(ring)
	var body := Sprite3D.new()
	body.name = "Body"
	body.texture = Sprites.texture(sid)
	body.pixel_size = TEXEL
	body.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
	body.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	body.alpha_cut = SpriteBase3D.ALPHA_CUT_DISABLED
	body.render_priority = 10
	body.shaded = false
	if c.side == "foes" and battle.creatures.find(c) % 2 == 1:
		body.flip_h = true
	root.add_child(body)
	var rv: Dictionary = enc.get("reveal", {})
	if c.id == "cloaker" and encounter_id == "the_house":
		_box(root, Vector3(2.6, 3.2, 0.12), Vector3(0, 2.6, -0.4), Tex.material("drape"), false).name = "Drape"
	elif battle.is_reveal(c) and rv.has("prop"):
		# The set piece it hides in or behind (a safe, an organ), gone when it unfolds.
		var ps: Array = rv.get("prop_size", [1.2, 1.4, 1.0])
		var psize := Vector3(float(ps[0]), float(ps[1]), float(ps[2]))
		_box(root, psize, Vector3(0, psize.y / 2.0, 0), Tex.material(String(rv["prop"]))).name = "Drape"
	root.position = _center_of(c)
	add_child(root)
	tokens[c] = root
	_sync_token(c)


## Sprites stand upright; seen from the tilted board camera they are stretched
## so each texel lands on one screen pixel.
func _place_body(c: Creature) -> void:
	var root: Node3D = tokens[c]
	var body: Sprite3D = root.get_node("Body")
	var stretch := 1.0 / cos(deg_to_rad(TAC_PITCH)) if mode != Mode.FIRST_PERSON else 1.0
	body.scale = Vector3(1, stretch, 1)
	# The King is not lit by the world he stands in.
	body.shaded = mode == Mode.FIRST_PERSON and not (c.id == "king_in_yellow" and not bool(c.memory.get("disguised", false)))
	var h := float(body.texture.get_height()) * TEXEL * stretch
	var hover := 0.0
	var mods: Dictionary = aura_mods.get(c, {})
	var still := _is_down(c) or bool(mods.get("freeze", false))
	if c.id == "cloaker" and not _is_down(c):
		hover = 0.6 + 0.08 * sin(time * 2.2) * (0.0 if still else 1.0)
	elif not still:
		# A one-texel breath, out of step from token to token.
		hover = PIX if sin(time * 2.4 + float(c.get_instance_id() % 97)) > 0.55 else 0.0
	body.position.y = h / 2.0 + hover + float(hop.get(c, 0.0))
	body.position.x = (PIX if int(time * 24.0) % 2 == 0 else -PIX) if bool(mods.get("tremble", false)) and not still else 0.0
	for i in 2:
		var echo := root.get_node_or_null("Echo%d" % i) as Sprite3D
		if echo != null:
			echo.texture = body.texture
			echo.scale = body.scale
			echo.shaded = body.shaded
			echo.position = body.position + Vector3(sin(time * 2.6 + i * PI) * PIX * 7.0, 0, -0.02)


func _sync_token(c: Creature) -> void:
	var root: Node3D = tokens[c]
	var body: Sprite3D = root.get_node("Body")
	var ring: Sprite3D = root.get_node("Ring")
	var shadow: Sprite3D = root.get_node("Shadow")
	var disguised := bool(c.memory.get("disguised", false))
	var down := _is_down(c)
	var sid: String = sprite_ids[c]
	var mask := _mask_sprite(c)
	body.texture = Sprites.fallen(sid) if down else Sprites.texture(mask if mask != "" else sid)
	body.visible = not disguised or mask != ""
	if root.has_node("Drape"):
		(root.get_node("Drape") as Node3D).visible = disguised
	var mods := {}
	for aura in fx.sync_auras(root, c):
		for k in aura:
			mods[k] = aura[k]
	aura_mods[c] = mods
	_sync_echoes(root, body, bool(mods.get("echo", false)) and not _is_down(c))
	var tint := Color.WHITE
	if mods.has("tint"):
		var t: Array = mods["tint"]
		tint = Color(float(t[0]), float(t[1]), float(t[2]), float(t[3]))
	if c.has_effect("invisible"):
		tint = Color(1, 1, 1, 0.4)
	elif c.has_effect("obscure_vision"):
		tint = Color(0.7, 0.7, 0.85, 0.75)
	body.modulate = tint
	shadow.visible = (not disguised or mask != "") and not down
	ring.visible = mode == Mode.TACTICAL and not disguised and not down
	var current := phase == Phase.COMBAT and c == battle.current()
	ring.modulate = Pal.BRASS4 if current else (Pal.BLUE2 if c.side == "party" else Pal.VEL4)
	if down and not root.has_node("Blood"):
		var blood := _flat_sprite(Sprites.blood(), "Blood", 3)
		blood.position = Vector3(0.1, 0.025, 0.1)
		if c.id == "cloaker":
			blood.modulate = Color(0.35, 0.3, 0.4)
			blood.scale = Vector3(2, 2, 2)
		root.add_child(blood)
	root.visible = not (mode == Mode.FIRST_PERSON and c == _eye_owner() and phase != Phase.EXPLORE)
	# In first person, anyone in a square next to the eye would fill the frame
	# with a few huge pixels; leave them out of the shot.
	if mode == Mode.FIRST_PERSON and phase != Phase.EXPLORE and Vector2(root.position.x - fp_pos.x, root.position.z - fp_pos.z).length() < SQ * 1.6:
		root.visible = false
	if mode == Mode.FIRST_PERSON and phase == Phase.EXPLORE and c.side == "party":
		root.visible = false
	_place_body(c)


func _sync_all() -> void:
	for k in tokens:
		var c: Creature = k
		(tokens[c] as Node3D).position = _center_of(c)
		_sync_token(c)


# --- Grid and highlights ---------------------------------------------------------

func _line(im: ImmediateMesh, a: Vector3, b: Vector3) -> void:
	im.surface_add_vertex(a)
	im.surface_add_vertex(b)


func _build_grid() -> void:
	var im := ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(Pal.INK, 0.55)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.no_depth_test = true
	m.render_priority = 1
	im.surface_begin(Mesh.PRIMITIVE_LINES, m)
	for r in rows:
		for col in cols:
			var sq := Vector2i(col, r)
			if battle.blocked.has(sq):
				continue
			var y := _floor_y(sq) + 0.03
			var x0 := col * SQ
			var z0 := r * SQ
			_line(im, Vector3(x0, y, z0), Vector3(x0 + SQ, y, z0))
			_line(im, Vector3(x0, y, z0), Vector3(x0, y, z0 + SQ))
	im.surface_end()
	grid_lines = MeshInstance3D.new()
	grid_lines.mesh = im
	grid_lines.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(grid_lines)


func _build_overlay_mesh() -> void:
	overlay = MeshInstance3D.new()
	overlay.mesh = ImmediateMesh.new()
	overlay_mat = StandardMaterial3D.new()
	overlay_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	overlay_mat.vertex_color_use_as_albedo = true
	overlay_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	overlay_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	overlay_mat.no_depth_test = true
	overlay_mat.render_priority = 2
	overlay.material_override = overlay_mat
	overlay.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(overlay)


func _quad(im: ImmediateMesh, sq: Vector2i, color: Color, inset: float = 0.08) -> void:
	var y := _floor_y(sq) + 0.06
	var a := Vector3(sq.x * SQ + inset, y, sq.y * SQ + inset)
	var b := Vector3((sq.x + 1) * SQ - inset, y, sq.y * SQ + inset)
	var c := Vector3((sq.x + 1) * SQ - inset, y, (sq.y + 1) * SQ - inset)
	var d := Vector3(sq.x * SQ + inset, y, (sq.y + 1) * SQ - inset)
	for v in [a, b, c, a, c, d]:
		im.surface_set_color(color)
		im.surface_add_vertex(v)


func _refresh_overlay() -> void:
	var im: ImmediateMesh = overlay.mesh
	im.clear_surfaces()
	var c := battle.current()
	var shown := mode == Mode.TACTICAL or (mode == Mode.FIRST_PERSON and not classic)
	var active := phase == Phase.COMBAT and shown and c != null and _player_controls(c) and not busy
	var squares: Array = []
	if phase == Phase.EXPLORE and shown and not autoplay:
		# Where a click would walk the company, and the way there.
		var goal: Vector2i = walk_path.back() if not walk_path.is_empty() else hover_sq
		if _walkable(goal):
			for p in _find_path(_camera_square(), goal):
				squares.append([p, Color(Pal.BONE, 0.16)])
			squares.append([goal, Color(Pal.BRASS3, 0.4)])
	if phase == Phase.COMBAT and shown and battle.round_num % 3 == 2:
		# The ground the next curse will fall on.
		for y in rows:
			for x in cols:
				var marked := Vector2i(x, y)
				if not battle.blocked.has(marked) and battle.ward_danger(marked):
					squares.append([marked, Color(ward_color, 0.26)])
	if active:
		if not targeting.is_empty():
			for sq in _target_preview_squares():
				squares.append([sq, Color(Pal.FIRE2, 0.5)])
		else:
			for key in move_opts:
				var step := bool(move_opts[key].get("step", false))
				squares.append([key, Color(Pal.GREEN3, 0.42) if step else Color(Pal.BLUE2, 0.3)])
			if move_opts.has(hover_sq):
				for p in move_opts[hover_sq]["path"]:
					squares.append([p, Color(Pal.BONE, 0.4)])
		for sq in Grid.squares_of(c):
			squares.append([sq, Color(Pal.BRASS3, 0.45)])
	if phase == Phase.COMBAT and shown and battle.in_bounds(hover_sq):
		squares.append([hover_sq, Color(Pal.BONE, 0.25)])
	if squares.is_empty():
		return
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	for entry in squares:
		_quad(im, entry[0], entry[1])
	im.surface_end()


func _flash(squares: Array[Vector2i], color: Color, seconds: float, light_color: Color = Color.BLACK) -> void:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3.ZERO
	for sq in squares:
		_quad(im, sq, color, 0.0)
		center += _sq_center(sq, 1.0)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	var mat := overlay_mat.duplicate() as StandardMaterial3D
	mi.material_override = mat
	add_child(mi)
	var tw := create_tween()
	tw.parallel().tween_property(mat, "albedo_color:a", 0.0, seconds / anim_speed).set_ease(Tween.EASE_IN)
	if light_color != Color.BLACK and not squares.is_empty():
		var flash := OmniLight3D.new()
		flash.light_color = light_color
		flash.light_energy = 9.0
		flash.omni_range = 10.0
		flash.position = center / squares.size()
		add_child(flash)
		tw.parallel().tween_property(flash, "light_energy", 0.0, seconds / anim_speed)
		tw.parallel().tween_callback(flash.queue_free).set_delay(seconds / anim_speed)
	tw.parallel().tween_interval(seconds / anim_speed)
	await tw.finished
	mi.queue_free()


func _is_explored(sq: Vector2i) -> bool:
	return explored.has(sq)


func _update_explored() -> void:
	var centers: Array[Vector2i] = []
	if phase == Phase.EXPLORE:
		centers.append(_camera_square())
	for h in party:
		if h.hp > -10:
			centers.append(h.position)
	for ctr in centers:
		for y in range(ctr.y - EXPLORE_RADIUS, ctr.y + EXPLORE_RADIUS + 1):
			for x in range(ctr.x - EXPLORE_RADIUS, ctr.x + EXPLORE_RADIUS + 1):
				var sq := Vector2i(x, y)
				if battle.in_bounds(sq) and Grid.distance_squares(ctr, sq) <= EXPLORE_RADIUS:
					explored[sq] = true


# --- Cameras and views -------------------------------------------------------------

func _build_cameras() -> void:
	cam_fp = Camera3D.new()
	cam_fp.fov = 70.0
	cam_fp.near = 0.05
	cam_fp.far = 80.0
	world_host.add_child(cam_fp)
	var lantern := OmniLight3D.new()
	lantern.light_color = Color(1.0, 0.72, 0.45)
	lantern.light_energy = 1.1
	lantern.omni_range = 8.0
	lantern.position = Vector3(0.3, -0.3, 0.2)
	cam_fp.add_child(lantern)
	var start: Array = enc["explore_start"]
	fp_pos = Vector3((int(start[0]) + 1.0) * SQ, EYE_H, (int(start[1]) + 0.5) * SQ)
	cam_tac = Camera3D.new()
	cam_tac.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam_tac.size = VIEW.y * PIX
	cam_tac.far = 300.0
	world_host.add_child(cam_tac)
	# The board sits in the middle of the world's frame (see _apply_arrange).
	_place_tac_camera()
	_place_fp_projection()


func _set_mode(m: Mode) -> void:
	if screens and m == Mode.MAP:
		# The map is always up on the stats screen.
		m = Mode.TACTICAL
	mode = m
	cam_fp.current = m == Mode.FIRST_PERSON
	cam_tac.current = m != Mode.FIRST_PERSON
	tall_root.visible = m == Mode.FIRST_PERSON
	grid_lines.visible = m == Mode.TACTICAL
	# In first person the squares you can move to lie on the floor, hidden by walls.
	overlay.visible = m == Mode.TACTICAL or (m == Mode.FIRST_PERSON and not classic)
	overlay_mat.no_depth_test = m != Mode.FIRST_PERSON
	env.volumetric_fog_enabled = m == Mode.FIRST_PERSON
	if not _has_volumetric_fog():
		env.fog_enabled = m == Mode.FIRST_PERSON
	if atmosphere != null:
		atmosphere.set_eyes(m == Mode.FIRST_PERSON)
	if post_material != null:
		post_material.set_shader_parameter("cinematic", 1.0 if cinematic and m == Mode.FIRST_PERSON else 0.0)
	if m == Mode.FIRST_PERSON and phase != Phase.EXPLORE:
		_fp_from_hero()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	dragging = false
	press_button = 0
	spells_open = false
	_update_explored()
	_sync_all()
	_refresh_overlay()
	_update_hud()


func _eye_owner() -> Creature:
	return eye_owner if eye_owner != null else party[0]


## In a fight, first person looks out of the acting hero's eyes toward the nearest foe.
func _fp_from_hero() -> void:
	var cur := battle.current()
	if cur != null and cur.side == "party" and cur.hp >= 0:
		eye_owner = cur
	elif eye_owner == null or eye_owner.hp < 0:
		for h in party:
			if h.hp >= 0:
				eye_owner = h
				break
	var c := _eye_owner()
	fp_pos = _center_of(c) + Vector3(0, EYE_H, 0)
	var foes := battle.visible_enemies(c)
	if not foes.is_empty():
		var t: Creature = foes[0]
		for x in foes:
			var f: Creature = x
			# The biggest thing in the room holds the eye; then the nearest.
			if f.space_squares > t.space_squares:
				t = f
				continue
			if f.space_squares == t.space_squares and Grid.creature_distance_ft(c, f) < Grid.creature_distance_ft(c, t):
				t = f
		var d := _center_of(t) - fp_pos
		yaw = atan2(-d.x, -d.z)
		pitch = clampf(atan2(d.y + 1.0, Vector2(d.x, d.z).length()), -0.6, 0.4)


func _camera_square() -> Vector2i:
	return Vector2i(clampi(floori(fp_pos.x / SQ), 0, cols - 1), clampi(floori(fp_pos.z / SQ), 0, rows - 1))


# --- Input ---------------------------------------------------------------------------
# The mouse and the space bar play everything; the keys are shortcuts. Mouse
# events over the world arrive through world_input (a control under the panels,
# so buttons get their clicks first); over the map, through the map itself.

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key != null:
		_on_key(key)


func _on_key(key: InputEventKey) -> void:
	if not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			_set_mode(Mode.FIRST_PERSON)
		KEY_2:
			_set_mode(Mode.TACTICAL)
		KEY_3:
			_set_mode(Mode.MAP)
		KEY_M:
			_toggle_sound()
		KEY_H:
			_toggle_help()
		KEY_L:
			_toggle_arrange()
		KEY_ESCAPE:
			_cancel()
		KEY_SPACE:
			_primary()
		KEY_P:
			_cycle_power_attack()
		KEY_E:
			_use_omen()
		KEY_ENTER, KEY_KP_ENTER:
			if phase == Phase.EXPLORE:
				_start_combat()
			elif phase == Phase.OVER:
				_continue_campaign()
		KEY_R:
			if phase == Phase.OVER:
				_retry()
		KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)


## Space and the big button: walk on, end the turn, or go on after a fight.
func _primary() -> void:
	if show_help:
		_toggle_help()
		return
	match phase:
		Phase.EXPLORE:
			_walk_on()
		Phase.COMBAT:
			_on_end_turn()
		Phase.OVER:
			if Campaign.active and battle.outcome == "victory":
				_continue_campaign()
			else:
				_retry()


## Esc: closes or cancels whatever is open, newest first.
func _cancel() -> void:
	if show_help:
		show_help = false
	elif spells_open:
		spells_open = false
	elif not targeting.is_empty():
		targeting = ""
		msg_text = ""
		_refresh_overlay()
	elif not walk_path.is_empty():
		walk_path.clear()
	elif phase == Phase.OVER and Campaign.active:
		_to_title()
		return
	top_ctl.queue_redraw()
	_update_hud()


func _toggle_sound() -> void:
	sound.set_muted(not sound.muted)
	_message("Sound off." if sound.muted else "Sound on.")


func _toggle_help() -> void:
	show_help = not show_help
	top_ctl.queue_redraw()


func _retry() -> void:
	get_tree().reload_current_scene()


func _to_title() -> void:
	Campaign.screen = "title"
	Campaign.active = false
	get_tree().change_scene_to_file("res://scenes/title/title.tscn")


func _on_world_input(event: InputEvent) -> void:
	var mb := event as InputEventMouseButton
	if mb != null:
		_on_world_button(mb)
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		if press_button != 0 and not dragging and motion.position.distance_to(press_pos) > DRAG_START:
			dragging = true
			if pan_tween != null:
				pan_tween.kill()
		if dragging:
			_drag(motion)
		else:
			_update_hover(motion.position)
		return
	var gesture := event as InputEventPanGesture
	if gesture != null:
		if mode == Mode.TACTICAL:
			_set_pan(pan + gesture.delta * SQ * 0.4)
		elif mode == Mode.FIRST_PERSON:
			yaw -= gesture.delta.x * 0.05
			pitch = clampf(pitch - gesture.delta.y * 0.03, -1.3, 1.3)


func _on_world_button(mb: InputEventMouseButton) -> void:
	var wheel := {MOUSE_BUTTON_WHEEL_UP: Vector2(0, -1), MOUSE_BUTTON_WHEEL_DOWN: Vector2(0, 1),
		MOUSE_BUTTON_WHEEL_LEFT: Vector2(-1, 0), MOUSE_BUTTON_WHEEL_RIGHT: Vector2(1, 0)}
	if wheel.has(mb.button_index):
		if not mb.pressed:
			return
		var d: Vector2 = wheel[mb.button_index]
		if mb.shift_pressed:
			d = Vector2(d.y, d.x)
		if mode == Mode.TACTICAL:
			_set_pan(pan + d * SQ * 0.5 * clampf(mb.factor, 1.0, 3.0))
		elif mode == Mode.FIRST_PERSON:
			yaw -= d.x * 0.08
			pitch = clampf(pitch - d.y * 0.06, -1.3, 1.3)
		return
	if mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT:
		return
	if mb.pressed:
		if show_help:
			_toggle_help()
			return
		press_pos = mb.position
		press_button = mb.button_index
		dragging = false
		_update_hover(mb.position)
		return
	if mb.button_index != press_button:
		return
	var was_drag := dragging
	dragging = false
	press_button = 0
	_update_hover(mb.position)
	if not was_drag:
		_click_at(mb.button_index == MOUSE_BUTTON_RIGHT, mb.shift_pressed)


## A drag looks around in first person and slides the board.
func _drag(motion: InputEventMouseMotion) -> void:
	if mode == Mode.FIRST_PERSON:
		yaw -= motion.screen_relative.x * 0.004
		pitch = clampf(pitch - motion.screen_relative.y * 0.004, -1.3, 1.3)
	elif mode == Mode.TACTICAL:
		_set_pan(pan - Vector2(motion.relative.x, motion.relative.y / sin(deg_to_rad(TAC_PITCH))) * PIX)


## A click on the world or the map. Exploring, it walks the company there; in a
## fight it moves, attacks or aims, as the hovered square or creature says.
## A right-click is a ranged attack, or cancels a spell being aimed.
func _click_at(right: bool, shift: bool) -> void:
	if phase == Phase.EXPLORE:
		if not right and battle.in_bounds(hover_sq):
			_explore_click(hover_sq)
		return
	if right and not targeting.is_empty():
		targeting = ""
		msg_text = ""
		_refresh_overlay()
		_update_hud()
		return
	_on_click(shift, right)


func _map_square(p: Vector2) -> Vector2i:
	return Vector2i(((p - map_origin) / map_cell).floor())


func _on_map_input(event: InputEvent) -> void:
	var motion := event as InputEventMouseMotion
	if motion != null:
		var s := _map_square(motion.position)
		if s != map_hover:
			map_hover = s
			hover_sq = s if battle.in_bounds(s) else Vector2i(-1, -1)
			hover_corner = Vector2i(((motion.position - map_origin) / map_cell).round())
			_refresh_overlay()
			_update_tip()
			map_ctl.queue_redraw()
			side.queue_redraw()
		return
	var mb := event as InputEventMouseButton
	if mb == null or not mb.pressed or (mb.button_index != MOUSE_BUTTON_LEFT and mb.button_index != MOUSE_BUTTON_RIGHT):
		return
	if show_help:
		_toggle_help()
		return
	var sq := _map_square(mb.position)
	if not battle.in_bounds(sq):
		return
	hover_sq = sq
	hover_corner = Vector2i(((mb.position - map_origin) / map_cell).round())
	_click_at(mb.button_index == MOUSE_BUTTON_RIGHT, mb.shift_pressed)


func _cam() -> Camera3D:
	return cam_fp if mode == Mode.FIRST_PERSON else cam_tac


## The ray under a point of the world's frame. First person works it out from
## the field of view itself, since the frustum may be off centre.
func _ray(screen: Vector2) -> Array:
	if mode == Mode.FIRST_PERSON:
		var t := tan(deg_to_rad(_fp_fov()) / 2.0)
		var half := VIEW.y / 2.0
		var local := Vector3((screen.x - fp_axis_x) / half * t, (half - screen.y) / half * t, -1.0)
		return [cam_fp.global_position, (cam_fp.global_basis * local).normalized()]
	return [cam_tac.project_ray_origin(screen), cam_tac.project_ray_normal(screen)]


func _ground_point(screen: Vector2) -> Variant:
	if cam_tac == null:
		return null
	var r := _ray(screen)
	var from: Vector3 = r[0]
	var dir: Vector3 = r[1]
	var hit: Variant = Plane(Vector3.UP, STAGE_H).intersects_ray(from, dir)
	if hit != null:
		var v: Vector3 = hit
		if v.z >= 0.0 and _floor_y(Vector2i(floori(v.x / SQ), floori(v.z / SQ))) > 0.0:
			return hit
	return Plane(Vector3.UP, 0.0).intersects_ray(from, dir)


## In first person a click past a wall means the near side of it.
func _fp_reach(sq: Vector2i) -> Vector2i:
	var from := Vector2(fp_pos.x, fp_pos.z) / SQ
	var to := Vector2(sq) + Vector2(0.5, 0.5)
	var last := _camera_square()
	var n := maxi(1, ceili(from.distance_to(to) * 4.0))
	for i in range(1, n + 1):
		var p := from.lerp(to, float(i) / n)
		var s := Vector2i(floori(p.x), floori(p.y))
		if not battle.in_bounds(s) or battle.blocked.has(s):
			return last
		last = s
	return sq


## The creature whose figure is under the pointer in first person, nearest first.
func _fp_pick(screen: Vector2) -> Creature:
	var best: Creature = null
	var best_d := INF
	var eye := _eye_owner() if phase != Phase.EXPLORE else null
	for k in tokens:
		var c: Creature = k
		if c == eye or _is_down(c) or bool(c.memory.get("disguised", false)):
			continue
		if phase == Phase.EXPLORE and c.side == "party":
			continue
		var body: Sprite3D = (tokens[c] as Node3D).get_node("Body")
		if not body.is_visible_in_tree() or body.texture == null:
			continue
		var mid := body.global_position
		if cam_fp.is_position_behind(mid):
			continue
		var h := body.texture.get_height() * body.pixel_size * body.scale.y
		var w := body.texture.get_width() * body.pixel_size * body.scale.x
		var top := cam_fp.unproject_position(mid + Vector3(0, h / 2.0, 0))
		var bottom := cam_fp.unproject_position(mid - Vector3(0, h / 2.0, 0))
		var px_h := absf(bottom.y - top.y)
		var px_w := px_h * w / maxf(0.01, h)
		var r := Rect2(Vector2(top.x - px_w / 2.0, minf(top.y, bottom.y)), Vector2(px_w, px_h))
		if not r.has_point(screen):
			continue
		if _fp_reach(c.position) != c.position and Grid.distance_squares(_camera_square(), c.position) > 1:
			continue
		var d := mid.distance_to(cam_fp.global_position)
		if d < best_d:
			best_d = d
			best = c
	return best


## screen is in the world's render pixels, the same units as the HUD.
func _update_hover(screen: Vector2) -> void:
	mouse_pos = screen
	var sq := Vector2i(-1, -1)
	var corner := Vector2i(-1, -1)
	if game_rect.has_point(screen) and mode != Mode.MAP:
		var picked: Creature = _fp_pick(screen) if mode == Mode.FIRST_PERSON and not classic else null
		var lectern := _lectern_at(screen)
		if lectern >= 0:
			sq = Omens.square(blessings[lectern])
			corner = sq
		elif picked != null:
			sq = picked.position
			corner = picked.position
		else:
			var p: Variant = _ground_point(screen)
			if p != null:
				var v: Vector3 = p
				sq = Vector2i(floori(v.x / SQ), floori(v.z / SQ))
				corner = Vector2i(roundi(v.x / SQ), roundi(v.z / SQ))
				if mode == Mode.FIRST_PERSON and battle.in_bounds(sq):
					sq = _fp_reach(sq)
	if sq != hover_sq or corner != hover_corner:
		hover_sq = sq
		hover_corner = corner
		_refresh_overlay()
		if side != null:
			side.queue_redraw()
	_update_tip()


func _hovered_creature() -> Creature:
	if not battle.in_bounds(hover_sq):
		return null
	var o := battle.occupant(hover_sq)
	if o != null and bool(o.memory.get("disguised", false)):
		return null
	return o


func _player_controls(c: Creature) -> bool:
	return c != null and c.side == "party" and not autoplay and not c.is_panicked() and not c.cannot_act() and c.hp >= 0


func _on_click(single: bool, ranged: bool) -> void:
	if phase != Phase.COMBAT or busy:
		return
	var c := battle.current()
	if not _player_controls(c):
		return
	var t := _hovered_creature()
	if not targeting.is_empty():
		_try_cast(c, t)
		return
	if t != null and t.side != c.side:
		var use_ranged := ranged or battle.weapon_for(c, false).is_empty()
		if not battle.can_attack(c, t, use_ranged):
			_message("No clear shot at %s." % t.name if use_ranged else "%s is out of reach." % t.name)
			return
		if not battle.can_standard(c):
			_message("No attack left this turn.")
			return
		var full := battle.can_full_round(c) and not single
		_act(func() -> void: battle.attack(c, t, full, use_ranged))
		return
	if battle.wards.has(hover_sq) and battle.ward_near(c) == hover_sq and battle.can_silence(c):
		_use_omen()
		return
	if move_opts.has(hover_sq):
		var dest := hover_sq
		_act(func() -> void: battle.move_to(c, dest))


func _try_cast(c: Creature, t: Creature) -> void:
	var id := targeting
	var kind := battle.targeting_of(id)
	var ok := false
	match kind:
		"enemy", "ally":
			ok = t != null and battle.can_cast(c, id, t)
			if ok:
				_act(func() -> void: battle.cast(c, id, t))
		"burst":
			ok = battle.can_cast(c, id, null, hover_corner)
			if ok:
				var p := hover_corner
				_act(func() -> void: battle.cast(c, id, null, p))
		"cone", "line":
			ok = battle.can_cast(c, id, null, hover_sq)
			if ok:
				var p2 := hover_sq
				_act(func() -> void: battle.cast(c, id, null, p2))
	if ok:
		targeting = ""
		msg_text = ""
	else:
		_message("Not a valid target for %s." % String(battle.power(id)["name"]))
		sound.ui(String((fx_style.get("ui", {}) as Dictionary).get("invalid", "")))


func _target_preview_squares() -> Array[Vector2i]:
	var c := battle.current()
	var out: Array[Vector2i] = []
	if c == null or targeting.is_empty():
		return out
	match battle.targeting_of(targeting):
		"burst":
			if hover_corner.x >= 0:
				out = battle.power_area(c, targeting, hover_corner)
		"cone", "line":
			if battle.in_bounds(hover_sq):
				out = battle.power_area(c, targeting, hover_sq)
		_:
			var t := _hovered_creature()
			if t != null:
				out = Grid.squares_of(t)
	return out


func _on_spell_pressed(id: String) -> void:
	var c := battle.current()
	spells_open = false
	if busy or not _player_controls(c):
		return
	var kind := battle.targeting_of(id)
	if kind == "self" or kind == "party":
		_act(func() -> void: battle.cast(c, id))
		return
	targeting = id
	_message("%s: click a target. Right-click cancels." % String(battle.power(id)["name"]))
	_refresh_overlay()
	_update_hud()


func _on_end_turn() -> void:
	if phase != Phase.COMBAT or busy:
		return
	var c := battle.current()
	if not _player_controls(c):
		return
	targeting = ""
	spells_open = false
	_act(func() -> void: battle.end_turn())


func _cycle_power_attack() -> void:
	var c := battle.current()
	if c == null or not c.has_feat("power_attack") or not _player_controls(c):
		return
	var steps := [0, 2, 4, c.bab]
	var i := steps.find(c.power_attack)
	c.power_attack = int(steps[(i + 1) % steps.size()])
	_message("Power Attack: -%d to hit, +%d damage" % [c.power_attack, c.power_attack * 2])
	_update_hud()


# --- Turn driving and animation --------------------------------------------------------

## Runs one rules action, then plays its events.
func _act(action: Callable) -> void:
	busy = true
	_refresh_overlay()
	_update_hud()
	action.call()
	await _play_events()
	var c := battle.current()
	if c != null and _player_controls(c) and battle.outcome == "":
		var t: Dictionary = battle.turn
		if not bool(t["standard"]) and not bool(t["move"]) and (bool(t["moved"]) or bool(t["stepped"])):
			battle.end_turn()
			await _play_events()
	busy = false
	_after_change()


## The chapter's own ambience loop if it has one, else the house's.
func _ambience(when: String) -> String:
	var own: Dictionary = enc.get("ambience", {})
	return String(own.get(when, (fx_style.get("ambience", {}) as Dictionary).get(when, "")))


## What the player can do once the fight is over.
func _over_hint() -> String:
	if not Campaign.active:
		return "Space to play again"
	if battle.outcome == "victory":
		return "Space to go on"
	return "Space to try the chapter again, or Title"


## Victory in a campaign: carry the party's Sanity on and show what comes next.
func _continue_campaign() -> void:
	if not Campaign.active or battle.outcome != "victory":
		return
	var felled := 0
	for c in battle.creatures:
		if c.side != "party" and c.hp <= 0:
			felled += 1
	Campaign.finish_chapter(party, hero_id, dice, {"rounds": battle.round_num, "foes": felled})
	await _curtain_down()
	get_tree().change_scene_to_file("res://scenes/title/title.tscn")


func _after_change() -> void:
	if battle.outcome != "" and phase != Phase.OVER:
		phase = Phase.OVER
		var won := battle.outcome == "victory"
		sound.ambience("", 3.0)
		sound.play(String((fx_style.get("moments", {}) as Dictionary).get("victory" if won else "defeat", "")))
		var line := String(enc.get("victory_line", "The house falls silent.")) if won else String(enc.get("defeat_line", "The performance continues without you."))
		if won and battle.wards_enabled() and battle.wards.is_empty():
			line += "\n" + String(battle.ward_def["all_silent"])
		_show_banner("VICTORY" if won else "DEFEAT", line + ("" if trailer_mode else "\n\n" + _over_hint()), 0.0)
	var c := battle.current()
	if mode == Mode.FIRST_PERSON and phase != Phase.EXPLORE:
		_fp_from_hero()
	move_opts = battle.move_options(c) if c != null and _player_controls(c) and phase == Phase.COMBAT else {}
	_sync_ward_props()
	_update_explored()
	_sync_all()
	_refresh_overlay()
	_update_hud()


func _process(delta: float) -> void:
	time += delta
	if phase == Phase.EXPLORE:
		if not walk_path.is_empty():
			_walk_along(delta)
		elif mode == Mode.FIRST_PERSON:
			_walk(delta)
	if mode == Mode.FIRST_PERSON:
		cam_fp.position = fp_pos
		cam_fp.rotation = Vector3(pitch, yaw, 0.0)
	if shake > 0.0:
		shake -= delta
		var j := PIX * 2.0 if shake > 0.0 else 0.0
		cam_tac.h_offset = j * (1 if int(time * 40) % 2 == 0 else -1)
		cam_tac.v_offset = j * (1 if int(time * 30) % 2 == 0 else -1)
		cam_fp.h_offset = j * 0.6 * (1 if int(time * 40) % 2 == 0 else -1)
		cam_fp.v_offset = j * 0.6 * (1 if int(time * 30) % 2 == 0 else -1)
	for k in tokens:
		_place_body(k)
	if msg_time > 0.0:
		msg_time -= delta
		if msg_time <= 0.0:
			msg_text = ""
	for f in floaters:
		f["age"] = float(f["age"]) + delta * anim_speed
	floaters = floaters.filter(func(f: Dictionary) -> bool: return float(f["age"]) < 1.2)
	if phase == Phase.COMBAT and not busy and not showcase_mode and not trailer_mode and battle.outcome == "":
		var cur := battle.current()
		if cur != null and not _player_controls(cur):
			_run_ai()
	overlay_ctl.queue_redraw()
	top_ctl.queue_redraw()
	if band_ctl != null:
		band_ctl.queue_redraw()
	if portrait_ctl != null:
		portrait_ctl.queue_redraw()
	if mode == Mode.FIRST_PERSON:
		fp_ctl.queue_redraw()


func _walk(delta: float) -> void:
	var dir := Vector3.ZERO
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		dir.z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		dir.z += 1.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		dir.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		dir.x += 1.0
	if dir == Vector3.ZERO:
		return
	var speed := 3.0 * (0.5 if battle.difficult.has(_camera_square()) else 1.0)
	_walk_step(fp_pos + dir.normalized().rotated(Vector3.UP, yaw) * speed * delta)


## Walks the clicked path, a square at a time, turning to face the way.
func _walk_along(delta: float) -> void:
	var sq: Vector2i = walk_path[0]
	var goal := Vector3((sq.x + 0.5) * SQ, fp_pos.y, (sq.y + 0.5) * SQ)
	var to := goal - fp_pos
	to.y = 0.0
	var speed := 3.4 * (0.5 if battle.difficult.has(_camera_square()) else 1.0)
	var step := speed * delta
	var next := goal if to.length() <= step else fp_pos + to.normalized() * step
	if to.length() <= step:
		walk_path.pop_front()
		_refresh_overlay()
		if walk_path.is_empty() and blessing_goal >= 0:
			_take_blessing(blessing_goal)
	if to.length() > 0.05 and not dragging:
		yaw = lerp_angle(yaw, atan2(-to.x, -to.z), clampf(delta * 4.0, 0.0, 1.0))
	_walk_step(next)


## The open squares from the leader's square to want, nearest way first
## (diagonals only past open corners); empty if there is no way.
func _find_path(from: Vector2i, want: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var came := {from: from}
	var queue: Array[Vector2i] = [from]
	var steps := [Vector2i(0, -1), Vector2i(-1, 0), Vector2i(1, 0), Vector2i(0, 1),
		Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
	while not queue.is_empty():
		var at: Vector2i = queue.pop_front()
		if at == want:
			var p := want
			while p != from:
				out.push_front(p)
				p = came[p]
			return out
		for d in steps:
			var n: Vector2i = at + d
			if came.has(n) or not _walkable(n):
				continue
			if d.x != 0 and d.y != 0 and (not _walkable(Vector2i(at.x + d.x, at.y)) or not _walkable(Vector2i(at.x, at.y + d.y))):
				continue
			came[n] = at
			queue.append(n)
	return out


func _walkable(sq: Vector2i) -> bool:
	return battle.in_bounds(sq) and not battle.blocked.has(sq) and sq.y >= stage_rows


## Walk to a square, or the nearest open square to it.
func _walk_to(want: Vector2i) -> void:
	if phase != Phase.EXPLORE or Campaign.attract:
		return
	blessing_goal = -1
	var target := want
	if not _walkable(target):
		var best_d := 99
		for y in range(want.y - 2, want.y + 3):
			for x in range(want.x - 2, want.x + 3):
				var q := Vector2i(x, y)
				if _walkable(q) and Grid.distance_squares(q, want) < best_d:
					best_d = Grid.distance_squares(q, want)
					target = q
	var path := _find_path(_camera_square(), target)
	if path.is_empty() and target != _camera_square():
		_message("No way through to there.")
		return
	walk_path = path
	_refresh_overlay()


## Space while exploring: on toward the fight, by the nearest way to the
## row where it starts.
func _walk_on() -> void:
	if phase != Phase.EXPLORE:
		return
	var from := _camera_square()
	var trigger := int(enc["trigger_row"])
	var best := Vector2i(-1, -1)
	var best_len := 1 << 20
	for x in cols:
		var sq := Vector2i(x, trigger)
		if not _walkable(sq):
			continue
		var path := _find_path(from, sq)
		var length := path.size() + absi(x - from.x)
		if not path.is_empty() and length < best_len:
			best_len = length
			best = sq
	if best.x < 0:
		_start_combat()
		return
	_walk_to(best)


func _walk_step(next: Vector3) -> void:
	next.x = clampf(next.x, 0.4, width_m - 0.4)
	next.z = clampf(next.z, stage_m + 0.4, depth_m - 0.4)
	var sq := Vector2i(floori(next.x / SQ), floori(next.z / SQ))
	if not battle.blocked.has(sq):
		fp_pos = next
	else:
		# Slide along a wall rather than stopping dead.
		for slide in [Vector3(next.x, next.y, fp_pos.z), Vector3(fp_pos.x, next.y, next.z)]:
			var s2 := Vector2i(floori(slide.x / SQ), floori(slide.z / SQ))
			if not battle.blocked.has(s2):
				fp_pos = slide
				break
	fp_pos.y = _floor_y(_camera_square()) + EYE_H + 0.03 * sin(time * 9.0)
	var lead := _camera_square()
	var formation: Array = enc["formation"]
	for i in party.size():
		var off: Array = formation[i]
		party[i].position = Vector2i(clampi(lead.x + int(off[0]), 0, cols - 1), clampi(lead.y + int(off[1]), 0, rows - 1))
		(tokens[party[i]] as Node3D).position = _center_of(party[i])
	_update_explored()
	if banner_ctl.modulate.a > 0.0 and phase == Phase.EXPLORE and lead.y < int(enc["explore_start"][1]) - 1:
		_hide_banner()
	if lead.y <= int(enc["trigger_row"]):
		_start_combat()


func _start_combat() -> void:
	if phase != Phase.EXPLORE:
		return
	phase = Phase.COMBAT
	walk_path.clear()
	var lead := _camera_square()
	var formation: Array = enc["formation"]
	var taken: Array[Vector2i] = []
	for i in party.size():
		var off: Array = formation[i]
		var want := lead + Vector2i(int(off[0]), int(off[1]))
		party[i].position = _free_square_near(party[i], want, taken)
		taken.append(party[i].position)
	if blessing_taken >= 0:
		Omens.bless(party, blessings[blessing_taken])
	_show_banner(String(enc.get("combat_banner", "THE AUDIENCE STANDS")), "", 2.5)
	sound.play(String((fx_style.get("moments", {}) as Dictionary).get("combat", "")))
	sound.ambience(_ambience("combat"), 1.5)
	battle.begin()
	_set_mode(Mode.TACTICAL)
	busy = true
	await _play_events()
	busy = false
	_after_change()


func _free_square_near(c: Creature, want: Vector2i, taken: Array[Vector2i]) -> Vector2i:
	for radius in range(0, 6):
		for y in range(want.y - radius, want.y + radius + 1):
			for x in range(want.x - radius, want.x + radius + 1):
				var sq := Vector2i(x, y)
				if Grid.distance_squares(sq, want) != radius or taken.has(sq):
					continue
				var o := battle.occupant(sq, c) if battle.in_bounds(sq) else null
				if battle.in_bounds(sq) and not battle.blocked.has(sq) and (o == null or o.side == "party") and sq.y >= stage_rows:
					return sq
	return want


func _run_ai() -> void:
	busy = true
	_update_hud()
	await _pause(0.25)
	if battle.outcome == "":
		battle.run_ai_turn()
	await _play_events()
	busy = false
	_after_change()


func _play_events() -> void:
	while ev_index < battle.events.size():
		var e: Dictionary = battle.events[ev_index]
		ev_index += 1
		_caption(e)
		if String(e["type"]) == "turn":
			_follow(e.get("who"))
		for step in fx_plan.plan(e):
			await _do_step(step)
		_update_hud()
	_sync_all()


## Plays one presentation step from FxPlan (see data/FX.md for the step kinds).
func _do_step(step: Dictionary) -> void:
	var who: Creature = step.get("who")
	match String(step["do"]):
		"ui":
			sound.ui(String(step["cue"]))
		"sound":
			var at: Variant = _chest(who) if who != null else (_middle(step["squares"]) if step.has("squares") else null)
			var cue := String(step["cue"])
			if float(step.get("delay", 0.0)) > 0.0:
				get_tree().create_timer(float(step["delay"]) / anim_speed).timeout.connect(func() -> void: sound.play(cue, at))
			else:
				sound.play(cue, at)
		"walk":
			await _anim_walk(who, step["path"], String(step["cue"]))
		"rune":
			fx.rune((tokens[who] as Node3D).position, String(step["element"]))
		"projectile":
			var from: Creature = step["from"]
			var to: Vector3 = _chest(step["to"]) if step.has("to") else _middle(step["to_squares"]) + Vector3(0, 0.6, 0)
			await fx.projectiles(_chest(from), to, String(step["style"]), String(step["element"]), int(step.get("count", 1)), bool(step.get("miss", false)))
		"beam":
			var to_c: Creature = step["to"]
			var aim := _chest(to_c)
			if not bool(step.get("hit", true)):
				aim += Vector3(0.7, 0.3, 0.4)
			await fx.beam(_chest(step["from"]), aim, String(step["element"]))
		"area":
			var squares: Array[Vector2i] = []
			squares.assign(step["squares"])
			var el := String(step["element"])
			var es := fx.element(el)
			_flash(squares, Color(fx.color(String(es.get("color", "PURP3"))), 0.22), 1.1, Color.BLACK)
			var centers: Array[Vector3] = []
			for sq in squares:
				centers.append(_sq_center(sq, 0.0))
			await fx.area(String(step["style"]), centers, _chest(step["from"]), el, String(step["particles"]))
		"lunge":
			await _lunge(who, step["target"])
		"swing":
			var t: Creature = step["target"]
			var a_pos := _chest(who)
			var t_pos := _chest(t)
			fx.swing(a_pos.lerp(t_pos, 0.7), t_pos.x >= a_pos.x, fx.color("BONE"))
		"impact":
			var src: Creature = step.get("from")
			fx.impact(_chest(who), fx.color(String(step["color"])), String(step["particles"]), _chest(src) if src != null else null, bool(step.get("big", false)))
		"flash_body":
			var body: Sprite3D = (tokens[who] as Node3D).get_node("Body")
			var back := body.modulate
			var flash := create_tween()
			flash.tween_property(body, "modulate", Color(2.0, 0.6, 0.6), 0.05 / anim_speed)
			flash.tween_property(body, "modulate", back, 0.15 / anim_speed)
		"text":
			_float_text(who, String(step["text"]), fx.color(String(step["color"]), Pal.BONE))
		"shake":
			shake = maxf(shake, float(step["amount"]))
		"wait":
			await _pause(float(step["seconds"]))
		"fall":
			var root: Node3D = tokens[who]
			await fx.fall(root.get_node("Body"), root.position)
			_sync_token(who)
		"reveal":
			var root2: Node3D = tokens[who]
			fx.particles(root2.position + Vector3(0, 2.4, 0), "smoke", Pal.SHADOW, Pal.DUSK, {"scale": 2.5, "box": Vector3(1.2, 1.2, 0.3)})
			_sync_token(who)
			_show_banner("", String(enc["reveal"].get("text", "")), 3.0)
			if who.id == "king_in_yellow":
				# The one time the reserved yellow floods the board.
				var all_sq: Array[Vector2i] = []
				for y in rows:
					for x in cols:
						if not battle.blocked.has(Vector2i(x, y)):
							all_sq.append(Vector2i(x, y))
				shake = maxf(shake, 0.9)
				_flash(all_sq, Color(Pal.KING2, 0.42), 2.2, Pal.KING3)
			await _pause(1.2)
		"sync":
			_sync_token(who)


## Mirror images: two faint copies of the body that drift side to side.
func _sync_echoes(root: Node3D, body: Sprite3D, on: bool) -> void:
	for i in 2:
		var echo := root.get_node_or_null("Echo%d" % i) as Sprite3D
		if on and echo == null:
			echo = body.duplicate() as Sprite3D
			echo.name = "Echo%d" % i
			echo.modulate = Color(0.75, 0.7, 1.0, 0.38)
			root.add_child(echo)
		elif not on and echo != null:
			echo.queue_free()


## A creature's chest in the world, where effects meet it.
func _chest(c: Creature) -> Vector3:
	var root: Node3D = tokens[c]
	var body: Sprite3D = root.get_node("Body")
	return root.position + Vector3(0, body.position.y, 0)


func _middle(squares: Array) -> Vector3:
	var m := Vector3.ZERO
	for sq in squares:
		m += _sq_center(sq, 0.0)
	return m / maxi(1, squares.size())


func _pause(seconds: float) -> void:
	var tw := create_tween()
	tw.tween_interval(seconds / anim_speed)
	await tw.finished


## Square by square, with a hop and a footfall (or a wingbeat) on each.
func _anim_walk(c: Creature, path: Array, cue: String) -> void:
	var root: Node3D = tokens[c]
	if path.is_empty():
		return
	var flying := c.fly_ft > 0
	for i in path.size():
		var tw := create_tween().set_parallel(true)
		tw.tween_property(root, "position", _center_at(c, path[i]), 0.12 / anim_speed)
		if not flying:
			tw.tween_method(func(u: float) -> void: hop[c] = sin(u * PI) * PIX * 3.0, 0.0, 1.0, 0.12 / anim_speed)
		if not flying or i % 2 == 0:
			sound.play(cue, root.position, -3.0 if flying else 0.0)
		await tw.finished
	hop[c] = 0.0


func _lunge(a: Creature, t: Creature) -> void:
	var root: Node3D = tokens[a]
	var home := root.position
	var toward := (_center_of(t) - home).normalized() * 0.4
	var tw := create_tween()
	tw.tween_property(root, "position", home + toward, 0.07 / anim_speed)
	tw.tween_property(root, "position", home, 0.12 / anim_speed)
	await tw.finished


func _float_text(c: Creature, text: String, color: Color) -> void:
	var root: Node3D = tokens[c]
	floaters.append({"world": root.position + Vector3(0, 2.6, 0), "text": text, "color": color, "age": 0.0})


# --- HUD --------------------------------------------------------------------------------

func _build_post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	world_host.add_child(layer)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.position = Vector2.ZERO
	rect.size = VIEW
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/post.gdshader")
	mat.set_shader_parameter("palette", Pal.all())
	mat.set_shader_parameter("palette_size", Pal.all().size())
	mat.set_shader_parameter("cinematic", 1.0 if cinematic else 0.0)
	post_material = mat
	rect.material = mat
	layer.add_child(rect)


func _install_cursor() -> void:
	var s := clampi(int(DisplayServer.window_get_size().y / RENDER.y), 1, 8)
	var img := Sprites.cursor()
	img.resize(img.get_width() * s, img.get_height() * s, Image.INTERPOLATE_NEAREST)
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(img), Input.CURSOR_ARROW, Vector2.ZERO)


func _style(kind: String) -> StyleBoxTexture:
	if styles.has(kind):
		return styles[kind]
	var sb := StyleBoxTexture.new()
	sb.texture = Sprites.frame(kind)
	sb.texture_margin_left = 4
	sb.texture_margin_right = 4
	sb.texture_margin_top = 4
	sb.texture_margin_bottom = 4
	sb.content_margin_left = 4
	sb.content_margin_right = 4
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	styles[kind] = sb
	return sb


## Buttons are sized by their largest state style, so every state is set here;
## any left to the default theme would make them grow.
func _theme() -> Theme:
	var t := Theme.new()
	t.default_font = font
	t.default_font_size = PixelFont.SIZE
	var states := {"normal": "button", "hover": "button_hover", "pressed": "button_pressed", "disabled": "button_disabled",
		"hover_pressed": "button_pressed", "normal_mirrored": "button", "hover_mirrored": "button_hover",
		"pressed_mirrored": "button_pressed", "disabled_mirrored": "button_disabled", "hover_pressed_mirrored": "button_pressed"}
	for state in states:
		t.set_stylebox(state, "Button", _style(String(states[state])))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_constant("h_separation", "Button", 0)
	t.set_constant("outline_size", "Button", 0)
	t.set_color("font_color", "Button", Pal.BONE)
	t.set_color("font_hover_color", "Button", Pal.BONE)
	t.set_color("font_pressed_color", "Button", Pal.BRASS4)
	t.set_color("font_hover_pressed_color", "Button", Pal.BRASS4)
	t.set_color("font_disabled_color", "Button", Pal.SLATE2)
	t.set_color("font_focus_color", "Button", Pal.BONE)
	return t


func _canvas(layer: CanvasLayer, rect: Rect2, draw_fn: Callable, filter: Control.MouseFilter) -> Control:
	var c := Control.new()
	c.position = rect.position
	c.size = rect.size
	c.mouse_filter = filter
	c.draw.connect(draw_fn)
	layer.add_child(c)
	return c


func _button(parent: Control, text: String, rect: Rect2, on_press: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(func() -> void: sound.ui(String((fx_style.get("ui", {}) as Dictionary).get("click", ""))))
	b.pressed.connect(on_press)
	# Size it once it is in the tree and has the pixel theme: sized earlier, it
	# measures with Godot's default 16-px font and never shrinks back.
	parent.add_child(b)
	b.position = rect.position
	b.size = rect.size
	return b


## Side panel layout, in render pixels from the panel's top-left.
const CARD_Y := 23.0
const CARD_H := 30.0
const ORDER_Y := 120.0
const ACTOR_Y := 158.0
const ACTOR_H := 84.0
const LOG_Y := 246.0


func _build_hud() -> void:
	var over := CanvasLayer.new()
	over.layer = 2
	world_host.add_child(over)
	overlay_ctl = _canvas(over, Rect2(Vector2.ZERO, VIEW), _draw_overlay, Control.MOUSE_FILTER_IGNORE)
	# Under every panel and button: the world's own clicks, drags and wheel.
	world_input = Control.new()
	world_input.size = VIEW
	world_input.mouse_filter = Control.MOUSE_FILTER_STOP
	world_input.gui_input.connect(_on_world_input)
	over.add_child(world_input)
	var theme := _theme()
	# The stats, in the main window.
	var hud := CanvasLayer.new()
	hud.layer = 3
	add_child(hud)
	var root := Control.new()
	root.theme = theme
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.size = RENDER
	hud.add_child(root)
	# The world's own HUD, in the world's window when there are two screens.
	var wroot := root
	if world_host != self:
		var whud := CanvasLayer.new()
		whud.layer = 3
		world_host.add_child(whud)
		wroot = Control.new()
		wroot.theme = theme
		wroot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wroot.size = VIEW
		whud.add_child(wroot)
	map_ctl = Control.new()
	map_ctl.size = Vector2(PANEL_X, VIEW.y)
	map_ctl.mouse_filter = Control.MOUSE_FILTER_STOP
	map_ctl.draw.connect(_draw_map)
	map_ctl.gui_input.connect(_on_map_input)
	(root if screens else wroot).add_child(map_ctl)
	fp_ctl = Control.new()
	fp_ctl.size = VIEW
	fp_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fp_ctl.draw.connect(_draw_fp)
	wroot.add_child(fp_ctl)
	side = Control.new()
	side.position = Vector2(PANEL_X, 0)
	side.size = Vector2(PANEL_W, RENDER.y)
	side.mouse_filter = Control.MOUSE_FILTER_STOP
	side.draw.connect(_draw_side)
	root.add_child(side)
	if portrait:
		portrait_ctl = Control.new()
		portrait_ctl.size = VIEW
		portrait_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		portrait_ctl.draw.connect(_draw_portrait)
		wroot.add_child(portrait_ctl)
	if screens:
		_build_bands(wroot)
	var labels := ["1 Eyes", "2 Board", "3 Map"]
	for i in 3:
		var m: Mode = [Mode.FIRST_PERSON, Mode.TACTICAL, Mode.MAP][i]
		tab_buttons.append(_button(side, labels[i], Rect2(4 + i * 76, 4, 72, 15), func() -> void: _set_mode(m)))
	var by := ACTOR_Y + ACTOR_H - 19
	spells_button = _button(side, "Spells", Rect2(9, by, 64, 15), func() -> void:
		spells_open = not spells_open
		_update_hud())
	power_button = _button(side, "Power 0", Rect2(9, by, 64, 15), _cycle_power_attack)
	end_button = _button(side, "End turn", Rect2(PANEL_W - 79, by, 70, 15), _on_end_turn)
	go_button = _button(side, "Walk on", Rect2(9, by, 80, 15), _primary)
	title_button = _button(side, "Title", Rect2(PANEL_W - 79, by, 70, 15), _to_title)
	for f in [_toggle_sound, _toggle_help, _toggle_arrange]:
		util_buttons.append(_button(side, "", Rect2(0, 0, 64, 15), f))
	spell_panel = Control.new()
	spell_panel.position = Vector2(3, LOG_Y)
	spell_panel.size = Vector2(PANEL_W - 6, RENDER.y - LOG_Y - 3)
	spell_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	spell_panel.draw.connect(func() -> void:
		spell_panel.draw_style_box(_style("active"), Rect2(Vector2.ZERO, spell_panel.size))
		_text(spell_panel, Vector2(7, 6), "Spells prepared", Pal.BRASS4)
		var note := "Click one" if _big_panel() else "Esc closes"
		_text(spell_panel, Vector2(spell_panel.size.x - 7 - PixelFont.width(note), 6), note, Pal.SLATE3))
	side.add_child(spell_panel)
	var top := CanvasLayer.new()
	top.layer = 4
	world_host.add_child(top)
	banner_ctl = _canvas(top, Rect2(Vector2.ZERO, VIEW), _draw_banner, Control.MOUSE_FILTER_IGNORE)
	top_ctl = _canvas(top, Rect2(Vector2.ZERO, VIEW), _draw_top, Control.MOUSE_FILTER_IGNORE)
	banner_ctl.modulate.a = 0.0


## Two screens: bands across the top and bottom of the world's tall window,
## with whose turn it is above and the view and turn buttons below.
func _build_bands(parent: Control) -> void:
	band_ctl = Control.new()
	band_ctl.size = VIEW
	band_ctl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band_ctl.draw.connect(_draw_bands)
	parent.add_child(band_ctl)
	var y := VIEW.y - BAND_H + 8
	band_buttons.append(_button(parent, "Eyes", Rect2(8, y, 60, 15), func() -> void: _set_mode(Mode.FIRST_PERSON)))
	band_buttons.append(_button(parent, "Board", Rect2(72, y, 60, 15), func() -> void: _set_mode(Mode.TACTICAL)))
	band_buttons.append(_button(parent, "Help", Rect2(136, y, 50, 15), _toggle_help))
	band_go = _button(parent, "End turn", Rect2(VIEW.x - 100, y, 92, 15), _primary)


func _rebuild_spell_buttons() -> void:
	for child in spell_panel.get_children():
		child.queue_free()
	var c := battle.current()
	if c == null:
		return
	var can := bool(battle.turn.get("standard", false))
	var i := 0
	for s in battle.spell_options(c):
		var nm := String(s["name"])
		nm = String(SHORT_SPELL.get(nm, nm))
		var label := "%s %d" % [nm, int(s["count"])]
		var sid := String(s["id"])
		var b := _button(spell_panel, label, Rect2(6 + (i % 2) * 108, 20 + (i / 2) * 17, 106, 15), func() -> void: _on_spell_pressed(sid))
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not can
		i += 1


## What Space (and the big button) will do now, or "" when it does nothing.
func _primary_label() -> String:
	var c := battle.current()
	match phase:
		Phase.EXPLORE:
			return "" if autoplay else "Walk on"
		Phase.COMBAT:
			return "End turn" if c != null and _player_controls(c) else ""
		Phase.OVER:
			if Campaign.active and battle.outcome == "victory":
				return "Go on"
			return "Try again" if Campaign.active else "Play again"
	return ""


func _update_hud() -> void:
	if side == null:
		return
	var c := battle.current()
	var mine := phase == Phase.COMBAT and c != null and _player_controls(c)
	var big := _big_panel()
	side.visible = not portrait and not (classic and mode == Mode.FIRST_PERSON)
	if portrait_ctl != null:
		portrait_ctl.visible = mode != Mode.FIRST_PERSON
	map_ctl.visible = screens or mode == Mode.MAP
	fp_ctl.visible = mode == Mode.FIRST_PERSON
	for i in tab_buttons.size():
		tab_buttons[i].disabled = i == int(mode)
	spells_button.visible = mine and c.caster_level > 0 and not big
	spells_button.disabled = busy or not bool(battle.turn.get("standard", false))
	power_button.visible = mine and c.has_feat("power_attack")
	power_button.text = "Power %d" % (c.power_attack if c != null else 0)
	power_button.disabled = busy
	end_button.visible = mine
	end_button.disabled = busy
	var go := _primary_label()
	go_button.visible = go != "" and phase != Phase.COMBAT and not classic
	go_button.text = go + " (Space)" if go != "" else ""
	title_button.visible = phase == Phase.OVER and Campaign.active and not classic
	var want_spells := (spells_open or big) and mine and not busy and c.caster_level > 0
	if want_spells and not spell_panel.visible:
		_rebuild_spell_buttons()
	spell_panel.visible = want_spells
	if band_ctl != null:
		band_go.text = go
		band_go.visible = go != ""
		band_go.disabled = busy
		band_buttons[0].disabled = mode == Mode.FIRST_PERSON
		band_buttons[1].disabled = mode == Mode.TACTICAL
		band_ctl.queue_redraw()
	side.queue_redraw()
	map_ctl.queue_redraw()
	fp_ctl.queue_redraw()


func _text(cv: CanvasItem, pos: Vector2, text: String, color: Color, scale_by: int = 1, shadow: bool = true) -> void:
	var t := PixelFont.clean(text)
	var f := font_big if scale_by >= 2 else font
	var size := PixelFont.SIZE * (2 if scale_by >= 2 else 1)
	var base := pos + Vector2(0, 7 * scale_by)
	if shadow:
		cv.draw_string(f, base + Vector2(1, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Pal.VOID)
	cv.draw_string(f, base, t, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func _text_c(cv: CanvasItem, center_top: Vector2, text: String, color: Color, scale_by: int = 1, shadow: bool = true) -> void:
	var w := PixelFont.width(text) * scale_by
	_text(cv, Vector2(roundf(center_top.x - w / 2.0), center_top.y), text, color, scale_by, shadow)


## Wrapped text; returns the height used.
func _wrap(cv: CanvasItem, pos: Vector2, text: String, width: float, color: Color, max_lines: int = -1) -> float:
	var t := PixelFont.clean(text)
	cv.draw_multiline_string(font, pos + Vector2(1, 8), t, HORIZONTAL_ALIGNMENT_LEFT, width, PixelFont.SIZE, max_lines, Pal.VOID)
	cv.draw_multiline_string(font, pos + Vector2(0, 7), t, HORIZONTAL_ALIGNMENT_LEFT, width, PixelFont.SIZE, max_lines, color)
	return _wrap_height(t, width)


func _wrap_height(text: String, width: float) -> float:
	return font.get_multiline_string_size(PixelFont.clean(text), HORIZONTAL_ALIGNMENT_LEFT, width, PixelFont.SIZE).y


func _bar(cv: CanvasItem, r: Rect2, frac: float, color: Color) -> void:
	cv.draw_rect(r.grow(1), Pal.VOID)
	cv.draw_rect(r, Pal.SHADOW)
	if frac > 0.0:
		var w := maxf(1.0, roundf(r.size.x * clampf(frac, 0.0, 1.0)))
		cv.draw_rect(Rect2(r.position, Vector2(w, r.size.y)), color)
		cv.draw_rect(Rect2(r.position, Vector2(w, 1)), color.lightened(0.25))


func _tags(c: Creature) -> String:
	var out: Array[String] = []
	for e in c.effects:
		var id := String(e["id"])
		if TAG.has(id):
			var tag := String(TAG[id])
			if id == "mirror_image":
				tag += " %d" % int(e.get("images", 0))
			out.append(tag)
	return " ".join(PackedStringArray(out))


func _draw_side() -> void:
	var cv := side
	var h := side.size.y
	var big := _big_panel()
	cv.draw_rect(Rect2(Vector2.ZERO, side.size), Pal.INK)
	if big:
		cv.draw_rect(Rect2(side.size.x - 2, 0, 1, h), Pal.VOID)
		cv.draw_rect(Rect2(side.size.x - 1, 0, 1, h), Pal.BRASS1)
	else:
		cv.draw_rect(Rect2(0, 0, 1, h), Pal.BRASS1)
		cv.draw_rect(Rect2(1, 0, 1, h), Pal.VOID)
	for i in party.size():
		_draw_card(cv, party[i], Rect2(3, CARD_Y + i * (CARD_H + 2), PANEL_W - 6, CARD_H))
	_draw_order(cv, Rect2(3, ORDER_Y, PANEL_W - 6, 36))
	_draw_actor(cv, Rect2(3, ACTOR_Y, PANEL_W - 6, ACTOR_H))
	if not big:
		_draw_log(cv, Rect2(3, LOG_Y, PANEL_W - 6, h - LOG_Y - 3 - (0.0 if classic else 20.0)))
		return
	if not spell_panel.visible:
		_draw_controls(cv, Rect2(3, LOG_Y, PANEL_W - 6, h - LOG_Y - 3))
	var bx := PANEL_W + 1.0
	var bw := side.size.x - bx - 5.0
	_draw_inspect(cv, Rect2(bx, CARD_Y, bw, 150))
	_draw_log(cv, Rect2(bx, CARD_Y + 154, bw, h - CARD_Y - 154 - 3))


## How badly a foe is hurt, in words: their numbers stay hidden.
static func _wound_word(c: Creature) -> String:
	if c.hp <= 0:
		return "Down"
	var f := float(c.hp) / maxf(1.0, c.hp_max)
	if f >= 1.0:
		return "Unhurt"
	if f > 0.7:
		return "Scratched"
	if f > 0.4:
		return "Hurt"
	if f > 0.15:
		return "Badly hurt"
	return "Near death"


## The stat block of whoever is under the pointer (in the world or on the
## map), else of whoever is acting; under it, what a click would do.
func _draw_inspect(cv: CanvasItem, r: Rect2) -> void:
	cv.draw_style_box(_style("panel"), r)
	var p := r.position + Vector2(6, 5)
	var w := r.size.x - 12
	var c := _hovered_creature()
	var label := "Under the pointer"
	if c == null and phase == Phase.COMBAT:
		c = battle.current()
		label = "Acting now"
	_text(cv, Vector2(r.end.x - 6 - PixelFont.width(label), p.y), label, Pal.SLATE2)
	if c == null:
		_text(cv, p, "Look", Pal.BRASS3)
		_wrap(cv, p + Vector2(0, 16), "Point at anyone, in the world or on the map, to see them here.", w, Pal.SLATE3)
		return
	var hero := String(c.memory.get("true_side", c.side)) == "party"
	_text(cv, p, c.name, Pal.BRASS4)
	var sub := "%s %s %d" % [c.race_id.capitalize(), c.class_id.capitalize(), c.level] if hero else "%s %s" % [c.size.capitalize(), c.creature_type.replace("_", " ")]
	_text(cv, p + Vector2(0, 11), sub, Pal.SLATE3)
	var y := p.y + 25
	if hero or c.side == "party":
		_text(cv, Vector2(p.x, y), "HP %d/%d   AC %d   touch %d   flat %d" % [c.hp, c.hp_max, c.ac(), c.touch_ac(), c.flat_footed_ac()], Pal.BONE)
		y += 11
		_text(cv, Vector2(p.x, y), "Fort %+d   Ref %+d   Will %+d   Speed %d ft" % [c.save_total("fort"), c.save_total("ref"), c.save_total("will"), c.speed_now()], Pal.MIST)
		y += 11
		for ranged in [false, true]:
			var wpn := battle.weapon_for(c, ranged)
			if wpn.is_empty() or (ranged and wpn == battle.weapon_for(c, false)):
				continue
			var bonuses: Array[String] = []
			for i in c.iterative_count():
				bonuses.append("%+d" % c.attack_bonus(wpn, {"attack_index": i}))
			_text(cv, Vector2(p.x, y), "%s %s   %s%+d" % [String(wpn.get("name", "-")), "/".join(PackedStringArray(bonuses)), c.damage_dice(wpn), c.damage_bonus(wpn)], Pal.BONE)
			y += 11
		if c.sanity != null:
			_text(cv, Vector2(p.x, y), "Sanity %d of %d" % [c.sanity.current, c.sanity.maximum], Pal.TEAL2)
			y += 11
	else:
		_text(cv, Vector2(p.x, y), _wound_word(c), Pal.VEL4 if c.hp < c.hp_max else Pal.BONE)
		y += 11
		var wpn2 := battle.weapon_for(c, false)
		if wpn2.is_empty():
			wpn2 = battle.weapon_for(c, true)
		if not wpn2.is_empty():
			_text(cv, Vector2(p.x, y), "Fights with: %s" % String(wpn2.get("name", "-")), Pal.MIST)
			y += 11
	var tags := _tags(c)
	if tags != "":
		_text(cv, Vector2(p.x, y), tags, Pal.BLUE3)
		y += 11
	if tip_text != "" and label == "Under the pointer":
		var lines := tip_text.split("\n")
		var start := 1 if _hovered_creature() != null else 0
		for i in range(start, lines.size()):
			if y > r.end.y - 14:
				break
			_text(cv, Vector2(p.x, y), lines[i], Pal.FIRE3)
			y += 11


## What the mouse and Space do right now.
func _draw_controls(cv: CanvasItem, r: Rect2) -> void:
	cv.draw_style_box(_style("panel"), r)
	_text(cv, r.position + Vector2(6, 5), "Mouse and Space", Pal.BRASS3)
	var lines: Array[String] = []
	match phase:
		Phase.EXPLORE:
			lines = ["Click the floor to walk there: in the eyes, on the board or on the map.",
				"Space walks on toward the fight.",
				"Drag in the eyes to look around.",
				"Drag the board, or roll the wheel, to slide it."]
		Phase.COMBAT:
			lines = ["Your turn: click a blue square to move, a green one for a 5-ft step (it never provokes).",
				"Click a foe to attack it: a full attack if you have not moved.",
				"Right-click a foe for a ranged attack.",
				"Spells: click one, then its target. Right-click cancels.",
				"Space ends the turn."]
		Phase.OVER:
			lines = ["Space, or the button above, goes on.", "Title goes back to the title."]
	var y := r.position.y + 20
	for l in lines:
		if y > r.end.y - 12:
			break
		y += _wrap(cv, Vector2(r.position.x + 6, y), l, r.size.x - 12, Pal.MIST) + 4


## Two screens: the world window's top band (whose turn, what is happening,
## the company's hit points) and bottom band (buttons and the hint).
func _draw_bands() -> void:
	var cv := band_ctl
	var top := Rect2(0, 0, VIEW.x, BAND_H)
	var bottom := Rect2(0, VIEW.y - BAND_H, VIEW.x, BAND_H)
	var alpha := 0.82 if mode == Mode.FIRST_PERSON else 0.94
	cv.draw_rect(top, Color(Pal.INK, alpha))
	cv.draw_rect(Rect2(0, top.end.y - 1, VIEW.x, 1), Pal.BRASS1)
	cv.draw_rect(bottom, Color(Pal.INK, alpha))
	cv.draw_rect(Rect2(0, bottom.position.y, VIEW.x, 1), Pal.BRASS1)
	var mid := VIEW.x / 2.0
	_text_c(cv, Vector2(mid, 7), String(enc.get("name", "The House")).to_upper(), Pal.BRASS4, 2)
	var cur := battle.current()
	var line := "Exploring"
	if phase == Phase.COMBAT and cur != null:
		line = "Round %d    %s" % [battle.round_num, cur.name]
	elif phase == Phase.OVER:
		line = "Victory" if battle.outcome == "victory" else "Defeat"
	_text_c(cv, Vector2(mid, 32), line, Pal.BLUE3 if cur != null and cur.side == "party" and phase == Phase.COMBAT else Pal.MIST)
	if phase == Phase.COMBAT and cur != null and _player_controls(cur) and not busy:
		var t: Dictionary = battle.turn
		var labels := ["Action", "Move", "5-ft step"]
		var lit := [bool(t["standard"]), bool(t["move"]), not bool(t["moved"]) and not bool(t["stepped"])]
		var total := 0.0
		for l in labels:
			total += PixelFont.width(l) + 13
		var x := roundf(mid - total / 2.0)
		for i in labels.size():
			x += _pip(cv, Vector2(x, 46), labels[i], lit[i])
	elif caption_what != "" and phase == Phase.COMBAT:
		_text_c(cv, Vector2(mid, 48), caption_what, caption_color)
	var hp_parts: Array[String] = []
	for h in party:
		hp_parts.append("%s %d/%d" % [h.name.trim_prefix("The "), h.hp, h.hp_max])
	_text_c(cv, Vector2(mid, 66), "    ".join(PackedStringArray(hp_parts)), Pal.SLATE3)
	var hint := _hint()
	_wrap(cv, Vector2(10, bottom.position.y + 30), hint, VIEW.x - 20, Pal.MIST, 4)


## One line on what to do now, for the bottom band and the eyes view.
func _hint() -> String:
	var cur := battle.current()
	match phase:
		Phase.EXPLORE:
			if not blessings.is_empty() and blessing_taken < 0:
				return "Click a lectern for its blessing (one only), or the floor to walk. Space walks on."
			return "Click the floor to walk there. Drag to look around. Space walks on toward the fight."
		Phase.COMBAT:
			if cur != null and _player_controls(cur):
				if not targeting.is_empty():
					return "Aiming %s: click a target. Right-click cancels." % String(battle.power(targeting)["name"])
				if battle.can_silence(cur) and not busy:
					return "Click the %s beside you to silence it (a standard action)." % String(battle.ward_def["name"])
				return "Click a blue square to move, a foe to attack. Right-click: ranged. Space ends the turn."
			return "%s is acting." % (cur.name if cur != null else "")
		Phase.OVER:
			return _over_hint()
	return ""


func _draw_card(cv: CanvasItem, c: Creature, r: Rect2) -> void:
	var active := phase == Phase.COMBAT and c == battle.current()
	cv.draw_style_box(_style("active" if active else "panel"), r)
	var sid: String = sprite_ids[c]
	var pic := Rect2(r.position + Vector2(5, 6), Vector2(20, 18))
	cv.draw_rect(pic.grow(1), Pal.BRASS1 if active else Pal.SLATE1)
	cv.draw_rect(pic, Pal.DUSK)
	cv.draw_texture_rect(Sprites.head(sid), pic, false, Color(0.45, 0.45, 0.45) if c.hp < 0 else Color.WHITE)
	var x := r.position.x + 31
	_text(cv, Vector2(x, r.position.y + 5), c.name.trim_prefix("The "), Pal.BRASS4 if active else Pal.BONE)
	var status := _tags(c)
	if c.hp <= -10:
		status = "DEAD"
	elif c.hp < 0:
		status = "DYING"
	elif c.hp == 0:
		status = "DISABLED"
	if status != "":
		_text(cv, Vector2(r.end.x - 6 - PixelFont.width(status), r.position.y + 5), status, Pal.VEL4 if c.hp < 1 else Pal.BLUE3)
	_bar(cv, Rect2(x, r.position.y + 17, 104, 3), float(c.hp) / c.hp_max, Pal.VEL4)
	if c.sanity != null:
		_bar(cv, Rect2(x, r.position.y + 23, 104, 1), float(c.sanity.current) / maxf(1.0, c.sanity.maximum), Pal.TEAL2)
	_text(cv, Vector2(x + 110, r.position.y + 16), "%d/%d" % [c.hp, c.hp_max], Pal.MIST)
	if c.sanity != null:
		var san := "San %d" % c.sanity.current
		_text(cv, Vector2(r.end.x - 6 - PixelFont.width(san), r.position.y + 16), san, Pal.TEAL2)


func _draw_order(cv: CanvasItem, r: Rect2) -> void:
	if phase == Phase.EXPLORE:
		_text(cv, r.position + Vector2(3, 3), String(enc.get("quiet", "The house is quiet.")), Pal.SLATE3)
		return
	_text(cv, r.position + Vector2(3, 2), "Round %d" % battle.round_num, Pal.BRASS3)
	_text(cv, Vector2(r.end.x - 4 - PixelFont.width("Turn order"), r.position.y + 2), "Turn order", Pal.SLATE2)
	var x := r.position.x + 2
	var cur := battle.current()
	# Whoever is acting first, then the turns to come; fallen foes drop out.
	var start := maxi(0, battle.order.find(cur))
	var upcoming: Array[Creature] = []
	for i in battle.order.size():
		upcoming.append(battle.order[(start + i) % battle.order.size()])
	for c in upcoming:
		if bool(c.memory.get("disguised", false)):
			continue
		if c.side != "party" and _is_down(c) and String(c.memory.get("true_side", "")) != "party":
			continue
		var now := c == cur
		var y := r.position.y + (12.0 if now else 14.0)
		var box := Rect2(x, y, 22, 20)
		cv.draw_rect(box, Pal.BRASS4 if now else (Pal.BLUE1 if c.side == "party" else Pal.VEL2))
		cv.draw_rect(box.grow(-1), Pal.SHADOW)
		var dim := _is_down(c)
		cv.draw_texture_rect(Sprites.head(String(sprite_ids[c])), Rect2(x + 1, y + 1, 20, 18), false, Color(0.35, 0.35, 0.35) if dim else Color.WHITE)
		if dim:
			cv.draw_line(Vector2(x + 3, y + 3), Vector2(x + 19, y + 17), Pal.VEL4)
		x += 22
		if x > r.end.x - 22:
			break


func _pip(cv: CanvasItem, pos: Vector2, label: String, lit: bool) -> float:
	var w := PixelFont.width(label) + 10
	var r := Rect2(pos, Vector2(w, 12))
	cv.draw_rect(r, Pal.BRASS3 if lit else Pal.SLATE1)
	cv.draw_rect(r.grow(-1), Pal.DUSK if lit else Pal.SHADOW)
	_text(cv, pos + Vector2(5, 3), label, Pal.BONE if lit else Pal.SLATE2, 1, false)
	return w + 3


func _draw_actor(cv: CanvasItem, r: Rect2) -> void:
	cv.draw_style_box(_style("panel"), r)
	var p := r.position + Vector2(6, 6)
	if phase == Phase.EXPLORE:
		_text(cv, p, "Explore", Pal.BRASS4)
		_wrap(cv, p + Vector2(0, 14), String(enc.get("explore_hint", "Walk down the aisle: click the floor to walk there, or Space to walk on.")), r.size.x - 12, Pal.MIST, 4)
		return
	if phase == Phase.OVER:
		_text(cv, p, "Victory" if battle.outcome == "victory" else "Defeat", Pal.BRASS4)
		_wrap(cv, p + Vector2(0, 14), _over_hint() + ".", r.size.x - 12, Pal.MIST, 3)
		return
	var c := battle.current()
	if c == null:
		return
	_text(cv, p, c.name, Pal.BRASS4)
	var sub := "%s %s %d" % [c.race_id.capitalize(), c.class_id.capitalize(), c.level] if String(c.memory.get("true_side", c.side)) == "party" else "%s %s" % [c.size.capitalize(), c.creature_type.replace("_", " ")]
	_text(cv, p + Vector2(0, 10), sub, Pal.SLATE3)
	if not _player_controls(c):
		var what := "Panicked, fleeing." if c.is_panicked() else ("%s." % c.cannot_act_reason().capitalize() if c.cannot_act() else ("Acting..." if c.side == "foes" else "Autoplay"))
		_text(cv, p + Vector2(0, 26), what, Pal.MIST)
		return
	var t: Dictionary = battle.turn
	var x := p.x
	x += _pip(cv, Vector2(x, p.y + 22), "Action", bool(t["standard"]))
	x += _pip(cv, Vector2(x, p.y + 22), "Move", bool(t["move"]))
	_pip(cv, Vector2(x, p.y + 22), "5-ft step", not bool(t["moved"]) and not bool(t["stepped"]))
	if not targeting.is_empty():
		_wrap(cv, p + Vector2(0, 38), "Aiming %s: click a target. Right-click cancels." % String(battle.power(targeting)["name"]), r.size.x - 12, Pal.FIRE3, 2)
		return
	var w := battle.weapon_for(c, false)
	if w.is_empty():
		w = battle.weapon_for(c, true)
	var n := battle.attack_sequence(c, Creature.is_ranged(w)).size()
	_text(cv, p + Vector2(0, 38), "%s %+d  %s%+d   AC %d" % [String(w.get("name", "-")), c.attack_bonus(w), c.damage_dice(w), c.damage_bonus(w), c.ac()], Pal.BONE)
	_text(cv, p + Vector2(0, 48), "Full attack: %d swing%s" % [n, "" if n == 1 else "s"], Pal.MIST)


func _draw_log(cv: CanvasItem, r: Rect2) -> void:
	cv.draw_style_box(_style("panel"), r)
	_text(cv, r.position + Vector2(6, 5), "Log", Pal.BRASS3)
	var inner := Rect2(r.position + Vector2(6, 17), r.size - Vector2(12, 22))
	var picked: Array[Dictionary] = []
	var used := 0.0
	var i := battle.lines.size() - 1
	while i >= 0:
		var raw := battle.lines[i]
		var detail := raw.begins_with("   ")
		var text := raw.strip_edges()
		var w := inner.size.x - (6.0 if detail else 0.0)
		var h := _wrap_height(text, w)
		if used + h > inner.size.y:
			break
		used += h
		picked.push_front({"text": text, "detail": detail, "w": w, "h": h})
		i -= 1
	var y := inner.position.y + inner.size.y - used
	for entry in picked:
		var detail := bool(entry["detail"])
		var color := Pal.SLATE3 if detail else Pal.BONE
		var text := String(entry["text"])
		if text.ends_with("falls.") or text.contains("Victory") or text.contains("Defeat"):
			color = Pal.VEL4
		_wrap(cv, Vector2(inner.position.x + (6.0 if detail else 0.0), y), text, float(entry["w"]), color)
		y += float(entry["h"])


func _draw_overlay() -> void:
	var cv := overlay_ctl
	if mode != Mode.TACTICAL:
		return
	var cam := cam_tac
	var cur := battle.current()
	var hov := _hovered_creature()
	_draw_omens(cv)
	for k in tokens:
		var c: Creature = k
		if bool(c.memory.get("disguised", false)) or _is_down(c):
			continue
		var root: Node3D = tokens[c]
		var body: Sprite3D = root.get_node("Body")
		var top := root.position + Vector3(0, body.position.y + body.texture.get_height() * TEXEL * body.scale.y / 2.0, 0)
		var s := cam.unproject_position(top).round()
		if not game_rect.grow(-8).has_point(s):
			continue
		var bw := 24.0 * c.space_squares
		var color: Color = Pal.GREEN3 if c.side == "party" else Pal.VEL4
		_bar(cv, Rect2(s.x - bw / 2, s.y - 6, bw, 2), float(c.hp) / c.hp_max, color)
		var now := phase == Phase.COMBAT and c == cur
		if now:
			var bob := 1.0 if int(time * 3) % 2 == 0 else 0.0
			var ax := s.x
			var ay := s.y - 16 - bob
			cv.draw_colored_polygon(PackedVector2Array([Vector2(ax - 5, ay), Vector2(ax + 6, ay), Vector2(ax + 0.5, ay + 6)]), Pal.VOID)
			cv.draw_colored_polygon(PackedVector2Array([Vector2(ax - 4, ay), Vector2(ax + 5, ay), Vector2(ax + 0.5, ay + 5)]), Pal.BRASS4)
		if now or c == hov:
			_text_c(cv, Vector2(s.x, s.y - (28 if now else 17)), c.name.trim_prefix("The "), Pal.BRASS4 if now else Pal.BONE)
	for f in floaters:
		var age := float(f["age"])
		var s := cam.unproject_position(f["world"]).round() - Vector2(0, roundf(age * 24.0))
		var col: Color = f["color"]
		col.a = clampf(1.6 - age * 1.4, 0.0, 1.0)
		_text_c(cv, s, String(f["text"]), col)


func _draw_map() -> void:
	var cv := map_ctl
	cv.draw_rect(Rect2(Vector2.ZERO, map_ctl.size), Pal.VOID)
	var area := map_ctl.size
	var cell := clampf(floorf(minf((area.x - 56.0) / cols, (area.y - 90.0) / rows)), 12.0, 22.0)
	var k := cell / 11.0
	var origin := Vector2(roundf((area.x - cols * cell) / 2.0), roundf((area.y - rows * cell) / 2.0) + 10 if portrait or screens else 46.0)
	map_origin = origin
	map_cell = cell
	var paper := Rect2(origin - Vector2(24, 34), Vector2(cols * cell + 48, rows * cell + 62))
	cv.draw_texture_rect(Tex.parchment(int(paper.size.x), int(paper.size.y)), paper, false)
	_text_c(cv, Vector2(paper.get_center().x, paper.position.y + 10), String(enc.get("name", "The House")).to_upper(), Pal.SEPIA, 2, false)
	var layout: Array = enc.get("layout", [])
	for y in rows:
		for x in cols:
			var sq := Vector2i(x, y)
			var r := Rect2(origin + Vector2(x, y) * cell, Vector2(cell, cell))
			var ch := Layout.at(layout, sq) if not layout.is_empty() else "."
			if ch == " ":
				continue
			if not _is_explored(sq):
				for j in range(0, int(cell) * 2, 4):
					var a := r.position + Vector2(minf(j, cell - 1), maxf(0, j - cell + 1))
					var b := r.position + Vector2(maxf(0, j - cell + 1), minf(j, cell - 1))
					cv.draw_line(a, b, Pal.PARCH_DARK)
				continue
			if battle.blocked.has(sq):
				match ch:
					"o":
						cv.draw_circle(r.get_center(), cell * 0.36, Pal.SEPIA)
					"+":
						cv.draw_rect(r.grow(-4), Pal.SEPIA)
					_:
						cv.draw_rect(r, Pal.SEPIA)
				continue
			if ch == "~":
				for j in range(5, int(cell), 7):
					for i in range(2, int(cell) - 4, 6):
						cv.draw_line(r.position + Vector2(i, j), r.position + Vector2(i + 3, j - 2), Pal.PARCH_DARK)
						cv.draw_line(r.position + Vector2(i + 3, j - 2), r.position + Vector2(i + 6, j), Pal.PARCH_DARK)
			elif y < stage_rows or battle.raised.has(sq):
				for j in range(3, int(cell), 4):
					cv.draw_line(r.position + Vector2(0, j), r.position + Vector2(cell - 1, j), Pal.PARCH_DARK)
			elif battle.difficult.has(sq) and layout.is_empty():
				cv.draw_rect(Rect2(r.position + Vector2(3, 6), Vector2(7, 10)), Pal.SEPIA, false)
				cv.draw_rect(Rect2(r.position + Vector2(12, 6), Vector2(7, 10)), Pal.SEPIA, false)
			elif battle.difficult.has(sq):
				# Rough ground: a scatter of dots.
				for dot in [Vector2(4, 5), Vector2(11, 3), Vector2(16, 8), Vector2(7, 12), Vector2(14, 16), Vector2(4, 17)]:
					cv.draw_rect(Rect2(r.position + dot, Vector2(2, 2)), Pal.SEPIA)
			cv.draw_rect(Rect2(r.position, Vector2(cell, 1)), Color(Pal.PARCH_DARK, 0.7))
			cv.draw_rect(Rect2(r.position, Vector2(1, cell)), Color(Pal.PARCH_DARK, 0.7))
	var full := Rect2(origin, Vector2(cols, rows) * cell)
	cv.draw_rect(full.grow(1), Pal.SEPIA, false)
	cv.draw_rect(full.grow(3), Pal.SEPIA, false)
	if stage_rows > 0:
		cv.draw_rect(Rect2(origin.x, origin.y + stage_rows * cell - 1, cols * cell, 2), Pal.SEPIA)
		if _is_explored(Vector2i(cols / 2, 0)):
			cv.draw_rect(Rect2(origin.x + cols * cell / 2 - 4, origin.y + 4, 8, 14), Pal.KING2)
			_text_c(cv, Vector2(origin.x + cols * cell / 2, origin.y + 2 * cell), "STAGE", Pal.SEPIA, 1, false)
	for lab in enc.get("map_labels", []):
		var l: Array = lab
		var lsq := Vector2i(int(l[0]), int(l[1]))
		if _is_explored(lsq):
			_text_c(cv, origin + (Vector2(lsq) + Vector2(0.5, 0.3)) * cell, String(l[2]), Pal.SEPIA, 1, false)
	var entry := String(enc.get("map_entry", "doors"))
	if layout.is_empty():
		_text_c(cv, Vector2(origin.x + cols * cell / 2, origin.y + rows * cell + 8), entry, Pal.SEPIA, 1, false)
	else:
		_text(cv, Vector2(paper.end.x - 10 - PixelFont.width(entry), paper.end.y - 16), entry, Pal.SEPIA, 1, false)
	# Where you can go and what you are aiming at, as on the board.
	var mover := battle.current()
	var tint := func(sq: Vector2i, col: Color) -> void:
		cv.draw_rect(Rect2(origin + Vector2(sq) * cell, Vector2(cell, cell)).grow(-1), col)
	if phase == Phase.COMBAT and mover != null and _player_controls(mover) and not busy:
		if not targeting.is_empty():
			for sq in _target_preview_squares():
				tint.call(sq, Color(Pal.FIRE2, 0.45))
		else:
			for key in move_opts:
				tint.call(key, Color(Pal.GREEN3, 0.35) if bool(move_opts[key].get("step", false)) else Color(Pal.BLUE2, 0.28))
	if phase == Phase.EXPLORE:
		for sq in walk_path:
			cv.draw_rect(Rect2(origin + (Vector2(sq) + Vector2(0.4, 0.4)) * cell, Vector2(cell, cell) * 0.2), Pal.SEPIA)
	if phase == Phase.EXPLORE and blessing_taken < 0:
		for b in blessings:
			var bc := (origin + (Vector2(Omens.square(b)) + Vector2(0.5, 0.5)) * cell).round()
			cv.draw_rect(Rect2(bc - Vector2(4, 4), Vector2(8, 8)), Pal.SEPIA, false, 2.0)
			cv.draw_rect(Rect2(bc - Vector2(1, 1), Vector2(2, 2)), Pal.VEL3)
	for ward in battle.wards:
		if _is_explored(ward):
			var wc := (origin + (Vector2(ward) + Vector2(0.5, 0.5)) * cell).round()
			cv.draw_arc(wc, cell * 0.36, 0, TAU, 20, ward_color.darkened(0.35), 2.0)
	if battle.in_bounds(map_hover):
		cv.draw_rect(Rect2(origin + Vector2(map_hover) * cell, Vector2(cell, cell)), Pal.BRASS2, false, 2.0)
	var cur := battle.current()
	for key in tokens:
		var c: Creature = key
		if bool(c.memory.get("disguised", false)):
			continue
		if c.side == "foes" and not _is_explored(c.position):
			continue
		var n := float(c.space_squares)
		var ctr := (origin + (Vector2(c.position) + Vector2(n, n) / 2.0) * cell).round()
		if _is_down(c):
			cv.draw_line(ctr - Vector2(4, 4), ctr + Vector2(4, 4), Pal.SLATE2, 2.0)
			cv.draw_line(ctr - Vector2(4, -4), ctr + Vector2(4, -4), Pal.SLATE2, 2.0)
		elif c.side == "party":
			cv.draw_circle(ctr, 4.5 * k, Pal.INK)
			cv.draw_circle(ctr, 3.5 * k, HERO_COLOR[hero_id[c]])
			cv.draw_circle(ctr - Vector2(2, 2), 1.5, Color(1, 1, 1, 0.5))
		elif c.id == "cloaker":
			cv.draw_colored_polygon(PackedVector2Array([ctr + Vector2(-18, -6), ctr + Vector2(0, -12), ctr + Vector2(18, -6), ctr + Vector2(0, 12)]), Pal.INK)
			cv.draw_rect(Rect2(ctr + Vector2(-6, -6), Vector2(3, 3)), Pal.VEL4)
			cv.draw_rect(Rect2(ctr + Vector2(3, -6), Vector2(3, 3)), Pal.VEL4)
		else:
			var arm := 6.0 * n
			cv.draw_line(ctr + Vector2(-arm, -arm), ctr + Vector2(arm, arm), Pal.KING2 if c.id == "king_in_yellow" else Pal.VEL3, 3.0)
			cv.draw_line(ctr + Vector2(-arm, arm), ctr + Vector2(arm, -arm), Pal.KING2 if c.id == "king_in_yellow" else Pal.VEL3, 3.0)
		if phase == Phase.COMBAT and c == cur:
			cv.draw_arc(ctr, 6.5 * k * n, 0, TAU, 32, Pal.BRASS2, 2.0)
	_text(cv, Vector2(paper.position.x + 10, paper.end.y - 16), "o heroes   x foes   ///  unseen" if layout.is_empty() else "o heroes  x foes", Pal.SEPIA, 1, false)


func _draw_fp() -> void:
	var cv := fp_ctl
	if mode != Mode.FIRST_PERSON:
		return
	if classic:
		cv.draw_rect(Rect2(VIEW / 2 - Vector2(1, 1), Vector2(2, 2)), Color(Pal.BONE, 0.7))
		var box := Rect2(6, 6, 164, party.size() * 24 + 8)
		cv.draw_style_box(_style("panel"), box)
		for i in party.size():
			var c := party[i]
			var y := 10.0 + i * 24
			cv.draw_rect(Rect2(10, y, 20, 18), Pal.DUSK)
			cv.draw_texture_rect(Sprites.head(String(sprite_ids[c])), Rect2(10, y, 20, 18), false)
			_text(cv, Vector2(36, y + 1), c.name.trim_prefix("The "), Pal.BONE)
			_bar(cv, Rect2(36, y + 12, 124, 3), float(c.hp) / c.hp_max, Pal.VEL4)
	if trailer_mode or screens:
		return
	var hint := _hint()
	var area := _world_rect()
	var lines := 1 if PixelFont.width(hint) <= area.size.x - 40 else 2
	var w := minf(PixelFont.width(hint) + 16, area.size.x - 24)
	var h := 8.0 + lines * 10.0
	var r := Rect2(roundf(area.get_center().x - w / 2.0), VIEW.y - h - 10, w, h)
	cv.draw_style_box(_style("panel"), r)
	_wrap(cv, r.position + Vector2(8, 4), hint, w - 8, Pal.MIST, 2)


func _draw_banner() -> void:
	var cv := banner_ctl
	if banner_title == "" and banner_body == "":
		return
	var area := _world_rect()
	var body_w := 340.0
	var h := 18.0
	if banner_title != "":
		h += 22
	if banner_body != "":
		h += _wrap_height(banner_body, body_w) + 2
	var w := maxf(body_w if banner_body != "" else 0.0, PixelFont.width(banner_title) * 2.0) + 28
	var r := Rect2(roundf(area.get_center().x - w / 2), roundf(VIEW.y * 0.4 - h / 2), w, h)
	cv.draw_style_box(_style("active"), r)
	var y := r.position.y + 10
	if banner_title != "":
		_text_c(cv, Vector2(r.get_center().x, y), banner_title, Pal.BRASS4, 2)
		y += 24
	if banner_body != "":
		_wrap(cv, Vector2(r.position.x + 14, y), banner_body, body_w, Pal.BONE)


func _show_banner(title: String, body: String, seconds: float) -> void:
	banner_title = title
	banner_body = body
	if banner_tween != null:
		banner_tween.kill()
	banner_ctl.modulate.a = 1.0
	banner_ctl.queue_redraw()
	if seconds > 0.0:
		banner_tween = create_tween()
		banner_tween.tween_interval(seconds / maxf(1.0, anim_speed * 0.5))
		banner_tween.tween_property(banner_ctl, "modulate:a", 0.0, 0.6)


func _hide_banner() -> void:
	if banner_tween != null:
		banner_tween.kill()
	banner_tween = create_tween()
	banner_tween.tween_property(banner_ctl, "modulate:a", 0.0, 0.4)


func _message(text: String) -> void:
	msg_text = text
	msg_time = 3.0


func _draw_top() -> void:
	var cv := top_ctl
	var area := _world_rect()
	_draw_reel_tag(cv)
	if msg_text != "":
		var mw := PixelFont.width(msg_text) + 14
		var mr := Rect2(roundf(area.get_center().x - mw / 2.0), (BAND_H + 8.0) if screens else 30.0, mw, 16)
		cv.draw_style_box(_style("panel"), mr)
		_text(cv, mr.position + Vector2(7, 4), msg_text, Pal.BRASS4)
	if tip_text != "" and mode != Mode.MAP and area.has_point(mouse_pos) and not dragging:
		var lines := tip_text.split("\n")
		var w := 0.0
		for l in lines:
			w = maxf(w, PixelFont.width(l))
		var r := Rect2(mouse_pos + Vector2(14, 14), Vector2(w + 14, lines.size() * 10 + 9))
		r.position.x = clampf(r.position.x, area.position.x + 2, area.end.x - r.size.x - 2)
		r.position.y = minf(r.position.y, area.end.y - r.size.y - 2 - (BAND_H if screens else 0.0))
		r.position = r.position.round()
		cv.draw_style_box(_style("panel"), r)
		for i in lines.size():
			_text(cv, r.position + Vector2(7, 5 + i * 10), lines[i], Pal.BONE if i == 0 else Pal.MIST)
	if show_help:
		var help := [
			"Mouse and Space play the whole game.",
			"",
			"Walking: click the floor, in the eyes, on the board",
			"  or on the map. Space walks on toward the fight.",
			"Eyes: drag to look around.",
			"Board: drag it, or roll the wheel, to slide it.",
			"Your turn: click a blue square to move, a green",
			"  one for a 5-ft step (it never provokes).",
			"Click a foe to attack: a full attack if you",
			"  have not moved.  Shift+click: one attack.",
			"Right-click a foe: a ranged attack.",
			"Spells: click one, then its target. A fireball aims",
			"  at a grid corner. Right-click cancels the aim.",
			"Space ends the turn. After a fight, Space goes on.",
			"Lecterns: before a fight, click one to take its",
			"  blessing. One each chapter.",
			"Wards: every third round each one left curses the",
			"  coloured ground. Stand beside it and click it.",
			"The panel's buttons: views, Sound, Help, Layout.",
			"Keys too: 1 2 3 views, M sound, L layout,",
			"  P power attack, E lectern or ward, Esc cancel,",
			"  F11 window.",
			"",
			"Rules: System Reference Document 3.5 and Unearthed",
			"Arcana, Open Game License 1.0a. See the legal folder.",
			"Click anywhere to close.",
		]
		var hw := 0.0
		for l in help:
			hw = maxf(hw, PixelFont.width(String(l)))
		var size := Vector2(hw + 24, help.size() * 12 + 42)
		var r := Rect2(((VIEW - size) / 2.0).round(), size)
		cv.draw_style_box(_style("active"), r)
		_text(cv, r.position + Vector2(12, 10), "HOW TO PLAY", Pal.BRASS4, 2)
		for i in help.size():
			_text(cv, r.position + Vector2(12, 34 + i * 12), help[i], Pal.BONE if i < help.size() - 1 else Pal.SLATE3)


func _update_tip() -> void:
	var c := battle.current()
	var t := _hovered_creature()
	var tip := ""
	if t != null:
		if t.side == "party":
			tip = "%s  HP %d/%d  AC %d" % [t.name, t.hp, t.hp_max, t.ac()]
		else:
			tip = t.name
			var tags := _tags(t)
			if tags != "":
				tip += "  (" + tags + ")"
		if phase == Phase.COMBAT and c != null and _player_controls(c) and t.side != c.side and targeting.is_empty():
			tip += "\n" + _attack_preview(c, t)
	elif phase == Phase.COMBAT and c != null and _player_controls(c) and move_opts.has(hover_sq) and targeting.is_empty():
		var o: Dictionary = move_opts[hover_sq]
		if bool(o.get("step", false)):
			tip = "5-foot step\nNo attacks of opportunity"
		else:
			tip = "Move %d ft" % int(o["cost"])
			var risk := battle._aoo_risk(c, o)
			if risk > 0:
				tip += "\nProvokes %d attack%s of opportunity" % [risk, "" if risk == 1 else "s"]
	elif not targeting.is_empty():
		var hit := battle.creatures_in(_target_preview_squares(), c)
		if not hit.is_empty():
			var names: Array[String] = []
			for x in hit:
				names.append((x as Creature).name)
			tip = "Caught in the area:\n" + ", ".join(PackedStringArray(names))
	tip_text = tip


## "Full attack +20/+15 vs AC 15: 85%" style preview, with flanking and cover.
func _attack_preview(c: Creature, t: Creature) -> String:
	var ranged := battle.weapon_for(c, false).is_empty() or not battle.can_attack(c, t, false)
	if not battle.can_attack(c, t, ranged):
		return "Out of reach"
	var w := battle.weapon_for(c, ranged)
	var flank := not ranged and Combat.is_flanked_by(c, t, battle.allies_of(c))
	var ac := t.ac() + (4 if ranged and battle.soft_cover(c, t) else 0)
	var opts := {"distance_ft": Grid.creature_distance_ft(c, t), "power_attack": mini(c.power_attack, c.bab)}
	var full := battle.can_full_round(c)
	var bonuses: Array[String] = []
	for i in (c.iterative_count() if full else 1):
		opts["attack_index"] = i
		bonuses.append("%+d" % (c.attack_bonus(w, opts) + (2 if flank else 0) - (4 if ranged and battle._engaged_with_allies(c, t) and not c.has_feat("precise_shot") else 0)))
	opts["attack_index"] = 0
	var first := c.attack_bonus(w, opts) + (2 if flank else 0)
	var chance := clampi(21 - (ac - first), 1, 19) * 5
	var line := "%s %s vs AC %d: %d%%" % ["Full attack" if full else "Attack", "/".join(PackedStringArray(bonuses)), ac, chance]
	if flank:
		line += "\nFlanking +2"
	if c.sneak_attack_dice > 0 and Combat.sneak_attack_applies(c, t, w, flank, int(opts["distance_ft"])):
		line += "\nSneak attack +%dd6" % c.sneak_attack_dice
	return line


# --- Screenshots and the self-playing tour -------------------------------------------------

func _capture(file: String, folder: String = "encounter_one_hd") -> void:
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../screenshots/" + folder).simplify_path()
	DirAccess.make_dir_recursive_absolute(out_dir)
	for i in 30:
		await get_tree().process_frame
	_update_hud()
	await RenderingServer.frame_post_draw
	var img := world_vp.get_texture().get_image()
	var s := maxi(1, int(round(1920.0 / maxf(img.get_width(), img.get_height() * 16.0 / 9.0))))
	img.resize(img.get_width() * s, img.get_height() * s, Image.INTERPOLATE_NEAREST)
	img.save_png(out_dir.path_join(file))
	if world_vp != get_viewport():
		# Two screens: the stats screen too.
		var stats := get_viewport().get_texture().get_image()
		stats.resize(stats.get_width() * 2, stats.get_height() * 2, Image.INTERPOLATE_NEAREST)
		stats.save_png(out_dir.path_join(file.get_basename() + "_stats.png"))
	print("%s saved (%d FPS)" % [file, Engine.get_frames_per_second()])


func _wait_idle() -> void:
	for i in 2000:
		await get_tree().process_frame
		if not busy:
			return


## Points the mouse at a world position the way a player would, through the
## camera, and checks the picked square is the intended one.
func _hover_world(world: Vector3, want: Vector2i, corner: bool = false) -> void:
	var cam := _cam()
	_update_hover(cam.unproject_position(world))
	clicks += 1
	var got := hover_corner if corner else hover_sq
	if got != want:
		click_misses += 1
		print("Mouse picking missed: wanted %s, got %s" % [want, got])


func _corner_world(p: Vector2i) -> Vector3:
	var on_stage := p.y * SQ < stage_m - 0.01
	return Vector3(p.x * SQ, STAGE_H if on_stage else 0.0, p.y * SQ)


func _click(world: Vector3, want: Vector2i, corner: bool = false, shift: bool = false) -> void:
	_hover_world(world, want, corner)
	_on_click(shift, false)
	await _wait_idle()


## Sends a real left click through the window, as the operating system would,
## so the scaling and the GUI's input filtering are exercised too.
func _os_click(world: Vector3, want: Vector2i) -> void:
	var cam := _cam()
	var vp := cam.unproject_position(world)
	var win := Vector2(DisplayServer.window_get_size())
	var s := minf(win.x / RENDER.x, win.y / RENDER.y)
	if get_tree().root.content_scale_stretch == Window.CONTENT_SCALE_STRETCH_INTEGER:
		s = maxf(1.0, floorf(s))
	var at := (vp * s + (win - RENDER * s) / 2.0).floor() + Vector2(s / 2, s / 2)
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	Input.parse_input_event(mm)
	await get_tree().process_frame
	clicks += 1
	if hover_sq != want:
		click_misses += 1
		print("OS click picking missed: wanted %s, got %s" % [want, hover_sq])
	for pressed in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = MOUSE_BUTTON_LEFT
		b.pressed = pressed
		b.position = at
		b.global_position = at
		Input.parse_input_event(b)
		await get_tree().process_frame
	await _wait_idle()


## One hero turn played through the same calls as mouse clicks and buttons.
func _scripted_turn(c: Creature, capture_aim: bool) -> void:
	var foes := battle.visible_enemies(c)
	if foes.is_empty():
		_on_end_turn()
		await _wait_idle()
		return
	var t := battle._nearest(c, foes)
	if c.caster_level > 0:
		var p: Variant = battle.best_aim(c, "fireball")
		spells_open = true
		_update_hud()
		await get_tree().process_frame
		if p != null:
			_on_spell_pressed("fireball")
			var corner: Vector2i = p
			_hover_world(_corner_world(corner), corner, true)
			if capture_aim:
				await _capture("house_3_fireball_aim.png")
			await _click(_corner_world(corner), corner, true)
		else:
			_on_spell_pressed("magic_missile")
			await _click(_sq_center(t.position, 0.1), t.position)
	elif battle.can_attack(c, t, false):
		await _click(_sq_center(t.position, 0.1), t.position)
	else:
		var dest: Variant = battle._attack_square(c, foes, move_opts)
		if dest == null:
			var best_d := INF
			for key in move_opts:
				var k: Vector2i = key
				var d := float(Grid.distance_squares(k, t.position))
				if d < best_d:
					best_d = d
					dest = k
		if dest != null:
			var sq: Vector2i = dest
			await _os_click(_sq_center(sq, 0.1), sq)
		if battle.current() == c:
			for x in battle.visible_enemies(c):
				var f: Creature = x
				if battle.can_attack(c, f, false) and battle.can_standard(c):
					await _click(_sq_center(f.position, 0.1), f.position)
					break
	if battle.current() == c and battle.outcome == "":
		_on_end_turn()
		await _wait_idle()


func _wait_for_hero_turn() -> Creature:
	for i in 3000:
		await _wait_idle()
		var c := battle.current()
		if battle.outcome != "":
			return null
		if c != null and _player_controls(c) and not busy:
			return c
		await get_tree().process_frame
	return null


func _screenshot_tour() -> void:
	for i in 90:
		await get_tree().process_frame
	await _capture("house_1_explore.png")
	# Walk down the aisle with a held W key until the audience stands.
	var w_key := InputEventKey.new()
	w_key.keycode = KEY_W
	w_key.physical_keycode = KEY_W
	w_key.pressed = true
	Input.parse_input_event(w_key)
	var walked := 0
	while phase == Phase.EXPLORE and walked < 900:
		await get_tree().process_frame
		walked += 1
		if walked == 45:
			await _capture("house_1b_aisle.png")
	w_key.pressed = false
	Input.parse_input_event(w_key)
	if phase == Phase.EXPLORE:
		print("Walking never reached the trigger row; starting the fight directly.")
		_start_combat()
	else:
		var spots: Array[String] = []
		for h in party:
			spots.append("%s %s" % [h.name, h.position])
		print("Walked in for %d frames; fight began at row %d with %s" % [walked, _camera_square().y, ", ".join(PackedStringArray(spots))])
	var hero := await _wait_for_hero_turn()
	if hero != null:
		var best := Vector2i(-1, -1)
		for key in move_opts:
			var k: Vector2i = key
			if best.x < 0 or k.y < best.y:
				best = k
		_hover_world(_sq_center(best, 0.1), best)
	await _capture("house_2_board_turn.png")
	var aimed := false
	for turn_i in 3:
		hero = await _wait_for_hero_turn()
		if hero == null or battle.round_num > 1:
			break
		var will_aim := not aimed and hero.caster_level > 0 and battle.best_aim(hero, "fireball") != null
		await _scripted_turn(hero, will_aim)
		aimed = aimed or will_aim
	hover_sq = Vector2i(-1, -1)
	tip_text = ""
	autoplay = true
	for i in 3000:
		await get_tree().process_frame
		if battle.outcome != "" or (not _cloaker_hidden() and not busy):
			break
	await _wait_idle()
	await _capture("house_4_board_fight.png")
	_set_mode(Mode.MAP)
	await _capture("house_5_map.png")
	_set_mode(Mode.FIRST_PERSON)
	await _capture("house_6_first_person_fight.png")
	_set_mode(Mode.TACTICAL)
	for i in 6000:
		await get_tree().process_frame
		if battle.outcome != "" and not busy:
			break
	await _capture("house_7_end.png")
	print("Mouse picking: %d checks, %d missed" % [clicks, click_misses])
	print("Outcome: %s in %d rounds" % [battle.outcome, battle.round_num])
	for l in battle.lines:
		print(l)
	get_tree().quit()


## Any encounter, self-playing: first person at the door, halfway in, the
## board when the fight starts, the board, map and first person once the
## hidden one is out, and the end. PNGs go to screenshots/chapters.
func _shots() -> void:
	var pre := encounter_id + "_"
	for i in 90:
		await get_tree().process_frame
	await _capture(pre + "1_explore.png", "chapters")
	var w_key := InputEventKey.new()
	w_key.keycode = KEY_W
	w_key.physical_keycode = KEY_W
	w_key.pressed = true
	Input.parse_input_event(w_key)
	var walked := 0
	while phase == Phase.EXPLORE and walked < 900:
		await get_tree().process_frame
		walked += 1
		if walked == 50:
			await _capture(pre + "2_walk.png", "chapters")
	w_key.pressed = false
	Input.parse_input_event(w_key)
	if phase == Phase.EXPLORE:
		print("Never reached the trigger row; starting the fight directly.")
		_start_combat()
	for i in 40:
		await get_tree().process_frame
	await _wait_idle()
	await _capture(pre + "3_board_start.png", "chapters")
	var hidden := func() -> bool:
		for c in battle.creatures:
			if bool(c.memory.get("disguised", false)) and c.hp > 0:
				return true
		return false
	for i in 8000:
		await get_tree().process_frame
		if battle.outcome != "" or (battle.round_num >= 3 and not hidden.call() and not busy):
			break
	await _wait_idle()
	await _capture(pre + "4_board_fight.png", "chapters")
	_set_mode(Mode.MAP)
	await _capture(pre + "5_map.png", "chapters")
	_set_mode(Mode.FIRST_PERSON)
	await _capture(pre + "6_first_person.png", "chapters")
	_set_mode(Mode.TACTICAL)
	for i in 20000:
		await get_tree().process_frame
		if battle.outcome != "" and not busy:
			break
	await _capture(pre + "7_end.png", "chapters")
	var hp: Array[String] = []
	for h in party:
		hp.append("%s %d/%d hp, San %d" % [h.name, h.hp, h.hp_max, h.sanity.current if h.sanity != null else 0])
	print("Shots: %s %s in %d rounds; %s" % [encounter_id, battle.outcome, battle.round_num, "; ".join(PackedStringArray(hp))])
	get_tree().quit()


## --mousecheck: plays a chapter's opening through mouse clicks and the space
## bar sent through the windows' own input, as a player would, prints what
## worked, then lets the fight finish itself and quits.
func _mousecheck() -> void:
	var fails: Array[String] = []
	var check := func(what: String, good: bool) -> void:
		print("Mouse check: %s  %s" % ["ok  " if good else "FAIL", what])
		if not good:
			fails.append(what)
	for i in 60:
		await get_tree().process_frame
	# A drag in first person turns the view and walks nowhere.
	var yaw0 := yaw
	var mid := game_rect.get_center()
	await _push_drag(world_vp, mid, mid + Vector2(80, 0))
	check.call("dragging in the eyes turns the view", absf(yaw - yaw0) > 0.05 and walk_path.is_empty())
	yaw = yaw0
	await get_tree().process_frame
	# A click on the floor ahead walks there.
	var start := _camera_square()
	var want := start + Vector2i(0, -2)
	await _push_click(world_vp, cam_fp.unproject_position(_sq_center(want, 0.0)))
	check.call("a click on the floor ahead sets a path (%d squares)" % walk_path.size(), not walk_path.is_empty())
	for i in 600:
		if walk_path.is_empty():
			break
		await get_tree().process_frame
	check.call("the company walked from %s to %s (wanted %s)" % [start, _camera_square(), want], _camera_square() == want)
	# The board tab, then a click on the board.
	await _push_click(get_viewport(), tab_buttons[1].get_global_rect().get_center())
	if screens and mode != Mode.TACTICAL:
		# A window's buttons answer only once the real pointer is over that
		# window, which a test cannot arrange on one monitor: press it directly.
		print("Mouse check: note  the stats window's buttons need the real pointer; pressing Board directly")
		tab_buttons[1].pressed.emit()
	check.call("the Board button shows the board", mode == Mode.TACTICAL)
	var want2 := _camera_square() + Vector2i(-1, 0)
	if not _walkable(want2):
		want2 = _camera_square() + Vector2i(1, 0)
	await _push_click(world_vp, cam_tac.unproject_position(_sq_center(want2, 0.0)))
	for i in 400:
		if walk_path.is_empty():
			break
		await get_tree().process_frame
	check.call("a click on the board walks there (%s, wanted %s)" % [_camera_square(), want2], _camera_square() == want2)
	# The map.
	if not screens:
		await _push_click(get_viewport(), tab_buttons[2].get_global_rect().get_center())
		check.call("the Map button shows the map", mode == Mode.MAP)
	await get_tree().process_frame
	var want3 := _camera_square() + Vector2i(1, 0)
	if not _walkable(want3):
		want3 = _camera_square() + Vector2i(-1, 0)
	await _push_click(map_ctl.get_viewport(), map_ctl.get_global_rect().position + map_origin + (Vector2(want3) + Vector2(0.5, 0.5)) * map_cell)
	for i in 400:
		if walk_path.is_empty():
			break
		await get_tree().process_frame
	check.call("a click on the map walks there (%s, wanted %s)" % [_camera_square(), want3], _camera_square() == want3)
	if not screens:
		await _push_click(get_viewport(), tab_buttons[1].get_global_rect().get_center())
	check.call("still exploring before Space", phase == Phase.EXPLORE)
	# Space walks on to the fight.
	await _push_key(KEY_SPACE)
	for i in 1500:
		if phase != Phase.EXPLORE:
			break
		await get_tree().process_frame
	check.call("Space walked on and the fight began", phase == Phase.COMBAT)
	# A hero's turn: move by clicking a square, then end the turn with Space.
	var moved := false
	var ended := false
	var attacked := false
	var cast := false
	for turn in 8:
		var c := await _wait_for_hero_turn()
		if c == null:
			break
		await _wait_idle()
		var foes := battle.visible_enemies(c)
		var reach: Creature = null
		for f in foes:
			if battle.can_attack(c, f, false) and battle.can_standard(c):
				reach = f
		if c.caster_level > 0 and not cast and battle.can_standard(c) and not foes.is_empty():
			# A spell by mouse: its button in the list, then a foe.
			var spell_b: Button = null
			for child in spell_panel.get_children():
				if child is Button and String((child as Button).text).begins_with("Magic Missile") and not (child as Button).disabled:
					spell_b = child
			if spell_b != null:
				await _push_click(spell_b.get_viewport(), spell_b.get_global_rect().get_center())
				if targeting.is_empty() and screens:
					spell_b.pressed.emit()
				check.call("clicking Magic Missile in the spell list starts aiming", targeting == "magic_missile")
				var t: Creature = battle._nearest(c, foes)
				var lines0 := battle.lines.size()
				await _push_click(world_vp, cam_tac.unproject_position(_sq_center(t.position, 0.1)))
				await _wait_idle()
				cast = targeting.is_empty() and battle.lines.size() > lines0
				check.call("a click on %s casts it" % t.name, cast)
				continue
		if reach != null and not attacked:
			var lines := battle.lines.size()
			await _push_click(world_vp, cam_tac.unproject_position(_sq_center(reach.position, 0.1)))
			await _wait_idle()
			attacked = battle.lines.size() > lines
			check.call("a click on %s attacks it" % reach.name, attacked)
		elif not moved and battle.current() == c:
			var pick := Vector2i(-1, -1)
			for key in move_opts:
				var sq: Vector2i = key
				if bool(move_opts[sq].get("step", false)) or battle._aoo_risk(c, move_opts[sq]) > 0:
					continue
				if game_rect.grow(-30).has_point(cam_tac.unproject_position(_sq_center(sq, 0.0))):
					pick = sq
					break
			if pick.x >= 0:
				await _push_click(world_vp, cam_tac.unproject_position(_sq_center(pick, 0.0)))
				await _wait_idle()
				moved = c.position == pick
				check.call("%s moves by a click on %s" % [c.name, pick], moved)
		if battle.current() == c and battle.outcome == "" and not ended:
			await _push_key(KEY_SPACE)
			await _wait_idle()
			ended = battle.current() != c
			check.call("Space ends %s's turn" % c.name, ended)
		elif battle.current() == c:
			_on_end_turn()
			await _wait_idle()
		if moved and ended and attacked and cast:
			break
	autoplay = true
	for i in 30000:
		if battle.outcome != "" and not busy:
			break
		await get_tree().process_frame
	check.call("the fight finished (%s)" % battle.outcome, battle.outcome != "")
	print("Mouse check: %s, %d problem%s" % ["PASSED" if fails.is_empty() else "FAILED", fails.size(), "" if fails.size() == 1 else "s"])
	get_tree().quit(0 if fails.is_empty() else 1)


func _push_click(vp: Viewport, at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	# The real pointer goes there too: with two windows, a window's buttons
	# only answer once the pointer has come over that window.
	vp.warp_mouse(at)
	for i in 3:
		await get_tree().process_frame
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	vp.push_input(mm, true)
	await get_tree().process_frame
	for pressed in [true, false]:
		var b := InputEventMouseButton.new()
		b.button_index = button
		b.pressed = pressed
		b.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed and button == MOUSE_BUTTON_LEFT else 0
		b.position = at
		b.global_position = at
		vp.push_input(b, true)
		await get_tree().process_frame


func _push_drag(vp: Viewport, from: Vector2, to: Vector2) -> void:
	vp.warp_mouse(from)
	for i in 3:
		await get_tree().process_frame
	var b := InputEventMouseButton.new()
	b.button_index = MOUSE_BUTTON_LEFT
	b.pressed = true
	b.position = from
	b.global_position = from
	vp.push_input(b, true)
	await get_tree().process_frame
	for i in range(1, 9):
		var mm := InputEventMouseMotion.new()
		mm.position = from.lerp(to, i / 8.0)
		mm.global_position = mm.position
		mm.relative = (to - from) / 8.0
		mm.screen_relative = mm.relative * 2.0
		mm.button_mask = MOUSE_BUTTON_MASK_LEFT
		vp.push_input(mm, true)
		await get_tree().process_frame
	var up := b.duplicate() as InputEventMouseButton
	up.pressed = false
	up.position = to
	up.global_position = to
	vp.push_input(up, true)
	await get_tree().process_frame


func _push_key(code: Key) -> void:
	for pressed in [true, false]:
		var k := InputEventKey.new()
		k.keycode = code
		k.physical_keycode = code
		k.pressed = pressed
		get_viewport().push_input(k, true)
		await get_tree().process_frame


## The campaign playing itself: walk in, let the fight play, then go on to
## the next chapter (or try this one again after a defeat).
func _attract() -> void:
	for i in 150:
		await get_tree().process_frame
	var w_key := InputEventKey.new()
	w_key.keycode = KEY_W
	w_key.physical_keycode = KEY_W
	w_key.pressed = true
	Input.parse_input_event(w_key)
	var walked := 0
	while phase == Phase.EXPLORE and walked < 1200:
		await get_tree().process_frame
		walked += 1
	w_key.pressed = false
	Input.parse_input_event(w_key)
	if phase == Phase.EXPLORE:
		_start_combat()
	var looked := false
	while battle.outcome == "" or busy:
		await get_tree().process_frame
		# Once per fight, a look at the map and through a hero's eyes.
		if not looked and battle.round_num >= 3 and not busy:
			looked = true
			_set_mode(Mode.MAP)
			await _pause(2.5)
			_set_mode(Mode.FIRST_PERSON)
			await _pause(3.0)
			_set_mode(Mode.TACTICAL)
	await _pause(4.0)
	print("Attract: %s %s in %d rounds" % [encounter_id, battle.outcome, battle.round_num])
	if battle.outcome == "victory":
		_continue_campaign()
	else:
		get_tree().reload_current_scene()


## For recording a clip: straight into the fight, autoplay at normal speed.
func _demo() -> void:
	for i in 120:
		await get_tree().process_frame
	_start_combat()
	for i in 20000:
		await get_tree().process_frame
		if battle.outcome != "" and not busy:
			break
	for i in 240:
		await get_tree().process_frame
	print("Demo: %s in %d rounds" % [battle.outcome, battle.round_num])
	get_tree().quit()


## Portrait: the side panel's contents in bands above and below the board.
const BAND_TOP := 150.0
const BAND_BOTTOM := 790.0


func _draw_portrait() -> void:
	var cv := portrait_ctl
	var mid := VIEW.x / 2.0
	cv.draw_rect(Rect2(0, 0, VIEW.x, BAND_TOP), Color(Pal.INK, 0.92))
	cv.draw_rect(Rect2(0, BAND_TOP - 1, VIEW.x, 1), Pal.BRASS1)
	cv.draw_rect(Rect2(0, BAND_BOTTOM, VIEW.x, VIEW.y - BAND_BOTTOM), Color(Pal.INK, 0.92))
	cv.draw_rect(Rect2(0, BAND_BOTTOM, VIEW.x, 1), Pal.BRASS1)
	_text_c(cv, Vector2(mid, 18), "THE SECOND ACT", Pal.BRASS4, 2)
	if phase != Phase.EXPLORE:
		_text_c(cv, Vector2(mid, 44), "Round %d" % battle.round_num, Pal.SLATE3)
	if caption_who != "":
		_text_c(cv, Vector2(mid, 78), caption_who, caption_who_color, 2)
	if caption_what != "":
		_text_c(cv, Vector2(mid, 108), caption_what, caption_color, 2)
	var y := BAND_BOTTOM + 10.0
	for i in party.size():
		_draw_card(cv, party[i], Rect2(8, y + i * (CARD_H + 2), PANEL_W - 6, CARD_H))
	_draw_order(cv, Rect2(242, y, VIEW.x - 250, 36))
	_draw_log(cv, Rect2(242, y + 42, VIEW.x - 250, VIEW.y - y - 50))


## What is happening now, in words, for the portrait band: whose turn, and the
## spell or weapon in use.
func _caption(e: Dictionary) -> void:
	var who: Creature = e.get("who")
	if trailer_mode and String(e["type"]) in ["turn", "spell", "power", "attack", "reveal", "down"]:
		print("  %5.1fs  %-7s %s %s" % [time, String(e["type"]), who.name if who != null else "", String(e.get("spell", e.get("power", (e.get("weapon", {}) as Dictionary).get("name", ""))))])
	match String(e["type"]):
		"turn":
			caption_who = who.name
			caption_who_color = Pal.BLUE3 if who.side == "party" else Pal.VEL4
			caption_what = ""
		"spell", "power":
			var p := battle.power(String(e.get("spell", e.get("power", ""))))
			caption_what = String(p.get("name", ""))
			caption_color = fx.color(String(fx.element(String(e.get("element", Powers.element(p)))).get("color", "PURP3")))
		"attack":
			var w: Dictionary = e.get("weapon", {})
			if not String(w.get("id", "")).begins_with("spell:"):
				caption_what = String(w.get("name", "Attack"))
				caption_color = Pal.BONE
		"reveal":
			caption_who = who.name
			caption_who_color = Pal.VEL4
			caption_what = "It unfolds"
			caption_color = Pal.PURP3


## The trailer: a minute of the game for video. The fight is real (the rules,
## the dice, the foes' choices); only the Archivist's spells are picked in an
## order that shows each kind of effect, with a look through a hero's eyes and a
## glance at the map along the way.
const TRAILER_SPELLS := ["mirror_image", "fireball", "cone_of_cold", "haste", "ray_of_frost", "magic_missile", "acid_splash"]


func _trailer() -> void:
	# The three views first: the map, the board, then a hero's eyes.
	_show_banner("", "", 0.0)
	_set_mode(Mode.MAP)
	await _pause(2.4)
	_set_mode(Mode.TACTICAL)
	await _pause(2.6)
	_set_mode(Mode.FIRST_PERSON)
	_show_banner("THE SECOND ACT", String(enc.get("intro", "")), 5.0)
	var look := create_tween()
	yaw = 0.45
	look.tween_property(self, "yaw", -0.12, 3.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	look.tween_property(self, "yaw", 0.0, 1.0).set_trans(Tween.TRANS_SINE)
	await look.finished
	var w_key := InputEventKey.new()
	w_key.keycode = KEY_W
	w_key.physical_keycode = KEY_W
	w_key.pressed = true
	Input.parse_input_event(w_key)
	for i in 1200:
		await get_tree().process_frame
		if phase != Phase.EXPLORE:
			break
	w_key.pressed = false
	Input.parse_input_event(w_key)
	if phase == Phase.EXPLORE:
		_start_combat()
	await _wait_idle()
	busy = true
	var spells: Array = TRAILER_SPELLS.duplicate()
	var looked := false
	var mapped := false
	while battle.outcome == "":
		var c := battle.current()
		if c == null:
			break
		var used := false
		if c.side == "party" and c.caster_level > 0 and c.hp >= 0 and not c.cannot_act() and not c.is_panicked():
			for k in spells.size():
				var id := String(spells[k])
				var u := battle.best_use_of(c, id)
				if u.is_empty():
					continue
				spells.remove_at(k)
				battle.call("_do_use", c, u)
				if battle.outcome == "" and battle.current() == c:
					battle.end_turn()
				used = true
				break
		if not used:
			# The cloaker unfolding, seen through the Warden's eyes.
			if c.id == "cloaker" and bool(c.memory.get("disguised", false)) and not looked:
				looked = true
				eye_owner = party[0]
				_set_mode(Mode.FIRST_PERSON)
				_look_at(c)
				create_tween().tween_property(cam_fp, "fov", 34.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				await _pause(1.2)
			battle.run_ai_turn()
		await _pause(0.3)
		await _play_events()
		if mode == Mode.FIRST_PERSON:
			await _pause(0.9)
			cam_fp.fov = 70.0
			_set_mode(Mode.TACTICAL)
		_after_change()
		if not mapped and battle.round_num >= 2:
			mapped = true
			_set_mode(Mode.MAP)
			await _pause(1.8)
			_set_mode(Mode.TACTICAL)
	caption_who = ""
	caption_what = ""
	await _pause(2.6)
	_show_banner("THE SECOND ACT", "", 0.0)
	await _pause(4.0)
	print("Trailer: %s in %d rounds, %.1f s" % [battle.outcome, battle.round_num, time])
	get_tree().quit()


# --- The release reel (--reel, campaign/reel.gd) --------------------------------

## A chapter's name, low on the world view, while the reel cuts through it.
var reel_tag := ""
var reel_tag_alpha := 0.0


func _reel() -> void:
	var s := Reel.current()
	var until := time + float(s.get("seconds", 5.0))
	if String(s.get("part", "")) == "feature":
		_reel_feature(until)
		await _reel_until(until - 0.8)
		await _curtain_down()
	else:
		_reel_montage(s, until)
		await _reel_until(until)
	reel_cut = true
	# The curtain call reads the reel's own fights.
	var felled := 0
	for c in battle.creatures:
		if c.side != "party" and c.hp <= 0:
			felled += 1
	Campaign.record["rounds"] = int(Campaign.record.get("rounds", 0)) + battle.round_num
	Campaign.record["foes"] = int(Campaign.record.get("foes", 0)) + felled
	for h in party:
		if h.sanity != null:
			Campaign.sanity[hero_id[h]] = h.sanity.current
	Reel.next(get_tree())


## Set when the reel cuts away, so the fight still playing stops.
var reel_cut := false


func _reel_until(until: float) -> void:
	while time < until:
		await get_tree().process_frame


func _draw_reel_tag(cv: Control) -> void:
	if reel_tag == "" or reel_tag_alpha <= 0.0:
		return
	var area := _world_rect()
	var parts := reel_tag.split("\n")
	var cx := roundf(area.get_center().x)
	var sz := StageArt.title_size(parts[1], 1)
	var h := 26.0 + sz.y
	var y := roundf(area.end.y - h - (40.0 if VIEW.x > VIEW.y else 150.0))
	var a := reel_tag_alpha
	cv.draw_rect(Rect2(area.position.x, y - 8, area.size.x, h + 14), Color(Pal.VOID, 0.72 * a))
	cv.draw_rect(Rect2(area.position.x, y - 8, area.size.x, 1), Color(Pal.BRASS2, a))
	cv.draw_rect(Rect2(area.position.x, y + h + 5, area.size.x, 1), Color(Pal.BRASS2, a))
	var tw := PixelFont.width(parts[0])
	_text(cv, Vector2(cx - tw / 2.0, y), parts[0], Color(Pal.BRASS3, a))
	StageArt.title(cv, parts[1], Vector2(cx, y + 14), 1, a)


func _reel_tag_show(text: String, seconds: float = 0.0) -> void:
	reel_tag = text
	reel_tag_alpha = 0.0
	var tw := create_tween()
	tw.tween_property(self, "reel_tag_alpha", 1.0, 0.25)
	if seconds > 0.0:
		tw.tween_interval(seconds)
		tw.tween_property(self, "reel_tag_alpha", 0.0, 0.4)


func _reel_chapter_tag() -> String:
	var ch := Campaign.current()
	return "CHAPTER %s\n%s" % [String(ch.get("numeral", "")), String(ch.get("title", "")).to_upper()]


## Chapter I up close: the curtain goes up on the hero's eyes, the company
## walks in, and the fight is played with the Archivist's spells picked to show
## each kind of effect, a glance at the map, and a look at the thing that is
## not what it seems.
func _reel_feature(until: float) -> void:
	_show_banner("", "", 0.0)
	await _curtain_up()
	_reel_tag_show(_reel_chapter_tag(), 2.4)
	yaw = 0.3
	create_tween().tween_property(self, "yaw", 0.0, 1.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await _pause(0.8)
	_walk_on()
	var waited := 0
	while phase == Phase.EXPLORE and waited < 600:
		await get_tree().process_frame
		waited += 1
	if phase == Phase.EXPLORE:
		_start_combat()
	await _wait_idle()
	await _reel_fight(until, TRAILER_SPELLS.duplicate(), true)


## Another chapter in a few seconds. The fight's first turns are played out
## unseen, so the clip opens mid-fight on the Archivist's turn, with a spell
## that shows; on the board, or through the Warden's eyes at the worst foe.
func _reel_montage(s: Dictionary, until: float) -> void:
	_show_banner("", "", 0.0)
	autoplay = true
	phase = Phase.COMBAT
	battle.begin()
	_set_mode(Mode.TACTICAL)
	var turns := 0
	var least := int(s.get("preroll", 4))
	while battle.outcome == "" and turns < least + battle.creatures.size():
		var c := battle.current()
		if c == null:
			break
		if turns >= least and c.side == "party" and c.caster_level > 0 and c.hp >= 0 and not c.cannot_act() and not c.is_panicked():
			break
		battle.run_ai_turn()
		turns += 1
	ev_index = battle.events.size()
	_sync_all()
	_update_hud()
	_after_change()
	sound.ambience(_ambience("combat"), 0.3)
	_reel_tag_show(_reel_chapter_tag())
	if String(s.get("view", "board")) == "eyes":
		var worst: Creature = null
		for c in battle.creatures:
			if c.side == "foes" and c.hp > 0 and (worst == null or c.hp_max > worst.hp_max):
				worst = c
		# Through the eyes of whoever stands nearest it.
		eye_owner = party[0]
		if worst != null:
			for h in party:
				if h.hp > 0 and h.position.distance_to(worst.position) < eye_owner.position.distance_to(worst.position):
					eye_owner = h
		_set_mode(Mode.FIRST_PERSON)
		if worst != null:
			_look_at(worst)
			create_tween().tween_property(cam_fp, "fov", 46.0, until - time).set_trans(Tween.TRANS_SINE)
	busy = true
	await _reel_fight(until, s.get("spells", []).duplicate(), false)


## The fight as the trailer plays it: real rules and dice and foes' choices,
## with the Archivist's spells taken from a list while it lasts.
func _reel_fight(until: float, spells: Array, look_cloaker: bool) -> void:
	busy = true
	var looked := false
	var mapped := false
	var keep_mode := mode
	while battle.outcome == "" and time < until and not reel_cut:
		var c := battle.current()
		if c == null:
			break
		var used := false
		if c.side == "party" and c.caster_level > 0 and c.hp >= 0 and not c.cannot_act() and not c.is_panicked():
			for k in spells.size():
				var id := String(spells[k])
				var u := battle.best_use_of(c, id)
				if u.is_empty():
					continue
				spells.remove_at(k)
				battle.call("_do_use", c, u)
				if battle.outcome == "" and battle.current() == c:
					battle.end_turn()
				used = true
				break
		if not used:
			if look_cloaker and c.id == "cloaker" and bool(c.memory.get("disguised", false)) and not looked:
				looked = true
				eye_owner = party[0]
				_set_mode(Mode.FIRST_PERSON)
				_look_at(c)
				create_tween().tween_property(cam_fp, "fov", 34.0, 2.4).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
				await _pause(1.2)
			battle.run_ai_turn()
		await _pause(0.2)
		await _play_events()
		if reel_cut:
			return
		if look_cloaker and mode == Mode.FIRST_PERSON:
			await _pause(0.8)
			cam_fp.fov = _fp_fov()
			_set_mode(Mode.TACTICAL)
		elif mode != keep_mode:
			_set_mode(keep_mode)
		_after_change()
		if look_cloaker and not mapped and looked and time < until - 4.0:
			mapped = true
			_set_mode(Mode.MAP)
			await _pause(1.5)
			_set_mode(Mode.TACTICAL)


## Turns the first-person view toward a creature.
func _look_at(t: Creature) -> void:
	var d := _center_of(t) - fp_pos
	yaw = atan2(-d.x, -d.z)
	pitch = clampf(atan2(d.y + 1.0, Vector2(d.x, d.z).length()), -0.6, 0.4)


## Every kind of effect in turn, on the real board: projectiles, rays, each area
## shape, weapon kinds, hits, misses, crits, lasting effects and a fall. The
## events are the battle's own kinds and go through the same FxPlan as a fight,
## so this is how a new spell or monster's look and sound gets checked.
func _showcase() -> void:
	for i in 90:
		await get_tree().process_frame
	_start_combat()
	await _wait_idle()
	busy = true
	var warden: Creature = party[0]
	var wizard: Creature = party[1]
	var rogue: Creature = party[2]
	var acolytes: Array[Creature] = []
	var cloaker: Creature = null
	for c in battle.creatures:
		if c.side == "foes":
			if c.id == "cloaker":
				cloaker = c
			else:
				acolytes.append(c)
	# Gather the acolytes: one in the Warden's face, a knot of four ahead, one
	# off to the side.
	var knot := warden.position + Vector2i(1, -6)
	var spots: Array[Vector2i] = [warden.position + Vector2i(-1, -1), knot, knot + Vector2i(-1, 0), knot + Vector2i(1, 1),
		knot + Vector2i(0, -1), warden.position + Vector2i(-4, -3)]
	for i in mini(acolytes.size(), spots.size()):
		acolytes[i].position = spots[i]
	_sync_all()
	await _pause(0.8)
	var near: Creature = acolytes[0]
	var far: Creature = acolytes[1]
	await _show("Magic Missile: force darts, one per two levels", [
		{"type": "spell", "who": wizard, "spell": "magic_missile", "target": far, "element": "force"},
		{"type": "damage", "who": far, "amount": 14, "source": wizard}])
	await _show("Scorching Ray: fire rays, an attack roll each", [
		{"type": "spell", "who": wizard, "spell": "scorching_ray", "target": far, "element": "fire"},
		_spell_attack(wizard, far, "scorching_ray", true, 15), _spell_attack(wizard, far, "scorching_ray", false, 0)])
	await _show("Ray of Frost and Acid Splash", [
		{"type": "spell", "who": wizard, "spell": "ray_of_frost", "target": acolytes[5], "element": "cold"},
		_spell_attack(wizard, acolytes[5], "ray_of_frost", true, 3),
		{"type": "spell", "who": wizard, "spell": "acid_splash", "target": acolytes[5], "element": "acid"},
		_spell_attack(wizard, acolytes[5], "acid_splash", true, 2)])
	for id in ["fireball", "lightning_bolt", "cone_of_cold", "ice_storm"]:
		var p := battle.power(id)
		var shape := String(((p["use"] as Dictionary).get("area", {}) as Dictionary).get("shape", ""))
		var el := Powers.element(p)
		var squares := battle.power_area(wizard, id, knot)
		var evs: Array[Dictionary] = [{"type": "spell", "who": wizard, "spell": id, "target": null, "point": knot, "element": el},
			{"type": "area", "who": wizard, "spell": id, "squares": squares, "element": el}]
		for c in acolytes:
			if c.position in squares:
				evs.append({"type": "damage", "who": c, "amount": 20 + c.position.x, "source": wizard})
		await _show("%s: %s, %s" % [String(p["name"]), el, shape], evs)
	await _show("Weapons: longsword hit, critical, miss", [
		_weapon_attack(warden, near, {"hit": true, "damage": 13}),
		_weapon_attack(warden, near, {"hit": true, "crit": true, "damage": 29}),
		_weapon_attack(warden, near, {"hit": false})])
	await _show("Ranged: a hit with sneak attack, then a miss", [
		_weapon_attack(rogue, acolytes[5], {"hit": true, "damage": 17, "sneak_damage": 10}, true),
		_weapon_attack(rogue, acolytes[5], {"hit": false}, true)])
	await _show("A foe's sickle-knife on the Warden", [
		_weapon_attack(near, warden, {"hit": true, "damage": 6}),
		_weapon_attack(near, warden, {"hit": false})])
	for pair in [[wizard, "haste", warden], [wizard, "stoneskin", warden], [wizard, "mirror_image", wizard], [wizard, "invisibility", rogue]]:
		var p2 := battle.power(String(pair[1]))
		var step: Dictionary = ((p2["use"] as Dictionary)["steps"] as Array)[0]
		Powers.apply_effect(battle, pair[0], String(pair[1]), p2, step, pair[2], 10, 0)
	await _show("Lasting effects: haste, stoneskin, mirror image, invisibility", [])
	for pair in [["paralyzed", acolytes[3]], ["panicked", acolytes[2]]]:
		Powers.apply_effect(battle, wizard, String(pair[0]), {}, {"do": "effect", "condition": pair[0], "rounds": 3}, pair[1], 10, 0)
	await _show("Conditions: paralyzed (held still), panicked (trembling)", [])
	if cloaker != null:
		cloaker.position = warden.position + Vector2i(3, -2)
		_sync_all()
		battle.call("_reveal", cloaker)
		await _show("The cloaker unfolds", [])
		var moan := battle.power("moan_fear")
		await _show("Moan: a mind power around the cloaker", [
			{"type": "power", "who": cloaker, "power": "moan_fear", "element": Powers.element(moan)},
			{"type": "area", "who": cloaker, "spell": "moan_fear", "squares": battle.power_area(cloaker, "moan_fear", cloaker.position), "element": Powers.element(moan)}])
		var bite: Dictionary = {}
		for atk in cloaker.monster_attacks:
			if String((atk as Dictionary).get("name", "")).to_lower().begins_with("bite"):
				bite = atk
		await _show("Natural attacks: tail slap, bite", [
			{"type": "attack", "who": cloaker, "target": warden, "report": {"hit": true, "damage": 7}, "weapon": cloaker.main_weapon},
			{"type": "attack", "who": cloaker, "target": warden, "report": {"hit": true, "damage": 5}, "weapon": bite}])
	near.hp = -1
	await _show("A foe falls", [
		_weapon_attack(warden, near, {"hit": true, "damage": 40}),
		{"type": "down", "who": near}])
	for i in 60:
		await get_tree().process_frame
	print("Showcase done")
	get_tree().quit()


func _show(caption: String, evs: Array) -> void:
	_show_banner("", caption, 2.2)
	await _pause(0.5)
	for e in evs:
		battle.events.append(e)
	await _play_events()
	await _pause(1.2)


func _spell_attack(a: Creature, t: Creature, id: String, hit: bool, dmg: int) -> Dictionary:
	return {"type": "attack", "who": a, "target": t, "report": {"hit": hit, "damage": dmg}, "weapon": {"id": "spell:" + id, "kind": "ray"}}


func _weapon_attack(a: Creature, t: Creature, report: Dictionary, ranged: bool = false) -> Dictionary:
	return {"type": "attack", "who": a, "target": t, "report": report, "weapon": battle.weapon_for(a, ranged)}


func _cloaker_hidden() -> bool:
	for c in battle.creatures:
		if c.id == "cloaker":
			return bool(c.memory.get("disguised", false))
	return false


# --- Blessings, wards and set dressing (rules/omens.gd, art/atmosphere.gd) --------

func _build_atmosphere(layout: Array) -> void:
	var s: Dictionary = enc.get("set", {})
	atmosphere = Atmosphere.new()
	add_child(atmosphere)
	atmosphere.build(self, tall_root, omens.get("mood", {}), layout, Vector2(width_m, depth_m), stage_m, SQ, float(s.get("wall_h", WALL_H)))
	env.ssao_enabled = true
	env.ssao_radius = 1.3
	env.ssao_intensity = 1.45
	env.glow_intensity = 0.65
	if layout.is_empty():
		env.volumetric_fog_density *= 1.4


func _build_lecterns() -> void:
	for b in blessings:
		var root := Node3D.new()
		add_child(root)
		root.position = _sq_center(Omens.square(b))
		_box(root, Vector3(0.50, 0.12, 0.50), Vector3(0, 0.06, 0), Tex.material("gilt"), false)
		_box(root, Vector3(0.14, 0.80, 0.14), Vector3(0, 0.50, 0), Tex.material("wainscot"), false)
		_box(root, Vector3(0.65, 0.10, 0.44), Vector3(0, 0.93, 0), Tex.material("gilt"), false)
		_box(root, Vector3(0.50, 0.03, 0.34), Vector3(0, 1.0, 0), Tex.material("papers"), false)
		_flame(root, Vector3(0.24, 1.14, 0), 0.8)
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.6, 0.35)
		light.light_energy = 0.8
		light.omni_range = 3.0
		light.position = Vector3(0, 1.4, 0)
		root.add_child(light)
		lecterns.append(root)


func _lectern_live() -> bool:
	return phase == Phase.EXPLORE and blessing_taken < 0 and not blessings.is_empty()


## The lectern whose stand is under the pointer in first person, or -1.
func _lectern_at(screen: Vector2) -> int:
	if not _lectern_live() or mode != Mode.FIRST_PERSON:
		return -1
	var best := -1
	var best_d := INF
	for i in lecterns.size():
		var foot := lecterns[i].position
		if cam_fp.is_position_behind(foot) or cam_fp.is_position_behind(foot + Vector3(0, 1.3, 0)):
			continue
		var a := cam_fp.unproject_position(foot)
		var b := cam_fp.unproject_position(foot + Vector3(0, 1.3, 0))
		var half := maxf(8.0, absf(a.y - b.y) * 0.3)
		var d := foot.distance_to(fp_pos)
		if Rect2(b.x - half, b.y, half * 2.0, a.y - b.y).has_point(screen) and d < best_d:
			best = i
			best_d = d
	return best


## A click while exploring: to a lectern and take its blessing, or just walk.
func _explore_click(sq: Vector2i) -> void:
	if _lectern_live():
		for i in blessings.size():
			var at := Omens.square(blessings[i])
			if at != sq:
				continue
			if Grid.distance_squares(_camera_square(), at) <= 1:
				_take_blessing(i)
				return
			# Stop a square short, so the lectern stays in view.
			var path := _find_path(_camera_square(), at)
			if path.size() >= 2:
				_walk_to(path[path.size() - 2])
				blessing_goal = i
			return
	_walk_to(sq)


func _take_blessing(i: int) -> void:
	blessing_goal = -1
	if not _lectern_live():
		return
	blessing_taken = i
	var b: Dictionary = blessings[i]
	var n := int(b["rounds"])
	_show_banner(String(b["name"]).to_upper(), "%s for the whole company, for their first %d turns of the fight." % [String(b["hint"]), n], 4.0)
	sound.ui(String((fx_style.get("ui", {}) as Dictionary).get("open", "")))
	for k in lecterns.size():
		lecterns[k].visible = k == i
	_update_hud()


## E, or a click on the ward beside the acting hero.
func _use_omen() -> void:
	if busy or show_help:
		return
	if _lectern_live():
		var near := Omens.nearest(blessings, _camera_square())
		if near >= 0:
			_take_blessing(near)
		else:
			_message("Stand beside a lectern first.")
		return
	var c := battle.current()
	if phase != Phase.COMBAT or not targeting.is_empty() or not battle.wards_enabled() or not _player_controls(c):
		return
	if battle.ward_near(c).x < 0:
		_message("Stand beside a %s first." % String(battle.ward_def["name"]))
	elif not battle.can_standard(c):
		_message("Silencing it takes a standard action.")
	else:
		_act(func() -> void:
			if battle.silence_ward(c):
				_sync_ward_props()
				_message("The %s goes dark." % String(battle.ward_def["name"])))


func _build_ward_props() -> void:
	if battle.wards.is_empty():
		return
	var dark := Tex.material("gilt", Color(0.65, 0.64, 0.78))
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = ward_color
	glow.emission_enabled = true
	glow.emission = ward_color
	glow.emission_energy_multiplier = 2.1
	for ward in battle.wards:
		var root := Node3D.new()
		add_child(root)
		root.position = _sq_center(ward)
		ward_props[ward] = root
		_box(root, Vector3(0.52, 0.12, 0.52), Vector3(0, 0.06, 0), dark, false)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.44
		ring.outer_radius = 0.52
		ring.rings = 18
		ring.ring_segments = 6
		var ember := SphereMesh.new()
		ember.radius = 0.14
		ember.height = 0.42
		ember.radial_segments = 6
		ember.rings = 3
		for part: Array in [[ring, 0.10], [ember, 0.32]]:
			var mi := MeshInstance3D.new()
			mi.mesh = part[0]
			mi.material_override = glow
			mi.position = Vector3(0, part[1], 0)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
		var light := OmniLight3D.new()
		light.light_color = ward_color
		light.light_energy = 1.1
		light.omni_range = 3.0
		light.position = Vector3(0, 0.5, 0)
		root.add_child(light)


func _sync_ward_props() -> void:
	for ward in ward_props:
		(ward_props[ward] as Node3D).visible = battle.wards.has(ward) and phase != Phase.OVER


## On the board: the lecterns' names while exploring, the wards and their count
## to the next curse in a fight.
func _draw_omens(cv: CanvasItem) -> void:
	if _lectern_live():
		for b in blessings:
			var sq := Omens.square(b)
			if sq == hover_sq or Grid.distance_squares(_camera_square(), sq) <= 1:
				var at := cam_tac.unproject_position(_sq_center(sq, 1.5)).round()
				_text_c(cv, at - Vector2(0, 20), String(b["name"]), Pal.BONE)
				_text_c(cv, at - Vector2(0, 10), String(b["hint"]), Pal.MIST)
		return
	if phase != Phase.COMBAT or not battle.wards_enabled() or trailer_mode or Reel.active:
		return
	var line := "The %s are silent." % String(battle.ward_def["plural"])
	if not battle.wards.is_empty():
		var next := battle.round_num + 3 - battle.round_num % 3
		line = "%s left: %d   Next curse: round %d" % [String(battle.ward_def["plural"]).capitalize(), battle.wards.size(), next]
		if battle.round_num % 3 == 2:
			line = "%s next round (%s): leave the marked ground" % [String(battle.ward_def["curse"]), String(battle.ward_def["hint"])]
	for ward in battle.wards:
		var p := cam_tac.unproject_position(_sq_center(ward, 0.15)).round()
		if game_rect.grow(-8).has_point(p):
			cv.draw_arc(p, 13.0 + sin(time * 3.0) * 1.5, 0.0, TAU, 24, ward_color, 2.0)
	var area := _world_rect()
	var w := PixelFont.width(line) + 16.0
	var r := Rect2(roundf(area.get_center().x - w / 2.0), (BAND_H + 28.0) if screens else 8.0, w, 17)
	cv.draw_style_box(_style("panel"), r)
	_text(cv, r.position + Vector2(8, 5), line, Pal.BONE if not battle.wards.is_empty() else Pal.GREEN3)


## --omencheck: takes a blessing and silences a ward with the mouse, as a player
## would, and checks both did what they say. --shots' folder gets the pictures.
func _omencheck() -> void:
	var fails: Array[String] = []
	var check := func(what: String, good: bool) -> void:
		print("Omen check: %s  %s: %s" % ["ok  " if good else "FAIL", encounter_id, what])
		if not good:
			fails.append(what)
	for i in 90:
		await get_tree().process_frame
	_hide_banner()
	await _capture(encounter_id + "_lecterns.png", "omens")
	var seen := 0
	for i in lecterns.size():
		var top := lecterns[i].position + Vector3(0, 0.9, 0)
		if not cam_fp.is_position_behind(top) and game_rect.has_point(cam_fp.unproject_position(top)):
			seen += 1
	check.call("%d of 3 lecterns in view from the start" % seen, seen >= 1 or encounter_id == "the_house")
	_set_mode(Mode.TACTICAL)
	await get_tree().process_frame
	var want := Omens.square(blessings[1])
	await _push_click(world_vp, cam_tac.unproject_position(_sq_center(want, 0.0)))
	for i in 900:
		if blessing_taken >= 0:
			break
		await get_tree().process_frame
	check.call("clicking a lectern walks there and takes its blessing", blessing_taken == 1)
	check.call("still exploring afterwards", phase == Phase.EXPLORE)
	var will := party[0].save_total("will")
	_start_combat()
	await _wait_idle()
	check.call("the blessing raises Will saves in the fight", party[0].save_total("will") == will + 2)
	var c := await _wait_for_hero_turn()
	await _wait_idle()
	if c == null:
		check.call("a hero got a turn", false)
	else:
		# Stand the acting hero beside a ward, then click the ward.
		var ward := battle.wards[0]
		for d in [Vector2i(0, 1), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(1, 1), Vector2i(0, -1)]:
			var sq: Vector2i = ward + d
			if battle.in_bounds(sq) and not battle.blocked.has(sq) and battle.occupant(sq) == null:
				c.position = sq
				break
		(tokens[c] as Node3D).position = _center_of(c)
		battle.round_num = 2
		# A foe may already have cost this hero the action; the check needs it.
		battle.turn["standard"] = true
		_after_change()
		_follow(c)
		for i in 60:
			await get_tree().process_frame
		await _capture(encounter_id + "_wards.png", "omens")
		check.call("the hint offers the ward", _hint().begins_with("Click the " + String(battle.ward_def["name"])))
		await _push_click(world_vp, cam_tac.unproject_position(_sq_center(ward, 0.0)))
		await _wait_idle()
		check.call("clicking the ward silences it", battle.wards.size() == 1 and not battle.wards.has(ward))
		check.call("its light goes out", not (ward_props[ward] as Node3D).visible)
	print("Omen check: %s %s" % [encounter_id, "PASSED" if fails.is_empty() else "FAILED"])
	get_tree().quit(0 if fails.is_empty() else 1)
