extends TestCase
## The campaign's monsters: stat blocks checked against the SRD, and every new
## power and condition (ghoul and ghast paralysis, stench, gibbering, spittle,
## corporeal instability, enslave, hypnotic pattern, the herald's spells, the
## King in Yellow's powers) run with forced dice.

const NONE := Vector2i(-1, -1)


func _battle(dice_values: Array = [], p_cols: int = 16, p_rows: int = 20) -> Battle:
	var d := Dice.new(11)
	d.force(dice_values)
	return Battle.create(db, d, p_cols, p_rows)


func _hero(id: String, overrides: Dictionary = {}) -> Creature:
	var built := hero(id, overrides)
	no_errors(built, id)
	return built["creature"]


func _lines_have(b: Battle, text: String) -> bool:
	for l in b.lines:
		if l.contains(text):
			return true
	return false


func _count_lines(b: Battle, text: String) -> int:
	var n := 0
	for l in b.lines:
		if l.contains(text):
			n += 1
	return n


## Ends turns until it is `c`'s turn (at most two rounds).
func _turn_of(b: Battle, c: Creature) -> void:
	for i in b.order.size() * 2:
		if b.current() == c:
			return
		b.end_turn()


func _confuse(t: Creature, source: Creature, rounds: int = 5) -> void:
	t.add_effect({"id": "confused", "name": "Confused", "confused": true, "rounds": rounds, "caster": source.get_instance_id()})


# --- Stat blocks -------------------------------------------------------------------------

func test_stat_blocks_checked_against_the_srd() -> void:
	var g := db.make_monster("ghoul")
	eq(g.monster_attacks.size(), 3, "ghoul: a bite and two claws")
	eq(String(g.monster_attacks[1]["monster_damage"]), "1d3", "claw 1d3")
	check(g.monster_attacks[1].has("on_hit") and g.monster_attacks[2].has("on_hit"), "the claws paralyze too")
	check(bool(g.monster_attacks[1]["full_attack_only"]), "claws only in a full attack")
	var gh := db.make_monster("ghast")
	eq([gh.hp_max, gh.ac(), gh.touch_ac(), gh.flat_footed_ac(), gh.initiative], [29, 17, 13, 14, 3], "ghast hp, AC and initiative")
	eq([int(gh.main_weapon["monster_bonus"]), String(gh.main_weapon["monster_damage"]), int(gh.main_weapon["dc"])], [5, "1d8+3", 15], "ghast bite")
	eq([int(gh.monster_attacks[1]["monster_bonus"]), String(gh.monster_attacks[1]["monster_damage"])], [3, "1d4+1"], "ghast claw")
	check(gh.special.has("stench"), "the ghast stinks")
	var m := db.make_monster("gibbering_mouther")
	eq(m.monster_attacks.size(), 6, "six bites")
	eq(String(m.main_weapon["monster_damage"]), "1", "a bite deals 1 point")
	eq([int(m.saves["fort"]), int(m.saves["ref"]), int(m.saves["will"])], [7, 4, 5], "mouther saves")
	check(m.special.has("gibbering") and m.special.has("spittle"), "gibbering and spittle")
	var cb := db.make_monster("chaos_beast")
	eq([cb.ac(), cb.touch_ac(), cb.flat_footed_ac(), cb.initiative, int(cb.saves["ref"])], [16, 11, 15, 5, 7], "chaos beast AC, initiative, Reflex")
	eq(int(cb.abilities["dex"]), 13, "Dexterity 13")
	eq(cb.monster_attacks.size(), 2, "two claws")
	var sk := db.make_monster("skum")
	eq([int(sk.main_weapon["monster_bonus"]), String(sk.main_weapon["monster_damage"])], [5, "2d6+4"], "skum bite")
	eq(sk.monster_attacks.size(), 3, "a bite and two claws")
	var ab := db.make_monster("aboleth")
	eq(ab.monster_attacks.size(), 4, "four tentacles")
	eq([ab.space_squares, ab.reach_ft, ab.hp_max], [3, 10, 76], "Huge, reach 10, 76 hp")
	var h := db.make_monster("herald")
	eq([h.hp_max, h.ac(), h.touch_ac(), int(h.saves["will"]), h.initiative], [32, 17, 10, 9, 4], "the herald")
	var k := db.make_monster("king_in_yellow")
	eq([k.hp_max, k.ac(), k.touch_ac(), k.flat_footed_ac(), k.space_squares, k.reach_ft], [123, 25, 11, 23, 2, 10], "the King in Yellow")
	eq([int(k.main_weapon["monster_bonus"]), String(k.main_weapon["monster_damage"])], [18, "1d8+6"], "tatters +18, 1d8+6")
	eq([int(db.monsters["herald"]["cr"]), int(db.monsters["king_in_yellow"]["cr"])], [5, 12], "challenge ratings")
	for id in ["herald", "king_in_yellow", "cult_acolyte"]:
		check(bool(db.monsters[id].get("original", false)), "%s is marked as ours" % id)
	for id in ["ghoul", "ghast", "gibbering_mouther", "chaos_beast", "skum", "aboleth"]:
		check(bool(db.monsters[id].get("verified", false)), "%s was checked" % id)
	eq(Powers.validate(db).size(), 0, "every record checks out: %s" % "; ".join(PackedStringArray(Powers.validate(db))))


func test_monster_data_is_applied_on_joining_a_battle() -> void:
	var b := _battle()
	var m := b.add(db.make_monster("gibbering_mouther"), "foes", Vector2i(5, 5))
	var h := b.add(db.make_monster("herald"), "foes", Vector2i(8, 5))
	var ab := b.add(db.make_monster("aboleth"), "foes", Vector2i(10, 10))
	eq(m.level, 4, "4 Hit Dice")
	eq(int(m.effect_with("dr").get("dr", 0)), 5, "damage reduction 5/bludgeoning")
	eq([h.caster_level, h.bab, h.casting_ability], [5, 3, "wis"], "a 5th-level cleric")
	check(b.has_prepared(h, "cleric_hold_person") and b.is_spell("command") and not b.is_spell("enslave"), "prepared cleric spells")
	eq(Powers.save_dc(db, h, db.powers["command"]), 15, "Insanity adds 1: 10 + 1 + Wis 3 + 1")
	eq(Powers.save_dc(db, h, db.powers["blindness_deafness"]), 17, "17 for a 3rd-level spell")
	eq(int(h.skills["concentration"]["total"]), 10, "Concentration +10")
	eq(ab.caster_level, 16, "psionics at caster level 16")
	b.add(db.make_monster("herald"), "foes", Vector2i(12, 5))
	eq(h.prepared["1"].size(), 4, "each herald has its own slots")


func test_damage_reduction_by_damage_type() -> void:
	var b := _battle()
	var m := b.add(db.make_monster("gibbering_mouther"), "foes", Vector2i(5, 5))
	var f := b.add(_hero("warden"), "party", Vector2i(4, 5))
	var d := Dice.new()
	d.force([15, 4, 4])
	var r := Combat.attack(f, m, f.main_weapon, d)
	eq(int(r["dr_prevented"]), 5, "a greatsword is slashing: 5 stopped")
	eq(int(r["damage"]), 8 + f.damage_bonus(f.main_weapon) - 5, "2d6 + bonus - 5")
	eq(Combat.apply_damage_reduction(m, 10, {"types": ["bludgeoning"]}), 0, "a mace gets through")
	eq(Combat.apply_damage_reduction(m, 10, {"types": ["piercing"]}), 5, "a rapier does not")
	eq(Combat.apply_damage_reduction(m, 10, {"damage_type": "fire"}), 0, "energy ignores damage reduction")
	eq(Combat.apply_damage_reduction(m, 10, {"damage_type": "acid"}), 0, "acid too")
	b._log_attack(r, {})
	check(_lines_have(b, "damage reduction stops 5"), "the log says so")


# --- Ghouls and ghasts ---------------------------------------------------------------------

func test_ghoul_claws_paralyze_in_a_full_attack() -> void:
	# Initiative 20 / 1; bite a natural 1; claw 15 hits for 2, Fort 2 fails, 1d4 = 3;
	# second claw 15 hits (helpless) for 1, Fort a natural 20.
	var b := _battle([20, 1, 1, 15, 2, 2, 3, 15, 1, 20])
	var g := b.add(db.make_monster("ghoul"), "foes", Vector2i(5, 5))
	var w := b.add(_hero("archivist"), "party", Vector2i(6, 5))
	b.begin()
	check(b.current() == g, "the ghoul first")
	check(b.attack(g, w, true), "a full attack")
	eq(_count_lines(b, "vs %s" % w.name), 3, "bite and two claws")
	eq(w.hp, w.hp_max - 3, "two claws, 2 + 1")
	check(w.cannot_act() and w.is_helpless(), "paralyzed by a claw")
	eq(int(w.get_effect("paralyzed")["rounds"]), 4, "1d4+1 rounds")
	check(_lines_have(b, "resists"), "the second claw's save is made")
	eq(b.dice.forced_remaining(), 0, "every forced roll used")


func test_ghast_paralysis_works_on_elves_and_its_stench_sickens() -> void:
	# Initiative 20 / 1; bite 19 for 1d8+3 = 7; Fort 2 fails, 1d4+1 = 3 rounds.
	# The elf's turn: stench, Fort 3 fails, (1d6 = 2) + 4 minutes.
	var b := _battle([20, 1, 19, 4, 2, 2, 3, 2])
	var gh := b.add(db.make_monster("ghast"), "foes", Vector2i(5, 5))
	var elf := b.add(_hero("archivist", {"race": "elf"}), "party", Vector2i(6, 5))
	b.begin()
	check(b.attack(gh, elf, false), "the ghast bites")
	eq(elf.hp, elf.hp_max - 7, "1d8+3")
	check(elf.cannot_act(), "an elf is not immune to a ghast")
	eq(int(elf.get_effect("paralyzed")["rounds"]), 3, "1d4+1 rounds")
	b.end_turn()
	check(b.current() == elf, "the elf's turn")
	check(elf.has_effect("sickened"), "the stench: sickened")
	eq(int(elf.get_effect("sickened")["rounds"]), 60, "(1d6+4) minutes = 60 rounds")
	eq(elf.save_total("fort"), int(elf.saves["fort"]) - 2, "-2 on saves")
	check(_lines_have(b, "Stench reaches %s" % elf.name), "logged")
	b.end_turn()
	b.end_turn()
	check(b.current() == elf, "the elf again")
	eq(_count_lines(b, "Stench reaches"), 1, "no new save while sickened")
	eq(b.dice.forced_remaining(), 0, "and no dice rolled for it")


func test_stench_save_lasts_the_fight_and_spares_the_undead() -> void:
	# Initiative: ghast 1, warden 20, ghoul 1. The warden saves (20).
	var b := _battle([1, 20, 1, 20])
	var gh := b.add(db.make_monster("ghast"), "foes", Vector2i(5, 5))
	var f := b.add(_hero("warden"), "party", Vector2i(6, 5))
	var g := b.add(db.make_monster("ghoul"), "foes", Vector2i(5, 6))
	b.begin()
	check(b.current() == f, "the warden first")
	check(not f.has_effect("sickened"), "a natural 20")
	check(f.immunities.has("stench:%d" % gh.get_instance_id()), "immune to this ghast's stench for 24 hours")
	_turn_of(b, g)
	_turn_of(b, f)
	check(not f.has_effect("sickened") and not g.has_effect("sickened"), "neither the immune warden nor the undead ghoul")
	check(not _lines_have(b, "not living"), "the ghoul's immunity is not logged every turn")
	eq(_count_lines(b, "Stench reaches"), 1, "one save in all")
	eq(b.dice.forced_remaining(), 0, "and no more dice")


# --- The gibbering mouther ------------------------------------------------------------------

func test_gibbering_confuses_and_the_table_drives_the_turn() -> void:
	# Initiative: mouther 1, warden 20, wizard 1. Warden: Will 1 fails, 1d2 = 2
	# rounds, d% 15 acts normally. Wizard: Will 20, immune. Round 2: d% 30 babbles.
	var b := _battle([1, 20, 1, 1, 2, 15, 20, 30])
	var m := b.add(db.make_monster("gibbering_mouther"), "foes", Vector2i(5, 2))
	var f := b.add(_hero("warden"), "party", Vector2i(5, 10))
	var w := b.add(_hero("archivist"), "party", Vector2i(8, 12))
	b.begin()
	check(b.current() == f, "the warden first")
	check(not f.confusion().is_empty(), "gibbering 40 ft away: confused")
	check(_lines_have(b, "acts normally"), "d% 15: acts normally")
	check(not f.cannot_act() and b.can_standard(f), "so the player has the turn")
	check(not f.can_make_aoo(), "no attacks of opportunity while confused")
	b.end_turn()
	check(b.current() == w and w.confusion().is_empty(), "the wizard saves")
	check(w.immunities.has("gibbering:%d" % m.get_instance_id()), "and is immune for the fight")
	_turn_of(b, f)
	check(_lines_have(b, "babbles (d% 30)"), "d% 30: babbles")
	check(f.cannot_act() and not b.can_standard(f), "the turn is lost")
	_turn_of(b, m)
	check(f.confusion().is_empty(), "1d2 = 2 rounds, ended on the mouther's count")
	eq(b.dice.forced_remaining(), 0, "every forced roll used")


func test_confusion_table_attack_flee_and_strike_back() -> void:
	# 01-10: attack the one who confused it.
	var b := _battle([1, 20, 5])
	var m := b.add(db.make_monster("gibbering_mouther"), "foes", Vector2i(5, 5))
	var f := b.add(_hero("warden"), "party", Vector2i(5, 6))
	_confuse(f, m)
	b.begin()
	check(b.current() == f and f.cannot_act(), "d% 5: the AI plays the turn")
	eq(int(f.memory["compelled"]), m.get_instance_id(), "it must attack the mouther")
	b.run_ai_turn()
	check(_lines_have(b, "%s makes a full attack on %s" % [f.name, m.name]), "and does")
	# 71-100: attack the nearest creature, here a friend.
	var b2 := _battle([1, 20, 1, 90])
	var c := b2.add(db.make_monster("cult_acolyte"), "foes", Vector2i(0, 0))
	var f2 := b2.add(_hero("warden"), "party", Vector2i(8, 8))
	var w2 := b2.add(_hero("archivist"), "party", Vector2i(9, 9))
	_confuse(f2, c)
	b2.begin()
	check(b2.current() == f2, "the warden first")
	check(b2.can_attack(f2, w2), "compelled: it may attack a friend")
	b2.run_ai_turn()
	check(_lines_have(b2, "%s makes a full attack on %s" % [f2.name, w2.name]), "d% 90: the nearest creature is the wizard")
	check(not b2.can_attack(f2, w2), "only while compelled")
	# 51-70: flee from the one who confused it.
	var b3 := _battle([1, 20, 60])
	var c3 := b3.add(db.make_monster("cult_acolyte"), "foes", Vector2i(8, 6))
	var f3 := b3.add(_hero("warden"), "party", Vector2i(8, 8))
	_confuse(f3, c3)
	b3.begin()
	check(f3.is_panicked(), "d% 60: flees")
	var before := Grid.creature_distance_ft(f3, c3)
	b3.run_ai_turn()
	check(Grid.creature_distance_ft(f3, c3) > before, "away from the acolyte")
	# Attacked while confused: strikes back next turn, no roll.
	var b4 := _battle([20, 10, 1])
	var c4 := b4.add(db.make_monster("cult_acolyte"), "foes", Vector2i(5, 5))
	var f4 := b4.add(_hero("warden"), "party", Vector2i(5, 6))
	var src := b4.add(db.make_monster("cult_acolyte"), "foes", Vector2i(0, 0))
	_confuse(f4, src)
	b4.begin()
	check(b4.current() == c4, "the acolyte first")
	b4._resolve_attack(c4, f4, c4.main_weapon)
	b4.end_turn()
	check(b4.current() == f4, "the warden's turn")
	eq(int(f4.memory.get("compelled", 0)), c4.get_instance_id(), "it strikes back at its attacker")
	check(_lines_have(b4, "strikes back"), "logged")


func test_no_opportunist_strike_on_a_friend() -> void:
	# A confused warden hits the wizard (d% 90, nearest; 15 hits for 2d6 = 6, then
	# a natural 1). The rogue beside the wizard must not take an opportunist attack.
	var b := _battle([1, 20, 1, 1, 90, 15, 3, 3, 1])
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(0, 0))
	var f := b.add(_hero("warden"), "party", Vector2i(8, 8))
	var w := b.add(_hero("archivist"), "party", Vector2i(9, 9))
	var r := b.add(_hero("understudy"), "party", Vector2i(9, 8))
	_confuse(f, c)
	b.begin()
	b.run_ai_turn()
	eq(w.hp, w.hp_max - 6 - f.damage_bonus(f.main_weapon), "the warden hits the wizard")
	check(not _lines_have(b, "opportunist"), "the rogue does not strike a friend")
	check(not b._can_aoo(r, w), "and no attack of opportunity on a friend at all")
	eq(b.dice.forced_remaining(), 0, "every forced roll used")


## Found by the balance runs: fights that never ended.
func test_a_disabled_hero_can_be_attacked_and_a_spent_caster_fights() -> void:
	var b := _battle([20, 1, 1])
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(5, 5))
	var f := b.add(_hero("warden"), "party", Vector2i(5, 6))
	b.add(_hero("archivist"), "party", Vector2i(12, 15))
	f.hp = 0
	b.begin()
	check(Battle.is_up(f) and b.foes_of(c).has(f), "a hero at 0 hp is disabled, not out")
	check(b.can_attack(c, f), "so the acolyte can still strike")
	b.run_ai_turn()
	check(_lines_have(b, "vs %s" % f.name), "and does")
	var b2 := _battle([1, 20])
	var c2 := b2.add(db.make_monster("cult_acolyte"), "foes", Vector2i(5, 5))
	var w2 := b2.add(_hero("archivist"), "party", Vector2i(5, 6))
	w2.prepared = {}
	c2.hp = 200
	b2.begin()
	check(b2.current() == w2, "the wizard first")
	b2.run_ai_turn()
	check(_lines_have(b2, "%s vs %s" % [w2.name, c2.name]), "out of spells, the wizard fights with its weapon")
	var dead := db.make_monster("cult_acolyte")
	dead.hp = 0
	check(not Battle.is_up(dead), "a monster at 0 hp is out")


func test_spittle_blinds_and_the_ai_spits_for_free() -> void:
	# Initiative 20 / 1. Spittle: touch 15 hits, 1d4 = 3 acid, Fort 2 fails,
	# blinded 1d4 = 3 rounds. The wizard's turn: gibbering, Will 20.
	var b := _battle([20, 1, 15, 3, 2, 3, 20])
	var m := b.add(db.make_monster("gibbering_mouther"), "foes", Vector2i(5, 5))
	var w := b.add(_hero("archivist"), "party", Vector2i(5, 9))
	b.begin()
	b.run_ai_turn()
	check(_lines_have(b, "spits a stream of acid"), "the mouther spits")
	eq(w.hp, w.hp_max - 3, "1d4 acid")
	check(w.is_blind(), "and blinds")
	eq(int(w.get_effect("blinded")["rounds"]), 3, "for 1d4 rounds")
	check(m.position != Vector2i(5, 5), "then it still moves")
	check(b.current() == w, "the wizard's turn")
	check(not Combat.can_see(w, m), "blind")
	eq(Combat.miss_chance(w, m), 50, "everything has total concealment")
	eq(w.speed_now(), 15, "half speed")
	check(not b.can_use(w, "magic_missile", m), "cannot target what it cannot see")
	var d := Dice.new()
	d.force([10, 1])
	var r := Combat.attack(m, w, m.main_weapon, d)
	check(bool(r["unseen_attacker"]), "attacks on a blinded creature: +2 and no Dexterity to AC")
	eq(b.dice.forced_remaining(), 0, "every forced roll used")


func test_free_abilities_once_a_turn() -> void:
	var b := _battle([20, 1, 1, 1])
	var m := b.add(db.make_monster("gibbering_mouther"), "foes", Vector2i(5, 5))
	var w := b.add(_hero("archivist"), "party", Vector2i(5, 9))
	b.begin()
	check(b.use_power(m, "spittle", w), "spits")
	check(not b.can_use(m, "spittle", w), "once a turn")
	check(b.can_standard(m), "and it cost no action")
	check(not b.can_use(m, "gibbering"), "an aura is never chosen as an action")


func test_hidden_mouther_does_not_gibber_until_revealed() -> void:
	var b := _battle([1, 20, 1, 2])
	var m := b.add(db.make_monster("gibbering_mouther"), "foes", Vector2i(5, 2))
	var f := b.add(_hero("warden"), "party", Vector2i(5, 10))
	m.memory["disguised"] = true
	b.begin()
	check(f.confusion().is_empty() and not _lines_have(b, "Gibbering reaches"), "nothing from the safe yet")
	m.memory["disguised"] = false
	b.end_turn()
	_turn_of(b, f)
	check(not f.confusion().is_empty(), "once it is out: Will 1, confused")


# --- The chaos beast -----------------------------------------------------------------------

func test_corporeal_instability() -> void:
	# Initiative 20 / 1; claw 18 hits for 1d3+2 = 4; Fort 2 fails.
	# Warden's turn: Wisdom drain, Charisma check 5 fails. Next turn: drain, check 20.
	var b := _battle([20, 1, 18, 2, 2, 5, 20])
	var cb := b.add(db.make_monster("chaos_beast"), "foes", Vector2i(5, 5))
	var f := b.add(_hero("warden"), "party", Vector2i(6, 5))
	b.begin()
	var dex_mod := f.ability_mod("dex")
	b.attack(cb, f, false)
	eq(f.hp, f.hp_max - 4, "1d3+2")
	check(f.has_effect("corporeal_instability"), "Fort DC 15 failed: amorphous")
	b.end_turn()
	check(b.current() == f, "the warden's turn")
	eq(int(f.ability_damage.get("wis", 0)), 1, "1 Wisdom drained")
	check(not b.can_standard(f), "the standard action went to the Charisma check")
	check(f.has_effect("corporeal_instability"), "which failed")
	eq(f.ac(), 10 + int(f.ac_parts.get("natural", 0)) + int(f.ac_parts.get("dodge", 0)) + f.size_ac + f._dex_to_ac(), "armor, shield and ring are useless")
	eq(f.ability_mod("dex"), dex_mod - 2, "Dexterity -4")
	eq(f.save_total("ref"), int(f.saves["ref"]) - 2, "and Reflex with it")
	eq(f.speed_now(), 5, "10 ft or a quarter of 20 ft, whichever is less")
	check(f.cannot_attack() and not b.can_attack(f, cb), "cannot hold a weapon")
	check(f.cannot_cast(), "cannot cast")
	b.end_turn()
	_turn_of(b, f)
	eq(int(f.ability_damage.get("wis", 0)), 2, "another point drained")
	check(not f.has_effect("corporeal_instability") and f.has_effect("regained_form"), "Charisma 20: holds its shape")
	eq(int(f.get_effect("regained_form")["rounds"]), 10, "for 1 minute")
	for i in 10:
		_turn_of(b, f)
		b.end_turn()
	check(f.has_effect("corporeal_instability") and not f.has_effect("regained_form"), "a minute later its body gives way again")
	var ghoul := b.add(db.make_monster("ghoul"), "foes", Vector2i(9, 9))
	Powers.run_on_hit(b, cb, cb.main_weapon, ghoul)
	check(not ghoul.has_effect("corporeal_instability") and _lines_have(b, "immune (not living)"), "only living creatures")


# --- The aboleth ---------------------------------------------------------------------------

func test_enslave_turns_a_hero_until_the_aboleth_dies() -> void:
	# Initiative: aboleth 20, skum 1, warden 10, rogue 1, wizard 2. Will 2 fails.
	# Warden's turn: new save 3 + 9 + 2 = 14 fails; full attack on the rogue: 10 hits
	# for 2d6 = 6, then 2 misses.
	var b := _battle([20, 1, 10, 1, 2, 2, 3, 10, 3, 3, 2])
	var ab := b.add(db.make_monster("aboleth"), "foes", Vector2i(5, 1))
	var sk := b.add(db.make_monster("skum"), "foes", Vector2i(1, 1))
	var f := b.add(_hero("warden"), "party", Vector2i(6, 5))
	var r := b.add(_hero("understudy"), "party", Vector2i(6, 6))
	var w := b.add(_hero("archivist"), "party", Vector2i(12, 15))
	b.begin()
	check(b.current() == ab, "the aboleth first")
	check(b.use_power(ab, "enslave", f), "enslave")
	check(f.is_dominated() and f.side == "foes", "Will 11 vs DC 17: the warden fights for the aboleth")
	eq(String(f.memory["true_side"]), "party", "it remembers its side")
	check(not b.visible_enemies(ab).has(f) and b.visible_enemies(r).has(f), "the sides see it as changed")
	eq(b.outcome, "", "the fight goes on")
	b.end_turn()
	check(b.current() == f, "the warden's turn")
	check(_lines_have(b, "against its nature") and f.is_dominated(), "a new save at +2 fails")
	check(b.can_standard(f), "the save took no action")
	b.run_ai_turn()
	check(_lines_have(b, "%s makes a full attack on %s" % [f.name, r.name]), "it attacks the rogue")
	eq(r.hp, r.hp_max - 6 - f.damage_bonus(f.main_weapon), "one hit")
	check(b.current() == r, "the rogue's turn")
	b._damage(r, ab, 200, "200 damage")
	check(not f.is_dominated() and f.side == "party", "the aboleth falls: the warden is free")
	check(_lines_have(b, "is free"), "logged")
	eq(b.outcome, "", "a skum still stands")
	b._damage(r, sk, 50, "50 damage")
	eq(b.outcome, "victory", "victory")
	eq(b.dice.forced_remaining(), 0, "every forced roll used")


func test_domination_and_the_end_of_the_fight() -> void:
	# The last hero standing is enslaved: defeat.
	var b := _battle([20, 10, 1, 2])
	var ab := b.add(db.make_monster("aboleth"), "foes", Vector2i(5, 1))
	var f := b.add(_hero("warden"), "party", Vector2i(6, 5))
	var w := b.add(_hero("archivist"), "party", Vector2i(12, 15))
	w.hp = -1
	b.begin()
	b.use_power(ab, "enslave", f)
	eq(b.outcome, "defeat", "a dominated hero does not keep the party in the fight")
	# Breaking free with the new save.
	var b2 := _battle([20, 10, 1, 2, 20])
	var ab2 := b2.add(db.make_monster("aboleth"), "foes", Vector2i(5, 1))
	var f2 := b2.add(_hero("warden"), "party", Vector2i(6, 5))
	b2.add(_hero("archivist"), "party", Vector2i(12, 15))
	b2.begin()
	b2.use_power(ab2, "enslave", f2)
	check(f2.is_dominated(), "dominated")
	b2.end_turn()
	check(_lines_have(b2, "breaks free") and f2.side == "party" and not f2.is_dominated(), "a natural 20 breaks it")
	check(b2.can_standard(f2), "and costs no action")
	# A dominated hero who falls is freed, dying, on the party's side.
	var b3 := _battle([20, 10, 1, 2])
	var ab3 := b3.add(db.make_monster("aboleth"), "foes", Vector2i(5, 1))
	var f3 := b3.add(_hero("warden"), "party", Vector2i(6, 5))
	var w3 := b3.add(_hero("archivist"), "party", Vector2i(9, 5))
	b3.begin()
	b3.use_power(ab3, "enslave", f3)
	b3._damage(ab3, f3, f3.hp + 3, "a blow")
	check(f3.side == "party" and not f3.is_dominated() and f3.hp == -3, "freed, dying")
	check(_lines_have(b3, "falls, dying"), "logged as a hero")
	eq(b3.outcome, "", "the wizard still stands")
	eq(int(ab3.memory["used:enslave"]), 1, "one of three uses spent")
	b3.turn["standard"] = true
	check(b3.can_use(ab3, "enslave", w3), "two left")
	ab3.memory["used:enslave"] = 3
	check(not b3.can_use(ab3, "enslave", w3), "three a day")


func test_hypnotic_pattern_takes_the_fewest_hit_dice_first() -> void:
	# Initiative 20 / 1 / 1 / 1; 2d4 = 1 + 1, so 12 Hit Dice; skum Will 1, wizard Will 2.
	var b := _battle([20, 1, 1, 1, 1, 1, 1, 2])
	var ab := b.add(db.make_monster("aboleth"), "foes", Vector2i(5, 1))
	var sk := b.add(db.make_monster("skum"), "foes", Vector2i(5, 8))
	var w := b.add(_hero("archivist"), "party", Vector2i(6, 8))
	var f := b.add(_hero("warden"), "party", Vector2i(4, 9))
	b.begin()
	var p: Dictionary = db.powers["hypnotic_pattern"]
	var pt := Vector2i(6, 9)
	var both: Array[Creature] = [sk, w]
	var skum_only: Array[Creature] = [sk]
	eq(Powers.affected(b, ab, p, null, pt, 12.0), both, "12 HD: the skum (2), then the nearer 10-HD hero")
	eq(Powers.affected(b, ab, p, null, pt, 11.0), skum_only, "11 HD: 9 left over is wasted")
	check(b.use_power(ab, "hypnotic_pattern", null, pt), "the aboleth weaves the pattern")
	check(_lines_have(b, "12 Hit Dice"), "rolled 12")
	check(sk.has_effect("fascinated") and w.has_effect("fascinated") and not f.has_effect("fascinated"), "the skum and the wizard")
	check(w.cannot_act() and not w.is_helpless(), "fascinated: no actions, not helpless")
	b._resolve_attack(f, sk, f.main_weapon)
	check(not sk.has_effect("fascinated"), "an attack breaks it")
	w.add_effect({"id": "blinded", "name": "Blinded", "blind": true, "rounds": 5})
	w.remove_effect("fascinated")
	check(not Powers.affected(b, ab, p, null, pt, 12.0).has(w), "a blinded creature is not affected")


func test_the_aboleth_ai_enslaves() -> void:
	var b := _battle([20, 1, 1, 1])
	var ab := b.add(db.make_monster("aboleth"), "foes", Vector2i(5, 1))
	b.add(_hero("warden"), "party", Vector2i(6, 5))
	b.add(_hero("understudy"), "party", Vector2i(3, 6))
	b.add(_hero("archivist"), "party", Vector2i(9, 6))
	b.begin()
	check(b.current() == ab, "the aboleth first")
	b.run_ai_turn()
	eq(int(ab.memory.get("used:enslave", 0)), 1, "it reaches for a mind first")


# --- The herald --------------------------------------------------------------------------------

func test_herald_casts_cleric_spells() -> void:
	# Initiative 20 / 1. Command: Will 2 fails (halt). Next turn hold person: Will 1.
	# Then doom (Will 2), blindness (Fort 1), touch of madness (touch 10, Will 2).
	var b := _battle([20, 1, 2, 1, 2, 1, 10, 2])
	var h := b.add(db.make_monster("herald"), "foes", Vector2i(5, 2))
	var f := b.add(_hero("warden"), "party", Vector2i(5, 8))
	b.begin()
	check(b.can_cast(h, "command", f), "30 ft: within close range")
	check(b.cast(h, "command", f), "command")
	check(f.has_effect("halted") and f.cannot_act() and not f.is_helpless(), "halt: no actions, not helpless")
	eq(h.prepared["1"].size(), 3, "a slot used")
	b.end_turn()
	check(_lines_have(b, "is halted and cannot act"), "the warden loses the turn")
	b.end_turn()
	check(b.current() == h and not f.has_effect("halted"), "1 round")
	check(b.cast(h, "cleric_hold_person", f), "hold person")
	eq(int(f.get_effect("paralyzed")["rounds"]), 5, "1 round per level")
	f.remove_effect("paralyzed")
	Powers.run(b, h, "doom", db.powers["doom"], f, NONE)
	check(f.has_effect("shaken"), "doom: shaken")
	eq(int(f.get_effect("shaken")["rounds"]), 50, "1 minute per level")
	eq(f.save_total("will"), int(f.saves["will"]) - 2, "-2 on saves")
	Powers.run(b, h, "blindness_deafness", db.powers["blindness_deafness"], f, NONE)
	check(f.is_blind() and _lines_have(b, "until cured"), "blinded for good")
	Powers.run(b, h, "touch_of_madness", db.powers["touch_of_madness"], f, NONE)
	check(_lines_have(b, "Touch of Madness"), "a melee touch attack")
	check(f.has_effect("dazed"), "hit, Will failed: dazed")
	eq(int(f.get_effect("dazed")["rounds"]), 5, "1 round per level")
	eq(b.dice.forced_remaining(), 0, "every forced roll used")


func test_the_herald_ai_casts_then_shoots() -> void:
	var b := _battle([20, 1])
	var h := b.add(db.make_monster("herald"), "foes", Vector2i(5, 2))
	h.ai = "ranged"
	b.add(_hero("warden"), "party", Vector2i(5, 12))
	b.begin()
	b.run_ai_turn()
	check(_lines_have(b, "%s casts" % h.name), "a spell first")
	h.prepared = {}
	_turn_of(b, h)
	b.run_ai_turn()
	check(_lines_have(b, "%s attacks" % h.name), "out of spells: the crossbow")


# --- The King in Yellow --------------------------------------------------------------------------

func test_the_king_in_yellow() -> void:
	# Initiative: King 20, others 1. Tatters 15 hits for 1d8+6 = 10; Sanity d% 99
	# fails, 1d3 = 2.
	var b := _battle([20, 1, 1, 1, 15, 4, 99, 2])
	var k := b.add(db.make_monster("king_in_yellow"), "foes", Vector2i(5, 1))
	var f := b.add(_hero("warden"), "party", Vector2i(5, 4))
	var w := b.add(_hero("archivist"), "party", Vector2i(9, 9))
	var r := b.add(_hero("understudy"), "party", Vector2i(2, 12))
	b.begin()
	check(b.current() == k, "the King first")
	var san_f := f.sanity.current
	var san_w := w.sanity.current
	var san_r := r.sanity.current
	b.attack(k, f, false)
	eq(f.hp, f.hp_max - 10, "tatters 1d8+6")
	eq(f.sanity.current, san_f - 2, "each hit: a Sanity check, 1d3 lost on a failure")
	# Round 2. The Yellow Sign: recharge 1d4 = 2. The blind wizard is spared. Warden
	# d% 1 passes (loses 1); rogue d% 99 fails, 1d6 = 4 (less than half Wis 12: no
	# insanity save). Dazed: warden Will 2 fails, rogue 20.
	w.add_effect({"id": "blinded", "name": "Blinded", "blind": true, "rounds": 50})
	b.end_turn()
	_turn_of(b, k)
	b.dice.force([2, 1, 99, 4, 2, 20])
	check(b.use_power(k, "the_yellow_sign"), "the Yellow Sign")
	eq(f.sanity.current, san_f - 3, "the warden passes: 1")
	eq(r.sanity.current, san_r - 4, "the rogue fails: 1d6")
	eq(w.sanity.current, san_w, "the blind wizard sees nothing")
	check(f.has_effect("dazed") and not r.has_effect("dazed"), "Will DC 21 or dazed")
	eq(int(k.memory["ready:the_yellow_sign"]), b.round_num + 2, "back in 1d4 rounds")
	# Round 3. Not ready yet; The Second Act: warden Will 1 fails, confused 1d4+1 = 2,
	# wizard 20, rogue 2 fails, 1d4+1 = 4. Sanity: warden 1d6 = 5, rogue 1d6 = 6,
	# which is half the rogue's Wisdom: Will 1, temporary insanity for 1d10+4 = 7 rounds.
	b.end_turn()
	_turn_of(b, k)
	check(not b.can_use(k, "the_yellow_sign"), "still recharging")
	b.dice.force([1, 1, 20, 2, 3, 5, 6, 1, 3])
	check(b.use_power(k, "the_second_act"), "the Second Act")
	eq(int(f.get_effect("confused")["rounds"]), 2, "warden confused for 1d4+1 rounds")
	check(w.confusion().is_empty(), "the wizard saves")
	eq(int(r.get_effect("confused")["rounds"]), 4, "rogue confused")
	eq(f.sanity.current, san_f - 8, "those who fail lose 1d6 Sanity")
	eq(w.sanity.current, san_w, "those who save lose none")
	check(r.has_effect("mad") and _lines_have(b, "Temporary insanity"), "a loss of half Wisdom or more: temporary insanity")
	eq(int(r.get_effect("mad")["rounds"]), 7, "1d10+4 rounds")
	b.turn["standard"] = true
	check(not b.can_use(k, "the_second_act"), "once a day")
	eq(b.dice.forced_remaining(), 0, "every forced roll used")


func test_the_king_opens_with_the_second_act() -> void:
	var b := _battle([20, 1, 1, 1])
	var k := b.add(db.make_monster("king_in_yellow"), "foes", Vector2i(5, 1))
	b.add(_hero("warden"), "party", Vector2i(5, 6))
	b.add(_hero("archivist"), "party", Vector2i(9, 9))
	b.add(_hero("understudy"), "party", Vector2i(2, 10))
	b.begin()
	b.run_ai_turn()
	eq(int(k.memory.get("used:the_second_act", 0)), 1, "the play's second act first")


# --- Sanity and madness ---------------------------------------------------------------------------

func test_temporary_insanity_is_played_as_confusion() -> void:
	# 2d8 = 16 with no check; Will 1 fails; 1d10+4 = 10 rounds.
	var b := _battle([8, 8, 1, 6])
	var f := b.add(_hero("warden"), "party", Vector2i(5, 5))
	var before := f.sanity.current
	var r := b.lose_sanity(f, "2d8")
	eq(f.sanity.current, before - 16, "no check: the full loss")
	check(bool(r["temporary"]) and f.has_effect("mad"), "temporarily insane")
	check(not f.confusion().is_empty(), "which rolls on the confusion table each turn")
	eq(int(f.get_effect("mad")["rounds"]), 10, "1d10+4 rounds")
	var b2 := _battle([50])
	var g := b2.add(_hero("warden"), "party", Vector2i(5, 5))
	var before2 := g.sanity.current
	b2.lose_sanity(g, "1/1d6")
	eq(g.sanity.current, before2 - 1, "d% 50 is under Sanity 65: a success loses 1")
