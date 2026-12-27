# Getting Think Ahead onto the App Store (Stage 1, steps 2–5)

Prepared 22 Nov 2026. **Uploaded to App Store Connect (step F done):** 1.0 (1) on 28 Nov (by
`xcodebuild -exportArchive`, Open `78f3f63`) **1.0 (2) on 1 Dec** (by him from Xcode's Organizer, Open `74f2e57`)
**1.0 (3) on 1 Dec** (TestFlight notes round 1, Open `b103e1e`, by `xcodebuild -exportArchive`) **1.0 (4) on 3 Dec** (the deep review fixes, app #63/#64, Open `b103e1e`, by `xcodebuild -exportArchive`) **1.0 (5) on 3 Dec** (the third review round, app #66/#67, Open `384459e`) **1.0 (6) on 4 Dec** (option B, app #68, Open `b1c8846`), 1.0 (7) and 1.0 (8) on 4 Dec, and **1.0 (9) on 26 Dec** (Open `c78afd8`, by `xcodebuild -exportArchive`; the one to test). Nothing is public: no review submitted, nothing released.

> **22 Nov 2026 (evening): the App Store Connect record exists** (Apple ID 6838133966), made with his yes. "Think
> Ahead" was taken, so the store name is **Think Ahead: Chess Trainer** (his fallback); the home-screen name stays
> "Think Ahead". Done: explicit App IDs `com.suhaasnarayanan.chessopen` ("Think Ahead") and `…chessopen.watchkitapp`
> ("Think Ahead Watch") registered (device builds had used Xcode's wildcard ID); App Information (subtitle, Games ›
> Board + Education, content rights, age rating **4+**); App Privacy published (**Data Not Collected**, policy URL);
> Free, 174 regions (all but China mainland); EU DSA: non-trader (account-wide); the 1.0 page's promotional text,
> description, keywords, support and marketing URLs, copyright; **screenshots** (iPhone ×4, iPad 13" ×4, Apple Watch ×4,
> all accepted); review notes, "Sign-in required" off, and **Manually release this version**. Apple's iPhone slot is
> now the 6.3" one (1206×2622), so the iPhone shots were retaken on the iPhone 17 simulator at Open `94194dc`.
> The App Review contact is saved (by him, 22 Nov). **Still to do:** TestFlight internal testing (G), with 1.0 (2). Watch: Korea shows "Add RCN" (a Korean game
> rating number may be needed for Games there; leave Korea out if review asks). Everything below is ready to paste or click. The steps marked
**You** need your Apple account or a decision.

## What "the listing" is

An app on the App Store has two halves, both made in **App Store Connect** (appstoreconnect.apple.com, the website
where developers manage their apps):

- **The app record and its product page:** the name, subtitle, description, keywords, screenshots, category, age
  rating, privacy answers, and the support and privacy-policy links. This is what people see in the store.
- **The build:** the app itself, uploaded from Xcode. It goes first to **TestFlight** (Apple's beta-testing app, where
  you install it like a store app) and later to **App Review** (a person at Apple checks it against the App Review
  Guidelines before it goes public).

Making the record **reserves the name**. Uploading a build and using TestFlight with yourself as the only tester
publishes nothing. Only "Submit for Review" (and then releasing) makes it public.

## Where things stand

| | State |
| --- | --- |
| Bundle ids `com.suhaasnarayanan.chessopen` (+ `.watchkitapp`) | Registered (automatic signing, used for your device installs) |
| Version / build | 1.0 (1) uploaded 28 Nov, **1.0 (2) uploaded 1 Dec**. The project still says 1: Organizer's **Manage version and build number** (on by default) raised it to 2 in the uploaded copy only. The next upload is **1.0 (3)**: set `CURRENT_PROJECT_VERSION` in all eight configurations (App, Watch, Widgets, Complication × Debug, Release), or leave it to that option |
| Privacy manifests | Complete: no tracking, no data collected; reasons given for file timestamps (iPhone) and UserDefaults (watch). The three Capacitor plugins add no other declared APIs. |
| Encryption answer | `ITSAppUsesNonExemptEncryption = NO` in both apps, so App Store Connect asks no export questions |
| Offline from first launch (guideline 4.2) | Yes (the site is bundled); device test §4 checks it on your phone |
| No downloaded code (2.5.2) | Yes once Open #29 is in: the site, Stockfish and all data ship inside the app, and in the app the site no longer falls back to a CDN copy of Stockfish (it could after a 12-second timeout) |
| Release archive | **Uploaded as 1.0 (9), 26 Dec:** `build/archives/ThinkAhead-1.0-9.xcarchive` (main `7818f40`, build 9, Open `c78afd8`, Release; the site's work since 1.0 (8): faster Analyze, Tactics and repertoire import, every board asks which piece a pawn becomes). Leak scan on that archive's App.app: clean (178 files; `ThinkAhead-1.0-9.scan.txt`); `check_bundle.py` passed; installed on his iPhone, iPad and watch. The next upload is **1.0 (10)**. **Before that, 1.0 (8), 4 Dec:** `build/archives/ThinkAhead-1.0-8.xcarchive` (main `afb91bc`, build 8 in all eight configurations, Open `090597f`, Release; longer Blind lines on the watch, Back up now picks where to save, a rating prompt, the accessibility work and Dynamic Type). Leak scan on that archive's App.app: clean (177 files; `ThinkAhead-1.0-8.scan.txt`); `tools/check_bundle.py` passed. Uploaded by `xcodebuild -exportArchive`; installed on his three devices. **Before that, 1.0 (7), 4 Dec:** `build/archives/ThinkAhead-1.0-7.xcarchive` (main `4951e0a` + build 7, Open `c9eccae`; scan clean, 176 files; `check_bundle.py` passed). **Before that, 1.0 (6), 4 Dec:** `build/archives/ThinkAhead-1.0-6.xcarchive` (main `3f81a0e`, build 6 in all eight configurations, Open `b1c8846`, Release). Leak scan on that archive's App.app: clean (169 files; `ThinkAhead-1.0-6.scan.txt`); `tools/check_bundle.py` passed. **Before that, 1.0 (5), 3 Dec:** `build/archives/ThinkAhead-1.0-5.xcarchive` (main `ea69cda`, build 5 in all eight configurations, Open `384459e`, Release). Leak scan on exactly that archive: clean (168 files); `tools/check_bundle.py` passed. Uploaded by `xcodebuild -exportArchive` as before. **Before that, 1.0 (4), 3 Dec:** `build/archives/ThinkAhead-1.0-4.xcarchive` (main `84af178`, build 4 in all eight configurations, Open `b103e1e`, Release). Leak scan on exactly that archive: clean (163 files; `ThinkAhead-1.0-4.scan.txt` beside it); `tools/check_bundle.py` passed. Uploaded by `xcodebuild -exportArchive` (method app-store-connect, destination upload, automatic signing, `manageAppVersionAndBuildNumber` false); it needs his Apple account signed in to Xcode ("Failed to Use Accounts" otherwise). **Before that, 1.0 (3), 1 Dec:** `build/archives/ThinkAhead-1.0-3.xcarchive` (main `360f41d` with build 3, Open `b103e1e`, Release). Leak scan on exactly that archive: clean (163 files; `ThinkAhead-1.0-3.scan.txt` beside it). Uploaded by `xcodebuild -exportArchive` (method app-store-connect, destination upload, automatic signing, the project's build number kept). **Before that, 1.0 (2):** `build/archives/ThinkAhead-1.0-1.xcarchive` (named for the project's build 1; 1 Dec, from main 90743d2, Open `74f2e57`, Release, 70 MB: iPhone app, Widgets, watch app, Complication). Leak scan on exactly that archive: clean (161 files; output in `ThinkAhead-1.0-1.scan.txt` beside it). Distributed with Organizer → Distribute App → **App Store Connect** (not "TestFlight Internal Only", whose builds can't go to review); Xcode made the Apple Distribution certificate. The 22 Nov trial archive is kept as `trial-22nov-…`, never uploaded. |
| Screenshots | **Retaken 4 Dec** for Submit for Review by `tools/store_screenshots/shoot.py` (`10-store-listing.md`: iPhone 6.9" and 6.3", iPad 13", watch). Before that, **taken 22 Nov** (`build/app-store/screenshots/`, gitignored): iPhone 6.3" 1206×2622 ×4 (iPhone 17 simulator; Apple's slot is 6.1"/6.3" now), iPad 13" 2064×2752 ×4, Apple Watch Ultra 422×514 ×4 |
| Icon | **His design, in since 22 Nov** (`docs/icon/`, `tools/install_icon.swift`): 1024 px, no alpha channel; iPhone has default, dark and tinted, the watch the default. In the archive above and on his iPhone and watch |
| Privacy policy | Live: https://suhaasnarayanan.com/chess-lab-open/#about |
| Device testing (#75) | §1 passed; §2–6 to do |

## Decide before the record (You)

1. **The name.** App Store names are unique, and the record either accepts "Think Ahead" or says it's taken. Fallbacks
   in order: `Think Ahead: Chess Trainer`, `Think Ahead Chess`. The name can be up to 30 characters. The home-screen
   name stays "Think Ahead" either way (that comes from the app, not the store).
2. ~~iPhone only, or iPad too?~~ **Decided 22 Nov: 1.0 ships for iPhone and iPad.** The iPad work, its checks and its
   screenshots are in `08-ipad.md` (Open #29 and the app's iPad PR). Apple may review it on an iPad, often in
   landscape.
   **The iPhone is portrait only (26 Nov, roadmap #289):** on its side the board never fit (about 283 px of height
   for it above the bottom bar), and a landscape layout is a larger change in Open. The iPad keeps all four
   orientations.
3. ~~**The real icon.**~~ **Done 22 Nov:** his design, a board-square shield (`docs/icon/`).
4. ~~**Make this repo public (#37)**~~ **Done 4 Dec:** public after the last history scan below (the CI run deleted first).
   Originally: make it public after a last history scan. GPL-3.0 (Stockfish) means the source must be available
   to everyone who gets the app. The app's About page already links to this repo, which is a dead link while it's
   private. Do this before anyone but you gets a build, and before review.
   **History scan done 4 Dec:** every commit on every branch, every PR head (GitHub keeps them after a branch is
   deleted), PR descriptions and comments, and the CI logs were checked with `tools/app_guard.py all` and a wider pattern
   search. Verdict: safe to make public as it is. Nothing to rotate, no history to rewrite. One cleanup first: delete
   CI run 43906341182 (`gh run delete 43906341182`), whose log names a commit GitHub made for PR #2's test merge with
   a personal author address. Optional: trim the private names from the descriptions of PRs #2, #14 and #19. Full
   findings are in roadmap row #37.

## App Store Connect, step by step (You; about 20 minutes)

**A. Create the record.** My Apps → **+** → New App:
- Platform: iOS (the watch app comes inside the iPhone app; there is no separate watchOS record)
- Name: `Think Ahead` (see above)
- Primary language: English (U.S.)
- Bundle ID: `com.suhaasnarayanan.chessopen`
- SKU: `think-ahead-ios` (private, never shown)
- User access: Full access

**B. App Information.**
- Subtitle: see the listing text below
- Category: **Games › Board** (primary) and **Education** (secondary), where people look for chess apps. Lichess
  and Chess.com both list under Games. The catch: China mainland needs a game licence number for anything in Games,
  so leave **China mainland** out under Availability (step E). Picking Education as primary avoids that, but makes
  the app harder to find.
- Content rights: "Yes, it contains third-party content, and I have the rights". Lichess puzzles and games are CC0,
  Stockfish is GPL-3.0, the pieces GPL-2.0+, the board AGPL-3.0+; all allow this, as the About page and `CREDITS.md`
  say.
- Age rating questionnaire: **None** to every content question; no unrestricted web access (outside links open in
  Safari, not inside the app); no user-generated content, chat or gambling; no in-app purchases or ads. Expected
  rating: **4+**.

**C. App Privacy.** Privacy policy URL: `https://suhaasnarayanan.com/chess-lab-open/#about`. Data collection: **"No,
we do not collect data from this app."** (True: no account, no analytics, no server. Fetching your own games from
Lichess or Chess.com goes from your device to them, and nothing comes to us.) The label will read **Data Not
Collected**.

**D. Pricing and availability.** Free. All countries except China mainland (if Games is primary).
- **Not on Mac or Apple Vision Pro** (his call, 4 Dec, roadmap #477). App Store Connect offers an iPad app on Apple
  silicon Macs and on Vision Pro by default. Untick both under Pricing and Availability before Submit for Review.
  Nothing was tested there: WatchConnectivity is missing, and the widget and Files backup behave differently on a Mac.
- **EU trader status:** EU law (the DSA) asks every developer whether they are a "trader". A free, unmonetised hobby
  app can declare **non-trader**. A trader's address and phone number are shown on the product page. This is your
  call.

**E. The 1.0 version page.** Paste the listing text below. Upload the screenshots (iPhone 6.9", iPad 13" and Apple Watch;
Apple scales them down for smaller devices). Support URL: `https://github.com/suhaasnara/chess-lab-open/issues`, or a page
you prefer (it must show a way to contact you). Marketing URL (optional): `https://suhaasnarayanan.com/chess-lab-open/`.
Copyright: `2026 Suhaas Narayanan`. Version: 1.0. App Review contact: your name, phone and email (only Apple sees
them). Sign-in required: **No**. Review notes: below.

**F. Upload a build (Claude can do this with your yes, or you can).** The exact steps (a trial archive of `main` at
`7451576` built and scanned clean on 23 Nov 2026; nothing was sent):

1. Start from `main`, up to date, with the pinned Open copied in:
   `git checkout main && git pull`, then `python3 -I tools/fetch_open.py` and `npx cap sync ios`.
2. Check the build number. Version `1.0`, build `1` for the first upload. **Every later upload needs a higher build
   number** (`CURRENT_PROJECT_VERSION` on all four App and Watch configurations in `project.pbxproj`: 2, 3, …). The
   version stays `1.0` until something ships.
3. Archive (an *archive* is the Release build Xcode keeps for distribution, with its debug symbols):
   `cd ios/App && xcodebuild archive -project App.xcodeproj -scheme App -configuration Release -destination
   generic/platform=iOS -archivePath ../../build/archives/ThinkAhead-1.0-<build>.xcarchive -allowProvisioningUpdates`
   (`set -o pipefail`; never `-sdk`, it breaks the embedded watch app).
4. Scan **that exact archive**, and keep the output with the notes for this build:
   `python3 -I tools/guard/app_guard.py build build/archives/ThinkAhead-1.0-<build>.xcarchive/Products/Applications/App.app`.
   It must say clean. Then check it carries the pinned site and watch sets, file by file (3 Dec 2026; a forgotten
   `fetch_open.py` or `npx cap sync` otherwise ships an older Open without any error):
   `python3 -I tools/check_bundle.py build/archives/ThinkAhead-1.0-<build>.xcarchive/Products/Applications/App.app`.
   (The archive is signed for development; Distribute App re-signs it for the App Store.)
5. Upload: Xcode → Window → Organizer → the archive → **Distribute App** → **App Store Connect** → Upload. The first
   upload makes an **Apple Distribution** certificate in your account (Xcode does it). Export compliance is already
   answered in both Info.plists (`ITSAppUsesNonExemptEncryption` = NO: the app uses no encryption beyond Apple's own),
   so no question comes up per build.
6. After about 10–30 minutes of processing, the build shows under TestFlight (you get an email).

**G. TestFlight, internal.** TestFlight → Internal Testing → add yourself. Internal testing needs no Apple review.
Install the TestFlight app on your iPhone; the watch app installs with it.

**H. Submit for review (later, with your yes).** Pick the build on the 1.0 page → Add for Review → Submit. Review
usually takes a day or two. "Manually release this version" keeps it unpublished until you press Release.

## The listing text (22 Nov; superseded by [10-store-listing.md](10-store-listing.md), 4 Dec)

**Name** (30 max): `Think Ahead`

**Subtitle** (30 max): `Openings, tactics, calculation`

**Promotional text** (170 max; can be changed any time without review):
> A free chess trainer for iPhone, iPad and Apple Watch: drill openings against real games, solve 11,000 puzzles, see
> whole lines ahead. No account, no ads, works offline.

**Description** (4,000 max):
> Think Ahead is a free, open-source chess trainer. Everything runs on your iPhone or iPad, works offline, and needs no
> account. No analytics, and nothing is sent to us.
>
> OPENINGS
> Drill your repertoire against moves real players choose, from 1000-rated club games up to elite play. Import your
> own repertoire as a PGN file and practise the lines you keep forgetting.
>
> PUZZLES AND CALCULATION
> • 11,260 tactics puzzles, matched to your rating
> • Calculation: 1,092 long puzzles (rated 2200 to 2800) where you enter the whole line before you play it
> • Blind tactics: 3,990 puzzles shown a few moves early. Play the listed moves in your head, then find the tactic
>
> YOUR OWN GAMES
> Fetch your public games from Lichess or Chess.com, or open a PGN file. Think Ahead turns them into a report card and
> drills from your own mistakes, and shows where you left your opening prep. Blunder check brings back the positions
> where you blundered and asks first what your opponent was threatening.
>
> ENDGAMES
> 39 textbook endings played out against perfect defence, each with the idea explained.
>
> APPLE WATCH
> Tactics, Calculation and Blind tactics on your wrist, with their own puzzle sets. The watch app works on its own; with
> your iPhone, results sync both ways.
>
> ALSO
> • A short daily session built from what's due
> • Review reminders at the time you choose
> • Progress backed up to Files after every session
> • Play against Stockfish at a chosen strength
> • Guess the move through instructive games, from the winner's side
>
> Puzzles come from the Lichess open database (CC0). Think Ahead is open source: the website's code is MIT, and the app
> is GPL-3.0 because it ships the Stockfish engine.

**Keywords** (100 max, commas without spaces; no other apps' names, guideline 2.3.7):
`chess,puzzles,tactics,openings,trainer,endgames,calculation,blindfold,repertoire,pgn,offline,watch`

**Review notes** (only Apple sees these; rewritten 3 Dec 2026 so a reviewer finds the native parts, guideline 4.2):
> No account or sign-in. Everything (puzzles, opening books, the Stockfish engine) is bundled and works fully offline,
> including in airplane mode. Nothing is downloaded or executed at runtime.
> Native features to try:
> 1. Apple Watch app: native SwiftUI, works on its own (Tactics, Calculation, Blind tactics, with their own puzzle
>    sets; WKRunsIndependentlyOfCompanionApp). With the iPhone app installed, results sync both ways over
>    WatchConnectivity. A watch complication shows tactics to retry and Blind tactics due.
> 2. Home-screen and Lock Screen widget ("Think Ahead"): the reviews due; a tap opens that page.
> 3. PGN files: open any .pgn from Files, Mail or AirDrop with Think Ahead; the app asks where it goes (Analyze, a
>    repertoire, Guess the move). Play → Share PGN opens the share sheet; Extra → Players → Print, the print sheet.
> 4. Review reminders: Extra → Settings → iPhone app → "Send a test reminder". Permission is asked there or after a
>    few results, never at launch.
> 5. Haptics on right and wrong moves; progress backed up automatically to Files (On My iPhone → Think Ahead).
> Online (optional): Extra → Analyze my games fetches public games from the Lichess or Chess.com public APIs for a
> username you type, e.g. "DrNykterstein" on Lichess. No data is collected; outside links open in Safari.

## Risks at review, and what covers them

| Guideline | Risk | Covered by |
| --- | --- | --- |
| 4.2 Minimum functionality | "A website in an app" | Bundled and offline; native haptics, notifications, Files backup; a full native Apple Watch app with sync |
| 2.5.2 | Downloading code | None is downloaded: Open is pinned at build time, and since Open #29 the app never fetches the CDN Stockfish the website can fall back to |
| 2.3.7 | Other apps' names in keywords | None used; Lichess and Chess.com named only in the description, as sources |
| 5.1.1 | Data and accounts | No account, no data collected, privacy policy live |
| 4.0 Design | Wording that suggests a browser | **Fixed in Open #29:** "runs on your device"; the notes say "on this device" wherever that's true on the web and in the app |
| GPL-3.0 | Source must be available | Make this repo public before anyone else gets a build (#37) |

## What I can do next, each with your yes

- ~~Step F, the upload~~: done (1.0 (1) 28 Nov, 1.0 (2) 1 Dec 2026). Next, step G (you): Internal Testing, then install from TestFlight
  on the iPhone (the watch app comes with it) and the iPad.
- Before anyone else gets a build: make the app repo public (roadmap #37), since the licence (GPL) promises the source.
