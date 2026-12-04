# Screen sketches (Stage 0)

Status: **the plan being followed; refreshed 18 Nov 2026.** Rough wireframes for agreeing on the flow, not pixel designs. The
private app's watch screens (his notes from 15 Nov) are the starting point; the differences are marked **new**.

Sizes: Apple Watch Ultra 2 (49 mm) is 205 × 251 points; the smallest current watch (41 mm) is 176 × 215. Every screen
must work on both. On the watch, the board is in full view on every puzzle screen, the rest is below it on scroll, and
the Digital Crown scrolls. Back is a ‹ chip at the top left (27 Nov 2026, roadmap #278; the system's bar is hidden on a
puzzle page), and a swipe in from the left edge.

---

## Apple Watch

### W0. First launch **(new)**

```
┌──────────────────────────┐
│ Think Ahead              │
│                          │
│  ♞  Tactics, calculation │
│     and blind tactics on │
│     your wrist.          │
│                          │
│  Works on its own: your  │
│  progress stays on this  │
│  watch. With the iPhone  │
│  app, it also goes to    │
│  your iPhone.            │
│                          │
│  ┌────────────────────┐  │
│  │       Start        │  │
│  └────────────────────┘  │
└──────────────────────────┘
```
Shown once. No sign-in, nothing to set up. Start leads to W1. Since 27 Nov 2026 (roadmap #278) it also says how a
puzzle page works, in five lines under "How it works" (tap a piece, then its square · the line under the board says
how it went · scroll down for the moves and the facts · Next is at the top, or pinch twice · ‹ at the top left goes
back); Settings → How it works shows them again.

### W1. Home

```
┌──────────────────────────┐
│ Think Ahead       10:09  │
│ ┌──────────────────────┐ │
│ │ Tactics          214 │ │   ← number: puzzles near your rating not tried yet
│ │ Rating 1540          │ │
│ └──────────────────────┘ │
│ ┌──────────────────────┐ │
│ │ Calculation      903 │ │
│ │ Play it  · 2200+     │ │   ← the mode from W5
│ └──────────────────────┘ │
│ ┌──────────────────────┐ │
│ │ Blind tactics   6 due│ │   ← reviews due first, then "new"
│ │ Rating 1488 · 4 hid. │ │
│ └──────────────────────┘ │
│ ┌──────────────────────┐ │
│ │ Settings             │ │
│ └──────────────────────┘ │
│  Synced with iPhone      │   ← or "3 results waiting for your
│  2 min ago               │      iPhone" / "Progress on this watch"
└──────────────────────────┘
```
**New:** the counts come from the watch's own sets and progress, so they are never "0, open the iPhone" as on the
private watch. The footer says where progress stands, in plain words:
- no iPhone app: "Progress on this watch"
- iPhone app present: "Synced with iPhone 2 min ago", or "3 results waiting for your iPhone"

### W2. Tactics (as the private watch since 18 Nov)

```
┌──────────────────────────┐        after the puzzle (scroll)
│ ‹                  10:09 │        ┌──────────────────────────┐
│ ┌──────────────────────┐ │        │       Solved ✓           │
│ │                      │ │        │  ‹   24.Qxh7+ Kxh7   ›   │  ← Crown or ‹ › step
│ │      the board       │ │        │ ┌──────────────────────┐ │    through the line
│ │   (maple, cburnett)  │ │        │ │     Next puzzle      │ │
│ │                      │ │        │ └──────────────────────┘ │
│ └──────────────────────┘ │        │ Puzzle 1840 · you 1540   │
│      White to move       │        │ +9 (on this watch)       │  ← new: the rating change,
└──────────────────────────┘        └──────────────────────────┘    marked provisional until
                                                                    the iPhone confirms it
```
The status line ("White to move", "Try again: 2 left", "Solved ✓") sits right under the board on the first screen, in
the verdict's colour (27 Nov 2026, roadmap #278; it used to start one screen down); Calculation and Blind tactics have
it too (Blind's in a few words: "e2–e4: not legal, doesn't count", the full sentence below). Tap a piece, then its
square. Right: a rising tap on the wrist while the line goes on, the success buzz when it ends the puzzle (#278), and
the opponent replies. Wrong: a buzz, red flash, "Try again:
2 left". Third miss: the solution plays out. Every move must be right first time: a wrong move anywhere in the line is the miss (Open #60, 3 Dec 2026). Any mate on the last move counts. A tap that isn't
a legal move is ignored (a light tick, never a miss), and the picked piece's moves show as dots. Pieces: **cburnett**
(the private watch has alpha).

Carried over from the private watch as they are, on every puzzle screen: once the puzzle is over, a small **Next ›**
beside the ‹ chip above the board's top-left corner, pressed also by **Double Tap** (watchOS 11+); the **Digital Crown** steps through the
finished line while the board has focus (green outline; a tap on the board switches the Crown back to scrolling);
**Auto next** after a clean solve (1.2 s, as Open's `autoNext`), a setting in W5; in Blind tactics it waits until the
board has played the whole line out (his ask, 20 Nov 2026).

### W3a. Calculation, "Play it" **(new; the default)**

```
┌──────────────────────────┐        after (scroll)
│ ‹                  10:09 │        ┌──────────────────────────┐
│ ┌──────────────────────┐ │        │   4 of 6 moves ✓         │  ← Open's score: the share
│ │      the board       │ │        │  ‹  27.Rxe6 fxe6 …   ›   │    of the line you followed
│ └──────────────────────┘ │        │ ┌──────────────────────┐ │
│ White to move · 6 moves  │        │ │        Next          │ │
│ Move 2 of 6              │        │ └──────────────────────┘ │
└──────────────────────────┘        └──────────────────────────┘
```
Like a tactic, but long (4 to 13 of your moves), and it doesn't stop at a miss with three tries: a wrong move ends the
try, the rest of the line plays out, and the score is how far you got (Open's rule, so the phone records the same
score it would give). Only the solution's moves count on the watch (Open also accepts a different first move that
Stockfish rates as good; the watch has no engine; noted in "About").

### W3b. Calculation, "Think, then reveal" **(new; the switch in W5)**

```
┌──────────────────────────┐        after Reveal (scroll)
│ ‹                  10:09 │        ┌──────────────────────────┐
│ ┌──────────────────────┐ │        │  ‹  27.Rxe6 fxe6 …   ›   │  ← the line, stepped
│ │      the board       │ │        │                          │    through on the board
│ └──────────────────────┘ │        │  How did you do?         │
│ White to move.           │        │ ┌──────┐┌──────┐┌──────┐ │
│ See the whole line,      │        │ │Solved││Partly││Missed│ │  ← 1 / 0.5 / 0
│ 6 of your moves.         │        │ └──────┘└──────┘└──────┘ │
│ ┌──────────────────────┐ │        └──────────────────────────┘
│ │       Reveal         │ │
│ └──────────────────────┘ │
└──────────────────────────┘
```

### W4. Blind tactics (as the private watch, plus two things)

```
┌──────────────────────────┐        scroll
│ ‹                  10:09 │        ┌──────────────────────────┐
│ ┌──────────────────────┐ │        │ Hidden: 18.Nh2 Rg8       │
│ │  the board, 4 plies  │ │        │ 19.Bg4 Nc5               │
│ │  before the puzzle   │ │        │ ┌──────────┐┌──────────┐ │
│ └──────────────────────┘ │        │ │ Peek 2 s ││ Give up  │ │
│ White to move after the  │        │ └──────────┘└──────────┘ │
│ 4 hidden moves           │        └──────────────────────────┘
└──────────────────────────┘
```
**New:** a tap that isn't a legal move in the real position says "Not a legal move there" and is not a miss (Open's
rule; the watch plays the hidden moves itself to know the real position, and shows no move dots here, since they
would give the position away). Hidden plies follow W5 (Auto as on Open: one more after 3 clean solves in a
row, one fewer after 2 misses).

### W5. Settings **(new)**

```
┌──────────────────────────┐
│ ‹ Settings               │
│ Calculation              │
│  ( Play it | Think,      │
│              reveal )    │
│ Blind tactics            │
│  Hidden moves   Auto ›   │  ← Auto, 2, 4, 6, 8 (and 10, 12, 16 from 44 mm)
│ Tactics                  │
│  Puzzles   Near rating › │  ← Easier / Near / Harder (±250 around your rating, shifted 200)
│ Board coordinates On  ◉  │  ← a–h and 1–8 inside the edge squares, as on Open
│ Vibration         On  ◉  │
│ About ›                  │  ← W6
└──────────────────────────┘
```
These are the watch's own settings. The Blind tactics plies start from the iPhone's Open setting when there is one.
Also here (as on the private watch): **Auto next** after a clean solve, one switch each for Tactics, Calculation (Play it
only) and Blind tactics.

### W6. About **(new; required by the GPL)**

```
┌──────────────────────────┐
│ ‹ About                  │
│ Think Ahead 0.1 (1)      │
│ Puzzles: Lichess, CC0.   │
│ Pieces: cburnett (GPLv2+)│
│ Board: Lichess maple     │
│ (AGPLv3+).               │
│ This app is free software│
│ (GPL-3.0). Source:       │
│ github.com/suhaasnara/   │
│ chess-lab-open-app       │
│ Your progress stays on   │
│ this watch and your      │
│ iPhone. Nothing is sent  │
│ anywhere else.           │
└──────────────────────────┘
```

---

## iPhone app (the native parts only; everything else is Open as it is on the web)

### P1. First launch **(new)**

The app opens straight on Open's Today, offline, with no sign-in. Over it, once, a card from the in-app part of
`native.js` (not shown on the website):

```
┌─────────────────────────────────┐
│  Welcome to Think Ahead         │
│                                 │
│  • Everything works offline.    │
│  • Your progress stays on this  │
│    iPhone (and your Apple Watch)│
│    and is backed up in Files.   │
│  • Nothing is sent anywhere,    │
│    except what you fetch: your  │
│    games from Lichess or        │
│    Chess.com.                   │
│                                 │
│  [        Get started        ]  │
└─────────────────────────────────┘
```
No notification prompt here (see P3).

### P2. Settings → "iPhone app" card (only in the app)

```
┌─────────────────────────────────────────────────┐
│ iPhone app                                      │
│ These stay on this phone.                       │
│                                                 │
│ Vibrate on right and wrong moves   [ On | Off ] │
│                                                 │
│ Review reminder                    [ On | Off ] │
│ Next: today at 7:00 PM. 9 reviews  [ 19:00  ]   │
│ due: 5 drills · 4 Blind tactics.                │
│ [ Send a test reminder in 5 seconds ]           │
│                                                 │
│ Apple Watch                        [ Sync now ] │  ← "Apple Watch", not "Watch"
│ Recorded 12 results from the watch at 9:41 PM.  │     (Open has a Watch tab)
│ Sent your progress at 9:41 PM.                  │     or: "No Apple Watch is paired"
│                                                 │     or: "Install Think Ahead on your
│ Backup                                          │      watch from the Watch app"
│ Saved to Files at 9:42 PM.                      │
│ [ Back up now ]  [ Restore from a backup… ]     │
│                                                 │
│ About, privacy and licences ›                   │  ← Open's About page
└─────────────────────────────────────────────────┘
```

### P3. The reminder

Asking for permission, in context (the first time a session ends, or when the reminder is switched on):
```
┌─────────────────────────────────┐
│ Want a reminder at 7 PM on days │
│ when reviews are due?           │
│ [ Remind me ]     [ Not now ]   │   ← "Remind me" then shows iOS's own prompt
└─────────────────────────────────┘
```
The notification itself (lock screen):
```
┌─────────────────────────────────┐
│ THINK AHEAD                 now │
│ 9 reviews due                   │
│ 5 drills · 4 puzzles (Blind     │
│ tactics)                        │
└─────────────────────────────────┘
```
A tap opens the page with the most due, as in the private app.

### P4. Restore offer **(new)**

Shown at start only when the Store is empty and a backup exists:
```
┌─────────────────────────────────┐
│ Your progress on this iPhone is │
│ empty, but there is a backup    │
│ from Mon 16 Nov, 9:42 PM        │
│ (512 puzzles, 3 repertoires).   │
│ [ Restore it ]   [ Start fresh ]│
└─────────────────────────────────┘
```

### P5. About page (in Open, also on the website)

Privacy ("Nothing leaves your device except what you fetch: your games from Lichess or Chess.com when you type a
username, the Lichess tablebase in Endgames, video titles when you press Get title"), the licence table from
`01-design.md` §4, and the source links (Open and, in the app, this repo). Apple needs a privacy policy reachable inside
the app and at a URL; this page is both.
