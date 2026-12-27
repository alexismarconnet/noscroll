/*
 * style.js : pose le CSS des filtres le plus tôt possible (avant l'affichage), et élargit la page
 * des sites qui l'exigent (« width » dans sites.json).
 * Tu n'as normalement pas besoin de modifier ce fichier.
 *
 * Le CSS de chaque plateforme est découpé en sections :
 *     un commentaire « @filtre ytShorts », puis les règles CSS de ce filtre.
 * On ne garde que les sections dont l'interrupteur est activé. Ce qui précède la première section
 * (app.css) est toujours actif.
 */
(function () {
  'use strict';
  const config = window.__NOSCROLL__;
  if (!config || !config.css) return;

  const STYLE_ID = 'noscroll-style';

  function activeCSS() {
    const parts = config.css.split(/\/\*\s*@filtre\s+(\w+)\s*\*\//);
    // parts = [avant, nom1, css1, nom2, css2, ...]
    let css = '[data-noscroll-hidden]{display:none!important}\n' + parts[0];
    for (let i = 1; i < parts.length; i += 2) {
      if (config.filters[parts[i]]) css += parts[i + 1];
    }
    return css;
  }

  // Un site peut interdire les balises <style> (règle « CSP »), mais pas les feuilles de style
  // construites en JS (iOS 16.4 ou plus récent).
  function insertWithoutTag(css) {
    if (!('adoptedStyleSheets' in document)) return;
    const sheet = new CSSStyleSheet();
    sheet.replaceSync(css);
    document.adoptedStyleSheets = Array.from(document.adoptedStyleSheets).concat(sheet);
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
      if (!style.sheet || !style.sheet.cssRules.length) insertWithoutTag(style.textContent);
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

  // Sur un écran étroit (moins de 768 points), Snapchat remplace sa connexion par « Télécharger
  // Snapchat ». On lui annonce une page plus large, comme « Version pour ordinateur » dans Safari.
  if (config.width) {
    const viewport = 'width=' + config.width;
    const widen = function () {
      for (const meta of document.querySelectorAll('meta[name="viewport"]')) {
        if (meta.content !== viewport) meta.content = viewport;
      }
    };
    const watcher = new MutationObserver(widen);
    watcher.observe(document, { childList: true, subtree: true });
    // Une fois la page lue, seul l'en-tête compte : inutile de surveiller le reste.
    document.addEventListener('DOMContentLoaded', function () {
      widen();
      watcher.disconnect();
      watcher.observe(document.head, { childList: true, attributes: true, attributeFilter: ['content'], subtree: true });
    });
  }
})();
