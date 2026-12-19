// Character parts lab: the rig. Skeleton measured from the art, gait, springs, bones and skinning, as pure JavaScript with no
// DOM, so that one copy serves the lab page and the walk review page (build.py inlines it) and the Node tools (require it).
//
//   const rig = createRig(ART, WALKS);   // ART: { parts: { name: { bbox } }, landmarks }; WALKS: walk-variants.json
//   rig.state.walk = 'B'; rig.setSlope(5); rig.reset();
//   const J = rig.update(1 / 30);         // advance and solve one frame: joints in art units (240 PSD px), y up
//   rig.pose(J);                          // skin every part: rig.meshes[i].pos holds its vertices in art units
//
//   const rig2 = createRig(ART, WALKS, { parts: 'v2' });   // rig v2: the step 2 slots (RIG_SLOTS) from ART.images, real art or stand-ins;
//                                                         // rig2.meshes[i].attachments: a mesh per attachment; rig2.orderFor(arrangement)
//   const player = createActionPlayer(ART, WALKS, { clips });   // keyframed actions over the walk (clips/FORMAT.md)
//   player.startWalking(0); player.play('sit_down');
//   const F = player.update(1 / 30);      // F.J: the final joints; F.swaps: part swaps; F.events
//   player.rig.pose(F.J);                 // skin as above
//
// The walking pose reads one parameter set, WALKS.variants[state.walk] (README, "Walk variants"); running reads WALKS.runs[state.run]
// (README, "The run"), and a change between them eases one into the other with the feet planted.
// Code comments name the lab version that introduced a change ("Round 2" = version 2; version 1 was the first build).
'use strict';
// The skeleton's bones as clips name them (clips/FORMAT.md): 0 = the near side (towards the viewer), 1 = the far side
const RIG_BONES = ['root', 'hip', 'pelvis', 'chest', 'neck', 'head', 'shoulder0', 'uarm0', 'farm0', 'hand0', 'shoulder1', 'uarm1', 'farm1', 'hand1',
  'thigh0', 'shin0', 'foot0', 'toe0', 'thigh1', 'shin1', 'foot1', 'toe1'];
const RIG_MOVES = b => b === 'root' || b === 'hip' || b === 'shoulder0' || b === 'shoulder1';   // translated (x, y); the others rotate (rot)
const RIG_CHANNELS = RIG_BONES.flatMap(b => RIG_MOVES(b) ? [b + '.x', b + '.y'] : [b + '.rot']);
// Rig v2: the step 2 parts' slots (docs/ui-artist/parts-v2-spec.md, section 4), back to front: the base draw order. A slot shows one
// image at a time, its current attachment (default first); `optional` slots are drawn only when their art exists (the toe split,
// the P2 props and hair tufts, a long coat's skirt). Images are named `slot` or `slot.attachment`; a slot's default may also be the
// bare `slot` image. `skirt` (11 November 2026, the grown-up's long coat): the part of a coat or a dress below the hips, drawn over
// the legs and under the pelvis, its lower part following the thigh in front and the thigh behind (skirtMesh).
const RIG_SLOTS = [
  { slot: 'hand_far', attachments: ['relaxed', 'open', 'fist'], default: 'relaxed' },
  { slot: 'farm_far' }, { slot: 'uarm_far' }, { slot: 'shin_far' }, { slot: 'thigh_far' },
  { slot: 'shoe_far' }, { slot: 'toe_far', optional: true },
  { slot: 'shin_near' }, { slot: 'thigh_near' }, { slot: 'shoe_near' }, { slot: 'toe_near', optional: true },
  { slot: 'neck' }, { slot: 'skirt', optional: true }, { slot: 'pelvis' }, { slot: 'chest' },
  { slot: 'cup', optional: true }, { slot: 'book', attachments: ['open', 'closed'], default: 'open', optional: true },
  { slot: 'cane', optional: true },
  { slot: 'hand_near', attachments: ['relaxed', 'open', 'fist', 'scratch', 'hold', 'palm_up'], default: 'relaxed' },
  { slot: 'uarm_near' }, { slot: 'shoulder_near' }, { slot: 'farm_near' },
  { slot: 'face' }, { slot: 'eye', attachments: ['open', 'half', 'closed', 'up', 'smile'], default: 'open' },
  { slot: 'mouth', attachments: ['smile', 'yawn', 'content'], default: 'smile' },
  { slot: 'hair_tuft_back', optional: true }, { slot: 'hair' }, { slot: 'hair_tuft_front', optional: true },
  { slot: 'scarf_tail', attachments: ['blown', 'hang'], default: 'blown' }, { slot: 'scarf_collar' },
];
// Joint limits (degrees, the clip channels' own convention, clips/FORMAT.md): typical adult ranges widened to what the first
// actions use, each a joint's angle against its parent bone. Two channels are world angles (the clip format's), so their limits
// read them through rigJointAngle: a thigh's is the hip's flexion, the thigh against the pelvis (thigh.rot + pelvis.rot, + forward;
// as the pose maker checks it), and the pelvis, the root of the body with no joint above it, keeps only a range that rules out a
// body turned past lying on its back or its front (lying and hugging the knees are within every limit). Lints
// (tools/clip_check.js, tools/motion/stats.js) and the pose maker read them; the look-at has its own range (LOOK in createRig).
const RIG_JOINT_LIMITS = {   // (RIG_ prefix: the pages inline every script in one scope)
  'pelvis.rot': [-100, 100], 'chest.rot': [-30, 45], 'neck.rot': [-40, 45], 'head.rot': [-50, 45],
  'uarm0.rot': [-70, 235], 'uarm1.rot': [-70, 235], 'farm0.rot': [-50, 155], 'farm1.rot': [-50, 155],
  'hand0.rot': [-90, 90], 'hand1.rot': [-90, 90], 'thigh0.rot': [-40, 160], 'thigh1.rot': [-40, 160],
  'shin0.rot': [-5, 155], 'shin1.rot': [-5, 155], 'foot0.rot': [-55, 45], 'foot1.rot': [-55, 45], 'toe0.rot': [-15, 75], 'toe1.rot': [-15, 75],
};
// The channel a limit is measured against (added to the channel's value), where it is not the bone's parent's own angle
const RIG_LIMIT_AGAINST = { 'thigh0.rot': 'pelvis.rot', 'thigh1.rot': 'pelvis.rot' };
// The angle JOINT_LIMITS[ch] applies to in a pose P (channels): the channel itself, or for a thigh the hip's flexion
function rigJointAngle(P, ch) { const a = RIG_LIMIT_AGAINST[ch]; return a ? P[ch] + (P[a] || 0) : P[ch]; }
// Bones for people (the editor): a Chinese label and a group (身体 / 头 / 手臂 / 腿 / 围巾); keyable: a clip channel bone (RIG_BONES),
// otherwise a joint or a bone the rig derives (the waist joint, the shoulder cap, the hair tufts, the scarf's segments)
const BONE_INFO = {
  root: { label: '位置', group: '身体', keyable: true }, hip: { label: '胯', group: '身体', keyable: true },
  pelvis: { label: '骨盆', group: '身体', keyable: true }, waist: { label: '腰', group: '身体', keyable: false },
  chest: { label: '胸', group: '身体', keyable: true }, neck: { label: '脖子', group: '头', keyable: true }, head: { label: '头', group: '头', keyable: true },
  tuft0: { label: '后发梢', group: '头', keyable: false }, tuft1: { label: '前发梢', group: '头', keyable: false },
  shoulder0: { label: '近肩', group: '手臂', keyable: true }, cap0: { label: '近肩头', group: '手臂', keyable: false },
  uarm0: { label: '近上臂', group: '手臂', keyable: true }, farm0: { label: '近前臂', group: '手臂', keyable: true }, hand0: { label: '近手', group: '手臂', keyable: true },
  shoulder1: { label: '远肩', group: '手臂', keyable: true }, uarm1: { label: '远上臂', group: '手臂', keyable: true },
  farm1: { label: '远前臂', group: '手臂', keyable: true }, hand1: { label: '远手', group: '手臂', keyable: true },
  thigh0: { label: '近大腿', group: '腿', keyable: true }, shin0: { label: '近小腿', group: '腿', keyable: true }, foot0: { label: '近脚', group: '腿', keyable: true },
  toe0: { label: '近脚尖', group: '腿', keyable: true }, thigh1: { label: '远大腿', group: '腿', keyable: true }, shin1: { label: '远小腿', group: '腿', keyable: true },
  foot1: { label: '远脚', group: '腿', keyable: true }, toe1: { label: '远脚尖', group: '腿', keyable: true },
  tail0: { label: '围巾尾巴一', group: '围巾', keyable: false }, tail1: { label: '围巾尾巴二', group: '围巾', keyable: false }, tail2: { label: '围巾尾巴三', group: '围巾', keyable: false },
};
// The joints where two parts meet (docs/ui-artist/parts-v2-spec.md, section 2, "Joints"): the parent and child parts (the first PSD's
// names; `v2` the step 2 slots where they differ), the part drawn on top, the pivot (a landmark, or `waist`, `shoulderF` as the rig
// places them) and the limb's half width there (PSD px): the covered part's end is a cut edge hidden under the top part
const JOINT_EDGES = [
  { joint: 'hip0', label: '近髋', parent: 'torso', v2: 'pelvis', child: 'thigh_near', top: 'parent', at: 'hip', half: 72 },
  { joint: 'hip1', label: '远髋', parent: 'torso', v2: 'pelvis', child: 'thigh_far', top: 'parent', at: 'hip', half: 44 },
  { joint: 'knee0', label: '近膝', parent: 'thigh_near', child: 'shin_near', top: 'parent', at: 'kneeN', half: 34 },
  { joint: 'knee1', label: '远膝', parent: 'thigh_far', child: 'shin_far', top: 'parent', at: 'kneeF', half: 29 },
  { joint: 'ankle0', label: '近脚踝', parent: 'shin_near', child: 'shoe_near', top: 'child', at: 'ankleN', half: 11 },
  { joint: 'ankle1', label: '远脚踝', parent: 'shin_far', child: 'shoe_far', top: 'child', at: 'ankleF', half: 11 },
  { joint: 'waist', label: '腰', parent: 'torso', v2: 'pelvis', child: 'torso', v2child: 'chest', top: 'child', at: 'waist', half: 120, v2only: true },
  { joint: 'shoulder0', label: '近肩', parent: 'torso', v2: 'chest', child: 'uarm_near', top: 'child', at: 'shoulderN', half: 41 },
  { joint: 'shoulder1', label: '远肩', parent: 'torso', v2: 'chest', child: 'uarm_far', top: 'parent', at: 'shoulderF', half: 34 },
  { joint: 'elbow0', label: '近肘', parent: 'uarm_near', child: 'farm_near', top: 'child', at: 'elbowN', half: 45 },
  { joint: 'elbow1', label: '远肘', parent: 'uarm_far', child: 'farm_far', top: 'parent', at: 'elbowF', half: 36 },
  { joint: 'wrist0', label: '近手腕', parent: 'farm_near', child: 'hand_near', top: 'parent', at: 'wristN', half: 24 },
  { joint: 'wrist1', label: '远手腕', parent: 'farm_far', child: 'hand_far', top: 'parent', at: 'wristF', half: 23 },
  { joint: 'neckBase', label: '脖子根', parent: 'torso', v2: 'chest', child: 'neck', top: 'parent', at: 'neckBase', half: 20 },
];
// Back-to-front names after a draw-order change: arr is null (the base order), an arrangement { move: [names], after: name } or
// { move, before }, or a list of them applied in turn. Moved names keep the order they are listed in; names not drawn are skipped;
// `after` an absent name moves them to the back (version 1's rule).
function orderParts(names, arr) {
  let out = names.slice();
  if (!arr) return out;
  for (const m of [].concat(arr)) {
    const move = m.move.filter(n => out.includes(n)), rest = out.filter(n => !move.includes(n));
    let at = m.before !== undefined ? rest.indexOf(m.before) : rest.indexOf(m.after) + 1;
    if (at < 0) at = rest.length;
    out = [...rest.slice(0, at), ...move, ...rest.slice(at)];
  }
  return out;
}
// ---------- Format version 5: corrective deformations of the painted parts (clips/FORMAT.md, "Deform (v5)") ----------
// A part's lattice: nx x ny control points on a regular grid whose first and last points sit on the corners of a box of the drawn art
// (PSD px, as the parts' boxes), each with an offset in PSD px (x right, y down, as the art is drawn). The offset at a rest point is
// the cubic B-spline of the control offsets: smooth (C2), never larger than the largest control offset, and zero two grid steps
// outside the box (the control points beyond the box are taken as zero), so a lattice can never move the art far from where it was
// fitted. The player moves each vertex's rest point by it and skins it as before, with the weights and the bend of the undisplaced
// point (rig.pose(J, deform)).
function deformKernel(t) { t = Math.abs(t); return t < 1 ? 2 / 3 - t * t + t * t * t / 2 : t < 2 ? (2 - t) * (2 - t) * (2 - t) / 6 : 0; }
// The offset [dx, dy] (PSD px) of the rest point (x, y) (PSD px) for one shape: L = { box, lattice }, offsets = [[dx, dy], ...], row
// by row from the box's top left
function latticeOffset(L, offsets, x, y) {
  const b = L.box, nx = L.lattice[0], ny = L.lattice[1];
  const u = (x - b[0]) / (b[2] - b[0]) * (nx - 1), v = (y - b[1]) / (b[3] - b[1]) * (ny - 1);
  const i0 = Math.max(0, Math.floor(u) - 1), i1 = Math.min(nx - 1, Math.floor(u) + 2), j0 = Math.max(0, Math.floor(v) - 1), j1 = Math.min(ny - 1, Math.floor(v) + 2);
  let dx = 0, dy = 0;
  for (let j = j0; j <= j1; j++) {
    const wy = deformKernel(v - j);
    if (wy === 0) continue;
    for (let i = i0; i <= i1; i++) {
      const w = wy * deformKernel(u - i);
      if (w === 0) continue;
      const o = offsets[j * nx + i]; dx += w * o[0]; dy += w * o[1];
    }
  }
  return [dx, dy];
}
// A deformation as the player gives it ({ part: [[L, offsets, weight], ...] }) for the meshes of an art set: a version 1 part or a
// step 2 slot of the same name draws it; the first PSD's torso is the slots' pelvis and chest (the same PSD pixels, so one lattice
// serves both); a name the set lacks is dropped
const DEFORM_ALIASES = { v1: { pelvis: ['torso'], chest: ['torso'] }, v2: { torso: ['pelvis', 'chest'] } };
function deformFor(deform, set) {
  const out = {};
  for (const [part, list] of Object.entries(deform || {})) for (const name of (DEFORM_ALIASES[set] || {})[part] || [part]) out[name] = (out[name] || []).concat(list);
  return out;
}
function createRig(ART, WALKS, init) {

// ---------- Spec values (10.2), same as the motion lab ----------
const BODY = [
  { name: '年轻二级', k: 0.00, s: 1.15, cane: false },
  { name: '年轻一级', k: 0.05, s: 1.05, cane: false },
  { name: '持平',     k: 0.15, s: 1.00, cane: false },
  { name: '偏老一级', k: 0.35, s: 0.85, cane: false },
  { name: '偏老二级', k: 0.50, s: 0.70, cane: true },
];
const SPIRIT = [
  { name: 'Go', pitch: 8, lift: 1.0, cad: 1.10 }, { name: 'Steady', pitch: 3, lift: 0.85, cad: 1.00 },
  { name: 'Care', pitch: -3, lift: 0.6, cad: 0.90 }, { name: 'Recover', pitch: -8, lift: 0.4, cad: 0.80 },
];
const SLOPE = [ { name: '平地 0°', deg: 0 }, { name: '缓坡 5°', deg: 5 }, { name: '上坡 11°', deg: 11 }, { name: '陡坡 18°', deg: 18 } ];
const POSTURE = [ { id: 'standing', name: '站着看路' }, { id: 'walking', name: '走路' }, { id: 'running', name: '跑' } ];
const SPINE_MAX = 40;
const ART_LEAN = 0;   // Round 2 (Roger: the hunched walk looked furtive): no extra lean on top of the spec's lean
// Round 2: put more of the lean in the hips (whole body tips forward) and less in the neck (no poking head); the head cancels most of it so the gaze stays level
const SPLIT = [0.35, 0.45, 0.20], HEAD_KEEP = 0.15;
const VARIANTS = WALKS.variants;

// breath: the standing posture's own breathing (the action player turns it off and breathes itself); standFront: which foot stands in
// front when standing (0 near, 1 far; the player stops on either foot); hairMesh (init only): the hair bends with J.hairRot.
// Rig v2: parts (init only): 'v1' draws the first PSD's 20 parts, 'v2' the step 2 slots (RIG_SLOTS) from ART.images, real art or
// stand-ins; the default is v1 while the art has the v1 torso. capGain: the share of the upper arm's turn the shoulder cap follows.
const state = Object.assign({ loopT: null, bake: false, flex: 0.8, arms: 'v2', walk: 'A', run: WALKS.chosenRun || 'run', posture: 'walking', body: 2, spirit: 1, slope: 1, speed: 1, secondary: true, joints: false, skin: 'mesh', view: 'anim', breath: true, standFront: 0, hairMesh: false, parts: null, capGain: 0.5 }, init || {});
const PART_SET = state.parts || (ART.parts && ART.parts.torso ? 'v1' : 'v2');

// ---------- Helpers ----------
const D2R = Math.PI / 180;
const lerp = (a, b, t) => a + (b - a) * t;
const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
const smooth = t => t * t * (3 - 2 * t);
const ramp = (x, a, b) => smooth(clamp((x - a) / (b - a), 0, 1));
const add = (p, q) => ({ x: p.x + q.x, y: p.y + q.y });
const sub = (p, q) => ({ x: p.x - q.x, y: p.y - q.y });
const mul = (p, k) => ({ x: p.x * k, y: p.y * k });
const dot2 = (p, q) => p.x * q.x + p.y * q.y;
const len = p => Math.hypot(p.x, p.y);
const norm = p => mul(p, 1 / (len(p) || 1e-9));
const up = (a, L) => ({ x: L * Math.sin(a * D2R), y: L * Math.cos(a * D2R) });
const down = (a, L) => ({ x: L * Math.sin(a * D2R), y: -L * Math.cos(a * D2R) });
const rot = (v, a) => { const c = Math.cos(a * D2R), s = Math.sin(a * D2R); return { x: v.x * c - v.y * s, y: v.x * s + v.y * c }; };
const hermite = (x0, x1, m0, m1, u) => { const u2 = u * u, u3 = u2 * u; return (2*u3 - 3*u2 + 1) * x0 + (u3 - 2*u2 + u) * m0 + (-2*u3 + 3*u2) * x1 + (u3 - u2) * m1; };
// Round 4: ease off softly near full extension so knees and elbows never snap straight; s = where the easing starts (share of a + b)
function ik2(root, target, a, b, bend, s = 0.965) {
  let d = sub(target, root); let dist = len(d);
  const Lr = a + b;
  if (dist > s * Lr) { const nd = Lr * (s + (1 - s) * (1 - Math.exp(-(dist / Lr - s) / (1 - s)))); d = mul(d, nd / dist); dist = nd; }
  if (dist < 1e-4) dist = 1e-4;
  const cosA = clamp((a*a + dist*dist - b*b) / (2*a*dist), -1, 1);
  const ang = Math.atan2(d.y, d.x) + bend * Math.acos(cosA);
  return { mid: { x: root.x + a * Math.cos(ang), y: root.y + a * Math.sin(ang) }, end: add(root, d) };
}
function spring(s, target, halfLife, dt) {
  const y = (4 * 0.69314718) / (halfLife + 1e-5) / 2;
  const j0 = s.x - target, j1 = s.v + j0 * y, e = Math.exp(-y * dt);
  s.x = e * (j0 + j1 * dt) + target; s.v = e * (s.v - j1 * y * dt);
  return s.x;
}
// The same spring following a moving target: the target's velocity is fed forward, so a steady motion is followed without lag and only
// changes of velocity are smoothed (the plain spring trails a falling hip by about 2v / y, which left the reaching foot short)
function springTrack(s, target, halfLife, dt) {
  const y = (4 * 0.69314718) / (halfLife + 1e-5) / 2;
  const gv = dt > 0 && s.g !== undefined ? (target - s.g) / dt : 0;
  const e0 = s.x - (s.g ?? target), j1 = (s.v - gv) + e0 * y, e = Math.exp(-y * dt);
  s.x = target + e * (e0 + j1 * dt); s.v = gv + e * ((s.v - gv) - j1 * y * dt); s.g = target;
  return s.x;
}

// ---------- Skeleton measured from the art (unit = thigh length U px; y up) ----------
const L = ART.landmarks;
const U = 240;
const R = k => ({ x: L[k][0] / U, y: -L[k][1] / U });
const dist = (a, b) => len(sub(R(a), R(b)));
// Characters (characters/<id>/; clips/FORMAT.md, "Characters and retargeting"): another body's art carries `character`, with the
// reference figure's landmarks (the first PSD's: the body the clips and walk-variants.json are written for). Its thigh is then the
// reference's (1 unit) times the ratio of the drawn thighs, KB (its leg over the reference's) scales the stand's feet, the walk's
// lengths and the hand, and REST_LEAN keeps the lean it is drawn with (a stoop) against the reference's drawing. The reference's own
// art has no `character`, and every number below stays as it was.
const CHAR = ART.character && ART.character.reference ? ART.character : null;
const shinOf = M => { const P = k => ({ x: M[k][0] / U, y: -M[k][1] / U }); return (len(sub(P('kneeN'), P('ankleN'))) + len(sub(P('kneeF'), P('ankleF')))) / 2; };
const thighPx = M => (Math.hypot(M.kneeN[0] - M.hip[0], M.kneeN[1] - M.hip[1]) + Math.hypot(M.kneeF[0] - M.hip[0], M.kneeF[1] - M.hip[1])) / 2;
const THIGH = CHAR ? thighPx(L) / thighPx(CHAR.reference.landmarks) : 1.0;
const SHIN = shinOf(L);
const LEG = THIGH + SHIN;
const KB = CHAR ? LEG / (1.0 + shinOf(CHAR.reference.landmarks)) : 1;
// The walk's and the run's lengths (walk-variants.json, in the reference's units) on this body's legs (airReach: a run's own)
const WALK_LENGTHS = ['stepLen', 'bias', 'biasSlope', 'lift', 'liftBase', 'bobAmp', 'hipSoft', 'airReach'];
const scaleWalk = W => Object.assign({}, W, Object.fromEntries(WALK_LENGTHS.filter(k => k in W).map(k => [k, W[k] * KB])));
const WALK_SETS = CHAR ? Object.fromEntries(Object.entries(VARIANTS).map(([k, W]) => [k, scaleWalk(W)])) : VARIANTS;
// The lean the body is drawn with against the reference's drawing, per spine bone (pelvis: hip -> waist, chest: waist -> neck base,
// neck: neck base -> head base; degrees, + forward): the stand and the walk keep it, so a body drawn stooped stands stooped.
// character.json's `stand.lean` ([pelvis, chest, neck]) replaces it.
const drawnLean = M => {
  const P = k => ({ x: M[k][0], y: -M[k][1] }), hip = P('hip'), neck = P('neckBase'), head = P('headBase');
  const mid = M.waist ? P('waist') : add(hip, mul(sub(neck, hip), 0.47)), a = (p, q) => Math.atan2(q.x - p.x, q.y - p.y) / D2R;
  return [a(hip, mid), a(mid, neck) - a(hip, mid), a(neck, head) - a(mid, neck)];
};
const REST_LEAN = !CHAR ? null : CHAR.stand && CHAR.stand.lean ? CHAR.stand.lean.slice() : drawnLean(L).map((v, i) => v - drawnLean(CHAR.reference.landmarks)[i]);
// The stand's hip height as a share of the leg (character.json `stand.hipHeight`; straighter knees towards 1)
const STAND_HIP = CHAR && CHAR.stand && CHAR.stand.hipHeight !== undefined ? CHAR.stand.hipHeight : 0.975;
// Foot: measured on the near shoe (the heel-strike one) in its own sole frame
const footDir = norm(sub(R('toeN'), R('heelN'))), footUp = { x: -footDir.y, y: footDir.x };
const footLen = len(sub(R('toeN'), R('heelN')));
const HEEL = dot2(sub(R('ankleN'), R('heelN')), footDir);
const ANK = dot2(sub(R('ankleN'), R('heelN')), footUp);
// The ball of the foot: 0.75 of the foot's length, until the step 2 toe split brings its own dot (landmark ballN)
const BALL = L.ballN ? dot2(sub(R('ballN'), R('heelN')), footDir) - HEEL : 0.75 * footLen - HEEL, TOE = L.ballN ? footLen - HEEL - BALL : 0.25 * footLen;
const restHip = R('hip'), restNeck = R('neckBase'), restHeadBase = R('headBase');
const torsoLen = len(sub(restNeck, restHip));
// The waist: the step 2 `waist` landmark (a character's pivots) or 0.47 of hip -> neck base
const PELVIS = L.waist ? len(sub(R('waist'), restHip)) : 0.47 * torsoLen, CHEST = L.waist ? len(sub(restNeck, R('waist'))) : 0.53 * torsoLen;
const restMid = L.waist ? R('waist') : add(restHip, mul(norm(sub(restNeck, restHip)), PELVIS));
const NECK = len(sub(restHeadBase, restNeck));
const HEADL = 0.25;
// The hand: from the wrist to the hand's end (a hand target with reach 'hand' lands it), 0.2 units on the reference: about the
// middle of the drawn hand, its palm (a hand on a knee or the head lands there)
const HAND = CHAR ? 0.2 * KB : 0.2;
const ARM = [
  { s: R('shoulderN'), e: R('elbowN'), w: R('wristN') },
  { s: R('shoulderF'), e: R('elbowF'), w: R('wristF') },
].map(a => ({ ...a, UARM: len(sub(a.e, a.s)), FARM: len(sub(a.w, a.e)) }));
// How far the drawn hand reaches past the wrist along the hand (its fingertips: 0.9 of its box's far corner along the forearm, as
// the pose maker measures it; 0.47 near and 0.44 far on the reference), per side; the lints find fingers in the ground with it
const HAND_TIP = [0, 1].map(i => {
  const name = i ? 'hand_far' : 'hand_near', im = (ART.parts && ART.parts[name]) || (ART.images && (ART.images[name] || ART.images[`${name}.relaxed`]));
  if (!im || !im.bbox) return 2.2 * HAND;
  const dir = norm(sub(ARM[i].w, ARM[i].e)), [x0, y0, x1, y1] = im.bbox;
  return 0.9 * Math.max(...[[x0, y0], [x1, y0], [x0, y1], [x1, y1]].map(([x, y]) => dot2(sub({ x: x / U, y: -y / U }, ARM[i].w), dir)));
});
// Attachment points in the chest frame (shoulders, scarf knot)
const frame = (o, tip) => { const e1 = norm(sub(tip, o)); return { o, e1, e2: { x: -e1.y, y: e1.x } }; };
const restChestF = frame(restMid, restNeck);
const toLocal = (F, p) => { const d = sub(p, F.o); return { a: dot2(d, F.e1), b: dot2(d, F.e2) }; };
const fromLocal = (F, l) => add(F.o, add(mul(F.e1, l.a), mul(F.e2, l.b)));
// Round 3: the art draws the far shoulder forward and low (that pose's perspective); in side view both shoulders share one point, otherwise the far hand always seems to reach forward
const shoulderLocal = [toLocal(restChestF, ARM[0].s), (l => ({ a: l.a, b: l.b - (CHAR ? 0.04 * KB : 0.04) }))(toLocal(restChestF, ARM[0].s))];
const knotLocal = toLocal(restChestF, R('scarfKnot'));
// A prop held (character.json `holds`; clips/FORMAT.md, "Characters and retargeting"): { hand: 'near', prop, tip: [x, y] (the
// prop's tip in the drawing, PSD px), pose: { stand, walk } each { uarm, farm, hand } (degrees, + counter-clockwise: forward) }.
// While a body holds a prop, its near arm keeps one pose against the chest, whatever the walk or a clip does with it: the drawn
// upper arm, forearm and hand (the hand with its prop) each turned by the pose's angle from the drawing, as the chest turns from
// the drawing; the stand's pose, the walk's while walking (the player blends them by its walk weight). Each is set so the tip rests
// on the ground at the lowest point of the body's bob there (tools/character_check.js holds). The prop is drawn rigidly
// with the hand (its slot is rigid on hand0); when the tip would go under the ground (a seated or crouching body, whose shoulder is
// lower), the hand with its prop turns forward about the wrist until the tip is on the ground, ahead of the hand. Only the near hand
// holds (version 1). The reference and every body without `holds` are unchanged.
const HOLD = CHAR && CHAR.holds ? CHAR.holds : null;
if (HOLD && HOLD.hand !== 'near') throw new Error(`holds.hand must be 'near' (version 1), not ${HOLD.hand}`);
const HOLD_TIP = HOLD ? { x: HOLD.tip[0] / U, y: -HOLD.tip[1] / U } : null;
const holdPose = q => ['uarm', 'farm', 'hand'].map(k => ((q && q[k]) || 0) * D2R);
const HOLD_POSE = HOLD ? [holdPose(HOLD.pose && HOLD.pose.stand), holdPose(HOLD.pose && HOLD.pose.walk)] : null;
const REST_CHEST_DIR = Math.atan2(restChestF.e1.y, restChestF.e1.x);
const rotR = (v, a) => { const c = Math.cos(a), s = Math.sin(a); return { x: v.x * c - v.y * s, y: v.x * s + v.y * c }; };
const wrapR = d => ((d % (2 * Math.PI)) + 3 * Math.PI) % (2 * Math.PI) - Math.PI;   // a turn in radians, in [-pi, pi)
// The held arm's segments from the shoulder at the chest's turn t (radians), w the walk's weight (0 the stand's pose, 1 the
// walk's): shoulder -> elbow, elbow -> wrist, the hand's direction, wrist -> tip
function holdSegments(t, w) {
  const A = ARM[0], q = [0, 1, 2].map(k => w ? lerp(HOLD_POSE[0][k], HOLD_POSE[1][k], w) : HOLD_POSE[0][k]);
  return { e: rotR(sub(A.e, A.s), t + q[0]), w: rotR(sub(A.w, A.e), t + q[1]),
    h: rotR(norm(sub(A.w, A.e)), t + q[2]), tip: rotR(sub(HOLD_TIP, A.w), t + q[2]) };
}
// How far the tip is over the ground (units) with the arm turned by `lift` (radians) about the shoulder, in the pose J
function holdOver(J, lift, w) {
  const t = Math.atan2(J.neck.y - J.spineMid.y, J.neck.x - J.spineMid.x) - REST_CHEST_DIR, g = holdSegments(t, w);
  const q = add(J.arm[0].shoulder, rotR(add(add(g.e, g.w), g.tip), lift));
  return q.y - groundY(q.x);
}
// The held arm on a pose J (its chest and near shoulder as they are): elbow, wrist and hand set, the bow cleared; J.held: the tip
// and the tilt (radians, + forward) the ground gave the hand about the wrist (0 when the tip is clear of it)
function holdArm(J, w) {
  if (!HOLD) return J;
  const a = J.arm[0], S = a.shoulder;
  const g = holdSegments(Math.atan2(J.neck.y - J.spineMid.y, J.neck.x - J.spineMid.x) - REST_CHEST_DIR, w);
  a.elbow = add(S, g.e);
  a.wrist = add(a.elbow, g.w);
  const over = t => { const q = add(a.wrist, rotR(g.tip, t)); return q.y - groundY(q.x); };
  let tilt = 0;
  if (over(0) < 0) {
    // the smallest forward turn of the hand about the wrist that puts the tip on the ground: steps of 0.1 rad to the first clear
    // one (at most 3.2), then halving
    let lo = 0, hi = 0;
    for (let k = 0; k < 32 && over(hi) < 0; k++) { lo = hi; hi += 0.1; }
    for (let k = 0; k < 40; k++) { const m = 0.5 * (lo + hi); if (over(m) < 0) lo = m; else hi = m; }
    tilt = hi;
  }
  a.hand = add(a.wrist, mul(rotR(g.h, tilt), HAND));
  a.bow = 0;
  J.held = { tip: add(a.wrist, rotR(g.tip, tilt)), tilt };
  return J;
}
// The turn about the shoulder (radians, + forward) that puts the held tip exactly on the ground in the pose J (negative: the tip is
// clear of it: the turn back that lowers it onto the ground, or -0.8 rad when none within that does). For calibrating `pose`.
function holdGap(J, w) {
  const under = holdOver(J, 0, w) < 0, dir = under ? 0.1 : -0.1;
  let lo = 0, hi = 0;
  for (let k = 0; k < 8 && (holdOver(J, hi, w) < 0) === under; k++) { lo = hi; hi += dir; }
  if ((holdOver(J, hi, w) < 0) === under) return under ? hi : -0.8;
  for (let k = 0; k < 50; k++) { const m = 0.5 * (lo + hi); if ((holdOver(J, m, w) < 0) === under) lo = m; else hi = m; }
  return hi;
}
// A planted prop (character.json `holds.plant`, version 2; Roger, 11 November 2026, of the older man: "前面那个手应该提起拐杖去走", the
// front hand lifts the cane and walks with it): { with: 'far' or 'near' (the leg it steps with), stance (the share of the walk's
// cycle its tip stands), ahead (PSD px: where the tip stands ahead of the walk's hip in the middle of its stance), lift (PSD px:
// the tip's height in the middle of its swing), tilt: [at the landing, at the lift] (degrees, + forward: the tip ahead of the hand),
// stand: { ahead (PSD px ahead of the stand's root), tilt } }. The tip is a third contact of the walk: it lands with that leg's heel
// strike, stays on its spot of the ground while the body moves over it (as a planted foot does: hipX - D p is constant through a
// cycle), leaning from the first tilt to the second, then lifts and swings one stride forward in an arc to land again; standing, it
// stays on one spot ahead of the stand's root (the stand's sway and the breath move the body, not the tip). The near arm reaches
// the grip by two-bone IK from the shoulder, the elbow on the drawn arm's side, the hand and the prop turned together to the prop's
// lean (plantArm); a shoulder that a clip takes too far lifts the tip a little, one that comes down onto the grip hands over to
// version 1's arm (holdArm). Without `plant`, version 1 as before.
const PLANT = HOLD && HOLD.plant ? (q => ({ side: q.with === 'near' ? 0 : 1, stance: q.stance, ahead: q.ahead / U, lift: q.lift / U,
  tilt: [q.tilt[0] * D2R, q.tilt[1] * D2R], stand: { ahead: q.stand.ahead / U, tilt: q.stand.tilt * D2R } }))(HOLD.plant) : null;
if (PLANT && !['far', 'near'].includes(HOLD.plant.with)) throw new Error(`holds.plant.with must be 'far' or 'near', not ${HOLD.plant.with}`);
if (PLANT && !(PLANT.stance > 0 && PLANT.stance < 1)) throw new Error(`holds.plant.stance must be between 0 and 1, not ${HOLD.plant.stance}`);
// The prop from the hand's grip (the drawn wrist) to its tip: its length and its drawn direction (radians)
const PROP = HOLD ? sub(HOLD_TIP, ARM[0].w) : null, PROP_LEN = PROP ? len(PROP) : 0, PROP_DIR = PROP ? Math.atan2(PROP.y, PROP.x) : 0;
// The planted arm: where the grip at the plan's lean would be further from the shoulder than PLANT_REACH[1] less PLANT_SOFT of the
// arm's length, the prop leans towards the lean that puts its grip nearest the shoulder (in line with it), by e² / (e² + k²) of the
// way for an excess e, k PLANT_SOFT of the arm: it eases in, so the lean never jumps; the arm reaches the grip by ik2 with its soft
// reach from PLANT_REACH[1] (the elbow never snaps straight), so a shoulder further from the tip than the prop and the arm together
// lifts the tip a little off its spot instead (a crouch keeps the prop planted, the hand on its top). Where the grip comes nearer
// the shoulder than PLANT_REACH[0] of the arm (the elbow folded to its limit), or the shoulder nearer the tip than the prop less the
// reach, the arm fades into version 1's, over PLANT_FOLD of the arm and PLANT_BAND (units).
const PLANT_REACH = [0.2, 0.96], PLANT_SOFT = 0.05, PLANT_FOLD = 0.1, PLANT_BAND = 0.15;
// The elbow's side as the near arm is drawn: +1 counter-clockwise of shoulder -> wrist (ik2's bend)
const HOLD_FOLD = (A => (A.w.x - A.s.x) * (A.e.y - A.s.y) - (A.w.y - A.s.y) * (A.e.x - A.s.x) > 0 ? 1 : -1)(ARM[0]);
// Where the planted tip is meant to be, { x (world), lift (above the ground there), tilt (radians) }: walking, at the gait's hipX
// and phase with the stride D; standing, ahead of the stand's root hipX
function plantPlan(walking, hipX, phase, D) {
  if (!walking) return { x: hipX + PLANT.stand.ahead, lift: 0, tilt: PLANT.stand.tilt };
  const p = (phase + (PLANT.side ? 0.5 : 0)) % 1, b = PLANT.stance, t0 = PLANT.tilt[0], t1 = PLANT.tilt[1];
  const x = hipX - D * p + PLANT.ahead + 0.5 * D * b;   // where it landed this cycle (`ahead` of the hip in the stance's middle)
  if (p < b) return { x, lift: 0, tilt: t0 + (t1 - t0) * (p / b) };
  // the swing: forward one stride (no speed at either end), lifted, the lean back to the landing's at the stance's rate at both ends
  const u = (p - b) / (1 - b), m = (t1 - t0) / b * (1 - b);
  return { x: x + D * smoother(u), lift: PLANT.lift * bump(u), tilt: hermite(t1, t0, m, m, u) };
}
// What an old man does with his stick when he sits on the ground (RigSkeleton, SeatedCane.swift; Roger, 14 November 2026): seated it
// leans on his near shoulder. seatTipX: the tip stands just beyond the toes of the foremost foot, never further ahead than where the
// stick, taut (less SEAT_TIP_MARGIN), still reaches the shoulder's rest point. The shaft lies on the rest point, SEAT_REST_ALONG of
// the way from the shoulder's joint to the base of the neck; what is left of the stick's length runs on past the shoulder behind the
// neck, where the collar and the head (drawn after the stick) cover it. plantSeated: in the lowering the tip is set there in the beat
// before the hips go back (`seat.engage`, the hip target's weight: lifted in an arc) and stays; while the hips are high it is no
// further from the shoulder than the arm can reach the stick; the stick's top travels the circle round the tip to the line over the
// shoulder early (by the time the hips are about half way down), leaning on towards the shoulder where the arm could not reach the
// top; the hand keeps the stick the whole way (the handle while he stands, down the shaft as he sinks, never above the middle of the
// chest once he is down); the rise is the reverse; seated the near arm is the clips' when they bring that hand to the chest
// (`seat.release`: the book), and the stick stays on the shoulder either way.
const SEAT_HAND_CEILING = 0.5, SEAT_REST_ALONG = 0.05, SEAT_TIP_GAP = 0.03, SEAT_TIP_MARGIN = 0.15, SEAT_KNEE_UP = 0.07, SEAT_ARM_FAR = 0.9, SEAT_HAND_BELOW = 0.12;
const SEAT_LEAN = [2.3, 1.4], SEAT_TIP_REACH = 0.8, SEAT_PIN_HEIGHT = 1.1, SEAT_HAND_DOWN = [1.0, 0.6];
// How far over the ceiling (units) the hand on the shaft would be for it to come off all the way to the knee; below that it is held on
// the ceiling's line between the two (17 November 2026, the merge; 0.03 before: the hand jumped 178 PSD px in a frame as the older man
// rose on the steep tier, 31 as his chest dropped in the seated doze). FigureRig's RigSkeleton.seatHandOff.
const SEAT_HAND_OFF = 0.4;
function seatRest(J) {
  const sh = J.arm[0].shoulder;
  return { x: sh.x + (J.neck.x - sh.x) * SEAT_REST_ALONG, y: sh.y + (J.neck.y - sh.y) * SEAT_REST_ALONG };
}
// The toes of a foot (world x): the shoe's front end, from the ankle along the sole.
function toeX(leg) { return leg.ankle.x + (BALL + TOE) * Math.cos(leg.pitch) + ANK * Math.sin(leg.pitch); }
function seatTipX(J) {
  if (!PLANT || !(PROP_LEN > 0)) return null;
  const toes = Math.max(toeX(J.leg[0]), toeX(J.leg[1])) + SEAT_TIP_GAP;
  const R = seatRest(J), t = groundY(1) - groundY(0), ru = R.y - t * R.x, disc = (1 + t * t) * PROP_LEN * PROP_LEN - ru * ru;
  if (!(disc > 0)) return toes;
  const delta = (t * ru + Math.sqrt(disc)) / (1 + t * t);
  return Math.min(toes, R.x + delta - SEAT_TIP_MARGIN);
}
// The furthest the tip may stand (world x) for a shoulder at sh, on ground rising by t with the tip lifted by `lift`: the stick's
// length and SEAT_TIP_REACH of the arm from the shoulder.
function seatTipCap(sh, t, lift) {
  const A = ARM[0], far = PROP_LEN + SEAT_TIP_REACH * (A.UARM + A.FARM), ry = lift - sh.y;
  const a = 1 + t * t, b = -2 * sh.x + 2 * t * ry, c = sh.x * sh.x + ry * ry - far * far, disc = b * b - 4 * a * c;
  return disc > 0 ? (-b + Math.sqrt(disc)) / (2 * a) : sh.x;
}
// How far down the shaft the hand holds the stick (units from the top)
function handOnShaft(top, along, length, shoulder, reach, upper, fore, knee, share, axis, ceiling) {
  let s = Math.min(length, Math.max(0, (knee.x - top.x) * along.x + (knee.y - top.y) * along.y)) * share;
  if (along.y < -1e-9) s = Math.max(s, (top.y - (shoulder.y - SEAT_HAND_BELOW * reach)) / -along.y);
  // below the ceiling: the hand's height along the trunk, (top - shoulder).axis + s along.axis, at most -ceiling
  const drop = along.x * axis.x + along.y * axis.y;
  if (drop < -1e-9) s = Math.max(s, (ceiling + (top.x - shoulder.x) * axis.x + (top.y - shoulder.y) * axis.y) / -drop);
  // where the top of the stick is nearer the shoulder than the elbow can fold (60 degrees), the hand holds it further down, by how far
  // the top is inside that (so the hand never jumps)
  const near = Math.sqrt(upper * upper + fore * fore - upper * fore), vv = Math.hypot(top.x - shoulder.x, top.y - shoulder.y);
  const bb = (top.x - shoulder.x) * along.x + (top.y - shoulder.y) * along.y, inside = near * near - vv * vv + bb * bb;
  if (inside > 0) s = Math.max(s, ramp(near - vv, 0, 0.4 * near) * Math.max(0, -bb + Math.sqrt(inside)));
  const v = sub(top, shoulder), b = v.x * along.x + v.y * along.y, far = SEAT_ARM_FAR * reach, disc = b * b - (v.x * v.x + v.y * v.y) + far * far;
  if (disc >= 0) { const root = Math.sqrt(disc); s = Math.min(-b + root, Math.max(-b - root, s)); } else s = -b;
  return Math.min(length, Math.max(0, s));
}
function releaseArm(J, free, w) {
  if (!(w > 0)) return;
  const h = J.arm[0], m = (p, q) => ({ x: p.x + (q.x - p.x) * w, y: p.y + (q.y - p.y) * w });
  J.arm[0] = { ...h, elbow: m(h.elbow, free.elbow), wrist: m(h.wrist, free.wrist), hand: m(h.hand, free.hand), bow: h.bow + (free.bow - h.bow) * w };
}
function plantSeated(J, q, seat, w) {
  if (!seat || !(seat.engage > 0) || !PLANT || !q) return plantArm(J, q, w);
  const free = { ...J.arm[0] }, e = seat.engage, L = PROP_LEN, A = ARM[0], reach = A.UARM + A.FARM, sh = J.arm[0].shoulder;
  // How far down he is: the hips' height over the ground, from standing (2.25) to the seat (0.45).
  const height = J.hip.y - groundY(J.hip.x);
  // The tip: from the stand's spot to the seat's, lifted in an arc over the way; while the hips are high no further from the shoulder
  // than the arm can reach the stick (the shoulder goes back before it goes down).
  const h = PLANT.lift, dx = seat.tipX - q.x;
  let x = lerp(q.x, seat.tipX, e);
  const lift = lerp(q.lift, 0, e) + 4 * e * (1 - e) * h * dx * dx / (dx * dx + h * h);
  const capped = ramp(height, SEAT_PIN_HEIGHT, SEAT_PIN_HEIGHT + 0.2);
  x = lerp(x, Math.min(x, Math.max(q.x, seatTipCap(sh, groundY(1) - groundY(0), lift))), capped);
  const tip = { x, y: groundY(x) + lift };
  const sink = smoother(1 - ramp(height, 0.45, 2.25)), lean = smoother(1 - ramp(height, SEAT_LEAN[1], SEAT_LEAN[0]));
  // The stick's lean: towards the line over the shoulder's rest point (the top on the circle round the tip), as the hips go down; where
  // the arm could not reach the top at that lean, the stick leans on towards the shoulder (as plantArm's does).
  const rest = seatRest(J), toRest = norm(sub(rest, tip)), aim = { x: tip.x + toRest.x * L, y: tip.y + toRest.y * L };
  const seated = Math.atan2(tip.x - aim.x, aim.y - tip.y);
  let tilt = lerp(q.tilt, seated, lean);
  const dv = sub(tip, sh), r0 = len(sub({ x: tip.x - L * Math.sin(tilt), y: tip.y + L * Math.cos(tilt) }, sh));
  const kk = PLANT_SOFT * reach, hi = PLANT_REACH[1] * reach - kk;
  if (r0 > hi) { const o = r0 - hi; tilt += wrapR(Math.atan2(dv.x, -dv.y) - tilt) * (o * o / (o * o + kk * kk)); }
  plantArm(J, { x, lift, tilt }, w);
  const planted = J.held ? J.held.planted : 0, wr = J.arm[0].wrist, f = lean > 0 || sink > 0 || !(planted >= 1) ? tilt : Math.atan2(tip.x - wr.x, wr.y - tip.y);
  const top = { x: tip.x - L * Math.sin(f), y: tip.y + L * Math.cos(f) };
  J.cane = { tip, grip: top };
  const along = { x: (tip.x - top.x) / L, y: (tip.y - top.y) / L };
  const trunk = sub(sh, J.hip), axis = norm(trunk), ceiling = SEAT_HAND_CEILING * len(trunk), knee = { x: J.leg[0].knee.x, y: J.leg[0].knee.y + SEAT_KNEE_UP };
  const s = handOnShaft(top, along, L, sh, reach, A.UARM, A.FARM, knee, sink, axis, ceiling);
  if (s > 1e-9 || sink > 0 || lean > 0 || !(planted >= 1)) {
    let g = { x: top.x + along.x * s, y: top.y + along.y * s };
    // Where the arm cannot reach below the ceiling along the shaft (a shallow shaft on a steep slope), the hand comes off it by how far
    // it would be over the ceiling and rests under the shaft on the ceiling's line, forward of the shoulder as far as the knee, never
    // nearer than the elbow can fold: on the knee itself.
    const over = (g.x - sh.x) * axis.x + (g.y - sh.y) * axis.y + ceiling;
    if (over > 0) {
      const forward = { x: axis.y, y: -axis.x }, near = Math.sqrt(A.UARM * A.UARM + A.FARM * A.FARM - A.UARM * A.FARM);
      const level = Math.sqrt(Math.max(0, near * near - ceiling * ceiling)), reach9 = 0.9 * reach;
      const far = Math.max(level, reach9 * reach9 - ceiling * ceiling > 0 ? Math.sqrt(reach9 * reach9 - ceiling * ceiling) : level);
      const ahead = Math.min(far, Math.max(level, (knee.x - sh.x) * forward.x + (knee.y - sh.y) * forward.y));
      const rest = { x: sh.x - axis.x * ceiling + forward.x * ahead, y: sh.y - axis.y * ceiling + forward.y * ahead }, k = ramp(over, 0, SEAT_HAND_OFF);
      // (only once he is down: in the lowering the hand stays on the shaft, where the arm reaches; held on the ceiling's line, then off
      // towards the knee by how far over it the shaft would put it)
      const down = smoother(1 - ramp(height, SEAT_HAND_DOWN[1], SEAT_HAND_DOWN[0])), g1 = { x: g.x - axis.x * over * down, y: g.y - axis.y * over * down };
      g = { x: g1.x + (rest.x - g1.x) * k * down, y: g1.y + (rest.y - g1.y) * k * down };
    }
    const r = ik2(sh, g, A.UARM, A.FARM, HOLD_FOLD, PLANT_REACH[1]), turn = f - Math.PI / 2 - PROP_DIR;
    J.arm[0].elbow = r.mid; J.arm[0].wrist = r.end; J.arm[0].hand = add(r.end, mul(rotR(norm(sub(A.w, A.e)), turn), HAND));
  }
  releaseArm(J, free, seat.release);
}
// The planted arm on a pose J (its chest and near shoulder as they are) for a plan q (plantPlan's, or the player's blend of two),
// w the walk's weight for version 1's arm under it. J.held gains `planted` (1: the tip on its spot; 0: version 1's arm) and `lean`.
function plantArm(J, q, w) {
  holdArm(J, w);
  if (!PLANT || !q) return J;
  const a = J.arm[0], S = a.shoulder, A = ARM[0], reach = A.UARM + A.FARM, far = PLANT_REACH[1] * reach, near = PLANT_REACH[0] * reach;
  const T = { x: q.x, y: groundY(q.x) + q.lift }, D = sub(T, S), d = len(D);
  // The grip with the prop leaning by f; the lean that puts it nearest the shoulder (g, the prop in line with it)
  const grip = f => ({ x: T.x - PROP_LEN * Math.sin(f), y: T.y + PROP_LEN * Math.cos(f) });
  const W0 = grip(q.tilt), r0 = len(sub(W0, S));
  const wp = smoother((d - (PROP_LEN - far)) / PLANT_BAND) * smoother((r0 - near) / (PLANT_FOLD * reach));
  J.held.planted = wp;
  if (!(wp > 0)) return J;
  const g = Math.atan2(D.x, -D.y), k = PLANT_SOFT * reach, hi = far - k;
  let f = q.tilt;
  if (r0 > hi) { const e = r0 - hi; f += wrapR(g - f) * (e * e / (e * e + k * k)); }
  const s = ik2(S, grip(f), A.UARM, A.FARM, HOLD_FOLD, PLANT_REACH[1]), turn = f - Math.PI / 2 - PROP_DIR, along = norm(sub(A.w, A.e));
  if (wp >= 1) {
    a.elbow = s.mid; a.wrist = s.end; a.hand = add(s.end, mul(rotR(along, turn), HAND));
    J.held = { tip: add(s.end, rotR(PROP, turn)), tilt: 0, planted: 1, lean: f };
    return J;
  }
  // Partly planted: each segment's angle between version 1's and the planted arm's; the tip kept on or over the ground (as version 1)
  const ang = v => Math.atan2(v.y, v.x), mix = (p0, p1) => p0 + wrapR(p1 - p0) * wp;
  const ue = mix(ang(sub(a.elbow, S)), ang(sub(s.mid, S))), fw = mix(ang(sub(a.wrist, a.elbow)), ang(sub(s.end, s.mid)));
  const hd = mix(ang(sub(a.hand, a.wrist)), ang(along) + turn) - ang(along);
  a.elbow = add(S, { x: A.UARM * Math.cos(ue), y: A.UARM * Math.sin(ue) });
  a.wrist = add(a.elbow, { x: A.FARM * Math.cos(fw), y: A.FARM * Math.sin(fw) });
  const over = t => { const p = add(a.wrist, rotR(PROP, hd + t)); return p.y - groundY(p.x); };
  let tilt = 0;
  if (over(0) < -1e-9) {
    let lo = 0, hi = 0;
    for (let k = 0; k < 32 && over(hi) < 0; k++) { lo = hi; hi += 0.1; }
    for (let k = 0; k < 40; k++) { const m = 0.5 * (lo + hi); if (over(m) < 0) lo = m; else hi = m; }
    tilt = hi;
  }
  a.hand = add(a.wrist, mul(rotR(along, hd + tilt), HAND));
  J.held = { tip: add(a.wrist, rotR(PROP, hd + tilt)), tilt, planted: wp, lean: f };
  return J;
}
// The far arm still (character.json `arms.far`: 'still'; Roger, 11 November 2026: "老人背后的那个手不用动", the older man's back hand
// need not move): in the walk and the stand the far arm keeps its drawn pose against the chest (the drawn upper arm, forearm and
// hand turned as the chest turns from the drawing), with no swing, follow-through or bow; the player retargets its clips against
// this stand, so a clip moves the far arm from there, and a clip with a far-hand target (the head scratch, shading the eyes)
// reaches it as before. 'swing', the default, swings it with the walk.
const FAR_ARM = CHAR && CHAR.arms && CHAR.arms.far !== undefined ? CHAR.arms.far : 'swing';
if (!['swing', 'still'].includes(FAR_ARM)) throw new Error(`arms.far must be 'swing' or 'still', not ${FAR_ARM}`);
const FAR_STILL = FAR_ARM === 'still';
// Where the feet sit ahead of the hip on the ground (character.json `seat.feetAhead`: front, back; PSD px), in units, or null: the reference's seat scaled by the leg
const SEAT_FEET = CHAR && CHAR.seat && CHAR.seat.feetAhead ? { front: CHAR.seat.feetAhead[0] / U, back: CHAR.seat.feetAhead[1] / U } : null;
// The drawn far arm from the shoulder S on a chest turned by t (radians) from the drawing
function stillArm(S, t) {
  const A = ARM[1], elbow = add(S, rotR(sub(A.e, A.s), t)), wrist = add(elbow, rotR(sub(A.w, A.e), t));
  return { shoulder: S, elbow, wrist, hand: add(wrist, mul(rotR(norm(sub(A.w, A.e)), t), HAND)), bow: 0 };
}
const restTailDir = norm(sub(R('scarfTip'), R('scarfKnot')));
const tailLen = len(sub(R('scarfTip'), R('scarfKnot')));
// The art's head is the head at 'level body, Steady, walking'
const REST_HEAD = (0.15 * SPINE_MAX + 2 + 5 * 0.3 + ART_LEAN) * HEAD_KEEP - 3;
// The crown (the hair's top, landmark `crown`; PSD px 288 on the first PSD) and the figure's height in the art, sole to crown
const CROWN_Y = L.crown ? L.crown[1] : 288;
const FIG_H = (Math.max(L.heelN[1], L.toeN[1], L.heelF[1], L.toeF[1]) - CROWN_Y) / U;
// The head's size (head base to crown), which a hand target in the head's space scales by on another body
const HEAD_SIZE = (L.headBase[1] - CROWN_Y) / U;
// Rig v2 rest values. The waist is the joint between pelvis and chest (spineMid): the walk's lean splits hip / waist / neck.
const REST_CHEST = Math.atan2(restNeck.x - restMid.x, restNeck.y - restMid.y) / D2R;          // the chest's axis from straight up
const REST_UARM0 = Math.atan2(ARM[0].e.x - ARM[0].s.x, ARM[0].s.y - ARM[0].e.y) / D2R + REST_CHEST;   // the near upper arm against the chest
// The eye (the pupil in the first PSD, or the step 2 landmark `eye`), whose gaze is level when the head is at REST_HEAD
const REST_EYE = L.eye ? R('eye') : { x: 1000 / U, y: -441 / U };
// Head look-at: the neck takes this share of the turn; the head's axis stays within [up, down] degrees of the chest's; past the
// upper limit by eyeUp degrees the eyes look up (the eye.up attachment); a target behind the face fades out (no yaw in 2-D)
const LOOK = { neck: 0.4, up: -55, down: 45, eyeUp: 8, behind: [100, 140] };
// Hair tufts (P2) turn about their roots (step 2 dots tuftBack, tuftFront; until then points at the back and the front of the hair)
const TUFT_ROOT = [L.tuftBack ? R('tuftBack') : { x: 850 / U, y: -372 / U }, L.tuftFront ? R('tuftFront') : { x: 1030 / U, y: -330 / U }];

// ---------- Ground ----------
let slopeDeg = SLOPE[state.slope].deg, slopeShown = slopeDeg;
const groundY = x => x * Math.tan(slopeShown * D2R);

// ---------- Gait (round 4: position, velocity and acceleration continuous at every transition, removing the once-per-step hitch) ----------
const smoother = x => { x = clamp(x, 0, 1); return x * x * x * (x * (6 * x - 15) + 10); };   // quintic ease: zero velocity and acceleration at both ends
const bump = u => 16 * u * u * (1 - u) * (1 - u);   // foot lift: zero height and velocity at both ends
// The run's lift (9 November 2026): u^2 (1 - u)^n peaking at `peak` of the swing (n = 2 (1 - peak) / peak), so the heel rises behind
// the body early in the swing and the foot comes through low before it reaches forward; zero height and velocity at both ends, its
// top 1. At 0.5 it is the walk's bump, and a gait without `liftPeak` (every walk set) uses `bump` itself.
const liftCurve = (u, peak) => { if (peak === undefined || peak === 0.5) return bump(u); const n = 2 * (1 - peak) / peak;
  return u * u * Math.pow(1 - u, n) / (peak * peak * Math.pow(1 - peak, n)); };
// ---------- The run (9 November 2026; README, "The run") ----------
// A run is a walk parameter set (walk-variants.json `runs`, its lengths in the reference's units like the walks') with a flight phase
// (beta, the stance's share, under 0.5) and eight keys of its own, each absent from the walk sets, where its default leaves the walk's
// arithmetic as it was: liftPeak (where the swing's lift peaks; 0.5 the walk's bump), cadenceGain (the share of the spirit's cadence
// change it takes; 1 the walk's), leanSlope (forward lean per degree of slope; 0.3 the walk's), strideSlope (the step shortens by
// this share per unit tangent of the slope, uphill and down; 0 the walk's), armOffset (degrees the arm swing's centre moves forward; 0
// the walk's), airReach (below, `airEase`; 0 the walk's), followThrough (below; 1 the walk's) and armLead (below; 0 the walk's).
// `running` plays RUN_SETS[state.run], `walking` WALK_SETS[state.walk].
const RUN_SETS = CHAR ? Object.fromEntries(Object.entries(WALKS.runs || {}).map(([k, W]) => [k, scaleWalk(W)])) : (WALKS.runs || {});
const GAIT_DEFAULTS = { liftPeak: 0.5, cadenceGain: 1, leanSlope: 0.3, strideSlope: 0, armOffset: 0, airReach: 0, followThrough: 1, armLead: 0,
  leanHip: SPLIT[0], wristDrop: 0 };
// leanHip and wristDrop (two more keys only a run may have, 18 November 2026, Roger: "目前跑步姿势完全不自然要改"; clips/TUNING-LOG.md;
// no run set uses them until he picks one): leanHip is the pelvis's share of the lean (SPLIT[0], 0.35, the walk's; the chest takes
// what the pelvis and the chest share less it, the neck its own), so a run can lean its whole trunk from the hip instead of bending
// the coat at the waist (with the walk's split a larger lean tips the chest and leaves the coat's hem where it was); wristDrop is
// degrees the hand hangs below the forearm's line (0 the walk's), a relaxed runner's hand instead of her open hand pointing ahead
// along a level forearm. A set without them (every walk set, and every run until one adopts them) takes the arithmetic as it was.
// followThrough (a run's seventh key; 1 the walk's): the share of the arm's swing speed the forearm's and wrist's follow-through and
// the arm's bow read. The run's arm swings twice as fast as the walk's, which would hold them at their limits half the time and
// kink where they reach them.
// armLead (a run's eighth key, 9 November 2026, docs/research/2026-11-09-run-arms.md; 0 the walk's): the share of the arm's and the
// elbow's springs' lag that their targets lead by, with their amplitudes raised by the same share of what the springs lose. The
// springs (half-lives ARM_HALF_LIFE and ELBOW_HALF_LIFE) trail a swing at the run's cadence by 49° and 60° of the cycle and keep 83 %
// and 75 % of it: the near arm reached the back of its swing 0.13 of a cycle after the near foot landed, and the elbow bent most as
// the arm was already swinging back (the hand rose at the front and came back high, a paddling loop). With armLead 1 the arm swings
// against the legs as a runner's does, furthest back as its own side's foot lands, by armAmp degrees, and the elbow bends most at
// the front of the swing, by elbowSwing. The springs stay: they smooth every change into and out of the swing as before.
const ARM_HALF_LIFE = 0.07, ELBOW_HALF_LIFE = 0.09;
// The gait the arms' targets read (`solve`): the gait in force W, or, while a change of gait to or from a run (a gait with armLead)
// is under way, the change ARMS_AHEAD seconds further on, that lead built up over the change's first ARMS_AHEAD_IN (smoother, so
// the targets start from the gait in force without a step). Read on time, the arms' springs (trailing a moving target by 2 / y:
// 0.10 and 0.13 s) folded the elbows from the walk's 14-30° to the run's 80-93° late in the change, just as the run's quicker
// swing came in: a hand at the front of its swing moved 86 px in a 30 fps frame (the run's own fastest point 66, the change before
// the run's arms 80). Ahead, the arms bend and pick up the new swing a little before the legs, as a runner's arms lead the break
// into a run: 75 px (docs/research/2026-11-09-run-arms.md). Every other change (one walk set to another) reads the gait in force.
const ARMS_AHEAD = 0.2, ARMS_AHEAD_IN = 0.15;
function armGait(W) {
  if (G.k >= 1 || !G.from || !(G.from.armLead || G.set.armLead)) return W;
  return gaitAt(Math.min(1, G.k + ARMS_AHEAD / GAIT_CHANGE * smoother(G.k / ARMS_AHEAD_IN)));
}
// A critically damped spring of this half-life (`spring`) driven by a sine of period T seconds: its lag (cycles) and the factor its
// amplitude is lost by (y^2 / (y^2 + w^2), as 1 + w^2 / y^2 the factor that restores it)
function springLag(halfLife, T) {
  const y = (4 * 0.69314718) / (halfLife + 1e-5) / 2, w = 2 * Math.PI / T;
  return { cycles: Math.atan(w / y) / Math.PI, gain: 1 + (w * w) / (y * y) };
}
// airReach (a run's sixth key; 0 the walk's): how far (units) a foot in the air stops holding the hip down (the hip stays within reach
// of both feet), most of the swing: the leg carries a foot it cannot reach, so the hip rises through the flight instead of being held
// to a foot reaching for the ground ahead; the hold comes back over the swing's first 30 % and its last 12 %, so the trailing leg
// pushes off straight and the landing foot reaches the ground.
const airEase = u => smoother(u / 0.3) * smoother((1 - u) / 0.12);
// A change of gait (walk <-> run, or one walk set to another) while moving eases the old set into the new one, key by key, over
// GAIT_CHANGE seconds (smoother): the speed, the cadence, the stance's share, the lift, the lean and the arms change together, the
// phase runs on (no stride stutters), and the feet on the ground stay where they landed (`anchored`, below).
const GAIT_CHANGE = 0.7;
// The gait's numbers on the current slope (the solver's `cfg`): cycle T (s), hip travel D per cycle, stance share beta, swing lift,
// heel-strike bias, c0 (where the heel lands ahead of the hip), the roll, and the lift's peak. Every walk set gets exactly the
// arithmetic the walk always had.
function gaitCfg(W, B, P, th) {
  const T = state.loopT || (W.cadenceGain === undefined ? W.cycle / P.cad : W.cycle / (1 + W.cadenceGain * (P.cad - 1)));
  const stepLen = W.stepLen * W.stride * B.s;
  const D = W.strideSlope ? 2 * stepLen * Math.cos(th * D2R) * (1 - W.strideSlope * Math.abs(Math.tan(th * D2R))) : 2 * stepLen * Math.cos(th * D2R);
  const cfg = { T, D, beta: W.beta, lift: W.lift * P.lift + W.liftBase, bias: W.bias + W.biasSlope * Math.tan(th * D2R),
    rollIn: W.rollIn, heelRise: W.heelRise, strike: W.strike, push: W.push, liftPeak: W.liftPeak };
  cfg.c0 = 0.5 * cfg.D * cfg.beta + cfg.bias;
  return cfg;
}
// Two gaits mixed key by key, w of the way from a to b (a key one of them lacks reads GAIT_DEFAULTS; a flag or a name is b's from
// halfway)
function gaitMix(a, b, w) {
  const o = {};
  for (const k of new Set([...Object.keys(a), ...Object.keys(b)])) {
    const x = a[k] ?? GAIT_DEFAULTS[k], y = b[k] ?? GAIT_DEFAULTS[k];
    o[k] = typeof x === 'number' && typeof y === 'number' ? x + (y - x) * w : w < 0.5 ? x : y;
  }
  return o;
}
// Stance: heel strike rolls onto the flat foot, then the heel rises and the foot pivots on the ball; returns ankle, foot pitch and toe bend.
// anchor (a change of gait, below): the heel's flat point along x where the foot landed, instead of where the constant gait puts it.
function stance(p, hipX, cfg, anchor) {
  const th = slopeShown, { D, beta } = cfg;
  const c0 = 0.5 * D * beta + cfg.bias, fl = HEEL + BALL;
  const along = { x: Math.cos(th * D2R), y: Math.sin(th * D2R) };
  const u = p / beta;
  const hx = anchor === undefined || anchor === null ? hipX + c0 - D * beta * u : anchor;
  const heelG = { x: hx, y: groundY(hx) };
  if (u < cfg.heelRise) {
    const pitch = th + cfg.strike * (1 - smoother(u / cfg.rollIn));
    return { ankle: add(heelG, rot({ x: HEEL, y: ANK }, pitch)), pitch, toe: 0 };
  }
  // Heel rise: starts from rest (quadratic) and reaches its fastest turn at toe-off, where swing takes over
  const k = (u - cfg.heelRise) / (1 - cfg.heelRise);
  const lift = cfg.push * k * k;
  const ball = add(heelG, mul(along, fl));
  return { ankle: add(ball, rot({ x: -BALL, y: ANK }, th + lift)), pitch: th + lift, toe: -lift };   // toe stays on the ground
}
function legFoot(p, hipX, cfg) {
  const th = slopeShown, { D, beta, lift } = cfg, tn = Math.tan(th * D2R);
  if (p < beta) return stance(p, hipX, cfg);
  // Swing: ankle position relative to the hip (x) and to the ground (y), and foot pitch, are Hermite curves;
  // they start with the toe-off position and velocity and land with the ankle at rest in the world, so lift-off and landing have no kink
  const u = (p - beta) / (1 - beta), sw = 1 - beta, h = 1e-3;
  const hipAtOff = hipX - D * (p - beta);
  const s0 = stance(beta - 1e-6, hipAtOff, cfg), s1 = stance(beta - 1e-6 - h, hipAtOff, cfg);
  const dAx = (s0.ankle.x - s1.ankle.x) / h, dAy = (s0.ankle.y - s1.ankle.y) / h, dP = (s0.pitch - s1.pitch) / h;
  const start = { x: s0.ankle.x - hipAtOff, y: s0.ankle.y - groundY(s0.ankle.x) };
  const vStart = { x: dAx * sw, y: (dAy - tn * dAx) * sw };   // derivative with the hip fixed = velocity relative to the hip; then per unit u
  const c0 = 0.5 * D * beta + cfg.bias, pE = th + cfg.strike;
  const g = rot({ x: HEEL, y: ANK }, pE);
  const endP = { x: c0 + g.x, y: g.y - tn * g.x };
  const rx = hermite(start.x, endP.x, vStart.x, -D * sw, u);
  const ry = hermite(start.y, endP.y, vStart.y, 0, u) + lift * liftCurve(u, cfg.liftPeak);
  const ax = hipX + rx;
  return { ankle: { x: ax, y: groundY(ax) + ry }, pitch: hermite(s0.pitch, pE, dP * sw, 0, u), toe: s0.toe * (1 - smoother(u / 0.35)), air: u };
}

// ---------- A change of gait: the gait in force (G) and the feet where they landed (F) ----------
// The constant gait places a standing foot at hipX + c0 - D p and lifts it at p = beta, which stays right only while D, beta and the
// cycle stay as they are. From the start of a change of gait until each foot has landed once after it (`anchored`):
// - a foot on the ground stands at the heel point it landed on (F[i].anchor, along x), and its roll (heel strike, flat foot, heel
//   rise) runs by how far the hip has passed it against how far the gait in force carries the hip over a stance (D beta): it lifts
//   where the gait in force would lift it, so no foot is left behind out of reach (a run's short stance turning into the walk's long
//   one) or lifted before its time;
// - a foot leaving the ground starts its swing from where it is, at the speed it has (its take-off, F[i].swing), and swings until
//   the phase lands it, at the gait's landing point (half a cycle after the other foot, as always), at rest in the world.
// With a constant gait these are the constant gait's own positions and times (legFoot), so once each foot has landed after the change
// the solver goes back to legFoot.
const G = { set: null, from: null, k: 1 };
const F = [0, 1].map(() => ({ p: null, anchor: null, swing: null, clean: false }));
let anchored = false;
// How the gait in force changes while a change of gait is under way, per second: the landing point c0 and the stance's length D beta;
// and the gait RATE_DT seconds before (`before`). A constant gait: zero rates, `before` the gait itself.
const RATE_DT = 1e-3;
const gaitAt = k => (k >= 1 ? G.set : gaitMix(G.from, G.set, smoother(k)));
function gaitRates(cfg, B, P, th) {
  if (G.k >= 1 || !G.from) return { c0: 0, reach: 0, before: cfg, dt: RATE_DT, moving: false };
  const k0 = Math.max(0, G.k - RATE_DT / GAIT_CHANGE), k1 = Math.min(1, G.k + RATE_DT / GAIT_CHANGE);
  const a = gaitCfg(gaitAt(k0), B, P, th), b = gaitCfg(gaitAt(k1), B, P, th), per = 1 / ((k1 - k0) * GAIT_CHANGE);
  return { c0: (b.c0 - a.c0) * per, reach: (b.D * b.beta - a.D * a.beta) * per, before: a, dt: (G.k - k0) * GAIT_CHANGE || RATE_DT, moving: true };
}
// A foot leaving the ground: its stance has run u (>= 1) of the way. When it ended (the overshoot taken back at the stance's own rate),
// where the ankle was against the hip (x) and the ground (y), its velocity per unit of phase (against the hip; against the ground), its
// pitch and turn rate, the toe's bend, and the phase it left at (pOff). Without an anchor (a change starting): the constant gait's
// take-off, legFoot's. With one, while the gait changes: the stance's speed over the last rates.dt seconds (its length, its roll and
// its push change under the foot).
function takeOff(f, u, p, hipX, cfg, rates) {
  const tn = Math.tan(slopeShown * D2R), T = cfg.T, X = f.anchor, b = cfg.beta, h = 1e-3;
  if (X === null) {   // the constant gait's stance, lifting at p = beta
    const hipAtOff = hipX - cfg.D * (p - b), s0 = stance(b - 1e-6, hipAtOff, cfg), s1 = stance(b - 1e-6 - h, hipAtOff, cfg);
    const dAx = (s0.ankle.x - s1.ankle.x) / h, dAy = (s0.ankle.y - s1.ankle.y) / h;
    return { start: { x: s0.ankle.x - hipAtOff, y: s0.ankle.y - groundY(s0.ankle.x) }, v: { x: dAx, y: dAy - tn * dAx },
      pitch: s0.pitch, dP: (s0.pitch - s1.pitch) / h, toe: s0.toe, pOff: b };
  }
  const reach = cfg.D * b, du = (cfg.D / T + rates.c0 - rates.reach * u) / reach;   // the stance's progress per second
  const late = Math.max(0, (u - 1) / du), pOff = p - late / T, hipAtOff = hipX - cfg.D / T * late;
  const s0 = stance(b - 1e-6, hipAtOff, cfg, X);
  let vx, vy, vp;   // per unit of phase: x against the hip, y against the ground
  if (!rates.moving) {
    const s1 = stance(b - 1e-6 - h, hipAtOff, cfg, X);
    vx = (s0.ankle.x - s1.ankle.x) / h - cfg.D; vy = (s0.ankle.y - s1.ankle.y) / h - tn * (s0.ankle.x - s1.ankle.x) / h; vp = (s0.pitch - s1.pitch) / h;
  } else {
    const d = rates.dt, before = rates.before, s1 = stance((1 - du * d) * before.beta, hipAtOff, before, X);
    const wx = (s0.ankle.x - s1.ankle.x) / d, wy = (s0.ankle.y - s1.ankle.y) / d;
    vx = (wx - cfg.D / T) * T; vy = (wy - tn * wx) * T; vp = (s0.pitch - s1.pitch) / d * T;
  }
  return { start: { x: s0.ankle.x - hipAtOff, y: s0.ankle.y - groundY(s0.ankle.x) }, v: { x: vx, y: vy }, pitch: s0.pitch, dP: vp, toe: s0.toe, pOff };
}
// The swing from a kept take-off (at phase pOff) to where the gait in force lands the heel at the phase's wrap (legFoot's curves).
// While the gait changes, the landing point moves against the hip (rates.c0): the end tangent takes that out, so the heel still lands
// at rest in the world.
function swingFrom(s, p, hipX, cfg, rates) {
  const th = slopeShown, tn = Math.tan(th * D2R), { D, lift, T } = cfg;
  const sw = 1 - s.pOff, u = (p - s.pOff) / sw, pE = th + cfg.strike, g = rot({ x: HEEL, y: ANK }, pE);
  const endP = { x: cfg.c0 + g.x, y: g.y - tn * g.x };
  const rx = hermite(s.start.x, endP.x, s.v.x * sw, -(D + rates.c0 * T) * sw, u);
  const ry = hermite(s.start.y, endP.y, s.v.y * sw, 0, u) + lift * liftCurve(u, cfg.liftPeak);
  const ax = hipX + rx;
  return { ankle: { x: ax, y: groundY(ax) + ry }, pitch: hermite(s.pitch, pE, s.dP * sw, 0, u), toe: s.toe * (1 - smoother(u / 0.35)), air: u };
}
// Foot i at phase p while anchored. Landing (the phase wrapped while it swung): anchored where the heel came down, the gait's landing
// point a moment ago (the hip and the landing point taken back by the phase since).
function footAnchored(i, p, hipX, cfg, rates) {
  const f = F[i];
  if (f.p !== null && p < f.p - 0.5 && f.swing) { f.anchor = hipX + cfg.c0 - rates.c0 * p * cfg.T - cfg.D * p; f.swing = null; if (G.k >= 1) f.clean = true; }
  f.p = p;
  if (!f.swing) {
    const u = (hipX + cfg.c0 - f.anchor) / (cfg.D * cfg.beta);
    if (u < 1) return stance(u * cfg.beta, hipX, cfg, f.anchor);
    f.swing = takeOff(f, u, p, hipX, cfg, rates);
  }
  return swingFrom(f.swing, p, hipX, cfg, rates);
}
// The feet as the constant gait `cfg` has them now (before this step moves the hip and the phase): anchors for the feet on the
// ground, take-offs for the feet in the air
function anchorFeet(cfg) {
  anchored = true;
  [phase, (phase + 0.5) % 1].forEach((p, i) => {
    const f = F[i];
    f.p = p; f.clean = false;
    if (p < cfg.beta) { f.anchor = hipX + cfg.c0 - cfg.D * p; f.swing = null; }
    else { f.anchor = null; f.swing = takeOff(f, 1, p, hipX, cfg, null); }
  });
}
// The gait in force for this step: `want`, or the change from the gait before it under way. A new set starts a change from the gait
// in force now (a change under way is taken over from where it is)
function gaitInForce(want, dt, B, P, th) {
  if (G.set === null) { G.set = want; G.from = null; G.k = 1; }
  if (want !== G.set) {
    const now = G.k >= 1 ? G.set : gaitMix(G.from, G.set, smoother(G.k));
    if (!anchored) anchorFeet(gaitCfg(now, B, P, th));
    F.forEach(f => { f.clean = false; });
    G.from = now; G.set = want; G.k = 0;
  }
  if (G.k < 1) G.k = Math.min(1, G.k + dt / GAIT_CHANGE);
  return G.k >= 1 ? G.set : gaitMix(G.from, G.set, smoother(G.k));
}
function releaseFeet() {
  anchored = false;
  F.forEach(f => { f.p = null; f.anchor = null; f.swing = null; f.clean = false; });
}
// Forgets the gait (a stand, a reset): the next walk or run starts on its own set, with no change to ease
function forgetGait() { G.set = null; G.from = null; G.k = 1; releaseFeet(); }

// Standing: the flat-heel points of the front and the back foot, from the hip (the action player pins standing feet exactly there)
const STAND_FEET = CHAR ? [0.08 * KB, -0.22 * KB] : [0.08, -0.22];
const S = { arm: [{ x: 0, v: 0 }, { x: 0, v: 0 }], elbow: [{ x: 0, v: 0 }, { x: 0, v: 0 }], head: { x: 0, v: 0 },
  wrist: [{ x: 0, v: 0 }, { x: 0, v: 0 }], bow: [{ x: 0, v: 0 }, { x: 0, v: 0 }], scarf: scarfState() };
let hipX = 0, phase = 0, simT = 0;

function solve(posture, dt, still) {
  const B = BODY[state.body], P = SPIRIT[state.spirit];
  const th = slopeShown;
  // Widget loop (loopT = 1 s): every period must divide the loop or the seam jumps; breathing is off while walking
  const breath = !state.breath || still || (state.loopT && posture !== 'standing') ? 0 : Math.sin(simT * 2 * Math.PI / 3.6);
  const J = {};
  const kLean = B.k * SPINE_MAX;
  // seed: the hip's own velocity (the scarf's first live step starts from it, so a fresh walk or run starts with its trail)
  let extraLean = 0, headDown = 0, legs, ikSoft = 0.965, follow = 1, seed = { x: 0, y: 0 }, split = SPLIT, wristDrop = 0;
  if (posture === 'walking' || posture === 'running') {
    const run = posture === 'running';
    // the walk parameter set (walk-variants.json; scaled to a character's legs), or the run's; while the gait changes, the mix
    const want = (run && RUN_SETS[state.run]) || WALK_SETS[state.walk];
    const W = still ? want : gaitInForce(want, dt, B, P, th);
    const cfg = gaitCfg(W, B, P, th), T = cfg.T;
    if (still) phase = 0; else { hipX += cfg.D / T * dt; phase = (phase + dt / T) % 1; }
    seed = { x: cfg.D / T, y: cfg.D / T * Math.tan(th * D2R) };
    const pA = phase, pB = (phase + 0.5) % 1;
    const rates = anchored && !still ? gaitRates(cfg, B, P, th) : null;
    const fA = anchored && !still ? footAnchored(0, pA, hipX, cfg, rates) : legFoot(pA, hipX, cfg);
    const fB = anchored && !still ? footAnchored(1, pB, hipX, cfg, rates) : legFoot(pB, hipX, cfg);
    // Each foot has landed since the change ended: the constant gait has them where they are now
    if (anchored && G.k >= 1 && F[0].clean && F[1].clean) releaseFeet();
    const bob = -W.bobAmp * Math.cos(4 * Math.PI * (phase - W.bobPhase));
    // Hip height: the lowest of the wanted height and what both feet can reach, as a smooth minimum (no kink once per step)
    const cands = [groundY(hipX) + ANK + LEG * W.hipReach + bob];
    for (const f of [fA, fB]) {
      const r = LEG * W.footReach, dx = clamp(f.ankle.x - hipX, -0.97 * r, 0.97 * r);
      if (W.airReach && f.air !== undefined) cands.push(f.ankle.y + Math.sqrt(r*r - dx*dx) + W.airReach * airEase(f.air)); else cands.push(f.ankle.y + Math.sqrt(r*r - dx*dx));
    }
    const K = W.hipSoft, m = Math.min(...cands);
    let hy = m - K * Math.log(cands.reduce((s, c) => s + Math.exp(-(c - m) / K), 0));
    // A very fast spring removes the small remaining kinks (about 1/30 s); hipTrack: it follows the moving target without lag
    const hyTarget = hy;
    if (still || !S.hipY) S.hipY = { x: hy, v: 0, g: hy }; else hy = (W.hipTrack ? springTrack : spring)(S.hipY, hy, 0.035, dt);
    // (while the gait changes it may turn hipTrack on: the tracking spring then reads the target's last value)
    if (anchored && !W.hipTrack) S.hipY.g = hyTarget;
    J.hip = { x: hipX, y: hy }; J.D = cfg.D; J.T = T;
    legs = [fA, fB];
    ikSoft = W.ikSoft;
    if (W.followThrough !== undefined) follow = W.followThrough;
    // leanHip and wristDrop (GAIT_DEFAULTS): only a set that has them, and then only away from the walk's own values
    if (W.leanHip !== undefined && W.leanHip !== SPLIT[0]) split = [W.leanHip, SPLIT[0] + SPLIT[1] - W.leanHip, SPLIT[2]];
    if (W.wristDrop) wristDrop = W.wristDrop;
    extraLean = W.lean + th * (W.leanSlope ?? 0.3) + W.leanSway * Math.sin(4 * Math.PI * phase);
    const v3 = state.arms === 'v3';   // Round 4 (Roger): the round-3 arm change is withdrawn; the round-2 swing is the default (a walk option)
    // The arms' gait (armGait, above): while a change of gait to or from a run is under way, the arms' targets read the change a
    // quarter second further on; every other change (one walk set to another) and every steady gait reads the gait in force.
    const Wa = still ? W : armGait(W);
    const amp = (v3 ? 24 : Wa.armAmp) * (0.75 + 0.25 * B.s) * (0.8 + 0.2 * P.lift);
    // round-3 option: the arm swings further back than forward so the hand passes beside the hip; armOffset: the run's swing centre
    const back = (v3 ? -4 : 0) + (Wa.armOffset || 0);
    if (Wa.armLead && !v3 && state.secondary && !still) {
      // armLead (above): the targets lead by the springs' lag and swing wider by what the springs lose, so the arm and the elbow
      // themselves swing on the legs' phase (a still pose, or no secondary motion, takes the targets as they are: no spring)
      const k = Wa.armLead, la = springLag(ARM_HALF_LIFE, T), le = springLag(ELBOW_HALF_LIFE, T);
      const ga = 1 + k * (la.gain - 1), ge = 1 + k * (le.gain - 1), da = k * la.cycles, de = k * le.cycles;
      J._armT = [back - amp * ga * Math.cos(2 * Math.PI * (pA + da)), back - amp * ga * Math.cos(2 * Math.PI * (pB + da))];
      J._elbT = [Wa.elbow + Wa.elbowSwing * (1 - ge * Math.cos(2 * Math.PI * (pA + de))), Wa.elbow + Wa.elbowSwing * (1 - ge * Math.cos(2 * Math.PI * (pB + de)))];
    } else {
      J._armT = [back - amp * Math.cos(2 * Math.PI * pA), back - amp * Math.cos(2 * Math.PI * pB)];
      J._elbT = v3 ? [8 + 6 * (1 - Math.cos(2*Math.PI*pA)), 8 + 6 * (1 - Math.cos(2*Math.PI*pB))]
                   : [Wa.elbow + Wa.elbowSwing * (1 - Math.cos(2*Math.PI*pA)), Wa.elbow + Wa.elbowSwing * (1 - Math.cos(2*Math.PI*pB))];
    }
  } else {
    phase = 0;
    if (!still) forgetGait();
    const hx = hipX + (still ? 0 : (CHAR ? 0.03 * KB : 0.03) * Math.sin(simT * 2 * Math.PI / 7));
    const mk = x => { const h = { x, y: groundY(x) }; return { ankle: add(h, rot({ x: HEEL, y: ANK }, th)), pitch: th }; };
    const fA = mk(hipX + (state.standFront ? STAND_FEET[1] : STAND_FEET[0])), fB = mk(hipX + (state.standFront ? STAND_FEET[0] : STAND_FEET[1]));
    let hy = groundY(hx) + ANK + LEG * STAND_HIP + (CHAR ? 0.008 * KB : 0.008) * breath;
    for (const f of [fA, fB]) { const dx = f.ankle.x - hx, r = LEG * 0.995; hy = Math.min(hy, f.ankle.y + Math.sqrt(Math.max(0, r*r - dx*dx))); }
    J.hip = { x: hx, y: hy };
    legs = [fA, fB];
    extraLean = th * 0.3 + 1.5 * breath;
    headDown = still ? 0 : -2 * Math.sin(simT * 2 * Math.PI / 9);
    J._armT = [4 + 2 * breath, -3 + 2 * breath];
    J._elbT = [10, 8];
  }
  J.phase = phase;
  const total = kLean + extraLean + ART_LEAN;
  let lean1 = total * split[0], lean2 = lean1 + total * split[1], lean3 = lean2 + total * split[2];
  if (REST_LEAN) { lean1 += REST_LEAN[0]; lean2 += REST_LEAN[0] + REST_LEAN[1]; lean3 += REST_LEAN[0] + REST_LEAN[1] + REST_LEAN[2]; }
  J.spineMid = add(J.hip, up(lean1, PELVIS));
  J.neck = add(J.spineMid, up(lean2 + 0.6 * breath, CHEST));
  let headA = lean3 * HEAD_KEEP - P.pitch + headDown;
  if (state.secondary && !still) {
    const hv = J.hip.y - (S._lastHipY ?? J.hip.y); S._lastHipY = J.hip.y;
    headA = spring(S.head, headA - clamp(hv / Math.max(dt, 1e-3), -2, 2) * 1.2, 0.09, dt);
  } else S.head.x = headA;
  J.headBase = add(J.neck, up(lean3, NECK));
  J.head = add(J.headBase, up(headA, HEADL));
  J.headAngle = headA;
  const chestF = frame(J.spineMid, J.neck);
  J.chestF = chestF;
  // Legs: two-bone IK, knee forward
  J.leg = legs.map(f => {
    const s = ik2(J.hip, f.ankle, THIGH, SHIN, 1, ikSoft);
    let knee = s.mid; const alt = ik2(J.hip, f.ankle, THIGH, SHIN, -1, ikSoft).mid; if (alt.x > knee.x) knee = alt;
    // air (9 November 2026): the swing's progress for a foot in the air (undefined on the ground)
    return { knee, ankle: s.end, pitch: f.pitch, toe: f.toe || 0, miss: len(sub(s.end, f.ankle)), air: f.air };
  });
  // Arms: shoulders hang on the chest; 0 = near, 1 = far (opposite to the leg on the same side)
  J.arm = [0, 1].map(i => {
    const A = ARM[i];
    let shoulder = fromLocal(chestF, shoulderLocal[i]);
    // A body whose far arm is still (character.json `arms.far`) walks and stands with it as drawn against the chest
    if (FAR_STILL && i === 1 && posture !== 'running') return stillArm(shoulder, Math.atan2(J.neck.y - J.spineMid.y, J.neck.x - J.spineMid.x) - REST_CHEST_DIR);
    if (B.cane && i === 1 && posture !== 'running') {
      const tipX = J.leg[0].ankle.x + 0.5, tip = { x: tipX, y: groundY(tipX) };
      const top = add(tip, up(6, 1.2));
      const s = ik2(shoulder, top, A.UARM, A.FARM, 1);
      let elb = s.mid; const alt = ik2(shoulder, top, A.UARM, A.FARM, -1).mid; if (alt.x < elb.x) elb = alt;
      J.cane = { tip, top: s.end };
      return { shoulder, elbow: elb, wrist: s.end, hand: add(s.end, mul(norm(sub(s.end, elb)), HAND)) };
    }
    let ua, el;
    if (state.secondary && !still) { ua = spring(S.arm[i], J._armT[i], ARM_HALF_LIFE, dt); el = spring(S.elbow[i], J._elbT[i], ELBOW_HALF_LIFE, dt); }
    else { ua = S.arm[i].x = J._armT[i]; el = S.elbow[i].x = J._elbT[i]; }
    // Round 4: livelier joints: the shoulder follows the arm a little; forearm and wrist trail (follow-through) and flick at the end of the swing
    const av = state.secondary && !still ? (follow === 1 ? S.arm[i].v : S.arm[i].v * follow) : 0;
    shoulder = fromLocal(chestF, { a: shoulderLocal[i].a, b: shoulderLocal[i].b - (CHAR ? 0.0012 * KB : 0.0012) * ua });
    el = Math.max(2, el - clamp(av * 0.06, -10, 10));
    const wl = state.secondary && !still ? spring(S.wrist[i], clamp(-av * 0.1, -18, 18), 0.05, dt) : 0;
    const a0 = ua + lean2 * 0.2;
    const elbow = add(shoulder, down(a0, A.UARM));
    const wrist = add(elbow, down(a0 + el, A.FARM));
    // Round 5: while swinging, the whole arm bows back into an arc (air drag) and springs back at the end of the swing
    const bow = state.secondary && !still ? spring(S.bow[i], clamp(-av * 0.0006, -0.065, 0.065), 0.06, dt) : 0;
    return { shoulder, elbow, wrist, hand: add(wrist, down(wristDrop ? a0 + el + 6 + wl - wristDrop : a0 + el + 6 + wl, HAND)), bow };
  });
  if (!B.cane || posture === 'running') J.cane = null;
  // A held prop: version 1's pose, or planted (holds.plant) where the walk's phase or the stand's root puts its tip; in the run it
  // keeps version 1's pose (a cane planted at a run's stride would vault the old man)
  if (HOLD) { const walking = posture !== 'standing'; plantArm(J, PLANT && posture !== 'running' ? plantPlan(walking, hipX, phase, walking ? J.D : 0) : null, walking ? 1 : 0); }
  scarf(J, chestF, dt, state.secondary && !still, S.scarf, simT, null, seed);
  return J;
}
// The scarf's tail (9 November 2026, Roger: the scarf moved unnaturally; docs/research/2026-11-09-scarf-hair.md): a knitted tail hanging
// from the knot at the back of the neck, in three segments. Each segment's direction is a trail angle (degrees from straight down, +
// towards the back) that follows a critically damped spring (no bounce) towards where the tail would hang now:
//   - gravity, the relative airflow and a share of the knot's acceleration: the tail hangs along the force g (0, -1) - gain * a +
//     drag * |w| w (w = -v, the airflow; v and a the knot's smoothed velocity and acceleration, in units of g = SCARF.g): standing or
//     seated it hangs, walking it trails a little, running more (tan(trail) = drag * v^2), speeding up it trails further and stopping
//     it swings forward a little before it settles; the acceleration's tilt is held within +-limit degrees;
//   - the tie: the knot's segment keeps `tie` of the drawn direction (the tail leaves the knot backwards, as she painted it, and
//     bends down), the middle one 0.3 of that, the tip none;
//   - the back: no segment hangs in front of the back's line (the chest's axis turned SCARF.back degrees back, plus SCARF.clear), so a
//     standing, seated or reading figure's tail rests on its back and never swings round to the face or the book (a smooth maximum,
//     SCARF.soft degrees wide);
//   - a drift: two slow sines of unrelated periods (windFreq and 1.618 windFreq Hz), wind degrees at the tip, none in a widget loop.
// The springs' half-lives grow down the tail (halfLife (1 + lag i)), so the tip lags the knot and the tail bends progressively.
// gravity (0..1) blends the drawn direction (0: the painting's own tail, turning with the chest) into the hang; mix scales the
// acceleration's share and the drift. Ss holds the state (scarfState(); solve: S.scarf; the action player keeps its own and runs this on
// its final pose); t is the drift's clock; cfg the spring settings (SPRING_DEFAULTS.scarf when absent). live: the springs and the
// filters run; otherwise (a still) the tail hangs as it would at rest. The springs start on the first live step where the tail hangs
// then: at the knot's velocity `seed` (the walk's and the run's own speed, so a fresh walk or run starts with its trail), or without
// one (the action player) at rest, the knot's first measured velocity (the second step) then starting the filter, so a figure that
// starts moving eases into its trail instead of jumping to it.
// breeze (the action player's option breeze, BREEZE; 10 November 2026): each segment's lift off where it hangs, in a light breeze
// (trail degrees, never negative: a breeze lifts the tail off the back, it does not press it in), added to the segment's direction
// after its spring and the back's line; null: none.
function scarf(J, chestF, dt, live, Ss, t, cfg, seed, breeze, falling) {
  const c = cfg || SPRING_DEFAULTS.scarf;
  const knot = fromLocal(chestF, knotLocal);
  if (live) {
    if (Ss.last && dt > 0) {
      const raw = mul(sub(knot, Ss.last), 1 / dt);
      if (!Ss.vel) { Ss.vel = raw; Ss.acc = { x: 0, y: 0 }; }
      else {
        const kv = 1 - Math.exp(-dt / SCARF.velTau), ka = 1 - Math.exp(-dt / SCARF.accTau);
        const nv = add(Ss.vel, mul(sub(raw, Ss.vel), kv)), da = mul(sub(nv, Ss.vel), 1 / dt);
        Ss.acc = add(Ss.acc, mul(sub(da, Ss.acc), ka)); Ss.vel = nv;
      }
    }
    Ss.last = knot;
    if (!Ss.vel && seed) { Ss.vel = seed; Ss.acc = { x: 0, y: 0 }; }
  }
  const { targets, back } = scarfTargets(chestF, live ? Ss.vel : null, live ? Ss.acc : null, live ? t : null, c);
  if (live && !Ss.seg) Ss.seg = targets.map(x => ({ x, v: 0 }));
  const pts = [knot], angs = [];
  for (let i = 0; i < 3; i++) {
    // (the back holds a lagging segment too: a chest that leans faster than the tail follows pushes it along)
    const d = smax(live ? spring(Ss.seg[i], targets[i], (falling ? scarfHalfLife : (h => h))(c.halfLife * (1 + c.lag * i), Ss.seg[i].x - targets[i]), dt) : targets[i], back, SCARF.soft) + (live && breeze ? breeze[i] : 0);
    const ang = -(d + 90) * D2R;   // the direction (radians, y up): straight down at 0, back (-x) at +90
    angs.push(ang); pts.push(add(pts[i], { x: Math.cos(ang) * tailLen / 3, y: Math.sin(ang) * tailLen / 3 }));
  }
  J.tail = pts; J.tailAng = angs;
}
// The scarf's constants: g in rig units per s^2 (9.81 m/s^2 with the reference's 0.85 m leg; tools/run_metrics.js), the velocity's and
// the acceleration's smoothing (s), the back's line against the chest's axis down (degrees back: the drawn back edge), the clearance
// kept behind it and the smooth maximum's width (degrees), the drift's phases and the second sine's frequency ratio
const SCARF = { g: 22.24, velTau: 0.2, accTau: 0.15, back: 4.6, clear: 4, soft: 6, phase: [0.9, 2.4], ratio: 1.618,
  // 14 November 2026 (Roger: the pose still cuts through the model; the tail stuck out of a leaning back like a board). With the
  // chest 30 degrees over the vertical the back's line (the chest's axis) holds all three segments straight along it, and after the
  // chest straightened they stayed out there for half a second, because the springs (half-life 0.24 s, the tip 0.38 s) are slow
  // for a tail that has lost its support. Now a segment that is more than `fallFrom` degrees further out than its target falls:
  // its half-life shortens by up to `fall` (over `fallSpan` degrees, smoothly), as a tail does once nothing holds it. Inside the
  // action player's (the walk solver and the run do not ask for it: they stay bit for bit as they were) and, inside the walk's and the stand's range (under `fallFrom`), it is the old spring to the bit. (A sag of the lower segments off a
  // far-leaning back was tried and dropped: it kinked the tail, 2,300 degrees/s^2 against the chest's 1,200; test_scarf.js.)
  fallFrom: 12, fallSpan: 12, fall: 0.5 };
// A segment's half-life: shorter while it hangs out further than where it is going (a tail dropping under gravity)
function scarfHalfLife(h, above) {
  if (!(above > SCARF.fallFrom)) return h;
  const u = Math.min(1, (above - SCARF.fallFrom) / SCARF.fallSpan);
  return h * (1 - SCARF.fall * u * u * (3 - 2 * u));
}
// The trail angle (degrees from straight down, + back) of a direction vector
const trailOfVec = p => Math.atan2(-p.x, -p.y) / D2R;
const REST_TAIL_TRAIL = trailOfVec(restTailDir);
// A smooth maximum of a and b, k wide (the polynomial smooth minimum, mirrored): max(a, b) where they differ by more than k
const smax = (a, b, k) => { const h = Math.max(k - Math.abs(a - b), 0) / k; return Math.max(a, b) + h * h * k / 4; };
// The three segments' target trail angles and the back's line: v, a the knot's smoothed velocity and acceleration (null: at rest), t the drift's clock
// (null: no drift), c the settings
function scarfTargets(chestF, v, a, t, c) {
  const chestTurn = (Math.atan2(chestF.e1.y, chestF.e1.x) - Math.atan2(restChestF.e1.y, restChestF.e1.x)) / D2R;
  const drawn = REST_TAIL_TRAIL - chestTurn, back = trailOfVec(mul(chestF.e1, -1)) + SCARF.back + SCARF.clear;
  const G = SCARF.g, F = { x: 0, y: -G };
  if (a) {
    const lim = G * Math.tan(c.limit * D2R), gx = clamp(c.gain * c.mix * a.x, -lim, lim), gy = clamp(c.gain * c.mix * a.y, -lim, lim);
    F.x -= gx; F.y -= gy;
  }
  if (v) { const s = Math.hypot(v.x, v.y); F.x -= c.drag * G * s * v.x; F.y -= c.drag * G * s * v.y; }
  const hang = trailOfVec(F);
  let drift = 0;
  if (t !== null && !state.loopT && c.wind) {
    const f = 2 * Math.PI * c.windFreq;
    drift = c.wind * c.mix * (0.6 * Math.sin(f * t + SCARF.phase[0]) + 0.4 * Math.sin(f * SCARF.ratio * t + SCARF.phase[1]));
  }
  const tie = [c.tie, 0.3 * c.tie, 0];
  return { back, targets: [0, 1, 2].map(i => {
    const free = lerp(drawn, hang + drift * (i + 1) / 3, 1 - tie[i]);
    return smax(lerp(drawn, free, c.gravity), back, SCARF.soft);
  }) };
}
// A fresh scarf state (no springs yet)
function scarfState() { return { last: null, vel: null, acc: null, seg: null }; }

// ---------- Bones: rest (art) and posed ----------
// Each bone = start, direction, length; art points move by 'art bone -> posed bone' (optionally stretching along the bone)
function boneT(r0s, r0e, p1s, p1e, stretch) {
  const d0 = sub(r0e, r0s), d1 = sub(p1e, p1s);
  const a0 = Math.atan2(d0.y, d0.x), a1 = Math.atan2(d1.y, d1.x);
  const k = stretch ? len(d1) / (len(d0) || 1e-9) : 1;
  const c0 = Math.cos(-a0), s0 = Math.sin(-a0), c1 = Math.cos(a1), s1 = Math.sin(a1);
  return (x, y) => { const vx = x - r0s.x, vy = y - r0s.y; const lx = (vx * c0 - vy * s0) * k, ly = vx * s0 + vy * c0; return [p1s.x + lx * c1 - ly * s1, p1s.y + lx * s1 + ly * c1]; };
}
const dirPt = (o, aDeg, l) => add(o, { x: Math.cos(aDeg * D2R) * l, y: Math.sin(aDeg * D2R) * l });
const upPt = (o, aDeg, l) => add(o, up(aDeg, l));
const restFootAng = side => { const d = sub(R(side ? 'toeF' : 'toeN'), R(side ? 'heelF' : 'heelN')); return Math.atan2(d.y, d.x) / D2R; };
const REST_FOOT = [restFootAng(0), restFootAng(1)];
const restBall = [0, 1].map(i => L[i ? 'ballF' : 'ballN'] ? R(i ? 'ballF' : 'ballN') : add(R(i ? 'ankleF' : 'ankleN'), rot({ x: BALL, y: -ANK }, REST_FOOT[i])));
// Shoe: the part beyond the ball bends with the toe (on push-off the toe stays on the ground and the shoe creases)
const shoeMesh = i => q => { const d = dot2(sub(q, restBall[i]), { x: Math.cos(REST_FOOT[i] * D2R), y: Math.sin(REST_FOOT[i] * D2R) }); const w = ramp(d, -0.04, 0.05); return [['foot' + i, 1 - w], ['toe' + i, w]]; };
const restLeg = [{ k: R('kneeN'), a: R('ankleN') }, { k: R('kneeF'), a: R('ankleF') }];
const restTailPts = [0, 1, 2, 3].map(i => add(R('scarfKnot'), mul(restTailDir, tailLen * i / 3)));

function bones(J) {
  const b = {};
  b.pelvis = boneT(restHip, restMid, J.hip, J.spineMid, true);
  b.chest = boneT(restMid, restNeck, J.spineMid, J.neck, true);
  b.torso = boneT(restHip, restNeck, J.hip, J.neck, true);
  b.neck = boneT(restNeck, restHeadBase, J.neck, J.headBase, false);
  b.head = boneT(restHeadBase, upPt(restHeadBase, REST_HEAD, HEADL), J.headBase, J.head, false);
  // Hair follow-through (action player): the head's map, then a turn of J.hairRot degrees (counter-clockwise) about the crown
  if (J.hairRot) { const c = b.head(HAIR_PIVOT.x, HAIR_PIVOT.y), k = Math.cos(J.hairRot * D2R), s = Math.sin(J.hairRot * D2R);
    b.hair = (x, y) => { const q = b.head(x, y), dx = q[0] - c[0], dy = q[1] - c[1]; return [c[0] + dx * k - dy * s, c[1] + dx * s + dy * k]; }; }
  else b.hair = b.head;
  [0, 1].forEach(i => {
    const l = J.leg[i], r = restLeg[i];
    b['thigh' + i] = boneT(restHip, r.k, J.hip, l.knee, true);
    b['shin' + i] = boneT(r.k, r.a, l.knee, l.ankle, true);
    b['foot' + i] = boneT(r.a, dirPt(r.a, REST_FOOT[i], 0.3), l.ankle, dirPt(l.ankle, l.pitch, 0.3), false);
    const rb = restBall[i], pb = add(l.ankle, rot({ x: BALL, y: -ANK }, l.pitch));
    b['toe' + i] = boneT(rb, dirPt(rb, REST_FOOT[i], 0.2), pb, dirPt(pb, l.pitch + (l.toe || 0), 0.2), false);
    const A = ARM[i], a = J.arm[i];
    b['uarm' + i] = boneT(A.s, A.e, a.shoulder, a.elbow, false);
    b['farm' + i] = boneT(A.e, A.w, a.elbow, a.wrist, false);
    b['hand' + i] = boneT(A.w, add(A.w, sub(A.w, A.e)), a.wrist, add(a.wrist, mul(norm(sub(a.hand, a.wrist)), len(sub(A.w, A.e)))), false);
  });
  // The held prop: the near hand's map, or (the older man down on the ground, plantSeated) a rigid turn of the drawn prop that puts its
  // drawn wrist at the handle's point and its tip on the ground
  b.cane = b.hand0;
  if (HOLD && J.cane) {
    const g0 = ARM[0].w, turn = Math.atan2(J.cane.tip.y - J.cane.grip.y, J.cane.tip.x - J.cane.grip.x) - PROP_DIR, ca = Math.cos(turn), sa = Math.sin(turn);
    b.cane = (x, y) => [J.cane.grip.x + ca * (x - g0.x) - sa * (y - g0.y), J.cane.grip.y + sa * (x - g0.x) + ca * (y - g0.y)];
  }
  // Rig v2, a skirt's legs (skirtMesh). skirtF: the thigh whose knee is ahead along the pelvis's forward direction, skirtB the
  // other, each the two thighs' maps blended by how far one knee is ahead of the other, so they trade places smoothly where the
  // legs pass (SKIRT_X, SKIRT_CROSS of the thigh either side) and are one map when the knees are level; skirtB turns to hang from the hip unturned
  // as that thigh comes up (SKIRT_SIT degrees of the hip's flexion), so seated or crouching the coat's back hangs down from the
  // hips instead of folding over them. skirtFL, skirtBL: the same for the hem below the knees, each leg's thigh map turned towards
  // its shin's as the thigh comes up (SKIRT_HANG): walking, the hem stays on the thighs; seated or crouching, it hangs from the
  // knees along the shins.
  const mix = (f, g, k) => (x, y) => { const p = f(x, y), q = g(x, y); return [p[0] + (q[0] - p[0]) * k, p[1] + (q[1] - p[1]) * k]; };
  const up_ = norm(sub(J.spineMid, J.hip)), fwd_ = { x: up_.y, y: -up_.x };
  const sF = ramp(dot2(sub(J.leg[0].knee, J.leg[1].knee), fwd_), -SKIRT_X, SKIRT_X);
  const flexion = [0, 1].map(i => { const d = sub(J.leg[i].knee, J.hip); return Math.atan2(dot2(d, fwd_), -dot2(d, up_)) / D2R; });
  const low = [0, 1].map(i => mix(b['thigh' + i], b['shin' + i], ramp(flexion[i], SKIRT_HANG[0], SKIRT_HANG[1])));
  let hung = (x, y) => [x + J.hip.x - restHip.x, y + J.hip.y - restHip.y];   // the rest pose carried with the hip, unturned: hanging
  // The coat seated is cloth on the ground, not a board (14 November 2026): when the hips come near the ground (hipH under the coat's
  // length SKIRT_HEM, a little more on a slope) the hung coat is one band from the hip to the ground. It is squeezed vertically (Dv)
  // about a point under the belt (SKIRT_D0 below the hip, or half the hips' height when that is lower) until its hem lies on the
  // ground line, the hem's slope following the ground's (w), and its back is drawn in towards the hip (Ab, a tail of at most
  // SKIRT_TAIL behind it: the coat lying on the ground behind him, blunt). Above that, and in a walk or a run, it is the rest
  // pose carried with the hip, unturned, exactly as before.
  const hipH = J.hip.y - groundY(J.hip.x);
  let hungF = hung, hungB = hung, hungBH = hung, skT = b.pelvis;
  if (SKIRT_HEM > 0) {
    const H = SKIRT_HEM, tan = groundY(J.hip.x + 1) - groundY(J.hip.x), reach = Math.abs(tan) * Math.max(SKIRT_FRONT, SKIRT_BACK);
    const w = reach > 1e-9 ? 1 - clamp((hipH - H) / reach, 0, 1) : hipH < H ? 1 : 0;
    const dp = Math.min(SKIRT_D0, 0.5 * Math.max(hipH, 0));
    const Dv = clamp((hipH - dp) / (H - dp), 0, 1);
    if (w > 0 || Dv < 1) {
      const Ab = 1 - (1 - Math.min(1, SKIRT_TAIL / SKIRT_BACK)) * ramp(1 - Dv, 0, 0.5);   // the whole tail once the coat is half squeezed
      const pooled = A => { const Cc = w * tan * A;
        return (x, y) => [J.hip.x + A * (x - restHip.x), J.hip.y - dp * (1 - Dv) + Dv * (y - restHip.y) + Cc * (x - restHip.x)]; };
      hungF = pooled(1); hungB = pooled(1); hungBH = pooled(Ab);
      // the skirt's top (the pelvis's map, squeezed the same way but about the hip, so its top row stays under the belt: the hung coat is
      // the squeezed top shifted down by dp (1 - Dv), and the cloth between keeps its order)
      if (Dv < 1) skT = (x, y) => b.pelvis(x, restHip.y + Dv * (y - restHip.y));
    }
  }
  // A long coat is cloth, not a board on the thigh (see FigureSkin): once the hips are down towards the ground (seated: 0 above 1.7 units,
  // 1 under 0.5; a walk and a run never go there) the front and the hem hang from the hip too, so seated the coat is a short band from
  // the hips to the ground over the thigh's top
  const seatedShare = 1 - ramp(hipH, 0.5, 1.7);
  // In the descent and the rise (lowered: the hips under SKIRT_CLAMP of the coat's length) the back, with its hem, hangs from the hip
  // as soon as its thigh comes up, or the knees' band between the back and the hem tears (the hem would go to the shin, the back stay
  // on the thigh); in a walk and a run (lowered 0) it is as it was. Lowered too: both thighs up, whatever the hips' height (hands on the knees)
  const lowered = SKIRT_HEM > 0 ? Math.max(1 - ramp(hipH, SKIRT_CLAMP[0] * SKIRT_HEM, SKIRT_CLAMP[1] * SKIRT_HEM), ramp(Math.min(flexion[0], flexion[1]), SKIRT_BOTH[0], SKIRT_BOTH[1])) : 0;
  const asBefore = [0, 1].map(i => Math.max(ramp(flexion[i], SKIRT_SIT[0], SKIRT_SIT[1]), seatedShare));
  const hangs = [0, 1].map(i => Math.max(asBefore[i], ramp(flexion[i], SKIRT_DROP[0], SKIRT_DROP[1])));
  const hangBack = [0, 1].map(i => asBefore[i] + lowered * (hangs[i] - asBefore[i]));   // the back's share of the hung coat, and its hem's the same:
  const hangHem = [0, 1].map(i => seatedShare + lowered * (hangs[i] - seatedShare));    // equal where lowered is 1, so the knees' band holds
  const back = [0, 1].map(i => mix(b['thigh' + i], hungB, hangBack[i]));
  const front = [0, 1].map(i => mix(b['thigh' + i], hungF, seatedShare));
  const lowFront = [0, 1].map(i => mix(low[i], hungF, seatedShare)), lowBack = [0, 1].map(i => mix(low[i], hungBH, hangHem[i]));
  let skF = mix(front[1], front[0], sF), skB = mix(back[0], back[1], sF);
  let skFL = mix(lowFront[1], lowFront[0], sF);
  // The coat's flare (14 November 2026, the crouch): the cloth between its front edge and its back is only so wide, so the front edge
  // follows the thigh only until it has turned SKIRT_FLARE from the back; further the coat's front (its hem with it, or the two would
  // tear apart at the knees) hangs from the hip at that flare, over SKIRT_FOLLOW of the thigh's turn past it, and the thigh and the
  // knee come out through the front of the coat (the legs are drawn before the skirt). Only in the descent and the rise, the hips
  // under SKIRT_CLAMP of the coat's length (a walk or a run keeps its stride's wide opening).
  if (SKIRT_HEM > 0) {
    const gate = lowered;
    if (gate > 0) {
      const turnOf = M => { const p0 = M(restHip.x, restHip.y), p1 = M(restHip.x, restHip.y - 1); return Math.atan2(p1[0] - p0[0], p0[1] - p1[1]); };
      const turnB = turnOf(skB), excess = turnOf(skF) - turnB - SKIRT_FLARE;
      if (excess > 0) {
        const th = turnB + SKIRT_FLARE, c = Math.cos(th), s = Math.sin(th), o = J.hip;   // hungF turned about the hip to the flare
        const flared = (x, y) => { const p = hungF(x, y), vx = p[0] - o.x, vy = p[1] - o.y; return [o.x + c * vx - s * vy, o.y + s * vx + c * vy]; };
        const k = gate * ramp(excess, 0, SKIRT_FOLLOW);
        skFL = mix(skFL, flared, k);
        skF = mix(skF, flared, k);
      }
    }
  }
  let skBL = mix(lowBack[0], lowBack[1], sF);
  // The hem never goes under the ground (14 November 2026): where it would (a leg behind in a crouch, a seat on a slope) the coat hangs
  // from the hip as far as that takes (the hung coat's hem lies on the ground), and what is left, a few hundredths, lifts the coat.
  if (SKIRT_HEM > 0 && lowered > 0) {
    const row = skirtHemRow();
    const clear = () => { let m = Infinity;
      for (const q of row) { let X = 0, Y = 0, W = 0;
        for (const [bn, w] of q.w) { const M = bn === 'skirtFL' ? skFL : bn === 'skirtBL' ? skBL : bn === 'skirtF' ? skF : bn === 'skirtB' ? skB : skT, r = M(q.x, q.y); X += r[0] * w; Y += r[1] * w; W += w; }
        m = Math.min(m, Y / W - groundY(X / W)); }
      return m; };
    let u = clear();
    if (u < 0) {
      const k = ramp(-u, SKIRT_DIP[0], SKIRT_DIP[1]);
      if (k > 0) { skF = mix(skF, hungF, k); skFL = mix(skFL, hungF, k); skB = mix(skB, hungB, k); skBL = mix(skBL, hungBH, k); u = clear(); }
      if (u < 0) { const lift = -u, up = M => (x, y) => { const r = M(x, y); return [r[0], r[1] + lift]; }; skF = up(skF); skB = up(skB); skFL = up(skFL); skBL = up(skBL); skT = up(skT); }
    }
  }
  b.skirtT = skT; b.skirtF = skF; b.skirtB = skB;
  b.skirtFL = skFL; b.skirtBL = skBL;
  for (let i = 0; i < 3; i++) b['tail' + i] = boneT(restTailPts[i], restTailPts[i + 1], J.tail[i], J.tail[i + 1], false);
  b.tailRigid = boneT(restTailPts[0], restTailPts[3], J.tail[0], add(J.tail[0], { x: Math.cos(J.tailAng[1]) * tailLen, y: Math.sin(J.tailAng[1]) * tailLen }), false);
  // Rig v2. The shoulder cap (cap0): at the near shoulder, turned with the chest plus capGain of the upper arm's turn against the
  // chest from the drawn pose (the arm's angle read in [-100, 260) degrees, so an arm overhead does not wrap)
  const cA = angUp(J.spineMid, J.neck), a0 = J.arm[0];
  const uA = ((angDown(a0.shoulder, a0.elbow) + cA + 100) % 360 + 360) % 360 - 100;
  const capTurn = -(cA - REST_CHEST) + state.capGain * (uA - REST_UARM0), X1 = { x: 1, y: 0 };
  b.cap0 = boneT(ARM[0].s, add(ARM[0].s, X1), a0.shoulder, add(a0.shoulder, rot(X1, capTurn)), false);
  // Hair tufts (tuft0 back, tuft1 front): the head's map, then J.tuftRot degrees (counter-clockwise) about each root
  [0, 1].forEach(i => {
    const tr = J.tuftRot ? J.tuftRot[i] : 0;
    if (!tr) { b['tuft' + i] = b.head; return; }
    const c = b.head(TUFT_ROOT[i].x, TUFT_ROOT[i].y), k = Math.cos(tr * D2R), s = Math.sin(tr * D2R);
    b['tuft' + i] = (x, y) => { const q = b.head(x, y), dx = q[0] - c[0], dy = q[1] - c[1]; return [c[0] + dx * k - dy * s, c[1] + dx * s + dy * k]; };
  });
  return b;
}

// ---------- Round 5: whole limbs bend along one smooth curve (not two straight sticks hinged at one point) ----------
// The three joints (root, middle, end) define a smooth curve through them; every point of a part maps onto it by distance along the limb and offset from its centre line
const hermPt = (a, b, ma, mb, u) => ({ x: hermite(a.x, b.x, ma.x, mb.x, u), y: hermite(a.y, b.y, ma.y, mb.y, u) });
const NS = 20;
function makeChain(restPts, P, bow) {
  const mm = mul(sub(P[2], P[0]), 0.5);
  const segs = [[P[0], P[1], sub(P[1], P[0]), mm], [P[1], P[2], mm, sub(P[2], P[1])]];
  let pts = [];
  segs.forEach(([a, b, ma, mb], k) => { for (let i = 0; i <= NS; i++) { if (k === 1 && i === 0) continue; pts.push(hermPt(a, b, ma, mb, i / NS)); } });
  const last = pts.length - 1;
  const tang = ps => ps.map((q, i) => norm(sub(ps[Math.min(last, i + 1)], ps[Math.max(0, i - 1)])));
  if (bow) { const T = tang(pts); pts = pts.map((q, i) => add(q, mul({ x: -T[i].y, y: T[i].x }, bow * Math.sin(Math.PI * i / last)))); }
  const T = tang(pts);
  const cum = [0]; for (let i = 1; i <= last; i++) cum.push(cum[i - 1] + len(sub(pts[i], pts[i - 1])));
  const arc0 = cum[NS], total = cum[last];
  const restL = [len(sub(restPts[1], restPts[0])), len(sub(restPts[2], restPts[1]))];
  return (k, tt, n) => {
    const s = k === 0 ? tt / restL[0] * arc0 : arc0 + tt / restL[1] * (total - arc0);
    let base, tan;
    if (s <= 0) { tan = T[0]; base = add(pts[0], mul(tan, s)); }
    else if (s >= total) { tan = T[last]; base = add(pts[last], mul(tan, s - total)); }
    else {
      let i = Math.min(last - 1, Math.floor(s / total * last)); while (i > 0 && cum[i] > s) i--; while (i < last - 1 && cum[i + 1] < s) i++;
      const f = (s - cum[i]) / ((cum[i + 1] - cum[i]) || 1e-9);
      base = { x: lerp(pts[i].x, pts[i + 1].x, f), y: lerp(pts[i].y, pts[i + 1].y, f) };
      tan = norm({ x: lerp(T[i].x, T[i + 1].x, f), y: lerp(T[i].y, T[i + 1].y, f) });
    }
    return [base.x - tan.y * n, base.y + tan.x * n];
  };
}
const CHAIN_REST = {
  leg0: [restHip, restLeg[0].k, restLeg[0].a], leg1: [restHip, restLeg[1].k, restLeg[1].a],
  arm0: [ARM[0].s, ARM[0].e, ARM[0].w], arm1: [ARM[1].s, ARM[1].e, ARM[1].w],
  torso: [restHip, restMid, restNeck],
};
function chains(J) {
  return {
    leg0: makeChain(CHAIN_REST.leg0, [J.hip, J.leg[0].knee, J.leg[0].ankle], 0),
    leg1: makeChain(CHAIN_REST.leg1, [J.hip, J.leg[1].knee, J.leg[1].ankle], 0),
    arm0: makeChain(CHAIN_REST.arm0, [J.arm[0].shoulder, J.arm[0].elbow, J.arm[0].wrist], (J.arm[0].bow || 0) * state.flex),
    arm1: makeChain(CHAIN_REST.arm1, [J.arm[1].shoulder, J.arm[1].elbow, J.arm[1].wrist], (J.arm[1].bow || 0) * state.flex),
    torso: makeChain(CHAIN_REST.torso, [J.hip, J.spineMid, J.neck], 0),
  };
}
// A part point's rest coordinates: which segment, how far along it, how far from its centre line
function chainParam(chain, k, v) {
  const r = CHAIN_REST[chain], a = r[k], dir = norm(sub(r[k + 1], a)), d = sub(v, a);
  return [k, dot2(d, dir), dir.x * d.y - dir.y * d.x];
}

// ---------- Parts: which bone each part follows; with mesh bending, points near a joint blend two bones ----------
// Suffix 0 = near side, 1 = far side
const along = (p, s, e) => dot2(sub(p, s), norm(sub(e, s)));   // distance along the bone from its start
const Z_KNEE = 0.22, Z_ELB = 0.16, Z_SPINE = 0.45, Z_TAIL = 0.12;
// Inside the top of the head (landmark `hairPivot`; PSD px 940, 330 on the first PSD): where the hair's follow-through turns
const HAIR_PIVOT = L.hairPivot ? R('hairPivot') : { x: 940 / U, y: -330 / U };
const PARTS = [
  // Draw order: far side first
  ['hand_far', { rigid: 'hand1' }],
  ['farm_far', { curve: ['arm1', 1], rigid: 'farm1', mesh: p => { const d = along(p, ARM[1].e, ARM[1].w); const w = ramp(-d, -Z_ELB, Z_ELB); return [['farm1', 1 - w], ['uarm1', w]]; } }],
  ['uarm_far', { curve: ['arm1', 0], rigid: 'uarm1', mesh: p => { const d = along(p, ARM[1].s, ARM[1].e) - ARM[1].UARM; const w = ramp(d, -Z_ELB, Z_ELB); return [['uarm1', 1 - w], ['farm1', w]]; } }],
  ['shin_far', { curve: ['leg1', 1], rigid: 'shin1', mesh: p => { const d = along(p, restLeg[1].k, restLeg[1].a); const w = ramp(-d, -Z_KNEE, Z_KNEE); return [['shin1', 1 - w], ['thigh1', w]]; } }],
  ['thigh_far', { curve: ['leg1', 0], rigid: 'thigh1', mesh: p => { const d = along(p, restHip, restLeg[1].k) - len(sub(restLeg[1].k, restHip)); const w = ramp(d, -Z_KNEE, Z_KNEE); return [['thigh1', 1 - w], ['shin1', w]]; } }],
  ['shoe_far', { rigid: 'foot1', mesh: shoeMesh(1) }],
  ['shin_near', { curve: ['leg0', 1], rigid: 'shin0', mesh: p => { const d = along(p, restLeg[0].k, restLeg[0].a); const w = ramp(-d, -Z_KNEE, Z_KNEE); return [['shin0', 1 - w], ['thigh0', w]]; } }],
  ['thigh_near', { curve: ['leg0', 0], rigid: 'thigh0', mesh: p => { const d = along(p, restHip, restLeg[0].k) - len(sub(restLeg[0].k, restHip)); const w = ramp(d, -Z_KNEE, Z_KNEE); return [['thigh0', 1 - w], ['shin0', w]]; } }],
  ['shoe_near', { rigid: 'foot0', mesh: shoeMesh(0) }],
  ['neck', { rigid: 'neck' }],
  ['torso', { curve: ['torso', v => along(v, restHip, restNeck) < PELVIS ? 0 : 1], rigid: 'torso', mesh: p => { const d = along(p, restHip, restNeck) - PELVIS; const w = ramp(d, -Z_SPINE, Z_SPINE); return [['pelvis', 1 - w], ['chest', w]]; } }],
  // The scarf's tail behind the near arm (9 November 2026): it hangs down the back (scarf), where the near arm swings in front of it
  ['scarf_tail', { rigid: 'tailRigid', mesh: p => {
    const t = along(p, restTailPts[0], restTailPts[3]) / tailLen * 3;   // 0..3
    const out = [];
    for (let i = 0; i < 3; i++) {
      const lo = i === 0 ? -9 : i, hi = i === 2 ? 9 : i + 1;
      const w = (i === 0 ? 1 : ramp(t, lo - Z_TAIL * 3, lo + Z_TAIL * 3)) * (i === 2 ? 1 : 1 - ramp(t, hi - Z_TAIL * 3, hi + Z_TAIL * 3));
      if (w > 1e-4) out.push(['tail' + i, w]);
    }
    return out;
  } }],
  ['hand_near', { rigid: 'hand0' }],
  ['uarm_near', { curve: ['arm0', 0], rigid: 'uarm0', mesh: p => { const d = along(p, ARM[0].s, ARM[0].e) - ARM[0].UARM; const w = ramp(d, -Z_ELB, Z_ELB); return [['uarm0', 1 - w], ['farm0', w]]; } }],
  ['farm_near', { curve: ['arm0', 1], rigid: 'farm0', mesh: p => { const d = along(p, ARM[0].e, ARM[0].w); const w = ramp(-d, -Z_ELB, Z_ELB); return [['farm0', 1 - w], ['uarm0', w]]; } }],
  // The head in the PSD's order: the eye white under the features (pupils, lids and brows), not over them
  ['face', { rigid: 'head' }], ['eye_hi', { rigid: 'head' }], ['features', { rigid: 'head' }],
  // hairMesh: points far from the crown follow the hair bone (follow-through), points at the crown the head
  ['hair', state.hairMesh ? { rigid: 'head', mesh: p => { const w = ramp(len(sub(p, HAIR_PIVOT)), 0.15, 0.75); return [['head', 1 - w], ['hair', w]]; } } : { rigid: 'head' }],
  ['scarf_collar', { rigid: 'chest' }],
];

// ---------- Rig v2: the step 2 slots (RIG_SLOTS) and the bone each follows ----------
// pelvis and chest are rigid on their bones (hip -> waist, waist -> neck base) with a short blend across the waist (+-Z_WAIST units),
// so a bend turns the chest over the pelvis instead of bending the whole sweater; a finer grid there keeps the blend smooth.
// The shoes keep the crease at the ball until the toe split exists, then shoe and toe are rigid on foot and toe.
const Z_WAIST = 0.06;
const waistMesh = p => { const d = along(p, restHip, restNeck) - PELVIS; const w = ramp(d, -Z_WAIST, Z_WAIST); return [['pelvis', 1 - w], ['chest', w]]; };
// A skirt (a long coat's part below the hips; 11 November 2026): above the hip line it moves with the pelvis (the pelvis's image
// covers it there); below, the legs' share rises smoothly over SKIRT_DEPTH of the thigh's length; across its width the front
// follows the thigh in front (skirtF) and the back the thigh behind (skirtB), blended over the middle SKIRT_BAND of its width, so
// the coat opens over a stride, closes as the legs pass and lies on the lap when both thighs come up; below the knees (within
// Z_KNEE of them, as a thigh's mesh) the hem takes the legs' hanging maps (skirtFL, skirtBL). At most four bones a point: the
// legs' share is whole before the knees' band begins.
// SKIRT_CROSS is a share of the thigh's length (26 November 2026; 0.08 units until then): the knees' separation over which the coat's
// front and back trade thighs. It must span the knees' own travel as they pass: the grown-up's knees pass at about 10 units a
// second, so over 0.08 units each edge of the coat changed thighs within a 240 Hz step while the two thighs swung opposite ways,
// and reversed in one step (its back hem corner 100 px forward in a 30 fps frame, 32 px back in the next: Roger saw him shake).
const SKIRT_DEPTH = 0.25, SKIRT_BAND = 0.6, SKIRT_CROSS = 0.8, SKIRT_HANG = [40, 80], SKIRT_SIT = [45, 105];
const skirtMesh = box => {
  const u = norm(sub(restMid, restHip)), f = { x: u.y, y: -u.x }, depth = q => -dot2(sub(q, restHip), u), fore = q => dot2(sub(q, restHip), f);
  const thigh = (len(sub(restLeg[0].k, restHip)) + len(sub(restLeg[1].k, restHip))) / 2, knee = (depth(restLeg[0].k) + depth(restLeg[1].k)) / 2;
  const corners = [[box[0], box[1]], [box[2], box[1]], [box[0], box[3]], [box[2], box[3]]].map(([x, y]) => fore({ x: x / U, y: -y / U }));
  const lo = Math.min(...corners), hi = Math.max(...corners), mid = (lo + hi) / 2, half = SKIRT_BAND * (hi - lo) / 2;
  return p => {
    const legs = ramp(depth(p), 0, SKIRT_DEPTH * thigh), front = ramp(fore(p), mid - half, mid + half), hem = ramp(depth(p) - knee, -Z_KNEE, Z_KNEE);
    return [['skirtT', 1 - legs], ['skirtF', legs * front * (1 - hem)], ['skirtB', legs * (1 - front) * (1 - hem)],
      ['skirtFL', legs * front * hem], ['skirtBL', legs * (1 - front) * hem]].filter(([, w]) => w > 0);
  };
};
const V1_RULES = Object.fromEntries(PARTS);
// An image by key: ART.images (stand-ins and step 2 art, build.py and tools/load_art.js) or a first-PSD part of that name
const imageOf = k => (ART.images && ART.images[k]) || (ART.parts && ART.parts[k] ? { bbox: ART.parts[k].bbox, src: ART.parts[k].src } : null);
const SKIRT_HEM = (k => k ? restHip.y + k.bbox[3] / U : 0)(imageOf('skirt'));   // how far a coat's skirt hangs from the hip (units), or 0
// The skirt's reach in front of the hip and behind it (units), the depth under the hip where the legs have taken over from the pelvis
// (the squeezed coat keeps the cloth above it as it is), and the coat's pooling and flare (see `bones`): the longest tail lying behind
// the hip (units), how far the front edge may open from the back (radians), the hips' height over the coat's length between which that
// limit comes in, and the turn (radians) of the thigh past it over which the front then joins the hanging coat.
const SKIRT_BOX = imageOf('skirt') ? imageOf('skirt').bbox : null;
const SKIRT_BACK = SKIRT_BOX ? Math.max(restHip.x - SKIRT_BOX[0] / U, 0.01) : 0, SKIRT_FRONT = SKIRT_BOX ? SKIRT_BOX[2] / U - restHip.x : 0;
const SKIRT_D0 = SKIRT_DEPTH * (len(sub(restLeg[0].k, restHip)) + len(sub(restLeg[1].k, restHip))) / 2;
const SKIRT_X = SKIRT_CROSS * (len(sub(restLeg[0].k, restHip)) + len(sub(restLeg[1].k, restHip))) / 2;
// The skirt's hem as 29 samples across its width (rest point and the mesh weights there), for the ground check in `bones`
let skirtRowCache = null;
const skirtHemRow = () => {
  if (skirtRowCache) return skirtRowCache;
  const box = SKIRT_BOX, w = skirtMesh(box);
  return skirtRowCache = Array.from({ length: 29 }, (_, i) => { const p = { x: (box[0] + (box[2] - box[0]) * i / 28) / U, y: -box[3] / U }; return { x: p.x, y: p.y, w: w(p) }; });
};
const SKIRT_TAIL = 0.25, SKIRT_FLARE = 12 * D2R, SKIRT_CLAMP = [1.1, 1.33], SKIRT_FOLLOW = 25 * D2R, SKIRT_DROP = [15, 60], SKIRT_BOTH = [60, 80], SKIRT_DIP = [0.04, 0.3];
const hasToe = [!!imageOf('toe_near'), !!imageOf('toe_far')];
const V2_RULES = {
  shoe_far: hasToe[1] ? { rigid: 'foot1' } : V1_RULES.shoe_far, toe_far: { rigid: 'toe1' },
  shoe_near: hasToe[0] ? { rigid: 'foot0' } : V1_RULES.shoe_near, toe_near: { rigid: 'toe0' },
  pelvis: { rigid: 'pelvis', mesh: waistMesh, cell: 10, maxCells: 64 }, chest: { rigid: 'chest', mesh: waistMesh, cell: 10, maxCells: 64 },
  ...(imageOf('skirt') ? { skirt: { rigid: 'pelvis', mesh: skirtMesh(imageOf('skirt').bbox) } } : {}),
  cup: { rigid: 'hand0' }, book: { rigid: 'hand0' }, cane: { rigid: 'cane' }, shoulder_near: { rigid: 'cap0' },
  eye: { rigid: 'head' }, mouth: { rigid: 'head' }, hair_tuft_back: { rigid: 'tuft0' }, hair_tuft_front: { rigid: 'tuft1' },
};
// The slots this art draws: each attachment's image (the real art wins over a stand-in; the default may be the bare slot image)
function slotSet() {
  const out = [];
  for (const S of RIG_SLOTS) {
    const man = (ART.slots && ART.slots[S.slot]) || {};
    const def = man.default !== undefined ? man.default : S.default === undefined ? null : S.default;
    const atts = [...new Set([...(S.attachments || []), ...(man.attachments || [])])];
    const pick = a => {
      const have = (a === null ? [S.slot] : [`${S.slot}.${a}`, ...(a === def ? [S.slot] : [])]).filter(k => imageOf(k));
      return have.find(k => !imageOf(k).standIn) || have[0] || null;
    };
    const images = {};
    if (!atts.length) { const k = pick(null); if (k) images[''] = k; }
    else for (const a of atts) { const k = pick(a); if (k) images[a] = k; }
    const defKey = images[atts.length ? def : ''];
    if (!defKey) continue;   // no art: an optional slot (toes, props, tufts) is simply not drawn
    out.push({ slot: S.slot, default: atts.length ? def : null, attachments: Object.keys(images).filter(a => a !== ''), images,
      standIn: Object.fromEntries(Object.entries(images).map(([a, k]) => [a, !!imageOf(k).standIn])), rule: V2_RULES[S.slot] || V1_RULES[S.slot] });
  }
  return out;
}
const SLOTS = PART_SET === 'v2' ? slotSet() : null;

// ---------- Meshes: each part (v2: each image) is a grid over its bounding box (one quad when rigid) ----------
function buildMesh(name, rig, bbox, image) {
  const [x0, y0, x1, y1] = bbox;
  const w = x1 - x0, h = y1 - y0, cell = rig.cell || 22, most = rig.maxCells || 28;
  const nx = rig.mesh ? Math.max(2, Math.min(most, Math.ceil(w / cell))) : 1;
  const ny = rig.mesh ? Math.max(2, Math.min(most, Math.ceil(h / cell))) : 1;
  const rest = [], uvs = [], idx = [];
  for (let j = 0; j <= ny; j++) for (let i = 0; i <= nx; i++) {
    const ax = x0 + w * i / nx, ay = y0 + h * j / ny;
    rest.push({ x: ax / U, y: -ay / U }); uvs.push(i / nx, j / ny);
  }
  for (let j = 0; j < ny; j++) for (let i = 0; i < nx; i++) { const a = j * (nx + 1) + i, b = a + 1, c = a + nx + 1, d = c + 1; idx.push(a, b, c, b, d, c); }
  const wMesh = rig.mesh ? rest.map(rig.mesh) : null;
  const cParam = rig.curve ? rest.map(v => chainParam(rig.curve[0], typeof rig.curve[1] === 'function' ? rig.curve[1](v) : rig.curve[1], v)) : null;
  return { name, image, rig, rest, uvs, idx, wMesh, cParam, n: rest.length, pos: new Float32Array(rest.length * 2) };
}
// v1: one mesh per part. v2: one per slot (its default image), with `attachments` mapping each attachment name to its own mesh
// (built from its own box, on the slot's bone) and `standIn` telling whether the default image is a stand-in.
const meshes = PART_SET === 'v1' ? PARTS.map(([name, rig]) => buildMesh(name, rig, ART.parts[name].bbox, name))
  : SLOTS.map(S => {
    const key = S.images[S.default === null ? '' : S.default], m = buildMesh(S.slot, S.rule, imageOf(key).bbox, key);
    m.slot = S.slot; m.standIn = S.standIn[S.default === null ? '' : S.default]; m.attachments = {};
    for (const a of S.attachments) m.attachments[a] = S.images[a] === key ? m : Object.assign(buildMesh(S.slot, S.rule, imageOf(S.images[a]).bbox, S.images[a]), { slot: S.slot, standIn: S.standIn[a] });
    return m;
  });
const allMeshes = meshes.flatMap(m => [m, ...Object.values(m.attachments || {}).filter(x => x !== m)]);

// Version 5: a mesh's offsets for one shape (PSD px per vertex), cached by the shape's offsets array (a clip's shapes never change)
const deformCache = new WeakMap();
function vertexOffsets(m, L, offsets) {
  let byMesh = deformCache.get(offsets);
  if (!byMesh) { byMesh = new Map(); deformCache.set(offsets, byMesh); }
  let d = byMesh.get(m);
  if (!d) {
    d = new Float64Array(m.n * 2);
    for (let k = 0; k < m.n; k++) { const q = latticeOffset(L, offsets, m.rest[k].x * U, -m.rest[k].y * U); d[2 * k] = q[0]; d[2 * k + 1] = q[1]; }
    byMesh.set(m, d);
  }
  return d;
}
// Version 5: a mesh with a deformation (list: [[L, offsets, weight], ...]): each vertex's rest point moves by the weighted offsets
// (PSD px, y down), then is skinned as below with the weights and the limb curve's segment of its undisplaced point
function skinDeformed(m, B, C, list) {
  const useMesh = state.skin === 'mesh' && m.wMesh, cf = useMesh && m.cParam ? C[m.rig.curve[0]] : null, fl = state.flex;
  const ds = list.map(([L, off, w]) => [vertexOffsets(m, L, off), w]);
  for (let k = 0; k < m.n; k++) {
    let ox = 0, oy = 0;
    for (const [d, w] of ds) { ox += w * d[2 * k]; oy += w * d[2 * k + 1]; }
    const v = { x: m.rest[k].x + ox / U, y: m.rest[k].y - oy / U };
    if (!useMesh) { const q = B[m.rig.rigid](v.x, v.y); m.pos[2*k] = q[0]; m.pos[2*k+1] = q[1]; continue; }
    let X = 0, Y = 0, W = 0;
    for (const [bn, w] of m.wMesh[k]) { if (w <= 0) continue; const q = B[bn](v.x, v.y); X += q[0] * w; Y += q[1] * w; W += w; }
    X /= W; Y /= W;
    if (cf && fl > 0) { const kk = m.cParam[k][0], p = chainParam(m.rig.curve[0], kk, v); const q = cf(kk, p[1], p[2]); X = lerp(X, q[0], fl); Y = lerp(Y, q[1], fl); }
    m.pos[2*k] = X; m.pos[2*k+1] = Y;
  }
}
function skin(B, C, D) {
  for (const m of allMeshes) {
    if (D && D[m.name] && D[m.name].length) { skinDeformed(m, B, C, D[m.name]); continue; }
    const useMesh = state.skin === 'mesh' && m.wMesh;
    const cf = useMesh && m.cParam ? C[m.rig.curve[0]] : null, fl = state.flex;
    for (let k = 0; k < m.n; k++) {
      const v = m.rest[k];
      if (!useMesh) { const q = B[m.rig.rigid](v.x, v.y); m.pos[2*k] = q[0]; m.pos[2*k+1] = q[1]; continue; }
      let X = 0, Y = 0, W = 0;
      for (const [bn, w] of m.wMesh[k]) { if (w <= 0) continue; const q = B[bn](v.x, v.y); X += q[0] * w; Y += q[1] * w; W += w; }
      X /= W; Y /= W;
      if (cf && fl > 0) { const [kk, tt, nn] = m.cParam[k]; const q = cf(kk, tt, nn); X = lerp(X, q[0], fl); Y = lerp(Y, q[1], fl); }
      m.pos[2*k] = X; m.pos[2*k+1] = Y;
    }
  }
}

// ---------- Kinematics for the action player (clips/FORMAT.md, "Skeleton") ----------
// A pose as channels: root and hip translation, shoulder offsets and one rotation per bone, in degrees. fk turns channels into joints J;
// decompose turns any J (the walk's, the stand's) back into channels, so that procedural motion and clips blend bone by bone.
const BONES = RIG_BONES, MOVES = RIG_MOVES, CHANNELS = RIG_CHANNELS;
const angUp = (a, b) => Math.atan2(b.x - a.x, b.y - a.y) / D2R;     // direction a -> b from straight up, + forward
const angDown = (a, b) => Math.atan2(b.x - a.x, a.y - b.y) / D2R;   // direction a -> b from straight down, + forward
const wrapD = d => ((d % 360) + 540) % 360 - 180;                    // an angle difference in [-180, 180)
function fk(P) {
  const rootX = P['root.x'];
  const J = { hip: { x: rootX + P['hip.x'], y: groundY(rootX) + P['root.y'] + P['hip.y'] } };
  const l1 = P['pelvis.rot'], l2 = l1 + P['chest.rot'], l3 = l2 + P['neck.rot'], hA = l3 + P['head.rot'];
  J.spineMid = add(J.hip, up(l1, PELVIS)); J.neck = add(J.spineMid, up(l2, CHEST));
  J.headBase = add(J.neck, up(l3, NECK)); J.head = add(J.headBase, up(hA, HEADL)); J.headAngle = hA;
  const chestF = frame(J.spineMid, J.neck); J.chestF = chestF;
  J.leg = [0, 1].map(i => {
    const th = P[`thigh${i}.rot`], sh = th - P[`shin${i}.rot`], knee = add(J.hip, down(th, THIGH));
    return { knee, ankle: add(knee, down(sh, SHIN)), pitch: sh + P[`foot${i}.rot`], toe: P[`toe${i}.rot`], miss: 0 };
  });
  J.arm = [0, 1].map(i => {
    const sl = shoulderLocal[i], A = ARM[i];
    const shoulder = fromLocal(chestF, { a: sl.a + P[`shoulder${i}.y`], b: sl.b - P[`shoulder${i}.x`] });
    const a0 = P[`uarm${i}.rot`] - l2, a1 = a0 + P[`farm${i}.rot`], a2 = a1 + P[`hand${i}.rot`];
    const elbow = add(shoulder, down(a0, A.UARM)), wrist = add(elbow, down(a1, A.FARM));
    return { shoulder, elbow, wrist, hand: add(wrist, down(a2, HAND)), bow: 0 };
  });
  J.cane = null;
  return J;
}
function decompose(J, rootX) {
  const P = { 'root.x': rootX, 'root.y': 0, 'hip.x': J.hip.x - rootX, 'hip.y': J.hip.y - groundY(rootX) };
  const l1 = angUp(J.hip, J.spineMid), l2 = angUp(J.spineMid, J.neck), l3 = angUp(J.neck, J.headBase), hA = angUp(J.headBase, J.head);
  P['pelvis.rot'] = l1; P['chest.rot'] = l2 - l1; P['neck.rot'] = l3 - l2; P['head.rot'] = hA - l3;
  const chestF = frame(J.spineMid, J.neck);
  for (const i of [0, 1]) {
    const L = J.leg[i], th = angDown(J.hip, L.knee), sh = angDown(L.knee, L.ankle);
    P[`thigh${i}.rot`] = th; P[`shin${i}.rot`] = wrapD(th - sh); P[`foot${i}.rot`] = wrapD(L.pitch - sh); P[`toe${i}.rot`] = L.toe || 0;
    const A = J.arm[i], loc = toLocal(chestF, A.shoulder), sl = shoulderLocal[i];
    P[`shoulder${i}.x`] = sl.b - loc.b; P[`shoulder${i}.y`] = loc.a - sl.a;
    const a0 = angDown(A.shoulder, A.elbow), a1 = angDown(A.elbow, A.wrist), a2 = angDown(A.wrist, A.hand);
    P[`uarm${i}.rot`] = a0 + l2; P[`farm${i}.rot`] = wrapD(a1 - a0); P[`hand${i}.rot`] = wrapD(a2 - a1);
  }
  return P;
}
// A foot on its support as the rig's stance model has it: the flat-heel point (where the heel would touch if the sole were flat; world),
// and the roll from the support's angle th (+ toes up, turning about the heel; - heel up, turning about the ball with the toe flat).
// A foot in the air (its flat-heel point above the ground) turns about a pivot that moves smoothly from the ball to the heel within a
// band of degrees around flat (0 itself excepted): the ankle's offset from the flat-heel point is the two pivots' offsets blended by
// smoother over the band (the toe's bend too), so a roll that crosses 0 while it changes moves the ankle with no break in its velocity.
// Turning about one point and then the other, it broke by (HEEL + BALL) x the roll rate in one step: 557 px/s at the knee in every
// start of the walk, 815 px/s in kick_stone (1 November 2026). The band grows from 0 with the flat-heel point on the ground to
// PIVOT_BAND degrees at PIVOT_LIFT units above it, so a foot on the ground pivots on its heel or its ball exactly, as before, bit for
// bit (a loaded foot rolls on the edge it stands on). The rolls cross 0 in the air 10 to 40 px up (the start's step, the kick).
const PIVOT_BAND = 15;
const PIVOT_LIFT = CHAR ? 0.06 * KB : 0.06;   // (on another body, its legs' length over the reference's)
const pivotWidth = lift => lift > 0 ? PIVOT_BAND * smoother(lift / PIVOT_LIFT) : 0;
// The ankle's offset from the flat-heel point at a roll for a band of width w (0: the heel or the ball as before), and the toe's bend
function footOffset(roll, th, w) {
  const pitch = th + roll;
  if (roll === 0 || !(Math.abs(roll) < w)) {
    if (roll >= 0) return { off: rot({ x: HEEL, y: ANK }, pitch), toe: 0 };
    return { off: add(mul({ x: Math.cos(th * D2R), y: Math.sin(th * D2R) }, HEEL + BALL), rot({ x: -BALL, y: ANK }, pitch)), toe: -roll };
  }
  const s = smoother((roll + w) / (2 * w));
  const h = rot({ x: HEEL, y: ANK }, pitch), b = add(mul({ x: Math.cos(th * D2R), y: Math.sin(th * D2R) }, HEEL + BALL), rot({ x: -BALL, y: ANK }, pitch));
  return { off: { x: b.x + (h.x - b.x) * s, y: b.y + (h.y - b.y) * s }, toe: -roll * (1 - s) };
}
function footFromContact(c, th) {
  const pitch = th + c.roll, heelG = { x: c.x, y: c.y }, w = c.roll !== 0 ? pivotWidth(c.y - groundY(c.x)) : 0;
  if (Math.abs(c.roll) < w) { const f = footOffset(c.roll, th, w); return { ankle: add(heelG, f.off), pitch, toe: f.toe }; }
  if (c.roll >= 0) return { ankle: add(heelG, rot({ x: HEEL, y: ANK }, pitch)), pitch, toe: 0 };
  const ball = add(heelG, mul({ x: Math.cos(th * D2R), y: Math.sin(th * D2R) }, HEEL + BALL));
  return { ankle: add(ball, rot({ x: -BALL, y: ANK }, pitch)), pitch, toe: -c.roll };
}
// The inverse: on the ground as before; in the air the band's width depends on the flat-heel point being found, so it is found by eight
// steps of fixed-point iteration from the pivot outside the band (a contact read back misses the one a foot was made from by at most
// 0.003 px)
function contactOf(leg, th) {
  const roll = leg.pitch - th;
  let h;
  if (roll >= 0) h = sub(leg.ankle, rot({ x: HEEL, y: ANK }, leg.pitch));
  else { const ball = sub(leg.ankle, rot({ x: -BALL, y: ANK }, leg.pitch)); h = sub(ball, mul({ x: Math.cos(th * D2R), y: Math.sin(th * D2R) }, HEEL + BALL)); }
  if (roll !== 0 && Math.abs(roll) < pivotWidth(h.y - groundY(h.x))) {
    for (let k = 0; k < 8; k++) h = sub(leg.ankle, footOffset(roll, th, pivotWidth(h.y - groundY(h.x))).off);
  }
  return { x: h.x, y: h.y, roll };
}
// Two-bone IK; of its two solutions, the one whose middle joint lies nearer the FK pose's (pole), so knees and elbows keep their side
function ikNear(root, target, a, b, pole, soft) {
  const s1 = ik2(root, target, a, b, 1, soft), s2 = ik2(root, target, a, b, -1, soft);
  return len(sub(s1.mid, pole)) <= len(sub(s2.mid, pole)) ? s1 : s2;
}
// Two-bone IK with the middle joint on a chosen side: the end segment turned counter-clockwise from the first ('forward', as a
// positive farm.rot) or clockwise ('back'); no flip when the FK pose is ambiguous
function ikFold(root, target, a, b, fold, soft) {
  const s1 = ik2(root, target, a, b, 1, soft), m = sub(s1.mid, root), e = sub(s1.end, s1.mid), ccw = m.x * e.y - m.y * e.x > 0;
  return ccw === (fold === 'forward') ? s1 : ik2(root, target, a, b, -1, soft);
}
// Leg i towards a foot (ankle, pitch, toe) with weight w: the IK's thigh and shin angles blend with the FK ones. The knee always
// bends forward (the solution counter-clockwise of hip -> ankle, as the walk's), whatever the FK pose
function legTo(J, i, foot, w, soft) {
  const L = J.leg[i], s = ik2(J.hip, foot.ankle, THIGH, SHIN, 1, soft);
  const th0 = angDown(J.hip, L.knee), sh0 = angDown(L.knee, L.ankle);
  const th = th0 + wrapD(angDown(J.hip, s.mid) - th0) * w, sh = sh0 + wrapD(angDown(s.mid, s.end) - sh0) * w;
  const knee = add(J.hip, down(th, THIGH)), ankle = add(knee, down(sh, SHIN));
  J.leg[i] = { knee, ankle, pitch: lerp(L.pitch, foot.pitch, w), toe: lerp(L.toe || 0, foot.toe, w), miss: len(sub(ankle, foot.ankle)) * w };
}
// Arm i's wrist towards target with weight w; the hand keeps its angle to the forearm. The elbow takes the solution nearer the FK
// elbow, or (version 2, fold) the one whose forearm folds 'forward' (as a positive farm.rot) or 'back'
function armTo(J, i, target, w, soft, fold) {
  const A = J.arm[i], s = fold ? ikFold(A.shoulder, target, ARM[i].UARM, ARM[i].FARM, fold, soft) : ikNear(A.shoulder, target, ARM[i].UARM, ARM[i].FARM, A.elbow, soft);
  const a00 = angDown(A.shoulder, A.elbow), a10 = angDown(A.elbow, A.wrist), a20 = angDown(A.wrist, A.hand);
  const a0 = a00 + wrapD(angDown(A.shoulder, s.mid) - a00) * w, a1 = a10 + wrapD(angDown(s.mid, s.end) - a10) * w;
  const elbow = add(A.shoulder, down(a0, ARM[i].UARM)), wrist = add(elbow, down(a1, ARM[i].FARM));
  J.arm[i] = { ...A, elbow, wrist, hand: add(wrist, down(a1 + wrapD(a20 - a10), HAND)) };
}
// Frames for IK target spaces: origin, up axis u and forward axis f (u turned 90 degrees clockwise; forward = +x when upright)
const axes = (o, a) => { const u = up(a, 1); return { o, u, f: { x: u.y, y: -u.x } }; };
const inFrame = (F, x, y) => add(F.o, add(mul(F.f, x), mul(F.u, y)));
const ofFrame = (F, p) => { const d = sub(p, F.o); return { x: dot2(d, F.f), y: dot2(d, F.u) }; };

// ---------- Rig v2 kinematics: bone spaces, the hand's reach, the head's look-at ----------
// A bone space (clips/FORMAT.md, "IK targets"): origin at the bone's start joint, y along the bone (start -> end), x square to it
// towards the bone's front: forward for the spine and the head when upright, forward for a limb hanging down. Its turn is the
// bone's world rotation from the drawn pose (degrees, counter-clockwise +, the convention of the down-measured angles).
const UPRIGHT = { pelvis: 1, chest: 1, neck: 1, head: 1 };
const BONE_SPACE_NAMES = ['pelvis', 'chest', 'neck', 'head', 'thigh0', 'thigh1', 'shin0', 'shin1', 'uarm0', 'uarm1', 'farm0', 'farm1', 'hand0', 'hand1'];
function boneEnds(name, J) {
  const i = +name[name.length - 1];
  switch (name.replace(/[01]$/, '')) {
    case 'pelvis': return [J.hip, J.spineMid];
    case 'chest': return [J.spineMid, J.neck];
    case 'neck': return [J.neck, J.headBase];
    case 'head': return [J.headBase, J.head];
    case 'thigh': return [J.hip, J.leg[i].knee];
    case 'shin': return [J.leg[i].knee, J.leg[i].ankle];
    case 'uarm': return [J.arm[i].shoulder, J.arm[i].elbow];
    case 'farm': return [J.arm[i].elbow, J.arm[i].wrist];
    case 'hand': return [J.arm[i].wrist, J.arm[i].hand];
  }
  return null;
}
const REST_BONE_J = { hip: restHip, spineMid: restMid, neck: restNeck, headBase: restHeadBase, head: add(restHeadBase, up(REST_HEAD, HEADL)),
  leg: restLeg.map(l => ({ knee: l.k, ankle: l.a })), arm: ARM.map(a => ({ shoulder: a.s, elbow: a.e, wrist: a.w, hand: add(a.w, mul(norm(sub(a.w, a.e)), HAND)) })) };
function boneFrame(name, J) {
  const [s, e] = boneEnds(name, J), u = norm(sub(e, s));
  return { o: s, u, f: UPRIGHT[name] ? { x: u.y, y: -u.x } : { x: -u.y, y: u.x } };
}
function boneTurn(name, J) {
  const [s, e] = boneEnds(name, J), [rs, re] = boneEnds(name, REST_BONE_J);
  return wrapD(Math.atan2(e.y - s.y, e.x - s.x) / D2R - Math.atan2(re.y - rs.y, re.x - rs.x) / D2R);
}
// Arm i towards a target with weight w, generalising armTo: opt.hand lands the hand's end (HAND past the wrist: the middle of the
// drawn hand, the palm, which is the contact for a hand on the body; the drawn fingertips reach HAND_TIP, so a hand meant to touch the
// ground with its fingers needs its target HAND_TIP - HAND higher, and the lints warn when the fingers go into the ground) instead of the wrist;
// opt.rot (degrees from straight down, + forward, in the world) sets the hand's angle, blended by w; without it the hand keeps its
// angle to the forearm, as in armTo; opt.fold ('forward' or 'back') fixes the elbow's side.
function armReach(J, i, target, w, soft, opt) {
  const A = J.arm[i], a20 = angDown(A.wrist, A.hand), a10 = angDown(A.elbow, A.wrist);
  let wristT = target;
  if (opt.hand && opt.rot !== null && opt.rot !== undefined) wristT = sub(target, down(opt.rot, HAND));
  else if (opt.hand) for (let k = 0; k < 4; k++) {   // the hand turns with the forearm, so find the wrist whose hand lands on the target
    const T = { arm: J.arm.slice() }; armTo(T, i, wristT, 1, soft, opt.fold);
    wristT = sub(target, sub(T.arm[i].hand, T.arm[i].wrist));
  }
  armTo(J, i, wristT, w, soft, opt.fold);
  if (opt.rot !== null && opt.rot !== undefined) {
    const B = J.arm[i], h0 = angDown(B.elbow, B.wrist) + wrapD(a20 - a10), h = h0 + wrapD(opt.rot - h0) * w;
    J.arm[i] = { ...B, hand: add(B.wrist, down(h, HAND)) };
  }
}
// A folded arm does not bow (15 November 2026). The bow (the follow-through's `bow`, up to 0.06 units, drawn by `flex`) bends a
// limb's drawn curve sideways at its middle; on an arm folded past about 115 degrees that middle lies in the fold, and the bowed curve
// crosses itself there, so the sleeve's strips tear open as the arm swings (the older man's far arm as his yawning hand comes down,
// 364 px of hole on Home; the reference's near arm as the seated yawn's hand goes back to its knee on the steepest tier, 153 px). A
// fast swing at a fixed fold (the probe's seam check) tears nowhere below about 115 degrees and does from about 120, and tears nowhere
// with the bow off (up to 147 degrees). The share of its bow arm A keeps: all of it up to BOW_FOLD[0] degrees of fold (either way),
// none from BOW_FOLD[1].
const BOW_FOLD = [95, 115];
function bowRoom(A) {
  const u = sub(A.elbow, A.shoulder), v = sub(A.wrist, A.elbow);
  const fold = Math.abs(Math.atan2(u.x * v.y - u.y * v.x, u.x * v.x + u.y * v.y)) / D2R;
  return fold <= BOW_FOLD[0] ? 1 : 1 - smoother((fold - BOW_FOLD[0]) / (BOW_FOLD[1] - BOW_FOLD[0]));
}
// The face a hand reaches for (15 November 2026): the mouth and the brow (landmarks `mouth`, `brow`) in the head's frame at rest, or
// null. Every body's head is assumed drawn on the reference's axis (REST_HEAD; no pivot gives it), but a face is not drawn alike on
// it: the older man's is painted turned down about 18 degrees, so a target in the head's space scaled by the head's size alone put
// his yawning hand over his eye. On a body whose art and the reference's both have them, FACE_MAP is the turn (degrees, + forward),
// the scale and the origin (in the head's frame at rest) that carry the reference's mouth and brow onto the body's; the player's head
// space is that frame (spaceOrigin) and retargetMap scales the head's targets by its scale. null on the reference (and on a body
// without the landmarks: the head's size scales them, as before).
const faceOf = M => {
  if (!M || !M.mouth || !M.brow) return null;
  const P = k => ({ x: M[k][0] / U, y: -M[k][1] / U }), F = axes(P('headBase'), REST_HEAD);
  return { mouth: ofFrame(F, P('mouth')), brow: ofFrame(F, P('brow')) };
};
const FACE = faceOf(L);
const FACE_MAP = (() => {
  const ref = CHAR ? faceOf(CHAR.reference.landmarks) : null;
  if (!FACE || !ref) return null;
  const vr = sub(ref.brow, ref.mouth), vb = sub(FACE.brow, FACE.mouth), scale = len(vb) / len(vr);
  const turn = (Math.atan2(vb.x, vb.y) - Math.atan2(vr.x, vr.y)) / D2R, c = Math.cos(turn * D2R), s = Math.sin(turn * D2R);
  const m = mul(ref.mouth, scale), o = sub(FACE.mouth, { x: m.x * c + m.y * s, y: -m.x * s + m.y * c });
  return { turn, scale, o };
})();
// The eye in a pose of the head (head base, head axis angle), and the elevation its gaze has there (degrees, + up)
const EYE_LOCAL = ofFrame(axes(restHeadBase, REST_HEAD), REST_EYE);
const eyeAt = (headBase, headAngle) => inFrame(axes(headBase, headAngle), EYE_LOCAL.x, EYE_LOCAL.y);
const gazeOf = headAngle => REST_HEAD - headAngle;
// Head look-at on the channels P (pitch only; a 2-D side view cannot turn the head): the neck and the head turn so the gaze from the
// eye passes through the world point T, the head's axis kept within LOOK's range of the chest's, the neck taking LOOK.neck of the
// turn; then the turn is applied with weight w. Returns the weight used (lower for a target behind the face), the elevation still
// missing at full weight (degrees, + the target is higher) and the eye attachment for it ('up' or null).
function lookAt(P, neckPt, T, w) {
  const l2 = P['pelvis.rot'] + P['chest.rot'];
  let n = P['neck.rot'], h = P['head.rot'], wEff = w, err = 0, phi = 0;
  for (let k = 0; k < 3; k++) {
    const l3 = l2 + n, hA = l3 + h, E = eyeAt(add(neckPt, up(l3, NECK)), hA);
    phi = Math.atan2(T.y - E.y, T.x - E.x) / D2R;
    if (k === 0) wEff = w * (1 - smoother((Math.abs(phi) - LOOK.behind[0]) / (LOOK.behind[1] - LOOK.behind[0])));
    const p = clamp(phi, -LOOK.behind[0], LOOK.behind[0]), want = clamp(REST_HEAD - p, l2 + LOOK.up, l2 + LOOK.down), d = want - hA;
    n += LOOK.neck * d; h += (1 - LOOK.neck) * d;
    err = p - gazeOf(want);
  }
  if (wEff > 0) { P['neck.rot'] += (n - P['neck.rot']) * wEff; P['head.rot'] += (h - P['head.rot']) * wEff; }
  return { w: wEff, error: err, eye: err > LOOK.eyeUp ? 'up' : null };
}
// The head joints from the channels after a change to neck.rot or head.rot (the same sums as fk)
function headFromChannels(J, P) {
  const l1 = P['pelvis.rot'], l2 = l1 + P['chest.rot'], l3 = l2 + P['neck.rot'], hA = l3 + P['head.rot'];
  J.headBase = add(J.neck, up(l3, NECK)); J.head = add(J.headBase, up(hA, HEADL)); J.headAngle = hA;
}
// The walk's step geometry for the current variant, body, spirit and slope (solve's cfg): cycle T, hip travel D per cycle, stance share
// beta, and c0, how far ahead of the hip the flat-heel point lands
function gaitInfo() {
  const W = WALK_SETS[state.walk], B = BODY[state.body], P = SPIRIT[state.spirit], th = slopeShown;
  const T = state.loopT || W.cycle / P.cad, D = 2 * W.stepLen * W.stride * B.s * Math.cos(th * D2R);
  return { T, D, beta: W.beta, c0: 0.5 * D * W.beta + W.bias + W.biasSlope * Math.tan(th * D2R), rollIn: W.rollIn, heelRise: W.heelRise, strike: W.strike };
}
// Moves the walk along the ground (hipX) or sets its phase, carrying the springs' memory along so nothing jolts
function setGait(g) {
  if (g.hipX !== undefined) {
    const dx = g.hipX - hipX, dy = groundY(g.hipX) - groundY(hipX);
    hipX = g.hipX;
    if (S.scarf.last) S.scarf.last = { x: S.scarf.last.x + dx, y: S.scarf.last.y + dy };
    if (S.hipY) { S.hipY.x += dy; if (S.hipY.g !== undefined) S.hipY.g += dy; }
    if (S._lastHipY !== undefined) S._lastHipY += dy;
    F.forEach(f => { if (f.anchor !== null) f.anchor += dx; });
  }
  // (a new phase restarts the gait: no change of gait carries over it)
  if (g.phase !== undefined) { phase = g.phase; if (anchored) forgetGait(); }
}

// ---------- Driving the rig ----------
function reset() {
  hipX = 0; phase = 0; simT = 0;
  for (const k of ['arm', 'elbow', 'wrist', 'bow']) S[k].forEach(s => { s.x = 0; s.v = 0; });
  S.head = { x: 0, v: 0 }; S.scarf = scarfState(); S.hipY = null; S._lastHipY = undefined;
  forgetGait();
}
// One frame: the slope eases to its new value (easeSlope), time advances unless still, and the pose is solved
function update(dt, opts) {
  const still = !!(opts && opts.still), ease = !!(opts && opts.easeSlope);
  if (ease) slopeShown = still ? slopeDeg : lerp(slopeShown, slopeDeg, 1 - Math.exp(-dt * 3));
  if (!still) simT += dt;
  return solve(state.posture, still ? 0 : dt, still);
}
// n steps of dt (the tools' fixed-step simulation); returns the last pose
function step(n, dt) { let J = null; for (let i = 0; i < n; i++) { simT += dt; J = solve(state.posture, dt, false); } return J; }

return {
  state, BODY, SPIRIT, SLOPE, POSTURE, VARIANTS, meshes,
  solve, bones, chains, update, step, reset,
  // returns the bones (attachments with their own box use them). deform (version 5, optional): the player's frame.deform, { part:
  // [[L, offsets, weight], ...] }; without it every vertex is skinned exactly as before
  pose: (J, deform) => { const B = bones(J); skin(B, chains(J), deform ? deformFor(deform, PART_SET) : null); return B; },
  setSlope: d => { slopeDeg = d; slopeShown = d; },
  setSlopeTarget: d => { slopeDeg = d; },
  groundY, slopeShown: () => slopeShown,
  consts: { U, THIGH, SHIN, LEG, HEEL, ANK, BALL, TOE, FIG_H, footLen, REST_FOOT, REST_HEAD, PELVIS, CHEST, NECK, HEADL,
    // Rig v2: the waist (rest point and blend), the drawn chest and near upper arm angles, the eye, the look-at's range, tuft roots
    WAIST: restMid, Z_WAIST, REST_CHEST, REST_UARM0, REST_EYE, LOOK, TUFT_ROOT, STAND_FEET,
    // Characters: the hand's length, the head's size (head base to crown), the leg against the reference's, the drawn lean kept
    HAND, HEAD_SIZE, KB, REST_LEAN, STAND_HIP,
    // The face a hand reaches for (mouth, brow in the head's frame at rest), and its map from the reference's (both null on the reference)
    FACE, FACE_MAP,
    // A prop held (character.json `holds`), or null; the near arm's hold (holdArm) applies it to a pose; its planted step
    // (holds.plant, units and radians), or null; whether the far arm is still (arms.far)
    HOLD, PLANT, FAR_STILL, SEAT_FEET,
    // The drawn hands' reach past the wrist (near, far): the fingertips (`hand` above is the palm)
    HAND_TIP },
  // Characters: the art's `character` (characters/<id>/character.json, with the reference's landmarks), or null for the reference
  character: CHAR,
  // getGait: the gait's state; gaitK (1 when no change of gait is under way) and anchored (the feet stand where they landed) since
  // 9 November 2026. RUN_SETS: the runs (walk-variants.json `runs`, scaled to a character's legs), state.run names the one played.
  gaitInfo, setGait, getGait: () => ({ hipX, phase, simT, gaitK: G.k, anchored }), RUN_SETS, gaitCfg: () => gaitCfg(G.set || WALK_SETS[state.walk], BODY[state.body], SPIRIT[state.spirit], slopeShown),
  // The action player's kinematics (clips/FORMAT.md)
  kin: { BONES, CHANNELS, MOVES, fk, decompose, footFromContact, contactOf, legTo, armTo, axes, inFrame, ofFrame, angUp, angDown, wrapD,
    scarf, scarfState, scarfTargets, SCARF, ARM, shoulderLocal, holdArm, holdGap, plantArm, plantPlan, plantSeated, seatTipX,
    // Rig v2
    BONE_SPACES: BONE_SPACE_NAMES, boneFrame, boneTurn, armReach, bowRoom, BOW_FOLD, lookAt, eyeAt, gazeOf, headFromChannels, JOINT_LIMITS: RIG_JOINT_LIMITS,
    jointAngle: rigJointAngle,
    // The drawn fingertips of arm i in a pose J: HAND_TIP past the wrist along the hand
    handTip: (J, i) => { const A = J.arm[i]; return add(A.wrist, mul(norm(sub(A.hand, A.wrist)), HAND_TIP[i])); } },
  // Rig v2: which parts this rig draws ('v1' or 'v2'); the v2 slots with their attachments and images (null for v1); the base
  // back-to-front names and the order after a draw-order change (orderParts); an image's box and source by key
  partSet: PART_SET, slots: SLOTS,
  // Rig data for people and tools: bones' Chinese labels and groups (BONE_INFO; `bones` above is the posing function), the rotation
  // limits per bone ({ bone: { min, max } }, degrees, JOINT_LIMITS; a thigh's with `against: 'pelvis'`: the hip, rigJointAngle), and
  // the joints where two parts meet: each with its parts in this rig's art set, the part on top and the covered part (whose end is a
  // cut edge), the rest pivot (rig units) and the half width
  boneInfo: BONE_INFO,
  limits: Object.fromEntries(Object.entries(RIG_JOINT_LIMITS).map(([c, [min, max]]) => [c.slice(0, c.indexOf('.')),
    RIG_LIMIT_AGAINST[c] ? { min, max, against: RIG_LIMIT_AGAINST[c].slice(0, RIG_LIMIT_AGAINST[c].indexOf('.')) } : { min, max }])),
  joints: JOINT_EDGES.filter(j => !j.v2only || PART_SET === 'v2').map(j => {
    const parent = PART_SET === 'v2' && j.v2 ? j.v2 : j.parent, child = PART_SET === 'v2' && j.v2child ? j.v2child : j.child;
    const at = j.at === 'waist' ? restMid : j.at === 'shoulderF' ? fromLocal(restChestF, shoulderLocal[1]) : R(j.at);
    const top = j.top === 'parent' ? parent : child;
    return { joint: j.joint, label: j.label, parent, child, top, covered: top === parent ? child : parent, at, radius: j.half / U };
  }),
  baseOrder: () => meshes.map(m => m.name),
  orderFor: arr => orderParts(meshes.map(m => m.name), typeof arr === 'string' ? CLIP_ORDERS_V2[arr] : arr),
  imageOf,
};
}
// =====================================================================================================================================
// Action clips (clips/FORMAT.md): parsing, sampling, and the player that layers keyframed clips over the procedural walk and stand,
// solves their IK targets and adds the automatic secondary motion (breathing, blinks, follow-through, hair, scarf). Pure and deterministic.
// =====================================================================================================================================
const CLIP_FORMAT = 'longroad-clip', CLIP_VERSION = 1;
// Named easings are cubic Béziers in the CSS convention (x1, y1, x2, y2); smooth, linear and hold are their own interpolations
const CLIP_EASES = { in: [0.42, 0, 1, 1], out: [0, 0, 0.58, 1], inOut: [0.42, 0, 0.58, 1],
  backIn: [0.36, 0, 0.66, -0.56], backOut: [0.34, 1.56, 0.64, 1], backInOut: [0.68, -0.6, 0.32, 1.6] };
const CLIP_EASE_NAMES = ['smooth', 'linear', 'hold', ...Object.keys(CLIP_EASES)];
// IK effectors, their channels and the spaces their targets may be given in
const CLIP_EFFECTORS = {
  hand0: { channels: ['x', 'y', 'weight'], spaces: ['head', 'chest', 'root', 'ground', 'seat'] },
  hand1: { channels: ['x', 'y', 'weight'], spaces: ['head', 'chest', 'root', 'ground', 'seat'] },
  foot0: { channels: ['x', 'y', 'roll', 'weight'], spaces: ['ground', 'root', 'seat'] },
  foot1: { channels: ['x', 'y', 'roll', 'weight'], spaces: ['ground', 'root', 'seat'] },
  hip: { channels: ['x', 'y', 'weight'], spaces: ['seat', 'root', 'ground'] },
};
const CLIP_TRACKS = ['body', 'gesture'];   // composited in this order; within a track a new clip crossfades over the current one
const CLIP_EVENTS = ['footPlant', 'loopStart', 'canInterrupt', 'contact'];
// Draw-order arrangements a clip may switch to (an `order` step track): parts moved to just after another part. With the step 2
// parts the near arm takes its shoulder cap along (absent parts are skipped, so version 1 art draws as before).
const CLIP_ORDERS = { nearArmFront: { move: ['uarm_near', 'shoulder_near', 'farm_near', 'hand_near'], after: 'hair' }, nearHandFront: { move: ['hand_near'], after: 'hair' } };
const CLIP_PARTS = ['hand_far', 'farm_far', 'uarm_far', 'shin_far', 'thigh_far', 'shoe_far', 'shin_near', 'thigh_near', 'shoe_near', 'neck', 'torso',
  'scarf_tail', 'hand_near', 'uarm_near', 'farm_near', 'face', 'eye_hi', 'features', 'hair', 'scarf_collar'];

// ---------- Format version 2 (clips/FORMAT.md, "Version 2"): additive; a file that uses none of it stays version 1 ----------
// CLIP_VERSION stays the version a writer gives a clip without version 2 keys (clipMinVersion tells which a clip needs).
// Version 3 (FORMAT.md, "Version 3"): feet named by stance and foot targets relative to the foot's contact.
// Version 4 (FORMAT.md, "Version 4"): cyclic loops (loop.cyclic).
// Version 5 (FORMAT.md, "Version 5"): corrective deformations of the painted parts (deform), keyed like other channels.
const CLIP_VERSIONS = [1, 2, 3, 4, 5], CLIP_VERSION_MAX = 5;
const CLIP_SLOTS = RIG_SLOTS.map(s => s.slot);
// Swap keys a clip may use: the first PSD's parts and the step 2 slots
const CLIP_SWAP_KEYS = [...new Set([...CLIP_PARTS, ...CLIP_SLOTS])];
// Aliases between the two art sets' swaps, `part@attachment` (or `part@*` for any) -> the swaps the other set shows for it ('*' is
// the same attachment). A swap without an entry passes through when the set has that part, and is dropped otherwise.
const SWAP_ALIASES = {
  v2: { 'features@eyesHalf': { eye: 'half' }, 'features@eyesClosed': { eye: 'closed' }, 'features@none': { eye: 'none', mouth: 'none' },
    'eye_hi@*': {}, 'torso@*': { chest: '*', pelvis: '*' } },
  v1: { 'eye@half': { features: 'eyesHalf', eye_hi: 'eyesHalf' }, 'eye@closed': { features: 'eyesClosed', eye_hi: 'none' }, 'eye@none': { eye_hi: 'none' },
    'eye@*': {}, 'mouth@*': {}, 'hand_near@relaxed': {}, 'hand_far@relaxed': {}, 'scarf_tail@blown': {}, 'chest@none': { torso: 'none' }, 'chest@*': {}, 'pelvis@*': {} },
};
// Swaps (part or slot -> attachment) as an art set ('v1' or 'v2') shows them
function swapsFor(swaps, set) {
  const own = set === 'v1' ? CLIP_PARTS : CLIP_SLOTS, al = SWAP_ALIASES[set], out = {};
  for (const [k, v] of Object.entries(swaps)) {
    const a = al[`${k}@${v}`] || al[`${k}@*`];
    if (a) { for (const [k2, v2] of Object.entries(a)) out[k2] = v2 === '*' ? v : v2; }
    else if (own.includes(k)) out[k] = v;
  }
  return out;
}
// Draw-order arrangements of version 2: the version 1 names and the far hand in front of the hair (scratching with the far hand)
const CLIP_ORDERS_V2 = Object.assign({}, CLIP_ORDERS, { farHandFront: { move: ['hand_far'], after: 'hair' } });
// IK effectors of version 2: the hands also reach into bone spaces (the other arm's too) and may set their angle (rot) and land
// their end instead of the wrist (reach: 'hand'); `look` aims the head. capture: the channels a pin captures when unkeyed.
const BONE_SPACES_TRUNK_LEGS = ['pelvis', 'neck', 'thigh0', 'thigh1', 'shin0', 'shin1'];
const CLIP_EFFECTORS_V2 = {
  hand0: { channels: ['x', 'y', 'rot', 'weight'], capture: ['x', 'y'], options: { reach: ['wrist', 'hand'], fold: ['forward', 'back'] },
    spaces: ['head', 'chest', 'root', 'ground', 'seat', ...BONE_SPACES_TRUNK_LEGS, 'uarm1', 'farm1', 'hand1'] },
  hand1: { channels: ['x', 'y', 'rot', 'weight'], capture: ['x', 'y'], options: { reach: ['wrist', 'hand'], fold: ['forward', 'back'] },
    spaces: ['head', 'chest', 'root', 'ground', 'seat', ...BONE_SPACES_TRUNK_LEGS, 'uarm0', 'farm0', 'hand0'] },
  foot0: { channels: ['x', 'y', 'roll', 'weight'], capture: ['x', 'y', 'roll'], options: { relative: [true, false] }, spaces: ['ground', 'root', 'seat'] },
  foot1: { channels: ['x', 'y', 'roll', 'weight'], capture: ['x', 'y', 'roll'], options: { relative: [true, false] }, spaces: ['ground', 'root', 'seat'] },
  hip: { channels: ['x', 'y', 'weight'], capture: ['x', 'y'], options: {}, spaces: ['seat', 'root', 'ground'] },
  look: { channels: ['x', 'y', 'weight'], capture: ['x', 'y'], options: { eyes: [true, false] },
    spaces: ['ground', 'root', 'seat', 'chest', 'pelvis', 'thigh0', 'thigh1', 'shin0', 'shin1', 'farm0', 'farm1', 'hand0', 'hand1'] },
  // Version 3: the feet by stance, resolved to foot0 or foot1 when the clip starts (FOOT_STANCE, stanceClip)
  footFront: { channels: ['x', 'y', 'roll', 'weight'], capture: ['x', 'y', 'roll'], options: { relative: [true, false] }, spaces: ['ground', 'root', 'seat'] },
  footBack: { channels: ['x', 'y', 'roll', 'weight'], capture: ['x', 'y', 'roll'], options: { relative: [true, false] }, spaces: ['ground', 'root', 'seat'] },
};
// Version 3: the feet named by stance (ik and pins): footFront is the foot further forward when the clip starts, footBack the other.
// A clip names its feet either by side (foot0, foot1) or by stance, not both.
const FOOT_STANCE = ['footFront', 'footBack'];
const FOOT_SIDES = ['foot0', 'foot1'];
// The clip with its feet named by side: footFront -> foot<front>, footBack -> the other (ik and pins keep their order). A clip
// without stance names is returned as it is.
function stanceClip(c, front) {
  const named = o => o && Object.keys(o).some(k => FOOT_STANCE.includes(k));
  if (!named(c.ik) && !named(c.pins)) return c;
  const side = k => k === 'footFront' ? `foot${front}` : k === 'footBack' ? `foot${1 - front}` : k;
  const out = { ...c, ik: Object.fromEntries(Object.entries(c.ik).map(([k, v]) => [side(k), v])) };
  if (c.pins) out.pins = Object.fromEntries(Object.entries(c.pins).map(([k, v]) => [side(k), v]));
  return out;
}
// Whether a clip moves a foot the version 3 way (a foot named by stance, or a target relative to the foot's contact): the stand
// takes its front foot from the pose when such a clip hands over (FORMAT.md, "Player")
const movesFeetV3 = c => Object.entries(c.ik || {}).some(([e, s]) => FOOT_STANCE.includes(e) || s.relative !== undefined)
  || Object.keys(c.pins || {}).some(k => FOOT_STANCE.includes(k));
// Secondary motion (clips/FORMAT.md, "Springs"): per-bone springs of the action player, global defaults that createActionPlayer's
// `springs` option and a clip's `springs` change. A follow-through spring is v += (-(2 pi stiffness)^2 (x - target) - 2 damping (2 pi
// stiffness) v) dt, target = clamp(gain * drive + turn * turn rate, +-limit); gravity holds a tuft's world direction; wind adds wind *
// sin(2 pi windFreq t - windLag * i); mix (a key track in a clip) scales the result. The hair and the tufts move rigidly with the head
// (mix 0, 9 November 2026: Roger, "头发没必要动"); a clip may still ask for their follow-through with a mix above 0. The scarf is its
// own model (`scarf` in createRig): halfLife and lag its springs, gain and limit the knot's acceleration's share and tilt, drag the
// airflow's trail, gravity the hang over the drawn direction, tie the knot segment's share of the drawn direction, wind and windFreq
// the drift.
const SPRING_DEFAULTS = {
  farm0: { stiffness: 2.5, damping: 0.55, gain: -0.05, limit: 12, mix: 1 }, farm1: { stiffness: 2.5, damping: 0.55, gain: -0.05, limit: 12, mix: 1 },
  hand0: { stiffness: 3, damping: 0.45, gain: -0.07, limit: 22, mix: 1 }, hand1: { stiffness: 3, damping: 0.45, gain: -0.07, limit: 22, mix: 1 },
  bow0: { stiffness: 3, damping: 0.6, gain: -0.0005, limit: 0.06, mix: 1 }, bow1: { stiffness: 3, damping: 0.6, gain: -0.0005, limit: 0.06, mix: 1 },
  head: { stiffness: 2.5, damping: 0.5, gain: 0.3, turn: -0.03, limit: 6, mix: 1 },
  hair: { stiffness: 2.2, damping: 0.3, gain: 0.2, turn: 0.025, limit: 6, mix: 0 },
  scarf: { halfLife: 0.24, lag: 0.3, gain: 0.5, limit: 20, drag: 0.02, gravity: 1, tie: 0.35, wind: 1.5, windFreq: 0.13, mix: 1 },
  tuft0: { stiffness: 2.8, damping: 0.25, gain: 0.25, turn: 0.04, limit: 14, gravity: 0.3, wind: 1.5, windFreq: 1.1, windLag: 0, mix: 0 },
  tuft1: { stiffness: 3.2, damping: 0.3, gain: 0.2, turn: 0.03, limit: 10, gravity: 0.2, wind: 1, windFreq: 1.3, windLag: 0.7, mix: 0 },
};
const SPRING_NAMES = Object.keys(SPRING_DEFAULTS);
const CLIP_POSTURES = ['stand', 'seated'];
// Version 4, overlap (FORMAT.md, "Overlap"): how much later down each chain a bone's channels are sampled, s per unit of overlap
// (the "successive breaking of joints": the head after the neck, the hand after the forearm), and the bones an IK target or the
// look-at takes over, where the lag gives way by the target's weight so contacts hold
const OVERLAP_LAG = { neck: 0.02, head: 0.04, farm0: 0.03, hand0: 0.06, farm1: 0.03, hand1: 0.06 };
const OVERLAP_IK = { hand0: ['uarm0', 'farm0', 'hand0'], hand1: ['uarm1', 'farm1', 'hand1'], look: ['neck', 'head'] };
// Version 5: the bone a part is drawn on where that bone lags with overlap, so a part's deformation keeps time with it
const DEFORM_BONE = { farm_near: 'farm0', hand_near: 'hand0', farm_far: 'farm1', hand_far: 'hand1', neck: 'neck', face: 'head', eye_hi: 'head',
  features: 'head', eye: 'head', mouth: 'head', hair: 'head', hair_tuft_back: 'head', hair_tuft_front: 'head' };
// Version 5: a deformation's limits (FORMAT.md, "Deform"): control points per side, and the largest control offset (PSD px)
const DEFORM_LIMITS = { lattice: [2, 16], offset: 64 };
// The lowest format version a clip (raw or parsed) needs: 4 if it uses a version 4 key, 3 if a version 3 key, 2 if a version 2
// key, else 1. uses: every key it uses beyond version 1; byVersion: those keys by the version that added them.
function clipMinVersion(c) {
  const v2 = [], v3 = [], v4 = [], v5 = [];
  const keysOf = o => Object.values(o || {});
  for (const chans of keysOf(c.bones)) for (const keys of keysOf(chans)) if (keys.some(k => k.tin !== undefined || k.tout !== undefined)) v2.push('tin/tout');
  for (const [e, s] of Object.entries(c.ik || {})) {
    if (FOOT_STANCE.includes(e)) v3.push(`ik.${e}`);
    else if (!CLIP_EFFECTORS[e]) v2.push(`ik.${e}`);
    else if (!CLIP_EFFECTORS[e].spaces.includes(s.space) || s.rot !== undefined || s.reach !== undefined || s.fold !== undefined) v2.push(`ik.${e}`);
    if (s.relative !== undefined) v3.push(`ik.${e}.relative`);
    for (const ch of ['x', 'y', 'roll', 'rot', 'weight']) if (Array.isArray(s[ch]) && s[ch].some(k => k.tin !== undefined || k.tout !== undefined)) v2.push('tin/tout');
  }
  if (c.layer && c.layer.reference !== undefined) v2.push('layer.reference');
  for (const [p, keys] of Object.entries(c.swaps || {})) if (!CLIP_PARTS.includes(p)) v2.push(`swaps.${p}`);
  for (const k of c.order || []) if (k.v !== null && (typeof k.v !== 'string' || !CLIP_ORDERS[k.v])) v2.push('order');
  if (c.pins !== undefined) { v2.push('pins'); for (const f of Object.keys(c.pins || {})) if (FOOT_STANCE.includes(f)) v3.push(`pins.${f}`); }
  if (c.springs !== undefined) v2.push('springs');
  if (c.exit && Array.isArray(c.exit.next)) v2.push('exit.next');
  if (c.entry && c.entry.posture !== undefined) v2.push('entry.posture');
  if (c.exit && c.exit.posture !== undefined) v2.push('exit.posture');
  if (c.loop && c.loop.cyclic !== undefined) v4.push('loop.cyclic');
  if (c.overlap !== undefined) v4.push('overlap');
  if (c.deform !== undefined) {
    v5.push('deform');
    for (const d of Object.values(c.deform || {})) for (const keys of Object.values((d && d.weight) || {})) if (Array.isArray(keys) && keys.some(k => k.tin !== undefined || k.tout !== undefined)) v2.push('tin/tout');
  }
  const u2 = [...new Set(v2)], u3 = [...new Set(v3)], u4 = [...new Set(v4)], u5 = [...new Set(v5)];
  return { version: u5.length ? 5 : u4.length ? 4 : u3.length ? 3 : u2.length ? 2 : 1, uses: [...u2, ...u3, ...u4, ...u5], byVersion: { 2: u2, 3: u3, 4: u4, 5: u5 } };
}

// ---------- Characters: clips on another body (clips/FORMAT.md, "Characters and retargeting") ----------
// Clips are written for the reference figure. On another body (a rig whose art has `character`) the player retargets each clip when
// it is added (retargetClip, with retargetMap's numbers), and keeps the feet of the legs a clip moves where the reference's would be
// (the player's keepContacts):
// - positions on the ground, the seat or the root, and root and hip.x, scale by k, the body's leg over the reference's;
// - hip.y (and a hip target's height in root or ground space) scales by the ratio of the two still stands' hip heights, so the
//   reference's stand is the body's own stand and the ground stays the ground;
// - the spine's, the head's and the arms' rotations keep their difference from the still stand (offset by the body's stand minus the
//   reference's: a body drawn stooped stays stooped and keeps its gaze); the legs keep their angles;
// - the shoulders' offsets scale by the chest's length; an IK target in the head's space by the face's size where both bodies have a
//   mouth and a brow (createRig's FACE_MAP; the player then turns the head's space onto the body's face), else by the head's size; in
//   a bone's space by that bone's length; the stage's seat by k;
// - additive clips without a reference keep their rotations and scale their translations by k.
// - version 5 deformations are dropped: a lattice is fitted to one painting's pixels (its box is in that PSD's px), so it does not
//   carry to another body's art.
// On the reference (no `character`) nothing changes.
const RETARGET_KEEP = ['pelvis', 'chest', 'neck', 'head', 'uarm0', 'farm0', 'hand0', 'uarm1', 'farm1', 'hand1'];   // rotations kept against the stand
function retargetMap(rig, ref, S, S2) {
  const C = rig.consts, Q = ref.consts, A = rig.kin.ARM, B = ref.kin.ARM, k = C.LEG / Q.LEG;
  const head = C.FACE_MAP ? C.FACE_MAP.scale : C.HEAD_SIZE / Q.HEAD_SIZE;   // the face's size, or the head's (createRig's FACE_MAP)
  const space = { ground: k, root: k, seat: k, head, chest: C.CHEST / Q.CHEST, pelvis: C.PELVIS / Q.PELVIS, neck: C.NECK / Q.NECK };
  for (const i of [0, 1]) Object.assign(space, { ['thigh' + i]: C.THIGH / Q.THIGH, ['shin' + i]: C.SHIN / Q.SHIN, ['uarm' + i]: A[i].UARM / B[i].UARM,
    ['farm' + i]: A[i].FARM / B[i].FARM, ['hand' + i]: C.HAND / Q.HAND });
  const offset = Object.fromEntries(RETARGET_KEEP.map(b => [`${b}.rot`, S2[`${b}.rot`] - S[`${b}.rot`]]));
  const scale = { 'root.x': k, 'root.y': k, 'hip.x': k, 'hip.y': S2['hip.y'] / S['hip.y'], 'shoulder0.x': space.chest, 'shoulder0.y': space.chest,
    'shoulder1.x': space.chest, 'shoulder1.y': space.chest };
  // A pose of this body as the reference's channels (the inverse of the map), for keepContacts
  const toReference = P => { const out = { ...P }; for (const [c, d] of Object.entries(offset)) out[c] -= d; for (const [c, f] of Object.entries(scale)) out[c] /= f; return out; };
  return { k, S, S2, space, offset, scale, ref, toReference, seatFeet: C.SEAT_FEET };
}
function retargetClip(c, M) {
  const out = JSON.parse(JSON.stringify(c));
  const map = (keys, f, slope) => { for (const key of keys || []) { key.v = f(key.v); if (key.tin !== undefined) key.tin *= slope; if (key.tout !== undefined) key.tout *= slope; } };
  const delta = out.layer.mode === 'additive' && !out.layer.reference;
  const SEATED = (out.entry && out.entry.posture === 'seated') || (out.exit && out.exit.posture === 'seated');
  for (const [b, chans] of Object.entries(out.bones)) for (const [ch, keys] of Object.entries(chans)) {
    const n = `${b}.${ch}`, d = M.offset[n], f = M.scale[n] !== undefined ? M.scale[n] : 1;
    if (ch === 'rot') { if (!delta && d) map(keys, v => v + d, 1); }
    else map(keys, v => v * f, f);
  }
  for (const [e, t] of Object.entries(out.ik)) {
    const f = M.space[t.space] !== undefined ? M.space[t.space] : M.k;
    map(t.x, v => v * f, f);
    const g = e === 'hip' && t.space !== 'seat' ? M.scale['hip.y'] : f;   // a hip's height above the ground, as hip.y
    if (e === 'hip' && t.space === 'ground') {
      // A seated hip's height is the pelvis's, not the leg's (see ClipRetarget.clip): the pelvis's ratio when seated (authored 0.5 and
      // under), the stand's hip ratio standing (1.7 and over), between by ramp
      const pelvis = M.space.pelvis !== undefined ? M.space.pelvis : g, seated = g > 1.25 * pelvis ? pelvis : g;   // only for a leg over a quarter longer than the pelvis (ClipRetarget.longLeg)
      const ramp = (x, a, b) => { const u = Math.min(1, Math.max(0, (x - a) / (b - a))); return u * u * (3 - 2 * u); };
      map(t.y, v => v * (seated + (g - seated) * ramp(v, 0.5, 1.7)), g);
    } else map(t.y, v => v * g, g);
    if (M.seatFeet && (e === 'footFront' || e === 'footBack') && t.space === 'ground' && t.relative !== true && SEATED && t.x) {
      // (A target relative to the foot's contact is an offset, not a place: it is not moved.)
      // The feet of a seat on the ground: the body's own distance ahead of its hip, by how far the key is from the stance to the seat
      // (see ClipRetarget.clip), so a body of long thighs opens its knees
      const front = e === 'footFront', seated = front ? 0.4 : 0.3, stance = front ? 0.08 : 0.03;
      const extra = (front ? M.seatFeet.front : M.seatFeet.back) - 0.55 * M.k - seated * M.k;
      const was = (c.ik[e].x || []);
      t.x.forEach((key, i) => { key.v += extra * Math.min(1, Math.max(0, (was[i].v - stance) / (seated - stance))); });
    }
  }
  if (out.stage.seat) for (const key of ['x', 'height', 'depth']) out.stage.seat[key] *= M.k;
  delete out.deform;
  return out;
}

// Cubic Bézier easing (CSS): solve x(s) = u for s (Newton, then bisection if Newton strays), return y(s)
function bezierEase(e, u) {
  const [x1, y1, x2, y2] = e;
  const ax = 1 + 3 * x1 - 3 * x2, bx = 3 * x2 - 6 * x1, cx = 3 * x1, ay = 1 + 3 * y1 - 3 * y2, by = 3 * y2 - 6 * y1, cy = 3 * y1;
  const X = s => ((ax * s + bx) * s + cx) * s, dX = s => (3 * ax * s + 2 * bx) * s + cx;
  let s = u;
  for (let i = 0; i < 8; i++) { const d = dX(s); if (Math.abs(d) < 1e-6) break; s = Math.min(1, Math.max(0, s - (X(s) - u) / d)); }
  if (Math.abs(X(s) - u) > 1e-7) { let lo = 0, hi = 1; s = u; for (let i = 0; i < 50; i++) { if (X(s) < u) lo = s; else hi = s; s = (lo + hi) / 2; } }
  return ((ay * s + by) * s + cy) * s;
}
// Version 4: a clip's cyclic seam, its loop when `loop.cyclic` is set (FORMAT.md, "Cyclic loops"), else null. Sampling a channel
// with it makes the keys at loop.start and loop.end one key across the wrap.
const clipSeam = c => c && c.loop && c.loop.cyclic === true ? c.loop : null;
// Version 4: the tangent of a cyclic loop's seam key (the key at loop.start or at loop.end, which the loop lint holds equal): the
// automatic rule across the wrap, from the last key before loop.end through the seam to the first key after loop.start, so the
// entry into the loop, the wrap and the exit after release() all pass the seam at one speed. null when key j is not at the seam
// or the channel lacks a key at either end (it then keeps the rule below).
function seamTangent(keys, j, seam) {
  const t = keys[j].t;
  if (Math.abs(t - seam.start) > 1e-9 && Math.abs(t - seam.end) > 1e-9) return null;
  const i0 = keys.findIndex(k => Math.abs(k.t - seam.start) <= 1e-9), i1 = keys.findIndex(k => Math.abs(k.t - seam.end) <= 1e-9);
  if (i0 < 0 || i1 <= i0) return null;
  const a = keys[i1 - 1], b = keys[i0 + 1], ha = seam.end - a.t, hb = b.t - seam.start;
  const dl = (keys[i1].v - a.v) / ha, dr = (b.v - keys[i0].v) / hb;
  if (dl * dr <= 0) return 0;
  const m = (b.v - a.v) / (ha + hb), lim = 3 * Math.min(Math.abs(dl), Math.abs(dr));
  return Math.abs(m) > lim ? Math.sign(m) * lim : m;
}
// Tangent (value per second) of key j for 'smooth' segments: zero at the first and last key and at turning points; otherwise the
// slope between its neighbours, limited to three times the smaller adjacent slope so a segment never overshoots (monotone cubic).
// seam (version 4, clipSeam): a cyclic loop's seam keys take seamTangent instead
function keyTangent(keys, j, seam) {
  if (seam) { const s = seamTangent(keys, j, seam); if (s !== null) return s; }
  if (j <= 0 || j >= keys.length - 1) return 0;
  const a = keys[j - 1], k = keys[j], b = keys[j + 1];
  const dl = (k.v - a.v) / (k.t - a.t), dr = (b.v - k.v) / (b.t - k.t);
  if (dl * dr <= 0) return 0;
  const m = (b.v - a.v) / (b.t - a.t), lim = 3 * Math.min(Math.abs(dl), Math.abs(dr));
  return Math.abs(m) > lim ? Math.sign(m) * lim : m;
}
// A numeric channel at time t: constant before the first key and after the last; between keys, the outgoing key's easing.
// seam (version 4): the clip's cyclic seam (clipSeam), or absent. weight (the player's option c2Weights, for an IK weight or a foot
// lock; FORMAT.md, "Player"): a smooth segment that leaves and arrives flat is the quintic smoother, C2 at both keys, so a limb blended
// towards a far target starts and stops without a step in its acceleration
function sampleKeys(keys, t, seam, weight) {
  const n = keys.length;
  if (t <= keys[0].t) return keys[0].v;
  if (t >= keys[n - 1].t) return keys[n - 1].v;
  let lo = 0, hi = n - 1;
  while (hi - lo > 1) { const mid = (lo + hi) >> 1; if (keys[mid].t <= t) lo = mid; else hi = mid; }
  const a = keys[lo], b = keys[lo + 1], h = b.t - a.t, u = (t - a.t) / h, e = a.ease === undefined ? 'smooth' : a.ease;
  if (e === 'hold') return a.v;
  if (e === 'linear') return a.v + (b.v - a.v) * u;
  if (e === 'smooth') {
    // Version 2: a key's own slopes (value per second) replace the automatic tangent, `tout` leaving it and `tin` arriving at it
    const m0 = (a.tout !== undefined ? a.tout : keyTangent(keys, lo, seam)) * h, m1 = (b.tin !== undefined ? b.tin : keyTangent(keys, lo + 1, seam)) * h, u2 = u * u, u3 = u2 * u;
    if (weight && m0 === 0 && m1 === 0) return a.v + (b.v - a.v) * u3 * (u * (6 * u - 15) + 10);
    return (2 * u3 - 3 * u2 + 1) * a.v + (u3 - 2 * u2 + u) * m0 + (-2 * u3 + 3 * u2) * b.v + (u3 - u2) * m1;
  }
  return a.v + (b.v - a.v) * bezierEase(Array.isArray(e) ? e : CLIP_EASES[e], u);
}
// A step track (part swaps) at time t: the value of the last key at or before t; null (the part's own art) before the first
function sampleStep(keys, t) { let v = null; for (const k of keys) { if (k.t <= t) v = k.v; else break; } return v; }

// Checks a clip against the format (clips/FORMAT.md, clips/clip.schema.json) and returns it with every default filled in.
// Throws an Error listing every problem.
function parseClip(src) {
  const c = typeof src === 'string' ? JSON.parse(src) : JSON.parse(JSON.stringify(src));
  const err = [], num = x => typeof x === 'number' && Number.isFinite(x), name = c && c.name;
  const known = (obj, keys, where) => { for (const k of Object.keys(obj || {})) if (!keys.includes(k)) err.push(`${where}: unknown key "${k}"`); };
  const NAME = /^[a-z][a-z0-9_]*$/;
  if (!c || typeof c !== 'object') throw new Error('clip: not an object');
  known(c, ['$schema', 'format', 'version', 'name', 'title', 'note', 'duration', 'fps', 'loop', 'layer', 'fade', 'entry', 'exit', 'stage', 'bones', 'ik', 'swaps', 'order', 'events', 'pins', 'springs', 'overlap', 'deform'], 'clip');
  if (c.overlap !== undefined && (!num(c.overlap) || c.overlap < 0 || c.overlap > 4)) err.push('overlap must be a number 0..4');
  if (c.format !== CLIP_FORMAT) err.push(`format must be "${CLIP_FORMAT}"`);
  if (!CLIP_VERSIONS.includes(c.version)) err.push(`version must be ${CLIP_VERSIONS.join(', ')} (this player reads versions 1 to ${CLIP_VERSION_MAX})`);
  else {
    // A file says the lowest version that has every key it uses (FORMAT.md, "Versioning"): an older reader would misread it
    const need = clipMinVersion(c);
    if (need.version > c.version) {
      const over = CLIP_VERSIONS.filter(v => v > c.version).flatMap(v => need.byVersion[v] || []);
      err.push(`version ${c.version} cannot use ${over.join(', ')}: set version ${need.version}`);
    }
  }
  if (typeof name !== 'string' || !NAME.test(name)) err.push('name must be lower_snake_case');
  if (!num(c.duration) || c.duration <= 0) err.push('duration must be a positive number of seconds');
  const D = num(c.duration) ? c.duration : 0;
  c.fps = c.fps === undefined ? 30 : c.fps;
  if (!num(c.fps) || c.fps <= 0) err.push('fps must be positive');
  c.loop = c.loop === undefined ? null : c.loop;
  if (c.loop !== null) {
    known(c.loop, ['start', 'end', 'cyclic'], 'loop');
    if (!num(c.loop.start) || !num(c.loop.end) || c.loop.start < 0 || c.loop.end <= c.loop.start || c.loop.end > D + 1e-9) err.push('loop needs 0 <= start < end <= duration');
    if (c.loop.cyclic !== undefined && typeof c.loop.cyclic !== 'boolean') err.push('loop.cyclic must be true or false');
  }
  c.layer = Object.assign({ track: 'body', mode: 'override' }, c.layer || {});
  known(c.layer, ['track', 'mode', 'mask', 'reference'], 'layer');
  if (!CLIP_TRACKS.includes(c.layer.track)) err.push(`layer.track must be one of ${CLIP_TRACKS.join(', ')}`);
  if (!['override', 'additive'].includes(c.layer.mode)) err.push('layer.mode must be override or additive');
  if (c.layer.reference !== undefined && (c.layer.mode !== 'additive' || !['stand', 'start'].includes(c.layer.reference))) err.push('layer.reference is stand or start, and only for an additive clip');
  c.fade = Object.assign({ in: 0.3, out: 0.3 }, c.fade || {});
  known(c.fade, ['in', 'out'], 'fade');
  if (!num(c.fade.in) || !num(c.fade.out) || c.fade.in < 0 || c.fade.out < 0) err.push('fade.in and fade.out must be >= 0');
  c.entry = Object.assign({ locomotion: 'stand' }, c.entry || {});
  known(c.entry, ['locomotion', 'posture'], 'entry');
  if (!['stand', 'any'].includes(c.entry.locomotion)) err.push('entry.locomotion must be stand or any');
  c.exit = Object.assign({ next: null }, c.exit || {});
  known(c.exit, ['next', 'posture'], 'exit');
  for (const k of ['entry', 'exit']) if (c[k].posture !== undefined && !CLIP_POSTURES.includes(c[k].posture)) err.push(`${k}.posture must be one of ${CLIP_POSTURES.join(', ')}`);
  if (Array.isArray(c.exit.next)) {
    if (!c.exit.next.length) err.push('exit.next: a weighted list needs at least one clip');
    for (const n of c.exit.next) { known(n, ['name', 'weight'], 'exit.next'); if (typeof n.name !== 'string' || !NAME.test(n.name) || !num(n.weight) || n.weight <= 0) err.push('exit.next: each entry is { name, weight > 0 }'); }
  } else if (c.exit.next !== null && (typeof c.exit.next !== 'string' || !NAME.test(c.exit.next))) err.push('exit.next must be a clip name, a weighted list or null');
  c.stage = Object.assign({ slope: 0, seat: null }, c.stage || {});
  known(c.stage, ['slope', 'seat'], 'stage');
  if (!num(c.stage.slope)) err.push('stage.slope must be a number');
  if (c.stage.seat !== null) {
    known(c.stage.seat, ['x', 'height', 'depth'], 'stage.seat');
    if (!['x', 'height', 'depth'].every(k => num(c.stage.seat[k])) || c.stage.seat.height < 0 || c.stage.seat.depth <= 0) err.push('stage.seat needs x, height >= 0 and depth > 0');
  }
  // step: a validator of a step key's value (swaps, order), or absent for numeric keys; range: [lo, hi] for numeric values
  const keysOK = (keys, where, step, range) => {
    if (!Array.isArray(keys) || !keys.length) { err.push(`${where}: needs at least one key`); return; }
    let last = -Infinity;
    for (const k of keys) {
      known(k, step ? ['t', 'v'] : ['t', 'v', 'ease', 'tin', 'tout'], where);
      if (!num(k.t) || k.t < 0 || k.t > D + 1e-9) err.push(`${where}: key time ${k.t} outside 0..duration`);
      if (!(k.t > last)) err.push(`${where}: key times must increase`);
      last = k.t;
      if (step) { const e = step(k.v); if (e) err.push(`${where}: ${e}`); continue; }
      if (!num(k.v)) err.push(`${where}: key value must be a number`);
      else if (range && (k.v < range[0] || k.v > range[1])) err.push(`${where}: values must be ${range[0]}..${range[1]}`);
      for (const tk of ['tin', 'tout']) if (k[tk] !== undefined && !num(k[tk])) err.push(`${where}: ${tk} is a slope in value per second`);
      if (k.ease !== undefined) {
        if (Array.isArray(k.ease)) { if (k.ease.length !== 4 || !k.ease.every(num) || k.ease[0] < 0 || k.ease[0] > 1 || k.ease[2] < 0 || k.ease[2] > 1) err.push(`${where}: a Bézier ease is [x1, y1, x2, y2] with x1, x2 in 0..1`); }
        else if (!CLIP_EASE_NAMES.includes(k.ease)) err.push(`${where}: unknown ease "${k.ease}"`);
      }
    }
  };
  c.bones = c.bones || {};
  for (const [b, chans] of Object.entries(c.bones)) {
    if (!RIG_BONES.includes(b)) { err.push(`bones: unknown bone "${b}"`); continue; }
    const allowed = RIG_MOVES(b) ? ['x', 'y'] : ['rot'];
    for (const [ch, keys] of Object.entries(chans)) { if (!allowed.includes(ch)) err.push(`bones.${b}: unknown channel "${ch}" (has ${allowed.join(', ')})`); else keysOK(keys, `bones.${b}.${ch}`); }
  }
  if (c.layer.mask === undefined) { c.layer.mask = {}; for (const b of Object.keys(c.bones)) c.layer.mask[b] = 1; }
  for (const [b, w] of Object.entries(c.layer.mask)) { if (!RIG_BONES.includes(b)) err.push(`layer.mask: unknown bone "${b}"`); if (!num(w) || w < 0 || w > 1) err.push(`layer.mask.${b}: weight must be 0..1`); }
  c.ik = c.ik || {};
  for (const [e, spec] of Object.entries(c.ik)) {
    const E = CLIP_EFFECTORS_V2[e];
    if (!E) { err.push(`ik: unknown effector "${e}"`); continue; }
    known(spec, ['space', ...E.channels, ...Object.keys(E.options)], `ik.${e}`);
    if (!E.spaces.includes(spec.space)) err.push(`ik.${e}.space must be one of ${E.spaces.join(', ')}`);
    if (!spec.weight) err.push(`ik.${e}: needs weight keys`);
    for (const ch of E.channels) if (spec[ch] !== undefined) keysOK(spec[ch], `ik.${e}.${ch}`);
    for (const [op, vals] of Object.entries(E.options)) if (spec[op] !== undefined && !vals.includes(spec[op])) err.push(`ik.${e}.${op} must be one of ${vals.join(', ')}`);
    if (spec.weight) for (const k of spec.weight) if (k.v < 0 || k.v > 1) err.push(`ik.${e}.weight: values must be 0..1`);
  }
  c.swaps = c.swaps || {};
  const swapValue = v => v === null || (typeof v === 'string' && v.length) ? null : 'a swap value is an attachment name, "none" or null';
  for (const [part, keys] of Object.entries(c.swaps)) { if (!CLIP_SWAP_KEYS.includes(part)) err.push(`swaps: unknown part or slot "${part}"`); keysOK(keys, `swaps.${part}`, swapValue); }
  c.order = c.order || [];
  const arrangement = m => m && typeof m === 'object' && !Array.isArray(m) && Array.isArray(m.move) && m.move.length && m.move.every(n => CLIP_SWAP_KEYS.includes(n))
    && Object.keys(m).every(k => ['move', 'after', 'before'].includes(k)) && ((m.after !== undefined) !== (m.before !== undefined)) && CLIP_SWAP_KEYS.includes(m.after ?? m.before);
  const orderValue = v => v === null || (typeof v === 'string' && CLIP_ORDERS_V2[v]) || arrangement(v) || (Array.isArray(v) && v.length && v.every(arrangement)) ? null
    : `unknown arrangement ${JSON.stringify(v)} (a name: ${Object.keys(CLIP_ORDERS_V2).join(', ')}; or { move: [parts], after | before: part })`;
  if (c.order.length) keysOK(c.order, 'order', orderValue);
  if (c.pins !== undefined) {
    known(c.pins, [...FOOT_SIDES, ...FOOT_STANCE], 'pins');
    for (const [f, keys] of Object.entries(c.pins)) keysOK(keys, `pins.${f}`, null, [0, 1]);
  }
  // Version 3: the feet are named by side or by stance, not both (the two could name the same foot)
  const feetNamed = [...Object.keys(c.ik).filter(e => FOOT_SIDES.includes(e) || FOOT_STANCE.includes(e)), ...Object.keys(c.pins || {})];
  if (feetNamed.some(f => FOOT_SIDES.includes(f)) && feetNamed.some(f => FOOT_STANCE.includes(f))) err.push('ik and pins name the feet by side (foot0, foot1) or by stance (footFront, footBack), not both');
  if (c.springs !== undefined) {
    known(c.springs, SPRING_NAMES, 'springs');
    for (const [s, set] of Object.entries(c.springs)) {
      if (!SPRING_DEFAULTS[s]) continue;
      known(set, Object.keys(SPRING_DEFAULTS[s]), `springs.${s}`);
      for (const [f, v] of Object.entries(set || {})) {
        if (f === 'mix') { keysOK(v, `springs.${s}.mix`, null, [0, 2]); continue; }
        if (!num(v) || (['stiffness', 'halfLife'].includes(f) && v <= 0) || (['damping', 'limit', 'windFreq', 'lag', 'drag'].includes(f) && v < 0)
          || (['gravity', 'tie'].includes(f) && (v < 0 || v > 1)) || (s === 'scarf' && f === 'limit' && v > 60)) err.push(`springs.${s}.${f}: out of range`);
      }
    }
  }
  // Version 5: per part, a lattice (box, lattice), its shapes (offsets) and a weight track per shape
  if (c.deform !== undefined) {
    if (!c.deform || typeof c.deform !== 'object' || Array.isArray(c.deform)) err.push('deform must be an object: { part: { box, lattice, shapes, weight } }');
    else for (const [part, d] of Object.entries(c.deform)) {
      const where = `deform.${part}`;
      if (!CLIP_SWAP_KEYS.includes(part)) { err.push(`deform: unknown part or slot "${part}"`); continue; }
      if (!d || typeof d !== 'object') { err.push(`${where}: an object { box, lattice, shapes, weight }`); continue; }
      known(d, ['box', 'lattice', 'shapes', 'weight'], where);
      const b = d.box, n = d.lattice, [lo, hi] = DEFORM_LIMITS.lattice;
      if (!Array.isArray(b) || b.length !== 4 || !b.every(num) || !(b[2] > b[0]) || !(b[3] > b[1])) err.push(`${where}.box: [x0, y0, x1, y1] in PSD px with x1 > x0 and y1 > y0`);
      const okN = Array.isArray(n) && n.length === 2 && n.every(k => Number.isInteger(k) && k >= lo && k <= hi);
      if (!okN) err.push(`${where}.lattice: [nx, ny], whole numbers ${lo}..${hi}`);
      const shapes = d.shapes && typeof d.shapes === 'object' && !Array.isArray(d.shapes) ? d.shapes : null;
      if (!shapes || !Object.keys(shapes).length) err.push(`${where}.shapes: at least one shape`);
      for (const [s, off] of Object.entries(shapes || {})) {
        if (!NAME.test(s)) err.push(`${where}.shapes: a shape's name is lower_snake_case ("${s}")`);
        if (!Array.isArray(off) || (okN && off.length !== n[0] * n[1])) { err.push(`${where}.shapes.${s}: ${okN ? n[0] * n[1] : 'nx x ny'} offsets [dx, dy]`); continue; }
        if (!off.every(o => Array.isArray(o) && o.length === 2 && o.every(num) && Math.abs(o[0]) <= DEFORM_LIMITS.offset && Math.abs(o[1]) <= DEFORM_LIMITS.offset))
          err.push(`${where}.shapes.${s}: each offset is [dx, dy] in PSD px, each within ±${DEFORM_LIMITS.offset}`);
      }
      const wt = d.weight && typeof d.weight === 'object' && !Array.isArray(d.weight) ? d.weight : {};
      for (const s of Object.keys(shapes || {})) if (!wt[s]) err.push(`${where}.weight: the shape "${s}" needs weight keys`);
      for (const [s, keys] of Object.entries(wt)) { if (!shapes || !shapes[s]) err.push(`${where}.weight: no shape "${s}"`); keysOK(keys, `${where}.weight.${s}`, null, [0, 1]); }
    }
  }
  c.events = c.events || [];
  let lastE = -Infinity;
  for (const ev of c.events) {
    known(ev, ['t', 'name', 'data'], 'events');
    if (!num(ev.t) || ev.t < 0 || ev.t > D + 1e-9) err.push(`events: time ${ev.t} outside 0..duration`);
    if (ev.t < lastE) err.push('events: times must not decrease');
    lastE = ev.t;
    if (!CLIP_EVENTS.includes(ev.name) && !/^x[A-Z]/.test(ev.name || '')) err.push(`events: unknown event "${ev.name}" (custom events start with x, as xSound)`);
  }
  if (err.length) throw new Error(`clip ${typeof name === 'string' ? name : '?'}: ${err.join('; ')}`);
  return c;
}
// A clip at time t: keyed channels of masked bones (raw values; root.x is relative to the clip's anchor), IK targets and swaps.
// Every numeric channel is sampled with the clip's cyclic seam (version 4), if it has one; c2w (the player's c2Weights): the IK weights
// and the foot locks with C2 ramps. Version 4, overlap: a bone in OVERLAP_LAG is sampled lag x overlap x (1 - its IK weight) earlier
// (wrapped: the instance has wrapped its loop, so inside the loop the lagging time wraps too)
function sampleClip(c, t, c2w, wrapped) {
  const ch = {}, ik = {}, swaps = {}, seam = clipSeam(c), ov = c.overlap || 0, ikw = {};
  if (ov > 0) for (const [e, spec] of Object.entries(c.ik)) for (const b of OVERLAP_IK[e] || []) ikw[b] = Math.max(ikw[b] || 0, Math.min(1, Math.max(0, sampleKeys(spec.weight, t, seam, c2w))));
  for (const [b, chans] of Object.entries(c.bones)) {
    if (!(c.layer.mask[b] > 0)) continue;
    const lag = ov > 0 && OVERLAP_LAG[b] ? OVERLAP_LAG[b] * ov * (1 - (ikw[b] || 0)) : 0;
    let tb = t;
    if (lag > 0) { tb = t - lag; if (wrapped && c.loop && t >= c.loop.start && tb < c.loop.start) tb += c.loop.end - c.loop.start; }
    for (const [k, keys] of Object.entries(chans)) ch[`${b}.${k}`] = sampleKeys(keys, tb, seam);
  }
  for (const [e, spec] of Object.entries(c.ik)) {
    const out = { space: spec.space, weight: Math.min(1, Math.max(0, sampleKeys(spec.weight, t, seam, c2w))) };
    for (const k of CLIP_EFFECTORS_V2[e].channels) if (k !== 'weight' && spec[k]) out[k] = sampleKeys(spec[k], t, seam);
    for (const op of Object.keys(CLIP_EFFECTORS_V2[e].options)) if (spec[op] !== undefined) out[op] = spec[op];
    ik[e] = out;
  }
  for (const [part, keys] of Object.entries(c.swaps)) swaps[part] = sampleStep(keys, t);
  const out = { ch, ik, swaps, order: c.order.length ? sampleStep(c.order, t) : null };
  // Version 2: the stand's foot locks and the springs' settings, mix sampled at t
  if (c.pins) { out.pins = {}; for (const [f, keys] of Object.entries(c.pins)) out.pins[f] = Math.min(1, Math.max(0, sampleKeys(keys, t, seam, c2w))); }
  if (c.springs) { out.springs = {}; for (const [s, set] of Object.entries(c.springs)) { const o = out.springs[s] = { ...set }; if (set.mix) o.mix = sampleKeys(set.mix, t, seam); } }
  // Version 5: each part's shapes with their weights at t ([L, offsets, weight], L the part's { box, lattice }); with overlap, at the
  // time of the bone the part is drawn on (DEFORM_BONE), as that bone is sampled
  if (c.deform) {
    out.deform = {};
    for (const [part, d] of Object.entries(c.deform)) {
      const b = DEFORM_BONE[part], lag = ov > 0 && b && OVERLAP_LAG[b] ? OVERLAP_LAG[b] * ov * (1 - (ikw[b] || 0)) : 0;
      let tp = t;
      if (lag > 0) { tp = t - lag; if (wrapped && c.loop && t >= c.loop.start && tp < c.loop.start) tp += c.loop.end - c.loop.start; }
      out.deform[part] = Object.entries(d.shapes).map(([s, off]) => [d, off, Math.min(1, Math.max(0, sampleKeys(d.weight[s], tp, seam)))]);
    }
  }
  return out;
}
// When the effector's current activation began: the start of the run of positive weight that contains t (0 if it runs from the start)
function activationStart(keys, t, seam, c2w) {
  if (sampleKeys(keys, t, seam, c2w) <= 0) return null;
  let ta = 0;
  for (let i = 0; i < keys.length && keys[i].t <= t; i++) if (keys[i].v <= 0) ta = keys[i].ease === 'hold' && i + 1 < keys.length ? keys[i + 1].t : keys[i].t;
  return Math.min(ta, t);
}
// The seeded random source shared with the Swift player (FORMAT.md): mulberry32, uniform in [0, 1)
function mulberry32(seed) {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = Math.imul(a ^ (a >>> 15), a | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
// Breathing: 0 exhaled .. 1 inhaled over one breath; the inhale takes 40 % of it
const breathCurve = p => 0.5 - 0.5 * Math.cos(2 * Math.PI * (p < 0.4 ? p / 0.4 * 0.5 : 0.5 + (p - 0.4) / 0.6 * 0.5));
// An underdamped spring (frequency f Hz, damping ratio z) for follow-through that overshoots and settles
function dampedSpring(s, target, f, z, dt) { const w = 2 * Math.PI * f; s.v += (-w * w * (s.x - target) - 2 * z * w * s.v) * dt; s.x += s.v * dt; return s.x; }

// The layered idle (the player's option idle, opt-in; FORMAT.md, "Player"): small sines with mutually unrelated periods added like the
// breath, so a standing or seated figure never visibly repeats or freezes: [channel, amplitude at idle 1 (degrees, or units), period s]
const IDLE_LAYERS = [['head.rot', 0.6, 5.3], ['chest.rot', 0.4, 11.7], ['hip.x', 1 / 240, 7.9], ['neck.rot', 0.3, 3.7]];
// A light breeze over a figure holding a posture (the player's option breeze, opt-in; FORMAT.md, "Player"; 10 November 2026): a gust
// in 0..1 that rises and falls over seconds, from three sines with unrelated periods ([amplitude, period s]; the amplitudes sum to 1)
// and seeded phases. It moves the scarf's tail through the hanging scarf's own model (scarf, above; the two were reconciled on
// 10 November 2026): the breeze lifts the tail off where it hangs (the figure faces into it), by scarfLean degrees at the tip's
// segment at a full gust, and sways it slowly on top (between 0 and twice scarfWave degrees at the tip's segment, waveLull of that
// in a lull, at waveFreq Hz, waveLag radians from one segment to the next); the knot's segment takes a third and the middle one two
// thirds of the tip's. The lift is never negative and is added after the back's line holds the segment, so the tail still never
// comes in front of the back. With these numbers the tip moves at least 1.5 pt in every second on Home (about 3 pt on average) with
// no step changing by more than 0.4 PSD px from one frame to the next: a slow sway, where the scarf before 9 November fluttered at
// 1.4 Hz. The hair is left alone: it moves only as the head moves (Roger, 9 November 2026: "头发没必要动"). All scaled by the
// option's strength
const BREEZE = { gust: [[0.55, 7.3], [0.3, 4.1], [0.15, 13.9]], scarfLean: 11, scarfWave: 6, waveLull: 0.85, waveFreq: 0.6, waveLag: 0.6 };
function breezeGust(t, ph) {
  let s = 0;
  for (let k = 0; k < BREEZE.gust.length; k++) s += BREEZE.gust[k][0] * Math.sin(2 * Math.PI * t / BREEZE.gust[k][1] + ph[k]);
  return 0.5 + 0.5 * s;
}
// Each segment's lift (trail degrees, knot first), at strength
function breezeScarf(t, ph, strength) {
  const g = breezeGust(t, ph), wave = BREEZE.scarfWave * (BREEZE.waveLull + (1 - BREEZE.waveLull) * g), phase = ph[BREEZE.gust.length];
  return [0, 1, 2].map(i => strength * (BREEZE.scarfLean * g + wave * (1 + Math.sin(2 * Math.PI * BREEZE.waveFreq * t - i * BREEZE.waveLag + phase))) * (i + 1) / 3);
}
// The blink profiles (createActionPlayer's blinkProfile, setBlinkProfile)
const BLINK_PROFILES = ['normal', 'heavy'];
// The player's tunable numbers (FORMAT.md, "Player"): fades, the stop step, breathing, blinks, follow-through
const PLAYER_DEFAULTS = {
  stopFade: 0.45, startFade: 0.4, stepLift: 0.1, standFront: 0.08, standBack: -0.22, tempo: 1,
  breathPeriod: 4, breathJitter: 0.1, breathChest: -1.6, breathShoulder: 0.03, breathHead: 1.2, breathWalking: 0.3,
  blinkFirst: [1.5, 3.5], blinkGap: [3, 6], blinkDur: [0.1, 0.15], blinkDouble: 0.15, blinkDoubleGap: 0.15,
  // The heavy blink profile (blinkProfile 'heavy', 14 November 2026: a tired body's blinks, the action pruning): each blink lasts
  // blinkHeavyLength times the drawn length (0.24-0.36 s), closing fast and opening slowly (half for its first blinkHeavyPhases[0],
  // closed to blinkHeavyPhases[1], half for the rest), and with blinkHeavyHoldChance the lid then stays half closed for blinkHeavyHold
  // seconds before it opens (Schleicher et al. 2008: longer blinks and a slow reopening mark sleepiness)
  blinkHeavyLength: 2.4, blinkHeavyPhases: [0.15, 0.55], blinkHeavyHoldChance: 0.3, blinkHeavyHold: [0.6, 1.2],
  legSoft: 0.997, armSoft: 0.99,
  // Fades sized by the pose gap (FORMAT.md, "Player", "Fades from the gap"): a crossfade over a gap g peaks at 1.875 g / fade, so a
  // clip's fade in or out is at least 1.875 g / fadeSpeed (800 PSD px/s, about 1.2 m/s at life size; tuned with the transition
  // audit on the round 6 clips before their fixes), up to fadeLongest seconds, and never shorter than the clip's own
  fadeSpeed: 800 / 240, fadeLongest: 0.6,
};

function createActionPlayer(ART, WALKS, opts) {
  // Rig v2 options: parts ('v1' or 'v2', the art set the final rig draws; default as createRig), capGain (the shoulder cap), springs
  // (per-bone spring settings over SPRING_DEFAULTS, { name: { field: value } })
  // gapFades: fades sized by the pose gap (on by default; false: every fade is the clip's own, as before 1 November 2026);
  // c2Weights: IK weights and foot locks ramp with the quintic smoother where a ramp leaves and arrives flat (off by default);
  // idle: the layered idle's amplitude (0, the default: off; 1: IDLE_LAYERS as written); blinkShape: 'even' (the default: half,
  // closed, half over 30/40/30 % of 0.10-0.15 s) or 'asymmetric' (closing fast, opening slowly: 20/30/50 % of 0.16-0.24 s);
  // breath: the breath's depth, a factor on breathChest, breathShoulder and breathHead (1, the default); breeze: a light breeze's
  // strength (0, the default: off; 1: BREEZE as written; Home's standing holds, 10 November 2026); blinkProfile: 'normal' (the default:
  // the blinks above) or 'heavy' (a tired body's: longer, closing fast and opening slowly, now and then the lid held half closed;
  // PLAYER_DEFAULTS blinkHeavy*), the profile the player starts with: setBlinkProfile changes it on a live player
  const o = Object.assign({ walk: WALKS.chosen || WALKS.recommended || 'A', body: 0, spirit: 1, slope: 0, seed: 1, clips: {},
    breathing: true, blinks: true, secondary: true, flex: 0.8, parts: null, capGain: 0.5, springs: {}, gapFades: true, c2Weights: false, idle: 0,
    blinkShape: 'even', breath: 1, breeze: 0, blinkProfile: 'normal' }, PLAYER_DEFAULTS, opts || {});
  if (o.gapFades === undefined) o.gapFades = true;
  if (o.blinkShape === undefined) o.blinkShape = 'even';
  if (!['even', 'asymmetric'].includes(o.blinkShape)) throw new Error(`blinkShape must be even or asymmetric, not ${o.blinkShape}`);
  if (o.blinkProfile === undefined) o.blinkProfile = 'normal';
  if (!BLINK_PROFILES.includes(o.blinkProfile)) throw new Error(`blinkProfile must be ${BLINK_PROFILES.join(' or ')}, not ${o.blinkProfile}`);
  // The blink profile now (setBlinkProfile; kept by reset, as the slope is)
  let blinkProfile = o.blinkProfile;
  const common = { walk: o.walk, body: o.body, spirit: o.spirit, secondary: o.secondary, breath: false, skin: 'mesh', flex: o.flex, arms: 'v2' };
  const rigWalk = createRig(ART, WALKS, { ...common, posture: 'walking' });
  const rigStand = createRig(ART, WALKS, { ...common, posture: 'standing' });
  const rig = createRig(ART, WALKS, { ...common, posture: 'standing', hairMesh: true, parts: o.parts, capGain: o.capGain });   // final pose: kinematics, scarf, skinning
  const SET = rig.partSet;
  const HELD = !!rig.consts.HOLD;   // the body holds a prop in its near hand (character.json `holds`)
  const springBase = {};
  for (const n of SPRING_NAMES) springBase[n] = Object.assign({}, SPRING_DEFAULTS[n], o.springs[n] || {});
  const rigStill = createRig(ART, WALKS, { ...common, posture: 'standing' });               // the still stand under evalStatic
  const K = rig.kin, DT = 1 / 240;
  // Characters (FORMAT.md, "Characters and retargeting"): the reference body's rig from its landmarks, both still stands, and the map
  // of every clip onto this body; the stand's feet, the stop's step and the clips' tempo (character.json `style.tempo`) are its own
  let RT = null;
  const retargeted = new WeakSet();
  if (rig.character) {
    const ref = createRig({ parts: {}, landmarks: rig.character.reference.landmarks }, WALKS, { ...common, posture: 'standing' });
    ref.state.standFront = 0; rigStill.state.standFront = 0;
    ref.setSlope(0); rigStill.setSlope(0);   // both stands on level ground (createRig starts on its 5° slope; setSlope below sets the player's)
    RT = retargetMap(rig, ref, ref.kin.decompose(ref.solve('standing', 0, true), 0), K.decompose(rigStill.solve('standing', 0, true), 0));
    const given = opts || {}, C = rig.consts, style = rig.character.style || {};
    if (given.standFront === undefined) o.standFront = C.STAND_FEET[0];
    if (given.standBack === undefined) o.standBack = C.STAND_FEET[1];
    if (given.stepLift === undefined) o.stepLift = PLAYER_DEFAULTS.stepLift * C.KB;
    if (given.breathShoulder === undefined) o.breathShoulder = PLAYER_DEFAULTS.breathShoulder * C.KB;
    if (given.tempo === undefined && style.tempo) o.tempo = style.tempo;
  }
  const retarget = c => { if (!RT || retargeted.has(c)) return c; const r = retargetClip(c, RT); retargeted.add(r); return r; };
  // Characters: each leg a clip moves (its thigh or shin owned, weight w) puts its foot where the reference's foot would be for this
  // pose, scaled by k from the hip and from the ground, so ground contacts hold on a body with other proportions or another stand;
  // an arm a clip moves does the same with its hand's end while the reference's is near the ground (fully within 0.08 units, not
  // at all from 0.35), so a hand that reaches the ground on the reference reaches it, and does not go through it, on the body
  // The IK's soft reach starts no nearer than the reference's own reach (its limb's extension in this pose), so a limb the reference
  // holds straight, or nearly, is not bent by the softening: on a body that is the reference scaled the limb is the reference's scaled
  function keepContacts(P, J, own) {
    let Jr = null;
    const ref = () => Jr || (Jr = RT.ref.kin.fk(RT.toReference(P)));
    const RC = RT.ref.consts, RA = RT.ref.kin.ARM, extension = (a, b, L) => Math.min(1, Math.hypot(b.x - a.x, b.y - a.y) / L);
    for (const i of [0, 1]) {
      const w = Math.max(own[`thigh${i}`] || 0, own[`shin${i}`] || 0);
      if (!(w > 0)) continue;
      const c = RT.ref.kin.contactOf(ref().leg[i], slope), x = J.hip.x + (c.x - ref().hip.x) * RT.k;
      const soft = Math.max(o.legSoft, extension(ref().hip, ref().leg[i].ankle, RC.THIGH + RC.SHIN));
      K.legTo(J, i, K.footFromContact({ x, y: groundY(x) + (c.y - RT.ref.groundY(c.x)) * RT.k, roll: c.roll }, slope), w, soft);
    }
    for (const i of [0, 1]) {
      const w = Math.max(own[`uarm${i}`] || 0, own[`farm${i}`] || 0);
      if (!(w > 0)) continue;
      const h = ref().arm[i].hand, up = h.y - RT.ref.groundY(h.x), near = 1 - smoother((up - 0.08) / 0.27);
      if (!(near > 0)) continue;
      // the hand at the reference's angle, the elbow on the reference's side (its forearm turned counter-clockwise from the upper
      // arm: 'forward'), so it never flips
      const A = ref().arm[i], ccw = (A.elbow.x - A.shoulder.x) * (A.wrist.y - A.elbow.y) - (A.elbow.y - A.shoulder.y) * (A.wrist.x - A.elbow.x) > 0;
      const x = J.hip.x + (h.x - ref().hip.x) * RT.k;
      const soft = Math.max(o.armSoft, extension(A.shoulder, A.wrist, RA[i].UARM + RA[i].FARM));
      K.armReach(J, i, { x, y: groundY(x) + up * RT.k }, w * near, soft, { hand: true, rot: K.angDown(A.wrist, A.hand), fold: ccw ? 'forward' : 'back' });
    }
    // A hand the clip moves that would still go under the ground (an arm longer against the body than the reference's, whose hand
    // stays clear of the ground there: the older man's far arm) rests on the ground instead, at its own angle, its elbow on its own
    // side. A body whose hands stay above the ground is unchanged.
    for (const i of [0, 1]) {
      const w = Math.max(own[`uarm${i}`] || 0, own[`farm${i}`] || 0), A = J.arm[i];
      if (!(w > 0) || !(A.hand.y < groundY(A.hand.x))) continue;
      const ccw = (A.elbow.x - A.shoulder.x) * (A.wrist.y - A.elbow.y) - (A.elbow.y - A.shoulder.y) * (A.wrist.x - A.elbow.x) > 0;
      K.armReach(J, i, { x: A.hand.x, y: groundY(A.hand.x) }, w, o.armSoft, { hand: true, rot: K.angDown(A.wrist, A.hand), fold: ccw ? 'forward' : 'back' });
    }
  }
  const clips = {};
  for (const [k, v] of Object.entries(o.clips)) clips[k] = retarget(parseClip(v));
  let slope = 0, seat = null, time = 0, userSeat = null;
  const rigsOnSlope = [rigWalk, rigStand, rig, rigStill, ...(RT ? [RT.ref] : [])];   // (a character: the reference body's rig too)
  const setSlope = d => { slope = d; for (const r of rigsOnSlope) r.setSlope(d); };
  setSlope(o.slope);
  const groundY = x => rig.groundY(x);
  const smoother = x => { x = Math.min(1, Math.max(0, x)); return x * x * x * (x * (6 * x - 15) + 10); };
  const lerp = (a, b, t) => a + (b - a) * t;
  const boneOf = c => c.slice(0, c.indexOf('.'));

  // ---------- Locomotion: the procedural walk and stand, and the foot-plant transitions between them ----------
  // handOver: where a clip that leaves puts the stand ({ hipX?, front? }), applied before the stand's next step (handOff, below)
  const loco = { mode: 'stand', fade: null, pins: [null, null], stopReq: false, walkReq: false, walkJ: null, standJ: null, handOver: null };
  function warmWalk(phase, hipX) {
    rigWalk.reset();
    const T = rigWalk.gaitInfo().T, total = (3 + phase) * T, n = Math.ceil(total * 240);
    rigWalk.step(n, total / n);                      // three cycles: the springs settle, and the phase lands on `phase`
    rigWalk.setGait({ hipX, phase });
  }
  function warmStand(x, front) {
    rigStand.state.standFront = front;
    rigStand.reset(); rigStand.step(240, DT);       // one second: the arms settle
    rigStand.setGait({ hipX: x });
    loco.standJ = rigStand.step(1, DT);
  }
  // Where a standing rig's feet are meant to be: flat on the ground at its hip plus STAND_FEET (front, back). The stand solver's own
  // legs miss them slightly (its knee IK is soft), so the player pins standing feet here: exactly, through the stand's sway, and
  // at the same points the stop's and the start's pins use, so no foot jumps at a hand-over.
  function standContacts(r) {
    const hx = r.getGait().hipX, front = r.state.standFront, F = rig.consts.STAND_FEET;
    return [0, 1].map(i => { const x = hx + (i === front ? F[0] : F[1]); return { x, y: groundY(x), roll: 0 }; });
  }
  function startWalking(x, phase) { warmWalk(phase || 0, x); loco.mode = 'walk'; loco.fade = null; loco.pins = [null, null]; loco.handOver = null; loco.walkJ = rigWalk.step(1, DT); }
  function startStanding(x, front) { warmStand(x, front || 0); loco.mode = 'stand'; loco.fade = null; loco.pins = [null, null]; loco.handOver = null; }
  // Stop on the walk's foot plant: the planted foot stays where it struck (pinned, rolling flat), the hip brakes at a constant rate
  // (tau = 2 d / v) to stand over it, and the other foot steps up beside it
  function beginStop(lead) {
    const J = loco.walkJ, g = rigWalk.gaitInfo(), cL = K.contactOf(J.leg[lead], slope), cT = K.contactOf(J.leg[1 - lead], slope);
    const root = cL.x - o.standFront, h0 = rigWalk.getGait().hipX, v = g.D / g.T, d = root - h0;
    const dur = Math.min(0.8, Math.max(0.35, 2 * d / v));
    warmStand(root, lead);
    loco.mode = 'toStand'; loco.stopReq = false;
    loco.fade = { t: -DT, dur, hip: { x0: h0, x1: root, m0: v * dur, m1: 0 } };   // t reaches 0 at this substep's end: the hip starts at h0
    loco.pins[lead] = { type: 'pin', x: cL.x };
    loco.pins[1 - lead] = { type: 'step', from: cT, to: { x: root + o.standBack, roll: 0 }, off: 0.1, land: 0.85, push: Math.min(cT.roll, -20) };
  }
  // Start walking with one step: the back foot pushes off and steps to where the walk's heel strikes, the hip speeds up at a constant
  // rate, and the walk (run alongside from the right phase) takes over at that heel strike
  function beginWalk() {
    const front = rigStand.state.standFront, root = rigStand.getGait().hipX, g = rigWalk.gaitInfo(), v = g.D / g.T;
    const d = o.standFront - g.c0 + 0.5 * g.D;          // the walk's hip at the hand-over, ahead of the stand's
    const dur = Math.min(0.8, Math.max(0.35, 2 * d / v)), hw = root + d;
    const handPhase = front === 0 ? 0.5 : 0;            // the back foot's heel strike
    warmWalk(((handPhase - dur / g.T) % 1 + 1) % 1, hw - v * dur);
    loco.walkJ = rigWalk.step(1, DT);
    loco.mode = 'toWalk'; loco.walkReq = false;
    loco.fade = { t: DT, dur, hip: { x0: root, x1: hw, m0: 0, m1: v * dur }, foot: 1 - front };
    const SC = standContacts(rigStand), cB = SC[1 - front];
    loco.pins[front] = { type: 'pin', x: SC[front].x };
    loco.pins[1 - front] = { type: 'step', from: cB, to: { x: hw + g.c0, roll: g.strike }, off: 0.15, land: 1, push: -22 };
  }
  function stepLoco(events) {
    if (loco.mode !== 'stand') {
      const prev = rigWalk.getGait().phase;
      loco.walkJ = rigWalk.step(1, DT);
      const ph = loco.walkJ.phase, plant = ph < prev ? 0 : prev < 0.5 && ph >= 0.5 ? 1 : -1;
      if (plant >= 0 && loco.mode === 'walk') {
        events.push({ t: time, name: 'footPlant', source: 'walk', data: { foot: plant } });
        if (loco.stopReq) beginStop(plant);
      }
    }
    // A clip's hand-over moves the stand before its step, so the stand's pose and its feet move together
    if (loco.handOver) {
      if (loco.mode === 'stand') {
        if (loco.handOver.hipX !== undefined) rigStand.setGait({ hipX: loco.handOver.hipX });
        if (loco.handOver.front !== undefined) rigStand.state.standFront = loco.handOver.front;
      }
      loco.handOver = null;
    }
    if (loco.mode !== 'walk') loco.standJ = rigStand.step(1, DT);
    if (loco.fade) {
      loco.fade.t += DT;
      if (loco.fade.t >= loco.fade.dur) {
        const to = loco.mode === 'toStand' ? 'stand' : 'walk';
        if (to === 'walk') events.push({ t: time, name: 'footPlant', source: 'walk', data: { foot: loco.fade.foot } });   // the first step lands
        loco.mode = to; loco.fade = null; loco.pins = [null, null];
        events.push({ t: time, name: to === 'stand' ? 'stopped' : 'walking', source: 'locomotion' });
      }
    }
  }
  // The locomotion pose as channels, the walk's share of it, and the transition's foot targets
  function locoPose() {
    const Pw = loco.mode === 'stand' ? null : K.decompose(loco.walkJ, rigWalk.getGait().hipX);
    const Ps = loco.mode === 'walk' ? null : K.decompose(loco.standJ, rigStand.getGait().hipX);
    if (!Ps) return { P: Pw, walkW: 1, bow: loco.walkJ.arm.map(a => a.bow), feet: [] };
    if (!Pw) return { P: Ps, walkW: 0, bow: loco.standJ.arm.map(a => a.bow), feet: [] };
    const F = loco.fade, u = Math.min(1, Math.max(0, F.t / F.dur)), w = smoother(u), ws = loco.mode === 'toStand' ? w : 1 - w;
    const P = {};
    for (const c of K.CHANNELS) P[c] = lerp(Pw[c], Ps[c], ws);
    // The hip's path along the ground: a cubic from where it was to where it will be, with the speeds at both ends
    const h = F.hip, u2 = u * u, u3 = u2 * u;
    const hipX = (2 * u3 - 3 * u2 + 1) * h.x0 + (u3 - 2 * u2 + u) * h.m0 + (-2 * u3 + 3 * u2) * h.x1 + (u3 - u2) * h.m1;
    P['hip.x'] = hipX + ws * (loco.standJ.hip.x - rigStand.getGait().hipX) - P['root.x'];   // plus the stand's idle sway as it takes over
    const feet = loco.pins.map((pin, i) => {
      if (!pin) return null;
      const cw = K.contactOf(loco.walkJ.leg[i], slope);
      if (pin.type === 'pin') return { i, x: pin.x, lift: 0, roll: lerp(0, cw.roll, 1 - ws), w: 1 };
      // A step: push off (the heel rises), swing with a lift, land; the flat-heel point eases from start to end
      let s;
      if (u <= pin.off) s = { x: pin.from.x, lift: 0, roll: lerp(pin.from.roll, pin.push, smoother(u / pin.off)) };
      else {
        const v = Math.min(1, (u - pin.off) / (pin.land - pin.off)), dist = Math.abs(pin.to.x - pin.from.x);
        s = { x: lerp(pin.from.x, pin.to.x, smoother(v)), lift: o.stepLift * Math.min(1.5, 0.4 + dist) * 16 * v * v * (1 - v) * (1 - v), roll: lerp(pin.push, pin.to.roll, smoother(v)) };
      }
      // The step grows out of the walk's own foot when stopping (it is still pushing off) and into it when starting (its swing
      // lands where the step does), so the foot never lags the moving hip
      const b = loco.mode === 'toStand' ? smoother(u / 0.6) : 1 - smoother((u - 0.4) / 0.6), liftW = cw.y - groundY(cw.x);
      return { i, x: lerp(cw.x, s.x, b), lift: Math.max(0, lerp(liftW, s.lift, b)), roll: lerp(cw.roll, s.roll, b), w: 1 };
    }).filter(Boolean);
    // As in the walk, the hip stays within reach of the feet on the ground: a smooth minimum of its height and what they allow.
    // A soft minimum sits below its lowest candidate (by up to KS ln 3) even where no leg binds, so the clamp eases in over the
    // transition's first EDGE and out over its last: the hip leaves the walk or the stand, and meets the other, where it is. A
    // foot counts in full once it is down, easing in from LAND above the ground (by the square root of its lift, which grows as
    // the square of the time near a touchdown), so none joins or leaves the minimum in one step. (Applied in full from the first
    // substep to the last, a foot counted from 1e-3 above the ground, the whole figure hopped 2 to 7 px in one 1/240 s step at
    // every stop and start: backlog 11, 31 October 2026.)
    const LEG = rig.consts.LEG, r = LEG * 0.993, KS = 0.03, LAND = 0.02, EDGE = 0.25, hipW = { x: P['root.x'] + P['hip.x'] };
    const cands = [groundY(P['root.x']) + P['root.y'] + P['hip.y']], wts = [1];
    for (const f of feet) if (f.lift < LAND) {
      const a = K.footFromContact({ x: f.x, y: groundY(f.x), roll: f.roll }, slope).ankle, dx = Math.max(-0.97 * r, Math.min(0.97 * r, a.x - hipW.x));
      cands.push(a.y + Math.sqrt(r * r - dx * dx)); wts.push(1 - smoother(Math.sqrt(f.lift / LAND)));
    }
    const m = Math.min(...cands), hy = m - KS * Math.log(cands.reduce((s, c, k) => s + wts[k] * Math.exp(-(c - m) / KS), 0));
    const edge = smoother(u / EDGE) * smoother((1 - u) / EDGE);
    if (cands.length > 1) P['hip.y'] = lerp(P['hip.y'], Math.min(P['hip.y'], hy - groundY(P['root.x']) - P['root.y']), edge);
    return { P, walkW: 1 - ws, bow: [0, 1].map(i => lerp(loco.walkJ.arm[i].bow, loco.standJ.arm[i].bow, ws)), feet };
  }
  // A planted prop (character.json `holds.plant`): where the locomotion puts its tip in this substep. Walking, the walk's step at
  // its phase; standing, planted ahead of the stand's root (a clip that moves the root takes it along by the share it owns the
  // root, ownRoot, rootX the root it gives); in a stop or a start, the two blended by the walk's weight w, the tip lifted over the
  // way between them (up to the step's lift, the more the further apart they are), so it steps to its new spot instead of sliding
  const PLANTED = rig.consts.PLANT;
  function plantNow(w, rootX, ownRoot) {
    if (!PLANTED) return null;
    const st = loco.mode === 'walk' ? null : K.plantPlan(false, lerp(rigStand.getGait().hipX, rootX, ownRoot), 0, 0);
    if (loco.mode === 'stand') return st;
    const g = rigWalk.getGait(), wk = K.plantPlan(true, g.hipX, g.phase, rigWalk.gaitInfo().D);
    if (!st) return wk;
    const dx = wk.x - st.x, h = PLANTED.lift;
    return { x: lerp(st.x, wk.x, w), lift: lerp(st.lift, wk.lift, w) + 4 * w * (1 - w) * h * dx * dx / (dx * dx + h * h), tilt: lerp(st.tilt, wk.tilt, w) };
  }

  // ---------- Actions: clip instances on tracks, crossfades, loops, events ----------
  const tracks = Object.fromEntries(CLIP_TRACKS.map(t => [t, []]));
  const queue = [];
  let lastP = null;
  const weightOf = inst => (inst.fadeIn ? smoother(inst.fadeIn.dur > 0 ? inst.fadeIn.t / inst.fadeIn.dur : 1) : 1) * (inst.fadeOut ? 1 - smoother(inst.fadeOut.dur > 0 ? inst.fadeOut.t / inst.fadeOut.dur : 1) : 1);
  const topOf = tr => tracks[tr][tracks[tr].length - 1];
  const interruptible = inst => inst.exiting || inst.clip.events.every(e => e.name !== 'canInterrupt') || inst.clip.events.some(e => e.name === 'canInterrupt' && inst.t >= e.t);
  const usesSeat = c => Object.values(c.ik).some(s => s.space === 'seat');
  // Version 2: a weighted exit.next is drawn when the instance starts, from its own seeded generator (seed ^ 0x85EBCA6B)
  let rngExit;   // made by initAuto, below
  function pickNext(clip) {
    const n = clip.exit.next;
    if (!Array.isArray(n)) return n;
    const total = n.reduce((s, x) => s + x.weight, 0);
    let r = rngExit() * total;
    for (const x of n) { r -= x.weight; if (r < 0) return x.name; }
    return n[n.length - 1].name;
  }
  // Version 2: an additive clip's reference values (layer.reference): the still stand's channels, or the clip's own at time 0
  let standRef = null;
  function referenceOf(clip) {
    if (clip.layer.mode !== 'additive' || !clip.layer.reference) return null;
    if (clip.layer.reference === 'stand' && !standRef) { rigStill.state.standFront = 0; standRef = K.decompose(rigStill.solve('standing', 0, true), 0); }
    const ref = {};
    for (const [b, chans] of Object.entries(clip.bones)) for (const [k, keys] of Object.entries(chans)) ref[`${b}.${k}`] = clip.layer.reference === 'stand' ? standRef[`${b}.${k}`] : sampleKeys(keys, 0);
    return ref;
  }
  // Version 3: the side of the foot further forward in the last pose (its flat-heel point; before any pose, or with the feet level,
  // the stand's front foot)
  function frontNow() {
    if (!frame) return rigStand.state.standFront;
    const x = frame.J.leg.map(l => K.contactOf(l, slope).x);
    return Math.abs(x[0] - x[1]) < 1e-9 ? rigStand.state.standFront : x[0] > x[1] ? 0 : 1;
  }
  // ---------- Fades sized by the pose gap (FORMAT.md, "Player", "Fades from the gap") ----------
  // The points a clip moves, as the transition audit measures a crossfade (tools/motion/transitions.js): the head with the spine or
  // neck (or a look), an arm's hand and elbow with that arm (or its hand target), the hip with the hip or pelvis (or a hip target)
  const GAP_POINTS = [['head', J => J.head], ['hand0', J => J.arm[0].hand], ['hand1', J => J.arm[1].hand], ['elbow0', J => J.arm[0].elbow],
    ['elbow1', J => J.arm[1].elbow], ['hip', J => J.hip]];
  const gapOwned = new WeakMap();
  function gapPoints(c) {
    if (gapOwned.has(c)) return gapOwned.get(c);
    const m = c.layer.mask, has = (...bs) => bs.some(b => m[b] > 0) && bs.some(b => c.bones[b]);
    const owns = n => n === 'head' ? has('chest', 'neck', 'head') || !!c.ik.look : n === 'hip' ? has('hip', 'pelvis') || !!c.ik.hip
      : n.endsWith('0') ? has('uarm0', 'farm0', 'hand0') || !!c.ik.hand0 : has('uarm1', 'farm1', 'hand1') || !!c.ik.hand1;
    const out = GAP_POINTS.filter(([n]) => owns(n));
    gapOwned.set(c, out);
    return out;
  }
  // The gap (units) between two poses over the points a clip moves: the arms and the head from the neck, the hip from the root on the
  // ground (each pose from its own root and neck)
  function poseGap(pts, JA, rootA, JB, rootB) {
    let g = 0;
    for (const [n, get] of pts) {
      const a = get(JA), b = get(JB), hip = n === 'hip';
      const ax = a.x - (hip ? rootA : JA.neck.x), ay = a.y - (hip ? groundY(rootA) : JA.neck.y);
      const bx = b.x - (hip ? rootB : JB.neck.x), by = b.y - (hip ? groundY(rootB) : JB.neck.y);
      g = Math.max(g, Math.hypot(ax - bx, ay - by));
    }
    return g;
  }
  // A fade over a gap: at least the clip's own, long enough that the crossfade's peak speed stays at fadeSpeed, at most fadeLongest
  const gapFade = (own, g) => o.gapFades ? Math.max(own, Math.min(o.fadeLongest, 1.875 * g / o.fadeSpeed)) : own;
  // The still poses a gap is measured against (evalStatic), kept per clip, time, front and slope (the clip's own seat)
  const STILL_STAND = parseClip({ format: CLIP_FORMAT, version: 1, name: 'still_stand', duration: 1 });
  const stills = new WeakMap();
  function stillOf(c, t, front) {
    if (!stills.has(c)) stills.set(c, new Map());
    const m = stills.get(c), key = `${t}|${front}|${slope}`;
    if (!m.has(key)) { const r = api.evalStatic(c, t, { front }); m.set(key, { J: r.J, root: r.P['root.x'] }); }
    return m.get(key);
  }
  // The older man's seat (RigSkeleton.SeatCane): from the targets in play, how far the hips are on their seat target (the weight of the
  // clips' hip targets on the ground), how far the near arm is the clips' (a hand target in the chest's space: the book), and the world x
  // of the stick's tip: the anchor of the heaviest hip target and the tip's place in the seated pose of sit_ground_idle (per slope)
  const seatTips = new Map();
  function seatTipOffset() {
    if (seatTips.has(slope)) return seatTips.get(slope);
    const c = clips.sit_ground_idle, v = c ? K.seatTipX(api.evalStatic(c, 0, { front: 0, probe: true }).J) : null;
    if (v !== null) seatTips.set(slope, v);
    return v;
  }
  function seatOf(list) {
    let engage = 0, release = 0, best = 0, anchorX = 0;
    for (const f of list) {
      if (f.e === 'hip' && f.space === 'ground') { engage += f.w; if (f.w > best) { best = f.w; anchorX = f.anchorX; } }
      if (f.e === 'hand0' && (f.space === 'chest' || f.space === 'head')) release += f.w;   // the book; the seated yawn's hand at the mouth
    }
    if (!(engage > 0)) return null;
    const offset = seatTipOffset();
    return offset === null ? null : { engage: Math.min(1, engage), release: Math.min(1, release), tipX: anchorX + offset };
  }
  // A clip's fade in: from the figure as it is (an additive clip: from the still stand, the reference it adds to)
  function fadeInFor(clip, front) {
    if (!o.gapFades) return clip.fade.in;
    const pts = gapPoints(clip);
    if (!pts.length) return clip.fade.in;
    const own = stillOf(clip, 0, front), from = clip.layer.mode === 'additive' || !frame ? stillOf(STILL_STAND, 0, front) : { J: frame.J, root: lastP['root.x'] };
    return gapFade(clip.fade.in, poseGap(pts, own.J, own.root, from.J, from.root));
  }
  // A clip's way out, decided when it starts: into its next clip (that clip's fade in, over the gap between this clip's end and that
  // clip's start) or to the stand (its fade out, over the gap between its end and the still stand)
  function fadeOutFor(clip, next, front) {
    const own = next ? next.fade.in : clip.fade.out;
    if (!o.gapFades) return own;
    const pts = next ? [...new Set([...gapPoints(clip), ...gapPoints(next)])] : gapPoints(clip);
    if (!pts.length) return own;
    const end = stillOf(clip, clip.duration, front), to = next && next.layer.mode !== 'additive' ? stillOf(next, 0, front) : stillOf(STILL_STAND, 0, front);
    return gapFade(own, poseGap(pts, end.J, end.root, to.J, to.root));
  }
  function startInstance(name, fade, events) {
    const clip = clips[name], P = lastP || locoPose().P;
    const r0 = clip.bones.root && clip.bones.root.x ? sampleKeys(clip.bones.root.x, 0) : 0;
    // Version 3: a clip that names its feet by stance plays with them named by side, front being the foot in front now
    const front = stanceClip(clip, 0) === clip ? null : frontNow();
    const next = pickNext(clip), nextClip = next && clips[next];
    // (the clip with its feet named by side is the retargeted clip still: its exit's still must not retarget it again, which on
    // another body left that still twice the body's offsets, 11 November 2026; the Swift player was right)
    const sided = front === null ? clip : stanceClip(clip, front);
    if (sided !== clip && retargeted.has(clip)) retargeted.add(sided);
    const inst = { clip: sided, name, front, t: 0, fadeIn: { t: 0, dur: fade === undefined ? fadeInFor(clip, front || 0) : fade }, fadeOut: null,
      anchorX: P['root.x'] - r0, held: !!clip.loop, wrapped: false, exiting: false, cap: {}, act: {}, next, ref: referenceOf(clip), out: fadeOutFor(clip, nextClip, front || 0) };
    if (!seat && usesSeat(clip) && clip.stage.seat) seat = { x: inst.anchorX + clip.stage.seat.x, height: clip.stage.seat.height, depth: clip.stage.seat.depth };
    // A character: the clip with its feet named by side is the retargeted clip still, so the stills its exit fade is measured on
    // (stillOf, evalStatic) do not retarget it a second time (11 November 2026: on the grown-up, whose legs are 1.36 of the
    // reference's, the doubled scale made a 1-unit gap and a longer fade than the app's; Swift's stills never retargeted it again)
    if (inst.clip !== clip && retargeted.has(clip)) retargeted.add(inst.clip);
    tracks[clip.layer.track].push(inst);
    events.push({ t: time, name: 'clipStart', source: name });
    return inst;
  }
  // The hand-over to the stand as a clip fades out: an override clip that moved the figure (it owns root and keys root.x) leaves the
  // stand at rootX() (where it ends, or where it is when cut); version 3: a clip that moved a foot by stance or relative to its
  // contact leaves the stand with the foot further forward as its front. An additive clip hands nothing over: what it adds fades
  // out with it (before, it moved the stand, and the stand's pinned feet, by its last root offset in one step). The stand moves at
  // its next step (stepLoco): this step's stand pose was solved where it was, and moving it now would leave its hip behind for a step.
  function handOff(inst, rootX) {
    const c = inst.clip;
    if (loco.mode !== 'stand' || c.layer.mode === 'additive') return;
    const h = loco.handOver || {};
    if (c.layer.mask.root > 0 && c.bones.root && c.bones.root.x) { const x = rootX(); if (x !== null) h.hipX = x; }
    if (frame && movesFeetV3(c)) h.front = frontNow();
    if (h.hipX !== undefined || h.front !== undefined) loco.handOver = h;
  }
  function beginExit(inst, events) {
    inst.exiting = true;
    const next = inst.next && clips[inst.next];
    if (next) { queue.unshift({ name: inst.next, fade: inst.out, chain: inst.clip.layer.track }); return; }
    inst.fadeOut = { t: 0, dur: exitFade(inst, inst.out, false) };
    handOff(inst, () => inst.anchorX + sampleKeys(inst.clip.bones.root.x, inst.clip.duration));
    events.push({ t: time, name: 'clipEnd', source: inst.name });
  }
  // What a clip fades out to when no other clip is under it on any track: the locomotion as it is now (the walk's swinging arms, or
  // the stand), without IK; null when a clip is under it (its fade out stays as decided when it started)
  function belowNow(inst) {
    if (tracks[inst.clip.layer.track].indexOf(inst) > 0 || (inst.clip.layer.track === 'gesture' && tracks.body.length)) return null;
    const P = locoPose().P;
    return { J: K.fk(P), root: P['root.x'] };
  }
  // A fade out as it begins: at least the one decided when the clip started, and long enough for the gap to what it fades to (the
  // locomotion now, the walk's swinging arms or the stand; with a clip under it, the still stand). From the clip's last pose at its
  // end (the clip moves on while it fades), or, cut, from the figure as it is now
  function exitFade(inst, own, cut) {
    const c = inst.clip, pts = gapPoints(c), below = belowNow(inst);
    if (!o.gapFades || !pts.length || !frame || (!cut && !below)) return own;
    const to = below || stillOf(STILL_STAND, 0, inst.front || 0), from = cut ? { J: frame.J, root: lastP['root.x'] } : stillOf(c, c.duration, inst.front || 0);
    return gapFade(own, poseGap(pts, from.J, from.root, to.J, to.root));
  }
  // Fades out every clip on a track now, looping or not, past canInterrupt or not, without starting its exit.next (a chained clip
  // not yet started is dropped); the top clip hands over to the stand where the figure is
  function cutTrack(track, fade, events) {
    for (let k = queue.length - 1; k >= 0; k--) if (queue[k].chain === track) queue.splice(k, 1);
    for (const inst of tracks[track]) {
      if (inst.fadeOut) continue;
      inst.held = false; inst.exiting = true;
      inst.fadeOut = { t: 0, dur: fade === undefined || fade === null ? exitFade(inst, inst.clip.fade.out, true) : fade };
      if (inst === topOf(track)) handOff(inst, () => lastP ? lastP['root.x'] : null);
      events.push({ t: time, name: 'clipEnd', source: inst.name, data: { cut: true } });
    }
  }
  function processQueue(events) {
    for (let k = 0; k < queue.length; k++) {
      const q = queue[k], clip = clips[q.name];
      if (clip.entry.locomotion === 'stand' && loco.mode !== 'stand') { if (loco.mode === 'walk') loco.stopReq = true; continue; }
      const top = topOf(clip.layer.track);
      if (top && !interruptible(top)) continue;
      queue.splice(k--, 1);
      const started = startInstance(q.name, q.fade, events);
      // play(name, { cut }): the clip fades out the clips on the other tracks as it fades in
      if (q.cut) for (const tr of q.cut === true ? CLIP_TRACKS : q.cut) if (tr !== clip.layer.track) cutTrack(tr, started.fadeIn.dur, events);
    }
    const busy = CLIP_TRACKS.some(tr => tracks[tr].length) || queue.length;
    if (loco.walkReq && loco.mode === 'stand' && !busy) beginWalk();
  }
  function stepActions(events) {
    for (const tr of CLIP_TRACKS) {
      for (const inst of tracks[tr]) {
        const c = inst.clip, t0 = inst.t;
        let t1 = t0 + DT / o.tempo;   // clip time: tempo 1 plays as written (a character's style may play slower)
        const cross = (a, b) => { for (const e of c.events) if (e.t > a && e.t <= b) events.push({ t: time, name: e.name, source: inst.name, data: e.data }); };
        // Held, time wraps at loop.end. Version 4: a released cyclic loop that ends with the clip keeps wrapping while it leaves
        // (its seam keys carry speed, and at the clip's end the motion would stop at once), without a loopStart event
        if (c.loop && t1 >= c.loop.end && (inst.held || (clipSeam(c) && c.loop.end >= c.duration - 1e-9))) {
          cross(t0, c.loop.end); t1 = c.loop.start + (t1 - c.loop.end);
          if (inst.held) events.push({ t: time, name: 'loopStart', source: inst.name });
          inst.wrapped = true;
          cross(c.loop.start - 1e-12, t1);
        } else cross(t0, t1);
        inst.t = Math.min(t1, c.duration);
        if (inst.fadeIn) { inst.fadeIn.t += DT; if (inst.fadeIn.t >= inst.fadeIn.dur) inst.fadeIn = null; }
        if (inst.fadeOut) inst.fadeOut.t += DT;
      }
      // Fully faded in: the instances under it on this track are covered and leave; fully faded out: it leaves. An additive clip
      // covers nothing: it adds to what is under it (before 10 November 2026 it covered it too, so shift_weight over a held
      // idle_breathe dropped the breath in one step as its fade in ended)
      const list = tracks[tr];
      for (let k = list.length - 1; k > 0; k--) if (!list[k].fadeIn && !list[k].fadeOut && list[k].clip.layer.mode !== 'additive') { list.splice(0, k); break; }
      tracks[tr] = list.filter(i => !(i.fadeOut && i.fadeOut.t >= i.fadeOut.dur));
      const top = topOf(tr);
      if (top && !top.exiting && !top.held) {
        if (top.t >= top.clip.duration - top.out - 1e-9) beginExit(top, events);
      }
    }
  }

  // ---------- IK targets: spaces to the world, captures for unkeyed target channels ----------
  const seatTop = () => seat ? groundY(seat.x) + seat.height : null;
  function spaceOrigin(space, inst, P, J) {
    if (space === 'ground') return { x: inst.anchorX, ground: true };
    if (space === 'root') return { x: P['root.x'], ground: true };
    if (space === 'seat') return seat ? { x: seat.x, y: seatTop(), ground: false } : null;
    if (space === 'head') {
      // On a body whose face is drawn otherwise than the reference's (createRig's FACE_MAP), the head's space is its face's: the
      // head's frame turned and moved so the reference's mouth and brow land on the body's
      const F = rig.consts.FACE_MAP;
      if (!F) return { frame: K.axes(J.headBase, J.headAngle), turn: -(J.headAngle - rig.consts.REST_HEAD) };
      const a = J.headAngle + F.turn;
      return { frame: K.axes(K.inFrame(K.axes(J.headBase, J.headAngle), F.o.x, F.o.y), a), turn: -(a - rig.consts.REST_HEAD) };
    }
    if (space === 'chest') { const a = K.angUp(J.spineMid, J.neck); return { frame: K.axes(J.spineMid, a), turn: -(a - rig.consts.REST_CHEST) }; }
    // Version 2: bone spaces (rig.kin.boneFrame): origin at the bone's start, y along it, x to its front
    if (K.BONE_SPACES.includes(space)) return J ? { frame: K.boneFrame(space, J), turn: K.boneTurn(space, J) } : null;
    return null;
  }
  // A point given in a space -> world. Ground and root: x along the level from the origin, y above the ground at that x
  function toWorld(org, x, y) {
    if (org.frame) return K.inFrame(org.frame, x, y);
    const wx = org.x + x;
    return { x: wx, y: (org.ground ? groundY(wx) : org.y) + y };
  }
  function fromWorld(org, p) {
    if (org.frame) return K.ofFrame(org.frame, p);
    return { x: p.x - org.x, y: p.y - (org.ground ? groundY(p.x) : org.y) };
  }
  const supportAngle = space => space === 'seat' ? 0 : slope;
  // The effector's current position in its space, in its channels (captured when an activation starts)
  // s: the sampled target (its options: reach for hands); a look captures the point one unit along the gaze
  function captureOf(e, space, org, P, J, s) {
    if (e === 'hip') return fromWorld(org, { x: P['root.x'] + P['hip.x'], y: groundY(P['root.x']) + P['root.y'] + P['hip.y'] });
    if (e === 'foot0' || e === 'foot1') { const c = K.contactOf(J.leg[+e[4]], supportAngle(space)); return { ...fromWorld(org, c), roll: c.roll }; }
    if (e === 'look') { const E = K.eyeAt(J.headBase, J.headAngle), g = K.gazeOf(J.headAngle) * Math.PI / 180; return fromWorld(org, { x: E.x + Math.cos(g), y: E.y + Math.sin(g) }); }
    const A = J.arm[+e[4]];
    return fromWorld(org, s && s.reach === 'hand' ? A.hand : A.wrist);
  }
  // Version 3: a relative foot target's channels are offsets from its capture (an unkeyed one, 0: the capture as it is)
  function target(e, inst, s, P, J) {
    const org = spaceOrigin(s.space, inst, P, J);
    if (!org) return null;
    const rel = s.relative === true, need = rel || CLIP_EFFECTORS_V2[e].capture.some(k => s[k] === undefined);
    if (need && !inst.cap[e]) inst.cap[e] = captureOf(e, s.space, org, P, J, s);
    const v = k => rel ? inst.cap[e][k] + (s[k] !== undefined ? s[k] : 0) : s[k] !== undefined ? s[k] : inst.cap[e][k];
    return { org, x: v('x'), y: v('y'), roll: e.startsWith('foot') ? v('roll') : 0, rot: s.rot, reach: s.reach, fold: s.fold, eyes: s.eyes, space: s.space };
  }
  // A hand resting on a leg (14 November 2026, the calm figure's seat; FigureRig's ClipKinematics.resting(onLeg:)): a target on the
  // thigh or the shin whose arm (reached as reachHand will) would throw its elbow back of straight down by more than MAX_ELBOW_BACK
  // degrees or fold it sharper than MIN_ELBOW_ANGLE (a knee raised towards the chest, on a long thigh, folds the arm shut and the elbow
  // out behind the back) is carried round the knee until it lies along the shin, then down the shin: the least carry that holds the
  // limits, none for a target that already does. Otherwise the strips of the folded limb fan out at the elbow and the shoulder.
  const MAX_ELBOW_BACK = 56, MIN_ELBOW_ANGLE = 40, MAX_ELBOW_FRONT = 75, RAD = Math.PI / 180;
  function restingOnLeg(J, i, p, space, tg) {
    const m = /^(thigh|shin)([01])$/.exec(space || '');
    if (!m) return p;
    const leg = J.leg[+m[2]];
    // Only as the hips come down (as openedHand's share; 17 November 2026, the merge: the recovering stand's hands on its knees, bent
    // over, were carried round the knee)
    const sm = (x, a, b) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
    const share = 1 - sm((J.hip.y - groundY(J.hip.x)) / (RT ? RT.k : 1), 0.5, 1.7);
    if (!(share > 0)) return p;
    const toShare = q => ({ x: p.x + (q.x - p.x) * share, y: p.y + (q.y - p.y) * share });
    // How far the arm that reaches pt is inside the limits (degrees; negative: outside): the elbow's angle over its floor and the upper
    // arm's turn back of straight down under its ceiling. Continuous in the point.
    const margin = pt => {
      const T = { ...J, arm: J.arm.map(a => ({ ...a })) };
      K.armReach(T, i, pt, 1, o.armSoft, { hand: tg.reach === 'hand', rot: tg.rot === undefined ? null : tg.rot + (tg.org.turn || 0), fold: tg.fold });
      const a = T.arm[i], ux = a.shoulder.x - a.elbow.x, uy = a.shoulder.y - a.elbow.y, fx = a.wrist.x - a.elbow.x, fy = a.wrist.y - a.elbow.y;
      const ex = a.elbow.x - a.shoulder.x, ey = a.elbow.y - a.shoulder.y;
      const cosElbow = (ux * fx + uy * fy) / Math.max(Math.hypot(ux, uy) * Math.hypot(fx, fy), 1e-9);
      const angle = Math.acos(Math.max(-1, Math.min(1, cosElbow))) / RAD, back = Math.atan2(-ex, -ey) / RAD;
      return Math.min(angle - MIN_ELBOW_ANGLE, MAX_ELBOW_BACK - back, back + MAX_ELBOW_FRONT);
    };
    if (margin(p) >= 0) return p;
    const thigh = { x: leg.knee.x - J.hip.x, y: leg.knee.y - J.hip.y }, shin = { x: leg.ankle.x - leg.knee.x, y: leg.ankle.y - leg.knee.y };
    const tl = Math.hypot(thigh.x, thigh.y), sl = Math.hypot(shin.x, shin.y);
    if (tl < 1e-9 || sl < 1e-9) return p;
    const turn = Math.atan2(thigh.x * shin.y - thigh.y * shin.x, thigh.x * shin.x + thigh.y * shin.y) / RAD;
    const offset = { x: p.x - leg.knee.x, y: p.y - leg.knee.y }, along = { x: shin.x / sl, y: shin.y / sl };
    const carried = mm => {   // 0..1: round the knee; 1..2: down the shin
      const ang = turn * Math.min(mm, 1) * RAD, r = { x: offset.x * Math.cos(ang) - offset.y * Math.sin(ang), y: offset.x * Math.sin(ang) + offset.y * Math.cos(ang) };
      const t = Math.max(mm - 1, 0) * sl;
      return { x: leg.knee.x + r.x + along.x * t, y: leg.knee.y + r.y + along.y * t };
    };
    // The least carry that holds the limits: the first of 60 steps along the way that does, then bisected between it and the step before
    let low = 0, high = 2, found = false;
    for (let step = 1; step <= 60; step++) { const mm = step / 30; if (margin(carried(mm)) >= 0) { low = (step - 1) / 30; high = mm; found = true; break; } }
    if (!found) return toShare(carried(2));
    for (let n = 0; n < 20; n++) { const mid = 0.5 * (low + high); if (margin(carried(mid)) < 0) low = mid; else high = mid; }
    return toShare(carried(high));
  }
  // A hand below its shoulder keeps its elbow below it too (see ClipKinematics.opened): when the arm that reaches the target would break the
  // seat's limits, the hand rests further out along the line from the shoulder, the least that holds them, the more so the nearer the hips are
  // to the ground (0 from 1.7 units of hip height up: every action on the feet is as it was).
  function openedHand(J, i, p, tg) {
    const sh = J.arm[i].shoulder, u = (x, a, b) => { const t = Math.min(1, Math.max(0, (x - a) / (b - a))); return t * t * (3 - 2 * t); };
    const body = RT ? RT.k : 1;   // the hips' height against the body's leg: the thresholds are the reference's, a body of another size scales them
    const share = 1 - u((J.hip.y - groundY(J.hip.x)) / body, 0.5, 1.7);
    if (!(share > 0) || !(p.y < sh.y)) return p;
    const RAD = Math.PI / 180;
    const margin = pt => {
      const T = { ...J, arm: J.arm.map(a => ({ ...a })) };
      K.armReach(T, i, pt, 1, o.armSoft, { hand: tg.reach === 'hand', rot: tg.rot === undefined ? null : tg.rot + (tg.org.turn || 0), fold: tg.fold });
      const a = T.arm[i], ux = a.shoulder.x - a.elbow.x, uy = a.shoulder.y - a.elbow.y, fx = a.wrist.x - a.elbow.x, fy = a.wrist.y - a.elbow.y;
      const ex = a.elbow.x - a.shoulder.x, ey = a.elbow.y - a.shoulder.y;
      const cosElbow = (ux * fx + uy * fy) / Math.max(Math.hypot(ux, uy) * Math.hypot(fx, fy), 1e-9);
      const angle = Math.acos(Math.max(-1, Math.min(1, cosElbow))) / RAD, back = Math.atan2(-ex, -ey) / RAD;
      return Math.min(angle - MIN_ELBOW_ANGLE, MAX_ELBOW_BACK - back, back + MAX_ELBOW_FRONT);
    };
    if (margin(p) >= 0) return p;
    const lx = p.x - sh.x, ly = p.y - sh.y, len = Math.hypot(lx, ly), reachLen = K.ARM[i].UARM + K.ARM[i].FARM;
    if (len < 1e-9) return p;
    const most = Math.max(1, reachLen / len), pushed = m => ({ x: sh.x + lx * m, y: sh.y + ly * m });
    const mix = (q) => ({ x: p.x + (q.x - p.x) * share, y: p.y + (q.y - p.y) * share });
    let low = 1, high = most, found = false;
    for (let step = 1; step <= 30; step++) { const m = 1 + (most - 1) * step / 30; if (margin(pushed(m)) >= 0) { low = 1 + (most - 1) * (step - 1) / 30; high = m; found = true; break; } }
    if (!found) return mix(pushed(most));
    for (let n = 0; n < 20; n++) { const mid = 0.5 * (low + high); if (margin(pushed(mid)) < 0) low = mid; else high = mid; }
    return mix(pushed(high));
  }
  // A hand towards its target: version 1's wrist IK, or (version 2) with the hand's angle set or its end landing on the target
  function reachHand(J, e, tg, w) {
    const i = +e[4], p = openedHand(J, i, restingOnLeg(J, i, toWorld(tg.org, tg.x, tg.y), tg.space, tg), tg);
    if (tg.rot === undefined && tg.reach !== 'hand') K.armTo(J, i, p, w, o.armSoft, tg.fold);
    else K.armReach(J, i, p, w, o.armSoft, { hand: tg.reach === 'hand', rot: tg.rot === undefined ? null : tg.rot + (tg.org.turn || 0), fold: tg.fold });
  }

  // ---------- Automatic secondary motion ----------
  // (Re)started by reset(): the generators, the breath and blink schedules, the follow-through springs and the final pose's scarf
  let rngBlink, rngBreath, rngHeavy, breath, blink, FT, S2, idlePhase, breezePhase;
  const uni = (rng, [a, b]) => a + (b - a) * rng();
  function initAuto() {
    rngBlink = mulberry32(o.seed); rngBreath = mulberry32((o.seed ^ 0x9E3779B9) >>> 0); rngExit = mulberry32((o.seed ^ 0x85EBCA6B) >>> 0);
    // The layered idle's phases, from a generator of their own (seed ^ 0x27D4EB2F), so the other draws are as before
    const rngIdle = mulberry32((o.seed ^ 0x27D4EB2F) >>> 0);
    idlePhase = IDLE_LAYERS.map(() => 2 * Math.PI * rngIdle());
    // The breeze's phases (its gust's layers, the scarf's wave), from a generator of their own (seed ^ 0x165667B1)
    const rngBreeze = mulberry32((o.seed ^ 0x165667B1) >>> 0);
    breezePhase = Array.from({ length: BREEZE.gust.length + 1 }, () => 2 * Math.PI * rngBreeze());
    breath = { phase: 0, period: o.breathPeriod * (1 - o.breathJitter + 2 * o.breathJitter * rngBreath()) };
    // The heavy blinks' half-lid holds, from a generator of their own (seed ^ 0x2C1B3C6D), so the blinks' own draws are as before
    rngHeavy = mulberry32((o.seed ^ 0x2C1B3C6D) >>> 0);
    blink = { next: uni(rngBlink, o.blinkFirst), start: -1, dur: 0, dbl: false, heavy: false, hold: 0 };
    FT = { prev: null, farm: [{ x: 0, v: 0 }, { x: 0, v: 0 }], hand: [{ x: 0, v: 0 }, { x: 0, v: 0 }], bow: [{ x: 0, v: 0 }, { x: 0, v: 0 }],
      head: { x: 0, v: 0 }, hair: { x: 0, v: 0 }, tuft: [{ x: 0, v: 0 }, { x: 0, v: 0 }] };
    S2 = K.scarfState();
  }
  initAuto();
  function stepAuto() {
    breath.phase += DT / breath.period;
    if (breath.phase >= 1) { breath.phase -= 1; breath.period = o.breathPeriod * (1 - o.breathJitter + 2 * o.breathJitter * rngBreath()); }
    if (!o.blinks) return;
    if (blink.start >= 0 && time >= blink.start + blink.dur + blink.hold) {
      const end = blink.start + blink.dur + blink.hold; blink.start = -1;
      blink.next = end + (blink.dbl ? o.blinkDoubleGap : uni(rngBlink, o.blinkGap));
    }
    // (an asymmetric blink lasts 1.6 times the drawn length, 0.16-0.24 s, from the same draw: the schedule draws as before; a heavy
    // one blinkHeavyLength times, and draws whether its lid then holds half closed, and for how long, from its own generator)
    if (blink.start < 0 && time >= blink.next) {
      blink.start = blink.next; blink.heavy = blinkProfile === 'heavy';
      blink.dur = uni(rngBlink, o.blinkDur) * (blink.heavy ? o.blinkHeavyLength : o.blinkShape === 'asymmetric' ? 1.6 : 1); blink.dbl = rngBlink() < o.blinkDouble;
      blink.hold = 0;
      if (blink.heavy) { const held = rngHeavy() < o.blinkHeavyHoldChance, h = uni(rngHeavy, o.blinkHeavyHold); if (held) blink.hold = h; }
    }
  }
  // The eyes during a blink: half closed for its first and last 30 % and closed between; asymmetric (as people blink, and as Live2D
  // times it): half for the first 20 %, closed to 50 %, half for the last 50 %; heavy: half for the first blinkHeavyPhases[0], closed
  // to blinkHeavyPhases[1], half for the rest and through its hold
  const blinkState = () => {
    if (blink.start < 0) return null;
    const u = (time - blink.start) / blink.dur;
    if (blink.heavy) return u < o.blinkHeavyPhases[0] || u >= o.blinkHeavyPhases[1] ? 'eyesHalf' : 'eyesClosed';
    if (o.blinkShape === 'asymmetric') return u < 0.2 || u >= 0.5 ? 'eyesHalf' : 'eyesClosed';
    return u < 0.3 || u > 0.7 ? 'eyesHalf' : 'eyesClosed';
  };

  // A clip covered by an override clip fading in over it on its track keeps its IK targets at full weight until that clip is in and
  // then leaves, so the new clip's targets carry the limbs over (clips/FORMAT.md, "Sitting on the ground"). Where the new clip's own
  // target on the same effector is letting go while it fades in (its weight b below its highest so far, p), the covered target gives
  // way with it: its weight times (1 − w) / (1 − w · b / p), w the new clip's fade, so the limb is the crossfade of the two clips'
  // results and nothing is left to end in one step when the covered clip leaves (15 November 2026: on the grown-up on the steep tier,
  // the stand-up's fade in, stretched by the gap from his seat, outlasts its far hand's hold on the knee, and the rest's knee target
  // ended in one frame, the far hand dropping 68 PSD px). While the new clip's target holds or takes hold (b at its peak: the book's
  // hand coming up as reading begins) the factor is 1, as before.
  function coverTargets(effs) {
    for (const tr of CLIP_TRACKS) {
      const list = tracks[tr];
      for (let j = 1; j < list.length; j++) {
        const top = list[j];
        if (!top.fadeIn || top.fadeOut || top.clip.layer.mode === 'additive') continue;
        const w = weightOf(top);
        for (const g of effs) {
          const p = (top.peak && top.peak[g.e]) || 0;
          if (g.inst !== top || !(g.s.weight < p)) continue;
          const k = (1 - w) / (1 - w * g.s.weight / p);
          for (const f of effs) {
            const i = list.indexOf(f.inst);
            if (f.e === g.e && i >= 0 && i < j && !f.inst.fadeOut) f.w *= k;
          }
        }
      }
    }
  }

  // ---------- One substep's final pose ----------
  function compose() {
    const L = locoPose();
    let P = { ...L.P };
    const own = {}, effs = [], swaps = {}, pinList = [], springList = [];
    let order = null, deform = null;
    for (const tr of CLIP_TRACKS) {
      const below = { ...P };
      // A clip's look-at leaves with the clip (the hand-over, 14 November 2026): the instances above an override clip, crossfading in over it,
      // take its look's weight by how far they are in (an old hold keeps weight 1 under the entering clip, and its look would drop in one step
      // when it ends: the reader's head jumped 82 px as he rose). `lookShare`: the product of (1 - weight) over the override instances above.
      const lookShare = []; { let run = 1; for (let k = tracks[tr].length - 1; k >= 0; k--) { lookShare[k] = run; if (tracks[tr][k].clip.layer.mode !== 'additive') run *= 1 - weightOf(tracks[tr][k]); } }
      // And the body track's look gives way to an override gesture that turns the head, by its weight and its mask's share of the head
      // (17 November 2026, the merge: the reading hold's look held the head down through the seated yawn, the arm folding shut)
      if (tr === 'body') {
        let g = 1;
        for (const inst of tracks.gesture) if (inst.clip.layer.mode !== 'additive') g *= 1 - weightOf(inst) * (inst.clip.layer.mask.head || 0);
        for (let k = 0; k < lookShare.length; k++) lookShare[k] *= g;
      }
      for (const [ki, inst] of tracks[tr].entries()) {
        const w = weightOf(inst);
        const smp = sampleClip(inst.clip, inst.t, o.c2Weights, inst.wrapped), mask = inst.clip.layer.mask, ref = inst.ref;
        if ('root.x' in smp.ch && !ref) smp.ch['root.x'] += inst.anchorX;
        if (inst.clip.layer.mode === 'additive') {
          // Version 2: with layer.reference the keys are absolute and the clip adds its difference from the reference
          if (ref) for (const [c, v] of Object.entries(smp.ch)) P[c] += (v - ref[c]) * w * mask[boneOf(c)];
          else for (const [c, v] of Object.entries(smp.ch)) P[c] += v * w * mask[boneOf(c)];
        } else {
          const full = { ...below };
          for (const [c, v] of Object.entries(smp.ch)) full[c] = lerp(below[c], v, mask[boneOf(c)]);
          for (const c of K.CHANNELS) P[c] = lerp(P[c], full[c], w);
          for (const [b, m] of Object.entries(mask)) own[b] = 1 - (1 - (own[b] || 0)) * (1 - w * m);
        }
        for (const [e, s] of Object.entries(smp.ik)) effs.push({ e, s, inst, w: s.weight * w * (e === 'look' ? lookShare[ki] : 1) });
        // (each target's weight at its highest so far: coverTargets tells a target letting go from one taking hold)
        inst.peak = inst.peak || {};
        for (const [e, s] of Object.entries(smp.ik)) inst.peak[e] = Math.max(inst.peak[e] || 0, s.weight);
        if (w >= 0.5) { for (const [part, v] of Object.entries(smp.swaps)) if (v !== null) swaps[part] = v; if (smp.order) order = smp.order; }
        // Activation edges: an unkeyed target channel is captured afresh each time its weight rises from zero (cleared here,
        // taken in target() at the first substep whose effective weight is above zero)
        for (const [e, s] of Object.entries(smp.ik)) { if (s.weight <= 0) inst.cap[e] = null; }
        // Version 2: the stand's foot locks and the spring settings, blended in the order the instances started
        if (smp.pins) for (const [f, v] of Object.entries(smp.pins)) pinList.push({ i: +f[4], v, w });
        if (smp.springs) springList.push({ s: smp.springs, w });
        // Version 5: the parts' deformations, layered as the channels are: an override clip's part replaces what is below by its
        // weight (lerp of the shapes' weights), an additive clip's adds to it
        if (smp.deform) {
          deform = deform || {};
          for (const [part, list] of Object.entries(smp.deform)) {
            const below = (deform[part] || []).map(([L, off, v]) => [L, off, inst.clip.layer.mode === 'additive' ? v : v * (1 - w)]);
            deform[part] = below.concat(list.map(([L, off, v]) => [L, off, v * w]));
          }
        }
      }
    }
    coverTargets(effs);
    if (deform) {
      for (const part of Object.keys(deform)) { deform[part] = deform[part].filter(e => e[2] > 0); if (!deform[part].length) delete deform[part]; }
      if (!Object.keys(deform).length) deform = null;
    }
    const cfg = springsFrom(springList);
    // Follow-through of what the clips move (the walk and stand bring their own): forearm and hand trail, the head lags the chest
    if (o.secondary) for (const i of [0, 1]) {
      const a = own[`uarm${i}`] || 0;
      P[`farm${i}.rot`] += a * (FT.farm[i].x * cfg[`farm${i}`].mix); P[`hand${i}.rot`] += (own[`hand${i}`] || a) * (FT.hand[i].x * cfg[`hand${i}`].mix);
    }
    if (o.secondary) P['head.rot'] += (own.head || 0) * (FT.head.x * cfg.head.mix);
    // Breathing: the chest lifts and opens, the shoulders rise, the head keeps its gaze; less while walking
    if (o.breathing) {
      const b = (breathCurve(breath.phase) - 0.5) * (1 - (1 - o.breathWalking) * L.walkW) * o.breath;
      P['chest.rot'] += o.breathChest * b; P['shoulder0.y'] += o.breathShoulder * b; P['shoulder1.y'] += o.breathShoulder * b;
      P['head.rot'] += o.breathHead * b;
    }
    // The layered idle (opt-in): the sines, less while walking (none in the walk itself); the stand's pinned feet hold the legs
    if (o.idle > 0) {
      const a = o.idle * (1 - L.walkW);
      for (let k = 0; k < IDLE_LAYERS.length; k++) { const [c, amp, period] = IDLE_LAYERS[k]; P[c] += a * amp * Math.sin(2 * Math.PI * time / period + idlePhase[k]); }
    }
    // Hip targets move the hip before FK
    for (const f of effs) if (f.e === 'hip' && f.w > 0) {
      const tg = target('hip', f.inst, f.s, P, null);
      if (!tg) continue;
      const p = toWorld(tg.org, tg.x, tg.y);
      P['hip.x'] = lerp(P['hip.x'], p.x - P['root.x'], f.w); P['hip.y'] = lerp(P['hip.y'], p.y - groundY(P['root.x']) - P['root.y'], f.w);
    }
    const J = K.fk(P);
    J.arm.forEach((a, i) => { a.bow = lerp(L.bow[i], o.secondary ? FT.bow[i].x * cfg[`bow${i}`].mix : 0, own[`uarm${i}`] || 0); });
    // Feet: the transition's pins and steps (standing: the stand's planted feet, unless a clip takes the legs), then the clips' targets
    const feet = loco.mode === 'stand' ? standPins(standContacts(rigStand), own, pinList) : L.feet;
    for (const f of feet) {
      const foot = K.footFromContact({ x: f.x, y: groundY(f.x) + f.lift, roll: f.roll }, slope);
      K.legTo(J, f.i, foot, f.w, o.legSoft);
    }
    if (RT) keepContacts(P, J, own);
    for (const f of effs) if (f.e.startsWith('foot') && f.w > 0) {
      const tg = target(f.e, f.inst, f.s, P, J);
      if (!tg) continue;
      const th = supportAngle(f.s.space), p = toWorld(tg.org, tg.x, tg.y);
      K.legTo(J, +f.e[4], K.footFromContact({ x: p.x, y: p.y, roll: tg.roll }, th), f.w, o.legSoft);
    }
    // Hands, and the look-at: hands in the head's or the neck's space follow the head after the look turns it
    const hands = pred => { for (const f of effs) if (f.e.startsWith('hand') && f.w > 0 && pred(f)) { const tg = target(f.e, f.inst, f.s, P, J); if (tg) reachHand(J, f.e, tg, f.w); } };
    const looks = effs.filter(f => f.e === 'look' && f.w > 0);
    let look = null;
    if (!looks.length) hands(() => true);
    else {
      const onHead = f => f.s.space === 'head' || f.s.space === 'neck';
      hands(f => !onHead(f));
      for (const f of looks) {
        const tg = target('look', f.inst, f.s, P, J);
        if (!tg) continue;
        const T = toWorld(tg.org, tg.x, tg.y), r = K.lookAt(P, J.neck, T, f.w);
        look = { target: T, weight: r.w, error: r.error, eye: tg.eyes === false || r.w < 0.5 ? null : r.eye };
      }
      K.headFromChannels(J, P);
      hands(onHead);
    }
    // A hand an IK target (after the stand-up's fade-out, say) leaves under the ground rests on it, on a body whose arm is longer
    // against it than the reference's (the grown-up's far arm in `sit_ground_up`): `keepContacts` only sees the arms a clip's bones move
    if (RT) for (const i of [0, 1]) {
      const A = J.arm[i];
      if (!(A.hand.y < groundY(A.hand.x))) continue;
      const ccw = (A.elbow.x - A.shoulder.x) * (A.wrist.y - A.elbow.y) - (A.elbow.y - A.shoulder.y) * (A.wrist.x - A.elbow.x) > 0;
      K.armReach(J, i, { x: A.hand.x, y: groundY(A.hand.x) }, 1, o.armSoft, { hand: true, rot: K.angDown(A.wrist, A.hand), fold: ccw ? 'forward' : 'back' });
    }
    // The clips' bow as the arm ends folded (rig.kin.bowRoom: a folded arm does not bow); the walk's and the stand's own, under no
    // clip, as before
    if (o.secondary) J.arm.forEach((a, i) => {
      const ow = own[`uarm${i}`] || 0, room = ow ? K.bowRoom(a) : 1;
      if (room < 1) a.bow = lerp(L.bow[i], FT.bow[i].x * cfg[`bow${i}`].mix * room, ow);
    });
    // A body holding a prop (character.json `holds`): the near arm on it, whatever the walk and the clips did, its hand as drawn;
    // a planted prop where the locomotion puts its tip (plantNow)
    if (HELD) {
      // down on the ground the stick leans on his near shoulder, its tip set once and kept (K.plantSeated); the near arm is the clips'
      // there when they bring that hand to the chest (the book)
      const seat = seatOf(effs.map(f => ({ e: f.e, space: f.s.space, w: f.w, anchorX: f.inst.anchorX })));
      K.plantSeated(J, plantNow(L.walkW, P['root.x'], own.root || 0), seat, L.walkW);
      if (!(seat && seat.release >= 0.5)) delete swaps.hand_near;
    }
    // Swaps in this art set's names (SWAP_ALIASES); then the blink unless a clip shows its own eyes; then the look's eyes (v2)
    const sw = swapsFor(swaps, SET), bl = blinkState();
    if (SET === 'v1') { if (bl && !('features' in sw)) { sw.features = bl; if (!('eye_hi' in sw)) sw.eye_hi = bl === 'eyesHalf' ? 'eyesHalf' : 'none'; } }
    else if (!('eye' in sw)) { if (bl) sw.eye = bl === 'eyesHalf' ? 'half' : 'closed'; else if (look && look.eye) sw.eye = look.eye; }
    return { P, J, own, swaps: sw, order, walkW: L.walkW, look, springs: cfg, deform };
  }
  // The spring settings for this substep: the player's (SPRING_DEFAULTS and the springs option), each clip's lerped in by its weight
  function springsFrom(list) {
    if (!list.length) return springBase;
    const cfg = {};
    for (const n of SPRING_NAMES) cfg[n] = { ...springBase[n] };
    for (const { s, w } of list) for (const [n, set] of Object.entries(s)) for (const [f, v] of Object.entries(set)) cfg[n][f] = lerp(cfg[n][f], v, w);
    return cfg;
  }
  // The stand's feet stay where they are while a clip moves the hip over them; a clip that owns a thigh or shin frees that foot.
  // Version 2: a clip's pins (foot lock 0..1) replace that rule for a foot, blended by the clip's weight
  function standPins(SC, own, pins) {
    return [0, 1].map(i => {
      const c = SC[i];
      let w = 1 - Math.max(own[`thigh${i}`] || 0, own[`shin${i}`] || 0);
      if (pins) for (const p of pins) if (p.i === i) w = lerp(w, p.v, p.w);
      return { i, x: c.x, lift: c.y - groundY(c.x), roll: c.roll, w };
    }).filter(f => f.w > 0);
  }
  // Secondary motion on the final pose: follow-through springs read its velocities, then the hair, the tufts and the scarf, with
  // the substep's spring settings (springs: SPRING_DEFAULTS' fields)
  function secondary(F) {
    const S = F.springs || springBase;
    const J = F.J, cur = { a0: [0, 1].map(i => K.angDown(J.arm[i].shoulder, J.arm[i].elbow)), a1: [0, 1].map(i => K.angDown(J.arm[i].elbow, J.arm[i].wrist)),
      chest: K.angUp(J.spineMid, J.neck), head: J.headAngle, neckY: J.neck.y, headY: J.head.y };
    const p = FT.prev;
    const follow = (st, s, drive) => dampedSpring(st, Math.max(-s.limit, Math.min(s.limit, drive)), s.stiffness, s.damping, DT);
    if (p && o.secondary) {
      const d = (a, b) => K.wrapD(a - b) / DT;
      for (const i of [0, 1]) {
        const w0 = d(cur.a0[i], p.a0[i]), w1 = d(cur.a1[i], p.a1[i]);
        follow(FT.farm[i], S[`farm${i}`], S[`farm${i}`].gain * w0);
        follow(FT.hand[i], S[`hand${i}`], S[`hand${i}`].gain * w1);
        follow(FT.bow[i], S[`bow${i}`], S[`bow${i}`].gain * w0);
      }
      const vN = (cur.neckY - p.neckY) / DT, aN = p.vN === undefined ? 0 : (vN - p.vN) / DT;
      const vH = (cur.headY - p.headY) / DT, aH = p.vH === undefined ? 0 : (vH - p.vH) / DT;
      cur.vN = vN; cur.vH = vH;
      // The head nods with the neck's vertical acceleration (heavier as a descent is braked) and lags the chest's turn
      follow(FT.head, S.head, S.head.gain * aN + S.head.turn * d(cur.chest, p.chest));
      // The hair's tips lag the head: up (clockwise about the crown) as the head drops, back as it nods forward (the breeze does
      // not move the hair: it moves only as the head moves, and by default not against it either, mix 0)
      follow(FT.hair, S.hair, S.hair.gain * aH + S.hair.turn * d(cur.head, p.head));
      // Hair tufts (P2): the same drive, plus gravity holding their world direction as the head turns, plus a little wind
      for (const i of [0, 1]) {
        const s = S[`tuft${i}`], hang = s.gravity * (cur.head - rig.consts.REST_HEAD), wind = s.wind * Math.sin(2 * Math.PI * s.windFreq * time - s.windLag);
        dampedSpring(FT.tuft[i], hang + wind + Math.max(-s.limit, Math.min(s.limit, s.gain * aH + s.turn * d(cur.head, p.head))), s.stiffness, s.damping, DT);
      }
    }
    FT.prev = cur;
    J.hairRot = o.secondary ? FT.hair.x * S.hair.mix : 0;
    J.tuftRot = o.secondary ? [FT.tuft[0].x * S.tuft0.mix, FT.tuft[1].x * S.tuft1.mix] : [0, 0];
    K.scarf(J, J.chestF, DT, o.secondary, S2, time, S.scarf, null, o.breeze > 0 && o.secondary ? breezeScarf(time, breezePhase, o.breeze) : null, true);
  }

  let frame = null;
  const pendingEvents = [];   // events raised between updates (cut), returned with the next
  function substep(events) {
    time += DT;
    stepAuto();
    processQueue(events);
    stepLoco(events);
    stepActions(events);
    // Activation edges for unkeyed IK channels (captures), then the pose
    frame = compose();
    secondary(frame);
    lastP = frame.P;
  }

  const api = {
    rig, clips, options: o,
    // Characters: the map of the clips onto this body (null on the reference figure), and a clip as this player plays it
    retargetMap: RT, retarget,
    get time() { return time; },
    get seat() { return seat; },
    get slope() { return slope; },
    get loco() { return loco.mode; },
    get root() { return lastP ? lastP['root.x'] : 0; },
    get walkSpeed() { const g = rigWalk.gaitInfo(); return g.D / g.T; },
    // front (version 3): the side a clip that names its feet by stance took as the front foot, else null; fadeIn: its fade in (s,
    // while it fades in, else null); out: the fade it leaves with (s; into its next clip or to the stand), as the gap sized them
    tracks: () => Object.fromEntries(CLIP_TRACKS.map(tr => [tr, tracks[tr].map(i => ({ name: i.name, t: i.t, w: weightOf(i), held: i.held, front: i.front,
      fadeIn: i.fadeIn ? i.fadeIn.dur : null, out: i.fadeOut ? i.fadeOut.dur : i.out }))])),
    busy: () => CLIP_TRACKS.some(tr => tracks[tr].length) || queue.length > 0,
    addClip(c) { const p = retarget(parseClip(c)); clips[p.name] = p; return p; },
    setSeat(s) { seat = s ? { ...s } : null; userSeat = seat ? { ...seat } : null; },
    setSlope,
    // The blink profile ('normal' or 'heavy') from now on: the next blink takes it, a blink under way ends as it began; reset keeps it
    get blinkProfile() { return blinkProfile; },
    setBlinkProfile(p) {
      if (!BLINK_PROFILES.includes(p)) throw new Error(`blinkProfile must be ${BLINK_PROFILES.join(' or ')}, not ${p}`);
      blinkProfile = p;
    },
    // Rig v2: the art set the final rig draws ('v1' or 'v2'), and the spring settings in force without clips (SPRING_DEFAULTS and
    // the springs option)
    partSet: SET,
    springs: () => JSON.parse(JSON.stringify(springBase)),
    startWalking(x, phase) { startWalking(x || 0, phase); frame = null; },
    startStanding(x, front) { startStanding(x || 0, front); frame = null; },
    stop() { if (loco.mode === 'walk') loco.stopReq = true; },
    walk() { loco.walkReq = true; },
    // p: { fade } (seconds, instead of the clip's fade.in), and (rig v2) { cut: [tracks] or true }: when the clip starts it fades out
    // the clips on those tracks (true: every other track) over its fade, as a body clip that must end a gesture
    play(name, p) { if (!clips[name]) throw new Error(`no clip "${name}"`); queue.push({ name, fade: p && p.fade, cut: p && p.cut }); },
    // Rig v2: fades out a track's clips now (default 'body'; fade: seconds, default each clip's fade.out), even a clip that does not
    // loop or has not reached its canInterrupt; its exit.next does not start. The events of the cut come with the next update.
    cut(track, fade) { const ev = []; cutTrack(track || 'body', fade, ev); pendingEvents.push(...ev); },
    // Rig v2: back to the state the player was made in (no clips playing or queued, the clock at 0, the generators and springs
    // restarted), keeping its clips, options, slope and the seat given with setSeat; call startWalking or startStanding next
    reset() {
      time = 0; seat = userSeat ? { ...userSeat } : null; lastP = null; frame = null; pendingEvents.length = 0;
      Object.assign(loco, { mode: 'stand', fade: null, pins: [null, null], stopReq: false, walkReq: false, walkJ: null, standJ: null, handOver: null });
      for (const tr of CLIP_TRACKS) tracks[tr] = [];
      queue.length = 0;
      initAuto();
    },
    // Ends a held loop: a clip whose loop is the whole clip leaves at once (to exit.next or fading out); otherwise it plays on to its end
    release(track) {
      const top = topOf(track || 'body');
      if (!top || !top.held) return;
      top.held = false;
      if (top.clip.loop.end >= top.clip.duration - 1e-9 && !top.exiting) beginExit(top, []);
    },
    // Advance by dt seconds in 1/240 s steps; returns the last pose with the events of the interval
    update(dt) {
      const events = pendingEvents.splice(0);
      const n = Math.max(1, Math.round(dt * 240));
      for (let k = 0; k < n; k++) substep(events);
      // Version 2 adds look (the look-at's world target, weight used, elevation still missing in degrees and eye choice; null when
      // none is active) and springs (the substep's spring settings)
      // Version 5 adds deform (the parts' deformations for rig.pose(J, deform)) when a clip deforms a part, and only then
      const out = { t: time, J: frame.J, swaps: frame.swaps, order: frame.order, events, loco: loco.mode, walkW: frame.walkW, look: frame.look, springs: frame.springs };
      if (frame.deform) out.deform = frame.deform;
      return out;
    },
    // The pose of one clip at time t without the clock (the editor's posing and scrubbing): over the still stand at root 0, no springs,
    // no breathing; unkeyed IK channels capture the clip's own pose where their activation began
    evalStatic(clip, t, s) {
      const st = s || {};
      // a character's player shows the clip retargeted; version 3: footFront is the still stand's front foot
      const c = stanceClip(retarget(clip.layer ? clip : parseClip(clip)), st.front || 0);
      const saveSeat = seat; seat = st.seat || (c.stage.seat ? { ...c.stage.seat } : null);
      rigStill.state.standFront = st.front || 0;
      const SJ = rigStill.solve('standing', 0, true), base = K.decompose(SJ, 0);
      const ownMask = c.layer.mode === 'override' ? c.layer.mask : {};
      const SC = standContacts(rigStill), pins0 = standPins(SC, ownMask);
      const inst = { clip: c, anchorX: 0, cap: {}, t };
      const ref = referenceOf(c);
      const poseAt = (tt, upto) => {
        const smp = sampleClip(c, tt, o.c2Weights, false), P = { ...base };
        for (const [ch, v] of Object.entries(smp.ch)) P[ch] = c.layer.mode === 'additive' ? base[ch] + (ref ? v - ref[ch] : v) * c.layer.mask[boneOf(ch)] : lerp(base[ch], v, c.layer.mask[boneOf(ch)]);
        const ik = Object.entries(smp.ik);
        const resolve = (e, sp, J) => {
          const need = sp.relative === true || CLIP_EFFECTORS_V2[e].capture.some(k => sp[k] === undefined);
          if (need && !inst.cap[e]) {
            const ta = activationStart(c.ik[e].weight, tt, clipSeam(c), o.c2Weights);
            const org0 = spaceOrigin(sp.space, inst, P, J);
            if (ta === null || !org0) return null;
            if (Math.abs(ta - tt) < 1e-9 || upto === e) inst.cap[e] = captureOf(e, sp.space, org0, P, J, sp);
            else { const R = poseAt(ta, e); inst.cap[e] = R.cap; }
          }
          return target(e, inst, sp, P, J);
        };
        const capture = (e, sp, J) => ({ cap: captureOf(e, sp.space, spaceOrigin(sp.space, inst, P, J), P, J, sp) });
        for (const [e, sp] of ik) if (e === 'hip' && (sp.weight > 0 || upto === e)) {
          if (upto === 'hip') return capture('hip', sp, null);
          const tg = resolve('hip', sp, null); if (!tg) continue;
          const p = toWorld(tg.org, tg.x, tg.y);
          P['hip.x'] = lerp(P['hip.x'], p.x - P['root.x'], sp.weight); P['hip.y'] = lerp(P['hip.y'], p.y - groundY(P['root.x']) - P['root.y'], sp.weight);
        }
        const J = K.fk(P);
        const pins = smp.pins ? standPins(SC, ownMask, Object.entries(smp.pins).map(([f, v]) => ({ i: +f[4], v, w: 1 }))) : pins0;
        for (const f of pins) K.legTo(J, f.i, K.footFromContact({ x: f.x, y: groundY(f.x) + f.lift, roll: f.roll }, slope), f.w, o.legSoft);
        if (RT) keepContacts(P, J, ownMask);
        for (const [e, sp] of ik) if (e.startsWith('foot') && (sp.weight > 0 || upto === e)) {
          if (upto === e) return capture(e, sp, J);
          const tg = resolve(e, sp, J); if (!tg) continue;
          const p = toWorld(tg.org, tg.x, tg.y);
          K.legTo(J, +e[4], K.footFromContact({ x: p.x, y: p.y, roll: tg.roll }, supportAngle(sp.space)), sp.weight, o.legSoft);
        }
        // Hands and the look-at in the player's order (compose)
        const onHead = sp => sp.space === 'head' || sp.space === 'neck';
        const hasLook = ik.some(([e, sp]) => e === 'look' && (sp.weight > 0 || upto === e));
        let look = null;
        const hands = pred => {
          for (const [e, sp] of ik) if (e.startsWith('hand') && (sp.weight > 0 || upto === e) && pred(sp)) {
            if (upto === e) return capture(e, sp, J);
            const tg = resolve(e, sp, J); if (tg) reachHand(J, e, tg, sp.weight);
          }
          return null;
        };
        let early = hands(sp => !hasLook || !onHead(sp));
        if (early) return early;
        if (hasLook) {
          for (const [e, sp] of ik) if (e === 'look' && (sp.weight > 0 || upto === e)) {
            if (upto === e) return capture(e, sp, J);
            const tg = resolve(e, sp, J); if (!tg) continue;
            const T = toWorld(tg.org, tg.x, tg.y), r = K.lookAt(P, J.neck, T, sp.weight);
            look = { target: T, weight: r.w, error: r.error, eye: tg.eyes === false || r.w < 0.5 ? null : r.eye };
          }
          K.headFromChannels(J, P);
          early = hands(onHead);
          if (early) return early;
        }
        if (upto) return { cap: null };
        let seat = null;
        if (HELD) {
          if (!st.probe && PLANTED) seat = seatOf(Object.entries(smp.ik).map(([e, v]) => ({ e, space: v.space, w: v.weight, anchorX: 0 })));
          K.plantSeated(J, PLANTED ? K.plantPlan(false, lerp(0, P['root.x'], ownMask.root || 0), 0, 0) : null, seat, 0);
        }
        K.scarf(J, J.chestF, 0, false, K.scarfState(), 0, springBase.scarf);
        const raw = {};
        for (const [part, v] of Object.entries(smp.swaps)) if (v !== null && !(HELD && !(seat && seat.release >= 0.5) && part === 'hand_near')) raw[part] = v;
        const swaps = swapsFor(raw, SET);
        if (SET === 'v2' && look && look.eye && !('eye' in swaps)) swaps.eye = look.eye;
        const res = { P, J, swaps, order: smp.order, look };
        // Version 5: the clip's deformations at full weight, when it has any
        if (smp.deform) res.deform = smp.deform;
        return res;
      };
      const out = poseAt(t);
      seat = saveSeat;
      return out;
    },
    // Where each effector is in its space for a pose (the editor's IK handles); opts: the target's options (reach: 'hand')
    effectorIn(e, space, P, J, anchorX, seatOverride, opts) {
      const saveSeat = seat; if (seatOverride !== undefined) seat = seatOverride;
      const org = spaceOrigin(space, { anchorX: anchorX || 0 }, P, J);
      const r = org ? captureOf(e, space, org, P, J, opts) : null;
      seat = saveSeat; return r;
    },
    toWorld(space, x, y, P, J, anchorX, seatOverride) {
      const saveSeat = seat; if (seatOverride !== undefined) seat = seatOverride;
      const org = spaceOrigin(space, { anchorX: anchorX || 0 }, P, J);
      seat = saveSeat; return org ? toWorld(org, x, y) : null;
    },
  };
  return api;
}
if (typeof module !== 'undefined') module.exports = { createRig, createActionPlayer, parseClip, sampleClip, sampleKeys, bezierEase, mulberry32, breathCurve,
  CLIP_FORMAT, CLIP_VERSION, CLIP_EASES, CLIP_EASE_NAMES, CLIP_EFFECTORS, CLIP_TRACKS, CLIP_EVENTS, CLIP_PARTS, CLIP_ORDERS, RIG_BONES, RIG_CHANNELS, PLAYER_DEFAULTS,
  BLINK_PROFILES,
  // Rig v2 and format version 2
  sampleStep, orderParts, swapsFor, clipMinVersion, stanceClip, FOOT_STANCE, retargetMap, retargetClip, RIG_SLOTS, JOINT_LIMITS: RIG_JOINT_LIMITS,
  jointAngle: rigJointAngle, BONE_INFO, JOINT_EDGES, CLIP_VERSIONS, CLIP_VERSION_MAX, CLIP_SLOTS, CLIP_SWAP_KEYS, SWAP_ALIASES,
  CLIP_ORDERS_V2, CLIP_EFFECTORS_V2, CLIP_POSTURES, SPRING_DEFAULTS, SPRING_NAMES,
  // Format version 4
  clipSeam, keyTangent,
  // Format version 5
  latticeOffset, deformKernel, deformFor, DEFORM_ALIASES, DEFORM_BONE, DEFORM_LIMITS };
