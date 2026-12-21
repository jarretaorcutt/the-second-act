extends TestCase
## The campaign: every chapter's map and foes load and fight, the chapter
## order matches the encounters, and what carries between chapters does.

const CHAPTERS := ["the_house", "the_repairer", "the_churchyard", "the_court_of_the_dragon", "the_lake_of_hali", "carcosa"]


func _party(at: Vector2i) -> Dictionary:
	var party: Array[Creature] = []
	var ids := {}
	var i := 0
	for id in db.party:
		var h: Creature = hero(String(id))["creature"]
		h.position = at + Vector2i(i, 0)
		party.append(h)
		ids[h] = String(id)
		i += 1
	return {"party": party, "ids": ids}


func test_layouts_are_well_formed() -> void:
	for id in CHAPTERS:
		check(db.encounters.has(id), "%s exists" % id)
		var enc: Dictionary = db.encounters.get(id, {})
		var layout: Array = enc.get("layout", [])
		if id == "the_house":
			check(layout.is_empty(), "the house keeps its hand-built theatre")
			continue
		eq(Layout.problems(layout), [] as Array[String], "%s layout" % id)
		eq(Layout.size_of(layout), Vector2i(16, 20), "%s is 16 x 20 so the board camera fits it" % id)
		for f in enc["foes"]:
			check(db.monsters.has(String(f["monster"])), "%s: monster %s exists" % [id, f["monster"]])


func test_layout_reading() -> void:
	var rows := ["#o+^", ",~=;", ".   "]
	var blocked := {}
	var difficult := {}
	var raised := {}
	Layout.read(rows, blocked, difficult, raised)
	for sq in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(1, 2), Vector2i(3, 2)]:
		check(blocked.has(sq), "%s blocks" % sq)
	for sq in [Vector2i(0, 1), Vector2i(1, 1), Vector2i(3, 1)]:
		check(difficult.has(sq), "%s is difficult" % sq)
	for sq in [Vector2i(3, 0), Vector2i(2, 1), Vector2i(3, 1)]:
		check(raised.has(sq), "%s is raised" % sq)
	check(not blocked.has(Vector2i(0, 2)) and not difficult.has(Vector2i(0, 2)), "floor is open")
	eq(Layout.at(rows, Vector2i(9, 9)), " ", "outside the drawing is nothing")


func test_every_chapter_builds_and_fights() -> void:
	for id in CHAPTERS:
		var enc: Dictionary = db.encounters.get(id, {})
		var missing := false
		for f in enc.get("foes", []):
			missing = missing or not db.monsters.has(String(f["monster"]))
		if missing:
			continue
		var start: Array = enc["explore_start"]
		var p := _party(Vector2i(int(start[0]), int(start[1]) - 1))
		var b := Battle.from_encounter(db, id, p["party"], Dice.new(3))
		var hidden := b.creatures.filter(func(c: Creature) -> bool: return bool(c.memory.get("disguised", false)))
		eq(hidden.size(), 1, "%s hides exactly one creature" % id)
		for c in b.creatures:
			check(b.can_stand(c, c.position) or c.side == "party", "%s: %s stands on open ground" % [id, c.name])
		b.begin()
		var turns := 0
		while b.outcome == "" and turns < 600:
			b.run_ai_turn()
			turns += 1
		check(b.outcome != "", "%s ends (after %d turns, round %d)" % [id, turns, b.round_num])


func test_raised_ground_costs_double() -> void:
	var b := Battle.create(db, Dice.new(1), 4, 4)
	Layout.read(["....", "==..", "....", "...."], b.blocked, b.difficult, b.raised)
	var c := b.add(dummy(Vector2i(0, 2)), "party", Vector2i(0, 2))
	eq(b._step_cost(c, Vector2i(0, 2), Vector2i(0, 1), 0).x, 10, "climbing onto the dais")
	eq(b._step_cost(c, Vector2i(0, 1), Vector2i(1, 1), 0).x, 5, "walking along it")
	eq(b._step_cost(c, Vector2i(0, 2), Vector2i(1, 2), 0).x, 5, "level floor")


func test_named_reveal_hides_only_that_one() -> void:
	var enc: Dictionary = db.encounters.get("the_court_of_the_dragon", {})
	if not db.monsters.has("herald"):
		return
	var p := _party(Vector2i(7, 18))
	var b := Battle.from_encounter(db, "the_court_of_the_dragon", p["party"], Dice.new(1))
	var beasts := b.creatures.filter(func(c: Creature) -> bool: return c.id == "chaos_beast")
	check(beasts.size() >= 2, "more than one chaos beast (%d)" % beasts.size())
	for x in beasts:
		var c: Creature = x
		eq(bool(c.memory.get("disguised", false)), c.name == String(enc["reveal"]["name"]), "%s hidden only if it is the organist" % c.name)


func test_campaign_carries_sanity_and_brings_back_the_dead() -> void:
	var save_active := Campaign.active
	Campaign.save_path = "user://test_campaign.json"
	Campaign.new_game()
	eq(Campaign.chapter, 0, "starts at chapter I")
	eq(Campaign.encounter_id(), "the_house", "chapter I is the house")
	var ids: Array = []
	for ch in Campaign.chapters():
		ids.append(String((ch as Dictionary)["id"]))
	eq(ids, CHAPTERS, "campaign.json lists the chapters in order")
	var p := _party(Vector2i(7, 18))
	var party: Array[Creature] = p["party"]
	party[0].sanity.current = 40
	party[1].hp = -12
	var before := party[1].sanity.current
	var r := Campaign.finish_chapter(party, p["ids"], Dice.new(5), {"rounds": 4, "foes": 6})
	eq(Campaign.chapter, 1, "on to chapter II")
	eq(Campaign.record, {"rounds": 4, "foes": 6, "returns": 1}, "the fight goes on the campaign's record")
	eq(Campaign.screen, "after", "the ending screen comes next")
	eq((r["fallen"] as Array).size(), 1, "one hero returns from the dead")
	var archivist := String(p["ids"][party[1]])
	check(int(Campaign.sanity[archivist]) < before and int(Campaign.sanity[archivist]) >= before - 6, "the dead hero loses 1d6 Sanity")
	var fresh := _party(Vector2i(7, 18))
	var next: Array[Creature] = fresh["party"]
	Campaign.prepare_party(next, fresh["ids"])
	eq(next[0].sanity.current, 40, "Sanity carries into the next chapter")
	eq(next[1].hp, next[1].hp_max, "hit points come back with rest")
	eq(Campaign.epilogue_kind(), "steady", "no one is shaken yet")
	Campaign.sanity["warden"] = Campaign.SHAKEN_AT
	eq(Campaign.epilogue_kind(), "shaken", "Sanity 20 or less shakes the ending")
	Campaign.chapter = CHAPTERS.size() - 1
	Campaign.finish_chapter(next, fresh["ids"], Dice.new(5))
	eq(Campaign.screen, "finale", "the last chapter leads to the curtain call")
	Campaign.record = {}
	check(Campaign.load_game(), "the save loads")
	eq(Campaign.screen, "finale", "a finished campaign loads at its curtain call")
	eq(int(Campaign.record.get("rounds", 0)), 4, "the record is saved with the campaign")
	Campaign.active = save_active
	Campaign.screen = "title"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Campaign.save_path))
	Campaign.save_path = Campaign.SAVE_PATH


func test_save_from_before_the_rename_carries_over() -> void:
	var root := OS.get_user_data_dir().path_join("_carry_over_test")
	var here := root.path_join("The Second Act")
	var old := root.path_join(Campaign.OLD_NAME)
	DirAccess.make_dir_recursive_absolute(here)
	DirAccess.make_dir_recursive_absolute(old)
	for file in ["campaign.json", "settings.cfg"]:
		var f := FileAccess.open(old.path_join(file), FileAccess.WRITE)
		f.store_string("old " + file)
		f.close()
	var kept := FileAccess.open(here.path_join("settings.cfg"), FileAccess.WRITE)
	kept.store_string("new settings")
	kept.close()
	Campaign.carry_over_old_save(here)
	eq(FileAccess.get_file_as_string(here.path_join("campaign.json")), "old campaign.json", "the old save is copied across")
	eq(FileAccess.get_file_as_string(here.path_join("settings.cfg")), "new settings", "a newer file is never overwritten")
	check(FileAccess.file_exists(old.path_join("campaign.json")), "the old folder is left alone")
	for dir in [here, old]:
		for file in ["campaign.json", "settings.cfg"]:
			DirAccess.remove_absolute(dir.path_join(file))
		DirAccess.remove_absolute(dir)
	DirAccess.remove_absolute(root)
