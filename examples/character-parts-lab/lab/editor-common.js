// Action editor, shared pieces: names in Chinese, the body-part groups of the channels, near/far mirroring, the channel list and a
// small DOM helper. lab/build.py inlines the lab/editor-*.js files into the editor page (lab/editor.html) after lab/rig.js, in the
// order of EDITOR_MODULES; they share the page's scope. No libraries.
'use strict';

// ---------- Names, in Chinese for the people using the editor ----------
const BONE_NAMES = { root: '位置', hip: '胯', pelvis: '腰', chest: '胸', neck: '脖子', head: '头',
  shoulder0: '近肩', uarm0: '近上臂', farm0: '近前臂', hand0: '近手', shoulder1: '远肩', uarm1: '远上臂', farm1: '远前臂', hand1: '远手',
  thigh0: '近大腿', shin0: '近小腿', foot0: '近脚', toe0: '近脚尖', thigh1: '远大腿', shin1: '远小腿', foot1: '远脚', toe1: '远脚尖' };
const CH_NAMES = { rot: '转', x: '前后', y: '上下', roll: '脚掌', weight: '权重' };
// Version 3 names the feet by stance too (footFront, footBack: the foot in front and the one behind when the clip starts)
const EFF_NAMES = { hand0: '近手目标', hand1: '远手目标', foot0: '近脚钉', foot1: '远脚钉', footFront: '前脚钉', footBack: '后脚钉', hip: '坐点', look: '看向' };
const PIN_NAMES = { foot0: '近脚锁', foot1: '远脚锁', footFront: '前脚锁', footBack: '后脚锁' };
const FOOT_LABELS = { foot0: '近脚', foot1: '远脚', footFront: '前脚', footBack: '后脚' };
const SPACE_NAMES = { head: '跟着头', chest: '跟着胸', root: '跟着脚下', ground: '地面', seat: '座位', pelvis: '跟着腰', neck: '跟着脖子',
  thigh0: '跟着近大腿', thigh1: '跟着远大腿', shin0: '跟着近小腿', shin1: '跟着远小腿', uarm0: '跟着近上臂', uarm1: '跟着远上臂',
  farm0: '跟着近前臂', farm1: '跟着远前臂', hand0: '跟着近手', hand1: '跟着远手' };
const PART_NAMES = { hand_near: '近手', hand_far: '远手', features: '五官', eye_hi: '眼白', face: '脸', hair: '头发', scarf_tail: '围巾尾巴',
  scarf_collar: '围巾领子', farm_near: '近前臂', farm_far: '远前臂', uarm_near: '近上臂', uarm_far: '远上臂', torso: '身体', neck: '脖子',
  shin_near: '近小腿', shin_far: '远小腿', thigh_near: '近大腿', thigh_far: '远大腿', shoe_near: '近鞋', shoe_far: '远鞋' };
const ATT_NAMES = { none: '隐藏', eyesHalf: '半闭眼', eyesClosed: '闭眼', scratch: '挠头的手', open: '张开的手', relaxed: '放松的手', grip: '握着的手' };
const ORDER_NAMES = { nearArmFront: '近侧手臂在头前', nearHandFront: '近手在头发前' };
const EVENT_NAMES = { footPlant: '落脚', loopStart: '循环开始', canInterrupt: '可以打断', contact: '接触' };
const EASE_LABELS = { smooth: '平滑', linear: '匀速', hold: '定格', in: '缓入', out: '缓出', inOut: '缓入缓出', backIn: '预备', backOut: '冲过', backInOut: '回弹' };
// Bones a new rig version adds keep their own name until they get a Chinese one here
const boneName = b => BONE_NAMES[b] || b;
const partName = p => PART_NAMES[p] || p;

// ---------- Body parts: how the timeline and the graph group channels (腿 / 手臂 / 身体 / 头 / 围巾) ----------
const BODY_PARTS = [
  { id: 'body', label: '身体' }, { id: 'head', label: '头' }, { id: 'arms', label: '手臂' }, { id: 'legs', label: '腿' },
  { id: 'scarf', label: '围巾' }, { id: 'misc', label: '层次 · 事件' },
];
function partOfBone(b) {
  if (/^scarf/.test(b)) return 'scarf';
  if (/^(neck|head|look|eye|jaw|hair)/.test(b)) return 'head';
  if (/^(shoulder|uarm|farm|hand|arm|elbow|wrist|finger)/.test(b)) return 'arms';
  if (/^(thigh|shin|foot|toe|leg|knee|ankle|heel)/.test(b)) return 'legs';
  return 'body';   // root, hip, pelvis, chest, and new spine bones
}
const partOfEffector = e => e.startsWith('hand') ? 'arms' : e.startsWith('foot') ? 'legs' : /^(head|look|eye)/.test(e) ? 'head' : 'body';

// ---------- Feet: by side (foot0 near, foot1 far) or, version 3, by stance (footFront, footBack); a clip uses one of the two ----------
const FEET_BY = { side: ['foot0', 'foot1'], stance: ['footFront', 'footBack'] };
const isFoot = e => FEET_BY.side.includes(e) || FEET_BY.stance.includes(e);
// How a clip names its feet in ik and pins: 'side', 'stance', 'mixed' (the format rejects it) or null (it names none)
function feetNaming(clip) {
  const named = [...Object.keys(clip.ik || {}), ...Object.keys(clip.pins || {})].filter(isFoot);
  const side = named.some(f => FEET_BY.side.includes(f)), stance = named.some(f => FEET_BY.stance.includes(f));
  return side && stance ? 'mixed' : side ? 'side' : stance ? 'stance' : null;
}
// The side (0 near, 1 far) a foot name means when the stand has foot `front` in front
const footSide = (f, front) => f === 'foot0' ? 0 : f === 'foot1' ? 1 : f === 'footFront' ? front : 1 - front;
// The same foot under the other naming, for the stand with foot `front` in front: foot0 <-> footFront when the near foot leads
const footRename = (f, front) => FEET_BY.side.includes(f) ? (footSide(f, front) === front ? 'footFront' : 'footBack') : `foot${footSide(f, front)}`;
function partOfSwap(p) {
  if (/^scarf/.test(p)) return 'scarf';
  if (/^(features|eye|face|hair|neck)/.test(p)) return 'head';
  if (/^(hand|farm|uarm)/.test(p)) return 'arms';
  if (/^(shin|thigh|shoe)/.test(p)) return 'legs';
  return 'body';
}
// Swap rows always listed (the parts with attachments planned); the other parts appear once they have keys
const SWAP_ROWS = ['hand_near', 'hand_far', 'features', 'eye_hi', 'scarf_tail', 'scarf_collar'];
// Bones that make up the usual selections (pose library targets, "select the whole arm")
const BONE_SETS = {
  全身: () => RIG_BONES.filter(b => b !== 'root'),
  上半身: () => RIG_BONES.filter(b => ['body', 'head', 'arms'].includes(partOfBone(b)) && b !== 'root' && b !== 'hip'),
  手臂: () => RIG_BONES.filter(b => partOfBone(b) === 'arms'),
  腿: () => RIG_BONES.filter(b => partOfBone(b) === 'legs' || b === 'hip'),
  头: () => RIG_BONES.filter(b => partOfBone(b) === 'head'),
};
// The limb a bone belongs to (a long-press on a joint selects it)
function limbOf(b) {
  const s = b.match(/[01]$/);
  const part = partOfBone(b);
  if (s && part !== 'body') return RIG_BONES.filter(x => partOfBone(x) === part && x.endsWith(s[0]));
  return RIG_BONES.filter(x => partOfBone(x) === part && x !== 'root');
}

// ---------- Near and far: mirroring a pose swaps the two sides ----------
const mirrorBone = b => /[01]$/.test(b) ? b.slice(0, -1) + (b.endsWith('0') ? '1' : '0') : b;
const mirrorPart = p => p.endsWith('_near') ? p.slice(0, -5) + '_far' : p.endsWith('_far') ? p.slice(0, -4) + '_near' : p;
const mirrorChannel = c => { const i = c.indexOf('.'); return mirrorBone(c.slice(0, i)) + c.slice(i); };

// ---------- Channels: every row the timeline and the graph can show ----------
// kind: 'rot' | 'move' (bone channels), 'ik' (target channels and foot locks), 'swap' (part swaps and draw order), 'event'.
// The feet's rows follow the clip's naming (feet: 'side' or 'stance', for a clip that names none); a hand's `rot` and the look-at
// (version 2) are listed once the clip uses them.
function channelRows(clip, MOVES, feet) {
  const rows = [];
  for (const b of RIG_BONES) for (const ch of MOVES(b) ? ['x', 'y'] : ['rot'])
    rows.push({ path: ['bones', b, ch], label: `${boneName(b)}${ch === 'rot' ? '' : ' ' + CH_NAMES[ch]}`, bone: b, part: partOfBone(b), kind: MOVES(b) ? 'move' : 'rot' });
  const naming = clip ? feetNaming(clip) : null;
  const feetNames = naming === 'mixed' ? [...FEET_BY.side, ...FEET_BY.stance] : FEET_BY[naming || feet || 'side'];
  const effs = ['hand0', 'hand1', ...feetNames, 'hip', ...(clip && clip.ik.look ? ['look'] : [])];
  for (const e of effs) for (const ch of CLIP_EFFECTORS_V2[e].channels) {
    if (ch === 'rot' && !(clip && clip.ik[e] && clip.ik[e].rot)) continue;
    rows.push({ path: ['ik', e, ch], label: `${EFF_NAMES[e] || e} ${CH_NAMES[ch] || ch}`, eff: e, part: partOfEffector(e), kind: 'ik' });
  }
  for (const f of feetNames) rows.push({ path: ['pins', f], label: PIN_NAMES[f], pin: f, part: 'legs', kind: 'ik' });
  for (const p of CLIP_PARTS) if (SWAP_ROWS.includes(p) || (clip && clip.swaps[p]))
    rows.push({ path: ['swaps', p], label: `换图 ${partName(p)}`, step: true, part: partOfSwap(p), kind: 'swap' });
  rows.push({ path: ['order'], label: '前后层次', step: true, part: 'misc', kind: 'swap' });
  rows.push({ path: ['events'], label: '事件', step: true, part: 'misc', kind: 'event' });
  return rows;
}
const pathId = p => p.join('.');
// Every key track of a clip, as [path, keys] (numeric tracks first; then swaps, order, events)
function clipTracks(clip) {
  const out = [];
  for (const [b, chans] of Object.entries(clip.bones)) for (const [ch, keys] of Object.entries(chans)) out.push([['bones', b, ch], keys]);
  for (const [e, s] of Object.entries(clip.ik)) for (const ch of CLIP_EFFECTORS_V2[e].channels) if (s[ch]) out.push([['ik', e, ch], s[ch]]);
  for (const [f, keys] of Object.entries(clip.pins || {})) out.push([['pins', f], keys]);
  for (const [p, keys] of Object.entries(clip.swaps)) out.push([['swaps', p], keys]);
  if (clip.order.length) out.push([['order'], clip.order]);
  if (clip.events.length) out.push([['events'], clip.events]);
  return out;
}

// ---------- DOM ----------
const h = (tag, attrs, ...kids) => {
  const e = document.createElement(tag);
  for (const [k, v] of Object.entries(attrs || {})) {
    if (k.startsWith('on')) e.addEventListener(k.slice(2), v);
    else if (v !== undefined && v !== null && v !== false) e.setAttribute(k, v === true ? '' : v);
  }
  for (const c of kids.flat()) if (c !== null && c !== undefined && c !== false) e.append(c.nodeType ? c : document.createTextNode(c));
  return e;
};
const css = n => getComputedStyle(document.documentElement).getPropertyValue(n).trim();
const hexRGB = s => { const m = s.replace('#', ''); const n = parseInt(m.length === 3 ? m.split('').map(c => c + c).join('') : m, 16); return [(n >> 16 & 255) / 255, (n >> 8 & 255) / 255, (n & 255) / 255]; };
// Distinct curve colours for the graph (light and dark backgrounds)
const CURVE_COLORS = ['#C2562E', '#2F5AA8', '#2E7D6B', '#9A5B12', '#7B4BA8', '#B4483A', '#3F8FB5', '#6E8B2E', '#A83F7A', '#5B6170'];
