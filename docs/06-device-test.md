# Device test script (Stage 1, step 1)

One sitting, about 30–40 minutes, on the iPhone 15 Pro and Apple Watch Ultra 2. Note anything that doesn't match
**You should see** and keep going; the last section says what to report.

Before you start: the Release build of `main` with the real icon and launch screen (Open pinned at `94194dc`) is
already installed on the iPhone, the iPad and the watch (by Claude, 22 Nov night); if you rebuild, use `main` from
then or later. Both on
Wi-Fi, Bluetooth on, watch on your wrist and unlocked.

## 1. The iPhone on its own (5 min)

0. The home screen. **You should see** the new icon (the shield of four board squares on dark brown). Long-press an
   **empty spot** of the home screen (not an app: that opens the app's menu) → Edit (top left) → Customize: in **Dark** it looks the same, in **Tinted** it turns into shades of your tint.
   The watch's app list shows the shield in a circle.
1. Open Think Ahead. **You should see** the shield on dark brown for a moment (the launch screen), then the site, no
   white flash, nothing under the status bar. (If the old knight still shows, iOS kept its cached launch screen:
   restart the phone once.)
2. Open Settings, find the **iPhone app** card. **You should see** "Apple Watch: Ready." (or "Checking…" for a moment).
3. Play two Tactics puzzles: one right, one wrong. **You should feel** a light tap for the right move and an error
   buzz for the wrong one. Then set "Vibrate on right and wrong moves" to Off, play one more: no vibration. Set it
   back to On.
4. Try the new pages from the pin: switch tabs (a short crossfade), then Analyze → Openings.
4a. Openings (Open #30): **drag** a piece to a move that's off book (e.g. g2–g4 as White at move 1). While it's
    checked, the piece stays on the square you dropped it on. When it's turned down ("… loses about … pawns"), it goes
    back to its square in **full colour**: not greyed out, not selected, no dots left on the board. Then press Hint,
    drag another wrong move: the hint's highlight stays. Then play the right move: it goes through as normal.

## 2. The watch on its own (10 min)

5. Open Think Ahead on the watch. Home shows labelled counts for each set.
6. **Tactics:** play 3 puzzles, at least one wrong. **You should feel** a success tap / failure buzz, and see the fact
   rows under the puzzle.
7. **Calculation:** play 2 lines, one with **Play it** and Auto next on (Settings → Calculation).
8. **Blind tactics:** play 2. With Auto next on, the next one waits until the board has played the whole line out.
9. Settings → turn vibration off, play one puzzle (no vibration), turn it back on.
10. Back on Home. **You should see** "*N* results waiting for your iPhone" (N = what you just played).

## 3. The sync (5 min): the one that has never been checked

11. On the iPhone, open Think Ahead (bring it to the front) and go to Settings → iPhone app.
12. **You should see**, within about a minute: "Recorded *N* results from the watch at *time*. Sent your progress at
    *time*." The same N as step 10.
13. On the watch, Home. **You should see** "Synced with iPhone just now" (or "… 1 minute ago"), and no "waiting" line.
14. On the iPhone, check the results landed: the Tactics rating and the Blind reviews moved by what you played.

If step 12 doesn't change after 2–3 minutes: note it, leave both apps open for 10 minutes (the watch resends after
10 min), then check again.

## 4. Airplane mode (5 min)

15. Turn on airplane mode on **both** (Control Center on each).
16. Force-quit Think Ahead on the iPhone, open it again. **You should see** the site load fully (it's bundled), and
    Tactics play. Anything that needs the internet (e.g. importing games) can fail, but with a clear message, not a
    blank page.
17. On the watch, play 2 puzzles. Home: "2 results waiting for your iPhone".
18. Turn airplane mode off on both, open the iPhone app. Steps 12–13 again: the 2 results arrive, watch says Synced.

## 5. The test reminder (2 min)

19. iPhone Settings → iPhone app → **Send a test reminder in 5 seconds**. Allow notifications if iOS asks. Lock the
    phone. **You should see** the notification within ~5 s, ending "(a test)". It may also show on the watch.

## 6. Backup and restore (8 min): do this last, it wipes the app

20. iPhone Settings → iPhone app → **Back up now**. **You should see** "Saved to Files at *time*."
21. Files app → On My iPhone → Think Ahead → `backup.json`: **copy it to iCloud Drive** (deleting the app deletes this
    folder).
22. Delete Think Ahead from the iPhone (it usually leaves the watch too). Press Run on **App** in Xcode again.
23. Open it: progress is empty. Settings → **Restore from a backup…** → pick the copy in iCloud Drive.
    **You should see** your ratings and reviews back as they were. (The welcome card may show again: known, harmless.)
24. Press Run on **Watch** again; open it, then the iPhone app. The watch should get the phone's progress (Home counts
    as before, "Synced with iPhone").

## 7. The iPad (iPad 9th gen; 10 min, any time)

25. Open Think Ahead on the iPad. **You should see** the welcome card say "Your progress stays on this **iPad** and is
    backed up in Files", with no Apple Watch.
26. Today, Openings, Tactics, Extra → Calculation: in **portrait** and in **landscape**. The whole board and the bottom
    toolbar should fit, with nothing overlapping.
27. Settings → **iPad app**: no "Apple Watch" row and no "Vibrate" row; the backup says "On My iPad → Think Ahead";
    **Send a test reminder** works.
28. If you have a keyboard for it: the keys shown on the page's buttons (N for Next, F for Flip) work on a puzzle.
29. Split View or Stage Manager (if your iPad has it): make the window narrow. The page should switch to the phone
    layout and stay usable.
29a. Step 4a's drag check on the iPad, with a finger: a wrong move goes back in full colour, no dots left.

## What to report

The step numbers that didn't match, with what you saw instead (a screenshot helps). "All fine" for a section is
enough. Steps 11–13 and 18 are the ones that matter most: they're the first proof the sync works.
