# Progress

## Done
- All ten stages of the brief. The demo plays from waking in The Box to the ending.
- `python tools/check.py` proves it (C1 to C9). It takes about five minutes, and needs everything committed and the
  zip on `demo-build` made from the same commit.
- `python tools/package.py --publish` makes the zip and pushes it to `demo-build`. GitHub then plays it on Windows.
- `python tools/pictures.py` takes every picture in `shots/` again. Scores are in `shots/REVIEW.md`.
- Bot, eight seeds: all healthy. 8:36 to 13:15 long, 19 to 27 parts sewn on, 6 to 14 lost, 1 to 5 deaths.

## Next
Nothing in the brief is left. Ideas, best first:
1. Play it on the laptop with the lid open, then tune the feel. Nobody has played it by hand yet.
2. Run `Benchmark.bat` with the lid open, for a true frame rate.
3. Give Candle Chapel and the Altar more to look at on the floor.

## Known problems
- Frame rate has never been measured with the laptop's lid open. With it shut, showing frames stalls for half a
  second at a time. The same frames drawn but not shown have no stalls (DECISIONS 14).
- Heads are a little over the 3,000-triangle target, up to about 3,600. The Favourite is within its 15,000.
- The exe is not signed, so Windows may warn about it.
