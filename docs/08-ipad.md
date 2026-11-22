# iPad: the plan (22 Nov 2026)

His call: 1.0 ships for iPhone **and** iPad, so the store has the whole thing.

## What we start from

The App target is already built for iPad (`TARGETED_DEVICE_FAMILY = "1,2"`, Capacitor's default) and supports all four
orientations there. On the 13" iPad Pro simulator (22 Nov) the site switches to its wide layout: two columns in
portrait, three in landscape. Nothing crashes. On iPad, `WCSession.isSupported()` is false, and WatchBridge already
answers `supported: false`. So this is a finishing job, not a port.

Found:

| | Where | What's wrong on iPad |
| --- | --- | --- |
| 1 | Open `js/native.js` welcome card | "Your progress stays on this iPhone (and your Apple Watch)" |
| 2 | Open `shared/native.js` Settings card | Titled "iPhone app"; the Apple Watch row says "No Apple Watch is paired with this iPhone" (an iPad can't pair one: hide the row); the vibration row (iPads have no Taptic Engine: hide it); "the iPhone's Settings → Notifications"; restore sheet "on this iPhone"; backup path "On My iPhone" |
| 3 | Open `index.html` About and privacy policy | Says the app is for "iPhone and Apple Watch", and data "on your iPhone" |
| 4 | Open layout, landscape | *Looked* cut off, but only under the one-time "New here" card: with it closed the board and toolbar fit (checked 22 Nov). No change needed |
| 5 | Open copy (roadmap row, same files) | "runs in your browser" and about ten more "browser" notes read wrong in the app |

## The plan

**Step 1. The app tells the site what device it is on** (app, Swift). `WatchBridge.status()` gains `device: "phone" |
"pad"` (from `UIDevice.current.userInterfaceIdiom`). It's a new field, so older sites ignore it; no other change to
WatchBridge v2.

**Step 2. One Open PR for everything in the table** (Open; merging deploys the site, so it waits for his yes):
- `shared/native.js`: a device name ("iPhone" or "iPad", default iPhone until the app answers) used in every sentence
  above. On iPad, hide the Apple Watch row and the vibration row. The card title becomes "This iPhone" / "This iPad".
  On the website nothing changes (all of it is app-only).
- `js/native.js` welcome card: "on this iPad", with the watch clause only on iPhone.
- About and privacy policy: "the app for iPhone, iPad and Apple Watch". The privacy facts don't change, only the
  devices named.
- Landscape: cap the board at the height that keeps it and the bottom toolbar on screen, on any wide, short window.
- The "browser" copy pass: device-neutral where it's true on both, app-only wording where "this browser" is literally
  right on the web.
- Tests: `tests/browser/polish.js` gains iPad sizes: 13" portrait 1032×1376 and landscape 1376×1032, iPad mini
  744×1133, and a Split View half (~678 wide). It checks the board and toolbar are both fully visible, plus jsdom tests
  for the iPad wording.

**Step 3. Pin Open in the app**, then check on iPad simulators (13" Pro, 11" Air, mini; portrait and landscape; a
Split View and a Stage Manager window by hand) and on **his iPad (9th gen, connected)**, installed with devicectl like
the phone.

**Step 4. Docs and the store:**
- `docs/06-device-test.md`: a short iPad section (layout both ways, no watch or vibration rows, backup to "On My iPad",
  reminder).
- `docs/07-app-store.md`: iPad is in; four iPad screenshots at 13" (2064×2752); the description says "iPhone, iPad and
  Apple Watch"; App Review often tests on an iPad, in landscape.
- Design doc: one paragraph on iPad.

**Order and size:** step 1 and step 2 can be built side by side (the site defaults to iPhone wording until the app
answers, so neither breaks the other), then steps 3 and 4. About one session; two PRs (Open, then the app with the pin).
Nothing changes for the watch app, the bundle ids or signing.

**Not in 1.0 (later, if wanted):** an iPad-specific layout beyond the site's wide one, pointer hover effects,
iPad-only keyboard shortcut help. The keys the site shows on its buttons (N for Next, F for Flip) work with an iPad keyboard.

## What was built and checked (22 Nov 2026)

- **App:** `WatchBridge.status()` returns `device`; both schemes compile with no Swift warnings; build scan clean.
- **Open #29:**
  - Device-aware wording, and hidden watch and vibration rows on iPad.
  - About and privacy name iPhone, iPad and Apple Watch.
  - The "browser" copy pass.
  - **In the app, only the bundled Stockfish** (the website's unpkg/cdnjs fallback could fire after a 12 s timeout,
    which would have been downloaded code, guideline 2.5.2).
  - Layout fixes the iPad sizes found:
    - Settings' long choice row crushed its label.
    - Analyze tables were squeezed on an iPad mini (container queries: ≤700 px stacked rows, 701–760 px a narrower
      name column).
    - The app's own card fell into the 300 px preview column on wide screens.
  - Tests: iPad cases in `tests/native.js`; `polish.js` passes at iPhone 393×852 and iPad 1032×1376, 1376×1032 and
    744×1133 in WebKit, and Browsers now runs the iPad sizes.
- **Simulator (13" iPad Pro, portrait and landscape):** welcome card, Settings → iPad app, Today, Openings, Endgames,
  Calculation all right. Four App Store screenshots at 2064×2752 in `build/app-store/screenshots/`.
- **His iPad (9th gen):** the Release build installed with devicectl; scan clean. His own tapping-through is §7 of
  `06-device-test.md`.
- **Not checked by Claude:** Split View and Stage Manager windows by hand (the browser checks cover the widths), and
  anything on his iPad beyond the install.
