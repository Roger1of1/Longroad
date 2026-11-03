// Action editor, touch and pointer gestures (one finger, two fingers, long press) and the long-press menu. Pointer events only, so
// the same code serves a mouse on a Mac (right-click opens the menu) and touch on an iPad (Safari) or in Playwright's touch emulation.
'use strict';

const LONG_PRESS_MS = 520, MOVE_SLOP = 9;

// Gestures on an element. Handlers (all optional), with points in the element's CSS px:
//   down(p, ev) -> false to ignore this pointer; move(p, ev); up(p, ev, { moved }); cancel()   one pointer (the first finger)
//   longPress(p, ev)    a touch held still (or a right-click): the pending one-finger action is cancelled first
//   twoStart(g); two(g); twoEnd()   two fingers: g = { mid, dist, mid0, dist0, dx0, dy0, dx, dy } (dx, dy: finger spread)
//   wheel(ev, p)        a mouse wheel or trackpad scroll
function attachGestures(el, H) {
  const pts = new Map();
  let first = null, two = null, timer = null, suppress = false, menuAt = 0;
  const local = ev => { const r = el.getBoundingClientRect(); return { x: ev.clientX - r.left, y: ev.clientY - r.top }; };
  const clearTimer = () => { if (timer) { clearTimeout(timer); timer = null; } };
  const spread = () => { const [a, b] = [...pts.values()]; return { mid: { x: (a.x + b.x) / 2, y: (a.y + b.y) / 2 }, dist: Math.hypot(a.x - b.x, a.y - b.y), dx: Math.abs(a.x - b.x), dy: Math.abs(a.y - b.y) }; };
  el.addEventListener('pointerdown', ev => {
    if (ev.pointerType === 'mouse' && ev.button !== 0) return;
    const p = local(ev);
    pts.set(ev.pointerId, p);
    if (pts.size === 2 && (H.two || H.twoStart)) {
      clearTimer();
      if (first && first.active && H.cancel) H.cancel();
      first = null;
      const s = spread();
      two = { mid0: s.mid, dist0: Math.max(1, s.dist), dx0: s.dx, dy0: s.dy, ...s };
      if (H.twoStart) H.twoStart(two);
      return;
    }
    if (pts.size > 1 || suppress) return;
    try { el.setPointerCapture(ev.pointerId); } catch (e) { /* synthetic pointers */ }
    first = { id: ev.pointerId, p0: p, moved: false, active: !H.down || H.down(p, ev) !== false, touch: ev.pointerType !== 'mouse' };
    if (first.touch && H.longPress) timer = setTimeout(() => {
      timer = null;
      if (!first || first.moved) return;
      if (first.active && H.cancel) H.cancel();
      first.active = false; suppress = true; menuAt = performance.now();
      H.longPress(first.p0, ev);
    }, LONG_PRESS_MS);
  });
  el.addEventListener('pointermove', ev => {
    if (!pts.has(ev.pointerId)) return;
    const p = local(ev);
    pts.set(ev.pointerId, p);
    if (two && pts.size === 2) {
      const s = spread();
      Object.assign(two, s);
      if (H.two) H.two(two);
      return;
    }
    if (!first || first.id !== ev.pointerId) return;
    if (!first.moved && Math.hypot(p.x - first.p0.x, p.y - first.p0.y) > (first.touch ? MOVE_SLOP : 3)) { first.moved = true; clearTimer(); }
    if (first.active && H.move) H.move(p, ev);
  });
  const end = ev => {
    if (!pts.has(ev.pointerId)) return;
    const p = local(ev);
    pts.delete(ev.pointerId);
    clearTimer();
    if (two) { if (pts.size < 2) { if (H.twoEnd) H.twoEnd(two); two = null; suppress = pts.size > 0; } return; }
    if (first && first.id === ev.pointerId) {
      const f = first; first = null;
      if (f.active) { if (ev.type === 'pointercancel') { if (H.cancel) H.cancel(); } else if (H.up) H.up(p, ev, { moved: f.moved }); }
    }
    if (!pts.size) suppress = false;
  };
  el.addEventListener('pointerup', end);
  el.addEventListener('pointercancel', end);
  el.addEventListener('contextmenu', ev => {
    ev.preventDefault();
    if (performance.now() - menuAt < 1200) return;    // the long press already opened it (Chromium also sends contextmenu)
    if (!H.longPress) return;
    clearTimer();
    if (first && first.active && H.cancel) H.cancel();
    first = null;
    H.longPress(local(ev), ev);
  });
  if (H.wheel) el.addEventListener('wheel', ev => { ev.preventDefault(); H.wheel(ev, local(ev)); }, { passive: false });
  return { get busy() { return !!first || !!two; } };
}

// A menu at a point on the page (CSS px from the viewport): items are { label, run, disabled, danger } or '-' for a separator
let menuEl = null;
function closeMenu() { if (menuEl) { menuEl.remove(); menuEl = null; } }
function showMenu(x, y, items, title) {
  closeMenu();
  const m = h('div', { class: 'menu', role: 'menu' });
  if (title) m.append(h('div', { class: 'menu-title' }, title));
  for (const it of items) {
    if (!it) continue;
    if (it === '-') { m.append(h('hr')); continue; }
    m.append(h('button', { type: 'button', role: 'menuitem', disabled: !!it.disabled, class: it.danger ? 'danger' : null,
      onclick: e => { e.stopPropagation(); closeMenu(); it.run(); } }, it.label));
  }
  document.body.append(m);
  const r = m.getBoundingClientRect(), vw = window.innerWidth, vh = window.innerHeight;
  m.style.left = `${Math.max(6, Math.min(vw - r.width - 6, x))}px`;
  m.style.top = `${Math.max(6, Math.min(vh - r.height - 6, y))}px`;
  menuEl = m;
  // Close on the next tap outside (after this event has finished)
  setTimeout(() => {
    const away = e => { if (menuEl && !menuEl.contains(e.target)) { closeMenu(); document.removeEventListener('pointerdown', away, true); } };
    document.addEventListener('pointerdown', away, true);
  }, 0);
  return m;
}
// Client coordinates of a point given in an element's CSS px
const clientOf = (el, p) => { const r = el.getBoundingClientRect(); return { x: r.left + p.x, y: r.top + p.y }; };
