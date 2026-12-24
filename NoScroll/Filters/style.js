/*
 * style.js : pose le CSS des filtres le plus tôt possible (avant l'affichage).
 * Tu n'as normalement pas besoin de modifier ce fichier.
 *
 * Le CSS de chaque plateforme est découpé en sections :
 *     un commentaire « @filtre ytShorts », puis les règles CSS de ce filtre.
 * On ne garde que les sections dont l'interrupteur est activé.
 */
(function () {
  'use strict';
  const config = window.__NOSCROLL__;
  if (!config || !config.css) return;

  const STYLE_ID = 'noscroll-style';

  function activeCSS() {
    const parts = config.css.split(/\/\*\s*@filtre\s+(\w+)\s*\*\//);
    // parts = [avant, nom1, css1, nom2, css2, ...]
    let css = '[data-noscroll-hidden]{display:none!important}\n';
    for (let i = 1; i < parts.length; i += 2) {
      if (config.filters[parts[i]]) css += parts[i + 1];
    }
    return css;
  }

  function insert() {
    const root = document.documentElement;
    if (!root) return false;
    root.setAttribute('data-noscroll-path', location.pathname);
    if (!document.getElementById(STYLE_ID)) {
      const style = document.createElement('style');
      style.id = STYLE_ID;
      style.textContent = activeCSS();
      root.appendChild(style);
    }
    return true;
  }

  if (!insert()) {
    const waiter = new MutationObserver(function () {
      if (insert()) waiter.disconnect();
    });
    waiter.observe(document, { childList: true });
  }
  // Certains sites reconstruisent la page au démarrage : on vérifie que le style est resté.
  document.addEventListener('DOMContentLoaded', insert);
  window.addEventListener('load', insert);
})();
