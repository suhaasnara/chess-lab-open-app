/* Builds the made-up progress the App Store screenshots start from (roadmap CLR-545):
     node tools/store_screenshots/demo_state.js [out.json]      (default build/store/demo-state.json)
   It runs the pinned Open (www/, from tools/fetch_open.py) in WebKit through Playwright, as a person would use it:
   - Analyze my games reads tools/store_screenshots/demo-games.json as a PGN file (a made-up player, "Sam Rivera"; see
     make_demo_games.py), is told which player is you, and saves its drills: the report card, the drills and the
     Blunder check come from the site's own code;
   - a month of puzzles, Calculation, Blind tactics, endgames and two openings are recorded by the site's own rules
     (Elo K 32 then 16, as tactics.js and blind.js), with a fixed random seed, ending two hours before the run, so Today
     has a few things due and the charts have a month behind them.
   Out: {localStorage key: string value}. shoot.py hands it, with helper.js, to WatchBridgePlugin's Debug-only
   -demoState hook, which writes it into the app's page.
   Playwright comes from Open's browser tests (no install here): PLAYWRIGHT=<its folder>, by default
   ~/Developer/chess-lab-open/tests/browser/node_modules/playwright. Nothing is sent anywhere: the page is served from
   127.0.0.1 and the PGN carries its own evals, so Stockfish isn't needed either. */
'use strict';
const fs = require('fs'), path = require('path'), http = require('http'), os = require('os');
const ROOT = path.resolve(__dirname, '..', '..');
const WWW = path.join(ROOT, 'www');
const OUT = path.resolve(process.argv[2] || path.join(ROOT, 'build', 'store', 'demo-state.json'));
const PW = process.env.PLAYWRIGHT || path.join(os.homedir(), 'Developer/chess-lab-open/tests/browser/node_modules/playwright');
const { webkit } = require(PW);

const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.css': 'text/css', '.json': 'application/json',
  '.svg': 'image/svg+xml', '.png': 'image/png', '.jpg': 'image/jpeg', '.woff2': 'font/woff2', '.wasm': 'application/wasm' };
function serve() {
  const srv = http.createServer((req, res) => {
    let p = decodeURIComponent(new URL(req.url, 'http://127.0.0.1').pathname);
    if (p.endsWith('/')) p += 'index.html';
    const f = path.join(WWW, path.normalize(p));
    if (!f.startsWith(WWW) || !fs.existsSync(f)) { res.writeHead(404); return res.end() }
    res.writeHead(200, { 'Content-Type': TYPES[path.extname(f)] || 'application/octet-stream' });
    fs.createReadStream(f).pipe(res);
  });
  return new Promise(r => srv.listen(0, '127.0.0.1', () => r(srv)));
}

/* demo-games.json as a PGN file (the leak guard keeps .pgn files out of this repo): dates are days before today, the
   newest yesterday; the evals go in as Lichess writes them, [%eval 0.31] / [%eval #-3] after each move */
function pgnText() {
  const day = n => { const d = new Date(Date.now() - n * 864e5); return `${d.getFullYear()}.${String(d.getMonth() + 1).padStart(2, '0')}.${String(d.getDate()).padStart(2, '0')}` };
  const { games } = JSON.parse(fs.readFileSync(path.join(__dirname, 'demo-games.json'), 'utf8'));
  return games.map(g => {
    const tags = [['Event', g.Event], ['Site', 'Online'], ['Date', day(g.daysAgo)], ['Round', '-'], ['White', g.White], ['Black', g.Black],
      ['Result', g.Result], ['WhiteElo', g.WhiteElo], ['BlackElo', g.BlackElo], ['TimeControl', g.TimeControl], ['ECO', g.ECO], ['Opening', g.Opening]];
    const body = g.moves.split(' ').map((m, k) => (k % 2 ? '' : `${k / 2 + 1}. `) + m + (g.evals[k] != null ? ` { [%eval ${g.evals[k]}] }` : '')).join(' ');
    return tags.map(([k, v]) => `[${k} "${v}"]`).join('\n') + '\n\n' + body + ' ' + g.Result + '\n';
  }).join('\n');
}

(async () => {
  if (!fs.existsSync(path.join(WWW, 'index.html'))) throw new Error('www/ is missing: run python3 -I tools/fetch_open.py first');
  const srv = await serve(), base = `http://127.0.0.1:${srv.address().port}/`;
  const browser = await webkit.launch();
  const page = await browser.newPage({ viewport: { width: 430, height: 932 } });
  page.on('pageerror', e => console.error('page error:', e.message));
  await page.addInitScript(() => { if (!localStorage.getItem('clo-welcome')) localStorage.setItem('clo-welcome', 'seen') });
  await page.goto(base + '#analyze');
  await page.waitForSelector('#a-site');

  /* 1. Analyze my games, from the PGN */
  await page.selectOption('#a-site', 'pgn');
  const tmp = path.join(os.tmpdir(), 'sam-rivera-games.pgn');
  fs.writeFileSync(tmp, pgnText());
  await page.setInputFiles('#a-pgnfile', tmp);
  await page.waitForSelector('#a-pgnnames button, #a-pgnnames label, #a-pgnnames input', { timeout: 15000 });
  await page.locator('#a-pgnnames label', { hasText: 'Sam Rivera' }).locator('input').check();
  await page.click('#a-go');
  /* the run ends with "… Done." in the note under the button (the report, then Blunder check: Stockfish in WebKit) */
  await page.waitForFunction(() => /Done\./.test((document.getElementById('a-note') || {}).textContent || ''), null,
    { timeout: +(process.env.DEMO_WAIT || 600000), polling: 1000 }).catch(async e => {
    await page.screenshot({ path: OUT.replace(/\.json$/, '-failed.png'), fullPage: true }); throw e });
  await page.click('#a-savedrills');
  await page.waitForFunction(() => { try { return JSON.parse(localStorage.getItem('clo:adrills') || '[]').length > 0 } catch (e) { return false } }, null, { timeout: 60000 });

  /* 2. a month of practice, by the site's rules */
  await page.evaluate(async () => {
    let seed = 42; const rnd = () => (seed = (seed * 1103515245 + 12345) % 2147483648) / 2147483648;
    const DAY = 864e5, now = Date.now(), start = now - 30 * DAY;
    const at = (d, h) => Math.min(now - 2 * 36e5, Math.round(start + d * DAY + (h ?? (18 + rnd() * 4)) * 36e5));   /* never later than two hours ago */
    const elo = (rt, opp, ok) => { const K = rt.n < 30 ? 32 : 16, E = 1 / (1 + Math.pow(10, (opp - rt.r) / 400)); rt.r = Math.round(rt.r + K * ((ok ? 1 : 0) - E)); rt.n++ };
    const J = async f => (await fetch(f)).json();
    const [tac, calc, blind, eg] = await Promise.all(['data/tactics.json', 'data/calc.json', 'data/blind.json', 'data/endgames-index.json'].map(J).map(p => p.catch(() => null)));
    const list = x => Array.isArray(x) ? x : x && (x.puzzles || x.items || x.list || Object.values(x).find(Array.isArray)) || [];

    /* Tactics: ~12 a day on 24 of the 30 days, near the rating; first tries only, a few misses left to try again */
    const T = list(tac), tp = {}, tr = { r: 1500, n: 0 }, th = []; let ti = 0;
    /* a made-up skill that grows from 1520 to 1640 over the month; each puzzle near the current rating */
    const skill = d => 1520 + d * 4, win = (s, r) => 1 / (1 + Math.pow(10, (r - s) / 400));
    const pool = T.filter(p => p.rating >= 1250 && p.rating <= 1950).sort(() => rnd() - .5);
    for (let d = 0; d < 30; d++) { if (rnd() < .2) continue; const day0 = at(d);
      for (let k = 0, n = 8 + Math.floor(rnd() * 8); k < n && ti < pool.length; k++) {
        const j = pool.findIndex((p, x) => x >= ti && Math.abs(p.rating - tr.r) < 150), p = pool.splice(j < 0 ? ti : j, 1)[0];
        const ok = rnd() < win(skill(d), p.rating), t = day0 + k * 60e3;
        tp[p.id] = { ok, t }; elo(tr, p.rating, ok); th.push({ t, r: tr.r }) } }
    /* most misses older than three days were tried again and solved a day or two later (the record follows the newest
       try; only the first try is rated, so the rating and its history stay as they are) */
    for (const [id, r] of Object.entries(tp)) if (!r.ok && r.t < now - 3 * DAY && rnd() < .8)
      tp[id] = { ok: true, t: Math.min(now - 3 * 36e5, r.t + (1 + Math.floor(rnd() * 2)) * DAY) };
    Store.put('tactics-progress', tp); Store.put('tac-rating', tr); Store.put('tac-history', th.slice(-500));

    /* Calculation: two or three a week */
    const C = list(calc), cp = {};
    for (let d = 1, i = 0; d < 30; d += 2 + Math.floor(rnd() * 2), i++) { const p = C[(i * 37) % C.length];
      cp[p.id] = { score: [1, 1, .75, .5, 1, .67][i % 6], t: at(d), secs: 90 + Math.floor(rnd() * 200), tries: 1 } }
    Store.put('calc-progress', cp);

    /* Blind tactics: a few a day, reviews 3/7/21 days on (blind.js), some due today */
    const B = list(blind), st = { get: Store.get, put: Store.put };
    /* taken up in the last four days (so only the misses are due again: a solve comes back after 3 days) */
    for (let d = 26, i = 0; d < 30; d++) for (let k = 0; k < 5; k++, i++)
      BlindTactics.record(st, B[(i * 53) % B.length], rnd() < win(1600, B[(i * 53) % B.length].rating || 1500), { h: 4 + 2 * (k % 3), at: at(d, 19) + k * 90e3 });

    /* Endgames: the first dozen, most of them solved, in the last few days */
    const E = (eg && eg.positions) || [], ep = {};
    E.slice(0, 12).forEach((z, i) => { const ok = i % 5 !== 3; ep[z.id] = { tries: 1 + (ok ? 0 : 1), ok, okN: ok ? 1 : 0, t: at(27 + (i % 3)) } });
    Store.put('endgame-progress', ep);

    /* Openings (Rated, trainer-core's 1800 start): the Italian as White and the Caro-Kann as Black, a few lines most days */
    for (const [id, gain] of [['preset-italian', 5], ['preset-caro', 3]]) {
      const st = { rating: 1800, lines: 0, n2: 0, history: [], last: 0 };
      for (let d = 2; d < 30; d += 1 + Math.floor(rnd() * 2)) for (let k = 0; k < 3; k++) {
        st.rating += Math.round(gain + (rnd() - .5) * 24); st.n2++; st.lines++; st.last = at(d) + k * 120e3;
        st.history.push({ t: st.last, r: st.rating, m: 'r' }) }
      Store.put('stats-' + id, st) }

    /* drills from the games and Blunder check: about a third done, most of them right (drills.js, blundercheck.js) */
    const dp = {}, bp2 = {};
    (Store.get('adrills') || []).forEach((x, i) => { if (i % 3) return; const ok = i % 4 !== 0; dp[x.id] = { tries: 1, ok, okN: ok ? 1 : 0, t: at(8 + (i % 20)) } });
    (Store.get('abc') || []).forEach((x, i) => { if (i % 3) return; const ok = i % 5 !== 0; bp2[x.id] = { n: 1, ok, okN: ok ? 1 : 0, t: at(10 + (i % 18)) } });
    Store.put('adrills-progress', dp); Store.put('bc-progress', bp2);
    Store.del('today');   /* Today picks its own session on the day the screenshots are taken */
  });
  /* the first-try puzzle rules can't be checked here, so the shapes are: what Today and Progress read must not throw */
  await page.goto(base + '#today'); await page.waitForTimeout(2000);
  await page.goto(base + '#progress'); await page.waitForTimeout(2000);

  await page.evaluate(() => Store.del('today'));
  const state = await page.evaluate(() => { const o = {}; for (let i = 0; i < localStorage.length; i++) { const k = localStorage.key(i); o[k] = localStorage.getItem(k) } return o });
  /* the app's own first-launch cards (shared/native.js cfg): welcomed, reminder asked, no rating prompt */
  state['clo-app'] = JSON.stringify({ welcomed: true, asked: true, remind: false, doneDays: 3, rateAsked: Date.now() });
  fs.mkdirSync(path.dirname(OUT), { recursive: true });
  fs.writeFileSync(OUT, JSON.stringify(state));
  if (process.env.DEMO_SHOTS) for (const h of ['today', 'analyze', 'progress', 'tactics', 'drills']) {
    await page.goto(base + '#' + h); await page.waitForTimeout(2500);
    await page.screenshot({ path: path.join(path.dirname(OUT), `web-${h}.png`), fullPage: false }) }
  console.log(`${path.relative(ROOT, OUT)}: ${Object.keys(state).length} keys, ${Math.round(fs.statSync(OUT).size / 1024)} KB`);
  await browser.close(); srv.close();
})().catch(e => { console.error(e); process.exit(1) });
