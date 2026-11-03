// The lab's data for the motion tools (tools/motion.js): the art, the walks, the canonical clips, the poses, the still stand's channels,
// and clip arguments resolved to clips. Pure Node, no packages.
//   const L = require('./context.js').lab();   // { ART, WALKS, clips, R, MT, ctx }
//   const L = require('./context.js').lab({ character: 'test_elder' });   // ART: that body (characters/index.json; the player
//                                                                         // retargets the clips to it); poses stay in the clips' units
//   const { clip, file } = L.resolve('sit_down');   // or a path to a clip file
'use strict';
const fs = require('fs'), path = require('path');
const ROOT = path.resolve(__dirname, '..', '..');
const REPO = path.resolve(ROOT, '..', '..');
const R = require(path.join(ROOT, 'lab', 'rig.js'));
const MT = require(path.join(ROOT, 'lab', 'motion-tune.js'));
const { loadArt } = require('../load_art.js');
const CLIPS_DIR = path.join(ROOT, 'clips');
// Files in clips/ that are not clips (lab/build.py NOT_CLIPS, plus the pose library)
const NOT_CLIPS = new Set(['clip.schema.json', 'states.json', 'poses.json']);
// The editor's starter poses (lab/editor-poses.js STARTER_POSES): a clip and a time in it
const STARTER_POSES = [
  { name: 'stand', title: '站着', clip: null, t: 0 },
  { name: 'sit', title: '坐着', clip: 'sit_idle', t: 0.4 },
  { name: 'hand_head', title: '手扶头', clip: 'scratch_head', t: 1.0 },
  { name: 'arms_up', title: '双手举起', clip: 'stretch', t: 1.4 },
];

const cached = {};
function lab(opts) {
  const character = (opts && opts.character) || null;
  if (cached[character || '']) return cached[character || ''];
  const REF = loadArt(), ART = character ? loadArt({ character }) : REF, WALKS = JSON.parse(fs.readFileSync(path.join(ROOT, 'walk-variants.json'), 'utf8'));
  const clips = {};
  for (const f of fs.readdirSync(CLIPS_DIR).sort()) {
    if (!f.endsWith('.json') || NOT_CLIPS.has(f)) continue;
    const c = JSON.parse(fs.readFileSync(path.join(CLIPS_DIR, f), 'utf8'));
    if (c.format === R.CLIP_FORMAT) clips[c.name] = c;
  }
  const player = R.createActionPlayer(REF, WALKS, { clips: {} });   // the reference body: poses in the clips' own units
  const K = player.rig.kin;
  const STILL = { format: R.CLIP_FORMAT, version: 1, name: 'stand', duration: 1 };
  // The solved pose (after IK) of a clip at a time, as channels without the root: what the editor's pose library stores
  const channelsOf = P => { const out = {}; for (const c of R.RIG_CHANNELS) if (!c.startsWith('root.')) out[c] = Math.round(P[c] * 1e4) / 1e4; return out; };
  const poseAt = (name, t) => {
    const c = name ? clips[name] : STILL;
    if (!c) throw new Error(`no clip "${name}" for a pose`);
    const o = player.evalStatic(c, t);
    return channelsOf(K.decompose(o.J, o.P['root.x']));
  };
  const stand = channelsOf(player.evalStatic(STILL, 0).P);
  const poses = {};
  for (const s of STARTER_POSES) if (!s.clip || clips[s.clip]) poses[s.name] = { title: s.title, P: poseAt(s.clip, s.t), source: s.clip ? `${s.clip}@${s.t}` : 'stand' };
  // clips/poses.json (the editor's longroad-poses format, from the pose library lane) wins over the starters of the same name
  const pf = path.join(CLIPS_DIR, 'poses.json');
  if (fs.existsSync(pf)) {
    const d = JSON.parse(fs.readFileSync(pf, 'utf8'));
    const list = Array.isArray(d.poses) ? d.poses : Object.entries(d.poses || {}).map(([name, p]) => ({ name, ...p }));
    for (const p of list) { const P = p.P || p.channels; if (p.name && P) poses[p.name] = { title: p.title || p.name, P, source: 'clips/poses.json' }; }
  }
  const ctx = { stand, poses, poseAt };
  // A clip argument: a path to a clip file, or the name of a canonical clip
  function resolve(arg) {
    if (arg && (arg.endsWith('.json') || arg.includes('/')) && fs.existsSync(arg)) {
      const clip = JSON.parse(fs.readFileSync(arg, 'utf8'));
      if (clip.format !== R.CLIP_FORMAT) throw new Error(`${arg} is not a clip (format ${clip.format})`);
      return { clip, file: path.resolve(arg), name: clip.name };
    }
    if (clips[arg]) return { clip: clips[arg], file: path.join(CLIPS_DIR, `${arg}.json`), name: arg, canonical: true };
    throw new Error(`no clip "${arg}": give a canonical clip's name (${Object.keys(clips).join(', ')}) or a path to a clip file`);
  }
  // The clips a variant plays with: the canonical ones, with the variant (and any others given) in place of the same name
  const setWith = (...extra) => { const s = { ...clips }; for (const c of extra) s[c.name] = c; return s; };
  cached[character || ''] = { ART, WALKS, clips, R, MT, ctx, resolve, setWith, poseAt, ROOT, REPO, CLIPS_DIR, character };
  return cached[character || ''];
}
module.exports = { lab, ROOT, REPO };
