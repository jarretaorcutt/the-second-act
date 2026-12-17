extends TestCase
## The turn system with forced dice: movement, attacks of opportunity, full
## attacks, Cleave, Opportunist, spells, the cloaker, dying, and whole fights.


func _hero(id: String, overrides: Dictionary = {}) -> Creature:
	return hero(id, overrides)["creature"]


func _battle(p_cols: int = 16, p_rows: int = 20, dice_values: Array = []) -> Battle:
	var d := Dice.new(11)
	d.force(dice_values)
	return Battle.create(db, d, p_cols, p_rows)


func _lines_have(b: Battle, text: String) -> bool:
	for l in b.lines:
		if l.contains(text):
			return true
	return false


# --- Movement ---------------------------------------------------------------------

func test_movement_costs() -> void:
	var b := _battle(12, 12)
	var f := b.add(_hero("understudy"), "party", Vector2i(0, 0))
	var r := b.reachable(f, 30)
	eq(int(r[Vector2i(6, 0)]["cost"]), 30, "six squares straight = 30 ft")
	eq(int(r[Vector2i(4, 4)]["cost"]), 30, "four diagonals = 5+10+5+10")
	check(not r.has(Vector2i(5, 5)), "five diagonals cost 35 ft")
	eq((r[Vector2i(3, 0)]["path"] as Array).size(), 3, "path lists each square entered")
	b.mark_rect(b.difficult, [1, 0, 1, 11])
	r = b.reachable(f, 30)
	eq(int(r[Vector2i(2, 0)]["cost"]), 15, "a difficult square costs 10 ft")
	check(r.has(Vector2i(5, 0)) and not r.has(Vector2i(6, 0)), "10 for the difficult square + 4 x 5 = 30; one square less than open ground")


func test_walls_block_and_corners_cannot_be_cut() -> void:
	var b := _battle(6, 6)
	var f := b.add(_hero("understudy"), "party", Vector2i(0, 0))
	b.blocked[Vector2i(1, 0)] = true
	b.blocked[Vector2i(0, 1)] = true
	eq(b.reachable(f, 30).size(), 0, "boxed in: the diagonal would cut two wall corners")


func test_allies_can_be_passed_but_enemies_cannot() -> void:
	var b := _battle(5, 1)
	var r0 := b.add(_hero("understudy"), "party", Vector2i(0, 0))
	b.add(_hero("warden"), "party", Vector2i(1, 0))
	b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(3, 0))
	var r := b.reachable(r0, 30)
	check(r.has(Vector2i(2, 0)), "moves through the ally's square")
	check(not r.has(Vector2i(1, 0)), "cannot end in the ally's square")
	check(not r.has(Vector2i(4, 0)), "cannot move through the enemy")


func test_stage_edge_costs_double_except_for_fliers() -> void:
	var b := _battle(6, 8)
	b.stage_rows = 3
	var f := b.add(_hero("understudy"), "party", Vector2i(2, 5))
	var r := b.reachable(f, 30)
	eq(int(r[Vector2i(2, 2)]["cost"]), 20, "5 + climbing onto the stage 10 + 5")
	var cl := b.add(db.make_monster("cloaker"), "foes", Vector2i(0, 4))
	eq(cl.speed_now(), 40, "the cloaker uses its 40-ft fly speed")
	r = b.reachable(cl, 40)
	eq(int(r[Vector2i(0, 1)]["cost"]), 15, "fliers ignore the stage edge")


# --- Attacks of opportunity and the action economy ------------------------------------

func test_five_foot_step_does_not_provoke_but_moving_does() -> void:
	# Initiative: the cultist acts first so it is no longer flat-footed.
	var b := _battle(10, 10, [1, 20])
	var f := b.add(_hero("warden"), "party", Vector2i(4, 4))
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(5, 4))
	b.begin()
	check(b.current() == c, "the cultist rolled higher")
	b.end_turn()
	check(b.current() == f, "then the fighter")
	check(b.move_to(f, Vector2i(3, 4)), "a 5-foot step away")
	eq(c.aoo_used, 0, "a 5-foot step provokes nothing")
	check(not b.move_options(f).has(Vector2i(1, 4)), "no moving after a 5-foot step")
	check(b.can_full_round(f), "a 5-foot step still allows a full attack")

	var b2 := _battle(10, 10, [1, 20, 2])
	var f2 := b2.add(_hero("warden"), "party", Vector2i(4, 4))
	var c2 := b2.add(db.make_monster("cult_acolyte"), "foes", Vector2i(5, 4))
	b2.begin()
	b2.end_turn()
	check(b2.move_to(f2, Vector2i(1, 4)), "moves 15 ft away")
	eq(c2.aoo_used, 1, "leaving the threatened square provokes once")
	check(_lines_have(b2, "attack of opportunity"), "logged")
	eq(f2.position, Vector2i(1, 4), "the miss (natural 2) lets the move finish")
	check(not b2.can_full_round(f2), "no full attack after a move action")
	check(b2.can_standard(f2), "a standard action is left")


func test_flat_footed_creature_cannot_make_attacks_of_opportunity() -> void:
	var b := _battle(10, 10, [20, 1])
	var f := b.add(_hero("warden"), "party", Vector2i(4, 4))
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(5, 4))
	b.begin()
	check(c.flat_footed, "the cultist has not acted yet")
	b.move_to(f, Vector2i(1, 4))
	eq(c.aoo_used, 0, "flat-footed, no Combat Reflexes: no attack of opportunity")


func test_shooting_while_threatened_provokes() -> void:
	var b := _battle(10, 10, [1, 20, 2, 1])
	var f := b.add(_hero("warden"), "party", Vector2i(4, 4))
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(5, 4))
	b.add(_hero("archivist"), "party", Vector2i(9, 9))
	b.begin()
	# The cultist rolled 21 and goes first. Skip round 1 so nobody is flat-footed.
	b.end_turn()
	b.end_turn()
	b.end_turn()
	check(b.current() == c, "the cultist's second turn")
	check(b.attack(c, f, false, true), "fires the crossbow point blank")
	eq(f.aoo_used, 1, "the fighter gets an attack of opportunity")
	check(not bool(c.memory["loaded"]), "the crossbow needs reloading")
	check(not b.can_attack(c, f, true), "cannot fire an empty crossbow")


func test_crossbow_reload_is_a_move_action() -> void:
	var b := _battle(20, 20, [20, 1, 10, 3])
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(0, 0))
	var w := b.add(_hero("archivist"), "party", Vector2i(10, 10))
	b.begin()
	check(b.attack(c, w, false, true), "shoots")
	check(b.reload(c), "reloads with the move action")
	check(bool(c.memory["loaded"]), "loaded again")
	check(not b.reload(c), "nothing left to reload with")


# --- Full attacks, Cleave, Opportunist ------------------------------------------------

func test_full_attack_sequences() -> void:
	var b := _battle()
	var f := b.add(_hero("warden"), "party", Vector2i(0, 0))
	eq(b.attack_sequence(f, false).size(), 2, "BAB +10: two attacks")
	eq(f.attack_bonus(f.main_weapon, {"attack_index": 1}), 15, "second attack at +15")
	f.add_effect({"id": "haste", "name": "Haste", "attack": 1, "ac": {"dodge": 1}, "speed_bonus": 30, "extra_attack": true})
	eq(b.attack_sequence(f, false).size(), 3, "haste adds one attack")
	eq(f.attack_bonus(f.main_weapon), 21, "haste +1 to attack")
	eq(f.speed_now(), 40, "haste: +30 ft, capped at double base speed (20)")
	var tw := b.add(_hero("warden", {"style": "two_weapon", "weapon": "longsword"}), "party", Vector2i(2, 0))
	eq(b.attack_sequence(tw, false).size(), 4, "two main-hand and two off-hand attacks")
	var cl := b.add(db.make_monster("cloaker"), "foes", Vector2i(5, 5))
	eq(b.attack_sequence(cl, false).size(), 2, "tail slap and bite")
	eq(cl.max_aoo(), 4, "Combat Reflexes with Dex 16: four attacks of opportunity")


func test_cleave_after_a_kill() -> void:
	var b := _battle(10, 10, [20, 1, 1, 15, 3, 3, 15, 3, 3])
	var f := b.add(_hero("warden"), "party", Vector2i(4, 4))
	var a := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(5, 4))
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(4, 5))
	a.name = "A"
	c.name = "B"
	a.hp = 5
	c.hp = 5
	b.begin()
	check(b.attack(f, a, false), "attack action on A")
	check(a.hp <= 0, "A drops")
	check(c.hp <= 0, "Cleave carries the swing into B")
	check(_lines_have(b, "cleaves into B"), "logged")
	eq(b.outcome, "victory", "both foes are down")


func test_opportunist_follows_an_ally_hit() -> void:
	var b := _battle(10, 10, [10, 20, 1, 15, 3, 3, 15, 3, 1, 1, 1, 1, 1])
	var f := b.add(_hero("warden"), "party", Vector2i(4, 5))
	var r := b.add(_hero("understudy"), "party", Vector2i(6, 5))
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(5, 5))
	c.hp = 100
	b.begin()
	check(b.current() == r, "the rogue acts first")
	b.end_turn()
	check(b.attack(f, c, false), "the fighter hits")
	check(bool(r.memory["opportunist_used"]), "the rogue takes an opportunist attack")
	eq(r.aoo_used, 1, "it counts as an attack of opportunity")
	eq(c.hp, 100 - 19 - (3 + 3 + 5), "fighter 19; rogue 3 + 3 + sneak attack 5d6 = 5 (flanking)")


# --- Defenses: mirror image, concealment, invisibility, stoneskin, cover ---------------

func test_mirror_image_absorbs_attacks() -> void:
	var w := _hero("archivist")
	w.position = Vector2i(4, 4)
	var c := db.make_monster("cult_acolyte", Vector2i(5, 4))
	w.add_effect({"id": "mirror_image", "images": 3})
	var d := Dice.new()
	d.force([2, 15])
	var r := Combat.attack(c, w, c.main_weapon, d)
	check(bool(r["image"]), "the d4 picked an image")
	eq(int(w.get_effect("mirror_image")["images"]), 2, "the image vanishes")
	eq(w.hp, w.hp_max, "the wizard is untouched")
	d.force([1, 15, 3])
	r = Combat.attack(c, w, c.main_weapon, d)
	check(not r.has("image") and bool(r["hit"]), "the d4 picked the wizard this time")


func test_concealment_miss_chance() -> void:
	var c := db.make_monster("cloaker", Vector2i(4, 4))
	var f := _hero("warden")
	f.position = Vector2i(3, 4)
	c.add_effect({"id": "obscure_vision", "miss_chance": 20})
	var d := Dice.new()
	d.force([16, 15])
	var r := Combat.attack(f, c, f.main_weapon, d)
	check(bool(r["concealed_miss"]) and not bool(r["hit"]), "d% 15 is within the 20% miss chance")
	d.force([16, 50, 2, 2])
	r = Combat.attack(f, c, f.main_weapon, d)
	check(bool(r["hit"]), "d% 50 gets through")


func test_greater_invisibility_enables_sneak_attack() -> void:
	var rg := _hero("understudy")
	rg.position = Vector2i(4, 4)
	var c := db.make_monster("cult_acolyte", Vector2i(5, 4))
	rg.add_effect({"id": "invisible", "invisible": true, "ends_on_attack": false})
	var d := Dice.new()
	d.force([5, 3, 1, 1, 1, 1, 1])
	var r := Combat.attack(rg, c, rg.main_weapon, d)
	check(bool(r["unseen_attacker"]), "the cultist cannot see the rogue")
	eq(int(r["bonus"]), 17, "+15 and +2 for an unseen attacker")
	eq(int(r["ac"]), 14, "the cultist loses its Dex bonus (flat-footed AC 14)")
	eq(int(r["sneak_dice"]), 5, "sneak attack applies")
	check(rg.has_effect("invisible"), "greater invisibility lasts")
	rg.add_effect({"id": "invisible", "invisible": true, "ends_on_attack": true})
	d.force([15, 3, 1, 1, 1, 1, 1])
	r = Combat.attack(rg, c, rg.main_weapon, d)
	check(not rg.has_effect("invisible"), "plain invisibility ends after the attack")
	eq(Combat.miss_chance(c, rg), 0, "visible again")


func test_stoneskin_absorbs_weapon_damage() -> void:
	var w := _hero("archivist")
	w.position = Vector2i(4, 4)
	var c := db.make_monster("cult_acolyte", Vector2i(5, 4))
	w.add_effect({"id": "stoneskin", "dr": 10, "dr_bypass": "adamantine", "absorb": 20})
	var d := Dice.new()
	d.force([19, 6])
	var r := Combat.attack(c, w, c.main_weapon, d)
	eq(int(r["dr_prevented"]), 7, "all 7 points stopped")
	eq(w.hp, w.hp_max, "no damage")
	eq(int(w.get_effect("stoneskin")["absorb"]), 13, "13 points of protection left")


func test_line_of_sight_and_cover() -> void:
	var b := _battle(10, 10)
	var a := b.add(_hero("understudy", {"style": "sniper", "weapon": "shortbow"}), "party", Vector2i(0, 5))
	var t := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(6, 5))
	check(b.has_line_of_sight(a, t), "clear hall")
	b.blocked[Vector2i(3, 5)] = true
	check(not b.has_line_of_sight(a, t), "a pillar blocks the line")
	b.blocked.clear()
	var m := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(3, 5))
	check(b.soft_cover(a, t), "a creature in between gives cover")
	m.position = Vector2i(3, 8)
	check(not b.soft_cover(a, t), "no one in between")
	var f := b.add(_hero("warden"), "party", Vector2i(7, 5))
	check(b._engaged_with_allies(a, t), "the target is in melee with an ally: -4 to shoot")
	f.position = Vector2i(9, 9)
	check(not b._engaged_with_allies(a, t), "not engaged")


# --- Areas and spells ----------------------------------------------------------------

func test_burst_and_cone_templates() -> void:
	eq(Battle.burst_squares(Vector2i(10, 10), 20, 30, 30).size(), 44, "20-ft radius burst")
	eq(Battle.burst_squares(Vector2i(10, 10), 10, 30, 30).size(), 12, "10-ft radius burst")
	eq(Battle.burst_squares(Vector2i(0, 0), 20, 30, 30).size(), 11, "a corner of the room keeps one quadrant")
	var cone := Battle.cone_squares(Vector2i(5, 5), Vector2(15, 5.5), 60, 30, 30)
	check(cone.has(Vector2i(16, 5)) and not cone.has(Vector2i(17, 5)), "60 ft long")
	check(not cone.has(Vector2i(5, 0)) and not cone.has(Vector2i(4, 5)), "nothing behind or beside the caster")


func test_fireball_in_battle() -> void:
	var dice_values := [20, 1, 1]
	for i in 10:
		dice_values.append(3)
	dice_values.append_array([1, 20])
	var b := _battle(16, 20, dice_values)
	var w := b.add(_hero("archivist"), "party", Vector2i(2, 15))
	var c1 := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(8, 5))
	var c2 := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(9, 5))
	b.begin()
	check(b.current() == w, "wizard first")
	check(b.cast(w, "fireball", null, Vector2i(9, 6)), "casts at the intersection between them")
	eq(c1.hp, 22 - 30, "failed Reflex: 30")
	eq(c2.hp, 22 - 15, "saved: 15")
	eq((w.prepared["3"] as Array).count("fireball"), 1, "one fireball left")
	check(not b.can_standard(w), "casting used the standard action")


func test_magic_missile_and_shield() -> void:
	var b := _battle(16, 20, [20, 1, 4, 4, 4, 4, 4])
	var w := b.add(_hero("archivist"), "party", Vector2i(2, 15))
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(5, 12))
	c.hp = 40
	b.begin()
	check(b.cast(w, "magic_missile", c), "casts")
	eq(c.hp, 40 - 25, "five missiles of 1d4+1 at caster level 10")
	var b2 := _battle(16, 20, [20, 1])
	var w2 := b2.add(_hero("archivist"), "party", Vector2i(2, 15))
	var c2 := b2.add(db.make_monster("cult_acolyte"), "foes", Vector2i(5, 12))
	c2.add_effect({"id": "shield", "blocks_spells": ["magic_missile"]})
	b2.begin()
	b2.cast(w2, "magic_missile", c2)
	eq(c2.hp, 22, "a shield spell stops magic missiles")


func test_haste_and_defensive_casting() -> void:
	var b := _battle(16, 20, [20, 1, 1, 1, 15])
	var w := b.add(_hero("archivist"), "party", Vector2i(5, 5))
	var f := b.add(_hero("warden"), "party", Vector2i(6, 5))
	var r := b.add(_hero("understudy"), "party", Vector2i(15, 19))
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(4, 5))
	b.begin()
	check(b.current() == w, "the wizard's turn")
	c.flat_footed = false
	check(b.cast(w, "haste"), "casts haste while threatened")
	check(_lines_have(b, "casting defensively"), "a Concentration check, no attack of opportunity")
	eq(c.aoo_used, 0, "casting defensively does not provoke")
	check(w.has_effect("haste") and f.has_effect("haste"), "caster and the fighter beside it")
	check(not r.has_effect("haste"), "the rogue is too far away")


# --- The cloaker ---------------------------------------------------------------------

func test_cloaker_stat_block() -> void:
	var c := db.make_monster("cloaker")
	eq(c.ac(), 19, "AC 19")
	eq(c.touch_ac(), 12, "touch 12")
	eq(c.flat_footed_ac(), 16, "flat-footed 16")
	eq(c.hp, 45, "45 hp")
	eq(c.initiative, 7, "Init +7")
	eq(c.space_squares, 2, "Large: 10 ft")
	eq(c.reach_ft, 10, "10-ft reach")
	eq(int(c.main_weapon["monster_bonus"]), 8, "tail slap +8")
	eq(String(c.main_weapon["monster_damage"]), "1d6+5", "tail slap 1d6+5")
	eq(int(c.monster_attacks[1]["reach_ft"]), 5, "bite has 5-ft reach")


func test_moan_of_fear() -> void:
	var b := _battle(16, 20, [10, 1, 1, 20, 1, 20, 1])
	var f := b.add(_hero("warden"), "party", Vector2i(6, 8))
	var w := b.add(_hero("archivist"), "party", Vector2i(8, 9))
	var r := b.add(_hero("understudy"), "party", Vector2i(10, 8))
	var cl := b.add(db.make_monster("cloaker"), "foes", Vector2i(7, 5))
	b.begin()
	check(b.current() == cl, "the cloaker acts first")
	check(b.use_power(cl, "moan_fear"), "moans")
	check(f.is_panicked() and r.is_panicked(), "fighter and rogue fail (natural 1s)")
	check(not w.is_panicked(), "the wizard saves")
	check(w.immunities.size() == 1, "and is immune to this cloaker's fear moan")
	eq(f.save_total("will"), int(f.saves["will"]) - 2, "panicked: -2 on saves")
	b.end_turn()
	check(b.current() == f, "the fighter's turn")
	var before := Grid.creature_distance_ft(f, cl)
	b.run_ai_turn()
	check(Grid.creature_distance_ft(f, cl) > before, "the panicked fighter flees")


func test_cloaker_reveal_costs_sanity() -> void:
	var b := _battle(16, 20, [20, 1, 99, 3])
	var f := b.add(_hero("warden"), "party", Vector2i(6, 15))
	var cl := b.add(db.make_monster("cloaker"), "foes", Vector2i(7, 1))
	cl.memory["disguised"] = true
	b.reveal = {"loss": "0/1d4", "text": "It unfolds."}
	b.begin()
	check(not b.can_attack(f, cl), "nobody knows it is a creature yet")
	b.end_turn()
	var sanity_before := f.sanity.current
	b.run_ai_turn()
	check(not bool(cl.memory["disguised"]), "revealed on its turn")
	eq(f.sanity.current, sanity_before - 3, "failed check (99): loses 1d4 = 3")


# --- Dying and the end of the fight -----------------------------------------------------

func test_dying_hero_bleeds_or_stabilizes() -> void:
	var b := _battle(16, 20, [20, 2, 1, 50])
	var d := b.add(_hero("understudy"), "party", Vector2i(0, 0))
	var w := b.add(_hero("archivist"), "party", Vector2i(3, 0))
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(10, 10))
	d.hp = -1
	b.begin()
	eq(d.hp, -2, "loses 1 hp on its turn (d% 50)")
	check(b.current() == w, "the turn passes on")
	b.end_turn()
	b.dice.force([5])
	b.end_turn()
	check(bool(d.memory.get("stable", false)), "d% 5: stable")
	c.hp = 0
	b.end_turn()
	eq(b.outcome, "victory", "the last foe is down")


# --- Whole encounter ----------------------------------------------------------------------

func _party_at(spots: Array) -> Array[Creature]:
	var out: Array[Creature] = []
	var i := 0
	for id in db.party:
		var c := _hero(id)
		c.position = spots[i]
		out.append(c)
		i += 1
	return out


func test_the_house_loads() -> void:
	var b := Battle.from_encounter(db, "the_house", _party_at([Vector2i(7, 17), Vector2i(8, 18), Vector2i(8, 17)]), Dice.new(1))
	eq(b.creatures.size(), 10, "3 heroes, 6 cultists, 1 cloaker")
	check(b.blocked.has(Vector2i(0, 4)) and b.difficult.has(Vector2i(3, 12)), "pillars and seats")
	check(not b.difficult.has(Vector2i(7, 12)), "the aisle is clear")
	for c in b.creatures:
		check(b.can_stand(c, c.position), "%s starts on an open square" % c.name)


## Plays the whole fight with the built-in tactics on several seeds. Every fight
## must end, and the log must show the cloaker revealed.
func test_the_house_plays_to_the_end() -> void:
	var wins := 0
	var results: Array[String] = []
	for seed_value in [1, 2, 3, 4, 5, 6]:
		var b := Battle.from_encounter(db, "the_house", _party_at([Vector2i(7, 17), Vector2i(8, 18), Vector2i(8, 17)]), Dice.new(seed_value))
		b.begin()
		var turns := 0
		while b.outcome == "" and turns < 400 and b.round_num <= 40:
			var who := b.current()
			b.run_ai_turn()
			if b.outcome == "" and b.current() == who:
				b.end_turn()
			turns += 1
		check(b.outcome != "", "seed %d: the fight ends (round %d)" % [seed_value, b.round_num])
		check(_lines_have(b, "not cloth"), "seed %d: the cloaker is revealed" % seed_value)
		if b.outcome == "victory":
			wins += 1
		results.append("seed %d: %s in %d rounds" % [seed_value, b.outcome, b.round_num])
	print("   the_house autoplay: ", ", ".join(PackedStringArray(results)))
	check(wins >= 4, "three 10th-level heroes should usually win the opening fight (%d of 6)" % wins)
