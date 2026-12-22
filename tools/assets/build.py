"""Rebuilds everything in assets/ from nothing, spreading the models over several processes.

  uv run --no-project --python 3.13 --with bpy==5.3.1 python tools/assets/build.py
  ... build.py --only bear        just the models whose name starts with "bear"
  ... build.py --only textures    or audio, characters, level
"""
import argparse
import os
import subprocess
import sys
import time

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
GROUPS = ('textures', 'audio', 'characters', 'level')


def folder(out, kind):
    d = os.path.join(out, {'characters': 'parts'}.get(kind, kind)).replace('\\', '/')
    os.makedirs(d, exist_ok=True)
    return d


def model_names(group):
    """Read names without importing Blender, so the parent process stays light."""
    path = os.path.join(HERE, group + '.py')
    if not os.path.exists(path):
        return []
    src = open(path, encoding='utf-8').read()
    body = src.split('PARTS = {f.__name__: f for f in (')[1].split(')}')[0]
    return [n.strip() for n in body.replace('\n', ' ').split(',') if n.strip()]


def work(out, jobs):
    """Run inside a worker: jobs are 'group:name'."""
    for job in jobs:
        group, name = job.split(':')
        if group in ('textures', 'audio'):
            __import__({'textures': 'fabrics', 'audio': 'sounds'}[group]).build(folder(out, group))
        else:
            __import__(group).build(folder(out, group), [name])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--only', default=None)
    ap.add_argument('--out', default=os.path.join(ROOT, 'assets'))
    ap.add_argument('--workers', type=int, default=max(1, min(6, (os.cpu_count() or 2) // 2)))
    ap.add_argument('--jobs', default=None, help='internal')
    a = ap.parse_args()
    if a.jobs:
        return work(a.out, a.jobs.split(','))
    t0 = time.time()
    jobs = []
    for g in ('textures', 'audio'):
        if a.only in (None, g) and os.path.exists(os.path.join(HERE, {'textures': 'fabrics', 'audio': 'sounds'}[g] + '.py')):
            jobs.append(f'{g}:all')
    for g in ('characters', 'level'):
        jobs += [f'{g}:{n}' for n in model_names(g) if a.only in (None, g) or (a.only not in GROUPS and n.startswith(a.only))]
    if not jobs:
        sys.exit(f'nothing matches --only {a.only}')
    n = min(a.workers, len(jobs))
    procs = [subprocess.Popen([sys.executable, __file__, '--out', a.out, '--jobs', ','.join(jobs[i::n])],
                              stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, encoding='utf-8', errors='replace') for i in range(n)]
    bad = 0
    for p in procs:
        text, _ = p.communicate()
        bad += p.returncode != 0
        for line in text.splitlines():
            if line.startswith(('MODEL', 'TEXTURE', 'AUDIO')) or p.returncode:
                print(line)
    if bad:
        sys.exit(f'ASSETS FAILED: {bad} worker(s)')
    print(f'ASSETS OK: {len(jobs)} jobs, {n} workers, {time.time() - t0:.0f} s', flush=True)


if __name__ == '__main__':
    main()
