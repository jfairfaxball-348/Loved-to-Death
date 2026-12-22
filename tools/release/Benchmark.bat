@echo off
rem Plays the busiest room and the boss fight for a minute, then writes benchmark.txt beside the game.
cd /d "%~dp0"
del benchmark.txt 2>nul
echo Loved to Death is playing itself for about a minute.
echo Please leave the mouse and keyboard alone, and keep the laptop lid open.
start "" /wait LovedToDeath.exe -- --benchmark
if exist benchmark.txt (
  type benchmark.txt
) else (
  echo It stopped before it had finished, so there is no benchmark.txt.
)
echo.
pause
