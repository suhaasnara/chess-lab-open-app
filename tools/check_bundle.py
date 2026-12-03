#!/usr/bin/env python3
"""Check that a built app carries exactly the pinned Open: the site and the watch's puzzle sets.

  python3 -I tools/check_bundle.py build/archives/ThinkAhead-1.0-<build>.xcarchive/Products/Applications/App.app

Why (3 Dec 2026 review): www/, ios/App/App/public/ and ios/App/Watch/Sets/ are generated and gitignored. If
`tools/fetch_open.py` or `npx cap sync ios` is skipped after a pin change (or a fresh worktree keeps an old copy), the
build succeeds, the leak guard passes, and the app ships an older site and older sets than tools/open-pin.json says.
This compares the built App.app with the pin, file by file (SHA-256):
- App.app/public/ must hold every pinned file, unchanged. index.html is compared with its `__V__` filled in by the short
  commit, as fetch_open.py does. Capacitor's own cordova.js and cordova_plugins.js are the only extra files allowed.
- the watch app's manifest.json must name the pinned commit, and each set file must match the manifest's hash.
Exit 0 when it all matches, 1 otherwise. Read-only; run it with the leak guard's build scan before installing or
uploading a build.
"""
import hashlib
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PIN = os.path.join(HERE, 'open-pin.json')
EXTRA_OK = {'cordova.js', 'cordova_plugins.js'}        # written by `npx cap sync`, not part of Open


def sha(data):
    return hashlib.sha256(data).hexdigest()


def find_app(path):
    if path.endswith('.app') and os.path.isdir(path):
        return path
    for dp, dn, _ in os.walk(path):
        for d in dn:
            if d == 'App.app':
                return os.path.join(dp, d)
    return None


def check(app, pin):
    bad = []
    short = pin['commit'][:7]
    public = os.path.join(app, 'public')
    if not os.path.isdir(public):
        return [f'no public/ folder in {app}']
    got = {}
    for dp, dn, fn in os.walk(public):
        dn[:] = [d for d in dn if not d.startswith('.')]
        for f in fn:
            if f.startswith('.'):
                continue
            p = os.path.join(dp, f)
            got[os.path.relpath(p, public).replace(os.sep, '/')] = open(p, 'rb').read()
    want = pin['files']
    for rel in sorted(want):
        if rel not in got:
            bad.append(f'site: {rel} is pinned but missing')
            continue
        data = got[rel]
        if rel == 'index.html':
            if short.encode() not in data:
                bad.append(f'site: index.html is not filled in for {short} (another Open build?)')
                continue
            data = data.replace(short.encode(), b'__V__')
        if sha(data) != want[rel]:
            bad.append(f'site: {rel} differs from the pin')
    for rel in sorted(set(got) - set(want) - EXTRA_OK):
        bad.append(f'site: {rel} is not in the pin')

    watch = os.path.join(app, 'Watch', 'Watch.app')
    if not os.path.isdir(watch):
        bad.append('watch: no Watch/Watch.app in the build')
        return bad
    try:
        man = json.load(open(os.path.join(watch, 'manifest.json')))
    except Exception as e:
        bad.append(f'watch: manifest.json unreadable ({e})')
        return bad
    if man.get('commit') != short:
        bad.append(f'watch: the sets are from Open {man.get("commit")}, the pin is {short}')
    for name, f in sorted((man.get('files') or {}).items()):
        p = os.path.join(watch, name)
        if not os.path.isfile(p):
            bad.append(f'watch: {name} is missing')
        elif sha(open(p, 'rb').read()) != f.get('sha256'):
            bad.append(f'watch: {name} differs from its manifest')
    return bad


def main(argv):
    if len(argv) != 1:
        print(__doc__)
        return 1
    app = find_app(argv[0])
    if not app:
        print(f'check_bundle FAILED: no App.app at {argv[0]}')
        return 1
    pin = json.load(open(PIN))
    bad = check(app, pin)
    if bad:
        print(f'check_bundle FAILED: {app} does not carry Open {pin["commit"][:7]} as pinned:')
        for b in bad[:40]:
            print('  ' + b)
        if len(bad) > 40:
            print(f'  … and {len(bad) - 40} more')
        print('Run python3 -I tools/fetch_open.py, then npx cap sync ios, then build again.')
        return 1
    print(f'Bundle: {app} carries Open {pin["commit"][:7]} as pinned ({len(pin["files"])} site files, the watch sets).')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except Exception as e:                                    # fail closed
        print(f'check_bundle FAILED: {e!r}')
        sys.exit(1)
