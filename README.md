# NoScroll

Une appli iPhone pour utiliser Instagram, YouTube et Snapchat **sans les vidéos courtes** (Reels, Shorts, Spotlight).

NoScroll ouvre la version web de chaque site en plein écran, et masque ou bloque les vidéos courtes. Tu te connectes normalement sur les sites. Rien n'est collecté : tes connexions, tes réglages et ton temps d'utilisation restent sur l'iPhone.

Projet personnel, sans lien avec Instagram, YouTube ou Snapchat.

**[Télécharger la dernière version (.ipa)](../../releases/latest)**

## Ce que fait l'appli

| Site | Par défaut | En option (dans Réglages) |
|---|---|---|
| Instagram | Onglet Reels masqué, pages Reels bloquées, Reels retirés du fil, bouton « Ouvrir Instagram » masqué | Bloquer Explorer |
| YouTube | Shorts masqués ; un lien vers un Short s'ouvre comme une vidéo normale (ou est bloqué si YouTube le refuse) ; bouton « Ouvrir app » masqué | Masquer les suggestions sous les vidéos, masquer les recommandations de l'accueil |
| Snapchat | Absent de l'accueil : active « Afficher Snapchat à l'accueil » pour l'essayer. Spotlight, Stories et Discover y sont bloqués | |

Pour t'aider à tenir :

- **Pause de 5 secondes** la première fois que tu ouvres un site, et de nouveau si tu as quitté l'appli plus d'une minute.
- **Limite par jour** pour chaque site. Une fois atteinte, tu peux ajouter 5 minutes, une seule fois dans la journée.
- **30 secondes d'attente** pour couper une protection ou augmenter une limite. Remettre une protection est immédiat.
- **Temps passé** aujourd'hui et sur 7 jours, dans Réglages.

### Comment s'en servir

- **L'accueil** s'ouvre au lancement : choisis un site, il s'affiche en plein écran. Pour en changer, il faut revenir à l'accueil, il n'y a pas de passage direct.
- **Le petit bouton rond** ramène à l'accueil. Tu peux le glisser où tu veux. Un appui long propose de recharger la page.
- **Page précédente :** glisse le doigt depuis le bord gauche de l'écran.
- **Recharger :** tire la page vers le bas.
- **Réglages :** la roue dentée de l'accueil.

## Ses limites

- Ce sont les **versions web** : un peu moins fluides que les vraies applis, avec une petite barre au-dessus du clavier.
- **Pas de notifications** des sites (messages, likes...). NoScroll envoie une seule notification : la veille de son expiration.
- Instagram : la publication de stories est limitée.
- Instagram : un Reel envoyé en message est bloqué aussi.
- Snapchat : surtout le chat. Le site est prévu pour ordinateur, donc il s'affiche en petit (zoome avec deux doigts). Snapchat peut refuser de s'ouvrir : un message te le dit.
- L'appli **expire au bout de 7 jours** avec un compte Apple gratuit. Il faut alors la réinstaller.

## Installer l'appli (Windows)

### 1. Préparer le PC (une seule fois)

1. Installe **iTunes** et **iCloud** depuis le site d'Apple, **pas depuis le Microsoft Store**. Sideloadly a besoin de ces versions-là. Si tu as celles du Store, désinstalle-les d'abord. Les liens directs sont sur le site de Sideloadly.
2. Installe **Sideloadly** depuis [sideloadly.io](https://sideloadly.io).

### 2. Télécharger le .ipa

- Le plus simple : [la dernière Release](../../releases/latest), puis clique sur `NoScroll.ipa`.
- Sinon : onglet [Actions](../../actions), dernier run vert, puis `NoScroll-ipa` en bas de page. Il faut être connecté à GitHub, et le fichier arrive dans un .zip à décompresser.

### 3. Installer

1. Branche l'iPhone en USB, déverrouille-le et touche **Faire confiance à cet ordinateur**.
2. Ouvre Sideloadly et glisse `NoScroll.ipa` dans la fenêtre.
3. Entre ton identifiant Apple, puis clique sur **Start**. Le mot de passe et le code de vérification se tapent dans Sideloadly. Si tu préfères, utilise un identifiant Apple créé juste pour ça.
4. Attends le message **Done**.

### 4. Autoriser l'appli sur l'iPhone (la première fois)

1. **Réglages → Général → VPN et gestion de l'appareil** → touche ton identifiant Apple → **Faire confiance**.
2. **Réglages → Confidentialité et sécurité → Mode développeur** → active-le, puis redémarre l'iPhone. Cette ligne n'apparaît qu'après l'installation d'une première appli de ce type.
3. Ouvre NoScroll et connecte-toi à tes comptes.

### 5. Tous les 7 jours

Relance Sideloadly avec le .ipa et **le même identifiant Apple**, sans supprimer l'appli : tes connexions et réglages sont conservés. La date limite est affichée dans les Réglages de NoScroll, et une notification te prévient la veille à 18 h (si tu as accepté les notifications à la première ouverture).

Sideloadly propose aussi un rafraîchissement automatique en Wi-Fi. Active-le s'il est disponible : le PC doit être allumé et sur le même réseau.

**Limite du compte gratuit :** 3 applis installées de cette façon au maximum.

### 6. Éviter la tentation

Désinstalle les applis officielles, ou retire-les de l'écran d'accueil. C'est aussi utile techniquement : certains liens cherchent à ouvrir l'appli officielle quand elle est installée.

## Un filtre ne marche plus ?

Les sites changent régulièrement. Il faut alors mettre à jour les « sélecteurs », c'est-à-dire la façon de désigner un élément de la page.

| Problème | Fichier dans `NoScroll/Filters/` |
|---|---|
| Un élément devrait être masqué | `instagram.css`, `youtube.css` ou `snapchat.css` |
| Une adresse devrait être bloquée ou autorisée | `sites.json`, partie `rules` |
| La connexion s'ouvre dans Safari au lieu de rester dans l'appli | `sites.json`, partie `login` |
| Un onglet ou un bouton doit être reconnu par son texte | `instagram.js`, `youtube.js` ou `snapchat.js` (bloc « À METTRE À JOUR » en haut) |

Pour modifier et obtenir une nouvelle appli, sans rien installer :

1. Ouvre le fichier sur GitHub et clique sur le crayon.
2. Modifie-le, puis clique sur **Commit changes**. La compilation démarre toute seule.
3. Attends que le run **Build** soit vert dans [Actions](../../actions) (une vingtaine de minutes, plus si GitHub n'a pas de Mac libre tout de suite) et télécharge le .ipa.

Depuis le PC, c'est :

```bash
git commit -am "Met à jour les filtres"
```

```bash
git push
```

**Le run reste bloqué, puis s'arrête sans rien tester ?** GitHub n'avait pas de Mac libre (message « not acquired by Runner »). Ouvre [Build](../../actions/workflows/build.yml), clique sur **Run workflow**, choisis la machine `macos-15`, puis relance.

Pour créer une nouvelle Release téléchargeable (change le numéro à chaque fois) :

```bash
git tag v1.0.1
```

```bash
git push origin v1.0.1
```

Dans les fichiers CSS, ne supprime pas les lignes `/* @filtre ... */` : elles relient chaque règle à son interrupteur.

## Les tests

GitHub les lance tout seul à chaque modification. **Si un test échoue, aucun .ipa n'est fabriqué.**

| Test | Ce qu'il vérifie | Quand |
|---|---|---|
| Filtres | Masquage, blocage, retour en arrière et défilement rapide du fil, sur des pages factices, avec les moteurs de Safari et de Chrome | À chaque modification |
| Appli | La logique, la vraie page web d'iOS, et l'appli entière touchée « au doigt » dans un iPhone simulé | À chaque modification |
| [Vrais sites](../../actions/workflows/sites.yml) | Les filtres correspondent encore aux sites d'aujourd'hui | Chaque lundi, et quand un filtre change |

Si **Vrais sites** devient rouge, c'est sans doute qu'un site a changé : voir la partie précédente. GitHub suspend ce test après 60 jours sans modification du dépôt ; un bouton permet alors de le réactiver sur sa page.

**Ce que les tests ne peuvent pas vérifier :** tout ce qui demande ton compte (fil Instagram connecté, messages, chat Snapchat, fin de la connexion Google), l'appareil photo, et l'installation avec Sideloadly.

### Les lancer sur PC

Il faut [Node.js](https://nodejs.org). Dans le dossier `tools/filter-tester` :

```bash
npm install
```

```bash
npm run setup
```

Tests sans Internet, sur des pages factices :

```bash
npm test
```

Tests sur les vrais sites, avec des captures dans `captures/` (pour un seul site : `npm test -- youtube`) :

```bash
npm test -- sites
```

Le moteur de Safari est utilisé par défaut. Ajoute `--browser=chromium` pour celui de Chrome.

**Avec ton compte Instagram** (sans connexion, Instagram ne montre presque rien). Connecte-toi dans la fenêtre qui s'ouvre, puis ferme-la :

```bash
npx playwright codegen --device="iPhone 15" --save-storage=instagram.json https://www.instagram.com
```

```bash
npm test -- instagram --state=instagram.json
```

`instagram.json` donne accès à ton compte : ne l'envoie à personne. Git est réglé pour l'ignorer tant qu'il reste dans ce dossier.

**À la main, dans Chrome :** ouvre le site, appuie sur F12 et active le mode appareil (iPhone). Cette commande affiche le code à coller dans la console (`instagram` et `snapchat` marchent aussi) :

```bash
npm run -s snippet youtube
```

Recharge la page pour enlever les filtres.

## Pour les curieux

- `project.yml` décrit le projet Xcode, fabriqué par XcodeGen. Le nom affiché sous l'icône s'y change (`CFBundleDisplayName`).
- `NoScroll/Filters/sites.json` contient toutes les règles d'adresses. L'appli et les filtres lisent ce même fichier, et `Tests/cases.json` donne la réponse attendue pour chaque adresse.
- `.github/workflows/build.yml` teste et compile l'appli sur GitHub, gratuitement tant que le dépôt est public.
- `tools/icon/icon.svg` est la source de l'icône.
