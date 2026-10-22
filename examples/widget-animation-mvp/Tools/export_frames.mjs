import { createRequire } from 'node:module';
import { fileURLToPath } from 'node:url';
import fs from 'node:fs/promises';
import path from 'node:path';

const require = createRequire(import.meta.url);
const { chromium } = require(process.env.PLAYWRIGHT_MODULE_PATH || 'playwright');
const project = fileURLToPath(new URL('..', import.meta.url));
const output = process.argv[2] ? path.resolve(process.argv[2]) : path.join(project, 'Resources/Frames');
await fs.mkdir(output, { recursive: true });
const browser = await chromium.launch(process.env.CHROME_PATH ? { executablePath: process.env.CHROME_PATH } : {});
try {
  const page = await browser.newPage({ viewport: { width: 600, height: 620 }, deviceScaleFactor: 1 });
  await page.goto(new URL('source-renderer.html', import.meta.url).href);
  await page.waitForFunction(() => window.rendererReady === true);
  for (let i = 0; i < 30; i++) {
    const png = await page.evaluate(index => {
      window.renderFrame(index);
      return document.querySelector('canvas').toDataURL('image/png').split(',')[1];
    }, i);
    await fs.writeFile(path.join(output, `runner-${String(i).padStart(2, '0')}.png`), Buffer.from(png, 'base64'));
  }
  console.log(`Exported 30 fixed-runner frames to ${output}`);
} finally {
  await browser.close();
}
