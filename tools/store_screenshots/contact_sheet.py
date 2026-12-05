#!/usr/bin/env python3
"""One image of all the screenshots, to look them over before uploading: build/store/contact-sheet.png.

    python3 -I tools/store_screenshots/contact_sheet.py        (needs Pillow)
"""
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
SHOTS = ROOT / 'build/store/screenshots'
H, GAP = 600, 16

rows = []
for folder in sorted(p for p in SHOTS.iterdir() if p.is_dir()):
    ims = [Image.open(f).convert('RGB') for f in sorted(folder.glob('*.png'))]
    if ims:
        rows.append([im.resize((round(im.width * H / im.height), H)) for im in ims])
width = max(sum(im.width for im in r) + GAP * (len(r) + 1) for r in rows)
sheet = Image.new('RGB', (width, len(rows) * (H + GAP) + GAP), (200, 200, 200))
for y, r in enumerate(rows):
    x = GAP
    for im in r:
        sheet.paste(im, (x, GAP + y * (H + GAP)))
        x += im.width + GAP
out = ROOT / 'build/store/contact-sheet.png'
sheet.save(out)
print(out.relative_to(ROOT))
