"""Takes every picture in shots/ again, for the art review.

  python tools/pictures.py              into shots/, about four minutes
  python tools/pictures.py FOLDER       somewhere else, to compare

Three kinds: scenes set up in the real rooms, parts and characters lined up in front of the game's camera, and one
whole run by the bot, photographed as it happens (run_1 to run_9).
"""
import concurrent.futures as futures
import re
import sys
import time
from pathlib import Path

from check import OUT, PICTURES, count
from common import ROOT, errors, godot, run

LINE_UPS = ('bodies', 'close', 'parts', 'mixes', 'far')
SCREEN = ('--rendering-method', 'forward_plus', '--audio-driver', 'Dummy', '--windowed', '--resolution', '1920x1080')


def main():
    folder = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else ROOT / 'shots'
    folder.mkdir(parents=True, exist_ok=True)
    out = f'--out={folder.as_posix()}'
    jobs = {'run': godot('--fixed-fps', '60', *SCREEN, 'res://tests/shots.tscn', '--', '--shots', '--jpg', out, '--only=run', '--seed=1', screen=True)}
    for i, group in enumerate(PICTURES):
        jobs[f'scenes {i + 1}'] = godot(*SCREEN, 'res://tests/shots.tscn', '--', '--shots', '--jpg', out, f'--only={group}', screen=True)
    for name in LINE_UPS:
        jobs[name] = godot(*SCREEN, 'res://tests/art.tscn', '--', '--jpg', out, f'--set={name}', screen=True)

    def take(item):
        i, (name, cmd) = item
        time.sleep(i * 0.6)
        said, took, how = run(cmd, OUT / f'pictures_{name.replace(" ", "_")}.log', 400)
        bad = errors(said)
        print(f'{name}: {count(len(re.findall("^SHOT ", said, re.M)), "picture")} in {took:.0f} s, {count(len(bad), "error line")}' + ('' if how == 'exit 0' else f' ({how})'), flush=True)
        for line in bad[:5] + re.findall(r'^RUN .*$', said, re.M):
            print('     ' + line, flush=True)
        return not bad and how == 'exit 0'
    # The bot's run draws only the moments it photographs, so it can share the graphics card with the others.
    with futures.ThreadPoolExecutor(max_workers=6) as pool:
        fine = all(list(pool.map(take, enumerate(jobs.items()))))
    print(f'{len(list(folder.glob("*.jpg")))} pictures in {folder}')
    sys.exit(0 if fine else 1)


if __name__ == '__main__':
    main()
