#!/usr/bin/env python3
"""Writes tools/store_screenshots/demo-games.json: the made-up player's games that the App Store screenshots analyze
(as JSON, since the leak guard keeps .pgn files out of this repo; demo_state.js writes them out as a PGN file).

Run once (4 Dec 2026); its output is committed, so the screenshots never need the network. The moves and evals are
public Lichess games (CC0) behind the bundled tactics puzzles (rated 1300-1800, rapid and classical, with Lichess's
server analysis); every name, rating, date and link is replaced: "Sam Rivera" (who doesn't exist) plays one side,
invented club players the other, so no real person's games are shown as anyone's own.

    python3 -I tools/store_screenshots/make_demo_games.py
"""
import json
import random
import re
import sys
import urllib.request
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent / 'demo-games.json'
ME = 'Sam Rivera'
OPPONENTS = ['Alex Moreno', 'Priya Shah', 'Tom Becker', 'Lena Novak', 'Omar Haddad', 'Grace Lin', 'Jonas Weber',
             'Maya Cohen', 'Diego Ruiz', 'Hana Sato', 'Ben Carter', 'Nora Lund', 'Ivan Petrov', 'Chloe Martin',
             'Ravi Kumar', 'Elif Demir', 'Sean Walsh', 'Zoe Adams', 'Marco Rossi', 'Ana Silva']
N = 30


def main():
    tactics = json.loads((ROOT / 'www/data/tactics.json').read_text())
    ids = sorted({m.group(1) for p in tactics if 1300 <= p['rating'] <= 1800
                  for m in [re.search(r'/game/(\w{8})', p.get('url', ''))] if m})
    random.Random(7).shuffle(ids)
    req = urllib.request.Request(
        'https://lichess.org/api/games/export/_ids?evals=true&clocks=false&opening=true',
        data=','.join(ids[:300]).encode(), headers={'Accept': 'application/x-ndjson'}, method='POST')
    with urllib.request.urlopen(req, timeout=60) as r:
        games = [json.loads(line) for line in r.read().decode().splitlines() if line.strip()]
    games = [g for g in games if g.get('speed') in ('rapid', 'classical') and g.get('analysis')
             and g.get('variant') == 'standard' and 30 <= len(g['moves'].split()) <= 120
             and g.get('status') in ('mate', 'resign', 'outoftime', 'draw', 'stalemate')]
    games.sort(key=lambda g: g['id'])
    if len(games) < N:
        sys.exit(f'only {len(games)} usable games')
    rnd = random.Random(11)
    out = []
    rating = 1478
    for i, g in enumerate(games[:N]):
        me_white = i % 2 == 0
        rating += rnd.choice([-9, -6, 4, 7, 9, 11])                   # drifts up over the month
        opp = rating + rnd.randint(-120, 120)
        we, be = (rating, opp) if me_white else (opp, rating)
        name = OPPONENTS[i % len(OPPONENTS)]
        w, b = (ME, name) if me_white else (name, ME)
        winner = g.get('winner')
        result = '1-0' if winner == 'white' else '0-1' if winner == 'black' else '1/2-1/2'
        tc = '600+5' if g['speed'] == 'rapid' else '1800+0'
        moves = g['moves'].split()
        evals = []
        for a in g['analysis'][:len(moves)]:                          # White's side, pawns; "#n" a mate in n
            evals.append(f"#{a['mate']}" if 'mate' in a else round(a['eval'] / 100, 2) if 'eval' in a else None)
        op = g.get('opening') or {}
        out.append({'Event': 'Club online rapid' if g['speed'] == 'rapid' else 'Club online classical',
                    'daysAgo': N - i, 'White': w, 'Black': b, 'Result': result, 'WhiteElo': we, 'BlackElo': be,
                    'TimeControl': tc, 'ECO': op.get('eco', '?'), 'Opening': op.get('name', '?'),
                    'moves': ' '.join(moves), 'evals': evals})
    OUT.write_text(json.dumps({'about': 'Made-up player for the App Store screenshots: public Lichess games (CC0), '
                               'every name, rating, date and link replaced (make_demo_games.py).', 'games': out}, indent=0))
    print(f'{OUT.relative_to(ROOT)}: {N} games')


if __name__ == '__main__':
    main()
