/*
 * instagram.js : ce que instagram.css ne peut pas faire.
 */
(function () {
  'use strict';
  const NS = window.NoScroll;

  // =========================== À METTRE À JOUR SI INSTAGRAM CHANGE ===========================
  const SELECTORS = {
    posts: 'article',
    buttons: 'button, a, [role="button"]',
  };
  // Boutons qui renvoient vers l'appli officielle, en minuscules.
  const APP_WORDS = [
    'ouvrir instagram', 'open instagram',
    'ouvrir l’application', 'ouvrir l\'application', 'ouvrir l’app', 'ouvrir l\'app', 'open app', 'open the app',
    'utiliser l’application', 'utiliser l\'application', 'use the app',
  ];
  // ===========================================================================================

  NS.addHideRule({
    filter: 'igAppButton',
    find: function () {
      return NS.withText(SELECTORS.buttons, APP_WORDS);
    },
  });

  // Quand Instagram n'envoie que des Reels, rien de nouveau n'apparaît : le fil s'arrêterait là,
  // vide, car la suite n'est demandée que lors d'un défilement. On lui en signale un.
  const CHECK_DELAY_MS = 300;
  const MAX_NUDGES = 40;        // de suite, sans aucun geste de l'utilisateur
  let nudges = 0;
  let timer = null;

  // Vrai si des Reels sont masqués et qu'il reste moins d'un écran de publications plus bas.
  function runsOutOfPosts() {
    let hidden = 0;
    let bottom = 0;
    for (const post of document.querySelectorAll(SELECTORS.posts)) {
      const box = post.getBoundingClientRect();
      if (box.height === 0) hidden += 1;
      else bottom = Math.max(bottom, box.bottom);
    }
    return hidden > 0 && bottom < 2 * window.innerHeight;
  }

  function checkFeed() {
    timer = null;
    if (location.pathname !== '/' || nudges >= MAX_NUDGES || !runsOutOfPosts()) return;
    nudges += 1;
    window.dispatchEvent(new Event('scroll'));
    scheduleCheck();
  }

  function scheduleCheck() {
    if (timer === null) timer = setTimeout(checkFeed, CHECK_DELAY_MS);
  }

  NS.onChange('igReels', scheduleCheck);
  window.addEventListener('touchstart', function () { nudges = 0; }, { passive: true });

  NS.start();
})();
