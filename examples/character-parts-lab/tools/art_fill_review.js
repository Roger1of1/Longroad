// The interim art fill's review (tools/art_fill.py): each joint in its worst bend and each hand, eye and mouth state, drawn
// with the art before the fill (a git revision's art/) and after it (art/ now), large and at the app's Home size (JPEG), with a page
// for Roger: docs/specs/ui-mocks/art-fill/index.html. Build-time only: Playwright with Chromium, as tools/rig_page.js.
//
//   node tools/art_fill_review.js                       # all items -> docs/specs/ui-mocks/art-fill/
//   node tools/art_fill_review.js --only knee_near,hand_near.fist --out /tmp/af   # some items, elsewhere (no page)
//   node tools/art_fill_review.js --before-rev REV      # the art to compare against (default BEFORE_REV below)
//   node tools/art_fill_review.js --only knee_near --parts thigh_near,shin_near --out /tmp/af   # only those slots drawn
//   node tools/art_fill_review.js --only rest --home 240 --out /tmp/af                         # the whole figure at another size
//
// Large: 1.5 device px per PSD px round the joint or the hand. Home: the whole figure at 0.3 device px per PSD px, the figure's
// size on Home on a 440-pt iPhone at @3x (0.1 pt per PSD px; tools/watercolor-art/build_figure_parts.py), shown on the page at
// half its pixels (a Retina screen's size of the phone).
'use strict';
const fs = require('fs'), path = require('path'), { execFileSync } = require('child_process');
const L = require('./pose/lab.js');
const { labScript } = require('./rig_page.js');
const { loadArtDir } = require('./load_art.js');   // the lab's art with the joint fills (tools/pose/lab.js leaves them out)

// The art before the fill: claude/animation when round 6 started (31 October 2026)
const BEFORE_REV = 'eef01ba1fcc1966d1d9d262a5a116e14dd7f093a';
const argv = process.argv.slice(2), flag = k => { const i = argv.indexOf(`--${k}`); return i < 0 ? null : argv[i + 1]; };
const OUT = path.resolve(flag('out') || path.join(L.REPO, 'docs', 'specs', 'ui-mocks', 'art-fill'));
const ONLY = flag('only') ? flag('only').split(',') : null;
const LARGE = 360, HOME = +(flag('home') || 72);   // device px per rig unit (240 PSD px); --home: another size, to explore

// focus: a joint of J ('knee0', 'elbow1', 'hip', 'waist', 'neck', 'shoulder0', 'wrist0', 'ankle1', 'hand0', 'head'); pose: a
// catalogue pose (clips/poses.json); clip + t: a clip's pose at t (the player's static evaluation); swaps: extra swaps (slot ->
// attachment). zh: the title for Roger; cap: what changed, in his words; rate: ship (an interim piece in use), same (nothing to
// change), her (left for the illustrator)
const ITEMS = [
  { key: 'rest', group: 'joint', pose: 'stand', focus: 'waist', rate: 'same', zh: '站着不动',
    cap: '和之前一样：补出来的端头都藏在别的部件下面，站着时看不到。' },
  { key: 'shoulder_near', group: 'joint', pose: 'arms_up', focus: 'shoulder0', rate: 'ship', zh: '近侧肩（双手举起）',
    cap: '以前举手时，袖子顶端的描边甩到胸前，围巾下面有两道 U 形线。现在袖子顶端和肩头去掉了描边，只剩一点颜色深浅。' },
  { key: 'elbow_near', group: 'joint', pose: 'sit_chin_hand', focus: 'elbow0', rate: 'ship', zh: '近侧肘（托腮，弯到最深）',
    cap: '上臂下端补长到肘外 55 px、去掉描边，肘下那段毛边和黑线没了。两段袖子交界的折角还在：那是骨骼把网格挤弯了，不是画的问题。' },
  { key: 'elbow_far', group: 'joint', pose: 'hands_on_hips', focus: 'elbow1', rate: 'ship', zh: '远侧肘（叉腰）',
    cap: '远侧前臂顶端补到 55 px，上臂下端（压在上面的那头）沿骨头拉长到 55 px。这个姿势里看起来一样，作用是弯得更深时不露缝。' },
  { key: 'knee_near', group: 'joint', pose: 'squat_rest', focus: 'knee0', rate: 'ship', zh: '近侧膝（深蹲）',
    cap: '小腿顶端补到 45 px、去掉描边。膝盖后面那个小尖角还在：深蹲时骨骼把大腿后侧挤折了，要在骨骼那边改（已记下）。' },
  { key: 'knee_far', group: 'joint', pose: 'kneel_one', focus: 'knee1', rate: 'ship', zh: '远侧膝（单膝跪地）',
    cap: '远侧小腿顶端原来只过膝 26 px，补到 45 px。跪地的膝盖形状来自大腿压在上面的那头，没改。' },
  { key: 'hip_near', group: 'joint', pose: 'sit_ground_knees_up', focus: 'hip', rate: 'ship', zh: '近侧髋（席地而坐）',
    cap: '大腿根补到髋外 80 px、去掉描边，屁股下面更饱满一点。' },
  { key: 'hip_far', group: 'joint', pose: 'crouch', focus: 'hip', rate: 'ship', zh: '远侧髋（蹲下）',
    cap: '远侧大腿根原来只过髋 9 px（髋关节在腿外面），补到 80 px，绕着髋关节是圆的。藏在毛衣下面。' },
  { key: 'waist', group: 'joint', pose: 'pick_up_bend', focus: 'waist', rate: 'same', zh: '腰（弯腰捡东西，上身弯 45°）',
    cap: '没改：上身和下身之间的过渡在姿势库最深的弯腰里也没有缝。' },
  { key: 'waist_back', group: 'joint', pose: 'lie_front_chin', focus: 'waist', rate: 'same', zh: '腰（趴着托腮，往后仰 30°）',
    cap: '没改，同上。' },
  { key: 'ankle_near', group: 'joint', pose: 'kneel_sit_heels', focus: 'ankle0', rate: 'ship', zh: '近侧脚踝（跪坐）',
    cap: '袜口补进鞋里 25 px。藏在鞋下面，作用是脚尖绷直或勾起时不露缝。' },
  { key: 'ankle_far', group: 'joint', pose: 'squat_tie', focus: 'ankle1', rate: 'ship', zh: '远侧脚踝（蹲着系鞋带）', cap: '同上。' },
  { key: 'shoulder_far', group: 'joint', pose: 'reach_up', focus: 'shoulder1', rate: 'ship', zh: '远侧肩（够高处）',
    cap: '远侧上臂顶端补到 60 px，藏在胸口后面。' },
  { key: 'neck', group: 'joint', pose: 'look_up_sky', focus: 'neck', rate: 'ship', zh: '脖子（抬头看天）',
    cap: '脖子两头各补到 30 px，分别藏在领口和脸下面。' },
  { key: 'wrist_near', group: 'joint', pose: 'shrug', focus: 'wrist0', rate: 'her', zh: '近侧手腕（耸肩）',
    cap: '没改。试过把手腕端头补到 35 px，手腕一弯就从袖口旁边露出来（袖口只盖住 9 px）。要她把手和袖口一起画长。' },
  { key: 'wrist_far', group: 'joint', pose: 'shade_eyes', focus: 'wrist1', rate: 'her', zh: '远侧手腕（手搭凉棚）', cap: '同上，没改。' },
  { key: 'hand_near.open', group: 'hand', pose: 'wave_high', focus: 'hand0', rate: 'ship', zh: '近侧手·张开（挥手）',
    cap: '用她画的远侧手（拇指张开的那只）放到近侧手的位置，拇指再张开一点。首页大小读得出是张开的手；指尖的线是她原来就断开的。' },
  { key: 'hand_near.fist', group: 'hand', pose: 'triumph', focus: 'hand0', rate: 'ship', zh: '近侧手·握拳（胜利握拳）',
    cap: '从侧面看，手指弯向掌心就是变短：手指缩到 40%，拇指收进来，指节加厚一点。像拳头，但指节是压扁的指尖，不是画出来的。' },
  { key: 'hand_near.scratch', group: 'hand', pose: 'hand_head', focus: 'hand0', rate: 'ship', zh: '近侧手·挠（手扶头）',
    cap: '手指在指根处弯 75°，扣在头上。弯折处是一道软褶，不是画出来的指节。' },
  { key: 'hand_near.hold', group: 'hand', pose: 'hold_up_find', focus: 'hand0', rate: 'ship', zh: '近侧手·拿着（举起来看）',
    cap: '手指缩到 68%、拇指收拢，像捏着一个小东西。' },
  { key: 'hand_far.fist', group: 'hand', pose: 'cheer', focus: 'hand1', rate: 'ship', zh: '远侧手·握拳（欢呼）',
    cap: '和近侧拳头一样的做法。两种大小都像拳头，是这批里最好的。' },
  { key: 'hand_far.scratch', group: 'hand', clip: 'scratch_head_far_hand', t: 1.0, focus: 'hand1', rate: 'ship', zh: '远侧手·挠（用远侧手挠头）',
    cap: '手指弯 75° 扣在头顶。用在你还没选的「用远侧手挠头」那个版本里。' },
  { key: 'hand_far.open', group: 'hand', pose: 'shade_eyes', focus: 'hand1', rate: 'her', zh: '远侧手·张开（手搭凉棚）',
    cap: '没改：她画的远侧手本身就是平伸的手，搭在眉毛上读得出（图标的姿势）；张开反而像钳子（下面的试做）。' },
  { key: 'hand_near.palm_up', group: 'hand', pose: 'shrug', focus: 'hand0', rate: 'her', zh: '近侧手·手心朝上（耸肩）',
    cap: '没改：把手翻过来（镜像）看不出手心朝上，侧面要画一只微微兜起的手。' },
  { key: 'mouth.yawn', group: 'face', pose: 'yawn_peak', focus: 'head', hideArm: true, rate: 'ship', zh: '打哈欠的嘴（把挡嘴的手拿开看）',
    cap: '她的嘴线收窄当下唇、翻过来当上唇，中间填围巾里的深红：张开的 O 形嘴。动作里被手挡住，首页大小只是一个小点。' },
  { key: 'eye.smile', group: 'face', pose: 'cheer', focus: 'head', rate: 'ship', zh: '笑眯眯的眼睛（欢呼）',
    cap: '闭眼的那道眼线往上提、弯得更圆，像开心地眯着眼。' },
  { key: 'eye.up', group: 'face', pose: 'look_up_sky', focus: 'head', swaps: { eye: 'up' }, rate: 'ship', zh: '往上看的眼睛',
    cap: '眼睛里的黑色往上移 5 px。很细，首页大小看不出，抬头的动作本身已经说明在往上看。' },
];

function beforeArt(rev) {
  const dir = path.join(L.ROOT, 'build', 'art-fill-before', rev.slice(0, 12));
  if (!fs.existsSync(path.join(dir, 'parts.json'))) {
    fs.mkdirSync(dir, { recursive: true });
    const tar = execFileSync('git', ['-C', L.REPO, 'archive', rev, 'examples/character-parts-lab/art']);
    execFileSync('tar', ['-x', '-C', dir, '--strip-components=3'], { input: tar });
  }
  return loadArtDir(dir, { src: 'data' });
}

function installPage(chars, WALKS) {
  const PAPER = '#F8F4EA', GROUND = 'rgba(58,44,38,0.8)', SEAT = 'rgba(150,140,126,0.7)';
  const C = {};
  for (const c of chars) {
    const rig = createRig(c.ART, WALKS, { parts: 'v2', posture: 'standing', walk: WALKS.chosen, breath: false, secondary: false });
    rig.setSlope(0);
    const player = createActionPlayer(c.ART, WALKS, { clips: {}, parts: 'v2', slope: 0 });
    const gc = document.createElement('canvas'); gc.width = 8; gc.height = 8;
    C[c.id] = { rig, K: rig.kin, player, gc, fig: createFigureGL(gc, c.ART, rig.meshes, { preserve: true }) };
  }
  const focusOf = (J, f) => {
    const m = /^(knee|ankle)([01])$/.exec(f), a = /^(shoulder|elbow|wrist|hand)([01])$/.exec(f);
    if (m) return J.leg[+m[2]][m[1]];
    if (a) return a[1] === 'hand' ? { x: (J.arm[+a[2]].wrist.x + J.arm[+a[2]].hand.x) / 2, y: (J.arm[+a[2]].wrist.y + J.arm[+a[2]].hand.y) / 2 } : J.arm[+a[2]][a[1]];
    if (f === 'waist') return J.spineMid;
    if (f === 'head') return { x: (J.headBase.x + J.head.x) / 2 + 0.12, y: (J.headBase.y + J.head.y) / 2 };
    if (f === 'neck') return { x: (J.neck.x + J.headBase.x) / 2, y: (J.neck.y + J.headBase.y) / 2 };
    return J[f];
  };
  // spec: { char, P | clip + t, swaps, order, seat, focus, scale, w, h, whole }
  window.__af = {
    ready: () => Object.values(C).every(c => c.fig.ready()),
    render(spec) {
      const c = C[spec.char];
      let J, swaps = {}, order = null;
      if (spec.clip) {
        const o = c.player.evalStatic(spec.clip, spec.t);
        J = o.J; swaps = o.swaps || {}; order = o.order ? c.rig.orderFor(o.order) : null;
      } else {
        J = c.K.fk(Object.assign({ 'root.x': 0, 'root.y': 0 }, spec.P));
        c.K.scarf(J, J.chestF, 0, false, { tail: { x: 0, v: 0 }, lastChest: null, chestVel: { x: 0, y: 0 }, chestAcc: { x: 0, y: 0 } }, 0);
        swaps = spec.poseSwaps ? swapsFor(spec.poseSwaps, 'v2') : {};
        order = spec.order ? c.rig.orderFor(spec.order) : null;
      }
      Object.assign(swaps, spec.swaps || {});
      if (spec.hideArm) order = (order || c.rig.orderFor(null)).filter(n => !/^(hand|farm|uarm)_far$/.test(n));
      if (spec.only) order = (order || c.rig.orderFor(null)).filter(n => spec.only.includes(n));
      const B = c.rig.pose(J), s = spec.scale;
      let ox, oy, W = spec.w, H = spec.h;
      if (spec.whole) {
        let x0 = Infinity, x1 = -Infinity, y0 = Infinity, y1 = -Infinity;
        for (const m of c.rig.meshes) for (let k = 0; k < m.n; k++) { x0 = Math.min(x0, m.pos[2 * k]); x1 = Math.max(x1, m.pos[2 * k]); y0 = Math.min(y0, m.pos[2 * k + 1]); y1 = Math.max(y1, m.pos[2 * k + 1]); }
        if (spec.seat) x0 = Math.min(x0, spec.seat.x - spec.seat.depth);
        y0 = Math.min(y0, 0);
        W = Math.ceil((x1 - x0) * s) + 24; H = Math.ceil((y1 - y0) * s) + 24; ox = 12 - x0 * s; oy = 12 + y1 * s;
      } else {
        const f = focusOf(J, spec.focus);
        ox = W / 2 - f.x * s; oy = H / 2 + f.y * s;
      }
      if (c.gc.width !== W || c.gc.height !== H) { c.gc.width = W; c.gc.height = H; }
      c.fig.draw(s, ox, oy, 0, null, { swaps, order, bones: B, alpha: 1 });
      const cv = document.createElement('canvas'); cv.width = W; cv.height = H;
      const g = cv.getContext('2d');
      g.fillStyle = PAPER; g.fillRect(0, 0, W, H);
      if (spec.seat) {
        const a = ox + (spec.seat.x - spec.seat.depth) * s, b = ox + spec.seat.x * s, top = oy - spec.seat.height * s;
        g.fillStyle = SEAT; g.fillRect(a, top, b - a, oy - top);
      }
      g.strokeStyle = GROUND; g.lineWidth = Math.max(1, s / 120); g.beginPath(); g.moveTo(0, oy); g.lineTo(W, oy); g.stroke();
      g.drawImage(c.gc, 0, 0);
      return cv.toDataURL('image/jpeg', 0.9);   // (paper behind the figure: JPEG keeps the page small)
    },
  };
}

async function main() {
  const items = ITEMS.filter(it => !ONLY || ONLY.includes(it.key));
  const poses = Object.fromEntries(L.read(L.POSES_FILE).poses.map(p => [p.name, p]));
  const clipFile = n => [path.join(L.ROOT, 'clips', `${n}.json`), path.join(L.REPO, 'docs', 'specs', 'ui-mocks', 'actions', 'tuning-examples', `${n}.json`)].find(f => fs.existsSync(f));
  const WALKS = L.read(path.join(L.ROOT, 'walk-variants.json'));
  const chars = [{ id: 'before', ART: beforeArt(flag('before-rev') || BEFORE_REV) }, { id: 'after', ART: loadArtDir(path.join(L.ROOT, 'art'), { src: 'data' }) }];
  const { chromium } = require('playwright');
  const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  fs.mkdirSync(OUT, { recursive: true });
  try {
    const page = await browser.newPage({ viewport: { width: 1200, height: 900 }, deviceScaleFactor: 1 });
    await page.setContent('<!doctype html><html><body style="margin:0"></body></html>');
    await page.addScriptTag({ content: `${labScript('rig.js')}\n${labScript('figure-gl.js')}\n${installPage.toString()}` });
    await page.evaluate(([cs, W]) => installPage(cs, W), [chars, WALKS]);
    await page.waitForFunction(() => window.__af.ready(), null, { timeout: 60000 });
    for (const it of items) {
      const base = it.clip ? { clip: L.read(clipFile(it.clip)), t: it.t } : { P: poses[it.pose].P, poseSwaps: poses[it.pose].swaps, order: it.order === null ? null : poses[it.pose].order, seat: poses[it.pose].seat };
      const extra = { swaps: it.swaps, hideArm: it.hideArm, focus: it.focus, only: flag('parts') ? flag('parts').split(',') : null };
      for (const char of ['before', 'after']) {
        const large = { scale: LARGE, w: 300, h: 300 };
        const shots = { large: { ...base, ...extra, ...large, char }, home: { ...base, ...extra, char, scale: HOME, whole: true } };
        for (const [size, spec] of Object.entries(shots)) {
          const url = await page.evaluate(s => window.__af.render(s), spec);
          fs.writeFileSync(path.join(OUT, `${it.key}-${char}-${size}.jpg`), Buffer.from(url.split(',')[1], 'base64'));
        }
      }
    }
  } finally { await browser.close(); }
  if (!ONLY) fs.writeFileSync(path.join(OUT, 'index.html'), pageHTML(items));
  console.log(`${items.length} items, ${items.length * 4} images -> ${path.relative(process.cwd(), OUT) || '.'}`);
}

function pageHTML(items) {
  const badge = { ship: ['ok', '先用着（临时）'], same: ['same', '没改'], her: ['wait', '留给画师'] };
  const groups = [['joint', '关节端头'], ['hand', '手势'], ['face', '嘴和眼睛']];
  const row = it => {
    const [cls, word] = badge[it.rate];
    return `<section class="item"><h3>${it.zh} <span class="r ${cls}">${word}</span></h3><p class="cap">${it.cap}</p>
<div class="pair"><figure><img src="${it.key}-before-large.jpg" alt="之前，放大"><figcaption>之前</figcaption></figure><figure><img src="${it.key}-after-large.jpg" alt="之后，放大"><figcaption>之后</figcaption></figure>
<figure class="home"><img src="${it.key}-before-home.jpg" alt="之前，首页大小"><figcaption>之前 · 首页大小</figcaption></figure><figure class="home"><img src="${it.key}-after-home.jpg" alt="之后，首页大小"><figcaption>之后 · 首页大小</figcaption></figure></div></section>`;
  };
  return `<!doctype html><html lang="zh"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>关节和手势补画</title>
<style>
:root { --page: #F2EBDA; --ink: #262C38; --ink2: #5B6170; --rule: #DED5BF; --ok: #3E7A4A; --wait: #9A5B1E; --same: #6B7280; }
@media (prefers-color-scheme: dark) { :root:not([data-theme="light"]) { --page: #23211D; --ink: #EDE6D6; --ink2: #B8B0A0; --rule: #3A362F; } }
:root[data-theme="dark"] { --page: #23211D; --ink: #EDE6D6; --ink2: #B8B0A0; --rule: #3A362F; }
body { margin: 0; background: var(--page); color: var(--ink); font: 15px/1.6 -apple-system, "PingFang SC", "Noto Sans CJK SC", sans-serif; }
main { max-width: 1180px; margin: 0 auto; padding: 24px 16px 64px; }
h1 { font-size: 24px; margin: 0 0 8px; } h2 { font-size: 19px; margin: 36px 0 4px; } h3 { font-size: 16px; margin: 0 0 2px; }
.lead, .cap { color: var(--ink2); max-width: 860px; } .cap { margin: 0 0 10px; }
.item { border-top: 1px solid var(--rule); padding: 16px 0; }
.pair { display: flex; flex-wrap: wrap; gap: 12px; align-items: flex-end; }
figure { margin: 0; } figure img { display: block; border-radius: 6px; max-width: 100%; height: auto; }
figure:not(.home) img { width: 300px; } figure.home img { width: auto; max-height: 230px; }
figcaption { font-size: 12px; color: var(--ink2); margin-top: 4px; }
.r { font-size: 12px; font-weight: 500; padding: 1px 8px; border-radius: 10px; color: #fff; vertical-align: 2px; }
.ok { background: var(--ok); } .wait { background: var(--wait); } .same { background: var(--same); }
ul { max-width: 860px; padding-left: 20px; } li { margin: 4px 0; }
</style></head><body><main>
<h1>关节和手势补画（临时）</h1>
<p class="lead">画师没画到的关节端头和手势，先用她自己的颜料补上：沿着肢体取她的颜色和纸纹往关节外延伸，手从她画的两只手上弯折、缩短、转动拇指得到。没有用任何生成图像的模型，也没有新画一笔。都是临时的：她画好第二步的部件后，按名字逐个替换，动作文件不用改。动作（关节角度、时间、走路）完全没变。</p>
<p class="lead">每项四张图：之前、之后（放大，1 个画布像素约 1.5 个屏幕像素），然后是首页上的实际大小。</p>
${groups.map(([g, title]) => `<h2>${title}</h2>\n${items.filter(it => it.group === g).map(row).join('\n')}`).join('\n')}
<h2>试过、没用的</h2>
<p class="cap">每行左边是她画的手，右边是试做的；右下角是首页大小。指着的手：压窄的手指线条断断续续，像一根棍子，而且现在没有动作用到它。手心朝上：镜像以后看不出来。远侧张开的手：张开反而像钳子。这三只都还用她原来的手。</p>
<figure><img src="attempts.jpg" alt="试做的三只手" style="width: 520px"></figure>
<h2>还要请画师画的</h2>
<ul>
<li>第二步部件里所有带「端头」的肢体：按规格把关节端头画圆、画够长，盖住的那头不要描边。这里补的只是临时的。</li>
<li>手：每种手势一只手（规格第 4 节），尤其是远侧那只平伸搭在眉毛上的手（图标的姿势）、手心朝上的手、指着的手，以及手指弯折处的指节。</li>
<li>手腕：手和袖口一起画长（手伸进袖口 35 px，袖口也要盖得住），这次没法补。</li>
<li>眼睛和嘴：往上看、笑眯眯、打哈欠，以及眨眼的半闭和全闭（现在都是从她的线条挪出来的）。</li>
</ul>
</main></body></html>
`;
}

main().catch(e => { console.error(e); process.exit(1); });
