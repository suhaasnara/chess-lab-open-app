# The App Store product page, field by field (roadmap CLR-545)

Written 4 Dec 2026 for **Think Ahead 1.0**, the version to Submit for Review. Everything here is ready to paste into App
Store Connect (ASC) as it is; the lengths are checked (`python3 -I tools/store_screenshots/check_listing.py`). The
record already exists (Apple ID 6838133966) and most of App Information was filled in on 22 Nov (`07-app-store.md`);
this page supersedes the listing text there, which is kept as history. Mac and Apple Vision Pro are already unticked
(#477).

**What changed since 22 Nov:** new screenshots (the Navy & Maple look, a month of made-up progress, Analyze my games
and the watch), the description names what came since (widgets, the watch complication, Siri and Shortcuts, Back up to
iCloud Drive, VoiceOver and larger text), the keywords no longer repeat words already in the name or subtitle, and the
review notes point at each native part.

## 1. Screenshots

Taken by `python3 -I tools/store_screenshots/shoot.py` (section 5 says how) into `build/store/screenshots/`
(gitignored; `build/store/contact-sheet.png` shows them all at once). The set for 1.0, taken 5 Dec 2026 at Open
`e17074b`, is kept on his Mac in `~/Developer/chess-lab-open-app/build/app-store/screenshots-submit/`. Plain app screens, no captions or frames
(`07-app-store.md` never planned overlays). The progress on them belongs to "Sam Rivera", a made-up player; the games
are public Lichess games (CC0) with every name, rating, date and link replaced.

| Slot in ASC | Folder | Size (px) | Simulator |
| --- | --- | --- | --- |
| iPhone 6.9" | `iphone69/` | 1320 × 2868 | iPhone 18 Pro Max |
| iPhone 6.3" (if ASC shows this slot instead; it did on 22 Nov) | `iphone63/` | 1206 × 2622 | iPhone 18 Pro |
| iPad 13" | `ipad/` | 2064 × 2752 | iPad Pro 13" (M5) |
| Apple Watch | `watch/` | 422 × 514 | Apple Watch Ultra 4 (49 mm) |

ASC scales the biggest set down for the smaller devices, so one iPhone set, one iPad set and one watch set are enough.
Upload in file order (the first three show in search results):

| # | iPhone / iPad | Shows |
| --- | --- | --- |
| 1 | `01-today` | Today's session: what is due (drills, Blind tactics, endgames, Blunder check) and the list |
| 2 | `02-drill` | A drill from your own game: the position, "Win% 94 → 7", Find the move |
| 3 | `03-report` | Analyze my games: the report card (results, blunders, performance) |
| 4 | `04-openings` | Openings: the Italian, a line under way with the moves played |
| 5 | `05-puzzle` | Tactics: a Lichess puzzle, the rating |
| 6 | `06-calculation` | Calculation: a long puzzle, "see 4 moves deep" |
| 7 | `07-progress` | Progress: the counts and the rating charts |

| # | Watch | Shows |
| --- | --- | --- |
| 1 | `01-home` | Home: Tactics, Calculation, Blind tactics with what is waiting |
| 2 | `02-tactics` | A puzzle on the wrist |
| 3 | `03-calc` | Calculation |
| 4 | `04-blind` | Blind tactics |

**App preview video:** skipped for 1.0. A preview is optional; the screen recording is easy
(`xcrun simctl io <device> recordVideo`), but a useful 15–30 s one needs moves played on the board, and the simulator
can't be tapped by script here (only through the Debug hooks, which load a screen, not a game). A later version can add
one from his iPhone's screen recording (ASC takes 886 × 1920 portrait for 6.9").

## 2. App Information (already filled in on 22 Nov; check, don't retype)

| Field | Value |
| --- | --- |
| Name (30) | `Think Ahead: Chess Trainer` (26). The home-screen name stays "Think Ahead" (from the app). |
| Subtitle (30) | `Openings, tactics, calculation` (30) |
| Primary category | Games › Board |
| Secondary category | Education |
| Content rights | Contains third-party content, with the rights to use it (Lichess puzzles and games CC0, Stockfish GPL-3.0, cburnett pieces GPL-2.0+, the maple board AGPL-3.0+) |
| Age rating | **4+**: every content question **None**, and **No** to: unrestricted web access (outside links open in Safari), user-generated content, messaging or chat, advertising, gambling or contests, loot boxes, in-app purchases, medical or treatment information, parental controls, age assurance. If ASC asks the newer questions (2025's ratings): the app has no in-app browser, no social features and no ads. |
| Privacy policy URL | `https://suhaasnarayanan.com/chess-lab-open/#about` |
| App Privacy | Data Not Collected (published 22 Nov) |
| Availability | Free, every region but China mainland (Games needs a licence number there). Korea may ask for a game rating number: if review does, leave Korea out. |

## 3. The 1.0 version page (paste)

**Promotional text** (170; can change any time without a review):

```
Drill openings against moves real players choose, solve 11,000+ puzzles and see whole lines ahead, on iPhone, iPad and Apple Watch. Free: no account, no ads, offline.
```

**Description** (4,000):

```
Think Ahead is a free, open-source chess trainer for iPhone, iPad and Apple Watch. Everything runs on your device and works offline. No account, no ads, no analytics: nothing is sent to us.

TODAY
A short daily session built from what's due: your drills, puzzles to try again, Blind tactics and endgames to review, and a line of your openings. Reminders at the time you choose.

OPENINGS
Drill your repertoire against the moves real players choose, from 1000-rated club games up to elite play. Pick a common opening, or import your own repertoire as a PGN file and practise the lines you keep forgetting. A rating per opening shows what sticks.

PUZZLES AND CALCULATION
• 11,260 tactics puzzles, matched to your rating, with misses brought back the next day
• Calculation: 1,092 long puzzles (rated 2200 to 2800). Enter the whole line before you play it
• Blind tactics: 3,990 puzzles shown a few moves early. Play the listed moves in your head, then find the tactic

YOUR OWN GAMES
Fetch your public games from Lichess or Chess.com, or open a PGN file of your over-the-board games. Think Ahead turns them into a report card and into drills from your own mistakes, shows where you left your opening prep, and Blunder check brings back the positions where you blundered and asks first what your opponent was threatening.

ENDGAMES
39 textbook endings played out against perfect defence, each with the idea explained.

APPLE WATCH
Tactics, Calculation and Blind tactics on your wrist, with their own puzzle sets. The watch app works on its own; with your iPhone, results sync both ways. A complication shows what is waiting.

ALSO
• Home Screen and Lock Screen widgets: reviews due, or your next puzzle on a board
• Siri and Shortcuts: "Start today's session in Think Ahead"
• Play against Stockfish at a chosen strength, and share the game as PGN
• Guess the move through instructive games
• Progress backed up to Files after every session, or saved to iCloud Drive
• VoiceOver on the boards, and text that follows your Larger Text setting

Puzzles and games come from the Lichess open database (CC0). Think Ahead is open source: the website's code is MIT, and the app is GPL-3.0 because it ships the Stockfish engine.
```

**Keywords** (100; commas, no spaces; no word already in the name or subtitle, which Apple indexes anyway; no other
app's name, guideline 2.3.7):

```
puzzle,endgame,blindfold,repertoire,pgn,offline,drill,elo,rating,analysis,board,training,watch
```

**What's New:** not shown for a first version (ASC asks for it from 1.0.1 on).

| Field | Value |
| --- | --- |
| Support URL | `https://github.com/suhaasnara/chess-lab-open/issues` |
| Marketing URL | `https://suhaasnarayanan.com/chess-lab-open/` |
| Version | 1.0 |
| Copyright | `2026 Suhaas Narayanan` |
| Sign-in required | No |
| Release | Manually release this version (already set) |

**Review notes** (only Apple sees them):

```
No account or sign-in. Everything (puzzles, opening books, the Stockfish engine) is bundled in the app and works fully offline, including in airplane mode. Nothing is downloaded or executed at runtime.

Native features to try:
1. Apple Watch app: native SwiftUI, works on its own (Tactics, Calculation, Blind tactics, with their own puzzle sets; WKRunsIndependentlyOfCompanionApp). With the iPhone app installed, results sync both ways over WatchConnectivity. A watch complication shows tactics to try again and Blind tactics due.
2. Widgets: "Reviews due" (Home Screen and Lock Screen) and "Puzzle" (Today's next puzzle on a board; StandBy too). A tap opens that page or puzzle.
3. App Shortcuts: in Spotlight, Siri or the Shortcuts app, "Start today's session in Think Ahead", "Tactics", "Blind tactics".
4. PGN files: open any .pgn from Files, Mail or AirDrop with Think Ahead; the app asks where it goes (Analyze, a repertoire, Guess the move). Play → Share PGN opens the share sheet; Extra → Players → Print, the print sheet.
5. Review reminders: Extra → Settings → iPhone app → "Send a test reminder". Permission is asked there or after a few results, never at launch.
6. Haptics on right and wrong moves; progress backed up automatically to Files (On My iPhone → Think Ahead), and Extra → Settings → iPhone app → Back up now can also save a copy to iCloud Drive.
7. Accessibility: VoiceOver reads the boards and moves can be played with VoiceOver or a hardware keyboard; text follows Larger Text.

Online (optional): Extra → Analyze my games fetches public games from the Lichess or Chess.com public APIs for a username you type, e.g. "DrNykterstein" on Lichess. No data is collected; outside links open in Safari.
```

**App Review contact:** his name, phone and email (saved on 22 Nov; check they are still right).

## 4. His clicks in App Store Connect (about 15 minutes)

Mac and Vision Pro are already off (#477). Nothing below is public until he presses Release after approval.

1. **The build.** Upload 1.0 (9) first if the build to ship should carry what main has after 1.0 (8) (Open `e17074b`,
   phone landscape and the last accessibility work), with `07-app-store.md` step F; otherwise use 1.0 (8). Wait for it
   to finish processing (an email).
2. ASC → Apps → Think Ahead: Chess Trainer → **iOS App 1.0** (Prepare for Submission).
3. **Previews and Screenshots:**
   - iPhone: open the 6.9" tab (or 6.3" if that is the one ASC marks as required) → delete the old four → drag in
     `build/store/screenshots/iphone69/` (or `iphone63/`) files 01–07, in order.
   - iPad: the 13" tab → delete the old four → `ipad/` 01–07.
   - Apple Watch → delete the old four → `watch/` 01–04.
4. **Promotional Text, Description, Keywords, Support URL, Marketing URL:** paste from section 3 (each block whole).
5. **Build:** + → pick the build from step 1 → Done. If it asks about encryption, it shouldn't
   (`ITSAppUsesNonExemptEncryption` = NO).
6. **App Review Information:** sign-in required off; paste the review notes; check the contact.
7. **Version Release:** Manually release this version (already set).
8. **App Information** (left column): glance at section 2; change nothing unless it differs. **Age Rating:** if ASC
   shows a banner asking to answer the updated questions, answer as section 2 (expected 4+).
9. **Pricing and Availability:** Free; Mac and Vision Pro unticked (done).
10. **Save** (top right), then **Add for Review** → **Submit to App Review**.
11. Review usually takes a day or two; ASC emails the result. On approval, **Release This Version** when he wants it out.

If review comes back with a question: paste it to a session; `09-feedback.md` handles it like any note.

## 5. Taking the screenshots again

All local and free; about 10 minutes.

```bash
python3 -I tools/fetch_open.py && npx cap sync ios        # www/ at the pinned Open
python3 -I tools/store_screenshots/shoot.py               # state, Debug build, four simulators
python3 -I tools/store_screenshots/contact_sheet.py       # build/store/contact-sheet.png
```

- `demo_state.js` builds the progress in WebKit (Open's Playwright: `PLAYWRIGHT=<folder>` if Open's browser tests
  aren't at `~/Developer/chess-lab-open/tests/browser`): Analyze my games reads `demo-games.json` (written out as a PGN file; the leak guard keeps `.pgn` files out of the repo) and saves its drills;
  a month of puzzles, Calculation, Blind tactics, endgames and two openings is recorded by the site's own rules, ending
  two hours before the run, so Today always has a few things due.
- `shoot.py` makes its own simulators ("TA Store …"), erases them each run, installs the Debug build, and opens each
  screen with the Debug-only `-demoState` / `-demoPage` launch arguments (`WatchBridgePlugin.swift`; not in Release,
  so nothing of it ships). `--only iphone69,ipad` limits the devices; `--no-build`, `--no-state` reuse the last ones.
- `helper.js` is what runs in the page for each screen (open a tab, scroll, load a puzzle, play a few opening moves).
- `make_demo_games.py` made `demo-games.json` once (network); it needn't run again.
