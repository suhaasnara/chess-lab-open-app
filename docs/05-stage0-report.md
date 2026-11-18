# Stage 0: report

Written 18 Nov 2026, at the end of PR 13. What was built, what was checked and how, what was **not** checked, and what
Stage 1 needs. Plan: [04-stage0-plan.md](04-stage0-plan.md).

## Built

| PR | Here | What |
| --- | --- | --- |
| 1–4 | app #1, #2 | The docs, the licence, the leak guard and its CI |
| — | app #3 | The docs refresh (paid signing, the watch's move generator, what is reused) |
| 5 | Open #10 | Open's app layer (`shared/native.js`, `js/native.js`), inert on the website |
| 7 | Open #16 | `tools/build_watch_sets.js`: the three watch sets and the chess.js fixture |
| 8 | app #4 | The iPhone app: Capacitor around a pinned, bundled Open |
| 9 | app #5 | Haptics, reminders, backup to Files and restore |
| 10 | app #6 | The watch app: its own sets and progress, Home, Tactics, Settings, About; `ThinkAheadKit` |
| 11 | app #7 | The watch's Calculation and Blind tactics |
| 12 | app #8 | Sync v2: results to the iPhone, the iPhone's progress back |
| 13 | app #9 | Placeholder icon and launch image, the README walkthrough, this report |
| 6 | Open #20 | About, privacy and licences (`#about`): the privacy policy, live at suhaasnarayanan.com/chess-lab-open/#about; replaced Open #11 (16 Nov, closed) |

## Checked, and how

**The release build** (an unsigned `xcodebuild archive`, Release, as Stage 1's upload will be; 18 Nov 2026, Open
`55b49bc`, sets `open-55b49bc-7dba3697`):

| Check | Result |
| --- | --- |
| Canary (every guard check catches its plant) | all caught |
| Build scan of `App.app` with `Watch/Watch.app` inside | clean, 142 files |
| Identity | `com.suhaasnarayanan.chessopen` / `.watchkitapp`, "Think Ahead", 1.0 (1), `ITSAppUsesNonExemptEncryption` NO on both, watch runs on its own |
| Privacy manifests | iPhone: no tracking, no data collected, file timestamps C617.1 (the Filesystem plugin); watch: the same, UserDefaults CA92.1 |
| Size | iPhone app 45 MB (Open's data 31 MB, Stockfish 7 MB), watch app 4.6 MB |
| History scan (every commit, blob, path and email) | clean |

**The logic**, in `swift test` (Linux CI on every push, `kit.yml`), each against an independent source:
- the watch's move generator against chess.js on all **177,058 positions** of the 16,342 puzzle lines (same FENs, same
  legal moves), and the standard perft totals;
- Open's rules, with expected values produced by **Open's own JavaScript** run in Node: the Elo update, Blind's
  record (counts, review state, first-try rating), the 3/7/21-day reviews, Calculation's score, Blind's Auto;
- parity of the sync: a `state` captured from Open's own `watchSync` (under its test harness) after three watch
  results; the watch replaying the same three results shows exactly the same ratings and records.

**In the simulators:** the iPhone app opens Open from the bundle with the app's welcome card; a Lichess puzzle loads;
Analyze my games fetched 18 Chess.com games and ran Stockfish on them; Back up now wrote the backup to Documents, and with
the web storage cleared the next launch offered the restore and brought the progress back. The watch app's first
launch, Home, and the Tactics, Calculation and Blind boards render (49 mm Ultra). Every web API Open calls answers the
app's origin, `capacitor://localhost` (`tools/check_network.py`, 7 of 7).

## Not checked (needs your devices, or permissions)

1. **Anything on your iPhone and watch.** No build has run on them yet.
2. **Playing moves on the watch.** The watch simulator can't be driven from the panel, and tapping it through the
   Simulator app needs macOS Accessibility and Screen Recording permission for Claude, which is off.
3. **Sync delivery.** In the paired simulators the watch handed its results to WatchConnectivity and the iPhone sent a
   state, but the simulators delivered neither (background transfers between simulators are unreliable).
4. **Vibration and the reminder** (the simulator can't vibrate; the test reminder wasn't reached by tapping).
5. **The `App build` workflow** (macOS) has never run: it is by hand, to save macOS minutes.

## Left open

- **Bump the app's Open pin** (now `55b49bc`) to `f5c532b` or later, so the app carries the About page (the privacy
  policy is live on the website, but the bundled copy predates it) and the app card's link to it. The watch sets'
  version changes with the pin; the next state from the iPhone carries it.
- **Open: the top safe area.** At first paint the header can sit under the status bar (Open's CSS has no
  `env(safe-area-inset-top)` on the header). Invisible on the website.
- **Open: the welcome card after a restore** shows again (its flag isn't in the backup). Harmless.
- **Sending newer sets from the iPhone** (design §2.4): later; both apps carry the same sets while they come from one build.
- **The real icon** (this one is a generated placeholder) and **the name** (still "Think Ahead: Chess", a working name).

## Stage 1 checklist (each step asks first)

1. Devices: run both schemes on your iPhone and watch; play each set; try the sync (README step 5) and airplane mode.
2. The privacy policy's URL for App Store Connect: https://suhaasnarayanan.com/chess-lab-open/#about (live since
   18 Nov 2026, Open #20). Bump the app's Open pin so the app shows it too.
3. Decide the name; the final icon.
4. App Store Connect: the app record (reserves the name), the two bundle ids, the privacy questionnaire ("Data Not
   Collected", matching the manifests), the export-compliance answer (no non-exempt encryption).
5. A signed archive; the build scan on **exactly that archive** before upload (`app_guard.py build`), its report saved
   with the release notes; then the upload, internal TestFlight to yourself.
6. Before anyone else gets it: a last history scan, then make this repo public (GPL: the source must be available);
   the `App build` workflow can then run on every PR for free.
