# Building and developing The Second Act

Paths are from the top of the repository. This page gives away the hidden
monsters.

## The campaign

The campaign has six chapters, each one fight with its own place, foes and
hidden horror. Sanity carries from chapter to chapter; hit points and spells
come back with rest. The story is in `docs/STORY.md`; the chapter list and
the rules that carry between chapters are in `docs/CAMPAIGN_SPEC.md`.

| | Chapter | Place | Hidden among them |
|---|---|---|---|
| I | The House | the Arcady Theatre, New York, 1920 | a cloaker, as the black curtain |
| II | Third Bell | Mr. Wilde's rooms, Bleecker Street | a gibbering mouther, in Hildred Castaigne's safe |
| III | The Watchman | the churchyard on Washington Square | a ghast, as the church watchman |
| IV | Vespers | St. Barnabé, Paris | a chaos beast, as the organist |
| V | The Cloud Waves | the shore of Hali | an aboleth, under the black water |
| VI | The Masque | Carcosa | the King in Yellow, as the Stranger |

Every chapter also has three candlelit lecterns before the fight, each with a
blessing (the company may take one), and two wards in the fight. Every third
round a lit ward curses its half of the marked ground; the round before, that
ground is coloured as a warning. A hero beside a ward can silence it with a
standard action. They are optional, and all of them are data in
`game/data/omens.json`.

## What is here

| Path | What it holds |
|---|---|
| `game/` | The Godot 4.8 project: rules engine, tests, the six chapters, the title screen and campaign flow, art drawn in code. See `game/README.md`. |
| `docs/` | The story bible (`STORY.md`) and the campaign spec (`CAMPAIGN_SPEC.md`). |
| `.github/workflows/tests.yml` | Runs the tests on GitHub on every push (tests only; the game is built locally). |
| `licenses/` | The Open Game License 1.0a. |
| `screenshots/` | Captures from the self-playing test run and art contact sheets. |

## Playing and building

Run from source with Godot 4.8 (put the editor in `tools/godot/`):

```
tools/godot/Godot_v4.8-stable_win64.exe --path game
```

The title screen offers a new campaign, Continue (the save is written after
each chapter) and Chapters, which starts any chapter on its own for a demo.

The game plays with the mouse and the space bar: click the floor to walk, click
a lectern or a ward to use it, drag
to look or slide the board, click a square or a foe to act, Space to walk on,
end a turn or go on. With two monitors the world opens full screen on the
portrait (or right-hand) one and the stats and the map fill the other; with one
monitor the stats sit on the left and the world on the right. Screens on the
title menu switches layout (details in `game/README.md`).

Build the Windows version for players with `bash tools/build_windows.sh`. It
writes `build/windows/TheSecondAct/` (the .exe with the game packed inside,
`packaging/README.txt` and the `legal/` folder) and
`build/TheSecondAct-demo-windows.zip`. It needs Godot's export templates
(`Godot_v4.8-stable_export_templates.tpz` from the Godot 4.8 release on
GitHub). With an empty `_sc_` file beside the editor, Godot runs
self-contained and looks for them in
`tools/godot/editor_data/export_templates/4.8.stable/`.

Useful flags after `--`: `--encounter ID` (play one chapter's fight, for
example `--encounter carcosa`), `--shots` (with `--encounter`: the fight plays
itself and saves each view to `screenshots/chapters/`), `--demo` (the fight
plays itself), `--showcase` (every
effect in turn), `--classic` (the plain look, no blessings or wards),
`--omencheck` (tries a blessing and a ward by mouse and reports), `--trailer` (a scripted minute for video: the map, the board,
a walk down the aisle, then a real fight with the Archivist's spells picked to
show each kind of effect), `--portrait` (540x960 with the panel in bands above
and below the board), `--mute`, `--seed N`, `--export-sounds DIR`. Add
`--write-movie clip.avi --fixed-fps 30` before `--` to record.
`bash tools/record_trailer.sh` records the trailer both ways and writes
`renders/the-second-act-trailer-landscape.mp4` and `-portrait.mp4` (1080p,
60 seconds).

`bash tools/record_reel.sh` records the release video (`--reel`, set out in
`game/campaign/reel.gd`) in 16:9 and 9:16 and writes
`renders/the-second-act-release-landscape.mp4` and `-portrait.mp4` (1080p, 60
seconds, the game's own sound and no voice). The curtain goes up on Carcosa,
chapter I is played up close (the hero's eyes, the board, the map, the
cloaker unfolding), the other five chapters cut in mid-fight on one of the
Archivist's spells, then the curtain call and an end card.

`bash tools/make_art.sh` remakes the files the engine needs as images: the
icon (`game/art/icon.png` for the window and `icon.ico` for the .exe, drawn
from the King's sprite by `tools/make_icon.gd`) and the boot splash
(`game/art/splash.png`, the title's closed curtain as the game draws it).
Run it after changing the King's sprite or the stage art.

## Licensing notes

* Game mechanics taken from the System Reference Document 3.5 and the Sanity
  rules from Unearthed Arcana are Open Game Content under the OGL 1.0a. The
  license text, with its Section 15 notice, ships in `licenses/` and
  `game/legal/`; `game/legal/OPEN_GAME_CONTENT.txt` says what is Open Game
  Content and what is Product Identity. Both go in every build's `legal/`
  folder, and the in-game help (H) points to them.
* The game is made with the Godot Engine (MIT license).
  `game/tools/write_engine_notices.gd` writes Godot's license and its
  third-party notices into `game/legal/`, so every build ships them.
* No third-party trademarks or trade dress are used. The Yellow Sign shown in
  the game must be an original, commissioned design; the banner's roundel is
  left empty until then.
