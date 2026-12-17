extends TestCase


func test_pool_size() -> void:
	eq(db.pool_spell_ids().size(), 62, "11 cantrips + 51 spells of levels 1-5")
	eq(db.pool_spell_ids(0).size(), 11, "cantrips")
	check(not db.pool_spell_ids().has("teleport"), "teleport is excluded")


func test_slots_and_caps() -> void:
	var wiz: Dictionary = db.classes["wizard"]
	eq(str(Spellcasting.slots_per_day(wiz, 10, 23)), "[4, 6, 6, 4, 4, 3]", "Int 23")
	eq(str(Spellcasting.slots_per_day(wiz, 10, 21)), "[4, 6, 5, 4, 4, 3]", "Int 21 (half-orc)")
	eq(str(Spellcasting.slots_per_day(wiz, 10, 14)), "[4, 5, 5, 3, 3, 0]", "Int 14 cannot cast 5th-level spells")
	eq(Spellcasting.max_spell_level(wiz, 10), 5, "5th-level spells at 10th")
	eq(Spellcasting.spellbook_caps(wiz, 10, 3), {1: 24, 2: 16, 3: 12, 4: 8, 5: 4}, "spellbook limits for Int 17 at 1st level")


func test_spellbook_rules() -> void:
	var wiz: Dictionary = db.classes["wizard"]
	var ok: Array[String] = ["magic_missile", "fireball", "cone_of_cold"]
	eq(Spellcasting.validate_spellbook(db, wiz, 10, 3, ok).size(), 0, "a small legal book")
	var doubled: Array[String] = ["fireball", "fireball"]
	eq(Spellcasting.validate_spellbook(db, wiz, 10, 3, doubled).size(), 1, "duplicate")
	var unknown: Array[String] = ["wish_for_a_pony"]
	eq(Spellcasting.validate_spellbook(db, wiz, 10, 3, unknown).size(), 1, "unknown spell")
	var too_high: Array[String] = ["cone_of_cold"]
	eq(Spellcasting.validate_spellbook(db, wiz, 8, 3, too_high).size(), 1, "an 8th-level wizard cannot learn a 5th-level spell")


func test_prepared_rules() -> void:
	var book: Array[String] = ["magic_missile", "fireball", "detect_magic"]
	var slots: Array[int] = [4, 6, 6, 4, 4, 3]
	eq(Spellcasting.validate_prepared(db, book, {"3": ["magic_missile"]}, slots).size(), 0, "lower-level spell in a higher slot")
	eq(Spellcasting.validate_prepared(db, book, {"2": ["fireball"]}, slots).size(), 1, "3rd-level spell in a 2nd-level slot")
	eq(Spellcasting.validate_prepared(db, book, {"1": ["shield"]}, slots).size(), 1, "not in the book")
	eq(Spellcasting.validate_prepared(db, book, {"5": ["fireball", "fireball", "fireball", "fireball"]}, slots).size(), 1, "four spells in three slots")
	var auto := Spellcasting.auto_prepare(db, book, slots)
	eq((auto["1"] as Array).size(), 6, "auto-prepare fills every 1st-level slot")
	eq((auto["2"] as Array).size(), 0, "no 2nd-level spells in this book")


func _step(id: String, i: int = 0) -> Dictionary:
	return db.spells[id]["use"]["steps"][i]


func test_scaling() -> void:
	var mm: Variant = _step("magic_missile")["instances"]
	eq(Powers.scaled(mm, 1), 1, "1 missile at 1st")
	eq(Powers.scaled(mm, 3), 2, "2 at 3rd")
	eq(Powers.scaled(mm, 9), 5, "5 at 9th")
	eq(Powers.scaled(mm, 10), 5, "and no more at 10th")
	var rays: Variant = _step("scorching_ray")["count"]
	eq(Powers.scaled(rays, 3), 1, "1 ray at 3rd")
	eq(Powers.scaled(rays, 7), 2, "2 rays at 7th")
	eq(Powers.scaled(rays, 10), 2, "2 rays at 10th")
	eq(Powers.scaled(rays, 11), 3, "3 rays at 11th")
	eq(Powers.scaled(rays, 20), 3, "never more than 3")
	eq(Powers.dice_expr(_step("fireball"), 10), "10d6", "fireball 10d6")
	eq(Powers.dice_expr(_step("fireball"), 12), "10d6", "fireball caps at 10d6")
	eq(Powers.dice_expr(_step("cone_of_cold"), 12), "12d6", "cone of cold keeps growing")
	eq(Powers.dice_expr(_step("cone_of_cold"), 20), "15d6", "cone of cold caps at 15d6")
	eq(Powers.dice_expr(_step("lightning_bolt"), 5), "5d6", "lightning bolt 1d6 per level")
	eq(Powers.scaled(_step("stoneskin")["mods"]["absorb"], 10), 100, "stoneskin absorbs 10 per level")
	eq(Powers.scaled(_step("stoneskin")["mods"]["absorb"], 20), 150, "up to 150")
	eq(Powers.scaled(_step("haste")["rounds"], 10), 10, "haste: 1 round per level")
	eq(Powers.scaled(db.spells["haste"]["use"]["target"]["count"], 10), 10, "haste: one creature per level")


func test_ranges() -> void:
	eq(Spellcasting.range_ft(db, "close", 10), 50, "close")
	eq(Spellcasting.range_ft(db, "medium", 10), 200, "medium")
	eq(Spellcasting.range_ft(db, "long", 10), 800, "long")


func test_expend() -> void:
	var wiz: Creature = hero("archivist")["creature"]
	eq(Spellcasting.expend(wiz, "magic_missile"), 1, "first magic missile")
	eq(Spellcasting.expend(wiz, "magic_missile"), 1, "second magic missile")
	eq(Spellcasting.expend(wiz, "magic_missile"), -1, "none left")


func test_sanity_cost_house_rule() -> void:
	eq(Spellcasting.sanity_cost(db, "fireball"), 0, "ordinary spells are free")
	eq(Spellcasting.sanity_cost(db, "contact_other_plane"), 5, "Mythos magic costs its level")
