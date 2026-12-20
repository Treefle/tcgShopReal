const { chromium } = require('playwright');
const fs = require('fs');
(async () => {
  const b = await chromium.launch({ executablePath: '/opt/pw-browsers/chromium', args: ['--no-sandbox', '--use-gl=swiftshader', '--enable-unsafe-swiftshader'] });
  const p = await b.newPage({ viewport: { width: 1280, height: 540 }, deviceScaleFactor: 1 });
  p.on('console', m => { if (m.type() === 'error') console.log('console error:', m.text()); });
  await p.goto('http://127.0.0.1:8765/index.html');
  await p.waitForFunction(() => window.ready === true, null, { timeout: 30000 });
  await p.screenshot({ path: '/tmp/claude-0/s/001490709862/scratchpad/customers/preview.png' });
  const glbs = await p.evaluate(() => window.exportAll());
  for (const [n, b64] of Object.entries(glbs)) fs.writeFileSync(`/tmp/claude-0/s/001490709862/scratchpad/customers/${n}.glb`, Buffer.from(b64, 'base64'));
  console.log('exported', Object.keys(glbs));
  await b.close();
})();
