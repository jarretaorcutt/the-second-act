extends TestCase
## Expected numbers are worked out by hand from the SRD formulas; see the
## comments next to each value.


func test_fighter_default_human_greatsword() -> void:
	var r := hero("warden")
	no_errors(r, "default warden")
	var c: Creature = r["creature"]
	# Str 17 +2 (4th, 8th) +4 belt = 23 (+6). Con 15 (+2). Dex 14 (+2, capped at +1). Wis 13 +2 periapt.
	eq(int(c.abilities["str"]), 23, "Str")
	eq(c.bab, 10, "BAB")
	# +10 BAB +6 Str +2 weapon +1 Focus +1 Greater Focus
	eq(c.attack_bonus(c.main_weapon), 20, "attack")
	# 1.5 x 6 = 9, +2 weapon, +2 Specialization
	eq(c.damage_bonus(c.main_weapon), 13, "damage bonus")
	eq(c.damage_dice(c.main_weapon), "2d6", "greatsword dice")
	eq(c.threat_min(c.main_weapon), 17, "19-20 doubled by Improved Critical")
	# 10 + 9 x 6 + 10 x 2 Con + 3 Toughness
	eq(c.hp_max, 87, "HP")
	# 10 + full plate 8+2 + Dex 1 + deflection 1
	eq(c.ac(), 22, "AC")
	eq(c.touch_ac(), 12, "touch AC")
	eq(c.flat_footed_ac(), 21, "flat-footed AC")
	eq(int(c.saves["fort"]), 11, "Fort 7 + 2 + 2")
	eq(int(c.saves["ref"]), 7, "Ref 3 + 2 + 2")
	eq(int(c.saves["will"]), 9, "Will 3 + 2 + 2 cloak + 2 Iron Will")
	eq(c.initiative, 6, "Init")
	eq(c.speed_ft, 20, "heavy armor slows a 30 ft human to 20")
	eq(c.sanity.current, 65, "Sanity is base Wis 13 x 5")
	eq(c.feats.size(), 11, "4 general + 1 human + 6 fighter bonus")


func test_wizard_default_human() -> void:
	var r := hero("archivist")
	no_errors(r, "default archivist")
	var c: Creature = r["creature"]
	# Int 17 +2 +4 headband = 23 (+6)
	eq(int(c.abilities["int"]), 23, "Int")
	eq(str(c.spell_slots), "[4, 6, 6, 4, 4, 3]", "slots per day")
	# 4 + 9 x 3 + 10 x 2 Con + 3 Toughness (human bonus feat)
	eq(c.hp_max, 54, "HP")
	# 10 + bracers 2 + Dex 2 + deflection 1
	eq(c.ac(), 15, "AC")
	eq(int(c.saves["will"]), 11, "Will 7 + 2 + 2")
	eq(c.bab, 5, "BAB")
	eq(Spellcasting.spell_dc(db, c, "fireball"), 19, "fireball DC 10 + 3 + 6")
	check(c.spellbook.has("detect_magic"), "cantrips are added to the book")
	check(c.has_feat("scribe_scroll"), "Scribe Scroll is automatic")
	eq(c.caster_level, 10, "caster level")


func test_rogue_default_human_rapier() -> void:
	var r := hero("understudy")
	no_errors(r, "default understudy")
	var c: Creature = r["creature"]
	eq(c.bab, 7, "BAB 3/4 of 10")
	# +7 BAB +6 Dex (finesse) +2 weapon
	eq(c.attack_bonus(c.main_weapon), 15, "attack")
	# Str 13 (+1) + 2 weapon
	eq(c.damage_bonus(c.main_weapon), 3, "damage bonus")
	eq(c.threat_min(c.main_weapon), 18, "rapier 18-20")
	eq(c.sneak_attack_dice, 5, "sneak attack +5d6")
	# 6 + 9 x 4 + 10 x 2
	eq(c.hp_max, 62, "HP")
	# 10 + mithral shirt 4+2 + Dex 6 + deflection 1
	eq(c.ac(), 23, "AC")
	eq(int(c.saves["ref"]), 15, "Ref 7 + 6 + 2")
	check(c.special_abilities.has("opportunist"), "chosen special ability")
	check(c.special_abilities.has("evasion"), "evasion")
	check(c.special_abilities.has("improved_uncanny_dodge"), "improved uncanny dodge")
	eq(int(c.skills["move_silently"]["total"]), 13 + 6 + 5, "Move Silently ranks + Dex + boots")


func test_every_race_style_weapon_is_legal() -> void:
	var combos := 0
	var failed: Array[String] = []
	for hero_id in db.heroes:
		var h: Dictionary = db.heroes[hero_id]
		var styles: Dictionary = h["styles"]
		for race_id in db.races:
			for style_id in styles:
				var style: Dictionary = styles[style_id]
				for weapon_id in style["weapons"]:
					var o := {"race": race_id, "style": style_id, "weapon": weapon_id, "human_bonus_feat": style["human_bonus_feat_options"][0]}
					if h["class"] == "wizard":
						o["prepared"] = {}
					var r := hero(hero_id, o)
					combos += 1
					var errors: Array = r["errors"]
					if not errors.is_empty():
						failed.append("%s/%s/%s/%s: %s" % [hero_id, race_id, style_id, weapon_id, "; ".join(PackedStringArray(errors))])
	eq(combos, 189, "number of race/style/weapon combinations")
	eq(failed.size(), 0, "illegal combinations: %s" % "\n".join(PackedStringArray(failed)))


func test_every_signature_item_and_rogue_special_is_legal() -> void:
	for hero_id in db.heroes:
		for item in db.heroes[hero_id]["signature_options"]:
			no_errors(hero(hero_id, {"signature_item": item}), "%s with %s" % [hero_id, item])
	for special in db.classes["rogue"]["special_ability_options"]:
		no_errors(hero("understudy", {"special_ability": special, "rogue_bonus_feat": "toughness"}), "rogue special %s" % special)


func test_half_orc_reach_fighter_raises_int_for_combat_expertise() -> void:
	var r := hero("warden", {"race": "half_orc", "style": "reach", "weapon": "glaive", "human_bonus_feat": ""})
	no_errors(r, "half-orc reach fighter")
	var c: Creature = r["creature"]
	eq(int(c.base_abilities["int"]), 13, "Int 13 - 2 race + 2 level increases")
	eq(int(c.base_abilities["str"]), 19, "Str 17 + 2 race, no level increases")
	eq(c.reach_ft, 10, "glaive reach")
	check(not c.threatens_adjacent, "glaive does not threaten adjacent squares")


func test_size_speed_and_armor() -> void:
	var halfling: Creature = hero("understudy", {"race": "halfling"})["creature"]
	# Dex 17 + 2 race + 2 + 4 gloves = 25 (+7); +7 BAB +7 Dex +2 weapon +1 size
	eq(halfling.attack_bonus(halfling.main_weapon), 17, "halfling rogue attack")
	# 10 + 6 armor + 6 (mithral shirt max Dex) + 1 ring + 1 size
	eq(halfling.ac(), 24, "halfling rogue AC")
	eq(halfling.speed_ft, 20, "halfling speed")
	eq(halfling.damage_dice(halfling.main_weapon), "1d4", "Small rapier")
	var dwarf: Creature = hero("warden", {"race": "dwarf", "human_bonus_feat": ""})["creature"]
	eq(dwarf.speed_ft, 20, "dwarves keep 20 ft in heavy armor")
	eq(dwarf.darkvision_ft, 60, "dwarf darkvision")
	var dual: Creature = hero("warden", {"style": "two_weapon", "weapon": "longsword", "human_bonus_feat": "mobility"})["creature"]
	eq(dual.speed_ft, 30, "mithral breastplate counts as light armor for speed")
	check(not dual.off_weapon.is_empty(), "off-hand weapon")


func test_illegal_choices_are_rejected() -> void:
	check(not (hero("warden", {"weapon": "rapier"})["errors"] as Array).is_empty(), "weapon not offered by the style")
	check(not (hero("warden", {"race": "tiefling"})["errors"] as Array).is_empty(), "unknown race")
	check(not (hero("warden", {"signature_item": "belt_of_giant_strength_4"})["errors"] as Array).is_empty(), "item not on the signature list")
	check(not (hero("understudy", {"special_ability": ""})["errors"] as Array).is_empty(), "rogue must pick a special ability")
	check(not (hero("warden", {"human_bonus_feat": "spell_penetration"})["errors"] as Array).is_empty(), "bonus feat not on the style's list")
	var too_many_fifth := ["cone_of_cold", "cloudkill", "passwall", "wall_of_force", "wall_of_stone"]
	check(not (hero("archivist", {"spellbook": too_many_fifth, "prepared": {}})["errors"] as Array).is_empty(), "five 5th-level spells exceed the limit of four")
	check(not (hero("archivist", {"spellbook": ["teleport"], "prepared": {}})["errors"] as Array).is_empty(), "excluded spell")
