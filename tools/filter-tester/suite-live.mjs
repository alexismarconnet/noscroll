// Tests sur les vrais sites. Ils disent si les sélecteurs correspondent encore au HTML d'aujourd'hui.
import { sites } from './lib.mjs';
import { check, done, eventually, open, path, push, shot, skip, stays, storageState, total, visible } from './harness.mjs';

const SCREEN = '#noscroll-screen';
const SHORT_LINKS = 'a[href*="/shorts/"]';
const REEL_LINKS = 'a[href^="/"][href*="/reel/"], a[href^="/"][href*="/reels/"]';

async function load(page, url, scroll = 0) {
  await page.goto(url, { waitUntil: 'domcontentloaded', timeout: 45000 });
  await page.waitForTimeout(4000);
  for (let i = 0; i < scroll; i += 1) {
    await page.evaluate(() => scrollBy(0, 2500));
    await page.waitForTimeout(800);
  }
}

// Google demande parfois un captcha aux machines de GitHub : on ne peut alors rien vérifier.
const CAPTCHA = 'Google demande un captcha à cette machine';
const isCaptcha = (page) => /^https:\/\/www\.google\.com\/sorry\//.test(page.url());

export async function testYouTube() {
  console.log('\nYouTube (vrai site)');
  const search = `${sites.youtube.home}results?search_query=chat+drole+shorts`;

  const before = await open('youtube', { filtered: false });
  await load(before, search, 4);
  const shortsBefore = await visible(before, SHORT_LINKS);
  const id = await before.evaluate(() => document.querySelector('a[href*="/shorts/"]')?.getAttribute('href').match(/\/shorts\/([\w-]+)/)?.[1]);
  await before.evaluate(() => scrollTo(0, 0));
  await shot(before, 'youtube-avant');
  await done(before);
  if (!id) {
    skip('YouTube', 'le site n’a montré aucun Short sans filtre : rien à comparer');
    return;
  }

  const page = await open('youtube');
  await load(page, search, 4);
  const hidden = await total(page, SHORT_LINKS);
  check('recherche : des Shorts sont dans la page, aucun n’est visible',
    hidden > 0 && (await visible(page, SHORT_LINKS)) === 0, `${shortsBefore} visibles sans filtre, ${hidden} masqués avec`);
  check('onglet Shorts masqué', (await total(page, '.pivot-shorts')) > 0 && (await visible(page, '.pivot-shorts')) === 0);
  check('les vidéos normales restent visibles', (await visible(page, 'a[href*="/watch"]')) > 0);
  await page.evaluate(() => scrollTo(0, 0));
  await shot(page, 'youtube-apres');

  const isWatch = () => {
    const url = new URL(page.url());
    return url.pathname === '/watch' && url.searchParams.get('v') === id;
  };
  // YouTube renvoie certains visiteurs de /watch vers /shorts : l'écran de blocage est alors attendu.
  let refusals = 0;
  page.on('response', (r) => {
    if (r.request().isNavigationRequest() && r.status() === 303 && r.url().includes('/watch')) refusals += 1;
  });
  const isSettled = async () => isWatch() || (refusals > 0 && (await visible(page, SCREEN)) === 1);
  const checkShort = async (name) => {
    const ok = await eventually(async () => isCaptcha(page) || isSettled(), 20000);
    if (isCaptcha(page)) return skip(name, CAPTCHA);
    check(name, ok, refusals ? `YouTube a refusé ${refusals} fois, ${page.url()}` : page.url());
    return check('… et la page ne bouge plus ensuite', await stays(isSettled, 5000), page.url());
  };
  await page.goto(`${sites.youtube.home}shorts/${id}`, { waitUntil: 'commit' }).catch(() => {});
  await checkShort('/shorts/ID (chargement complet) → vidéo normale, ou blocage si YouTube refuse');
  await load(page, sites.youtube.home);
  refusals = 0;
  await push(page, `/shorts/${id}`).catch(() => {});
  await checkShort('/shorts/ID (navigation interne) → vidéo normale, ou blocage si YouTube refuse');

  await load(page, `${sites.youtube.home}@MrBeast`);
  const tabs = await page.evaluate(() => [...document.querySelectorAll('yt-tab-shape')]
    .filter((e) => e.getClientRects().length > 0).map((e) => e.textContent.trim()));
  check('chaîne : onglet Shorts masqué, les autres visibles',
    tabs.length > 1 && !tabs.some((t) => /^shorts$/i.test(t)), tabs.join(', '));
  check('chaîne : aucun Short visible', (await visible(page, SHORT_LINKS)) === 0);
  await done(page);

  const watch = `${sites.youtube.home}watch?v=dQw4w9WgXcQ`;
  const RELATED = 'ytm-item-section-renderer[section-identifier="related-items"]';
  const APP = 'a[href^="vnd.youtube:"]';
  const plain = await open('youtube', { off: ['ytAppButton'] });
  await load(plain, watch, 2);
  const seen = { related: await visible(plain, RELATED), app: await visible(plain, APP) };
  await done(plain);
  const calm = await open('youtube', { on: ['ytRelated'] });
  await load(calm, watch, 2);
  if (seen.related) check('option suggestions : liste masquée sous la vidéo', (await visible(calm, RELATED)) === 0);
  else skip('option suggestions', 'YouTube n’en a pas affiché');
  if (seen.app) check('bouton « Ouvrir app » masqué', (await visible(calm, APP)) === 0);
  else skip('bouton « Ouvrir app »', 'YouTube ne l’a pas affiché');
  await done(calm);
}

export async function testInstagram() {
  console.log(`\nInstagram (vrai site, ${storageState ? 'connecté' : 'non connecté'})`);
  const { home } = sites.instagram;
  let page = await open('instagram');
  await load(page, home, storageState ? 5 : 0);
  await shot(page, 'instagram-apres');
  check('les filtres sont chargés', await page.evaluate(() => Boolean(window.NoScroll && document.getElementById('noscroll-style'))));
  check('aucun lien Reels visible', (await visible(page, REEL_LINKS)) === 0, `${await total(page, REEL_LINKS)} masqués`);
  const openApp = page.getByText('Ouvrir Instagram', { exact: true });
  if (await openApp.count()) check('bouton « Ouvrir Instagram » masqué', !(await openApp.first().isVisible()));
  else skip('bouton « Ouvrir Instagram »', 'le site ne l’a pas proposé');
  if (storageState) {
    check('le fil montre encore des publications', (await visible(page, 'article')) > 0);
  } else {
    // Par le même chemin que dans l'appli : Instagram refuse l'adresse directe aux machines de GitHub.
    const hasForm = async () => (await visible(page, 'input[type="password"]')) > 0;
    await page.getByText('Refuser les cookies optionnels').first().click({ timeout: 5000 }).catch(() => {});  // en Europe seulement
    if (!(await hasForm())) await page.getByText('Se connecter', { exact: true }).first().click({ timeout: 10000 }).catch(() => {});
    check('« Se connecter » ouvre le formulaire', (await eventually(hasForm, 20000)) && (await visible(page, SCREEN)) === 0, path(page));
    skip('fil, messages et stories', 'il faut un compte : voir --state dans le README');
  }
  await load(page, `${home}reels/`);
  if (path(page).startsWith('/reels')) {
    check('/reels/ : écran de blocage', (await visible(page, SCREEN)) === 1);
  } else {
    skip('/reels/', `Instagram renvoie vers ${path(page)} avant l’ouverture`);
  }
  await done(page);
}

export async function testSnapchat() {
  console.log(`\nSnapchat (vrai site, ${storageState ? 'connecté' : 'non connecté'})`);
  const page = await open('snapchat');
  await load(page, sites.snapchat.home);
  if (storageState) {
    await page.waitForTimeout(10000);
  } else {
    // Champ « Nom d'utilisateur » (les autres champs sont ceux de la recherche). Le site est lent à s'ouvrir.
    check('le formulaire de connexion est affiché',
      await eventually(async () => (await visible(page, 'input[type="text"]')) > 0, 40000));
    skip('chat', 'il faut un compte');
  }
  check('Snapchat ne refuse pas le navigateur', (await visible(page, SCREEN)) === 0);
  await shot(page, 'snapchat-apres');
  await load(page, 'https://www.snapchat.com/spotlight');
  check('/spotlight : écran de blocage', (await visible(page, SCREEN)) === 1);
  await done(page);
}

export async function testGoogleLogin() {
  console.log('\nConnexion Google (page seulement, aucun identifiant)');
  const page = await open('youtube');
  await load(page, 'https://accounts.google.com/ServiceLogin?service=youtube&continue=https%3A%2F%2Fm.youtube.com%2F');
  check('Google affiche son formulaire de connexion', (await visible(page, 'input[name="identifier"]')) > 0, path(page));
  skip('connexion complète', 'Google peut encore refuser après la saisie : à essayer sur l’iPhone');
  await done(page);
}
