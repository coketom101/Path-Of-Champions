// Renders SVG files to PNG with Playwright's Chromium (used by make_logo.py).
// usage: node render.js jobs.json   (jobs: [{svg, png, transparent}])
const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const jobs = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
  const browser = await chromium.launch({ args: ['--allow-file-access-from-files'] });
  for (const job of jobs) {
    const src = fs.readFileSync(job.svg, 'utf8');
    const m = src.match(/width="(\d+)" height="(\d+)"/);
    const w = +m[1], h = +m[2];
    const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: 1 });
    await page.goto('file://' + job.svg);
    await page.evaluate(() => document.fonts.ready);
    await page.waitForTimeout(150);
    await page.screenshot({ path: job.png, omitBackground: !!job.transparent });
    await page.close();
  }
  await browser.close();
})().catch((e) => { console.error(e); process.exit(1); });
