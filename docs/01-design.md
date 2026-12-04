# Think Ahead: design (Stage 0)

Status: **the plan being followed.** Written 16 Nov 2026, refreshed 18 Nov 2026 (what changed: `README.md` in this
folder). Built so far: the leak guard (this repo) and the app layer in Open (`site/shared/native.js`, `site/js/native.js`).
"Think Ahead" is the name since 22 Nov 2026 (the website carries it too); the store name is only confirmed when it is
reserved in App Store Connect.

This repo is the public iPhone and Apple Watch app around **Open**, Think Ahead's website (github.com/suhaasnara/chess-lab-open; called Chess Lab Open until 22 Nov 2026).
It is GPL-3.0-or-later because it ships Stockfish (GPL-3.0). It started empty and is never a fork, subtree or
history copy of the private app.

Read in this order: this file, `02-screens.md`, `03-leak-prevention.md`, `04-stage0-plan.md`.

---

## 1. The three repos and what lives where

```
 chess-lab-open (public, MIT)          chess-lab-open-app (this repo, public later, GPL-3.0)
 ──────────────────────────────        ──────────────────────────────────────────────────────
 the website (static, no server)       the iPhone app (Capacitor 8) + the Apple Watch app (SwiftUI)
 site/shared/native.js   ◄──────┐      www/            = a pinned Open build, copied in by tools/fetch_open.py
 site/js/native.js (Open's      │      ios/App/App/    = iPhone native code (WatchBridge v2, backup)
   counters + watch sets)       │      ios/App/Watch/  = the watch app
 tools/build_watch_sets.js ─────┼────► ios/App/WatchSets/ (generated, not committed)
 tools/privacy_guard.py  ───────┼────► tools/guard/ (pinned copy + this app's extra checks)
                                │
 the private kit (private)      │      the private app repo (private)
 ──────────────────────────     │      ─────────────────────────────
 keeps its own native.js        │      unchanged. The public app takes nothing from it except
 unchanged in Stage 0 ──────────┘      Swift files copied by an allowlist script (03-leak-prevention.md §5)
 (may adopt the shared one later, as a separate opt-in change with its own checks)
```

**Why this split.** The rule from the private project holds: one codebase for the site, thin native shells around it.

- **chess-lab-open owns everything web.** The native hooks (haptics, reminders, the watch sync, the Settings card)
  are JavaScript that runs inside the page, so they live with the page. A new file, `site/shared/native.js`, holds the
  generic machinery; `site/js/native.js` holds Open's own registrations (which sections have reviews, which sets go to
  the watch, which progress keys they use). On the website `Native.app` is false and all of it does nothing, exactly
  as the private site's hooks do in Safari.
- **This repo owns everything native**: the Xcode project, Swift plugins, the watch app, and the scripts that pull a
  pinned Open build into `www/` and build the watch sets from it.
- **The private kit is not touched in Stage 0.** Its `native.js` keeps working as now. Moving the private site onto
  the shared `native.js` is possible later, but it would change the private site, so it would be its own change, with its
  own Browser check and your yes. (The earlier plan said "move the generic half"; I recommend not doing it in Stage 0,
  because "my private app and site keep working exactly as now" is the stronger rule.)

### 1.1 Why the site is bundled, not loaded from the web

The private app loads its live site. This app instead ships a copy of Open inside itself (`www/`, about 39 MB:
31 MB of data, 7 MB of Stockfish). Three reasons, from the plan's research:
1. **Offline from the first launch.** App Review switches on airplane mode and opens the app (guideline 4.2).
2. **Apple reviews exactly what ships** (2.5.2: an app must not download code that changes what it does).
3. **No dependency on GitHub Pages** staying up or unchanged.

The cost: a change to Open reaches the app only in a new app build. `tools/open-pin.json` records which Open commit
(and the SHA-256 of every copied file) each app build carries, like the private kit's `PIN.json`; `tools/fetch_open.py`
copies it into `www/` and refuses any file that differs from the pin.

How a page that is just files can run "as an app": Capacitor serves `www/` from a private origin,
`capacitor://localhost`. To the page it looks like a normal website, so `localStorage`, `fetch('data/tactics.json')`
and the Stockfish worker all work. What must be tested early is everything that leaves the device: the Lichess,
Chess.com and tablebase APIs answer cross-origin requests (CORS) from that origin, and the App-Bound Domains setting
(which the private app needs for its service worker) must not block them. That is the first thing PR 8 checks: if
an API refuses that origin, the design changes, so it is found before anything is built on top.

### 1.2 Bundle ids and targets

| Target | Bundle id | Notes |
| --- | --- | --- |
| iPhone app | `com.suhaasnarayanan.chessopen` | Display name "Think Ahead" on the home screen (the full name is too long for an icon label) |
| Watch app | `com.suhaasnarayanan.chessopen.watchkitapp` | `WKCompanionAppBundleIdentifier` = the iPhone id; `WKRunsIndependentlyOfCompanionApp` = YES |

`WKRunsIndependentlyOfCompanionApp = YES` tells watchOS (and later the App Store) that the watch app is complete
without the iPhone app: someone can install only the watch app. That is the decision "the watch works on its own"
written into the app's settings.

**Signing.** Suhaas joined the paid Apple Developer Program on 16 Nov 2026, so Stage 0 builds use his paid team with
automatic signing, the same team as the private app. That means a build on his devices lasts a year (no weekly
re-run), and the free account's limits (3 apps per device, 10 new App IDs a week) no longer apply. Xcode registers the
two bundle ids above the first time each scheme is run. What stays behind his yes: the App Store Connect record (it
reserves the store name, which is still a working name), TestFlight, and anything else that publishes.

Target and scheme names are neutral (`App`, `Watch`), not the product name, so a later rename touches only the
display names and never the project's structure.

### 1.2a iPad (added 22 Nov 2026)

The App target runs on iPhone and iPad (`TARGETED_DEVICE_FAMILY = "1,2"`); the watch pairs only with an iPhone. The site
learns which device it is on from `WatchBridge.status()` (`device: "phone" | "pad"`). On an iPad it names the iPad and
hides the Apple Watch and vibration rows. Inside the app, only the bundled Stockfish is ever used (no CDN fallback;
App Review 2.5.2). The plan and what was checked: `08-ipad.md`.

### 1.3 The Xcode project, set up as the private app's (what already works there)

| Setting | Value | Why |
| --- | --- | --- |
| Capacitor | 8.6.2, exact versions in `package.json` (`core`, `ios`, `cli`; `haptics` 8.0.2, `local-notifications` 8.3.1, plus `filesystem`), `package-lock.json` committed, `npm ci` | The private app's working set; exact pins so CI and the Mac build the same thing |
| Packages | Swift Package Manager only (`CapApp-SPM`), no CocoaPods; `Package.resolved` and the shared schemes committed | A fresh clone builds the same |
| Minimums | iOS 16, watchOS 10 | iOS 16 since 27 Nov 2026 (roadmap #283): the site's layout uses `:has()`, `dvh` (15.4) and container queries (16.0); Capacitor 8 itself needs 15 |
| Swift | Swift 5 language mode, no default MainActor isolation | The private watch code is written for it |
| The watch target | Paired **by hand** in `project.pbxproj`: an "Embed Watch Content" phase on `App`, `INFOPLIST_KEY_WKCompanionAppBundleIdentifier`, `WKRunsIndependentlyOfCompanionApp = YES`; watch sources in a synced folder of that target only | In Xcode 27.2 the new-target wizard's "existing iOS app" picker is greyed out (found on the private app) |
| Compile checks | `xcodebuild … -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build`, and the same for the `Watch` scheme with `generic/platform=watchOS Simulator`; always `set -o pipefail`; **never `-sdk`** | `-sdk` forces every target onto one platform and the embedded watch target then fails; without `pipefail` a failed build piped into `tail` passes |
| `ios/debug.xcconfig` | `CAPACITOR_DEBUG = true` for Debug only | As the private app |
| `contentInset` | `"never"` in `capacitor.config.json`: the page is drawn under the status bar and keeps clear of it itself (Open's `env(safe-area-inset-top)`, Open #21) | As the private app; `"always"` left the page's first paint under the clock |

These two compile checks run on the Mac (free) before every push; the macOS CI job runs them by hand only while the repo
is private (`03-leak-prevention.md` §6).

---

## 2. How the watch works on its own

The private watch app needs the iPhone: it only shows a "pack" that the iPhone built, and it sends every result away
to be recorded on the phone. This watch app is different: **it is a complete trainer by itself**, and the iPhone app,
when present, is a second place that keeps a copy of the same progress.

### 2.1 What the watch carries (v1 sets, all CC0 Lichess data)

All three sets, in full, built from the pinned Open data by `tools/build_watch_sets.js` and bundled in the watch app:

| Set | Puzzles | From Open's | Size (estimates from a 16 Nov mock-up of the format on the real data; exact in PR 7) |
| --- | --- | --- | --- |
| **Tactics** | 11,260, rated 1200–2900 | `data/tactics.json` | ~1.9 MB |
| **Calculation** | 1,092 long puzzles, rated 2200–2800, 4–13 of your moves | `data/calc.json` | ~0.25 MB |
| **Blind tactics** | 3,990, rated 1000–2899, up to 16 hidden plies | `data/blind.json` | ~1.2 MB (the mock-up's 2.3 MB less the legal-move lists, no longer needed) |

About 3.4 MB in all. Nothing from the private kit's book sets is on this watch.

**The watch knows the rules of chess.** Since 18 Nov the private watch's `Board.swift` has a full legal-move generator
(`legalTargets`, checked against the standard perft counts), with `inCheck` and `isCheckmate`; this app brings it over
(`03-leak-prevention.md` §5). So the watch itself:
- ignores a tap that isn't a legal move (a light tick, never a miss: Open's rule) and shows the picked piece's moves as
  dots, in Tactics and Calculation;
- in Blind tactics, plays the hidden moves to reach the real position and checks each tap there (no dots: they would
  give the position away), so "Not a legal move there" needs no list carried with the set;
- accepts any mate on a tactic's last move, as Open's Tactics does, by checking `isCheckmate`.

The puzzle's own move always counts as legal, whatever the generator says (`Board.dests`, as in the private watch), so a
generator bug can never block a solution.

**Why the sets are still rebuilt rather than copied.** Labels and anything Open decides at its own build time are worked
out once, with chess.js, and stored with each puzzle, so the watch never has to turn moves into text:

- Tactics: each move as UCI and as SAN (for the move list).
- Calculation: the whole line as UCI and SAN.
- Blind tactics: the hidden moves as UCI (`hu`, so the watch can play them from the shown position) and as SAN (the
  "Hidden:" line), and the solution as UCI and SAN.

**The cross-check.** `build_watch_sets.js` also writes a test fixture that is never shipped: for a sample of positions
from every set (every Blind real position, and each tactic and calculation step), chess.js's legal moves and FEN. The
watch's Swift unit tests replay the sets with `Board` and must match chess.js exactly, so the two move generators can't
drift apart unnoticed.

### 2.2 What the watch keeps (its own progress)

One file in the watch app's Documents folder, `progress.json`:

```jsonc
{
  "v": 1,
  "sets": "open-8eb0c44-3f2a91c0",          // the sets version in use (see 2.4)
  "base": {                                  // the last state the iPhone confirmed (empty on a watch-only install)
    "made": 1763280000000,                   // when the iPhone built it (ms)
    "tac":   {"r": 1532, "n": 214},          // Open's tac-rating
    "blind": {"r": 1488, "n": 61},           // Open's blind-rating (r, n; the history stays on the phone)
    "recs": {                                // what is already recorded, compact
      "tactic": {"00FF5": [1, 1763200000000]},             // [ok, t]
      "calc":   {"8oXla": [0.5, 1763200000000, 2]},        // [score, t, tries]
      "blind":  {"bt-zYZ1U": [2, 1, 1, 1763200000000]}     // [n, ok, okN, t]
    }
  },
  "log": [ /* every result made on this watch that the iPhone hasn't confirmed yet: the messages in 2.3 */ ],
  "settings": {"calcMode": "play", "plies": 4, "auto": false, "haptics": true, "range": "near"}
}
```

**The model: a confirmed base plus a log of my own changes.** What the watch shows (ratings, which puzzles are done,
what is due) is always `base` with `log` replayed on top, using the same rules as Open (the Elo update, the 3/7/21-day
reviews). When the iPhone confirms some results, they move out of the log because the next `base` already includes
them. On a watch with no iPhone app, `base` stays empty (rating 1500, as for a new Open visitor) and `log` is the whole
history; the watch compacts it (folds the oldest entries into `base` once the log passes 5,000 entries, `WatchProgress.compactAbove`) so the file stays
small.

This is the same idea as "optimistic updates" in web apps: show the user the result at once, and reconcile when the
source of truth answers.

### 2.3 How the watch and the iPhone talk

WatchConnectivity, the same framework as the private app, but with the direction of the pack reversed:

| Message | Direction | WatchConnectivity call | Why that call |
| --- | --- | --- | --- |
| `result` | watch → iPhone | `transferUserInfo` | queued by watchOS, delivered in order even hours later; the private app's proven path |
| `state` | iPhone → watch | `transferFile` (kind `state`) | the iPhone's merged progress for the three sets; can be ~100 KB, too big for application context; a newer one replaces one still waiting |
| `sets` | iPhone → watch | `transferFile` (kind `sets`) | only when the iPhone build carries newer sets than the watch (2.4) |
| `history` | watch → iPhone | `transferFile` (kind `history`) | 3 Dec 2026, option B: only when a state has fewer rated games than the watch (`WatchProgress.losesHistory`: the app reinstalled, a reset, an older backup). The watch keeps a copy, sends its whole progress (`WatchHistory`), and the site asks "Bring them in?" before merging it (newer records win, the rating with more games); No forgets it |

**A result** (one per finished puzzle):

```jsonc
{ "kind": "result", "v": 2,
  "rid": "0F8C…",                 // unique id (UUID), made once on the watch
  "type": "tactic",               // "tactic" | "calc" | "blind"
  "id": "00FF5",                  // the puzzle id, the same id Open uses
  "at": 1763281234567,            // when it was solved, by the watch's clock (ms)
  "sets": "open-8eb0c44-3f2a91c0",
  // per type, the fields Open's own code records:
  "ok": true,                     // tactic and blind: right on the first try
  "late": "solved-late",          // tactic: "solved-late" | "miss" (solution shown)
  "score": 0.67, "secs": 41,      // calc: share of the line followed (Open's rule), time taken
  "mode": "play",                 // calc: "play" | "reveal" (self-graded: Solved 1, Partly 0.5, Missed 0)
  "plies": 4, "peek": false, "gaveUp": false   // blind
}
```

**Delivery is "at least once", recording is "exactly once".** These are two standard ideas worth knowing:
- *At least once:* the watch keeps every result in its `log` until a `state` from the iPhone lists its `rid` as
  recorded. If a result seems lost (not confirmed after 10 minutes and not in watchOS's outstanding queue, or the iPhone
  app was installed after the result was made), the watch sends it again. So a result can arrive twice.
- *Idempotent recording:* the iPhone records each `rid` once. The plugin's pending file already skips a `rid` it has;
  the site keeps a ledger of recorded `rid`s (`watch-applied`, last 5,000) and skips repeats. Twice-delivered,
  once-recorded.

The ledger lives in Open's Store (key `clo:watch-applied`), **not** beside it as in the private site, so it is part of
the JSON export and the backup (2.6). Otherwise, after a restore, results the phone had already recorded could be
recorded again.

**A state** (iPhone → watch), built by the site after each sync:

```jsonc
{ "kind": "state", "v": 2, "made": 1763281300000, "sets": "open-8eb0c44-3f2a91c0",
  "applied": ["0F8C…", "…"],                  // rids recorded (the ledger's last 5,000)
  "tac": {"r": 1540, "n": 215}, "blind": {"r": 1488, "n": 61},
  "recs": { "tactic": {…}, "calc": {…}, "blind": {…} },   // as in progress.json, for every puzzle in the three sets
  "settings": {"plies": 4, "auto": false}                 // Open's Blind tactics setting, as a default for the watch
}
```

On arrival the watch sets `base` = this state and drops from `log` every entry whose `rid` is in `applied`. What is
left in `log` (results made after the iPhone built the state) is replayed on top, so nothing the user just did
disappears.

**When the iPhone syncs:** 4 s after the page loads, each time the app comes to the front, when results arrive (the
bridge's `results` event), after a restore from a file, and when a watch app is newly installed (the bridge's `watch`
event, from `sessionWatchStateDidChange`; added 23 Nov 2026 after his device test, where a reinstalled watch waited for
Sync now). Settings → the app card also has **Sync now**.

### 2.4 Which sets the watch uses ("the iPhone refreshes the sets")

Every set file carries a version, `open-<Open commit>-<first 8 hex of the data's SHA-256>`. Both the watch app and the
iPhone app bundle the sets of their own build. When they meet, the iPhone sends its sets only if its version is
**newer** (by the build date stored in the file) than the watch's. The watch keeps the newer of its bundled copy and
what it received.

In practice both apps come from the same build and carry the same sets, so this rarely does anything. It matters when
one side is updated and the other isn't: while developing you can run only the iPhone scheme, and later on the store
iOS and watchOS update the two apps separately.

### 2.5 Conflicts, and what wins

The iPhone (the site's progress in the app's localStorage) is **the source of truth** whenever it exists. The watch is
another place to solve that reports in. The rules, one case at a time:

| Case | What happens | Why |
| --- | --- | --- |
| A watch result arrives | The site records it with **the same code as solving it on that tab** (`WatchSets.apply` calls Open's own save functions), oldest first by `at` | Parity with the site: one set of rules, not two |
| The same puzzle solved on the iPhone and the watch before they synced | Whichever reaches the site's progress first is the first try (rated); the other is recorded as a repeat, exactly as if it had been solved twice on the phone | Open's rule: only the first try at a puzzle counts. A rare case; the error is at most one rating step (K = 16 or 32 points) |
| Ratings differ between watch and phone | The phone's rating wins. The watch shows `base` (the phone's last rating) + its own unconfirmed results, then snaps to the phone's number when the next `state` arrives | One rating, worked out in one place |
| Calculation solved twice | Open keeps the best score and counts tries: both results merge naturally | Open's rule |
| A Blind result older than the phone's record of that puzzle | Counts (`n`, the history) are added; the review state (`ok`, `okN`, `t`) is not overwritten by older news | The 3/7/21-day schedule must follow the latest try |
| Watch-only use, then the iPhone app is installed | The watch's whole `log` is sent (it was never confirmed) and recorded in time order; the iPhone then sends a `state` | Nothing lost; same path as everyday sync |
| Results already on the iPhone, then the watch app is deleted and reinstalled | The watch starts empty and gets everything back with the next `state` | The phone keeps everything |
| The watch app is deleted **before** its results reached the iPhone | Those results are lost (watchOS drops an app's queue with the app) | Accepted; the Settings card says when results are waiting |
| iOS clears the app's localStorage | The app restores from the backup in Documents (2.6), ledger included; the watch re-sends anything not confirmed since | Only results recorded after the last backup and also already confirmed to the watch could be lost; a backup is written after every session to keep that window tiny |
| Two watches on one iPhone | Each has its own log; `rid`s are unique; both merge | Nothing special |

These rules get tests on both sides: JavaScript tests in Open (a fake WatchBridge, as the private kit's t55/t56) and
Swift unit tests for the watch's base-plus-log model (run in CI on a Mac).

### 2.6 The backup (iPhone)

Web storage in an app can be cleared by iOS under storage pressure. After each session (when the app goes to the
background, at most once a minute) the app writes Open's own JSON export to
`Documents/Think Ahead backup.json` (with `UIFileSharingEnabled` and `LSSupportsOpeningDocumentsInPlace`, so it shows
in the Files app under "On My iPhone → Think Ahead" and is included in the user's iCloud/computer backups of the
device). If the app starts with an empty Store and a backup exists, it offers to restore it (sketch P4). Later, if
wanted: CloudKit (needs the paid program).

---

## 3. The iPhone app's native parts

| Feature | Plugin | Site side (Open) |
| --- | --- | --- |
| Offline from the first launch | bundled `www/` | nothing |
| Haptics on right / wrong / right-but moves | `@capacitor/haptics` | `Native.verdict(tone)` hooked where Open judges moves (Openings, Tactics, Drills, Endgames, Calculation, Blind tactics, Guess the move) |
| Review reminder (default 7 pm, 7 days ahead) | `@capacitor/local-notifications` | `Due` counters for every Open section with a review schedule (Drills, Endgames, Blind tactics, Blunder check; Openings' review queue if it keeps due dates, checked in PR 3) |
| Apple Watch | `WatchBridge` v2 (local plugin, this repo) | `WatchSets` for tactic, calc, blind on Open's keys; `watchSync` v2 |
| Backup to Files | `@capacitor/filesystem` | a `Native.backup()` hook after sessions; restore offer at start |

Two differences from the private app, on purpose:
- **The notification permission is asked in context**, not 4 seconds after the first launch: either when the user
  turns the reminder on in Settings, or once after the first finished session ("Want a reminder at 7 pm when reviews
  are due?"). Apple's guidance is to ask when the user can see why; reviewers notice prompts at launch.
- **The Settings card says "Apple Watch"**, since Open already has a "Watch" tab (videos).

Later native features (not Stage 0, in the order decided): watch complication, open a .pgn from Files / the share
sheet, home-screen widget, Siri / Shortcuts. The first three were built on 28 Nov 2026 (roadmap #34; CLAUDE.md's status):

| Feature | Native | Site side (Open) |
| --- | --- | --- |
| Home-screen widget (iPhone, iPad; Lock Screen too) | `Widgets` extension; reads `glance.json` in the App Group; `WatchBridge.setGlance` writes it | `Native.glance()`: the reminder's counts now and at each moment one comes due (`Due.add`'s optional `from`, `Due.from`), sent with each reminder plan |
| Watch complication | `Complication` extension in the watch app; `Store.updateGlance` (ThinkAheadKit `Glance.watch`) | none: the watch's own progress |
| Open a .pgn (Files, Mail, AirDrop, share sheets) | `CFBundleDocumentTypes` (imported `org.chess.pgn`, Alternate); `Incoming.swift`; `WatchBridge.incoming()` | a sheet: Analyze my games, Import as a repertoire, Add to Guess the move (`site.pgn`) |
| Share a PGN | `WatchBridge.share({name, text})` (iOS share sheet); on the watch `ShareLink` under a finished puzzle | Play's Share PGN beside Review on Lichess, in the app only |

---

## 4. Licences of what ships (from Open's CREDITS.md)

| Part | Licence | Where |
| --- | --- | --- |
| This app's code | GPL-3.0-or-later | `LICENSE` |
| Open's code (in `www/`) | MIT | Open's `LICENSE`, copied with it |
| Stockfish 18 lite wasm | GPL-3.0 | `www/sf/Copying.txt` |
| chess.js 0.10.3 | BSD-2-Clause | `www/vendor/LICENSE-chessjs.txt` |
| cburnett pieces (site and watch) | GPLv2+ | credited in the app's About page |
| maple board (site and watch) | AGPLv3+ | credited; fine in a GPL-3 work with public source (GPLv3 §13) |
| Lichess puzzles and data | CC0 | credited anyway |
| Fonts | SIL OFL | `www/assets/fonts/OFL.txt` |
| alpha pieces | not free for this use | **never in this repo**; the guard fails on their file hashes |

The watch's pieces are made from Open's cburnett SVGs by a script (vector PDFs in the watch's asset catalog), so
there is no hand-copied artwork to get wrong.
