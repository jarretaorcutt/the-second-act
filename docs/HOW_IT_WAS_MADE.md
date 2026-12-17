# How The Second Act was made

Jarret Orcutt built and directed this game using frontier AI models from two
companies. The first version was saved here on December 13, 2026, and the
demo went public on December 16. An earlier prototype came before that.

This page records the process and the models, because both will date. Someone
trying the same thing with later models should get a different result, and this
is what it took in December 2026.

## The models

| Model | Setting | What it did |
|---|---|---|
| Claude Opus 5.5 (Anthropic) | | Built most of the game, under direction |
| Claude Fable 5.2 (Anthropic) | Medium | Review and playtest passes |
| GPT-6.3 Astra (OpenAI) | Medium | Its own version of chapter I, "The House That Watches": the first blessings, wards and richer scenery |

## The tools

The models can't do this alone. They needed real tools on the computer, and a
person to choose them and approve each step.

| Tool | What it was for |
|---|---|
| [Godot 4.8](https://godotengine.org) and its export templates | The free game engine, and what turns the project into a Windows game |
| Claude Code and ChatGPT | Where the models read files, write code and run commands |
| Git and GitHub | Saving every version, and keeping each AI's work separate |
| GitHub Actions | Running the tests on every change |
| FFmpeg | Turning recorded play into the videos |
| An "Ask the Board" skill | Reusable instructions that have the AI argue a plan from several experts' views |

**If you're new to this:** it isn't one prompt and a finished game. Expect to
install tools, answer a lot of permission requests, and read what you're
approving. Then play the result, say what's wrong, and go again. You don't have to
write the code, but you do have to direct it.

## The process

1. **Start with what you're allowed to use.** Before the game, research: which
   rules are open, what the license demands, which stories are in the public
   domain, and which engine suits building with AI.
2. **Argue with the plan.** Two reviews by a board of simulated experts (AI
   playing designers, a producer, an art director and others) asked what the game
   needed and what to cut.
3. **Cut it down.** The decision was one polished piece with three experienced
   heroes, not a giant game.
4. **Finish one fight first.** Chapter I had to work in all three views before
   there was a chapter II.
5. **Build parts you can reuse.** Spells, monsters, sounds and effects are
   data, so a new one rarely needs new code. That made six chapters possible.
6. **Give a second AI a turn.** GPT-6.3 Astra took its own run at chapter I on a
   separate branch, so nothing already working was at risk.
7. **Keep the best of both.** Its blessings, wards and scenery were worth having,
   so they were brought in, fixed and extended to all six chapters.
8. **Test every round.** The automated tests grew from 71 to 132. The game also
   plays itself, to catch what tests miss and to check that fights are fair.
9. **Ship it.** A download, a video, and a page a stranger can follow.

## By the numbers

- 6 chapters, 3 heroes, 3 views
- About 20,000 lines of game code
- 132 automated tests, with more than 1,500 checks
- About 50,000 words of research, story and design notes

## Open material

The rules are adapted from the System Reference Document 3.5 and Unearthed Arcana
under the Open Game License 1.0a. The setting is adapted from Robert W. Chambers
(1895) and Ambrose Bierce (1886, 1891), in the public domain. The game runs on
Godot, an open-source engine.
