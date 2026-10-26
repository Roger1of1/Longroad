// Render every phone screen in ../index.html to ../png/<data-shot>.png at 2x (402 pt wide -> 804 px).
//   NODE_PATH=$(npm root -g) node render.js [prefix ...]
const { chromium } = require('playwright');
const path = require('path');

(async () => {
  const browser = await chromium.launch();
  const page = await browser.newPage({ viewport: { width: 2400, height: 1400 }, deviceScaleFactor: 2 });
  const file = 'file://' + path.resolve(__dirname, '..', 'index.html') + '?render';
  await page.goto(file);
  await page.evaluate(() => document.fonts.ready);
  await page.waitForTimeout(300);
  const only = process.argv.slice(2); // optional name prefixes, e.g. `node render.js P1`
  const shots = await page.$$('[data-shot]');
  for (const el of shots) {
    const name = await el.getAttribute('data-shot');
    if (only.length && !only.some((p) => name.startsWith(p))) continue;
    await el.screenshot({ path: path.resolve(__dirname, '..', 'png', name + '.png') });
    console.log(name);
  }
  await browser.close();
})();
