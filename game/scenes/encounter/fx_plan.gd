class_name FxPlan
extends RefCounted
## Turns battle events into a short list of presentation steps (sounds,
## projectiles, bursts, hits) using data/fx.json. Pure logic, no nodes: the
## encounter scene plays the steps, and tests can read them. Everything is
## chosen from what happened (element, area shape, weapon kind, damage type,
## effect keys), never from a spell's name. Step kinds are listed in data/FX.md.

var db: RulesDB
var battle: Battle
var style: Dictionary
var _element := ""
var _in_area := false


static func load_style() -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/fx.json"))
	return data if data is Dictionary else {}


static func create(p_battle: Battle, p_style: Dictionary = {}) -> FxPlan:
	var p := FxPlan.new()
	p.battle = p_battle
	p.db = p_battle.db
	p.style = p_style if not p_style.is_empty() else load_style()
	return p


func element_style(el: String) -> Dictionary:
	var els: Dictionary = style.get("elements", {})
	return els.get(el, els.get("arcane", {}))


func _table(name: String) -> Dictionary:
	return style.get(name, {})


func plan(e: Dictionary) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var who: Creature = e.get("who")
	match String(e["type"]):
		"turn":
			_element = ""
			_in_area = false
			if who.side == "party":
				out.append({"do": "ui", "cue": String(_table("moments").get("turn", ""))})
		"move":
			var cue := String(_table("bodies").get("fly" if who.fly_ft > 0 else "step", ""))
			out.append({"do": "walk", "who": who, "path": e["path"], "cue": cue})
		"spell", "power":
			_plan_cast(e, who, out)
		"area":
			_plan_area(e, who, out)
		"attack":
			_plan_attack(e, who, out)
		"damage":
			var es := element_style(_element)
			out.append({"do": "impact", "who": who, "color": String(es.get("color", "VEL3")), "particles": String(es.get("particles", "motes")),
				"from": e.get("source")})
			out.append({"do": "text", "who": who, "text": "-%d" % int(e["amount"]), "color": "VEL4"})
			if not _in_area:
				out.append({"do": "sound", "cue": String(es.get("impact", "")), "who": who})
			if who.side == "party":
				out.append({"do": "sound", "cue": String(_table("hits").get("hurt_party", "")), "who": who, "delay": 0.08})
		"down":
			var bodies := _table("bodies")
			out.append({"do": "sound", "cue": String(bodies.get("fall", "")), "who": who, "delay": 0.15})
			out.append({"do": "sound", "cue": String(bodies.get("death_foes" if who.side == "foes" else "down_party", "")), "who": who})
			out.append({"do": "fall", "who": who})
		"reveal":
			out.append({"do": "sound", "cue": String(_table("moments").get("reveal", "")), "who": who})
			out.append({"do": "shake", "amount": 0.45})
			out.append({"do": "reveal", "who": who})
		"effect":
			_plan_effect(e, who, out)
	return out


func _plan_cast(e: Dictionary, who: Creature, out: Array[Dictionary]) -> void:
	var id := String(e.get("spell", e.get("power", "")))
	var p := battle.power(id)
	_element = String(e.get("element", Powers.element(p)))
	_in_area = false
	var es := element_style(_element)
	out.append({"do": "sound", "cue": String(es.get("cast", "")), "who": who})
	out.append({"do": "text", "who": who, "text": String(p.get("name", id)), "color": "PURP3"})
	if String(e["type"]) == "spell":
		out.append({"do": "rune", "who": who, "element": _element})
	out.append({"do": "wait", "seconds": 0.3})
	var target: Creature = e.get("target")
	if target == null or target == who or Powers.target_kind(p) != "creature":
		return
	var steps: Array = (p.get("use", {}) as Dictionary).get("steps", [])
	var first: Dictionary = steps[0] if not steps.is_empty() else {}
	match String(first.get("do", "")):
		"touch_attack":
			return
		"damage":
			var n := Powers.scaled(first.get("instances", 1), Powers.level_of(who, p))
			out.append({"do": "sound", "cue": String(es.get("travel", "")), "who": who})
			out.append({"do": "projectile", "from": who, "to": target, "style": String(es.get("projectile", "orb")), "element": _element, "count": n})
		"effect":
			if String(p.get("range", "")) == "touch" or String((p["use"] as Dictionary).get("range", "")) == "touch":
				return
			out.append({"do": "projectile", "from": who, "to": target, "style": "orb", "element": _element, "count": 1})


func _plan_area(e: Dictionary, who: Creature, out: Array[Dictionary]) -> void:
	var id := String(e.get("spell", ""))
	var p := battle.power(id)
	_element = String(e.get("element", _element))
	_in_area = true
	var es := element_style(_element)
	var shape := "self" if Powers.aim(p) == "self" else String(((p.get("use", {}) as Dictionary).get("area", {}) as Dictionary).get("shape", "burst"))
	var ss: Dictionary = _table("shapes").get(shape, {"style": "explode"})
	var area_style := String(ss.get("style", "explode"))
	var squares: Array = e.get("squares", [])
	if area_style == "explode":
		out.append({"do": "projectile", "from": who, "to_squares": squares, "style": String(es.get("projectile", "bead")), "element": _element, "count": 1})
	out.append({"do": "area", "style": area_style, "squares": squares, "element": _element, "from": who,
		"particles": String(ss.get("particles", es.get("particles", "motes")))})
	out.append({"do": "sound", "cue": String(ss.get("sound", es.get("area", ""))), "squares": squares})
	out.append({"do": "shake", "amount": float(es.get("shake", ss.get("shake", 0.2)))})
	out.append({"do": "wait", "seconds": 0.45})


func _plan_attack(e: Dictionary, a: Creature, out: Array[Dictionary]) -> void:
	var t: Creature = e["target"]
	var r: Dictionary = e["report"]
	var w: Dictionary = e.get("weapon", {})
	var kind := String(w.get("kind", "melee"))
	var wid := String(w.get("id", ""))
	var hits := _table("hits")
	if wid.begins_with("spell:"):
		var p := battle.power(wid.trim_prefix("spell:"))
		_element = Powers.element(p)
		var es := element_style(_element)
		out.append({"do": "sound", "cue": String(es.get("travel", "")), "who": a})
		if kind == "ray":
			out.append({"do": "beam", "from": a, "to": t, "element": _element, "hit": bool(r["hit"])})
		else:
			out.append({"do": "lunge", "who": a, "target": t})
	elif kind in ["bow", "crossbow", "thrown"]:
		var ws: Dictionary = _table("weapons").get(kind, {})
		out.append({"do": "sound", "cue": String(ws.get("fire", "")), "who": a})
		out.append({"do": "projectile", "from": a, "to": t, "style": String(ws.get("projectile", "arrow")), "element": "", "count": 1,
			"miss": not bool(r["hit"])})
	else:
		out.append({"do": "lunge", "who": a, "target": t})
		out.append({"do": "swing", "who": a, "target": t})
		out.append({"do": "sound", "cue": swing_cue(w), "who": a})
	if bool(r.get("image", false)):
		out.append({"do": "sound", "cue": String(hits.get("image", "")), "who": t})
		out.append({"do": "impact", "who": t, "color": "PURP3", "particles": "motes", "from": a})
		out.append({"do": "text", "who": t, "text": "image!" if bool(r.get("image_popped", false)) else "miss", "color": "COLD1"})
	elif bool(r.get("concealed_miss", false)):
		out.append({"do": "sound", "cue": String(hits.get("concealed", "")), "who": t})
		out.append({"do": "text", "who": t, "text": "lost in shadow", "color": "SLATE3"})
	elif not bool(r["hit"]):
		out.append({"do": "sound", "cue": String(hits.get("miss", "")), "who": t})
		out.append({"do": "text", "who": t, "text": "miss", "color": "SLATE3"})
	else:
		var crit := bool(r.get("crit", false))
		var dmg := int(r.get("damage", 0))
		var blood: Dictionary = _table("blood")
		var color := String(blood.get(t.creature_type, blood.get("default", "VEL3")))
		if wid.begins_with("spell:"):
			color = String(element_style(_element).get("color", color))
		out.append({"do": "impact", "who": t, "color": color, "particles": "blood", "from": a, "big": crit})
		out.append({"do": "flash_body", "who": t})
		var cue := String(hits.get("crit" if crit else ("hit" if dmg > 0 else "no_damage"), ""))
		if wid.begins_with("spell:") and not crit:
			cue = String(element_style(_element).get("impact", cue))
		out.append({"do": "sound", "cue": cue, "who": t})
		var txt := "%s%d" % ["CRIT " if crit else "", dmg]
		if int(r.get("sneak_damage", 0)) > 0:
			txt += " sneak"
		out.append({"do": "text", "who": t, "text": txt, "color": "FIRE3" if crit else "VEL4"})
		if crit:
			out.append({"do": "shake", "amount": 0.2})
			out.append({"do": "wait", "seconds": 0.08})
		if t.side == "party" and dmg > 0:
			out.append({"do": "sound", "cue": String(hits.get("hurt_party", "")), "who": t, "delay": 0.1})
	out.append({"do": "sync", "who": t})
	out.append({"do": "wait", "seconds": 0.12})


## The swing sound of a melee weapon: its first damage type, or for a natural
## attack the first word of its name (bite, claw, tail, tentacle).
func swing_cue(w: Dictionary) -> String:
	var melee: Dictionary = _table("weapons").get("melee", {})
	var types: Array = w.get("types", [])
	if not types.is_empty():
		return String(melee.get(String(types[0]), melee.get("default", "")))
	if w.has("monster_bonus") or String(w.get("id", "")).begins_with("monster:"):
		var natural: Dictionary = _table("weapons").get("natural", {})
		var word := String(w.get("name", "")).to_lower().split(" ")[0].split("-")[0]
		if natural.has(word):
			return String(natural[word])
		return String(melee.get("slashing", "")) if word.contains("knife") or word.contains("sickle") else String(natural.get("default", ""))
	return String(melee.get("default", ""))


func _plan_effect(e: Dictionary, who: Creature, out: Array[Dictionary]) -> void:
	out.append({"do": "sync", "who": who})
	var lasting := _table("lasting")
	if bool(e.get("ended", false)):
		out.append({"do": "sound", "cue": String(lasting.get("ended", "")), "who": who})
		return
	var fx := who.get_effect(String(e["effect"]))
	var aura := aura_for(fx)
	var harmful := fx.has("flee") or fx.has("no_actions") or fx.has("helpless")
	var cue := String(aura.get("sound", lasting.get("harm" if harmful else "buff", "")))
	var color := String(aura.get("color", element_style(_element).get("color", "PURP3")))
	out.append({"do": "sound", "cue": cue, "who": who})
	out.append({"do": "impact", "who": who, "color": color, "particles": "motes", "from": null})


## The first aura in fx.json whose key the effect has.
func aura_for(fx: Dictionary) -> Dictionary:
	for a in style.get("auras", []):
		var aura: Dictionary = a
		var v: Variant = fx.get(String(aura["key"]))
		if v != null and not (v is bool and not v) and not (v is int and v == 0):
			return aura
	return {}


## Problems in fx.json: missing sounds, elements the powers use with no style,
## unknown particle presets or palette names.
static func validate(p_style: Dictionary, db: RulesDB, sounds: Dictionary) -> Array[String]:
	var errs: Array[String] = []
	var pal := (load("res://art/pal.gd") as Script).get_script_constant_map()
	var parts: Dictionary = p_style.get("particles", {})
	var projs: Dictionary = p_style.get("projectiles", {})
	var used: Array[String] = []
	for id in db.spells:
		if (db.spells[id] as Dictionary).has("use"):
			used.append(Powers.element(db.spells[id]))
	for id in db.powers:
		used.append(Powers.element(db.powers[id]))
	var els: Dictionary = p_style.get("elements", {})
	for el in used:
		if not els.has(el):
			errs.append("fx: no style for element '%s'" % el)
	for el in els:
		var es: Dictionary = els[el]
		for k in ["color", "core"]:
			if not pal.has(String(es.get(k, ""))):
				errs.append("fx element %s: '%s' is not a palette colour" % [el, es.get(k, "")])
		for k in ["cast", "travel", "impact", "area"]:
			if es.has(k) and not sounds.has(String(es[k])):
				errs.append("fx element %s: no sound '%s'" % [el, es[k]])
		if not parts.has(String(es.get("particles", ""))):
			errs.append("fx element %s: no particle preset '%s'" % [el, es.get("particles", "")])
		if not projs.has(String(es.get("projectile", ""))):
			errs.append("fx element %s: no projectile '%s'" % [el, es.get("projectile", "")])
	for shape in ["burst", "spread", "cylinder", "cone", "line", "self"]:
		if not (p_style.get("shapes", {}) as Dictionary).has(shape):
			errs.append("fx: no style for area shape '%s'" % shape)
	var cues: Array[String] = []
	for table in ["hits", "bodies", "lasting", "moments", "ambience", "ui"]:
		for k in (p_style.get(table, {}) as Dictionary):
			cues.append(String(p_style[table][k]))
	for kind in (p_style.get("weapons", {}) as Dictionary):
		var ws: Dictionary = p_style["weapons"][kind]
		for k in ws:
			if k != "projectile":
				cues.append(String(ws[k]))
	for s in (p_style.get("shapes", {}) as Dictionary).values():
		if (s as Dictionary).has("sound"):
			cues.append(String(s["sound"]))
	for a in p_style.get("auras", []):
		if (a as Dictionary).has("sound"):
			cues.append(String(a["sound"]))
		if not parts.has(String(a.get("particles", ""))):
			errs.append("fx aura %s: no particle preset '%s'" % [a.get("key", "?"), a.get("particles", "")])
		if not pal.has(String(a.get("color", ""))):
			errs.append("fx aura %s: '%s' is not a palette colour" % [a.get("key", "?"), a.get("color", "")])
	for c in cues:
		if not sounds.has(c):
			errs.append("fx: no sound '%s'" % c)
	for k in (p_style.get("blood", {}) as Dictionary):
		if not pal.has(String(p_style["blood"][k])):
			errs.append("fx blood %s: not a palette colour" % k)
	for k in projs:
		var trail := String((projs[k] as Dictionary).get("trail", ""))
		if not trail.is_empty() and not parts.has(trail):
			errs.append("fx projectile %s: no particle preset '%s'" % [k, trail])
	return errs
