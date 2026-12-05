#!/usr/bin/env python3
"""Checks the App Store fields in docs/10-store-listing.md against App Store Connect's limits.

    python3 -I tools/store_screenshots/check_listing.py

Each field is the first ``` block after its bold label. Limits: promotional text 170, description 4,000, keywords 100
(and no word that the name or subtitle already has), review notes 4,000; name and subtitle 30.
"""
import re
import sys
from pathlib import Path

DOC = Path(__file__).resolve().parents[2] / 'docs/10-store-listing.md'
NAME, SUBTITLE = 'Think Ahead: Chess Trainer', 'Openings, tactics, calculation'
LIMITS = {'Promotional text': 170, 'Description': 4000, 'Keywords': 100, 'Review notes': 4000}


def main():
    text = DOC.read_text()
    bad = []
    for label, limit in LIMITS.items():
        m = re.search(r'\*\*' + re.escape(label) + r'\*\*.*?\n```\n(.*?)\n```', text, re.S)
        if not m:
            bad.append(f'{label}: not found')
            continue
        value = m.group(1)
        print(f'{label}: {len(value)} / {limit}')
        if len(value) > limit:
            bad.append(f'{label}: {len(value)} characters, the limit is {limit}')
        if label == 'Keywords':
            words = value.split(',')
            taken = set(re.findall(r'[a-z]+', (NAME + ' ' + SUBTITLE).lower()))
            if ' ' in value or len(words) != len(set(words)):
                bad.append('Keywords: spaces or repeats')
            if taken & set(words):
                bad.append(f'Keywords: already in the name or subtitle: {sorted(taken & set(words))}')
    for label, value in (('Name', NAME), ('Subtitle', SUBTITLE)):
        print(f'{label}: {len(value)} / 30')
        if len(value) > 30:
            bad.append(f'{label}: over 30')
    if bad:
        sys.exit('\n'.join(bad))
    print('all fields fit')


if __name__ == '__main__':
    main()
