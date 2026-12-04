# Versions de Lames & Lanternes

Notes de chaque version publiée, de la plus récente à la plus ancienne. **Elles sont lues par les joueurs** : le jeu les affiche dans sa fenêtre « Nouveautés » (après une mise à jour et depuis l'écran d'accueil). Les écrire pour eux, pas pour les développeurs. Seules les sections `## AAAA.MM.JJ.x` sont affichées, ce préambule ne l'est pas ; dans le texte, `**gras**` et les listes `- ` sont rendus.

**Pour publier une version** : dans la pull request de version, passer `application/config/version` (project.godot) au nouveau numéro `AAAA.MM.JJ.x` et ajouter ici sa section `## AAAA.MM.JJ.x` (liste des changements pour les joueurs). À la fusion, une fois les tests passés sur `main`, le workflow « Publier » exporte le jeu, construit le zip et crée la release : son texte est l'en-tête d'installation, puis cette section, puis l'empreinte SHA-256 du zip.

## 2026.12.04.0

**Nouveau : des donjons à thème.** Chaque expédition tire au sort son décor : le donjon classique, une **crypte oubliée**, des **cavernes** ou une **forteresse naine**. Chaque thème a sa forme d'étages, ses textures et ses monstres favoris, dont 7 nouveaux : spectre, momie, araignée géante, otyugh, armure animée, gargouille et golem de chair.

- **Pièges et portes secrètes** : fosses, fléchettes empoisonnées, jets de flammes et plafonds piégés se cachent dans les étages. Les héros attentifs les repèrent d'eux-mêmes ; sinon, **Fouiller** [X], puis **Désamorcer** [N] (le roublard y excelle). Derrière une porte secrète, une salle cachée garde un coffre plus riche.
- **Objets magiques** : anneaux (protection, liberté d'action, régénération), capes (protection, déplacement), baguettes (projectiles magiques, toile d'araignée, boules de feu) et parchemins (Sommeil, Soins, Boule de feu, Retour à la vie), chacun avec son image.
- **Sorts de contrôle** : Sommeil, Terreur, Lenteur et Mot de pouvoir étourdissant pour le magicien, Injonction pour le clerc, avec trois nouveaux états : endormi, étourdi et ralenti.
- **Souffle des dragons** : les dragons rouges crachent un cône de feu, qui revient sur un 5 ou un 6 au d6.
- **Nouveautés** : après chaque mise à jour, le jeu présente ce qui a changé ; la fenêtre reste accessible depuis l'écran d'accueil.
- Les messages de victoire, de défaite et le menu pause s'affichent dans un cadre plus lisible.
- Corrections : après un combat, le groupe suit de nouveau son chef ; le bas du journal n'est plus coupé quand le panneau de droite est chargé.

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
