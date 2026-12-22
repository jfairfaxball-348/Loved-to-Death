# Decisions

Choices made while John was away, with the reason for each. Newest at the bottom.

1. **Built on John's Windows PC, not a Linux cloud machine.** The brief expected a cloud box with
   no screen or graphics card. The session actually ran in `C:\Loved-to-Death` on the target laptop
   (RTX 3050 Ti, Windows 11). `tools/setup.sh` keeps the brief's Linux steps and adds a Windows half.
   Godot runs in self-contained mode in `~/tools/godot-4.8`, so it leaves nothing in `%APPDATA%`.
2. **The Linux release build runs in WSL2 Ubuntu**, which was already installed, so C6 is tested
   as written.
3. **"Stop after 60 turns"** is read as 60 rounds of the goal, not 60 tool calls.
4. **Particle recipes are made once and kept.** When the last particle material of a kind is freed, Godot
   throws its shader away and compiles it again next time. That froze the game for half a second at every
   Weeper spray. One of everything is also shown under the floor while the title is up.
5. **Windows uses Direct3D 12.** It was chosen because Vulkan froze and Direct3D 12 seemed not to. That evidence
   turned out to be worthless: the laptop's lid was shut the whole time, and Windows was sending pictures to a
   panel that was switched off (see 14). Measured fairly, the two are about equal (Direct3D 12 averages 115 fps
   and Vulkan 112), so the choice stands, but not for the reason first given.
6. **The Favourite's ribbon is blue.** A white fox with a red bow and yellow eyes was too close to an existing
   game character. It also leaves the heart as the only red thing in it.
7. **Low pillars on the camera side** of the Nave and the Altar, because tall ones hid Scrap and the HUD.
8. **A rip is 0.6 s of game time.** The hit-stop on top freezes the world for nine more ticks. The tests
   measure game time.
9. **"Half stitches" after coming apart** means 50 of 100. Checkpoints are The Box and the Sewing Room.
10. **Cutscene waits are counted in physics ticks**, because Godot's physics timers run at the wrong speed
    when they ignore hit-stop.
11. **The bot may read positions and the walking map**, but it acts only by sending key and mouse events.
    `--from=N` starts it part-way for tuning; those runs call themselves "practice" and count for nothing.
12. **The player does the last sewing** (hold E on the heart). Once the heart is out, Scrap can run low but
    not out, so nobody loses after winning.
13. **The Favourite sheds stuffing** as it is hurt, or a long fight could not be survived.
14. **The half-second freezes were the closed lid, not the game.** With the lid shut, sending a frame to the screen
    stalls for about 500 ms every so often while the graphics card sits idle. The same frames, drawn in full but
    not sent to the screen (`--benchmark --unseen`), had no stalls in 40 s. Check C7 uses `--unseen` for that
    reason. `Benchmark.bat` shows the game normally, so the fps it reports needs the lid open.
15. **Balance, second pass.** Bot runs were too short and too safe. Scrap's blows are weaker, the attic toys hit
    harder and more often, The Favourite has 1,500 stuffing, the Candle Chapel and the Font have four waves each.
    Nothing the brief fixes was changed (leak, fluff, rip, sew, stitches, statuses, health of the three enemies).
16. **Holding the mouse takes over again after WASD or Shift.** "WASD overrides mouse" used to cancel the held
    button for good, and Scrap could stand swinging at nothing. Now it overrides only while it is down.
17. **Part tests compare parts with each other** (a bite beats any arm, a slam is the slowest and shoves furthest)
    instead of repeating the damage numbers, so changing `data/balance.json` does not break them.
18. **A seed repeats exactly.** Runs with the same seed used to drift apart, because a torn-off part started its
    flight from the swaying, randomly animated joint. It now starts from the joint at rest, and sounds have their
    own random numbers. Twelve part-runs recorded twice matched line for line.
19. **All gameplay numbers, waves included, moved to `data/balance.json`.** Checked by the same twelve runs: moving
    them changed nothing. What stays in code is how things look and sound, and where the rooms' furniture stands.
20. **Water stands on the crypt floor as well as in the pool.** One round pool did not read as a flooded crypt.
    Puddles soak, and put out fire, exactly like the pool.
21. **The rip freezes six ticks after the tear**, so that the frozen moment has the stuffing in the air.
22. **A second golden arm is possible.** Come apart after sewing it on, and The Favourite tears again while Scrap
    still wears the first one, because the brief says current parts are kept.
23. **The narration uses a serif font already on the computer.** Nothing is downloaded or shipped.
24. **The benchmark, the picture tests and the rule tests stand Scrap straight in a room.** The bot never does.
25. **Enemies never leave their own room**, so a closed door can't shut one out of its fight.
26. **Triangles trimmed where nobody can see them.** The Favourite went from about 17,200 to 14,368 (target 15,000).
    Heads went from as many as 4,528 to between 3,164 and 3,616, still a little over the 3,000 target, because cutting
    further would coarsen the button eyes and stitches that make the faces. Everything else is within 3,300.
27. **The Windows test runs when a zip is pushed to `demo-build`**, not on every push to `main`, because it plays the
    finished game and only a new zip changes that. The workflow file is on both branches: GitHub reads the copy on
    the branch that was pushed. It reports its result as a notice, which can be read without special rights.
28. **Leaving full screen gives a window four fifths of the screen high**, centred. It used to be the full size of the
    screen, with its edges out of reach.
29. **C2 starts the game and closes its window, instead of using Godot's `--quit-after`.** That switch stops the engine
    in the middle of the music, and five times in eight it reported a sound left in memory. Closing the window with
    the X did the same thing to players, so the game now lets the music go first, and C2 tests exactly that. Eight
    closes in a row left nothing behind. No error line is ignored anywhere: the list of allowed lines is empty.
30. **C7 measures the exported game itself**, with every frame drawn in full but not sent to the screen (see 14).
31. **C6 and C9 also compare the exe on `demo-build` with one exported from the current commit.** Exports repeat byte for
    byte, so if they match, the game John downloads is the game that was checked.
32. **C1 fails if a committed model is not what the scripts make.** It used to print how many files matched and pass
    anyway, which hid eleven level models that were out of date. On another system the last decimal can round
    differently, so this part is only insisted on under Windows, where the files were made.
33. **The Litter come in threes, fours and fives everywhere.** Two waves in the Font had two and one, which the brief
    rules out, and the test only looked at the Nave. The Font still has sixteen toys in all. All eight bot seeds are
    now healthy; before, seed 5 fell below 40 stuffing only once.
34. **The last few gameplay numbers moved to `data/balance.json`:** how forgiving the mouse is, how long a part lies on
    the floor, how far a swing reaches a candle, how waves fall in. Twelve part-runs matched line for line.
35. **The last card says "Others torn open", not "Toys torn open"**, because nobody in the game may mention that they
    are toys.
36. **Every row of the controls table has a test** that presses the real key or mouse button and looks at what Scrap does.
37. **The elephant's arm and legs were rebuilt after the art review.** Measured, their outlines were nearly the bear's
    (88% and 85% shared), which is a 3 and not the 4 first given. They now have an elephant's wide flat feet. Scrap's
    own legs no longer match each other. Twelve part-runs matched line for line, so only the look changed.
