extends Control
## The campaign's screens between fights: the title and its menu, the
## prologue, each chapter's card, what came of the last chapter, the curtain
## call after the last victory, and the epilogue. Text comes from
## data/campaign.json; where the campaign stands is in Campaign
## (campaign/campaign.gd). Drawn on the same 960 x 540 pixel grid and palette
## as the encounters, on the Arcady's stage (art/stage_art.gd): the title opens
## its curtain on Carcosa, and starting a chapter closes it over the chapter's
## name while the chapter loads.
##
## --attract plays the whole campaign by itself, over and over (add --once to
## quit after the epilogue), for a screen that runs unattended.
##
## Command-line options meant for the encounter scene (--demo, --trailer,
## --screenshot, --showcase, --shots, --encounter, --export-sounds) skip
## straight to it, so the tools that drive the game keep working.

const RENDER := Vector2(960, 540)
const ENCOUNTER_SCENE := "res://scenes/encounter/house.tscn"
const PASS_THROUGH := ["--demo", "--trailer", "--screenshot", "--showcase", "--shots", "--encounter", "--export-sounds", "--autoplay"]
const MENU_ALL := ["New campaign", "Continue", "Chapters", "Screens", "Quit"]
## The browser build has no Quit: a web page cannot close its own tab.
var MENU: Array = MENU_ALL.filter(func(item: String) -> bool: return item != "Quit" or not OS.has_feature("web"))

var font: FontFile
var font_big: FontFile
var sound: SoundBank
var fx_style: Dictionary = {}
var time := 0.0
var menu_index := 0
var picking_chapter := false
var chapter_index := 0
var item_rects: Array[Rect2] = []
## The small "Title" link on the screens between fights.
var back_rect := Rect2()
var screen_time := 0.0
var last_screen := ""
const ATTRACT_SECONDS := {"title": 5.0, "prologue": 9.0, "card": 9.0, "after": 7.0, "finale": 9.0, "epilogue": 10.0}
## How far the house curtain is open (0 closed, 1 tied back).
var curtain := 0.0
## The menu and the text panels fade in once the curtain is open.
var ui_alpha := 1.0
var menu_alpha := 0.0
## A chapter is starting: the curtain closes, then its name hangs on it while
## the chapter loads.
var loading := false
var loading_card := false
## Seconds since the curtain call began.
var finale_t := 0.0
## The release reel's part here (campaign/reel.gd): "intro" or "finale", and
## its words under the logo and on the end card.
var reel_part := ""
var reel_super := 0.0
var end_card := false
## The view: 960 x 540, or 540 x 960 when recorded for a portrait video.
var vs := RENDER


func _ready() -> void:
	Campaign.carry_over_old_save()
	var args := OS.get_cmdline_user_args()
	for a in args:
		if PASS_THROUGH.has(a):
			get_tree().change_scene_to_file.call_deferred(ENCOUNTER_SCENE)
			return
	# --preview SCREEN [--chapter N]: open on one screen with sample results,
	# for checking the layout (prologue, card, after, epilogue, chapters).
	var pi := args.find("--preview")
	if pi >= 0 and pi + 1 < args.size() and last_screen == "":
		Campaign.active = true
		Campaign.save_path = "user://preview.json"
		var ci := args.find("--chapter")
		Campaign.chapter = int(args[ci + 1]) if ci >= 0 and ci + 1 < args.size() else 0
		Campaign.sanity = {"warden": 41, "archivist": 18, "understudy": 33}
		Campaign.last_result = {"chapter": maxi(0, Campaign.chapter - 1), "fallen": ["The Archivist returns, 4 Sanity lighter."], "sanity": Campaign.sanity.duplicate()}
		Campaign.screen = args[pi + 1]
		if Campaign.screen == "chapters":
			Campaign.screen = "title"
			picking_chapter = true
		if Campaign.screen == "loading":
			Campaign.screen = "card"
			loading = true
			loading_card = true
		if Campaign.screen == "splash":
			Campaign.screen = "title"
		if Campaign.screen == "finale" and Campaign.record.is_empty():
			Campaign.record = {"rounds": 41, "foes": 52, "returns": 2}
	if args.has("--titlecheck"):
		Campaign.save_path = "user://titlecheck.json"
		_titlecheck.call_deferred()
	if args.has("--reel") and not Reel.active:
		Reel.begin()
	if Reel.active:
		reel_part = String(Reel.current().get("part", ""))
		Campaign.screen = "finale" if reel_part == "finale" else "title"
		last_screen = Campaign.screen
		curtain = 0.0
	if args.has("--attract") and not Campaign.attract:
		Campaign.attract = true
		Campaign.save_path = "user://attract.json"
		Campaign.screen = "title"
	vs = get_viewport().get_visible_rect().size
	size = vs
	# The whole screen is drawn here; let clicks through to _unhandled_input.
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if args.has("--windowed"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	font = PixelFont.font()
	font_big = PixelFont.font_hi()
	fx_style = FxPlan.load_style()
	sound = SoundBank.new()
	add_child(sound)
	if args.has("--mute"):
		sound.set_muted(true)
	sound.ambience(String((fx_style.get("ambience", {}) as Dictionary).get("explore", "")), 3.0)
	_build_post()
	var img := Sprites.cursor()
	var s := clampi(int(DisplayServer.window_get_size().y / RENDER.y), 1, 8)
	img.resize(img.get_width() * s, img.get_height() * s, Image.INTERPOLATE_NEAREST)
	Input.set_custom_mouse_cursor(ImageTexture.create_from_image(img), Input.CURSOR_ARROW, Vector2.ZERO)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	ScreenSetup.read_args()
	if not args.has("--windowed"):
		ScreenSetup.place_main_window(true)
	menu_index = 1 if Campaign.has_save() else 0
	# The game opens on the closed curtain (the boot splash is the same
	# picture), and the curtain goes up.
	if Reel.active:
		_reel.call_deferred()
	elif not (pi >= 0 and pi + 1 < args.size() and args[pi + 1] in ["splash", "loading"]):
		_raise_curtain(0.45)


func _raise_curtain(delay: float) -> void:
	curtain = 0.0
	menu_alpha = 0.0
	var tw := create_tween()
	tw.tween_interval(delay)
	tw.tween_callback(func() -> void: sound.play("curtain"))
	tw.tween_property(self, "curtain", 1.0, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "menu_alpha", 1.0, 0.5)


## The same palette pass as the encounters, so text and sky dither alike.
func _build_post() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 1
	add_child(layer)
	var rect := ColorRect.new()
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.size = RENDER
	var mat := ShaderMaterial.new()
	mat.shader = load("res://art/post.gdshader")
	mat.set_shader_parameter("palette", Pal.all())
	mat.set_shader_parameter("palette_size", Pal.all().size())
	rect.material = mat
	layer.add_child(rect)


func _process(delta: float) -> void:
	time += delta
	if Campaign.screen != last_screen:
		var was := last_screen
		last_screen = Campaign.screen
		screen_time = 0.0
		_enter_screen(Campaign.screen, was)
	screen_time += delta
	finale_t += delta
	if Campaign.attract and screen_time > float(ATTRACT_SECONDS.get(Campaign.screen, 6.0)):
		screen_time = 0.0
		if Campaign.screen == "title":
			Campaign.new_game()
		elif Campaign.screen == "epilogue" and OS.get_cmdline_user_args().has("--once"):
			get_tree().quit()
		else:
			_accept()
	queue_redraw()


## Sound and curtain for a screen as it comes up.
func _enter_screen(now: String, was: String) -> void:
	if now == "finale":
		finale_t = 0.0
		if was != "":
			_raise_curtain(0.2)
		var tw := create_tween()
		tw.tween_interval(0.5)
		tw.tween_callback(func() -> void:
			sound.play("fanfare")
			sound.ambience("applause", 1.0))
	elif was == "finale":
		sound.ambience(String((fx_style.get("ambience", {}) as Dictionary).get("explore", "")), 2.0)


# --- Input ---------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if loading:
		return
	var key := event as InputEventKey
	if key != null and key.pressed and not key.echo:
		match key.keycode:
			KEY_UP, KEY_W:
				_move(-1)
			KEY_DOWN, KEY_S:
				_move(1)
			KEY_ENTER, KEY_KP_ENTER, KEY_SPACE:
				_accept()
			KEY_ESCAPE:
				_back()
			KEY_F11:
				var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	var motion := event as InputEventMouseMotion
	if motion != null:
		for i in item_rects.size():
			if item_rects[i].has_point(motion.position):
				if picking_chapter:
					chapter_index = i
				else:
					menu_index = i
		return
	var click := event as InputEventMouseButton
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_RIGHT:
		_back()
		return
	if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		if Campaign.screen != "title":
			if back_rect.has_point(click.position):
				_back()
			else:
				_accept()
			return
		for i in item_rects.size():
			if item_rects[i].has_point(click.position):
				if picking_chapter:
					chapter_index = i
				else:
					menu_index = i
				_accept()
				return


func _move(step: int) -> void:
	if Campaign.screen != "title":
		return
	sound.ui(String((fx_style.get("ui", {}) as Dictionary).get("click", "")))
	if picking_chapter:
		chapter_index = posmod(chapter_index + step, Campaign.chapters().size() + 1)
		return
	menu_index = posmod(menu_index + step, MENU.size())
	if menu_index == 1 and not Campaign.has_save():
		menu_index = posmod(menu_index + step, MENU.size())


func _accept() -> void:
	sound.ui(String((fx_style.get("ui", {}) as Dictionary).get("open", "")))
	match Campaign.screen:
		"title":
			if picking_chapter:
				if chapter_index >= Campaign.chapters().size():
					picking_chapter = false
					return
				Campaign.new_game()
				Campaign.chapter = chapter_index
				Campaign.screen = "card"
				picking_chapter = false
				return
			match MENU[menu_index]:
				"New campaign":
					Campaign.new_game()
				"Continue":
					if not Campaign.load_game():
						sound.ui(String((fx_style.get("ui", {}) as Dictionary).get("invalid", "")))
				"Chapters":
					picking_chapter = true
					chapter_index = 0
				"Screens":
					ScreenSetup.save(ScreenSetup.next(ScreenSetup.layout()))
					if not OS.get_cmdline_user_args().has("--windowed"):
						ScreenSetup.place_main_window(true)
				"Quit":
					get_tree().quit()
		"prologue", "after":
			Campaign.screen = "card"
		"card":
			_start_chapter()
		"finale":
			Campaign.screen = "epilogue"
		"epilogue":
			Campaign.active = false
			Campaign.screen = "title"


## The curtain comes down, the chapter's name hangs on it, and the chapter
## loads behind it (the last frame stays up while the next scene builds).
func _start_chapter() -> void:
	if loading:
		return
	loading = true
	Campaign.active = true
	sound.play("curtain")
	var tw := create_tween()
	tw.tween_property(self, "curtain", 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	await tw.finished
	loading_card = true
	queue_redraw()
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	await get_tree().process_frame
	get_tree().change_scene_to_file(ENCOUNTER_SCENE)


func _back() -> void:
	if picking_chapter:
		picking_chapter = false
	elif Campaign.screen != "title":
		Campaign.screen = "title"
		Campaign.active = false


# --- Drawing ---------------------------------------------------------------------

func _draw() -> void:
	if font == null:
		return
	item_rects.clear()
	back_rect = Rect2()
	var v := Rect2(Vector2.ZERO, vs)
	var r := StageArt.opening(v)
	if end_card:
		_draw_end_card(v, r)
		return
	if Campaign.screen == "finale":
		_draw_finale(v, r)
		return
	StageArt.vista(self, r, time, {"dim": 0.0 if Campaign.screen == "title" else 0.2})
	StageArt.curtain(self, r, curtain, time)
	if curtain < 1.0:
		StageArt.footlight_glow(self, r, 1.0 - curtain)
	StageArt.frame(self, v, r, time)
	if loading_card:
		_draw_loading(v, r)
		return
	if Campaign.screen == "title":
		StageArt.logo(self, v, curtain)
	if reel_part == "intro":
		_draw_reel_super(v, r)
		return
	if loading:
		return
	ui_alpha = menu_alpha if Campaign.screen == "title" else clampf(curtain * 3.0 - 2.0, 0.0, 1.0)
	match Campaign.screen:
		"title":
			_draw_title()
		"prologue":
			_draw_prologue()
		"card":
			_draw_card()
		"after":
			_draw_after()
		"epilogue":
			_draw_epilogue()
	ui_alpha = 1.0


func _draw_title() -> void:
	if ui_alpha <= 0.0:
		return
	var d := Campaign.data()
	var cx := RENDER.x / 2
	# Cassilda's song, two lines at a time.
	var ep: Dictionary = d.get("epigraph", {})
	var lines: Array = ep.get("lines", [])
	if lines.size() >= 2:
		var pairs := int(lines.size() / 2.0)
		var k := int(time / 6.0) % pairs
		var f := clampf(minf(fmod(time, 6.0), 6.0 - fmod(time, 6.0)) * 1.5, 0.0, 1.0)
		var keep := ui_alpha
		ui_alpha *= f
		_text_c(Vector2(cx, 168), String(lines[k * 2]), Pal.MIST)
		_text_c(Vector2(cx, 179), String(lines[k * 2 + 1]), Pal.MIST)
		ui_alpha = keep
		if ep.has("source"):
			_text_c(Vector2(cx, 193), String(ep["source"]), Pal.SLATE3)
	var my := 230.0
	if picking_chapter:
		var list := Campaign.chapters()
		_panel(Rect2(cx - 170, my - 30, 340, list.size() * 22 + 82))
		_text_c(Vector2(cx, my - 20), "Choose a chapter", Pal.BRASS3)
		for i in list.size():
			var ch: Dictionary = list[i]
			_item(Vector2(cx, my + i * 22), "%s   %s" % [String(ch.get("numeral", str(i + 1))), String(ch.get("title", ch.get("id", "")))], i == chapter_index, true)
		_item(Vector2(cx, my + list.size() * 22), "Back", chapter_index == list.size(), true)
		_text_c(Vector2(cx, my + list.size() * 22 + 26), "Each chapter from the start, Sanity fresh.", Pal.SLATE3)
		return
	_panel(Rect2(cx - 150, my - 14, 300, MENU.size() * 24 + 40))
	for i in MENU.size():
		var enabled: bool = MENU[i] != "Continue" or Campaign.has_save()
		var label := String(MENU[i])
		if label == "Screens":
			label = "Screens: %s" % String(ScreenSetup.NAMES[ScreenSetup.layout()])
		_item(Vector2(cx, my + i * 24), label, i == menu_index, enabled)
	_text_c(Vector2(cx, my + MENU.size() * 24 + 6), "Click, or press Space.", Pal.SLATE3)
	_text(Vector2(10, RENDER.y - 13), "Rules: the 3.5 System Reference Document, under the Open Game License (see legal/).", Pal.SLATE2, 1, false)


## The chapter's name on a board hung on the closed curtain, while it loads.
func _draw_loading(v: Rect2, r: Rect2) -> void:
	var ch := Campaign.current()
	var cx := roundf(v.size.x / 2.0)
	var name := String(ch.get("title", Campaign.encounter_id())).to_upper()
	var tw := StageArt.title_size(name, 1)
	var bw := maxf(380.0, tw.x + 60.0)
	var board := Rect2(roundf(cx - bw / 2.0), roundf(r.position.y + r.size.y * 0.3), roundf(bw), 150)
	for sx in [board.position.x + 30, board.end.x - 30]:
		draw_line(Vector2(sx, r.position.y + 30), Vector2(sx, board.position.y), Pal.BRASS2, 2.0)
	draw_rect(Rect2(board.position + Vector2(4, 4), board.size), Color(Pal.VOID, 0.6))
	draw_rect(board, Pal.BRASS1)
	draw_rect(board.grow(-3), Pal.BRASS3)
	draw_rect(board.grow(-5), Pal.WOOD1)
	draw_rect(board.grow(-9), Pal.BRASS0)
	draw_rect(board.grow(-10), Pal.WOOD0)
	_text_c(Vector2(cx, board.position.y + 18), "CHAPTER %s" % String(ch.get("numeral", str(Campaign.chapter + 1))), Pal.BRASS3, 2)
	StageArt.title(self, name, Vector2(cx, board.position.y + 44), 1)
	_text_c(Vector2(cx, board.position.y + 92), String(ch.get("place", "")), Pal.PARCH)
	_text_c(Vector2(cx, board.position.y + 120), "The curtain rises...", Pal.MIST)


## The curtain call after the last chapter: the company takes its bows under
## the spotlights, the house applauds, and petals come down.
func _draw_finale(v: Rect2, r: Rect2) -> void:
	StageArt.vista(self, r, time, {"king": false, "fallen": true, "dim": 0.25})
	var cx := roundf(v.size.x / 2.0)
	var wide := v.size.x > v.size.y
	# The stage floor inside the opening, where the company stands.
	var floor_y := r.end.y - (34.0 if wide else 60.0)
	draw_rect(Rect2(r.position.x, floor_y, r.size.x, r.end.y - floor_y), Pal.WOOD1)
	var ly := floor_y
	var step := 3.0
	while ly < r.end.y:
		draw_rect(Rect2(r.position.x, roundf(ly), r.size.x, 1), Pal.WOOD0)
		ly += step
		step += 1.5
	var lit := clampf((finale_t - 0.9) * 1.5, 0.0, 1.0)
	var ids := ["warden", "archivist", "understudy"]
	var gap := 120.0 if wide else 150.0
	var feet_y := r.end.y - (8.0 if wide else 20.0)
	for i in 3:
		var fx := cx + (i - 1) * gap
		# Spotlight from the flies, and its pool on the boards.
		draw_colored_polygon(PackedVector2Array([Vector2(fx - 10, r.position.y + 40), Vector2(fx + 10, r.position.y + 40),
			Vector2(fx + 52, feet_y + 4), Vector2(fx - 52, feet_y + 4)]), Color(Pal.PARCH, 0.09 * lit))
		for ry in 9:
			var w := 54.0 * sqrt(maxf(0.0, 1.0 - pow((ry - 4) / 4.5, 2.0)))
			draw_rect(Rect2(roundf(fx - w), feet_y - 4 + ry, roundf(w * 2), 1), Color(Pal.PARCH, 0.2 * lit))
	StageArt.curtain(self, r, curtain, time)
	StageArt.frame(self, v, r, time)
	for i in 3:
		var fx := cx + (i - 1) * gap
		var id: String = ids[i]
		_bowing(id, Vector2(fx, feet_y), finale_t - 2.2 - i * 0.2)
		var san := int(Campaign.sanity.get(id, 0))
		var plate_y := r.end.y + 8.0 if wide else feet_y + 12.0
		_text_c(Vector2(fx, plate_y), id.capitalize(), Pal.BONE)
		if Campaign.sanity.has(id):
			var shaken := san <= Campaign.SHAKEN_AT
			_text_c(Vector2(fx, plate_y + 11), "Sanity %d, %s" % [san, "shaken" if shaken else "steady"], Pal.VEL4 if shaken else Pal.MIST)
	_confetti(v)
	# The words.
	var show := clampf((finale_t - 1.6) * 2.0, 0.0, 1.0)
	var title_y := r.position.y + r.size.y * (0.14 if wide else 0.1)
	StageArt.title(self, "CURTAIN CALL", Vector2(cx, title_y), 2 if wide else 1, show)
	var sz := StageArt.title_size("CURTAIN CALL", 2 if wide else 1)
	ui_alpha = show
	_text_c(Vector2(cx, title_y + sz.y + 6), "You won!", Pal.BRASS4, 2)
	_text_c(Vector2(cx, title_y + sz.y + 30), "The King in Yellow has been played to its end, and the company still stands.", Pal.BONE)
	var rec := Campaign.record
	if not rec.is_empty():
		var parts := ["%d chapters" % Campaign.chapters().size(), "%d rounds" % int(rec.get("rounds", 0)), "%d foes felled" % int(rec.get("foes", 0))]
		if int(rec.get("returns", 0)) > 0:
			parts.append("%d back from the dead" % int(rec["returns"]))
		_text_c(Vector2(cx, v.size.y - (30.0 if wide else 44.0)), "   -   ".join(PackedStringArray(parts)), Pal.BRASS3)
	ui_alpha = clampf((finale_t - 4.0) * 2.0, 0.0, 1.0)
	if wide:
		_text_c(Vector2(cx, v.size.y - 15), "Click or press Space", Pal.SLATE3)
	ui_alpha = 1.0


## A hero at the footlights, bowing every few seconds.
func _bowing(id: String, feet: Vector2, phase_t: float) -> void:
	var tex := Sprites.texture(id)
	var sz := tex.get_size()
	var b := 0.0
	if phase_t > 0.0:
		var ph := fmod(phase_t, 3.4)
		if ph < 1.0:
			b = sin(ph * PI)
	var waist := 26.0
	var lower_h := (sz.y - waist) * 2.0
	var left := roundf(feet.x - sz.x)
	draw_texture_rect_region(tex, Rect2(left, feet.y - lower_h, sz.x * 2, lower_h), Rect2(0, waist, sz.x, sz.y - waist))
	var upper_h := roundf(waist * 2.0 * (1.0 - 0.3 * b))
	draw_texture_rect_region(tex, Rect2(left, feet.y - lower_h - upper_h + roundf(2 * b), sz.x * 2, upper_h), Rect2(0, 0, sz.x, waist))


## Rose petals and gilt paper coming down over the stage.
func _confetti(v: Rect2) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1920
	var cols := [Pal.VEL3, Pal.VEL4, Pal.ROSE, Pal.BRASS4, Pal.BONE, Pal.PARCH]
	for i in 220:
		var x0 := rng.randf() * v.size.x
		var y0 := -rng.randf() * v.size.y - 20.0
		var speed := rng.randf_range(28.0, 70.0)
		var sway := rng.randf_range(1.0, 2.2)
		var spin := rng.randf_range(4.0, 9.0)
		var yy := y0 + (finale_t - 1.2) * speed
		if yy < -10.0:
			continue
		var y := fposmod(yy + 10.0, v.size.y + 20.0) - 10.0
		var x := fposmod(x0 + sin(finale_t * sway + i) * 14.0, v.size.x)
		var flip := sin(finale_t * spin + i) > 0.0
		var c: Color = cols[i % cols.size()]
		draw_rect(Rect2(roundf(x), roundf(y), 3 if flip else 2, 2 if flip else 3), c)


func _item(center_top: Vector2, label: String, selected: bool, enabled: bool) -> void:
	var w := PixelFont.width(label) * 2 + 24
	var r := Rect2(roundf(center_top.x - w / 2.0), center_top.y - 3, w, 18)
	item_rects.append(r)
	if selected:
		draw_rect(r, Color(Pal.BRASS1, 0.55 * ui_alpha))
		draw_rect(Rect2(r.position.x, r.end.y - 1, r.size.x, 1), Color(Pal.BRASS3, ui_alpha))
	_text_c(center_top, label, (Pal.BRASS4 if selected else Pal.BONE) if enabled else Pal.SLATE1, 2)


func _panel(r: Rect2) -> void:
	draw_rect(r, Color(Pal.VOID, 0.86 * ui_alpha))
	draw_rect(Rect2(r.position, Vector2(r.size.x, 1)), Color(Pal.BRASS1, ui_alpha))
	draw_rect(Rect2(r.position + Vector2(0, r.size.y - 1), Vector2(r.size.x, 1)), Color(Pal.BRASS1, ui_alpha))


func _paragraphs(list: Array, top: float, width: float, color: Color) -> float:
	var y := top
	var x := roundf(RENDER.x / 2 - width / 2)
	for p in list:
		y += _wrap(Vector2(x, y), String(p), width, color) + 8.0
	return y


func _footer(text: String) -> void:
	_text_c(Vector2(RENDER.x / 2, RENDER.y - 24), text, Pal.SLATE3)
	if Campaign.screen != "epilogue":
		back_rect = Rect2(16, RENDER.y - 30, 64, 18)
		draw_rect(back_rect, Color(Pal.BRASS1, 0.35 * ui_alpha))
		_text(back_rect.position + Vector2(8, 5), "< Title", Pal.BONE)


func _draw_prologue() -> void:
	var d := Campaign.data()
	_panel(Rect2(120, 40, 720, 440))
	var y := 60.0
	var ep: Dictionary = d.get("epigraph", {})
	for l in ep.get("lines", []):
		_text_c(Vector2(RENDER.x / 2, y), String(l), Pal.MIST)
		y += 11.0
	y += 14.0
	_paragraphs(d.get("prologue", []), y, 640.0, Pal.BONE)
	_footer("Click or press Space to go on")


func _draw_card() -> void:
	var ch := Campaign.current()
	_panel(Rect2(120, 40, 720, 440))
	_text_c(Vector2(RENDER.x / 2, 64), "CHAPTER %s" % String(ch.get("numeral", str(Campaign.chapter + 1))), Pal.BRASS3, 2)
	_text_c(Vector2(RENDER.x / 2, 92), String(ch.get("title", Campaign.encounter_id())).to_upper(), Pal.BRASS4, 2)
	_text_c(Vector2(RENDER.x / 2, 120), String(ch.get("place", "")), Pal.SLATE3)
	var y := _paragraphs(ch.get("card", []), 148.0, 640.0, Pal.BONE)
	if not Campaign.sanity.is_empty():
		_text_c(Vector2(RENDER.x / 2, maxf(y + 6, 420)), _sanity_line(), Pal.MIST)
	_footer("Click or press Space to begin")


func _sanity_line() -> String:
	var parts: Array[String] = []
	for id in ["warden", "archivist", "understudy"]:
		if Campaign.sanity.has(id):
			parts.append("%s  San %d" % [id.capitalize(), int(Campaign.sanity[id])])
	return "      ".join(PackedStringArray(parts))


func _draw_after() -> void:
	var d := Campaign.data()
	var done := int(Campaign.last_result.get("chapter", Campaign.chapter - 1))
	var list := Campaign.chapters()
	var ch: Dictionary = list[clampi(done, 0, list.size() - 1)] if not list.is_empty() else {}
	_panel(Rect2(120, 40, 720, 440))
	_text_c(Vector2(RENDER.x / 2, 64), "CHAPTER %s" % String(ch.get("numeral", str(done + 1))), Pal.BRASS3, 2)
	_text_c(Vector2(RENDER.x / 2, 92), String(ch.get("title", "")).to_upper(), Pal.BRASS4, 2)
	var y := _paragraphs(ch.get("victory", []), 130.0, 640.0, Pal.BONE)
	if ch.has("found"):
		_text_c(Vector2(RENDER.x / 2, y + 4), "Taken: %s" % String(ch["found"]), Pal.BRASS4)
		y += 24.0
	_text_c(Vector2(RENDER.x / 2, y + 4), String(d.get("rest", "The company rests. Hit points and spells return. Sanity does not.")), Pal.MIST)
	y += 18.0
	var fallen: Array = Campaign.last_result.get("fallen", [])
	if not fallen.is_empty():
		_text_c(Vector2(RENDER.x / 2, y + 4), String(d.get("fallen", "The play is not finished with them.")), Pal.VEL4)
		y += 14.0
		for f in fallen:
			_text_c(Vector2(RENDER.x / 2, y + 4), String(f), Pal.VEL3)
			y += 12.0
	_text_c(Vector2(RENDER.x / 2, maxf(y + 14, 420)), _sanity_line(), Pal.MIST)
	_footer("Click or press Space for the next chapter")


func _draw_epilogue() -> void:
	var d := Campaign.data()
	var ep: Dictionary = d.get("epilogue", {})
	_panel(Rect2(120, 40, 720, 440))
	_text_c(Vector2(RENDER.x / 2, 64), String(d.get("title", "The Second Act")).to_upper(), Pal.BRASS4, 2)
	var y := _paragraphs(ep.get(Campaign.epilogue_kind(), ep.get("steady", [])), 104.0, 640.0, Pal.BONE)
	_text_c(Vector2(RENDER.x / 2, maxf(y + 10, 420)), _sanity_line(), Pal.MIST)
	_footer("Click or press Space for the title")


# --- Text (as in the encounter scene) -------------------------------------------

func _text(pos: Vector2, text: String, color: Color, scale_by: int = 1, shadow: bool = true) -> void:
	var t := PixelFont.clean(text)
	var f := font_big if scale_by >= 2 else font
	var fsize := PixelFont.SIZE * (2 if scale_by >= 2 else 1)
	var base := pos + Vector2(0, 7 * scale_by)
	if ui_alpha <= 0.0:
		return
	if shadow:
		draw_string(f, base + Vector2(1, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(Pal.VOID, ui_alpha))
	draw_string(f, base, t, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize, Color(color, color.a * ui_alpha))


func _text_c(center_top: Vector2, text: String, color: Color, scale_by: int = 1) -> void:
	var w := PixelFont.width(PixelFont.clean(text)) * scale_by
	_text(Vector2(roundf(center_top.x - w / 2.0), center_top.y), text, color, scale_by)


func _wrap(pos: Vector2, text: String, width: float, color: Color) -> float:
	var t := PixelFont.clean(text)
	draw_multiline_string(font, pos + Vector2(1, 8), t, HORIZONTAL_ALIGNMENT_LEFT, width, PixelFont.SIZE, -1, Pal.VOID)
	draw_multiline_string(font, pos + Vector2(0, 7), t, HORIZONTAL_ALIGNMENT_LEFT, width, PixelFont.SIZE, -1, color)
	return font.get_multiline_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, width, PixelFont.SIZE).y


# --- Checking the mouse (--titlecheck) --------------------------------------------

## Drives the title screens with pointer moves and clicks pushed through the
## window's own input, prints each result and quits with 1 on any failure.
func _titlecheck() -> void:
	var fails: Array[String] = []
	var check := func(what: String, good: bool) -> void:
		print("Title check: %s  %s" % ["ok  " if good else "FAIL", what])
		if not good:
			fails.append(what)
	await get_tree().create_timer(3.2).timeout
	check.call("the curtain is up and the menu shown", curtain >= 1.0 and menu_alpha >= 1.0 and item_rects.size() == MENU.size())
	await _push_move(item_rects[2].get_center())
	check.call("pointing at Chapters picks it", menu_index == 2)
	await _push_click(item_rects[2].get_center())
	check.call("clicking Chapters opens the list", picking_chapter)
	await _push_move(item_rects[3].get_center())
	check.call("pointing at a chapter picks it", chapter_index == 3)
	await _push_click(item_rects[item_rects.size() - 1].get_center())
	check.call("clicking Back closes the list", not picking_chapter)
	await _push_click(item_rects[2].get_center())
	await _push_click(Vector2(10, 10), MOUSE_BUTTON_RIGHT)
	check.call("a right-click closes the list too", not picking_chapter)
	await _push_click(item_rects[0].get_center())
	check.call("clicking New campaign opens the prologue", Campaign.screen == "prologue")
	await _push_click(Vector2(480, 300))
	check.call("a click goes on to the chapter card", Campaign.screen == "card")
	await _push_click(back_rect.get_center())
	check.call("the < Title link goes back to the title", Campaign.screen == "title")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Campaign.save_path))
	print("Title check: %s, %d problem%s" % ["PASSED" if fails.is_empty() else "FAILED", fails.size(), "" if fails.size() == 1 else "s"])
	get_tree().quit(0 if fails.is_empty() else 1)


func _push_move(at: Vector2) -> void:
	var mm := InputEventMouseMotion.new()
	mm.position = at
	mm.global_position = at
	get_viewport().push_input(mm, true)
	for i in 3:
		await get_tree().process_frame


func _push_click(at: Vector2, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	await _push_move(at)
	for down in [true, false]:
		var b := InputEventMouseButton.new()
		b.position = at
		b.global_position = at
		b.button_index = button
		b.pressed = down
		get_viewport().push_input(b, true)
		await get_tree().process_frame
	for i in 3:
		await get_tree().process_frame


# --- The release reel (--reel, campaign/reel.gd) -----------------------------------

func _reel() -> void:
	if reel_part == "intro":
		await _wait(0.9)
		sound.play("curtain")
		var up := create_tween()
		up.tween_property(self, "curtain", 1.0, 1.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await _wait(2.3)
		create_tween().tween_property(self, "reel_super", 1.0, 0.6)
		await _wait(3.4)
		create_tween().tween_property(self, "reel_super", 0.0, 0.3)
		sound.play("curtain")
		var down := create_tween()
		down.tween_property(self, "curtain", 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await down.finished
		Campaign.chapter = 0
		loading = true
		loading_card = true
		await _wait(1.4)
	else:
		finale_t = 0.0
		_raise_curtain(0.15)
		var tw := create_tween()
		tw.tween_interval(0.5)
		tw.tween_callback(func() -> void:
			sound.play("fanfare")
			sound.ambience("applause", 1.0))
		await _wait(8.0)
		sound.play("curtain")
		var down := create_tween()
		down.tween_property(self, "curtain", 0.0, 0.8).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
		await down.finished
		end_card = true
		reel_super = 0.0
		create_tween().tween_property(self, "reel_super", 1.0, 0.8)
		await _wait(4.6)
	Reel.next(get_tree())


func _wait(seconds: float) -> void:
	var until := time + seconds
	while time < until:
		await get_tree().process_frame


## Under the logo while the curtain is up on Carcosa.
func _draw_reel_super(v: Rect2, r: Rect2) -> void:
	if reel_super <= 0.0:
		return
	ui_alpha = reel_super
	var wide := v.size.x > v.size.y
	var y := r.position.y + r.size.y * (0.4 if wide else 0.22)
	_text_c(Vector2(r.get_center().x, y), "A tactical horror RPG", Pal.BONE, 2)
	_text_c(Vector2(r.get_center().x, y + 24), "after Robert W. Chambers' The King in Yellow (1895)", Pal.PARCH)
	ui_alpha = 1.0


## The last card: the closed curtain, the name, and what the game is.
func _draw_end_card(v: Rect2, r: Rect2) -> void:
	StageArt.splash(self, v, time)
	var wide := v.size.x > v.size.y
	ui_alpha = reel_super
	var cx := r.get_center().x
	var y := r.position.y + r.size.y * (0.66 if wide else 0.62)
	var lines := ["Three views of one fight: the board, the map, a hero's eyes",
		"Six chapters  -  three heroes  -  every roll by the rules"] if wide else \
		["Three views of one fight", "the board, the map, a hero's eyes", "Six chapters  -  three heroes", "every roll by the rules"]
	var step := 16 if wide else 26
	for i in lines.size():
		_text_c(Vector2(cx, y + i * step), lines[i], Pal.PARCH, 1 if wide else 2)
	_text_c(Vector2(cx, y + lines.size() * step + 12), "Mouse or keyboard  -  one screen or two", Pal.BRASS3)
	ui_alpha = 1.0
