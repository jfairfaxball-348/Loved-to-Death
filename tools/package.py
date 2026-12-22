"""Builds LovedToDeath-win64.zip from the current commit, and can put it on the demo-build branch.

  python tools/package.py              export the game, zip it, check what is inside
  python tools/package.py --publish    the same, then push it to demo-build

The branch holds only the zip, the Windows test that plays it, and a note. The source stays on main.
"""
import argparse
import hashlib
import sys
import zipfile
from pathlib import Path

from common import BRANCH, BUILD, LINK, REPO, ROOT, ZIP, export, git, windows_program

RELEASE = ROOT / 'tools' / 'release'
WORKFLOW = '.github/workflows/windows.yml'
NOTE = f'''# Loved to Death: the finished demo

This branch only holds the Windows game, ready to play: [{ZIP}]({LINK}).

The source, and how to play, are on the [main branch](https://github.com/{REPO}).
'''


def build(out):
    exe = BUILD / 'win' / 'LovedToDeath.exe'
    wrong = export('Windows', exe, BUILD / 'export_windows.log')
    if wrong:
        sys.exit('the export failed: ' + wrong)
    kind = windows_program(exe)
    if not kind:
        sys.exit('the export is not a 64-bit Windows program')
    # The commit's own date, so that packing the same commit twice gives the same file.
    y, mo, d, h, mi, s = map(int, git('log', '-1', '--format=%cd', '--date=format:%Y %m %d %H %M %S').split())
    commit = git('rev-parse', '--short=7', 'HEAD')
    with zipfile.ZipFile(out, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for name in ('LovedToDeath.exe', 'Benchmark.bat', 'READ ME.txt'):
            data = exe.read_bytes() if name.endswith('.exe') else (RELEASE / name).read_text(encoding='utf-8').replace('{commit}', commit).replace('\n', '\r\n').encode('ascii')
            info = zipfile.ZipInfo(name, (y, mo, d, h, mi, s - s % 2))
            info.compress_type = zipfile.ZIP_DEFLATED
            info.external_attr = 0o644 << 16
            z.writestr(info, data)
    print(f'exported from {commit}: {kind}, {exe.stat().st_size / 1e6:.1f} MB, sha256 {hashlib.sha256(exe.read_bytes()).hexdigest()[:16]}')
    with zipfile.ZipFile(out) as z:
        if z.testzip():
            sys.exit('the zip is damaged')
        print(f'{out.name}: {out.stat().st_size / 1e6:.1f} MB, holding ' + ', '.join(f'{i.filename} ({i.file_size:,} bytes)' for i in z.infolist()))


def publish(out):
    """Make the commit without touching the working folder, then push it."""
    index = {'GIT_INDEX_FILE': str(BUILD / 'demo.index')}
    Path(index['GIT_INDEX_FILE']).unlink(missing_ok=True)
    note = BUILD / 'demo_note.md'
    note.write_text(NOTE, encoding='utf-8', newline='\n')
    for path, file in ((ZIP, out), (WORKFLOW, None), ('README.md', note)):
        blob = git('hash-object', '-w', '--no-filters', file) if file else git('rev-parse', f'HEAD:{path}')
        git('update-index', '--add', '--cacheinfo', f'100644,{blob},{path}', env=index)
    tree = git('write-tree', env=index)
    git('fetch', '-q', 'origin')
    try:
        before = git('rev-parse', '--verify', '-q', f'refs/remotes/origin/{BRANCH}')
    except RuntimeError:
        before = ''
    if before and git('rev-parse', before + '^{tree}') == tree:
        print(f'{BRANCH} already holds exactly this')
        return
    credit = git('log', '-1', '--format=%(trailers:only,unfold)')
    words = f'The demo, built from {git("rev-parse", "--short=7", "HEAD")}\n' + (f'\n{credit}\n' if credit else '')
    commit = git('commit-tree', tree, *(['-p', before] if before else []), feed=words.encode())
    git('push', '-q', 'origin', f'{commit}:refs/heads/{BRANCH}')
    git('fetch', '-q', 'origin')
    print(f'pushed {commit[:7]} to {BRANCH}\n{LINK}')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--publish', action='store_true')
    a = ap.parse_args()
    if git('status', '--porcelain'):
        sys.exit('there are uncommitted changes, so this could not be traced back to a commit')
    out = BUILD / ZIP
    build(out)
    if a.publish:
        publish(out)


if __name__ == '__main__':
    main()
