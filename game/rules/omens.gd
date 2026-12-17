class_name Omens
extends RefCounted
## Each chapter's blessings and wards (data/omens.json), original to this game
## and kept apart from the SRD rules data. Before the fight the company may take
## one blessing from three lecterns. In the fight two wards curse the marked
## ground every third round until a hero beside one silences it.

const PATH := "res://data/omens.json"
static var _all: Dictionary = {}


static func of(encounter_id: String) -> Dictionary:
	if _all.is_empty():
		_all = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	return _all.get(encounter_id, {})


static func square(blessing: Dictionary) -> Vector2i:
	return Vector2i(int(blessing["at"][0]), int(blessing["at"][1]))


## The blessing whose lectern is within one square of pos (the nearest), or -1.
static func nearest(blessings: Array, pos: Vector2i) -> int:
	var best := -1
	var best_d := 2
	for i in blessings.size():
		var d := Grid.distance_squares(pos, square(blessings[i]))
		if d < best_d:
			best = i
			best_d = d
	return best


## An effect that covers the next `turns` of c's own turns. Durations count down
## at the start of the caster's turn, so the holder is its own caster and the
## count starts one higher.
static func timed(c: Creature, id: String, effect_name: String, effect: Dictionary, turns: int) -> Dictionary:
	var e: Dictionary = effect.duplicate(true)
	e["id"] = id
	e["name"] = effect_name
	e["rounds"] = turns + 1
	e["caster"] = c.get_instance_id()
	return e


static func bless(party: Array[Creature], blessing: Dictionary) -> void:
	for c in party:
		if c.hp > 0:
			c.add_effect(timed(c, "blessing", String(blessing["name"]), blessing["effect"], int(blessing["rounds"])))
