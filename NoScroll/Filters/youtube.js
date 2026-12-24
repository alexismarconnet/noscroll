/*
 * youtube.js : ce que youtube.css ne peut pas faire.
 */
(function () {
  'use strict';
  const NS = window.NoScroll;

  // ============================ À METTRE À JOUR SI YOUTUBE CHANGE ============================
  const SELECTORS = {
    // Onglets d'une chaîne et pastilles de filtre, reconnus par leur texte.
    tabsAndChips: [
      'yt-tab-shape',
      '[role="tab"]',
      'ytm-chip-cloud-chip-renderer',
      'chip-view-model',
    ].join(','),
  };
  const SHORTS_WORDS = ['shorts'];  // en minuscules
  // ===========================================================================================

  NS.addHideRule({
    filter: 'ytShorts',
    find: function () {
      return NS.withText(SELECTORS.tabsAndChips, SHORTS_WORDS);
    },
  });

  NS.start();
})();
