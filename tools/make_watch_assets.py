#!/usr/bin/env python3
"""Fill the watch app's and the widgets' asset catalogs from the pinned Open, and record where every file came from.

  python3 -I tools/make_watch_assets.py      (after tools/fetch_open.py, which checks out the pinned Open in build/open)

Copies, unchanged, Open's site/assets/pieces/cburnett/*.svg (Lichess's cburnett pieces, GPLv2+) and
site/assets/board/maple.jpg (Lichess's maple board, AGPLv3+) into ios/App/Watch/Assets.xcassets as image sets
("piece-wK" ... "piece-bP", kept as vectors; "maple"), the same two into ios/App/Widgets/Assets.xcassets (the
puzzle widget's board, roadmap #479), and writes each binary file's SHA-256 and source into
tools/guard/assets.lock, so the guard knows exactly which artwork is allowed. No hand-copied artwork: the private
watch's alpha pieces can't slip in, and the guard fails on any image not made here.
"""
import hashlib
import json
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
OPEN = os.path.join(ROOT, 'build', 'open')
CAT = os.path.join(ROOT, 'ios', 'App', 'Watch', 'Assets.xcassets')
WIDGET_CAT = os.path.join(ROOT, 'ios', 'App', 'Widgets', 'Assets.xcassets')
LOCK = os.path.join(HERE, 'guard', 'assets.lock')
PIN = os.path.join(HERE, 'open-pin.json')
INFO = {'author': 'xcode', 'version': 1}


def write_json(path, obj):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        json.dump(obj, f, indent=2, sort_keys=True)
        f.write('\n')


def board_art(cat, pin):
    """the cburnett pieces and the maple board, unchanged, into an asset catalog; -> [(path, Open path)] or None"""
    copied = []
    write_json(os.path.join(cat, 'Contents.json'), {'info': INFO})
    for name in sorted(os.listdir(os.path.join(OPEN, 'site', 'assets', 'pieces', 'cburnett'))):
        if not name.endswith('.svg'):
            continue
        rel = f'site/assets/pieces/cburnett/{name}'
        if pin['files'].get(rel[len('site/'):]) is None:
            print(f'make_watch_assets FAILED: {rel} is not in the pin'); return None
        d = os.path.join(cat, f'piece-{name[:-4]}.imageset')
        os.makedirs(d, exist_ok=True)
        shutil.copyfile(os.path.join(OPEN, rel), os.path.join(d, name))
        write_json(os.path.join(d, 'Contents.json'), {
            'images': [{'filename': name, 'idiom': 'universal'}], 'info': INFO,
            'properties': {'preserves-vector-representation': True}})
        copied.append((os.path.join(d, name), rel))
    rel = 'site/assets/board/maple.jpg'
    d = os.path.join(cat, 'maple.imageset')
    os.makedirs(d, exist_ok=True)
    shutil.copyfile(os.path.join(OPEN, rel), os.path.join(d, 'maple.jpg'))
    write_json(os.path.join(d, 'Contents.json'), {'images': [{'filename': 'maple.jpg', 'idiom': 'universal'}], 'info': INFO})
    copied.append((os.path.join(d, 'maple.jpg'), rel))
    return copied


def main():
    pin = json.load(open(PIN))
    commit = pin['commit']
    head = open(os.path.join(OPEN, '.git', 'HEAD')).read().strip() if os.path.isdir(os.path.join(OPEN, '.git')) else ''
    if head != commit:
        print('make_watch_assets FAILED: build/open is not the pinned Open commit; run tools/fetch_open.py first'); return 1
    copied, widget = board_art(CAT, pin), board_art(WIDGET_CAT, pin)
    if copied is None or widget is None:
        return 1
    copied += widget
    # the accent colour (Palette.accent, the site's dark --accent) and the app icon slot (the icon itself:
    # tools/install_icon.swift; kept if it's there)
    write_json(os.path.join(CAT, 'AccentColor.colorset', 'Contents.json'), {'colors': [{'color': {
        'color-space': 'srgb', 'components': {'alpha': '1.000', 'red': '0x9F', 'green': '0xC2', 'blue': '0xF2'}},
        'idiom': 'universal'}], 'info': INFO})
    icon = {'idiom': 'universal', 'platform': 'watchos', 'size': '1024x1024'}
    if os.path.isfile(os.path.join(CAT, 'AppIcon.appiconset', 'AppIcon.png')):
        icon['filename'] = 'AppIcon.png'
    write_json(os.path.join(CAT, 'AppIcon.appiconset', 'Contents.json'), {'images': [icon], 'info': INFO})
    lock = json.load(open(LOCK))
    for path, rel in copied:
        if path.endswith('.jpg'):                                   # binary: the guard checks it against the lock
            lock['files'][os.path.relpath(path, ROOT)] = {
                'sha256': hashlib.sha256(open(path, 'rb').read()).hexdigest(),
                'source': f'Open {rel} at {commit[:7]}, unchanged (tools/make_watch_assets.py); Lichess maple board, AGPLv3+'}
    with open(LOCK, 'w') as f:
        json.dump(lock, f, indent=2, sort_keys=True)
        f.write('\n')
    print(f'Board art: {len(copied)} files from Open {commit[:7]} into {os.path.relpath(CAT, ROOT)} and {os.path.relpath(WIDGET_CAT, ROOT)}')
    return 0


if __name__ == '__main__':
    sys.exit(main())
