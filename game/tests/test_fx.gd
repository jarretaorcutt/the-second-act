extends TestCase
## data/fx.json and FxPlan: every look and sound the data names exists, and
## battle events turn into the right steps, chosen from what happened (element,
## area shape, weapon kind, effect keys), never from a spell's name.


func _setup() -> Dictionary:
	var b := Battle.create(db, Dice.new(3), 16, 20)
	var w: Creature = b.add(hero("archivist")["creature"], "party", Vector2i(2, 10))
	var f: Creature = b.add(hero("warden")["creature"], "party", Vector2i(3, 10))
	var c := b.add(db.make_monster("cult_acolyte"), "foes", Vector2i(8, 10))
	var g := b.add(db.make_monster("ghoul"), "foes", Vector2i(4, 10))
	return {"b": b, "plan": FxPlan.create(b), "wizard": w, "warden": f, "cultist": c, "ghoul": g}


func _find(steps: Array[Dictionary], what: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for s in steps:
		if String(s["do"]) == what:
			out.append(s)
	return out


func _cues(steps: Array[Dictionary]) -> Array[String]:
	var out: Array[String] = []
	for s in _find(steps, "sound"):
		out.append(String(s["cue"]))
	return out


func test_style_data_checks_out() -> void:
	var errs := FxPlan.validate(FxPlan.load_style(), db, SoundBank.load_recipes())
	check(errs.is_empty(), "; ".join(PackedStringArray(errs)))


func test_fireball() -> void:
	var t := _setup()
	var plan: FxPlan = t["plan"]
	var w: Creature = t["wizard"]
	var cast := plan.plan({"type": "spell", "who": w, "spell": "fireball", "target": null, "element": "fire"})
	check(_cues(cast).has("cast_fire"), "a fire casting sound")
	eq(_find(cast, "rune").size(), 1, "a rune under the caster")
	var squares: Array[Vector2i] = [Vector2i(7, 10), Vector2i(8, 10), Vector2i(9, 10)]
	var area := plan.plan({"type": "area", "who": w, "spell": "fireball", "squares": squares, "element": "fire"})
	eq(String(_find(area, "projectile")[0]["style"]), "bead", "a bead flies out first")
	eq(String(_find(area, "area")[0]["style"]), "explode", "a spread explodes")
	eq(String(_find(area, "area")[0]["particles"]), "embers", "with embers")
	check(_cues(area).has("boom"), "and booms")
	var hit := plan.plan({"type": "damage", "who": t["cultist"], "amount": 20, "source": w})
	check(not _cues(hit).has("impact_fire"), "inside the burst, no extra impact sound per victim")


func test_area_shapes_pick_their_look() -> void:
	var t := _setup()
	var plan: FxPlan = t["plan"]
	var sq: Array[Vector2i] = [Vector2i(5, 10)]
	for pair in [["lightning_bolt", "bolt"], ["cone_of_cold", "spray"], ["ice_storm", "fall"]]:
		var steps := plan.plan({"type": "area", "who": t["wizard"], "spell": pair[0], "squares": sq, "element": Powers.element(db.spells[pair[0]])})
		eq(String(_find(steps, "area")[0]["style"]), String(pair[1]), "%s looks like a %s" % pair)
		eq(_find(steps, "projectile").size(), 0, "%s has no bead" % pair[0])
	var hail := plan.plan({"type": "area", "who": t["wizard"], "spell": "ice_storm", "squares": sq, "element": "cold"})
	eq(String(_find(hail, "area")[0]["particles"]), "hail", "a cylinder falls as hail")
	check(_cues(hail).has("hail"), "and sounds like it")


func test_magic_missile_counts_its_darts() -> void:
	var t := _setup()
	var steps: Array[Dictionary] = (t["plan"] as FxPlan).plan({"type": "spell", "who": t["wizard"], "spell": "magic_missile",
		"target": t["cultist"], "element": "force"})
	var p := _find(steps, "projectile")
	eq(p.size(), 1, "one volley")
	eq(int(p[0]["count"]), 5, "five darts at 10th level")
	eq(String(p[0]["style"]), "dart", "force flies as darts")


func test_rays_are_beams() -> void:
	var t := _setup()
	var steps: Array[Dictionary] = (t["plan"] as FxPlan).plan({"type": "attack", "who": t["wizard"], "target": t["cultist"],
		"report": {"hit": false}, "weapon": {"id": "spell:scorching_ray", "kind": "ray"}})
	var beams := _find(steps, "beam")
	eq(beams.size(), 1, "a ray draws a beam")
	eq(String(beams[0]["element"]), "fire", "of its element")
	check(not bool(beams[0]["hit"]), "a miss goes wide")
	check(_cues(steps).has("miss"), "and whiffs")


func test_weapons_sound_like_themselves() -> void:
	var t := _setup()
	var plan: FxPlan = t["plan"]
	var cultist: Creature = t["cultist"]
	var ghoul: Creature = t["ghoul"]
	eq(plan.swing_cue(cultist.main_weapon), "swing_slash", "a sickle-knife slashes")
	eq(plan.swing_cue(ghoul.main_weapon), "bite", "a ghoul bites")
	var warden: Creature = t["warden"]
	eq(plan.swing_cue(warden.main_weapon), "swing_slash", "a longsword slashes (its damage type)")
	var shot := plan.plan({"type": "attack", "who": cultist, "target": warden, "report": {"hit": true, "damage": 5},
		"weapon": cultist.ranged_weapon})
	check(_cues(shot).has("crossbow"), "a crossbow twangs")
	eq(String(_find(shot, "projectile")[0]["style"]), "arrow", "and looses a bolt")
	check(_cues(shot).has("hurt_hero"), "a hurt hero cries out")
	var bite := plan.plan({"type": "attack", "who": ghoul, "target": warden, "report": {"hit": true, "damage": 4}, "weapon": ghoul.main_weapon})
	eq(String(_find(bite, "impact")[0]["color"]), "VEL3", "the Warden bleeds red")
	var back := plan.plan({"type": "attack", "who": warden, "target": ghoul, "report": {"hit": true, "crit": true, "damage": 30},
		"weapon": warden.main_weapon})
	eq(String(_find(back, "impact")[0]["color"]), "MOLD2", "the undead ooze")
	check(bool(_find(back, "impact")[0]["big"]), "a crit sprays more")
	check(_cues(back).has("crit") and not _find(back, "shake").is_empty(), "a crit lands hard and shakes")


func test_lasting_effects_pick_auras_by_key() -> void:
	var t := _setup()
	var plan: FxPlan = t["plan"]
	var c: Creature = t["cultist"]
	c.add_effect(Powers.build_effect(db, t["wizard"], "hold_person", {"condition": "paralyzed", "rounds": 3}, 10, Dice.new(1)))
	var steps := plan.plan({"type": "effect", "who": c, "effect": "paralyzed", "source": t["wizard"]})
	check(_cues(steps).has("paralyze"), "held: the paralysis sound")
	eq(bool(plan.aura_for(c.get_effect("paralyzed")).get("freeze", false)), true, "and the token holds still")
	var w: Creature = t["warden"]
	var haste: Dictionary = (db.spells["haste"]["use"]["steps"] as Array)[0]
	w.add_effect(Powers.build_effect(db, t["wizard"], "haste", haste, 10, Dice.new(1)))
	eq(String(plan.aura_for(w.get_effect("haste"))["key"]), "extra_attack", "haste shows by its extra attack, not its name")
	check(_cues(plan.plan({"type": "effect", "who": w, "effect": "haste", "source": t["wizard"]})).has("buff"), "a buff chimes")
	check(_cues(plan.plan({"type": "effect", "who": w, "effect": "haste", "ended": true})).has("buff_end"), "and fades when it ends")


func test_bodies() -> void:
	var t := _setup()
	var plan: FxPlan = t["plan"]
	var down := plan.plan({"type": "down", "who": t["cultist"]})
	check(_cues(down).has("death_foe") and _cues(down).has("fall"), "a foe dies and drops")
	eq(_find(down, "fall").size(), 1, "the body falls")
	check(_cues(plan.plan({"type": "down", "who": t["warden"]})).has("down_hero"), "a hero going down sounds different")
	var path: Array[Vector2i] = [Vector2i(3, 9)]
	eq(String(plan.plan({"type": "move", "who": t["warden"], "path": path})[0]["cue"]), "step", "walkers step")
