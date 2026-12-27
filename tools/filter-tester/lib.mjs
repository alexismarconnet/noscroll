// Prépare exactement ce que l'appli injecte : la config, le CSS, puis le JS.
// L'équivalent Swift est NoScroll/FilterScripts.swift.
import { readFileSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

export const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..', '..');
export const read = (name) => readFileSync(join(root, 'NoScroll', 'Filters', name), 'utf8');

export const sites = JSON.parse(read('sites.json'));
export const feedPage = readFileSync(join(root, 'Tests', 'feed.html'), 'utf8');
export const cases = JSON.parse(readFileSync(join(root, 'Tests', 'cases.json'), 'utf8'));

export function config(name, { on = [], off = [] } = {}) {
  const site = sites[name];
  const filters = Object.fromEntries(site.filters.map(({ id, on: byDefault }) => [
    id, (byDefault || on.includes(id)) && !off.includes(id),
  ]));
  return { home: site.home, width: site.width, hosts: site.hosts, rules: site.rules, filters, css: read('app.css') + read(`${name}.css`) };
}

export function scripts(name, changes) {
  return {
    start: `window.__NOSCROLL__ = ${JSON.stringify(config(name, changes))};\n${read('style.js')}`,
    end: `${read('common.js')}\n${read(`${name}.js`)}`,
  };
}
