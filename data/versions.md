# Versions de Lames & Lanternes

Notes de chaque version publiée, de la plus récente à la plus ancienne. **Elles sont lues par les joueurs** : le jeu les affiche dans sa fenêtre « Nouveautés » (après une mise à jour et depuis l'écran d'accueil). Les écrire pour eux, pas pour les développeurs. Seules les sections `## AAAA.MM.JJ.x` sont affichées, ce préambule ne l'est pas ; dans le texte, `**gras**` et les listes `- ` sont rendus.

**Pour publier une version** : dans la pull request de version, passer `application/config/version` (project.godot) au nouveau numéro `AAAA.MM.JJ.x` et ajouter ici sa section `## AAAA.MM.JJ.x` (liste des changements pour les joueurs). À la fusion, une fois les tests passés sur `main`, le workflow « Publier » exporte le jeu, construit le zip et crée la release : son texte est l'en-tête d'installation, puis cette section, puis l'empreinte SHA-256 du zip.

## 2026.12.03.2

**Nouveau : mises à jour automatiques.** À partir de cette version, le jeu vérifie à chaque lancement s'il existe une version plus récente. Si oui, il prévient, la télécharge, vérifie son intégrité, l'installe et redémarre tout seul. C'est donc la dernière fois qu'il faut télécharger le jeu à la main.

- **États** : empoisonné, paralysé, effrayé, à terre, entravé… appliqués par les sorts et les monstres (araignée, goule, loup, dragon, sort d'Immobilisation).
- **Attaques d'opportunité** : quitter le contact d'un ennemi provoque une attaque ; nouvelle action **Se désengager** [E] (action bonus du roublard).
- **Trois nouvelles classes** : **barbare** (rage, attaque téméraire), **paladin** (imposition des mains, châtiment divin, auras) et **rôdeur** (marque du chasseur, tueur de colosse), jusqu'au niveau 20, avec leurs figurines.
- **Animations** : les figurines glissent d'une case à l'autre, chiffres de dégâts et de soins, éclair et secousse sur un coup critique.
- **Bulle de survol** : survoler une figurine affiche son nom, ses PV, sa CA et ses états juste à côté d'elle.
- Le numéro de version est affiché sur l'écran d'accueil.

## 2026.12.03.1

- Le sous-titre du menu principal ne cite plus de marque : « Un jeu de rôle en donjon, au tour par tour ».
- Le fichier LISEZMOI.txt indique de nouveau le bon dossier des sauvegardes (`%APPDATA%\Godot\app_userdata\Lames & Lanternes`).

## 2026.12.03.0

Première version publiée : guilde de héros permanents, quatre classes et quatre races, donjon de 5 étages, progression jusqu'au niveau 20, trois difficultés, bruitages et musiques.
