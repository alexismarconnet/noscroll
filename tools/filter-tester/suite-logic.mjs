// Tests sans réseau : cohérence des fichiers, table d'adresses, comportement sur pages factices.
import { cases, config, feedPage, read, sites } from './lib.mjs';
import { check, done, eventually, open, path, push, stays, total, visible } from './harness.mjs';

const SCREEN = '#noscroll-screen';

// --------------------------------------------------------------- Cohérence des fichiers
export async function testFiles() {
  console.log('\nCohérence de sites.json, des CSS et des JS');
  for (const [name, site] of Object.entries(sites)) {
    const ids = new Set(site.filters.map((f) => f.id));
    const inCSS = [...read(`${name}.css`).matchAll(/\/\*\s*@filtre\s+(\w+)\s*\*\//g)].map((m) => m[1]);
    const inJS = [...read(`${name}.js`).matchAll(/(?:^\s{4}filter: |NS\.onChange\()'(\w+)'/gm)].map((m) => m[1]);
    const inRules = site.rules.map((r) => r.filter);
    const used = [...inCSS, ...inJS, ...inRules];
    check(`${name} : chaque filtre utilisé existe dans sites.json`,
      used.every((id) => ids.has(id)), used.filter((id) => !ids.has(id)).join(', '));
    check(`${name} : chaque interrupteur agit sur quelque chose`,
      [...ids].every((id) => used.includes(id)), [...ids].filter((id) => !used.includes(id)).join(', '));
    check(`${name} : chaque règle bloque ou redirige, avec une adresse valide`,
      site.rules.every((r) => Boolean(r.block) !== Boolean(r.redirect) && new RegExp(r.pattern) && new RegExp(r.except ?? '')));
    check(`${name} : l'accueil n'est pas bloqué par ses propres règles`,
      site.rules.every((r) => !new URL(site.home).pathname.match(r.pattern)));
  }
}

// --------------------------------------------------------------- Table d'adresses
export async function testRules() {
  console.log(`\nTable d'adresses (${cases.verdicts.length} cas, les mêmes que pour le Swift)`);
  const page = await open('instagram', { filtered: false, pages: () => '' });
  await page.goto('https://www.instagram.com/');
  const wrong = [];
  for (const item of cases.verdicts) {
    const answer = await page.evaluate(({ settings, code, url }) => {
      window.__NOSCROLL__ = settings;
      delete window.NoScroll;
      new Function(code)();
      const v = window.NoScroll.verdict(url);
      return v ? v.redirect ?? 'block' : 'allow';
    }, { settings: config(item.site, item), code: read('common.js'), url: item.url });
    if (answer !== item.expect) wrong.push(`${item.url} → ${answer} au lieu de ${item.expect}`);
  }
  check('toutes les adresses donnent la réponse attendue', wrong.length === 0, wrong.join(' ; '));
  await done(page);
}

// --------------------------------------------------------------- Instagram factice
const instagram = (where) => `
  <nav><a id="home" href="/">Accueil</a><a id="nav-reels" href="/reels/">Reels</a>
    <a id="nav-explore" href="/explore/">Explorer</a><a id="tab-reels" href="/marie/reels/">Reels</a>
    <a id="absolute" href="https://www.instagram.com/reel/ZZZ/">lien complet</a></nav>
  <article id="photo"><a href="/marie/">marie</a><a href="/p/AAA/">photo</a></article>
  <article id="music"><a href="/marie/">marie</a><a href="/p/MMM/">photo</a><a id="audio" href="/reels/audio/9/">♫ titre</a></article>
  <article id="reel"><a href="/paul/">paul</a><a href="/paul/reel/BBB/">vidéo</a><video id="video"></video></article>
  <script>window.reelSeenWhileLoading = document.getElementById('reel').getBoundingClientRect().height > 0;</script>
  <button id="open-app">Ouvrir Instagram</button><a id="store" href="https://apps.apple.com/app/instagram/id1">App Store</a>
  <button id="login">Se connecter</button><input id="field"><div id="editor" contenteditable><p>message</p></div>
  <p id="where">${where}</p>`;

export async function testInstagramPages() {
  console.log('\nInstagram (pages factices)');
  const home = 'https://www.instagram.com/';
  let page = await open('instagram', { pages: instagram });
  await page.goto(home);
  check('le Reel du fil n’apparaît pas, même un instant, au chargement',
    (await page.evaluate(() => window.reelSeenWhileLoading)) === false);
  check('la largeur d’écran reste celle de l’iPhone', (await page.evaluate(() => innerWidth)) < 500);
  check('liens et onglets Reels masqués', (await visible(page, '#nav-reels, #tab-reels, #absolute')) === 0);
  check('publication Reel masquée en entier dans le fil', (await visible(page, '#reel')) === 0);
  check('photo, photo en musique, accueil et Explorer visibles',
    (await visible(page, '#photo, #music, #home, #nav-explore')) === 4);
  check('bouton « Ouvrir Instagram » et App Store masqués, « Se connecter » visible',
    await eventually(async () => (await visible(page, '#open-app, #store')) === 0 && (await visible(page, '#login')) === 1));
  const selectable = (selector) => page.evaluate((s) => {
    const style = getComputedStyle(document.querySelector(s));
    return (style.webkitUserSelect || style.userSelect) !== 'none';
  }, selector);
  check('comme dans une appli : texte non sélectionnable, sauf là où on écrit',
    !(await selectable('#where')) && !(await selectable('#photo')) && (await selectable('#field')) && (await selectable('#editor p')));
  await page.evaluate(() => document.body.insertAdjacentHTML('beforeend', '<article id="late"><a href="/reel/DDD/">vidéo</a></article>'));
  check('Reel ajouté pendant le défilement masqué aussitôt', (await visible(page, '#late')) === 0);

  for (const address of ['/reels/', '/reel/BBB/', '/paul/reel/BBB/', '/marie/reels/']) {
    await push(page, address);
    check(`${address} (navigation interne) : écran de blocage`, await eventually(async () => (await visible(page, SCREEN)) === 1));
    await page.getByRole('button', { name: 'Retour' }).click();
    check(`${address} : « Retour » ramène à la page d’avant`,
      await eventually(async () => path(page) === '/' && (await visible(page, SCREEN)) === 0));
  }
  await page.goForward();
  check('avancer de nouveau vers le Reel : bloqué', await eventually(async () => (await visible(page, SCREEN)) === 1));
  await page.goBack();
  await eventually(async () => (await visible(page, SCREEN)) === 0);
  await page.evaluate(() => { history.replaceState({}, '', '/reels/EEE/'); });
  check('replaceState vers un Reel : bloqué', await eventually(async () => (await visible(page, SCREEN)) === 1));
  await page.evaluate(() => { document.body.innerHTML = '<p>le site redessine sa page</p>'; });
  check('l’écran de blocage résiste quand le site redessine la page', await stays(async () => (await visible(page, SCREEN)) === 1));
  await page.getByRole('button', { name: 'Accueil' }).click();
  check('« Accueil » ramène à l’accueil', await eventually(async () => path(page) === '/'
    && (await visible(page, SCREEN)) === 0 && (await visible(page, '#photo')) === 1));
  await done(page);

  // Vidéos : jamais de son derrière l'écran de blocage.
  page = await open('instagram', { pages: instagram });
  await page.goto(home);
  const play = () => page.evaluate(() => { document.getElementById('video').play().catch(() => {}); });
  const paused = () => page.evaluate(() => document.getElementById('video').paused);
  await play();
  check('hors blocage, une vidéo peut se lire', (await paused()) === false);
  // Tout se joue dans la même instruction : le contrôle périodique n'a pas le temps d'aider.
  const instant = await page.evaluate(() => {
    history.pushState({}, '', '/reel/BBB/');
    return { screen: Boolean(document.getElementById('noscroll-screen')), paused: document.getElementById('video').paused };
  });
  check('le blocage est immédiat, sans attendre le contrôle périodique', instant.screen);
  check('au blocage, la vidéo est mise en pause aussitôt', instant.paused);
  check('le site ne peut pas la relancer derrière l’écran, même un instant', await page.evaluate(() => new Promise((resolve) => {
    const video = document.getElementById('video');
    video.addEventListener('play', () => setTimeout(() => resolve(video.paused), 0), { once: true });
    setTimeout(() => resolve(false), 2000); // elle jouait déjà : l'événement ne viendra pas
    video.play().catch(() => {});
  })));
  await page.goBack();
  await eventually(async () => (await visible(page, SCREEN)) === 0);
  await play();
  check('après le retour, la lecture remarche', (await paused()) === false);
  await done(page);

  // Un post vidéo ouvert seul ne doit jamais donner une page blanche.
  page = await open('instagram', { pages: () => '<article id="post"><a href="/paul/reel/BBB/">date</a><a href="/reels/audio/1/">son</a><p>texte</p></article>' });
  await page.goto(`${home}p/AAA/`);
  check('post vidéo ouvert seul (/p/) : visible et non bloqué',
    (await visible(page, '#post')) === 1 && (await stays(async () => (await visible(page, SCREEN)) === 0)));
  await done(page);

  // Réseau lent : « Retour » doit revenir à la page précédente, pas à l'accueil.
  let slow = false;
  page = await open('instagram', { pages: instagram, delay: () => (slow ? 2500 : 0) });
  await page.goto(`${home}marie/`);
  await page.goto(`${home}reels/`);
  check('/reels/ (chargement complet) : bloqué', await eventually(async () => (await visible(page, SCREEN)) === 1));
  slow = true;
  await page.getByRole('button', { name: 'Retour' }).click();
  await eventually(async () => path(page) !== '/reels/', 9000);
  check('réseau lent : « Retour » va bien à la page précédente',
    path(page) === '/marie/' && (await stays(() => path(page) === '/marie/', 3500)), path(page));
  await done(page);

  // Un site qui a gardé une copie de pushState avant l'arrivée des filtres.
  page = await open('instagram', { pages: () => `<script>window.savedPush = history.pushState.bind(history);</script>${instagram('/')}` });
  await page.goto(home);
  await page.evaluate(() => { window.savedPush({}, '', '/reels/'); });
  check('navigation cachée aux filtres : rattrapée par le contrôle périodique',
    await eventually(async () => (await visible(page, SCREEN)) === 1, 2000));
  await done(page);

  // Le vrai Instagram et YouTube interdisent innerHTML et les styles ajoutés.
  page = await open('instagram', { pages: instagram, csp: "script-src 'unsafe-inline' 'unsafe-eval'; style-src 'none'; require-trusted-types-for 'script'" });
  await page.goto(home);
  check('site très verrouillé (CSP) : les Reels sont masqués quand même',
    (await visible(page, '#nav-reels, #tab-reels, #reel')) === 0 && (await visible(page, '#photo, #home')) === 2);
  await push(page, '/reels/');
  check('site très verrouillé (CSP) : l’écran de blocage s’affiche et couvre tout',
    await eventually(() => page.evaluate((s) => {
      const box = document.querySelector(s)?.getBoundingClientRect();
      return Boolean(box) && box.width >= innerWidth && box.height >= innerHeight;
    }, SCREEN)));
  await done(page);

  page = await open('instagram', { pages: instagram, off: ['igAppButton'] });
  await page.goto(home);
  check('interrupteur « Ouvrir Instagram » coupé : le bouton revient', await stays(async () => (await visible(page, '#open-app, #store')) === 2, 500));
  await done(page);

  page = await open('instagram', { pages: instagram, off: ['igReels'] });
  await page.goto(home);
  await push(page, '/reels/');
  check('interrupteur Reels coupé : tout revient et rien n’est bloqué',
    (await visible(page, '#nav-reels, #tab-reels, #reel, #audio')) === 4 && (await stays(async () => (await visible(page, SCREEN)) === 0)));
  await done(page);

  page = await open('instagram', { pages: instagram, on: ['igExplore'] });
  await page.goto(home);
  check('interrupteur Explorer : lien masqué', (await visible(page, '#nav-explore')) === 0);
  await page.goto(`${home}explore/`);
  check('interrupteur Explorer : page bloquée', await eventually(async () => (await visible(page, SCREEN)) === 1));
  await page.goto(`${home}explore/search/`);
  check('interrupteur Explorer : la recherche reste permise', await stays(async () => (await visible(page, SCREEN)) === 0));
  await done(page);
}

// --------------------------------------------------------------- Fil Instagram, défilement rapide
export async function testInstagramFeed() {
  const home = 'https://www.instagram.com/';
  const onScreen = (page, kind) => page.evaluate((k) => [...document.querySelectorAll(`article[data-kind="${k}"]`)].filter((a) => {
    const box = a.getBoundingClientRect();
    return box.height > 0 && getComputedStyle(a).visibility === 'visible' && box.bottom > 0 && box.top < innerHeight;
  }).map((a) => Number(a.dataset.index)), kind);
  const wait = (ms) => new Promise((resolve) => { setTimeout(resolve, ms); });

  for (const wrapped of [false, true]) {
    console.log(`\nFil Instagram (liste factice, publications ${wrapped ? 'emballées' : 'directes'})`);
    const page = await open('instagram', { pages: () => `<script>window.FEED = { wrapped: ${wrapped} };</script>${feedPage}` });
    await page.goto(home);
    let stops = 0;
    let empty = 0;
    let reels = 0;
    for (let i = 1; i <= 60; i += 1) {
      await page.evaluate(() => { scrollBy(0, 1800); });
      await wait(40);
      reels += (await onScreen(page, 'reel')).length;
      if (i % 6 === 0) {
        stops += 1;
        if (!(await eventually(async () => (await onScreen(page, 'photo')).length > 0, 2500))) empty += 1;
      }
    }
    check('défilement rapide : le fil ne se vide jamais', empty === 0, `${empty} écrans vides sur ${stops} arrêts`);
    check('défilement rapide : aucun Reel n’apparaît', reels === 0, reels);

    // On remonte tout, puis on descend doucement : chaque photo doit passer à l'écran, dans l'ordre.
    await page.evaluate(() => { scrollTo(0, 0); });
    await wait(300);
    const seen = new Set();
    for (let i = 0; i < 70; i += 1) {
      for (const index of await onScreen(page, 'photo')) seen.add(index);
      await page.evaluate(() => { scrollBy(0, 250); });
      await wait(25);
    }
    const photos = await page.evaluate(() => [...document.querySelectorAll('article[data-kind="photo"]')].map((a) => Number(a.dataset.index)));
    const missed = photos.filter((index) => index < Math.max(...seen) && !seen.has(index));
    check('défilement lent : aucune photo n’est sautée', seen.size > 10 && missed.length === 0, `${seen.size} photos vues, ${missed.length} sautées`);
    await done(page);
  }

  // Trois fournées de Reels de suite : sans aide, le fil s'arrêterait là, sans rien à l'écran.
  const page = await open('instagram', { pages: () => feedPage });
  await page.goto(home);
  const last = () => page.evaluate(() => Math.max(...[...document.querySelectorAll('article[data-kind="photo"]')].map((a) => Number(a.dataset.index))));
  await eventually(async () => { await page.evaluate(() => { scrollTo(0, document.documentElement.scrollHeight); }); return (await last()) >= 30; }, 8000);
  await page.evaluate(() => { scrollTo(0, document.documentElement.scrollHeight); });
  check('fournées de Reels seulement : la suite se charge toute seule', await eventually(async () => (await last()) >= 72, 8000), await last());
  await done(page);
}

// --------------------------------------------------------------- YouTube factice
// Structure relevée sur le vrai site mobile en décembre 2026.
const youtube = (where) => `
  <style>body *{display:block}</style>
  <a id="app" href="vnd.youtube://m.youtube.com/watch?v=1">Ouvrir app</a>
  <ytm-chip-cloud-chip-renderer id="chip-all">Tout</ytm-chip-cloud-chip-renderer>
  <ytm-chip-cloud-chip-renderer id="chip-shorts"> Shorts </ytm-chip-cloud-chip-renderer>
  <yt-tab-shape id="tab-videos">Vidéos</yt-tab-shape><yt-tab-shape id="tab-shorts">Shorts</yt-tab-shape>
  <ytm-rich-grid-renderer id="feed">
    <ytm-rich-item-renderer id="normal"><a href="/watch?v=1">vidéo</a></ytm-rich-item-renderer>
    <ytm-rich-item-renderer id="short-item"><a href="/shorts/aaa">court</a></ytm-rich-item-renderer>
    <ytm-rich-section-renderer id="short-section"><h2>Shorts</h2><a href="/shorts/bbb">court</a></ytm-rich-section-renderer>
  </ytm-rich-grid-renderer>
  <grid-shelf-view-model id="shelf"><h2>Shorts</h2><ytm-shorts-lockup-view-model id="lockup"><a href="/shorts/ccc">court</a></ytm-shorts-lockup-view-model></grid-shelf-view-model>
  <ytm-video-with-context-renderer id="result"><a href="/watch?v=2">vidéo</a></ytm-video-with-context-renderer>
  <ytm-video-with-context-renderer id="short-result"><a href="/shorts/ddd">court</a></ytm-video-with-context-renderer>
  <ytm-item-section-renderer id="related" section-identifier="related-items"><a href="/watch?v=3">suggestion</a></ytm-item-section-renderer>
  <ytm-item-section-renderer id="comments" section-identifier="comments-entry-point">Commentaires</ytm-item-section-renderer>
  <ytm-pivot-bar-item-renderer id="pivot-home"><div class="pivot-bar-item-tab pivot-w2w">Accueil</div></ytm-pivot-bar-item-renderer>
  <ytm-pivot-bar-item-renderer id="pivot-shorts"><div class="pivot-bar-item-tab pivot-shorts">Shorts</div></ytm-pivot-bar-item-renderer>
  <p id="where">${where}</p>`;

export async function testYouTubePages() {
  console.log('\nYouTube (pages factices)');
  const home = 'https://m.youtube.com/';
  const SHORTS = '#chip-shorts, #tab-shorts, #short-item, #short-section, #shelf, #lockup, #short-result, #pivot-shorts';
  const NORMAL = '#chip-all, #tab-videos, #feed, #normal, #result, #related, #comments, #pivot-home';
  let page = await open('youtube', { pages: youtube });
  await page.goto(home);
  check('tout ce qui est Short est masqué (8 formes)', await eventually(async () => (await visible(page, SHORTS)) === 0));
  check('tout le reste est visible (8 éléments)', (await visible(page, NORMAL)) === 8);
  check('bouton « Ouvrir app » masqué', (await visible(page, '#app')) === 0);

  // YouTube réutilise ses blocs : une pastille « Shorts » peut devenir autre chose, et inversement.
  await page.evaluate(() => { document.getElementById('chip-shorts').firstChild.data = 'Musique'; });
  check('un bloc réutilisé pour autre chose redevient visible', await eventually(async () => (await visible(page, '#chip-shorts')) === 1));
  await page.evaluate(() => { document.getElementById('chip-shorts').firstChild.data = 'Shorts'; });
  check('un bloc qui devient « Shorts » est masqué', await eventually(async () => (await visible(page, '#chip-shorts')) === 0));

  const at = (address) => () => page.url() === new URL(address, home).href;
  const leaked = await page.evaluate(() => {
    history.pushState({}, '', '/shorts/aB3_-x?si=1');
    return location.pathname.startsWith('/shorts');
  });
  check('le site n’a pas le temps d’ouvrir le Short', leaked === false);
  check('/shorts/ID (navigation interne) → /watch?v=ID', await eventually(at('/watch?v=aB3_-x')), page.url());
  await page.goBack();
  check('« précédent » depuis cette vidéo ramène à l’accueil, sans boucle sur le Short',
    (await eventually(at('/'))) && (await stays(at('/'))), page.url());
  await page.goto(`${home}shorts/aB3_-x`, { waitUntil: 'commit' }).catch(() => {});
  check('/shorts/ID (chargement complet) → /watch?v=ID', await eventually(at('/watch?v=aB3_-x')), page.url());
  await push(page, '/@chaine/shorts');
  check('/@chaine/shorts → /@chaine/videos', await eventually(at('/@chaine/videos')), page.url());
  await push(page, '/shorts');
  check('/shorts → accueil', await eventually(at('/')), page.url());
  await done(page);

  // À certains visiteurs, YouTube renvoie /watch?v=ID vers /shorts/ID. Ici, la fausse page /watch
  // repart aussitôt, avant les filtres, comme un renvoi du serveur. Et comme le vrai site, la page
  // du Short réécrit son adresse peu après son ouverture.
  let watchPages = 0;
  let refuses = true;
  page = await open('youtube', { pages: (where) => {
    if (where.startsWith('/shorts/')) return `${youtube(where)}<script>setTimeout(() => history.replaceState({}, '', location.pathname + '?ra=m'), 400);</script>`;
    if (where !== '/watch' || !refuses) return youtube(where);
    watchPages += 1;
    return '<script>window.NoScroll = { addHideRule() {}, onChange() {}, start() {} }; location.replace("/shorts/aB3_-x");</script>';
  } });
  await page.goto(home);
  await push(page, '/shorts/aB3_-x').catch(() => {});
  check('YouTube refuse la vidéo normale : écran de blocage au lieu de tourner en rond',
    await eventually(async () => (await visible(page, SCREEN)) === 1, 10000), `${watchPages} essais`);
  const attempts = watchPages;
  check('… et plus aucun essai ensuite', attempts <= 3 && (await stays(async () => (await visible(page, SCREEN)) === 1, 3500)) && watchPages === attempts);
  await page.getByRole('button', { name: 'Retour' }).click();
  check('… « Retour » ramène à la page d’avant', await eventually(async () => at('/')() && (await visible(page, SCREEN)) === 0));
  refuses = false;
  let accepted = true;
  for (let i = 0; i < 4 && accepted; i += 1) {
    await page.goto(`${home}shorts/aB3_-x`, { waitUntil: 'commit' }).catch(() => {});
    accepted = await eventually(async () => at('/watch?v=aB3_-x')() && (await page.evaluate(() => document.readyState)) === 'complete');
  }
  check('… et quand YouTube accepte de nouveau, tous les Shorts s’ouvrent en vidéo normale', accepted, page.url());
  await done(page);

  page = await open('youtube', { pages: youtube, off: ['ytShorts', 'ytAppButton'] });
  await page.goto(home);
  await push(page, '/shorts/zzz');
  check('interrupteurs coupés : tout revient, aucune redirection',
    (await stays(() => page.url() === `${home}shorts/zzz`)) && (await visible(page, `${SHORTS}, #app`)) === 9);
  await done(page);

  page = await open('youtube', { pages: youtube, on: ['ytHome', 'ytRelated'] });
  await page.goto(home);
  check('option accueil : recommandations masquées', (await visible(page, '#feed')) === 0);
  await push(page, '/feed/subscriptions');
  check('option accueil : les abonnements restent visibles', await eventually(async () => (await visible(page, '#feed')) === 1));
  await push(page, '/');
  check('option accueil : masquées de nouveau en revenant', await eventually(async () => (await visible(page, '#feed')) === 0));
  check('option suggestions : masquées, commentaires conservés',
    (await visible(page, '#related')) === 0 && (await visible(page, '#comments')) === 1);
  await done(page);
}

// --------------------------------------------------------------- Snapchat factice
const snapchat = (where) => `
  <nav><a id="chat" href="/web">Chat</a><a id="spot" href="/spotlight">Spotlight</a>
    <a id="spot-web" href="https://www.snapchat.com/spotlight/1">vidéo</a>
    <button id="stories">Stories</button><button id="spot-button">Spotlight</button></nav>
  ${where === '/refus' ? '<p>Sorry, this browser is not supported.</p>' : '<p>Bonjour</p>'}`;

export async function testSnapchatPages() {
  console.log('\nSnapchat (pages factices)');
  const home = 'https://www.snapchat.com/web';
  let page = await open('snapchat', { pages: snapchat });
  await page.goto(home);
  check('Spotlight et Stories masqués, chat visible', await eventually(async () => (await visible(page, '#spot, #spot-web, #spot-button, #stories')) === 0
    && (await visible(page, '#chat')) === 1));
  const width = () => page.evaluate(() => innerWidth);
  const isWide = async () => (await width()) >= 768;  // seuil de Snapchat, relevé en décembre 2026
  check('Snapchat se croit sur un écran large (sinon il cache la connexion)', await eventually(isWide), await width());
  await page.evaluate(() => {
    document.querySelector('meta[name="viewport"]').remove();
    document.head.insertAdjacentHTML('beforeend', '<meta name="viewport" content="width=device-width, initial-scale=1">');
  });
  check('… même quand le site remet sa propre largeur', await eventually(isWide), await width());
  check('le chat n’est pas bloqué', await stays(async () => (await visible(page, SCREEN)) === 0));
  await push(page, '/@marie/spotlight/abc');
  check('Spotlight d’un compte : bloqué', await eventually(async () => (await visible(page, SCREEN)) === 1));
  await page.goto('https://www.snapchat.com/refus');
  check('navigateur refusé par Snapchat : message clair', await eventually(async () => (await page.locator(SCREEN).innerText({ timeout: 500 }))
    .includes('refuse ce navigateur'), 8000));
  await page.getByRole('button', { name: 'Voir la page quand même' }).click();
  check('« Voir la page quand même » retire le message', (await total(page, SCREEN)) === 0);
  await done(page);

  page = await open('snapchat', { pages: snapchat, off: ['snapSpotlight', 'snapStories'] });
  await page.goto(home);
  check('interrupteurs coupés : tout revient',
    await stays(async () => (await visible(page, '#spot, #spot-web, #spot-button, #stories')) === 4));
  await done(page);
}
