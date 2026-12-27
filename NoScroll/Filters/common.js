/*
 * common.js : outils partagés par les trois plateformes.
 * Chargé avant instagram.js / youtube.js / snapchat.js.
 *
 * Il fournit window.NoScroll :
 *   addHideRule(...)   masquer des éléments que le CSS seul ne sait pas trouver
 *   withText(...)      trouver des éléments par leur texte exact
 *   onChange(...)      être prévenu quand la page a changé
 *   showScreen(...)    afficher un écran par-dessus la page
 *   hideScreen()       le retirer
 *   start()            tout lancer
 *
 * Les adresses bloquées ou redirigées ne sont pas ici mais dans sites.json, lu aussi par le Swift.
 */
(function () {
  'use strict';
  if (window.NoScroll) return;

  // ---------------------------------------------------------------- Réglages
  const URL_CHECK_MS = 500;       // contrôle périodique de l'adresse
  const SWEEP_DELAY_MS = 150;     // regroupe les changements avant de re-balayer la page
  const HIDDEN_ATTR = 'data-noscroll-hidden';
  const SCREEN_ID = 'noscroll-screen';
  const MAX_REDIRECTS = 2;        // redirections refusées de suite avant de bloquer la page
  const REDIRECTS_KEY = 'noscroll-redirects';
  const REFUSED_TITLE = 'Vidéo courte bloquée 🙂';

  const config = window.__NOSCROLL__;
  if (!config) return;
  const hideRules = [];
  const changeListeners = [];
  let lastHref = null;
  let blocked = false;
  let redirecting = false;
  let refused = false;            // le site a annulé nos redirections : cette page n'en tente plus

  function isOn(filter) {
    return Boolean(config.filters[filter]);
  }

  // ------------------------------------------------------- Masquage dynamique
  // find() renvoie la liste des éléments à masquer maintenant. Les éléments qui
  // n'y sont plus redeviennent visibles (les sites réutilisent leurs blocs).
  function addHideRule(rule) {
    hideRules.push(rule);
  }

  function sweep() {
    const wanted = new Set();
    for (const rule of hideRules) {
      if (!isOn(rule.filter)) continue;
      try {
        for (const el of rule.find()) if (el) wanted.add(el);
      } catch (error) {
        console.warn('[NoScroll] règle en erreur', rule.filter, error);
      }
    }
    for (const el of document.querySelectorAll('[' + HIDDEN_ATTR + ']')) {
      if (!wanted.has(el)) el.removeAttribute(HIDDEN_ATTR);
    }
    for (const el of wanted) {
      if (!el.hasAttribute(HIDDEN_ATTR)) el.setAttribute(HIDDEN_ATTR, '');
    }
    for (const listener of changeListeners) if (isOn(listener.filter)) listener.run();
  }

  // run() est appelée après chaque changement de la page, si le filtre est activé.
  function onChange(filter, run) {
    changeListeners.push({ filter, run });
  }

  let sweepTimer = null;
  function scheduleSweep() {
    if (sweepTimer !== null) return;
    sweepTimer = setTimeout(function () {
      sweepTimer = null;
      sweep();
    }, SWEEP_DELAY_MS);
  }

  // Éléments correspondant au sélecteur ET dont le texte est exactement l'un des mots.
  function withText(selector, words) {
    return Array.from(document.querySelectorAll(selector)).filter(function (el) {
      return words.includes((el.textContent || '').trim().toLowerCase());
    });
  }

  // ------------------------------------------------------- Écran d'interception
  // Construit sans innerHTML : YouTube l'interdit (Trusted Types).
  function make(tag, text, styles) {
    const el = document.createElement(tag);
    if (text) el.textContent = text;
    for (const name in styles) el.style.setProperty(name, styles[name], 'important');
    return el;
  }

  function makeButton(label, primary, onTap) {
    const button = make('button', label, {
      'display': 'block', 'width': '220px', 'margin': '0', 'padding': '14px 20px',
      'border': '0', 'border-radius': '14px', 'cursor': 'pointer',
      'font': '600 17px -apple-system, system-ui, sans-serif',
      'background': primary ? '#5B5BD6' : 'transparent',
      'color': primary ? '#ffffff' : '#A9A9F5',
    });
    button.type = 'button';
    button.addEventListener('click', function (event) {
      event.stopPropagation();
      onTap();
    });
    return button;
  }

  function showScreen(options) {
    hideScreen();
    const screen = make('div', '', {
      'position': 'fixed', 'inset': '0', 'z-index': '2147483647', 'display': 'flex',
      'flex-direction': 'column', 'align-items': 'center', 'justify-content': 'center',
      'gap': '14px', 'padding': '24px', 'box-sizing': 'border-box',
      'background': '#14141F', 'color': '#ffffff', 'text-align': 'center',
    });
    screen.id = SCREEN_ID;
    screen.setAttribute('role', 'dialog');
    screen.appendChild(make('div', options.title, {
      'font': '700 24px -apple-system, system-ui, sans-serif', 'color': '#ffffff',
    }));
    if (options.text) {
      screen.appendChild(make('div', options.text, {
        'font': '400 16px/1.45 -apple-system, system-ui, sans-serif',
        'color': '#B8B8C8', 'max-width': '320px', 'margin-bottom': '10px',
      }));
    }
    for (const b of options.buttons) screen.appendChild(makeButton(b.label, b.primary, b.onTap));
    document.documentElement.appendChild(screen);
  }

  function hideScreen() {
    const screen = document.getElementById(SCREEN_ID);
    if (screen) screen.remove();
  }

  function pauseMedia() {
    for (const media of document.querySelectorAll('video, audio')) media.pause();
  }

  function goHome() {
    location.assign(config.home);
  }

  // Pas de délai de secours : sur un réseau lent, il renvoyait à l'accueil au lieu de la page
  // précédente. Le bouton « Accueil » reste là si le retour ne mène nulle part.
  function goBack() {
    if (history.length > 1) history.back();
    else goHome();
  }

  // ------------------------------------------------------- Contrôle des adresses
  // Renvoie null, { redirect: 'adresse' } ou { block: 'titre' } d'après les règles de sites.json.
  // Même logique que Site.verdict dans Site.swift ; Tests/cases.json vérifie les deux.
  function verdict(href) {
    let url;
    try {
      url = new URL(href, location.href);
    } catch (error) {
      return null;
    }
    const onSite = config.hosts.some(function (host) {
      return url.hostname === host || url.hostname.endsWith('.' + host);
    });
    if (!onSite) return null;

    for (const rule of config.rules) {
      if (!isOn(rule.filter)) continue;
      const match = url.pathname.match(rule.pattern);
      if (!match || (rule.except && url.pathname.match(rule.except))) continue;
      if (rule.block) return { block: rule.block };
      const path = rule.redirect.replace(/\$(\d)/g, function (_, n) { return match[n] || ''; });
      return { redirect: new URL(path, config.home).href };
    }
    return null;
  }

  // addToHistory : vrai si le site n'a pas encore changé d'adresse. La page actuelle doit alors
  // rester dans l'historique, sinon « précédent » la sauterait.
  function redirectTo(address, addToHistory) {
    if (redirecting) return;
    redirecting = true;
    pauseMedia();
    if (addToHistory) location.assign(address);
    else location.replace(address);
    // Si la redirection échoue (réseau coupé), on autorise un nouvel essai.
    setTimeout(function () { redirecting = false; }, 3000);
  }

  // À certains visiteurs, YouTube renvoie /watch?v=ID vers /shorts/ID : sans limite, on tournerait
  // en rond. Le compte survit au changement de page grâce à sessionStorage. RedirectCounter fait
  // la même chose dans Navigation.swift.
  function allowsAnotherRedirect() {
    const count = redirectCount();
    if (count >= MAX_REDIRECTS) refused = true;
    if (refused) return false;
    redirectCount(count + 1);
    return true;
  }

  function redirectCount(newCount) {
    try {
      if (newCount !== undefined) sessionStorage.setItem(REDIRECTS_KEY, String(newCount));
      return Number(sessionStorage.getItem(REDIRECTS_KEY)) || 0;
    } catch (error) {
      return 0;  // stockage interdit par la page : le blocage doit marcher quand même
    }
  }

  function checkUrl() {
    if (blocked) pauseMedia();
    if (location.href === lastHref) return;
    lastHref = location.href;
    document.documentElement.setAttribute('data-noscroll-path', location.pathname);

    const result = verdict(location.href);
    if (result && result.redirect && allowsAnotherRedirect()) return redirectTo(result.redirect, false);
    redirectCount(0);
    if (result) {
      blocked = true;
      pauseMedia();
      showScreen({
        title: result.block || REFUSED_TITLE,
        text: 'NoScroll a bloqué cette page. Tu peux changer ça dans Réglages.',
        buttons: [
          { label: 'Retour', primary: true, onTap: goBack },
          { label: 'Accueil', primary: false, onTap: goHome },
        ],
      });
    } else if (blocked) {
      blocked = false;
      hideScreen();
    }
    scheduleSweep();
  }

  function hookHistory(name) {
    const original = history[name];
    history[name] = function (state, title, address) {
      if (address !== undefined && address !== null) {
        const result = verdict(address);
        // Redirection : inutile de laisser le site ouvrir la vidéo courte. Mais une fois la page
        // bloquée, YouTube réécrit encore son adresse : ne pas repartir pour un tour.
        if (result && result.redirect && !refused) return redirectTo(result.redirect, name === 'pushState');
      }
      const value = original.apply(this, arguments);
      checkUrl();
      return value;
    };
  }

  // -------------------------------------------------------------- Lancement
  function start() {
    hookHistory('pushState');
    hookHistory('replaceState');
    window.addEventListener('popstate', checkUrl);
    window.addEventListener('pageshow', checkUrl);
    setInterval(checkUrl, URL_CHECK_MS);

    // Tant qu'une page est bloquée, aucune vidéo ne démarre derrière l'écran.
    document.addEventListener('play', function (event) {
      if (blocked) event.target.pause();
    }, true);

    new MutationObserver(scheduleSweep).observe(document.documentElement, {
      childList: true, characterData: true, subtree: true,
    });
    checkUrl();
    sweep();
  }

  window.NoScroll = { addHideRule, withText, onChange, showScreen, hideScreen, start, verdict };
})();
