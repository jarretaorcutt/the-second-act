class_name RulesDB
extends RefCounted
## Loads every rules data file from res://data/. Each file carries a _provenance
## block (source, license key, verified flag) that feeds the legal screen.

const DATA_DIR := "res://data/"

var races: Dictionary = {}
var sizes: Dictionary = {}
var classes: Dictionary = {}
var feats: Dictionary = {}
var weapons: Dictionary = {}
var armor: Dictionary = {}
var shields: Dictionary = {}
var armor_speed: Dictionary = {}
var items: Dictionary = {}
var slot_capacity: Dictionary = {}
var heroes: Dictionary = {}
var party: Array = []
var enhancement: Dictionary = {}
var spells: Dictionary = {}
var spell_ranges: Dictionary = {}
var powers: Dictionary = {}
var conditions: Dictionary = {}
var monsters: Dictionary = {}
var encounters: Dictionary = {}
var house_rules: Dictionary = {}
var provenance: Dictionary = {}


static func load_default() -> RulesDB:
	var db := RulesDB.new()
	var r: Dictionary = db._read("races.json")
	db.races = r.get("races", {})
	db.sizes = r.get("sizes", {})
	db.classes = db._read("classes.json").get("classes", {})
	db.feats = db._read("feats.json").get("feats", {})
	var eq: Dictionary = db._read("equipment.json")
	db.weapons = eq.get("weapons", {})
	db.armor = eq.get("armor", {})
	db.shields = eq.get("shields", {})
	db.armor_speed = eq.get("speed_in_medium_or_heavy_armor", {})
	var it: Dictionary = db._read("items.json")
	db.items = it.get("items", {})
	db.slot_capacity = it.get("slot_capacity", {})
	var h: Dictionary = db._read("heroes.json")
	db.heroes = h.get("heroes", {})
	db.party = h.get("party", [])
	db.enhancement = h.get("enhancement", {})
	var sp: Dictionary = db._read("spells.json")
	db.spells = sp.get("spells", {})
	db.spell_ranges = sp.get("ranges", {})
	db.powers = db._read("powers.json").get("powers", {})
	db.conditions = db._read("conditions.json").get("conditions", {})
	db.monsters = db._read("monsters.json").get("monsters", {})
	db.encounters = db._read("encounters.json").get("encounters", {})
	db.house_rules = db._read("house_rules.json").get("rules", {})
	return db


func _read(file_name: String) -> Dictionary:
	var path := DATA_DIR + file_name
	var text := FileAccess.get_file_as_string(path)
	if text.is_empty():
		push_error("Missing or empty data file: %s" % path)
		return {}
	var parsed: Variant = JSON.parse_string(text)
	if not parsed is Dictionary:
		push_error("Data file is not a JSON object: %s" % path)
		return {}
	var d: Dictionary = parsed
	provenance[file_name] = d.get("_provenance", {})
	return d


## Builds a monster from monsters.json as a Creature placed at `pos`.
func make_monster(monster_id: String, pos: Vector2i = Vector2i.ZERO) -> Creature:
	var m: Dictionary = monsters[monster_id]
	var c := Creature.new()
	c.id = monster_id
	c.name = String(m["name"])
	c.kind = "monster"
	c.creature_type = String(m["type"])
	c.subtypes.assign(m.get("subtypes", []))
	c.size = String(m["size"])
	var size_data: Dictionary = sizes[c.size]
	c.space_squares = int(size_data["space_squares"])
	c.reach_ft = int(m.get("reach_ft", size_data["reach_ft"]))
	c.threatens_adjacent = true
	c.hp_max = int(m["hp"])
	c.hp = c.hp_max
	c.fixed_ac = {"normal": int(m["ac"]), "touch": int(m["touch_ac"]), "flat_footed": int(m["flat_footed_ac"])}
	c.immune_to_crits = bool(m.get("immune_to_crits", false))
	c.can_be_flanked = bool(m.get("can_be_flanked", true))
	c.abilities = (m.get("abilities", {}) as Dictionary).duplicate()
	c.base_abilities = c.abilities.duplicate()
	c.initiative = int(m.get("initiative", c.ability_mod("dex")))
	c.speed_ft = int(m.get("speed_ft", 30))
	c.fly_ft = int(m.get("fly_ft", 0))
	c.feats.assign(m.get("feats", []))
	c.special.assign(m.get("special", []))
	var sv: Dictionary = m.get("saves", {})
	c.saves = {"fort": int(sv.get("fort", 0)), "ref": int(sv.get("ref", 0)), "will": int(sv.get("will", 0))}
	c.position = pos
	for a in m.get("attacks", []):
		var atk := {
			"id": "monster:%s" % String(a["name"]),
			"name": String(a["name"]),
			"monster_bonus": int(a["bonus"]),
			"monster_damage": String(a["damage"]),
			"threat_min": int(a.get("threat_min", 20)),
			"crit_mult": int(a.get("crit_mult", 2)),
			"kind": String(a.get("kind", "melee")),
			"reach_ft": int(a.get("reach_ft", c.reach_ft)),
			"range_increment_ft": int(a.get("range_increment_ft", 0)),
			"full_attack_only": bool(a.get("full_attack_only", false)),
		}
		if a.has("on_hit"):
			atk["on_hit"] = a["on_hit"]
			atk["dc"] = int(a.get("dc", 10))
		c.monster_attacks.append(atk)
		if Creature.is_ranged(atk):
			if c.ranged_weapon.is_empty():
				c.ranged_weapon = atk
		elif c.main_weapon.is_empty():
			c.main_weapon = atk
	if c.main_weapon.is_empty():
		c.can_threaten = false
		c.main_weapon = c.ranged_weapon
	return c


## Every spell marked as part of the slice's pool.
func pool_spell_ids(max_level: int = 9) -> Array[String]:
	var out: Array[String] = []
	for id in spells:
		var s: Dictionary = spells[id]
		if String(s.get("pool", "")) == "included" and int(s["level"]) <= max_level:
			out.append(String(id))
	out.sort()
	return out
