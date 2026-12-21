class_name Campaign
extends RefCounted
## The campaign across scenes: which chapter is next, what carries from one
## chapter to the next, and the save file. Static, so it lives for the whole
## run without an autoload (tests can use it too).
##
## Between chapters (docs/CAMPAIGN_SPEC.md): a night's rest brings back hit
## points and prepared spells; Sanity does not come back; a hero who died
## returns for the next chapter and loses 1d6 Sanity.

const SAVE_PATH := "user://campaign.json"
## Where save() writes; the tests point it at a file of their own.
static var save_path := SAVE_PATH
const DATA_PATH := "res://data/campaign.json"
const SHAKEN_AT := 20

## True while a campaign is being played (false when a scene is run on its own).
static var active := false
## The campaign plays itself (--attract): cards turn on their own, the heroes
## fight on autoplay, and it starts over after the epilogue. It keeps its own
## save so a player's progress is never touched.
static var attract := false
## Index into chapters() of the chapter being played or next to play.
static var chapter := 0
## Sanity carried into the next chapter, by hero id. Missing: start fresh.
static var sanity := {}
## What the last chapter's ending screen should say: victory text, losses.
static var last_result := {}
## The whole campaign so far: rounds fought, foes felled, heroes brought back
## from death. Shown at the curtain call.
static var record := {}
## Which screen the title scene shows next: "title", "prologue", "card",
## "after", "finale" (the curtain call after the last chapter) or "epilogue".
static var screen := "title"
static var _data := {}


static func data() -> Dictionary:
	if _data.is_empty():
		var f := FileAccess.open(DATA_PATH, FileAccess.READ)
		if f != null:
			var parsed: Variant = JSON.parse_string(f.get_as_text())
			if parsed is Dictionary:
				_data = parsed
	return _data


static func chapters() -> Array:
	return data().get("chapters", [])


static func current() -> Dictionary:
	var list := chapters()
	return list[clampi(chapter, 0, list.size() - 1)] if not list.is_empty() else {}


static func encounter_id() -> String:
	return String(current().get("id", "the_house"))


static func is_last() -> bool:
	return chapter >= chapters().size() - 1


static func new_game() -> void:
	active = true
	chapter = 0
	sanity = {}
	last_result = {}
	record = {}
	screen = "prologue"
	save()


## Puts the carried Sanity onto freshly built heroes (full hit points and
## spells, as after a night's rest).
static func prepare_party(party: Array[Creature], hero_ids: Dictionary) -> void:
	for h in party:
		var id := String(hero_ids[h])
		if h.sanity != null and sanity.has(id):
			h.sanity.current = int(sanity[id])
			h.sanity.new_hour()


## Records a won chapter: keeps each hero's Sanity, brings the dead back at a
## cost, adds the fight to the record (`fight`: "rounds", "foes"), and moves
## on. Returns what the ending screen should report.
static func finish_chapter(party: Array[Creature], hero_ids: Dictionary, dice: Dice, fight: Dictionary = {}) -> Dictionary:
	var fallen: Array[String] = []
	for h in party:
		if h.sanity == null:
			continue
		var id := String(hero_ids[h])
		var value := h.sanity.current
		if h.hp <= -10:
			var loss := dice.roll_expr("1d6")
			value -= loss
			fallen.append("%s returns, %d Sanity lighter." % [h.name, loss])
		sanity[id] = value
	last_result = {"chapter": chapter, "fallen": fallen, "sanity": sanity.duplicate()}
	record["rounds"] = int(record.get("rounds", 0)) + int(fight.get("rounds", 0))
	record["foes"] = int(record.get("foes", 0)) + int(fight.get("foes", 0))
	record["returns"] = int(record.get("returns", 0)) + fallen.size()
	if is_last():
		screen = "finale"
	else:
		chapter += 1
		screen = "after"
	save()
	return last_result


## The epilogue to show: "shaken" when any hero ends at or under SHAKEN_AT.
static func epilogue_kind() -> String:
	for id in sanity:
		if int(sanity[id]) <= SHAKEN_AT:
			return "shaken"
	return "steady"


static func save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f == null:
		return
	f.store_string(JSON.stringify({"chapter": chapter, "sanity": sanity, "screen": screen, "record": record}, "  "))


## The game was called "The Second Act (working title)" until v0.1.0-demo, and
## Godot names the save folder after the game, so a save made before the rename
## sits in a sibling folder. Copy it (and the screen layout) across once; the
## old folder is left alone.
const OLD_NAME := "The Second Act (working title)"
static func carry_over_old_save(here: String = OS.get_user_data_dir()) -> void:
	var old := here.get_base_dir().path_join(OLD_NAME)
	if old == here or not DirAccess.dir_exists_absolute(old):
		return
	for file in ["campaign.json", "settings.cfg"]:
		var to := here.path_join(file)
		var from := old.path_join(file)
		if not FileAccess.file_exists(to) and FileAccess.file_exists(from):
			DirAccess.copy_absolute(from, to)


static func has_save() -> bool:
	return FileAccess.file_exists(save_path)


## Loads the save; the next screen is the card of the chapter it reached, or
## the epilogue if the campaign was finished.
static func load_game() -> bool:
	var f := FileAccess.open(save_path, FileAccess.READ)
	if f == null:
		return false
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if not parsed is Dictionary:
		return false
	var d: Dictionary = parsed
	active = true
	chapter = clampi(int(d.get("chapter", 0)), 0, maxi(0, chapters().size() - 1))
	sanity = d.get("sanity", {})
	record = d.get("record", {})
	screen = "finale" if String(d.get("screen", "")) in ["finale", "epilogue"] else "card"
	return true
