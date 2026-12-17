extends TestCase
## The blessings and wards of every chapter (data/omens.json, rules/omens.gd).


func test_every_chapter_is_playable() -> void:
	for id in db.encounters:
		var enc: Dictionary = db.encounters[id]
		var o := Omens.of(String(id))
		check(not o.is_empty(), "%s has omens" % id)
		if o.is_empty():
			continue
		var party: Array[Creature] = []
		var b := Battle.from_encounter(db, String(id), party, Dice.new(1))
		eq((o["blessings"] as Array).size(), 3, "%s: three blessings" % id)
		eq((o["wards"]["at"] as Array).size(), 2, "%s: two wards" % id)
		var start := Vector2i(int(enc["explore_start"][0]), int(enc["explore_start"][1]))
		for bl in o["blessings"]:
			var sq := Omens.square(bl)
			check(b.in_bounds(sq) and not b.blocked.has(sq), "%s: %s stands on open floor" % [id, bl["name"]])
			check(sq.y > int(enc["trigger_row"]), "%s: %s is reached before the fight starts" % [id, bl["name"]])
			check(Grid.distance_squares(sq, start) >= 2, "%s: %s is clear of the start" % [id, bl["name"]])
		b.enable_wards(o["wards"])
		var left := 0
		for w in b.wards:
			check(b.in_bounds(w) and not b.blocked.has(w), "%s: ward %s on open floor" % [id, w])
			check(b.ward_danger(w), "%s: ward %s lies in its own ground" % [id, w])
			left += 1 if w.x < b.cols / 2.0 else 0
		eq(left, 1, "%s: one ward to each half" % id)


func test_blessing_lasts_its_turns_and_ends() -> void:
	var o := Omens.of("the_house")
	eq(Omens.nearest(o["blessings"], Vector2i(0, 0)), -1, "nothing near")
	eq(Omens.nearest(o["blessings"], Omens.square(o["blessings"][1]) + Vector2i(1, 0)), 1, "beside the second lectern")
	var b := Battle.create(db, Dice.new(1))
	var c := b.add(dummy(Vector2i(2, 12)), "party", Vector2i(2, 12))
	var party: Array[Creature] = [c]
	var will := c.save_total("will")
	var speed := c.speed_now()
	Omens.bless(party, o["blessings"][1])
	eq(c.save_total("will"), will + 2, "will up")
	Omens.bless(party, o["blessings"][2])
	eq(c.effects.size(), 1, "a blessing replaces, never stacks")
	eq(c.speed_now(), speed + 10, "speed up")
	for turn in 2:
		b._tick_durations(c)
		check(c.has_effect("blessing"), "holds through turn %d" % (turn + 1))
	b._tick_durations(c)
	check(not c.has_effect("blessing"), "gone by the third turn")


func test_ward_position_and_action_cost() -> void:
	var b := Battle.create(db, Dice.new(1))
	var c := b.add(dummy(Vector2i(2, 7)), "party", Vector2i(2, 7))
	b.add(dummy(Vector2i(9, 9)), "foes", Vector2i(9, 9))
	b.order.assign([c])
	b.turn_index = 0
	b.turn = {"standard": true, "move": true, "disabled": false}
	check(not b.ward_danger(Vector2i(2, 6)), "off until enabled")
	check(not b.silence_ward(c), "nothing to silence until enabled")
	b.enable_wards(Omens.of("the_house")["wards"])
	check(b.ward_danger(Vector2i(2, 6)) and b.ward_danger(Vector2i(13, 6)), "both halves marked")
	check(not b.ward_danger(Vector2i(2, 9)), "beyond the marked rows is safe")
	check(b.silence_ward(c), "the ward beside the hero goes out")
	check(not bool(b.turn["standard"]) and bool(b.turn["move"]), "it costs the standard action only")
	check(not b.ward_danger(Vector2i(2, 6)) and b.ward_danger(Vector2i(13, 6)), "only its own half is safe")
	check(not b.silence_ward(c), "no second one this turn")


func test_curse_is_warned_placed_and_ends() -> void:
	for id in db.encounters:
		var def: Dictionary = Omens.of(String(id))["wards"]
		var b := Battle.create(db, Dice.new(2))
		b.enable_wards(def)
		var row := int(def["rows"][1])
		var left := b.add(dummy(Vector2i(2, row)), "party", Vector2i(2, row))
		var safe := b.add(dummy(Vector2i(2, row + 2)), "party", Vector2i(2, row + 2))
		var right := b.add(dummy(Vector2i(13, row)), "party", Vector2i(13, row))
		var foe := b.add(dummy(Vector2i(12, row)), "foes", Vector2i(12, row))
		b.round_num = 2
		b._ward_pulse()
		check(not left.has_effect("ward_curse"), "%s: the warning does no harm" % id)
		b.wards.remove_at(0)
		b.round_num = 3
		b._ward_pulse()
		check(not left.has_effect("ward_curse"), "%s: a silenced half is safe" % id)
		check(not safe.has_effect("ward_curse"), "%s: unmarked ground is safe" % id)
		check(not foe.has_effect("ward_curse"), "%s: foes are spared" % id)
		check(right.has_effect("ward_curse"), "%s: the lit half is cursed" % id)
		b._tick_durations(right)
		check(right.has_effect("ward_curse"), "%s: it covers the hero's next turn" % id)
		b._tick_durations(right)
		check(not right.has_effect("ward_curse"), "%s: and then ends" % id)


func test_curses_change_the_numbers() -> void:
	var c := dummy(Vector2i(2, 2))
	var before := [c.speed_now(), c.save_total("ref"), c.ac()]
	for id in ["the_churchyard", "the_repairer", "carcosa"]:
		var def: Dictionary = Omens.of(id)["wards"]
		c.add_effect(Omens.timed(c, id, "x", def["effect"], 1))
	eq(c.speed_now(), before[0] - 10, "grave cold slows")
	eq(c.save_total("ref"), before[1] - 2, "the third bell weakens saves")
	eq(c.ac(), before[2] - 2, "unmasked lowers AC")
