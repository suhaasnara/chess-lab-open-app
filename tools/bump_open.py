#!/usr/bin/env python3
"""One command for an Open pin bump (roadmap #482): every step, in order, stopping at the first failure.

  python3 -I tools/bump_open.py <full 40-character Open commit>
  python3 -I tools/bump_open.py <commit> --no-build     the pin, the copy and the repo scan only (no Xcode)

Steps:
  1. tools/fetch_open.py --pin <commit>       record the commit and its files' hashes in tools/open-pin.json
  2. tools/fetch_open.py                      copy the site to www/ and build the watch's sets
  3. npx cap sync ios                         copy www/ into the iPhone app (ios/App/App/public/)
  4. the App and Watch compile checks         as .claude/agents/xcode-check.md runs them (never -sdk); logs in build/bump/
  5. tools/guard/app_guard.py build           the leak guard on the built App.app
  6. tools/check_bundle.py                    the built App.app carries exactly the new pin
  7. tools/guard/app_guard.py all             the repo and history scans

It also says what's easy to miss: whether the watch's puzzles changed (the set files' hashes), and whether Open's own
privacy_guard.py moved at this commit (tools/guard/privacy_guard.py is a pinned copy: if Open widened an allowance for
a new file, the build scan here fails until the copy and PIN.json are updated together, in their own commit).

It commits nothing: the pin goes in its own commit, by hand (the command is printed at the end). Exit 0 when every step
passed, 1 at the first failure (the steps before it have already run: tools/open-pin.json is changed).
"""
import hashlib
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
LOGS = os.path.join(ROOT, 'build', 'bump')
DERIVED = os.path.join(ROOT, 'build', 'DerivedData')
APP = os.path.join(DERIVED, 'Build', 'Products', 'Debug-iphonesimulator', 'App.app')
MANIFEST = os.path.join(ROOT, 'ios', 'App', 'Watch', 'Sets', 'manifest.json')
GUARD_COPY = os.path.join(HERE, 'guard', 'privacy_guard.py')
OPEN_GUARD = os.path.join(ROOT, 'build', 'open', 'tools', 'privacy_guard.py')   # fetch_open.py's checkout
PY = [sys.executable, '-I']


def say(msg):
    print(msg, flush=True)


def run(name, cmd, log=None):
    """run one step; its output goes to the screen, or to a log file (then only the tail on failure)"""
    say(f'\n== {name}')
    if log:
        os.makedirs(LOGS, exist_ok=True)
        path = os.path.join(LOGS, log)
        with open(path, 'w') as f:
            r = subprocess.run(cmd, cwd=ROOT, stdout=f, stderr=subprocess.STDOUT)
        text = open(path, errors='replace').read()
        hits = sorted({l.strip() for l in text.splitlines()
                       if re.search(r'(error|warning):', l) and 'ld: warning: ignoring duplicate' not in l})
        for h in hits[:30]:
            say('   ' + h)
        if r.returncode:
            if not hits:
                say('\n'.join('   ' + l for l in text.splitlines()[-30:]))
            say(f'FAILED: {name} (exit {r.returncode}; the whole log is {os.path.relpath(path, ROOT)})')
            return False
        say(f'   ok ({os.path.relpath(path, ROOT)})')
        return True
    r = subprocess.run(cmd, cwd=ROOT)
    if r.returncode:
        say(f'FAILED: {name} (exit {r.returncode})')
        return False
    return True


def set_hashes():
    try:
        m = json.load(open(MANIFEST))
        return {k: v.get('sha256') for k, v in m.get('files', {}).items()}
    except (OSError, ValueError):
        return None


def sha(path):
    return hashlib.sha256(open(path, 'rb').read()).hexdigest()


def xcode(scheme, dest):
    return ['xcodebuild', '-project', 'ios/App/App.xcodeproj', '-scheme', scheme, '-configuration', 'Debug',
            '-destination', dest, '-derivedDataPath', DERIVED, 'CODE_SIGNING_ALLOWED=NO', 'build']


def main(argv):
    args = [a for a in argv if not a.startswith('--')]
    flags = {a for a in argv if a.startswith('--')}
    if len(args) != 1 or not re.fullmatch(r'[0-9a-f]{40}', args[0]) or flags - {'--no-build'}:
        say(__doc__)
        return 1
    commit, build = args[0], '--no-build' not in flags
    before = set_hashes()

    if not run('pin', PY + ['tools/fetch_open.py', '--pin', commit]):
        return 1
    if not run('copy the site and build the watch sets', PY + ['tools/fetch_open.py']):
        return 1

    after = set_hashes()
    if before is None or after is None:
        sets = 'the watch sets were built (nothing to compare them with)'
    elif before == after:
        sets = 'the watch sets hold the same puzzles as before'
    else:
        sets = 'the watch sets CHANGED: ' + ', '.join(sorted(k for k in set(before) | set(after) if before.get(k) != after.get(k)))
    say('   ' + sets)

    guard_note = None
    if os.path.exists(OPEN_GUARD) and sha(OPEN_GUARD) != sha(GUARD_COPY):
        guard_note = (f'Open\'s privacy_guard.py differs from the copy in tools/guard/ at this commit. If the build scan '
                      f'fails on a file Open allows, copy {os.path.relpath(OPEN_GUARD, ROOT)} over tools/guard/privacy_guard.py '
                      f'and set PIN.json\'s commit and sha256 together, in their own commit; then app_guard.py canary.')
        say('   note: ' + guard_note)

    if not run('npx cap sync ios', ['npx', 'cap', 'sync', 'ios'], log='cap-sync.log'):
        return 1
    if build:
        if not run('compile: App (iOS Simulator)', xcode('App', 'generic/platform=iOS Simulator'), log='xc-app.log'):
            return 1
        if not run('compile: Watch (watchOS Simulator)', xcode('Watch', 'generic/platform=watchOS Simulator'), log='xc-watch.log'):
            return 1
        if not run('leak guard: the build', PY + ['tools/guard/app_guard.py', 'build', APP]):
            if guard_note:
                say('   ' + guard_note)
            return 1
        if not run('check_bundle: the build carries the new pin', PY + ['tools/check_bundle.py', APP]):
            return 1
    if not run('leak guard: the repo and its history', PY + ['tools/guard/app_guard.py', 'all']):
        return 1

    say(f'\nEvery step passed for Open {commit[:7]}' + ('' if build else ' (no Xcode build: --no-build)') + f'; {sets}.')
    say('Commit the pin on its own:')
    say(f'  git add tools/open-pin.json && git commit -m "Pin Open {commit[:7]}"')
    return 0


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except KeyboardInterrupt:
        sys.exit(1)
    except Exception as e:                                    # fail closed
        say(f'bump_open FAILED: {e!r}')
        sys.exit(1)
