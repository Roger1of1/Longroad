// Renders the screenshots of index.html with Playwright's Chromium:
//   node docs/specs/ui-mocks/paywall-v2/shoot.js            every screen in both languages, and the contact sheets
//   node docs/specs/ui-mocks/paywall-v2/shoot.js a2 b1      only those screens
// One PNG per screen and language at 402 x 874 pt, 2x (screenshots/zh, screenshots/en), quantized with pngquant when it is
// installed; one JPEG contact sheet per flow and language (screenshots/flow-a-zh.jpg ...). Chinese renders in whatever CJK
// face the machine has (PingFang SC on a Mac; Noto Sans CJK SC was used on Linux).
const { chromium } = require("playwright");
const path = require("path");
const fs = require("fs");
const { execFileSync } = require("child_process");

const HERE = __dirname;
const URL = "file://" + path.join(HERE, "index.html");
const OUT = path.join(HERE, "screenshots");
const only = process.argv.slice(2);

function quantize(file) {
  try { execFileSync("pngquant", ["--quality=72-92", "--speed=1", "--strip", "--force", "--ext", ".png", file]); } catch (e) { /* pngquant missing or no gain */ }
}

(async () => {
  const browser = await chromium.launch();
  for (const lang of ["zh", "en"]) {
    const dir = path.join(OUT, lang);
    fs.mkdirSync(dir, { recursive: true });
    const ctx = await browser.newContext({ viewport: { width: 402, height: 874 }, deviceScaleFactor: 2, colorScheme: "light", reducedMotion: "reduce" });
    const page = await ctx.newPage();
    await page.goto(`${URL}?lang=${lang}`);
    const screens = await page.evaluate(() => SCREENS.filter(s => !s.hidden).map(s => [s.id, s.file]));
    for (const [id, file] of screens) {
      if (only.length && !only.includes(id)) continue;
      await page.goto(`${URL}?shot=${id}&lang=${lang}`);
      await page.waitForSelector("body[data-ready='1']", { state: "attached" });
      await page.evaluate(() => Promise.all([...document.images].map(i => i.decode().catch(() => {}))));
      await page.waitForTimeout(120);
      const out = path.join(dir, `${file}.png`);
      await page.screenshot({ path: out, clip: { x: 0, y: 0, width: 402, height: 874 } });
      quantize(out);
      console.log(lang, file);
    }
    await ctx.close();
    if (only.length) continue;
    const wide = await browser.newContext({ viewport: { width: 1420, height: 900 }, deviceScaleFactor: 2, colorScheme: "light", reducedMotion: "reduce" });
    const sheet = await wide.newPage();
    for (const flow of ["a", "b"]) {
      await sheet.goto(`${URL}?sheet=${flow}&lang=${lang}&theme=light`);
      await sheet.waitForSelector("body[data-ready='1']", { state: "attached" });
      await sheet.evaluate(() => Promise.all([...document.images].map(i => i.decode().catch(() => {}))));
      await sheet.waitForTimeout(200);
      const el = await sheet.$(".flow");
      await el.screenshot({ path: path.join(OUT, `flow-${flow}-${lang}.jpg`), type: "jpeg", quality: 80 });
      console.log(lang, `flow-${flow}`);
    }
    await wide.close();
  }
  await browser.close();
})();
