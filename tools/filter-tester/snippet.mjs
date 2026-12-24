// Affiche le code à coller dans la console de Chrome : npm run -s snippet youtube
import { scripts, sites } from './lib.mjs';

const name = process.argv[2];
if (!sites[name]) {
  console.error(`Précise le site : ${Object.keys(sites).join(', ')}`);
  process.exit(1);
}
const { start, end } = scripts(name);
console.log(`${start}\n${end}`);
