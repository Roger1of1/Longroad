// Character parts lab: the pose maker. Poses from words (a recipe compiled into rig channels) and poses from drawings (a fitter from
// 2-D landmarks), with the checks that keep a pose natural: joint limits, balance, ground and seat contact, reach, overhead arms that
// read as broken, and a near arm over the face. Pure and deterministic, no DOM: Node requires it, a page inlines it after lab/rig.js.
// The recipe format, the catalogue and the agent's steps are in clips/POSES.md.
//
//   const PM = require('./pose-maker.js');                       // Node (requires ./rig.js)
//   const pm = PM.createPoseMaker(ART, WALKS, { masks });        // a page: PoseMaker.createPoseMaker(ART, WALKS) after rig.js
//   const r = pm.compile({ base: 'stand', arms: { near: 'akimbo' } });   // r.P: channels (all but root), r.report, r.posture, r.seat
//   const pts = pm.landmarks(r.P);                               // { head_top: {x, y}, chin, neck, shoulder_near, ... } in rig units
//   const f = pm.fit(points, { image: { height } });             // a pose from points marked on a drawing (image px, y down)
//
// The pose is computed on the character's own rig (createRig(ART, ...)), so a recipe retargets to another body: distances in a
// recipe are in that rig's units (1 = its thigh) and places are on its own bones. `masks` (optional): points sampled inside each
// part's painted pixels, { meshName: [[psdX, psdY], ...] } (tools/pose/masks.js); with them the ground, seat and face checks use the
// painted silhouette, without them the joints.
(function (root, factory) {
  if (typeof module === 'object' && module.exports) module.exports = factory(require('./rig.js'));
  /* global createRig, orderParts, RIG_JOINT_LIMITS, RIG_CHANNELS, CLIP_ORDERS_V2 */
  else root.PoseMaker = factory({ createRig, orderParts, JOINT_LIMITS: RIG_JOINT_LIMITS, RIG_CHANNELS, CLIP_ORDERS_V2 });
})(this, function (R) {
  'use strict';
  const RECIPES_FORMAT = 'longroad-pose-recipes', POSES_FORMAT = 'longroad-poses', LANDMARKS_FORMAT = 'longroad-pose-landmarks';
  const D2R = Math.PI / 180;
  const clamp = (x, a, b) => Math.min(b, Math.max(a, x));
  const lerp = (a, b, t) => a + (b - a) * t;
  const add = (p, q) => ({ x: p.x + q.x, y: p.y + q.y });
  const sub = (p, q) => ({ x: p.x - q.x, y: p.y - q.y });
  const mul = (p, k) => ({ x: p.x * k, y: p.y * k });
  const len = p => Math.hypot(p.x, p.y);
  const norm = p => mul(p, 1 / (len(p) || 1e-9));
  const dot = (p, q) => p.x * q.x + p.y * q.y;
  const rot = (v, a) => { const c = Math.cos(a * D2R), s = Math.sin(a * D2R); return { x: v.x * c - v.y * s, y: v.x * s + v.y * c }; };
  const down = (a, L) => ({ x: L * Math.sin(a * D2R), y: -L * Math.cos(a * D2R) });
  const up = (a, L) => ({ x: L * Math.sin(a * D2R), y: L * Math.cos(a * D2R) });
  const angDownV = v => Math.atan2(v.x, -v.y) / D2R;      // a direction from straight down, + forward (counter-clockwise)
  const angUpV = v => Math.atan2(v.x, v.y) / D2R;         // from straight up, + forward
  const wrapD = d => ((d % 360) + 540) % 360 - 180;
  const r4 = x => Math.round(x * 1e4) / 1e4;
  const clone = o => JSON.parse(JSON.stringify(o));
  const isObj = v => v && typeof v === 'object' && !Array.isArray(v);
  // Recipe inheritance: objects merge key by key, anything else (arrays, strings, numbers, null) replaces
  function merge(a, b) {
    if (!isObj(a) || !isObj(b)) return b === undefined ? clone(a) : clone(b);
    const out = clone(a);
    for (const [k, v] of Object.entries(b)) out[k] = isObj(v) && isObj(out[k]) ? merge(out[k], v) : clone(v);
    return out;
  }

  // ---------- Vocabulary ----------
  const SIDES = { near: 0, far: 1, 0: 0, 1: 1 };
  const SIDE_NAMES = ['near', 'far'];
  // Body postures a recipe starts from (POSES.md, "Bases"); `posture` is the pose library's (stand, seated, crouch, ground)
  const BASES = ['stand', 'step', 'walk', 'seated', 'ground', 'crouch', 'squat', 'kneel', 'kneel_both', 'lie', 'pose'];
  // Arm presets: the upper arm's world angle from straight down (+ forward, 180 straight up), the elbow's flexion, the wrist; per
  // side [near, far]. `frame: 'body'` reads the upper arm against the chest instead of the world (lying poses use it for all).
  const ARM_PRESETS = {
    down: { raise: [4, -3], elbow: [10, 8], wrist: [6, 6] },
    hang: { raise: [1, -1], elbow: [4, 3], wrist: [2, 2] },
    relaxed: { raise: [7, -4], elbow: [18, 14], wrist: [8, 8] },
    forward: { raise: [82, 76], elbow: [10, 10], wrist: [0, 0] },
    reach_forward: { raise: [72, 68], elbow: [6, 6], wrist: [-4, -4] },
    up: { raise: [166, 162], elbow: [14, 14], wrist: [6, 6] },
    high: { raise: [150, 146], elbow: [24, 24], wrist: [4, 4] },
    out: { raise: [38, 30], elbow: [22, 22], wrist: [10, 10] },
    swing_forward: { raise: [24, 22], elbow: [22, 20], wrist: [6, 6] },
    swing_back: { raise: [-22, -20], elbow: [12, 10], wrist: [4, 4] },
    akimbo: { raise: [-38, -30], elbow: [82, 78], wrist: [6, 6] },
    fist_up: { raise: [150, 165], elbow: [44, 14], wrist: [-4, -4] },
    elbow_out: { raise: [96, 90], elbow: [120, 120], wrist: [-10, -10] },
  };
  // Body places a hand can go to (POSES.md, "Places"). space: the bone whose frame holds the point (a limb's side is the hand's own
  // unless the place names it, knee0 / knee1); x forward of the bone, y along it (units; head places from the face's points); dir:
  // the hand's direction against the bone (from its downward axis, + forward); fold: the elbow's side (forward: the forearm folds
  // forward of the upper arm, as a positive farm.rot; back: an elbow raised out to the side, drawn pointing back).
  const PLACES = {
    knee: { space: 'thigh', x: 0.13, y: 0.93, dir: 0, fold: 'forward' },
    thigh: { space: 'thigh', x: 0.15, y: 0.55, dir: 0, fold: 'forward' },
    shin: { space: 'shin', x: 0.13, y: 0.35, dir: -20, fold: 'forward' },
    hip: { space: 'pelvis', x: 0.02, y: 0.3, dir: 25, fold: 'forward' },
    lower_back: { space: 'pelvis', x: -0.27, y: 0.32, dir: -10, fold: 'forward' },
    belly: { space: 'pelvis', x: 0.36, y: 0.5, dir: 90, fold: 'forward' },
    chest: { space: 'chest', x: 0.36, y: 0.45, dir: 155, fold: 'forward' },
    chin: { space: 'head', head: 'chin', x: 0.02, y: -0.13, dir: 165, fold: 'forward' },
    mouth: { space: 'head', head: 'mouth', x: 0.1, y: 0, dir: 175, fold: 'forward' },
    cheek: { space: 'head', head: 'mouth', x: -0.1, y: 0.06, dir: 160, fold: 'forward' },
    eyes: { space: 'head', head: 'brow', x: 0.12, y: 0.05, dir: 92, fold: 'back' },
    forehead: { space: 'head', head: 'brow', x: 0.03, y: 0.0, dir: 120, fold: 'back' },
    head_top: { space: 'head', head: 'crown', x: 0.08, y: 0.0, dir: 105, fold: 'back' },
    head_back: { space: 'head', head: 'headBack', x: -0.04, y: -0.04, dir: 150, fold: 'back' },
    neck_back: { space: 'head', head: 'nape', x: -0.2, y: 0.18, dir: 200, fold: 'forward' },
    ear: { space: 'head', head: 'center', x: -0.06, y: -0.06, dir: 185, fold: 'forward' },
    pocket: { space: 'pelvis', x: 0.22, y: -0.02, dir: 10, fold: 'forward' },
    // The other hand (hands clasped): the hand's end over the other hand's middle, along it
    hand_near: { space: 'hand0', x: 0, y: 0.6, dir: 0, fold: 'forward' }, hand_far: { space: 'hand1', x: 0, y: 0.6, dir: 0, fold: 'forward' },
  };
  // Gaze directions for head.look: elevation of the gaze in degrees (+ up), or a point
  const LOOKS = { ahead: 0, level: 0, up: 28, sky: 58, down: -28, ground: -40, feet: 'feet', hands: 'hands' };
  // Segment masses (Dempster, shares of the body) for the centre of mass
  const MASS = { head: 0.081, chest: 0.216, pelvis: 0.281, uarm: 0.028, farm: 0.016, hand: 0.006, thigh: 0.1, shin: 0.0465, foot: 0.0145 };
  // The first figure's head points (PSD px), for characters without their own landmarks of these names
  const HEAD_POINTS = { crown: [980, 288], chin: [1029, 518], mouth: [1014, 493], eye: [1000, 441], nose: [1052, 447], brow: [1036, 393],
    headBack: [840, 362], nape: [894, 506], center: [952, 405] };
  const DEFAULT_HEAD_BASE = [928, 495], DEFAULT_EYE = [1000, 441];
  // Contact geometry (rig units): the hip joint above a seat or the ground when sitting (the sit clip's), the knee joint above the
  // ground when kneeling, the hip joint above the ground lying on the back or the front
  const GEOM = { butt: 0.31, seatIn: 0.27, kneeR: 0.22, back: 0.4, front: 0.5, seat: { x: -0.45, height: 0.75, depth: 1 } };
  // Landmark names (the fitter's and the annotation page's): per side where the side matters
  const LANDMARKS = ['head_top', 'chin', 'neck', 'shoulder_near', 'elbow_near', 'wrist_near', 'hand_near', 'shoulder_far', 'elbow_far',
    'wrist_far', 'hand_far', 'hip', 'knee_near', 'ankle_near', 'toe_near', 'knee_far', 'ankle_far', 'toe_far'];
  const OPTIONAL_LANDMARKS = ['waist', 'heel_near', 'heel_far', 'hip_near', 'hip_far'];

  function createPoseMaker(ART, WALKS, opts) {
    const o = Object.assign({ walk: WALKS.chosen || WALKS.recommended || 'A', body: 0, masks: null, legSoft: 0.997, armSoft: 0.99 }, opts || {});
    const rig = R.createRig(ART, WALKS, { posture: 'standing', walk: o.walk, body: o.body, spirit: 1, breath: false, secondary: false, arms: 'v2', parts: o.parts || null });
    rig.setSlope(0);   // (createRig starts on its 5° slope)
    const K = rig.kin, C = rig.consts, U = C.U, LIMITS = R.JOINT_LIMITS, CHANNELS = R.RIG_CHANNELS;
    const LM = ART.landmarks, PT = k => ({ x: LM[k][0] / U, y: -LM[k][1] / U });

    // ---------- The still stand (the action player's evalStatic of an empty clip: the stand, its feet pinned at STAND_FEET) ----------
    function standJ(front) {
      rig.state.standFront = front || 0;
      const J = rig.solve('standing', 0, true);
      rig.state.standFront = 0;
      const F = C.STAND_FEET, hx = J.hip.x;
      for (const i of [0, 1]) {
        const x = hx + (i === (front || 0) ? F[0] : F[1]);
        K.legTo(J, i, K.footFromContact({ x, y: rig.groundY(x), roll: 0 }, rig.slopeShown()), 1, o.legSoft);
      }
      return J;
    }
    const STAND = K.decompose(standJ(0), 0);

    // ---------- Points on the figure ----------
    // Head points in the head's frame (x towards the face, y along the head's axis), from the character's landmarks of the same
    // name or the first figure's, scaled by the head's size
    const restHeadBase = PT('headBase'), restHeadFrame = K.axes(restHeadBase, C.REST_HEAD);
    const headScale = (() => {
      if (LM.crown || LM.chin) return 1;
      const eye = LM.eye || DEFAULT_EYE, ref = Math.hypot(DEFAULT_EYE[0] - DEFAULT_HEAD_BASE[0], DEFAULT_EYE[1] - DEFAULT_HEAD_BASE[1]);
      return LM.eye ? Math.hypot(eye[0] - LM.headBase[0], eye[1] - LM.headBase[1]) / ref : 1;
    })();
    const HEAD = {};
    for (const [k, def] of Object.entries(HEAD_POINTS)) {
      const psd = LM[k] || [LM.headBase[0] + (def[0] - DEFAULT_HEAD_BASE[0]) * headScale, LM.headBase[1] + (def[1] - DEFAULT_HEAD_BASE[1]) * headScale];
      HEAD[k] = K.ofFrame(restHeadFrame, { x: psd[0] / U, y: -psd[1] / U });
    }
    const headPt = (J, k) => K.inFrame(K.axes(J.headBase, J.headAngle), HEAD[k].x, HEAD[k].y);
    // The hand's tip: how far the drawn hand reaches past the wrist along the forearm (from its box)
    const HAND_TIP = [0, 1].map(i => {
      const name = i ? 'hand_far' : 'hand_near', A = K.ARM[i];
      const im = (ART.parts && ART.parts[name]) || (ART.images && (ART.images[name] || ART.images[`${name}.relaxed`]));
      if (!im) return 0.4;
      const dir = norm(sub(A.w, A.e)), [x0, y0, x1, y1] = im.bbox;
      const far = Math.max(...[[x0, y0], [x1, y0], [x0, y1], [x1, y1]].map(([x, y]) => dot(sub({ x: x / U, y: -y / U }, A.w), dir)));
      return 0.9 * far;
    });
    const handTip = (J, i) => add(J.arm[i].wrist, mul(norm(sub(J.arm[i].hand, J.arm[i].wrist)), HAND_TIP[i]));
    // The foot as the rig's stance model has it (flat-heel point, ball, toe tip), and the drawn shoe's toe and heel
    const restFootAng = side => { const d = sub(PT(side ? 'toeF' : 'toeN'), PT(side ? 'heelF' : 'heelN')); return Math.atan2(d.y, d.x) / D2R; };
    const REST_FOOT = [restFootAng(0), restFootAng(1)];
    const SHOE = [0, 1].map(i => { const a = PT(i ? 'ankleF' : 'ankleN'); return { toe: rot(sub(PT(i ? 'toeF' : 'toeN'), a), -REST_FOOT[i]), heel: rot(sub(PT(i ? 'heelF' : 'heelN'), a), -REST_FOOT[i]) }; });
    function sole(J, i) {
      const L = J.leg[i], th = rig.slopeShown(), p = L.pitch;
      const heel = sub(L.ankle, rot({ x: C.HEEL, y: C.ANK }, p)), ball = add(L.ankle, rot({ x: C.BALL, y: -C.ANK }, p));
      const toe = add(ball, rot({ x: C.TOE, y: 0 }, p + (L.toe || 0)));
      return { heel, ball, toe, th };
    }
    function shoe(J, i) {
      const L = J.leg[i], s = sole(J, i);
      const tip = add(L.ankle, rot(SHOE[i].toe, L.pitch)), heel = add(L.ankle, rot(SHOE[i].heel, L.pitch));
      // The toe bend turns the shoe's front about the ball
      return { toe: (L.toe ? add(s.ball, rot(sub(tip, s.ball), L.toe)) : tip), heel };
    }
    // The 2-D landmarks of a pose (rig units, y up): what the fitter matches and the annotation page asks for
    function landmarksOf(J) {
      const out = { head_top: headPt(J, 'crown'), chin: headPt(J, 'chin'), neck: J.neck, hip: J.hip, waist: J.spineMid };
      for (const i of [0, 1]) {
        const s = SIDE_NAMES[i], A = J.arm[i], L = J.leg[i], sh = shoe(J, i);
        Object.assign(out, { [`shoulder_${s}`]: A.shoulder, [`elbow_${s}`]: A.elbow, [`wrist_${s}`]: A.wrist, [`hand_${s}`]: handTip(J, i),
          [`knee_${s}`]: L.knee, [`ankle_${s}`]: L.ankle, [`toe_${s}`]: sh.toe, [`heel_${s}`]: sh.heel, [`hip_${s}`]: J.hip });
      }
      return out;
    }

    // ---------- Channels <-> joints ----------
    const full = P => { const Q = Object.assign({}, STAND, { 'root.x': 0, 'root.y': 0 }, P); for (const c of CHANNELS) if (!Number.isFinite(Q[c])) Q[c] = STAND[c] || 0; return Q; };
    const fkOf = P => K.fk(full(P));
    // (the upper arms read in [-100, 260), as JOINT_LIMITS and the shoulder cap read them: an arm overhead is 180, not -180)
    const armRange = v => ((v + 100) % 360 + 360) % 360 - 100;
    const channelsOf = J => { const D = K.decompose(J, 0), out = {}; for (const c of CHANNELS) if (!c.startsWith('root.')) out[c] = r4(/^uarm/.test(c) ? armRange(D[c]) : D[c]); return out; };

    // ---------- Masks: points inside each part's paint, carried through the skinned meshes ----------
    const meshBind = {};
    if (o.masks) for (const m of rig.meshes) {
      const pts = o.masks[m.image || m.name] || o.masks[m.name];
      if (!pts || !pts.length) continue;
      const [x0, y0, x1, y1] = (ART.parts && ART.parts[m.name] ? ART.parts[m.name].bbox : (ART.images[m.image] || {}).bbox) || [0, 0, 1, 1];
      const nx = m.rest.findIndex((v, k) => k > 0 && v.y !== m.rest[0].y) - 1, ny = m.n / (nx + 1) - 1;   // the mesh's grid (rows of nx + 1)
      const bind = [];
      for (const [px, py] of pts) {
        const fx = clamp((px - x0) / (x1 - x0) * nx, 0, nx - 1e-6), fy = clamp((py - y0) / (y1 - y0) * ny, 0, ny - 1e-6);
        const i = Math.floor(fx), j = Math.floor(fy), u = fx - i, v = fy - j;
        const a = j * (nx + 1) + i, b = a + 1, c = a + nx + 1, d = c + 1;
        bind.push(u + v <= 1 ? [a, 1 - u - v, b, u, c, v] : [d, u + v - 1, c, 1 - u, b, 1 - v]);
      }
      meshBind[m.name] = bind;
    }
    const hasMasks = Object.keys(meshBind).length > 0;
    function skinned(J) {
      const Jc = Object.assign({}, J);
      K.scarf(Jc, Jc.chestF || K.fk(full({})).chestF, 0, false, { tail: { x: 0, v: 0 }, lastChest: null, chestVel: { x: 0, y: 0 }, chestAcc: { x: 0, y: 0 } }, 0);
      rig.pose(Jc);
      const out = {};
      for (const m of rig.meshes) {
        const bind = meshBind[m.name]; if (!bind) continue;
        const q = m.pos, pts = new Array(bind.length);
        for (let k = 0; k < bind.length; k++) { const [a, wa, b, wb, c, wc] = bind[k]; pts[k] = { x: q[2 * a] * wa + q[2 * b] * wb + q[2 * c] * wc, y: q[2 * a + 1] * wa + q[2 * b + 1] * wb + q[2 * c + 1] * wc }; }
        out[m.name] = pts;
      }
      return out;
    }

    // ---------- Frames, places, the centre of mass ----------
    const boneFrame = (name, J) => K.boneFrame(name, J);
    const UPRIGHT = { pelvis: 1, chest: 1, neck: 1, head: 1 };
    // A place's target for hand i: the world point the hand's end goes to and the hand's world direction (from straight down)
    function placeTarget(J, i, spec) {
      const p = PLACES[spec.on];
      let space = p.space;
      if (space === 'thigh' || space === 'shin') space += /[01]$/.test(spec.on) ? spec.on.slice(-1) : (spec.side !== undefined ? SIDES[spec.side] : i);
      if (space === 'hand0' || space === 'hand1') {
        // Along the other hand, from its wrist towards its tip (y as a share of the drawn hand's length)
        const j = +space[4], A = J.arm[j], d = norm(sub(A.hand, A.wrist)), at = add(A.wrist, add(mul(d, HAND_TIP[j] * (p.y + (spec.dy || 0))), mul({ x: -d.y, y: d.x }, spec.dx || 0)));
        return { at, dir: angDownV(d) + (spec.dir !== undefined ? spec.dir : p.dir), fold: spec.fold || p.fold, space };
      }
      const F = boneFrame(space, J);
      const base = p.head ? HEAD[p.head] : { x: 0, y: 0 };
      const x = base.x + p.x + (spec.dx || 0), y = base.y + p.y + (spec.dy || 0);
      const at = add(F.o, add(mul(F.f, x), mul(F.u, y)));
      const axis = UPRIGHT[space] ? mul(F.u, -1) : F.u;
      return { at, dir: angDownV(axis) + (spec.dir !== undefined ? spec.dir : p.dir), fold: spec.fold || p.fold, space };
    }
    function com(J) {
      const pts = [];
      const seg = (m, a, b, f) => pts.push({ m, p: add(a, mul(sub(b, a), f)) });
      pts.push({ m: MASS.head, p: headPt(J, 'center') });
      seg(MASS.chest, J.spineMid, J.neck, 0.5); seg(MASS.pelvis, J.hip, J.spineMid, 0.45);
      for (const i of [0, 1]) {
        const A = J.arm[i], L = J.leg[i], s = sole(J, i);
        seg(MASS.uarm, A.shoulder, A.elbow, 0.44); seg(MASS.farm, A.elbow, A.wrist, 0.43); seg(MASS.hand, A.wrist, handTip(J, i), 0.45);
        seg(MASS.thigh, J.hip, L.knee, 0.43); seg(MASS.shin, L.knee, L.ankle, 0.43); seg(MASS.foot, s.heel, s.ball, 0.5);
      }
      let M = 0, x = 0, y = 0;
      for (const q of pts) { M += q.m; x += q.m * q.p.x; y += q.m * q.p.y; }
      return { x: x / M, y: y / M };
    }
    // What the figure stands, sits, kneels or lies on: x ranges on the support (ground or seat), from the joints
    function supports(J, ctx) {
      const out = [], g = x => rig.groundY(x), tol = 0.045;
      for (const i of [0, 1]) {
        const s = sole(J, i), pts = [s.heel, s.ball, s.toe], low = Math.min(...pts.map(p => p.y - g(p.x)));
        if (low < tol) { const on = pts.filter(p => p.y - g(p.x) < low + tol); out.push({ what: `${SIDE_NAMES[i]} foot`, x0: Math.min(...on.map(p => p.x)), x1: Math.max(...on.map(p => p.x)) }); }
        const k = J.leg[i].knee;
        if (k.y - GEOM.kneeR - g(k.x) < tol) out.push({ what: `${SIDE_NAMES[i]} knee`, x0: k.x - 0.08, x1: k.x + 0.08 });
      }
      const seat = ctx && ctx.seat;
      if (seat && Math.abs(J.hip.y - GEOM.butt - (g(seat.x) + seat.height)) < 0.06) out.push({ what: 'seat', x0: Math.max(seat.x - seat.depth, J.hip.x - 0.32), x1: Math.min(seat.x, J.hip.x + 0.2) });
      else if (J.hip.y - GEOM.butt - g(J.hip.x) < 0.06 && !(ctx && ctx.lying)) out.push({ what: 'buttocks', x0: J.hip.x - 0.32, x1: J.hip.x + 0.2 });
      for (const i of [0, 1]) {
        const t = handTip(J, i), w = J.arm[i].wrist;
        const onSeat = seat && t.x <= seat.x + 0.02 && t.x >= seat.x - seat.depth && Math.abs(Math.min(t.y, w.y) - (g(seat.x) + seat.height)) < 0.08;
        if (Math.min(t.y - g(t.x), w.y - g(w.x)) < 0.08 || onSeat) out.push({ what: `${SIDE_NAMES[i]} hand`, x0: Math.min(t.x, w.x) - 0.04, x1: Math.max(t.x, w.x) + 0.04 });
      }
      if (ctx && ctx.lying) out.push({ what: 'body', x0: Math.min(J.hip.x, J.neck.x, J.head.x) - 0.3, x1: Math.max(J.hip.x, J.neck.x, J.head.x) + 0.3 });
      return out;
    }

    // ---------- Recipes ----------
    function resolveRecipe(recipe, lib, seen) {
      if (!recipe.from) return clone(recipe);
      seen = seen || new Set();
      if (seen.has(recipe.from)) throw new Error(`recipe ${recipe.name || '?'}: "from" loops through ${recipe.from}`);
      seen.add(recipe.from);
      const parent = lib && lib[recipe.from];
      if (!parent) throw new Error(`recipe ${recipe.name || '?'}: from "${recipe.from}", which is not in the catalogue`);
      const base = resolveRecipe(parent, lib, seen);
      for (const k of ['name', 'title', 'note', 'tags', 'family', 'source', 'from']) delete base[k];
      const own = clone(recipe); delete own.from;
      return merge(base, own);
    }
    const baseOf = r => {
      const b = r.base === undefined ? 'stand' : r.base;
      if (typeof b === 'string') return { type: b };
      if (!b.type) throw new Error(`recipe ${r.name || '?'}: base needs a type (${BASES.join(', ')})`);
      return b;
    };
    // The spine's bend (degrees, + forward) split between the pelvis and the chest: round 0 hinges at the hips, 1 rounds the back
    function spineOf(r, extra) {
      let s = r.spine;
      if ((s === undefined || s === null) && !extra) return null;
      if (s === undefined || s === null) s = 0;
      if (typeof s === 'number') s = { bend: s };
      if (typeof s === 'string') s = { straight: { bend: 0 }, stoop: { bend: 18, round: 0.8 }, slump: { bend: 12, round: 0.9 }, lean_back: { bend: -10, round: 0.6 },
        arch: { bend: -14, round: 0.8 }, hinge: { bend: 45, round: 0.15 } }[s] || (() => { throw new Error(`spine "${s}"`); })();
      const bend = (s.bend || 0) + (extra || 0), round = s.round === undefined ? 0.5 : s.round, pShare = lerp(0.8, 0.3, round);
      return { pelvis: bend * pShare + (s.pelvis || 0), chest: bend * (1 - pShare) + (s.chest || 0) };
    }
    function headOf(r) {
      let h = r.head;
      if (h === undefined || h === null) return {};
      if (typeof h === 'number') return { pitch: h };
      if (typeof h === 'string') {
        if (h === 'tilt') return { pitch: -6, neck: 6, note: 'a side view cannot tilt the head towards a shoulder: drawn as the chin lifted, the neck forward' };
        if (h === 'down') return { pitch: 18 };
        if (h === 'up') return { pitch: -18 };
        if (LOOKS[h] !== undefined) return { look: h };
        throw new Error(`head "${h}"`);
      }
      return h;
    }
    // An arm spec: a preset name, a place name, or an object ({ pose, raise, elbow, wrist }, { on, ... }, { at: [x, y], space, ... })
    function armOf(spec, i) {
      if (spec === undefined || spec === null) return null;
      if (typeof spec === 'string') spec = PLACES[spec] || PLACES[spec.replace(/[01]$/, '')] ? { on: spec } : { pose: spec };
      if (spec.on && !PLACES[spec.on] && !PLACES[spec.on.replace(/[01]$/, '')]) throw new Error(`arm: unknown place "${spec.on}" (${Object.keys(PLACES).join(', ')})`);
      if (spec.on && !PLACES[spec.on]) spec = Object.assign({}, spec, { on: spec.on.replace(/[01]$/, ''), side: +spec.on.slice(-1) });
      if (spec.pose && !ARM_PRESETS[spec.pose]) throw new Error(`arm: unknown preset "${spec.pose}" (${Object.keys(ARM_PRESETS).join(', ')})`);
      return spec;
    }

    // Bases: each returns the starting channels, the feet's contacts (world flat-heel points with a roll; null = the leg is posed),
    // what the balance may move, and the pose library's posture
    function makeBase(r) {
      const b = baseOf(r), P = Object.assign({}, STAND), out = { P, feet: [null, null], posture: 'stand', seat: null, lying: 0, balance: 'hip', armFrame: 'world' };
      const front = SIDES[b.front === undefined ? 'near' : b.front];
      const fl = (x, roll) => ({ x, y: 0, roll: roll || 0 });
      switch (b.type) {
        case 'stand': {
          const stance = b.stance === undefined ? 0.3 : b.stance, toes = b.toes ? (typeof b.toes === 'number' ? b.toes : -24) : 0;
          out.feet[front] = fl(C.STAND_FEET[0] - (stance - 0.3) / 2, toes); out.feet[1 - front] = fl(C.STAND_FEET[0] - stance + (stance - 0.3) / 2, toes);
          out.hipY = b.toes ? null : STAND['hip.y'];
          out.bend = b.toes ? 8 : null;
          break;
        }
        case 'step': {
          const s = b.stride === undefined ? 0.7 : b.stride, w = b.weight === undefined ? 0.5 : b.weight;
          out.feet[front] = fl(s / 2, b.front_roll !== undefined ? b.front_roll : w < 0.25 ? 14 : 0);
          out.feet[1 - front] = fl(-s / 2, b.back_roll !== undefined ? b.back_roll : w > 0.6 ? -26 * (w - 0.6) / 0.4 - 6 : 0);
          out.weightOn = w; out.bend = b.bend === undefined ? 20 : b.bend;
          break;
        }
        case 'walk': return walkBase(b, out);
        case 'seated': {
          const seat = { x: b.x === undefined ? GEOM.seat.x : b.x, height: b.height === undefined ? GEOM.seat.height : b.height, depth: b.depth === undefined ? GEOM.seat.depth : b.depth };
          out.seat = seat; out.posture = 'seated'; out.balance = null;
          P['hip.x'] = seat.x - GEOM.seatIn + (b.forward || 0); P['hip.y'] = seat.height + GEOM.butt;
          const FEET = { under: [-14, -26], rest: [-4, -22], forward: [20, 10], out: [58, 48], tucked: [-30, -36], apart: [14, -24] };
          const shin = b.shins || FEET[b.feet || 'rest'] || (() => { throw new Error(`seated feet "${b.feet}"`); })();
          const roll = b.feet === 'out' ? [44, 40] : [0, 0];
          for (const i of [0, 1]) out.feet[i] = footForShin(P, shin[i], roll[i], i, b.roll && b.roll[i]);
          break;
        }
        case 'ground': {
          out.posture = 'ground'; out.balance = null;
          P['hip.x'] = 0; P['hip.y'] = GEOM.butt;
          const LEGS = { knees_up: [28, 20], hug: [12, 6], out: [80, 76], one_up: [20, 74], loose: [40, 58] };
          const shin = b.shins || LEGS[b.legs || 'knees_up'] || (() => { throw new Error(`ground legs "${b.legs}"`); })();
          for (const i of [0, 1]) out.feet[i] = footForShin(P, shin[i], shin[i] > 50 ? 62 : 0, i);
          break;
        }
        case 'crouch': case 'squat': {
          const deep = b.type === 'squat', depth = b.depth === undefined ? (deep ? 0.8 : 0.45) : b.depth;
          const roll = b.heels === 'down' || (deep && b.heels !== 'up') ? 0 : -32;
          out.feet[front] = fl(0.06, roll); out.feet[1 - front] = fl(b.stance !== undefined ? 0.06 - b.stance : -0.16, roll);
          out.hipY = lerp(1.75, 0.78, depth); out.posture = depth > 0.55 ? 'crouch' : 'stand';
          if (b.posture) out.posture = b.posture;
          break;
        }
        case 'kneel': case 'kneel_both': {
          // The kneeling knee on the ground at x 0; the hip on a circle around it (thigh angle `lean`: + the hip back of the knee)
          const both = b.type === 'kneel_both', kn = both ? null : SIDES[b.knee === undefined ? 'far' : b.knee];
          out.posture = 'ground'; out.kneel = { both, knee: kn, sit: !!b.sit, lean: b.lean === undefined ? (b.sit ? 78 : 8) : b.lean, toes: b.toes !== 'flat' };
          out.balance = null;
          if (!both) out.feet[1 - kn] = { forwardOfHip: b.step === undefined ? 0.62 : b.step, roll: 0 };
          break;
        }
        case 'lie': {
          const on = b.on || 'back';
          if (on === 'side') throw new Error('lie on the side: a side view of the art cannot show it (POSES.md, "Coverage"); use on: back or front');
          out.lying = on === 'back' ? -1 : 1; out.posture = 'ground'; out.balance = null; out.armFrame = 'body';
          P['hip.x'] = 0; P['hip.y'] = on === 'back' ? GEOM.back : GEOM.front;
          P['pelvis.rot'] = out.lying * 88; P['chest.rot'] = 0; P['neck.rot'] = 0; P['head.rot'] = on === 'back' ? -6 : 0;
          const knees = b.knees || 0;   // knee bend: lying on the back, the knees up; on the front, the feet up behind
          for (const i of [0, 1]) {
            const k = (Array.isArray(knees) ? knees[i] : knees) + (i ? 4 : 0);
            if (on === 'back') { P[`thigh${i}.rot`] = 88 + k * 0.55 + (i ? -3 : 0); P[`shin${i}.rot`] = k; P[`foot${i}.rot`] = -10 + k * 0.25; }
            else { P[`thigh${i}.rot`] = -88 + (i ? 3 : 0); P[`shin${i}.rot`] = k; P[`foot${i}.rot`] = -40; }
          }
          break;
        }
        case 'pose': {
          // A captured or fitted pose (channels), or another pose of the catalogue (compiled first)
          const src = b.P || (b.pose && r.__lib && r.__lib.poses && r.__lib.poses[b.pose]);
          if (!src) throw new Error(`base pose: needs P, or a pose of the catalogue (${b.pose})`);
          Object.assign(P, src);
          out.posture = b.posture || r.posture || 'stand'; out.balance = null; out.captured = true;
          if (b.seat) out.seat = Object.assign({}, GEOM.seat, b.seat);
          else if (out.posture === 'seated') out.seat = Object.assign({}, GEOM.seat);
          out.lying = b.lying || 0;
          break;
        }
        default: throw new Error(`base "${b.type}" (${BASES.join(', ')})`);
      }
      return out;
    }
    // Seated and on the ground: the foot's contact for a shin angle (world, from straight down, + the foot ahead of the knee), with
    // the hip where it is, the foot flat (roll 0) or on its heel (roll > 0)
    function footForShin(P, shin, roll, i) {
      const a = K.footFromContact({ x: 0, y: 0, roll }, 0).ankle;
      const hip = { x: P['hip.x'], y: P['hip.y'] };
      const c = clamp((hip.y - a.y - C.SHIN * Math.cos(shin * D2R)) / C.THIGH, -1, 1);
      const th = Math.acos(c) / D2R;
      const ankleX = hip.x + C.THIGH * Math.sin(th * D2R) + C.SHIN * Math.sin(shin * D2R);
      return { x: ankleX - a.x, y: 0, roll };
    }
    // The chosen walk's key poses, sampled from the procedural walk (variant as WALKS.chosen, the young body, Steady)
    const walkCache = {};
    function walkRun(slope) {
      if (walkCache[slope]) return walkCache[slope];
      const rw = R.createRig(ART, WALKS, { posture: 'walking', walk: o.walk, body: o.body, spirit: 1, breath: false, secondary: true, arms: 'v2' });
      rw.setSlope(slope);   // (also level: createRig starts on its 5° slope)
      const T = rw.gaitInfo().T, n = Math.ceil(3 * T * 240);
      rw.reset(); rw.step(n, 3 * T / n);
      const frames = [], m = Math.round(T * 240);
      for (let k = 0; k <= m; k++) { const J = rw.step(1, T / m); frames.push({ phase: J.phase, J: JSON.parse(JSON.stringify(J)), hipX: rw.getGait().hipX }); }
      // The animator's four keys of a step: contact (the near heel strikes, phase 0), passing (the far foot passes the near one), and
      // down and up halfway between them and the next contact (this walk's hip is lowest at the contact itself, as in real gait)
      const by = (fn, list) => list.reduce((a, f) => fn(f) < fn(a) ? f : a, list[0]);
      const at = ph => by(f => Math.abs(f.phase - ph), frames);
      const contact = by(f => Math.min(f.phase, 1 - f.phase), frames);
      const passing = by(f => Math.abs(f.J.leg[1].ankle.x - f.J.leg[0].ankle.x), frames.filter(f => f.phase > 0.12 && f.phase < 0.42));
      walkCache[slope] = { frames, keys: { contact, down: at(passing.phase / 2), passing, up: at((passing.phase + 0.5) / 2) } };
      return walkCache[slope];
    }
    function walkBase(b, out) {
      const run = walkRun(b.slope || 0);
      let f = typeof b.phase === 'number' ? run.frames.reduce((a, q) => Math.abs(q.phase - b.phase) < Math.abs(a.phase - b.phase) ? q : a, run.frames[0]) : run.keys[b.phase || 'contact'];
      if (!f) throw new Error(`walk phase "${b.phase}" (contact, down, passing, up, or 0..1)`);
      const D = K.decompose(f.J, f.hipX);
      Object.assign(out.P, D, { 'root.x': 0 });
      out.walk = { phase: f.phase, slope: b.slope || 0 }; out.balance = null; out.captured = false; out.keepLegs = true; out.slope = b.slope || 0;
      return out;
    }

    // ---------- Compile ----------
    // lib: { recipes: { name: recipe }, poses: { name: P } } for `from` and base `pose`
    function compile(recipe, lib) {
      const r = resolveRecipe(recipe, lib && lib.recipes);
      r.__lib = lib;
      const errors = [], warnings = [];
      const slope = (isObj(r.base) && r.base.slope) || r.slope || 0;
      rig.setSlope(slope);
      try {
        // Reaching down: a hand target on the ground, the seat, the feet or the legs that the arm cannot reach bends the spine further
        // (in the recipe's split, within the spine's limits) until it can, unless the recipe says lean: false
        let S = solve(r, 0);
        const leanable = S.misses.filter(m => m.lean);
        if (leanable.length && r.lean !== false && !S.B.captured && !S.B.lying && !S.B.keepLegs) {
          let extra = 0, best = S;
          for (let k = 0; k < 14; k++) {
            const worst = Math.max(...S.misses.filter(m => m.lean).map(m => m.miss), 0);
            if (!worst) break;
            extra += clamp(worst * 55, 2, 14);
            const T = solve(r, extra);
            if (T.atLimit && T.misses.length >= S.misses.length) break;
            S = T;
            if (S.misses.reduce((s, m) => s + m.miss, 0) < best.misses.reduce((s, m) => s + m.miss, 0)) best = S;
          }
          S = best;
          if (S.extra) S.notes.push(`bent ${S.extra.toFixed(0)}° further at the spine to reach`);
        }
        const { B, J, notes } = S;
        // A miss is an error past 0.12 units (29 px), else a warning; a far hand that ends hidden behind the body only a note (the far
        // arm is drawn foreshortened, shorter than the near one, until the step 2 parts)
        const hid = hasMasks ? hiddenShare(skinned(J), 'hand_far', r.order) : 0;
        for (const m of S.misses) {
          const msg = `unreachable: the ${m.arm} hand misses ${m.target} by ${m.px} px (${m.miss} units)`;
          if (m.i === 1 && hid > 0.85) notes.push(`${msg}; hidden behind the body (${Math.round(hid * 100)} %)`);
          else (m.miss > 0.12 ? errors : warnings).push(msg);
        }
        const Pout = channelsOf(J);
        let order = r.order || null;
        if (!order && !B.captured && !B.lying) {
          const world = ((Pout['uarm0.rot'] - Pout['pelvis.rot'] - Pout['chest.rot'] + 100) % 360 + 360) % 360 - 100;
          if (world > 125) { order = 'nearArmFront'; notes.push('the near arm is raised beside the head: drawn in front of it (order nearArmFront)'); }
        }
        const res = { name: recipe.name, title: recipe.title, posture: r.posture || B.posture, P: Pout, J, seat: B.seat, slope, lying: B.lying, walk: B.walk || null,
          swaps: r.swaps || null, order, props: r.props || null, waits: r.waits || null };
        res.report = check(Pout, { seat: B.seat, lying: B.lying, order, swaps: r.swaps, posture: res.posture, allow: r.allow || [], kneel: !!B.kneel, slope,
          dynamic: !!B.walk || (r.allow || []).includes('dynamic') });
        res.report.errors.unshift(...errors); res.report.warnings.unshift(...warnings); res.report.notes.unshift(...notes);
        res.report.ok = res.report.errors.length === 0;
        return res;
      } finally { rig.setSlope(0); }
    }
    // One pass of the solver with `extra` degrees more spine bend: the base, the body in FK, then the balance loop (the hip or the
    // kneeling lean placed, the legs onto their contacts, the gaze, the hands onto their targets, the centre of mass measured)
    function solve(r, extra) {
      const notes = [], slope = rig.slopeShown();
      const B = makeBase(r), P = B.P;
      // Spine, shoulders and head on the channels (FK)
      const sp = spineOf(r, extra);
      let atLimit = false;
      if (sp && (B.lying || B.keepLegs)) { P['pelvis.rot'] += sp.pelvis; P['chest.rot'] += sp.chest; }
      else if (sp) {
        P['pelvis.rot'] = clamp(sp.pelvis, -35, 70); P['chest.rot'] = clamp(sp.chest, -30, 45);
        atLimit = P['pelvis.rot'] !== sp.pelvis || P['chest.rot'] !== sp.chest;
      }
      if (r.shoulders) {
        const s = typeof r.shoulders === 'number' ? { shrug: r.shoulders } : r.shoulders;
        for (const i of [0, 1]) { P[`shoulder${i}.y`] = (STAND[`shoulder${i}.y`] || 0) + 0.12 * (s.shrug || 0) * (i ? 0.9 : 1); P[`shoulder${i}.x`] = (STAND[`shoulder${i}.x`] || 0) + 0.04 * (s.forward || 0) * (i ? -1 : 1); }
      }
      const H = headOf(r);
      if (H.note) notes.push(H.note);
      const l2 = () => P['pelvis.rot'] + P['chest.rot'];
      if (!B.captured && !B.keepLegs || r.head !== undefined || r.spine !== undefined) {
        // The head keeps the gaze nearly level as the spine bends (follow: the share of the chest's turn it takes), then pitch
        const follow = H.follow === undefined ? (B.lying ? 1 : 0.2) : H.follow;
        const hA = (B.lying ? l2() - 3 : -3 + follow * l2()) + (H.pitch || 0), base = l2() - 3;
        const d = hA - base;
        P['neck.rot'] = 0.4 * d + (H.neck || 0); P['head.rot'] = -3 + 0.6 * d - (H.neck || 0);
      }
      // Arms in FK (arms not given hang down, except on a captured pose or a walk, which keep theirs)
      const arms = r.arms || {}, fallback = B.captured || B.keepLegs ? undefined : 'down';
      const armSpec = [0, 1].map(i => armOf(arms[SIDE_NAMES[i]] !== undefined ? arms[SIDE_NAMES[i]] : arms.both !== undefined ? arms.both : fallback, i));
      const frameBody = B.armFrame === 'body';
      for (const i of [0, 1]) {
        const a = armSpec[i];
        if (!a || a.on || a.at) continue;
        const pr = a.pose ? ARM_PRESETS[a.pose] : { raise: [4, -3], elbow: [10, 8], wrist: [6, 6] };
        const raise = a.raise !== undefined ? a.raise : pr.raise[i], elbow = a.elbow !== undefined ? a.elbow : pr.elbow[i], wrist = a.wrist !== undefined ? a.wrist : pr.wrist[i];
        P[`uarm${i}.rot`] = raise + ((a.frame || (frameBody ? 'body' : 'world')) === 'body' ? 0 : l2());
        P[`farm${i}.rot`] = elbow; P[`hand${i}.rot`] = wrist;
      }
      // Arms that go to places start from a neutral FK pose on their side of the body, so the IK starts from a sensible elbow
      for (const i of [0, 1]) if (armSpec[i] && (armSpec[i].on || armSpec[i].at) && !B.captured) { P[`uarm${i}.rot`] = l2() + (i ? -3 : 4); P[`farm${i}.rot`] = 30; }
      // Legs: explicit settings (a raised foot, a thigh posed, a foot moved, a knee bend)
      const legs = r.legs || {};
      for (const i of [0, 1]) {
        const L = legs[SIDE_NAMES[i]]; if (!L) continue;
        if (L.raise !== undefined) {   // the thigh raised forward, the foot off the ground: posed in FK
          B.feet[i] = null; P[`thigh${i}.rot`] = L.raise; P[`shin${i}.rot`] = L.bend === undefined ? Math.max(20, L.raise * 0.9) : L.bend; P[`foot${i}.rot`] = L.foot === undefined ? 4 : L.foot;
        } else if (L.thigh !== undefined) {
          B.feet[i] = null; P[`thigh${i}.rot`] = L.thigh; P[`shin${i}.rot`] = L.bend === undefined ? 20 : L.bend; P[`foot${i}.rot`] = L.foot === undefined ? 6 : L.foot;
        } else if (B.feet[i] && B.feet[i].forwardOfHip === undefined) {
          if (L.x !== undefined) B.feet[i].x = L.x;
          if (L.dx) B.feet[i].x += L.dx;
          if (L.roll !== undefined) B.feet[i].roll = L.roll;
          if (L.lift) B.feet[i].lift = L.lift;
        }
      }
      if (legs.bend !== undefined) B.bend = legs.bend;
      if (r.toes) { for (const i of [0, 1]) if (B.feet[i] && B.feet[i].forwardOfHip === undefined) B.feet[i].roll = typeof r.toes === 'number' ? r.toes : -24; B.hipY = null; if (B.bend === undefined || B.bend === null) B.bend = 8; }

      const want = r.weight === undefined ? 0 : r.weight;
      let lean = B.kneel ? B.kneel.lean : 0;
      const build = () => {
        if (B.kneel) kneelLegs(P, B, lean);
        // Legs onto their contacts; the hip's height within reach (and at the knee bend asked for)
        const sup = [0, 1].filter(i => B.feet[i]);
        if (!B.keepLegs && !B.kneel && B.balance === 'hip' && sup.length) placeHipY(P, B, sup);
        const J2 = fkOf(P);
        for (const i of sup) {
          const f = B.feet[i];
          if (f.forwardOfHip !== undefined) { const x = J2.hip.x + f.forwardOfHip; K.legTo(J2, i, K.footFromContact({ x, y: rig.groundY(x), roll: f.roll }, slope), 1, o.legSoft); continue; }
          K.legTo(J2, i, K.footFromContact({ x: f.x, y: rig.groundY(f.x) + (f.lift || 0), roll: f.roll }, slope), 1, o.legSoft);
        }
        // The gaze
        let gaze = null;
        if (H.look !== undefined) {
          const T = lookTarget(J2, H.look, armSpec, P);
          gaze = K.lookAt(P, J2.neck, T, 1);
          K.headFromChannels(J2, P);
        }
        // Hands to places and points (a hand that goes to the other hand is solved after it)
        const misses = [];
        for (const i of armSpec[0] && armSpec[0].on === 'hand_far' ? [1, 0] : [0, 1]) {
          const a = armSpec[i]; if (!a || !(a.on || a.at)) continue;
          const t = a.on ? placeTarget(J2, i, a) : pointTarget(J2, a, B);
          // A body place takes the palm (the middle of the drawn hand), a point the drawn hand's tip (the fingers touch the ground);
          // reach: 'wrist' puts the wrist there, 'tip' or 'palm' choose. The wrist goes that far back along the hand's direction.
          const dir = a.rot !== undefined ? a.rot : t.dir, by = a.reach || (a.at ? 'tip' : 'palm');
          const back = by === 'wrist' ? 0 : by === 'tip' ? HAND_TIP[i] : 0.45 * HAND_TIP[i], wristT = sub(t.at, down(dir, back));
          K.armReach(J2, i, wristT, 1, o.armSoft, { hand: false, rot: dir, fold: a.fold || t.fold });
          // The wrist stays within its range (a target out of reach can ask for a hand turned past it)
          const A = J2.arm[i], fa = angDownV(sub(A.wrist, A.elbow)), rel = wrapD(angDownV(sub(A.hand, A.wrist)) - fa);
          if (Math.abs(rel) > 80) A.hand = add(A.wrist, down(fa + clamp(rel, -80, 80), 0.2));
          const tip = add(A.wrist, mul(norm(sub(A.hand, A.wrist)), back)), miss = len(sub(tip, t.at));
          const low = t.at.y < J2.hip.y + 0.2 && (a.at ? ['ground', 'root', 'seat', 'feet'].includes(a.space || 'ground') : /^(knee|thigh|shin)/.test(a.on));
          if (miss > 0.025) misses.push({ arm: SIDE_NAMES[i], i, target: a.on || `[${a.at}]`, miss: r4(miss), px: Math.round(miss * U), lean: low && !(i === 1 && a.on) });
        }
        return { J: J2, misses, gaze };
      };
      let info;
      if (B.balance) {
        // One variable (the hip's x) moved by Newton steps with a numeric slope until the centre of mass is over its place on the support
        const setV = v => { P['hip.x'] = v; };
        const errAt = v => { setV(v); const b = build(); const s = supports(b.J, B); if (!s.length) return null; return { b, e: balanceTarget(b.J, B, want, [Math.min(...s.map(q => q.x0)), Math.max(...s.map(q => q.x1))]) - com(b.J).x }; };
        let v = P['hip.x'], cur = errAt(v);
        for (let it = 0; cur && it < 30 && Math.abs(cur.e) > 2e-4; it++) {
          const nb = errAt(v + 0.01), slopeE = nb ? (nb.e - cur.e) / 0.01 : 0;
          if (!slopeE) break;
          v = clamp(v - clamp(cur.e / slopeE, -0.3, 0.3), -1.5, 1.5);
          cur = errAt(v);
        }
        setV(v); info = build();
      } else info = build();
      // Settle a lying pose onto the ground (the lowest painted point, or the joints' contact geometry)
      if (B.lying) { settle(P, info.J, B); info = build(); }
      if (info.gaze && info.gaze.error > 6) notes.push(`the gaze stops ${info.gaze.error.toFixed(0)}° short of the target (the head's range)`);
      return { B, P, J: info.J, misses: info.misses, notes, extra, atLimit };
    }
    // The hip's height: a knee bend asked for (bisection on the front support leg), else the base's, within the legs' reach
    function placeHipY(P, B, sup) {
      const kneeOf = (Pq, i) => { const J = fkOf(Pq), f = B.feet[i]; K.legTo(J, i, K.footFromContact({ x: f.x, y: rig.groundY(f.x) + (f.lift || 0), roll: f.roll }, rig.slopeShown()), 1, o.legSoft); return K.decompose(J, 0)[`shin${i}.rot`]; };
      const reachY = () => {
        let hy = Infinity;
        for (const i of sup) { const f = B.feet[i], a = K.footFromContact({ x: f.x, y: rig.groundY(f.x) + (f.lift || 0), roll: f.roll }, rig.slopeShown()).ankle, r = C.LEG * 0.995, dx = clamp(a.x - (P['root.x'] || 0) - P['hip.x'], -r, r); hy = Math.min(hy, a.y + Math.sqrt(r * r - dx * dx)); }
        return hy - rig.groundY(0);
      };
      if (B.bend !== null && B.bend !== undefined) {
        const lead = B.weightOn !== undefined ? (B.weightOn >= 0.5 ? sup.find(i => B.feet[i].x >= Math.max(...sup.map(j => B.feet[j].x))) : sup.find(i => B.feet[i].x <= Math.min(...sup.map(j => B.feet[j].x)))) : sup[0];
        let lo = 0.6, hi = reachY();
        for (let k = 0; k < 40; k++) { const mid = (lo + hi) / 2; P['hip.y'] = mid; if (kneeOf(P, lead) > B.bend) lo = mid; else hi = mid; }
        P['hip.y'] = (lo + hi) / 2;
      } else if (B.hipY !== undefined && B.hipY !== null) P['hip.y'] = Math.min(B.hipY, reachY());
      else P['hip.y'] = Math.min(P['hip.y'], reachY());
    }
    // Where the centre of mass should be over the support: the drawn stand's place, moved by weight (-1 back, +1 forward)
    let STAND_FRAC = null;
    function balanceTarget(J, B, want, S) {
      const frac = B.weightOn !== undefined ? lerp(0.3, 0.7, B.weightOn) : clamp((STAND_FRAC === null ? 0.5 : STAND_FRAC) + 0.22 * want, 0.12, 0.88);
      return lerp(S[0], S[1], frac);
    }
    // Kneeling legs: the knee(s) on the ground at x 0, the hip around the knee by the lean, the shin back along the ground, the
    // toes tucked under
    function kneelLegs(P, B, lean) {
      const kn = B.kneel, knees = kn.both ? [0, 1] : [kn.knee];
      // Each kneeling leg: the knee on the ground, the toes tucked under (the ball on the ground, the sole steep, the toes bent flat),
      // the ankle on the shin's circle around the knee, behind it
      const pitch = -72, v = mul(rot({ x: C.BALL, y: -C.ANK }, pitch), -1);   // ball -> ankle
      const legOf = i => {
        const knee = { x: kn.both && i === 1 ? -0.06 : 0, y: GEOM.kneeR };
        const ankleY = v.y, dx = Math.sqrt(Math.max(0, C.SHIN * C.SHIN - (ankleY - knee.y) ** 2));
        const ankle = { x: knee.x - dx, y: ankleY };
        return { knee, ankle, heel: sub(ankle, rot({ x: C.HEEL, y: C.ANK }, pitch)) };
      };
      const legsK = Object.fromEntries(knees.map(i => [i, legOf(i)]));
      // Sitting back on the heels: the hip comes down to rest on them; else the lean puts the hip around the (near) kneeling knee
      const k0 = legsK[knees[0]];
      let hip;
      if (kn.sit) {
        // Sitting back towards the heels as far as the knee bends (152 of the rig's 155 degrees): the thigh at that bend from the shin
        const sh0 = angDownV(sub(k0.ankle, k0.knee)), th0 = sh0 + 152;
        hip = sub(k0.knee, down(th0, C.THIGH));
      }
      else hip = { x: k0.knee.x - Math.sin(lean * D2R), y: k0.knee.y + Math.cos(lean * D2R) };
      P['hip.x'] = hip.x; P['hip.y'] = hip.y;
      for (const i of knees) {
        const { knee, ankle } = legsK[i];
        const toKnee = sub(knee, hip), d = len(toKnee);
        // The thigh's length is fixed: when the hip sits closer to the knee than a thigh, the knee slides forward along the ground
        let k2 = add(hip, mul(toKnee, C.THIGH / (d || 1e-9)));
        if (d < C.THIGH) k2 = { x: hip.x + Math.sqrt(Math.max(0, C.THIGH ** 2 - (hip.y - knee.y) ** 2)), y: knee.y };
        const a2 = add(ankle, sub(k2, knee));
        const th = angDownV(sub(k2, hip)), sh = angDownV(sub(a2, k2));
        P[`thigh${i}.rot`] = th; P[`shin${i}.rot`] = wrapD(th - sh);
        P[`foot${i}.rot`] = wrapD(pitch - sh); P[`toe${i}.rot`] = -pitch;
      }
    }
    function pointTarget(J, a, B) {
      const [x, y] = a.at, sp = a.space || 'ground';
      let at;
      if (sp === 'ground' || sp === 'root') at = { x, y: rig.groundY(x) + y };
      else if (sp === 'seat') { const s = B.seat || GEOM.seat; at = { x: s.x + x, y: rig.groundY(s.x) + s.height + y }; }
      else if (sp === 'hip') at = { x: J.hip.x + x, y: J.hip.y + y };
      else if (sp === 'feet') { const fx = Math.max(J.leg[0].ankle.x, J.leg[1].ankle.x); at = { x: fx + x, y: rig.groundY(fx + x) + y }; }
      else if (sp === 'hand_near' || sp === 'hand_far') { const i = sp === 'hand_near' ? 0 : 1; at = add(J.arm[i].hand, { x, y }); }
      else throw new Error(`arm target space "${sp}" (ground, seat, hip, feet, hand_near, hand_far)`);
      return { at, dir: a.rot !== undefined ? a.rot : 30, fold: a.fold || 'forward' };
    }
    function lookTarget(J, look, armSpec, P) {
      void armSpec; void P;
      if (Array.isArray(look)) return { x: look[0], y: rig.groundY(look[0]) + look[1] };
      const eye = headPt(J, 'eye');
      if (typeof look === 'number') return add(eye, { x: 5 * Math.cos(look * D2R), y: 5 * Math.sin(look * D2R) });
      const v = LOOKS[look];
      if (v === 'feet') { const x = (J.leg[0].ankle.x + J.leg[1].ankle.x) / 2 + 0.3; return { x, y: rig.groundY(x) }; }
      if (v === 'hands') return mul(add(J.arm[0].hand, J.arm[1].hand), 0.5);
      if (typeof v !== 'number') throw new Error(`head look "${look}"`);
      return add(eye, { x: 5 * Math.cos(v * D2R), y: 5 * Math.sin(v * D2R) });
    }
    // Lying and sitting on the ground: move the hip so the body's lowest point touches the ground
    function settle(P, J, B) {
      let low = Infinity;
      const g = x => rig.groundY(x);
      if (hasMasks) {
        const S = skinned(J);
        for (const [name, pts] of Object.entries(S)) { if (/scarf_tail|hand|farm|uarm|shoe|shin/.test(name) && B.lying) continue; for (const p of pts) low = Math.min(low, p.y - g(p.x)); }
      } else {
        low = Math.min(J.hip.y - (B.lying ? GEOM.back : GEOM.butt), headPt(J, B.lying < 0 ? 'headBack' : 'chin').y);
      }
      if (Number.isFinite(low)) P['hip.y'] -= low;
    }

    // ---------- Checks ----------
    // Joint limits as the rig's JOINT_LIMITS, except two channels that rig.js keeps in world terms: the thighs are checked against
    // the pelvis (the hip joint), and the pelvis against the body's orientation (lying on the back or the front)
    function limitsOf(P, ctx) {
      const out = [], bodyTurn = ctx && ctx.lying ? ctx.lying * 88 : 0;
      for (const [c, [lo, hi]] of Object.entries(LIMITS)) {
        let v = /^uarm/.test(c) ? ((P[c] + 100) % 360 + 360) % 360 - 100 : P[c], what = c;
        if (/^thigh[01]\.rot$/.test(c)) { v = P[c] + P['pelvis.rot']; what = `${c} + pelvis.rot (the hip)`; }
        if (c === 'pelvis.rot') v = P[c] - bodyTurn;
        const hiX = /^thigh/.test(c) ? 160 : hi, loX = /^thigh/.test(c) ? -40 : lo;
        if (v < loX - 0.5 || v > hiX + 0.5) out.push({ channel: c, value: r4(P[c]), checked: r4(v), what, range: [loX, hiX] });
      }
      return out;
    }
    // The rig's own limits as tools/clip_check.js lints them in a clip that uses the pose (a thigh against the pelvis: K.jointAngle)
    function rigLimits(P) {
      const out = [];
      for (const [c, [lo, hi]] of Object.entries(LIMITS)) {
        const v = K.jointAngle ? K.jointAngle(P, c) : P[c];
        if (v < lo - 0.5 || v > hi + 0.5) out.push(`${c} ${r4(v)} outside [${lo}, ${hi}]`);
      }
      return out;
    }
    function check(Pin, ctx) {
      ctx = ctx || {};
      const P = full(Pin), J = K.fk(P), errors = [], warnings = [], notes = [];
      if (ctx.slope) rig.setSlope(ctx.slope);
      try {
        const g = x => rig.groundY(x);
        // Limits
        for (const l of limitsOf(P, ctx)) {
          // An elbow out to the side with the hand at the head projects as a forearm folded back past the limit (the scratch, the
          // shading hand): allowed there, with a note
          const i = /^farm([01])/.exec(l.channel);
          if (i && l.checked < -50 && l.checked > -135 && len(sub(handTip(J, +i[1]), headPt(J, 'center'))) < 0.75) { notes.push(`${l.channel} ${l.checked.toFixed(0)}°: the elbow raised out to the side, drawn folded back (hand at the head)`); continue; }
          errors.push(`joint limit: ${l.what} = ${l.checked.toFixed(1)} outside [${l.range.join(', ')}]`);
        }
        const lint = rigLimits(P);
        if (lint.length) notes.push(`rig.js lint limits (world-frame thigh and pelvis): ${lint.join('; ')}`);
        // Overhead arms that read as broken (Roger, 30 October 2026): an extended arm more than ~15° past vertical with the wrist bent back
        const l2 = P['pelvis.rot'] + P['chest.rot'];
        for (const i of [0, 1]) {
          const world = ((P[`uarm${i}.rot`] - l2 + 100) % 360 + 360) % 360 - 100, past = world - 180, farm = P[`farm${i}.rot`], hand = P[`hand${i}.rot`];
          const extended = Math.abs(farm) < 50, lyingArm = !!ctx.lying;
          if (!lyingArm && extended && past > 15 && hand < -8) errors.push(`${SIDE_NAMES[i]} arm ${past.toFixed(0)}° past vertical with the wrist bent back ${(-hand).toFixed(0)}°: reads as a broken arm`);
          else if (!lyingArm && extended && past > 25) warnings.push(`${SIDE_NAMES[i]} arm ${past.toFixed(0)}° past vertical overhead: strained`);
          // A raised near arm folded back at the elbow reads as a reversed joint from the side, even with the hand at the head
          // (Roger, 31 October 2026: "这个挠头还是反关节不合理"); the far arm is drawn behind the head, so it is left to the rule below
          if (i === 0 && !lyingArm && farm < -30 && world > 90) errors.push(`near arm raised (${world.toFixed(0)}° from hanging) with the elbow bent back ${(-farm).toFixed(0)}°: from the side it reads as a reversed joint; bend the elbow forward, or use the far hand`);
          else if (farm < -30) {
            const nearHead = len(sub(handTip(J, i), headPt(J, 'center'))) < 0.75;
            if (!nearHead && !(ctx.allow || []).includes('elbow_back')) warnings.push(`${SIDE_NAMES[i]} elbow bends backwards (farm ${farm.toFixed(0)}°): it reads as an elbow out to the side only with the hand at the head`);
          }
        }
        // Balance
        const sup = supports(J, ctx), cm = com(J);
        let balance = null;
        if (sup.length) {
          const x0 = Math.min(...sup.map(s => s.x0)), x1 = Math.max(...sup.map(s => s.x1)), margin = Math.min(cm.x - x0, x1 - cm.x);
          balance = { com: { x: r4(cm.x), y: r4(cm.y) }, support: [r4(x0), r4(x1)], margin: r4(margin), on: sup.map(s => s.what) };
          // (a moment of a motion, such as a walk's key poses, is out of balance by nature: the next step catches it)
          if (margin < -0.02) (ctx.dynamic ? notes : errors).push(`${ctx.dynamic ? 'a moment of motion, ' : ''}out of balance: the centre of mass is ${Math.round(-margin * U)} px outside the support (${sup.map(s => s.what).join(', ')})`);
          else if (margin < 0.02 && !ctx.lying && !ctx.dynamic) warnings.push(`balance on the edge: the centre of mass ${Math.round(margin * U)} px inside the support`);
        } else errors.push('no support: nothing touches the ground or the seat');
        // Ground and seat
        const contact = { lowest: null, seat: null };
        if (hasMasks) {
          const S = skinned(J);
          for (const [k, v] of Object.entries(ctx.swaps || {})) if (v === 'none') delete S[k];
          let low = Infinity, lowPart = null;
          for (const [name, pts] of Object.entries(S)) for (const p of pts) { const d = p.y - g(p.x); if (d < low) { low = d; lowPart = name; } }
          contact.lowest = { part: lowPart, px: Math.round(low * U) };
          // (the drawn stand's shoe already reaches 7 px under the contact line: its outline)
          if (low < -0.075) errors.push(`below the ground: the ${lowPart} by ${Math.round(-low * U)} px`);
          else if (low < -0.045) warnings.push(`the ${lowPart} sinks ${Math.round(-low * U)} px into the ground`);
          if (ctx.seat) {
            const top = g(ctx.seat.x) + ctx.seat.height;
            let lowSeat = Infinity;
            for (const name of ['torso', 'pelvis', 'thigh_near', 'thigh_far']) for (const p of (S[name] || [])) if (p.x <= ctx.seat.x && p.x >= ctx.seat.x - ctx.seat.depth) lowSeat = Math.min(lowSeat, p.y - top);
            contact.seat = Number.isFinite(lowSeat) ? Math.round(lowSeat * U) : null;
            if (lowSeat < -0.09) warnings.push(`the body sinks ${Math.round(-lowSeat * U)} px into the seat`);
            if (lowSeat > 0.08) warnings.push(`the body floats ${Math.round(lowSeat * U)} px above the seat`);
          }
          // The near arm over the face (eyes and mouth), drawn in front of it; or the near hand vanishing behind the head
          const face = faceCover(S, ctx.order);
          contact.face = face;
          if (face && face.cover > 0.25 && face.front && !(ctx.allow || []).includes('face')) errors.push(`the near arm covers ${Math.round(face.cover * 100)} % of the eyes and mouth`);
          // (an elbow raised out to the side, drawn folded back with the hand at the head, passes behind the hair by design)
          if (face && face.hidden > 0.3 && P['farm0.rot'] > -50) warnings.push(`the near hand and forearm are ${Math.round(face.hidden * 100)} % behind the head (drawn behind it): the near arm should pass in front`);
        } else {
          for (const i of [0, 1]) for (const p of Object.values(sole(J, i))) if (p.y !== undefined && p.y - g(p.x) < -0.04) errors.push(`below the ground: the ${SIDE_NAMES[i]} foot`);
          for (const i of [0, 1]) { const k = J.leg[i].knee; if (k.y - GEOM.kneeR - g(k.x) < -0.04) errors.push(`below the ground: the ${SIDE_NAMES[i]} knee`); }
          if (J.hip.y - GEOM.butt - g(J.hip.x) < -0.06 && !ctx.lying) errors.push('below the ground: the hips');
        }
        return { ok: errors.length === 0, errors, warnings, notes, balance, contact, limits: limitsOf(P, ctx), rigLint: lint };
      } finally { if (ctx.slope) rig.setSlope(0); }
    }
    // The share of a part's painted points covered by parts drawn after it (in the base order, or the pose's arrangement)
    function hiddenShare(S, part, order) {
      const pts = S[part]; if (!pts || !pts.length) return 0;
      const names = rig.meshes.map(m => m.name), ord = order ? R.orderParts(names, typeof order === 'string' ? R.CLIP_ORDERS_V2[order] : order) : names;
      const after = ord.slice(ord.indexOf(part) + 1), cell = 0.03, key = p => `${Math.floor(p.x / cell)},${Math.floor(p.y / cell)}`, cover = new Set();
      for (const n of after) for (const p of (S[n] || [])) cover.add(key(p));
      return pts.filter(p => cover.has(key(p))).length / pts.length;
    }
    function faceCover(S, order) {
      const feats = S.features || [].concat(S.eye || [], S.mouth || []), faceAll = S.face || [];
      if (!feats.length || !(S.hand_near || []).length) return null;
      // The near arm's parts drawn after the face (the rig's order draws the near arm behind the head; nearArmFront and
      // nearHandFront bring it, or the hand, in front)
      const names = rig.meshes.map(m => m.name), ord = order ? R.orderParts(names, typeof order === 'string' ? R.CLIP_ORDERS_V2[order] : order) : names;
      const after = n => ord.indexOf(n) > ord.indexOf('face');
      const front = ['hand_near', 'farm_near', 'uarm_near', 'shoulder_near'].filter(n => S[n] && after(n));
      const cell = 0.03, key = p => `${Math.floor(p.x / cell)},${Math.floor(p.y / cell)}`;
      const set = pts => { const s = new Set(); for (const p of pts) s.add(key(p)); return s; };
      const armSet = set([].concat(...front.map(n => S[n])));
      const cover = feats.filter(p => armSet.has(key(p))).length / feats.length;
      // The near hand and forearm drawn behind the head where they cross it
      const behind = [].concat(...['hand_near', 'farm_near'].filter(n => S[n] && !after(n)).map(n => S[n]));
      const headSet = set([].concat(faceAll, S.hair || []));
      const hidden = behind.length ? behind.filter(p => headSet.has(key(p))).length / behind.length : 0;
      return { cover: r4(cover), hidden: r4(hidden), front: front.length > 0, parts: front };
    }

    // ---------- Fitter: a pose from 2-D points on a drawing ----------
    // points: { name: [x, y] } in image px (y down), any subset of LANDMARKS (and OPTIONAL_LANDMARKS); occluded or unknown points are
    // left out. opts: { ground: image y of the ground line, posture, seat, weights: { name: w }, noise: expected error in px }
    // Returns { P, scale (px per unit), origin (image px of the rig's origin), rms (px), residuals, report }.
    const FIT_CH = ['pelvis.rot', 'chest.rot', 'neck.rot', 'head.rot', 'uarm0.rot', 'farm0.rot', 'hand0.rot', 'uarm1.rot', 'farm1.rot', 'hand1.rot',
      'thigh0.rot', 'shin0.rot', 'foot0.rot', 'thigh1.rot', 'shin1.rot', 'foot1.rot'];
    const FIT_W = { hand_near: 0.5, hand_far: 0.5, toe_near: 0.6, toe_far: 0.6, head_top: 0.8, chin: 0.8, heel_near: 0.5, heel_far: 0.5 };
    // The bones whose direction a drawing shows when both ends are marked (robust to proportions that differ from the rig's)
    const FIT_DIRS = [['hip', 'neck', 1.2], ['shoulder_near', 'elbow_near', 1], ['elbow_near', 'wrist_near', 1], ['wrist_near', 'hand_near', 0.5],
      ['shoulder_far', 'elbow_far', 1], ['elbow_far', 'wrist_far', 1], ['wrist_far', 'hand_far', 0.5], ['hip', 'knee_near', 1], ['knee_near', 'ankle_near', 1],
      ['ankle_near', 'toe_near', 0.6], ['hip', 'knee_far', 1], ['knee_far', 'ankle_far', 1], ['ankle_far', 'toe_far', 0.6], ['chin', 'head_top', 0.8],
      ['hip', 'waist', 1], ['waist', 'neck', 1]];
    function fit(pointsIn, fo) {
      fo = fo || {};
      const pts = {};
      for (const [k, v] of Object.entries(pointsIn || {})) {
        if (!v) continue;
        const name = k === 'hip_near' || k === 'hip_far' ? 'hip' : k;
        if (!LANDMARKS.includes(name) && !OPTIONAL_LANDMARKS.includes(name)) throw new Error(`fit: unknown landmark "${k}" (${LANDMARKS.join(', ')}; optional ${OPTIONAL_LANDMARKS.join(', ')})`);
        const p = Array.isArray(v) ? { x: v[0], y: v[1] } : { x: v.x, y: v.y };
        pts[name] = pts[name] ? { x: (pts[name].x + p.x) / 2, y: (pts[name].y + p.y) / 2 } : p;
      }
      const names = Object.keys(pts);
      if (!pts.hip || names.length < 4) throw new Error('fit: needs the hip and at least three other points');
      // Scale from the body's long bones as marked against the rig's, else the figure's height
      const L0 = landmarksOf(fkOf({ 'hip.x': 0, 'hip.y': 0 }));
      const pairs = [['hip', 'neck'], ['hip', 'knee_near'], ['knee_near', 'ankle_near'], ['hip', 'knee_far'], ['knee_far', 'ankle_far'], ['shoulder_near', 'elbow_near'], ['elbow_near', 'wrist_near'], ['chin', 'head_top']];
      const ratios = pairs.filter(([a, b]) => pts[a] && pts[b]).map(([a, b]) => len(sub(pts[a], pts[b])) / len(sub(L0[a], L0[b])));
      const ys = names.map(n => pts[n].y);
      let s0 = ratios.length ? ratios.sort((a, b) => a - b)[ratios.length >> 1] : (Math.max(...ys) - Math.min(...ys)) / C.FIG_H;
      const sigma = fo.noise || Math.max(1.5, 0.006 * s0 * C.FIG_H);
      // Parameters: scale, the image position of the hip (the rig's hip at the origin during the fit), the channels
      const n = 3 + FIT_CH.length, lo = new Array(n), hi = new Array(n);
      lo[0] = s0 * 0.5; hi[0] = s0 * 2; lo[1] = lo[2] = -1e9; hi[1] = hi[2] = 1e9;
      // (bounds: the joint limits, widened where the rig's limits are in world terms (thighs, pelvis) or where a drawing's 2-D
      // projection goes past them (an elbow raised out to the side reads as a forearm folded back); the upper arms in [-100, 260))
      const WIDE = { 'pelvis.rot': [-100, 100], 'thigh0.rot': [-100, 190], 'thigh1.rot': [-100, 190], 'farm0.rot': [-135, 160], 'farm1.rot': [-135, 160], 'uarm0.rot': [-100, 260], 'uarm1.rot': [-100, 260] };
      FIT_CH.forEach((c, k) => { const [a, b] = WIDE[c] || LIMITS[c]; lo[3 + k] = a; hi[3 + k] = b; });
      const toP = th => { const P = { 'hip.x': 0, 'hip.y': 0 }; FIT_CH.forEach((c, k) => { P[c] = th[3 + k]; }); return P; };
      const img = (th, p) => ({ x: th[1] + th[0] * p.x, y: th[2] - th[0] * p.y });
      const dirW = Object.fromEntries(FIT_DIRS.map(([a, b, w]) => [`${a}>${b}`, w]));
      // Priors: what a drawing cannot show (the split of the lean between the pelvis and the chest, of the head's turn between the
      // neck and the head) and channels with no marked points (the stand's)
      const seen = c => {
        const need = { 'pelvis.rot': ['neck', 'waist'], 'chest.rot': ['neck'], 'neck.rot': ['head_top', 'chin'], 'head.rot': ['head_top', 'chin'],
          'uarm0.rot': ['elbow_near', 'wrist_near'], 'farm0.rot': ['wrist_near'], 'hand0.rot': ['hand_near'], 'uarm1.rot': ['elbow_far', 'wrist_far'],
          'farm1.rot': ['wrist_far'], 'hand1.rot': ['hand_far'], 'thigh0.rot': ['knee_near', 'ankle_near'], 'shin0.rot': ['ankle_near'], 'foot0.rot': ['toe_near', 'heel_near'],
          'thigh1.rot': ['knee_far', 'ankle_far'], 'shin1.rot': ['ankle_far'], 'foot1.rot': ['toe_far', 'heel_far'] }[c];
        return need.some(k => pts[k]);
      };
      const residuals = th => {
        const P = toP(th), J = K.fk(full(P)), M = landmarksOf(J), res = [];
        for (const k of names) { const m = img(th, M[k]), w = (fo.weights && fo.weights[k]) || FIT_W[k] || 1; res.push(w * (m.x - pts[k].x) / sigma, w * (m.y - pts[k].y) / sigma); }
        for (const [a, b] of FIT_DIRS) if (pts[a] && pts[b] && M[a] && M[b]) {
          const dm = sub(img(th, M[b]), img(th, M[a])), dd = sub(pts[b], pts[a]);
          if (len(dd) < 3) continue;
          res.push(dirW[`${a}>${b}`] * wrapD(Math.atan2(dm.y, dm.x) / D2R - Math.atan2(dd.y, dd.x) / D2R) / 4);
        }
        // The lean split, the head's split, and unseen channels towards the stand
        res.push((P['chest.rot'] - 0.45 * P['pelvis.rot']) / (pts.waist ? 40 : 12));
        res.push((P['neck.rot'] - 0.67 * (P['head.rot'] + 3)) / 10);
        FIT_CH.forEach(c => { if (!seen(c)) res.push((P[c] - (c.startsWith('uarm') || c.startsWith('thigh') ? STAND[c] + (c.startsWith('uarm') ? P['pelvis.rot'] + P['chest.rot'] : 0) : STAND[c])) / 15); else res.push((P[c] - STAND[c]) / 400); });
        return res;
      };
      // Start: angles measured straight off the drawing where both ends of a bone are marked
      const th0 = new Array(n).fill(0);
      th0[0] = s0; th0[1] = pts.hip.x; th0[2] = pts.hip.y;
      FIT_CH.forEach((c, k) => { th0[3 + k] = STAND[c]; });
      const wAng = (a, b) => { const d = sub(pts[b], pts[a]); return angDownV({ x: d.x, y: -d.y }); };
      const set = (c, v) => { th0[3 + FIT_CH.indexOf(c)] = v; };
      if (pts.neck) { const t = angUpV({ x: pts.neck.x - pts.hip.x, y: pts.hip.y - pts.neck.y }); set('pelvis.rot', t * 0.7); set('chest.rot', t * 0.3); }
      const lean2 = th0[3] + th0[4];
      for (const i of [0, 1]) {
        const s = SIDE_NAMES[i];
        if (pts[`shoulder_${s}`] && pts[`elbow_${s}`]) set(`uarm${i}.rot`, armRange(wAng(`shoulder_${s}`, `elbow_${s}`) + lean2));
        else if (pts[`shoulder_${s}`] && pts[`wrist_${s}`]) set(`uarm${i}.rot`, armRange(wAng(`shoulder_${s}`, `wrist_${s}`) + lean2));
        // a shoulder the drawing hides (the far one behind the scarf or the head): the neck stands in for it, so an arm raised overhead
        // starts overhead rather than from the stand's hanging arm, which the limits would hold below the horizontal
        else if (pts.neck && pts[`elbow_${s}`]) set(`uarm${i}.rot`, armRange(wAng('neck', `elbow_${s}`) + lean2));
        else if (pts.neck && pts[`wrist_${s}`]) set(`uarm${i}.rot`, armRange(wAng('neck', `wrist_${s}`) + lean2));
        if (pts[`elbow_${s}`] && pts[`wrist_${s}`] && pts[`shoulder_${s}`]) set(`farm${i}.rot`, wrapD(wAng(`elbow_${s}`, `wrist_${s}`) - wAng(`shoulder_${s}`, `elbow_${s}`)));
        if (pts[`knee_${s}`]) set(`thigh${i}.rot`, wAng('hip', `knee_${s}`));
        if (pts[`knee_${s}`] && pts[`ankle_${s}`]) set(`shin${i}.rot`, wrapD(wAng('hip', `knee_${s}`) - wAng(`knee_${s}`, `ankle_${s}`)));
      }
      for (let k = 3; k < n; k++) th0[k] = clamp(th0[k], lo[k], hi[k]);
      // Several starts for the elbows' sides where an elbow is not marked; Levenberg-Marquardt within the limits from each
      const starts = [th0];
      for (const i of [0, 1]) if (!pts[`elbow_${SIDE_NAMES[i]}`] && pts[`wrist_${SIDE_NAMES[i]}`]) for (const s of starts.slice()) { const t = s.slice(); t[3 + FIT_CH.indexOf(`farm${i}.rot`)] = -40; starts.push(t); const t2 = s.slice(); t2[3 + FIT_CH.indexOf(`farm${i}.rot`)] = 90; starts.push(t2); }
      let best = null;
      for (const st of starts) { const r = lm(residuals, st, lo, hi, fo.iterations || 80); if (!best || r.cost < best.cost) best = r; }
      const th = best.th, P = toP(th), J = K.fk(full(P)), M = landmarksOf(J);
      const errs = names.map(k => ({ name: k, px: r4(len(sub(img(th, M[k]), pts[k]))) }));
      const rms = Math.sqrt(errs.reduce((s, e) => s + e.px * e.px, 0) / errs.length);
      // The ground: as given, or under the lowest point the pose rests on
      let hipY;
      if (fo.ground !== undefined && fo.ground !== null) hipY = (fo.ground - th[2]) / th[0];
      else {
        const lows = [0, 1].flatMap(i => Object.values(sole(J, i)).filter(p => p && p.y !== undefined).map(p => p.y));
        lows.push(...[0, 1].map(i => J.leg[i].knee.y - GEOM.kneeR), J.hip.y - GEOM.butt);
        hipY = -Math.min(...lows);
      }
      const Pfit = Object.assign({}, STAND, P, { 'hip.x': 0, 'hip.y': hipY });
      const Jf = K.fk(full(Pfit));
      const posture = fo.posture || classify(Jf);
      const seat = posture === 'seated' ? Object.assign({}, GEOM.seat, fo.seat || {}, { x: r4(Jf.hip.x + GEOM.seatIn), height: r4(Jf.hip.y - GEOM.butt) }) : null;
      const Pout = channelsOf(Jf);
      return { P: Pout, scale: r4(th[0]), origin: { x: r4(th[1]), y: r4(th[2] + th[0] * hipY) }, rms: r4(rms), residuals: errs, posture, seat,
        report: check(Pout, { seat, posture }), iterations: best.it, sigma: r4(sigma) };
    }
    // What a fitted pose rests on: standing (hips high, feet under), seated (hips above a seat, thighs forward), crouching or on the ground
    function classify(J) {
      const hy = J.hip.y, th = Math.max(angDownV(sub(J.leg[0].knee, J.hip)), angDownV(sub(J.leg[1].knee, J.hip)));
      if (hy > 1.55) return 'stand';
      if (hy < 0.55 || Math.min(J.leg[0].knee.y, J.leg[1].knee.y) < GEOM.kneeR + 0.1) return 'ground';   // sitting on it, or kneeling
      if (th > 65 && Math.min(J.leg[0].ankle.y, J.leg[1].ankle.y) < 0.35 && hy > 0.85) return 'seated';
      return 'crouch';
    }
    // Levenberg-Marquardt with numeric derivatives, the parameters kept within [lo, hi]
    function lm(fn, th0, lo, hi, iters) {
      let th = th0.slice(), r = fn(th), cost = r.reduce((s, x) => s + x * x, 0), lam = 1e-2, it = 0;
      const n = th.length;
      for (; it < iters; it++) {
        const Jm = [];
        for (let k = 0; k < n; k++) {
          const h = k === 0 ? th[0] * 1e-4 : k < 3 ? 0.05 : 0.02, t = th.slice(); t[k] += h;
          const r2 = fn(t); Jm.push(r2.map((x, j) => (x - r[j]) / h));
        }
        const A = Array.from({ length: n }, () => new Array(n).fill(0)), g = new Array(n).fill(0);
        for (let a = 0; a < n; a++) { for (let b = a; b < n; b++) { let s = 0; for (let j = 0; j < r.length; j++) s += Jm[a][j] * Jm[b][j]; A[a][b] = A[b][a] = s; } let s = 0; for (let j = 0; j < r.length; j++) s += Jm[a][j] * r[j]; g[a] = s; }
        let improved = false;
        for (let tries = 0; tries < 8; tries++) {
          const M = A.map((row, a) => row.map((v, b) => a === b ? v * (1 + lam) + 1e-9 : v));
          const step = solveLinear(M, g.map(v => -v));
          if (!step) { lam *= 10; continue; }
          const t = th.map((v, k) => clamp(v + step[k], lo[k], hi[k]));
          const r2 = fn(t), c2 = r2.reduce((s, x) => s + x * x, 0);
          if (c2 < cost) { th = t; r = r2; const gain = cost - c2; cost = c2; lam = Math.max(1e-7, lam / 3); improved = gain > 1e-9 * (1 + cost); break; }
          lam *= 4;
        }
        if (!improved) break;
      }
      return { th, cost, it };
    }
    function solveLinear(A, b) {
      const n = b.length, M = A.map((row, i) => [...row, b[i]]);
      for (let c = 0; c < n; c++) {
        let p = c; for (let r = c + 1; r < n; r++) if (Math.abs(M[r][c]) > Math.abs(M[p][c])) p = r;
        if (Math.abs(M[p][c]) < 1e-14) return null;
        [M[c], M[p]] = [M[p], M[c]];
        for (let r = c + 1; r < n; r++) { const f = M[r][c] / M[c][c]; for (let k = c; k <= n; k++) M[r][k] -= f * M[c][k]; }
      }
      const x = new Array(n);
      for (let r = n - 1; r >= 0; r--) { let s = M[r][n]; for (let k = r + 1; k < n; k++) s -= M[r][k] * x[k]; x[r] = s / M[r][r]; }
      return x;
    }

    // The drawn stand's centre of mass, as a share of its support: the default place of the weight
    {
      const J0 = fkOf({}), S0 = supports(J0, {}), x0 = Math.min(...S0.map(s => s.x0)), x1 = Math.max(...S0.map(s => s.x1));
      STAND_FRAC = (com(J0).x - x0) / (x1 - x0);
    }

    return {
      rig, kin: K, consts: C, STAND: channelsOf(fkOf({})), compile, check, fit, landmarks: P => landmarksOf(fkOf(P)), landmarksOf, com: P => com(fkOf(P)),
      supports: (P, ctx) => supports(fkOf(P), ctx || {}), skinned: P => skinned(fkOf(P)), hasMasks, fk: fkOf, channelsOf, resolveRecipe, headPoint: (P, k) => headPt(fkOf(P), k),
      handTip: (P, i) => handTip(fkOf(P), i), standFrac: () => STAND_FRAC, walkKeys: slope => { const w = walkRun(slope || 0).keys; return Object.fromEntries(Object.entries(w).map(([k, f]) => [k, r4(f.phase)])); },
    };
  }

  // A catalogue: recipe files ({ format: longroad-pose-recipes, family, recipes: [...] }) compiled into the pose library's entries
  function compileCatalogue(pm, files, opts) {
    const o = opts || {}, recipes = {}, order = [];
    for (const f of files) for (const r of f.recipes) {
      if (recipes[r.name]) throw new Error(`recipe name "${r.name}" twice (${f.family})`);
      recipes[r.name] = Object.assign({ family: f.family }, r); order.push(r.name);
    }
    const lib = { recipes, poses: {} }, out = [], reports = {};
    for (const name of order) {
      const r = recipes[name];
      const res = r.source === 'captured' ? Object.assign(pm.compile({ name, title: r.title, base: { type: 'pose', P: r.P, posture: r.posture, seat: r.seat, lying: r.lying || 0 }, order: r.order, swaps: r.swaps, allow: r.allow }, lib), { posture: r.posture })
        : pm.compile(r, lib);
      lib.poses[name] = res.P;
      reports[name] = res.report;
      const e = { name, title: r.title, family: r.family, source: r.source || 'recipe', posture: res.posture, tags: r.tags || [], note: r.note || '' };
      if (res.seat) e.seat = { x: r4(res.seat.x), height: r4(res.seat.height), depth: r4(res.seat.depth) };
      if (res.slope) e.slope = res.slope;
      if (r.swaps) e.swaps = r.swaps;
      if (res.order) e.order = res.order;
      if (r.props) e.props = r.props;
      if (r.waits) e.waits = r.waits;
      e.P = res.P;
      out.push(e);
      if (o.onPose) o.onPose(e, res);
    }
    return { poses: out, reports, recipes };
  }

  return { createPoseMaker, compileCatalogue, merge, RECIPES_FORMAT, POSES_FORMAT, LANDMARKS_FORMAT, BASES, ARM_PRESETS, PLACES, LOOKS, LANDMARKS, OPTIONAL_LANDMARKS, GEOM, HEAD_POINTS };
});
