extends TestCase
## The effect library (data/POWERS.md): every record checks out, and spells and
## abilities added as data only (lightning bolt, scorching ray, ice storm, hold
## person, ghoul paralysis) work in a fight. The AI judges them by what they do.


func _battle(dice_values: Array = [], p_cols: int = 16, p_rows: int = 20) -> Battle:
	var d := Dice.new(11)
	d.force(dice_values)
	return Battle.create(db, d, p_cols, p_rows)


## A wizard who prepared exactly these spells (and has them in the book).
func _wizard(prepared: Dictionary, overrides: Dictionary = {}) -> Creature:
	var book: Array[String] = []
	for k in prepared:
		for id in prepared[k]:
			if not book.has(String(id)):
				book.append(String(id))
	var choices := {"spellbook": book, "prepared": prepared}
	for k in overrides:
		choices[k] = overrides[k]
	var built := hero("archivist", choices)
	no_errors(built, "the test wizard")
	return built["creature"]


func _cultist(b: Battle, pos: Vector2i, hp: int = 22) -> Creature:
	var c := b.add(db.make_monster("cult_acolyte"), "foes", pos)
	c.hp = hp
	return c


func _lines_have(b: Battle, text: String) -> bool:
	for l in b.lines:
		if l.contains(text):
			return true
	return false


func _sixes(n: int, face: int) -> Array:
	var out := []
	for i in n:
		out.append(face)
	return out


# --- The records ------------------------------------------------------------------------

func test_every_record_follows_the_schema() -> void:
	var errs := Powers.validate(db)
	eq(errs.size(), 0, "no problems: %s" % "; ".join(PackedStringArray(errs)))
	var usable := 0
	for id in db.spells:
		if (db.spells[id] as Dictionary).has("use"):
			usable += 1
	eq(usable, 17, "17 spells run in the engine")
	check(db.powers.has("moan_fear") and db.powers.has("shadow_shift"), "the cloaker's abilities are records")


func test_the_checker_catches_mistakes() -> void:
	var bad := {"name": "Broken", "source": "test", "level": 1, "range": "close",
		"use": {"target": {"kind": "creature"}, "steps": [
			{"do": "damage", "dice": "3x6", "type": "fire", "save": "reflex_half"},
			{"do": "effect", "condition": "turned_to_newts", "rounds": 2},
			{"do": "effect", "id": "weird", "mods": {"luck": 3}, "rounds": 1},
			{"do": "explode"}]}}
	var errs := Powers.validate_record(db, "spell broken", bad, true)
	var text := "\n".join(PackedStringArray(errs))
	check(text.contains("bad dice"), "bad dice")
	check(text.contains("ref_half"), "a misspelt save")
	check(text.contains("turned_to_newts"), "an unknown condition")
	check(text.contains("'luck'"), "an unknown effect key")
	check(text.contains("explode"), "an unknown step")
	var monster := {"name": "Gaze", "source": "test", "kind": "su",
		"use": {"target": {"kind": "creature", "who": "enemy"}, "range": "30 ft",
			"steps": [{"do": "effect", "condition": "paralyzed", "rounds": 1, "save": "fort_negates"}]}}
	check("\n".join(PackedStringArray(Powers.validate_record(db, "power gaze", monster, false))).contains("fixed 'dc'"),
		"a monster power with a save needs its DC written down")


func test_targeting_comes_from_the_record() -> void:
	var b := _battle()
	eq(b.targeting_of("fireball"), "burst", "fireball: a point")
	eq(b.targeting_of("cone_of_cold"), "cone", "cone of cold: a direction")
	eq(b.targeting_of("lightning_bolt"), "line", "lightning bolt: a direction")
	eq(b.targeting_of("scorching_ray"), "enemy", "scorching ray: an enemy")
	eq(b.targeting_of("mage_armor"), "ally", "mage armor: a friend")
	eq(b.targeting_of("haste"), "party", "haste: the party")
	eq(b.targeting_of("shield"), "self", "shield: the caster")
	eq(Powers.element(db.spells["lightning_bolt"]), "electricity", "the look comes from the damage type")
	eq(Powers.element(db.spells["ice_storm"]), "cold", "unless the record names one")


# --- New spells, data only -------------------------------------------------------------------

func test_lightning_bolt() -> void:
	var dice_values := [20, 1, 1, 1]
	dice_values.append_array(_sixes(10, 3))
	dice_values.append_array([1, 20])
	var b := _battle(dice_values)
	var w := b.add(_wizard({"3": ["lightning_bolt"]}), "party", Vector2i(2, 10))
	var c1 := _cultist(b, Vector2i(5, 10), 40)
	var c2 := _cultist(b, Vector2i(8, 10), 40)
	var c3 := _cultist(b, Vector2i(5, 13), 40)
	b.begin()
	var squares := b.power_area(w, "lightning_bolt", Vector2i(12, 10))
	check(squares.has(Vector2i(3, 10)) and squares.has(Vector2i(15, 10)), "the line runs from the caster to the edge of the board")
	check(not squares.has(Vector2i(2, 10)), "and leaves the caster out")
	check(b.cast(w, "lightning_bolt", null, Vector2i(12, 10)), "casts")
	eq(c1.hp, 40 - 30, "10d6 = 30, failed Reflex")
	eq(c2.hp, 40 - 15, "saved: half")
	eq(c3.hp, 40, "off the line: untouched")
	var b2 := _battle()
	var w2 := b2.add(_wizard({"3": ["lightning_bolt"]}), "party", Vector2i(2, 10))
	b2.blocked[Vector2i(7, 10)] = true
	var cut := b2.power_area(w2, "lightning_bolt", Vector2i(12, 10))
	check(cut.has(Vector2i(6, 10)) and not cut.has(Vector2i(8, 10)), "a wall stops the bolt")


func test_scorching_ray() -> void:
	var dice_values := [20, 1, 15, 3, 3, 3, 3, 15, 4, 4, 4, 4]
	var b := _battle(dice_values)
	var w := b.add(_wizard({"2": ["scorching_ray"]}), "party", Vector2i(2, 10))
	var c := _cultist(b, Vector2i(6, 10), 40)
	b.begin()
	check(b.cast(w, "scorching_ray", c), "casts")
	eq(c.hp, 40 - 12 - 16, "two rays at 10th level, 4d6 fire each")
	var ghoul := b.add(db.make_monster("ghoul"), "foes", Vector2i(6, 12))
	check(not b.can_cast(w, "scorching_ray", ghoul), "the standard action is spent")


func test_ice_storm() -> void:
	var b := _battle([20, 1, 1, 6, 6, 6, 5, 5])
	var w := b.add(_wizard({"4": ["ice_storm"]}), "party", Vector2i(2, 15))
	var c1 := _cultist(b, Vector2i(8, 5), 40)
	var c2 := _cultist(b, Vector2i(9, 5), 40)
	b.begin()
	check(b.cast(w, "ice_storm", null, Vector2i(9, 6)), "casts")
	eq(c1.hp, 40 - 28, "3d6 bludgeoning + 2d6 cold, no save")
	eq(c2.hp, 40 - 28, "the same rolls for everyone in the area")
	check(_lines_have(b, "18 bludgeoning") and _lines_have(b, "10 cold"), "both parts are logged")


func test_hold_person() -> void:
	var b := _battle([20, 15, 1, 2, 1, 20])
	var w := b.add(_wizard({"3": ["hold_person", "hold_person"]}), "party", Vector2i(2, 10))
	var c := _cultist(b, Vector2i(8, 10))
	var ghoul := b.add(db.make_monster("ghoul"), "foes", Vector2i(8, 14))
	b.begin()
	check(not b.can_cast(w, "hold_person", ghoul), "a ghoul is not a humanoid")
	var ac_before := c.ac()
	check(b.cast(w, "hold_person", c), "casts on the cultist")
	check(c.cannot_act() and c.is_helpless(), "a failed Will save: paralyzed and helpless")
	eq(int(c.get_effect("paralyzed")["rounds"]), 10, "1 round per level")
	check(c.ac() <= ac_before - 5, "helpless: Dexterity counts as 0")
	b.end_turn()
	check(b.current() == c, "the cultist's turn")
	check(_lines_have(b, "still paralyzed"), "fails the new save (a natural 1)")
	check(not b.can_standard(c), "and can do nothing")
	b.run_ai_turn()
	check(b.current() == ghoul, "the turn passes")
	b.end_turn()
	b.end_turn()
	check(b.current() == c, "the cultist again")
	check(not c.cannot_act(), "a natural 20 breaks the hold")
	check(not b.can_standard(c), "but struggling free took the turn")


func test_ghoul_paralysis() -> void:
	var b := _battle([20, 1, 15, 4, 2, 3])
	var g := b.add(db.make_monster("ghoul"), "foes", Vector2i(5, 5))
	var w := b.add(_wizard({"1": ["magic_missile"]}), "party", Vector2i(6, 5))
	b.begin()
	check(b.current() == g, "the ghoul first")
	b.attack(g, w, false)
	eq(w.hp, w.hp_max - 5, "bite 1d6+1")
	check(w.cannot_act(), "Fortitude DC 12 failed: paralyzed")
	eq(int(w.get_effect("paralyzed")["rounds"]), 4, "for 1d4+1 rounds")
	var b2 := _battle([20, 1, 15, 4])
	var g2 := b2.add(db.make_monster("ghoul"), "foes", Vector2i(5, 5))
	var elf := b2.add(_wizard({"1": ["magic_missile"]}, {"race": "elf"}), "party", Vector2i(6, 5))
	b2.begin()
	b2.attack(g2, elf, false)
	check(elf.hp < elf.hp_max, "the bite still lands")
	check(not elf.cannot_act(), "elves are immune to ghoul paralysis")
	check(_lines_have(b2, "immune"), "and the log says why")


func test_helpless_targets_are_easier_to_hit() -> void:
	var b := _battle()
	var f: Creature = hero("warden")["creature"]
	var t := db.make_monster("cult_acolyte")
	b.add(f, "party", Vector2i(2, 2))
	b.add(t, "foes", Vector2i(3, 2))
	var before := t.ac()
	t.add_effect({"id": "paralyzed", "name": "Paralyzed", "no_actions": true, "helpless": true, "rounds": 3})
	check(t.ac() < before, "AC drops")
	check(t.cannot_act(), "no actions")
	check(not b._can_aoo(t, f), "a helpless creature threatens nothing")


func test_durations_run_until_the_casters_next_turn() -> void:
	var b := _battle([20, 1, 1])
	var cl := b.add(db.make_monster("cloaker"), "foes", Vector2i(2, 2))
	var f := b.add(hero("warden")["creature"], "party", Vector2i(12, 15))
	b.begin()
	check(b.current() == cl, "the cloaker first")
	check(b.use_power(cl, "shadow_shift"), "pulls in the shadows (1d4 = 1 round)")
	b.end_turn()
	check(b.current() == f, "the fighter's turn")
	check(cl.has_effect("obscure_vision"), "still shrouded while the others act")
	b.end_turn()
	check(b.current() == cl, "the cloaker again")
	check(not cl.has_effect("obscure_vision"), "gone just before its next turn")


# --- Haste's distance rule ------------------------------------------------------------------

func test_haste_keeps_its_subjects_within_30_feet_of_each_other() -> void:
	var b := _battle([20, 1, 1, 1])
	var w := b.add(_wizard({"3": ["haste"]}), "party", Vector2i(5, 5))
	var near := b.add(hero("understudy")["creature"], "party", Vector2i(0, 5))
	var far := b.add(hero("warden")["creature"], "party", Vector2i(11, 5))
	_cultist(b, Vector2i(15, 19))
	b.begin()
	check(b.cast(w, "haste"), "casts")
	check(w.has_effect("haste") and near.has_effect("haste"), "the caster and the nearest ally")
	check(not far.has_effect("haste"), "30 ft from the caster but 55 ft from the rogue: left out")


# --- The AI judges effects, not names ------------------------------------------------------------

func test_ai_fireballs_a_cluster() -> void:
	var b := _battle([20, 1, 1, 1, 1])
	var w := b.add(hero("archivist")["creature"], "party", Vector2i(2, 15))
	var f := b.add(hero("warden")["creature"], "party", Vector2i(3, 15))
	_cultist(b, Vector2i(8, 5))
	_cultist(b, Vector2i(9, 5))
	_cultist(b, Vector2i(8, 6))
	b.begin()
	check(b.current() == w, "the wizard's turn")
	b.run_ai_turn()
	eq((w.prepared["3"] as Array).count("fireball"), 1, "three foes together: fireball")
	eq(f.hp, f.hp_max, "the fighter is nowhere near it")


func test_ai_never_burns_its_friends() -> void:
	var b := _battle([20, 1, 1, 1])
	var w := b.add(hero("archivist")["creature"], "party", Vector2i(2, 15))
	var f := b.add(hero("warden")["creature"], "party", Vector2i(8, 6))
	_cultist(b, Vector2i(8, 5))
	_cultist(b, Vector2i(9, 6))
	b.begin()
	eq(Powers.estimate(b, w, "fireball", db.spells["fireball"], null, Vector2i(9, 6)), -INF, "a fireball on the fighter is ruled out")
	var u := b.best_use_of(w, "fireball")
	if not u.is_empty():
		var hits := Powers.affected(b, w, db.spells["fireball"], null, u["point"])
		check(not hits.has(f), "the best fireball the AI can find leaves the fighter out")
	b.run_ai_turn()
	eq(f.hp, f.hp_max, "and whatever it casts, the fighter is unhurt")


func test_a_new_monster_power_is_data_only() -> void:
	db.powers["test_bile"] = {"name": "Black bile", "kind": "ex", "source": "test record",
		"text": "{user} spits black bile.",
		"use": {"range": "30 ft", "dc": 14, "target": {"kind": "creature", "who": "enemy"},
			"steps": [{"do": "damage", "dice": "4d6", "type": "acid", "save": "ref_half"}]}}
	eq(Powers.validate_record(db, "power test_bile", db.powers["test_bile"], false).size(), 0, "the record checks out")
	var b := _battle([20, 1, 4, 4, 4, 4, 1])
	var c := _cultist(b, Vector2i(5, 5))
	c.special.append("test_bile")
	var w := b.add(hero("archivist")["creature"], "party", Vector2i(5, 9))
	b.begin()
	check(b.current() == c, "the cultist's turn, 20 ft from the wizard")
	b.run_ai_turn()
	check(_lines_have(b, "spits black bile"), "the AI uses a power it was never coded for")
	eq(w.hp, w.hp_max - 16, "4d6 acid, failed Reflex")
	db.powers.erase("test_bile")
