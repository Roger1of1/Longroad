// Characters' contact images, browser side: tools/character_check.js loads this into Chromium after lab/rig.js and lab/figure-gl.js.
// Every body is drawn at the same scale (PSD px), so sizes compare; the reference figure is the light silhouette behind.
//   installCharacterPage(ARTS, WALKS, CLIPS, TITLES);   window.__chars.check(id, ref) -> PNG data URL
// check: the parts reassembled at rest with the pivots and the skeleton, and key poses; clipSheet: every clip, six frames each;
// poseSheet: every pose of clips/poses.json; walkSheet: each body's walk at eight phases; frame(ids, what, k): one frame of a
// side-by-side animation (what: 'walk' or a clip name) for the GIFs.
'use strict';
function installCharacterPage(ARTS, WALKS, CLIPS, TITLES) {
  const U = 240, PAPER = '#F8F4EA', BG = '#F2EBDA', INK = '#262C38', INK2 = '#5B6170', RULE = '#DED5BF', GROUND = 'rgba(58,44,38,0.8)';
  const parsed = {};
  for (const [k, v] of Object.entries(CLIPS)) parsed[k] = parseClip(v);
  const bodies = {};
  for (const [id, ART] of Object.entries(ARTS)) {
    const player = createActionPlayer(ART, WALKS, { clips: parsed, parts: 'v2', seed: 1 });
    const gc = document.createElement('canvas'); gc.width = 8; gc.height = 8;
    const fig = createFigureGL(gc, ART, player.rig.meshes, { preserve: true });
    const imgs = {};
    for (const [k, m] of Object.entries(ART.images || {})) { const im = new Image(); im.src = m.src; imgs[k] = im; }
    for (const [k, m] of Object.entries(ART.parts || {})) { const im = new Image(); im.src = m.src; imgs[k] = im; }
    const info = ART.character || {};
    bodies[id] = { id, ART, player, rig: player.rig, gc, fig, imgs, walk: info.walk || WALKS.chosen, style: info.style || {} };
  }
  const ready = () => Object.values(bodies).every(b => b.fig.ready() && Object.values(b.imgs).every(i => i.complete));
  const label = (g, text, x, y, o) => { o = o || {}; g.font = `${o.weight || 500} ${o.size || 13}px "WenQuanYi Zen Hei", sans-serif`; g.fillStyle = o.color || INK; g.textAlign = o.align || 'left'; g.fillText(text, x, y); };
  const title = id => `${TITLES[id] || id}${ARTS[id].character && ARTS[id].character.testOnly ? ' (TEST-ONLY)' : ''}`;

  // Draws a pose (J, swaps, order) of a body into the 2D context: the figure's ground point (world x0, 0) at screen (sx, sy)
  function drawPose(g, b, F, sx, sy, s, w, h, ghost) {
    if (b.gc.width !== w || b.gc.height !== h) { b.gc.width = w; b.gc.height = h; }
    const B = b.rig.pose(F.J, F.deform);
    b.fig.draw(s, sx - F.x0 * s, sy, ghost ? 2 : 0, ghost ? [0.55, 0.58, 0.66] : null, { swaps: F.swaps || {}, order: F.order ? b.fig.orderFor(F.order) : null, bones: B, alpha: ghost ? 0.28 : 1 });
    g.drawImage(b.gc, 0, 0);
  }
  function cellBack(g, x, y, w, h, gy, seat, s, sx, x0) {
    g.fillStyle = PAPER; g.fillRect(x, y, w, h);
    if (seat) {
      const xa = sx + (seat.x - seat.depth - x0) * s, xb = sx + (seat.x - x0) * s, top = gy - seat.height * s;
      g.fillStyle = 'rgba(140,130,118,0.5)'; g.fillRect(xa, top, xb - xa, gy - top);
    }
    g.strokeStyle = GROUND; g.lineWidth = 1.2; g.beginPath(); g.moveTo(x, gy); g.lineTo(x + w, gy); g.stroke();
  }
  // One cell: the bodies' poses (the first as the ghost when ghostFirst) over a backdrop; F: per body { J, swaps, order, x0, seat }
  function cell(g, x, y, w, h, list, s, ghostFirst) {
    const gy = y + h - 22, sx = x + w / 2;
    const main = list[list.length - 1];
    cellBack(g, x, y, w, h, gy, main.F.seat, s, sx, main.F.x0);
    g.save(); g.beginPath(); g.rect(x, y, w, h); g.clip();
    list.forEach(({ b, F }, k) => {
      const cv = document.createElement('canvas'); cv.width = w; cv.height = h;
      drawPose(cv.getContext('2d'), b, F, w / 2, h - 22, s, w, h, ghostFirst && k === 0 && list.length > 1);
      g.drawImage(cv, x, y);
    });
    g.restore();
  }

  // ---------- Playing a clip as the lints do: from the stand, a seated clip after the clips that lead to it ----------
  const nextsOf = c => Array.isArray(c.exit.next) ? c.exit.next.map(n => n.name) : c.exit.next ? [c.exit.next] : [];
  function headOf(n0) { let h = n0; for (let k = 0; k < 8 && parsed[h].entry.posture === 'seated'; k++) { const p = Object.keys(parsed).find(n => nextsOf(parsed[n]).includes(h)); if (!p) break; h = p; } return h; }
  // Frames of a clip on a body at the given clip times (nearest 1/240 s), each { J, swaps, order, x0 (the root), seat }
  function record(b, name, times) {
    const p = createActionPlayer(b.ART, WALKS, { clips: parsed, parts: 'v2', seed: 1 }), c = parsed[name];
    let head = headOf(name), over = null;
    if (parsed[head].entry.posture === 'seated') { over = Object.keys(parsed).find(n => n !== name && parsed[n].loop && parsed[n].entry.posture === 'seated' && parsed[n].exit.posture === 'seated'); if (over) head = headOf(over); }
    p.startStanding(0); p.play(head);
    const out = times.map(() => null);
    let started = false, lastT = -1, lastF = null;
    const snap = L => ({ J: JSON.parse(JSON.stringify(L.F.J)), swaps: L.F.swaps, order: L.F.order, x0: L.root, seat: L.seat, t: L.t });
    for (let i = 0; i < 240 * 40 && out.some(f => !f); i++) {
      const F = p.update(1 / 240);
      for (const e of F.events) if (e.name === 'loopStart') { if (over && e.source === over) { p.play(name); over = null; } else p.release(parsed[e.source].layer.track); }
      const inst = p.tracks()[c.layer.track].find(x => x.name === name);
      if (!inst) { if (started) break; continue; }
      started = true;
      if (inst.t < lastT - 1e-9) break;
      lastT = inst.t;
      const due = times.some((t, k) => !out[k] && inst.t >= t - 1e-9);
      lastF = { F, root: p.root, seat: p.seat, t: inst.t };
      if (due) { const f = snap(lastF); times.forEach((t, k) => { if (!out[k] && inst.t >= t - 1e-9) out[k] = f; }); }
    }
    // times the clip never reached (it faded out first, its clock slowed by a tempo): its last pose
    const end = lastF ? snap(lastF) : null;
    return out.map(f => f || end);
  }
  function still(b, name, t) {
    if (!name) { const o = b.player.evalStatic({ format: 'longroad-clip', version: 1, name: 'stand', duration: 1 }, 0); return { J: o.J, swaps: o.swaps, order: o.order, x0: 0, seat: null }; }
    const c = parsed[name], o = b.player.evalStatic(c, t);
    return { J: o.J, swaps: o.swaps, order: o.order, x0: 0, seat: b.player.retarget(c).stage.seat };
  }
  function walkFrames(b, n, warm) {
    const rig = createRig(b.ART, WALKS, { walk: b.walk, posture: 'walking', body: 0, spirit: b.style.spirit === undefined ? 1 : b.style.spirit, hairMesh: false });
    rig.setSlope(0); rig.reset();
    const T = rig.gaitInfo().T, out = [];
    rig.step(Math.round((warm || 2) * T * 240), 1 / 240);
    for (let k = 0; k < n; k++) {
      const J = rig.step(Math.max(1, Math.round(T / n * 240)), 1 / 240);
      out.push({ J: JSON.parse(JSON.stringify(J)), swaps: {}, order: null, x0: rig.getGait().hipX, seat: null });
    }
    return { frames: out, T };
  }

  // ---------- The contact image of one body ----------
  function check(id, ref) {
    const b = bodies[id], r = bodies[ref], A = b.ART, L = A.landmarks;
    const W = 1500, H = 900, cv = document.createElement('canvas'); cv.width = W; cv.height = H;
    const g = cv.getContext('2d');
    g.fillStyle = BG; g.fillRect(0, 0, W, H);
    label(g, `${title(id)}: the parts at rest, the pivots and the skeleton; key poses (the reference figure light behind)`, 16, 28, { size: 18, weight: 700 });
    // A: the parts at rest, back to front (the rig's base order, each slot's default image), at 0.5 px per PSD px; a body drawn
    // higher on the canvas than y 280 (the grown-up) is moved down to fit
    const top = Math.min(...b.rig.meshes.map(m => (A.images && A.images[m.image || m.name] || A.parts[m.image || m.name] || { bbox: [0, 280] }).bbox[1]));
    const s0 = 0.5, ox = 30 - 420 * s0, oy = 50 - Math.min(260, top - 20) * s0;
    g.fillStyle = PAPER; g.fillRect(20, 44, 440, 820);
    for (const m of b.rig.meshes) {
      const key = m.image || m.name, im = b.imgs[key], box = (A.images && A.images[key] || A.parts[key]).bbox;
      if (!im) continue;
      g.drawImage(im, ox + box[0] * s0, oy + box[1] * s0, (box[2] - box[0]) * s0, (box[3] - box[1]) * s0);
      if (m.standIn) { g.strokeStyle = 'rgba(194,86,46,0.7)'; g.setLineDash([4, 3]); g.strokeRect(ox + box[0] * s0, oy + box[1] * s0, (box[2] - box[0]) * s0, (box[3] - box[1]) * s0); g.setLineDash([]); }
    }
    const P = k => [ox + L[k][0] * s0, oy + L[k][1] * s0];
    const bone = (a, c) => { if (!L[a] || !L[c]) return; g.beginPath(); g.moveTo(...P(a)); g.lineTo(...P(c)); g.stroke(); };
    g.strokeStyle = 'rgba(47,90,168,0.85)'; g.lineWidth = 2;
    const waist = L.waist ? 'waist' : null;
    [['hip', waist || 'neckBase'], [waist, 'neckBase'], ['neckBase', 'headBase'], ['hip', 'kneeN'], ['kneeN', 'ankleN'], ['hip', 'kneeF'], ['kneeF', 'ankleF'],
      ['heelN', 'toeN'], ['heelF', 'toeF'], ['shoulderN', 'elbowN'], ['elbowN', 'wristN'], ['shoulderF', 'elbowF'], ['elbowF', 'wristF'], ['scarfKnot', 'scarfTip']].forEach(([a, c]) => a && bone(a, c));
    for (const [k, q] of Object.entries(L)) {
      const [x, y] = P(k);
      g.fillStyle = ['crown', 'eye', 'hairPivot', 'tuftBack', 'tuftFront', 'heelN', 'toeN', 'heelF', 'toeF', 'scarfTip'].includes(k) ? '#2E7D6B' : '#C2562E';
      g.beginPath(); g.arc(x, y, 3.5, 0, 2 * Math.PI); g.fill();
    }
    label(g, 'red: pivots (dots in the delivery); green: carried from the first PSD; dashed: stand-ins', 30, 856, { size: 12, color: INK2 });
    // B: key poses, the body over the reference's silhouette, 0.32 px per PSD px
    const poses = [['站着 stand', null, 0], ['走 walk', 'walk', 0], ['坐 sit', 'sit_idle', 0.4], ['双手举起 arms up', 'stretch', 1.4], ['挠头 scratch', 'scratch_head', 1.0],
      ['蹲 crouch', 'crouch_tie_shoe', 2.0], ['捡 pick up', 'pick_up', 1.0], ['手扶膝 hands on knees', 'hands_on_knees', 1.2]];
    const s = 0.26 * U, cw = 250, ch = 400;
    poses.forEach(([name, clip, t], k) => {
      if (clip && clip !== 'walk' && !parsed[clip]) return;
      const x = 480 + (k % 4) * (cw + 4), y = 44 + Math.floor(k / 4) * (ch + 26);
      const pose = bb => clip === 'walk' ? walkFrames(bb, 8).frames[0] : still(bb, clip, t);
      // framed between the body's hip and head; the reference on the same ground point (walk: on the same hip)
      const Fb = pose(b), Fr = id === ref ? null : pose(r), x0 = (Fb.J.hip.x + Fb.J.head.x) / 2;
      const xr = Fr && clip === 'walk' ? x0 + Fr.J.hip.x - Fb.J.hip.x : x0;
      const list = id === ref ? [{ b, F: { ...Fb, x0 } }] : [{ b: r, F: { ...Fr, x0: xr } }, { b, F: { ...Fb, x0 } }];
      cell(g, x, y, cw, ch, list, s, true);
      label(g, name, x + 8, y + 18, { size: 13, weight: 700 });
    });
    return cv.toDataURL('image/jpeg', 0.88);
  }

  // ---------- Sheets: every clip and every pose on a body, the reference behind ----------
  function clipSheet(ids, names) {
    const [ref, id] = ids, b = bodies[id], r = bodies[ref], n = 6, cw = 170, ch = 210, s = 0.155 * U, head = 40, rowH = ch + 26;
    const cv = document.createElement('canvas'); cv.width = 180 + n * cw + 16; cv.height = head + names.length * rowH + 10;
    const g = cv.getContext('2d'); g.fillStyle = BG; g.fillRect(0, 0, cv.width, cv.height);
    label(g, `${title(id)}: every clip in clips/, six frames across it (the reference figure light behind; same scale)`, 12, 26, { size: 17, weight: 700 });
    names.forEach((name, row) => {
      const c = parsed[name], y = head + row * rowH, times = Array.from({ length: n }, (_, k) => c.duration * k / (n - 1));
      label(g, name, 12, y + 20, { size: 14, weight: 700 }); label(g, `${c.title || ''}`, 12, y + 40, { size: 13, color: INK2 });
      label(g, `${c.duration.toFixed(1)} s`, 12, y + 58, { size: 12, color: INK2 });
      const A = record(b, name, times), B = record(r, name, times);
      // a row framed on the mean of the body's hip and head over its frames; the reference on the same root
      const xs = A.filter(Boolean).map(F => (F.J.hip.x + F.J.head.x) / 2 - F.x0), dx = xs.reduce((u, v) => u + v, 0) / Math.max(1, xs.length);
      times.forEach((t, k) => {
        if (!A[k] || !B[k]) return;
        cell(g, 180 + k * cw, y, cw - 4, ch, [{ b: r, F: { ...B[k], x0: B[k].x0 + dx } }, { b, F: { ...A[k], x0: A[k].x0 + dx } }], s, true);
        label(g, `${t.toFixed(2)} s`, 180 + k * cw + 6, y + ch + 16, { size: 12, color: INK2 });
      });
    });
    return cv.toDataURL('image/jpeg', 0.86);
  }
  function poseSheet(ids, list) {
    const [ref, id] = ids, b = bodies[id], r = bodies[ref], cols = 7, cw = 168, ch = 220, s = 0.16 * U, head = 40;
    const ps = list.filter(p => p.P), rows = Math.ceil(ps.length / cols);
    const cv = document.createElement('canvas'); cv.width = cols * cw + 16; cv.height = head + rows * (ch + 24) + 8;
    const g = cv.getContext('2d'); g.fillStyle = BG; g.fillRect(0, 0, cv.width, cv.height);
    label(g, `${title(id)}: every pose in clips/poses.json (the reference figure light behind; same scale)`, 12, 26, { size: 17, weight: 700 });
    ps.forEach((p, k) => {
      const bones = {};
      for (const [chn, v] of Object.entries(p.P)) { const [bn, kk] = chn.split('.'); if (bn !== 'root') (bones[bn] = bones[bn] || {})[kk] = [{ t: 0, v }]; }
      const clip = parseClip({ format: 'longroad-clip', version: 1, name: 'pose_x', duration: 1, bones });
      const F = bb => { const o = bb.player.evalStatic(clip, 0.5); return { J: o.J, swaps: o.swaps, order: o.order, x0: 0, seat: null }; };
      const x = 8 + (k % cols) * cw, y = head + Math.floor(k / cols) * (ch + 24), Fb = F(b), x0 = (Fb.J.hip.x + Fb.J.head.x) / 2;
      cell(g, x, y, cw - 4, ch, [{ b: r, F: { ...F(r), x0 } }, { b, F: { ...Fb, x0 } }], s, true);
      label(g, `${p.title || ''} ${p.name}`, x + 4, y + ch + 16, { size: 12, color: INK });
    });
    return cv.toDataURL('image/jpeg', 0.86);
  }
  function walkSheet(ids) {
    const n = 8, cw = 150, ch = 230, s = 0.17 * U, head = 40, rowH = ch + 26;
    const cv = document.createElement('canvas'); cv.width = 190 + n * cw + 10; cv.height = head + ids.length * rowH + 8;
    const g = cv.getContext('2d'); g.fillStyle = BG; g.fillRect(0, 0, cv.width, cv.height);
    label(g, 'Each body\'s walk at eight phases of one cycle (Steady, level ground; same scale)', 12, 26, { size: 17, weight: 700 });
    ids.forEach((id, row) => {
      const b = bodies[id], W = walkFrames(b, n), y = head + row * rowH, v = WALKS.variants[b.walk];
      label(g, title(id), 12, y + 20, { size: 14, weight: 700 });
      label(g, `walk ${b.walk}`, 12, y + 40, { size: 12, color: INK2 }); label(g, v.caption || '', 12, y + 58, { size: 12, color: INK2 });
      label(g, `cycle ${W.T.toFixed(2)} s`, 12, y + 76, { size: 12, color: INK2 });
      W.frames.forEach((F, k) => cell(g, 190 + k * cw, y, cw - 4, ch, [{ b, F: { ...F, x0: F.J.hip.x } }], s, false));
    });
    return cv.toDataURL('image/jpeg', 0.86);
  }
  // ---------- Side-by-side frames for GIFs: what = 'walk' (two cycles) or a clip (played as the lints do), 30 fps ----------
  let anim = null;
  function animSetup(ids, what) {
    const tracks = ids.map(id => {
      const b = bodies[id];
      if (what === 'walk') { const n = Math.round(2 * 1.16 * 30); const rig = createRig(b.ART, WALKS, { walk: b.walk, posture: 'walking', body: 0, spirit: b.style.spirit === undefined ? 1 : b.style.spirit });
        rig.setSlope(0); rig.reset(); rig.step(480, 1 / 240); const fr = []; for (let k = 0; k < n; k++) { const J = rig.step(8, 1 / 240); fr.push({ J: JSON.parse(JSON.stringify(J)), x0: J.hip.x, swaps: {}, order: null, seat: null }); } return { b, fr }; }
      const c = parsed[what], dur = c.duration * (b.player.options.tempo || 1) + 0.6, times = Array.from({ length: Math.round(dur * 30) }, (_, k) => k / 30 / (b.player.options.tempo || 1));
      return { b, fr: record(b, what, times.filter(t => t <= c.duration)) };
    });
    anim = { ids, what, tracks, n: Math.max(...tracks.map(t => t.fr.length)) };
    return anim.n;
  }
  function animFrame(k) {
    const cw = 300, ch = 360, s = 0.27 * U, cv = document.createElement('canvas'); cv.width = cw * anim.ids.length; cv.height = ch;
    const g = cv.getContext('2d'); g.fillStyle = BG; g.fillRect(0, 0, cv.width, cv.height);
    anim.tracks.forEach(({ b, fr }, i) => {
      const F = fr[Math.min(k, fr.length - 1)];
      if (F) cell(g, i * cw + 2, 2, cw - 4, ch - 4, [{ b, F: { ...F, x0: anim.what === 'walk' ? F.J.hip.x : F.x0 } }], s, false);
      label(g, title(b.id), i * cw + 12, ch - 10, { size: 15, weight: 700 });
    });
    return cv.toDataURL('image/png');
  }
  window.__chars = { ready, check, clipSheet, poseSheet, walkSheet, animSetup, animFrame };
}
