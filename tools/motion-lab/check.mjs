// 动作灰模自查：走、跑 × 体型 5 × 精神头 4 × 坡度 4，量脚的打滑、腿的伸直程度、摆动脚离地间隙、脚部加速度峰值。
// 用法：node tools/motion-lab/check.mjs（需 playwright；全局装的就设 PLAYWRIGHT=$(npm root -g)/playwright/index.mjs）
const { chromium } = await import(process.env.PLAYWRIGHT ?? 'playwright');
const page = new URL('./index.html', import.meta.url).href;
const b = await chromium.launch(); const p = await b.newPage();
const errs=[]; p.on('pageerror', e=>errs.push(e.message));
await p.goto(page); await p.waitForTimeout(300);
const r = await p.evaluate(() => {
  const L = window.__lab, out = [];
  const LEG = 1.95;
  for (const posture of ['walking','running']) for (let body=0; body<5; body++) for (let spirit=0; spirit<4; spirit++) for (const deg of [0,5,11,18]) {
    L.state.body = body; L.state.spirit = spirit; L.setSlope(deg);
    const dt = 1/120; let prev=null, prev2=null, slip=0, reach=0, jerk=0, jerkAt=null, minClear=9;
    for (let i=0;i<360;i++) {
      const J = L.solve(posture, dt);
      const ph = L.phase;
      const stanceEnd = posture==='walking'?0.6:0.36;
      // 近侧腿脚跟平放阶段的漂移
      if (prev && ph>0.16*stanceEnd && ph<0.55*stanceEnd) slip = Math.max(slip, Math.abs(J.leg[0].heel.x - prev.leg[0].heel.x));
      for (const l of J.leg) { const d = Math.hypot(l.ankle.x-J.hip.x, l.ankle.y-J.hip.y); reach = Math.max(reach, d/LEG); }
      // 摆动腿脚尖离地间隙
      const sw = J.leg[0]; if (ph>stanceEnd+0.1 && ph<0.9) minClear = Math.min(minClear, sw.toe.y - sw.toe.x*Math.tan(deg*Math.PI/180));
      if (prev && prev2 && i>120) for (const k of ['knee','ankle','toe']) for (let s=0;s<2;s++) {
        const a=J.leg[s][k], b1=prev.leg[s][k], c=prev2.leg[s][k];
        const j = Math.hypot(a.x-2*b1.x+c.x, a.y-2*b1.y+c.y)/(dt*dt);
        if (j>jerk) { jerk=j; jerkAt=k+s+'@'+ph.toFixed(3); }
      }
      prev2=prev; prev=JSON.parse(JSON.stringify({leg:J.leg}));
    }
    out.push({posture, body, spirit, deg, slip:+slip.toFixed(4), reach:+reach.toFixed(3), clear:+minClear.toFixed(3), acc:Math.round(jerk), jerkAt});
  }
  return out;
});
const worst = k => r.slice().sort((a,b)=>b[k]-a[k]).slice(0,4);
console.log('errors', errs);
console.log('max slip', worst('slip'));
console.log('max reach', worst('reach'));
console.log('min clearance', r.slice().sort((a,b)=>a.clear-b.clear).slice(0,4));
console.log('max acc', worst('acc'));
console.log('median acc walk', r.filter(x=>x.posture==='walking').map(x=>x.acc).sort((a,b)=>a-b)[40], 'run', r.filter(x=>x.posture==='running').map(x=>x.acc).sort((a,b)=>a-b)[40]);
await b.close();
