# Versions de Lames & Lanternes

Notes de chaque version publiée, de la plus récente à la plus ancienne. **Elles sont lues par les joueurs** : le jeu les affiche dans sa fenêtre « Nouveautés » (après une mise à jour et depuis l'écran d'accueil). Les écrire pour eux, pas pour les développeurs. Seules les sections `## AAAA.MM.JJ.x` sont affichées, ce préambule ne l'est pas ; dans le texte, `**gras**` et les listes `- ` sont rendus.

**Pour publier une version** : dans la pull request de version, passer `application/config/version` (project.godot) au nouveau numéro `AAAA.MM.JJ.x` et ajouter ici sa section `## AAAA.MM.JJ.x` (liste des changements pour les joueurs), ainsi que sa traduction dans `data/versions.en.md` (affichée dans le jeu en anglais ; vérifiée à la publication). À la fusion, une fois les tests passés sur `main`, le workflow « Publier » exporte le jeu, construit le zip et crée la release : son texte donne en anglais l'en-tête d'installation et la section de `data/versions.en.md`, puis en français l'en-tête et cette section, puis l'empreinte SHA-256 du zip.

## 2026.12.18.0

**Correction : une porte secrète ratée à la fouille reste trouvable.**

- **Fouiller [X]** peut maintenant se refaire après un échec. Avant, une cachette ne se fouillait qu'une fois : si tous les héros rataient leur jet, la salle secrète devenait introuvable, et avec elle la relique d'un contrat Relique.
- **Refouiller fait du bruit** : une fois sur quatre, des monstres errants surgissent. La première fouille d'un endroit reste sans risque.

## 2026.12.15.0

**Multijoueur : chaque joueur amène son propre héros.**

- **Au salon**, chaque joueur choisit **un héros de sa propre guilde**, ou en recrute un sur place. L'hôte aussi n'en emmène qu'un. Le salon indique les joueurs qui n'ont pas encore choisi.
- **À la fin de l'expédition**, chaque héros rentre dans la guilde de son joueur avec son expérience, son niveau et son équipement. S'il est mort, le temple de sa guilde peut le ramener à la vie ; si le groupe est vaincu, son équipement est perdu, comme en solo.
- **L'or est partagé** à parts égales entre les joueurs. Le butin du sac, les potions et la prime du contrat reviennent à l'hôte.
- **Si un joueur s'en va**, l'hôte joue son héros jusqu'à son retour : en revenant sous le même nom, il le retrouve, y compris quand l'hôte reprend une expédition sauvegardée.

## 2026.12.14.0

**Nouveau : le multijoueur, jusqu'à 4 joueurs.**

- **Menu principal → Multijoueur** : hébergez une partie ou rejoignez-en une, sous le nom de votre choix.
- **En ligne, sans aucun réglage** : la liste « Parties en ligne » montre les parties qui attendent des joueurs (hôte, nombre de joueurs, au salon ou en expédition, difficulté). Un clic suffit pour en rejoindre une, et il n'y a rien à ouvrir sur votre box.
- **Réseau local ou adresse IP** : toujours possible, dans la section repliée sous la liste.
- **Salon** : l'hôte choisit le groupe parmi les héros de sa guilde, la difficulté et le contrat. Chaque joueur qui a rejoint prend **un héros** ; l'hôte joue les autres. « Partir en expédition ! » lance la partie chez tout le monde, et l'hôte peut aussi reprendre son expédition en cours avec tous.
- **En jeu** : chacun déplace le groupe en exploration ; en combat, chaque joueur joue le tour de son héros. Si un joueur s'en va, l'hôte reprend son héros. Seul l'hôte sauvegarde, et le butin et l'expérience reviennent à sa guilde.
- **Chat** : dans le menu principal (en bas à droite, avec tous les joueurs en ligne ; un clic sur un nom masque ses messages) et dans la partie, au salon et sous le journal.
- Tous les joueurs doivent avoir la même version du jeu : une partie d'une autre version est grisée.

## 2026.12.07.2

- En anglais, la classe Rôdeur s'affichait « Stow » dans l'écran du groupe : elle s'affiche de nouveau « Ranger ».
- Le bouton de l'inventaire qui remet un objet dans le sac s'appelle désormais « Ranger au sac ».
- Le jeu est aussi disponible sur **itch.io** : https://hexawar.itch.io/lames-et-lanternes

## 2026.12.07.1

**Nouveau : un menu principal repensé et un écran Campagnes.**

- **Menu principal** plus agréable : fond de dalles de donjon éclairé au centre, boutons bordés de bronze. « Continuer l'expédition » vient en premier, avec le lieu de la partie, puis **Campagnes**, **Expédition libre** et **Guilde**.
- **Écran Campagnes** (bouton du menu) : chaque campagne avec son avancement, son histoire, ses chapitres, les choix entre chapitres, « Préparer le chapitre » et l'épilogue. Il remplace l'onglet Campagne de la guilde. L'avancement de votre campagne est repris tel quel.
- « **Continuer l'expédition** » est grisé quand aucune expédition n'est en cours. Une sauvegarde d'une expédition terminée depuis n'est plus proposée.
- « **Charger** » signale une sauvegarde d'une expédition terminée (« Expédition terminée ») : elle ne peut plus être rechargée, pour ne pas rapporter deux fois l'or et le butin, mais peut être supprimée.
- Le jeu demande confirmation avant de prendre l'escalier sans le prisonnier ou la relique de l'étage, et avant de dresser le camp pendant une marche forcée.
- Si le seigneur tombe alors que l'objectif est encore faisable (morts-vivants encore à abattre, héros à ramener à la vie), l'expédition continue et un message dit ce qu'il reste à faire. « **Rentrer à la guilde** » y met fin quand vous le voulez.
- Un groupe qui rentre sans son objectif voit « Chapitre manqué » ou « Contrat manqué » au lieu de « Victoire ! » ; il garde son or et son butin.

## 2026.12.07.0

**Nouveau : le jeu en anglais.** Lames & Lanternes se joue désormais en français ou en anglais.

- **Tout le jeu** existe en anglais : menus, guilde, journal de combat, sorts, objets, monstres, campagne, tutoriel et fenêtre Nouveautés.
- Le jeu démarre dans la **langue de Windows** (français si Windows est en français, anglais sinon). Pour en changer : **Réglages → Langue**.
- Le zip contient un `README.txt` en anglais à côté du `LISEZMOI.txt`.
- Une partie sauvegardée en cours d'étage garde le nom des monstres de cet étage dans la langue où il a commencé ; l'étage suivant suit la langue choisie.

## 2026.12.06.0

**Nouveau : la campagne « La Lanterne noire » et cinq nouvelles classes.**

- **Campagne** (nouvel onglet « Campagne » de la guilde) : cinq chapitres écrits, de la crypte profanée au cœur des ténèbres, chacun avec son donjon, son objectif et un seigneur nommé. Un chapitre réussi rapporte une prime et ouvre le suivant ; raté, il peut être retenté.
- Entre les chapitres, la guilde fait **trois choix** qui pèsent sur la suite, jusqu'au combat final contre le **Porte-Nuit**. Un **épilogue** raconte la fin selon vos choix, et la campagne peut être recommencée pour en faire d'autres.
- **Cinq nouvelles classes** : druide (forme sauvage), barde (inspiration bardique), ensorceleur (points de sorcellerie, sort accéléré), moine (arts martiaux et ki) et occultiste (magie de pacte, décharge occulte), avec onze nouveaux sorts.
- **Tours de magie utilitaires** : le magicien gagne Rayon de givre et Poigne électrique ; le clerc, Épargner les mourants, Assistance et Résistance.
- **Choix du groupe repensé** : les héros de la guilde s'affichent en galerie de figurines. Un clic ajoute ou retire un héros, son numéro donne l'ordre de marche (le n° 1 mène le groupe), et une fiche détaille le héros survolé.
- **Tutoriel** pour la première expédition : un groupe conseillé à recruter d'un clic, puis dix conseils courts en jeu, chacun au moment où il sert. « Revoir le tutoriel », dans les Réglages, le relance.
- **Sorts** : quand un seul ennemi est à portée, le sort part directement sur lui. Un ennemi hors de portée ne peut plus être visé, et un sort sans aucun ennemi à portée est grisé.
- Trois nouveaux **succès** liés à la campagne (19 en tout).
- Correction : une guilde d'avant les succès débloque à son ouverture ceux qu'elle avait déjà mérités (bâtiments construits, héros de niveau 10).

## 2026.12.05.0

**Nouveau : la guilde prend de l'ampleur.** Des bâtiments à construire, des contrats à remplir, des succès à débloquer et neuf objets uniques à découvrir.

- **Objets uniques** : neuf objets légendaires, chacun en un seul exemplaire, avec un effet qui leur est propre (Langue de feu, Masse de l'aube, Fléau des dragons, Brise-rouages, Arc de la sentinelle, Harnois d'adamantium, Amulette de cicatrisation, Anneau de vigilance, Cape des braises). On les trouve dès la profondeur 3, dans le coffre d'une salle secrète ou le trésor du seigneur du donjon. Leur nom s'affiche en doré.
- **Bâtiments de la guilde** (nouvel onglet « Bâtiments ») : la **forge** (500 po) améliore une arme, une armure ou un bouclier du coffre jusqu'à +3 ; le **temple** (750 po) ramène un héros mort à la vie, contre 200 po par niveau ; la **bibliothèque** (500 po) fait gagner un niveau à un héros resté en retrait, sans dépasser le meilleur héros moins un niveau.
- **Contrats** : au départ d'une expédition, la guilde propose trois contrats (purge, chasse, sauvetage, relique, marche forcée). Rempli, un contrat rapporte une **prime** en or et un point de **renommée** (sauf en difficulté facile). La renommée augmente les primes, et à partir de 3 points un contrat promet aussi un objet unique. L'avancement du contrat s'affiche en jeu.
- **Succès et statistiques** (nouvel onglet « Succès ») : les exploits de la guilde sont comptés (expéditions, monstres vaincus, profondeur atteinte, or rapporté…) et 16 succès sont à débloquer ; ils sont annoncés au retour d'expédition.
- **Jouer à la souris** : le **trajet** s'affiche au survol, avec le nombre de cases ; en combat, il passe au rouge au-delà du déplacement restant, et un « ! » orange prévient d'une attaque d'opportunité.
- Les **sorts se visent à la souris** : la zone touchée s'affiche au survol, un clic lance le sort, clic droit ou Échap annule.
- Le **clic droit** ouvre un menu : attaquer, lancer un sort, donner une potion, soigner, désamorcer un piège, descendre, aller ici, examiner.
- Le **curseur** change selon la case survolée, un **double-clic** sur un ennemi l'attaque, et le **bouton du milieu** fait glisser la carte.
- Les caractéristiques abrégées des objets (CA, JS, DD, dégâts) sont expliquées dans une **bulle au survol**, dans la guilde comme dans le sac du groupe.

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
