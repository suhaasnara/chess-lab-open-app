# Stage 0: milestone plan

Status: **proposal, waiting for Suhaas's yes.** Stage 0 is free: no purchase, nothing published, the private site,
app and progress store untouched. It ends with both public apps (iPhone and Apple Watch) running on his iPhone 15 Pro
and Apple Watch Ultra 2 with free signing, and every leak check green.

**How the PRs work.** Small PRs, one idea each. Every PR waits for your yes before it is merged. PRs to
chess-lab-open also change the live website when merged (GitHub Pages deploys main), so those say exactly what changes
on the site (in most of them: nothing a visitor can see). The leak checks come **before** any app code, so the first
line of Swift already lands in a repo that is being scanned.

Anything that needs your Mac (building to a device, the first Xcode run) is marked 🖥. I prepare it, you press Run.

---

## Step 0 (you, 2 minutes)

On github.com: **New repository** → name `chess-lab-open-app`, **Private**, no README, no licence, no .gitignore (an
empty repo, so its history starts with PR 1). Tell me when it exists and I attach it to the session.

## Milestone A: the repo and its guard

| PR | Repo | What | What you'll see | How it's checked |
| --- | --- | --- | --- | --- |
| 1 | app | These four docs, `LICENSE` (GPL-3.0 text), a short `README.md` | The docs on GitHub, private | Open's guard run over the folder before the first push (run on 16 Nov: see the project log); you read them |
| 2 | private kit | `tools/privacy/` gets the app's plain denylist (hosts, ids, book titles, the alpha and screenshot files) and a script that prints its hashes. Tooling only: the site, Pocket and the app don't change, nothing deploys | Nothing changes anywhere you use | Kit tests unchanged; the script's output pasted into PR 4 |
| ~~3~~ | ~~Open~~ | **Dropped (16 Nov):** canary entries baked into Open's lists turned out unnecessary. The app's canary adds its made-up entries to the pinned guard's lists at run time (as Open's own `tests/guard_test.py` does), and the pin check proves the real lists are Open's. So Open, a live site, isn't touched | | |
| 4 | app | `tools/guard/`: the pinned copy of Open's guard + `PIN.json`, `app_guard.py` (§1, §2 of `03-leak-prevention.md`, with the canary and the history scan in the same file), `assets.lock`; workflow `guard.yml` (Linux) on every push: canary → pin check → repo scan → history scan | A green check on every commit from here on | CI; the PR shows scratch runs where a check switched off makes the canary red |

## Milestone B: Open learns to be an app (website unchanged)

| PR | Repo | What | What you'll see | How it's checked |
| --- | --- | --- | --- | --- |
| 5 | Open | `site/shared/native.js` (Native, Due, WatchSets, watchSync v2, the "iPhone app" Settings card, the first-launch, reminder-ask and restore cards) and `site/js/native.js` (Open's due counters; the tactic / calc / blind watch sets on Open's keys; the `watch-applied` ledger in the Store; the backup hook). Inert outside the app | **Nothing on the website**: screenshots before/after identical | New headless tests with fake plugins (as the kit's t55/t56): counters read only; each watch result recorded with the right keys; duplicates once; out-of-order Blind result doesn't overwrite; the state for the watch; the cards. Browser smoke in Firefox, Chromium, WebKit; guard |
| 6 | Open | The **About** page (P5): privacy policy, licences, source links | **A new page on the website** (Extra → About, and a link in Settings) | Tests; your read of the privacy wording (it becomes the App Store privacy policy) |
| 7 | Open | `tools/build_watch_sets.js` (Node + Open's chess.js): the three watch sets with precomputed SAN, UCI, real positions, Blind's legal moves, mate-in-one alternatives; a version string; sizes printed | Nothing on the website; the sets as a CI artifact | Tests: every move legal and SAN matching (as the kit's t56), every Blind hidden line reaches the real position, legal-move lists match chess.js; sizes within budget (≤ 5 MB) |

## Milestone C: the iPhone app on your iPhone

| PR | Repo | What | What you'll see | How it's checked |
| --- | --- | --- | --- | --- |
| 8 | app | The Capacitor 8 project (`npx cap add ios`, SPM): `com.suhaasnarayanan.chessopen`, "Think Ahead"; `tools/fetch_open.sh` + `open-pin.json` (copies a pinned Open build into `www/`, builds the watch sets); no `server.url`; `Info.plist` (no encryption, App-Bound Domains only if needed); `PrivacyInfo.xcprivacy`; workflow `app-build.yml` (macOS, by hand while private): simulator build, launch, screenshot, a network check, build scan | CI's simulator screenshot: Open's Today inside the app. 🖥 **On your iPhone: "Think Ahead" next to Chess Lab, opening offline in airplane mode** | Build scan green; in the simulator: Stockfish answers, `data/*.json` load, a Lichess API call and a tablebase call succeed from `capacitor://localhost` (CORS) |
| 9 | app | Native features: Haptics, Local Notifications, Filesystem (backup to Files + restore), `UIFileSharingEnabled`; the plugins wired to PR 5's hooks | 🖥 On your iPhone: the Settings card; a test reminder; a right move taps, a wrong one buzzes; "Think Ahead backup.json" in Files; delete the app's data (reinstall) → the restore offer | Open's fake-plugin tests; simulator: the backup file is written and read back; build scan |

## Milestone D: the watch app on your watch

| PR | Repo | What | What you'll see | How it's checked |
| --- | --- | --- | --- | --- |
| 10 | app | The watch target (`…chessopen.watchkitapp`, runs independently, watchOS 10+); Swift brought over by `import_private_swift.py` (§5 of the leak doc); cburnett pieces (PDFs made from Open's SVGs by a script) and the maple board; the bundled sets; the watch's own progress (`progress.json`, base + log); Home (W1), first launch (W0), Tactics (W2), Settings (W5), About (W6) | 🖥 **On your watch, with the iPhone in airplane mode: Think Ahead opens, tactics work, the rating moves** | Swift unit tests (macOS CI) for the progress model: the Elo update matches Open's, the log replays on top of the base, compaction; build scan covers the watch bundle; `assets.lock` lists every image |
| 11 | app | Calculation, both modes (W3a, W3b) with the switch; Blind tactics (W4) with the legal-move rule, reviews (3/7/21 days) and Auto plies | 🖥 All three sets on the watch | Swift tests: Open's Calculation score from a played line; Blind's review due-dates match Open's `due()` on the same records; illegal taps aren't misses |

## Milestone E: watch and iPhone together

| PR | Repo | What | What you'll see | How it's checked |
| --- | --- | --- | --- | --- |
| 12 | app (+ Open pin bump) | Sync v2: WatchBridge v2 (results in, `state` and `sets` out); the watch's log, resend after 10 minutes, and state merge; Open's `watchSync` v2 wired in | 🖥 Solve a few on the watch away from the phone; open Think Ahead on the iPhone: "Recorded 5 results from the watch"; the watch says "Synced"; the same ratings on both; your iPhone's Tactics shows them solved | The conflict table (`01-design.md` §2.5) as tests on both sides: JS (fake bridge, duplicate and out-of-order deliveries, restore from backup) and Swift (state arrival drops confirmed entries, keeps the rest) |
| 13 | app | Stage 0 wrap-up: the README walkthrough (both apps with free signing, the weekly re-run, the 3-apps-per-device and 10-App-IDs-a-week limits), a placeholder icon (generated: a cburnett knight), a full history scan and build scan report, the Stage 1 checklist | 🖥 **Both apps on your iPhone and watch, every check green.** Stage 0 done | Build scan on a Release archive (unsigned, as Stage 1's upload will be), history scan, canary |

---

## After Stage 0 (each asks first)

- **Make the repo public** (your yes): after a last history scan. Needed before anyone else gets the app (GPL).
- **Stage 1** (ask before paying USD 99): enrol, register the two App IDs, the App Store Connect record (reserves the
  name), internal TestFlight to yourself.
- Stages 2 and 3 as in the project plan.

## Weekly re-signing, for the record

With free signing every app stops opening after 7 days. With both the private and the public apps that is four
Xcode runs a week (two schemes per project). If that gets annoying, it is the same trigger as before for thinking
about enrolling (builds then last a year).

## Open questions (none blocking Stage 0's start)

1. The final name (parked for a name brainstorm). The bundle id doesn't depend on it.
2. Whether the private kit should later move onto Open's shared `native.js` (a separate change, your call).
3. The app icon (Stage 0 uses a generated placeholder).
