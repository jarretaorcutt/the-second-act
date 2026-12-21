class_name ScreenSetup
## Which screen layout the game uses, and which monitor shows what.
##   "screens"  two monitors: the world full screen in its own window on the
##              portrait monitor (or the right-hand one), the stats and the map
##              full screen on the other. The title and the chapter cards show
##              on the stats monitor.
##   "split"    one screen: the stats on the left, the world in a tall frame on
##              the right.
##   "wide"     one screen: the world on the left, the stats down the right.
## The choice is kept in user://settings.cfg; with two monitors connected the
## first run picks "screens", with one it picks "split". --layout NAME on the
## command line overrides it for that run.

const PATH := "user://settings.cfg"
const NAMES := {"screens": "Two screens", "split": "Stats left", "wide": "Wide"}
static var forced := ""


static func two_available() -> bool:
	return DisplayServer.get_screen_count() >= 2


## The monitor for the world: a portrait one if there is one, else the
## right-most.
static func world_screen() -> int:
	var n := DisplayServer.get_screen_count()
	for i in n:
		var s := DisplayServer.screen_get_size(i)
		if s.y > s.x:
			return i
	var best := 0
	for i in n:
		if DisplayServer.screen_get_position(i).x > DisplayServer.screen_get_position(best).x:
			best = i
	return best


## The monitor for the stats: the primary one unless the world has it, else
## the first other one.
static func stats_screen() -> int:
	var w := world_screen()
	var primary := DisplayServer.get_primary_screen()
	if primary != w:
		return primary
	for i in DisplayServer.get_screen_count():
		if i != w:
			return i
	return w


static func layout() -> String:
	var want := forced
	if want == "":
		var cf := ConfigFile.new()
		if cf.load(PATH) == OK:
			want = String(cf.get_value("display", "layout", ""))
		if want == "screens" and not two_available():
			want = "split"
	if want == "":
		want = "screens" if two_available() else "split"
	if not NAMES.has(want):
		want = "split"
	return want


static func save(value: String) -> void:
	var cf := ConfigFile.new()
	cf.load(PATH)
	cf.set_value("display", "layout", value)
	cf.save(PATH)
	forced = ""


## The layout after this one, for the Layout button.
static func next(value: String) -> String:
	var order := ["screens", "split", "wide"] if two_available() else ["split", "wide"]
	var i := order.find(value)
	return String(order[(i + 1) % order.size()])


## Reads --layout from the command line once.
static func read_args() -> void:
	var args := OS.get_cmdline_user_args()
	var at := args.find("--layout")
	if at >= 0 and at + 1 < args.size() and NAMES.has(args[at + 1]):
		forced = args[at + 1]


## The main window: full screen on the stats monitor when there are two
## screens, otherwise full screen where it is.
static func place_main_window(fullscreen: bool) -> void:
	if layout() == "screens" and two_available():
		var want := stats_screen()
		if DisplayServer.window_get_current_screen() != want:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_current_screen(want)
	# A browser only allows full screen after a click or key press, so the web
	# build starts in the page and leaves full screen to F11.
	if fullscreen and not OS.has_feature("web"):
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
