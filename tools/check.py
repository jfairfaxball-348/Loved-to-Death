"""Proves the demo works: runs checks C1 to C9 from section 7 of BRIEF.md and prints what each one measured.

  python tools/check.py            everything, about five minutes
  python tools/check.py C3 C7      only these, for while you are working. It never counts as a full check.

It exits with 0 only if C1 to C8 all pass, and C9 passes or GitHub wouldn't run it. Everything the game says is
kept in build/check/. Godot exits with 0 whatever happens, so its output is searched for errors instead.
"""
import concurrent.futures as futures
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import threading
import time
import zipfile
from pathlib import Path

from common import (BRANCH, BUILD, REPO, ROOT, WINDOWS, ZIP, blender, errors, export, git, godot, run, windows_program)

OUT = BUILD / 'check'
SEEDS = (1, 2, 3)
ROOMS = (('box', 'The Box'), ('nave', 'The Nave'), ('chapel', 'Candle Chapel'), ('sewing', 'The Sewing Room'),
         ('font', 'The Font'), ('altar', 'The High Altar'))
# Section 7: at most this much in the busiest room and the boss fight, at 1080p.
LIMITS = {'draws': (800, 'draw calls'), 'triangles': (600_000, 'triangles'), 'vram_mb': (1024, 'MB of video memory'), 'code_ms': (6.0, 'ms of script and physics')}
# What C3 has to cover, and a test that covers it.
RULES = {
    'leaking': 'leaks 0.8 a second', 'the safe room': 'nothing leaks in the Sewing Room', 'the rip threshold': 'is Loose below 25% and not before',
    'sewing': 'sewing takes', 'interrupting it': 'a hit interrupts sewing', 'stitches': 'using a part wears it', 'falling off': 'at 0 stitches it falls off',
    'Unravelling': 'unravels for', 'Soaked': 'stays Soaked for', 'Burning': 'Burning is heavy damage', 'every part on every slot': 'every part on every slot it fits',
    'keys and mouse': 'holding left mouse on the ground walks there'}
# What C8 has to show, and the pictures that show it. Each line is one game, so they can be taken side by side.
PICTURES = {
    'title,box,nave,chapel,sewing': ('title', 'room_1_box', 'room_2_nave', 'room_2_nave_far', 'room_3_chapel', 'room_3_chapel_far', 'room_4_sewing'),
    'font,altar,litter,hugger,weeper': ('room_5_font', 'room_6_altar', 'enemy_litter', 'enemy_hugger', 'enemy_hugger_squeeze', 'enemy_weeper'),
    'fire,rip,sew,hud,died': ('fire', 'loose', 'rip', 'rip_after', 'sew_prompt', 'sew', 'sew_done', 'hud_low', 'came_apart'),
    'boss,ending,pause': ('boss_meeting', 'boss_phase_1', 'boss_arm_torn', 'boss_phase_2', 'boss_phase_3', 'boss_loose', 'boss_heart', 'ending_last_stitch', 'ending_loved', 'ending_card', 'pause')}
SCORED = ('Scrap', 'The Litter', 'Hugger', 'Weeper', 'The Favourite', *(name for _, name in ROOMS),
          'Bare head', 'Bare arm', 'Stump', 'Bare legs', 'Rabbit head', 'Rabbit arm', 'Rabbit legs', 'Bear head', 'Bear arm', 'Bear legs',
          'Elephant head', 'Elephant arm', 'Elephant legs', "The Favourite's arm")
PASS, FAIL, NOT_RUN = 'PASS', 'FAIL', 'NOT RUN'


class Room:
    """Lets only so many programs run at once, so that the computer is never swamped."""
    def __init__(self, seats):
        self.free, self.turn = seats, threading.Condition()
        self.seats = seats

    def run(self, seats, *a, **k):
        seats = min(seats, self.seats)
        with self.turn:
            self.turn.wait_for(lambda: self.free >= seats)
            self.free -= seats
        try:
            return run(*a, **k)
        finally:
            with self.turn:
                self.free += seats
                self.turn.notify_all()


room = Room(max(4, (os.cpu_count() or 4) - 4))


def sha(path):
    return hashlib.sha256(Path(path).read_bytes()).hexdigest()


def clock(seconds):
    return f'{int(seconds) // 60}:{int(seconds) % 60:02d}'


def count(n, thing):
    return f'{n} {thing}' + ('' if n == 1 else 's')


# ------------------------------------------------------------------------------------------ C1, C2, C3

def c1():
    """Every asset, from nothing: a copy of the project without its assets folder, and the one command."""
    clean = OUT / 'clean'
    shutil.rmtree(clean, ignore_errors=True)
    names = git('ls-files', '-co', '--exclude-standard').splitlines()
    for n in names:
        if not n.startswith('assets/') and (ROOT / n).is_file():
            (clean / n).parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(ROOT / n, clean / n)
    if (clean / 'assets').exists():
        return FAIL, 'the copy already had assets in it', []
    said, took, how = room.run(6, blender('tools/assets/build.py'), OUT / 'c1_build.log', 400, cwd=clean)
    done = re.search(r'ASSETS OK: (\d+) jobs', said)
    if not done:
        return FAIL, f'the build did not finish ({how}): {said.strip().splitlines()[-1:]}', []
    want = {n for n in names if n.startswith('assets/') and not n.endswith('.import')}
    made = {p.relative_to(clean).as_posix() for p in (clean / 'assets').rglob('*') if p.is_file() and p.suffix != '.import'}
    # What is in the repo has to be what the scripts make. Another system may round the last decimal differently, so
    # that is only insisted on where the committed files were made.
    other = sorted(n for n in want & made if sha(ROOT / n) != sha(clean / n))
    first, _, _ = room.run(1, godot('--import', project=clean), OUT / 'c1_import.log', 300)
    loaded, _, _ = room.run(1, godot('res://tests/run.tscn', '--', '--only=load', project=clean), OUT / 'c1_load.log', 120)
    bad = errors(first) + errors(loaded)
    works = '1 passed, 0 failed' in loaded
    value = f'{len(made)} of {len(want)} files rebuilt from an empty folder by one command in {took:.0f} s, {len(want & made) - len(other)} identical to the committed ones; imported and loaded: {"yes" if works else "NO"}, {count(len(bad), "error line")}'
    ok = made == want and works and not bad and not (other and WINDOWS)
    return (PASS if ok else FAIL), value, bad[:5] + sorted(want ^ made)[:5] + [f'not what the scripts make: {n}' for n in other]


def c2():
    """Every script and scene, then the game started, left to run, and closed by its window's X."""
    loaded, _, _ = room.run(1, godot('--fixed-fps', '60', 'res://tests/run.tscn', '--', '--only=load'), OUT / 'c2_load.log', 120)
    booted, _, how = room.run(1, godot('--fixed-fps', '60', 'res://tests/run.tscn', '--', '--only=close'), OUT / 'c2_boot.log', 60)
    bad = errors((OUT / 'import.log').read_text(encoding='utf-8', errors='replace')) + errors(loaded) + errors(booted)
    files = git('ls-files', '-co', '--exclude-standard', '*.gd', '*.tscn').splitlines()
    gd, tscn = (sum(f.endswith(e) for f in files) for e in ('.gd', '.tscn'))
    got = re.search(r'TEST PASS .*?: (\d+) scripts, (\d+) scenes, (.*)', loaded)
    ok = bool(got) and (int(got[1]), int(got[2])) == (gd, tscn) and 'TESTS 1 passed, 0 failed' in booted and how == 'exit 0'
    value = f'{got[1] if got else 0} of {gd} scripts and {got[2] if got else 0} of {tscn} scenes load, with {got[3] if got else "nothing else"}; the game starts and closes: {"yes" if "TESTS 1 passed" in booted and how == "exit 0" else "NO, " + how}; {count(len(bad), "error line")}'
    return (PASS if ok and not bad else FAIL), value, bad[:8]


def c3():
    groups = ('rules', 'parts', 'story')
    with futures.ThreadPoolExecutor() as pool:
        said = '\n'.join(r[0] for r in pool.map(lambda g: room.run(1, godot('--fixed-fps', '60', 'res://tests/run.tscn', '--', f'--only={g}'), OUT / f'c3_{g}.log', 240), groups))
    passed, failed = re.findall(r'^TEST PASS  (.*)$', said, re.M), re.findall(r'^TEST FAIL  (.*)$', said, re.M)
    ends = re.findall(r'^TESTS (\d+) passed, (\d+) failed', said, re.M)
    missing = [rule for rule, test in RULES.items() if not any(test in p for p in passed)]
    bad = errors(said)
    combos = next((re.search(r'(\d+) combinations', p)[1] for p in passed if 'every part on every slot' in p), '0')
    whole = len(ends) == len(groups) and sum(int(p) for p, _ in ends) == len(passed)
    value = f'{len(passed)} passed, {len(failed)} failed; {len(RULES) - len(missing)} of {len(RULES)} rules covered, {combos} parts on slots; {count(len(bad), "error line")}'
    more = [next(p for p in passed if t in p) for r, t in RULES.items() if r not in missing]
    return (PASS if passed and whole and not failed and not missing and not bad else FAIL), value, ['FAILED ' + f for f in failed] + ['NOT COVERED: ' + m for m in missing] + bad[:5] + more


# ------------------------------------------------------------------------------------------ C4, C5, C6

def story(said):
    """Read a bot's log: (what happened, room by room), its result, and whether it really went all the way."""
    lines = re.findall(r'^BOT +([\d.]+)s  (.+?) +stuffing', said, re.M)
    got = re.search(r'^BOT RESULT (\{.*\})', said, re.M)
    result = json.loads(got[1]) if got else {}
    when = {}
    for t, what in lines:
        when.setdefault(what.split()[0] if what.split()[-1] in ('QUIET', 'FIGHT', 'WON') else what, float(t))
    order = [k for k, _ in ROOMS] + ['FAVOURITE BEATEN', 'HEART SEWN IN']
    times = [when.get(k) for k in order]
    whole = None not in times and times == sorted(times) and times[0] < 1.0 and result.get('outcome') == 'ending' and 'practice' not in said
    names = dict(ROOMS)
    walked = ', '.join(f'{names.get(k, k.lower())} {clock(when[k])}' for k in order if k in when)
    return walked, result, whole


def stats(r):
    healthy = 360 <= r['time'] <= 900 and r['sewn'] >= 4 and r['lost'] >= 2 and r['lows'] >= 2
    return (f'{clock(r["time"])} played, {r["rips"]} rips, {r["sewn"]} parts sewn on, {r["lost"]} lost, {count(r["deaths"], "death")}, lowest stuffing {r["lowest"]:.0f}, '
            f'fell below 40 {count(r["lows"], "time")}, {r["spilled"]} spilled: ' + ('a healthy run' if healthy else 'NOT a healthy run by section 7'))


def c4():
    with futures.ThreadPoolExecutor() as pool:
        runs = list(pool.map(lambda s: room.run(1, godot('--fixed-fps', '60', '--', '--autoplay', f'--seed={s}'), OUT / f'c4_seed{s}.log', 400), SEEDS))
    more, won, bad = [], 0, 0
    for s, (said, took, how) in zip(SEEDS, runs):
        walked, r, whole = story(said)
        wrong = errors(said)
        won += whole
        bad += len(wrong)
        more.append(f'seed {s}: {walked or "never started"}, {r.get("outcome", "no result (" + how + ")")}')
        if r:
            more.append(f'        {stats(r)}; {count(len(wrong), "error line")}')
        more += wrong[:5]
    return (PASS if won == len(SEEDS) and not bad else FAIL), f'{won} of {len(SEEDS)} seeds finished in the debug build, from waking in The Box to the ending; {count(bad, "error line")}', more


def c5():
    said, _, how = room.run(1, godot('--fixed-fps', '60', '--', '--autoplay', '--idle', '--seed=1'), OUT / 'c5_idle.log', 200)
    _, r, _ = story(said)
    bad = errors(said)
    if not r:
        return FAIL, f'no result ({how})', bad[:5]
    # 100 stuffing at 0.8 a second is 125 seconds.
    ok = r['outcome'] == 'died of leaking' and 124 <= r['time'] <= 127 and r['kills'] == 0
    return (PASS if ok and not bad else FAIL), f'{r["outcome"]} after {r["time"]:.1f} s, having done nothing (100 stuffing at 0.8 a second is 125 s); {count(len(bad), "error line")}', bad[:5]


def play_linux(exe):
    """The Linux build, on Linux: this machine if it is one, or the Linux inside Windows."""
    args = '--headless --fixed-fps 60 --log-file /tmp/loved_to_death.log -- --autoplay --seed=1'
    if not WINDOWS:
        return room.run(1, [exe, *args.split()], OUT / 'c6_linux.log', 400)
    there = subprocess.run(['wsl.exe', '-d', 'Ubuntu', '--', 'wslpath', '-a', exe.as_posix()], capture_output=True, text=True).stdout.strip()
    script = f'cp "{there}" /tmp/loved_to_death && chmod +x /tmp/loved_to_death && cd /tmp && uname -sm && ./loved_to_death {args}; rm -f /tmp/loved_to_death'
    return room.run(1, ['wsl.exe', '-d', 'Ubuntu', '--', 'bash', '-c', script], OUT / 'c6_linux.log', 400)


def c6(built):
    exe, elf, wrong = built
    if wrong:
        return FAIL, wrong, []
    kind = windows_program(exe)
    commit = git('rev-parse', '--short=7', 'HEAD')
    with futures.ThreadPoolExecutor() as pool:
        linux = pool.submit(play_linux, elf)
        # A windowed program prints nothing, so its log file is what gets read.
        log = OUT / 'c6_windows_game.log'
        log.unlink(missing_ok=True)
        windows = pool.submit(room.run, 1, [exe, '--headless', '--fixed-fps', '60', '--log-file', log, '--', '--autoplay', '--seed=1'], OUT / 'c6_windows.log', 400) if WINDOWS else None
        said, _, how = linux.result()
        if windows:
            windows.result()
    walked, r, whole = story(said)
    more = [f'Linux release build ({"in " if WINDOWS else ""}{said.splitlines()[0] if WINDOWS and said else "this machine"}), seed 1: {walked}, {r.get("outcome", how)}'] + ([f'        {stats(r)}'] if r else [])
    also, bad = True, errors(said)
    if windows:
        heard = log.read_text(encoding='utf-8', errors='replace') if log.exists() else ''
        w, q, also = story(heard)
        bad += errors(heard)
        more += [f'Windows release build (this PC), seed 1: {w}, {q.get("outcome", "no result")}'] + ([f'        {stats(q)}'] if q else [])
    more.append(f'LovedToDeath.exe: {kind or "NOT a 64-bit Windows program"}, {exe.stat().st_size / 1e6:.1f} MB, sha256 {sha(exe)[:16]}')
    value = f'both exported from commit {commit}; Linux release build: {"reached the ending" if whole else "DID NOT FINISH"}; Windows exe: {kind or "NOT VALID"}' + ((', and it reached the ending here too' if also else ', but it DID NOT FINISH here') if windows else '') + f'; {count(len(bad), "error line")}'
    return (PASS if whole and kind and also and not bad else FAIL), value, bad[:5] + more


# ------------------------------------------------------------------------------------------ C7, C8

def c7(built):
    """The exported game, drawing every frame in full. Alone, so that nothing else slows it."""
    exe, elf, wrong = built
    if wrong:
        return FAIL, wrong, []
    (OUT / 'benchmark.txt').unlink(missing_ok=True)
    log = OUT / 'c7_game.log'
    log.unlink(missing_ok=True)
    tell = ['--log-file', log, '--', '--benchmark', '--unseen', '--seconds=60', f'--out={(OUT / "benchmark.txt").as_posix()}']
    screen = [] if WINDOWS or os.environ.get('DISPLAY') else ['xvfb-run', '-a', '-s', '-screen 0 1920x1080x24']
    _, _, how = room.run(room.seats, [*screen, exe if WINDOWS else elf, *tell], OUT / 'c7.log', 1200)
    said = log.read_text(encoding='utf-8', errors='replace') if log.exists() else ''
    got = re.search(r'^BENCHMARK RESULT (\{.*\})', said, re.M)
    if not got:
        return FAIL, f'the benchmark did not finish ({how})', errors(said)[:5]
    size = re.search(r'resolution: \(([\d.]+), ([\d.]+)\)', said)
    full = bool(size) and (float(size[1]), float(size[2])) == (1920, 1080)
    card = re.search(r'graphics card: (.*)', said)
    data, over, more, bad = json.loads(got[1]), [], [], errors(said)
    for place, d in data.items():
        more.append(f'{place}: ' + ', '.join(f'{d[k]:,} {w}' for k, (_, w) in LIMITS.items()) + f' on average, over {d["frames"]:,} frames')
        over += [f'{place}: {d[k]:,} {w} is over {most:,}' for k, (most, w) in LIMITS.items() if d[k] > most]
    worst = {k: max(d[k] for d in data.values()) for k in LIMITS}
    value = ('at most ' + ', '.join(f'{worst[k]:,} {w} (limit {most:,})' for k, (most, w) in LIMITS.items()) + f'; {"1920x1080" if full else "NOT 1080p"}, {card[1].strip() if card else "unknown card"}; {count(len(bad), "error line")}')
    enough = all(d['frames'] > 300 for d in data.values()) and len(data) == 2
    return (PASS if full and enough and not over and not bad else FAIL), value, bad[:5] + more + over


def take_pictures(folder):
    """Have the game photograph itself. Returns what it said."""
    folder.mkdir(parents=True, exist_ok=True)

    def take(item):
        i, group = item
        time.sleep(i * 0.6)
        cmd = godot('--rendering-method', 'forward_plus', '--audio-driver', 'Dummy', '--windowed', '--resolution', '1920x1080', 'res://tests/shots.tscn', '--', '--shots', '--jpg', f'--out={folder.as_posix()}', f'--only={group}', screen=True)
        return run(cmd, OUT / f'c8_{i}.log', 240 if WINDOWS else 1200)[0]
    with futures.ThreadPoolExecutor() as pool:
        return '\n'.join(pool.map(take, enumerate(PICTURES)))


def c8():
    folder = OUT / 'shots'
    shutil.rmtree(folder, ignore_errors=True)
    said = take_pictures(folder)
    bad = errors(said)
    want = [n for names in PICTURES.values() for n in names]
    taken = {n: (size, float(c)) for n, size, c in re.findall(r'^SHOT (\S+) (\S+) contrast ([\d.]+)', said, re.M)}
    good = [n for n in want if taken.get(n, ('', 0))[0] == '1920x1080' and taken[n][1] > 0.02 and (folder / f'{n}.jpg').exists()]
    kept = [n for n in want if (ROOT / 'shots' / f'{n}.jpg').exists()]
    review = ROOT / 'shots' / 'REVIEW.md'
    scores = {}
    for row in re.findall(r'^\|(.+)\|\s*$', review.read_text(encoding='utf-8') if review.exists() else '', re.M):
        cells = [c.strip() for c in row.split('|')]
        if len(cells) >= 5 and all(re.fullmatch(r'[1-5]', c) for c in cells[1:5]):
            scores[cells[0]] = [int(c) for c in cells[1:5]]
    unscored = [s for s in SCORED if s not in scores]
    lowest = min((min(v) for v in scores.values()), default=0)
    ok = len(good) == len(kept) == len(want) and not bad and not unscored and lowest >= 4
    value = (f'{len(good)} of {len(want)} pictures taken fresh at 1920x1080, least contrast {min((c for _, c in taken.values()), default=0):.2f} (blank is 0), {count(len(bad), "error line")}; '
             f'{len(kept)} of them kept in shots/; {len(scores)} things scored in REVIEW.md, lowest score {lowest}')
    more = [f'missing or blank: {n}' for n in want if n not in good] + [f'not in shots/: {n}' for n in want if n not in kept] + [f'not scored: {u}' for u in unscored] + [f'scored below 4: {k} {v}' for k, v in scores.items() if min(v) < 4]
    return (PASS if ok else FAIL), value, bad[:5] + more[:12]


# ------------------------------------------------------------------------------------------ C9

def ask(path, raw=False):
    r = subprocess.run(['gh', 'api', f'repos/{REPO}/{path}'], capture_output=True)
    if r.returncode:
        raise RuntimeError((r.stderr or r.stdout).decode('utf-8', 'replace').strip())
    text = r.stdout.decode('utf-8', 'replace')
    return text if raw else json.loads(text)


def c9(built):
    """What GitHub's own Windows machine made of the zip that is on demo-build now."""
    try:
        tip = ask(f'branches/{BRANCH}')['commit']['sha']
        for _ in range(40):
            runs = ask(f'actions/runs?head_sha={tip}&per_page=5')['workflow_runs']
            if runs and runs[0]['status'] == 'completed':
                break
            time.sleep(15)
        if not runs:
            return FAIL, f'GitHub has not run anything for {tip[:7]} on {BRANCH}', []
        r = runs[0]
        job = ask(f'actions/runs/{r["id"]}/jobs')['jobs'][0]
        notes = ask(f'check-runs/{job["id"]}/annotations')
    except (RuntimeError, FileNotFoundError, json.JSONDecodeError) as e:
        return NOT_RUN, f'GitHub said: {e}', []
    got = next((json.loads(n['message']) for n in notes if n['annotation_level'] == 'notice' and n['message'].startswith('{')), {})
    ended = r['conclusion'] == 'success' and got.get('outcome') == 'ending'
    more = [r['html_url']] + ([f'seed {got["seed"]}: {got["outcome"]}, {stats(got)}'] if got else [n['message'] for n in notes])
    # Exports repeat byte for byte, so the zip can be compared with the game that was just built from this commit.
    same = ''
    exe = built[0]
    if exe and exe.exists():
        git('fetch', '-q', 'origin', BRANCH)
        z = OUT / ZIP
        z.write_bytes(git('show', f'{tip}:{ZIP}', text=False))
        with zipfile.ZipFile(z) as f:
            twin = hashlib.sha256(f.read('LovedToDeath.exe')).hexdigest() == sha(exe)
        z.unlink()
        same = '; that exe is byte for byte the one C6 exported' if twin else '; but that exe is NOT the one C6 exported'
        ended = ended and twin
    value = f'on {", ".join(job["labels"])} the exe from {BRANCH} ({tip[:7]}) ' + ('reached the ending' if got.get('outcome') == 'ending' else f'did not reach the ending ({r["conclusion"] or r["status"]})') + same
    return (PASS if ended else FAIL), value, more


# ------------------------------------------------------------------------------------------ putting it together

TITLES = {'C1': 'Assets rebuild from nothing', 'C2': 'Everything loads', 'C3': 'Rule tests', 'C4': 'The bot finishes, three seeds', 'C5': 'Doing nothing is fatal',
          'C6': 'Release builds', 'C7': 'Performance limits', 'C8': 'Pictures and art scores', 'C9': 'Real Windows, on GitHub'}


def main():
    asked = [a.upper() for a in sys.argv[1:]]
    if any(a not in TITLES for a in asked):
        sys.exit(__doc__)
    todo = asked or list(TITLES)
    began = time.time()
    OUT.mkdir(parents=True, exist_ok=True)
    dirty = git('status', '--porcelain')
    head = git('log', '-1', '--format=%h %s')
    print(f'Loved to Death, commit {head}' + (f' ({count(len(dirty.splitlines()), "uncommitted change")})' if dirty else ' (nothing uncommitted)'), flush=True)
    results = {}

    def note(name, check, *a):
        try:
            results[name] = check(*a)
        except Exception as e:  # a check that breaks has not passed
            results[name] = (FAIL, f'the check itself broke: {type(e).__name__}: {e}', [])
        status, value, more = results[name]
        print(f'{name} {status:<7} {TITLES[name]}: {value}', flush=True)
        for line in more:
            print('     ' + line, flush=True)

    # Alone first: these two write files that everything else reads.
    run(godot('--import'), OUT / 'import.log', 300)
    built = (None, None, 'nothing was exported')
    if {'C6', 'C7', 'C9'} & set(todo):
        exe, elf = OUT / 'win' / 'LovedToDeath.exe', OUT / 'linux' / 'LovedToDeath.x86_64'
        wrong = export('Windows', exe, OUT / 'export_windows.log') or export('Linux', elf, OUT / 'export_linux.log')
        if dirty and not wrong and 'C6' in todo:
            print('C6 needs everything committed, or its two builds belong to no commit.', flush=True)
        built = (exe, elf, wrong)

    # Side by side: nothing here is timed.
    jobs = {'C4': (c4,), 'C6': (c6, built), 'C1': (c1,), 'C5': (c5,), 'C3': (c3,), 'C2': (c2,)}
    with futures.ThreadPoolExecutor() as pool:
        waiting = []
        for name, job in jobs.items():
            if name in todo:
                waiting.append(pool.submit(note, name, *job))
                time.sleep(0.5)
        futures.wait(waiting)
    if dirty and 'C6' in results and results['C6'][0] == PASS:
        results['C6'] = (FAIL, 'there are uncommitted changes, so the builds belong to no commit', [])
        print(f'C6 {FAIL}    {results["C6"][1]}', flush=True)
    # One at a time: one is timed, one needs the graphics card, one waits for GitHub.
    for name, job in {'C7': (c7, built), 'C8': (c8,), 'C9': (c9, built)}.items():
        if name in todo:
            note(name, *job)

    print('\nID  RESULT   MEASURED')
    for name in TITLES:
        status, value, _ = results.get(name, (NOT_RUN, 'not asked for', []))
        print(f'{name}  {status:<8} {TITLES[name]}: {value}')
    passed = sum(r[0] == PASS for r in results.values())
    refused = results.get('C9', ('',))[0] == NOT_RUN
    whole = len(results) == len(TITLES) and passed + refused == len(TITLES)
    print(f'\n{passed} of {len(TITLES)} passed in {clock(time.time() - began)}.' + ('' if len(results) == len(TITLES) else ' This was only part of the check.'))
    sys.exit(0 if whole else 1)


if __name__ == '__main__':
    main()
