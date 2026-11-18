# Stage 0: milestone plan

Status: **built; see [05-stage0-report.md](05-stage0-report.md) for what is checked and what isn't.** Refreshed 18 Nov 2026. Done: Milestone A (PRs 1, 2, 4) and PR 5 (Open PR #10,
`815d853`). Stage 0 spends nothing new: no purchase, nothing published, the private site, app and progress store
untouched. It ends with both public apps (iPhone and Apple Watch) running on his iPhone 15 Pro and Apple Watch Ultra 2,
signed with his paid team (joined 16 Nov 2026; `01-design.md` §1.2), and every leak check green. No App Store Connect
record and no TestFlight in Stage 0.

**How the PRs work.** Small PRs, one idea each. Every PR waits for your yes before it is merged. PRs to
chess-lab-open also change the live website when merged (GitHub Pages deploys main), so those say exactly what changes
on the site (in most of them: nothing a visitor can see). The leak checks come **before** any app code, so the first
line of Swift already lands in a repo that is being scanned.

Anything that needs your Mac (building to a device, the first Xcode run) is marked 🖥. I prepare it, you press Run.

---

## Step 0 (you, 2 minutes) ✓ done

On github.com: **New repository** → name `chess-lab-open-app`, **Private**, no README, no licence, no .gitignore (an
empty repo, so its history starts with PR 1). Tell me when it exists and I attach it to the session.

## Milestone A: the repo and its guard ✓ done

| PR | Repo | What | What you'll see | How it's checked |
| --- | --- | --- | --- | --- |
| 1 | app | These four docs, `LICENSE` (GPL-3.0 text), a short `README.md` | The docs on GitHub, private | Open's guard run over the folder before the first push (run on 16 Nov: see the project log); you read them |
| 2 | private kit | `tools/privacy/` gets the app's plain denylist (hosts, ids, book titles, the alpha and screenshot files) and a script that prints its hashes. Tooling only: the site, Pocket and the app don't change, nothing deploys | Nothing changes anywhere you use | Kit tests unchanged; the script's output pasted into PR 4 |
| ~~3~~ | ~~Open~~ | **Dropped (16 Nov):** canary entries baked into Open's lists turned out unnecessary. The app's canary adds its made-up entries to the pinned guard's lists at run time (as Open's own `tests/guard_test.py` does), and the pin check proves the real lists are Open's. So Open, a live site, isn't touched | | |
| 4 | app | `tools/guard/`: the pinned copy of Open's guard + `PIN.json`, `app_guard.py` (§1, §2 of `03-leak-prevention.md`, with the canary and the history scan in the same file), `assets.lock`; workflow `guard.yml` (Linux) on every push: canary → pin check → repo scan → history scan | A green check on every commit from here on | CI; the PR shows scratch runs where a check switched off makes the canary red |

## Milestone B: Open learns to be an app (website unchanged)

| PR | Repo | What | What you'll see | How it's checked |
| --- | --- | --- | --- | --- |
| 5 ✓ | Open | **Done: Open PR #10.** `site/shared/native.js` (Native, Due, WatchSets, watchSync v2, the "iPhone app" Settings card, the first-launch, reminder-ask and restore cards) and `site/js/native.js` (Open's due counters; the tactic / calc / blind watch sets on Open's keys; the `watch-applied` ledger in the Store; the backup hook). Inert outside the app | **Nothing on the website**: screenshots before/after identical | New headless tests with fake plugins (as the kit's t55/t56): counters read only; each watch result recorded with the right keys; duplicates once; out-of-order Blind result doesn't overwrite; the state for the watch; the cards. Browser smoke in Firefox, Chromium, WebKit; guard |
| 6 ✓ | Open | **Done: Open PR #20** (linked from the footer and Settings rather than Extra). The **About** page (P5): privacy policy, licences, source links | **A new page on the website** (Extra → About, and a link in Settings) | Tests; your read of the privacy wording (it becomes the App Store privacy policy) |
| 7 ✓ | Open | **Done: Open PR #16.** `tools/build_watch_sets.js` (Node + Open's chess.js): the three watch sets with UCI and SAN for every move (the watch has its own move generator since 18 Nov, so no legal-move lists or mate alternatives: `01-design.md` §2.1); a version string; sizes printed; plus a **test fixture, never shipped**, of chess.js's legal moves and FENs for the watch's Swift tests | Nothing on the website; the sets and the fixture as a CI artifact | Tests: every move legal and SAN matching (as the kit's t56), every Blind hidden line playable from the shown position; sizes within budget (≤ 4 MB) |

## Milestone C: the iPhone app on your iPhone

| PR | Repo | What | What you'll see | How it's checked |
| --- | --- | --- | --- | --- |
| 8 ✓ | app | **Done: app PR #4.** **First, a spike:** the CORS check below, before the rest is built. Then the Capacitor 8 project (`npx cap add ios`, SPM), set up as `01-design.md` §1.3: `com.suhaasnarayanan.chessopen`, "Think Ahead", the paid team; `tools/fetch_open.py` + `open-pin.json` (copies a pinned Open build into `www/`, at least `7e94d11`, which has the app layer, and checks every file's SHA-256 against the pin; the watch sets are built in PR 10, where they are first used); no `server.url`; `Info.plist` (no encryption, App-Bound Domains only if needed); `PrivacyInfo.xcprivacy` (no tracking, no data collected; check the plugins' own privacy manifests cover their required-reason APIs, such as Filesystem's file timestamps); workflow `app-build.yml` (macOS, by hand while private; adapted from the private app's): simulator build, launch, screenshot, a network check, build scan; an `xcode-check` agent for the two local compile checks (as the private app's) | CI's simulator screenshot: Open's Today inside the app. 🖥 **On your iPhone: "Think Ahead" next to Chess Lab, opening offline in airplane mode** | Build scan green; in the simulator: Stockfish answers, `data/*.json` load, a Lichess API call and a tablebase call succeed from `capacitor://localhost` (CORS) |
| 9 ✓ | app | **Done: app PR #5.** Native features: Haptics, Local Notifications, Filesystem (backup to Files + restore), `UIFileSharingEnabled`; the plugins wired to PR 5's hooks | 🖥 On your iPhone: the Settings card; a test reminder; a right move taps, a wrong one buzzes; "Think Ahead backup.json" in Files; delete the app's data (reinstall) → the restore offer | Open's fake-plugin tests; simulator: the backup file is written and read back; build scan |

## Milestone D: the watch app on your watch

| PR | Repo | What | What you'll see | How it's checked |
| --- | --- | --- | --- | --- |
| 10 ✓ | app | **Done: app PR #6.** The watch target (`…chessopen.watchkitapp`, runs independently, watchOS 10+, paired by hand in `project.pbxproj` as `01-design.md` §1.3); Swift brought over by `import_private_swift.py` (§5 of the leak doc: `Board`, `TacticView`, `BlindView`, `Palette`, the bridge; the guard must first fail on the private watch folder as a whole); the chess and progress logic in a Swift package, `ios/ThinkAheadKit` (tests on Linux CI, `kit.yml`); cburnett pieces (SVG, kept as vectors) and the maple board copied from the pinned Open by `tools/make_watch_assets.py`; the bundled sets; the watch's own progress (`progress.json`, base + log); Home (W1), first launch (W0), Tactics (W2), Settings (W5), About (W6) | 🖥 **On your watch, with the iPhone in airplane mode: Think Ahead opens, tactics work, the rating moves** | Swift unit tests (on the Mac; macOS CI by hand) for the progress model: the Elo update matches Open's, the log replays on top of the base, compaction; `Board`'s legal moves and positions match PR 7's chess.js fixture on every set; build scan covers the watch bundle; `assets.lock` lists every image |
| 11 ✓ | app | **Done: app PR #7.** Calculation, both modes (W3a, W3b) with the switch; Blind tactics (W4) with the legal-move rule, reviews (3/7/21 days) and Auto plies | 🖥 All three sets on the watch | Swift tests: Open's Calculation score from a played line; Blind's review due-dates match Open's `due()` on the same records; illegal taps aren't misses |

## Milestone E: watch and iPhone together

| PR | Repo | What | What you'll see | How it's checked |
| --- | --- | --- | --- | --- |
| 12 ✓ | app | **Done: app PR #8.** Sync v2: WatchBridge v2 (results in, `state` out; sending newer `sets` from the iPhone (design §2.4) is left for later: both apps carry the same sets as long as they come from the same build, and the iPhone app would have to carry a second copy of them); the watch's log, resend after 10 minutes, and state merge; Open's `watchSync` v2 wired in | 🖥 Solve a few on the watch away from the phone; open Think Ahead on the iPhone: "Recorded 5 results from the watch"; the watch says "Synced"; the same ratings on both; your iPhone's Tactics shows them solved | The conflict table (`01-design.md` §2.5) as tests on both sides: JS (fake bridge, duplicate and out-of-order deliveries, restore from backup) and Swift (state arrival drops confirmed entries, keeps the rest) |
| 13 ✓ | app | Stage 0 wrap-up: the README walkthrough (both apps from a fresh clone: `npm ci`, the Open fetch, the two schemes, the watch-install tips), a placeholder icon (generated: a cburnett knight), a full history scan and build scan report, the Stage 1 checklist | 🖥 **Both apps on your iPhone and watch, every check green.** Stage 0 done | Build scan on a Release archive (unsigned, as Stage 1's upload will be), history scan, canary |

---

## After Stage 0 (each asks first)

- **Make the repo public** (your yes): after a last history scan. Needed before anyone else gets the app (GPL).
- **Stage 1** (each step asks first; the enrolment itself is already done, 16 Nov 2026): the App Store Connect record
  (reserves the name, so the name is decided first), internal TestFlight to yourself.
- Stages 2 and 3 as in the project plan.

## Signing, for the record

The paid team signs builds for a year, so there is no weekly re-run for either the private or the public app. Xcode
registers `…chessopen` and `…chessopen.watchkitapp` the first time each scheme is run on a device.

## Open questions (none blocking Stage 0's start)

1. The final name (parked for a name brainstorm). The bundle id doesn't depend on it.
2. Whether the private kit should later move onto Open's shared `native.js` (a separate change, your call).
3. The app icon (Stage 0 uses a generated placeholder).
