# Decisions

Choices made while John was away, with the reason for each. Newest at the bottom.

1. **Built on John's Windows PC, not a Linux cloud machine.** The brief expected a cloud box with
   no screen or graphics card. The session actually ran in `C:\Loved-to-Death` on the target laptop
   (RTX 3050 Ti, Windows 11). `tools/setup.sh` keeps the brief's Linux steps and adds a Windows half.
   Godot runs in self-contained mode in `~/tools/godot-4.8`, so it leaves nothing in `%APPDATA%`.
2. **The Linux release build runs in WSL2 Ubuntu**, which was already installed, so C6 is tested
   as written.
3. **"Stop after 60 turns"** is read as 60 rounds of the goal, not 60 tool calls.
