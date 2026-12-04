# Think Ahead

An iPhone and Apple Watch app around Think Ahead's website ([chess-lab-open](https://github.com/suhaasnara/chess-lab-open),
called Chess Lab Open until November 2026): openings,
tactics, calculation, blind tactics and endgames, offline, with no account and no server. The Apple Watch app works on
its own, with its own puzzle sets (Lichess, CC0) and its own progress; with the iPhone app, the two keep each other up
to date.

**Status: Stage 0 built** (see [docs/05-stage0-report.md](docs/05-stage0-report.md) for what is checked and what is
not). Nothing is on the App Store or TestFlight. The design and the plan are in [docs/](docs/README.md).

Licence: GPL-3.0-or-later (see [LICENSE](LICENSE)), because the app ships Stockfish. The website's own code, which
the app bundles, is MIT; the other parts and their licences are listed in
[docs/01-design.md](docs/01-design.md#4-licences-of-what-ships-from-opens-creditsmd).

## What's where

| Path | What |
| --- | --- |
| `www/` (generated) | The website, the pinned build the iPhone app bundles (`tools/open-pin.json`) |
| `ios/App/App/` | The iPhone app: Capacitor's shell, `WatchBridgePlugin.swift` (the watch sync), `Info.plist`, `PrivacyInfo.xcprivacy` |
| `ios/App/Watch/` | The Apple Watch app (SwiftUI): Home, Tactics, Calculation, Blind tactics, Settings, About, the sync |
| `ios/App/Watch/Sets/` (generated) | The three puzzle sets the watch carries, built from the pinned Open |
| `ios/ThinkAheadKit/` | The watch's logic as a Swift package (board, sets, progress, Open's rules), tested with `swift test` |
| `tools/` | `fetch_open.py`, `make_watch_assets.py`, `install_icon.swift`, `make_splash.swift`, `check_network.py`, `import_private_swift.py`, and the leak guard (`guard/`) |
| `.github/workflows/` | `guard.yml` (Linux, every push) and `kit.yml` (Linux, PRs and main, when the Kit, the pin or `fetch_open.py` change), `app-build.yml` (macOS, by hand) |

## Build and run it (on a Mac)

Needs Xcode 26+, Node 22+, Python 3, and an Apple developer team for running on a device.

1. Get the packages and the site (both generated, nothing to commit):

       npm ci
       python3 -I tools/fetch_open.py     # Open, as pinned, into www/; the watch sets; the test fixture
       npx cap sync ios

2. Open `ios/App/App.xcodeproj` in Xcode (`npx cap open ios`). Signing uses the team in the project (automatic).
3. **iPhone:** scheme **App** → your iPhone → Run. It installs the iPhone app (with the watch app inside it).
4. **Watch:** scheme **Watch** → your Apple Watch → Run. Watch installs are fussy: keep the watch unlocked and on the
   charger with wrist detection off, the phone's Auto-Lock off, and a VPN or content filter on the Mac switched off.
5. Try the sync: solve a few puzzles on the watch, then open Think Ahead on the iPhone. Settings → iPhone app says
   "Recorded N results from the watch"; the watch's Home says "Synced with iPhone …".

Moving to a newer Open: `python3 -I tools/bump_open.py <full commit SHA>` (the pin, the copy, `npx cap sync ios`, the
compile checks, the leak guard and `tools/check_bundle.py`, stopping at the first failure), then
`python3 -I tools/make_watch_assets.py` (if the pieces or board changed), and commit `tools/open-pin.json` on its own.

## Check it

Free and local, before every push:

    python3 -I tools/guard/app_guard.py all                   # the leak guard: canary, pin, repo, history
    (cd ios/ThinkAheadKit && swift test -c release)           # the watch's logic, against chess.js and Open's rules
    python3 -I tools/check_network.py                         # the web APIs the site uses still answer the app

After a change to Swift, `Info.plist` or the project: the two compile checks (the `xcode-check` agent runs them), then
the build scan on what they built:

    xcodebuild -project ios/App/App.xcodeproj -scheme App -configuration Debug -destination 'generic/platform=iOS Simulator' -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO build
    xcodebuild -project ios/App/App.xcodeproj -scheme Watch -configuration Debug -destination 'generic/platform=watchOS Simulator' -derivedDataPath build/DerivedData CODE_SIGNING_ALLOWED=NO build
    python3 -I tools/guard/app_guard.py build build/DerivedData/Build/Products/Debug-iphonesimulator/App.app
    python3 -I tools/check_bundle.py build/DerivedData/Build/Products/Debug-iphonesimulator/App.app   # the pinned Open, as built

Never pass `-sdk`: it forces every target onto one platform and the embedded watch target fails. The macOS workflow
(`App build`) runs only by hand while the repo is private (macOS minutes cost 10× Linux).
