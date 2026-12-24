/*
 * instagram.js : pour l'instant, instagram.css et sites.json suffisent.
 *
 * Pour masquer un élément que le CSS ne sait pas trouver (par son texte, par exemple), ajoute
 * avant NS.start() :
 *
 *   NS.addHideRule({
 *     filter: 'igReels',
 *     find: function () { return NS.withText('nav a', ['reels']); },
 *   });
 */
(function () {
  'use strict';
  const NS = window.NoScroll;

  NS.start();
})();
