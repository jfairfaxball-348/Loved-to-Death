"""What check.py and package.py share: where the tools are, how to run them, and how to read what they say."""
import os
import re
import shutil
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
BUILD = ROOT / 'build'
WINDOWS = os.name == 'nt'
TOOLS = Path.home() / 'tools'
GODOT = TOOLS / 'godot-4.8' / 'godot_console.exe' if WINDOWS else TOOLS / 'godot'
REPO = 'jfairfaxball-348/Loved-to-Death'
BRANCH = 'demo-build'
ZIP = 'LovedToDeath-win64.zip'
LINK = f'https://github.com/{REPO}/raw/{BRANCH}/{ZIP}'

ENV = dict(os.environ)
if WINDOWS:
    # uv's default folders are under %APPDATA%, which a packaged app can't write to normally (see env.sh).
    ENV.update(UV_PYTHON_INSTALL_DIR=(TOOLS / 'uv-python').as_posix(), UV_CACHE_DIR=(TOOLS / 'uv-cache').as_posix())

# Godot exits with 0 whatever happens, so its words are what count.
BAD = re.compile(r'SCRIPT ERROR|Parse Error|Compile Error|ERROR:')
# Lines that may be ignored: the exact line, and why. There are none.
ALLOWED: dict[str, str] = {}


def blender(*args):
    uv = shutil.which('uv') or str(Path.home() / '.local' / 'bin' / 'uv')
    return [uv, 'run', '--no-project', '--python', '3.13', '--with', 'bpy==5.3.1', 'python', *map(str, args)]


def run(cmd, log, limit, cwd=ROOT, env=None):
    """Run something with everything it says going to a log. Returns (what it said, seconds, how it went)."""
    log = Path(log)
    log.parent.mkdir(parents=True, exist_ok=True)
    began = time.time()
    with open(log, 'wb') as f:
        p = subprocess.Popen([str(c) for c in cmd], cwd=cwd, env=env or ENV, stdin=subprocess.DEVNULL, stdout=f, stderr=subprocess.STDOUT)
        try:
            how = f'exit {p.wait(timeout=limit)}'
        except subprocess.TimeoutExpired:
            stop(p)
            how = f'stopped after {limit} s'
    return log.read_text(encoding='utf-8', errors='replace'), time.time() - began, how


def stop(p):
    """End a program and whatever it started."""
    if WINDOWS:
        subprocess.run(['taskkill', '/F', '/T', '/PID', str(p.pid)], capture_output=True)
    else:
        p.kill()
    p.wait()


def errors(text):
    return [line.strip() for line in text.splitlines() if BAD.search(line) and line.strip() not in ALLOWED]


def godot(*args, project=ROOT, screen=False):
    """The command for Godot. With a screen it draws for real; on a machine without one, on a virtual screen."""
    cmd = [GODOT] if screen else [GODOT, '--headless']
    if screen and not WINDOWS and not os.environ.get('DISPLAY'):
        cmd = ['xvfb-run', '-a', '-s', '-screen 0 1920x1080x24'] + cmd
    return [*cmd, '--path', project, *args]


def git(*args, env=None, text=True, feed=None):
    r = subprocess.run(['git', *map(str, args)], cwd=ROOT, env={**ENV, **(env or {})}, capture_output=True, input=feed)
    if r.returncode:
        raise RuntimeError(f'git {args[0]}: ' + r.stderr.decode('utf-8', 'replace').strip())
    return r.stdout.decode('utf-8', 'replace').strip() if text else r.stdout


def export(preset, out, log):
    """Export a release build. Returns what went wrong, if anything did."""
    out = Path(out)
    out.parent.mkdir(parents=True, exist_ok=True)
    out.unlink(missing_ok=True)
    said, _, how = run(godot('--export-release', preset, out), log, 180)
    bad = errors(said)
    if bad:
        return bad[0]
    if not out.exists() or out.stat().st_size < 50_000_000:
        return f'no {out.name} came out ({how})'
    return ''


def windows_program(path):
    """Read a file's headers. Returns what kind of Windows program it is, or '' if it isn't a 64-bit one."""
    with open(path, 'rb') as f:
        b = f.read(4096)
    at = int.from_bytes(b[0x3C:0x40], 'little')
    if b[:2] != b'MZ' or b[at:at + 4] != b'PE\0\0':
        return ''
    machine, magic = int.from_bytes(b[at + 4:at + 6], 'little'), int.from_bytes(b[at + 24:at + 26], 'little')
    return '64-bit Windows program (PE32+, x86-64)' if (machine, magic) == (0x8664, 0x20B) else ''


if __name__ == '__main__':
    sys.exit('this file is only for check.py and package.py')
