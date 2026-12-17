# Effects and sound

The look and sound of a fight are data, like the rules. No art or audio files:
sounds are synthesized from recipes in `sounds.json`, and effects are particles,
sprites and lights drawn from presets in `fx.json`, all snapped to the palette by
the post-process.

Nothing is keyed to a spell's or monster's **name**. A fight's events say what
happened (an element, an area shape, a weapon kind, a damage type, effect keys)
and `fx.json` says how each of those looks and sounds. So a new spell or monster
built from parts that already exist looks and sounds right with no work at all.

```
Battle events ──► FxPlan.plan(event) ──► steps ──► house.gd plays them (Fx nodes + SoundBank)
   (rules)        (scenes/encounter/fx_plan.gd,      (scenes/encounter/fx.gd, audio/sound_bank.gd)
                   reads fx.json; pure, tested)
```

## Adding a spell or monster

| You add | Its look and sound come from | Work needed |
|---|---|---|
| A spell of an existing element and shape (a new cold cone) | `elements.cold` + `shapes.cone` | none |
| A ray spell (`touch_attack`, ranged) | `elements.<el>`: beam colour, `travel` sound | none |
| A spell with a new element (say `negative`) | nothing yet | add `elements.negative` (the validator and `test_fx` fail until you do) |
| A monster with bite, claw, tentacle, tail or slam attacks | `weapons.natural.<first word of the attack name>` | none |
| A monster with a new natural attack (`sting`) | falls back to `weapons.natural.default` | add `"sting": "<cue>"` to `weapons.natural`, and a recipe if it needs its own sound |
| A creature type with its own blood (`construct`) | `blood.default` | add `"construct": "<palette colour>"` |
| A condition or buff with a new effect key | no aura | add an `auras` entry for the key, if it should show on the token |

Then check it: run the tests (`test_fx` validates every name in `fx.json`
against the palette, the particle presets and `sounds.json`), and look at it:

```
Godot_v4.8-stable_win64.exe --path game -- --showcase
```

plays every kind of effect in turn on the real board, through the same plan as a
fight. Add a line to `_showcase()` in `house.gd` for anything new.

## fx.json

| Table | Keyed by | Holds |
|---|---|---|
| `elements` | the power's element (`Powers.element`) | `color`, `core` (palette names), `light` (RGB), `particles`, `projectile`, sounds `cast`, `travel`, `impact`, `area`; optional `shake` |
| `shapes` | the area's shape (`use.area.shape`; `self` for self-centred) | `style` (explode, fall, spray, bolt, ring), optional `particles`, `sound`, `shake` |
| `weapons` | `melee` by first damage type; `natural` by first word of the attack name; `bow`, `crossbow`, `thrown` by weapon `kind` | sound cues; ranged kinds add `fire`, `travel` and `projectile` |
| `hits` | outcome | `hit`, `crit`, `miss`, `concealed`, `image`, `no_damage`, `hurt_party` |
| `blood` | the target's `creature_type` | palette colour of what sprays out |
| `bodies` | | `step`, `fly`, `fall`, `death_foes`, `down_party` |
| `lasting` | | `buff`, `harm`, `ended`: sounds when an effect starts or ends |
| `auras` | an effect key (`no_actions`, `flee`, `invisible`, ...) | `particles`, `color`, optional `sound`, `tint` (RGBA on the body), `freeze` (no idle breathing), `tremble`, `echo` (mirror copies) |
| `moments`, `ambience`, `ui` | | stingers, loops for exploring and combat, interface clicks |
| `projectiles` | style name | `size` (texels), `speed` (m/s), `arc`, `trail` (particle preset), `wobble`, `length` (an arrow) |
| `particles` | preset name | `amount`, `life` (s), `speed` [min, max], `spread` (deg), `dir`, `gravity`, `size` [min, max] texels, `damping`, `radius` |

Sizes are in texels: one texel is one screen pixel on the board (32 per square).
Area effects scale their particle count with the number of squares covered.

## Plan steps

`FxPlan.plan(event)` returns steps; `house.gd` `_do_step` plays them.

| Step | Does |
|---|---|
| `sound` | a cue at a creature or the middle of some squares; optional `delay` |
| `ui` | an interface sound, not placed in the world |
| `walk` | moves a token square by square, a hop and a footfall (or wingbeat) each |
| `rune` | a turning rune circle under a caster |
| `projectile` | `count` projectiles of a `style` from a creature to a creature or squares; `miss` sends them wide |
| `beam` | a ray; `hit` false sends it wide |
| `area` | an area's look: explode, fall, spray, bolt or ring, over its squares |
| `lunge`, `swing` | an attacker steps in; a crescent smear |
| `impact` | particles thrown off a creature, away from the striker; `big` for a crit |
| `flash_body` | the struck body flashes |
| `text` | floating text in a palette colour |
| `shake`, `wait` | the camera shakes; a pause (scaled by animation speed) |
| `fall`, `reveal`, `sync` | a body drops; the cloaker unfolds; redraw a token |

## sounds.json

Each cue is a recipe; `Synth.render(recipe, seed)` turns it into samples at
22,050 Hz. Seed 0 is the recipe as written; `variants` takes are rendered with
other seeds, each shifted up to `pitch_jitter` semitones, and the bank never
plays the same take twice in a row.

| Cue key | Meaning |
|---|---|
| `layers` | the sounds mixed together (below) |
| `gain` | peak level after mixing, 0..1 |
| `variants`, `pitch_jitter` | takes to render; semitones of random pitch per take |
| `drive` | tanh saturation (grit) |
| `echo` | `[delay s, feedback, mix]` |
| `loop`, `length` | an ambience loop of exactly `length` seconds; the tail crossfades into the head |
| `bus` | `SFX` (default, with reverb), `Ambience` (low-passed) or `UI` |

| Layer key | Meaning |
|---|---|
| `wave` | `sine`, `square`, `saw`, `tri`, `noise` |
| `freq` | Hz, or `[start, end]` for a sweep; for noise, a sample-and-hold rate (0 = white) |
| `curve` | `exp` (default) or `lin` sweep |
| `dur`, `delay` | seconds |
| `env` | `[attack, decay, sustain level, release]` |
| `vol` | layer level |
| `lp`, `hp` | low-pass / high-pass cutoff in Hz, or `[start, end]` |
| `vib`, `fm`, `am` | `[rate Hz, depth semitones]`, `[ratio, index]`, `[rate Hz, depth]` |
| `duty`, `crush` | square-wave duty (0..1); `crush` rounds the wave to that many steps per unit (lower is grittier) |
| `repeat` | `{count, every, jitter}`: the layer again, `every` seconds apart |

Other command-line tools: `-- --export-sounds DIR` writes every take as a .wav;
`-- --mute` starts silent (M toggles sound in game); `-- --demo` plays the fight
straight through at normal speed, for recording with `--write-movie`.
