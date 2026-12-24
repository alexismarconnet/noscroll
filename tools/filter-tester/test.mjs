// Teste les filtres sur PC, en émulation iPhone.
//   npm test                          sans réseau : fichiers, adresses, pages factices
//   npm test -- sites                 les vrais sites
//   npm test -- youtube               un seul groupe
//   npm test -- instagram --state=instagram.json   avec une session connectée
//   --browser=chromium                avec Chrome au lieu du moteur de Safari (webkit, par défaut)
//   --headed                          en voyant le navigateur
import { check, close, launch, only, results } from './harness.mjs';
import * as live from './suite-live.mjs';
import * as logic from './suite-logic.mjs';

const groups = {
  logique: Object.values(logic),
  youtube: [live.testYouTube, live.testGoogleLogin],
  instagram: [live.testInstagram],
  snapchat: [live.testSnapchat],
};
groups.sites = [...groups.youtube, ...groups.instagram, ...groups.snapchat];

const names = only.length ? only : ['logique'];
const unknown = names.filter((name) => !groups[name]);
if (unknown.length) {
  console.error(`Groupe inconnu : ${unknown.join(', ')}. Choix : ${Object.keys(groups).join(', ')}`);
  process.exit(2);
}

// Un test bloqué doit échouer, pas tourner sans fin.
const LIMIT_MINUTES = 4;
const withLimit = (promise) => {
  let timer;
  const limit = new Promise((_, reject) => {
    timer = setTimeout(() => reject(new Error(`plus de ${LIMIT_MINUTES} minutes`)), LIMIT_MINUTES * 60_000);
  });
  return Promise.race([promise, limit]).finally(() => clearTimeout(timer));
};

console.log(`Navigateur : ${await launch()}`);
for (const run of names.flatMap((name) => groups[name])) {
  try {
    await withLimit(run());
  } catch (error) {
    check(`${run.name} : interrompu`, false, error.message.split('\n')[0]);
  }
}
await Promise.race([close(), new Promise((resolve) => { setTimeout(resolve, 10_000); })]);

const { passed, failed, skipped } = results;
console.log(`\n${passed} réussis, ${failed.length} en échec, ${skipped.length} non vérifiés`);
for (const name of failed) console.log(`  ❌ ${name}`);
for (const name of skipped) console.log(`  ⏭️  ${name}`);
process.exit(failed.length || !passed ? 1 : 0);
