# The Second Act

**New York, 1920. A play called *The King in Yellow* opens, and somewhere in the
second act the audience stops breathing.**

[![The Second Act: the King in Yellow on the shore, behind a red theatre curtain](screenshots/title.png)](https://github.com/jarretaorcutt/the-second-act/releases/tag/v0.1.0-demo)

A free, turn-based horror game for Windows and the browser. Three investigators follow the play
from a Manhattan theatre to the lost city of Carcosa.

### [Play in your browser](https://jarretaorcutt.github.io/the-second-act/play/) &nbsp;·&nbsp; [Download for Windows](https://github.com/jarretaorcutt/the-second-act/releases/download/v0.1.0-demo/TheSecondAct-demo-windows.zip) &nbsp;·&nbsp; [Watch the one-minute video](https://github.com/jarretaorcutt/the-second-act/releases/download/v0.1.0-demo/the-second-act-release-landscape.mp4)

1. Download the zip and unzip it anywhere.
2. Open the folder and run `TheSecondAct.exe`.
3. The game isn't code-signed, so Windows may warn you: click **More info**, then
   **Run anyway**.

You play with the mouse and the space bar. It needs 64-bit Windows 10 or 11.

The browser version needs nothing installed and runs best in desktop Chrome, Edge or
Firefox. Its saves stay in that browser. The game's website is
[jarretaorcutt.github.io/the-second-act](https://jarretaorcutt.github.io/the-second-act/).

## What you get

- **Six chapters**, each with its own place, monsters and secret
- **Three views of every fight:** through a hero's eyes, on a game board, or on an
  old map
- **Sanity that carries over** from one chapter to the next
- **A blessing to choose** before each fight, and cursed objects to shut off in it
- **Art and sound made in code**

| | |
|---|---|
| ![Inside the theatre](screenshots/chapters/the_house_1_explore.png) | ![Carcosa](screenshots/chapters/carcosa_1_explore.png) |
| ![The church](screenshots/chapters/the_court_of_the_dragon_1_explore.png) | ![A fight on the board](screenshots/chapters/the_churchyard_4_board_fight.png) |

## Install it with your AI

If your AI assistant can run commands on your Windows PC (Claude Code, for
example), paste this:

> Install The Second Act from https://github.com/jarretaorcutt/the-second-act
> using the steps in its README, then start it.

Steps for the assistant, in PowerShell. Nothing needs to be built, and no admin
rights are needed:

```powershell
$dir = "$HOME\Games"
New-Item -ItemType Directory -Force $dir | Out-Null
Invoke-WebRequest "https://github.com/jarretaorcutt/the-second-act/releases/download/v0.1.0-demo/TheSecondAct-demo-windows.zip" -OutFile "$dir\TheSecondAct.zip"
Expand-Archive "$dir\TheSecondAct.zip" -DestinationPath $dir -Force
Start-Process "$dir\TheSecondAct\TheSecondAct.exe"
```

## It's an early demo

Tell me what breaks, or what you liked, on the
[Issues page](https://github.com/jarretaorcutt/the-second-act/issues).

## How it was made

**Built and directed by Jarret Orcutt**, using frontier AI models from two companies:
**Claude Opus 5.5** and **Claude Fable 5.2** (Anthropic), and **GPT-6.3 Astra**
(OpenAI). It's a free public demo, adapted from open game rules and from Robert W.
Chambers' *The King in Yellow*, the stories horror fans know through Hastur and
Carcosa.

It wasn't one prompt. It took setup, the right tools, and many rounds of direction
and testing. **[See the process, the models and the tools](docs/HOW_IT_WAS_MADE.md)**.

If you’re directing your own AI-assisted project, I offer [private AI tutoring and consulting](https://jarretaorcutt.github.io/ai-tutoring/). You can also explore my [TMCC AI classes in Reno and online](https://jarretaorcutt.github.io/ai-classes/).

To build the game or read the code, see [docs/DEVELOPMENT.md](docs/DEVELOPMENT.md)
(it gives away the monsters).

## Credits and license

The story draws on Robert W. Chambers' *The King in Yellow* (1895) and Ambrose
Bierce's Carcosa tales (1886, 1891), all in the public domain. The rules come
from the System Reference Document 3.5 and Unearthed Arcana under the
[Open Game License 1.0a](licenses). [OPEN_GAME_CONTENT.txt](game/legal/OPEN_GAME_CONTENT.txt)
says what is open and what isn't.
