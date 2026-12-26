// Character parts lab: actions in context. The figure walks into the app's watercolor picture, stops on a foot plant, plays a clip
// (and the clips it chains to), then walks on and out; the run repeats. Shared by the action editor's preview and the actions review
// page (build.py inlines it after rig.js and figure-gl.js). Deterministic: the same clips and options give the same frames.
//
//   const scene = createActionScene(pic, ART, WALKS, BACK, { clips, clip: 'sit_down', slope: 5 });   // parts: 'v2' draws the step 2 slots
//   scene.advance(1 / 30); scene.render();    // or scene.frames() for a capture: the number of frames in one run
'use strict';
function createActionScene(pic, ART, WALKS, BACK, opts) {
  const o = Object.assign({ clips: {}, clip: null, slope: 5, seed: 7, hold: 2.4, pause: 0.45, walkIn: null, figFrac: 0.6, ground: 0.84,
    wide: true, wash: true, seat: null, parts: null }, opts || {});
  pic.classList.add('pic'); if (o.wide) pic.classList.add('wide');
  const bg = document.createElement('canvas'), gc = document.createElement('canvas'), rim = document.createElement('div');
  rim.className = 'rim'; pic.append(bg, gc, rim);
  pic.style.setProperty('--edge-mask', `url(${o.wide ? BACK.tourEdge : BACK.edge})`);
  pic.style.setProperty('--rim-mask', `url(${o.wide ? BACK.tourRim : BACK.rim})`);
  pic.classList.toggle('wash', o.wash); pic.classList.toggle('plain', !o.wash);
  const img = {};
  for (const k of ['sky', 'hill', 'sun']) { img[k] = new Image(); img[k].src = BACK[k]; img[k].onload = () => { dirty = true; }; }
  let player = null, gl = null, F = null, dirty = true, cw = 0, ch = 0;
  const S = { phase: 'walkIn', t: 0, clipT: 0, releaseAt: null, pauseAt: null, done: false, stopX: 0 };
  const D2R = Math.PI / 180;

  // o.player: more player options (the motion tools' --player, to show a player option off and on)
  const make = () => createActionPlayer(ART, WALKS, Object.assign({ slope: o.slope, seed: o.seed, clips: o.clips, parts: o.parts }, o.player || {}));
  // Picture geometry (CSS px): size, scale (px per rig unit), the ground line's height at world x = 0
  function layout() {
    const r = pic.getBoundingClientRect(), w = r.width || 640, h = r.height || 340;
    const s = o.figFrac * h / (player || make()).rig.consts.FIG_H;
    return { w, h, s, y0: o.ground * h, tan: Math.tan(o.slope * D2R) };
  }
  const REACH = 1.6;   // how far the figure (scarf, hands) reaches beyond its hip, rig units
  // A dry run from x = 0 (the walk is the same anywhere along a straight slope): the foot plants' times, and where the stop lands
  // when it is asked for at walkIn. The request is put midway between two plants, so frame timing never changes the plant it
  // lands on.
  function dryRun(walkIn) {
    const p = make(); p.startWalking(0); p.update(1 / 240);
    let t = 0; const plants = [];
    while (true) {
      t += 1 / 30;
      if (walkIn !== undefined && t >= walkIn) { p.stop(); break; }
      for (const e of p.update(1 / 30).events) if (e.name === 'footPlant') plants.push(t);
      if (walkIn === undefined && t > 30) break;
    }
    for (let i = 0; i < 90 && p.loco !== 'stand'; i++) p.update(1 / 30);
    return { plants, root: p.root, speed: p.walkSpeed };
  }
  function restart() {
    const L = layout(), half = L.w / 2 / L.s + REACH;
    // Walk in for long enough that the figure starts just off the picture's left edge and stops in the middle
    const probe = make(), v = probe.walkSpeed;
    let walkIn = o.walkIn !== null ? o.walkIn : Math.max(0.2, (half - 0.9) / v - 0.25);
    const { plants } = (() => { const p = make(); p.startWalking(0); p.update(1 / 240); let t = 0; const pl = [];
      while (t < walkIn + 1.5) { t += 1 / 30; for (const e of p.update(1 / 30).events) if (e.name === 'footPlant') pl.push(t); } return { plants: pl }; })();
    const before = plants.filter(x => x <= walkIn).pop(), after = plants.find(x => x > walkIn);
    if (before !== undefined && after !== undefined) walkIn = (before + after) / 2;
    const x0 = -dryRun(walkIn).root;
    player = make();
    const clip = o.clip && player.clips[o.clip];
    if (clip && Object.values(clip.ik).some(s => s.space === 'seat')) {
      const st = o.seat || clip.stage.seat;
      if (st) player.setSeat({ x: st.x, height: st.height, depth: st.depth });
    }
    player.startWalking(x0);
    if (!gl) gl = createFigureGL(gc, ART, player.rig.meshes, { preserve: true });
    Object.assign(S, { phase: 'walkIn', t: 0, walkIn, releaseAt: null, pauseAt: null, done: false, half, events: [] });
    F = player.update(1 / 240);
    dirty = true;
  }
  // One step of the script: walk in, stop, play, hold looping clips for a while, pause, walk out
  function advance(dt) {
    if (!player) restart();
    // Longer steps are taken a frame at a time, so the script's cues land where they would at 30 fps
    while (dt > 1 / 30 + 1e-9) { advance(1 / 30); dt -= 1 / 30; }
    S.t += dt;
    if (S.phase === 'walkIn' && S.t >= S.walkIn) {
      if (o.clip) player.play(o.clip); else player.stop();
      S.phase = 'act';
    }
    F = player.update(dt);
    for (const e of F.events) {
      if (e.name === 'clipStart') { S.clip = e.source; const c = player.clips[e.source]; if (c && c.loop) S.releaseAt = S.t + o.hold; }
    }
    if (S.releaseAt !== null && S.t >= S.releaseAt) { player.release(); S.releaseAt = null; }
    if (S.phase === 'act' && player.loco === 'stand' && !player.busy()) {
      if (S.pauseAt === null) S.pauseAt = S.t + o.pause;
      else if (S.t >= S.pauseAt) { player.walk(); S.phase = 'walkOut'; S.clip = null; }
    }
    if (S.phase === 'walkOut' && F.J.hip.x > S.half) S.done = true;
    return F;
  }
  // The backdrop as in the walk review page: sky, sun, hill under the ground line, the line in pencil; plus the seat as a stone
  function drawBackdrop(L, dpr) {
    const c = bg.getContext('2d'), { w, h } = L, wash = o.wash;
    c.setTransform(dpr, 0, 0, dpr, 0, 0); c.clearRect(0, 0, w, h);
    const ox = w / 2, yAt = x => L.y0 - (x - ox) * L.tan;
    const cover = im => { if (!im.complete || !im.naturalWidth) return; const k = Math.max(w / im.naturalWidth, h / im.naturalHeight); c.drawImage(im, (w - im.naturalWidth * k) / 2, (h - im.naturalHeight * k) / 2, im.naturalWidth * k, im.naturalHeight * k); };
    if (wash) {
      cover(img.sky);
      const sw = 0.2 * w * 2.8 / 1.9;   // the sheet is wider than the sun one sees: its light runs out on it (WatercolorSky.lightSheet, .sunWidth)
      if (img.sun.complete && img.sun.naturalWidth) c.drawImage(img.sun, 0.84 * w - sw / 2, 0.2 * h - sw / 2, sw, sw);
    } else { c.fillStyle = '#F8F4EA'; c.fillRect(0, 0, w, h); }
    c.save(); c.beginPath(); c.moveTo(-2, yAt(-2)); c.lineTo(w + 2, yAt(w + 2)); c.lineTo(w + 2, h + 2); c.lineTo(-2, h + 2); c.closePath(); c.clip();
    if (wash) cover(img.hill); else { c.fillStyle = 'rgba(58,44,38,0.05)'; c.fillRect(0, 0, w, h); }
    c.restore();
    const seat = player && player.seat;
    if (seat) drawStone(c, L, seat, ox);
    c.strokeStyle = 'rgba(58,44,38,0.9)'; c.lineWidth = 1.6; c.lineCap = 'round';
    c.beginPath(); c.moveTo(-2, yAt(-2)); c.lineTo(w + 2, yAt(w + 2)); c.stroke();
  }
  function render() {
    if (!player) restart();
    const dpr = Math.min(2, window.devicePixelRatio || 1), r = pic.getBoundingClientRect();
    const w2 = Math.max(1, Math.round(r.width * dpr)), h2 = Math.max(1, Math.round(r.height * dpr));
    if (w2 !== cw || h2 !== ch) { for (const c of [bg, gc]) { c.width = w2; c.height = h2; } cw = w2; ch = h2; dirty = true; }
    const L = layout();
    if (dirty) { drawBackdrop(L, dpr); dirty = false; }
    const ox = L.w / 2, oy = L.y0;   // world (0, ground at 0) on screen
    const J = F.J, B = player.rig.pose(J, F.deform);   // (format version 5: a clip's deformation of her parts, when it has one)
    const order = F.order ? gl.orderFor(F.order) : null;   // an arrangement's name or (format version 2) the arrangement
    gl.draw(L.s * dpr, ox * dpr, (oy + player.rig.groundY(0) * L.s) * dpr, 0, null, { swaps: F.swaps, order, bones: B });
  }
  return {
    restart, advance, render,
    get player() { return player; }, get state() { return S; }, get frame() { return F; },
    ready: () => Object.values(img).every(i => i.complete) && gl && gl.ready(),
    setClip(name) { o.clip = name; restart(); },
    setOptions(x) { Object.assign(o, x); pic.classList.toggle('wash', o.wash); pic.classList.toggle('plain', !o.wash); restart(); },
    // Frames in one run at fps (a dry run of the same script)
    frames(fps) {
      const save = { player, F, S: { ...S } };
      restart(); let n = 0;
      while (!S.done && n < fps * 40) { advance(1 / fps); n++; }
      player = save.player; F = save.F; Object.assign(S, save.S);
      return n;
    },
  };
}
// A stone to sit on: a placeholder drawn in pencil and a grey wash until the illustrator paints one (its top is the seat's height)
function drawStone(c, L, seat, ox) {
  const s = L.s, X = x => ox + x * s, gy = x => L.y0 - x * s * L.tan;
  const x0 = seat.x - seat.depth, x1 = seat.x, top = gy(seat.x) - seat.height * s;
  c.save();
  c.beginPath();
  c.moveTo(X(x0) - 0.06 * s, gy(x0) + 0.02 * s);
  c.bezierCurveTo(X(x0) - 0.1 * s, top + 0.35 * s, X(x0) + 0.1 * s, top + 0.02 * s, X(x0) + 0.35 * s, top + 0.01 * s);
  c.bezierCurveTo(X(x0 + seat.depth * 0.5), top - 0.04 * s, X(x1) - 0.3 * s, top - 0.02 * s, X(x1) - 0.08 * s, top + 0.06 * s);
  c.bezierCurveTo(X(x1) + 0.12 * s, top + 0.2 * s, X(x1) + 0.14 * s, gy(x1) - 0.25 * s, X(x1) + 0.08 * s, gy(x1) + 0.02 * s);
  c.closePath();
  const g = c.createLinearGradient(0, top, 0, gy(x1));
  g.addColorStop(0, 'rgba(150,140,128,0.92)'); g.addColorStop(1, 'rgba(112,104,96,0.95)');
  c.fillStyle = g; c.fill();
  c.strokeStyle = 'rgba(58,44,38,0.75)'; c.lineWidth = 1.4; c.stroke();
  c.restore();
}
