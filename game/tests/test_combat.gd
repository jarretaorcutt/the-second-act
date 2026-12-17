extends TestCase
## Combat with forced dice, so every number is known in advance.


func _fighter(pos: Vector2i) -> Creature:
	var c: Creature = hero("warden")["creature"]
	c.position = pos
	return c


func _rogue(pos: Vector2i, overrides: Dictionary = {}) -> Creature:
	var c: Creature = hero("understudy", overrides)["creature"]
	c.position = pos
	return c


func test_plain_hit() -> void:
	var f := _fighter(Vector2i(4, 5))
	var ghoul := db.make_monster("ghoul", Vector2i(5, 5))
	var d := Dice.new()
	d.force([15, 4, 3])
	var r := Combat.attack(f, ghoul, f.main_weapon, d)
	check(bool(r["hit"]), "15 + 20 beats AC 14")
	check(not bool(r["threat"]), "15 is below the 17-20 threat range")
	eq(int(r["damage"]), 20, "4 + 3 + 13")
	eq(ghoul.hp, 13 - 20, "ghoul hit points")


func test_critical_hit_multiplies_dice_and_bonuses() -> void:
	var f := _fighter(Vector2i(4, 5))
	var cultist := db.make_monster("cult_acolyte", Vector2i(5, 5))
	var d := Dice.new()
	d.force([17, 10, 1, 2, 3, 4])
	var r := Combat.attack(f, cultist, f.main_weapon, d)
	check(bool(r["crit"]), "17 threatens; 10 + 20 confirms against AC 15")
	eq(int(r["damage"]), (1 + 2 + 13) + (3 + 4 + 13), "damage rolled twice")
	eq(d.forced_remaining(), 0, "all forced dice used")


func test_crit_immune_target_skips_confirmation() -> void:
	var f := _fighter(Vector2i(4, 5))
	var ghoul := db.make_monster("ghoul", Vector2i(5, 5))
	var d := Dice.new()
	d.force([19, 5, 5])
	var r := Combat.attack(f, ghoul, f.main_weapon, d)
	check(bool(r["threat"]), "19 is a threat")
	check(not bool(r["crit"]), "undead are immune to criticals")
	check(not r.has("confirm_roll"), "no confirmation roll")
	eq(int(r["damage"]), 23, "5 + 5 + 13")


func test_natural_one_and_twenty() -> void:
	var f := _fighter(Vector2i(4, 5))
	var skum := db.make_monster("skum", Vector2i(5, 5))
	var d := Dice.new()
	d.force([1])
	check(not bool(Combat.attack(f, skum, f.main_weapon, d)["hit"]), "a natural 1 always misses")
	var wiz: Creature = hero("archivist")["creature"]
	wiz.position = Vector2i(4, 5)
	var cloaker := db.make_monster("cloaker", Vector2i(5, 5))
	d.force([20, 2, 3])
	var r := Combat.attack(wiz, cloaker, wiz.main_weapon, d)
	check(bool(r["hit"]), "a natural 20 always hits (+5 vs AC 19)")
	check(not bool(r["crit"]), "2 + 5 does not confirm")
	eq(int(r["damage"]), 3, "quarterstaff 3 + Str 0")


func test_sneak_attack_when_flanking() -> void:
	var rogue := _rogue(Vector2i(4, 5))
	var f := _fighter(Vector2i(6, 5))
	var cultist := db.make_monster("cult_acolyte", Vector2i(5, 5))
	var d := Dice.new()
	d.force([10, 3, 1, 2, 3, 4, 5])
	var r := Combat.attack(rogue, cultist, rogue.main_weapon, d, {"allies": [f]})
	check(bool(r["flanked"]), "fighter on the far side")
	eq(int(r["bonus"]), 17, "+15 and +2 flanking")
	eq(int(r["sneak_damage"]), 15, "5d6 forced to 1..5")
	eq(int(r["damage"]), 3 + 3 + 15, "rapier + bonus + sneak")


func test_no_sneak_attack_against_immune_creatures() -> void:
	var rogue := _rogue(Vector2i(4, 5))
	var f := _fighter(Vector2i(6, 5))
	var ghoul := db.make_monster("ghoul", Vector2i(5, 5))
	var d := Dice.new()
	d.force([10, 3])
	var r := Combat.attack(rogue, ghoul, rogue.main_weapon, d, {"allies": [f]})
	check(bool(r["flanked"]), "the ghoul is flanked")
	eq(int(r["sneak_damage"]), 0, "but undead take no sneak attack")
	eq(int(r["damage"]), 6, "rapier only")
	var mouther := db.make_monster("gibbering_mouther", Vector2i(5, 5))
	d.force([10, 3])
	r = Combat.attack(rogue, mouther, rogue.main_weapon, d, {"allies": [f]})
	check(not bool(r["flanked"]), "the mouther cannot be flanked")
	eq(int(r["sneak_damage"]), 0, "and is immune to sneak attack")


func test_sneak_attack_on_flat_footed_target() -> void:
	var rogue := _rogue(Vector2i(4, 5))
	var cultist := db.make_monster("cult_acolyte", Vector2i(5, 5))
	cultist.flat_footed = true
	eq(cultist.ac(), 14, "flat-footed AC")
	var d := Dice.new()
	d.force([10, 3, 1, 1, 1, 1, 1])
	var r := Combat.attack(rogue, cultist, rogue.main_weapon, d)
	eq(int(r["sneak_damage"]), 5, "sneak attack without flanking")


func test_ranged_sneak_attack_limit() -> void:
	var sniper := _rogue(Vector2i(0, 0), {"style": "sniper", "weapon": "shortbow", "human_bonus_feat": "dodge"})
	var cultist := db.make_monster("cult_acolyte", Vector2i(6, 0))
	cultist.flat_footed = true
	var d := Dice.new()
	d.force([15, 2, 1, 1, 1, 1, 1])
	var r := Combat.attack(sniper, cultist, sniper.main_weapon, d)
	eq(int(r["distance_ft"]), 30, "six squares")
	eq(int(r["sneak_damage"]), 5, "sneak attack at 30 ft")
	cultist.position = Vector2i(7, 0)
	d.force([15, 2])
	r = Combat.attack(sniper, cultist, sniper.main_weapon, d)
	eq(int(r["sneak_damage"]), 0, "no sneak attack at 35 ft")


func test_crippling_strike() -> void:
	var rogue := _rogue(Vector2i(4, 5), {"special_ability": "crippling_strike"})
	var f := _fighter(Vector2i(6, 5))
	var cultist := db.make_monster("cult_acolyte", Vector2i(5, 5))
	var d := Dice.new()
	d.force([10, 3, 1, 1, 1, 1, 1])
	Combat.attack(rogue, cultist, rogue.main_weapon, d, {"allies": [f]})
	eq(int(cultist.ability_damage.get("str", 0)), 2, "2 points of Strength damage")
	eq(cultist.ability_mod("str"), 0, "Str 13 becomes 11")


func test_uncanny_dodge_keeps_dex_when_flat_footed() -> void:
	var rogue := _rogue(Vector2i(0, 0))
	rogue.flat_footed = true
	eq(rogue.ac(), 23, "uncanny dodge")
	var f := _fighter(Vector2i(0, 0))
	f.flat_footed = true
	eq(f.ac(), 21, "the fighter loses Dex when flat-footed")


func test_area_damage_and_evasion() -> void:
	var d := Dice.new()
	var rogue := _rogue(Vector2i(0, 0))
	d.force([5])
	eq(int(Combat.area_damage(rogue, 35, "ref", 19, d)["damage"]), 0, "evasion: 5 + 15 saves, no damage")
	rogue.hp = rogue.hp_max
	d.force([2])
	eq(int(Combat.area_damage(rogue, 35, "ref", 19, d)["damage"]), 35, "failed save: full damage")
	var f := _fighter(Vector2i(0, 0))
	d.force([15])
	eq(int(Combat.area_damage(f, 35, "ref", 19, d)["damage"]), 17, "no evasion: half, rounded down")
	var imp := _rogue(Vector2i(0, 0), {"special_ability": "improved_evasion"})
	d.force([2])
	eq(int(Combat.area_damage(imp, 35, "ref", 19, d)["damage"]), 17, "improved evasion halves a failure")


func test_fireball_from_the_wizard() -> void:
	var wiz: Creature = hero("archivist")["creature"]
	var a := db.make_monster("cult_acolyte", Vector2i(10, 10))
	var b := db.make_monster("cult_acolyte", Vector2i(11, 10))
	var d := Dice.new()
	d.force([6, 6, 6, 6, 6, 6, 6, 6, 6, 6, 18, 2])
	var r := Spellcasting.cast_area_damage(db, wiz, "fireball", [a, b], d)
	check(bool(r["cast"]), "fireball was prepared")
	eq(String(r["dice"]), "10d6", "10d6 at caster level 10")
	eq(int(r["rolled"]), 60, "forced sixes")
	eq(int(r["dc"]), 19, "DC")
	eq(int(r["results"][0]["damage"]), 30, "18 + 1 saves: half")
	eq(int(r["results"][1]["damage"]), 60, "2 + 1 fails: full")
	eq(wiz.sanity.current, 65, "fireball costs no Sanity")
	eq((wiz.prepared["3"] as Array).count("fireball"), 1, "one fireball left")


func test_initiative_order() -> void:
	var d := Dice.new()
	var f := _fighter(Vector2i(0, 0))
	var rogue := _rogue(Vector2i(1, 0))
	var ghoul := db.make_monster("ghoul", Vector2i(5, 5))
	d.force([10, 6, 15])
	var order := Combat.roll_initiative([f, rogue, ghoul], d)
	eq(order[0], ghoul, "ghoul 15 + 2 = 17 goes first")
	eq(order[1], rogue, "rogue 6 + 10 ties the fighter 10 + 6 and wins on the higher modifier")
	eq(order[2], f, "fighter last")
