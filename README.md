# Loved to Death

We are making a game: Diablo, but everyone is a cuddly toy.

You are Scrap, a small patchwork bear who is always losing stuffing. The only way to stay "alive" is to rip parts off
other toys and sew them onto yourself. This is the first playable demo. It takes about ten minutes.

## [Download the demo for Windows](https://github.com/jfairfaxball-348/Loved-to-Death/raw/demo-build/LovedToDeath-win64.zip)

51 MB. Unzip it and open `LovedToDeath.exe`. Windows may warn about an unsigned app: choose **More info**, then
**Run anyway**. It needs 64-bit Windows and a graphics card that can use DirectX 12 or Vulkan.

![Scrap meets The Litter in the Nave](shots/enemy_litter.jpg)

## Controls

| Input | Action |
|---|---|
| Hold left mouse on the ground, or WASD | Move |
| Left mouse on an enemy | Right arm |
| Shift + left mouse | Right arm, without moving |
| Right mouse | Left arm |
| Q | Head |
| Space | Legs: dodge |
| E, tapped | Rip a loose enemy |
| E, held | Sew on the part you are standing over |
| Esc | Pause, restart, volume, fullscreen, quit |
| F3 | Frames per second |

Each part you sew on changes what its button does. Parts wear out and fall off, so keep looking for the next one.

![The Favourite, half way through the fight](shots/boss_phase_2.jpg)

## Working on it

The game is made with Godot 4.8. Every model, texture and sound is made by the scripts in `tools/assets/`: nothing is
downloaded. The commands below run in Git Bash on Windows, or on Linux.

| To | Run |
|---|---|
| Install Godot and Blender | `bash tools/setup.sh` |
| Rebuild everything in `assets/` | `uv run --no-project --python 3.13 --with bpy==5.3.1 python tools/assets/build.py` |
| Prove it all works (about five minutes) | `python tools/check.py` |
| Build the zip, and put it on `demo-build` | `python tools/package.py --publish` |
| Watch the bot play | `LovedToDeath.exe -- --autoplay --seed=1` |

To change how the game plays, edit `data/balance.json`. Every gameplay number is in there.

- [BRIEF.md](BRIEF.md): what was asked for
- [PROGRESS.md](PROGRESS.md): what is done, what is next, known problems
- [DECISIONS.md](DECISIONS.md): choices made along the way, and why
- [shots/REVIEW.md](shots/REVIEW.md): pictures of everything, with honest scores
