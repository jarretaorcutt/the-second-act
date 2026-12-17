# Powers: how spells and abilities are written as data

Every spell, and every monster ability that does something on its own (a moan, a
breath weapon, a paralyzing bite), is a **power**. A power is a data record. The
engine (`rules/powers.gd`) runs any record written in this vocabulary, and the AI
scores it by what it does. Adding a power is data entry plus a test: no new code,
unless the power needs a building block that does not exist yet. When it does,
add the block here, in `rules/powers.gd`, and in a test, once; every later power
can use it.

Spells live in `spells.json` under `spells`; other powers live in `powers.json`,
and so do spells from other class lists (the herald's cleric spells, `kind:
"spell"` with a `level`). A conditions table (`conditions.json`) says what each
condition does.

## A worked example

```json
"fireball": {
  "name": "Fireball", "level": 3, "school": "evocation", "descriptors": ["fire"],
  "range": "long", "area": "20-ft-radius spread", "save": "Reflex half", "sr": true,
  "source": "SRD 3.5, Spells, Fireball",
  "use": {
    "range": "long",
    "target": {"kind": "area", "aim": "corner"},
    "area": {"shape": "spread", "radius_ft": 20},
    "steps": [
      {"do": "damage", "dice": {"die": 6, "per_level": 1, "max": 10}, "type": "fire", "save": "ref_half"}
    ]
  },
  "rulings": ["One damage roll for everyone in the area; each creature saves separately."]
}
```

The header fields (`range`, `area`, `save`, `duration` as text) are the SRD's own
lines, kept for display and for checking against the source. The `use` block is
what the engine runs. If the two ever disagree, the record is wrong: fix it and
add a test.

## Record fields

| Field | Meaning |
|---|---|
| `source` | Where the rules come from, precise enough to check: "SRD 3.5, Spells, Fireball". |
| `rulings` | The reading we chose wherever the wording needs a judgment call, and why. One sentence each. This is where "what does this word mean" arguments get settled and stay settled. |
| `kind` | `spell` (default in spells.json), `sp` (spell-like), `su` (supernatural), `ex` (extraordinary). Spells and spell-like abilities provoke attacks of opportunity when used in a threatened square (casters cast defensively instead); `su` and `ex` do not. A `spell` in powers.json needs its `level` (and says its `list`); it is cast from a prepared slot like any spell. |
| `descriptors` | `mind-affecting` makes undead, constructs, oozes, vermin and plants immune. |
| `summary` | One plain line for the player: what it does, in game terms. |
| `use` | The mechanics, below. A record without `use` is listed but cannot be used in a fight yet. |
| `text` | Optional log line when the power is used. `{user}` becomes the user's name. |

## The `use` block

| Field | Values |
|---|---|
| `action` | `standard` (default), `full_round`, `move`, `free`. |
| `range` | `personal`, `touch`, `close`, `medium`, `long`, or a number of feet such as `"120 ft"`. Close, medium and long grow with caster level (spells.json `ranges`). |
| `target` | Who or where, below. |
| `area` | For area powers: `shape` plus size, below. |
| `steps` | What happens, in order, to each creature affected. |
| `dc` | Fixed save DC for monster powers (`15`). Spells leave it out: 10 + spell level + the caster's casting-ability modifier (+ the caster's `dc_bonus`, a Madness cleric's Insanity). |
| `trigger` | `aura`: never chosen as an action; it reaches each creature in its area as that creature's turn starts (stench, gibbering). Needs an area with `aim: self`. With `action: free` the owner must be able to act (a free action it takes every round); otherwise it works whatever the owner is doing. A hidden owner's aura waits for the reveal. |
| `uses_per_day` | How often it can be used (enslave: 3). A fight is less than a day. |
| `recharge` | Dice of rounds before it can be used again (`"1d4"`: with a 1 it is back next round). |
| `level_from` | What "per level" counts: `caster_level` (default), `hit_dice`, or a fixed number. |
| `element` | Optional: how it looks and (later) sounds, such as `fire`, `cold`, `electricity`, `acid`, `force`, `mind`, `shadow`. Defaults to the first damage type, else `arcane`. |

### `target`

| `kind` | Meaning |
|---|---|
| `self` | The user only. |
| `creature` | One creature. `who`: `enemy`, `ally` (yourself or an ally) or `any`. `types`: only these creature types (hold person: `["humanoid"]`). Touch range means adjacent. |
| `allies` | The user plus allies within `within_ft`, up to `count` creatures (haste). |
| `area` | Everyone in an area. `aim`: `corner` (a grid intersection: bursts, spreads, cylinders), `square` (a direction from the user: cones, lines) or `self` (centred on the user: a moan). `affects`: `all` (default, allies included), `others` (not the user), `enemies`. `exclude_same_kind`: creatures of the user's own kind are unaffected. |

Target options: `sight: true` affects only creatures that can see (not the blinded;
for areas centred on the user, only those who can see the user: the Yellow Sign).
`hd_budget` (a scaled value such as `"2d4+10"`) caps the Hit Dice affected: fewest
Hit Dice first, nearest the point of origin among equals; Hit Dice left over that
cannot cover the next creature are wasted (hypnotic pattern).

### `area`

| `shape` | Size | On the grid |
|---|---|---|
| `burst`, `spread`, `cylinder` | `radius_ft` | Squares whose centre is within the radius of a grid intersection (spreads do not yet flow around corners). |
| `cone` | `length_ft` | Quarter circle from the user's corner toward the aimed square. |
| `line` | `length_ft` | Every square the line from the user's centre toward the aimed square passes through, stopping at walls. |
| (with `aim: self`) | `radius_ft` | Creatures whose nearest square is within the radius of the user's. |

### Steps

Every step can carry `save`, a string `<kind>_<result>`: kind `fort`, `ref` or `will`;
result `half` (damage halved, rounded down), `negates`, or `none` (no save). Evasion
and improved evasion apply to `ref_half` automatically.

| `do` | Fields | Does |
|---|---|---|
| `touch_attack` | `touch`: `ranged` or `melee`; `count` (rays); `dice`; `type`; `bonus` | An attack roll against touch AC for each `count`, all at the chosen target. A hit deals the damage; a critical hit doubles it. Concealment, mirror images and cover apply. A monster's own touch attack gives its `bonus` (spittle: +4); otherwise the user's base attack bonus and Strength (melee) or Dexterity (ranged) count. `dice: "0"` is a touch that only delivers what follows (touch of madness). |
| `damage` | `dice`; `type`; `instances` (separate rolls added together, such as missiles) and `instance_name` for the log; `save` | Area powers roll once and every creature saves separately. Two damage steps make a mixed power (ice storm: bludgeoning, then cold). |
| `effect` | `id`, `name`, `mods`, `rounds`, `save`; or `condition` instead of `mods` | Puts a lasting effect on the creature. `mods` uses the effect keys below. `condition` looks the effect up in conditions.json. |
| `sanity` | `loss` | A Sanity episode for each hero affected (creatures without Sanity are untouched): `"1d4/2d6"` is a Sanity check, losing the first on a success and the second on a failure; a bare `"1d6"` is lost with no check. A single loss of half the hero's Wisdom or more calls for the temporary-insanity Will save (house rules, DC 15); failing it puts the `mad` condition on the hero for 1d10+4 rounds. |

Step options that work with any step:

| Option | Meaning |
|---|---|
| `immune_on_save` | A creature that saves cannot be affected by this user's power again (24 hours; for the length of a fight that means for good). |
| `repeat_save` | The subject makes a new save at the start of each of its turns; success ends the effect. The attempt is its whole turn (hold person), unless `repeat_free` (dominate: the save costs nothing). `repeat_bonus` adds to that save (+2 for a dominated creature made to act against its nature). |
| `if` | `hit`: only creatures an earlier `touch_attack` in this use hit (spittle's blindness). `failed`: only creatures that failed an earlier step's save (the Second Act's Sanity loss). |
| `living_only` | Undead and constructs are immune (stench, corporeal instability, enslave). |
| `skip_if` | Skip creatures that already have this effect id (a panicked creature is not panicked again). |
| `immune_races` | Races this step does not affect (ghoul paralysis: `["elf"]`). |
| `harmful` | Marks an effect with `mods` as a debuff, so the AI aims it at enemies. Conditions are always harmful. |

### Effect keys (`mods`, and what conditions are made of)

| Key | Meaning |
|---|---|
| `ac` | `{part: bonus}` with parts `armor`, `shield`, `natural`, `deflection`, `dodge`. Same-type bonuses do not stack, except dodge. |
| `attack`, `damage` | Bonus on attack rolls, damage rolls. |
| `saves` | `{fort, ref, will or all: bonus}`. |
| `speed_bonus` | Feet added to speed (at most doubling it). |
| `extra_attack` | One extra attack at full bonus in a full attack (haste). |
| `miss_chance` | Concealment percent against attacks on this creature. |
| `invisible`, `ends_on_attack` | Invisibility, and whether attacking ends it. |
| `see_invisible` | Sees invisible creatures. |
| `images` | Mirror images that soak attacks. A number, or a scaled value. |
| `dr`, `dr_bypass`, `absorb` | Damage reduction, what bypasses it, and how much it stops before it ends. |
| `blocks_spells` | Spell ids this effect stops outright (shield against magic missile). |
| `flee` | Must run from the source of the effect; no attacks (panicked). |
| `no_actions` | Takes no actions on its turn. |
| `helpless` | Treated as Dexterity 0 (−5 to AC, no Dex or dodge bonus); melee attacks against it get +4. |
| `blind` | Cannot see: every opponent has total concealment (50% miss chance) against it, attackers it cannot see get +2 and it loses its Dexterity bonus to AC, half speed, no attacks of opportunity, cannot target creatures with powers. It still knows where visible enemies are. |
| `confused` | Rolls d% as its turn starts (SRD, confusion): 01–10 attack the one who confused it, 11–20 act normally, 21–50 babble, 51–70 flee from it, 71–100 attack the nearest creature, friend or foe. A creature that attacked it last round is attacked back, with no roll. If it cannot do what the roll says, it babbles. A compelled turn is played by the AI even for a hero; no attacks of opportunity while confused. |
| `dominated` | Changes sides to the one who dominated it, until the effect ends: a save, its master falling, or its own fall. Counts for neither side when the battle checks for victory or defeat. |
| `no_attacks`, `no_spells` | Cannot attack (or make attacks of opportunity); cannot cast spells or use spell-like abilities. |
| `speed_max`, `speed_quarter` | Speed at most this many feet; a quarter of normal speed (whole squares). |
| `ability` | `{ability: change}` to ability scores (corporeal instability: `{"dex": -4}`); saves and AC follow. |
| `items_useless` | Armor, shield and deflection (ring) bonuses to AC are lost. |
| `drain` | `{ability: points}` drained at the start of each of its turns (corporeal instability: 1 Wisdom). Drain lowers saves that use the ability. |
| `recover_check` | `{ability, dc, regain_rounds}`: at the start of each turn it spends its standard action on this ability check; success ends the effect for `regain_rounds`, after which it returns (corporeal instability: Charisma DC 15, 1 minute). |
| `ends_on_harm` | Ends when the creature is attacked or hurt (fascinated). |

### Numbers that grow: scaled values

Anywhere a number is expected (dice counts, durations, how many creatures, how many
rays), a **scaled value** can be used:

| Form | Value at level L | Example |
|---|---|---|
| `5` | 5 | |
| `"1d4+1"` | rolled | |
| `{"per_level": k, "max": m}` | k × L, at most m | fireball dice: 1 per level, max 10 |
| `{"base": b, "every": n, "after": a, "max": m}` | b, plus 1 for every n levels above a, at most m | magic missile: 1, +1 per 2 levels above 1st, max 5 |
| `{"dice": "1d4", "every": 3, "after": 0, "max": 8}` | rolled, plus 1 per 3 levels, at most m | mirror image |

`dice` in a damage step is either an expression (`"1d4+1"`) or a scaled number of
dice: `{"die": 6, "per_level": 1, "max": 10}`.

Durations are scaled values in **rounds**: 1 minute = 10 rounds, 10 minutes = 100,
1 hour = 600. "1 min/level" is `{"per_level": 10}`; "1d6+4 minutes" is
`{"dice": "1d6", "base": 4, "times": 10}` (`times` multiplies the total). Permanent
effects and those that last until cured use `14400` (a day), logged as "until
cured". A duration counts down on the user's initiative count, so a 1-round effect
lasts until just before the user's next turn, as the SRD defines a round. It keeps
counting if the user falls.

## Conditions (`conditions.json`)

Each condition is a name and a set of effect keys, plus an `ai_weight` that tells
the AI how much it hurts (a rough number of hit points' worth per round), a
player-facing `summary`, and `not_modeled` for what the engine leaves out.
Example: `"paralyzed": {"name": "Paralyzed", "no_actions": true, "helpless": true, "ai_weight": 30}`.

| Condition | Made of | Simplifications |
|---|---|---|
| paralyzed | `no_actions`, `helpless` | No coup de grace. |
| panicked | `flee`, saves −2 | Keeps its gear; no cowering. |
| blinded | `blind` | The SRD's −2 AC is played as the +2 that an attacker it cannot see gets (the same number). |
| confused | `confused` | No attacks of opportunity at all, not even on the creature it is devoted to attacking. |
| mad | `confused` | Unearthed Arcana's short-term temporary insanity (1d10+4 rounds); every result of its table is played as the confusion roll. |
| dazed, halted | `no_actions` | Halted is command's "halt". |
| fascinated | `no_actions`, `ends_on_harm` | Any attack breaks it; a potential threat's new save and an ally shaking it free are not modeled. |
| sickened, shaken | `attack`, (`damage`), `saves` −2 | Skill and ability checks are not modeled. |
| dominated | `dominated` | The master's only order is to fight. |
| corporeal_instability | see the chaos beast below | |

Monster data read when a monster joins a battle (`Creature.apply_monster_data`):
`hd` (Hit Dice, for `hd_budget` and `level_from: hit_dice`), `bab` (for touch
spells), `caster_level` (for spell-like ranges), `dr` (`{"amount": 5, "bypass":
"bludgeoning"}`: a weapon gets through if its material or one of its damage
`types` matches, or it is magic against `/magic`; energy damage ignores it), and
`spellcasting` (`caster_level`, `ability`, `dc_bonus`, `concentration`, `prepared`).

## Monster attacks with riders

A monster attack in monsters.json can carry `on_hit`, a list of steps applied to
whatever it hits and damages, with `dc` for their save. The ghoul's bite:

```json
"on_hit": [{"do": "effect", "condition": "paralyzed", "rounds": "1d4+1", "save": "fort_negates", "immune_races": ["elf"]}],
"dc": 12
```

Riders can also be `sanity` steps (the King's tatters: `{"do": "sanity", "loss":
"0/1d3"}`). Multiple identical natural attacks are repeated entries; all but the
first are `full_attack_only`.

## The campaign's monster powers, and what each leaves out

| Power | Who | Built as | Simplified or not built |
|---|---|---|---|
| Paralysis | ghoul (DC 12, elves immune), ghast (DC 15) | `on_hit` rider on the bite and both claws | Ghoul fever (a disease that takes a day). |
| Stench | ghast | aura, 10 ft, living creatures, Fort DC 15 or sickened 1d6+4 minutes, `immune_on_save` | Poison immunity or resistance; delay/neutralize poison. |
| Gibbering | gibbering mouther | aura, free action, 60 ft, all but mouthers, Will DC 13 or confused 1d2 rounds, `immune_on_save` | Spread does not flow around corners; deafness not modeled. |
| Spittle | gibbering mouther | free action once a turn, used before anything else: ranged touch +4, 1d4 acid, `if: hit` Fort DC 18 or blinded 1d4 rounds | Eyeless immunity (no eyeless heroes). Improved grab, blood drain, engulf, ground manipulation are not built. |
| Corporeal instability | chaos beast | `on_hit` rider: Fort DC 15 (living) or the corporeal_instability condition until cured | The victim cannot attack at all: its standard action always goes to the Charisma check, which the engine makes for it, so "attacks blindly, friend or foe" never comes up. Turning into a chaos beast at Wisdom 0, and the cures, are not modeled. |
| Enslave | aboleth | 3/day, 30 ft, living, Will DC 17 or `dominated` until cured; `repeat_save` free at +2 | Being ordered to fight its friends is "against its nature", so the slave saves at +2 at the start of each of its turns (the SRD otherwise allows one save a day). Broken when the aboleth falls. Protection from evil is not run in fights yet. |
| Hypnotic pattern | aboleth (at will, CL 16) | 10-ft spread, `hd_budget` 2d4+10, `sight`, Will DC 15 or fascinated 3 rounds | Concentration + 2 rounds is 3 rounds with no concentration. The other psionics (illusory wall, mirage arcana, persistent and programmed image, project image, veil), slime and mucus cloud (underwater only) are not built. |
| Command, doom, hold person, touch of madness, blindness/deafness | herald | cleric spells in powers.json | Command is always "halt"; blindness/deafness is always blindness; random action, rage and silence are prepared but not run. |
| Tatters | the King in Yellow | `sanity` rider, 0/1d3 per hit | |
| The Yellow Sign | the King in Yellow | area centred on him, 60 ft, enemies who can see him, recharge 1d4: Sanity 1/1d6, then Will DC 21 or dazed 1 round | |
| The Second Act | the King in Yellow | 1/day, 60 ft, enemies: Will DC 21 or confused 1d4+1 rounds; `if: failed` 1d6 Sanity | |

## How the AI chooses

The AI never looks at a power's name. For each power and each target or aiming point
it estimates the outcome in hit points: expected damage after hit chance, saves and
evasion (capped at what the target has left, plus a bonus for a likely kill); a
condition's `ai_weight` times its rounds times the chance the save fails; a buff's
effect keys priced per round. Harm to its own side counts against a power, and any
damage to an ally rules it out. Spells subtract the value of the slot they spend.
Monsters compare their best power with attacking; casters cast their best spell.
A `sanity` step is worth the Sanity it should cost plus the chance of temporary
insanity times the `mad` condition's weight. Free-action powers are used first,
once a turn, when they are worth anything; auras are never chosen. A monster with
`ai: "ranged"` shoots when no power is worth using. The party holds back from a
dominated friend: damage to one counts a quarter, and melee picks it only when no
real enemy is in sight. A hero caster with nothing worth casting uses its weapon on
a foe in reach or range, and closes in once its slots are gone or it is blind.

## Adding a spell or ability

1. Write the record: `use`, `source`, and `rulings` for every judgment call.
   Look at a spell built the same way for reference (a ray: scorching ray; an area
   with a save: fireball; a condition with a repeat save: hold person).
2. Run the tests. `test_every_record_follows_the_schema` checks every record against
   this document (`Powers.validate`) and names any field it does not recognise.
3. Add a test with forced dice that plays the power once and checks the numbers
   against the SRD text (see `tests/test_powers.gd`).

If the power needs something this page does not describe, that is a new building
block: engineering, plus a line here.

## Not built yet

These blocks are not in the engine yet; spells that need them have no `use` block:
healing, summoning, walls and other persistent areas, terrain effects (web, grease,
black tentacles), movement (fly, dimension door, teleport), dispelling, divination
and other spells that only matter outside a fight, spell resistance, coup de grace
against helpless creatures, spreads that flow around corners, illusions (figments
and glamers), grappling (improved grab, engulf, blood drain), swimming and
underwater effects, and ability drain reaching 0.
