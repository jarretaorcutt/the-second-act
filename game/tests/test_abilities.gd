extends TestCase


func test_modifiers() -> void:
	eq(Abilities.mod(10), 0, "10")
	eq(Abilities.mod(11), 0, "11")
	eq(Abilities.mod(9), -1, "9")
	eq(Abilities.mod(8), -1, "8")
	eq(Abilities.mod(1), -5, "1")
	eq(Abilities.mod(23), 6, "23")


func test_bonus_spells_match_srd_table() -> void:
	# Rows of the SRD bonus spell table: modifier -> spell levels 1..9.
	var table := {
		1: [1, 0, 0, 0, 0, 0, 0, 0, 0],
		4: [1, 1, 1, 1, 0, 0, 0, 0, 0],
		5: [2, 1, 1, 1, 1, 0, 0, 0, 0],
		6: [2, 2, 1, 1, 1, 1, 0, 0, 0],
		9: [3, 2, 2, 2, 2, 1, 1, 1, 1],
		10: [3, 3, 2, 2, 2, 2, 1, 1, 1],
	}
	for m in table:
		var row: Array = table[m]
		for i in row.size():
			eq(Abilities.bonus_spells(int(m), i + 1), int(row[i]), "mod %d level %d" % [m, i + 1])
	eq(Abilities.bonus_spells(6, 0), 0, "no bonus cantrips")
	eq(Abilities.bonus_spells(-1, 1), 0, "negative modifier")


func test_dice_parse() -> void:
	eq(Dice.parse("2d6+3"), {"count": 2, "sides": 6, "bonus": 3}, "2d6+3")
	eq(Dice.parse("d8"), {"count": 1, "sides": 8, "bonus": 0}, "d8")
	eq(Dice.parse("1d4-1"), {"count": 1, "sides": 4, "bonus": -1}, "1d4-1")
	eq(Dice.parse("5"), {"count": 0, "sides": 0, "bonus": 5}, "5")
	eq(Dice.parse(" 1D6 + 4 "), {"count": 1, "sides": 6, "bonus": 4}, "spaces and capitals")


func test_dice_forced_and_seeded() -> void:
	var d := Dice.new(1)
	d.force([4, 5])
	eq(d.roll_expr("2d6+3"), 12, "forced 4 + 5 + 3")
	eq(d.forced_remaining(), 0, "forced queue used up")
	var a := Dice.new(42)
	var b := Dice.new(42)
	var same := true
	var in_range := true
	for i in 500:
		var x := a.d20()
		if x != b.d20():
			same = false
		if x < 1 or x > 20:
			in_range = false
	check(same, "same seed gives the same rolls")
	check(in_range, "d20 stays within 1..20")
	eq(a.history.size(), 500, "every roll is recorded")
