#!/usr/bin/env python3
# tools/check.py game tests [-v]: what doesn't parse in the given folders, as file:line and why. What only follows from others
# comes last. New classes are only known after `godot --headless --path . --import`, which this does first.
import collections, concurrent.futures, pathlib, re, subprocess, sys
GODOT = str(pathlib.Path.home() / '.local/share/godot-test/bin/Godot_v4.8-stable_linux.x86_64')
ROOT = str(pathlib.Path(__file__).resolve().parent.parent)
run = lambda *args: subprocess.run([GODOT, '--headless', '--path', ROOT, *args], capture_output=True, text=True, timeout=200)
run('--import')
files = [p for d in sys.argv[1:] if d[0] != '-' for p in ([pathlib.Path(ROOT, d)] if d.endswith('.gd') else pathlib.Path(ROOT, d).rglob('*.gd'))]
def look(path):
    out = run('--check-only', '--script', str(path))
    return re.findall(r'SCRIPT ERROR: (?:Parse|Compile) Error: (.*)\n\s+at: \S+ \(res://(.*?)\)', out.stdout + out.stderr)
found = set()
with concurrent.futures.ThreadPoolExecutor(12) as pool:
    for some in pool.map(look, files): found.update(some)
FOLLOWS = ('Could not resolve', 'Cannot infer', 'Could not parse global', 'Failed to compile depended')
def place(one):
    name, line = one[1].rsplit(':', 1)
    return name, int(line)
first = sorted((e for e in found if not e[0].startswith(FOLLOWS)), key=place)
rest = sorted((e for e in found if e[0].startswith(FOLLOWS)), key=place)
for why, at in first: print(at, why)
print(len(rest), 'that follow')
if '-v' in sys.argv or len(rest) < 25:
    for why, at in rest: print(' ', at, why)
sys.exit(bool(found))
