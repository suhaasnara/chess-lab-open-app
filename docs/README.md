# docs

Design for Stage 0 of Think Ahead, the public iPhone and Apple Watch app around Think Ahead's website (the `chess-lab-open`
repo, "Open" in these docs; called Chess Lab Open until 22 Nov 2026).
Written 16 Nov 2026 and followed since (Milestone A and Open's app layer are built); refreshed 18 Nov 2026.

1. [01-design.md](01-design.md): what lives where, how the watch works on its own, how it syncs with the iPhone
   (formats, progress keys, conflicts), the v1 watch sets, the iPhone's native parts, licences.
2. [02-screens.md](02-screens.md): sketches of the watch screens and the iPhone app's native parts.
3. [03-leak-prevention.md](03-leak-prevention.md): the denylist, the allowlists, the scans, the canary test, and where
   each runs.
4. [04-stage0-plan.md](04-stage0-plan.md): Stage 0 as 13 small PRs, each with what you'll see and how it's checked.
5. [05-stage0-report.md](05-stage0-report.md): Stage 0 at its end: what was built and checked, what wasn't, and
   the Stage 1 checklist.
6. [09-feedback.md](09-feedback.md): how his notes (from TestFlight or any test) become fixes: where notes go, the
   roadmap, which repo each fix lives in, checks, installs, a new TestFlight build, and closing the round.
7. [10-store-listing.md](10-store-listing.md): the App Store product page field by field (screenshots, text, keywords,
   review notes), his clicks to Submit for Review, and how the screenshots are retaken (`tools/store_screenshots/`).

## What changed on 18 Nov 2026

Checked against the private app and Open as they were that day:

- **Signing:** Suhaas joined the paid Apple Developer Program on 16 Nov, so Stage 0 builds use his paid team (a year
  per build, no weekly re-run, no free-account limits). The App Store Connect record and TestFlight still wait for his
  yes (design §1.2, plan).
- **The watch knows the rules:** the private watch's `Board.swift` now has a perft-checked legal-move generator. The
  watch sets drop Blind's legal-move lists and the mate alternatives (about 1.1 MB less); a chess.js fixture keeps the
  Swift generator honest (design §2.1, plan PR 7, PR 10).
- **What comes over from the private app,** file by file, and a check that the guard fails on the unedited files
  (leak doc §5).
- **The Xcode project's setup,** carried over from the private app: exact Capacitor pins, SPM, the hand-paired watch
  target, the compile checks without `-sdk` (design §1.3).
- **The watch screens** list what the private watch has since gained: Next ›, Double Tap, the Crown, Auto next,
  illegal taps ignored with move dots (screens W2, W4, W5).
- Fixes: the CORS check is PR 8 (it said PR 6); Open's pin for `www/` is at least `7e94d11`; PR 5 is marked done.
