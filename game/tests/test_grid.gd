extends TestCase


func test_distance_alternates_diagonals() -> void:
	eq(Grid.distance_ft(Vector2i(0, 0), Vector2i(1, 1)), 5, "first diagonal 5 ft")
	eq(Grid.distance_ft(Vector2i(0, 0), Vector2i(2, 2)), 15, "second diagonal 10 ft")
	eq(Grid.distance_ft(Vector2i(0, 0), Vector2i(3, 3)), 20, "third diagonal 5 ft")
	eq(Grid.distance_ft(Vector2i(0, 0), Vector2i(4, 4)), 30, "fourth diagonal 10 ft")
	eq(Grid.distance_ft(Vector2i(0, 0), Vector2i(3, 1)), 15, "one diagonal plus two straight")
	eq(Grid.distance_ft(Vector2i(0, 0), Vector2i(5, 0)), 25, "straight line")
	eq(Grid.distance_ft(Vector2i(3, 1), Vector2i(0, 0)), 15, "order does not matter")
	eq(Grid.distance_ft(Vector2i(2, 3), Vector2i(0, 0)), 20, "two diagonals and one straight")


func test_reach_weapons() -> void:
	var glaive := dummy(Vector2i(0, 0), 10, false)
	check(not Grid.reaches_square(glaive, Vector2i(1, 0)), "glaive misses adjacent")
	check(Grid.reaches_square(glaive, Vector2i(2, 0)), "glaive hits 10 ft")
	check(Grid.reaches_square(glaive, Vector2i(2, 2)), "10-ft reach covers two diagonals")
	check(not Grid.reaches_square(glaive, Vector2i(3, 0)), "glaive misses 15 ft")
	check(Grid.reaches_square(glaive, Vector2i(2, 1)), "glaive hits knight's-move square")
	var chain := dummy(Vector2i(0, 0), 10, true)
	check(Grid.reaches_square(chain, Vector2i(1, 0)), "spiked chain hits adjacent")
	check(Grid.reaches_square(chain, Vector2i(2, 0)), "spiked chain hits 10 ft")
	var sword := dummy(Vector2i(0, 0))
	check(Grid.reaches_square(sword, Vector2i(1, 1)), "sword hits diagonal")
	check(not Grid.reaches_square(sword, Vector2i(2, 0)), "sword misses 10 ft")


func test_large_creature_reach() -> void:
	var cloaker := db.make_monster("cloaker", Vector2i(0, 0))
	eq(cloaker.space_squares, 2, "Large is 2x2")
	check(Grid.reaches_square(cloaker, Vector2i(2, 2)), "adjacent to its corner")
	check(Grid.reaches_square(cloaker, Vector2i(3, 0)), "10 ft from its right edge")
	check(not Grid.reaches_square(cloaker, Vector2i(4, 0)), "15 ft is out of reach")
	var hero := dummy(Vector2i(3, 1))
	eq(Grid.creature_distance_ft(cloaker, hero), 10, "distance from nearest square")


func test_flanking_lines() -> void:
	var target := dummy(Vector2i(5, 5))
	check(Grid.is_flanking(dummy(Vector2i(4, 5)), dummy(Vector2i(6, 5)), target), "opposite sides")
	check(Grid.is_flanking(dummy(Vector2i(4, 4)), dummy(Vector2i(6, 6)), target), "opposite corners")
	check(Grid.is_flanking(dummy(Vector2i(5, 4)), dummy(Vector2i(5, 6)), target), "above and below")
	check(not Grid.is_flanking(dummy(Vector2i(4, 5)), dummy(Vector2i(6, 6)), target), "side and corner do not flank")
	check(not Grid.is_flanking(dummy(Vector2i(4, 4)), dummy(Vector2i(4, 6)), target), "same side does not flank")
	check(not Grid.is_flanking(dummy(Vector2i(4, 5)), dummy(Vector2i(7, 5)), target), "ally too far to threaten")
	check(Grid.is_flanking(dummy(Vector2i(4, 5)), dummy(Vector2i(7, 5), 10, false), target), "reach ally 10 ft away flanks")
	var archer := dummy(Vector2i(6, 5))
	archer.can_threaten = false
	check(not Grid.is_flanking(dummy(Vector2i(4, 5)), archer, target), "an archer does not threaten, so cannot flank")


func test_flanking_large_target() -> void:
	var cloaker := db.make_monster("cloaker", Vector2i(5, 5))
	check(Grid.is_flanking(dummy(Vector2i(4, 5)), dummy(Vector2i(7, 6)), cloaker), "left and right of a 2x2")
	check(Grid.is_flanking(dummy(Vector2i(4, 4)), dummy(Vector2i(7, 7)), cloaker), "corners of a 2x2")
	check(not Grid.is_flanking(dummy(Vector2i(4, 5)), dummy(Vector2i(5, 7)), cloaker), "left and bottom do not flank")


func test_flanking_immunities() -> void:
	var mouther := db.make_monster("gibbering_mouther", Vector2i(5, 5))
	check(not Grid.is_flanking(dummy(Vector2i(4, 5)), dummy(Vector2i(6, 5)), mouther), "amorphous mouther cannot be flanked")
	var rogue: Creature = hero("understudy")["creature"]
	rogue.position = Vector2i(5, 5)
	check(not Grid.is_flanking(dummy(Vector2i(4, 5)), dummy(Vector2i(6, 5)), rogue), "improved uncanny dodge stops flanking")
