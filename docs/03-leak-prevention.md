# Keeping the private Chess Lab out of this repo (Stage 0)

Status: **the plan being followed; refreshed 18 Nov 2026.**

The goal: nothing from the private Chess Lab ever reaches this repo, its history, its CI logs or a build of the app.
"Never leaves the private repos": the private site's host, the access-control team domain, the sync store's hostnames
and any token, the private app's bundle ids, the alpha piece files, the private book and course names, scanned books,
his games and opponents, progress data, and the private watch review screenshots.

The approach has four layers, and each one is checked by the next:
1. **A denylist** of exact private things, stored only as hashes (§1).
2. **Allowlists**, which catch what the denylist forgot: only known hosts, known file types and known images (§2).
3. **Scans** of the repo, its whole history and the built app (§3).
4. **A canary test** that plants fake private things and requires every scan to catch them (§4).

---

## 1. The denylist (what must never appear)

Open's `tools/privacy_guard.py` already does the hard part: it fails closed (a file it can't read, an unknown file type
or a crash is a failure, never a pass) and it keeps its denylist as SHA-256 hashes, so the guard doesn't publish the
names it protects. This repo uses a **pinned copy** of it (`tools/guard/privacy_guard.py` + `tools/guard/PIN.json`
with Open's commit and the file's SHA-256; CI fails if the copy is edited here), plus an add-on for app-specific things,
`tools/guard/app_guard.py`:

| List | What | How it matches | Why that way |
| --- | --- | --- | --- |
| Open's `HASHES`, `NAME_HASHES`, `BANNED_PATHS` | course filenames, his PGN exports, opponents' and friends' names | as in Open (tokens, two-word pairs, name parts) | already proven on Open since Nov 2026 |
| `HOST_HASHES` **(new)** | the private site's host, the access-control team domain, the sync store's hostnames | every host-like token **and each of its dotted suffixes** is hashed (`a.b.example.com` → also `b.example.com`, `example.com`) | a subdomain or a URL path around the host still hits |
| `ID_HASHES` **(new)** | the private app's bundle ids (iPhone and watch) | every dotted token **and each of its dotted prefixes** is hashed | `…private-id.watchkitapp` hits the private id inside it; the public `…chessopen` does not |
| `BOOK_HASHES` **(new)** | the private watch sets' and calculation books' titles and authors | tokens and runs of up to four words | titles are several words long |
| `FILE_HASHES` **(new)** | the exact bytes of the alpha piece files (each SVG, and each PNG the private watch app's asset catalog holds), and the private review screenshots | SHA-256 of every file's bytes, **and** of every `data:` URI's decoded bytes inside text files | catches a copied file or a piece inlined in CSS |
| `SECRET_PATTERNS` **(new, plain regexes)** | anything shaped like a credential: private key blocks, GitHub tokens, `Authorization: Bearer …`, access-client secrets, `.p12`/`.mobileprovision`/`.cer` files | regex | generic shapes, not his data, so they can be written out |

**Where the plain words live.** Only in the private kit, in a small file next to the one that already makes Open's
name hashes, with a script that prints the hashes. The hashes are pasted into `app_guard.py`. Nothing in this repo can
turn a hash back into the name. (A short word can be guessed from its hash by trying words; that is why the lists hold
long, specific tokens and full hostnames, as Open's do.)

## 2. The allowlists (what may appear)

A denylist only catches what someone remembered to list. The allowlists catch the rest by refusing everything that
isn't known:

1. **Hosts.** Every `http(s)://` host in the repo and in the built app (the site in `www/`, Swift, plists, the
   Capacitor config) must be on `ALLOWED_HOSTS`: the Lichess sites and APIs (lichess.org, its tablebase and explorer
   hosts, database.lichess.org), api.chess.com and chess.com, youtube.com / youtu.be, github.com, stockfishchess.org,
   database.nikonoel.fr, suhaasnarayanan.com (his public site, linked from Open), and Apple's and the licences' own
   sites. A new host fails the guard until it is added on purpose. So even if the private host were missing from
   `HOST_HASHES`, it would still fail here.
2. **The app's own network settings.** `capacitor.config.json` must have **no** `server.url` (the site is bundled) and
   `allowNavigation` ⊆ `ALLOWED_HOSTS`; `Info.plist`'s `WKAppBoundDomains` ⊆ `ALLOWED_HOSTS`; no App Transport Security
   exceptions; the bundle ids are exactly the public ones (§1.2 of the design); `ITSAppUsesNonExemptEncryption` is NO;
   `PrivacyInfo.xcprivacy` is present and declares no tracking and no collected data.
3. **File types.** Open's rule, extended: a file type the guard doesn't know fails. New text types for an Xcode project
   (`.swift`, `.plist`, `.pbxproj`, `.xcscheme`, `.xcworkspacedata`, `.entitlements`, `.xcprivacy`, `.storyboard`,
   `.strings`, `.resolved`) and new binary types (`.pdf` for the vector pieces, `.car` only in builds).
4. **Images and other binaries: a provenance list.** Every binary file in the repo must be listed in
   `tools/guard/assets.lock` with its SHA-256 and where it came from: "Open `site/assets/pieces/cburnett/wK.svg` at
   commit X", or "generated by `tools/make_icons.py`". An image not on the list fails, even a re-saved alpha piece
   whose bytes no longer match `FILE_HASHES`. This is the layer that protects the artwork.
5. **Commit authors.** In the history scan, every author and committer email must be a GitHub noreply address or
   `noreply@anthropic.com`, so no personal email address reaches the public history.

## 3. The scans

| Scan | What it reads | Tool |
| --- | --- | --- |
| **Repo scan** | every file in the working tree | `privacy_guard.py` (Open's checks) + `app_guard.py` (§1, §2) |
| **History scan** **(new)** | every blob of every commit on every branch, and every commit message and author | `app_guard.py history`: `git rev-list --objects --all` → each blob through the same checks; every path ever committed against the banned paths |
| **Build scan** **(new)** | the built app: `App.app` and the watch app inside it (`App.app/Watch/…`), every file | `app_guard.py build` (plain Python, so the canary can test it on Linux too): text files through every check; binary plists decoded (`plistlib`); executables (Mach-O) and asset catalogs (`.car`) by their text runs, like `strings`; the bundled site with Open's checks; the app's settings in the built `Info.plist`s; and a manifest check: the bundle may only hold the file kinds we expect. PR 8 adds `assetutil --info` for asset names, on the Mac |

**Why the history scan matters.** Deleting a leaked file in a later commit doesn't remove it: anyone can read the old
commit once the repo is public. Because this repo starts **private**, a leak caught by the history scan can still be
removed by rewriting history before anyone sees it. That is the main reason for "private now, public later".

**Why the build scan matters.** The repo can be clean while the build isn't: Xcode compiles things in (the asset
catalog, the bundled site, Swift strings). Apple only ever sees the build, so the build is what is checked before any
upload.

## 4. The canary test (a broken guard can't pass silently)

A guard that crashes, skips a folder or has an empty list would print nothing and pass. The canary test proves, on every
run, that each check still fires:

1. Each list gets one **canary entry** at run time: a made-up token that means nothing (for example a host under the
   reserved `.invalid` domain, a bundle id under `com.example`, a nonsense name, the bytes of a small made-up file).
   Open's lists in the pinned copy get theirs the same way, as Open's own `tests/guard_test.py` does, so Open needs no
   change; the pin check proves the real lists are Open's, and a size check catches a truncated list.
2. `app_guard.py canary` builds scratch folders and plants one item per check: a canary host in a Swift string, a
   canary id inside a longer id, a canary name inside a `\u`-escaped JSON string, the canary file under a new name, the
   same bytes inlined as a `data:` URI, an image missing from `assets.lock`, an unknown file type, a fake private-key
   block, a commit by a non-noreply email (in a scratch git repo), and a canary token inside a binary's text.
3. For each plant, the guard must **fail and name the right category**. A **clean control** folder must **pass** (so a
   guard that fails everything doesn't count as working either).
4. If any of that doesn't happen, the job fails before the real scan runs.

In the macOS build job the same happens to a copy of the built app: a canary text file inside the watch app's bundle,
and a canary string compiled into a tiny test binary; the build scan must fail on both.

## 5. Bringing code over from the private app

The private watch's Swift and the iPhone bridge plugin are worth reusing, but **every one of those files carries
private text** (book and set names in comments and labels, the alpha piece assets, the private App Group and bundle
ids). What comes over, and how much of it (checked against the private app on 18 Nov 2026):

| Private file | Here | Why |
| --- | --- | --- |
| `Board.swift` | **Imported nearly whole**: the chess logic into the `ThinkAheadKit` package (tested with `swift test`), the views into the watch app; the piece assets switch from alpha to cburnett | The legal-move generator (perft-checked), `inCheck` / `isCheckmate`, move labels, `CrownSteps`, `NextChip`, Double Tap: the most valuable code, nothing set-specific in it |
| `TacticView.swift`, `BlindView.swift`, `Palette.swift` | **Imported**, then adapted to the watch's own progress and W2 / W4 (and scored by Open's rule: in Tactics, since Open #60, a wrong move anywhere in the line is the miss) | The puzzle flow is the same; the results go to the watch's log instead of straight to the iPhone |
| `CalcView.swift` | **Not imported.** W3a / W3b are written new, following its "played like a tactic" view | It is built around the private books (their notes, End line, the book's reply) |
| `WatchStore.swift`, the watch's app/home file | **Not imported**, written new | The pack model and the private sets' names; this app keeps its own base-plus-log progress (`01-design.md` §2.2) |
| `WatchBridgePlugin.swift` (and its view controller, which registers the local plugins) | **Imported** as the starting point for WatchBridge v2 | The WatchConnectivity plumbing and the plugin registration are generic; the messages change to v2 |
| The widget, the complication, the Share extension, the PGN inbox | **Not imported.** Written new for roadmap #34 (28 Nov 2026): `ios/App/Widgets`, `ios/App/Complication`, `Incoming.swift`, ThinkAheadKit's `Glance` and `PGN` | This app's own App Group (`group.com.suhaasnarayanan.chessopen`) and ids under `com.suhaasnarayanan.chessopen`; the build scan checks every `.appex` as it checks the apps (id, encryption key, privacy manifest) |

They are brought over **once**, by `tools/import_private_swift.py`, which:
- copies only the files on its allowlist (by path), never `.git`, the review screenshots, asset catalogs, entitlements
  or the Xcode project;
- writes them to a staging folder and runs the full guard there first; nothing reaches this repo unless that passes;
- **first proves the guard knows the private watch**: run on the private watch source folder as a whole, the guard must
  fail with denylist hits (book titles, the private ids), or nothing is imported. (Checked on 18 Nov 2026: 11 hits, all
  in the files that are *not* imported; the allowlisted files hold none of the denylisted words, and the guard passes
  them. Their comments are rewritten anyway: they name the private product and its piece set.);
- leaves the changes (cburnett, the watch's own progress, the new screens) to normal commits afterwards, each
  reviewable on its own.

## 6. Where each check runs

| Check | Here / his Mac (before a commit) | App CI, Linux, every push and PR | App CI, macOS | Before any upload (Stage 1+) |
| --- | --- | --- | --- | --- |
| Canary test | ✓ | ✓ (first step) | ✓ (on the build) | ✓ |
| Pin check (the guard copy matches Open) | | ✓ | | ✓ |
| Repo scan | ✓ | ✓ | | ✓ |
| History scan | | ✓ | | ✓ |
| Network and plist checks | ✓ | ✓ | ✓ (on the built Info.plists) | ✓ |
| Build scan | | | ✓ | ✓ on the exact archive being uploaded |
| Open's own guard and tests | | (Open's CI) | | |

**A cost note on the macOS column.** GitHub Actions minutes on a **private** repo count macOS time ×10 against the
free allowance, and your account already ran out once (you added a USD 5 budget that stops at the limit). So while
this repo is private, the macOS job runs **only when started by hand** (or on a PR labelled `build`), at the end of
each milestone; the Linux checks (all cheap) run on every push. Once the repo is public, Actions minutes are free and
the macOS job can run on every PR. Nothing here can spend money: the budget stops jobs at the limit.

Stage 1 adds one rule: the upload script refuses to upload an archive that hasn't passed the build scan, and the scan's
report (the archive's SHA-256 and "clean") is saved with the release notes.
