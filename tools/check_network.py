#!/usr/bin/env python3
"""Do the web APIs Open calls still answer the app? (docs/01-design.md §1.1)

Inside the app the site runs from the origin capacitor://localhost, so every request it makes to another site is
cross-origin: the browser engine only hands the answer to the page if the server says that origin may read it (CORS,
the Access-Control-Allow-Origin header). This sends each kind of request Open makes, with that Origin, and checks the
header. It reads public data only and changes nothing anywhere (the Lichess import is checked with its preflight,
nothing is posted).

A server that answers "too many requests" (HTTP 429) and still names the app's origin has answered the question, so it
passes, marked "limited": GitHub's runners share their addresses, and Lichess limits them now and then (26 Dec 2026). A 429
without the header, and any other error, still fails.

  python3 -I tools/check_network.py              exit 0 if every API allows the app's origin
  python3 -I tools/check_network.py --selftest   check the rule itself, with no network

Runs on the Mac and in the macOS App build job; not in the Linux checks, since it depends on other people's servers.
"""
import sys
import urllib.error
import urllib.request

ORIGIN = 'capacitor://localhost'
CHECKS = [
    # (what in Open uses it, method, url, extra headers)
    ('Analyze my games, Players: Lichess games', 'GET', 'https://lichess.org/api/games/user/lichess?max=1', {}),
    ('Players: a Lichess profile', 'GET', 'https://lichess.org/api/user/lichess', {}),
    ('Openings: a Lichess study (Lichess Practice, The Pin)', 'GET', 'https://lichess.org/api/study/9ogFv8Ac.pgn', {}),
    ('Analyze on Lichess: import (preflight only)', 'OPTIONS', 'https://lichess.org/api/import',
     {'Access-Control-Request-Method': 'POST', 'Access-Control-Request-Headers': 'content-type'}),
    ('Analyze my games, Players: Chess.com', 'GET', 'https://api.chess.com/pub/player/hikaru/games/archives', {}),
    ('Endgames: the tablebase', 'GET', 'https://tablebase.lichess.ovh/standard?fen=4k3/8/8/8/8/8/8/4K2R_w_K_-_0_1', {}),
    ('Watch: a video title', 'GET', 'https://www.youtube.com/oembed?format=json&url=https://www.youtube.com/watch?v=rgLTiUZAWQY', {}),
]


def check(method, url, extra):
    req = urllib.request.Request(url, method=method,
                                 headers={'Origin': ORIGIN, 'User-Agent': 'think-ahead-network-check', **extra})
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            status, headers = r.status, r.headers
            r.read(256)
    except urllib.error.HTTPError as e:
        status, headers = e.code, e.headers
    allow = headers.get('Access-Control-Allow-Origin')
    return status, allow


def verdict(status, allow):
    """'ok', 'limited' (a 429 that still lets the app read it) or 'FAIL'"""
    if allow not in (ORIGIN, '*'):
        return 'FAIL'
    return 'ok' if status < 400 else 'limited' if status == 429 else 'FAIL'


def selftest():
    cases = [(200, ORIGIN, 'ok'), (204, '*', 'ok'), (429, ORIGIN, 'limited'), (429, '*', 'limited'),
             (429, None, 'FAIL'), (429, 'https://lichess.org', 'FAIL'), (200, None, 'FAIL'), (200, 'null', 'FAIL'),
             (403, ORIGIN, 'FAIL'), (404, '*', 'FAIL'), (500, ORIGIN, 'FAIL'), (503, '*', 'FAIL')]
    wrong = [c for c in cases if verdict(*c[:2]) != c[2]]
    for status, allow, want in wrong:
        print(f'  FAIL  HTTP {status}, {allow}: {verdict(status, allow)}, should be {want}')
    print('Self-test: ' + (f'{len(wrong)} wrong.' if wrong else f'{len(cases)} cases right.'))
    return 1 if wrong else 0


def main():
    if '--selftest' in sys.argv[1:]:
        return selftest()
    bad = limited = 0
    for what, method, url, extra in CHECKS:
        try:
            status, allow = check(method, url, extra)
        except Exception as e:
            print(f'  FAIL  {what}: {e.__class__.__name__}: {e}'); bad += 1; continue
        v = verdict(status, allow)
        print(f'  {v:<7} {what}: HTTP {status}, Access-Control-Allow-Origin: {allow}')
        bad += v == 'FAIL'
        limited += v == 'limited'
    print(f'Network check FAILED: {bad} of {len(CHECKS)}.' if bad else 'Network: every API lets the app read its answers'
          + (f' ({limited} of {len(CHECKS)} limited the request).' if limited else '.'))
    return 1 if bad else 0


if __name__ == '__main__':
    sys.exit(main())
