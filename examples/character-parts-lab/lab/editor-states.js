// Action editor, the state machine ("director"): how the figure's actions follow one another when the app fires triggers.
// A small table, clips/states.json (format in clips/FORMAT.md, appendix "State machine"): states (the walk, the stand, or a clip,
// whose loop holds), transitions (a trigger or automatic; crossfade, wait for a foot plant, canInterrupt; weighted, seeded choices
// for variety), and placeholder triggers until Roger decides when actions play. It drives the action player in lab/rig.js through
// its public API (startWalking, stop, walk, play, release, setSeat, update) and adds nothing to it.
// Ideas from Rive's and Godot's state machines (weighted exits, exit time, travel along the shortest route); no code from them.
// The pure part (parseStates, createDirector, statesWarnings) runs in Node too (tools/editor_check.js).
'use strict';

const STATES_FORMAT = 'longroad-states', STATES_VERSION = 1;
const STATE_NAME = /^[a-z][a-z0-9_]*$/;

// Checks a states file against the format and returns it with the defaults filled in; throws an Error listing every problem.
// clips: the clips by name (parsed), to check the states' clips; optional
function parseStates(src, clips) {
  const d = typeof src === 'string' ? JSON.parse(src) : JSON.parse(JSON.stringify(src));
  const err = [], num = x => typeof x === 'number' && Number.isFinite(x);
  const known = (obj, keys, where) => { for (const k of Object.keys(obj || {})) if (!keys.includes(k)) err.push(`${where}: unknown key "${k}"`); };
  if (!d || typeof d !== 'object') throw new Error('states: not an object');
  known(d, ['format', 'version', 'title', 'note', 'seed', 'initial', 'triggers', 'states', 'transitions'], 'states');
  if (d.format !== STATES_FORMAT) err.push(`format must be "${STATES_FORMAT}"`);
  if (d.version !== STATES_VERSION) err.push(`version must be ${STATES_VERSION}`);
  d.seed = d.seed === undefined ? 1 : d.seed;
  if (!Number.isInteger(d.seed) || d.seed < 0) err.push('seed must be a whole number >= 0');
  d.triggers = d.triggers || {};
  for (const [n, t] of Object.entries(d.triggers)) { if (!STATE_NAME.test(n)) err.push(`triggers: "${n}" must be lower_snake_case`); known(t, ['title', 'note'], `triggers.${n}`); }
  d.states = d.states || {};
  if (!Object.keys(d.states).length) err.push('states: needs at least one state');
  for (const [n, s] of Object.entries(d.states)) {
    if (!STATE_NAME.test(n)) err.push(`states: "${n}" must be lower_snake_case`);
    known(s, ['title', 'clip', 'locomotion', 'loop', 'at'], `states.${n}`);
    if ((s.clip === undefined) === (s.locomotion === undefined)) err.push(`states.${n}: needs either clip or locomotion`);
    if (s.locomotion !== undefined && !['walk', 'stand'].includes(s.locomotion)) err.push(`states.${n}.locomotion must be walk or stand`);
    if (s.clip !== undefined && (typeof s.clip !== 'string' || (clips && !clips[s.clip]))) err.push(`states.${n}.clip: no clip "${s.clip}"`);
    if (s.at !== undefined && !(Array.isArray(s.at) && s.at.length === 2 && s.at.every(num))) err.push(`states.${n}.at must be [x, y]`);
    if (s.loop !== undefined && typeof s.loop !== 'boolean') err.push(`states.${n}.loop must be true or false`);
    const c = clips && s.clip && clips[s.clip];
    s.loop = s.loop === undefined ? !!(c && c.loop) : s.loop;
    if (s.loop && clips && s.clip && c && !c.loop) err.push(`states.${n}.loop: clip "${s.clip}" has no loop`);
  }
  if (!d.states[d.initial]) err.push(`initial: no state "${d.initial}"`);
  d.transitions = d.transitions || [];
  if (!Array.isArray(d.transitions)) err.push('transitions must be a list');
  d.transitions.forEach((t, i) => {
    const where = `transitions[${i}]`;
    known(t, ['from', 'to', 'trigger', 'after', 'crossfade', 'footPlant', 'canInterrupt', 'weight'], where);
    if (t.from !== '*' && !d.states[t.from]) err.push(`${where}.from: no state "${t.from}"`);
    if (!d.states[t.to]) err.push(`${where}.to: no state "${t.to}"`);
    if (t.trigger !== undefined && !d.triggers[t.trigger]) err.push(`${where}.trigger: no trigger "${t.trigger}"`);
    if (t.after !== undefined && (!num(t.after) || t.after < 0)) err.push(`${where}.after must be seconds >= 0`);
    if (t.after !== undefined && t.trigger !== undefined) err.push(`${where}: after is for automatic transitions (no trigger)`);
    if (t.from === '*' && t.trigger === undefined) err.push(`${where}: a transition from any state needs a trigger`);
    if (t.crossfade !== undefined && (!num(t.crossfade) || t.crossfade < 0)) err.push(`${where}.crossfade must be seconds >= 0`);
    for (const b of ['footPlant', 'canInterrupt']) if (t[b] !== undefined && typeof t[b] !== 'boolean') err.push(`${where}.${b} must be true or false`);
    if (t.weight !== undefined && (!num(t.weight) || t.weight <= 0)) err.push(`${where}.weight must be > 0`);
    t.trigger = t.trigger === undefined ? null : t.trigger; t.after = t.after === undefined ? null : t.after; t.crossfade = t.crossfade === undefined ? null : t.crossfade;
    t.footPlant = !!t.footPlant; t.canInterrupt = t.canInterrupt === undefined ? true : t.canInterrupt; t.weight = t.weight === undefined ? 1 : t.weight;
  });
  if (err.length) throw new Error(`states: ${err.join('; ')}`);
  return d;
}
// The file as written, from the file's own shape (before parseStates fills the defaults): keys in a fixed order, defaults left out
function statesData(d) {
  const o = { format: STATES_FORMAT, version: STATES_VERSION };
  for (const k of ['title', 'note']) if (d[k]) o[k] = d[k];
  o.seed = d.seed; o.initial = d.initial;
  o.triggers = Object.fromEntries(Object.entries(d.triggers).map(([n, t]) => [n, Object.fromEntries(['title', 'note'].filter(k => t[k]).map(k => [k, t[k]]))]));
  o.states = Object.fromEntries(Object.entries(d.states).map(([n, s]) => {
    const x = {}; if (s.title) x.title = s.title;
    if (s.clip !== undefined) x.clip = s.clip; else x.locomotion = s.locomotion;
    if (s.clip !== undefined && s.loop !== undefined) x.loop = s.loop;
    if (s.at) x.at = s.at.map(v => Math.round(v));
    return [n, x];
  }));
  o.transitions = d.transitions.map(t => {
    const x = { from: t.from, to: t.to };
    if (t.trigger) x.trigger = t.trigger;
    if (t.after !== null && t.after !== undefined) x.after = t.after;
    if (t.crossfade !== null && t.crossfade !== undefined) x.crossfade = t.crossfade;
    if (t.footPlant) x.footPlant = true;
    if (t.canInterrupt === false) x.canInterrupt = false;
    if (t.weight !== undefined && t.weight !== 1) x.weight = t.weight;
    return x;
  });
  return o;
}
// Problems that are not format errors: unreachable states, chains the player would take another way, loops with no way out
function statesWarnings(d, clips) {
  const out = [], reach = new Set([d.initial]), q = [d.initial];
  while (q.length) { const s = q.shift(); for (const t of d.transitions) if ((t.from === s || t.from === '*') && !reach.has(t.to)) { reach.add(t.to); q.push(t.to); } }
  for (const n of Object.keys(d.states)) if (!reach.has(n)) out.push({ kind: 'unreachable', state: n });
  for (const [n, s] of Object.entries(d.states)) {
    if (!s.clip || !clips || !clips[s.clip]) continue;
    const c = clips[s.clip], autos = d.transitions.filter(t => t.from === n && !t.trigger && t.after === null);
    const nextState = c.exit.next && Object.keys(d.states).find(m => d.states[m].clip === c.exit.next);
    if (c.exit.next && !s.loop && !autos.some(t => d.states[t.to].clip === c.exit.next)) out.push({ kind: 'chain', state: n, next: c.exit.next, nextState });
    if (s.loop && !d.transitions.some(t => (t.from === n || t.from === '*') && (t.trigger || t.after !== null))) out.push({ kind: 'stuck', state: n });
  }
  for (const n of Object.keys(d.triggers)) if (!d.transitions.some(t => t.trigger === n)) out.push({ kind: 'unusedTrigger', trigger: n });
  return out;
}
// Shortest route of transitions from one state to another (Godot's travel); null if there is none
function statesRoute(d, from, to) {
  if (from === to) return [];
  const prev = { [from]: null }, q = [from];
  while (q.length) {
    const s = q.shift();
    for (const t of d.transitions) if ((t.from === s || t.from === '*') && !(t.to in prev)) {
      prev[t.to] = { s, t }; if (t.to === to) { const r = []; let x = to; while (prev[x]) { r.unshift(prev[x].t); x = prev[x].s; } return r; }
      q.push(t.to);
    }
  }
  return null;
}

// The director: runs a states table on an action player. Deterministic: the same table, seed and calls give the same frames.
//   const dir = createDirector(player, def, { clips, x: 0 }); dir.start();
//   dir.fire('sit'); const F = dir.update(1 / 30);   // F: the player's frame plus the director's own events
function createDirector(player, def, opts) {
  const o = Object.assign({ x: 0, clips: player.clips }, opts || {});
  const clips = o.clips, rng = (o.mulberry32 || mulberry32)(def.seed >>> 0);
  const D = { state: null, entering: null, pending: null, route: null, target: null, time: 0, inState: 0, started: false, finished: false, seen: {}, log: [] };
  const S = n => def.states[n];
  const clipOf = n => S(n) && S(n).clip ? clips[S(n).clip] : null;
  const instOf = n => { const c = clipOf(n); if (!c) return null; const tr = player.tracks()[c.layer.track] || []; return tr.filter(i => i.name === c.name).pop() || null; };
  const choose = list => { if (list.length < 2) return list[0]; const tot = list.reduce((s, t) => s + t.weight, 0); let r = rng() * tot; for (const t of list) { r -= t.weight; if (r < 0) return t; } return list[list.length - 1]; };
  const emit = (events, name, data) => { const e = { t: D.time, name, source: 'director', ...data }; events.push(e); D.log.push(e); if (D.log.length > 200) D.log.shift(); };
  const usesSeat = c => c && Object.values(c.ik).some(s => s.space === 'seat');
  function enter(name, events, how) {
    const from = D.state;
    D.state = name; D.inState = 0; D.started = !S(name).clip; D.finished = false; D.seen = {};
    emit(events, 'state', { from, to: name, how });
  }
  function start() {
    const s = S(def.initial);
    D.events0 = [];
    if (s.locomotion === 'walk') player.startWalking(o.x); else player.startStanding(o.x);
    enter(def.initial, D.events0, 'initial');
    if (s.clip) { player.play(s.clip); D.entering = { to: def.initial, wait: 'clip' }; }
  }
  // Does the player wait for a foot plant by itself on the way to this state?
  const stopsItself = n => S(n).locomotion === 'stand' || (S(n).clip && clips[S(n).clip].entry.locomotion === 'stand');
  function begin(t, events) {
    const cur = S(D.state), curClip = clipOf(D.state), T = S(t.to), tc = T.clip ? clips[T.clip] : null, held = curClip && cur.loop;
    D.pending = null;
    if (tc) {
      if (held && curClip.exit.next === tc.name && curClip.layer.track === tc.layer.track) player.release(curClip.layer.track);   // the player chains it itself
      else if (curClip && !held && curClip.exit.next === tc.name && D.state !== t.to && !D.finished) { /* the chain plays it at the clip's end */ }
      else {
        if (usesSeat(tc) && !cur.clip) player.setSeat(null);   // a new sit: the seat goes where the clip starts
        player.play(tc.name, { fade: t.crossfade === null ? tc.fade.in : t.crossfade });
      }
      enter(t.to, events, t.trigger || 'auto');
      D.entering = { to: t.to, wait: 'clip' };
    } else if (T.locomotion === 'walk') {
      if (held) player.release(curClip.layer.track);
      player.walk();
      enter(t.to, events, t.trigger || 'auto');
      D.entering = player.loco === 'walk' ? null : { to: t.to, wait: 'walking' };
    } else {
      if (held) player.release(curClip.layer.track);
      if (player.loco === 'walk' || player.loco === 'toWalk') player.stop();
      enter(t.to, events, t.trigger || 'auto');
      D.entering = player.loco === 'stand' && !player.busy() ? null : { to: t.to, wait: player.loco === 'stand' ? 'clipEnd' : 'stopped' };
    }
  }
  // Can a pending transition start now?
  function ready(p) {
    const t = p.t, curClip = clipOf(D.state);
    if (t.footPlant && player.loco === 'walk' && !stopsItself(t.to) && !p.plant) return 'footPlant';
    if (t.canInterrupt === false && curClip) {
      if (S(D.state).loop) { if (!p.wrap) return 'loopEnd'; }
      else if (!D.finished) return 'end';
    }
    return null;
  }
  function fire(trigger, viaRoute) {
    if (!viaRoute) { D.route = null; D.target = null; }
    const list = def.transitions.filter(t => (t.from === D.state || t.from === '*') && t.trigger === trigger);
    if (!list.length) return null;
    const t = choose(list);
    D.pending = { t, plant: false, wrap: false, since: D.time };
    return t.to;
  }
  function travel(target) {
    const r = statesRoute(def, D.state, target);
    if (!r) return false;
    D.route = r; D.target = target;
    return true;
  }
  // Automatic transitions out of the current state, when their time has come
  function autos(near) {
    const list = def.transitions.filter(t => t.from === D.state && !t.trigger);
    const timed = list.filter(t => t.after !== null && D.inState >= t.after);
    if (timed.length) { const first = Math.min(...timed.map(t => t.after)); return timed.filter(t => t.after === first); }
    const onEnd = list.filter(t => t.after === null);
    if (!onEnd.length || S(D.state).loop) return [];
    return onEnd.filter(t => near(t));
  }
  function update(dt) {
    const events = D.events0 || []; D.events0 = null;
    D.time += dt; D.inState += dt;
    // A route (travel) fires its next trigger when it is at that state
    if (D.route && !D.pending && !D.entering) {
      if (D.state === D.target) { D.route = null; D.target = null; }
      else if (D.route.length && (D.route[0].from === D.state || D.route[0].from === '*')) {
        const t = D.route[0];
        if (t.trigger) { D.route.shift(); D.pending = { t, plant: false, wrap: false, since: D.time }; }
      } else { const r = statesRoute(def, D.state, D.target); D.route = r && r.length ? r : null; if (!D.route) D.target = null; }
    }
    // Automatic transitions
    if (!D.pending && D.started) {
      const c = clipOf(D.state), inst = instOf(D.state);
      const near = t => {
        if (!c) return false;
        const tc = clipOf(t.to);
        if (tc && c.exit.next === tc.name) return false;            // the player's own chain: followed below
        if (!tc) return D.finished;                                   // to the walk or the stand: when the clip has ended
        const x = t.crossfade === null ? tc.fade.in : t.crossfade;
        return D.finished || (inst && !inst.held && inst.t >= c.duration - x - 1e-9);
      };
      let list = autos(near);
      if (D.route && D.route.length && !D.route[0].trigger && list.includes(D.route[0])) { list = [D.route[0]]; D.route.shift(); }
      if (list.length) D.pending = { t: choose(list), plant: false, wrap: false, since: D.time };
    }
    if (D.pending) {
      const why = ready(D.pending);
      D.pending.waiting = why;
      if (!why) begin(D.pending.t, events);
    }
    const F = player.update(dt);
    // Follow the player: starts, ends, chains, plants, loop wraps
    const cur = clipOf(D.state);
    for (const e of F.events) {
      if (e.name === 'footPlant' && D.pending) D.pending.plant = true;
      if (e.name === 'loopStart' && cur && e.source === cur.name && D.pending) D.pending.wrap = true;
      if (e.name === 'clipStart' && cur && e.source === cur.name) { D.started = true; if (D.entering && D.entering.to === D.state) D.entering = null; }
      if (e.name === 'clipEnd' && cur && e.source === cur.name) D.finished = true;
      if (e.name === 'clipStart' && cur && e.source !== cur.name && cur.exit.next === e.source) {
        D.finished = true;
        // The chain went on: the automatic transition to the state that plays it
        const t = def.transitions.find(x => x.from === D.state && !x.trigger && S(x.to).clip === e.source) || null;
        const n = t ? t.to : Object.keys(def.states).find(m => S(m).clip === e.source);
        if (n) { if (D.route && D.route.length && D.route[0] === t) D.route.shift(); enter(n, events, 'chain'); D.started = true; D.entering = null; }
      }
      if (e.name === 'stopped' && D.entering && D.entering.wait === 'stopped') D.entering = null;
      if (e.name === 'walking' && D.entering && D.entering.wait === 'walking') D.entering = null;
    }
    if (D.entering && D.entering.wait === 'clipEnd' && !player.busy()) D.entering = null;
    // A clip state that ended with nowhere to go returns to the stand
    if (cur && D.finished && !D.pending && !player.busy() && D.state && clipOf(D.state) === cur) {
      const stand = Object.keys(def.states).find(n => S(n).locomotion === 'stand');
      if (stand && !def.transitions.some(t => t.from === D.state && !t.trigger)) enter(stand, events, 'return');
    }
    return { ...F, events: [...F.events, ...events] };
  }
  return {
    start, fire, travel, update,
    get state() { return D.state; }, get pending() { return D.pending ? { to: D.pending.t.to, trigger: D.pending.t.trigger, waiting: D.pending.waiting || null } : null; },
    get entering() { return D.entering; }, get route() { return D.route ? D.route.map(t => t.to) : null; }, get target() { return D.target; },
    get time() { return D.time; }, get inState() { return D.inState; }, get log() { return D.log; },
    // Triggers that do something from the current state
    available: () => [...new Set(def.transitions.filter(t => (t.from === D.state || t.from === '*') && t.trigger).map(t => t.trigger))],
    player,
  };
}

// ======================================================================================================================
// In the editor: the 状态机 mode. The picture (the app's watercolor backdrop, the figure walking across and re-entering), the
// graph of states and transitions, and the side panel (triggers, the selected state or transition, files)
// ======================================================================================================================
function createStatesMode(E, opts) {
  const ui = E.ui, FPS = E.FPS;
  let def = null, raw = null, error = null, dir = null, scene = null, sel = null, connectFrom = null, slope = 5;
  // The table being edited: the saved one, else the shipped clips/states.json
  function load(src, quiet) {
    const s = typeof src === 'string' ? JSON.parse(src) : JSON.parse(JSON.stringify(src));
    try { def = parseStates(s, validClips()); raw = statesData(s); error = null; }
    catch (e) { def = parseStates(s); raw = statesData(s); error = e.message; if (!quiet) E.toast('状态机有问题，看右边的「检查」'); }
    sel = null; connectFrom = null;
    if (E.ui.mode === 'states') restart();
    E.autosave(); draw(); panelRefresh();
  }
  const validClips = () => { const out = {}; for (const [n, c] of Object.entries(E.lib)) if (!E.clipError(c)) out[n] = c; return out; };
  const fallback = () => ({ format: STATES_FORMAT, version: STATES_VERSION, seed: 1, initial: 'walk', triggers: { stop: { title: '停下' }, go: { title: '走' } },
    states: { walk: { title: '走路', locomotion: 'walk', at: [120, 200] }, stand: { title: '站着', locomotion: 'stand', at: [380, 200] } },
    transitions: [{ from: 'walk', to: 'stand', trigger: 'stop', footPlant: true }, { from: 'stand', to: 'walk', trigger: 'go' }] });
  const shipped = opts.states || fallback();
  // Re-check against the clips as they are now (clips edited in the editor)
  function recheck() { try { def = parseStates(raw, validClips()); error = null; } catch (e) { error = e.message; } }
  // An edit to the table: change raw (the file's shape), re-parse, save
  function change(fn) { fn(raw); try { def = parseStates(raw, validClips()); error = null; } catch (e) { error = e.message; try { def = parseStates(raw); } catch (e2) { /* keep the last good one */ } } E.autosave(); draw(); panelRefresh(); }

  // ---------- The picture ----------
  function buildPic() {
    const pic = opts.pic; pic.replaceChildren();
    pic.className = 'pic wide wash';
    const bg = h('canvas'), gc = h('canvas'), rim = h('div', { class: 'rim' });
    pic.append(bg, gc, rim);
    pic.style.setProperty('--edge-mask', `url(${E.BACK.tourEdge})`); pic.style.setProperty('--rim-mask', `url(${E.BACK.tourRim})`);
    const img = {};
    for (const k of ['sky', 'hill', 'sun']) { img[k] = new Image(); img[k].src = E.BACK[k]; img[k].onload = () => { if (scene) scene.dirty = true; }; }
    return { pic, bg, gc, img };
  }
  const S0 = d => d.states[d.initial] && d.states[d.initial].locomotion;
  function restart() {
    recheck();
    const clips = validClips();
    const player = createActionPlayer(E.previewArt || E.ART, E.WALKS, { slope, seed: 7, clips });   // the body picked in the header
    let d = def;
    try { d = parseStates(raw, clips); } catch (e) { /* run the last good table */ }
    const P = buildPic();
    scene = { ...P, player, fig: createFigureGL(P.gc, E.previewArt || E.ART, player.rig.meshes, { preserve: true }), camX: 0, dirty: true, cw: 0, ch: 0, F: null, seatKey: '' };
    resize();
    const L0 = layout(), startX = S0(d) === 'walk' ? -(L0.w / 2 / L0.s + 0.6) : 0;   // a walk comes in from the left edge
    dir = createDirector(player, d, { clips: player.clips, x: startX });
    dir.start();
    scene.F = dir.update(1 / 240);
    resize(); render();
  }
  function layout() {
    const r = scene.pic.getBoundingClientRect(), w = r.width || 640, hh = r.height || 340;
    return { w, h: hh, s: 0.6 * hh / scene.player.rig.consts.FIG_H, y0: 0.84 * hh, tan: Math.tan(slope * Math.PI / 180) };
  }
  function resize() {
    const wrap = opts.pic.parentElement && opts.pic.parentElement.parentElement;
    if (!wrap || !scene) return;
    const W = wrap.clientWidth - 24, H = wrap.clientHeight - 56;
    const holder = opts.pic.parentElement;
    holder.style.width = `${Math.max(200, Math.min(W, H * 386 / 204))}px`;
    scene.dirty = true; render();
  }
  function drawBackdrop(L, dpr) {
    const c = scene.bg.getContext('2d'), { w, h: hh } = L, img = scene.img;
    c.setTransform(dpr, 0, 0, dpr, 0, 0); c.clearRect(0, 0, w, hh);
    const ox = w / 2, yAt = x => L.y0 - (x - ox) * L.tan;
    const cover = im => { if (!im.complete || !im.naturalWidth) return; const k = Math.max(w / im.naturalWidth, hh / im.naturalHeight); c.drawImage(im, (w - im.naturalWidth * k) / 2, (hh - im.naturalHeight * k) / 2, im.naturalWidth * k, im.naturalHeight * k); };
    cover(img.sky);
    const sw = 0.2 * w * 2.8 / 1.9; if (img.sun.complete && img.sun.naturalWidth) c.drawImage(img.sun, 0.84 * w - sw / 2, 0.2 * hh - sw / 2, sw, sw);
    c.save(); c.beginPath(); c.moveTo(-2, yAt(-2)); c.lineTo(w + 2, yAt(w + 2)); c.lineTo(w + 2, hh + 2); c.lineTo(-2, hh + 2); c.closePath(); c.clip(); cover(img.hill); c.restore();
    const seat = scene.player.seat;
    if (seat) drawStone(c, L, { ...seat, x: seat.x - scene.camX }, ox);
    c.strokeStyle = 'rgba(58,44,38,0.9)'; c.lineWidth = 1.6; c.lineCap = 'round';
    c.beginPath(); c.moveTo(-2, yAt(-2)); c.lineTo(w + 2, yAt(w + 2)); c.stroke();
  }
  const REACH = 1.6;
  function render() {
    if (!scene || !scene.F) return;
    const dpr = Math.min(2, window.devicePixelRatio || 1), r = scene.pic.getBoundingClientRect();
    const w2 = Math.max(1, Math.round(r.width * dpr)), h2 = Math.max(1, Math.round(r.height * dpr));
    if (w2 !== scene.cw || h2 !== scene.ch) { for (const c of [scene.bg, scene.gc]) { c.width = w2; c.height = h2; } scene.cw = w2; scene.ch = h2; scene.dirty = true; }
    const L = layout(), half = L.w / 2 / L.s + REACH, J = scene.F.J, player = scene.player;
    // The figure walks off the right edge and comes back in from the left (the camera jumps while it is out of sight); once it
    // stops, the camera eases until it stands well inside the picture
    if (J.hip.x - scene.camX > half) { scene.camX += 2 * half; scene.dirty = true; }
    else if (player.loco !== 'walk') {
      const keep = 0.32 * L.w / L.s, off = J.hip.x - scene.camX, want = off > keep ? off - keep : off < -keep ? off + keep : 0;
      if (Math.abs(want) > 1e-3) { scene.camX += want * 0.12; scene.dirty = true; }
    }
    const seatKey = JSON.stringify(player.seat);
    if (seatKey !== scene.seatKey) { scene.seatKey = seatKey; scene.dirty = true; }
    if (scene.dirty) { drawBackdrop(L, dpr); scene.dirty = false; }
    const B = player.rig.pose(J, scene.F.deform), order = scene.F.order ? scene.fig.orderFor(scene.F.order) : null;
    const ox = L.w / 2 - scene.camX * L.s, oy = L.y0 + player.rig.groundY(scene.camX) * L.s;
    scene.fig.draw(L.s * dpr, ox * dpr, oy * dpr, 0, null, { swaps: scene.F.swaps, order, bones: B });
    caption();
  }
  function advance(dt) {
    if (!scene) return;
    while (dt > 1 / 30 + 1e-9) { scene.F = dir.update(1 / 30); dt -= 1 / 30; }
    scene.F = dir.update(dt);
    if (scene.F.events.some(e => e.source === 'director')) { draw(); panelRefresh(true); }
    render(); draw();
  }
  const title = n => (def.states[n] && def.states[n].title) || n;
  const trigTitle = n => (def.triggers[n] && def.triggers[n].title) || n;
  const WAIT = { footPlant: '等落脚', end: '等这个动作做完', loopEnd: '等这一圈循环做完', clip: '开始中', walking: '起步中', stopped: '停下中', clipEnd: '淡出中' };
  function caption() {
    if (!dir) return;
    const p = dir.pending, en = dir.entering, tr = scene.player.tracks();
    const parts = [h('b', {}, title(dir.state))];
    if (en) parts.push(` · ${WAIT[en.wait] || ''}`);
    if (p) parts.push(` · 接下来「${title(p.to)}」${p.waiting ? `（${WAIT[p.waiting]}）` : ''}`);
    if (dir.target) parts.push(` · 正走向「${title(dir.target)}」`);
    const stack = Object.entries(tr).filter(([, l]) => l.length).map(([k, l]) => `${k === 'body' ? '身体' : '手势'}：${l.map(i => `${(E.lib[i.name] && E.lib[i.name].title) || i.name} ${Math.round(i.w * 100)}%`).join(' → ')}`);
    opts.cap.replaceChildren('现在：', ...parts, h('br'), h('span', {}, stack.length ? stack.join('　') : scene.player.loco === 'walk' ? '只是走路' : scene.player.loco === 'stand' ? '只是站着' : '走停之间'));
  }
  function fireTrigger(n) {
    if (!dir) return;
    const to = dir.fire(n);
    if (!to) E.toast(`「${trigTitle(n)}」在「${title(dir.state)}」这里没有用`);
    draw(); panelRefresh(true);
  }
  function travelTo(n) {
    if (!dir) return;
    if (dir.state === n) return;
    if (!dir.travel(n)) { E.toast(`从「${title(dir.state)}」走不到「${title(n)}」`); return; }
    E.toast(`走向「${title(n)}」：${dir.route.map(title).join(' → ')}`);
    draw();
  }

  // ---------- The graph ----------
  const cv = opts.graph, gx = cv.getContext('2d');
  let gw = 0, gh = 0, nodesXY = {}, edgesXY = [], dragNode = null, lastTapG = { t: 0, n: null };
  const NW = E.COARSE ? 124 : 112, NH = E.COARSE ? 52 : 44;
  function sizeGraph() { const dpr = E.dpr; gw = cv.clientWidth; gh = cv.clientHeight; cv.width = Math.max(1, Math.round(gw * dpr)); cv.height = Math.max(1, Math.round(gh * dpr)); draw(); }
  function place() {
    const names = Object.keys(raw.states), pts = names.map((n, i) => raw.states[n].at || [120 + 220 * (i % 4), 80 + 140 * Math.floor(i / 4)]);
    const xs = pts.map(p => p[0]), ys = pts.map(p => p[1]);
    const x0 = Math.min(...xs), x1 = Math.max(...xs), y0 = Math.min(...ys), y1 = Math.max(...ys);
    const pad = { x: NW / 2 + 16, y: NH / 2 + 22 };
    const k = Math.min((gw - 2 * pad.x) / Math.max(1, x1 - x0), (gh - 2 * pad.y) / Math.max(1, y1 - y0), 1.4);
    const ox = (gw - (x1 - x0) * k) / 2 - x0 * k, oy = (gh - (y1 - y0) * k) / 2 - y0 * k;
    nodesXY = {};
    names.forEach((n, i) => { nodesXY[n] = { x: ox + pts[i][0] * k, y: oy + pts[i][1] * k }; });
    return { k, ox, oy };
  }
  let placing = null;
  const has = v => v !== undefined && v !== null;
  function edgeLabel(t) {
    let s = t.trigger ? trigTitle(t.trigger) : has(t.after) ? `${t.after}秒后` : '做完';
    if (has(t.weight) && t.weight !== 1) s += ` ×${t.weight}`;
    if (t.footPlant) s += ' ·落脚';
    if (t.canInterrupt === false) s += ' ·等做完';
    if (has(t.crossfade)) s += ` ·${t.crossfade}s`;
    return s;
  }
  function draw(keepPlace) {
    if (cv.offsetParent === null || !gw) return;
    const dpr = E.dpr;
    if (!keepPlace || !placing) placing = place();
    gx.setTransform(dpr, 0, 0, dpr, 0, 0); gx.clearRect(0, 0, gw, gh);
    gx.fillStyle = css('--sheet'); gx.fillRect(0, 0, gw, gh);
    const cur = dir && dir.state, pend = dir && dir.pending, avail = new Set(dir ? dir.available() : []), route = new Set(dir && dir.route ? dir.route : []);
    edgesXY = [];
    // Edges: curved when two states are joined both ways or more than once
    const pairCount = {};
    raw.transitions.forEach((t, i) => {
      const froms = t.from === '*' ? [] : [t.from];
      for (const f of froms) {
        const a = nodesXY[f], b = nodesXY[t.to]; if (!a || !b) continue;
        const key = [f, t.to].sort().join('|'), nth = pairCount[key] = (pairCount[key] || 0) + 1;
        const both = raw.transitions.some(u => u.from === t.to && u.to === f);
        const bend = (f === t.to ? 0 : (both ? 26 : 0) + (nth - 1) * 22) * (f < t.to ? 1 : -1);
        const isSel = sel && sel.kind === 'edge' && sel.i === i, live = pend && pend.to === t.to && cur === f, ok = f === cur && t.trigger && avail.has(t.trigger);
        const col = isSel ? css('--accent') : live ? css('--accent') : ok ? css('--ok') : css('--ink-3');
        let mid;
        gx.strokeStyle = col; gx.fillStyle = col; gx.lineWidth = isSel || live ? 2.4 : ok ? 1.8 : 1.2;
        if (live) gx.setLineDash([6, 4]);
        if (f === t.to) {   // a loop on the state itself
          const cx2 = a.x, cy2 = a.y - NH / 2 - 14;
          gx.beginPath(); gx.arc(cx2, cy2, 14, Math.PI * 0.75, Math.PI * 2.25); gx.stroke();
          mid = { x: cx2, y: cy2 - 18 };
        } else {
          const dx = b.x - a.x, dy = b.y - a.y, L = Math.hypot(dx, dy) || 1, nx = -dy / L, ny = dx / L;
          const c = { x: (a.x + b.x) / 2 + nx * bend, y: (a.y + b.y) / 2 + ny * bend };
          const clipTo = (p, q) => { const ex = q.x - p.x, ey = q.y - p.y, s = Math.min(NW / 2 / Math.abs(ex || 1e-9), NH / 2 / Math.abs(ey || 1e-9), 1); return { x: p.x + ex * s, y: p.y + ey * s }; };
          const p0 = clipTo(a, c), p1 = clipTo(b, c);
          gx.beginPath(); gx.moveTo(p0.x, p0.y); gx.quadraticCurveTo(c.x, c.y, p1.x, p1.y); gx.stroke();
          const ang = Math.atan2(p1.y - c.y, p1.x - c.x);
          gx.setLineDash([]);
          gx.beginPath(); gx.moveTo(p1.x, p1.y); gx.lineTo(p1.x - 10 * Math.cos(ang - 0.4), p1.y - 10 * Math.sin(ang - 0.4)); gx.lineTo(p1.x - 10 * Math.cos(ang + 0.4), p1.y - 10 * Math.sin(ang + 0.4)); gx.closePath(); gx.fill();
          mid = { x: 0.25 * p0.x + 0.5 * c.x + 0.25 * p1.x, y: 0.25 * p0.y + 0.5 * c.y + 0.25 * p1.y };
        }
        gx.setLineDash([]);
        const lab = edgeLabel(t);
        gx.font = `${E.COARSE ? 12.5 : 11.5}px ${css('--f')}`;
        const tw = gx.measureText(lab).width + 10;
        gx.fillStyle = css('--sheet'); gx.globalAlpha = 0.92; gx.fillRect(mid.x - tw / 2, mid.y - 9, tw, 18); gx.globalAlpha = 1;
        gx.fillStyle = col; gx.fillText(lab, mid.x - tw / 2 + 5, mid.y + 4);
        edgesXY.push({ i, x: mid.x, y: mid.y, w: tw, h: 18 });
      }
    });
    // Transitions from any state: listed along the bottom
    const anyT = raw.transitions.map((t, i) => [t, i]).filter(([t]) => t.from === '*');
    anyT.forEach(([t, i], j) => { const lab = `任何状态 → ${title(t.to)}：${edgeLabel(t)}`; gx.fillStyle = sel && sel.kind === 'edge' && sel.i === i ? css('--accent') : css('--ink-2'); gx.fillText(lab, 10, gh - 10 - j * 16); edgesXY.push({ i, x: 10 + gx.measureText(lab).width / 2, y: gh - 14 - j * 16, w: gx.measureText(lab).width, h: 16 }); });
    // Nodes
    for (const [n, p] of Object.entries(nodesXY)) {
      const s = raw.states[n], isCur = n === cur, isSel = sel && sel.kind === 'node' && sel.n === n, onRoute = route.has(n) || (dir && dir.target === n);
      const x = p.x - NW / 2, y = p.y - NH / 2;
      gx.beginPath(); gx.roundRect ? gx.roundRect(x, y, NW, NH, 12) : gx.rect(x, y, NW, NH);
      gx.fillStyle = isCur ? css('--accent') : css('--paper'); gx.fill();
      gx.lineWidth = isSel ? 3 : onRoute ? 2.2 : 1.2; gx.strokeStyle = isSel ? css('--pen') : onRoute ? css('--accent') : connectFrom === n ? css('--ok') : css('--rule');
      if (connectFrom === n) gx.setLineDash([5, 3]);
      gx.stroke(); gx.setLineDash([]);
      gx.fillStyle = isCur ? '#fff' : css('--ink'); gx.font = `600 ${E.COARSE ? 14 : 13}px ${css('--f')}`;
      const tt = s.title || n; gx.fillText(tt, p.x - gx.measureText(tt).width / 2, p.y - 2);
      gx.font = `${E.COARSE ? 11.5 : 10.5}px ${css('--f')}`; gx.fillStyle = isCur ? 'rgba(255,255,255,0.85)' : css('--ink-3');
      const sub = s.clip ? `${s.clip}${def.states[n] && def.states[n].loop ? ' · 循环' : ''}` : s.locomotion === 'walk' ? '走路（程序）' : '站着（程序）';
      gx.fillText(sub, p.x - gx.measureText(sub).width / 2, p.y + 13);
      if (n === raw.initial) { gx.fillStyle = css('--ok'); gx.beginPath(); gx.arc(x + 9, y + 9, 4, 0, Math.PI * 2); gx.fill(); }
    }
    opts.hint.textContent = connectFrom ? `连线：点另一个状态，从「${title(connectFrom)}」连过去（点空白处取消）` : '点状态或连线看设置 · 拖动状态挪位置 · 双击状态：走到那里 · 长按：更多';
  }
  const nodeAt = p => Object.keys(nodesXY).find(n => Math.abs(nodesXY[n].x - p.x) < NW / 2 && Math.abs(nodesXY[n].y - p.y) < NH / 2) || null;
  const edgeAt = p => { const e = edgesXY.find(q => Math.abs(q.x - p.x) < q.w / 2 + 4 && Math.abs(q.y - p.y) < q.h / 2 + 6); return e ? e.i : null; };
  attachGestures(cv, {
    down(p) {
      const n = nodeAt(p);
      if (connectFrom) {
        if (n) { const from = connectFrom; connectFrom = null; change(r => { r.transitions.push({ from, to: n }); }); sel = { kind: 'edge', i: raw.transitions.length - 1 }; panelRefresh(); draw(); }
        else { connectFrom = null; draw(); }
        dragNode = null; return;
      }
      if (n) {
        const now = performance.now(), dbl = lastTapG.n === n && now - lastTapG.t < 380;
        lastTapG = { t: now, n };
        if (dbl) { travelTo(n); dragNode = null; return; }
        sel = { kind: 'node', n }; dragNode = { n, p0: p, at0: (raw.states[n].at || [0, 0]).slice(), moved: false };
        draw(); panelRefresh(); return;
      }
      const e = edgeAt(p);
      sel = e !== null ? { kind: 'edge', i: e } : null;
      dragNode = null; draw(); panelRefresh();
    },
    move(p) {
      if (!dragNode || !placing) return;
      const k = placing.k;
      raw.states[dragNode.n].at = [Math.round(dragNode.at0[0] + (p.x - dragNode.p0.x) / k), Math.round(dragNode.at0[1] + (p.y - dragNode.p0.y) / k)];
      dragNode.moved = true;
      nodesXY[dragNode.n] = { x: p.x, y: p.y }; draw(true);
    },
    up() { if (dragNode && dragNode.moved) change(() => {}); dragNode = null; },
    cancel() { dragNode = null; draw(); },
    longPress(p) {
      const n = nodeAt(p), e = n ? null : edgeAt(p), at = clientOf(cv, p);
      if (n) {
        sel = { kind: 'node', n }; draw(); panelRefresh();
        showMenu(at.x, at.y, [
          { label: '走到这里（预览）', run: () => travelTo(n) },
          { label: '从这里连线到…', run: () => { connectFrom = n; draw(); } },
          { label: '设为开始状态', run: () => change(r => { r.initial = n; }) },
          { label: '删除这个状态', danger: true, disabled: n === raw.initial, run: () => removeState(n) },
        ], title(n));
      } else if (e !== null) {
        sel = { kind: 'edge', i: e }; draw(); panelRefresh();
        const t = raw.transitions[e];
        showMenu(at.x, at.y, [
          { label: '反方向再连一条', disabled: t.from === '*', run: () => change(r => { r.transitions.push({ from: t.to, to: t.from }); }) },
          { label: '删除这条连线', danger: true, run: () => { change(r => { r.transitions.splice(e, 1); }); sel = null; panelRefresh(); } },
        ], `${t.from === '*' ? '任何状态' : title(t.from)} → ${title(t.to)}`);
      } else {
        showMenu(at.x, at.y, [
          ...Object.keys(E.lib).filter(c => !E.clipError(E.lib[c])).map(c => ({ label: `加状态：${E.lib[c].title || c}`, run: () => addState(c) })),
          '-', { label: '从头再来', run: restart },
        ], '状态机');
      }
    },
  });
  function addState(clipName) {
    let n = clipName, i = 2; while (raw.states[n]) n = `${clipName}_${i++}`;
    const c = E.lib[clipName];
    change(r => { r.states[n] = { title: c.title || clipName, clip: clipName, at: [Math.round(100 + Math.random() * 700), Math.round(60 + Math.random() * 300)] }; });
    sel = { kind: 'node', n }; panelRefresh(); draw();
  }
  function removeState(n) {
    change(r => { delete r.states[n]; r.transitions = r.transitions.filter(t => t.from !== n && t.to !== n); });
    sel = null; panelRefresh();
  }

  // ---------- The side panel ----------
  let panelEl = null, lastPanel = 0;
  function panelRefresh(light) {
    if (!panelEl || E.ui.mode !== 'states') return;
    if (light) { const now = performance.now(); if (now - lastPanel < 120) return; lastPanel = now; refreshTriggers(); return; }
    panel(panelEl);
  }
  let trigBox = null;
  function refreshTriggers() {
    if (!trigBox) return;
    const avail = new Set(dir ? dir.available() : []);
    trigBox.querySelectorAll('button').forEach(b => { const on = avail.has(b.dataset.trigger); b.classList.toggle('live', on); b.title = on ? '现在按下会接到下一个动作' : `在「${title(dir && dir.state)}」时没有用`; });
  }
  function panel(P) {
    panelEl = P; P.replaceChildren();
    P.append(h('h3', {}, '触发（App 以后会发的信号）'));
    trigBox = h('div', { class: 'trig' }, Object.entries(raw.triggers).map(([n, t]) => h('button', { type: 'button', 'data-trigger': n, onclick: () => fireTrigger(n) }, t.title || n)));
    P.append(trigBox); refreshTriggers();
    P.append(h('p', { class: 'hint' }, '绿色的按钮现在有用。什么时候发这些信号（比如专注结束、坐久了）还没定，现在是占位，等 Roger 决定。双击图里的状态：小人会自己按最近的路线走过去。'));
    const sl = h('select', {}, [0, 5, 11].map(v => h('option', { value: v, selected: v === slope }, `坡度 ${v}°`)));
    sl.addEventListener('change', () => { slope = +sl.value; restart(); });
    P.append(h('div', { class: 'row' }, h('button', { type: 'button', onclick: restart }, '从头再来'), sl));
    // The selected state or transition
    if (sel && sel.kind === 'node' && raw.states[sel.n]) panelState(P, sel.n);
    else if (sel && sel.kind === 'edge' && raw.transitions[sel.i]) panelEdge(P, sel.i);
    else P.append(h('h3', {}, '设置'), h('p', { class: 'hint' }, '在下面的图里点一个状态或一条连线。长按空白处加状态；长按状态「从这里连线到…」。'));
    // Triggers
    P.append(h('h3', {}, '触发的名字'));
    for (const [n, t] of Object.entries(raw.triggers)) {
      const ti = h('input', { type: 'text', value: t.title || '', style: 'width:110px' });
      ti.addEventListener('change', () => change(r => { r.triggers[n].title = ti.value; }));
      P.append(h('div', { class: 'row' }, h('code', {}, n), ti, h('button', { type: 'button', title: '删除这个触发（和用它的连线上的触发）', onclick: () => change(r => { delete r.triggers[n]; for (const x of r.transitions) if (x.trigger === n) delete x.trigger; }) }, '×')));
    }
    const nn = h('input', { type: 'text', placeholder: 'wave', style: 'width:90px' }), nt = h('input', { type: 'text', placeholder: '挥手', style: 'width:90px' });
    P.append(h('div', { class: 'row' }, nn, nt, h('button', { type: 'button', onclick: () => { const n = nn.value.trim(); if (!STATE_NAME.test(n) || raw.triggers[n]) { E.toast('名字用小写英文和下划线，不能重复'); return; } change(r => { r.triggers[n] = { title: nt.value.trim() || n }; }); } }, '加触发')));
    // Problems
    P.append(h('h3', {}, '检查'));
    const probs = problems();
    P.append(probs.length ? h('div', { class: 'issues' }, probs.map(p => h('div', { class: `issue ${p.level}` }, h('div', { class: 't' }, p.text)))) : h('p', { class: 'hint' }, '没发现问题。'));
    // Files
    P.append(h('h3', {}, '文件'));
    P.append(h('div', { class: 'row' }, h('button', { type: 'button', onclick: exportFile }, '导出 states.json'), h('button', { type: 'button', onclick: async () => { try { await navigator.clipboard.writeText(json()); E.toast('JSON 已复制'); } catch (e) { E.toast('复制不了，请用「导出」'); } } }, '复制 JSON'),
      h('button', { type: 'button', onclick: () => document.getElementById('fileIn').click() }, '打开'),
      h('button', { type: 'button', onclick: () => { load(shipped); E.toast('已恢复成仓库里的 states.json'); } }, '恢复默认')));
    P.append(h('p', { class: 'hint' }, '导出的 states.json 放进 examples/character-parts-lab/clips/，格式写在 clips/FORMAT.md 的附录「State machine」里。改动也会自动存在这台设备上。'));
  }
  function panelState(P, n) {
    const s = raw.states[n], field = (label, el) => h('div', { class: 'row' }, h('label', {}, label), el);
    P.append(h('h3', {}, `状态「${s.title || n}」`));
    const ti = h('input', { type: 'text', value: s.title || '' }); ti.addEventListener('change', () => change(r => { r.states[n].title = ti.value; }));
    P.append(field('名字', h('code', {}, n)), field('标题', ti));
    const kinds = [['walk', '走路'], ['stand', '站着'], ...Object.keys(E.lib).map(c => [`clip:${c}`, `片段：${E.lib[c].title || c}`])];
    const cur = s.clip ? `clip:${s.clip}` : s.locomotion;
    const ks = h('select', {}, kinds.map(([v, l]) => h('option', { value: v, selected: v === cur }, l)));
    ks.addEventListener('change', () => change(r => { const x = r.states[n]; delete x.clip; delete x.locomotion; delete x.loop; if (ks.value.startsWith('clip:')) x.clip = ks.value.slice(5); else x.locomotion = ks.value; }));
    P.append(field('做什么', ks));
    const c = s.clip && E.lib[s.clip];
    if (c && c.loop) P.append(h('p', { class: 'hint' }, '这个片段会循环：留在这个状态时一直重复，直到有触发或「N 秒后」把它带走。'));
    P.append(h('div', { class: 'row' }, h('button', { type: 'button', onclick: () => travelTo(n) }, '走到这里'), h('button', { type: 'button', onclick: () => { connectFrom = n; draw(); } }, '从这里连线'),
      h('button', { type: 'button', disabled: raw.initial === n, onclick: () => change(r => { r.initial = n; }) }, raw.initial === n ? '开始状态' : '设为开始'),
      h('button', { type: 'button', disabled: raw.initial === n, onclick: () => removeState(n) }, '删除')));
  }
  function panelEdge(P, i) {
    const t = raw.transitions[i], field = (label, el) => h('div', { class: 'row' }, h('label', {}, label), el);
    P.append(h('h3', {}, `连线：${t.from === '*' ? '任何状态' : title(t.from)} → ${title(t.to)}`));
    const how = h('select', {}, [['', '自动：做完后'], ['@after', '自动：过几秒后'], ...Object.entries(raw.triggers).map(([n, x]) => [n, `触发：${x.title || n}`])].map(([v, l]) => h('option', { value: v, selected: (t.trigger || (t.after !== undefined ? '@after' : '')) === v }, l)));
    how.addEventListener('change', () => change(r => { const x = r.transitions[i]; delete x.trigger; delete x.after; if (how.value === '@after') x.after = 5; else if (how.value) x.trigger = how.value; }));
    P.append(field('什么时候', how));
    if (t.after !== undefined) {
      const a = h('input', { type: 'number', step: 0.5, min: 0, value: t.after });
      a.addEventListener('change', () => change(r => { r.transitions[i].after = Math.max(0, +a.value || 0); }));
      P.append(field('几秒后', a));
    }
    const xf = h('input', { type: 'number', step: 0.05, min: 0, max: 2, value: t.crossfade === undefined ? '' : t.crossfade, placeholder: '片段自己的' });
    xf.addEventListener('change', () => change(r => { if (xf.value === '') delete r.transitions[i].crossfade; else r.transitions[i].crossfade = Math.max(0, +xf.value); }));
    P.append(field('交叉淡入（秒）', xf));
    const cb = (label, key, def0, hint) => { const e = h('input', { type: 'checkbox', checked: t[key] === undefined ? def0 : t[key] }); e.addEventListener('change', () => change(r => { if (e.checked === def0) delete r.transitions[i][key]; else r.transitions[i][key] = e.checked; })); return h('label', { title: hint, style: 'display:flex;gap:6px;align-items:center;color:var(--ink)' }, e, label); };
    P.append(cb('等落脚（走路时，在下一次脚落地时才开始）', 'footPlant', false, '停下和要先站好的片段本来就会等落脚'));
    P.append(cb('可以打断（不用等当前动作做完；仍然尊重片段里的「可以打断」事件）', 'canInterrupt', true, '关掉：等当前片段做完（循环的话，等这一圈做完）'));
    const wt = h('input', { type: 'number', step: 1, min: 0.1, value: t.weight === undefined ? 1 : t.weight });
    wt.addEventListener('change', () => change(r => { const v = +wt.value; if (!(v > 0) || v === 1) delete r.transitions[i].weight; else r.transitions[i].weight = v; }));
    P.append(field('权重', wt));
    P.append(h('p', { class: 'hint' }, '同一个状态、同一个触发有好几条连线时，按权重随机挑一条（比如「发呆」：挠头 ×2，伸懒腰 ×1）。随机数有固定的种子，每次预览都一样。'));
    P.append(h('button', { type: 'button', onclick: () => { change(r => { r.transitions.splice(i, 1); }); sel = null; panelRefresh(); } }, '删除这条连线'));
  }
  function problems() {
    const out = [];
    if (error) out.push({ level: 'error', text: `格式问题：${error.replace(/^states: /, '')}` });
    try {
      for (const w of statesWarnings(def, validClips())) {
        if (w.kind === 'unreachable') out.push({ level: 'warn', text: `「${title(w.state)}」从开始状态走不到` });
        if (w.kind === 'chain') out.push({ level: 'warn', text: `「${title(w.state)}」的片段做完会接「${w.next}」（片段的「接着放」），但没有自动连线到${w.nextState ? `「${title(w.nextState)}」` : '放它的状态'}` });
        if (w.kind === 'stuck') out.push({ level: 'warn', text: `「${title(w.state)}」会一直循环：没有触发或「几秒后」把它带走` });
        if (w.kind === 'unusedTrigger') out.push({ level: 'info', text: `触发「${trigTitle(w.trigger)}」没有连线用它` });
      }
    } catch (e) { /* the format error above says enough */ }
    return out;
  }
  const json = () => E.prettyJSON(statesData(raw));
  function exportFile() { if (error) { E.toast('状态机有格式问题，先看「检查」'); return; } E.download('states.json', json()); }
  try { load(opts.saved || shipped, true); } catch (e) { load(shipped, true); }
  return {
    enter() { opts.pic.parentElement.parentElement.hidden = false; restart(); requestAnimationFrame(() => { sizeGraph(); resize(); }); },
    exit() { opts.pic.parentElement.parentElement.hidden = true; scene = null; dir = null; },
    resize() { if (E.ui.mode === 'states') { sizeGraph(); resize(); } },
    advance, panel, load, json, exportFile, restart, fire: fireTrigger, travel: travelTo,
    saveData: () => raw,
    get director() { return dir; }, get def() { return def; }, get raw() { return raw; }, get error() { return error; },
    nodeXY: n => nodesXY[n], edgeXY: i => edgesXY.find(e => e.i === i), select: s => { sel = s; draw(); panelRefresh(); },
    problems, change, addState, removeState,
  };
}
if (typeof module !== 'undefined') module.exports = { parseStates, statesData, statesWarnings, statesRoute, createDirector, STATES_FORMAT, STATES_VERSION };
