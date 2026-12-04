# Versions de Lames & Lanternes

Notes de chaque version publiée, de la plus récente à la plus ancienne. **Elles sont lues par les joueurs** : le jeu les affiche dans sa fenêtre « Nouveautés » (après une mise à jour et depuis l'écran d'accueil). Les écrire pour eux, pas pour les développeurs. Seules les sections `## AAAA.MM.JJ.x` sont affichées, ce préambule ne l'est pas ; dans le texte, `**gras**` et les listes `- ` sont rendus.

**Pour publier une version** : dans la pull request de version, passer `application/config/version` (project.godot) au nouveau numéro `AAAA.MM.JJ.x` et ajouter ici sa section `## AAAA.MM.JJ.x` (liste des changements pour les joueurs). À la fusion, une fois les tests passés sur `main`, le workflow « Publier » exporte le jeu, construit le zip et crée la release : son texte est l'en-tête d'installation, puis cette section, puis l'empreinte SHA-256 du zip.

## 2026.12.04.2

**Un panneau de combat plus lisible.**

- Le **round** s'affiche dans un bandeau en haut au milieu de la carte, sur un fond léger qui laisse voir le donjon.
- L'**ordre d'initiative** tient sur une ligne, à partir du combattant dont c'est le tour ; ceux qui ne tiennent pas sont résumés par « +N ».
- En combat, les fiches du groupe sont plus compactes : les détails (expérience, sorts, capacités prêtes) passent dans la bulle des points de vie.
- Les sorts affichent leur **coût** (« coût 2 », « tour de magie, gratuit ») au lieu d'« emplacement », et la ligne du tour rappelle la **réserve de sorts** du héros actif.
- Correction : les **actions** restent toujours visibles en combat, même quand le panneau est chargé ; si elles doivent défiler, elles s'affichent par rangées entières.
- Correction : les parchemins de la guilde apparaissent enfin dans le **coffre de la guilde**, après l'équipement, avec les classes qui savent les lire. On peut aussi les **revendre** un par un au marchand, à moitié prix (pratique pour ceux qu'aucun de vos héros ne sait lire).

## 2026.12.04.1

**Nouveau : des salles spéciales.** Une ou deux par étage, signalées par un liseré doré. Arrêtez-vous dessus pour choisir quoi faire : chaque choix a ses risques et ses récompenses.

- **Fontaine mystérieuse** : boire (de l'eau croupie à l'eau miraculeuse qui restaure PV et sorts) ou remplir une fiole pour une potion de plus.
- **Autel oublié** : prier ou faire une offrande pour que le groupe soit **béni** jusqu'à la fin de l'étage (+1d4 aux attaques avec une arme et aux jets de sauvegarde)… ou le piller, au risque de réveiller ses gardiens.
- **Prisonnier enchaîné** : brisez ses chaînes ou crochetez ses fers ; libéré, il vous révèle tous les pièges et passages secrets de l'étage.
- **Grimoire runique** : le déchiffrer (de l'expérience pour tout le groupe et un parchemin, ou des dégâts pour le lecteur) ou l'emporter pour le revendre.
- « Partir » laisse la salle en place ; le bouton **Examiner** permet d'y revenir plus tard.
- **Attaquer** [F] une cible hors d'atteinte fait maintenant avancer le héros jusqu'à elle, en enjambant ses compagnons à terre, puis il frappe.
- Corrections : le bouton **Fin du tour** reste toujours visible en combat (il pouvait disparaître sous les autres actions) ; les parchemins trouvés apparaissent dans le **Sac du groupe**, même quand personne ne sait les lire.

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
