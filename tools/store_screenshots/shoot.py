#!/usr/bin/env python3
"""Takes the App Store screenshots in the simulators (roadmap CLR-545); docs/10-store-listing.md says what goes where.

    python3 -I tools/store_screenshots/shoot.py [--no-build] [--no-state] [--only iphone69,iphone63,ipad,watch]

Needs www/ (tools/fetch_open.py at the pinned Open) and Open's Playwright for the demo state (demo_state.js says
where it looks). Steps, all local and free:
  1. the made-up progress (demo_state.js -> build/store/demo-state.json), unless --no-state;
  2. a Debug simulator build of the App scheme (with the watch app), unless --no-build;
  3. its own simulators, made once ("TA Store ..."), so no one's simulator is touched: iPhone 18 Pro Max (6.9",
     1320x2868), iPhone 18 Pro (6.3", 1206x2622), iPad Pro 13" (2064x2752), Apple Watch Ultra 4 (422x514);
  4. each one: a clean install, the status bar at 9:41 with full bars, light mode, the demo state in through the
     Debug-only -demoState hook (WatchBridgePlugin.swift), then each page opened by its thinkahead:// link and shot
     with `simctl io screenshot`. The watch app opens a set with its Debug -open argument.
Out: build/store/screenshots/<device>/NN-name.png (gitignored), at the exact pixel size App Store Connect takes.
No marketing text is drawn on them (docs/07: plain app screens).
"""
import argparse
import json
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
HERE = Path(__file__).resolve().parent
OUT = ROOT / 'build/store'
DERIVED = ROOT / 'build/DerivedData-store'
APP = DERIVED / 'Build/Products/Debug-iphonesimulator/App.app'
WATCH_APP = APP / 'Watch/Watch.app'
BUNDLE = 'com.suhaasnarayanan.chessopen'
WATCH_BUNDLE = 'com.suhaasnarayanan.chessopen.watchkitapp'
IOS = 'com.apple.CoreSimulator.SimRuntime.iOS-27-2'
WATCHOS = 'com.apple.CoreSimulator.SimRuntime.watchOS-27-2'
DEVICES = {   # key: (simulator name, device type, runtime, expected pixel size)
    'iphone69': ('TA Store iPhone 6.9', 'iPhone-18-Pro-Max', IOS, (1320, 2868)),
    'iphone63': ('TA Store iPhone 6.3', 'iPhone-18-Pro', IOS, (1206, 2622)),
    'ipad': ('TA Store iPad 13', 'iPad-Pro-13-inch-M5-12GB', IOS, (2064, 2752)),
    'watch': ('TA Store Watch', 'Apple-Watch-Ultra-4-49mm', WATCHOS, (422, 514)),
}
# The phone and iPad shots, in App Store order: (file name, the screen helper.js opens, seconds to settle: generous, since the helper waits for the page, then holds
# its scroll for about 3 s, and a busy simulator is slower). Each is a fresh
# launch with -demoPage (a thinkahead:// link would make iOS ask "Open in Think Ahead?" on the screenshot).
PAGES = [
    ('today', 'session', 13),
    ('drill', 'drills', 13),
    ('report', 'report', 14),
    ('openings', 'opening:preset-italian', 20),
    ('puzzle', 'puzzle:PUZZLE', 13),
    ('calculation', 'calc:CALC', 13),
    ('progress', 'charts', 13),
]
CALC = 'zlgoC'   # the Calculation puzzle shown
# -welcomed YES: the first-launch how-to counts as seen (an @AppStorage key, read from the launch arguments)
WATCH_PAGES = [('home', []), ('tactics', ['-open', 'tactics']), ('calc', ['-open', 'calc']), ('blind', ['-open', 'blind'])]
WATCH_ARGS = ['-welcomed', 'YES']


def run(*cmd, check=True, capture=False):
    r = subprocess.run([str(c) for c in cmd], text=True, capture_output=capture)
    if check and r.returncode:
        sys.exit(f'failed: {" ".join(map(str, cmd))}\n{(r.stderr or "")[-2000:]}')
    return r.stdout if capture else r


def simctl(*a, **k):
    return run('xcrun', 'simctl', *a, **k)


def device(key):
    name, kind, runtime, _ = DEVICES[key]
    found = json.loads(simctl('list', 'devices', '-j', capture=True))['devices']
    for devs in found.values():
        for d in devs:
            if d['name'] == name and d.get('isAvailable', True):
                return d['udid'], d['state']
    udid = simctl('create', name, 'com.apple.CoreSimulator.SimDeviceType.' + kind, runtime, capture=True).strip()
    return udid, 'Shutdown'


def boot(udid, state):
    # erased every time: a clean simulator, with no alert or app left over from an earlier run
    if state != 'Shutdown':
        simctl('shutdown', udid, check=False)
    simctl('erase', udid)
    simctl('boot', udid)
    simctl('bootstatus', udid, '-b', capture=True)
    simctl('ui', udid, 'appearance', 'light', check=False, capture=True)   # watchOS has none
    simctl('status_bar', udid, 'override', '--time', '9:41', '--dataNetwork', 'wifi', '--wifiMode', 'active',
           '--wifiBars', '3', '--cellularMode', 'active', '--cellularBars', '4', '--batteryState', 'charged',
           '--batteryLevel', '100', check=False)


def size(png):
    out = run('sips', '-g', 'pixelWidth', '-g', 'pixelHeight', png, capture=True).split()
    return int(out[out.index('pixelWidth:') + 1]), int(out[out.index('pixelHeight:') + 1])


def fresh(folder):
    """the device's folder, without the shots of an earlier run (a renamed screen would otherwise linger)"""
    folder.mkdir(parents=True, exist_ok=True)
    for old in folder.glob('*.png'):
        old.unlink()
    return folder


def shoot(udid, path, want):
    simctl('io', udid, 'screenshot', '--type=png', path, capture=True)
    got = size(path)
    if got != want:
        sys.exit(f'{path.name}: {got[0]}x{got[1]}, App Store Connect wants {want[0]}x{want[1]}')
    print(f'  {path.relative_to(ROOT)}  {got[0]}x{got[1]}')


def phone(key, state_file, puzzle):
    udid, st = device(key)
    boot(udid, st)
    simctl('uninstall', udid, BUNDLE, check=False)
    simctl('install', udid, APP)
    data = Path(simctl('get_app_container', udid, BUNDLE, 'data', capture=True).strip())
    (data / 'Library').mkdir(exist_ok=True)
    (data / 'Library/demo-state.json').write_bytes(state_file.read_bytes())
    # a first launch after the erase is slow (WebKit's caches, the sets read): one unshot launch warms it up
    simctl('launch', udid, BUNDLE, '-demoState', 'demo-state.json', '-demoPage', 'today', capture=True)
    time.sleep(20)
    slow = 1.5 if key == 'ipad' else 1   # the iPad simulator draws four times the pixels
    folder = fresh(OUT / 'screenshots' / key)
    for i, (name, page, settle) in enumerate(PAGES, 1):
        simctl('launch', '--terminate-running-process', udid, BUNDLE, '-demoState', 'demo-state.json',
               '-demoPage', page.replace('PUZZLE', puzzle).replace('CALC', CALC), capture=True)
        time.sleep(settle * slow)
        shoot(udid, folder / f'{i:02d}-{name}.png', DEVICES[key][3])


def watch_progress(state):
    """The demo state as the watch keeps it (ThinkAheadKit WatchProgress, progress.json): a base as the iPhone's last
    sync would leave it (its ratings and every record of the three sets), and an empty log."""
    get = lambda k, d: json.loads(state.get('clo:' + k) or 'null') or d
    tac, blind, calc = get('tactics-progress', {}), get('blind-progress', {}), get('calc-progress', {})
    rating = lambda r: {'r': int(r.get('r', 1500)), 'n': int(r.get('n', 0))}
    manifest = json.loads((ROOT / 'ios/App/Watch/Sets/manifest.json').read_text())
    return {'v': 1, 'sets': manifest['sets'], 'log': [], 'base': {
        'made': time.time() * 1000 - 3600e3, 'folded': 0,
        'tac': rating(get('tac-rating', {})), 'blind': rating(get('blind-rating', {})),
        'recs': {'tactic': {k: [1 if v.get('ok') else 0, v.get('t', 0)] for k, v in tac.items()},
                 'calc': {k: [v.get('score', 0), v.get('t', 0), v.get('tries', 1)] for k, v in calc.items()},
                 'blind': {k: [v.get('n', 1), 1 if v.get('ok') else 0, v.get('okN', 0), v.get('t', 0)]
                           for k, v in blind.items()}}}}


def watch(state):
    udid, st = device('watch')
    boot(udid, st)
    simctl('uninstall', udid, WATCH_BUNDLE, check=False)
    simctl('install', udid, WATCH_APP)
    docs = Path(simctl('get_app_container', udid, WATCH_BUNDLE, 'data', capture=True).strip()) / 'Documents'
    docs.mkdir(exist_ok=True)
    (docs / 'progress.json').write_text(json.dumps(watch_progress(state)))
    folder = fresh(OUT / 'screenshots/watch')
    for i, (name, args) in enumerate(WATCH_PAGES, 1):
        simctl('launch', '--terminate-running-process', udid, WATCH_BUNDLE, *WATCH_ARGS, *args, capture=True)
        time.sleep(5)
        shoot(udid, folder / f'{i:02d}-{name}.png', DEVICES['watch'][3])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--no-build', action='store_true')
    ap.add_argument('--no-state', action='store_true')
    ap.add_argument('--only', default=','.join(DEVICES))
    ap.add_argument('--puzzle', default='vq18U', help='the Tactics puzzle shown (a bundled id)')
    a = ap.parse_args()
    if not (ROOT / 'www/index.html').exists():
        sys.exit('www/ is missing: python3 -I tools/fetch_open.py, then npx cap sync ios')
    if not a.no_state:
        run('node', HERE / 'demo_state.js', OUT / 'demo-state.json')
    state = OUT / 'demo-state.json'
    bundle = OUT / 'demo-bundle.json'   # what the Debug hook reads: the state and helper.js
    bundle.write_text(json.dumps({'state': json.loads(state.read_text()), 'script': (HERE / 'helper.js').read_text()}))
    if not a.no_build:
        run('bash', '-c', 'set -o pipefail; cd ios/App && xcodebuild build -project App.xcodeproj -scheme App '
            "-configuration Debug -destination 'generic/platform=iOS Simulator' "
            f"-derivedDataPath '{DERIVED}' CODE_SIGNING_ALLOWED=NO -quiet")
    for key in a.only.split(','):
        print(DEVICES[key][0])
        if key == 'watch':
            watch(json.loads(state.read_text()))
        else:
            phone(key, bundle, a.puzzle)
        simctl('shutdown', device(key)[0], check=False)


if __name__ == '__main__':
    import os
    os.chdir(ROOT)
    main()
