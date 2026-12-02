# From his notes to a fixed build (written 1 Dec 2026)

How a note from Suhaas ("the bar wraps on Openings", a screenshot, a voice memo, a list) becomes a fix on his devices
and, if it ships, a new TestFlight build. Any Claude session that receives feedback on Think Ahead (the site, the
iPhone and iPad app, the watch) follows this, from the first message to the last. The steps are written for Claude;
the parts marked **Suhaas** are his.

## 0. Where notes go

**Suhaas:** start a **new session in this repo** for each round of notes (a sitting of testing, a day's list), named
like "TestFlight notes, round 1". Don't send them to a long session that's busy with something else. A new session
reads this file and CLAUDE.md, so it starts with everything it needs. Write notes however is easiest: one per line, a
screenshot with a sentence, dictated. Say which device if it isn't obvious. Half-formed is fine; Claude asks only what
it can't work out.

A note that arrives in some other session (mid-task) goes to the roadmap as a row (step 1) and is fixed in its own
round, unless it is a one-line fix to what that session is already changing.

## 1. Take the notes in

1. **Number them** and say each back in one line, in your words: what's wrong, where (page, device, size), what
   should happen instead. A note with two problems is two items.
2. **Ask only what blocks you.** If a screenshot or the code answers it, don't ask. Ask in one message, not one per
   item.
3. **Put each item on the roadmap** (the Notion "Chess Lab — Roadmap", named in his global instructions): a new row,
   Product (Public site (Open) / Public app), Type (Fix / Want / Nice to have), scored Impact × Frequency × Confidence ÷
   Effort, Status In progress or Idea, his words in Notes. Search the roadmap first: if a row already covers it, update
   that row instead.
4. **Sort by when it must land:**
   - **Blocks 1.0:** wrong results, lost progress, a crash, anything a reviewer would reject, anything that looks
     broken on a common device. Fixed this round.
   - **Before submit:** clearly wrong but small (wording, spacing, a misplaced control). Fixed this round unless large.
   - **After 1.0:** new features and ideas. Roadmap row only; say so.

   Show him the sorted list before writing code when any item is in "After 1.0" or the split is a judgment call.

## 2. Find where each fix lives

Most of what he sees on the iPhone and iPad is **Open**, the website bundled in the app. Decide per item:

| What he saw | Where the fix goes | Repo |
| --- | --- | --- |
| Anything on a page: layout, words, buttons, boards, puzzles, Settings, Help | Open (`site/`) | `chess-lab-open` |
| Puzzle data, sets, ratings rules shared by site and watch | Open (`tools/`, `site/data/`), then the watch parity tests here | both |
| Status bar, launch screen, icon, vibration, sync, Files, printing, reminders (the native parts) | `ios/App/App/` (WatchBridge) and/or Open's `shared/native.js` | here / both |
| Anything on the watch | `ios/App/Watch/` (screens), `ios/ThinkAheadKit/` (logic) | here |
| Store page, screenshots, age rating, description | App Store Connect (his to change; draft the text) | none |

Then check the **private Chess Lab**: if the same fix applies there (shared look, shared code), say so and propose the
matching change in that project's own session. Nothing private comes into this repo.

## 3. See it before fixing it

Reproduce each item the cheapest way that shows it:

- **Site items:** Open's browser tests at the device's size in **WebKit** (the app's engine): `node
  tests/browser/phonefix.js webkit`, `polish.js webkit`; iPhone sizes 393×852 (15 Pro), 375×667 (SE); iPad 820×1180
  and on its side. Or the iPhone/iPad simulator with the app (`npx cap sync ios`, build, `simctl install`).
- **Watch items:** the watch simulator with `-open tactics|calc|blind|settings|about` and `-scroll` (Debug), screenshots
  by `xcrun simctl io`; logic in `swift test`.
- **Sync items:** simulators can't show background transfers; read the code path and fix by test, then he checks on
  his devices.

If you can't make it happen, say so for that item ("not reproduced") and what you tried; fix it only if the cause is
clear from the code. Never mark an unreproduced item fixed.

## 4. Fix

- **One branch and PR per repo per round**, small commits per item (the roadmap number in the message:
  "… (roadmap #NNN)"). A large or risky item gets its own PR.
- **Each fix gets a test** that fails without it: Open's unit tests or its browser checks for a page, `swift test` for
  watch logic. A record or rating rule keeps its values from Open's own JavaScript (CLAUDE.md, Parity with Open).
- **Open first, then the pin.** Open's PR is checked (`node --max-old-space-size=8192 run.js` in `tests/`, the browser
  checks), merged **only with his yes** (merging deploys the website), then: `python3 -I tools/fetch_open.py --pin <full
  SHA>`, `python3 -I tools/fetch_open.py`, `npx cap sync ios`, and `tools/open-pin.json` committed on its own. After
  merging more than one Open PR, run Open's unit tests on main before pinning.
- **Swift changes:** the `xcode-check` agent (App and Watch schemes), then `app_guard.py build` on its `App.app`.
- **Before every push, here:** `python3 -I tools/guard/app_guard.py all` and `(cd ios/ThinkAheadKit && swift test -c
  release)`. CI should only confirm what passed locally.

## 5. Put it in his hands

Two ways, in this order:

1. **Straight to his devices, for his check** (allowed, CLAUDE.md "On devices"): the Release build of the branch,
   `app_guard.py build` on it, then `xcrun devicectl device install app` on his iPhone, iPad and watch. Install only;
   he opens the apps. This replaces the TestFlight copy on that device until the next TestFlight install.
2. **A new TestFlight build**, once he's happy with the round and the PRs are merged, **with his yes**:
   - Raise the build number: `CURRENT_PROJECT_VERSION` in every configuration in `ios/App/App.xcodeproj/project.pbxproj`
     to the next number (after 1.0 (2), it's 3), in its own commit, or let Organizer's "Manage version and build
     number" do it and record which.
   - `xcodebuild archive` (Release, `generic/platform=iOS`, `-allowProvisioningUpdates`, never `-sdk`), then
     `app_guard.py build` on **that** archive's `App.app`; it must be clean.
   - Upload: `xcodebuild -exportArchive` with `method app-store-connect`, `destination upload`, his team; needs his
     Apple Account in Xcode → Settings → Accounts. Or he uses Organizer → Distribute App → App Store Connect.
   - **Suhaas:** add the build to the Internal Testing group when it's processed (or let automatic distribution do
     it), then update from the TestFlight app.

## 6. Close the round

1. **Tell him, item by item**, in a short table: the note, what changed, where to look to check it, or why it didn't
   change (not reproduced, after 1.0, needs his decision).
2. **The roadmap:** Done for what shipped (and a line in that product's Changelog page), notes on the rest.
3. **The docs:** the Status section of CLAUDE.md (one dated line for the round, its PRs and the pin), and
   `docs/07-app-store.md` if the build number or the uploaded build changed.
4. **The private Chess Lab:** list the fixes that should carry over there, or start them in that project's session.

## Rules that always hold

- Nothing merges, deploys, uploads or goes to App Store Connect without his yes. Asking once for the round ("merge the
  Open PR and install?") is fine.
- Nothing private enters this repo, its history or a build; the leak guard is never weakened to get a fix through.
- Spending: everything above is local and free except the macOS `app-build.yml` workflow, which isn't needed for any of
  it.
- Quality over speed: an item is fixed when it's checked at the size or on the device where he saw it, not when the
  code looks right.
