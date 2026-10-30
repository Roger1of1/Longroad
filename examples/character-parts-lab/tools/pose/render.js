// The pose tools' pictures, from Node: a Chromium page (Playwright) with the lab's rig and renderer draws a pose with the character's
// own art, contact sheets, a drawing with a labelled coordinate grid, and a fitted figure over the drawing. Build-time only: Playwright
// with Chromium (preinstalled in the cloud sessions), as tools/rig_page.js.
//   const page = await openPosePage(browser, [{ id, ART }]);
//   await page.evaluate(s => window.__pose.sheet(s), spec)   -> PNG data URL (see installPosePage for the specs)
'use strict';
const fs = require('fs'), path = require('path');
const { labScript } = require('../rig_page.js');

async function openPosePage(browser, chars) {
  const page = await browser.newPage({ viewport: { width: 1400, height: 1000 }, deviceScaleFactor: 1 });
  await page.setContent('<!doctype html><html><head><meta charset="utf-8"></head><body style="margin:0;background:#F2EBDA"></body></html>');
  await page.addScriptTag({ content: `${labScript('rig.js')}\n${labScript('figure-gl.js')}\n${fs.readFileSync(path.join(__dirname, 'page.js'), 'utf8')}` });
  const WALKS = JSON.parse(fs.readFileSync(path.join(__dirname, '..', '..', 'walk-variants.json'), 'utf8'));
  await page.evaluate(([cs, W]) => installPosePage(cs, W), [chars.map(c => ({ id: c.id, ART: c.ART })), WALKS]);
  await page.waitForFunction(() => window.__pose.ready(), null, { timeout: 60000 });
  await page.evaluate(() => document.fonts.ready);
  return page;
}
const writeDataURL = (file, url) => { fs.mkdirSync(path.dirname(file), { recursive: true }); fs.writeFileSync(file, Buffer.from(url.split(',')[1], 'base64')); };
async function withPage(chars, fn) {
  const { chromium } = require('playwright');
  const browser = await chromium.launch({ args: ['--use-gl=swiftshader', '--enable-webgl', '--ignore-gpu-blocklist'] });
  try { const page = await openPosePage(browser, chars); return await fn(page); } finally { await browser.close(); }
}
const dataURLOf = file => `data:image/${/\.jpe?g$/i.test(file) ? 'jpeg' : 'png'};base64,` + fs.readFileSync(file).toString('base64');
module.exports = { openPosePage, withPage, writeDataURL, dataURLOf };
