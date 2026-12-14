# Améliorations de Lames & Lanternes

Pistes d'amélioration du jeu et suivi de leur avancement.

## Suivi

Chaque amélioration passe par quatre statuts :

| Statut | Signification |
|---|---|
| ⬜ À faire | Pas encore commencée. |
| 🔨 Fait | Développée, tests automatiques passés, pas encore dans une version jouable. |
| 🧪 À tester | Disponible dans une version à lancer : en attente du test en jeu. |
| ✅ Validé | Testée en jeu et approuvée. |

Priorité : **1** = à faire en premier (meilleur rapport impact / effort), **2** = ensuite, **3** = plus tard, **4** = idée à étudier avant de décider.

Pour suivre une amélioration, mettre à jour sa colonne **Statut** et noter dans **Notes** la version concernée (par exemple `2026.12.04.0`) ou le lien de la pull request.

## 1. Contenu de jeu

| N° | Amélioration | Priorité | Statut | Notes |
|---|---|---|---|---|
| C1 | **États** (empoisonné, paralysé, effrayé, à terre, entravé…) appliqués par les sorts et les monstres (araignée qui empoisonne, goule qui paralyse, sort d'Immobilisation) | 1 | ✅ Validé | `2026.12.03.2` : 6 états, 5 nouveaux sorts, loup / goule / dragon |
| C2 | **Attaques d'opportunité** : quitter le contact d'un ennemi provoque une attaque | 1 | ✅ Validé | `2026.12.03.2` : réaction, Se désengager (Ruse du roublard), avertissement dans le panneau du tour |
| C3 | **Nouvelles classes simples** : paladin, rôdeur, barbare | 1 | ✅ Validé | `2026.12.03.2` : capacités jusqu'au niveau 20, demi-lanceurs, 3 figurines |
| C4 | **Nouvelles classes à sorts** : druide, barde, ensorceleur (et les autres classes du SRD) | 3 | 🧪 À tester | `2026.12.06.0` : Les cinq classes restantes du SRD : druide (forme sauvage), barde (inspiration, touche-à-tout, contre-charme), ensorceleur (sorcellerie, sort accéléré, affinité élémentaire), moine (arts martiaux, ki, frappe étourdissante, dérobade), occultiste (magie de pacte, décharge occulte, maléfice, arcanum) ; 11 nouveaux sorts |
| C5 | **Souffle des dragons** | 2 | 🧪 À tester | `2026.12.04.0` : Cône de feu (jeune dragon rouge : 16d6, 6 cases, DD 17 ; adulte : 18d6, 12 cases, DD 21), JS DEX pour moitié, recharge sur 5-6 au d6 ; le dragon vise le plus de héros possible ; cases embrasées à l'écran |
| C6 | **Sorts de contrôle** (Immobilisation, Sommeil, Toile d'araignée…) | 2 | ✅ Validé | `2026.12.04.0` : Immobilisation et Toile d'araignée avec C1 ; ajoutés : Sommeil, Terreur, Lenteur, Mot de pouvoir étourdissant (magicien), Injonction (clerc) et 3 états (endormi, étourdi, ralenti) |
| C7 | **Thèmes de donjon** (crypte, caverne, forteresse naine…) avec décor et monstres propres | 2 | ✅ Validé | `2026.12.04.0` : Crypte, cavernes, forteresse naine (plus le donjon classique), tirés au sort à chaque expédition : forme des étages, textures, monstres favoris ; 7 nouveaux monstres (spectre, momie, araignée géante, otyugh, armure animée, gargouille, golem de chair) ; 12 images (7 figurines, 5 textures) validées |
| C8 | **Pièges et portes secrètes** | 2 | ✅ Validé | `2026.12.04.0` : 4 pièges (fosse, fléchettes empoisonnées, jet de flammes, plafond piégé), 3 à 5 par étage ; salle secrète avec coffre caché ; Perception passive, Fouiller [X], Désamorcer [N] (expertise du roublard) ; 5 images (4 pièges, porte secrète) validées |
| C9 | **Salles spéciales et événements à choix** (autel, fontaine, prisonnier à libérer…) | 2 | ✅ Validé | `2026.12.04.1` : fontaine, autel (bénédiction pour l'étage), prisonnier (révèle pièges et passages secrets), grimoire : 1 ou 2 par étage, fenêtre de choix, jets du héros le plus doué ; 4 images validées |
| C10 | **Nouveaux objets** : parchemins, baguettes, anneaux, capes | 2 | ✅ Validé | 4 parchemins (Sommeil, Soins, Boule de feu, Retour à la vie), 3 baguettes, 3 anneaux, 2 capes ; 12 images validées |
| C11 | **Objets uniques** avec un effet propre (pas seulement +1/+2/+3) | 3 | ✅ Validé | `2026.12.05.0` : 9 objets en un seul exemplaire (Langue de feu, Masse de l'aube, Fléau des dragons, Brise-rouages, Arc de la sentinelle, Harnois d'adamantium, Amulette de cicatrisation, Anneau de vigilance, Cape des braises) ; coffre caché ou trésor du seigneur du donjon dès la profondeur 3 ; nom doré ; 9 images |
| C12 | **Longueur de donjon variable** : de 2 à 10 étages au lieu de 5 | 4 | ⬜ À faire | À voir : choix libre à chaque expédition, ou seulement dans la campagne (P2b) ; la campagne fait déjà varier la longueur (3 à 6 étages selon le chapitre) |
| C13 | **Tours de magie utilitaires** : Épargner les mourants, Assistance, Résistance (clerc) ; Poigne électrique, Rayon de givre (magicien) | 2 | 🧪 À tester | `2026.12.06.0` : Magicien : Rayon de givre (1d8 de froid, cible transie : 2 cases de déplacement en moins à son prochain tour) et Poigne électrique (1d8 de foudre au contact, sans désavantage, cible privée de réaction : on la fuit sans attaque d'opportunité). Clerc : Épargner les mourants (stabilise un allié à 0 PV), Assistance (+1d4 au prochain test : initiative, fouille, désamorçage, événement), Résistance au niveau 4 (+1d4 au prochain JS) ; un allié à la fois, fin avec le combat. Visée à la souris sur un allié, menu des sorts hors combat |

## 2. Progression à long terme

| N° | Amélioration | Priorité | Statut | Notes |
|---|---|---|---|---|
| P1 | **Améliorations de la guilde** : forge, temple (résurrection contre de l'or), bibliothèque | 2 | ✅ Validé | `2026.12.05.0` : Onglet « Bâtiments » de la guilde : forge (500 po ; arme, armure ou bouclier du coffre jusqu'à +3, 500 po par point de bonus visé), temple (750 po ; résurrection à 200 po par niveau), bibliothèque (500 po ; un niveau pour 1 po par 2 PX manquants, jusqu'au meilleur héros moins 1) |
| P2a | **Quêtes** : contrats de la guilde, un objectif et une prime par expédition | 3 | ✅ Validé | `2026.12.05.0` : 3 contrats au choix au départ (purge, chasse, sauvetage, relique, marche forcée), renouvelés après chaque expédition ; prime si retour victorieux avec l'objectif rempli ; renommée (+10 % de prime par point, objet unique promis dès 3 ; aucune en difficulté facile) ; avancement affiché en jeu |
| P2b | **Campagne** : suite d'expéditions liées par un fil conducteur (chapitres, ennemi récurrent, dénouement) | 3 | 🧪 À tester | `2026.12.06.0` : Étape 2 : chapitre 5 « Le cœur des ténèbres » (crypte de 7 étages, ou 5) face au Porte-Nuit (nouvelle figurine, seigneur imposé quel que soit le niveau) ; trois choix entre chapitres, qui pèsent sur la suite (Maëlle : escalier repéré ou 500 po ; Lanterne d'aube : Porte-Nuit affaibli ou objet unique ; faille : poursuite en 5 étages sans repos, Porte-Nuit à 75 % de ses PV, ou assaut préparé en 7 étages avec 3 potions) ; écran de fin avec un épilogue selon les choix ; campagne à recommencer ; 3 succès (un chapitre, la campagne, la campagne sans chapitre manqué). Étape 1 : « La Lanterne noire », chapitres 1 à 4 (crypte de 3 étages, cavernes de 4 avec sauvetage, forteresse naine de 5 avec relique, donjon de 6 sans repos) ; seigneurs nommés, textes d'ouverture et de fin, profondeur minimale et niveau conseillé par chapitre ; onglet « Campagne » de la guilde, chapitre proposé parmi les contrats, prime et renommée, chapitre raté à retenter |
| P3 | **Succès et statistiques** : monstres vaincus, plus grande profondeur, héros tombés | 3 | ✅ Validé | `2026.12.05.0` : Onglet « Succès » de la guilde : 11 statistiques cumulées (expéditions, victoires, défaites, monstres, seigneurs, dragons, profondeur maximale, héros tombés et morts, or rapporté, contrats) et 16 succès, annoncés au bilan de l'expédition ou dans la guilde, avec l'avancement des succès à venir. Correctif : un succès déjà atteint sans action pour le déclencher (guilde sauvegardée avant les succès, avec ses bâtiments ou un héros de niveau 10) se débloque à l'ouverture de la guilde |

## 3. Confort et finition

| N° | Amélioration | Priorité | Statut | Notes |
|---|---|---|---|---|
| F1 | **Animations** : déplacement fluide des figurines, chiffres de dégâts, éclair au critique | 1 | ✅ Validé | `2026.12.03.2` : figurines et caméra qui glissent, chiffres de dégâts / soins / ratés, éclair et secousse au critique |
| F2 | **Tutoriel** pour la première expédition | 2 | 🧪 À tester | `2026.12.06.0` : Actif d'office pour un nouveau joueur : groupe conseillé recruté d'un clic (guerrier, clerc, magicien, roublard) ; 10 conseils en jeu, chacun une seule fois et au moment où il sert (déplacement, contrat, combat, sorts, soins, héros à terre, niveau, coffre, piège, escalier), carte en bas à gauche avec « Compris » et « Désactiver » ; Réglages → Revoir le tutoriel |
| F3 | **Jeu à la souris seule** amélioré | 2 | 🧪 À tester | `2026.12.05.0` : Trajet affiché au survol (nombre de cases, rouge au-delà du déplacement restant, « ! » d'attaque d'opportunité) ; sorts visés à la souris avec la zone touchée au survol (clic droit ou Échap pour annuler) ; menu du clic droit (attaquer, sorts, potion, soins, désamorcer, descendre, aller ici, examiner) ; curseur selon la case survolée ; double-clic sur un ennemi = attaquer ; carte qu'on fait glisser au bouton du milieu. Retours de test (`2026.12.06.0`) : un sort qui vise un ennemi part sans visée quand un seul ennemi est à portée ; un ennemi hors de portée ne peut pas être visé (curseur interdit, touches 1 à 9 comprises) ; sans aucun ennemi à portée, le sort est grisé dans le menu |
| F4 | **Manette** | 3 | ⬜ À faire | |
| F5 | **Version anglaise** | 2 | 🧪 À tester | `2026.12.07.0` : Tout le jeu en anglais (menus, guilde, journal de combat, sorts, objets, monstres, campagne, tutoriel) ; langue dans les Réglages, « Langue du système » par défaut ; `locale/en.po` + `tools/traductions.py`, vérifié à chaque pull request. Notes de version (« Nouveautés ») en anglais aussi : `data/versions.en.md`, exigé à chaque publication ; texte des releases GitHub en anglais puis en français. Anglais par défaut hors du jeu : README principal en anglais (`README.md`, français dans `README.fr.md`), page de présentation en anglais à l'adresse principale (français dans `fr/`, choisi d'après la langue du navigateur), `README.txt` anglais dans le zip à côté du `LISEZMOI.txt`, description du dépôt et de l'exécutable en anglais. Le jeu suit la langue de Windows |
| F6 | **Version Linux** | 3 | ⬜ À faire | |
| F7 | **Bulle de survol** près de la figurine survolée, au lieu d'une ligne dans le panneau de droite | 1 | ✅ Validé | `2026.12.03.2` : sous la figurine, au-dessus faute de place en bas ; masquée quand la souris quitte la carte |
| F8 | **Nouveautés** présentées après chaque mise à jour, et bouton Nouveautés sur l'écran d'accueil | 1 | ✅ Validé | `2026.12.04.0` : notes de toutes les versions sautées, lues dans `data/versions.md` intégré au jeu ; rien pour un nouveau joueur |
| F9 | **Choix du groupe** plus pratique : galerie de figurines au lieu d'une liste à cocher | 2 | 🧪 À tester | `2026.12.06.0` : Écran « Nouvelle expédition » : figurines de la guilde en galerie (6 par ligne, 12 héros sans défiler) ; un clic ajoute ou retire un héros, cadre doré et numéro d'ordre (le n° 1 mène le groupe) ; fiche du héros survolé à droite (PV, CA, caractéristiques, attaques, sorts, équipement, place dans le groupe) ; figurines grisées quand le groupe est complet |
| F10 | **Menu principal plus agréable et écran Campagnes** | 2 | 🧪 À tester | `2026.12.07.1` : Menu repensé : fond de dalles de donjon éclairé au centre, boutons bordés de bronze et dorés au survol ; « Continuer l'expédition » mis en avant avec le lieu de la partie (grisé sans expédition en cours : une sauvegarde manuelle d'une expédition terminée depuis ne compte pas ; dans « Charger », elle est signalée « Expédition terminée » et ne peut plus qu'être supprimée, pour ne pas régler l'expédition deux fois), puis Campagnes, Expédition libre et Guilde, et en petit Charger, Réglages, Nouveautés ; Quitter et la version en bas. Retirés : le résumé de la guilde (héros, po, potions) et le bouton Multijoueur. Écran Campagnes : liste des campagnes avec leur avancement, à droite l'histoire, les chapitres, les choix, « Préparer le chapitre », l'épilogue et la nouvelle partie (repris de l'ancien onglet Campagne de la guilde, retiré) ; le chapitre n'est plus proposé dans l'expédition libre. Avancement rangé par campagne dans la guilde (prêt pour d'autres campagnes), ancienne sauvegarde reprise automatiquement |
| F11 | **Objectif du contrat respecté jusqu'au bout** | 1 | 🧪 À tester | `2026.12.07.1` : Plus de « VICTOIRE ! » avec un objectif manqué. Confirmation avant de prendre l'escalier sans le prisonnier ou la relique de l'étage, et avant de dresser le camp en marche forcée. Seigneur vaincu alors que l'objectif reste faisable (chasse incomplète, héros mort à ramener à la vie pour une purge) : l'expédition continue, un message dit quoi faire, bouton « Rentrer à la guilde » pour terminer. Retour sans l'objectif : titre « Chapitre manqué » / « Contrat manqué ». L'abandon du prisonnier après deux échecs est conservé |

## 4. Projet et diffusion

| N° | Amélioration | Priorité | Statut | Notes |
|---|---|---|---|---|
| D1 | **Tests automatiques sur GitHub** (Actions) à chaque pull request | 1 | ✅ Validé | Interface + règles et simulations sous Linux, Godot à empreinte vérifiée, durée maximale contre les tests bloqués |
| D2 | **Publication automatique** des versions (export + zip) | 2 | ✅ Validé | `2026.12.04.0` publiée ainsi : à la fusion d'une PR qui change la version, après les tests sur main, export Windows sur GitHub, zip et release ; construction à blanc dans la PR ; notes dans `data/versions.md` |
| D3 | **Publication sur itch.io** | 2 | 🔨 Fait | Page <https://hexawar.itch.io/lames-et-lanternes> en ligne le 2026-12-07 avec `2026.12.07.1` : gratuite (« No payments »), zip Windows de la release GitHub, description en anglais et en français, déclaration IA (images, sons, code, textes). Le zip est envoyé à la main à chaque version (pas d'envoi automatique par butler pour l'instant) ; les joueurs itch.io reçoivent les mises à jour automatiques depuis GitHub. Liens ajoutés aux README et à la page de présentation |
| D4 | **Mise à jour automatique** au lancement : message, téléchargement, remplacement de l'exécutable, redémarrage | 1 | ✅ Validé | `2026.12.03.2` : vérifie la dernière release GitHub, empreinte SHA-256 contrôlée, sauvegardes conservées ; mise à jour vers `2026.12.04.0` réussie |

## 5. Multijoueur

| N° | Amélioration | Priorité | Statut | Notes |
|---|---|---|---|---|
| M1 | **Couche réseau** : un joueur héberge (ENet), les autres envoient leurs actions | 3 | 🔨 Fait | Dans `Session` : héberger / rejoindre (port 24660, 4 joueurs), actions des autres joueurs envoyées à l'hôte et appliquées en leur nom, l'hôte seul fait jouer les monstres et renvoie l'état complet compressé avec journal, sons et effets ; héros confiés à un joueur, repris par l'hôte à son départ ; ni sauvegarde ni retour à la guilde hors de chez l'hôte. Test `tests/net_test.gd` (hôte et joueur sur la même machine). Jouable avec le salon (M2) |
| M2 | **Salon de partie** : créer / rejoindre, choix des héros de chaque joueur | 3 | 🔨 Fait | Menu principal → Multijoueur : nom du joueur, « Héberger » (port, adresse de l'ordinateur affichée) ou « Rejoindre » (adresse, port) ; joueur d'une autre version refusé avec un message. Salon : liste des joueurs, groupe choisi par l'hôte dans sa guilde (difficulté, contrat), joueur de chaque héros (choisi par l'hôte, ou héros libre pris / rendu par un joueur), « Partir en expédition ! » ou « Reprendre l'expédition en cours » (dernière sauvegarde de l'hôte). En partie : joueur affiché à côté de chaque héros, en combat actions seulement pendant le tour de ses héros (« attendez votre tour »), sauvegarde et chargement chez l'hôte seulement, fin d'expédition ou pause → retour au salon pour tous ; un joueur qui quitte retourne au menu, ses héros reviennent à l'hôte. Tests `net_test.gd` (protocole du salon) et `ui_smoke.gd` (écrans) |
| M3 | **Relais en ligne** : jouer par Internet sans ouvrir de port (serveur Cloudflare gratuit) | 3 | 🔨 Fait | Serveur `serveur/relais` (Worker Cloudflare + Durable Object, offre gratuite) : chaque joueur, hôte compris, s'y connecte en WebSocket ; il fait suivre les paquets en marquant leur vrai expéditeur. Côté jeu, `RelayPeer` remplace ENet sans changer le reste. Refus expliqués (partie fermée ou complète, autre version, serveur injoignable, connexion perdue). Test `tests/relay_test.gd` contre le relais lancé en local (aussi dans la CI). Déployé sur `wss://lames-relais.lames-relais.workers.dev/ws` (test `relay_test.gd` passé contre ce serveur) |
| M4 | **Liste des parties en ligne** en attente, à rejoindre d'un clic | 3 | 🔨 Fait | Écran Multijoueur : section « Parties en ligne » (nom de l'hôte, joueurs, au salon / en expédition, difficulté ; partie complète ou d'une autre version grisée), « Héberger une partie en ligne » ; le réseau local / adresse IP est replié dessous |
| M5 | **Chat texte** dans le menu (tous les joueurs en ligne) et dans la partie (salon et jeu) | 3 | 🔨 Fait | Menu : chat en ligne en bas à droite, à rejoindre une fois (retenu), un clic sur un nom masque ses messages (« Tout afficher » pour les revoir) ; 30 derniers messages pour les arrivants. Partie : chat dans le salon et sous le journal en jeu (Échap rend le clavier au jeu). 200 caractères, sans mise en forme, anti-rafale (relais pour le menu, hôte pour la partie). Modération (`tools/relais_admin.py`, clé secrète du Worker) : liste, suppression d'un message (aussi sur les écrans), historique vidé, nom ou adresse bannis pour une durée, levée |

## Déjà réalisé

| Amélioration | Statut | Notes |
|---|---|---|
| Trois difficultés (facile, normal, difficile) avec récompenses ajustées | ✅ Validé | `2026.12.03.0` : testé en jeu |
| Bruitages et musiques générés par IA, réglages du son (menu et pause) | ✅ Validé | `2026.12.03.0` |
| Écran Réglages dans le menu principal | ✅ Validé | `2026.12.03.0` |
| Nouveau nom, logo et icône « Lames & Lanternes » | ✅ Validé | `2026.12.03.0` |
| Publication GitHub : sources, page web, version Windows | ✅ Validé | `2026.12.03.0` |
| Retrait de la marque D&D des textes, licence des règles précisée | ✅ Validé | `2026.12.03.1`, PR n°1 |
