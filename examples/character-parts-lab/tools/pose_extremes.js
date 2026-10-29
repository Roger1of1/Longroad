// Pose the lab's rig (lab/rig.js) in the extreme poses of the first actions (sit down and stand up, stretch, scratch the head, bend)
// and render them with the lab's renderer (lab/figure-gl.js), for the illustrator's parts brief (docs/ui-artist/parts-v2-spec.md).
//   node examples/character-parts-lab/tools/pose_extremes.js <out dir> [--tex <dir>]
// Writes <out>/<pose>-<skin>.png (transparent, 1 PSD px per image px, so the art is not resampled) for the skins 'mesh' (the lab's
// default: mesh bending with curve flex 0.8) and 'rigid', and <out>/poses.json: per pose the image size and origin, the joints (image
// pixels) and each joint's anatomical angle. --tex replaces the part images by same-named PNGs from <dir>
// (tools/parts_audit.py writes copies with the areas hidden in the drawn pose tinted, to show what a pose uncovers).
// The poses are set joint by joint (forward kinematics), not by the walk.
// Build-time tool: Playwright with Chromium (preinstalled in the cloud sessions).
'use strict';
const { chromium } = require('playwright');
const fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..');
const { createRig } = require(path.join(ROOT, 'lab', 'rig.js'));

const args = process.argv.slice(2);
const texAt = args.indexOf('--tex'); const texDir = texAt >= 0 ? args.splice(texAt, 2)[1] : null;
const outDir = args[0];
if (!outDir) { console.error('usage: pose_extremes.js <out dir> [--tex <dir>]'); process.exit(2); }

const partsMeta = JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'parts.json'), 'utf8')).parts;
const landmarks = JSON.parse(fs.readFileSync(path.join(ROOT, 'art', 'landmarks.json'), 'utf8'));
const walks = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
const rig = createRig({ parts: partsMeta, landmarks }, walks);
const C = rig.consts;

// ---------- The rig's rest skeleton, measured the way lab/rig.js measures it ----------
const D2R = Math.PI / 180, deg = r => r / D2R;
const add = (p, q) => ({ x: p.x + q.x, y: p.y + q.y }), sub = (p, q) => ({ x: p.x - q.x, y: p.y - q.y });
const mul = (p, k) => ({ x: p.x * k, y: p.y * k }), len = p => Math.hypot(p.x, p.y), norm = p => mul(p, 1 / (len(p) || 1e-9));
const dot2 = (p, q) => p.x * q.x + p.y * q.y;
const up = (a, l) => ({ x: l * Math.sin(a * D2R), y: l * Math.cos(a * D2R) });
const down = (a, l) => ({ x: l * Math.sin(a * D2R), y: -l * Math.cos(a * D2R) });
const fromDown = (a, b) => deg(Math.atan2(b.x - a.x, a.y - b.y));   // direction a -> b from straight down, + forward
const fromUp = (a, b) => deg(Math.atan2(b.x - a.x, b.y - a.y));     // direction a -> b from straight up, + forward
const R = k => ({ x: landmarks[k][0] / C.U, y: -landmarks[k][1] / C.U });
const restHip = R('hip'), restNeck = R('neckBase'), restHeadBase = R('headBase');
const torsoLen = len(sub(restNeck, restHip)), PELVIS = 0.47 * torsoLen, CHEST = 0.53 * torsoLen, NECK = len(sub(restHeadBase, restNeck)), HEADL = 0.25;
const restMid = add(restHip, mul(norm(sub(restNeck, restHip)), PELVIS));
const ARM = [['shoulderN', 'elbowN', 'wristN'], ['shoulderF', 'elbowF', 'wristF']].map(([s, e, w]) => {
  const a = { s: R(s), e: R(e), w: R(w) }; return { ...a, UARM: len(sub(a.e, a.s)), FARM: len(sub(a.w, a.e)) };
});
const frame = (o, tip) => { const e1 = norm(sub(tip, o)); return { o, e1, e2: { x: -e1.y, y: e1.x } }; };
const toLocal = (F, p) => { const d = sub(p, F.o); return { a: dot2(d, F.e1), b: dot2(d, F.e2) }; };
const fromLocal = (F, l) => add(F.o, add(mul(F.e1, l.a), mul(F.e2, l.b)));
const restChestF = frame(restMid, restNeck);
// As the rig: both shoulders on one point in side view (round 3), the far one 0.04 units (10 px) off it
const shoulderLocal = [toLocal(restChestF, ARM[0].s), (l => ({ a: l.a, b: l.b - 0.04 }))(toLocal(restChestF, ARM[0].s))];
const knotLocal = toLocal(restChestF, R('scarfKnot'));
const restTailDir = norm(sub(R('scarfTip'), R('scarfKnot'))), tailLen = len(sub(R('scarfTip'), R('scarfKnot')));
const restLeg = [{ k: R('kneeN'), a: R('ankleN') }, { k: R('kneeF'), a: R('ankleF') }];

// ---------- Poses ----------
// Spine: pelvis (hip -> mid-spine), chest (mid-spine -> neck base), neck (neck base -> head base): directions from straight up,
// + = leaning forward. head: the head bone from straight up (the drawn head is C.REST_HEAD; smaller = chin up).
// Legs: thigh from straight down (+ = forward), knee flexion, foot = sole direction (heel -> toe) from horizontal, + = toes up.
// Arms: upper arm from straight down (+ = forward, 180 = straight up), elbow flexion, wrist bend. front: parts drawn last (the near
// arm passes in front of the head when it is raised; the rig's walking order draws it under the head).
// The drawn pose is 'drawn': every bone exactly as painted, so the parts sit where the PSD has them.
const POSES = {
  drawn: { drawn: true },
  seated: { title: 'seated, thighs horizontal', pelvis: 6, chest: 4, neck: 10, head: C.REST_HEAD + 2,
    legs: [{ thigh: 90, knee: 90, foot: 0 }, { thigh: 86, knee: 84, foot: 0 }],
    arms: [{ upper: 24, elbow: 20, wrist: 20 }, { upper: 20, elbow: 24, wrist: 20 }] },
  seatOff: { title: 'standing up: seat-off', pelvis: 34, chest: 40, neck: 30, head: C.REST_HEAD + 18,
    legs: [{ thigh: 88, knee: 104, foot: 0 }, { thigh: 84, knee: 100, foot: 0 }],
    arms: [{ upper: 34, elbow: 24, wrist: 6 }, { upper: 30, elbow: 26, wrist: 6 }] },
  armsUp: { title: 'stretch: arms over the head', front: ['hand_near', 'uarm_near', 'farm_near'], pelvis: -2, chest: -10, neck: -6, head: C.REST_HEAD - 18,
    legs: [{ thigh: 3, knee: 2, foot: 0 }, { thigh: -3, knee: 2, foot: 0 }],
    arms: [{ upper: 186, elbow: 6, wrist: 0 }, { upper: 178, elbow: 8, wrist: 0 }] },
  scratch: { title: 'scratching the head', pelvis: 2, chest: 3, neck: 6, head: C.REST_HEAD + 6,
    legs: [{ thigh: 4, knee: 3, foot: 0 }, { thigh: -4, knee: 3, foot: 0 }],
    front: ['hand_near', 'uarm_near', 'farm_near'],
    arms: [{ upper: 176, elbow: 150, wrist: 40 }, { upper: -2, elbow: 12, wrist: 4 }] },
  scratchFar: { title: 'scratching the head, far hand', front: ['hand_far'], pelvis: 2, chest: 3, neck: 6, head: C.REST_HEAD + 6,
    legs: [{ thigh: 4, knee: 3, foot: 0 }, { thigh: -4, knee: 3, foot: 0 }],
    arms: [{ upper: 3, elbow: 12, wrist: 4 }, { upper: 168, elbow: 140, wrist: 40 }] },
  bendForward: { title: 'bending forward', pelvis: 30, chest: 58, neck: 62, head: C.REST_HEAD + 45,
    legs: [{ thigh: -14, knee: 6, foot: 0 }, { thigh: -18, knee: 6, foot: 0 }],
    arms: [{ upper: 10, elbow: 12, wrist: 4 }, { upper: 4, elbow: 12, wrist: 4 }] },
  archBack: { title: 'arching back', pelvis: -6, chest: -22, neck: -18, head: C.REST_HEAD - 22,
    legs: [{ thigh: 6, knee: 6, foot: 0 }, { thigh: 2, knee: 6, foot: 0 }],
    arms: [{ upper: -24, elbow: 10, wrist: 0 }, { upper: -28, elbow: 10, wrist: 0 }] },
};

function drawnJ() {
  const J = { hip: restHip, spineMid: restMid, neck: restNeck, headBase: restHeadBase };
  J.head = add(restHeadBase, up(C.REST_HEAD, HEADL)); J.headAngle = C.REST_HEAD;
  J.leg = [0, 1].map(i => ({ knee: restLeg[i].k, ankle: restLeg[i].a, pitch: C.REST_FOOT[i], toe: 0 }));
  J.arm = ARM.map(A => ({ shoulder: A.s, elbow: A.e, wrist: A.w, hand: add(A.w, mul(norm(sub(A.w, A.e)), 0.2)), bow: 0 }));
  tail(J);
  return J;
}

function tail(J) {
  const chestF = frame(J.spineMid, J.neck);
  const turn = Math.atan2(chestF.e1.y, chestF.e1.x) - Math.atan2(restChestF.e1.y, restChestF.e1.x);
  const base = Math.atan2(restTailDir.y, restTailDir.x) + turn;
  const pts = [fromLocal(chestF, knotLocal)], angs = [];
  for (let i = 0; i < 3; i++) { angs.push(base); pts.push(add(pts[i], { x: Math.cos(base) * tailLen / 3, y: Math.sin(base) * tailLen / 3 })); }
  J.tail = pts; J.tailAng = angs;
}

function poseJ(P) {
  if (P.drawn) return drawnJ();
  const J = {};
  // The hip sits where the near leg, from its ankle on the ground (y = 0) up, puts it (on the seat when the thighs are horizontal)
  const ankleOf = (hip, l) => { const knee = add(hip, down(l.thigh, C.THIGH)); return { knee, ankle: add(knee, down(l.thigh - l.knee, C.SHIN)) }; };
  const hip = { x: 3.4, y: C.ANK - ankleOf({ x: 0, y: 0 }, P.legs[0]).ankle.y };
  J.hip = hip;
  J.leg = P.legs.map(l => { const k = ankleOf(hip, l); return { knee: k.knee, ankle: k.ankle, pitch: l.foot, toe: 0 }; });
  J.spineMid = add(hip, up(P.pelvis, PELVIS));
  J.neck = add(J.spineMid, up(P.chest, CHEST));
  J.headBase = add(J.neck, up(P.neck, NECK));
  J.head = add(J.headBase, up(P.head, HEADL)); J.headAngle = P.head;
  const chestF = frame(J.spineMid, J.neck);
  J.arm = P.arms.map((a, i) => {
    const A = ARM[i], shoulder = fromLocal(chestF, shoulderLocal[i]);
    const elbow = add(shoulder, down(a.upper, A.UARM));
    const wrist = add(elbow, down(a.upper + a.elbow, A.FARM));
    const fa = fromDown(elbow, wrist);
    return { shoulder, elbow, wrist, hand: add(wrist, down(fa + (a.wrist || 0), 0.2)), bow: 0 };
  });
  tail(J);
  return J;
}

// Anatomical angles of a pose (degrees): flexion positive. Hip: thigh against the pelvis line (0 = in line, 90 = seated).
// Knee, elbow: flexion. Shoulder: upper arm against the chest line (0 = hanging along the trunk, 180 = straight up).
// Spine: chest against pelvis (+ = bent forward); trunk: hip to neck from vertical; neck: head against the chest.
function angles(J) {
  const pelvisUp = fromUp(J.hip, J.spineMid), chestUp = fromUp(J.spineMid, J.neck);
  const o = { trunk: fromUp(J.hip, J.neck), spine: chestUp - pelvisUp, head: J.headAngle - C.REST_HEAD };
  J.leg.forEach((l, i) => {
    const th = fromDown(J.hip, l.knee), sh = fromDown(l.knee, l.ankle);
    o[`hip${i}`] = th + pelvisUp; o[`knee${i}`] = th - sh;
    o[`ankle${i}`] = (l.pitch - sh);
  });
  J.arm.forEach((a, i) => {
    const ua = fromDown(a.shoulder, a.elbow), fa = fromDown(a.elbow, a.wrist);
    o[`shoulder${i}`] = ua + chestUp; o[`elbow${i}`] = fa - ua; o[`wrist${i}`] = fromDown(a.wrist, a.hand) - fa;
  });
  for (const k in o) o[k] = Math.round((((o[k] + 180) % 360 + 360) % 360 - 180) * 10) / 10;
  return o;
}

// ---------- Render ----------
const SCALE = C.U;   // image px per rig unit: 1 PSD px per image px
const MARGIN = 40;
const dataUrl = f => 'data:image/png;base64,' + fs.readFileSync(f).toString('base64');
const ART = { parts: {} };
for (const n of Object.keys(partsMeta)) {
  const own = texDir && fs.existsSync(path.join(texDir, `${n}.png`)) ? path.join(texDir, `${n}.png`) : path.join(ROOT, 'art', `${n}.png`);
  ART.parts[n] = { bbox: partsMeta[n].bbox, src: dataUrl(own) };
}
const GL = fs.readFileSync(path.join(ROOT, 'lab', 'figure-gl.js'), 'utf8');
const geo = rig.meshes.map(m => ({ name: m.name, uvs: m.uvs, idx: m.idx, n: m.n }));

(async () => {
  fs.mkdirSync(outDir, { recursive: true });
  const b = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  const page = await b.newPage({ viewport: { width: 400, height: 300 }, deviceScaleFactor: 1 });
  await page.setContent(`<!doctype html><html><body style="margin:0;background:transparent"><script>${GL}</script></body></html>`);
  await page.evaluate(([ART, geo]) => {
    // One renderer, on its own canvas, per draw order (figure-gl draws its meshes in the order it was given them)
    const figs = {};
    window.__figFor = order => {
      const key = order.join(',');
      if (!figs[key]) {
        const c = document.createElement('canvas'); c.width = 16; c.height = 16; document.body.appendChild(c);
        const g = order.map(i => ({ ...geo[i], pos: new Float32Array(geo[i].n * 2) }));
        figs[key] = { c, g, fig: createFigureGL(c, ART, g, { preserve: true }) };
      }
      return figs[key];
    };
    window.__ready = () => Object.values(figs).every(f => f.fig.ready());
    window.__draw = (w, h, pos, ox, oy, scale, order) => {
      const F = window.__figFor(order), c = F.c;
      c.width = w; c.height = h;
      F.g.forEach((g, k) => g.pos.set(pos[order[k]]));
      F.fig.draw(scale, ox, oy, 0);
      return c.toDataURL('image/png');
    };
  }, [ART, geo]);
  // Draw orders: the rig's, and the rig's with the near arm moved in front of the head (a hand on the head, arms overhead)
  const names = rig.meshes.map(m => m.name), rigOrder = names.map((n, i) => i);
  const orderFor = P => !P.front ? rigOrder : [...rigOrder.filter(i => !P.front.includes(names[i])), ...P.front.map(n => names.indexOf(n))];
  for (const P of Object.values(POSES)) await page.evaluate(o => { window.__figFor(o); }, orderFor(P));
  await page.waitForFunction(() => window.__ready());
  const report = { scale: SCALE, note: 'image px; y down; origin = rig (0, 0)', poses: {} };
  for (const [name, P] of Object.entries(POSES)) {
    const J = poseJ(P);
    for (const skin of ['mesh', 'rigid']) {
      Object.assign(rig.state, { skin, flex: 0.8 });
      rig.pose(J);
      let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
      for (const m of rig.meshes) for (let k = 0; k < m.n; k++) { const x = m.pos[2 * k], y = m.pos[2 * k + 1]; x0 = Math.min(x0, x); x1 = Math.max(x1, x); y0 = Math.min(y0, y); y1 = Math.max(y1, y); }
      const ox = -x0 * SCALE + MARGIN, oy = y1 * SCALE + MARGIN;
      const w = Math.ceil((x1 - x0) * SCALE) + 2 * MARGIN, h = Math.ceil((y1 - y0) * SCALE) + 2 * MARGIN;
      const pos = rig.meshes.map(m => Array.from(m.pos));
      const url = await page.evaluate(([w, h, pos, ox, oy, s, o]) => window.__draw(w, h, pos, ox, oy, s, o), [w, h, pos, ox, oy, SCALE, orderFor(P)]);
      fs.writeFileSync(path.join(outDir, `${name}-${skin}.png`), Buffer.from(url.split(',')[1], 'base64'));
      if (skin === 'mesh') {
        const px = p => [Math.round((ox + p.x * SCALE) * 10) / 10, Math.round((oy - p.y * SCALE) * 10) / 10];
        const joints = { hip: px(J.hip), spineMid: px(J.spineMid), neck: px(J.neck), headBase: px(J.headBase), head: px(J.head),
          ground: px({ x: 0, y: 0 }) };
        J.leg.forEach((l, i) => { joints[`knee${i}`] = px(l.knee); joints[`ankle${i}`] = px(l.ankle); });
        J.arm.forEach((a, i) => { joints[`shoulder${i}`] = px(a.shoulder); joints[`elbow${i}`] = px(a.elbow); joints[`wrist${i}`] = px(a.wrist); joints[`hand${i}`] = px(a.hand); });
        report.poses[name] = { title: P.title || 'as drawn', size: [w, h], origin: [ox, oy], front: P.front || [], joints, angles: angles(J) };
      }
    }
    console.log(name, JSON.stringify(report.poses[name].angles));
  }
  fs.writeFileSync(path.join(outDir, 'poses.json'), JSON.stringify(report, null, 1));
  await b.close();
})();
