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
5. **Windows uses Direct3D 12.** On this laptop (Intel and NVIDIA graphics together) an empty Godot project
   with one cube, v-sync on, ran at 21 to 22 fps with 9 to 11 half-second freezes under Vulkan, and at 58 fps
   with none under Direct3D 12. Nobody was at the PC, so the display may have been idling.
   This did not cure the game: with v-sync off it still freezes under Direct3D 12 (see PROGRESS).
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
