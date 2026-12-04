#!/usr/bin/env python3
"""Leak guard for this repo (the public Think Ahead app). Design: docs/03-leak-prevention.md.

Nothing from the private Chess Lab may reach this repo, its history or a build of the app. This file adds the app's own
checks around Open's guard (tools/guard/privacy_guard.py, a pinned copy that is never edited here):

  denylist (hashes only; the plain words live in the private kit, tools/privacy/app_denylist.json)
    DOTTED_HASHES    private hosts, bundle ids, Worker / D1 names: every run of dot-separated labels in a token is
                     checked, so a host still hits inside a longer host or a URL, and a bundle id inside a longer id
    PHRASE_HASHES    private book titles: every run of 2-4 words, across line breaks
    SVG_PATH_HASHES  the alpha pieces' drawing paths, in SVG files, in SVG inlined in CSS (URL-encoded) or base64
    FILE_HASHES      exact bytes of private files, as files or as base64 data: URIs
    SECRET_PATTERNS  anything shaped like a credential (plain regexes: generic shapes, not private data)
  allowlists (refuse what isn't known)
    ALLOWED_HOSTS    every http(s) host in a text file must be on it
    bundle ids       every com.suhaasnarayanan.* id must be the public app's
    app settings     capacitor.config.json: no server.url, allowNavigation on the list; Info.plist: WKAppBoundDomains on
                     the list, no App Transport Security exceptions
    file types       a type the guard doesn't know fails; every binary file must be in tools/guard/assets.lock
    commit emails    GitHub no-reply addresses and noreply@anthropic.com only

Commands (all fail closed: a crash, an unreadable file, a shallow history or a truncated list is a failure):
  python3 -I tools/guard/app_guard.py all            canary, pin, repo, history: what CI runs on every push
  python3 -I tools/guard/app_guard.py canary         plants fake private things; every check must catch its own
  python3 -I tools/guard/app_guard.py pin [OPEN]     the copy of Open's guard matches PIN.json (and OPEN's file at the pin)
  python3 -I tools/guard/app_guard.py repo [ROOT]    every file git would commit: tracked, and untracked but not ignored
                                                     (every file, if ROOT is not a git checkout)
  python3 -I tools/guard/app_guard.py history [ROOT] every blob, path, message and email in every commit
  python3 -I tools/guard/app_guard.py build PATH     a built App.app (with the watch app inside it), on a Mac: every
                                                     file, and the bundles' identity (ids, encryption, privacy manifest)
A hit prints file:line and a masked token (CI logs become public with the repo).
"""
import base64, hashlib, importlib.util, json, os, plistlib, re, subprocess, sys, tempfile, urllib.parse
sys.dont_write_bytecode = True     # no __pycache__ next to the guard (it would be committed by mistake)

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
_spec = importlib.util.spec_from_file_location('open_guard', os.path.join(HERE, 'privacy_guard.py'))
G = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(G)
H = lambda b: hashlib.sha256(b if isinstance(b, bytes) else b.encode()).hexdigest()

# ---- the denylist: printed by the private kit's tools/privacy/app_hashes.py (16 Nov 2026) ----
DOTTED_HASHES = set("""
1feb0002def797dec1c96d277a1077ad5b5c9e570d8862f2b76659bc95bf9d56
2696a91326c89723d1ad857343ce7388fd06350b51c08700fdee19708b2465f9
5554222c09e09afe6ec58f9db4051d2a720a062da1f0df27362076a65dcc9290
58a52ec0248a70d73fbd29d0da74a80db3ea49805ff685415b511a379714bc50
770a552ff0653a1ba13ba55bc839e622231d86b85e3201f634ef9a534b7807c6
""".split())
PHRASE_HASHES = set("""
15e433016aa793f99c6baafb4da9f840c3267eab2526aa20231e185eb4d47169
1abb6dfa5065182a94868365450aac43958347f86264944fecdb0377cc243b1e
30dda7492aa921e3676e96e05b27585525df04291e8271e21d3f14cd4bb8efd5
627cbb6c1cc30d1a2201f8e530dc812227004d6d1384ed2cf93ba81356bd9380
71786831fc517b1dce08f10db954e69624aa1204d4121f29cfbee968948050cd
73e6d024dbab8872ef8b72574c1efe3d4436197cfccec892f0002ceb5e283076
8ffd332121046793d2b314b83624650506d160d0450443c6c36d50f94dda15ea
b72e05a6f41af493dd2d6a838cc395cb8f1ea6926da1c79027c26dc2c7f483ec
c454da016d58ce2ceafc7b27257001bd0bbd8e32be79ad90c9acdd56740fa906
""".split())
SVG_PATH_HASHES = set("""
15282053ce42565c789fc03738a29b43c7f2fdbf1a2fa77e026f7539eecd1b9b
351d40f58f9756af76c781c6381807c863a6f39da4c156e898459cf05fe5a8e5
3e7d20152ca90615d1858545e10cae2f07bdb490b8d3e4372d5ed4f5e6bc76a7
42fad3c18ba7699300074f8a9ebfdea5d0fc8ca9990ce5b0d0a8142a7f1ca175
4d1c188a54c3536035a5f6835cff7124616c406cbdb9b2b2890891235be6681b
5892f784c48d2af6b97d8ea3339fc05c78b944b42660f6a0d7ee74cf7bdc7b09
5f5703bcf294f141ce481d45a35d38a53829c1a8ac0558e53992d0835b50b183
627da9069e246885961f9f8b09126364fb146a054770eca381d152ddf0c0bae6
64173462acf646b6ca0007bf47803beb9e875b9dd1fde69c0ea8b21417a877ca
688f351e8b2117589b482173be65807c00f81ec380aac6911faa491d2348d778
93ca613a2a795247e3c86287a92ed46a279cbb14fa38000f11db8f1fc4253bdf
a9d8b21669ce1264320b47c58cecfa5c8160204e9010e1b509180ed35f588ed0
aea0b48becb5427e6b6cde3c37c746c0cc6751cd7766840d1ca50db370c4dc9f
b14d63c7f89bcb341a9c466369c414d4fe9334e7eac9eccfa7c93b5def967071
b2d088bde1be10531b5920975a4c69f4a2e448026021398d8355f6fe2248e7e5
b98a76dd8762258cec1f7edcdd624f1cb77637e6504e1146dbd55276c63b999b
cc7c010977f63b1768e5a436759927a9a999af0e5402947abcf598bff8832e50
cdca85f1ce6b4f012ef6ce1b01145dca749705e57a15a9359bad56d4175a28bf
de6c598ceb1223a2b9aba7533841c0ccd4adbbf2539090d2765026f0d979e628
e1754c0c08668f3db13ece0455d0b26e57a3c8dfcb6ee575c4748cbe6374952f
""".split())
FILE_HASHES = set("""
0feb3c64340bc6289fa58b75a726c0404f571180995e4226904e6b892a5a3e7d
1055307b1c1087f511735f5214ab853b3be812008eca623c9163985be3ada566
16fd6ad7be027abeb3666be732233bb79234e6355b1ff036a6fe3a3ec9c8f00e
20a3da6ce80e4213545a8886cb46d7bc0a7ac790162c64812e21cb6d711e65c2
2c233d4a3caf35bd49460479e54ca27353f29870c8c7c4dbb7e702f2582333a5
31214caec399e9e10163e1039ea5cdad0b4a4038e0a55fc092a4f3ab803a4ef7
4af55804bf7ba08163534ac82ccb0ae48c870064b0af81d0827cfadeef125060
6e44c27709b4febf94895c3943198522bff4a77ba9daf94decdc03bcff36d639
9d9f047843747b006fc82ecf8d41cfa6b04f092825727567e7ed4e38f2fb734b
a4714f7455718c853c974c742c8ddce83767ed990141449f7b60eee7c6fe5c8b
a536a37616f537c3723d3e5de402cfa4b0f82c58fdb01109ef34c305be8130e5
b4fb5deb7101614b23bb838438de4a0fc3a43e432233dc4b6b3c2841af4804d9
b828f58f5a19732d5bec1f42ed1575595ba466f15e47acf56f7996ec47bfbb7d
b8a67be78a00e683b80d039025ae24c22eef0a2971fac45484aeb264730d2bb1
cb477e50044435150480c62dbbef86a616d34e12cb4be9df238ccd8fb7885406
e6fbb42b2f2c8995524327230472e0c066ef45cdcb6be38e9e162c540861d5b0
f340801bbc7a51d81eb087f8fb3726942586ab4f46358883e91ab370584508a6
""".split())
MINIMA = {'DOTTED_HASHES': 5, 'PHRASE_HASHES': 9, 'SVG_PATH_HASHES': 20, 'FILE_HASHES': 17}

SECRET_PATTERNS = [
    ('a private key block', r'-----BEGIN [A-Z ]*PRIVATE KEY-----'),
    ('a GitHub token', r'\b(?:ghp|gho|ghu|ghs|ghr)_[A-Za-z0-9]{30,}|\bgithub_pat_[A-Za-z0-9_]{40,}'),
    ('a bearer token', r'(?i)authorization["\']?\s*[:=]\s*["\']?bearer\s+[A-Za-z0-9._~+/\-]{16,}'),
    ('an access-client credential', r'(?i)cf-access-client-(?:secret|id)["\']?\s*[:=]'),
    ('a token assignment', r'(?i)\b(?:api[_-]?token|api[_-]?key|secret[_-]?key|client[_-]?secret|auth[_-]?token)\b["\']?\s*[:=]\s*["\'][A-Za-z0-9._\-]{16,}["\']'),
]
APP_BANNED_PATHS = [
    r'(^|/)docs/watch-review', r'\.mobileprovision$', r'\.p12$', r'\.p8$', r'\.cer$', r'(^|/)\.env(\.|$)',
    r'(^|/)wrangler[^/]*$', r'(^|/)xcuserdata(/|$)', r'\.xcuserstate$', r'(^|/)\.DS_Store$',
]
# hosts that may appear in text: (suffix) the host or any subdomain of it; (exact) only that host
ALLOWED_SUFFIX = {
    'lichess.org', 'lichess.ovh', 'database.nikonoel.fr', 'chess.com', 'chessclub.com', 'github.com',
    'githubusercontent.com', 'stockfishchess.org', 'youtube.com', 'youtu.be', 'wikipedia.org', 'w3.org', 'gnu.org',
    'fsf.org', 'sil.org', 'opensource.org', 'creativecommons.org', 'spdx.org', 'apple.com', 'swift.org',
    'capacitorjs.com', 'ionic.io', 'npmjs.org', 'npmjs.com', 'unpkg.com', 'opencollective.com', 'anthropic.com',
    'claude.com', 'claude.ai',
    'example.com', 'example.net', 'example.org', 'invalid', 'test', 'example', 'localhost',
}
ALLOWED_EXACT = {'suhaasnarayanan.com', 'www.suhaasnarayanan.com', 'cdnjs.cloudflare.com', 'fonts.google.com',
                 'fonts.googleapis.com', 'fonts.gstatic.com', '127.0.0.1',
                 # links in Capacitor's own files inside the built app (config.xml, native-bridge.js comments)
                 'cordova.apache.org', 'stackoverflow.com', 'issues.chromium.org',
                 # funding links npm writes into package-lock.json for some of Capacitor's dependencies
                 'feross.org', 'www.patreon.com',
                 # Open #60 (3 Dec 2026): the page's structured data (schema.org) and Source Sans 3's copyright line in
                 # assets/fonts/OFL.txt (Adobe)
                 'schema.org', 'www.adobe.com'}
PUBLIC_ID = 'com.suhaasnarayanan.chessopen'
OWNER_IDS = re.compile(r'\bcom\.suhaasnarayanan\.[a-z0-9.\-]+')
EMAIL = re.compile(r'[A-Za-z0-9._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}')
email_ok = lambda e: e.lower().endswith('@users.noreply.github.com') or e.lower() in ('noreply@anthropic.com', 'noreply@github.com')

TEXT_EXT = set(G.TEXT_EXT) | {'.swift', '.plist', '.pbxproj', '.xcscheme', '.xcworkspacedata', '.entitlements',
                              '.xcprivacy', '.storyboard', '.strings', '.resolved', '.m', '.h', '.mjs', '.cjs', '.ts',
                              '.xcconfig', '.gitignore', '.gitattributes', '.lock',
                              '.actionsdata'}   # App Intents' metadata (JSON; App Shortcuts, roadmap #480): scanned as text
BINARY_EXT = set(G.BINARY_EXT) | {'.pdf'}
BUILD_BINARY_EXT = BINARY_EXT | {'.car', '.nib', '.ttf', '.otf', '.dylib', '.mobileprovision', '.data', '.sig', '.version'}   # .version: App Intents' Siri phrase data marker (one byte)
BUILD_NAMES = {'PkgInfo', 'CodeResources', 'embedded.mobileprovision'}
MACHO = (b'\xcf\xfa\xed\xfe', b'\xce\xfa\xed\xfe', b'\xca\xfe\xba\xbe', b'\xfe\xed\xfa\xcf', b'\xbe\xba\xfe\xca')
SKIP_DIRS = {'.git', 'node_modules'}   # caches are not skipped: if one is lying in the tree, the scan says so

DOTTED_TOKEN = re.compile(r'[a-z0-9][a-z0-9_\-]*(?:\.[a-z0-9_\-]+)*')
WORD = re.compile(r'[a-z0-9]+')
SVG_D = re.compile(r'\bd\s*=\s*["\']([^"\']+)["\']')
DATA_B64 = re.compile(r'data:[a-z0-9.+/\-]+;base64,([A-Za-z0-9+/=]{40,})', re.I)
svg_norm = lambda d: re.sub(r'[\s,]+', ' ', d).strip()      # the same as the kit's app_hashes.py
mask = lambda s: s[0] + '*' * (len(s) - 1)


def host_allowed(h):
    h = h.strip('.').lower()
    if h in ALLOWED_EXACT:
        return True
    return any(h == s or h.endswith('.' + s) for s in ALLOWED_SUFFIX)


def line_of(text, pos):
    return text.count('\n', 0, pos) + 1


def check_svg(text, rel, out):
    """the alpha pieces' drawing paths, in the text as it is and URL-decoded"""
    for t in (text, urllib.parse.unquote(text)) if '%' in text else (text,):
        if 'd=' not in t and 'd =' not in t:
            continue
        for m in SVG_D.finditer(t):
            d = svg_norm(m.group(1))
            if len(d) >= 100 and H(d) in SVG_PATH_HASHES:
                out.append((rel, line_of(t, m.start()), 'a private piece drawing (alpha) [svg path]'))


def check_text(text, rel, names=True, urls=True, out=None):
    """every check on a piece of text; -> list of (rel, line, what)"""
    out = [] if out is None else out
    out += G.scan_text(text, rel, names)                       # Open's: the two-word list and private names
    low = text.lower()
    for ln, line in enumerate(low.splitlines(), 1):
        for m in DOTTED_TOKEN.finditer(line):
            labels = [x for x in m.group().split('.') if x]
            for i in range(len(labels)):
                for j in range(i + 1, min(len(labels), i + 8) + 1):
                    w = '.'.join(labels[i:j])
                    if H(w) in DOTTED_HASHES:
                        out.append((rel, ln, f'a private host or id: {mask(w)} [dotted]'))
        for m in OWNER_IDS.finditer(line):
            i = m.group().rstrip('.-')
            if i != PUBLIC_ID and not i.startswith(PUBLIC_ID + '.'):
                out.append((rel, ln, f'a bundle id that is not this app\'s: {mask(i)} [id]'))
        if urls:
            for h in re.findall(r'https?://([a-z0-9.\-]+)', line):
                if not host_allowed(h):
                    out.append((rel, ln, f'a host not on ALLOWED_HOSTS: {h} [host]'))
    words = [(m.group(), m.start()) for m in WORD.finditer(low)]
    for i in range(len(words)):
        for n in (2, 3, 4):
            if i + n <= len(words) and H(' '.join(w for w, _ in words[i:i + n])) in PHRASE_HASHES:
                out.append((rel, line_of(low, words[i][1]), f'a private book title ({n} words) [phrase]'))
    check_svg(text, rel, out)
    for m in DATA_B64.finditer(text):
        try:
            b = base64.b64decode(m.group(1) + '=' * (-len(m.group(1)) % 4))
        except ValueError:
            continue
        if H(b) in FILE_HASHES:
            out.append((rel, line_of(text, m.start()), 'a private file inlined as a data: URI [file]'))
        if b[:300].lstrip().lower().startswith((b'<svg', b'<?xml')):
            check_svg(b.decode('utf-8', 'replace'), rel, out)
    for what, pat in SECRET_PATTERNS:
        for m in re.finditer(pat, text):
            out.append((rel, line_of(text, m.start()), f'{what} [secret]'))
    return out


def check_config(name, rel, text, out, data=None):
    """the app's network and identity settings"""
    if name == 'capacitor.config.json':
        try:
            j = json.loads(text)
        except ValueError:
            out.append((rel, 0, 'capacitor.config.json does not parse')); return
        s = j.get('server') or {}
        if s.get('url'):
            out.append((rel, 0, 'server.url is set: the site must be bundled, not loaded from the web [config]'))
        for h in s.get('allowNavigation') or []:
            if not host_allowed(str(h).lstrip('*.')):
                out.append((rel, 0, f'allowNavigation has a host not on ALLOWED_HOSTS: {h} [config]'))
        if j.get('appId') and j['appId'] != PUBLIC_ID:
            out.append((rel, 0, 'appId is not this app\'s bundle id [config]'))
    if name.endswith('.plist'):
        try:
            p = data if data is not None else plistlib.loads(text.encode())
        except Exception:
            out.append((rel, 0, 'a plist that does not parse')); return
        if not isinstance(p, dict):
            return
        for h in p.get('WKAppBoundDomains') or []:
            if not host_allowed(str(h)):
                out.append((rel, 0, f'WKAppBoundDomains has a host not on ALLOWED_HOSTS: {h} [config]'))
        ats = p.get('NSAppTransportSecurity') or {}
        if isinstance(ats, dict) and (ats.get('NSAllowsArbitraryLoads') or ats.get('NSExceptionDomains')):
            out.append((rel, 0, 'App Transport Security exceptions [config]'))


def ext_of(name):
    ext = os.path.splitext(name)[1].lower()
    return '' if name.startswith('.') and '.' not in name[1:] else ext


def runs_of(raw):
    return b'\n'.join(re.findall(rb'[\x20-\x7e]{4,}', raw)).decode('ascii')


DER_ENTITLEMENTS = b'\xfa\xde\x71\x72'   # a code signature's DER entitlements blob: this magic, then its length (4 bytes)
DER_TEXT_TAGS = {0x0c, 0x13, 0x16}       # UTF8String, PrintableString, IA5String


def der_values(buf):
    """every value in a DER blob, cut by the blob's own lengths: text values whole, any other value as its printable runs;
    ValueError if a length doesn't add up (then the caller keeps the plain runs)"""
    out, i = [], 0
    while i < len(buf):
        if i + 2 > len(buf):
            raise ValueError('cut short')
        tag, n = buf[i], buf[i + 1]
        i += 2
        if n & 0x80:
            k = n & 0x7f
            if not 1 <= k <= 4 or i + k > len(buf):
                raise ValueError('bad length')
            n = int.from_bytes(buf[i:i + k], 'big')
            i += k
        if i + n > len(buf):
            raise ValueError('runs past the end')
        v = buf[i:i + n]
        i += n
        if tag & 0x20:
            out += der_values(v)
        elif tag in DER_TEXT_TAGS:
            out.append(v.decode('utf-8'))
        else:
            out += [r for r in runs_of(v).split('\n') if r]
    return out


def binary_runs(raw):
    """runs_of(raw) for a built binary, except that a signature's DER entitlements are read by their own lengths. As plain
    runs, an id's length byte and the next element's header (0x30 0x31 = '0' '1') join the id and make it look like
    another id. A blob that doesn't parse stays in the plain runs, so nothing is scanned less."""
    vals, buf, start = [], bytearray(raw), 0
    while (i := raw.find(DER_ENTITLEMENTS, start)) >= 0:
        start = i + 4
        n = int.from_bytes(raw[i + 4:i + 8], 'big') if i + 8 <= len(raw) else 0
        if n < 8 or i + n > len(raw):
            continue
        try:
            v = der_values(raw[i + 8:i + n])
        except ValueError:
            continue
        vals += v
        buf[i:i + n] = bytes(n)
        start = i + n
    return '\n'.join([runs_of(bytes(buf))] + vals)


def lzfse_decode(raw):
    """The bytes inside an LZFSE file (App Intents' Siri phrase data, Metadata.appintents/nlu/nlu.lzfse: roadmap #480), or
    None when they can't be read here. On a Mac, Apple's libcompression reads every kind of block; elsewhere (Linux CI)
    only stored blocks ('bvx-') are read in Python, and any other block is None. A file that isn't read is never passed."""
    try:
        import ctypes
        lib = ctypes.CDLL('/usr/lib/libcompression.dylib')
        lib.compression_decode_buffer.restype = ctypes.c_size_t
        lib.compression_decode_buffer.argtypes = [ctypes.c_void_p, ctypes.c_size_t, ctypes.c_void_p, ctypes.c_size_t,
                                                  ctypes.c_void_p, ctypes.c_int]
        size = max(4096, len(raw) * 8)
        while size <= 256 << 20:
            dst = ctypes.create_string_buffer(size)
            n = lib.compression_decode_buffer(dst, size, raw, len(raw), None, 0x801)   # COMPRESSION_LZFSE
            if n == 0:
                return None
            if n < size:
                return dst.raw[:n]
            size *= 4
        return None
    except OSError:
        pass
    out, i = bytearray(), 0
    while i + 4 <= len(raw):
        magic = raw[i:i + 4]
        if magic == b'bvx$':
            return bytes(out)
        if magic != b'bvx-' or i + 8 > len(raw):
            return None
        n = int.from_bytes(raw[i + 4:i + 8], 'little')
        if i + 8 + n > len(raw):
            return None
        out += raw[i + 8:i + 8 + n]
        i += 8 + n
    return None


def check_file(rel, raw, mode, lock=None):
    """mode: 'repo' (working tree), 'history' (a blob of an old commit), 'build' (a built app)"""
    out, name = [], rel.rsplit('/', 1)[-1]
    ext = ext_of(name)
    if H(raw) in FILE_HASHES:
        out.append((rel, 0, 'a private file (by its bytes) [file]'))
    if mode == 'build':
        if raw[:6] == b'bplist':
            try:
                p = plistlib.loads(raw)
                text = plistlib.dumps(p, fmt=plistlib.FMT_XML).decode()
            except Exception:
                return out + [(rel, 0, 'a binary plist that does not parse')]
            check_config(name, rel, text, out, data=p)
            return check_text(text, rel, out=out)
        if ext == '.lzfse':
            data = lzfse_decode(raw)
            if data is None:
                return out + [(rel, 0, 'a compressed file that could not be read here, so not scanned [manifest]')]
            return check_text(binary_runs(data), rel, names=False, urls=False, out=out)
        try:
            text = raw.decode('utf-8')
            is_text = '\x00' not in text and (ext in TEXT_EXT or name in BUILD_NAMES)
        except UnicodeDecodeError:
            is_text = False
        if is_text:
            check_config(name, rel, text, out)
            return check_text(text, rel, out=out)
        if not (ext in BUILD_BINARY_EXT or name in BUILD_NAMES or raw[:4] in MACHO):
            out.append((rel, 0, f'a file the build should not hold ({ext or "no extension"}) [manifest]'))
        return check_text(binary_runs(raw), rel, names=False, urls=False, out=out)
    for pat in list(G.BANNED_PATHS) + APP_BANNED_PATHS:
        if re.search(pat, rel):
            out.append((rel, 0, f'a banned path ({pat}) [path]'))
    if name.lower().endswith('.pgn'):
        out.append((rel, 0, 'a .pgn file [path]'))
    if ext in BINARY_EXT:
        if mode == 'repo':
            e = (lock or {}).get(rel)
            if not e:
                out.append((rel, 0, 'a binary file not listed in tools/guard/assets.lock [lock]'))
            elif e.get('sha256') != H(raw):
                out.append((rel, 0, 'a binary file whose bytes differ from tools/guard/assets.lock [lock]'))
        return check_text(runs_of(raw), rel, names=False, urls=False, out=out)
    if ext not in TEXT_EXT:
        return out + [(rel, 0, f'unknown file type {ext!r}: not scanned, so not allowed [type]')]
    try:
        text = raw.decode('utf-8')
    except UnicodeDecodeError:
        return out + [(rel, 0, 'not valid UTF-8 text [type]')]
    check_config(name, rel, text, out)
    check_text(text, rel, out=out)
    if ext == '.json' and '\\u' in text:
        try:
            decoded = '\n'.join(G.json_strings(json.loads(text)))
        except ValueError:
            return out + [(rel, 0, 'JSON that does not parse')]
        out += [(r, 0, w + ' (decoded JSON)') for r, _, w in check_text(decoded, rel)]
    return out


def lists_intact():
    bad = [k for k, n in MINIMA.items() if len(globals()[k]) < n]
    if len(G.HASHES) < 40 or len(G.NAME_HASHES) < 100:
        bad.append("Open's lists")
    return bad


def committable(root):
    """the files git would commit: tracked, and untracked but not ignored. Generated folders (www/, the Xcode build)
    are gitignored, so they can't reach the repo; a file force-added despite .gitignore is tracked, so it is scanned"""
    out = git(root, 'ls-files', '-z', '--cached', '--others', '--exclude-standard').decode('utf-8', 'replace')
    for rel in sorted(set(filter(None, out.split('\0')))):
        p = os.path.join(root, rel)
        if os.path.lexists(p):                                  # a tracked file deleted in the working tree is gone
            yield p, rel


def walk(root):
    for dp, dn, fn in os.walk(root):
        dn[:] = sorted(d for d in dn if d not in SKIP_DIRS)
        for f in sorted(fn):
            p = os.path.join(dp, f)
            yield p, os.path.relpath(p, root).replace(os.sep, '/')


def scan_tree(root, mode='repo'):
    """-> (hits, files scanned)"""
    if not os.path.isdir(root):
        return [(root, 0, 'not a folder')], 0
    lock = {}
    lp = os.path.join(root, 'tools', 'guard', 'assets.lock')
    if mode == 'repo' and os.path.isfile(lp):
        lock = json.load(open(lp))['files']
    hits, n = [], 0
    # a git checkout: what git would commit. In a git worktree (and a submodule) .git is a file naming the real one, so
    # exists, not isdir (26 Nov 2026, roadmap #396: a worktree walked www/, build/open and ios/App/App/public, gitignored)
    files = committable(root) if mode == 'repo' and os.path.exists(os.path.join(root, '.git')) else walk(root)
    for p, rel in files:
        if os.path.islink(p):
            hits.append((rel, 0, 'a symlink: not followed, so not allowed [type]')); continue
        try:
            raw = open(p, 'rb').read()
        except OSError as e:
            hits.append((rel, 0, f'unreadable ({e.__class__.__name__})')); continue
        hits += check_file(rel, raw, mode, lock); n += 1
    for rel in lock:
        if not os.path.isfile(os.path.join(root, rel)):
            hits.append((rel, 0, 'listed in assets.lock but missing [lock]'))
    return hits, n


def check_bundles(root):
    """the built app's identity: every app bundle (the iPhone app, the watch app inside it) and every app extension (the
    widget, the complication: .appex, 28 Nov 2026) has this app's id or one under it, declares no non-exempt encryption,
    and carries a privacy manifest with no tracking, no tracking domains and no collected data; exactly one of them is
    the iPhone app"""
    hits, phones = [], 0
    for dp, dn, fn in os.walk(root):
        dn.sort()
        if not dp.endswith(('.app', '.appex')):
            continue
        rel = os.path.relpath(dp, root).replace(os.sep, '/')
        try:
            info = plistlib.load(open(os.path.join(dp, 'Info.plist'), 'rb'))
        except Exception:
            hits.append((rel, 0, 'an app bundle without a readable Info.plist [bundle]')); continue
        bid = str(info.get('CFBundleIdentifier', ''))
        if bid != PUBLIC_ID and not bid.startswith(PUBLIC_ID + '.'):
            hits.append((rel, 0, f"a bundle id that is not this app's: {mask(bid or '?')} [bundle]"))
        phones += bid == PUBLIC_ID
        if info.get('ITSAppUsesNonExemptEncryption') is not False:
            hits.append((rel, 0, 'Info.plist must say ITSAppUsesNonExemptEncryption = NO [bundle]'))
        try:
            pm = plistlib.load(open(os.path.join(dp, 'PrivacyInfo.xcprivacy'), 'rb'))
        except Exception:
            hits.append((rel, 0, 'no readable PrivacyInfo.xcprivacy in the app [bundle]')); continue
        if pm.get('NSPrivacyTracking') is not False or pm.get('NSPrivacyTrackingDomains') or pm.get('NSPrivacyCollectedDataTypes'):
            hits.append((rel, 0, 'the privacy manifest must declare no tracking, no tracking domains, no collected data [bundle]'))
    if phones != 1:
        hits.append((root, 0, f'expected one iPhone app ({PUBLIC_ID}), found {phones} [bundle]'))
    return hits


def scan_build(root):
    hits, n = scan_tree(root, 'build')
    return (hits + check_bundles(root) if os.path.isdir(root) else hits), n


def git(root, *args, data=None):
    r = subprocess.run(['git', '-C', root] + list(args), input=data, capture_output=True)
    if r.returncode:
        raise RuntimeError(f'git {args[0]} failed: {r.stderr.decode(errors="replace").strip()[:200]}')
    return r.stdout


def scan_history(root):
    """every blob, path, commit message and email on every branch -> (hits, objects scanned)"""
    if git(root, 'rev-parse', '--is-shallow-repository').strip() == b'true':
        return [(root, 0, 'a shallow clone: the history scan needs every commit (fetch-depth: 0)')], 0
    hits, n = [], 0
    log = git(root, 'log', '--all', '--format=%H%x1f%an%x1f%ae%x1f%cn%x1f%ce%x1f%B%x1e').decode('utf-8', 'replace')
    for rec in filter(None, (r.strip('\n') for r in log.split('\x1e'))):
        sha, an, ae, cn, ce, msg = rec.split('\x1f', 5)
        where = f'commit {sha[:7]}'
        for e in (ae, ce):
            if not email_ok(e):
                hits.append((where, 0, f'an author/committer email that is not a no-reply address: {mask(e)} [email]'))
        for e in EMAIL.findall(msg):
            if not email_ok(e):
                hits.append((where, 0, f'an email address in the message: {mask(e)} [email]'))
        hits += check_text(an + '\n' + cn + '\n' + msg, where)
        n += 1
    paths = set(git(root, 'log', '--all', '--name-only', '--format=').decode('utf-8', 'replace').split('\n')) - {''}
    for rel in sorted(paths):
        for pat in list(G.BANNED_PATHS) + APP_BANNED_PATHS:
            if re.search(pat, rel):
                hits.append((rel, 0, f'a banned path in the history ({pat}) [path]'))
    objs = git(root, 'rev-list', '--objects', '--all').decode('utf-8', 'replace').split('\n')
    pathof = {}
    for line in filter(None, objs):
        sha, _, path = line.partition(' ')
        pathof.setdefault(sha, path)
    kinds = git(root, 'cat-file', '--batch-check=%(objectname) %(objecttype)', data='\n'.join(pathof).encode() + b'\n')
    for line in kinds.decode().split('\n'):
        if not line:
            continue
        sha, kind = line.split()
        if kind != 'blob':
            continue
        raw = git(root, 'cat-file', 'blob', sha)
        rel = pathof[sha] or sha
        hits += [(f'{r} (blob {sha[:7]})', ln, w) for r, ln, w in check_file(rel, raw, 'history')]
        n += 1
    return hits, n


def pin(open_checkout=None):
    P = json.load(open(os.path.join(HERE, 'PIN.json')))
    copy = open(os.path.join(HERE, 'privacy_guard.py'), 'rb').read()
    bad = []
    if H(copy) != P['sha256']:
        bad.append("tools/guard/privacy_guard.py is not the pinned copy of Open's guard (PIN.json)")
    if open_checkout:
        head = subprocess.run(['git', '-C', open_checkout, 'rev-parse', 'HEAD'], capture_output=True, text=True).stdout.strip()
        if head != P['commit']:
            bad.append(f'the Open checkout is at {head[:7]}, not the pinned {P["commit"][:7]}')
        src = os.path.join(open_checkout, P['path'])
        if not os.path.isfile(src) or open(src, 'rb').read() != copy:
            bad.append("the copy differs from Open's file at the pinned commit")
    return bad


def report(title, hits, n, what):
    if hits:
        print(f'{title} FAILED: private Chess Lab content must not enter this repo:')
        for rel, ln, w in hits:
            print(f'  {rel}:{ln}  {w}')
        return 1
    if n == 0:
        print(f'{title} FAILED: nothing was scanned'); return 1
    print(f'{title}: clean ({n} {what}).'); return 0


# ---------------------------------------------------------------------------------------------------------------------
# The canary: fake private things, one per check. Each must be caught, with the right [tag]; a clean control must pass.
# Runs the same scan functions the real checks use, with canary entries added to the lists at run time.

CAN = {
    'dotted_host': 'zqcanary-host.example.invalid', 'dotted_id': 'com.example.zqcanaryapp',
    'phrase': 'zq canary private title', 'open_token': 'zqxcanaryzqx', 'open_name': 'zqxcanname',
    'svg': 'M ' + ' '.join(f'{i}.5 {i * 3}.25' for i in range(30)) + ' Z',
    'file': b'%PDF-1.4\n% zq canary private file, not a real document\n' * 3,
}


URL = lambda host: 'https:' + '//' + host       # put together at run time, so the plants never sit in this file
UNLISTED = 'zqcanary.unlisted-host' + '.net'


def _plant(files, root):
    for rel, data in files.items():
        p = os.path.join(root, rel); os.makedirs(os.path.dirname(p), exist_ok=True)
        open(p, 'wb').write(data if isinstance(data, bytes) else data.encode())


def _scratch_repo(root, commits):
    """commits: [(author email, {rel: data or None to delete}, message)]"""
    git(root, 'init', '-q', '-b', 'main')
    for email, files, msg in commits:
        for rel, data in files.items():
            p = os.path.join(root, rel)
            if data is None:
                os.remove(p)
            else:
                _plant({rel: data}, root)
        git(root, 'add', '-A')
        subprocess.run(['git', '-C', root, '-c', 'user.name=Canary', '-c', f'user.email={email}', '-c',
                        'commit.gpgsign=false', 'commit', '-q', '-m', msg], check=True, capture_output=True)


def canary():
    added = [(DOTTED_HASHES, H(CAN['dotted_host'])), (DOTTED_HASHES, H(CAN['dotted_id'])),
             (PHRASE_HASHES, H(CAN['phrase'])), (SVG_PATH_HASHES, H(svg_norm(CAN['svg']))),
             (FILE_HASHES, H(CAN['file'])), (G.HASHES, H(CAN['open_token'])), (G.NAME_HASHES, H(CAN['open_name']))]
    for s, h in added:
        s.add(h)
    fails = 0
    svg_commas = CAN['svg'].replace(' ', ',', 7)
    svg_file = f'<svg xmlns="http://www.w3.org/2000/svg"><path d="{CAN["svg"]}"/></svg>'
    css_inline = 'background:url("data:image/svg+xml,' + urllib.parse.quote(
        f"<svg xmlns='http://www.w3.org/2000/svg'><path d='{svg_commas}'/></svg>") + '")'
    css_b64 = 'background:url(data:application/pdf;base64,' + base64.b64encode(CAN['file']).decode() + ')'
    clean_pdf = b'%PDF-1.4\n% a clean public test file\n'
    clean = {
        'README.md': 'Think Ahead. Puzzles from https://lichess.org and https://database.lichess.org/ (CC0).\n',
        'ios/App/App/Plugin.swift': 'let url = URL(string: "https://tablebase.lichess.ovh/standard")\n'
                                    'let id = "com.suhaasnarayanan.chessopen.watchkitapp"\n',
        'capacitor.config.json': json.dumps({'appId': PUBLIC_ID, 'webDir': 'www',
                                             'server': {'allowNavigation': ['lichess.org']}}),
        'ios/App/App/Info.plist': plistlib.dumps({'CFBundleIdentifier': '$(PRODUCT_BUNDLE_IDENTIFIER)',
                                                  'WKAppBoundDomains': ['lichess.org']}).decode(),
        'assets/clean.pdf': clean_pdf,
        'tools/guard/assets.lock': json.dumps({'files': {'assets/clean.pdf': {'sha256': H(clean_pdf), 'source': 'test'}}}),
    }
    cases = [
        ('a private host inside a longer host, in a Swift string', {'a.swift': f'let u = "{URL("x." + CAN["dotted_host"])}/p"'}, 'dotted'),
        ('a private bundle id inside a longer id', {'a.pbxproj': f'PRODUCT_BUNDLE_IDENTIFIER = {CAN["dotted_id"]}.watchkitapp;'}, 'dotted'),
        ("another of the owner's bundle ids", {'a.swift': f'let id = "{PUBLIC_ID.rsplit(".", 1)[0]}.zqother"'}, 'id'),
        ('a private book title, wrapped over two lines', {'a.md': 'from the zq canary\nprivate title, chapter 2'}, 'phrase'),
        ("Open's two-word list (the pinned guard)", {'a.js': f'// {CAN["open_token"]}'}, ''),
        ("Open's private names (the pinned guard)", {'a.md': f'thanks {CAN["open_name"].capitalize()}'}, 'a private name'),
        ('… escaped in JSON', {'a.json': json.dumps({'n': CAN['open_name']}).replace('z', '\\u007a')}, 'decoded JSON'),
        ('a private piece drawing in an .svg file', {'pieces/x.svg': svg_file}, 'svg'),
        ('… URL-encoded in CSS, with commas', {'a.css': css_inline}, 'svg'),
        ('a private file under a new name', {'assets/new.pdf': CAN['file']}, 'file'),
        ('… inlined as base64 in CSS', {'a.css': css_b64}, 'file'),
        ('… its text inside a binary (strings)', {'x.wasm': b'\x00\x01https://' + CAN['dotted_host'].encode() + b'\x00'}, 'dotted'),
        ('an image missing from assets.lock', {'assets/other.png': b'\x89PNG\r\n\x1a\n not listed'}, 'lock'),
        ('an unknown file type', {'a.zip': b'PK\x03\x04'}, 'type'),
        ('a "text" file that is not UTF-8', {'a.swift': b'\xff\xfe\x00'}, 'type'),
        ('a private key block', {'a.txt': '-----BEGIN ' + 'PRIVATE KEY-----\nMIIB\n'}, 'secret'),
        ('a bearer token', {'a.js': 'headers: {Authorization: "Bearer ' + 'zq' * 12 + '"}'}, 'secret'),
        ('a host not on the allowlist', {'a.js': f'fetch("{URL(UNLISTED)}/x")'}, 'host'),
        ('server.url in capacitor.config.json', {'capacitor.config.json': json.dumps({'appId': PUBLIC_ID, 'server': {'url': 'https://lichess.org'}})}, 'config'),
        ('an unlisted host in WKAppBoundDomains', {'Info.plist': plistlib.dumps({'WKAppBoundDomains': [UNLISTED]}).decode()}, 'config'),
        ('an App Transport Security exception', {'Info.plist': plistlib.dumps({'NSAppTransportSecurity': {'NSAllowsArbitraryLoads': True}}).decode()}, 'config'),
        ('a banned path (Xcode user data)', {'ios/App/App.xcodeproj/xcuserdata/x.xcuserdatad/a.plist': plistlib.dumps({}).decode()}, 'path'),
        ('a .mobileprovision file', {'a.mobileprovision': b'x'}, 'path'),
    ]

    def check(name, ok, out=''):
        nonlocal fails
        print(('   ok - ' if ok else '   FAIL - ') + name + ('' if ok else '\n' + out))
        fails += not ok

    def expect(name, files, tag, mode='repo', base=True):
        with tempfile.TemporaryDirectory() as d:
            _plant({**(clean if base else {}), **files}, d)
            hits, _ = scan_tree(d, mode)
        msgs = [w for _, _, w in hits]
        caught = bool(hits) if not tag else any(f'[{tag}]' in w or tag in w for w in msgs)
        check(f'{name} → caught{f" [{tag}]" if tag else ""}', caught, '\n'.join(msgs))

    print('== canary: repo scan')
    with tempfile.TemporaryDirectory() as d:
        _plant(clean, d)
        hits, n = scan_tree(d)
    check('the clean control passes', not hits and n == len(clean), '\n'.join(w for _, _, w in hits))
    for name, files, tag in cases:
        expect(name, files, tag)

    print('== canary: repo scan in a git checkout (what git would commit)')
    with tempfile.TemporaryDirectory() as d:
        _scratch_repo(d, [('1+x@users.noreply.github.com', {**clean, '.gitignore': 'www/\n'}, 'start')])
        _plant({'www/leak.md': f'see https://{CAN["dotted_host"]}/'}, d)
        hits, n = scan_tree(d)
        check('a leak in a gitignored folder is not scanned (git cannot commit it)', not hits and n == len(clean) + 1, '\n'.join(w for _, _, w in hits))
        _plant({'new.md': f'see https://{CAN["dotted_host"]}/'}, d)
        hits, _ = scan_tree(d)
        check('an untracked file git would commit is scanned → caught [dotted]', any('[dotted]' in w for _, _, w in hits))
        os.remove(os.path.join(d, 'new.md'))
        git(d, 'add', '-f', 'www/leak.md')
        hits, _ = scan_tree(d)
        check('an ignored file force-added to git is scanned → caught [dotted]', any('[dotted]' in w for _, _, w in hits))

    print('== canary: repo scan in a git worktree (.git is a file there)')
    with tempfile.TemporaryDirectory() as d:
        main_ = os.path.join(d, 'main'); wt = os.path.join(d, 'wt'); os.makedirs(main_)
        _scratch_repo(main_, [('1+x@users.noreply.github.com', {**clean, '.gitignore': 'www/\n'}, 'start')])
        git(main_, 'worktree', 'add', '-q', '-b', 'canary-wt', wt)
        check('the worktree’s .git is a file', os.path.isfile(os.path.join(wt, '.git')))
        _plant({'www/leak.md': f'see https://{CAN["dotted_host"]}/'}, wt)
        hits, n = scan_tree(wt)
        check('a leak in a gitignored folder of a worktree is not scanned (git cannot commit it)', not hits and n == len(clean) + 1, '\n'.join(w for _, _, w in hits))
        _plant({'new.md': f'see https://{CAN["dotted_host"]}/'}, wt)
        hits, _ = scan_tree(wt)
        check('an untracked file in a worktree that git would commit is scanned → caught [dotted]', any('[dotted]' in w for _, _, w in hits))

    print('== canary: history scan')
    with tempfile.TemporaryDirectory() as d:
        _scratch_repo(d, [('1+x@users.noreply.github.com', clean, 'start')])
        hits, _ = scan_history(d)
        check('a clean history passes', not hits, '\n'.join(w for _, _, w in hits))
    with tempfile.TemporaryDirectory() as d:
        _scratch_repo(d, [('1+x@users.noreply.github.com', clean, 'start'),
                          ('1+x@users.noreply.github.com', {'leak.md': f'see https://{CAN["dotted_host"]}/'}, 'oops'),
                          ('1+x@users.noreply.github.com', {'leak.md': None}, 'remove it')])
        hits, _ = scan_history(d)
        check('a leak deleted in a later commit is still caught', any('[dotted]' in w for _, _, w in hits))
    with tempfile.TemporaryDirectory() as d:
        _scratch_repo(d, [('someone@zqcanary.example', clean, 'start')])
        hits, _ = scan_history(d)
        check('a personal commit email is caught', any('[email]' in w for _, _, w in hits))
    with tempfile.TemporaryDirectory() as d:
        _scratch_repo(d, [('1+x@users.noreply.github.com', clean, 'start\n\nCo-Authored-By: Z <z@zqcanary.example>')])
        hits, _ = scan_history(d)
        check('… and one in a commit message', any('[email]' in w for _, _, w in hits))
    with tempfile.TemporaryDirectory() as d:
        _scratch_repo(d, [('1+x@users.noreply.github.com', clean, 'start'),
                          ('1+x@users.noreply.github.com', {'docs/watch-review-x/a.md': 'x'}, 'a'),
                          ('1+x@users.noreply.github.com', {'docs/watch-review-x/a.md': None}, 'b')])
        hits, _ = scan_history(d)
        check('a banned path that was deleted later is caught', any('[path]' in w for _, _, w in hits))
    with tempfile.TemporaryDirectory() as d:
        _scratch_repo(d, [('1+x@users.noreply.github.com', clean, 'start'), ('1+x@users.noreply.github.com', {'b.md': 'b'}, 'b')])
        with tempfile.TemporaryDirectory() as d2:
            subprocess.run(['git', 'clone', '-q', '--depth', '1', 'file://' + d, d2 + '/c'], check=True, capture_output=True)
            hits, _ = scan_history(d2 + '/c')
        check('a shallow clone fails (it would hide old commits)', any('shallow' in w for _, _, w in hits))

    print('== canary: build scan')
    INFO_OK = {'CFBundleIdentifier': PUBLIC_ID, 'WKAppBoundDomains': ['lichess.org'], 'ITSAppUsesNonExemptEncryption': False}
    PRIVACY_OK = {'NSPrivacyTracking': False, 'NSPrivacyTrackingDomains': [], 'NSPrivacyCollectedDataTypes': [], 'NSPrivacyAccessedAPITypes': []}
    app_clean = {
        'App.app/Info.plist': plistlib.dumps(INFO_OK, fmt=plistlib.FMT_BINARY),
        'App.app/PrivacyInfo.xcprivacy': plistlib.dumps(PRIVACY_OK).decode(),
        'App.app/Watch/Watch.app/Info.plist': plistlib.dumps({**INFO_OK, 'CFBundleIdentifier': PUBLIC_ID + '.watchkitapp'}, fmt=plistlib.FMT_BINARY),
        'App.app/Watch/Watch.app/PrivacyInfo.xcprivacy': plistlib.dumps(PRIVACY_OK).decode(),
        'App.app/App': b'\xcf\xfa\xed\xfe\x00\x00 https://lichess.org/api ' + PUBLIC_ID.encode() + b'\x00',
        'App.app/PkgInfo': b'APPL????',
        'App.app/public/index.html': '<!doctype html><title>Open</title>',
        'App.app/Assets.car': b'BOMStore\x00 piece-wK \x00',
        'App.app/Watch/Watch.app/Watch': b'\xcf\xfa\xed\xfe\x00 ' + (PUBLIC_ID + '.watchkitapp').encode(),
        'App.app/PlugIns/Widgets.appex/Info.plist': plistlib.dumps({**INFO_OK, 'CFBundleIdentifier': PUBLIC_ID + '.widgets'}, fmt=plistlib.FMT_BINARY),
        'App.app/PlugIns/Widgets.appex/PrivacyInfo.xcprivacy': plistlib.dumps(PRIVACY_OK).decode(),
        'App.app/PlugIns/Widgets.appex/Widgets': b'\xcf\xfa\xed\xfe\x00 ' + (PUBLIC_ID + '.widgets').encode(),
    }
    with tempfile.TemporaryDirectory() as d:
        _plant(app_clean, d)
        hits, n = scan_build(d)
    check('a clean build passes', not hits and n == len(app_clean), '\n'.join(w for _, _, w in hits))
    # a signed binary's DER entitlements, as Xcode writes them: the app id, then an element whose header is 0x30 0x31
    der = lambda tag, v: bytes([tag, len(v)]) + v
    def signed(app_id, value_tag=0x0c, length=None):
        body = (der(0x30, der(0x0c, b'application-identifier') + der(value_tag, b'574GW6GR75.' + app_id.encode()))
                + der(0x30, der(0x0c, b'com.apple.developer.team-identifier') + der(0x0c, b'574GW6GR75')))
        blob = DER_ENTITLEMENTS + (length or 8 + len(body)).to_bytes(4, 'big') + body
        return b'\xcf\xfa\xed\xfe\x00 ' + blob + b'\x00'
    check('the signed-binary plant is the real case (plain runs misread the id)',
          any('[id]' in w for _, _, w in check_text(runs_of(signed(PUBLIC_ID)), 'App', names=False, urls=False)))
    with tempfile.TemporaryDirectory() as d:
        _plant({**app_clean, 'App.app/App': signed(PUBLIC_ID)}, d)
        hits, _ = scan_build(d)
    check('a signed binary with this app\'s id passes (DER entitlements read by their lengths)', not hits, '\n'.join(w for _, _, w in hits))
    build_cases = [
        ('a private host compiled into the watch binary', {'App.app/Watch/Watch.app/Watch': b'\xcf\xfa\xed\xfe\x00 ' + CAN['dotted_host'].encode() + b'\x00'}, 'dotted'),
        ('… in a binary plist', {'App.app/Info.plist': plistlib.dumps({'X': 'https://' + CAN['dotted_host']}, fmt=plistlib.FMT_BINARY)}, 'dotted'),
        ('a canary text file inside the watch app', {'App.app/Watch/Watch.app/notes.txt': f'{CAN["phrase"]}'}, 'phrase'),
        ('… in the App Intents metadata (scanned as text)', {'App.app/Metadata.appintents/extract.actionsdata': json.dumps({'actions': {'X': {'descriptionText': f'see https://{CAN["dotted_host"]}/'}}})}, 'dotted'),
        ('the private file inside the bundle', {'App.app/Watch/Watch.app/x.pdf': CAN['file']}, 'file'),
        ('an App Transport Security exception in the built Info.plist', {'App.app/Info.plist': plistlib.dumps({'NSAppTransportSecurity': {'NSAllowsArbitraryLoads': True}}, fmt=plistlib.FMT_BINARY)}, 'config'),
        ('a file the build should not hold', {'App.app/backup.zip': b'PK\x03\x04\x00\x00'}, 'manifest'),
        ('… in the Siri phrase data (LZFSE, read before scanning)', {'App.app/Metadata.appintents/nlu/nlu.lzfse': b'bvx-' + len(b'\x00Siri open https://' + CAN['dotted_host'].encode() + b'\x00').to_bytes(4, 'little') + b'\x00Siri open https://' + CAN['dotted_host'].encode() + b'\x00' + b'bvx$'}, 'dotted'),
        ('an LZFSE file that does not decode', {'App.app/Metadata.appintents/nlu/nlu.lzfse': b'bvx2' + bytes(40)}, 'manifest'),
        ('no ITSAppUsesNonExemptEncryption = NO', {'App.app/Info.plist': plistlib.dumps({**INFO_OK, 'ITSAppUsesNonExemptEncryption': True}, fmt=plistlib.FMT_BINARY)}, 'bundle'),
        ('the privacy manifest missing', {'App.app/PrivacyInfo.xcprivacy': None}, 'bundle'),
        ('a privacy manifest that declares tracking', {'App.app/PrivacyInfo.xcprivacy': plistlib.dumps({**PRIVACY_OK, 'NSPrivacyTracking': True}).decode()}, 'bundle'),
        ('a watch app with another bundle id', {'App.app/Watch/Watch.app/Info.plist': plistlib.dumps({**INFO_OK, 'CFBundleIdentifier': 'com.example.zqother.watchkitapp'}, fmt=plistlib.FMT_BINARY)}, 'bundle'),
        ('a watch app without its privacy manifest', {'App.app/Watch/Watch.app/PrivacyInfo.xcprivacy': None}, 'bundle'),
        ('a widget extension with another bundle id', {'App.app/PlugIns/Widgets.appex/Info.plist': plistlib.dumps({**INFO_OK, 'CFBundleIdentifier': 'com.example.zqother.widgets'}, fmt=plistlib.FMT_BINARY)}, 'bundle'),
        ('a widget extension without its privacy manifest', {'App.app/PlugIns/Widgets.appex/PrivacyInfo.xcprivacy': None}, 'bundle'),
        ("another of the owner's ids in a signed binary's entitlements", {'App.app/App': signed(PUBLIC_ID.rsplit('.', 1)[0] + '.zqother')}, 'id'),
        ('… in entitlements whose length does not add up (read as plain runs)', {'App.app/App': signed(PUBLIC_ID.rsplit('.', 1)[0] + '.zqother', length=9999)}, 'id'),
        ('… in an entitlements value that is not text', {'App.app/App': signed(PUBLIC_ID.rsplit('.', 1)[0] + '.zqother', value_tag=0x04)}, 'id'),
        ('a watch app without ITSAppUsesNonExemptEncryption = NO', {'App.app/Watch/Watch.app/Info.plist': plistlib.dumps({'CFBundleIdentifier': PUBLIC_ID + '.watchkitapp'}, fmt=plistlib.FMT_BINARY)}, 'bundle'),
    ]
    for name, files, tag in build_cases:
        with tempfile.TemporaryDirectory() as d:
            _plant({k: v for k, v in {**app_clean, **files}.items() if v is not None}, d)
            hits, _ = scan_build(d)
        check(f'{name} → caught [{tag}]', any(f'[{tag}]' in w for _, _, w in hits), '\n'.join(w for _, _, w in hits))

    print('== canary: fails closed')
    saved = set(DOTTED_HASHES); DOTTED_HASHES.clear()
    check('an emptied list is reported', 'DOTTED_HASHES' in lists_intact())
    DOTTED_HASHES.update(saved)
    r = subprocess.run([sys.executable, '-I', __file__, 'repo', os.path.join(tempfile.gettempdir(), 'zq-no-such-folder')], capture_output=True)
    check('a missing folder fails', r.returncode == 1)
    with tempfile.TemporaryDirectory() as d:
        r = subprocess.run([sys.executable, '-I', __file__, 'repo', d], capture_output=True)
    check('an empty folder fails (nothing scanned)', r.returncode == 1)

    for s, h in added:
        s.discard(h)
    print('Canary: every check caught its plant.' if not fails else f'Canary FAILED: {fails} check(s) did not.')
    return 1 if fails else 0


def main(argv):
    cmd = argv[0] if argv else 'all'
    arg = argv[1] if len(argv) > 1 else None
    if cmd != 'canary':
        bad = lists_intact()
        if bad:
            print(f'GUARD FAILED: the denylist looks truncated ({", ".join(bad)})'); return 1
    if cmd == 'canary':
        return canary()
    if cmd == 'pin':
        bad = pin(arg)
        print('Pin: ' + ('the copy of Open\'s guard matches PIN.json' + (' and Open at the pinned commit.' if arg else '.') if not bad else 'FAILED: ' + '; '.join(bad)))
        return 1 if bad else 0
    if cmd == 'repo':
        return report('Repo scan', *scan_tree(arg or ROOT), 'files')
    if cmd == 'history':
        return report('History scan', *scan_history(arg or ROOT), 'commits and blobs')
    if cmd == 'build':
        if not arg:
            print('build needs the path of the built App.app (or a folder holding it)'); return 1
        return report('Build scan', *scan_build(arg), 'files')
    if cmd == 'all':
        codes = [subprocess.run([sys.executable, '-I', __file__, 'canary']).returncode]
        codes += [main(['pin']), main(['repo']), main(['history'])]
        return 1 if any(codes) else 0
    print(__doc__); return 1


if __name__ == '__main__':
    try:
        sys.exit(main(sys.argv[1:]))
    except Exception as e:                                    # fail closed: a crash is a failure, never a pass
        print(f'GUARD FAILED: error while scanning: {e!r}')
        sys.exit(1)
