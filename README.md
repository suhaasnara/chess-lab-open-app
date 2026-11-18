# Think Ahead: Chess (working name)

An iPhone and Apple Watch app around [Chess Lab Open](https://github.com/suhaasnara/chess-lab-open): openings,
tactics, calculation, blind tactics and endgames, offline, with no account and no server. The Apple Watch app works on
its own, with its own puzzle sets (Lichess, CC0) and its own progress; with the iPhone app, the two keep each other up
to date.

**Status: Stage 0, being designed and built.** Nothing is on the App Store or TestFlight. The plan is in
[docs/](docs/README.md).

Licence: GPL-3.0-or-later (see [LICENSE](LICENSE)), because the app ships Stockfish. Chess Lab Open's own code, which
the app bundles, is MIT; the other parts and their licences are listed in
[docs/01-design.md](docs/01-design.md#4-licences-of-what-ships-from-opens-creditsmd).

## Build it (on a Mac)

Needs Xcode 26+, Node 22+ and Python 3.

    npm ci
    python3 -I tools/fetch_open.py     # copies the pinned Chess Lab Open build into www/ (tools/open-pin.json)
    npx cap sync ios
    npx cap open ios                   # then the App scheme → your iPhone → Run

Before you push: `python3 -I tools/guard/app_guard.py all` (the leak guard, [tools/guard/](tools/guard/README.md)).
`python3 -I tools/check_network.py` checks that the web APIs the site uses still answer the app.
