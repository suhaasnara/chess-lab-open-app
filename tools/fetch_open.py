#!/usr/bin/env python3
"""Copy a pinned build of Chess Lab Open into www/, the folder Capacitor bundles into the iPhone app.

Design: docs/01-design.md §1.1. The app ships the site, it doesn't load it from the web, so every app build carries
exactly one Open commit: tools/open-pin.json says which, and the SHA-256 of every file it copies. A file that differs
from the pin, is missing, or isn't in the pin stops the copy (exit 1), so a build can't silently carry other bytes.

  python3 -I tools/fetch_open.py                  fetch the pinned commit, check every file, copy site/ to www/
  python3 -I tools/fetch_open.py --pin COMMIT     move the pin to COMMIT (a full 40-character SHA; GitHub fetches no
                                                  short ones) and
                                                  record its files' hashes; then run without --pin to copy

The Open checkout is kept in build/open/ (gitignored) and reused. www/ is generated and gitignored: run this before
`npx cap sync ios`. It also builds the Apple Watch sets with the pinned Open's own tools/build_watch_sets.js (Node), into
ios/App/Watch/Sets/ (bundled in the watch app; gitignored), and the test fixture the watch's Swift tests compare
against, build/watch-sets-fixture.json. The one change made to the copy: index.html's cache-busting `__V__` (filled in by Open's own deploy)
becomes the short commit, as on the website.
"""
import hashlib
import json
import os
import shutil
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
PIN = os.path.join(HERE, 'open-pin.json')
CHECKOUT = os.path.join(ROOT, 'build', 'open')
WWW = os.path.join(ROOT, 'www')
SETS = os.path.join(ROOT, 'ios', 'App', 'Watch', 'Sets')
FIXTURE = os.path.join(ROOT, 'build', 'watch-sets-fixture.json')
REPO = 'https://github.com/suhaasnara/chess-lab-open'


def git(*args):
    r = subprocess.run(['git', '-C', CHECKOUT] + list(args), capture_output=True, text=True)
    if r.returncode:
        raise RuntimeError(f'git {" ".join(args[:2])} failed: {r.stderr.strip()[:300]}')
    return r.stdout.strip()


def checkout(commit):
    if not os.path.isdir(os.path.join(CHECKOUT, '.git')):
        os.makedirs(CHECKOUT, exist_ok=True)
        git('init', '-q')
    git('fetch', '-q', '--depth', '1', REPO, commit)
    git('checkout', '-q', '--force', 'FETCH_HEAD')
    git('clean', '-q', '-d', '-x', '--force')
    return git('rev-parse', 'HEAD')


def site_files(root):
    out = {}
    for dp, dn, fn in os.walk(root):
        dn[:] = sorted(d for d in dn if not d.startswith('.'))
        for f in sorted(fn):
            if f.startswith('.'):
                continue
            p = os.path.join(dp, f)
            if os.path.islink(p):
                raise RuntimeError(f'a symlink in Open\'s site/: {os.path.relpath(p, root)}')
            out[os.path.relpath(p, root).replace(os.sep, '/')] = hashlib.sha256(open(p, 'rb').read()).hexdigest()
    return out


def main(argv):
    if argv[:1] == ['--pin']:
        if len(argv) != 2:
            print(__doc__); return 1
        if len(argv[1]) != 40:
            print('--pin needs the full 40-character commit SHA'); return 1
        head = checkout(argv[1])
        files = site_files(os.path.join(CHECKOUT, 'site'))
        json.dump({'_about': 'The Chess Lab Open build bundled in the app (www/), copied by tools/fetch_open.py. '
                             'Change it only with that script\'s --pin, in its own commit.',
                   'repo': REPO, 'commit': head, 'files': files}, open(PIN, 'w'), indent=1, sort_keys=True)
        open(PIN, 'a').write('\n')
        print(f'Pinned Open {head[:7]}: {len(files)} files. Now run tools/fetch_open.py to copy them.')
        return 0
    if argv:
        print(__doc__); return 1
    pin = json.load(open(PIN))
    head = checkout(pin['commit'])
    if head != pin['commit']:
        print(f'fetch_open FAILED: got {head}, pinned {pin["commit"]}'); return 1
    site = os.path.join(CHECKOUT, 'site')
    got, want = site_files(site), pin['files']
    bad = [f'{p}: differs from the pin' for p in sorted(set(got) & set(want)) if got[p] != want[p]]
    bad += [f'{p}: pinned but missing' for p in sorted(set(want) - set(got))]
    bad += [f'{p}: not in the pin' for p in sorted(set(got) - set(want))]
    if bad:
        print('fetch_open FAILED: Open\'s files don\'t match tools/open-pin.json:')
        for b in bad[:40]:
            print('  ' + b)
        return 1
    tmp = WWW + '.tmp'
    shutil.rmtree(tmp, ignore_errors=True)
    shutil.copytree(site, tmp)
    ix = os.path.join(tmp, 'index.html')
    html = open(ix).read()
    if '__V__' not in html:
        print('fetch_open FAILED: index.html has no __V__ to fill in (has Open changed how it versions its links?)'); return 1
    open(ix, 'w').write(html.replace('__V__', head[:7]))
    shutil.rmtree(WWW, ignore_errors=True)
    os.replace(tmp, WWW)
    size = sum(os.path.getsize(os.path.join(dp, f)) for dp, _, fn in os.walk(WWW) for f in fn)
    print(f'www/: Chess Lab Open {head[:7]}, {len(got)} files, {size / 1e6:.1f} MB, every file as pinned.')
    r = subprocess.run(['node', os.path.join(CHECKOUT, 'tools', 'build_watch_sets.js'), '--out', SETS, '--fixture', FIXTURE],
                       capture_output=True, text=True)
    print(r.stdout.rstrip())
    if r.returncode:
        print('fetch_open FAILED: the watch sets did not build: ' + r.stderr.strip()[-500:]); return 1
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except Exception as e:
        print(f'fetch_open FAILED: {e}')
        sys.exit(1)
