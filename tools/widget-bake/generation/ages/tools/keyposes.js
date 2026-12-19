// The grown-up's and the older man's key poses, drawn by the parts lab's rig and renderer from the illustrator's parts, big on a
// transparent canvas (1.5 px a figure unit: 360 px a rig unit), as first frames for the generators (ages lane, NOTES.md).
//   NODE_PATH=$(npm root -g) node keyposes.js OUTDIR id name:clip:t ...   (clip 'stand' = the still stand; 'walk' or 'run' = phase t, 0..1; 'walkhob' = the walk with the far hand on the lower back; 'walkhobup' with t = phase,lean,head)
'use strict';
const fs = require('fs'), path = require('path');
const LAB = path.resolve(__dirname, '../../../../../examples/character-parts-lab');
const T = path.join(LAB, 'tools');
const { loadArt, characters } = require(path.join(T, 'load_art.js'));
const WALKS = JSON.parse(fs.readFileSync(path.join(LAB, 'walk-variants.json'), 'utf8'));
const NOT = new Set(['clip.schema.json', 'states.json', 'poses.json']);
const CLIPS = {};
for (const f of fs.readdirSync(path.join(LAB, 'clips')).sort()) { if (!f.endsWith('.json') || NOT.has(f)) continue; const c = JSON.parse(fs.readFileSync(path.join(LAB, 'clips', f), 'utf8')); if (c.format === 'longroad-clip') CLIPS[c.name] = c; }
const extra = `
  window.__chars.key = function (id, clip, t, W, H, s, gy) {
    const b = bodies[id];
    let F;
    if (clip === 'walk') { const n = 64, wf = walkFrames(b, n); F = wf.frames[Math.round(t * n) % n]; }
    else if (clip === 'run') {
      const rig = createRig(b.ART, WALKS, { walk: b.walk, posture: 'running', body: 0, spirit: b.style.spirit === undefined ? 1 : b.style.spirit, hairMesh: false });
      rig.setSlope(0); rig.reset();
      const T = rig.gaitInfo().T;
      rig.step(Math.round((2 + t) * T * 240), 1 / 240);
      const J = rig.step(1, 1 / 240);
      F = { J: JSON.parse(JSON.stringify(J)), swaps: {}, order: null, x0: rig.getGait().hipX, seat: null };
    }
    else if (clip === 'walkhob') {
      // the walk at phase t with the FAR arm on the lower back (round 5: the older man's back hand rests on the small of his
      // back and does not move; the near hand stays on the stick). The arm is hand_on_back's settled near arm (2.0 s) on the
      // grown-up, where the action works (on the older man his near arm is held by the stick, so the action does not move
      // it): elbow (-0.84, -0.37), wrist (-0.30, -1.37), hand (-0.28, -1.64) rig units from the shoulder, arm length 2.05,
      // scaled to this body's arm (the older man: 1.63) and laid on the walk's far shoulder.
      const n = 64, wf = walkFrames(b, n); F = JSON.parse(JSON.stringify(wf.frames[Math.round(t * n) % n]));
      const A = F.J.arm[1];
      const len = Math.hypot(A.elbow.x - A.shoulder.x, A.elbow.y - A.shoulder.y) + Math.hypot(A.wrist.x - A.elbow.x, A.wrist.y - A.elbow.y);
      const k = len / 2.05, OFF = { elbow: [-0.84, -0.37], wrist: [-0.30, -1.37], hand: [-0.28, -1.64] };
      for (const j of ['elbow', 'wrist', 'hand']) A[j] = { x: A.shoulder.x + OFF[j][0] * k, y: A.shoulder.y + OFF[j][1] * k };
    }
    else if (clip === 'walkhobup') {
      // Round 6 (Roger, 27 November 2026: the older man must not look at the ground when he walks: a normal walk, only a
      // little laboured). t is "phase,lean,head": the walkhob pose with the trunk's lean from the hip (hip -> neck, from
      // upright) scaled by LEAN (1 keeps hers, 0.5 halves it), the arms and stick turned with the trunk; then the head turned
      // about its base so the head bone (headBase -> head) stands HEAD degrees from upright (0: the face level).
      const [ph, lean, head] = String(t).split(',').map(Number);
      const n = 64, wf = walkFrames(b, n); F = JSON.parse(JSON.stringify(wf.frames[Math.round(ph * n) % n]));
      const J = F.J, H = J.hip;
      const rot = (p, c, a) => { const r = a * Math.PI / 180, dx = p.x - c.x, dy = p.y - c.y; return { x: c.x + dx * Math.cos(r) + dy * Math.sin(r), y: c.y - dx * Math.sin(r) + dy * Math.cos(r) }; };
      const ang = (a, b2) => Math.atan2(b2.x - a.x, b2.y - a.y) * 180 / Math.PI;   // degrees from upright, + = forward
      const lean0 = ang(H, J.neck), dA = lean0 * lean - lean0;
      for (const k of ['spineMid', 'neck', 'headBase', 'head']) J[k] = rot(J[k], H, dA);
      for (const A of J.arm) for (const k of ['shoulder', 'elbow', 'wrist', 'hand']) if (A[k]) A[k] = rot(A[k], H, dA);
      if (J.cane) J.cane.top = rot(J.cane.top, H, dA);
      const A = J.arm[1];
      const len = Math.hypot(A.elbow.x - A.shoulder.x, A.elbow.y - A.shoulder.y) + Math.hypot(A.wrist.x - A.elbow.x, A.wrist.y - A.elbow.y);
      const k = len / 2.05, OFF = { elbow: [-0.84, -0.37], wrist: [-0.30, -1.37], hand: [-0.28, -1.64] };
      for (const j of ['elbow', 'wrist', 'hand']) A[j] = { x: A.shoulder.x + OFF[j][0] * k, y: A.shoulder.y + OFF[j][1] * k };
      const h0 = ang(J.headBase, J.head);
      J.head = rot(J.head, J.headBase, head - h0);
      F.measure = { leanBefore: lean0, leanAfter: ang(H, J.neck), headBefore: h0, headAfter: ang(J.headBase, J.head) };
    }
    else F = still(b, clip === 'stand' ? null : clip, t);
    F = { ...F, x0: (F.J.hip.x + F.J.head.x) / 2 };
    const cv = document.createElement('canvas'); cv.width = W; cv.height = H;
    drawPose(cv.getContext('2d'), b, F, W / 2, gy, s, W, H, false);
    return { url: cv.toDataURL('image/png'), seat: F.seat || null, x0: F.x0, hipPx: W / 2 + (F.J.hip.x - F.x0) * s, measure: F.measure || null };
  };
`;
(async () => {
  const [out, id, ...specs] = process.argv.slice(2);
  fs.mkdirSync(out, { recursive: true });
  const { chromium } = require('playwright');
  const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  const page = await browser.newPage({ viewport: { width: 1200, height: 900 } });
  await page.setContent('<!doctype html><html><head><meta charset="utf-8"></head><body></body></html>');
  const lab = n => { const t = fs.readFileSync(path.join(LAB, 'lab', n), 'utf8'), cut = t.indexOf("if (typeof module !== 'undefined')"); return cut < 0 ? t : t.slice(0, cut); };
  let cp = fs.readFileSync(path.join(T, 'character_page.js'), 'utf8');
  cp = cp.replace('window.__chars = { ready, check, clipSheet, poseSheet, walkSheet, animSetup, animFrame };', 'window.__chars = { ready, check, clipSheet, poseSheet, walkSheet, animSetup, animFrame };' + extra);
  await page.addScriptTag({ content: [lab('rig.js'), lab('figure-gl.js'), cp].join('\n') });
  const ARTS = { [id]: loadArt({ character: id, src: 'data' }) };
  await page.evaluate(([A, W, C]) => installCharacterPage(A, W, C, {}), [ARTS, WALKS, CLIPS]);
  await page.waitForFunction(() => window.__chars.ready());
  const S = Number(process.env.KS || 1.5) * 240;
  for (const sp of specs) {
    const [name, clip, t] = sp.split(':');
    const r = await page.evaluate(([i, c, tt, s]) => window.__chars.key(i, c, tt, 2600, 2400, s, 2300), [id, clip, String(t || 0).includes(',') ? t : Number(t || 0), S]);
    fs.writeFileSync(path.join(out, `${id}-${name}.png`), Buffer.from(r.url.split(',')[1], 'base64'));
    fs.writeFileSync(path.join(out, `${id}-${name}.json`), JSON.stringify({ clip, t: String(t || 0).includes(',') ? t : Number(t || 0), scale: S, groundY: 2300, seat: r.seat, x0: r.x0, hipPx: r.hipPx, measure: r.measure }));
    console.log(name, 'ok', JSON.stringify(r.seat), JSON.stringify(r.measure));
  }
  await browser.close();
})().catch(e => { console.error(e.stack); process.exit(2); });
