extends SceneTree
## Balance runs, not a test (run_tests.gd only runs test_*.gd files). Plays whole
## battles between the three 10th-level heroes and each chapter's foes, both sides
## played by the AI, on a plain 16 x 20 board: heroes at the bottom, foes scattered
## over the top half. Reports, per chapter: win rate, mean rounds, mean hit points
## and Sanity lost per hero, deaths, script errors and fights that never ended.
##
##   godot --headless --path game --script res://tests/balance.gd
##   ... -- --seeds 40 --chapter III --foes ghoul:8,ghast:2 --out C:/path/balance.txt
##
## --chapter runs one chapter; --foes replaces its foe list ("id:count,id:count");
## --log N writes seed N's whole battle log next to --out (or prints it);
## --progress 1 prints each fight's result as it ends; --from N starts at seed N.
## --encounter ID plays that chapter's real fight from encounters.json instead
## (its map, foes, placements and hidden creature; the heroes start where the
## walk in reaches the trigger row), and --encounter all plays every chapter.

const CHAPTERS := [
	{"name": "I", "foes": {"cult_acolyte": 6, "cloaker": 1}},
	{"name": "II", "foes": {"cult_acolyte": 4, "herald": 1, "gibbering_mouther": 1}},
	{"name": "III", "foes": {"ghoul": 6, "ghast": 1}},
	{"name": "IV", "foes": {"chaos_beast": 2, "cult_acolyte": 3, "herald": 1}},
	{"name": "V", "foes": {"skum": 4, "aboleth": 1}},
	{"name": "VI", "foes": {"herald": 2, "cult_acolyte": 3, "chaos_beast": 1, "king_in_yellow": 1}},
]
const HERO_SQUARES := {"warden": Vector2i(8, 16), "understudy": Vector2i(6, 16), "archivist": Vector2i(7, 18)}
const MAX_ROUNDS := 60
const MAX_TURNS := 2000


class ErrorCatcher extends Logger:
	var errors: Array[String] = []
	var mutex := Mutex.new()

	func _log_error(_function: String, file: String, line: int, code: String, rationale: String, _editor_notify: bool, _error_type: int, _script_backtraces: Array[ScriptBacktrace]) -> void:
		mutex.lock()
		errors.append("%s:%d %s" % [file.get_file(), line, rationale if not rationale.is_empty() else code])
		mutex.unlock()

	func take() -> Array[String]:
		mutex.lock()
		var out := errors.duplicate()
		errors.clear()
		mutex.unlock()
		return out


var catcher := ErrorCatcher.new()
var log_seed := -1
var log_path := ""
var progress := false
var first_seed := 1
## The encounter to play for real ("" for the plain board).
var encounter := ""
## --wards 1: the wards stay lit all fight (the AI never silences one), the worst case.
var wards := false


func _initialize() -> void:
	OS.add_logger(catcher)
	var args := _args()
	var db := RulesDB.load_default()
	var seeds := int(args.get("seeds", "20"))
	log_seed = int(args.get("log", "-1"))
	progress = args.has("progress")
	wards = args.has("wards")
	first_seed = int(args.get("from", "1"))
	if args.has("out"):
		log_path = String(args["out"]).get_basename() + "_log_%s.txt"
	var report: Array[String] = []
	report.append("Balance: three 10th-level heroes vs each chapter, %d seeds, both sides on the AI." % seeds)
	report.append("%-4s %-55s %5s %6s %8s %8s %6s %6s %5s %5s" % ["ch", "foes", "win%", "rounds", "HP lost", "San lost", "downs", "deaths", "errs", "stuck"])
	if args.has("encounter"):
		var ids: Array = db.encounters.keys() if String(args["encounter"]) == "all" else [String(args["encounter"])]
		for id in ids:
			encounter = String(id)
			var s := _run_chapter(db, {}, seeds, encounter)
			report.append("%-24s %4d%% %6.1f %8.1f %8.1f %6.2f %6.2f %5d %5d" % [
				encounter, roundi(100.0 * s["wins"] / seeds), s["rounds"] / seeds,
				s["hp_lost"] / (seeds * 3.0), s["san_lost"] / (seeds * 3.0), s["downs"] / float(seeds),
				s["deaths"] / float(seeds), s["errors"], s["stuck"]])
			for note in s["notes"]:
				report.append("       " + note)
		print("\n".join(PackedStringArray(report)))
		OS.remove_logger(catcher)
		quit(0)
		return
	for ch in CHAPTERS:
		if args.has("chapter") and String(args["chapter"]) != String(ch["name"]):
			continue
		var foes: Dictionary = ch["foes"]
		if args.has("foes"):
			foes = _parse_foes(String(args["foes"]))
		var missing := foes.keys().filter(func(id: String) -> bool: return not db.monsters.has(id))
		if not missing.is_empty():
			report.append("%-4s missing monsters: %s" % [ch["name"], ", ".join(PackedStringArray(missing))])
			continue
		var s := _run_chapter(db, foes, seeds, String(ch["name"]))
		report.append("%-4s %-55s %4d%% %6.1f %8.1f %8.1f %6.2f %6.2f %5d %5d" % [
			ch["name"], _foe_text(foes), roundi(100.0 * s["wins"] / seeds), s["rounds"] / seeds,
			s["hp_lost"] / (seeds * 3.0), s["san_lost"] / (seeds * 3.0), s["downs"] / float(seeds),
			s["deaths"] / float(seeds), s["errors"], s["stuck"]])
		for note in s["notes"]:
			report.append("       " + note)
	var text := "\n".join(PackedStringArray(report))
	print(text)
	if args.has("out"):
		var f := FileAccess.open(String(args["out"]), FileAccess.WRITE)
		if f != null:
			f.store_string(text + "\n")
	OS.remove_logger(catcher)
	quit(0)


func _run_chapter(db: RulesDB, foes: Dictionary, seeds: int, chapter: String) -> Dictionary:
	var s := {"wins": 0, "rounds": 0.0, "hp_lost": 0.0, "san_lost": 0.0, "downs": 0, "deaths": 0,
		"errors": 0, "stuck": 0, "notes": [], "insane": 0, "dominated": 0}
	var losses: Array[String] = []
	for seed_value in range(first_seed, first_seed + seeds):
		var r := _battle(db, foes, seed_value, chapter)
		if progress:
			print("%s seed %d: %s, round %d" % [chapter, seed_value, r["outcome"], r["rounds"]])
		if r["outcome"] == "victory":
			s["wins"] += 1
		else:
			losses.append("%d (%s, round %d)" % [seed_value, r["outcome"] if r["outcome"] != "" else "unfinished", r["rounds"]])
		s["rounds"] += r["rounds"]
		s["hp_lost"] += r["hp_lost"]
		s["san_lost"] += r["san_lost"]
		s["downs"] += r["downs"]
		s["deaths"] += r["deaths"]
		s["insane"] += r["insane"]
		s["dominated"] += r["dominated"]
		if not r["errors"].is_empty():
			s["errors"] += 1
			s["notes"].append("seed %d script error: %s" % [seed_value, r["errors"][0]])
		if r["stuck"]:
			s["stuck"] += 1
			s["notes"].append("seed %d did not end: %s" % [seed_value, r["why"]])
	s["notes"].append("temporary insanity %d times, heroes enslaved %d times in %d fights" % [s["insane"], s["dominated"], seeds])
	if not losses.is_empty():
		s["notes"].append("not won: " + ", ".join(PackedStringArray(losses)))
	return s


func _battle(db: RulesDB, foes: Dictionary, seed_value: int, chapter: String) -> Dictionary:
	catcher.take()
	var b: Battle
	var heroes: Array[Creature] = []
	if encounter != "":
		b = _encounter_battle(db, seed_value, heroes)
	else:
		b = Battle.create(db, Dice.new(seed_value), 16, 20)
	for id in db.party if encounter == "" else []:
		var built := HeroBuilder.build(db, String(id), HeroBuilder.default_choices(db, String(id)))
		var c: Creature = built["creature"]
		heroes.append(b.add(c, "party", HERO_SQUARES.get(String(id), Vector2i(4 + heroes.size() * 3, 17))))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var ids := foes.keys() if encounter == "" else []
	ids.sort_custom(func(a: String, c: String) -> bool: return int(db.monsters[a].get("space_squares", 1)) > int(db.monsters[c].get("space_squares", 1)))
	for id in ids:
		for i in int(foes[id]):
			var m := db.make_monster(String(id))
			var pos := Vector2i(-1, -1)
			for attempt in 200:
				var p := Vector2i(rng.randi_range(0, 16 - m.space_squares), rng.randi_range(1, 10 - m.space_squares))
				if b.can_stand(m, p):
					pos = p
					break
			b.add(m, "foes", pos)
	var start_san: Array[int] = []
	for h in heroes:
		start_san.append(h.sanity.current if h.sanity != null else 0)
	b.begin()
	var turns := 0
	var why := ""
	while b.outcome == "" and b.round_num <= MAX_ROUNDS:
		var who := b.current()
		var round_before := b.round_num
		b.run_ai_turn()
		if b.outcome == "" and b.current() == who:
			b.end_turn()
		if b.outcome == "" and b.current() == who and b.round_num == round_before and b.order.size() > 1:
			why = "%s's turn never ends" % who.name
			break
		turns += 1
		if turns > MAX_TURNS:
			why = "more than %d turns" % MAX_TURNS
			break
	if why == "" and b.outcome == "":
		why = "still going after %d rounds" % MAX_ROUNDS
	if seed_value == log_seed:
		var text := "\n".join(PackedStringArray(b.lines))
		var f := FileAccess.open(log_path % chapter, FileAccess.WRITE) if log_path != "" else null
		if f != null:
			f.store_string(text + "\n")
		else:
			print(text)
	var r := {"outcome": b.outcome, "rounds": b.round_num, "hp_lost": 0.0, "san_lost": 0.0, "downs": 0,
		"deaths": 0, "errors": catcher.take(), "stuck": b.outcome == "", "why": why,
		"insane": _count(b, "Temporary insanity"), "dominated": _count(b, "fights for")}
	for i in heroes.size():
		var h := heroes[i]
		r["hp_lost"] += h.hp_max - maxi(h.hp, -10)
		if h.sanity != null:
			r["san_lost"] += start_san[i] - h.sanity.current
		if h.hp <= 0:
			r["downs"] += 1
		if h.hp <= -10:
			r["deaths"] += 1
	return r


## The chapter's own fight. The heroes stand in their formation where the walk
## in crosses the trigger row, each on the nearest open square.
func _encounter_battle(db: RulesDB, seed_value: int, heroes: Array[Creature]) -> Battle:
	var enc: Dictionary = db.encounters[encounter]
	var blocked := {}
	if enc.has("layout"):
		Layout.read(enc["layout"], blocked, {}, {})
	for f in enc.get("foes", []):
		blocked[Vector2i(int(f["pos"][0]), int(f["pos"][1]))] = true
	var lead := Vector2i(int(enc["explore_start"][0]), int(enc["trigger_row"]))
	var formation: Array = enc["formation"]
	for i in db.party.size():
		var id := String(db.party[i])
		var built := HeroBuilder.build(db, id, HeroBuilder.default_choices(db, id))
		var c: Creature = built["creature"]
		var off: Array = formation[i]
		var want := lead + Vector2i(int(off[0]), int(off[1]))
		var sq := want
		for r in 4:
			var found := false
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					var t := want + Vector2i(dx, dy)
					if not found and not blocked.has(t):
						sq = t
						found = true
			if found:
				break
		blocked[sq] = true
		c.position = sq
		heroes.append(c)
	var b := Battle.from_encounter(db, encounter, heroes, Dice.new(seed_value))
	if wards:
		b.enable_wards(Omens.of(encounter)["wards"])
	return b


func _count(b: Battle, text: String) -> int:
	var n := 0
	for l in b.lines:
		if l.contains(text):
			n += 1
	return n


func _foe_text(foes: Dictionary) -> String:
	var parts: Array[String] = []
	for id in foes:
		parts.append("%d %s" % [int(foes[id]), id])
	return ", ".join(PackedStringArray(parts))


func _parse_foes(text: String) -> Dictionary:
	var out := {}
	for part in text.split(","):
		var kv := part.strip_edges().split(":")
		if kv.size() == 2:
			out[kv[0]] = int(kv[1])
	return out


func _args() -> Dictionary:
	var out := {}
	var a := OS.get_cmdline_user_args()
	var i := 0
	while i < a.size():
		if a[i].begins_with("--") and i + 1 < a.size():
			out[a[i].substr(2)] = a[i + 1]
			i += 2
		else:
			i += 1
	return out
