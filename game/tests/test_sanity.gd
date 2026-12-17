extends TestCase


func _tracker(wis: int = 13, lore: int = 0) -> SanityTracker:
	return SanityTracker.new(wis, lore, db.house_rules)


func test_starting_and_maximum() -> void:
	var s := _tracker()
	eq(s.current, 65, "Wis 13 x 5")
	eq(s.maximum, 99, "99 with no forbidden lore")
	eq(_tracker(13, 5).maximum, 94, "each rank of forbidden lore lowers the maximum")
	eq(_tracker(20, 10).current, 89, "starting Sanity cannot exceed the maximum")


func test_sanity_check() -> void:
	var s := _tracker()
	var d := Dice.new()
	d.force([65, 66])
	check(s.check(d), "65 or less succeeds")
	check(not s.check(d), "66 fails")


func test_small_loss_needs_no_save() -> void:
	var s := _tracker()
	var d := Dice.new()
	var r := s.lose(6, d, 9)
	eq(s.current, 59, "65 - 6")
	check(not bool(r["temporary"]), "6 is less than half of Wis 13")
	eq(d.history.size(), 0, "no Will save rolled")


func test_big_loss_can_cause_temporary_insanity() -> void:
	var s := _tracker()
	var d := Dice.new()
	d.force([5])
	check(bool(s.lose(7, d, 9)["temporary"]), "7 is half of Wis 13 or more; 5 + 9 misses DC 15")
	eq(s.state, "temporary_insanity", "state")
	var s2 := _tracker()
	d.force([10])
	check(not bool(s2.lose(7, d, 9)["temporary"]), "10 + 9 makes the save")


func test_indefinite_and_permanent() -> void:
	var s := _tracker()
	var d := Dice.new()
	s.lose(6, d, 9)
	d.force([19])
	var r := s.lose(7, d, 9)
	check(bool(r["indefinite"]), "13 lost in one hour is 20% of 65")
	eq(s.state, "indefinite_insanity", "state")
	var s2 := _tracker()
	s2.lose(6, d, 9)
	s2.new_hour()
	d.force([19])
	check(not bool(s2.lose(7, d, 9)["indefinite"]), "a new hour resets the count")
	var s3 := _tracker()
	d.force([19])
	check(bool(s3.lose(75, d, 9)["permanent"]), "65 - 75 = -10")
	eq(s3.state, "permanent_insanity", "state")


func test_episode() -> void:
	var s := _tracker()
	var d := Dice.new()
	d.force([90, 4])
	var r := s.episode("0/1d6", d, 9)
	check(not bool(r["check_passed"]), "90 fails the check")
	eq(int(r["lost"]), 4, "1d6 forced to 4")
	d.force([10])
	eq(int(s.episode("0/1d6", d, 9)["lost"]), 0, "a passed check loses 0")
