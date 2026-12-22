# Progress

## Done
- Stage 1: toolchain, asset pipeline, import, Windows and Linux export. The Linux release build runs in WSL2.
- Stage 2: core loop (leak, Loose, rip, sew, stitches, falling off), statuses, all 14 parts.
- Stage 3: the bot. Plays the whole demo through real key and mouse events, start to ending. A seed repeats exactly.
- Stages 5 to 8: three enemies, six rooms, The Favourite, ending, HUD, menus, sound. The rip freezes with the
  stuffing in the air and the last threads snapping; the Font stands in water.
- Rule tests: `tests/run.tscn`, groups `load`, `rules`, `parts`, `story`: 121 pass. Side by side, about 13 s.
- Balance: seven of eight bot seeds are healthy (6 to 15 minutes, 4 or more sewn, 2 or more lost, below 40
  stuffing twice). Seed 5 dipped below 40 only once. Every gameplay number is in `data/balance.json`.
- Performance, drawn in full at 1080p: 231 draw calls, 262,000 triangles, 374 MB, about 0.5 ms of code at most.
- Assets: 73 jobs, 26 s from an empty folder, all 119 files identical to the committed ones.

## Next, in this order
1. Art scores in `shots/REVIEW.md`, honest, 1 to 5, for every part, character and room. Rework below 4.
2. `tools/check.py` (C1 to C9), idle run for C5, fresh Windows and Linux exports.
3. `Benchmark.bat`, `READ ME.txt`, the zip on `demo-build`, the Windows workflow, final README, report.

## Known problems
- Frame rate has never been measured with the laptop's lid open. With it shut, showing frames stalls for half a
  second at a time; the same frames drawn but not shown have no stalls (DECISIONS 14).
- `tools/check.py`, the zip, the Windows workflow and `shots/REVIEW.md` do not exist yet.
- The exports have not been rebuilt since the switch to Direct3D 12.
- Heads are 3,500 to 4,500 triangles (target 1,500 to 3,000), The Favourite about 17,400 (target 15,000).
