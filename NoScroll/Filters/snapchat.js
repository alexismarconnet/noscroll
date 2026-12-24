/*
 * snapchat.js : ce que snapchat.css ne peut pas faire.
 */
(function () {
  'use strict';
  const NS = window.NoScroll;

  // ============================ À METTRE À JOUR SI SNAPCHAT CHANGE ===========================
  const SELECTORS = {
    navigation: 'nav a, nav button, [role="tab"], [role="tablist"] button',
  };
  const SPOTLIGHT_WORDS = ['spotlight'];                          // en minuscules
  const STORIES_WORDS = ['stories', 'discover', 'découvrir'];     // en minuscules
  // Phrases affichées quand Snapchat refuse le navigateur.
  const REFUSED = /browser (?:is not|isn.t|is un|not) ?supported|unsupported browser|navigateur (?:n.est pas|non) (?:pris en charge|compatible|supporté)/i;
  const REFUSED_CHECK_MS = 5000;
  const REFUSED_MAX_TEXT = 1500;  // une vraie page de refus contient peu de texte
  // ===========================================================================================

  NS.addHideRule({
    filter: 'snapSpotlight',
    find: function () { return NS.withText(SELECTORS.navigation, SPOTLIGHT_WORDS); },
  });
  NS.addHideRule({
    filter: 'snapStories',
    find: function () { return NS.withText(SELECTORS.navigation, STORIES_WORDS); },
  });

  NS.start();

  setTimeout(function () {
    const text = document.body ? document.body.innerText : '';
    if (text.length > REFUSED_MAX_TEXT || !REFUSED.test(text)) return;
    NS.showScreen({
      title: 'Snapchat refuse ce navigateur',
      text: 'La version web de Snapchat ne veut pas s’ouvrir ici. Ce n’est pas une panne de ton iPhone. ' +
        'Tu peux masquer cet onglet dans Réglages.',
      buttons: [
        { label: 'Réessayer', primary: true, onTap: function () { location.reload(); } },
        { label: 'Voir la page quand même', primary: false, onTap: NS.hideScreen },
      ],
    });
  }, REFUSED_CHECK_MS);
})();
