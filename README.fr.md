# Lames & Lanternes

[![Tests](https://github.com/Hexawar/lames-et-lanternes/actions/workflows/tests.yml/badge.svg)](https://github.com/Hexawar/lames-et-lanternes/actions/workflows/tests.yml)

[English](README.md) · **Français**

<img src="assets/icon.png" width="128" alt="Logo L&L">

Jeu de rôle en donjon, au tour par tour, inspiré des règles du **SRD 5.1** (simplifiées), qu'il fait évoluer à sa façon.
Moteur : **Godot 4.7** (GDScript), graphismes minimalistes : cases colorées et **figurines** façon jeu de plateau (socle bleu = héros, rouge = monstres). Version actuelle : `2026.12.15.0`.

![Capture](docs/capture_jeu.png)

## Lancer le jeu

**Pour jouer** : téléchargez le `.zip` de la [dernière version](https://github.com/Hexawar/lames-et-lanternes/releases/latest) (Windows), décompressez-le et lancez `LamesEtLanternes.exe`. Le jeu est aussi sur itch.io : <https://hexawar.itch.io/lames-et-lanternes> (même zip, envoyé à la main à chaque version). Présentation du jeu : <https://hexawar.github.io/lames-et-lanternes/fr/> (en anglais : <https://hexawar.github.io/lames-et-lanternes/>).

**Mise à jour automatique** (incluse depuis la `2026.12.03.2`, qui reçoit donc toute seule les versions suivantes) : au lancement, le jeu demande à GitHub la dernière version publiée. Si elle est plus récente, un message prévient le joueur, le zip est téléchargé, son empreinte SHA-256 est vérifiée, l'exécutable est remplacé et le jeu redémarre. Les héros, sauvegardes et réglages (dossier de données utilisateur) sont conservés. Sans connexion, le jeu démarre normalement. Le dossier du jeu doit être accessible en écriture (pas `Program Files`), sinon le message invite à télécharger la version à la main. `-- --sans-maj` désactive la vérification. La version installée est affichée sur l'écran d'accueil, sous le titre.

**Nouveautés** : au premier lancement d'une nouvelle version (mise à jour automatique ou zip installé à la main), une fenêtre présente les notes de toutes les versions parues depuis la dernière que le joueur a vue (retenue dans `user://nouveautes.cfg`). Un nouveau joueur, sans héros, ne la voit pas. Le bouton **Nouveautés** de l'écran d'accueil affiche toutes les notes. Ces notes sont celles de [data/versions.md](data/versions.md), et de [data/versions.en.md](data/versions.en.md) quand le jeu est en anglais (une version qui n'y a pas sa section reste en français), tous deux intégrés au jeu exporté. Seulement dans le jeu exporté : lancé depuis Godot, seul le bouton les affiche.

**Publier une version** (automatique, workflow « Publier ») : ouvrir une pull request de version qui passe `application/config/version` (project.godot) au nouveau numéro `AAAA.MM.JJ.x` et ajoute ses notes dans [data/versions.md](data/versions.md) et leur traduction anglaise dans [data/versions.en.md](data/versions.en.md) (affichées aussi dans le jeu, fenêtre « Nouveautés » ; le texte de la release donne l'anglais d'abord, puis le français). Dans la pull request, une construction à blanc exporte le jeu et prépare le zip (téléchargeable dans les artefacts de la série) sans rien publier. À la fusion, une fois les tests passés sur `main`, le jeu est exporté sur GitHub, le zip (`LamesEtLanternes-<version>-windows.zip` : exécutable, README.txt en anglais, LISEZMOI.txt en français, licence) est construit et la release est créée avec le tag égal à la version : la mise à jour automatique des joueurs la trouve alors. Une fusion qui ne change pas la version ne publie rien. `tools/preparer_version.py` contrôle le format de la version, recopie la version dans `export_presets.cfg`, vérifie les notes (française et anglaise) et construit le zip.

**Depuis les sources** :
- Ouvrir le dossier dans [Godot 4.7](https://godotengine.org/download/), puis F5.
- Ou en ligne de commande :
  ```
  Godot_v4.7.2-stable_win64.exe --path <dossier du projet>
  ```
- Mode démo (groupe de 4 héros prêt, joué automatiquement) : ajouter `-- --demo --autoplay`. Pour un groupe de haut niveau équipé en conséquence : `-- --demo --demo-niveau=15` (sans `--autoplay` pour le jouer soi-même).

## Principe

**Première partie** : un tutoriel accompagne la première expédition. Sans héros, l'écran de l'expédition propose de recruter d'un clic un **groupe conseillé** (guerrier nain, clerc humain, magicien elfe, roublard halfelin). En jeu, dix conseils courts s'affichent en bas à gauche de la carte, chacun une seule fois et au moment où il sert : déplacement, contrat, combat, sorts, soins, héros à terre, niveau supérieur, coffre, piège, escalier. « Compris » passe au suivant, « Désactiver le tutoriel » l'arrête, et **Réglages → Revoir le tutoriel** le relance depuis le début. Un joueur qui a déjà fait une expédition ou qui a des héros expérimentés ne le voit pas d'office.

1. **La guilde** (bouton « Guilde » du menu principal) : vos héros sont permanents. Recrutez-en jusqu'à 12 : race (humain, elfe, nain, halfelin), classe (guerrier, roublard, magicien, clerc, barbare, paladin, rôdeur, druide, barde, ensorceleur, moine, occultiste : les douze classes du SRD), caractéristiques au **4d6 en gardant les 3 meilleurs** ou au tableau standard. Chaque recrue arrive avec l'équipement de base de sa classe. La fiche de chaque héros montre sa figurine, ses statistiques et son équipement (arme, arme à distance, armure, bouclier, amulette, anneau, cape, baguette), que l'on change depuis le **coffre commun**. Le **marchand** vend armes, armures, potions et parchemins aux prix du SRD et rachète à moitié prix (parchemins compris : le coffre les liste après l'équipement, avec les classes qui savent les lire). Les maîtrises de classe sont respectées (un magicien ne porte ni armure ni bouclier, une arme à deux mains exclut le bouclier).
   **Contrats** : la guilde propose 3 contrats de types différents, renouvelés après chaque expédition. On en choisit un au départ (ou aucun : expédition libre). La prime est versée si le groupe revient victorieux avec l'objectif rempli ; elle vaut le taux du contrat × la profondeur du dernier étage, +10 % par point de renommée (jusqu'à +100 %). Chaque contrat réussi donne 1 point de renommée, sauf en difficulté facile (la prime reste versée) ; à partir de 3, un contrat du tableau (★) promet aussi un objet unique, s'il en reste à trouver. L'avancement s'affiche en jeu sous l'en-tête.

   | Contrat | Objectif | Taux |
   |---|---|---|
   | Purge | Thème imposé ; vaincre le seigneur sans perdre aucun héros (un héros ramené à la vie compte comme vivant) | 60 po |
   | Chasse | Crypte : abattre 15 morts-vivants (jusqu'au niveau de guilde 10) ; forteresse naine : 4 créatures artificielles (jusqu'au niveau 12) | 50 po |
   | Sauvetage | Un prisonnier attend à l'étage 2 à 4 : le libérer avant de quitter l'étage | 50 po |
   | Relique | Une relique est cachée dans la salle secrète d'un étage 2 à 4 : ouvrir son coffre avant de quitter l'étage | 60 po |
   | Marche forcée | Vaincre le seigneur sans jamais se reposer | 80 po |

   Avant une action qui ferait manquer l'objectif (prendre l'escalier sans le prisonnier ou la relique de l'étage, dresser le camp pendant une marche forcée), le jeu demande confirmation. Si le seigneur tombe alors que l'objectif est encore faisable (morts-vivants encore à abattre, héros à ramener à la vie), l'expédition continue et un message dit ce qu'il reste à faire ; « Rentrer à la guilde » y met fin à tout moment. Un groupe qui rentre sans son objectif voit « Contrat manqué » (ou « Chapitre manqué ») au lieu de « Victoire ! », mais garde son or et son butin.

   **Campagne** (bouton « Campagnes » du menu principal) : l'écran Campagnes liste les campagnes, chacune avec son avancement (à commencer, chapitre en cours, terminée), et présente celle qu'on choisit ; il n'y en a qu'une pour l'instant, « La Lanterne noire », une suite d'expéditions écrites, les **chapitres**, liées par une histoire. Chaque chapitre impose son thème, son nombre d'étages, son objectif et un seigneur nommé, et s'ouvre et se clôt sur un court texte. « Préparer le chapitre » ouvre l'écran du groupe avec ce chapitre (le retour ramène aux campagnes) ; une expédition libre, elle, ne le propose pas. Le dernier étage d'un chapitre est au moins à sa profondeur minimale, les étages précédents un cran de moins chacun ; un groupe nettement plus fort que conseillé affronte le seigneur ordinaire de la profondeur, s'il est plus redoutable, sous le titre du chapitre. Réussi (retour victorieux, objectif rempli), un chapitre rapporte une prime (son taux × la profondeur du dernier étage, renommée comprise) et un point de renommée (sauf en difficulté facile), et ouvre le suivant ; raté, il peut être retenté. Entre deux chapitres, expéditions libres et contrats font progresser les héros.

   **Choix de campagne** : après les chapitres 2, 3 et 4, la guilde fait un choix (dans l'écran Campagnes) avant de pouvoir partir pour le chapitre suivant. Chaque option a un effet immédiat ou règle les chapitres suivants, et l'épilogue en tient compte :

   | Après | Choix | Option | Effet |
   |---|---|---|---|
   | Chapitre 2 | Maëlle | Qu'elle guide la guilde | Aux chapitres suivants, l'escalier de chaque étage est repéré dès l'arrivée |
   | | | Qu'elle prévienne les villages | 500 po tout de suite |
   | Chapitre 3 | La Lanterne d'aube | La garder pour l'assaut final | Au chapitre 5, le Porte-Nuit ne se régénère plus et perd sa présence terrifiante |
   | | | La rendre aux nains | Un objet unique au coffre (1 000 po s'il n'en reste aucun) |
   | Chapitre 4 | La faille | Poursuivre Morvan sur-le-champ | Chapitre 5 en 5 étages, Porte-Nuit à 75 % de ses PV, mais sans jamais se reposer |
   | | | Préparer l'assaut | Chapitre 5 en 7 étages, repos permis, 3 potions de soins en plus au départ |

   **Fin de la campagne** : le chapitre 5 réussi, un écran de fin raconte l'épilogue selon les choix, avec les héros de la guilde et le bilan de la campagne (expéditions, chapitres manqués). L'écran Campagnes permet ensuite de revoir l'épilogue ou de **recommencer la campagne** pour faire d'autres choix ; succès, statistiques et objets restent acquis.

   | Chapitre | Thème | Étages | Objectif | Profondeur minimale | Niveau conseillé | Taux |
   |---|---|---|---|---|---|---|
   | 1. La crypte profanée | Crypte | 3 | Vaincre le Profanateur | 3 | 1 | 60 po |
   | 2. Les cavernes du passeur | Cavernes | 4 | Libérer une éclaireuse à l'étage 3 | 5 | 5 | 70 po |
   | 3. La forge scellée | Forteresse naine | 5 | Retrouver la Lanterne d'aube (salle secrète de l'étage 4) | 7 | 6 | 80 po |
   | 4. Le sanctuaire | Donjon | 6 | Vaincre le Bourreau sans jamais se reposer | 9 | 8 | 90 po |
   | 5. Le cœur des ténèbres | Crypte | 7 (ou 5) | Vaincre le Porte-Nuit | 11 | 10 | 100 po |

   Le **Porte-Nuit**, seigneur du dernier chapitre, n'apparaît nulle part ailleurs : un mort-vivant qui frappe au corps à corps et à distance, crache un souffle de ténèbres, se régénère et terrifie à son premier tour. Il reste le seigneur du chapitre quel que soit le niveau du groupe, avec 10 % de PV en plus par cran de profondeur au-delà de la profondeur minimale.

   **Bâtiments de la guilde** (onglet « Bâtiments ») : construits une fois pour toutes, ils donnent un usage à l'or accumulé.

   | Bâtiment | Construction | Effet |
   |---|---|---|
   | Forge | 500 po | Améliore une arme, une armure ou un bouclier du coffre d'un point de bonus, jusqu'à +3 : 500 po pour +1, 1000 po pour +2, 1500 po pour +3. Ni anneau, ni cape, ni objet unique. |
   | Temple | 750 po | Ramène à la vie un héros mort, pour 200 po par niveau du héros. L'équipement perdu dans le donjon ne revient pas. |
   | Bibliothèque | 500 po | Un héros étudie et gagne un niveau : 1 po pour 2 PX manquants, sans dépasser le niveau du meilleur héros vivant de la guilde moins 1. Une recrue rattrape ainsi les vétérans. |
   **Succès et statistiques** (onglet « Succès ») : la guilde cumule les statistiques de toutes ses expéditions (victoires, défaites, monstres et seigneurs vaincus, dragons, plus grande profondeur, héros tombés à 0 PV et héros morts, or rapporté, contrats et chapitres de campagne réussis, campagnes terminées) et débloque 19 succès, annoncés au bilan de l'expédition ou dans la guilde : première victoire, 10 victoires, 100 puis 1 000 monstres, un dragon, profondeur 10 puis 20, victoire sans qu'aucun héros ne tombe, victoire sans repos, 10 000 po rapportées, 5 contrats, un héros au niveau 10 puis 20, 3 puis 9 objets uniques, les 3 bâtiments, un chapitre de campagne réussi, la campagne terminée, puis terminée sans manquer un seul chapitre. Les succès à venir montrent leur avancement.

2. **Expédition libre** : choisissez 1 à 4 héros vivants dans la **galerie** des figurines de la guilde : un clic ajoute ou retire un héros, son numéro donne l'ordre de marche (le n° 1 mène le groupe) et la fiche à droite détaille le héros survolé (PV, CA, caractéristiques, attaques, sorts, équipement). Choisissez ensuite la difficulté et, si vous le voulez, un **contrat** (voir plus bas). Les potions et les parchemins de la guilde partent avec eux. Le donjon s'adapte au niveau du groupe : sa **profondeur** (1 à 20) vaut le plus grand de l'étage et du niveau de référence du groupe, et fixe les monstres rencontrés, le seigneur du donjon, l'or et la qualité du butin (+1, +2 dès la profondeur 4, +3 dès 11). On choisit la **difficulté** au départ :

   | | Facile | Normal | Difficile |
   |---|---|---|---|
   | Niveau de référence | héros le plus faible | niveau moyen (arrondi) | héros le plus fort |
   | Taille des rencontres | × 0,75 | × 1 | × 1,3 |
   | Or des coffres / PX des monstres | × 0,75 / × 0,75 | × 1 / × 1 | × 1,5 / × 1,25 |
   | Coffres avec un objet magique | 15 % | 25 % | 40 % |
   | Bonus maximum des objets | selon la profondeur | selon la profondeur | un cran de plus (jusqu'à +3) |
   | Renommée d'un contrat réussi | aucune | +1 | +1 |

   Exemple avec un héros de niveau 6 et un de niveau 1 : profondeur 1 en facile, 4 en normal, 6 en difficile. La difficulté est enregistrée avec la partie (les anciennes sauvegardes sont en normal).
3. **Exploration** d'un donjon de 5 étages générés aléatoirement, dont le **thème** est tiré au sort à chaque expédition (affiché en haut du panneau et dans les sauvegardes) :

   | Thème | Étages | Monstres favoris |
   |---|---|---|
   | Donjon | Salles rectangulaires et couloirs | Ceux de la profondeur |
   | Crypte oubliée | Nombreuses petites salles à piliers | Morts-vivants : squelettes, zombies, goules, nécrophages, et deux monstres propres, le **spectre** et la **momie** (son poing effraie) |
   | Cavernes | Grottes aux formes irrégulières, boyaux sinueux | Bêtes : rats, loups, ours-hiboux, trolls, hydres, vers pourpres, et l'**araignée géante** (morsure empoisonnée) et l'**otyugh** (ses tentacules entravent) |
   | Forteresse naine | Grandes salles à colonnes, larges couloirs | Automates et envahisseurs : orcs, golems, géants du feu, et l'**armure animée**, la **gargouille** et le **golem de chair** |

   Chaque thème a ses textures de sol et de mur ; ses monstres favoris s'ajoutent à ceux de la profondeur et sortent trois fois plus souvent. Brouillard de guerre, coffres (or, potions, parchemins, armes et protections enchantées, objets magiques), escalier vers l'étage suivant, **repos long** une fois par étage (risque d'embuscade). Les objets trouvés vont dans le **sac du groupe** (touche I) : on peut les équiper aussitôt sur un héros, hors combat ; l'objet remplacé retourne dans le sac.
   **Objets magiques** (trouvés dans les coffres, de plus en plus puissants avec la profondeur ; une image chacun) :

   | Objet | Effet |
   |---|---|
   | Anneau / cape de protection | +1 à la CA et à tous les jets de sauvegarde (cumulables) |
   | Anneau de liberté d'action | Ni paralysé, ni entravé, ni ralenti |
   | Anneau de régénération | 1d6 PV au début de chacun de ses tours de combat |
   | Cape de déplacement | Attaques contre lui avec le désavantage jusqu'à ce qu'il soit touché ; l'illusion revient à son tour |
   | Baguette de projectiles magiques | Projectile magique, utilisable par tous |
   | Baguettes de toile d'araignée / de boules de feu | Toile d'araignée / Boule de feu, DD 15, réservées aux lanceurs de sorts |

   Les baguettes ont 7 charges (une par utilisation, une action), rechargées à chaque repos long. Les **parchemins** (Sommeil, Soins, Boule de feu, Retour à la vie) sont des consommables du groupe, comme les potions : un héros dont la classe connaît le sort le lit sans rien coûter sur sa réserve de sorts (menu **Objets magiques ▾** en combat, ou avec les sorts hors combat), avec son propre DD.

   **Objets uniques** (un seul exemplaire chacun, nom doré, bulle d'explication au survol) : à partir de la profondeur 3, rarement dans le coffre d'une salle secrète (8 %) ou dans le trésor du seigneur du donjon (25 %). Un objet que la guilde possède déjà (coffre, héros) ne se retrouve plus. Le marchand ne les vend pas mais les rachète à moitié prix.

   | Objet | Effet |
   |---|---|
   | Langue de feu (épée longue) | +2d6 dégâts de feu à chaque coup |
   | Masse de l'aube (masse d'armes) | Contre un mort-vivant : +2d6 radiants, JS de Sagesse DD 15 ou effrayé |
   | Fléau des dragons (épée à deux mains) | +3d6 contre les dragons |
   | Brise-rouages (hache d'armes) | +2d6 contre les créatures artificielles |
   | Arc de la sentinelle (arc long) | +2 au toucher, pas de désavantage pour tirer avec un ennemi au contact |
   | Harnois d'adamantium (harnois) | Les coups critiques contre le porteur deviennent des coups normaux |
   | Amulette de cicatrisation | À 0 PV, stabilisé sans jet contre la mort |
   | Anneau de vigilance | +5 à l'initiative |
   | Cape des braises | Qui frappe le porteur au contact subit 1d6 dégâts de feu |

   **Pièges et portes secrètes** : chaque étage cache 3 à 5 pièges (loin du départ, un sur deux dans un couloir) et, le plus souvent, une **salle secrète** derrière une porte dérobée, avec un coffre caché (deux fois plus d'or et toujours un objet, magique deux fois plus souvent).

   | Piège | Effet (dégâts selon la profondeur : 1d10, 2d10, 4d10, puis 10d10) |
   |---|---|
   | Fosse dissimulée | JS DEX pour se rattraper au bord, sinon dégâts contondants |
   | Fléchettes empoisonnées | Jet d'attaque du piège contre la CA, puis JS CON pour moitié (poison) |
   | Jet de flammes (profondeur 2+) | JS DEX pour moitié (feu), touche aussi les héros au contact |
   | Plafond piégé (profondeur 3+) | JS DEX pour moitié (contondants), touche aussi les héros au contact |

   - **Repérer** : un héros repère de lui-même un piège à 3 cases ou une porte secrète à 2 cases si sa Perception passive (10 + Sagesse, + maîtrise pour le roublard, le rôdeur et l'elfe) atteint le DD (12 à 15, +2 par palier de profondeur). **Fouiller [X]** (hors combat) : chaque héros fait un jet de Perception pour ce qui est à 5 cases et en vue ; une même cachette ne se fouille qu'une fois.
   - **Désamorcer [N]** (hors combat, piège repéré au contact) : le plus habile du groupe fait un jet de Dextérité (le roublard double sa maîtrise : expertise des outils de voleur) ; réussite : 10 PX par profondeur pour chaque héros ; raté de 5 ou plus : le piège se déclenche.
   - Les héros refusent de marcher sur un piège repéré et les chemins cliqués le contournent ; un piège ne sert qu'une fois. Les monstres ne les déclenchent jamais. Hors combat, un héros tombé dans un piège est relevé avec 1 PV par ses compagnons.
   **Salles spéciales** : une ou deux par étage (jamais dans la salle de départ ni chez le boss), signalées par un liseré doré. Le chef qui s'y arrête ouvre une fenêtre de choix (souris ou touches 1 à 9) ; « Partir » (ou Échap) la laisse en place, et le bouton **Examiner** la rouvre plus tard. Les jets sont faits par le héros le plus doué, contre un DD de 12 à 15 (+2 par palier de profondeur).

   | Salle | Choix |
   |---|---|
   | Fontaine mystérieuse | **Boire** (d6 : eau croupie, poison avec JS CON pour moitié ; soins de la moitié des PV ; eau miraculeuse : PV et réserves de sorts restaurés, et 25 PX par profondeur sur un 6) ou **remplir une fiole** (+1 potion) |
   | Autel oublié | **Prier** (Sagesse, + maîtrise du clerc et du paladin) ou **faire une offrande** (25 po par profondeur) : groupe **béni** jusqu'à la fin de l'étage, +1d4 aux attaques avec une arme et aux jets de sauvegarde ; **piller** : de l'or, mais les gardiens attaquent |
   | Prisonnier enchaîné | **Briser les chaînes** (Force, + maîtrise du guerrier, du barbare et du paladin ; un échec attire des monstres) ou **crocheter les fers** (Dextérité et expertise du roublard, DD −2 ; un échec brise le crochet). Libéré, il révèle tous les pièges et passages secrets de l'étage et donne sa bourse (+20 PX par profondeur) |
   | Grimoire runique | **Déchiffrer** (Intelligence, + maîtrise du magicien) : 50 PX par profondeur pour chaque héros et un parchemin, ou dégâts psychiques au lecteur en cas d'échec ; **emporter** : 50 po par profondeur |
4. **Combat** dès qu'un monstre vous repère : initiative (d20 + DEX), puis à chaque tour **déplacement** (vitesse en cases), une **action** (attaque, sort, foncer, esquiver, potion) et une **action bonus** selon la classe. Les figurines glissent d'une case à l'autre (les monstres jouent l'un après l'autre, une fois le précédent arrivé), la caméra suit en douceur, et chaque coup affiche son résultat au-dessus de la cible : dégâts, soins en vert, « raté », et un éclair avec une petite secousse sur les coups critiques.
5. Au **5e étage**, le seigneur du donjon : un ogre au début, puis minotaure, troll, géants, hydre, golems, dragons rouges et enfin un balor à la profondeur 20. Les dragons rouges crachent un **souffle de feu** en cône (16d6 sur 6 cases pour le jeune, 18d6 sur 12 cases pour l'adulte, JS DEX pour moitié), rechargé sur 5-6 au d6 au début de leur tour. **Victoire** : les héros rentrent à la guilde avec leurs PX, niveaux et équipement ; l'or, le butin trouvé dans les coffres, les potions et les parchemins restants vont au coffre commun. **Défaite** : tout le groupe meurt (il reste dans la liste des héros, marqué mort) et son équipement est perdu.

### Règles reprises du SRD

Jets d'attaque d20 + bonus contre la CA, coups critiques sur 20 (dés doublés) et échecs critiques sur 1, avantage/désavantage, jets de sauvegarde contre le DD des sorts, tours de magie illimités et réserve de sorts, **jets contre la mort** (à terre à 0 PV, 3 réussites = stabilisé, 3 échecs = mort), tactique de meute (rats, kobolds, loups), attaques multiples et régénération (troll) des monstres, morts-vivants, PX et montée **jusqu'au niveau 20** (table du SRD), bonus de maîtrise de +2 à +6, améliorations de caractéristique (+2 aux niveaux 4, 8, 12, 16, 19, plus 6 et 14 pour le guerrier, 10 pour le roublard).

Règles maison pour la progression : les PX des monstres sont **doublés**, et chaque nouvel étage est une **étape** : en arrivant à l'étage N, chaque héros survivant atteint au moins le niveau N.

Simplifications : grille où les diagonales coûtent 1 case, on peut traverser la case d'un allié (échange de place). Les emplacements de sorts du SRD deviennent une **réserve de sorts** unique (« Sorts 10/10 ») : un sort de niveau N a un **coût** de N (réserve de 2 au niveau 1, 45 au niveau 20) et les sorts de niveau 6 à 9 ne se lancent qu'une fois chacun par repos. Les sorts de zone n'atteignent que les ennemis, et le souffle des dragons que les héros.

### États

| État | Effets |
|---|---|
| Empoisonné | Désavantage à ses attaques. |
| Paralysé | Ne peut ni bouger ni agir (son tour est passé) ; rate d'office ses JS de Force et de Dextérité ; attaques contre lui avec l'avantage, et tout coup porté au contact est un critique. |
| Effrayé | Désavantage à ses attaques ; ne peut pas se rapprocher de ce qui l'effraie. |
| À terre | Désavantage à ses attaques ; attaques contre lui avec l'avantage au contact, le désavantage à distance. Se relève au début de son tour pour la moitié de son déplacement. |
| Entravé | Ne peut pas se déplacer ; désavantage à ses attaques et à ses JS de Dextérité ; attaques contre lui avec l'avantage. |
| Aveuglé | Désavantage à ses attaques ; attaques contre lui avec l'avantage. |
| Endormi | Comme paralysé (tour passé, JS de FOR et DEX ratés, avantage contre lui, critique au contact), mais se réveille dès qu'il subit des dégâts. |
| Étourdi | Ne peut ni bouger ni agir ; rate d'office ses JS de Force et de Dextérité ; attaques contre lui avec l'avantage. |
| Ralenti | Déplacement divisé par deux, -2 à la CA et aux JS de Dextérité, pas de réaction (ni attaque d'opportunité), une seule attaque par tour. |
| Transi | 2 cases de déplacement en moins à son prochain tour (Rayon de givre). |
| Moqué | Désavantage à son prochain jet d'attaque (Moquerie cruelle du barde). |

- **Sources** : morsure du **loup** (JS FOR DD 11 ou à terre), griffes de la **goule** (JS CON DD 10 ou paralysé ; les elfes y sont insensibles), **Présence terrifiante** du dragon rouge adulte (JS SAG DD 19 ou effrayé), poing de la **momie** (JS SAG DD 11 ou effrayé), morsure de l'**araignée géante** (JS CON DD 11 ou empoisonné), tentacules de l'**otyugh** (JS FOR DD 13 ou entravé), et les sorts Rayon empoisonné, Toile d'araignée, Immobilisation de personne / de monstre, Explosion solaire (aveugle).
- **Sorts de contrôle** : **Sommeil** (sans JS : 5d8 PV d'ennemis endormis autour de la cible, du plus faible au plus fort), **Injonction** (JS SAG ou à terre, et perd son prochain tour), **Terreur** (JS SAG ou effrayé : les ennemis à 3 cases fuient au lieu d'agir), **Lenteur** (JS SAG ou ralentis, 6 ennemis au plus), **Mot de pouvoir étourdissant** (sans JS, une cible de 150 PV au plus, puis JS CON à chaque tour).
- **Inspiration bardique** (barde) : pastille rose « I » sur l'allié, qui ajoute le dé à son prochain jet d'attaque ou de sauvegarde.
- **Tours de magie utilitaires** (gratuits, illimités) : **Rayon de givre** (magicien : 1d8 de froid à distance, la cible touchée est transie), **Poigne électrique** (magicien : 1d8 de foudre au contact, sans désavantage ; la cible touchée ne peut plus réagir jusqu'à son tour, on s'éloigne d'elle sans attaque d'opportunité), **Épargner les mourants** (clerc : stabilise un allié à 0 PV au contact), **Assistance** (clerc : +1d4 au prochain test de caractéristique d'un allié au contact : initiative, fouille, désamorçage, épreuve d'un événement), **Résistance** (clerc, niveau 4 : +1d4 au prochain jet de sauvegarde d'un allié au contact). Assistance et Résistance : un seul allié à la fois par clerc, pastille verte ou dorée « + », fin avec le combat (10 rounds au plus).
- **Durée** : la victime retente son jet de sauvegarde à la fin de chacun de ses tours (10 rounds au plus) ; tous les états prennent fin avec le combat. Le clerc les soigne avec **Restauration partielle** (empoisonné, paralysé, aveuglé).
- **Jets de sauvegarde des héros** : maîtrise dans ceux de leur classe (guerrier FOR/CON, roublard DEX/INT, magicien INT/SAG, clerc SAG/CHA, barbare FOR/CON, paladin SAG/CHA, rôdeur FOR/DEX, druide INT/SAG, barde DEX/CHA, ensorceleur CON/CHA, moine FOR/DEX, occultiste SAG/CHA ; le moine les maîtrise tous au niveau 14). Les halfelins ont l'avantage contre la peur, les nains contre le poison. Les seigneurs du donjon ont l'avantage contre les états.
- **Insensibles** : les morts-vivants au poison et au sommeil ; les golems au poison, à la paralysie, à la peur et au sommeil.
- Sur la carte, chaque état est une pastille colorée sur la figurine (V empoisonné, P paralysé, ! effrayé, T à terre, E entravé, A aveuglé, Z endormi, S étourdi, R ralenti, G transi, M moqué) ; la fiche du groupe et la cible les détaillent (bulle d'aide).

### Progression jusqu'au niveau 20

| Classe | Capacités | Sorts |
|---|---|---|
| Guerrier | Second souffle (1) · **Fougue** : une action de plus, une fois par repos (2 ; deux fois au 17) · Critique sur 19-20 (3), 18-20 (15) · 2 attaques (5), 3 (11), 4 (20) · Survivant : régénère sous la moitié de ses PV (18) | — |
| Roublard | Attaque sournoise 1d6 à 10d6 · Ruse (2) · **Esquive instinctive** : moitié des dégâts d'une attaque par round (5) · Insaisissable : jamais d'avantage contre lui (18) · Coup de chance (20) | — |
| Magicien | Sculpteur de sorts (2) · Évocation renforcée : + INT aux dégâts (10) · Arcanes supérieurs (11) · Maîtrise des sorts : Projectile magique et Rayon ardent gratuits (18) | Trait de feu, **Rayon de givre**, **Poigne électrique**, Projectile magique, Rayon empoisonné, Mains brûlantes, **Sommeil** (1) · Rayon ardent, Toile d'araignée, Immobilisation de personne (3) · **Terreur**, **Lenteur**, Boule de feu (5) · Flétrissement (7) · Cône de froid, Immobilisation de monstre (9) · Désintégration (11) · Doigt de mort (13) · **Mot de pouvoir étourdissant**, Explosion solaire (15) · Nuée de météores (17) |
| Clerc | Disciple de la vie : soins renforcés (1) · **Renvoi des morts-vivants** (2) puis destruction (5) · Frappe divine 1d8 (8), 2d8 (14) · Miracles (11) · Guérison suprême : soins au maximum (17) | Flamme sacrée, **Épargner les mourants**, **Assistance**, **Injonction**, Soins, Mot de guérison (1) · Prière de guérison (3, hors combat), Immobilisation de personne, **Restauration partielle** (3) · **Résistance** (4) · Esprits gardiens, **Retour à la vie**, Mot de guérison de groupe (5) · Soins de groupe, Colonne de flamme (9) · Guérison, Mise à mal (11) · Tempête de feu (13) · Explosion solaire (15) · Guérison de groupe (17) |
| Barbare | **Rage** en action bonus (2 à 6 par repos, illimitées au 20) : +2 à +4 aux dégâts au contact, dégâts subis divisés par deux, avantage aux JS de Force · Défense sans armure : CA 10 + DEX + CON (1) · **Attaque téméraire**, Sens du danger (2) · 2 attaques, +2 cases de déplacement (5) · Instinct sauvage : avantage à l'initiative (7) · Critique brutal : +1 dé (9), +2 (13), +3 (17) · Rage implacable (11) · Champion primitif : FOR et CON +4 (20) | — |
| Paladin | **Imposition des mains** : réserve de 5 × niveau PV (1) · **Châtiment divin** : +2d8 radiants pour un coût de 1, Défense : +1 CA en armure (2) · 2 attaques (5) · **Aura de protection** : + CHA aux JS des alliés à 2 cases (6 ; 6 cases au 18) · Aura de courage : alliés insensibles à la peur (10) · Châtiment amélioré : +1d8 radiant à chaque coup (11) | Demi-lanceur (Charisme, sorts dès le niveau 2) : Soins (2) · Restauration partielle (5) · Retour à la vie (9) |
| Rôdeur | Explorateur-né : vision +1 case (1) · Archerie : +2 au toucher à distance (2) · **Tueur de colosses** : +1d8 une fois par tour contre une cible blessée (3) · 2 attaques (5) · Esquive instinctive (15) · Tueur d'ennemis : + SAG au Tueur de colosses (20) | Demi-lanceur (Sagesse, sorts dès le niveau 2) : **Marque du chasseur** (action bonus, +1d6 à chaque coup d'arme), Soins (2) · Restauration partielle (5) · Tir de barrage (9) · Volée de flèches (17) |

| Druide | **Forme sauvage** en action bonus (2) : jusqu'à la fin du combat, 4 × niveau + 4 PV temporaires et griffes 2d6 + SAG (2d8 au 6, 2d10 au 10, 2d12 au 14), deux fois par repos ; pas de sort sous cette forme avant Sorts de la bête (18) · Archidruide : forme sauvage illimitée (20) | Sagesse : **Flammes**, Assistance, Soins, Mot de guérison, **Vague tonnante**, **Enchevêtrement** (1) · Restauration partielle, Immobilisation de personne (3) · Résistance (4) · **Appel de la foudre** (5) · Flétrissement, **Tempête de grêle** (7) · Soins de groupe (9) · Guérison (11) · Tempête de feu (13) · Explosion solaire (15) |
| Barde | **Inspiration bardique** en action bonus : +1d6 (d8 au 5, d10 au 10, d12 au 15) au prochain jet d'attaque ou de sauvegarde d'un allié à 12 cases, CHA fois par repos (1) · Touche-à-tout : moitié de la maîtrise à l'initiative, la Perception, le désamorçage et les épreuves (2) · Contre-charme : alliés à 6 cases avantagés contre la peur (6) · Secrets magiques (10) · Inspiration supérieure (20) | Charisme : **Moquerie cruelle**, Soins, Mot de guérison, Sommeil, **Murmures dissonants** (1) · Immobilisation de personne, Restauration partielle (3) · Terreur, Lenteur (5) · Soins de groupe, Immobilisation de monstre (9) · Boule de feu, Retour à la vie (10) · Mot de pouvoir étourdissant (15) · **Mot de pouvoir mortel** (17) |
| Ensorceleur | Lignée draconique : CA 13 + DEX sans armure, +1 PV par niveau (1) · Points de sorcellerie : autant que son niveau (2) · **Sort accéléré** : 2 points pour lancer son prochain sort en action bonus (3) · Affinité élémentaire : + CHA aux sorts de feu (6) · Restauration ensorcelée (20) | Charisme : Trait de feu, Rayon de givre, Poigne électrique, Projectile magique, Mains brûlantes, Sommeil (1) · Rayon ardent, Immobilisation de personne, Toile d'araignée (3) · Boule de feu, Lenteur, Terreur (5) · Cône de froid, Immobilisation de monstre (9) · Désintégration (11) · Doigt de mort (13) · Mot de pouvoir étourdissant, Explosion solaire (15) · Nuée de météores (17) |
| Moine | Défense sans armure : CA 10 + DEX + SAG · **Arts martiaux** : mains nues 1d4 (1d6 au 5, 1d8 au 11, 1d10 au 17), une frappe en action bonus après avoir attaqué (1) · **Ki** (autant que son niveau) : **Déluge de coups**, Défense patiente, Pas du vent ; +2 cases (2 ; jusqu'à +6 au 18) · Parade de projectiles (3) · 2 attaques, **Frappe étourdissante** (5) · Dérobade (7) · Pureté du corps : immunisé contre le poison (10) · Âme de diamant (14) · Perfection de l'être (20) | — |
| Occultiste | **Magie de pacte** : petite réserve de sorts (1 au niveau 1, 20 au 17), dont la moitié revient après chaque combat · Pacte du Fiélon : CHA + niveau PV temporaires quand il abat un ennemi (1) · Décharge déchirante : + CHA à chaque rayon (2) · **Arcanum mystique** : sorts de niveau 6 à 9 gratuits, une fois par repos chacun (11) | Charisme : **Décharge occulte** (1 rayon de 1d10, 2 au 5, 3 au 11, 4 au 17), **Maléfice** (action bonus, +1d6 à chaque coup), Mains brûlantes, Injonction (1) · Rayon ardent, Immobilisation de personne (3) · Terreur, Boule de feu (5) · Flétrissement (7) · Colonne de flamme, Immobilisation de monstre (9) · **Cercle de mort** (11) · Doigt de mort (13) · Mot de pouvoir étourdissant (15) · Mot de pouvoir mortel (17) |

Les demi-lanceurs (paladin, rôdeur) ont la réserve de sorts d'un lanceur de moitié leur niveau (2 au niveau 2, 20 au niveau 20), et des sorts de niveau 5 au plus. Nouveaux sorts : **Vague tonnante** (ennemis au contact, JS CON, 2d8), **Enchevêtrement** (JS FOR ou entravés, à 2 cases de la cible), **Murmures dissonants** (JS SAG, 3d6), **Appel de la foudre** (3d10), **Tempête de grêle** (4d10), **Cercle de mort** (8d6 à 3 cases), **Mot de pouvoir mortel** (tue sans JS une créature de 100 PV au plus).

Les tours de magie gagnent un dé aux niveaux 5, 11 et 17. **Retour à la vie** ramène un héros mort pendant l'expédition (avec 1 PV). La fiche d'un héros, dans la guilde, liste ses capacités et le prochain palier à débloquer.

![Groupe de niveau 18 contre un géant du feu et un golem de pierre](docs/capture_niveau18.png)

## Sauvegardes

- 5 emplacements au choix (menu pause ou F5, hors combat), plus une **sauvegarde automatique** à chaque nouvel étage et en revenant au menu.
- Menu principal : « Continuer l'expédition » reprend l'expédition en cours à sa sauvegarde la plus récente (son lieu est rappelé sous le bouton, grisé s'il n'y a pas d'expédition en cours : les sauvegardes d'une expédition terminée depuis restent dans « Charger »), « Charger » affiche toutes les sauvegardes (groupe, étage, niveau, or, date), avec suppression possible ; une sauvegarde d'une expédition terminée depuis est signalée et ne se charge plus (ses héros sont déjà rentrés, elle serait réglée deux fois).
- En cas de défaite, seule la sauvegarde automatique est effacée : vos emplacements manuels restent disponibles pour retenter.
- Fichiers : `%APPDATA%\Godot\app_userdata\Lames & Lanternes\sauvegardes\`, la guilde dans `guilde.txt` au même endroit. Les tests utilisent un dossier séparé.

### Attaques d'opportunité

Quitter le contact d'un ennemi (s'éloigner d'une case adjacente à lui vers une case qui ne l'est plus) lui permet de porter une attaque au corps à corps avec sa **réaction** : une seule par round, qu'il soit héros ou monstre. Tourner autour de lui sans le quitter ne provoque rien.

- **Se désengager** (touche E) : pour une action, le héros se déplace sans provoquer d'attaque d'opportunité jusqu'à la fin de son tour. Le **roublard** le fait en action bonus (Ruse) et garde son action pour attaquer.
- Pas de réaction pour une créature paralysée, inconsciente ou en fuite (Renvoi des morts-vivants), ni pour un tireur sans arme de contact ; l'Esquive instinctive du roublard consomme aussi sa réaction.
- Une attaque d'opportunité qui met le fuyard à terre, l'entrave ou le paralyse (loup, goule) l'arrête net ; un héros qui tombe inconscient finit son tour.
- En combat, le panneau du tour prévient quand le héros actif est au contact d'un ennemi qui peut le frapper ainsi.

## Commandes

Le déplacement suit la position des touches : ZQSD sur un clavier AZERTY, WASD sur un QWERTY.

| Touche | Effet |
|---|---|
| Flèches / ZQSD / pavé numérique (7-9-1-3 en diagonale) | Se déplacer ; vers un monstre = attaque au contact |
| Clic gauche | Cibler un monstre (deux clics ou double-clic = attaquer), choisir un allié à soigner, se déplacer vers une case |
| Clic droit | Menu de la case : attaquer, lancer un sort sur la créature, potion ou soins sur un allié, désamorcer un piège, descendre, aller ici, examiner |
| Survol d'une case | Trajet affiché case par case, avec le nombre de cases ; en combat, les points passent au rouge au-delà du déplacement restant, et un « ! » orange marque la case d'où partirait une attaque d'opportunité |
| Forme du curseur | Viseur sur un ennemi, main sur un allié ou un objet (coffre, escalier, piège…), flèches sur une case accessible, sens interdit hors de portée |
| Survol d'une figurine | Bulle sous la figurine (au-dessus en bas de carte) : nom, PV, CA, états ; classe et niveau pour un héros |
| Sort choisi dans **Sorts ▾** | Visée à la souris : la zone touchée s'affiche au survol (rouge hors de portée), un clic lance le sort ; clic droit ou Échap pour annuler |
| Molette | Zoom sur la carte |
| Bouton du milieu (glisser) | Faire glisser la carte pour regarder ailleurs ; elle se recentre au mouvement suivant |
| F | Attaquer la cible (hors d'atteinte, le héros s'en approche d'abord, en enjambant ses alliés) |
| 1 à 9, 0 | Sorts du héros actif, dans l'ordre du menu **Sorts ▾** (le bouton ouvre la liste avec coûts et descriptions) |
| B | Action bonus (second souffle / ruse / rage / forme sauvage / inspiration bardique / frappe à mains nues du moine) |
| C | Fougue (guerrier, après avoir utilisé son action), attaque téméraire (barbare), châtiment divin (paladin), sort accéléré (ensorceleur), déluge de coups (moine) |
| T | Renvoi des morts-vivants (clerc), imposition des mains (paladin), frappe étourdissante (moine) |
| G / V | Foncer / Esquiver (le moine, son action utilisée, le fait en action bonus pour 1 point de ki) |
| E | Se désengager (le roublard : en action bonus) |
| P | Potion |
| I | Sac du groupe : équiper le butin trouvé (hors combat) |
| Tab | Cible suivante (combat) / changer de chef (exploration) |
| Espace | Fin du tour |
| R / Entrée | Repos long / descendre l'escalier |
| X / N | Fouiller (pièges, portes secrètes) / désamorcer un piège repéré |
| F5 / F9 | Sauvegarder / charger une partie |
| Échap | Annuler la visée d'un sort, sinon menu pause : reprendre, sauvegarder, charger, volumes du son, retour au menu principal |
| M | Couper / rétablir le son |
| F1 | Aide des commandes |

## Architecture

```
scripts/
  data/game_data.gd     races, classes, sorts, monstres, tables de règles
  core/dice.gd          dés à graine reproductible ("2d6+3", critiques, 4d6)
  core/creature.gd      héros et monstres (données pures, sérialisables)
  core/dungeon.gd       génération des étages, ligne de vue, champ de vision
  core/guild.gd         la guilde : héros permanents, coffre commun, or, potions, marchand, bâtiments, contrats
  core/contracts.gd     contrats de la guilde : tableau, objectifs, primes
  core/campaign.gd      campagne : chapitres écrits (thème, étages, objectif, seigneur, textes), choix et leurs effets, épilogue, avancement
  core/achievements.gd  succès de la guilde et statistiques suivies
  core/game_state.gd    état autoritaire : apply_action(), combat, IA des monstres, sauvegarde
  core/auto_player.gd   joueur automatique (tests et démo)
  core/lang.gd          langue du jeu : Lang.t() / Lang.f(), réglage de la langue
  net/game_session.gd   autoload « Session » : seul point d'entrée de l'interface vers l'état ; réseau multijoueur (ENet)
  ui/sons.gd            autoload « Sons » : bruitages, musiques en fondu enchaîné, volumes
  ui/                   menu, création de personnages, écran de jeu, rendu de la carte
  ui/tutorial.gd        tutoriel de la première expédition : conseils en jeu, groupe conseillé
  ui/menu_screen.gd     menu principal : continuer, campagnes, expédition libre, guilde, charger, réglages, nouveautés
  ui/campaign_screen.gd écran Campagnes : liste des campagnes, chapitres, choix entre chapitres, épilogue
  ui/epilogue_screen.gd écran de fin de la campagne : épilogue selon les choix, héros, bilan
  ui/updater.gd         mise à jour automatique depuis les releases GitHub (jeu exporté Windows)
locale/en.po            traduction anglaise des textes du jeu
tests/                  tests sans affichage
assets/minis/           figurines (une par classe de héros et par type de monstre)
assets/decor/           textures du sol, des murs, de l'escalier, des coffres, des pièges, de la porte secrète et des salles spéciales
assets/items/           icônes des objets (armes, armures, bouclier, amulette, anneaux, capes, baguettes, parchemins, potion)
assets/sons/            bruitages (WAV)
assets/musiques/        musiques d'ambiance en boucle (OGG)
tools/gen_minis.py      script de génération des figurines (ComfyUI local + rembg)
tools/gen_sons.py       script de génération des bruitages et musiques (ComfyUI local)
tools/gen_logos.py      script de génération du logo
tools/traductions.py    extraction et vérification des traductions
```

Toute la logique est **séparée de l'affichage** : l'interface n'envoie que des actions (`{"type": "attack", "target": 12}`) à `Session.submit()`, qui les fait valider et appliquer par `GameState`.

### Multijoueur

**Jouer à plusieurs** : menu principal → **Multijoueur**. Chaque joueur indique son nom.
- **En ligne** (par Internet, sans aucun réglage) : l'hôte clique sur « Héberger une partie en ligne » ; sa partie apparaît dans la liste « Parties en ligne » des autres joueurs, qui la rejoignent d'un clic (une partie complète ou d'une autre version est grisée). Le menu principal propose aussi un **chat en ligne** avec tous les joueurs connectés (à rejoindre une fois, retenu ensuite ; un clic sur un nom masque ses messages), et chaque partie a son chat, dans le salon et sous le journal en jeu.
- **Réseau local ou adresse IP** (section repliée sous la liste) : l'hôte clique sur « Héberger » (port 24660 par défaut) ; le salon affiche l'adresse de son ordinateur, à donner aux autres. Sur le même réseau, cela suffit ; par Internet, l'hôte doit ouvrir ce port (UDP) sur sa box et autoriser le jeu dans son pare-feu.
- Les autres saisissent cette adresse et cliquent sur « Rejoindre » (jusqu'à 4 joueurs, avec la même version du jeu : un joueur d'une autre version est refusé avec un message).
- Dans le salon, **chaque joueur amène un seul héros de sa propre guilde** : l'hôte choisit le sien (avec la difficulté et le contrat), les autres le leur dans le salon (ou en recrutent un). À la fin de l'expédition, chaque héros rentre dans la guilde de son joueur avec son expérience, son niveau et son équipement (mort, il y revient mort ; groupe vaincu, son équipement est perdu), et l'or est partagé à parts égales ; le butin du sac, les potions et la prime du contrat vont à l'hôte. Un joueur qui part en cours de route laisse son héros à l'hôte ; s'il revient sous le même nom, il le retrouve, sinon son héros ne rentre pas chez lui. « Partir en expédition ! » lance la partie chez tout le monde ; « Reprendre l'expédition en cours » recharge la dernière sauvegarde de l'hôte.
- En exploration, chacun déplace le groupe ; en combat, chaque joueur joue le tour de ses héros (les autres voient « attendez votre tour »). Seul l'hôte sauvegarde ; à la fin de l'expédition, tout le monde retourne au salon.

La couche réseau est dans `game_session.gd` (autoload `Session`), l'écran du salon dans `lobby_screen.gd`.
- En ligne : le **relais** (`serveur/relais`, un Worker Cloudflare avec un Durable Object, dans l'offre gratuite) reçoit les connexions WebSocket de tous les joueurs, hôte compris : aucune connexion entrante chez personne, donc aucun port à ouvrir. Il tient la liste des parties ouvertes et le chat du menu (30 derniers messages gardés, 200 caractères, anti-rafale, 8 connexions par adresse), et fait suivre les paquets d'une partie : un joueur n'écrit qu'à l'hôte, l'hôte à un joueur ou à tous, et le relais marque chaque paquet de son vrai expéditeur. Côté jeu, `RelayPeer` (`relay_peer.gd`) est un `MultiplayerPeer` comme ENet : `Session.host_online()` / `join_online(code)` remplacent `host_game()` / `join_game()` et tout le reste (RPC, salon, synchronisation) est identique. La liste des parties et le chat du menu passent par l'autoload `EnLigne` (`online.gd`, réglages dans `user://en_ligne.cfg`) ; le chat de la partie par l'hôte (`Session.send_chat()`, signal `chat_received`). Adresse du relais : `EnLigne.DEFAULT_URL` (vide : jeu en ligne masqué), ou `-- --relais=<url>` au lancement.
- **Modération** du chat du menu : `python tools/relais_admin.py liste` (messages gardés avec leur numéro et leur source, bannissements, parties ouvertes), `supprimer <n°>` (le message disparaît aussi de l'écran des joueurs), `vider`, `bannir --nom <nom>` (ne peut plus écrire) ou `bannir --source <source>` (adresse déconnectée et refusée), avec `--minutes` (24 h par défaut) et `--effacer` (retire aussi ses messages), puis `lever`. La source est un pseudonyme de l'adresse de l'auteur (empreinte salée) : on bannit une adresse sans la voir. L'outil s'adresse au relais (`POST /admin`) avec une clé secrète : le secret `ADMIN_KEY` du Worker, jamais dans le jeu ni dans le dépôt, lu par l'outil dans la variable `LAMES_RELAIS_CLE` ou le fichier `~/.lames-relais-cle`. Sans ce secret, la modération est fermée.
- Mettre le relais en ligne (compte Cloudflare gratuit) : dans `serveur/relais`, `npm install`, `node node_modules/wrangler/bin/wrangler.js login`, puis `... deploy` (`npx wrangler` ne marche pas dans un dossier dont le nom contient `&`) ; reporter l'adresse obtenue (`wss://lames-relais.<compte>.workers.dev/ws`) dans `EnLigne.DEFAULT_URL`. Clé de modération : générer une longue clé aléatoire, la garder dans `~/.lames-relais-cle`, et la donner au Worker avec `... secret put ADMIN_KEY`. Essai local : `... dev --port 8787 --var ADMIN_KEY:cle-de-test-locale`, puis le jeu avec `-- --relais=ws://127.0.0.1:8787/ws` (et l'outil avec `--url http://127.0.0.1:8787`).
- Salon : à la connexion, un joueur envoie son nom et sa version (`_rpc_hello`) ; l'hôte tient la liste des joueurs, son héros et celui que chaque joueur amène (`bring_hero` : le héros envoyé par le joueur, vérifié par l'hôte), et l'envoie à tous à chaque changement (`_rpc_lobby`, signal `lobby_changed`). Tant que `Session.playing` est faux, aucun état de partie n'est envoyé. `start_net_expedition()` et `resume_net_expedition()` donnent à chaque héros son joueur (`owner_peer`). Dans l'expédition, un héros amené par un autre joueur a un uid négatif et `GameState.guests` retient son joueur (nom) et son uid dans sa guilde : `finish_expedition()` ne le met pas dans la guilde de l'hôte mais le renvoie à son joueur avec sa part de l'or (`_rpc_hero_back`) ; `back_to_lobby()` ramène tout le monde au salon (signal `lobby_opened`).
- Un joueur héberge (`Session.host_game(port)`, ENet, port 24660 par défaut, jusqu'à 4 joueurs) ; les autres rejoignent (`Session.join_game(adresse, port)`, puis signal `net_connected` ou `net_failed`).
- Seul l'hôte exécute `GameState.apply_action()` et l'IA des monstres. Un joueur qui a rejoint envoie ses actions à l'hôte (`submit()` → RPC) ; l'hôte les applique au nom de l'expéditeur (jamais l'identifiant que l'expéditeur annonce) après en avoir filtré les valeurs (pas d'objet, une direction de déplacement doit être un `Vector2i`).
- Chaque héros a un propriétaire (`Creature.owner_peer`) ; l'hôte confie un héros à un joueur connecté avec `Session.assign_hero(id, peer)`. En combat, `GameState` refuse l'action d'un autre joueur que celui dont le héros a le tour ; hors combat, chaque joueur déplace le groupe ensemble.
- Après chaque changement, l'hôte envoie à tous l'état complet (`GameState.net_dict()` : la sauvegarde, plus l'événement en attente, les alertes et le compteur du journal ; environ 20 Ko, moins de 3 Ko compressé en zstd) avec les nouvelles lignes du journal, les bruitages et les effets. Chez les autres joueurs, `Session` émet les mêmes signaux qu'en solo (`state_changed`, `log_added`, `sounds_played`, `fx_played`, plus `state_reset` pour une nouvelle expédition) : l'écran de partie ne voit pas la différence. Un joueur qui arrive en cours de partie reçoit aussitôt l'état et le journal.
- L'expédition, la guilde et les sauvegardes restent celles de l'hôte : ailleurs, `save_game()` et le retour à la guilde sont refusés (`Session.remote_state`). Quand un joueur part, l'hôte reprend ses héros pour que la partie ne reste pas bloquée sur son tour ; quand l'hôte ferme la partie, les autres reçoivent `net_closed`.
- L'état complet plutôt que de rejouer les actions de chaque côté (les dés à graine le permettraient) : aucune désynchronisation possible, pour quelques Ko par action.

## Figurines

Les 33 figurines de `assets/minis/`, le décor de `assets/decor/` et les icônes de `assets/items/` ont été générés sur le serveur ComfyUI local (Flux schnell), puis détourées avec rembg. Pour en ajouter ou en refaire une, lancez ComfyUI et exécutez :

```
<dossier ComfyUI>\venv\Scripts\python.exe tools\gen_minis.py <dossier_sortie> <clé1,clé2|all|decor|objets> [graines]
```

Copiez ensuite le fichier `<clé>.png` dans `assets/minis/`. La clé est le nom de la classe ou du monstre, comme dans `game_data.gd`. Sans image, le jeu affiche un pion rond marqué d'une lettre.

## Son

Les 22 bruitages de `assets/sons/` et les musiques de `assets/musiques/` ont été générés en local avec ComfyUI : **Stable Audio Open 1.0** pour les bruitages (licence Stability AI Community), **ACE-Step** pour les musiques (Apache 2.0). La partie déclenche les bruitages (`GameState.sfx()`, transmis par `Session.sounds_played`) ; l'autoload `Sons` les joue et enchaîne la musique du menu, de l'exploration et du combat. Volumes et coupure se règlent dans l'écran **Réglages** du menu principal ou dans le menu pause (enregistrés dans `user://reglages.cfg`). Un fichier absent est simplement ignoré.

Pour refaire un son (ComfyUI lancé avec `--fp32-vae --disable-dynamic-vram`, nécessaires au décodeur d'ACE-Step sur certaines cartes graphiques) :

```
<dossier ComfyUI>\venv\Scripts\python.exe tools\gen_sons.py <dossier_sortie> <clé1,clé2|bruitages|musiques> [graines]
```

## Langues

Le jeu existe en **français** et en **anglais** : choix dans les Réglages (« Langue du système » par défaut : français si Windows est en français, anglais sinon), enregistré dans `user://langue.cfg`.

Le français est la langue source : chaque texte français du code sert d'identifiant, et `locale/en.po` en donne la traduction anglaise. Godot traduit tout seul le texte fixe des boutons, étiquettes et infobulles ; les phrases composées passent par `Lang.f("%s attaque %s", [a, b])` (gabarit traduit, puis chaque argument texte qui a une traduction : nom de monstre, d'objet, de sort), les autres textes par `Lang.t("...")` (`scripts/core/lang.gd`). Les données (`game_data.gd`, `campaign.gd`...) restent en français et sont traduites à l'affichage.

Après avoir ajouté ou modifié un texte :
```
python tools/traductions.py extraire     # ajoute les nouveaux textes à locale/en.po (traduction vide)
python tools/traductions.py manquants    # liste ce qui reste à traduire
python tools/traductions.py verifier     # échoue s'il manque une traduction, si un %s / %d diffère, ou si une traduction est elle-même un texte français traduit autrement
```
Les `%s` et `%d` d'une traduction gardent l'ordre du français (Godot ne sait pas les réordonner). La vérification tourne à chaque pull request. Les notes de version ont leur propre fichier anglais, `data/versions.en.md` (mêmes sections que `data/versions.md`). Le texte des releases GitHub est en anglais puis en français. La page de présentation existe dans les deux langues : `docs/index.html` en anglais à l'adresse principale du site, `docs/fr/index.html` en français (style commun dans `docs/style.css`, lien de l'une à l'autre en haut à droite) ; un navigateur en français est envoyé sur la page française, sauf si le visiteur a choisi l'anglais. Une modification de l'une se reporte dans l'autre. L'exécutable du jeu et la description du dépôt sur GitHub sont en anglais.

Ce README est la version française de [README.md](README.md), en anglais, que GitHub affiche en page d'accueil du dépôt : une modification de l'un se reporte dans l'autre, dans la même pull request.

## Tests

```
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/run_tests.gd   # règles, niveaux 1 à 20, difficultés, états, attaques d'opportunité, barbare / paladin / rôdeur, druide / barde / ensorceleur / moine / occultiste, campagne, sauvegarde, version anglaise (12 parties jouées en anglais), 5 × 40 parties simulées (une série par difficulté, plus deux avec les nouvelles classes) + 3 × 24 à haut niveau + 5 × 16 chapitres de campagne
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/ui_smoke.gd    # menu, création, jeu, reprise, campagne, tutoriel, choix de la langue, notes de version
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/net_test.gd    # multijoueur : un hôte et un joueur reliés en ENet sur cette machine
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/relay_test.gd  # jeu en ligne : liste des parties, chats, partie et refus par le relais (lancé avant en local, voir Multijoueur)
Godot_v4.7.2-stable_win64_console.exe --headless --path . -s tests/diag.gd -- 3 4 # journal d'une partie (graine, nb de héros)
```

**Sur GitHub** (`.github/workflows/tests.yml`) : à chaque pull request vers `main`, à chaque fusion et à la demande (onglet Actions), Godot 4.7.2 pour Linux (empreinte SHA-256 vérifiée) lance le test de l'interface, le test réseau, puis la suite complète des règles. `tests/ci_run.sh` fait échouer la série sur une ligne « ÉCHEC », une erreur de script, une ligne de succès absente ou un test bloqué (durée maximale). Le résultat s'affiche dans la pull request avant sa fusion.

## Licence des règles

Ce jeu reprend du contenu du System Reference Document 5.1 (« SRD 5.1 ») de Wizards of the Coast LLC, disponible sur https://dnd.wizards.com/resources/systems-reference-document. Le SRD 5.1 est sous licence Creative Commons Attribution 4.0 International (https://creativecommons.org/licenses/by/4.0/legalcode).

Le jeu s'écarte de ces règles au fil de son développement ; seule la part reprise du SRD 5.1 relève de cette licence, le reste du jeu étant sous GPL v3 (voir ci-dessous).

## Licence et crédits

- **Code source** : GNU General Public License v3 (voir [LICENSE](LICENSE)). Vous pouvez étudier, modifier et redistribuer le jeu, à condition de publier vos modifications sous la même licence.
- **Images** (figurines, décor, objets, logo) : générées localement avec FLUX.1 [schnell] (Black Forest Labs, Apache 2.0) via ComfyUI, détourées avec rembg.
- **Bruitages** : générés avec Stable Audio Open 1.0 — Powered by Stability AI (Stability AI Community License).
- **Musiques** : générées avec ACE-Step (Apache 2.0).
- **Règles** : SRD 5.1 de Wizards of the Coast, CC-BY-4.0 (voir ci-dessus). « Lames & Lanternes » n'est ni affilié à Wizards of the Coast ni approuvé par eux.

## Contribuer

Les propositions sont les bienvenues sous forme de *pull request* : la branche `main` est protégée et chaque modification est relue et validée par l'auteur avant d'être intégrée.
