# Progress

## Done
- Stage 1: toolchain, asset pipeline, import, Windows and Linux export. The Linux release build runs in WSL2.
- Stage 2: core loop (leak, Loose, rip, sew, stitches, falling off), statuses, all 14 parts.
- Stage 3: the bot. Plays the whole demo through real key and mouse events, start to ending.
- Stages 5 to 8, second pass: three enemies, six rooms, The Favourite, ending, HUD, menus, sound.
  Every picture has been looked at once and the first fix list is done (blue ribbon, low pillars on the
  camera side, card flames, calmer water, loose threads, pause screen, death text, charred felt).
- Rule tests: `tests/run.tscn`, groups `load`, `rules`, `parts`, `story`. Run them side by side, about 13 s.
- Performance: two causes of half-second freezes found. Particle recipes are now kept (the engine recompiled
  their shader each time), and Windows uses Direct3D 12 (see DECISIONS 5).

## Next, in this order
1. Run the benchmark under Direct3D 12 (it has only been measured under Vulkan) and retake the pictures:
   the new flames, water, stitched titles and burning felt have not been looked at yet.
2. Balance. Bot runs last 249 to 361 s and only seed 1 ever drops below 40 stuffing. Every seed must take
   360 to 900 s, sew on 4 or more, lose 2 or more, and drop below 40 at least twice.
   Free levers: waves, enemy damage and frequency, stitch wear, Scrap's damage, boss stuffing.
3. Art scores in `shots/REVIEW.md`, honest, 1 to 5, for every part, character and room. Rework below 4.
4. `tests/shots.gd` `_ending()` puts made-up numbers on the card. Use the real ones.
5. `tools/check.py` (C1 to C9), idle run for C5, fresh Windows and Linux exports.
6. `Benchmark.bat`, `READ ME.txt`, the zip on `demo-build`, the Windows workflow, final README, report.

## Known problems
- `tools/check.py`, the zip, the Windows workflow and `shots/REVIEW.md` do not exist yet.
- The exports have not been rebuilt since the switch to Direct3D 12.
- Heads are 3,500 to 4,500 triangles (target 1,500 to 3,000), The Favourite about 17,400 (target 15,000).
