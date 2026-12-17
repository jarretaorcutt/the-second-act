# The Second Act (working title): technical foundation

Godot 4.8, Forward+ renderer, statically typed GDScript. The rules engine is
separate from rendering, deterministic (seeded dice), and reads its numbers from
JSON data files. Everything you see is pixel art drawn in code (see "Art" below);
there are no image files.

## Run it

Godot 4.8 is not in the repository: download the Windows build from
godotengine.org and unzip it to `tools/godot/`. Then, from the folder above `game/`:

```powershell
.\tools\godot\Godot_v4.8-stable_win64.exe --path game
```

```powershell
.\tools\godot\Godot_v4.8-stable_win64_console.exe --headless --path game --script res://tests/run_tests.gd
```

The first command opens the title screen fullscreen (F11 switches to a window):
a new campaign, Continue, or any chapter on its own. The second runs the rules
tests: any failed check or any script error is a failure, with exit code 1. The
same tests run on GitHub on every push (`.github/workflows/tests.yml`).

Options go after `--`, for example `--path game -- --seed 7 --autoplay`:

| Option | Effect |
|---|---|
| `--seed N` | Fixed dice, so a fight can be replayed exactly. |
| `--autoplay` | The heroes play themselves (the same AI the tests use). |
| `--screenshot` | Walks in, plays the first hero round through the mouse and button handlers, autoplays the rest, saves eight 1920 x 1080 PNGs to `screenshots/encounter_one_hd/`, prints the combat log and quits. Uses seed 2. |
| `--encounter ID` | Plays one chapter's fight without the title screen (`the_house`, `the_repairer`, `the_churchyard`, `the_court_of_the_dragon`, `the_lake_of_hali`, `carcosa`). |
| `--shots` | With `--encounter`: the walk in, the fight on autoplay and every view, saved as seven PNGs to `screenshots/chapters/`. Prints the result and quits. |
| `--attract` | The whole campaign plays itself, chapter after chapter, for a screen left running (add `--once` to quit after the ending). It keeps its own save. |
| `--windowed` | Starts in a window. (The exported game starts full screen; a run from the editor binary starts in a window.) |
| `--preview SCREEN` | Opens the title scene on one screen with sample results, to check its layout: `splash`, `prologue`, `card`, `loading`, `after`, `finale`, `epilogue`, `chapters` (add `--chapter N`). |
| `--titlecheck` | Drives the title screens with simulated pointer moves and clicks (the menu, the chapter list, Back, a right-click, New campaign, the prologue, the card's `< Title` link), prints each result and quits with exit code 1 on any failure. Needs a display. |
| `--reel` | The one-minute release video, played through once and quit (see `tools/record_reel.sh`). |
| `--layout NAME` | `screens`, `split` or `wide` for this run (see Screens below); otherwise the one last chosen. |
| `--mousecheck` | With `--encounter`: plays the chapter's opening through simulated clicks, drags and Space presses sent through the windows' own input (walk by the eyes, the board and the map, the view buttons, a move, an attack, ending a turn), prints each result and quits with exit code 1 on any failure. Needs a display. |

The earlier spike is still there: add `res://scenes/spike/spike.tscn` after
`--path game` to open it.

## Playing a chapter

Each chapter starts in first person at the edge of its place. Click the floor
to walk there (in first person, on the board or on the map), drag to look
around, or press Space to walk on. When you get close, the foes act and the
view switches to tactical. Each hero then takes a full turn under the 3.5 action rules. One foe
in every chapter is not what it seems (a curtain, a safe, a watchman, an
organist, the lake, a masquer); when it shows itself, every hero who sees it
makes a Sanity check.

After a victory, Space goes on: a night's rest brings back hit points and
spells, but Sanity stays lost, and a hero who died comes back for the next
chapter at the cost of 1d6 Sanity. After a defeat, Space plays the chapter
again.
The ending depends on how much Sanity the three have left.

Everything plays with the mouse and the space bar; the keys are shortcuts.

| Input | Action |
|---|---|
| Click the floor | While exploring: walk there, by the shortest open way (in first person, on the board or on the map) |
| Drag | Look around in first person; slide the board (also the mouse wheel, Shift+wheel sideways) |
| Eyes / Board / Map buttons, or 1, 2, 3 | First person, tactical, map (fog of war; explored = within 40 ft of a hero) |
| Click a blue square | Move. Path shown under the cursor, with a warning if it provokes. |
| Click a green square | 5-foot step (no attacks of opportunity; only if you have not moved) |
| Click a foe | Full attack if you have not moved, otherwise a single attack |
| Shift+click a foe | Single attack (keeps your move action) |
| Right-click a foe | Ranged attack (while aiming a spell: cancel) |
| Spell buttons | Self and party spells cast at once; others ask for a target. Fireball aims at a grid corner, cone of cold toward a square. The area is shown with the creatures it would catch. |
| Power button, or P | Cycle Power Attack |
| Space | Exploring: walk on toward the fight. Your turn: end it (turns also end on their own once nothing useful is left). After a fight: go on, or try again |
| Esc | Cancel aiming, close the spells or the help; after a fight, back to the title |
| Sound / Help / Layout buttons, or M, H, L | Sound on or off, how to play, the next layout |
| F11 | Fullscreen or window |

In first person, the squares you can move to lie on the floor and a click on a
foe's figure attacks it, so a whole turn can be played through the eyes too.

## Screens

| Layout | What goes where |
|---|---|
| `screens` | Two monitors. The world opens full screen in its own window on the portrait monitor (or the right-hand one), 540 x 960 with bands for whose turn it is and the view and turn buttons. The stats (party, turn order, the acting hero, spells, a stat block of whoever is under the pointer, the log) and the map fill the other monitor, which also shows the title and the chapter cards. The default when two monitors are connected. |
| `split` | One screen: the stats on the left, the world in a 448 x 540 frame on the right. The board slides to keep whoever is acting in view; drag it to look elsewhere. The default with one monitor. |
| `wide` | One screen: the world on the left, the stats down the right (the original layout). |

Pick one with Screens on the title menu or the Layout button; it is kept in
`user://settings.cfg` (`campaign/screen_setup.gd`).

Hovering a foe shows the attack bonuses, its AC (with cover), the chance to hit,
flanking and whether sneak attack applies.

## Layout

| Path | What it holds |
|---|---|
| `data/` | Rules as data: races, classes, feats, weapons and armor, magic items, the three heroes, the wizard's spell pool, the monsters, the house rules, `encounters.json` (each chapter's map, set, foes, trigger and reveal) and `campaign.json` (the story text: prologue, chapter cards, between-chapter text, endings). Each file has a `_provenance` block; `verified: false` means it still needs a line-by-line SRD check. |
| `campaign/` | `Campaign`: the chapter order, Sanity carried between chapters, rest and the cost of a death, the ending, and the save file. |
| `scenes/title/` | The title screen, the prologue, the chapter cards, the text between chapters and the endings. |
| `rules/` | The engine. `Battle` runs a fight: turn order, actions, movement, attacks of opportunity, full attacks, spells, monster abilities, dying, victory and defeat, and the AI for both sides. Underneath: `Creature`, `Combat`, `Grid`, `Spellcasting`, `SanityTracker`, `HeroBuilder`, `Dice`, `RulesDB`. |
| `tests/` | The rules tests (`run_tests.gd` runs every `test_*.gd`). Expected numbers are worked out by hand from the SRD formulas; combat tests force the dice. Every chapter is built and fought to an end, and The House is played through on six seeds. `balance.gd` is the balance tool, not a test. |
| `art/` | The art, all in code: `pal.gd` (the 69-color palette, yellow reserved for the King), `sprites.gd` (characters), `tex.gd` (surfaces), `pixel_font.gd` (the bitmap font), `post.gdshader` (palette and dither pass). |
| `scenes/encounter/` | Every chapter's fight: the three views, the HUD, the parchment map and input. The House's theatre is built by hand; the other chapters' sets are built from the `layout` and `set` in `encounters.json`. |
| `tools/bake_art.gd` | Saves contact sheets of every sprite and texture to `screenshots/art_hd/` for review: `--headless --path game --script res://tools/bake_art.gd`. |
| `scenes/spike/` | The first technical spike. |
| `legal/OGL-1.0a.txt` | The license text that must ship with the game. |

## Art

* The world renders at 960 x 540 and is scaled up by whole pixels (2x on a 1080p
  screen). 32 pixels make one 5-ft square, for characters and surfaces alike, so
  nothing on screen has a different pixel size.
* A post pass snaps every frame to the palette with 4 x 4 ordered dithering, so
  the lit 3D room and the flat sprites read as one picture.
* Characters are designed as 16 x 24 text grids (one character per pixel), then
  refined to 32 x 48: an EPX pass doubles them and cleans up diagonals, outlines
  go back to one pixel, each material is shaded as a volume lit from the upper
  left, and faces are drawn by hand at full size.
* Surfaces are generated at 32 x 32 and mapped in world space: floorboards,
  carpet, tufted seats, wainscot, damask, gilt, velvet, the stage front and the
  banner.
* The HUD uses the same pixel grid: an 8-pixel font for text, and a smoothed
  double-resolution version of it for titles.

## Rules in play

* Movement: alternating diagonals, difficult terrain (seats, stage edge) at double
  cost, no cutting wall corners, passing allies but not enemies, fliers ignore
  rough ground.
* Actions: standard + move or a full round, standard traded for a move, 5-foot
  step, crossbow reload as a move action.
* Attacks of opportunity: leaving a threatened square, shooting or casting while
  threatened; one per opponent per round for movement; Combat Reflexes; none while
  flat-footed; Mobility.
* Attacks: iterative attacks, haste, two-weapon fighting, Rapid Shot, Power
  Attack, Cleave and Great Cleave, Opportunist, flanking, sneak attack, criticals,
  soft cover, shooting into melee, Precise Shot, Dodge.
* Defenses: concealment and its miss chance, invisibility (and greater
  invisibility), mirror image, stoneskin, shield against magic missile.
* Spells built: ray of frost, acid splash, magic missile, fireball, cone of cold,
  shield, mage armor, mirror image, see invisibility, invisibility, greater
  invisibility, stoneskin, haste. Casting defensively when threatened
  (Concentration DC 15 + spell level).
* Hidden creatures: one per chapter is disguised (a curtain, a safe, a
  watchman, an organist, the lake, a masquer) until it acts; the reveal costs
  Sanity.
* Monsters, from the SRD and checked against it: cult acolytes, cloaker (moan of
  fear, shadow shift), ghoul and ghast (paralysis, stench), gibbering mouther
  (gibbering confusion, spittle, blinding), chaos beast (corporeal instability),
  skum, aboleth (enslave, hypnotic pattern). This game's own: the herald (a
  5th-level cleric of the Sign: command, doom, hold person, touch of madness,
  blindness) and the King in Yellow (Large; each hit of his tatters costs
  Sanity; the Yellow Sign; the Second Act). Every power, and how faithful it
  is, is in `data/POWERS.md`.
* Conditions: paralyzed, sickened, confused (the full d% table), blinded,
  amorphous, dazed, fascinated, dominated (a hero fights for the other side and
  gets a new save each turn), and temporary insanity, played as confusion.
* Dying heroes lose 1 hp a round unless they stabilize (10%); dead at -10.

## Simplifications and interpretations

* Interpretations: a diagonal into rough ground costs 15 ft; no attacks of
  opportunity against a creature you cannot see.
* Monsters are out at 0 hp (no disabled or dying state for them).
* A double move is planned as one path. Panicked creatures flee but keep their
  gear.
* Not built yet: withdraw, run, delay, ready, total defense, charge, grapple,
  trip, coup de grace, spell resistance, and the wizard's other spells (grease,
  black tentacles, cloudkill, dimension door, fly and more). The cloaker's
  engulf, its other moans and its image abilities, the aboleth's other illusions
  and its slime, and a chaos beast's victim turning into one are not built.
* Balance: `tests/balance.gd` plays a chapter over many seeds with both sides on
  the AI (`-- --encounter all --seeds 30` for every chapter on its real map).
  Chapter I is the gentle opening; the later chapters get harder, and the King's
  chapter is meant to be lost about one time in four.
* Defeated monsters do not block squares, so tokens can stand on bodies.

## Known gaps (next steps)

* When the heroes play themselves (`--autoplay`, the demos) there are
  no blessings and the wards are off; the AI does not know how to silence one.

* Data marked `verified: false` still needs its SRD check, especially the other
  monster stat blocks and the temporary-insanity save in `house_rules.json`.
* The code-drawn pixel art is a stand-in for the art team's work. The empty
  roundel on the yellow banner marks where the art director's Sign design will
  go.
