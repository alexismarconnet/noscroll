// Outils communs aux tests : ouvrir une page filtrée comme dans l'appli, et noter les résultats.
import { mkdirSync } from 'node:fs';
import { join } from 'node:path';
import playwright from 'playwright';
import { here, scripts, sites } from './lib.mjs';

const args = process.argv.slice(2);
const option = (name) => args.find((a) => a.startsWith(`--${name}=`))?.slice(name.length + 3);

export const only = args.filter((a) => !a.startsWith('--'));
export const browserName = option('browser') ?? 'webkit';
export const storageState = option('state');

const shots = join(here, 'captures');
mkdirSync(shots, { recursive: true });
export const shot = (page, name) => page.screenshot({ path: join(shots, `${name}.png`) }).catch(() => {});

// L'écran reste celui d'un iPhone : seul le navigateur annoncé change, comme dans Platform.swift.
const DESKTOP_USER_AGENT = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/26.1 Safari/605.1.15';

export const results = { passed: 0, failed: [], skipped: [] };
export function check(name, ok, detail = '') {
  if (ok) results.passed += 1;
  else results.failed.push(name);
  console.log(`  ${ok ? '✅' : '❌'} ${name}${detail !== '' ? ` (${detail})` : ''}`);
}
// Le site n'a pas donné de quoi vérifier : ce n'est ni un succès ni un échec, et ça se voit.
export function skip(name, reason) {
  results.skipped.push(name);
  console.log(`  ⏭️  ${name} : NON VÉRIFIÉ (${reason})`);
}

let browser;
export async function launch() {
  browser = await playwright[browserName].launch({ headless: !args.includes('--headed') });
  return `${browserName} ${browser.version()}`;
}
export const close = () => browser.close();

// Vrais sites seulement. Le moteur de Safari pour Linux se fige sur les vidéos de YouTube et de
// Snapchat, même sans aucun filtre. L'iPhone a un autre lecteur, et ces tests n'ont rien à lire.
const NO_VIDEO = `
  HTMLMediaElement.prototype.play = () => new Promise(() => {});
  Object.defineProperty(HTMLMediaElement.prototype, 'src', { get: () => '', set: () => {} });
  delete window.MediaSource;
  delete window.ManagedMediaSource;
  new MutationObserver(() => {
    for (const video of document.querySelectorAll('video[src], video[autoplay]')) {
      video.removeAttribute('autoplay');
      video.removeAttribute('src');
    }
    for (const source of document.querySelectorAll('video source')) source.remove();
  }).observe(document, { childList: true, subtree: true, attributes: true, attributeFilter: ['src', 'autoplay'] });`;

/**
 * Ouvre une page équipée des filtres d'un site.
 *   filtered  false = site brut, pour comparer
 *   on / off  interrupteurs à changer par rapport aux valeurs par défaut
 *   pages     fonction (chemin) => HTML : remplace le réseau par des pages factices
 *   delay     fonction (chemin) => ms : simule un réseau lent
 *   csp       en-tête Content-Security-Policy des pages factices
 */
export async function open(site, { filtered = true, on, off, pages, delay, csp } = {}) {
  const context = await browser.newContext({
    ...playwright.devices['iPhone 15'],
    ...(sites[site].width ? { userAgent: DESKTOP_USER_AGENT } : {}),
    locale: 'fr-FR',
    // Playwright a besoin de cette permission sur les vrais sites. Elle est retirée quand on teste
    // justement un site verrouillé.
    bypassCSP: !csp,
    storageState,
  });
  if (site === 'youtube') {
    // Équivaut à toucher « Tout refuser » sur l'écran des cookies.
    await context.addCookies([{ name: 'SOCS', value: 'CAI', domain: '.youtube.com', path: '/' }]);
  }
  if (pages) {
    await context.route('**/*', async (route) => {
      const { pathname } = new URL(route.request().url());
      if (delay) await new Promise((resolve) => { setTimeout(resolve, delay(pathname)); });
      await route.fulfill({
        contentType: 'text/html; charset=utf-8',
        headers: csp ? { 'content-security-policy': csp } : {},
        body: `<!doctype html><html><head><meta name="viewport" content="width=device-width"></head><body>${pages(pathname)}</body></html>`,
      }).catch(() => {});
    });
  }
  if (!pages) await context.addInitScript(NO_VIDEO);
  if (filtered) {
    const { start, end } = scripts(site, { on, off });
    // Comme WKUserScript : cadre principal seulement, le JS une fois le document lu.
    await context.addInitScript(`if (window === window.top) {
      ${start}
      const run = () => { ${end} };
      if (document.readyState === 'loading') document.addEventListener('DOMContentLoaded', run);
      else run();
    }`);
  }
  const page = await context.newPage();
  page.on('pageerror', (error) => {
    if (pages) check('aucune erreur JavaScript', false, error.message);
  });
  return page;
}
export const done = (page) => page.context().close();

// Un élément de hauteur nulle ou caché ne compte pas : c'est ainsi que les Reels du fil disparaissent.
export const visible = (page, selector) => page.evaluate((s) => [...document.querySelectorAll(s)].filter((e) => {
  const box = e.getBoundingClientRect();
  return box.width > 0 && box.height > 0 && getComputedStyle(e).visibility === 'visible';
}).length, selector);
export const total = (page, selector) => page.evaluate((s) => document.querySelectorAll(s).length, selector);
export const path = (page) => new URL(page.url()).pathname;
export const push = (page, address) => page.evaluate((a) => { history.pushState({}, '', a); }, address);

/** Attend qu'une condition devienne vraie (au plus `timeout` ms). Renvoie son dernier état. */
export async function eventually(condition, timeout = 5000) {
  const end = Date.now() + timeout;
  for (;;) {
    const ok = await Promise.resolve().then(condition).catch(() => false);
    if (ok || Date.now() > end) return Boolean(ok);
    await new Promise((resolve) => { setTimeout(resolve, 50); });
  }
}
/** Vérifie qu'une condition reste vraie pendant toute la durée. */
export async function stays(condition, duration = 1200) {
  const end = Date.now() + duration;
  while (Date.now() < end) {
    if (!(await Promise.resolve().then(condition).catch(() => false))) return false;
    await new Promise((resolve) => { setTimeout(resolve, 100); });
  }
  return true;
}
