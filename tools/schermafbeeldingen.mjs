// Maakt schermafbeeldingen van de demostand en test de belangrijkste handelingen met een echte "vinger".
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
  page.on('console', (m) => { if (m.type() === 'error') log.push(`[${q}] error: ${m.text().slice(0, 300)}`); });
  page.on('pageerror', (e) => log.push(`[${q}] PAGEERROR ${e.message}`));
  await page.goto(basis + '?demo' + q, { waitUntil: 'networkidle' });
  await page.waitForTimeout(6000);
  return page;
}

// Tik met een vinger op het midden van een element (gevonden via de toegankelijkheidslaag)
async function tik(p, locator) {
  const vak = await locator.boundingBox({ timeout: 10000 });
  if (!vak) throw new Error('niet zichtbaar');
  await p.touchscreen.tap(vak.x + vak.width / 2, vak.y + vak.height / 2);
  await p.waitForTimeout(1500);
}

async function test(naam, q, stappen) {
  const p = await open(q);
  try {
    const uitslag = await stappen(p);
    log.push(`TEST ${naam}: ${uitslag}`);
  } catch (e) {
    log.push(`TEST ${naam} FOUT: ${e.message.split('\n')[0]}`);
    await p.screenshot({ path: `schermen/fout-${naam.replace(/\s+/g, '-')}.png` });
  }
  await p.close();
}

const schermen = [
  ['01-home', ''],
  ['02-stalbord', '&tab=1&tijd=ochtend'],
  ['02b-stalbord-middag', '&tab=1&tijd=middag'],
  ['06-diensten', '&tab=2'],
  ['07-beheer', '&tab=3'],
];
for (const [naam, q] of schermen) {
  const p = await open(q);
  await p.screenshot({ path: `schermen/${naam}.png` });
  if (naam === '02-stalbord') {
    await p.mouse.wheel(0, 700);
    await p.waitForTimeout(1200);
    await p.screenshot({ path: 'schermen/02a-stalbord-verder.png' });
  }
  await p.close();
}

await test('vrije stal vullen', '&tab=1&tijd=ochtend', async (p) => {
  await p.mouse.wheel(0, 1300);
  await p.waitForTimeout(1200);
  await tik(p, p.getByRole('button', { name: 'Stal 4, vrij' }).first());
  await p.screenshot({ path: 'schermen/11-kies-paard.png' });
  await tik(p, p.locator('[aria-label*="Fleur"], flt-semantics:has-text("Fleur")').last());
  await p.screenshot({ path: 'schermen/12-na-koppelen.png' });
  const ok = (await p.getByRole('button', { name: /Fleur, stal 4/ }).count()) > 0;
  return ok ? 'OK' : 'Fleur niet in stal 4';
});

await test('paardenkaart openen', '&tab=1&tijd=ochtend', async (p) => {
  await tik(p, p.getByRole('button', { name: /^Bella, stal 1/ }).first());
  await p.screenshot({ path: 'schermen/13-paardenkaart.png' });
  await tik(p, p.getByRole('button', { name: 'Paard bewerken' }).first());
  await p.screenshot({ path: 'schermen/14-formulier.png' });
  await p.mouse.wheel(0, 500);
  await p.waitForTimeout(1000);
  await p.screenshot({ path: 'schermen/14b-formulier-verder.png' });
  return (await p.getByText(/bewerken/).count()) > 0 ? 'OK' : 'formulier niet gezien';
});

await test('stal indelen', '&tab=3', async (p) => {
  await p.mouse.wheel(0, 900);
  await p.waitForTimeout(1200);
  await tik(p, p.getByRole('button', { name: /Stal indelen/ }).last());
  await p.screenshot({ path: 'schermen/15-indelen.png' });
  const voor = await p.getByRole('button', { name: /^Stal \d+/ }).count();
  await tik(p, p.getByRole('button', { name: 'Box rechts' }).first());
  const na = await p.getByRole('button', { name: /^Stal \d+/ }).count();
  await tik(p, p.getByRole('button', { name: /^Stal 1, Bella/ }).first());
  await p.screenshot({ path: 'schermen/16-stal-aanpassen.png' });
  await tik(p, p.getByRole('textbox', { name: /Naam/ }).first());
  await p.keyboard.type('Hengstenbox');
  await p.waitForTimeout(500);
  await tik(p, p.getByRole('button', { name: 'Opslaan' }).first());
  await p.screenshot({ path: 'schermen/17-na-aanpassen.png' });
  const naam = (await p.getByRole('button', { name: /Stal 1 · Hengstenbox/ }).count()) > 0;
  return `boxen ${voor} -> ${na}, naam ${naam ? 'OK' : 'niet gezien'}`;
});

await test('stal lang indrukken', '&tab=1&tijd=ochtend', async (p) => {
  const vak = await p.getByRole('button', { name: /^Bella, stal 1/ }).first().boundingBox({ timeout: 10000 });
  await p.mouse.move(vak.x + vak.width / 2, vak.y + 40);
  await p.mouse.down();
  await p.waitForTimeout(900);
  await p.mouse.up();
  await p.waitForTimeout(1500);
  await p.screenshot({ path: 'schermen/18-lang-indrukken.png' });
  return (await p.getByText(/aanpassen/).count()) > 0 ? 'OK' : 'blad niet gezien';
});

await test('maandoverzicht', '&tab=3', async (p) => {
  await tik(p, p.getByRole('button', { name: /Volledig maandoverzicht/ }).first());
  await p.screenshot({ path: 'schermen/19-maandoverzicht.png' });

  await p.mouse.wheel(0, 800);
  await p.waitForTimeout(1000);
  await p.screenshot({ path: 'schermen/19b-maandoverzicht-verder.png' });
  return (await p.getByText(/Per persoon/).count()) > 0 ? 'OK' : 'niet gezien';
});

await test('agendalog', '&tab=3', async (p) => {
  await tik(p, p.getByRole('button', { name: /Agendalog/ }).first());
  await p.screenshot({ path: 'schermen/20-agendalog.png' });
  return (await p.getByText(/nam over van/).count()) > 0 ? 'OK' : 'niet gezien';
});

await test('verdeling en stalgenoten', '&tab=3', async (p) => {
  await p.screenshot({ path: 'schermen/21-beheer-verdeling.png' });
  for (let i = 0; i < 6 && (await p.getByRole('button', { name: /Stalgenoten beheren/ }).count()) === 0; i++) {
    await p.mouse.move(195, 600);
    await p.mouse.wheel(0, 500);
    await p.waitForTimeout(700);
  }
  await tik(p, p.getByRole('button', { name: /Stalgenoten beheren/ }).first());
  await p.screenshot({ path: 'schermen/22-stalgenoten.png' });
  await tik(p, p.getByText('Eva').first());
  await p.screenshot({ path: 'schermen/23-stalgenoot-bewerken.png' });
  return (await p.getByText(/Bijrijder van/).count()) > 0 ? 'OK' : 'blad niet gezien';
});

await test('delen als afbeelding', '&tab=3', async (p) => {
  await tik(p, p.getByRole('button', { name: /Volledig maandoverzicht/ }).first());
  await tik(p, p.getByRole('button', { name: /Delen als afbeelding/ }).first());
  await p.waitForTimeout(2500);
  await p.screenshot({ path: 'schermen/24-delen.png' });
  return (await p.getByRole('button', { name: /^Delen$/ }).count()) > 0 ? 'OK' : 'knop niet klaar';
});

await test('teststal en platform', '&stal=nero&tab=3', async (p) => {
  await p.screenshot({ path: 'schermen/25-teststal-beheer.png' });
  const naam = (await p.getByText('Stal Nero').count()) > 0;
  await tik(p, p.getByRole('button', { name: 'Platform' }).first());
  await p.screenshot({ path: 'schermen/26-platform.png' });
  await tik(p, p.getByRole('button', { name: /Stal Nero instellen/ }).first());
  await p.screenshot({ path: 'schermen/27-stal-instellen.png' });
  return `teststal ${naam ? 'OK' : 'niet gezien'}, platform ${(await p.getByText(/Functies/).count()) > 0 ? 'OK' : 'niet gezien'}`;
});

// Laptopindeling
const laptop = await browser.newContext({ viewport: { width: 1440, height: 900 }, deviceScaleFactor: 1 });
for (const [naam, q] of [['L1-home', ''], ['L2-stalbord', '&tab=1'], ['L3-diensten', '&tab=2'], ['L4-beheer', '&tab=3']]) {
  const p = await laptop.newPage();
  p.on('pageerror', (e) => log.push(`[laptop ${q}] PAGEERROR ${e.message}`));
  await p.goto(basis + '?demo' + q, { waitUntil: 'networkidle' });
  await p.waitForTimeout(6000);
  await p.screenshot({ path: `schermen/${naam}.png` });
  if (naam === 'L2-stalbord') {
    await p.mouse.click(420, 330);
    await p.waitForTimeout(1500);
    await p.screenshot({ path: 'schermen/L2b-paardenkaart.png' });
  }
  if (naam === 'L4-beheer') {
    await p.mouse.wheel(0, 800);
    await p.waitForTimeout(1200);
    await p.screenshot({ path: 'schermen/L4b-beheer-verder.png' });
  }
  await p.close();
}

writeFileSync('schermen/log.txt', log.join('\n') + '\n');
await browser.close();
