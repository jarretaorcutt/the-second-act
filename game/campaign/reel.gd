class_name Reel
extends RefCounted
## The release video (--reel): one continuous run of the game playing itself,
## recorded with Movie Maker. The curtain goes up on Carcosa; chapter I is
## played up close (walking in by click, the board, the spells, the thing in
## the theatre that is not what it seems); the other five chapters follow in
## quick cuts; then the curtain call and the end card. Each scene plays its
## part and calls next(). tools/record_reel.sh records it in landscape and
## portrait and encodes both to MP4.
##
## Times are in the scene's own clock, which under Movie Maker's fixed frame
## rate is the video's clock, however long a frame takes to make.

const TITLE_SCENE := "res://scenes/title/title.tscn"
const HOUSE_SCENE := "res://scenes/encounter/house.tscn"
const STEPS := [
	{"scene": "title", "part": "intro"},
	{"scene": "house", "chapter": 0, "part": "feature", "seconds": 16.5},
	{"scene": "house", "chapter": 1, "part": "montage", "seconds": 4.0, "view": "board", "spells": ["fireball"]},
	{"scene": "house", "chapter": 2, "part": "montage", "seconds": 4.0, "view": "eyes", "spells": ["black_tentacles", "fireball"]},
	{"scene": "house", "chapter": 3, "part": "montage", "seconds": 4.0, "view": "board", "spells": ["cone_of_cold"]},
	{"scene": "house", "chapter": 4, "part": "montage", "seconds": 4.0, "view": "board", "spells": ["fireball", "cloudkill"]},
	{"scene": "house", "chapter": 5, "part": "montage", "seconds": 4.2, "view": "eyes", "spells": ["cone_of_cold", "fireball"]},
	{"scene": "title", "part": "finale"},
]

static var active := false
static var step := 0


static func current() -> Dictionary:
	return STEPS[clampi(step, 0, STEPS.size() - 1)]


## Starts the reel from the title scene.
static func begin() -> void:
	active = true
	step = 0
	Campaign.save_path = "user://reel.json"
	Campaign.chapter = 0
	Campaign.sanity = {}
	Campaign.record = {}


## On to the next part (or quit after the last).
static func next(tree: SceneTree) -> void:
	step += 1
	if step >= STEPS.size():
		tree.quit()
		return
	var s := current()
	if String(s["scene"]) == "house":
		Campaign.active = true
		Campaign.chapter = int(s["chapter"])
		tree.change_scene_to_file(HOUSE_SCENE)
	else:
		Campaign.active = false
		tree.change_scene_to_file(TITLE_SCENE)
