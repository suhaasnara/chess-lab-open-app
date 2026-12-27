# chess-lab-open-app: Think Ahead, for iPhone and Apple Watch

`~/Developer/chess-lab-open-app`, remote `github.com/suhaasnara/chess-lab-open-app` (**public since 4 Dec 2026**,
GPL-3.0-or-later). The public iPhone and Apple Watch app around **Open**, the public website
(`suhaasnara/chess-lab-open`, `~/Developer/chess-lab-open`). Both are shown to people as **Think Ahead** since 22 Nov 2026
(called Chess Lab Open before; final once App Store Connect accepts the name); repo names, URLs and storage keys keep
the old name. The design and the plan are in `docs/` (read `docs/README.md`
first); the README has the build steps.

> **This repo will be public, and so is this file.** Nothing from the private Chess Lab (its site, app, kit, books,
> courses, games, progress, piece set, hosts or ids) may enter it, its history, its CI logs or a build. The leak guard
> enforces that; never weaken a check to get something through.

**Explain as you go.** Suhaas wants to learn how this works, not just get it: say what you changed and why, in plain
words, and name the Apple / Capacitor concept involved the first time it comes up.

## Layout
| Path | What |
| --- | --- |
| `capacitor.config.json` | `com.suhaasnarayanan.chessopen`, "Think Ahead", `webDir: www`, **no `server.url`** (the site is bundled), `contentInset: "never"` |
| `www/` (generated, gitignored) | Open as pinned in `tools/open-pin.json`, copied by `tools/fetch_open.py` |
| `ios/App/App/` | The iPhone app: Capacitor's shell, `WatchBridgePlugin.swift` (WatchBridge v2 + `ThinkAheadViewController`, which registers it), `Incoming.swift` (files and links to open), `Shortcuts.swift` (App Shortcuts: Today, Tactics, Blind tactics), `Info.plist`, `PrivacyInfo.xcprivacy` |
| `ios/App/Watch/` | The Apple Watch app (SwiftUI; a synced folder of the `Watch` target): Home, Tactics, Calculation, Blind tactics, Settings, About, `Store`, `Sync`, the asset catalog |
| `ios/App/Watch/Sets/` (generated, gitignored) | The three puzzle sets the watch carries, built from the pinned Open |
| `ios/ThinkAheadKit/` | The watch's logic as a Swift package (Board, the sets, `WatchProgress`, `Rules`), tested with `swift test` |
| `tools/guard/` | The leak guard (`app_guard.py`; `privacy_guard.py` is a pinned copy of Open's, never edited here; `assets.lock`) |
| `tools/` | `fetch_open.py`, `bump_open.py` (a pin bump in one command), `check_bundle.py`, `make_watch_assets.py`, `install_icon.swift` (his icon), `make_splash.swift` (the launch image), `check_network.py`, `import_private_swift.py` |
| `tools/store_screenshots/` | The App Store screenshots: `shoot.py` (Debug build, its own simulators, the Debug-only `-demoState`/`-demoPage` hook), `demo_state.js` (made-up progress, through Open's Playwright), `helper.js`, `demo-games.json`; `docs/10-store-listing.md` |
| `.github/workflows/` | `guard.yml` (Linux, every push) and `kit.yml` (Linux, PRs and main, when the Kit, the pin or `fetch_open.py` change), `app-build.yml` (macOS, by hand only) |
| `.claude/agents/xcode-check.md` | Runs the two compile checks and the build scan, reports only the result |

## Run / test
- Needs Xcode 26+ (he is on 27.2), Node 22+, Python 3. Devices: iPhone 15 Pro, Apple Watch Ultra 2, iPad (9th gen).
- Setup: `npm ci` → `python3 -I tools/fetch_open.py` → `npx cap sync ios`. Re-run the last two after a pin or plugin change.
- **A pin bump:** `python3 -I tools/bump_open.py <full Open SHA>` runs every step in order (pin, copy, cap sync, the two
  compile checks, `app_guard.py build`, `check_bundle.py`, `app_guard.py all`), stops at the first failure, says whether
  the watch's puzzles changed and whether Open's own guard moved; then commit `tools/open-pin.json` on its own.
- Free, local, before every push: `python3 -I tools/guard/app_guard.py all`; `(cd ios/ThinkAheadKit && swift test -c release)`.
- Compile checks (prefer the `xcode-check` agent): the `App` and `Watch` schemes with
  `-destination 'generic/platform=iOS Simulator'` / `'generic/platform=watchOS Simulator'`, `-derivedDataPath build/DerivedData
  CODE_SIGNING_ALLOWED=NO`, **never `-sdk`** (it breaks the embedded watch target), always `set -o pipefail`. Then
  `app_guard.py build` and `tools/check_bundle.py` (the build carries the pinned Open's site and watch sets) on the built `App.app`.
- `python3 -I tools/check_network.py`: the APIs Open calls still answer `capacitor://localhost`.
- Simulators: the iPhone one can be driven from the simulator panel; the watch one only by `xcrun simctl` (install,
  launch, screenshot; the watch app takes `-open tactics|calc|blind|settings|about` and `-scroll` (the bottom of a puzzle page) in Debug). Tapping the watch needs
  macOS Accessibility and Screen Recording for Claude, which are off. Background WatchConnectivity transfers between
  paired simulators don't arrive: sync can only be checked on devices.
- **On devices, Claude may build and install** (his OK, 22 Nov 2026; he can still press Run himself): a Release build
  (`-configuration Release -destination generic/platform=iOS -derivedDataPath build/DerivedData-device
  -allowProvisioningUpdates`), then `xcrun devicectl device install app --device <his iPhone> …/App.app` and
  `--device <his watch> …/App.app/Watch/Watch.app` (`xcrun devicectl list devices` names them). Install only; he opens
  the apps. Release, not Debug: Debug Swift is slow enough to stall when he taps through quickly.
- `app_guard.py build` also scans **signed** device builds: it reads the code signature's DER entitlements by their
  own lengths (`binary_runs`), so this app's id no longer reads as `…chessopen01`. Run it on the exact build before
  installing or uploading; it must pass clean.

## Rules
- **His notes and edit requests** (TestFlight, device tests, anything he saw): follow `docs/09-feedback.md` from the
  first message, one session per round of notes.
- **Spending:** the repo is private, so macOS Actions minutes cost 10× (shared USD 5/month budget). `app-build.yml` runs
  only by hand, with his OK. Run every check locally first; push only when CI should pass.
- Work on a branch, open a PR, merge only with his yes. Commits use his GitHub noreply address (the history scan fails
  any other email).
- **The leak guard:** any new binary goes into `tools/guard/assets.lock` with its source in the same PR; a new host goes
  into `ALLOWED_SUFFIX`/`ALLOWED_EXACT` on purpose, in its own commit; `privacy_guard.py` changes only by copying Open's
  and updating `PIN.json`. The canary must stay green.
- **Open is pinned, never forked.** Site changes are made in Open (its own PRs, which deploy the website when merged, so
  they need his yes), then `fetch_open.py --pin <full SHA>`; commit `tools/open-pin.json` on its own.
- **Reusing the private watch code** goes through `tools/import_private_swift.py` (staging outside this repo; the guard
  must fail on the private folder as a whole and pass the allowlisted files), then hand-written files here.
- **Parity with Open:** the watch records results by Open's rules (Elo K 32 then 16; in Tactics a wrong move anywhere
  in the line is the miss, since Open #60; Calculation's share-of-line score; Blind's record, 3/7/21-day reviews and Auto). Every such rule
  has a test with values produced by Open's own JavaScript, not by this code.
- Signing: his paid team (`DEVELOPMENT_TEAM` in the project), automatic. Don't change the team, bundle ids or signing
  unless he asks. Nothing goes to App Store Connect or TestFlight without his yes.
- Licences: cburnett pieces and the maple board only (copied from Open by `make_watch_assets.py`); never the private
  piece set.

## Key decisions (don't undo)
- **The site is bundled, not loaded** (offline from the first launch; Apple reviews what ships). `contentInset:
  "never"`: Open keeps clear of the status bar itself (Open #21).
- **The watch works on its own:** its own sets (Open's `tools/build_watch_sets.js`) and its own progress (a base the
  iPhone confirmed + a log; `WatchProgress`). With the iPhone app, results go by `transferUserInfo` (at least once,
  resent after 10 min), the iPhone's site records each `rid` once, and a `state` comes back by `transferFile`; the
  iPhone is the source of truth.
- **The watch's move generator** (`Board`) matches chess.js on all 177,058 positions of the sets (`kit.yml`), so the
  sets carry no legal-move lists.
- The watch target was paired by hand in `project.pbxproj` (objectVersion 70); don't regenerate it.

## Status (24 Nov 2026)
- **Stage 0 built and merged** in both repos (app PRs #1–#12, Open #10, #16, #20, #21). `docs/05-stage0-report.md` has
  what's checked and what isn't.
- **Since then** (app #14–#17, Open #22–#24): phone polish from his first look in the app, then a finish pass on every
  page at iPhone size (Open's new `tests/browser/polish.js`, in its Browsers workflow); the watch got in-square board
  coordinates (Settings → Board → Coordinates), a fade behind the clock with Next kept in reach, fact rows under each
  puzzle and labelled Home counts.
- **20 Nov** (app #19, tried on his watch): Auto next for Calculation (Play it; Settings → Calculation), and Blind's
  Auto next waits until the board has played the whole line out. Every set you play through has Auto next.
- **22 Nov** (app #21): Open pinned at `8ab8ef6` (Open #25–#27: a crossfade between tabs, your prep in your games, Practise
  a prep slip). Sets `open-8ab8ef6-7dba3697`, the same puzzles as before.
- **22 Nov, the rename** (Open #28, app #24): the site and the app are shown as **Think Ahead** (his call; final once
  App Store Connect accepts it, #35/#36). Kept: repo names, `/chess-lab-open/`, storage keys and the export format,
  bundle ids.
- **22 Nov, iPad** (Open #29, app #28; `docs/08-ipad.md`): 1.0 ships for iPhone and iPad. `WatchBridge.status()` says
  which device; the site names the iPad and hides the watch and vibration rows there; in the app only the bundled
  Stockfish is used (no CDN fallback: 2.5.2); iPad layout fixes; Browsers checks iPad sizes. Open pinned at `94194dc`,
  sets `open-94194dc-7dba3697` (same puzzles). App Store prep (nothing sent): `docs/07-app-store.md` (app #27).
- **22 Nov, the App Store record** (app #30): "Think Ahead: Chess Trainer" (Apple ID 6838133966), explicit App IDs, 4+,
  Data Not Collected, free in 174 regions, DSA non-trader, the 1.0 text, screenshots, review notes and contact, manual
  release. Only a build is missing (`docs/07-app-store.md` steps F–G, written out; a trial archive scanned clean).
- **22 Nov, his device test** (all of `docs/06-device-test.md`, on iPhone, watch and iPad; his notes are in the
  checklist artifact, see memory): **the sync works** (steps 10–13, 18), and airplane mode, backup/restore and the iPad
  passed. Fixed on 23 Nov (Open #32, app #34; Open pinned at `7d4d742`, sets `open-7d4d742-7dba3697`, same puzzles):
  a wrong tap left stale dots, Hint kept the old selection, a vertical drag scrolled instead of moving the piece,
  reminder wording, iPad welcome width, Win% notes shortened with a new **Help** page (Extra → Help), the watch's
  Calculation grade buttons, a sync after a restore or a new watch app (WatchBridge `watch` event). Installed on his
  three devices; his recheck followed.
- **23 Nov, his recheck** (round 2 of the checklist): the fixes held. From his notes (Open #33–#36, app #36/#37; Open
  pinned at `94d354c`): the iPad board fits above the bottom bar on its side, then an iPad on its side (touch,
  landscape, 1000–1180 px) gets the desktop's three columns; a drag on your own piece while the reply is coming no
  longer scrolls; Settings has jump buttons; Help answers are in labelled lines; Guess the move has **critical
  moments** (★, a brass ring, `site/data/gtm/critical.json`, 12 of 17 games marked; 5 left for him) and a tries
  setting. Installed on his three devices (23 Nov). His verdict was "ready after fixes": a look at these, then
  TestFlight (with his yes). Not reproduced: a jump down on Today's first puzzle once (roadmap).
- **23 Nov, after the recheck** (Open #37–#40, app #39–#41): review fixes; Drills record one result per attempt; and
  (his iPhone, Chrome) a solved puzzle or drill and a finished or read game scroll the page again: a board blocks swipes
  on its pieces only while it takes a move (`makeBoard` keeps `.movable` only then; `board.lock()` on solve/finish).
  Open pinned at `f61e10c`, sets `open-f61e10c-7dba3697` (same puzzles); installed on his three devices. Next: TestFlight
  (with his yes).
- **24 Nov, his iPad** ("a weird scroll/zoom issue at first, on Today"; Open #41, app #43): in the app,
  `env(safe-area-inset-top)` is 0 for the first moments, so Open's scroll padding missed the status bar until something
  recalculated it and Today's first scroll put the board's top row under the tab row (likely also his iPhone's one-off
  "jump", roadmap). Open now watches its `#tv-safe` ruler; `phonefix.js` §4 tests it. No real zoom (scale stays 1).
  Open pinned at `d3c3a22`, sets `open-d3c3a22-7dba3697` (same puzzles); installed on his three devices.
- **26 Nov, Open's quick fixes** (Open #42; roadmap #257, #258, #263–#265, #287, #288): Next skips the item on the
  board, "Solved, back in 3 days", Calculation's stale Stockfish check dropped, Today ticks an opening played as the
  other side, Save drills keeps its run, first-time wording, and in the app one welcome card then a board (#288, the
  optional hook in `shared/native.js`). Open pinned at `3450298`.
- **26 Nov, seven roadmap rows** (Open #43, app #47): the watch records a wrong first move at once (#259); a stale
  Auto next timer no longer swaps the puzzle (#261); an unreadable progress.json is kept aside, never replaced, and old
  or newer formats read (#266, `WatchProgress.open`); Tactics rates only the first try at a puzzle, on the site and
  the watch, and a watch result keeps its own time (#260); in the app Export goes to Files, Review on Lichess opens
  Safari, Print uses `WatchBridge.print` (#267); Restore asks first and keeps a copy (#268); the iPhone is portrait
  only for 1.0 (#289; iPad keeps all four). Open pinned at `f13e299`.
- `app_guard.py all` scans what git would commit in a git worktree too (26 Nov 2026, roadmap #396: it used to walk the
  gitignored www/, build/open and ios/App/App/public there, because a worktree's `.git` is a file). The canary checks it.
- **27 Nov, Open's polish batch** (Open #44; roadmap #262, #290, #275, #291, #276, #269): Tactics Solution and Skip,
  touch polish (44 px targets, no key hints on touch), due counts on each tab and Today, Help per page, Analyze's
  offline and rate-limit messages, storage full never silent. Leak guard scans what git would commit inside a
  worktree (app #48, #396). Open pinned at `9f5b602`; installed on his three devices.
- **27 Nov, the launch wants** (Open #47, this app's `claude/watch-howto-278`; roadmap #277, #279, #399, #280, #278):
  Play keeps a game in progress, Analyze remembers you and keeps the screen awake, a home-screen icon for the website,
  the reminder also covers the first due day after the coming week (`shared/native.js`); the watch has a how-to on
  first launch (and Settings → How it works), the status under the board on the first screen, a ‹ Back chip beside
  Next, and a lighter tap for a right move mid-line. Re-pinned to the merge, `3a6f551` (app #51).
- **28 Nov, Navy & Maple** (Open #48, roadmap #198): the visual refresh: warm paper and navy grounds, brass accent,
  rounder cards (12 px, 16 px), new `--primary` / `--on-primary` roles; the maple board and cburnett pieces unchanged,
  ids and keys unchanged. Open pinned at `7d6432b`; installed on his three devices (iPhone, iPad, watch).
- **28 Nov, missed tactics come back on the watch** (roadmap #285): a puzzle whose last try was a miss is due from the
  next day (`Rules.missDue`, Blind's rule for a miss), oldest first, before new ones; a solve clears it; the retry isn't
  rated. Home: "N to try again · M new". Misses synced from the site come back too.
- **28 Nov, iPhone SE** (Open #46, #49; app #50 and this pin; roadmap #292): Guess the move's bar shows "Read" / "Next"
  on phones (`data-short`); the ↑ / ↓ Board pill never covers a control (`nav.js` `mvPlace`: right, left, arrow only,
  or hidden). Open pinned at `ff5e322`, sets `open-ff5e322-7dba3697` (same puzzles); installed on his three devices.
- **28 Nov, the widget, the complication and PGN sharing** (roadmap #34; branch `claude/widget-complication-pgn-34`, Open
  `claude/app-widget-pgn-34`; app #55, Open #51): two new targets, paired by hand in `project.pbxproj`: `Widgets`
  (`…chessopen.widgets`: reviews due or when the next comes, home screen and Lock Screen) and `Complication`
  (`…watchkitapp.widget`, renamed from `…complication`, an id Apple refused: tactics to try again, Blind due, the rating), each reading a forecast (ThinkAheadKit
  `Glance`: a point at each moment a count changes) from the App Group `group.com.suhaasnarayanan.chessopen`
  (entitlements in `ios/App/Extensions/`). The page writes the iPhone's (`Native.glance`, `WatchBridge.setGlance`); the
  watch app its own (`Store.updateGlance`). PGN: a .pgn opens in the app from Files, Mail, AirDrop, share sheets
  (`Incoming.swift`, `WatchBridge.incoming`; the page asks: Analyze, a repertoire, Guess the move); Play's Share PGN
  (`WatchBridge.share`); Share PGN under a finished watch puzzle. The build scan checks `.appex` bundles too. Open
  pinned at `18bc463` (Open #51, #52), sets `open-18bc463-7dba3697` (same puzzles). The App Group and the two new App IDs
  get registered by Xcode's automatic signing at the first device build, which needs his Apple account signed in to
  Xcode (Settings → Accounts; "No Accounts" otherwise).
- **Uploads** (app #59): 1.0 (1) on 28 Nov (main `4b657a8`, Open `78f3f63`, by `xcodebuild -exportArchive`) and
  **1.0 (2) on 1 Dec** (main `90743d2`, Open `74f2e57`, by him from Organizer, whose "Manage version and build
  number" raised the build to 2 in the upload; the project still says 1). Both scanned clean. Next: TestFlight internal
  testing on his devices (step G of `docs/07-app-store.md`). **1.0 (3) on 1 Dec** (TestFlight notes round 1: main
  `360f41d` + the build number, Open `b103e1e`, by `xcodebuild -exportArchive`; the project now says 3; scan clean, 163
  files). **1.0 (4) on 3 Dec** (the deep review fixes, app #63/#64: main `84af178`, Open `b103e1e`, by `xcodebuild -exportArchive`; scan clean, 163 files; `check_bundle.py` passed). **1.0 (5) on 3 Dec** (the third review round, app #66/#67: main `ea69cda`, Open `384459e`, by `xcodebuild -exportArchive`; scan clean, 168 files; `check_bundle.py` passed; installed on his three devices). **1.0 (6) on 4 Dec** (option B, the watch's history, app #68: main `3f81a0e`, Open `b1c8846`, by `xcodebuild -exportArchive`; scan clean, 169 files; `check_bundle.py` passed; installed on his three devices). **1.0 (7) on 4 Dec** (the puzzle widget, App Shortcuts, bump_open.py: app #70/#71/#73, main `4951e0a` + the build number, Open `c9eccae`, by `xcodebuild -exportArchive`; the guard now unpacks Siri's phrase data `nlu.lzfse` (#74); scan clean, 176 files; `check_bundle.py` passed; installed on his three devices). **1.0 (8) on 4 Dec** (#200, #199, #481 and the accessibility work, CLR-293: app #75–#78, main `afb91bc`, Open `090597f`, by `xcodebuild -exportArchive`; scan clean, 177 files; `check_bundle.py` passed; installed on his three devices). **1.0 (9) on 26 Dec** (his "install and upload": the site's work since 1.0 (8), Open #69–#87; app main `7818f40`, Open `c78afd8`, archived with `CURRENT_PROJECT_VERSION=9` on the command line, the project says 9 since; by `xcodebuild -exportArchive`; scan clean, 178 files; `check_bundle.py` passed; same puzzles, `open-c78afd8-7dba3697`; installed on his iPhone, iPad and watch). **The next upload is 1.0 (10)**.
- **1 Dec, TestFlight notes round 1** (his iPhone; Open #58, #57; roadmap rows "Openings: the result shown twice", "Extra
  shows a due badge", "Analyze my games sat alone", "Today: make Analyze my games clear", "Redo line gets the usual redo
  arrow"): Openings drops the strip under the board (the card says the result once); Extra's "N due" badges show on phones
  (`.xmenu.grouped a > span` only); on phones Analyze my games heads a **Games** group (with Blunder check, Players); Today
  leads with a Your games card until you have drills; Redo line has a ↺ icon. Watch has 40 starter videos by series (Open
  #57). Open pinned at `b103e1e`, sets `open-b103e1e-7dba3697` (same puzzles); installed on his three devices.
- **3 Dec, the deep review** (app #63, #64 and this round; Open #60): VoiceOver on the watch board, Larger Text on the
  puzzle page, Home's counts once per change, the sets read off the main thread, lenient iPhone states, two sync edge
  cases (clock ahead, compaction with the iPhone app), a copy of the watch's progress before an iPhone state with fewer
  games (`WatchProgress.losesHistory`), `tools/check_bundle.py`, Kit CI on PRs and main only. Watch Tactics: a wrong move
  anywhere in the line is the miss (Open #60, his call). Open pinned at `384459e` (its CSP, licences, structured data;
  the guard allows `schema.org` and `www.adobe.com`), sets `open-384459e-7dba3697` (same puzzles).
- **3 Dec, the watch hands its history back** (option B, his call; this app's `claude/watch-history-b`, Open
  `claude/watch-history-b`): when an iPhone state would lose games (`losesHistory`), the watch keeps its copy and sends
  its whole progress (`WatchHistory`, a `transferFile` of kind `history`, one at a time). The iPhone app keeps it
  (`WatchBridge.getHistory` / `clearHistory`, a `history` event) and the page asks "Bring in your watch's progress?":
  Bring them in merges by Open's rules (a record the iPhone lacks or has older; a rating that counted more games), No
  (a Reset meant it) takes nothing. Either way the history is forgotten and the watch follows the iPhone. Open pinned at `b1c8846` (Open #61, a lighter first load; #62). Lands in 1.0 (6).
- **4 Dec, for 1.0 (7)** (his picks; app #70–#72, Open #63): **App Shortcuts** (#480, `Shortcuts.swift`: Start
  today's session, Tactics, Blind tactics in Spotlight, Siri and Shortcuts, through `Incoming.open`; the guard scans
  `.actionsdata` as text); **`tools/bump_open.py`** (#482: a pin bump's every step in one command, commits nothing);
  the **puzzle widget** (#479, `PuzzleWidget.swift`: Today's next puzzle as a board, small, large and StandBy, from the
  glance's `puzzle` (Kit `Glance.Puzzle`, checked: legal setup move, one king each); a tap opens it in Tactics by
  `thinkahead://puzzle?id=`; Open's maple board and cburnett pieces in the widget's own catalog). Open pinned at
  `c9eccae`, sets `open-c9eccae-7dba3697` (same puzzles). Not yet checked on a device: a shortcut run from Spotlight.
- **4 Dec, toward 1.0 (8)** (app #75 and this PR, Open #64; roadmap #200, #199, #481): watch Blind goes to 10, 12 and 16
  hidden moves on 44 mm and larger (`blindMaxPlies`: the sets carry 16; 40/41 mm stay at 8, #284); Back up now also
  opens iOS's Save to sheet for a copy anywhere, such as iCloud Drive (`WatchBridge.saveTo`); the app asks for a rating
  on the 5th day Today's session is finished, again only after 120 days (`Native.sessionDone`, `WatchBridge.requestReview`;
  none in TestFlight). Open pinned at `b35fe1a`, sets `open-b35fe1a-7dba3697` (same puzzles).
- **4 Dec, accessibility** (Open #65-#67, roadmap CLR-293): a board that takes moves is one Tab stop played with the
  arrows and Enter/Space, moves said in `#board-live`, a screen reader's activation counts as a tap; dialogs keep the
  focus and close on Escape (`window.Dialogs`; the app's own sheets still wait for their buttons); hidden drop-downs
  are aria-hidden. Open pinned at `9c797ef`, sets `open-9c797ef-7dba3697` (same puzzles). Not yet checked on a device:
  VoiceOver on the iPhone board, an iPad hardware keyboard on Today and Tactics.
- **4 Dec, Dynamic Type** (Open #68, CLR-293): on iOS the page's text follows the system text size
  (`site/js/textsize.js`: root font-size min(system body size, 21px), 17px at the default, `html.dt`); the phone tab bar
  keeps its size. Checked in the simulator at the largest accessibility size: capped, tab bar on one line. Open pinned at
  `090597f`, sets `open-090597f-7dba3697` (same puzzles). Build number 8 for **1.0 (8)**.
- **4 Dec, after 1.0 (8)** (Open #69, the last of CLR-293): list dots said in words, Today's heading, a skip link. Open
  pinned at `470cd37`, sets `open-470cd37-7dba3697` (same puzzles); for the version after 1.0 (8), build number unchanged.
- **4 Dec, phone landscape** (Open #70-#72; CLR-395): a phone on its side (landscape, under 500 px tall) gets the board
  in a sticky left column. Not reached in the app: the iPhone is portrait-only and iPads are at least 768 px tall (board
  pages pixel-identical at the four iPad sizes). Open pinned at `e17074b`, sets `open-e17074b-7dba3697` (same puzzles).
- **4 Dec, before going public** (roadmap #37, #477): the last history scan is done and the repo is safe to make
  public as it is (`docs/07-app-store.md`, step 4; delete CI run 43906341182 first). 1.0 is not offered on Mac or
  Vision Pro (his call): untick both in Pricing and Availability (step D). Both steps are his.
- Two Open PRs that pass apart can fail together (#34 + #35 on 23 Nov: a test listed Settings groups by name). Run
  Open's unit tests on main after merging more than one, before pinning.
- Open's deploy can fail with "No artifacts named github-pages" (a GitHub timing race; 22 and 23 Nov). Don't re-run
  the failed job (that leaves two artifacts): start a fresh run with `gh workflow run ci.yml --ref main`.
- Open's unit tests run out of memory on his Mac's Node 26; run them with `node --max-old-space-size=8192 run.js`
  (CI uses Node 22).
- The privacy policy is live: https://suhaasnarayanan.com/chess-lab-open/#about (Open #20; in the app since the pin bump).
- **4 Dec, the product page** (roadmap CLR-545): `docs/10-store-listing.md` has every App Store field to paste, the
  screenshots (`tools/store_screenshots/shoot.py`: iPhone 6.9" and 6.3", iPad 13", watch, from a made-up player's
  progress) and his clicks to Submit for Review. No app preview for 1.0.
- Open later: sending newer sets from the iPhone (design §2.4); the name;
  Open's welcome card shows again after a restore (harmless); Back up to a chosen place, longer watch
  lines (roadmap ideas from the device test). The private kit's shared copy is at Open `7d6432b` (28 Nov), the same
  Open as this app.
- Stage 1 (each step asks first): the checklist at the end of `docs/05-stage0-report.md`.
