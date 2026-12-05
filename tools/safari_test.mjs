// Opent de demo in WebKit (de motor van Safari) als iPhone en schrijft fouten weg.
import { webkit, devices } from 'playwright';
import { mkdirSync, writeFileSync } from 'fs';
const basis = process.env.BASIS ?? 'http://localhost:8080/-stal-app/';
mkdirSync('schermen', { recursive: true });
const log = [];
const browser = await webkit.launch();
const ctx = await browser.newContext({ ...devices['iPhone 13'] });
for (const [naam, q] of [['s1-home', ''], ['s2-plattegrond', '&tab=1'], ['s3-diensten', '&tab=2'], ['s4-beheer', '&tab=3']]) {
  const p = await ctx.newPage();
  p.on('console', (m) => { if (m.type() === 'error' || m.type() === 'warning') log.push(`[safari ${naam}] ${m.type()}: ${m.text().slice(0, 400)}`); });
  p.on('pageerror', (e) => log.push(`[safari ${naam}] PAGEERROR ${e.message.slice(0, 400)}`));
  try {
    await p.goto(basis + '?demo' + q, { waitUntil: 'networkidle', timeout: 60000 });
    await p.waitForTimeout(7000);
    await p.screenshot({ path: `schermen/${naam}.png` });
  } catch (e) {
    log.push(`[safari ${naam}] LADEN MISLUKT: ${e.message.split('\n')[0]}`);
  }
  await p.close();
}
writeFileSync('schermen/safari-log.txt', log.join('\n') + '\n');
await browser.close();
