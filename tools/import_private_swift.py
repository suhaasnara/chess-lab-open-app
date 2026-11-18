#!/usr/bin/env python3
"""Bring Swift over from the private watch app, safely (docs/03-leak-prevention.md §5).

  python3 -I tools/import_private_swift.py PRIVATE_APP_CHECKOUT STAGING_DIR

PRIVATE_APP_CHECKOUT is a local checkout of the private app (never named in this repo); STAGING_DIR is a scratch
folder outside this repo. Nothing is written into this repo: the staged files are the starting point for files written
here by hand, and the leak guard covers whatever is committed.

What it does, failing closed at each step:
  1. Copies the whole private watch source folder to STAGING_DIR/all and runs the leak guard on it. The guard must
     FAIL there, with denylist hits (private book titles or ids): proof that the denylist knows the private watch's
     words. If it passes, the denylist has a gap and nothing is imported.
  2. Copies only ALLOWLIST (by path) to STAGING_DIR/import and runs the guard there. It must PASS.
  3. Prints each staged file's SHA-256 and the private commit, for the provenance note in the PR.

Never copied: .git, asset catalogs (the alpha pieces), screenshots, entitlements, the Xcode project, and every file not
on the allowlist (the private home screen, store and Calculation screen name the private sets).
"""
import hashlib
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
GUARD = os.path.join(HERE, 'guard', 'app_guard.py')
WATCH_DIR = 'ios/App/WatchSources'
ALLOWLIST = [
    'ios/App/WatchSources/Board.swift',        # the move generator and the board, line, Next and Crown views
    'ios/App/WatchSources/TacticView.swift',   # the tactics flow
    'ios/App/WatchSources/BlindView.swift',    # Blind tactics (PR 11)
    'ios/App/WatchSources/Palette.swift',      # the colours (Open's tokens, colour direction A)
    'ios/App/App/WatchBridgePlugin.swift',     # the WatchConnectivity bridge (PR 12)
]
DENY_TAGS = ('[phrase]', '[dotted]', '[id]', '[file]', '[svg]', 'a private name')


def guard(folder):
    r = subprocess.run([sys.executable, '-I', GUARD, 'repo', folder], capture_output=True, text=True)
    return r.returncode, r.stdout


def main(argv):
    if len(argv) != 2:
        print(__doc__); return 1
    src, stage = (os.path.abspath(a) for a in argv)
    if os.path.commonpath([stage, ROOT]) == ROOT:
        print('import FAILED: the staging folder must be outside this repo'); return 1
    if not os.path.isdir(os.path.join(src, WATCH_DIR)):
        print(f'import FAILED: no {WATCH_DIR} in {src}'); return 1
    commit = subprocess.run(['git', '-C', src, 'rev-parse', '--short', 'HEAD'], capture_output=True, text=True).stdout.strip()
    shutil.rmtree(stage, ignore_errors=True)

    every = os.path.join(stage, 'all')
    shutil.copytree(os.path.join(src, WATCH_DIR), every, ignore=shutil.ignore_patterns('.*'))
    code, out = guard(every)
    hits = [l for l in out.splitlines() if any(t in l for t in DENY_TAGS)]
    if code == 0 or not hits:
        print('import FAILED: the guard does not catch the private watch sources; the denylist has a gap')
        print(out); return 1
    print(f'1. The guard fails on the whole private watch folder, as it must ({len(hits)} denylist hits).')

    imp = os.path.join(stage, 'import')
    os.makedirs(imp)
    for rel in ALLOWLIST:
        p = os.path.join(src, rel)
        if not os.path.isfile(p):
            print(f'import FAILED: {rel} is missing'); return 1
        shutil.copy2(p, os.path.join(imp, os.path.basename(rel)))
    code, out = guard(imp)
    if code != 0:
        print('import FAILED: the guard does not pass the allowlisted files:'); print(out); return 1
    print(f'2. The guard passes the {len(ALLOWLIST)} allowlisted files.')
    print(f'3. Staged from the private app at {commit or "?"} into {imp}:')
    for rel in ALLOWLIST:
        b = open(os.path.join(imp, os.path.basename(rel)), 'rb').read()
        print(f'   {os.path.basename(rel):28} {hashlib.sha256(b).hexdigest()[:16]}  {b.count(chr(10).encode())} lines')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except Exception as e:
        print(f'import FAILED: {e!r}')
        sys.exit(1)
