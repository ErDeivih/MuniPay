// Capturas reproducibles de MuniPay autoalojado (escritorio 1280x800 y móvil 390x844).
// Requisitos: servidor arrancado con `npm run dev` (o docker compose up) en BASE_URL,
// con la semilla demo disponible (usuario demo@munipay.local / DemoLocal2026!).
// Uso: npm run capturas
// Variables opcionales: BASE_URL (por defecto http://127.0.0.1:8080), CHROME_CHANNEL (por defecto chrome).

import { chromium } from 'playwright';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const root = path.resolve(__dirname, '..');
const outDir = path.join(root, 'docs', 'capturas');
const baseUrl = (process.env.BASE_URL || 'http://127.0.0.1:8080').replace(/\/+$/, '');
const demoEmail = process.env.DEMO_EMAIL || 'demo@munipay.local';
const demoPassword = process.env.DEMO_PASSWORD || 'DemoLocal2026!';
const channel = process.env.CHROME_CHANNEL || 'chrome';

async function enableSemantics(page) {
  await page.waitForSelector('flt-semantics-placeholder', { timeout: 30000 });
  for (let i = 0; i < 8; i++) {
    await page.evaluate(() => {
      const el = document.querySelector('flt-semantics-placeholder');
      if (el) el.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, view: window }));
    });
    await page.waitForTimeout(700);
    if ((await page.locator('flt-semantics').count()) > 0) return;
  }
}

async function hasText(page, text) {
  return page.evaluate(
    (t) => {
      if (document.body.innerText.includes(t)) return true;
      return Array.from(document.querySelectorAll('flt-semantics')).some((el) => (el.textContent || '').includes(t));
    },
    text,
  );
}

async function waitForText(page, text, timeout = 20000) {
  await page.waitForFunction(
    (t) => {
      if (document.body.innerText.includes(t)) return true;
      return Array.from(document.querySelectorAll('flt-semantics')).some((el) => (el.textContent || '').includes(t));
    },
    text,
    { timeout },
  );
}

async function capture(page, name) {
  const file = path.join(outDir, name);
  await page.waitForTimeout(900);
  await page.screenshot({ path: file, fullPage: false });
  console.log('Captura:', path.relative(root, file));
}

async function runViewport(browser, label, viewport) {
  const context = await browser.newContext({ viewport, deviceScaleFactor: 1 });
  const page = await context.newPage();
  const consoleErrors = [];
  page.on('pageerror', (err) => consoleErrors.push(err.message));

  await page.goto(baseUrl, { waitUntil: 'networkidle' });
  await page.waitForTimeout(2500);
  await enableSemantics(page);
  await waitForText(page, 'Iniciar Sesión');
  await capture(page, `login-${label}.png`);

  let loggedIn = false;
  for (let attempt = 0; attempt < 3 && !loggedIn; attempt++) {
    const email = page.getByLabel('Email');
    const password = page.getByLabel('Contraseña');
    await email.click();
    await email.fill('');
    await email.pressSequentially(demoEmail, { delay: 10 });
    await password.click();
    await password.fill('');
    await password.pressSequentially(demoPassword, { delay: 10 });
    await page.waitForTimeout(500);
    await page.getByText('Iniciar Sesión', { exact: true }).click();
    await page.waitForTimeout(2500);
    loggedIn = await hasText(page, 'Mis Equipos');
  }
  if (!loggedIn) throw new Error('No se pudo iniciar sesión con el usuario demo');
  await waitForText(page, 'Atlético Demo', 20000);
  await capture(page, `equipos-${label}.png`);

  await page.getByText('Atlético Demo', { exact: false }).first().click();
  await waitForText(page, 'Finanzas del Equipo', 25000);
  await waitForText(page, 'Recaudado', 20000);
  await capture(page, `inicio-${label}.png`);

  await page.getByRole('button', { name: /^Multas/ }).click();
  await page.waitForTimeout(2500);
  await capture(page, `multas-${label}.png`);

  await page.getByRole('button', { name: /^Pagos/ }).click();
  await page.waitForTimeout(2500);
  await capture(page, `pagos-${label}.png`);

  await page.getByRole('button', { name: /^Ajustes/ }).click();
  await page.waitForTimeout(2500);
  await capture(page, `ajustes-${label}.png`);

  if (consoleErrors.length) {
    console.warn(`Errores de página en ${label}:`, consoleErrors);
  }
  await context.close();
}

async function main() {
  fs.mkdirSync(outDir, { recursive: true });
  const health = await fetch(`${baseUrl}/api/health`).catch(() => null);
  if (!health || !health.ok) {
    throw new Error(`No hay servidor en ${baseUrl}. Arranca primero "npm run dev" (o "docker compose up") y reintenta.`);
  }
  const browser = await chromium.launch({ channel, headless: true });
  try {
    await runViewport(browser, '1280', { width: 1280, height: 800 });
    await runViewport(browser, '390', { width: 390, height: 844 });
  } finally {
    await browser.close();
  }
}

main().catch((error) => {
  console.error(error.message || error);
  process.exit(1);
});
