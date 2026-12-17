class_name Battle
extends RefCounted
## One fight on the square grid: initiative, each turn's actions, movement with
## attacks of opportunity, full attacks, Cleave, spells, conditions, dying, and
## simple tactics for creatures the player does not control. Spells and monster
## abilities are data records run by Powers (data/POWERS.md).
## Pure rules: a scene reads `creatures`, `lines` and `events` and draws them;
## tests drive it with forced dice.
##
## Simplifications (each listed in the README): a double move is planned as one
## path of twice the speed; monsters at 0 hp or less are out of the fight; panicked
## creatures keep their gear; no withdraw, run, delay, ready, total defense,
## charge, grapple, trip or spell resistance yet.

const DIRS := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1)]

var db: RulesDB
var dice: Dice
var cols := 16
var rows := 20
var stage_rows := 0
var blocked := {}
var difficult := {}
var raised := {}
var creatures: Array[Creature] = []
var order: Array[Creature] = []
var turn_index := -1
var round_num := 0
var lines: Array[String] = []
var events: Array[Dictionary] = []
var outcome := ""
var turn := {}
var reveal := {}
## The chapter's optional objective (rules/omens.gd): cursed objects still lit.
## Off unless the scene turns it on; not part of the SRD rules.
var ward_def: Dictionary = {}
var wards: Array[Vector2i] = []


# --- Setup ---------------------------------------------------------------------

static func create(p_db: RulesDB, p_dice: Dice, p_cols: int = 16, p_rows: int = 20) -> Battle:
	var b := Battle.new()
	b.db = p_db
	b.dice = p_dice
	b.cols = p_cols
	b.rows = p_rows
	return b


## Builds the fight from data/encounters.json. Heroes keep the squares they have.
static func from_encounter(p_db: RulesDB, encounter_id: String, heroes: Array[Creature], p_dice: Dice) -> Battle:
	var enc: Dictionary = p_db.encounters[encounter_id]
	var layout: Array = enc.get("layout", [])
	var size := Layout.size_of(layout) if not layout.is_empty() else Vector2i(int(enc["cols"]), int(enc["rows"]))
	var b := Battle.create(p_db, p_dice, size.x, size.y)
	b.stage_rows = int(enc.get("stage_rows", 0))
	if not layout.is_empty():
		Layout.read(layout, b.blocked, b.difficult, b.raised)
	for r in enc.get("blocked_rects", []):
		b.mark_rect(b.blocked, r)
	for r in enc.get("difficult_rects", []):
		b.mark_rect(b.difficult, r)
	b.reveal = enc.get("reveal", {})
	for h in heroes:
		b.add(h, "party", h.position)
	for f in enc["foes"]:
		var pos := Vector2i(int(f["pos"][0]), int(f["pos"][1]))
		var c := p_db.make_monster(String(f["monster"]), pos)
		c.name = String(f.get("name", c.name))
		c.ai = String(f.get("ai", "melee"))
		b.add(c, "foes", pos)
		if b.is_reveal(c):
			c.memory["disguised"] = true
	return b


## Whether `c` is the encounter's hidden creature: the one named in the reveal,
## or, when the reveal names none, every creature of its kind.
func is_reveal(c: Creature) -> bool:
	if reveal.is_empty() or String(reveal.get("monster", "")) != c.id:
		return false
	return not reveal.has("name") or String(reveal["name"]) == c.name


func mark_rect(target: Dictionary, r: Array) -> void:
	for y in range(int(r[1]), int(r[3]) + 1):
		for x in range(int(r[0]), int(r[2]) + 1):
			target[Vector2i(x, y)] = true


func add(c: Creature, p_side: String, pos: Vector2i) -> Creature:
	c.side = p_side
	c.position = pos
	if c.kind == "monster" and db != null and db.monsters.has(c.id):
		c.apply_monster_data(db.monsters[c.id])
	if not c.ranged_weapon.is_empty() or String(c.main_weapon.get("kind", "")) == "crossbow":
		c.memory["loaded"] = true
	creatures.append(c)
	return c


func begin() -> void:
	for c in creatures:
		c.flat_footed = true
		c.aoo_used = 0
	order.assign(Combat.roll_initiative(creatures, dice))
	var names: Array[String] = []
	for c in order:
		names.append(c.name)
	_say("Initiative: %s." % ", ".join(PackedStringArray(names)))
	round_num = 1
	_say("Round 1.")
	turn_index = -1
	_advance()


# --- Queries ---------------------------------------------------------------------

func current() -> Creature:
	if turn_index < 0 or turn_index >= order.size():
		return null
	return order[turn_index]


func is_foe(a: Creature, b: Creature) -> bool:
	return a.side != b.side


func allies_of(c: Creature) -> Array:
	return creatures.filter(func(x: Creature) -> bool: return x != c and x.side == c.side and x.hp > 0)


func foes_of(c: Creature) -> Array:
	return creatures.filter(func(x: Creature) -> bool: return x.side != c.side and is_up(x))


## Still in the fight: a hero at exactly 0 hp is disabled but conscious (and can
## still be attacked); a monster at 0 is down.
static func is_up(c: Creature) -> bool:
	return c.hp > 0 or (c.hp == 0 and c.kind != "monster")


## Enemies `c` knows are there and can pick out: alive, not disguised, not invisible
## to it. A blinded creature still hears where visible enemies are (it attacks
## them with a 50% miss chance).
func visible_enemies(c: Creature) -> Array:
	var out: Array = []
	for x in foes_of(c):
		var f: Creature = x
		if bool(f.memory.get("disguised", false)):
			continue
		if Combat.can_see(c, f) or (c.is_blind() and not f.has_effect("invisible")):
			out.append(f)
	return out


func creature_by_id(iid: int) -> Creature:
	for c in creatures:
		if c.get_instance_id() == iid:
			return c
	return null


func has_prepared(c: Creature, id: String) -> bool:
	for k in c.prepared:
		if (c.prepared[k] as Array).has(id):
			return true
	return false


func in_bounds(sq: Vector2i) -> bool:
	return sq.x >= 0 and sq.y >= 0 and sq.x < cols and sq.y < rows


func occupant(sq: Vector2i, ignore: Creature = null) -> Creature:
	for c in creatures:
		if c == ignore or c.hp <= -10 or (c.side == "foes" and c.hp <= 0):
			continue
		if sq.x >= c.position.x and sq.y >= c.position.y and sq.x < c.position.x + c.space_squares and sq.y < c.position.y + c.space_squares:
			return c
	return null


func _footprint(c: Creature, pos: Vector2i) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for y in c.space_squares:
		for x in c.space_squares:
			out.append(pos + Vector2i(x, y))
	return out


func can_stand(c: Creature, pos: Vector2i) -> bool:
	for sq in _footprint(c, pos):
		if not in_bounds(sq) or blocked.has(sq) or occupant(sq, c) != null:
			return false
	return true


func _can_pass(c: Creature, pos: Vector2i) -> bool:
	for sq in _footprint(c, pos):
		if not in_bounds(sq) or blocked.has(sq):
			return false
		var o := occupant(sq, c)
		if o != null and is_foe(c, o) and o.hp > 0:
			return false
	return true


## Raised ground: the House's stage rows, or squares drawn "=" or ";" in a layout.
func _on_stage(sq: Vector2i) -> bool:
	return sq.y < stage_rows or raised.has(sq)


## Cost in feet of one step, and whether it is "rough" (difficult terrain or
## climbing on or off the stage). Fliers ignore both. A diagonal into rough
## ground costs 15 ft and does not change the 5/10 alternation (interpretation).
func _step_cost(c: Creature, from: Vector2i, to: Vector2i, parity: int) -> Vector2i:
	var diagonal := from.x != to.x and from.y != to.y
	var rough := false
	if c.fly_ft <= 0:
		var src := _footprint(c, from)
		var dst := _footprint(c, to)
		for i in dst.size():
			if difficult.has(dst[i]) or _on_stage(dst[i]) != _on_stage(src[i]):
				rough = true
	if rough:
		return Vector2i(15 if diagonal else 10, parity)
	if diagonal:
		return Vector2i(10 if parity == 1 else 5, 1 - parity)
	return Vector2i(5, parity)


## Squares `c` can reach for `budget_ft`, as {square: {"cost", "path"}}. Includes
## only squares it can end on. Diagonals cannot cut the corner of a wall.
func reachable(c: Creature, budget_ft: int) -> Dictionary:
	var best := {}
	var prev := {}
	var start := Vector3i(c.position.x, c.position.y, 0)
	best[start] = 0
	var open: Array[Vector3i] = [start]
	while not open.is_empty():
		var bi := 0
		for i in open.size():
			if int(best[open[i]]) < int(best[open[bi]]):
				bi = i
		var cur: Vector3i = open[bi]
		open.remove_at(bi)
		var pos := Vector2i(cur.x, cur.y)
		for d in DIRS:
			var dv: Vector2i = d
			var nxt := pos + dv
			if dv.x != 0 and dv.y != 0:
				if blocked.has(pos + Vector2i(dv.x, 0)) or blocked.has(pos + Vector2i(0, dv.y)):
					continue
			if not _can_pass(c, nxt):
				continue
			var step := _step_cost(c, pos, nxt, cur.z)
			var cost := int(best[cur]) + step.x
			if cost > budget_ft:
				continue
			var key := Vector3i(nxt.x, nxt.y, step.y)
			if not best.has(key) or cost < int(best[key]):
				best[key] = cost
				prev[key] = cur
				open.append(key)
	var out := {}
	for key in best:
		var k: Vector3i = key
		var pos := Vector2i(k.x, k.y)
		if pos == c.position or not can_stand(c, pos):
			continue
		var cost := int(best[k])
		if out.has(pos) and int(out[pos]["cost"]) <= cost:
			continue
		var path: Array[Vector2i] = []
		var walk: Vector3i = k
		while walk != start:
			path.push_front(Vector2i(walk.x, walk.y))
			walk = prev[walk]
		out[pos] = {"cost": cost, "path": path}
	return out


## Where the current creature can move with its next movement: a 5-foot step
## (no attacks of opportunity) when it has not moved, or a move action.
func move_options(c: Creature) -> Dictionary:
	var out := {}
	if c != current() or outcome != "" or c.speed_now() <= 0:
		return out
	var can_move_action := not bool(turn["stepped"]) and (bool(turn["move"]) or bool(turn["standard"]))
	if can_move_action:
		var r := reachable(c, c.speed_now())
		for pos in r:
			out[pos] = {"cost": int(r[pos]["cost"]), "path": r[pos]["path"], "step": false}
	if not bool(turn["moved"]) and not bool(turn["stepped"]):
		for d in DIRS:
			var pos: Vector2i = c.position + (d as Vector2i)
			if not can_stand(c, pos):
				continue
			var step := _step_cost(c, c.position, pos, 0)
			if step.x != 5:
				continue
			var p: Array[Vector2i] = [pos]
			out[pos] = {"cost": 5, "path": p, "step": true}
	return out


func can_full_round(c: Creature) -> bool:
	return c == current() and outcome == "" and bool(turn["standard"]) and bool(turn["move"]) \
		and not bool(turn["moved"]) and not bool(turn["disabled"])


func can_standard(c: Creature) -> bool:
	return c == current() and outcome == "" and bool(turn["standard"])


func is_threatened(c: Creature) -> bool:
	for e in foes_of(c):
		var f: Creature = e
		if not bool(f.memory.get("disguised", false)) and Grid.threatens(f, c):
			return true
	return false


# --- Lines of sight and areas -------------------------------------------------------

## Squares a line from p0 to p1 (grid units) passes through, in order.
static func line_squares(p0: Vector2, p1: Vector2) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var n := maxi(1, ceili(p0.distance_to(p1) * 6.0))
	for i in range(0, n + 1):
		var p := p0.lerp(p1, float(i) / n)
		var sq := Vector2i(floori(p.x), floori(p.y))
		if out.is_empty() or out[out.size() - 1] != sq:
			out.append(sq)
	return out


func clear_line(p0: Vector2, p1: Vector2) -> bool:
	for sq in line_squares(p0, p1):
		if blocked.has(sq):
			return false
	return true


func has_line_of_sight(a: Creature, b: Creature) -> bool:
	var half := Vector2(0.5, 0.5)
	for sa in Grid.squares_of(a):
		for sb in Grid.squares_of(b):
			if clear_line(Vector2(sa) + half, Vector2(sb) + half):
				return true
	return false


## Soft cover for a ranged attack: another creature stands on the line between them.
func soft_cover(a: Creature, t: Creature) -> bool:
	var half := Vector2(0.5, 0.5)
	for sq in line_squares(Vector2(a.position) + half * a.space_squares, Vector2(t.position) + half * t.space_squares):
		var o := occupant(sq)
		if o != null and o != a and o != t and o.hp > 0:
			return true
	return false


## A burst or spread from a grid intersection, counted with the alternating diagonal.
static func burst_squares(corner: Vector2i, radius_ft: int, p_cols: int, p_rows: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := radius_ft / Grid.SQUARE_FT + 1
	for y in range(corner.y - r, corner.y + r):
		for x in range(corner.x - r, corner.x + r):
			if x < 0 or y < 0 or x >= p_cols or y >= p_rows:
				continue
			if _corner_distance_ft(corner, Vector2i(x, y)) <= radius_ft:
				out.append(Vector2i(x, y))
	return out


static func _corner_distance_ft(corner: Vector2i, sq: Vector2i) -> int:
	var dx := sq.x - corner.x if sq.x >= corner.x else corner.x - sq.x - 1
	var dy := sq.y - corner.y if sq.y >= corner.y else corner.y - sq.y - 1
	return Grid.distance_ft(Vector2i.ZERO, Vector2i(dx + 1, dy + 1))


## A cone (quarter circle) from a corner of the caster's space toward a point.
static func cone_squares(corner: Vector2i, toward: Vector2, length_ft: int, p_cols: int, p_rows: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var dir := (toward - Vector2(corner)).normalized()
	var r := length_ft / Grid.SQUARE_FT + 1
	var cos_half := cos(deg_to_rad(45.0)) - 0.0001
	for y in range(corner.y - r, corner.y + r):
		for x in range(corner.x - r, corner.x + r):
			if x < 0 or y < 0 or x >= p_cols or y >= p_rows:
				continue
			var v := Vector2(x + 0.5, y + 0.5) - Vector2(corner)
			if v.normalized().dot(dir) < cos_half:
				continue
			if _corner_distance_ft(corner, Vector2i(x, y)) <= length_ft:
				out.append(Vector2i(x, y))
	return out


func cone_corner(c: Creature, toward: Vector2) -> Vector2i:
	var best := c.position
	var best_d := INF
	for dy in [0, c.space_squares]:
		for dx in [0, c.space_squares]:
			var k := c.position + Vector2i(dx, dy)
			var d := Vector2(k).distance_to(toward)
			if d < best_d:
				best_d = d
				best = k
	return best


func creatures_in(squares: Array[Vector2i], exclude: Creature = null) -> Array[Creature]:
	var area := {}
	for sq in squares:
		if not blocked.has(sq):
			area[sq] = true
	var out: Array[Creature] = []
	for c in creatures:
		if c == exclude or c.hp <= -10 or (c.side == "foes" and c.hp <= 0):
			continue
		for sq in Grid.squares_of(c):
			if area.has(sq):
				out.append(c)
				break
	return out


# --- Turn flow -----------------------------------------------------------------------

func _advance() -> void:
	for _guard in order.size() * 3 + 3:
		if _check_outcome():
			return
		turn_index += 1
		if turn_index >= order.size():
			turn_index = 0
			round_num += 1
			_say("Round %d." % round_num)
			_ward_pulse()
		var c := order[turn_index]
		_tick_durations(c)
		if c.side == "foes" and c.hp <= 0:
			continue
		if c.hp <= -10:
			continue
		if _start_turn(c):
			return


## Durations run on the caster's initiative count (SRD: a 1-round effect lasts
## until just before the caster's next turn), even if the caster has fallen.
## Effects with no caster count down at the end of their holder's own turn.
func _tick_durations(caster: Creature) -> void:
	var cid := caster.get_instance_id()
	for x in creatures:
		var h: Creature = x
		for i in range(h.effects.size() - 1, -1, -1):
			var e: Dictionary = h.effects[i]
			if not e.has("rounds") or int(e.get("caster", 0)) != cid:
				continue
			e["rounds"] = int(e["rounds"]) - 1
			if int(e["rounds"]) <= 0:
				h.effects.remove_at(i)
				_effect_ended(h, e)


## Logs an effect running out. An effect with "then" puts that effect back on
## (corporeal instability returning a minute after the victim pulled itself together).
func _effect_ended(h: Creature, e: Dictionary) -> void:
	_say("%s: %s ends." % [h.name, String(e.get("name", e["id"]))])
	events.append({"type": "effect", "who": h, "effect": String(e["id"]), "ended": true})
	if e.has("then") and h.hp > -10:
		var back: Dictionary = (e["then"] as Dictionary).duplicate(true)
		h.add_effect(back)
		_say("%s: %s again." % [h.name, String(back.get("name", back["id"])).to_lower()])
		events.append({"type": "effect", "who": h, "effect": String(back["id"]), "source": creature_by_id(int(back.get("caster", 0)))})
	if e.has("dominated"):
		_sync_domination()


func _start_turn(c: Creature) -> bool:
	c.flat_footed = false
	c.aoo_used = 0
	c.aoo_moved_targets.clear()
	c.memory["opportunist_used"] = false
	c.memory["cleaves"] = 0
	if c.hp < 0:
		_bleed(c)
		return false
	turn = {"who": c, "standard": true, "move": true, "moved": false, "stepped": false, "disabled": c.hp == 0, "free_used": []}
	var seen := visible_enemies(c)
	if c.has_feat("dodge") and not seen.is_empty():
		seen.sort_custom(func(x: Creature, y: Creature) -> bool: return Grid.creature_distance_ft(c, x) < Grid.creature_distance_ft(c, y))
		c.memory["dodge_target"] = (seen[0] as Creature).get_instance_id()
	events.append({"type": "turn", "who": c})
	_apply_auras(c)
	var struggled := false
	for x in c.effects.duplicate():
		var e: Dictionary = x
		if not e.has("repeat_save") or not c.effects.has(e):
			continue
		var rs: Dictionary = e["repeat_save"]
		var bonus := int(rs.get("bonus", 0))
		var s := Combat.saving_throw(c, String(rs["kind"]), int(rs["dc"]), dice, bonus)
		var free := bool(rs.get("free", false))
		if not free:
			struggled = true
			turn["standard"] = false
			turn["move"] = false
		var against := " (+%d, against its nature)" % bonus if bonus > 0 else ""
		if bool(s["success"]):
			c.remove_effect(String(e["id"]))
			_say("%s breaks free: %s %d%s, no longer %s." % [c.name, Powers.save_name(String(rs["kind"])), int(s["total"]), against, String(e["name"]).to_lower()])
			events.append({"type": "effect", "who": c, "effect": String(e["id"]), "ended": true})
			if e.has("dominated"):
				_sync_domination()
		else:
			_say("%s strains against it: %s %d%s, still %s." % [c.name, Powers.save_name(String(rs["kind"])), int(s["total"]), against, String(e["name"]).to_lower()])
	_drain_and_recover(c)
	if c.cannot_act():
		turn["standard"] = false
		turn["move"] = false
		if not struggled:
			_say("%s is %s and cannot act." % [c.name, c.cannot_act_reason()])
	else:
		_confusion_roll(c)
	if bool(turn["disabled"]):
		_say("%s is disabled at 0 hp: one move or standard action only." % c.name)
	return true


## Ends the current creature's turn. Effects on it count down at the end of its turn.
func end_turn() -> void:
	var c := current()
	if c != null:
		c.memory.erase("compelled")
		for i in range(c.effects.size() - 1, -1, -1):
			if i >= c.effects.size():
				continue
			var e: Dictionary = c.effects[i]
			if not e.has("rounds") or e.has("caster"):
				continue
			e["rounds"] = int(e["rounds"]) - 1
			if int(e["rounds"]) <= 0:
				c.effects.remove_at(i)
				if String(e["id"]) == "confusion_turn":
					continue
				_effect_ended(c, e)
	_advance()


# --- Auras, drains and compulsions at the start of a turn ------------------------------

## Stench, gibbering and other auras reach a creature as its turn starts. An aura
## with action "free" needs its owner able to act (a constant free action); the
## rest work whatever the owner is doing. A hidden owner gives itself away by
## nothing, so its auras wait for the reveal.
func _apply_auras(c: Creature) -> void:
	if c.hp < 0:
		return
	for x in creatures:
		var o: Creature = x
		if o == c or o.hp <= 0 or bool(o.memory.get("disguised", false)):
			continue
		for id in o.special:
			var p := power(id)
			if not Powers.is_aura(p):
				continue
			if String((p["use"] as Dictionary).get("action", "")) == "free" and (o.cannot_act() or o.is_panicked()):
				continue
			Powers.run_aura(self, o, id, p, c)
			if c.hp < 0:
				return


## Ability drain from a lasting effect (corporeal instability: 1 Wisdom a round)
## and the check to shake it off (a standard action: Charisma DC 15 to regain
## its shape for 1 minute). The engine makes the check for the creature, since
## it is the only sensible use of its standard action.
func _drain_and_recover(c: Creature) -> void:
	for x in c.effects.duplicate():
		var e: Dictionary = x
		var drain: Dictionary = e.get("drain", {})
		for k in drain:
			c.ability_damage[k] = int(c.ability_damage.get(k, 0)) + int(drain[k])
			var left := int(c.abilities.get(k, 10)) - int(c.ability_damage[k])
			_say("%s: %s drains %d %s (%d left)." % [c.name, String(e["name"]).to_lower(), int(drain[k]), String(k).capitalize(), left])
		if not e.has("recover_check") or not c.effects.has(e) or c.cannot_act():
			continue
		var rc: Dictionary = e["recover_check"]
		var ab := String(rc.get("ability", "cha"))
		var roll := dice.d20()
		var total := roll + c.ability_mod(ab)
		turn["standard"] = false
		if total >= int(rc.get("dc", 15)):
			c.remove_effect(String(e["id"]))
			var held := {"id": "regained_form", "name": "Regained form", "rounds": int(rc.get("regain_rounds", 10)), "then": e.duplicate(true)}
			c.add_effect(held)
			_say("%s fights to hold its shape: %s check %d, regains it for %d rounds." % [c.name, ab.capitalize(), total, int(held["rounds"])])
			events.append({"type": "effect", "who": c, "effect": String(e["id"]), "ended": true})
		else:
			_say("%s fights to hold its shape: %s check %d, fails." % [c.name, ab.capitalize(), total])


## A confused creature rolls d% as its turn starts (SRD, confusion): 01-10 attack
## the one who confused it, 11-20 act normally, 21-50 babble, 51-70 flee from it,
## 71-100 attack the nearest creature. One it attacked last round it attacks
## again. A compelled turn is played by the AI even for a hero the player controls.
func _confusion_roll(c: Creature) -> void:
	var fx := c.confusion()
	if fx.is_empty():
		return
	var src := creature_by_id(int(fx.get("caster", 0)))
	var target: Creature = null
	var why := ""
	var attacker := creature_by_id(int(c.memory.get("confused_attacker", 0)))
	c.memory.erase("confused_attacker")
	if attacker != null and attacker.hp > 0 and attacker != c:
		target = attacker
		why = "strikes back at %s" % attacker.name
	else:
		var roll := dice.percentile()
		if roll <= 10:
			if src != null and src != c and src.hp > 0:
				target = src
			why = "turns on %s (d%% %d)" % [src.name if src != null else "its tormentor", roll]
		elif roll <= 20:
			_say("%s is %s but acts normally this turn (d%% %d)." % [c.name, String(fx["name"]).to_lower(), roll])
			return
		elif roll <= 50:
			why = "babbles (d%% %d)" % roll
		elif roll <= 70:
			var from := src.position if src != null else c.position
			c.add_effect({"id": "confusion_turn", "name": "Confused, fleeing", "flee": true, "from": from, "rounds": 1})
			_say("%s is %s and flees (d%% %d)." % [c.name, String(fx["name"]).to_lower(), roll])
			return
		else:
			target = _nearest_any(c)
			why = "lashes out at the nearest creature (d%% %d)" % roll
	if target == null:
		c.add_effect({"id": "confusion_turn", "name": "Confused, babbling", "no_actions": true, "rounds": 1})
		turn["standard"] = false
		turn["move"] = false
		_say("%s is %s and %s." % [c.name, String(fx["name"]).to_lower(), why if why.contains("babbles") else "can only babble"])
		return
	c.memory["compelled"] = target.get_instance_id()
	c.add_effect({"id": "confusion_turn", "name": "Confused, attacking %s" % target.name, "no_actions": true, "rounds": 1})
	_say("%s is %s and %s." % [c.name, String(fx["name"]).to_lower(), why])


func _nearest_any(c: Creature) -> Creature:
	var best: Creature = null
	for x in creatures:
		var o: Creature = x
		if o == c or o.hp <= 0 or bool(o.memory.get("disguised", false)):
			continue
		if best == null or Grid.creature_distance_ft(c, o) < Grid.creature_distance_ft(c, best):
			best = o
	return best


# --- Domination -------------------------------------------------------------------------

## A dominated creature fights for its master: it changes sides until the
## domination ends (it saves, its master falls, or it falls itself).
func dominate(t: Creature, by: Creature) -> void:
	if not t.memory.has("true_side"):
		t.memory["true_side"] = t.side
	t.side = by.side
	_say("   %s now fights for %s." % [t.name, by.name])
	events.append({"type": "side", "who": t, "side": t.side})
	_check_outcome()


## Ends dominations whose master is down or whose subject has fallen, and returns
## freed creatures to their own side.
func _sync_domination() -> void:
	for x in creatures:
		var c: Creature = x
		var fx := c.effect_with("dominated")
		if not fx.is_empty():
			var by := creature_by_id(int(fx.get("caster", 0)))
			var master_down := by == null or by.hp <= 0
			if master_down or c.hp <= 0:
				c.remove_effect(String(fx["id"]))
				_say("%s is free: %s." % [c.name, ("%s's hold breaks" % (by.name if by != null else "the master")) if master_down else "the hold cannot reach a fallen mind"])
				events.append({"type": "effect", "who": c, "effect": String(fx["id"]), "ended": true})
		if c.memory.has("true_side") and not c.is_dominated():
			c.side = String(c.memory["true_side"])
			c.memory.erase("true_side")
			_say("%s fights alongside %s again." % [c.name, "the party" if c.side == "party" else "its own"])
			events.append({"type": "side", "who": c, "side": c.side})


## A dying hero loses 1 hp a round unless a d% roll of 10 or less stabilizes it.
func _bleed(c: Creature) -> void:
	if bool(c.memory.get("stable", false)):
		return
	var pct := dice.percentile()
	if pct <= 10:
		c.memory["stable"] = true
		_say("%s stabilizes (d%% %d)." % [c.name, pct])
		return
	c.hp -= 1
	if c.hp <= -10:
		_say("%s dies." % c.name)
		events.append({"type": "down", "who": c})
	else:
		_say("%s is dying (%d hp)." % [c.name, c.hp])


func _spend(kind: String) -> void:
	var c := current()
	match kind:
		"standard":
			turn["standard"] = false
		"move":
			if bool(turn["move"]):
				turn["move"] = false
			else:
				turn["standard"] = false
		"full":
			turn["standard"] = false
			turn["move"] = false
	if bool(turn["disabled"]):
		turn["standard"] = false
		turn["move"] = false
		if kind != "move" and c != null and c.hp == 0:
			c.hp = -1
			_say("%s strains past their wounds and falls, dying." % c.name)
			events.append({"type": "down", "who": c})


## Victory when no foe stands; defeat when no hero stands. A dominated creature
## counts for neither side: a hero fighting for the aboleth does not keep the
## foes in the fight, and does not keep the party from losing.
func _check_outcome() -> bool:
	if outcome != "":
		return true
	var foes_up := creatures.any(func(x: Creature) -> bool: return x.side == "foes" and x.hp > 0 and not x.is_dominated())
	var heroes_up := creatures.any(func(x: Creature) -> bool: return x.side == "party" and x.hp >= 0 and not x.is_dominated())
	if not foes_up:
		outcome = "victory"
		_say("Victory.")
	elif not heroes_up:
		outcome = "defeat"
		_say("Defeat.")
	return outcome != ""


# --- Movement --------------------------------------------------------------------------

func move_to(c: Creature, dest: Vector2i) -> bool:
	var opts := move_options(c)
	if not opts.has(dest):
		return false
	var o: Dictionary = opts[dest]
	var path: Array[Vector2i] = []
	path.assign(o["path"])
	if bool(o.get("step", false)):
		turn["stepped"] = true
		c.position = dest
		events.append({"type": "move", "who": c, "path": path})
		_say("%s takes a 5-foot step." % c.name)
		return true
	_spend("move")
	turn["moved"] = true
	_say("%s moves %d ft." % [c.name, int(o["cost"])])
	_walk(c, path)
	return true


func _walk(c: Creature, path: Array[Vector2i]) -> void:
	var walked: Array[Vector2i] = []
	for nxt in path:
		_provoke_movement(c)
		if c.hp <= 0:
			break
		c.position = nxt
		walked.append(nxt)
	events.append({"type": "move", "who": c, "path": walked})


## Leaving a threatened square provokes, once per opponent per round. Mobility
## gives +4 AC against these attacks.
func _provoke_movement(mover: Creature) -> void:
	for x in creatures:
		var e: Creature = x
		if e.side == mover.side or not _can_aoo(e, mover):
			continue
		if e.aoo_moved_targets.has(mover.get_instance_id()) or not Grid.threatens(e, mover):
			continue
		e.aoo_moved_targets.append(mover.get_instance_id())
		_attack_of_opportunity(e, mover, "moving out of a threatened square", 4 if mover.has_feat("mobility") else 0)
		if mover.hp <= 0:
			return


## Shooting or casting while threatened provokes from every opponent that threatens you.
func _provoke_action(c: Creature, why: String) -> void:
	for x in creatures:
		var e: Creature = x
		if e.side == c.side or not _can_aoo(e, c) or not Grid.threatens(e, c):
			continue
		_attack_of_opportunity(e, c, why, 0)
		if c.hp <= 0:
			return


## No attacks of opportunity against a creature you cannot see (interpretation),
## and never against a friend.
func _can_aoo(e: Creature, target: Creature) -> bool:
	return e.hp > 0 and is_foe(e, target) and e.can_make_aoo() and not bool(e.memory.get("disguised", false)) \
		and Combat.can_see(e, target) and not Creature.is_ranged(e.main_weapon)


func _attack_of_opportunity(e: Creature, target: Creature, why: String, ac_bonus: int) -> void:
	e.aoo_used += 1
	_say("%s takes an attack of opportunity (%s)." % [e.name, why])
	_resolve_attack(e, target, e.main_weapon, {"aoo": true, "ac_bonus": ac_bonus})


# --- Attacks -----------------------------------------------------------------------------

func weapon_for(c: Creature, ranged: bool) -> Dictionary:
	if ranged:
		if not c.ranged_weapon.is_empty():
			return c.ranged_weapon
		return c.main_weapon if Creature.is_ranged(c.main_weapon) else {}
	return {} if Creature.is_ranged(c.main_weapon) else c.main_weapon


func _within(c: Creature, t: Creature, reach_ft: int, adjacent_ok: bool) -> bool:
	var best := 1 << 30
	var diag2 := false
	for sa in Grid.squares_of(c):
		for sb in Grid.squares_of(t):
			best = mini(best, Grid.distance_ft(sa, sb))
			if absi(sa.x - sb.x) == 2 and absi(sa.y - sb.y) == 2:
				diag2 = true
	if not (best <= reach_ft or (reach_ft == 10 and diag2)):
		return false
	return adjacent_ok or best > 5


func weapon_reaches(c: Creature, t: Creature, w: Dictionary) -> bool:
	if w.is_empty():
		return false
	if Creature.is_ranged(w):
		return Grid.creature_distance_ft(c, t) <= Creature.max_range_ft(w) and has_line_of_sight(c, t)
	if w.has("monster_bonus"):
		return _within(c, t, int(w.get("reach_ft", c.reach_ft)), true)
	return Grid.threatens(c, t)


func can_attack(c: Creature, t: Creature, ranged: bool = false) -> bool:
	if t == c or not is_up(t) or bool(t.memory.get("disguised", false)) or c.cannot_attack():
		return false
	if c.side == t.side and int(c.memory.get("compelled", 0)) != t.get_instance_id():
		return false
	var w := weapon_for(c, ranged)
	if w.is_empty() or not weapon_reaches(c, t, w):
		return false
	if String(w.get("kind", "")) == "crossbow" and not bool(c.memory.get("loaded", true)):
		return false
	return true


## The attacks of a full attack, in order: {weapon, opts}.
func attack_sequence(c: Creature, ranged: bool) -> Array[Dictionary]:
	var seq: Array[Dictionary] = []
	var w := weapon_for(c, ranged)
	if w.has("monster_bonus"):
		for a in c.monster_attacks:
			var atk: Dictionary = a
			if Creature.is_ranged(atk) == ranged:
				seq.append({"weapon": atk, "opts": {}})
		return seq
	if String(w.get("kind", "")) == "crossbow":
		seq.append({"weapon": w, "opts": {}})
		return seq
	var twf := not ranged and not c.off_weapon.is_empty()
	var rapid := ranged and c.has_feat("rapid_shot")
	var base := {"two_weapon": twf, "rapid_shot": rapid}
	var extra := c.extra_attack_source()
	if not extra.is_empty():
		seq.append({"weapon": w, "opts": base.merged({"attack_index": 0}), "extra": extra})
	if rapid:
		seq.append({"weapon": w, "opts": base.merged({"attack_index": 0}), "extra": "Rapid Shot"})
	for i in c.iterative_count():
		seq.append({"weapon": w, "opts": base.merged({"attack_index": i})})
	if twf:
		var n := 1 + (1 if c.has_feat("improved_two_weapon_fighting") else 0) + (1 if c.has_feat("greater_two_weapon_fighting") else 0)
		for i in n:
			seq.append({"weapon": c.off_weapon, "opts": {"attack_index": i, "two_weapon": true, "off_hand": true}})
	return seq


## Attack action (one attack) or full attack. Retargets to another opponent in
## reach when the first one drops partway through a full attack.
func attack(c: Creature, t: Creature, full: bool = false, ranged: bool = false) -> bool:
	if c != current() or outcome != "" or not can_attack(c, t, ranged):
		return false
	if full and not can_full_round(c):
		return false
	if not full and not can_standard(c):
		return false
	_spend("full" if full else "standard")
	var w := weapon_for(c, ranged)
	if Creature.is_ranged(w) and is_threatened(c):
		_provoke_action(c, "shooting while threatened")
		if c.hp <= 0:
			return true
	var seq: Array[Dictionary] = []
	if full:
		seq = attack_sequence(c, ranged)
	else:
		seq.append({"weapon": _single_weapon(c, w), "opts": {}})
	_say("%s %s %s." % [c.name, "makes a full attack on" if full else "attacks", t.name])
	var target := t
	for entry in seq:
		if c.hp <= 0 or outcome != "":
			break
		var ew: Dictionary = entry["weapon"]
		if not is_up(target) or not weapon_reaches(c, target, ew):
			var other := _next_target(c, ew, target)
			if other == null:
				continue
			target = other
		if entry.has("extra"):
			_say("   extra attack (%s)" % String(entry["extra"]))
		_resolve_attack(c, target, ew, entry["opts"])
		if String(ew.get("kind", "")) == "crossbow":
			c.memory["loaded"] = false
	return true


func _single_weapon(c: Creature, w: Dictionary) -> Dictionary:
	if w.has("monster_bonus") and bool(w.get("full_attack_only", false)):
		for a in c.monster_attacks:
			if not bool((a as Dictionary).get("full_attack_only", false)):
				return a
	return w


func _next_target(c: Creature, w: Dictionary, not_this: Creature) -> Creature:
	var best: Creature = null
	for x in visible_enemies(c):
		var o: Creature = x
		if o == not_this or not weapon_reaches(c, o, w):
			continue
		if best == null or o.hp < best.hp:
			best = o
	return best


## Reloading a light or hand crossbow is a move action.
func reload(c: Creature) -> bool:
	if c != current() or bool(c.memory.get("loaded", true)):
		return false
	if not bool(turn["move"]) and not bool(turn["standard"]):
		return false
	_spend("move")
	c.memory["loaded"] = true
	_say("%s reloads." % c.name)
	return true


func _engaged_with_allies(a: Creature, t: Creature) -> bool:
	for x in allies_of(a):
		var ally: Creature = x
		if Grid.threatens(ally, t) or Grid.threatens(t, ally):
			return true
	return false


func _resolve_attack(a: Creature, t: Creature, w: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var opts := extra.duplicate()
	opts["allies"] = allies_of(a)
	var ranged := Creature.is_ranged(w)
	var ac_bonus := int(opts.get("ac_bonus", 0))
	if ranged:
		opts["into_melee"] = _engaged_with_allies(a, t)
		if soft_cover(a, t):
			ac_bonus += 4
			opts["cover"] = true
	elif a.power_attack > 0 and not w.has("monster_bonus"):
		opts["power_attack"] = mini(a.power_attack, a.bab)
	if t.has_feat("dodge") and int(t.memory.get("dodge_target", 0)) == a.get_instance_id():
		ac_bonus += 1
	opts["ac_bonus"] = ac_bonus
	var hp_before := t.hp
	var r := Combat.attack(a, t, w, dice, opts)
	_log_attack(r, opts)
	events.append({"type": "attack", "who": a, "target": t, "report": r, "weapon": w})
	if not t.confusion().is_empty():
		t.memory["confused_attacker"] = a.get_instance_id()
	if bool(t.memory.get("disguised", false)) and int(r["damage"]) > 0:
		_reveal(t)
	_end_on_harm(t)
	if bool(r["hit"]) and int(r["damage"]) > 0 and w.has("on_hit"):
		Powers.run_on_hit(self, a, w, t)
	if t.hp <= 0 and hp_before > 0:
		_on_down(t)
		if not ranged:
			_cleave(a, w, opts, t)
	elif bool(r["hit"]) and int(r["damage"]) > 0 and not ranged:
		_opportunist(a, t)
	return r


## Cleave: dropping a foe in melee earns one more attack on another foe in reach,
## same weapon and bonus, once per round (Great Cleave: no limit).
func _cleave(a: Creature, w: Dictionary, opts: Dictionary, dropped: Creature) -> void:
	if not a.has_feat("cleave") or a.hp <= 0:
		return
	if not a.has_feat("great_cleave") and int(a.memory.get("cleaves", 0)) >= 1:
		return
	var next := _next_target(a, w, dropped)
	if next == null:
		return
	a.memory["cleaves"] = int(a.memory.get("cleaves", 0)) + 1
	_say("   %s cleaves into %s." % [a.name, next.name])
	var o := opts.duplicate()
	o.erase("allies")
	o.erase("ac_bonus")
	o.erase("aoo")
	_resolve_attack(a, next, w, o)


## Opportunist (rogue): once per round, an attack of opportunity on a foe an ally
## has just hit in melee. Never on the rogue's own friend (struck by a confused or
## dominated ally).
func _opportunist(attacker: Creature, t: Creature) -> void:
	for x in allies_of(attacker):
		var r: Creature = x
		if not r.special_abilities.has("opportunist") or bool(r.memory.get("opportunist_used", false)):
			continue
		if not is_foe(r, t):
			continue
		if t.hp <= 0 or not _can_aoo(r, t) or not Grid.threatens(r, t):
			continue
		r.memory["opportunist_used"] = true
		_attack_of_opportunity(r, t, "opportunist", 0)


func _on_down(t: Creature) -> void:
	events.append({"type": "down", "who": t})
	_down_text(t)
	_sync_domination()
	_check_outcome()


## Effects that end when the creature is attacked or hurt (fascinated: an obvious threat breaks it).
func _end_on_harm(t: Creature) -> void:
	for x in t.effects.duplicate():
		var e: Dictionary = x
		if bool(e.get("ends_on_harm", false)):
			t.remove_effect(String(e["id"]))
			_say("   %s snaps out of it: no longer %s." % [t.name, String(e["name"]).to_lower()])
			events.append({"type": "effect", "who": t, "effect": String(e["id"]), "ended": true})


func _down_text(t: Creature) -> void:
	if String(t.memory.get("true_side", t.side)) == "foes":
		_say("   %s falls." % t.name)
	elif t.hp <= -10:
		_say("   %s is dead." % t.name)
	elif t.hp < 0:
		_say("   %s falls, dying (%d hp)." % [t.name, t.hp])
	else:
		_say("   %s is disabled at 0 hp." % t.name)


# --- Spells and other powers ---------------------------------------------------------
# Every spell and monster ability is a data record run by Powers (data/POWERS.md).
# Nothing below knows a spell by name.

## A spell (spells.json) or another power (powers.json) by id.
func power(id: String) -> Dictionary:
	if db.spells.has(id):
		return db.spells[id]
	return db.powers.get(id, {})


## A spell cast from a prepared slot: everything in spells.json, and spells of
## other class lists that live in powers.json (the herald's cleric spells).
func is_spell(id: String) -> bool:
	return db.spells.has(id) or Powers.is_spell_record(db.powers.get(id, {}))


## Whether the engine can run this spell or power (its record has a use block).
func usable(id: String) -> bool:
	return power(id).has("use")


## How the player aims it: enemy, ally, self, party, burst, cone or line.
func targeting_of(id: String) -> String:
	return Powers.targeting(power(id))


## Squares an area power would cover if aimed at `point` (for previews).
func power_area(c: Creature, id: String, point: Vector2i) -> Array[Vector2i]:
	return Powers.area_squares(self, c, power(id), point)


## Prepared spells this build can cast, with how many are left: [{id, name, level, count, targeting}].
func spell_options(c: Creature) -> Array[Dictionary]:
	var counts := {}
	for k in c.prepared:
		for v in (c.prepared[k] as Array):
			counts[String(v)] = int(counts.get(String(v), 0)) + 1
	var out: Array[Dictionary] = []
	for id in counts:
		if not usable(id):
			continue
		var s := power(id)
		out.append({"id": id, "name": String(s["name"]), "level": int(s["level"]), "count": int(counts[id]), "targeting": targeting_of(id)})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return "%d%s" % [9 - int(x["level"]), x["name"]] < "%d%s" % [9 - int(y["level"]), y["name"]])
	return out


func power_range_ft(c: Creature, p: Dictionary) -> int:
	var use: Dictionary = p.get("use", {})
	var r := String(use.get("range", p.get("range", "")))
	if r in ["close", "medium", "long"]:
		return Spellcasting.range_ft(db, r, c.caster_level)
	if r.ends_with(" ft"):
		return int(r.trim_suffix(" ft"))
	if r.begins_with("touch") or r.ends_with("touch"):
		return 5
	return 0


func spell_range_ft(c: Creature, id: String) -> int:
	return power_range_ft(c, power(id))


## Whether `c` could cast the prepared spell `id` at this target now (before any slot is spent).
func can_cast(c: Creature, id: String, target: Creature = null, point: Vector2i = Vector2i(-1, -1)) -> bool:
	if not is_spell(id) or not has_prepared(c, id) or c.cannot_cast():
		return false
	return can_use(c, id, target, point)


## Whether `c` could use the spell or power `id` on this target or point now: its
## action is free, and the target fits the record's target rules and range.
func can_use(c: Creature, id: String, target: Creature = null, point: Vector2i = Vector2i(-1, -1)) -> bool:
	if c != current() or outcome != "" or c.cannot_act():
		return false
	var p := power(id)
	if not p.has("use") or Powers.is_aura(p):
		return false
	if not is_spell(id) and not c.special.has(id):
		return false
	var use: Dictionary = p["use"]
	if String(p.get("kind", "")) == "sp" and c.cannot_cast():
		return false
	if use.has("uses_per_day") and int(c.memory.get("used:" + id, 0)) >= int(use["uses_per_day"]):
		return false
	if round_num < int(c.memory.get("ready:" + id, 0)):
		return false
	match String(use.get("action", "standard")):
		"full_round":
			if not can_full_round(c):
				return false
		"move":
			if not (bool(turn["move"]) or bool(turn["standard"])):
				return false
		"free":
			if (turn.get("free_used", []) as Array).has(id):
				return false
		_:
			if not bool(turn["standard"]):
				return false
	var t: Dictionary = use.get("target", {})
	match String(t.get("kind", "self")):
		"creature":
			if target == null:
				return false
			var types: Array = t.get("types", [])
			if not types.is_empty() and not types.has(target.creature_type):
				return false
			var range_ft := power_range_ft(c, p)
			var who := String(t.get("who", "enemy"))
			if who == "ally":
				return target.side == c.side and target.hp > -10 and (target == c or Grid.creature_distance_ft(c, target) <= maxi(range_ft, 5))
			if who == "enemy" and target.side == c.side:
				return false
			return target.hp > 0 and not bool(target.memory.get("disguised", false)) and Combat.can_see(c, target) \
				and Grid.creature_distance_ft(c, target) <= range_ft and has_line_of_sight(c, target)
		"area":
			match Powers.aim(p):
				"corner":
					if point.x < 0:
						return false
					var centre := Vector2(c.position) + Vector2(0.5, 0.5) * c.space_squares
					return Grid.distance_ft(c.position, point) <= power_range_ft(c, p) and clear_line(centre, Vector2(point) + Vector2(0.001, 0.001))
				"square":
					return point.x >= 0 and in_bounds(point) and not Grid.squares_of(c).has(point)
	return true


func cast(c: Creature, id: String, target: Creature = null, point: Vector2i = Vector2i(-1, -1)) -> bool:
	if not can_cast(c, id, target, point):
		return false
	var spell := power(id)
	var level := int(spell["level"])
	_spend_for(spell)
	_say("%s casts %s." % [c.name, String(spell["name"])])
	if String(spell.get("text", "")) != "":
		_say("   " + String(spell["text"]).replace("{user}", c.name))
	if is_threatened(c):
		# Casting defensively: Concentration DC 15 + spell level (Combat Casting +4).
		var skill: Dictionary = c.skills.get("concentration", {})
		var conc := int(skill.get("total", c.ability_mod("con"))) + (4 if c.has_feat("combat_casting") else 0)
		var roll := dice.d20()
		var ok := roll + conc >= 15 + level
		_say("   casting defensively: Concentration %d %+d = %d vs DC %d, %s" % [roll, conc, roll + conc, 15 + level, "success" if ok else "the spell is lost"])
		if not ok:
			Spellcasting.expend(c, id)
			return true
	Spellcasting.expend(c, id)
	events.append({"type": "spell", "who": c, "spell": id, "target": target, "point": point, "element": Powers.element(spell)})
	Powers.run(self, c, id, spell, target, point)
	var cost := Spellcasting.sanity_cost(db, id) if db.spells.has(id) else 0
	if cost > 0 and c.sanity != null:
		c.sanity.lose(cost, dice, int(c.saves["will"]))
		_say("   %s loses %d Sanity." % [c.name, cost])
	return true


## Uses a spell (by casting it) or one of the creature's own powers.
func use_power(c: Creature, id: String, target: Creature = null, point: Vector2i = Vector2i(-1, -1)) -> bool:
	if is_spell(id):
		return cast(c, id, target, point)
	if not can_use(c, id, target, point):
		return false
	var p := power(id)
	var use: Dictionary = p["use"]
	_spend_for(p)
	if String(use.get("action", "")) == "free":
		(turn["free_used"] as Array).append(id)
	if use.has("uses_per_day"):
		c.memory["used:" + id] = int(c.memory.get("used:" + id, 0)) + 1
	if use.has("recharge"):
		# Unusable for 1d4 rounds: with a 1 it is back next round.
		c.memory["ready:" + id] = round_num + dice.roll_expr(String(use["recharge"]))
	_say(String(p.get("text", "{user} uses %s." % String(p["name"]))).replace("{user}", c.name))
	events.append({"type": "power", "who": c, "power": id, "element": Powers.element(p)})
	if String(p.get("kind", "su")) == "sp" and is_threatened(c):
		_provoke_action(c, "using a spell-like ability")
		if c.hp <= 0:
			return true
	Powers.run(self, c, id, p, target, point)
	return true


func _spend_for(p: Dictionary) -> void:
	match String((p.get("use", {}) as Dictionary).get("action", "standard")):
		"full_round":
			_spend("full")
		"move":
			_spend("move")
		"free":
			pass
		_:
			_spend("standard")


## Squares a line from `c` toward `toward` covers, up to `length_ft`, stopping at walls.
func line_area(c: Creature, toward: Vector2i, length_ft: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var start := Vector2(c.position) + Vector2(0.5, 0.5) * c.space_squares
	var dir := (Vector2(toward) + Vector2(0.5, 0.5)) - start
	if dir.length() < 0.01:
		return out
	var own := Grid.squares_of(c)
	for sq in line_squares(start, start + dir.normalized() * (length_ft / 5.0)):
		if not in_bounds(sq) or blocked.has(sq):
			break
		if not own.has(sq):
			out.append(sq)
	return out


func _damage(source: Creature, t: Creature, amount: int, text: String) -> void:
	var before := t.hp
	t.hp -= amount
	_say("   %s takes %s." % [t.name, text])
	_after_damage(source, t, before, amount)


## Bookkeeping after `t` loses hit points to anything but a weapon attack.
func _after_damage(source: Creature, t: Creature, before: int, amount: int) -> void:
	events.append({"type": "damage", "who": t, "amount": amount, "source": source})
	if bool(t.memory.get("disguised", false)):
		_reveal(t)
	if amount > 0:
		_end_on_harm(t)
	if t.hp <= 0 and before > 0:
		_on_down(t)


# --- Monster abilities -----------------------------------------------------------------

## The hidden creature unfolds. Everyone who sees it makes a Sanity check.
func _reveal(c: Creature) -> void:
	if not bool(c.memory.get("disguised", false)):
		return
	c.memory["disguised"] = false
	_say(String(reveal.get("text", "%s reveals itself." % c.name)))
	events.append({"type": "reveal", "who": c})
	var loss := String(reveal.get("loss", "0/1d4"))
	for x in creatures:
		var h: Creature = x
		if h.side != "party" or h.hp < 0 or h.sanity == null:
			continue
		lose_sanity(h, loss, c)


## One Sanity episode for `h`: "1d4/2d6" is a Sanity check (lose the first on a
## success, the second on a failure); "1d6" is lost with no check. Temporary
## insanity in a fight is played as the "mad" condition: for 1d10+4 rounds the
## hero acts as if confused (Unearthed Arcana's short-term temporary insanity,
## simplified; see data/POWERS.md).
func lose_sanity(h: Creature, loss: String, source: Creature = null) -> Dictionary:
	if h.sanity == null:
		return {}
	var parts := loss.split("/")
	var r: Dictionary
	var line: String
	if parts.size() > 1:
		r = h.sanity.episode(loss, dice, h.save_total("will"))
		line = "   %s: Sanity check %s, loses %d (Sanity %d)." % [h.name, "passed" if bool(r["check_passed"]) else "failed", int(r["lost"]), h.sanity.current]
	else:
		r = h.sanity.lose(dice.roll_expr(loss), dice, h.save_total("will"))
		line = "   %s loses %d Sanity (Sanity %d)." % [h.name, int(r["lost"]), h.sanity.current]
	if bool(r["temporary"]):
		line += " Temporary insanity!"
	_say(line)
	events.append({"type": "sanity", "who": h, "lost": int(r["lost"]), "temporary": bool(r["temporary"])})
	if bool(r["temporary"]) and h.hp >= 0 and db.conditions.has("mad"):
		var fx: Dictionary = Powers.build_effect(db, source if source != null else h, "temporary_insanity", {"condition": "mad", "rounds": "1d10+4"}, 1, dice)
		h.add_effect(fx)
		_say("   %s is %s for %d rounds." % [h.name, String(fx["name"]).to_lower(), int(fx["rounds"])])
		events.append({"type": "effect", "who": h, "effect": "mad", "source": source})
	return r


# --- Tactics for creatures the player does not control --------------------------------

func run_ai_turn() -> void:
	var c := current()
	if c == null or outcome != "":
		return
	if c.hp < 0 or (c.side == "foes" and c.hp <= 0):
		end_turn()
		return
	if bool(c.memory.get("disguised", false)):
		_reveal(c)
	if c.memory.has("compelled"):
		_ai_compelled(c)
	elif c.cannot_act():
		pass
	elif c.is_panicked():
		_ai_flee(c)
	else:
		_ai_free_powers(c)
		if outcome != "" or current() != c or c.hp <= 0:
			pass
		elif c.side == "foes":
			if not _power_ids(c).is_empty():
				_ai_monster(c)
			elif c.ai == "ranged":
				_ai_ranged(c)
			else:
				_ai_melee(c)
		elif c.caster_level > 0:
			_ai_caster(c)
		else:
			_ai_melee(c)
	if outcome == "" and current() == c:
		end_turn()


## A confused creature told by its d% roll to attack someone (friend or foe): it
## attacks if it can, closes with the creature if it cannot, and babbles if it
## cannot do either.
func _ai_compelled(c: Creature) -> void:
	var t := creature_by_id(int(c.memory.get("compelled", 0)))
	c.remove_effect("confusion_turn")
	if t == null or not is_up(t) or c.cannot_attack():
		_say("%s babbles." % c.name)
		return
	if can_attack(c, t, false):
		attack(c, t, can_full_round(c), false)
		return
	if can_attack(c, t, true) and can_standard(c):
		attack(c, t, false, true)
		return
	var targets: Array = [t]
	var dest: Variant = _attack_square(c, targets, move_options(c))
	if dest != null:
		move_to(c, dest)
		if c.hp > 0 and current() == c and can_attack(c, t, false):
			attack(c, t, false, false)
		return
	_ai_advance(c, targets)


## Abilities that cost no action (a gibbering mouther's spittle): used first,
## once each per turn, when they are worth anything.
func _ai_free_powers(c: Creature) -> void:
	for id in c.special:
		var p := power(id)
		if Powers.is_aura(p) or String((p.get("use", {}) as Dictionary).get("action", "")) != "free":
			continue
		var u := best_use_of(c, id)
		if float(u.get("value", 0.0)) > 0.0:
			_do_use(c, u)
		if outcome != "" or current() != c or c.hp <= 0:
			return


## Enemies worth attacking: a party member fights its dominated friend only when
## no one else is in sight.
func _targets_for(c: Creature) -> Array:
	var all := visible_enemies(c)
	var real := all.filter(func(t: Creature) -> bool: return String(t.memory.get("true_side", "")) != c.side)
	return real if not real.is_empty() else all


func _pick_target(c: Creature, options: Array) -> Creature:
	var best: Creature = null
	var best_score := -INF
	for x in options:
		var t: Creature = x
		var score := -float(t.hp) / maxf(1.0, float(t.hp_max)) * 10.0 - t.ac() * 0.5
		for y in allies_of(c):
			if Grid.is_flanking(c, y, t):
				score += 6.0
		if score > best_score:
			best_score = score
			best = t
	return best


## Best square to move to and attack from: flanking, low AC, few attacks of opportunity.
func _attack_square(c: Creature, targets: Array, opts: Dictionary) -> Variant:
	var home := c.position
	var best: Variant = null
	var best_score := -INF
	var w := weapon_for(c, false)
	if w.is_empty():
		return null
	for key in opts:
		var pos: Vector2i = key
		c.position = pos
		var score := -INF
		for x in targets:
			var t: Creature = x
			if not weapon_reaches(c, t, w):
				continue
			var s := -float(int(opts[pos]["cost"])) / 5.0 - t.ac() * 0.3
			for y in allies_of(c):
				if Grid.is_flanking(c, y, t):
					s += 8.0
			score = maxf(score, s)
		c.position = home
		if score == -INF:
			continue
		score -= 4.0 * _aoo_risk(c, opts[pos])
		if score > best_score:
			best_score = score
			best = pos
	return best


## How many opponents would get an attack of opportunity along this move.
func _aoo_risk(c: Creature, opt: Dictionary) -> int:
	if bool(opt.get("step", false)):
		return 0
	var path: Array = opt["path"]
	var home := c.position
	var risky := {}
	var squares: Array[Vector2i] = [home]
	for p in path:
		squares.append(p)
	for i in squares.size() - 1:
		c.position = squares[i]
		for x in foes_of(c):
			var e: Creature = x
			if e.can_threaten and not bool(e.memory.get("disguised", false)) and Grid.threatens(e, c):
				risky[e] = true
	c.position = home
	return risky.size()


func _ai_melee(c: Creature) -> void:
	var targets := _targets_for(c)
	if targets.is_empty():
		return
	if c.side == "party" and c.has_feat("power_attack"):
		c.power_attack = mini(3, c.bab)
	var in_reach := targets.filter(func(t: Creature) -> bool: return can_attack(c, t, false))
	if not in_reach.is_empty():
		attack(c, _pick_target(c, in_reach), can_full_round(c), false)
		return
	var opts := move_options(c)
	var dest: Variant = _attack_square(c, targets, opts)
	if dest != null:
		move_to(c, dest)
		if c.hp > 0 and current() == c:
			var now := targets.filter(func(t: Creature) -> bool: return can_attack(c, t, false))
			if not now.is_empty():
				attack(c, _pick_target(c, now), can_full_round(c), false)
		return
	_ai_advance(c, targets)


func _ai_ranged(c: Creature) -> void:
	var targets := _targets_for(c)
	if targets.is_empty():
		return
	var adjacent := targets.filter(func(t: Creature) -> bool: return can_attack(c, t, false))
	if not adjacent.is_empty():
		attack(c, _pick_target(c, adjacent), can_full_round(c), false)
		return
	if not bool(c.memory.get("loaded", true)):
		reload(c)
	var shots := targets.filter(func(t: Creature) -> bool: return can_attack(c, t, true))
	if not shots.is_empty() and can_standard(c):
		attack(c, _pick_target(c, shots), false, true)
		if c.hp > 0 and bool(turn["move"]):
			reload(c)
		return
	_ai_advance(c, targets)


## Spends move actions closing on the nearest target.
func _ai_advance(c: Creature, targets: Array) -> void:
	for _i in 2:
		if c.hp <= 0 or current() != c or not (bool(turn["move"]) or bool(turn["standard"])) or bool(turn["stepped"]):
			return
		var opts := move_options(c)
		var best: Variant = null
		var best_d := float(Grid.creature_distance_ft(c, _nearest(c, targets))) * 2.0
		for key in opts:
			if bool(opts[key].get("step", false)):
				continue
			var pos: Vector2i = key
			var home := c.position
			c.position = pos
			var d := float(Grid.creature_distance_ft(c, _nearest(c, targets))) * 2.0 + float(int(opts[key]["cost"])) * 0.1
			c.position = home
			if d < best_d:
				best_d = d
				best = pos
		if best == null:
			return
		move_to(c, best)


func _nearest(c: Creature, targets: Array) -> Creature:
	var best: Creature = targets[0]
	for x in targets:
		var t: Creature = x
		if Grid.creature_distance_ft(c, t) < Grid.creature_distance_ft(c, best):
			best = t
	return best


## Panicked: flee at top speed from the source of fear; no attacks.
func _ai_flee(c: Creature) -> void:
	var fx: Dictionary = {}
	for e in c.effects:
		if bool((e as Dictionary).get("flee", false)):
			fx = e
	var from: Vector2i = fx.get("from", c.position)
	_say("%s flees in panic." % c.name)
	for _i in 2:
		if c.hp <= 0 or current() != c or bool(turn["stepped"]) or not (bool(turn["move"]) or bool(turn["standard"])):
			return
		var opts := move_options(c)
		var best: Variant = null
		var best_d := Grid.distance_squares(c.position, from)
		for key in opts:
			if bool(opts[key].get("step", false)):
				continue
			var d := Grid.distance_squares(key, from)
			if d > best_d:
				best_d = d
				best = key
		if best == null:
			return
		move_to(c, best)


# --- Choosing powers (any creature with spells or abilities) ----------------------------

## Spells `c` has prepared and abilities it has that the engine can run.
func _power_ids(c: Creature) -> Array[String]:
	var out: Array[String] = []
	var keys := c.prepared.keys()
	keys.sort()
	for k in keys:
		for v in (c.prepared[k] as Array):
			var id := String(v)
			if not out.has(id) and usable(id):
				out.append(id)
	for id in c.special:
		if out.has(id) or not usable(id):
			continue
		var p := power(id)
		if Powers.is_aura(p) or String((p["use"] as Dictionary).get("action", "")) == "free":
			continue  # auras work on their own; free abilities go first (_ai_free_powers)
		out.append(id)
	return out


## Creatures and points worth trying a power on: [{"target", "point"}].
func _use_options(c: Creature, id: String) -> Array[Dictionary]:
	var p := power(id)
	var out: Array[Dictionary] = []
	var none := Vector2i(-1, -1)
	match Powers.target_kind(p):
		"creature":
			var t: Dictionary = (p["use"] as Dictionary).get("target", {})
			var pool: Array = visible_enemies(c)
			if String(t.get("who", "enemy")) == "ally":
				pool = [c]
				pool.append_array(allies_of(c))
			for x in pool:
				out.append({"target": x, "point": none})
		"area":
			match Powers.aim(p):
				"square":
					for x in visible_enemies(c):
						for sq in Grid.squares_of(x as Creature):
							out.append({"target": null, "point": sq})
				"corner":
					var area: Dictionary = (p["use"] as Dictionary).get("area", {})
					var r := int(area.get("radius_ft", 20)) / 5 + 1
					var seen := {}
					for x in visible_enemies(c):
						var f: Creature = x
						for dy in range(-r, r + f.space_squares + 1):
							for dx in range(-r, r + f.space_squares + 1):
								var pt := f.position + Vector2i(dx, dy)
								if pt.x < 0 or pt.y < 0 or pt.x > cols or pt.y > rows or seen.has(pt):
									continue
								seen[pt] = true
								out.append({"target": null, "point": pt})
				_:
					out.append({"target": null, "point": none})
		_:
			out.append({"target": null, "point": none})
	return out


## The most valuable use of `c`'s powers from where it stands, scored by what each
## would do (Powers.estimate): {"id", "target", "point", "value"}, or {} when nothing
## is worth its cost. With `self_area_only`, only areas centred on `c` count.
func _best_use(c: Creature, self_area_only: bool = false) -> Dictionary:
	var best := {}
	for id in _power_ids(c):
		var p := power(id)
		if self_area_only and not (Powers.target_kind(p) == "area" and Powers.aim(p) == "self"):
			continue
		var u := best_use_of(c, id)
		if float(u.get("value", 0.0)) > float(best.get("value", 0.0)):
			best = u
	return best


## The best target or point for one power: {"id", "target", "point", "value"}, or {}.
func best_use_of(c: Creature, id: String) -> Dictionary:
	var p := power(id)
	var best := {}
	var best_v := 0.0
	for o in _use_options(c, id):
		var t: Creature = o["target"]
		var pt: Vector2i = o["point"]
		var ok := can_cast(c, id, t, pt) if is_spell(id) else can_use(c, id, t, pt)
		if not ok:
			continue
		var v := Powers.estimate(self, c, id, p, t, pt)
		if v > best_v:
			best_v = v
			best = {"id": id, "target": t, "point": pt, "value": v}
	return best


## Where to aim the area power `id` for the most good, or null (for hints and the tour).
func best_aim(c: Creature, id: String) -> Variant:
	var u := best_use_of(c, id)
	return null if u.is_empty() else u["point"]


func _do_use(c: Creature, u: Dictionary) -> void:
	var t: Creature = u["target"]
	var pt: Vector2i = u["point"]
	use_power(c, String(u["id"]), t, pt)


## Expected damage of attacking `t` now (all attacks of a full attack when `full`).
func _attack_value(c: Creature, t: Creature, full: bool) -> float:
	var total := 0.0
	var seq := attack_sequence(c, false)
	for i in seq.size():
		if i > 0 and not full:
			break
		var w: Dictionary = seq[i]["weapon"]
		var opts: Dictionary = seq[i]["opts"]
		var p := clampf((21.0 + c.attack_bonus(w, opts) - t.ac()) / 20.0, 0.05, 0.95)
		total += p * (Powers.average(c.damage_dice(w)) + c.damage_bonus(w, opts))
	return total


## Heroes who cast: the best-scoring spell each turn. Nothing worth casting means
## they hold back rather than wade into melee, until the slots run out.
func _ai_caster(c: Creature) -> void:
	if visible_enemies(c).is_empty():
		return
	var u := _best_use(c)
	if not u.is_empty():
		_do_use(c, u)
		return
	# Nothing worth casting: strike a foe in reach or in range, and once the slots
	# are gone (or it is blind and cannot aim a spell) close in with the weapon it
	# carries. A caster never stands idle while something is hitting it.
	var targets := _targets_for(c)
	var ready := targets.filter(func(t: Creature) -> bool: return can_attack(c, t, false) or can_attack(c, t, true))
	if not ready.is_empty() or not _has_spells_left(c) or c.is_blind():
		_ai_ranged(c)


func _has_spells_left(c: Creature) -> bool:
	for lvl in c.prepared:
		if String(lvl) != "0" and not (c.prepared[lvl] as Array).is_empty():
			return true
	return false


## Monsters with abilities: weigh each ability (here, or after moving for one
## centred on itself) against attacking, and do the best.
func _ai_monster(c: Creature) -> void:
	var targets := _targets_for(c)
	if targets.is_empty():
		return
	var here := _best_use(c)
	var here_v := float(here.get("value", 0.0))
	if here_v <= 0.0 and c.ai == "ranged" and not weapon_for(c, true).is_empty():
		_ai_ranged(c)
		return
	var in_reach := targets.filter(func(t: Creature) -> bool: return can_attack(c, t, false))
	if not in_reach.is_empty():
		var t := _pick_target(c, in_reach)
		var full := can_full_round(c)
		if here_v > _attack_value(c, t, full):
			_do_use(c, here)
		else:
			attack(c, t, full, false)
		return
	var moved := _best_move_then_use(c)
	var move_v := float(moved.get("value", 0.0))
	if here_v > 0.0 and here_v >= move_v:
		_do_use(c, here)
		if c.hp > 0 and Powers.target_kind(power(String(here["id"]))) == "self":
			_approach_out_of_reach(c, targets)
		return
	if move_v > 0.0:
		var sq: Vector2i = moved["square"]
		move_to(c, sq)
		if c.hp > 0 and current() == c:
			_do_use(c, moved)
		return
	var opts := move_options(c)
	var dest: Variant = _attack_square(c, targets, opts)
	if dest != null:
		move_to(c, dest)
		var now := targets.filter(func(t: Creature) -> bool: return can_attack(c, t, false))
		if c.hp > 0 and not now.is_empty():
			attack(c, _pick_target(c, now), false, false)
		return
	_ai_advance(c, targets)


## Best square to move to (one move action) and then use a power centred on itself.
func _best_move_then_use(c: Creature) -> Dictionary:
	if not bool(turn["move"]) or not bool(turn["standard"]):
		return {}
	var any := false
	for id in _power_ids(c):
		var p := power(id)
		if Powers.target_kind(p) == "area" and Powers.aim(p) == "self":
			any = true
	if not any:
		return {}
	var opts := move_options(c)
	var home := c.position
	var best := {}
	var best_v := 0.0
	for key in opts:
		c.position = key
		var u := _best_use(c, true)
		c.position = home
		if float(u.get("value", 0.0)) > best_v:
			best_v = float(u["value"])
			best = u
			best["square"] = key
	return best


## After a defensive ability: drift closer but stay out of reach (closer than
## needed only to attack). From the cloaker's tactics: weaken first, then close in.
func _approach_out_of_reach(c: Creature, targets: Array) -> void:
	if current() != c or not (bool(turn["move"]) or bool(turn["standard"])):
		return
	var opts := move_options(c)
	var home := c.position
	var close: Variant = null
	var close_d := INF
	for key in opts:
		if bool(opts[key].get("step", false)):
			continue
		c.position = key
		var d := float(Grid.creature_distance_ft(c, _nearest(c, targets)))
		c.position = home
		if d > 15.0 and d < close_d:
			close_d = d
			close = key
	if close != null:
		move_to(c, close)


# --- Log ------------------------------------------------------------------------------

func _say(text: String) -> void:
	lines.append(text)


func _log_attack(r: Dictionary, opts: Dictionary) -> void:
	var tags: Array[String] = []
	if bool(r.get("flanked", false)):
		tags.append("flanking")
	if bool(r.get("unseen_attacker", false)):
		tags.append("unseen +2")
	if bool(opts.get("cover", false)):
		tags.append("cover")
	if bool(r.get("into_melee", false)):
		tags.append("into melee -4")
	var head := "   %s vs %s (%s): " % [r["attacker"], r["target"], r["weapon"]]
	if bool(r.get("image", false)):
		_say(head + "strikes at a mirror image, %d vs AC %d, %s (%d left)." % [int(r["total"]), int(r["ac"]),
			"it vanishes" if bool(r["image_popped"]) else "miss", int(r["images_left"])])
		return
	var s := head + "%d %+d = %d vs AC %d" % [int(r["roll"]), int(r["bonus"]), int(r["total"]), int(r["ac"])]
	if not tags.is_empty():
		s += " [%s]" % ", ".join(PackedStringArray(tags))
	if bool(r.get("concealed_miss", false)):
		s += ", hit but lost in concealment (d%% %d)" % int(r["miss_chance_roll"])
	elif not bool(r["hit"]):
		s += ", miss"
	else:
		s += ", %s%d damage" % ["CRITICAL, " if bool(r["crit"]) else "", int(r["damage"])]
		if int(r["sneak_damage"]) > 0:
			s += " (sneak attack %dd6 = %d)" % [int(r["sneak_dice"]), int(r["sneak_damage"])]
		if int(r.get("dr_prevented", 0)) > 0:
			s += ", damage reduction stops %d" % int(r["dr_prevented"])
	if bool(r.get("invisibility_ended", false)):
		s += "; invisibility ends"
	_say(s + ".")


# --- Wards: the chapter's optional objective (data/omens.json) ---------------

func enable_wards(def: Dictionary) -> void:
	ward_def = def
	wards.clear()
	for at in def.get("at", []):
		wards.append(Vector2i(int(at[0]), int(at[1])))


func wards_enabled() -> bool:
	return not ward_def.is_empty()


## The lit ward within one square of a hero, or (-1, -1).
func ward_near(c: Creature) -> Vector2i:
	if c != null and c.side == "party" and c.hp > 0:
		for ward in wards:
			if Grid.distance_squares(c.position, ward) <= 1:
				return ward
	return Vector2i(-1, -1)


func can_silence(c: Creature) -> bool:
	return wards_enabled() and c != null and ward_near(c).x >= 0 and can_standard(c) and not c.is_panicked() and not c.cannot_act()


## Puts out the ward beside a hero: a standard action.
func silence_ward(c: Creature) -> bool:
	if not can_silence(c):
		return false
	wards.erase(ward_near(c))
	_spend("standard")
	_say("%s silences a %s. %d left." % [c.name, String(ward_def["name"]), wards.size()])
	return true


## Each lit ward curses its own half of the marked rows.
func ward_danger(sq: Vector2i) -> bool:
	if not wards_enabled():
		return false
	var span: Array = ward_def["rows"]
	if sq.y < int(span[0]) or sq.y > int(span[1]):
		return false
	for ward in wards:
		if (sq.x < cols / 2.0) == (ward.x < cols / 2.0):
			return true
	return false


## A warning on rounds 2, 5, 8...; the curse on the round after.
func _ward_pulse() -> void:
	if wards.is_empty():
		return
	if round_num % 3 == 2:
		_say(String(ward_def["warn"]))
	elif round_num % 3 == 0:
		_say("%s Heroes on the marked ground: %s for their next turn." % [String(ward_def["flare"]), String(ward_def["hint"])])
		for c in creatures:
			if c.side == "party" and c.hp > 0 and ward_danger(c.position):
				c.add_effect(Omens.timed(c, "ward_curse", String(ward_def["curse"]), ward_def["effect"], 1))
				_say("%s: %s." % [c.name, String(ward_def["curse"])])
