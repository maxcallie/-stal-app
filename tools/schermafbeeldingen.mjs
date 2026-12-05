// Maakt schermafbeeldingen van de demostand en test het koppelen van een paard aan een stal.
// Draait in GitHub Actions na elke build; de resultaten komen op de branch "schermafbeeldingen".
import { chromium } from 'playwright';
import { mkdirSync, writeFileSync } from 'fs';

const basis = process.env.BASIS ?? 'http://localhost:8080/-stal-app/';
mkdirSync('schermen', { recursive: true });
const log = [];
const browser = await chromium.launch();
const ctx = await browser.newContext({ viewport: { width: 390, height: 844 }, deviceScaleFactor: 2, isMobile: true, hasTouch: true });

async function open(q) {
  const page = await ctx.newPage();
  page.on('console', (m) => { if (m.type() !== 'debug') log.push(`[${q}] ${m.type()}: ${m.text()}`); });
  page.on('pageerror', (e) => log.push(`[${q}] PAGEERROR ${e.message}`));
  await page.goto(basis + '?demo' + q, { waitUntil: 'networkidle' });
  await page.waitForTimeout(6000);
  return page;
}

const schermen = [
  ['01-home', ''],
  ['02-plattegrond', '&tab=1'],
  ['03-stal-gekozen', '&tab=1&stal=1'],
  ['04-vrije-stal', '&tab=1&stal=4'],
  ['05-bewerken', '&tab=1&bewerk=1'],
  ['02b-plattegrond-middag', '&tab=1&tijd=middag'],
  ['02c-ingezoomd', '&tab=1&zoom=1.7&tijd=ochtend'],
  ['02d-ingezoomd-meer', '&tab=1&zoom=2.4&tijd=ochtend'],
  ['02e-3d', '&tab=1&weergave=3d'],
  ['06-diensten', '&tab=2'],
  ['07-beheer', '&tab=3'],
];
for (const [naam, q] of schermen) {
  const p = await open(q);
  await p.screenshot({ path: `schermen/${naam}.png` });
  await p.close();
}

// Test 1: met een echte vinger op een stal in de 3D-kaart tikken (niet via de toegankelijkheidslaag)
{
  const p = await open('&tab=1');
  try {
    const knop = p.getByRole('button', { name: 'Stal 4, vrij' });
    const vak = await knop.boundingBox({ timeout: 10000 });
    log.push('Stal 4 vak: ' + JSON.stringify(vak));
    await p.touchscreen.tap(vak.x + vak.width / 2, vak.y + vak.height / 2);
    await p.waitForTimeout(1500);
    await p.screenshot({ path: 'schermen/10-stal-aangetikt.png' });
    const ok = (await p.getByText('Stal 4 is vrij').count()) > 0;
    log.push('TEST stal aantikken (vinger): ' + (ok ? 'OK' : 'paneel niet gezien'));
  } catch (e) {
    log.push('TEST stal aantikken FOUT: ' + e.message.split('\n')[0]);
    await p.screenshot({ path: 'schermen/10-fout.png' });
  }
  await p.close();
}

// Test 2: paard toewijzen aan een vrije stal
{
  const p = await open('&tab=1&stal=4');
  try {
    const toewijzen = p.getByRole('button', { name: 'Paard toewijzen' });
    const tv = await toewijzen.boundingBox({ timeout: 10000 });
    await p.touchscreen.tap(tv.x + tv.width / 2, tv.y + tv.height / 2);
    await p.waitForTimeout(1500);
    await p.screenshot({ path: 'schermen/11-toewijzen-lijst.png' });
    const fleur = p.locator('[aria-label*="Fleur"], flt-semantics:has-text("Fleur")').last();
    const fv = await fleur.boundingBox({ timeout: 10000 });
    await p.touchscreen.tap(fv.x + fv.width / 2, fv.y + fv.height / 2);
    await p.waitForTimeout(2500);
    await p.screenshot({ path: 'schermen/12-na-toewijzen.png' });
    const ok = (await p.getByText('Stal 4 is vrij').count()) === 0 && (await p.getByText('Fleur').count()) > 0;
    log.push('TEST paard toewijzen: ' + (ok ? 'OK' : 'stal nog vrij'));
  } catch (e) {
    log.push('TEST paard toewijzen FOUT: ' + e.message.split('\n')[0]);
    const html = await p.evaluate(() => [...document.querySelectorAll('flt-semantics, [role], [aria-label]')].map((n) => `${n.tagName} role=${n.getAttribute('role')} label=${n.getAttribute('aria-label')} text=${(n.textContent || '').slice(0, 40)}`).filter((t) => t.includes('Fleur')).slice(0, 8).join(' | '));
    log.push('DOM Fleur: ' + html);
    await p.screenshot({ path: 'schermen/12-fout.png' });
  }
  await p.close();
}

// Test 3: in de bewerkstand een stal kiezen en daar een paard in zetten
{
  const p = await open('&tab=1&bewerk=1');
  try {
    const stal = p.getByRole('button', { name: /^Stal 6/ }).first();
    const sv = await stal.boundingBox({ timeout: 10000 }).catch(() => null);
    if (sv) await p.touchscreen.tap(sv.x + sv.width / 2, sv.y + sv.height / 2);
    await p.waitForTimeout(1200);
    await p.screenshot({ path: 'schermen/13-bewerk-stal.png' });
    const kies = p.getByText('Paard in deze stal zetten');
    const kv = await kies.boundingBox({ timeout: 10000 });
    await p.touchscreen.tap(kv.x + kv.width / 2, kv.y + kv.height / 2);
    await p.waitForTimeout(1200);
    const fleur = p.locator('[aria-label*="Fleur"], flt-semantics:has-text("Fleur")').last();
    const fv = await fleur.boundingBox({ timeout: 10000 });
    await p.touchscreen.tap(fv.x + fv.width / 2, fv.y + fv.height / 2);
    await p.waitForTimeout(1500);
    await p.screenshot({ path: 'schermen/14-bewerk-na-koppelen.png' });
    const ok = (await p.getByText('Fleur staat hier').count()) > 0;
    log.push('TEST koppelen in bewerkstand: ' + (ok ? 'OK' : 'niet gelukt'));
  } catch (e) {
    log.push('TEST koppelen in bewerkstand FOUT: ' + e.message.split('\n')[0]);
    await p.screenshot({ path: 'schermen/14-fout.png' });
  }
  await p.close();
}

writeFileSync('schermen/log.txt', log.join('\n') + '\n');
await browser.close();
