/* Runs in the Debug app only, for the App Store screenshots: tools/store_screenshots/shoot.py hands it to
   WatchBridgePlugin's -demoState hook, with the launch argument -demoPage as window.demoPage. It opens that screen as a
   person would (a tab, then a scroll or a tap); nothing is stored beyond what the page itself saves.
   Screens: a page name (today, drills, …), session (Today, scrolled to its session), puzzle:<id> (a bundled Tactics
   puzzle), calc:<id> (a Calculation puzzle), report (Analyze my games' report card), opening:<preset id> (a line under
   way in Openings), charts (Progress). */
(function () {
  const want = String(window.demoPage || '');
  if (!want) return;
  const wait = ms => new Promise(r => setTimeout(r, ms));
  const $ = s => document.querySelector(s);
  const until = async (f, ms = 8000) => { for (let t = 0; t < ms; t += 100) { try { const v = f(); if (v) return v } catch (e) { } await wait(100) } return null };
  /* the page sets its own scroll after a tab's crossfade, so a scroll is held: set again four times over about 3 s */
  const hold = async f => { for (let i = 0; i < 4; i++) { f(); await wait(700) } };
  const below = (el, gap = 12) => hold(() => { if (!el) return; const bar = ($('#tabs') || {}).offsetHeight || 0;
    window.scrollTo(0, el.getBoundingClientRect().top + window.scrollY - bar - gap) });
  const toTop = () => hold(() => window.scrollTo(0, 0));
  const [name, arg] = want.split(':');
  const SHOTS = {
    async puzzle() {
      location.hash = '#tactics';
      const z = await until(() => (window.TacticsTab && TacticsTab.lib || []).find(x => x.id === arg));
      if (z) TacticsTab.load(z);
      await wait(600); await toTop() },
    async report() {
      location.hash = '#analyze'; await wait(1200);   /* after the tabs' crossfade */
      await below(await until(() => $('#a-report p.lead')), 4) },
    async session() {   /* Today, its session: what is due, then the list (phones; an iPad shows it beside the board) */
      location.hash = '#today';
      await wait(1200); if (innerWidth < 700) await below(await until(() => $('#td-head')), 70) },
    async opening() {   /* the preset picked, then a few moves of the line played (any the reply rules out are skipped) */
      location.hash = '#openings';
      await until(() => window.OpeningsTab && OpeningsTab.openings().length);
      OpeningsTab.selectOpening(arg); await wait(1200);
      for (const [f, t] of [['e2', 'e4'], ['g1', 'f3'], ['f1', 'c4'], ['c2', 'c3'], ['e1', 'g1']]) {
        try { OpeningsTab.userMove(f, t) } catch (e) { } await wait(1800) }
      await toTop() },
    async calc() {   /* a long puzzle on the board, before the first move */
      location.hash = '#calc';
      const z = await until(() => (window.CalcTab && CalcTab.lib || []).find(x => x.id === arg));
      if (z) CalcTab.load(z);
      await wait(800); await toTop() },
    async charts() {
      location.hash = '#progress';
      await wait(1500); await toTop() },
  };
  addEventListener('load', async () => {
    await wait(1500);
    if (SHOTS[name]) await SHOTS[name]();
    else { location.hash = '#' + name; await wait(1200); await toTop() }
  });
})();
