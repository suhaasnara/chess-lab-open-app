# tools/guard: the leak guard

Keeps everything from the private Chess Lab out of this repo, its history and the built app. The design, and why each
layer exists, is in [docs/03-leak-prevention.md](../../docs/03-leak-prevention.md).

| File | What |
| --- | --- |
| `app_guard.py` | the checks, the canary and the command line (`all`, `canary`, `pin`, `repo`, `history`, `build`) |
| `privacy_guard.py` | Chess Lab Open's guard, a pinned copy: **never edit it here** |
| `PIN.json` | which Open commit the copy comes from, and its SHA-256 |
| `assets.lock` | every binary file in the repo, its SHA-256 and where it came from |

Before you push (CI runs the same on every push, `.github/workflows/guard.yml`):

    python3 -I tools/guard/app_guard.py all

Adding an image or another binary file: add it to `assets.lock` in the same PR, with its SHA-256
(`shasum -a 256 FILE`) and its source. Adding a web address the app may use: add its host to `ALLOWED_SUFFIX` or
`ALLOWED_EXACT` in `app_guard.py`, on purpose, in its own commit. Updating Open's guard: copy the file from Open and
change `PIN.json`'s commit and sha256 in the same PR.

The denylist's plain words are only in the private kit (`tools/privacy/app_denylist.json`); `tools/privacy/app_hashes.py`
there prints the hashes pasted into `app_guard.py`.
