extends TestCase
## The synthesizer and data/sounds.json: every recipe checks out and renders to
## real, bounded, repeatable audio; loops come out exactly their length.


func test_every_recipe_validates() -> void:
	var recipes := SoundBank.load_recipes()
	check(recipes.size() >= 50, "the sound list loads (%d cues)" % recipes.size())
	for cue in recipes:
		var errs := Synth.validate(String(cue), recipes[cue])
		check(errs.is_empty(), "%s: %s" % [cue, "; ".join(PackedStringArray(errs))])


func test_every_recipe_renders() -> void:
	var recipes := SoundBank.load_recipes()
	for cue in recipes:
		var r: Dictionary = recipes[cue]
		var s := Synth.render(r, 1)
		check(s.size() > Synth.RATE / 50, "%s renders sound" % cue)
		var peak := 0.0
		var sum := 0.0
		for v in s:
			peak = maxf(peak, absf(v))
			sum += v
		check(peak <= float(r.get("gain", 0.8)) + 0.001, "%s peaks at its gain (%.3f)" % [cue, peak])
		check(peak > 0.05, "%s is audible" % cue)
		check(absf(sum / s.size()) < 0.05, "%s has no DC offset" % cue)


func test_rendering_is_repeatable() -> void:
	var recipes := SoundBank.load_recipes()
	for cue in ["boom", "hit", "cast_fire", "step"]:
		eq(Synth.render(recipes[cue], 7), Synth.render(recipes[cue], 7), "%s: the same seed gives the same take" % cue)
	check(Synth.render(recipes["hit"], 1) != Synth.render(recipes["hit"], 2), "variants differ")


func test_loops_are_exact() -> void:
	var recipes := SoundBank.load_recipes()
	var loops := 0
	for cue in recipes:
		var r: Dictionary = recipes[cue]
		if bool(r.get("loop", false)):
			loops += 1
			var s := Synth.render(r, 0)
			eq(s.size(), int(round(float(r["length"]) * Synth.RATE)), "%s is exactly its length" % cue)
			check(absf(s[0] - s[s.size() - 1]) < 0.2, "%s joins without a click" % cue)
	check(loops >= 2, "the ambience loops are there")


func test_bad_recipes_are_caught() -> void:
	check(not Synth.validate("x", {"layers": [{"wave": "kazoo", "dur": 0.1}]}).is_empty(), "unknown wave")
	check(not Synth.validate("x", {"layers": []}).is_empty(), "no layers")
	check(not Synth.validate("x", {"layers": [{"wave": "sine", "dur": 0.1, "frq": 200}]}).is_empty(), "misspelt key")
