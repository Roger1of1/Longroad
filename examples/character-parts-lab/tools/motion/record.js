// Plays a clip through the action player as the app does and records its frames, for the motion tools (tools/motion.js): in Node
// (stats) and inlined in the preview page (sheets, paths, the plain GIF). Pure and deterministic.
//   const rec = recordClip(R, ART, WALKS, clips, 'sit_down', { step: 8 });   // R: rig.js's exports (in a page: { createActionPlayer, parseClip })
// The clip starts from the stand (one that starts seated, after the clips that chain to it, as tools/clip_check.js lints it), with
// its stage's seat; a held loop is released after one pass. Every `step` substeps (1 = 240 Hz, 8 = 30 fps) a frame is kept:
// { T (player seconds), t (the clip's own time, or null while it is not playing), w (its weight), J, P (the final pose as channels),
// swaps, order, loco, and deform when a clip deforms her parts (format version 5) }. rec.start / rec.end: the indices of the clip's
// first and last frame; pre and post seconds of frames are kept around them (the clips before it in its chain are always kept).
'use strict';
function recordClip(R, ART, WALKS, clips, name, opts) {
  const o = Object.assign({ step: 8, slope: null, parts: 'v2', seed: 1, pre: 0, post: 0 }, opts || {});
  const parsed = {};
  for (const [k, v] of Object.entries(clips)) parsed[k] = v.layer ? v : R.parseClip(v);
  const c = parsed[name];
  if (!c) throw new Error(`no clip "${name}"`);
  // o.player: more player options (the motion tools' --player)
  const player = R.createActionPlayer(ART, WALKS, Object.assign({ slope: o.slope === null ? c.stage.slope : o.slope, clips: parsed, seed: o.seed, parts: o.parts }, o.player || {}));
  const K = player.rig.kin;
  const nextsOf = x => Array.isArray(x.exit.next) ? x.exit.next.map(n => n.name) : x.exit.next ? [x.exit.next] : [];
  let head = name;
  const chain = [name];
  for (let k = 0; k < 8 && parsed[head].entry.posture === 'seated'; k++) {
    const pred = Object.keys(parsed).find(n => nextsOf(parsed[n]).includes(head));
    if (!pred) break;
    head = pred; chain.unshift(pred);
  }
  const seatClip = chain.map(n => player.clips[n]).find(x => x.stage.seat && Object.values(x.ik).some(s => s.space === 'seat'));   // (a character's: retargeted)
  if (seatClip) player.setSeat({ ...seatClip.stage.seat });
  player.startStanding(0);
  player.play(head);
  const frames = [];
  let start = -1, end = -1, lastT = -1, ended = false, postLeft = Math.round(o.post * 240), phase = 0;
  for (let i = 0; i < 240 * 60; i++) {
    const F = player.update(1 / 240);
    for (const e of F.events) if (e.name === 'loopStart' && parsed[e.source]) player.release(parsed[e.source].layer.track);
    const inst = player.tracks()[c.layer.track].find(x => x.name === name);
    let t = null, w = 0;
    if (!ended && inst) {
      if (inst.t < lastT - 1e-9 || inst.t > c.duration + 1e-9) ended = true;   // wrapped (a loop) or past its end
      else { t = inst.t; w = inst.w; lastT = inst.t; }
    } else if (lastT >= 0 && !inst) ended = true;
    if (ended && postLeft-- <= 0) break;
    // The frame grid starts again at the clip's first substep, so its frames sit on its own time grid
    if (t !== null && start < 0) phase = 0;
    else if (++phase % o.step !== 0) continue;
    frames.push({ T: player.time, t, w, J: F.J, P: K.decompose(F.J, player.root), swaps: F.swaps, order: F.order, loco: F.loco, ...(F.deform ? { deform: F.deform } : {}) });
    if (t !== null) { if (start < 0) start = frames.length - 1; end = frames.length - 1; }
  }
  if (start < 0) throw new Error(`clip "${name}" never played`);
  // Keep `pre` seconds before the clip and what the post-roll recorded
  const keepFrom = Math.max(0, frames.findIndex(f => f.T >= frames[start].T - o.pre - 1e-9));
  return { name, chain, frames: frames.slice(keepFrom), start: start - keepFrom, end: end - keepFrom, player, clip: c, clips: parsed,
    seat: player.seat, slope: player.slope };
}
if (typeof module !== 'undefined') module.exports = { recordClip };
