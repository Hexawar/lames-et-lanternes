class_name GameData
extends RefCounted
## Données de jeu (races, classes, sorts, monstres) et règles de base.
## Inspiré du SRD 5.1 (Wizards of the Coast, licence CC-BY-4.0), simplifié.

const ABILITIES := ["str", "dex", "con", "int", "wis", "cha"]
const ABILITY_SHORT := {"str": "FOR", "dex": "DEX", "con": "CON", "int": "INT", "wis": "SAG", "cha": "CHA"}
const ABILITY_LONG := {
	"str": "Force", "dex": "Dextérité", "con": "Constitution",
	"int": "Intelligence", "wis": "Sagesse", "cha": "Charisme",
}
const STANDARD_ARRAY := [15, 14, 13, 12, 10, 8]

## PX nécessaires pour atteindre le niveau suivant (index = niveau actuel).
## Ex. : XP_THRESHOLDS[1] = 300 PX pour passer niveau 2 (table du SRD 5.1).
const XP_THRESHOLDS := [0, 300, 900, 2700, 6500, 14000, 23000, 34000, 48000, 64000, 85000,
	100000, 120000, 140000, 165000, 195000, 225000, 265000, 305000, 355000]
## Règle maison : PX des monstres multipliés (en 5e, ils sont partagés entre tout le groupe,
## ce qui rend la progression très lente).
const XP_FACTOR := 2
const MAX_LEVEL := 20
## Étages d'une expédition (le dernier abrite le seigneur du donjon).
const FLOORS := 5

## Difficultés : la profondeur suit le héros le plus faible (facile), le niveau moyen (normal)
## ou le héros le plus fort (difficile) ; récompenses en conséquence.
##   encounter : taille des rencontres   gold / xp : or des coffres et PX des monstres
##   magic : part des coffres qui contiennent un objet magique   bonus_step : cran de bonus en plus
const DIFFICULTY_ORDER := ["facile", "normal", "difficile"]
const DIFFICULTIES := {
	"facile": {"name": "Facile", "depth": "min", "encounter": 0.75, "gold": 0.75, "xp": 0.75, "magic": 0.15, "bonus_step": 0,
		"desc": "Le donjon s'adapte au héros le plus faible du groupe. Rencontres plus petites (×0,75), mais or et PX réduits (×0,75) et objets magiques plus rares (15 % des coffres). Un contrat réussi ne rapporte pas de renommée."},
	"normal": {"name": "Normal", "depth": "avg", "encounter": 1.0, "gold": 1.0, "xp": 1.0, "magic": 0.25, "bonus_step": 0,
		"desc": "Le donjon s'adapte au niveau moyen du groupe. Or, PX et objets magiques (25 % des coffres) normaux."},
	"difficile": {"name": "Difficile", "depth": "max", "encounter": 1.3, "gold": 1.5, "xp": 1.25, "magic": 0.40, "bonus_step": 1,
		"desc": "Le donjon s'adapte au héros le plus fort du groupe. Rencontres plus grandes (×1,3), mais or ×1,5, PX ×1,25, objets magiques plus fréquents (40 % des coffres) et un cran de bonus en plus (jusqu'à +3)."},
}
## Profondeur maximale du donjon : la difficulté suit le niveau du groupe jusqu'à 20.
const MAX_DEPTH := 20
## Budget de PX d'une rencontre « moyenne » par héros, selon la profondeur (Guide du maître 5e).
const ENCOUNTER_XP := [50, 100, 150, 250, 500, 600, 750, 900, 1100, 1200,
	1600, 2000, 2200, 2500, 2800, 3200, 3900, 4200, 4900, 5700]
## Réserve d'emplacements de sorts selon le niveau du lanceur. Simplification : une seule réserve,
## un sort de niveau N coûte N emplacements (environ la moitié du total de la 5e). Les sorts de
## niveau 6 à 9 ne sont en plus utilisables qu'une fois chacun par repos.
const SPELL_SLOTS := [2, 3, 4, 5, 8, 10, 12, 14, 18, 20, 24, 24, 27, 27, 31, 31, 36, 38, 41, 45]
## Magie de pacte de l'occultiste : ses emplacements (peu nombreux, tous du plus haut niveau) en
## points de réserve ; la moitié revient à la fin de chaque combat.
const PACT_POINTS := [1, 2, 4, 4, 6, 6, 8, 8, 10, 10, 15, 15, 15, 15, 15, 15, 20, 20, 20, 20]
## Sorts de feu (Affinité élémentaire de l'ensorceleur : + CHA aux dégâts).
const FIRE_SPELLS := ["trait_de_feu", "flammes", "mains_brulantes", "rayon_ardent", "boule_de_feu", "colonne_de_flamme",
	"tempete_de_feu", "nuee_de_meteores"]
## Niveaux d'amélioration de caractéristique (+2 à la caractéristique principale, max 20).
const ASI_LEVELS := [4, 8, 12, 16, 19]
const ASI_EXTRA := {"guerrier": [6, 14], "roublard": [10]}

const RACES := {
	"humain": {
		"name": "Humain", "bonus": {"str": 1, "dex": 1, "con": 1, "int": 1, "wis": 1, "cha": 1},
		"speed": 6, "vision": 0,
		"desc": "+1 à toutes les caractéristiques. Polyvalent.",
	},
	"elfe": {
		"name": "Elfe", "bonus": {"dex": 2, "int": 1}, "speed": 6, "vision": 2,
		"desc": "+2 DEX, +1 INT. Vision dans le noir (voit 2 cases plus loin).",
	},
	"nain": {
		"name": "Nain", "bonus": {"con": 2, "wis": 1}, "speed": 5, "vision": 2, "hp_per_level": 1,
		"desc": "+2 CON, +1 SAG. Robuste (+1 PV par niveau), vision dans le noir. Vitesse 5 cases.",
	},
	"halfelin": {
		"name": "Halfelin", "bonus": {"dex": 2, "cha": 1}, "speed": 5, "vision": 0, "lucky": true,
		"desc": "+2 DEX, +1 CHA. Chanceux : relance les 1 naturels au d20. Vitesse 5 cases.",
	},
}

const CLASSES := {
	"guerrier": {
		"name": "Guerrier", "hit_die": 10, "color": "#e0574f",
		"priority": ["str", "con", "dex", "wis", "cha", "int"],
		"start_gear": ["cotte_mailles", "bouclier", "epee_longue", "arbalete"],
		"armor_prof": ["legere", "intermediaire", "lourde", "bouclier"],
		"weapon_prof": ["simple", "guerre"],
		"unarmored": 10,
		"saves": ["str", "con"],
		"spell_ability": "", "spells": [],
		"features": {
			1: "Second souffle : en action bonus, récupère 1d10 + niveau PV (une fois par repos).",
			2: "Fougue : une action supplémentaire pendant son tour (une fois par repos, deux au niveau 17).",
			3: "Critique amélioré : coup critique sur 19 ou 20.",
			5: "Attaque supplémentaire : deux attaques par action.",
			11: "Attaque supplémentaire : trois attaques par action.",
			15: "Critique supérieur : coup critique sur 18, 19 ou 20.",
			18: "Survivant : au début de son tour, s'il a moins de la moitié de ses PV, récupère 5 + CON PV.",
			20: "Attaque supplémentaire : quatre attaques par action.",
		},
		"desc": "Maître des armes et des armures. Robuste et simple à jouer, idéal en première ligne.",
	},
	"roublard": {
		"name": "Roublard", "hit_die": 8, "color": "#4fc46a",
		"priority": ["dex", "con", "int", "wis", "cha", "str"],
		"start_gear": ["armure_cuir", "rapiere", "arc_court"],
		"armor_prof": ["legere"],
		"weapon_prof": ["simple", "rapiere", "epee_courte", "epee_longue"],
		"unarmored": 10,
		"saves": ["dex", "int"],
		"spell_ability": "", "spells": [],
		"features": {
			1: "Attaque sournoise : +1d6 par tranche de 2 niveaux, une fois par tour, avec une arme de finesse ou à distance si un allié est au contact de la cible (ou avec l'avantage).",
			2: "Ruse : peut foncer (doubler son déplacement) en action bonus.",
			5: "Esquive instinctive : divise par deux les dégâts de la première attaque qui le touche chaque round.",
			18: "Insaisissable : les attaques contre lui n'ont jamais l'avantage.",
			20: "Coup de chance : transforme une attaque ratée en coup réussi (une fois par repos).",
		},
		"desc": "Agile et sournois, il frappe très fort quand un allié occupe l'ennemi.",
	},
	"magicien": {
		"name": "Magicien", "hit_die": 6, "color": "#5b8cff",
		"priority": ["int", "con", "dex", "wis", "cha", "str"],
		"start_gear": ["baton"],
		"armor_prof": [],
		"weapon_prof": ["dague", "baton", "arbalete"],
		"unarmored": 13,
		"saves": ["int", "wis"],
		"spell_ability": "int", "spells": ["trait_de_feu", "rayon_de_givre", "poigne_electrique", "projectile_magique", "rayon_empoisonne", "mains_brulantes", "sommeil", "rayon_ardent",
			"toile_d_araignee", "immobilisation_de_personne", "terreur", "lenteur", "boule_de_feu", "fletrissement", "cone_de_froid",
			"immobilisation_de_monstre", "desintegration", "doigt_de_mort", "mot_de_pouvoir_etourdissant", "explosion_solaire", "nuee_de_meteores"],
		"features": {
			1: "Sorts basés sur l'Intelligence ; tours de magie illimités. Armure du mage : sans armure, CA 13 + DEX.",
			2: "Sculpteur de sorts : ses sorts de zone épargnent ses alliés.",
			10: "Évocation renforcée : ajoute son modificateur d'Intelligence aux dégâts de ses sorts.",
			11: "Arcanes supérieurs : sorts de niveau 6 à 9, chacun une fois par repos.",
			18: "Maîtrise des sorts : Projectile magique et Rayon ardent ne coûtent plus rien.",
		},
		"desc": "Fragile, mais redoutable à distance grâce à ses sorts.",
	},
	"clerc": {
		"name": "Clerc", "hit_die": 8, "color": "#f2c94c",
		"priority": ["wis", "con", "str", "dex", "cha", "int"],
		"start_gear": ["armure_ecailles", "bouclier", "masse"],
		"armor_prof": ["legere", "intermediaire", "bouclier"],
		"weapon_prof": ["simple"],
		"unarmored": 10,
		"saves": ["wis", "cha"],
		"spell_ability": "wis", "spells": ["flamme_sacree", "epargner_les_mourants", "assistance", "resistance", "injonction", "soins", "mot_de_guerison", "priere_de_guerison",
			"immobilisation_de_personne", "restauration_partielle", "esprits_gardiens",
			"retour_a_la_vie", "mot_de_guerison_de_groupe", "soins_de_groupe", "colonne_de_flamme", "guerison", "mise_a_mal",
			"tempete_de_feu", "explosion_solaire", "guerison_de_groupe"],
		"features": {
			1: "Sorts basés sur la Sagesse. Disciple de la vie : ses soins rendent 2 + niveau du sort PV de plus.",
			2: "Renvoi des morts-vivants : les morts-vivants proches qui ratent un JS de Sagesse fuient 3 rounds (une fois par repos).",
			5: "Destruction des morts-vivants : le Renvoi détruit les morts-vivants faibles (puissance croissante avec le niveau).",
			8: "Frappe divine : +1d8 dégâts radiants une fois par tour avec une arme (2d8 au niveau 14).",
			11: "Miracles : sorts de niveau 6 à 9, chacun une fois par repos.",
			17: "Guérison suprême : ses sorts de soins rendent toujours le maximum.",
		},
		"desc": "Guérisseur du groupe, solide au contact et soutenu par sa divinité.",
	},
	"barbare": {
		"name": "Barbare", "hit_die": 12, "color": "#e08a2e",
		"priority": ["str", "con", "dex", "wis", "cha", "int"],
		"start_gear": ["epee_deux_mains", "arc_court"],
		"armor_prof": ["legere", "intermediaire", "bouclier"],
		"weapon_prof": ["simple", "guerre"],
		"unarmored": 10, "unarmored_con": true,
		"saves": ["str", "con"],
		"spell_ability": "", "spells": [],
		"features": {
			1: "Rage : en action bonus et jusqu'à la fin du combat, +2 aux dégâts au contact (+3 au niveau 9, +4 au niveau 16), dégâts des attaques subies divisés par deux, avantage aux JS de Force (2 rages par repos, 3 au niveau 3, 4 au 6, 5 au 12, 6 au 17, illimitées au 20). Défense sans armure : CA 10 + DEX + CON.",
			2: "Attaque téméraire : avantage à ses attaques au contact pendant son tour, mais les attaques contre lui ont l'avantage jusqu'à son tour suivant. Sens du danger : avantage aux JS de Dextérité.",
			5: "Attaque supplémentaire : deux attaques par action. Déplacement rapide : +2 cases de déplacement.",
			7: "Instinct sauvage : avantage à l'initiative.",
			9: "Critique brutal : un dé de dégâts de plus sur un coup critique au contact (deux au niveau 13, trois au niveau 17).",
			11: "Rage implacable : en rage, s'il tombe à 0 PV, un JS de Constitution (DD 10, +5 à chaque fois) le laisse debout à 1 PV.",
			20: "Champion primitif : +4 en Force et en Constitution (maximum 24).",
		},
		"desc": "Combattant sauvage sans armure : sa rage le rend redoutable et presque insensible aux coups.",
	},
	"paladin": {
		"name": "Paladin", "hit_die": 10, "color": "#c39bff",
		"priority": ["str", "cha", "con", "wis", "dex", "int"],
		"start_gear": ["cotte_mailles", "bouclier", "epee_longue", "arbalete"],
		"armor_prof": ["legere", "intermediaire", "lourde", "bouclier"],
		"weapon_prof": ["simple", "guerre"],
		"unarmored": 10,
		"saves": ["wis", "cha"],
		"spell_ability": "cha", "caster": "half",
		"spells": ["soins", "restauration_partielle", "retour_a_la_vie"],
		"learn": {"soins": 2, "restauration_partielle": 5, "retour_a_la_vie": 9},
		"features": {
			1: "Imposition des mains : en action, rend des PV à un allié au contact (ou à lui-même), puisés dans une réserve de 5 × niveau PV rechargée à chaque repos.",
			2: "Sorts basés sur le Charisme (demi-lanceur). Châtiment divin : une fois armé, son prochain coup au contact coûte 1 sur la réserve de sorts pour +2d8 dégâts radiants (+1d8 contre les morts-vivants). Style Défense : +1 CA en armure.",
			5: "Attaque supplémentaire : deux attaques par action.",
			6: "Aura de protection : les alliés à 2 cases ou moins (lui compris) ajoutent son modificateur de Charisme (+1 au moins) à leurs jets de sauvegarde (6 cases au niveau 18).",
			10: "Aura de courage : ces mêmes alliés ne peuvent pas être effrayés.",
			11: "Châtiment divin amélioré : +1d8 dégâts radiants à chaque coup au contact.",
		},
		"desc": "Chevalier sacré en armure lourde : il protège ses alliés, les soigne et frappe avec la puissance divine.",
	},
	"rodeur": {
		"name": "Rôdeur", "hit_die": 10, "color": "#2fbfa5", "vision": 1,
		"priority": ["dex", "wis", "con", "str", "int", "cha"],
		"start_gear": ["armure_cuir", "epee_courte", "arc_long"],
		"armor_prof": ["legere", "intermediaire", "bouclier"],
		"weapon_prof": ["simple", "guerre"],
		"unarmored": 10,
		"saves": ["str", "dex"],
		"spell_ability": "wis", "caster": "half",
		"spells": ["marque_du_chasseur", "soins", "restauration_partielle", "tir_de_barrage", "volee_de_fleches"],
		"learn": {"marque_du_chasseur": 2, "soins": 2, "restauration_partielle": 5, "tir_de_barrage": 9, "volee_de_fleches": 17},
		"features": {
			1: "Explorateur-né : voit 1 case plus loin dans l'obscurité.",
			2: "Sorts basés sur la Sagesse (demi-lanceur). Style Archerie : +2 aux jets d'attaque à distance.",
			3: "Tueur de colosses : une fois par tour, +1d8 dégâts avec une arme contre une créature déjà blessée.",
			5: "Attaque supplémentaire : deux attaques par action.",
			15: "Esquive instinctive : divise par deux les dégâts de la première attaque qui le touche chaque round.",
			20: "Tueur d'ennemis : ajoute son modificateur de Sagesse aux dégâts du Tueur de colosses.",
		},
		"desc": "Chasseur et archer d'élite : il marque sa proie et l'abat de loin.",
	},
	"druide": {
		"name": "Druide", "hit_die": 8, "color": "#9acd32",
		"priority": ["wis", "con", "dex", "str", "int", "cha"],
		"start_gear": ["armure_cuir", "bouclier", "baton"],
		"armor_prof": ["legere", "intermediaire", "bouclier"],
		"weapon_prof": ["simple"],
		"unarmored": 10,
		"saves": ["int", "wis"],
		"spell_ability": "wis", "spells": ["flammes", "assistance", "resistance", "soins", "mot_de_guerison", "vague_tonnante",
			"enchevetrement", "restauration_partielle", "immobilisation_de_personne", "appel_de_la_foudre", "fletrissement",
			"tempete_de_grele", "soins_de_groupe", "guerison", "tempete_de_feu", "explosion_solaire"],
		"features": {
			1: "Sorts basés sur la Sagesse ; tours de magie illimités.",
			2: "Forme sauvage : en action bonus (deux fois par repos), prend la forme d'une bête jusqu'à la fin du combat. Il gagne 4 × niveau + 4 PV temporaires et frappe de ses griffes (2d6 + SAG ; 2d8 au niveau 6, 2d10 au 10, 2d12 au 14), mais ne peut plus lancer de sort. Il reprend sa forme quand ses PV temporaires tombent à 0.",
			18: "Sorts de la bête : peut lancer ses sorts sous forme sauvage.",
			20: "Archidruide : Forme sauvage illimitée.",
		},
		"desc": "Gardien de la nature : il soigne, déchaîne les éléments et se change en bête au corps à corps.",
	},
	"barde": {
		"name": "Barde", "hit_die": 8, "color": "#ff7fbf",
		"priority": ["cha", "dex", "con", "wis", "int", "str"],
		"start_gear": ["armure_cuir", "rapiere", "arbalete"],
		"armor_prof": ["legere"],
		"weapon_prof": ["simple", "rapiere", "epee_courte", "epee_longue"],
		"unarmored": 10,
		"saves": ["dex", "cha"],
		"spell_ability": "cha", "spells": ["moquerie_cruelle", "soins", "mot_de_guerison", "sommeil", "murmures_dissonants",
			"immobilisation_de_personne", "restauration_partielle", "terreur", "lenteur", "boule_de_feu", "retour_a_la_vie",
			"soins_de_groupe", "immobilisation_de_monstre", "mot_de_pouvoir_etourdissant", "mot_de_pouvoir_mortel"],
		"learn": {"boule_de_feu": 10, "retour_a_la_vie": 10},
		"features": {
			1: "Sorts basés sur le Charisme ; tours de magie illimités. Inspiration bardique : en action bonus, un allié à 12 cases reçoit un dé d'inspiration (d6 ; d8 au niveau 5, d10 au 10, d12 au 15) qu'il ajoute à son prochain jet d'attaque ou de sauvegarde (autant de fois par repos que son modificateur de Charisme, une au moins).",
			2: "Touche-à-tout : ajoute la moitié de son bonus de maîtrise à l'initiative, à la Perception, au désamorçage des pièges et aux épreuves des événements.",
			6: "Contre-charme : les alliés à 6 cases ou moins ont l'avantage aux jets de sauvegarde contre la peur.",
			10: "Secrets magiques : apprend Boule de feu et Retour à la vie.",
			20: "Inspiration supérieure : au début d'un combat, s'il n'a plus d'inspiration, il en regagne une.",
		},
		"desc": "Musicien et touche-à-tout : il inspire ses alliés, les soigne et déroute l'ennemi.",
	},
	"ensorceleur": {
		"name": "Ensorceleur", "hit_die": 6, "color": "#4fd6e8", "hp_per_level": 1,
		"priority": ["cha", "con", "dex", "wis", "int", "str"],
		"start_gear": ["dague", "arbalete"],
		"armor_prof": [],
		"weapon_prof": ["dague", "baton", "arbalete"],
		"unarmored": 13,
		"saves": ["con", "cha"],
		"spell_ability": "cha", "spells": ["trait_de_feu", "rayon_de_givre", "poigne_electrique", "projectile_magique", "mains_brulantes",
			"sommeil", "rayon_ardent", "immobilisation_de_personne", "toile_d_araignee", "boule_de_feu", "lenteur", "terreur",
			"cone_de_froid", "immobilisation_de_monstre", "desintegration", "doigt_de_mort", "mot_de_pouvoir_etourdissant",
			"explosion_solaire", "nuee_de_meteores"],
		"features": {
			1: "Sorts basés sur le Charisme ; tours de magie illimités. Lignée draconique (dragon rouge) : sans armure, CA 13 + DEX ; +1 PV par niveau.",
			2: "Points de sorcellerie : autant que son niveau, rechargés à chaque repos.",
			3: "Métamagie, Sort accéléré : pour 2 points de sorcellerie, son prochain sort se lance en action bonus (il garde son action).",
			6: "Affinité élémentaire : ajoute son modificateur de Charisme aux dégâts de ses sorts de feu.",
			20: "Restauration ensorcelée : au début de chaque combat, regagne 4 points de sorcellerie.",
		},
		"desc": "La magie coule dans son sang draconique : moins de sorts que le magicien, mais il les plie à sa volonté.",
	},
	"moine": {
		"name": "Moine", "hit_die": 8, "color": "#c8a060",
		"priority": ["dex", "wis", "con", "str", "int", "cha"],
		"start_gear": ["epee_courte"],
		"armor_prof": [],
		"weapon_prof": ["simple", "epee_courte"],
		"unarmored": 10, "unarmored_wis": true,
		"saves": ["str", "dex"],
		"spell_ability": "", "spells": [],
		"features": {
			1: "Défense sans armure : CA 10 + DEX + SAG. Arts martiaux : mains nues 1d4 (1d6 au niveau 5, 1d8 au 11, 1d10 au 17) avec la Force ou la Dextérité, comme ses armes de moine (épée courte, armes simples) ; après avoir attaqué avec son action, une frappe à mains nues en action bonus.",
			2: "Ki (autant de points que son niveau, rechargés à chaque repos) : Déluge de coups (deux frappes à mains nues en action bonus), Défense patiente (esquiver en action bonus), Pas du vent (se désengager ou foncer en action bonus). Mouvement sans armure : +2 cases (+3 au niveau 6, +4 au 10, +5 au 14, +6 au 18).",
			3: "Parade de projectiles : en réaction, réduit de 1d10 + DEX + niveau les dégâts d'une attaque à distance.",
			5: "Attaque supplémentaire : deux attaques par action. Frappe étourdissante : pour 1 point de ki, son prochain coup au contact force la cible à réussir un JS de Constitution ou être étourdie jusqu'à la fin de son prochain tour.",
			7: "Dérobade : contre un souffle ou un piège, JS de Dextérité réussi, aucun dégât ; raté, moitié.",
			10: "Pureté du corps : ne peut pas être empoisonné.",
			14: "Âme de diamant : maîtrise de tous les jets de sauvegarde.",
			20: "Perfection de l'être : au début d'un combat, s'il n'a plus de ki, il en regagne 4.",
		},
		"desc": "Combattant à mains nues, rapide et insaisissable, qui puise dans son ki.",
	},
	"occultiste": {
		"name": "Occultiste", "hit_die": 8, "color": "#c040a0",
		"priority": ["cha", "con", "dex", "wis", "int", "str"],
		"start_gear": ["armure_cuir", "dague", "arbalete"],
		"armor_prof": ["legere"],
		"weapon_prof": ["simple"],
		"unarmored": 10,
		"saves": ["wis", "cha"],
		"spell_ability": "cha", "caster": "pact",
		"spells": ["decharge_occulte", "malefice", "mains_brulantes", "injonction", "rayon_ardent", "immobilisation_de_personne",
			"terreur", "boule_de_feu", "fletrissement", "colonne_de_flamme", "immobilisation_de_monstre", "cercle_de_mort",
			"doigt_de_mort", "mot_de_pouvoir_etourdissant", "mot_de_pouvoir_mortel"],
		"features": {
			1: "Sorts basés sur le Charisme ; tours de magie illimités. Magie de pacte : une petite réserve de sorts, dont la moitié revient à la fin de chaque combat. Pacte du Fiélon : quand il abat un ennemi, il gagne CHA + niveau PV temporaires.",
			2: "Décharge déchirante : ajoute son modificateur de Charisme aux dégâts de chaque rayon de Décharge occulte.",
			11: "Arcanum mystique : sorts de niveau 6 à 9, chacun une fois par repos, sans rien coûter sur la réserve.",
		},
		"desc": "Lié à un fiélon par un pacte : peu de sorts, mais sa décharge occulte ne s'épuise jamais.",
	},
}

## Emplacements d'équipement d'un héros.
const EQUIP_SLOTS := ["arme", "distance", "armure", "bouclier", "amulette", "anneau", "cape", "baguette"]
const SLOT_NAMES := {
	"arme": "Arme", "distance": "Arme à distance", "armure": "Armure",
	"bouclier": "Bouclier", "amulette": "Amulette", "anneau": "Anneau", "cape": "Cape", "baguette": "Baguette",
}
## Objets (SRD 5.1). cat : catégorie de maîtrise ; price en pièces d'or ; shop : vendu par le marchand.
## Armes : dice, ability (str, dex ou finesse = la meilleure des deux), range en cases, two_handed.
## Armures : base, dex_max (-1 = illimité, 0 = aucun). Bouclier / amulette : ac.
## Objets magiques (wondrous : trouvés seulement dans les coffres, à partir de min_depth) :
##   anneaux et capes : ac et save (bonus à la CA et aux JS), immune (états évités),
##   regen (PV regagnés au début de chacun de ses tours), displacement (attaques contre lui avec
##   le désavantage tant qu'il n'a pas été touché depuis son dernier tour) ;
##   baguettes : spell (sort lancé, sans emplacement), charges (rechargées à chaque repos long),
##   dc (DD fixe de la baguette), caster (réservée aux lanceurs de sorts).
## Objets uniques (unique : un seul exemplaire, jamais vendus ; coffre caché ou trésor du seigneur
## du donjon, à partir de min_depth). base_item : objet ordinaire dont ils reprennent la maîtrise et
## les caractéristiques. short : résumé de l'effet ; desc : effet en toutes lettres. Effets :
##   hit_dice / hit_type / hit_vs (undead, construct, dragon ; tous si absent) : dégâts en plus à
##   chaque coup porté ; hit_cond : état infligé à une cible de hit_vs ; to_hit : bonus au toucher ;
##   close_shot : pas de désavantage au tir avec un ennemi au contact ; no_crit : les critiques
##   contre le porteur deviennent des coups normaux ; auto_stable : à 0 PV, stabilisé sans jet
##   contre la mort ; initiative : bonus d'initiative ; retaliate : dégâts de feu à qui le
##   frappe au contact.
## Parchemins (slot « parchemin ») : consommables comme les potions, lus par un héros dont la
## classe connaît le sort (spell), sans emplacement. Vendus par le marchand, trouvés dans les coffres.
const ITEMS := {
	"dague": {"name": "Dague", "slot": "arme", "cat": "simple", "dice": "1d4", "ability": "finesse", "range": 1, "price": 2},
	"baton": {"name": "Bâton", "slot": "arme", "cat": "simple", "dice": "1d6", "ability": "str", "range": 1, "price": 1},
	"masse": {"name": "Masse d'armes", "slot": "arme", "cat": "simple", "dice": "1d6", "ability": "str", "range": 1, "price": 5},
	"epee_courte": {"name": "Épée courte", "slot": "arme", "cat": "guerre", "dice": "1d6", "ability": "finesse", "range": 1, "price": 10},
	"rapiere": {"name": "Rapière", "slot": "arme", "cat": "guerre", "dice": "1d8", "ability": "finesse", "range": 1, "price": 25},
	"epee_longue": {"name": "Épée longue", "slot": "arme", "cat": "guerre", "dice": "1d8", "ability": "str", "range": 1, "price": 15},
	"hache": {"name": "Hache d'armes", "slot": "arme", "cat": "guerre", "dice": "1d8", "ability": "str", "range": 1, "price": 10},
	"epee_deux_mains": {"name": "Épée à deux mains", "slot": "arme", "cat": "guerre", "dice": "2d6", "ability": "str", "range": 1, "two_handed": true, "price": 50},
	"arc_court": {"name": "Arc court", "slot": "distance", "cat": "simple", "dice": "1d6", "ability": "dex", "range": 16, "price": 25},
	"arbalete": {"name": "Arbalète légère", "slot": "distance", "cat": "simple", "dice": "1d8", "ability": "dex", "range": 16, "price": 25},
	"arc_long": {"name": "Arc long", "slot": "distance", "cat": "guerre", "dice": "1d8", "ability": "dex", "range": 30, "price": 50},
	"armure_cuir": {"name": "Armure de cuir", "slot": "armure", "cat": "legere", "base": 11, "dex_max": -1, "price": 10},
	"cuir_cloute": {"name": "Cuir clouté", "slot": "armure", "cat": "legere", "base": 12, "dex_max": -1, "price": 45},
	"chemise_mailles": {"name": "Chemise de mailles", "slot": "armure", "cat": "intermediaire", "base": 13, "dex_max": 2, "price": 50},
	"armure_ecailles": {"name": "Armure d'écailles", "slot": "armure", "cat": "intermediaire", "base": 14, "dex_max": 2, "price": 50},
	"demi_plate": {"name": "Demi-plate", "slot": "armure", "cat": "intermediaire", "base": 15, "dex_max": 2, "price": 750},
	"cotte_mailles": {"name": "Cotte de mailles", "slot": "armure", "cat": "lourde", "base": 16, "dex_max": 0, "price": 75},
	"harnois": {"name": "Harnois", "slot": "armure", "cat": "lourde", "base": 18, "dex_max": 0, "price": 1500},
	"bouclier": {"name": "Bouclier", "slot": "bouclier", "cat": "bouclier", "ac": 2, "price": 10},
	"amulette": {"name": "Amulette de protection", "slot": "amulette", "cat": "", "ac": 1, "price": 400, "shop": false, "wondrous": true},
	"anneau_protection": {"name": "Anneau de protection", "slot": "anneau", "cat": "", "ac": 1, "save": 1, "price": 3500,
		"shop": false, "wondrous": true, "min_depth": 3, "desc": "+1 à la CA et à tous les jets de sauvegarde."},
	"anneau_liberte": {"name": "Anneau de liberté d'action", "slot": "anneau", "cat": "", "immune": ["paralyse", "entrave", "ralenti"], "price": 4000,
		"shop": false, "wondrous": true, "min_depth": 5, "desc": "Le porteur ne peut être ni paralysé, ni entravé, ni ralenti."},
	"anneau_regeneration": {"name": "Anneau de régénération", "slot": "anneau", "cat": "", "regen": "1d6", "price": 12000,
		"shop": false, "wondrous": true, "min_depth": 11, "desc": "Au début de chacun de ses tours de combat, le porteur récupère 1d6 PV (s'il n'est pas à 0 PV)."},
	"cape_protection": {"name": "Cape de protection", "slot": "cape", "cat": "", "ac": 1, "save": 1, "price": 3500,
		"shop": false, "wondrous": true, "min_depth": 1, "desc": "+1 à la CA et à tous les jets de sauvegarde."},
	"cape_deplacement": {"name": "Cape de déplacement", "slot": "cape", "cat": "", "displacement": true, "price": 6000,
		"shop": false, "wondrous": true, "min_depth": 7, "desc": "Le porteur paraît être à côté de sa position réelle : les attaques contre lui ont le désavantage, jusqu'à ce qu'il soit touché ; l'effet revient au début de son tour."},
	"baguette_projectiles": {"name": "Baguette de projectiles magiques", "slot": "baguette", "cat": "", "spell": "projectile_magique", "charges": 7, "price": 800,
		"shop": false, "wondrous": true, "min_depth": 1, "desc": "Action : lance Projectile magique (une charge). 7 charges, rechargées à chaque repos long. Utilisable par tous."},
	"baguette_toile": {"name": "Baguette de toile d'araignée", "slot": "baguette", "cat": "", "spell": "toile_d_araignee", "charges": 7, "dc": 15, "caster": true, "price": 1500,
		"shop": false, "wondrous": true, "min_depth": 3, "desc": "Action : lance Toile d'araignée, DD 15 (une charge). 7 charges, rechargées à chaque repos long. Réservée aux lanceurs de sorts."},
	"baguette_boules_de_feu": {"name": "Baguette de boules de feu", "slot": "baguette", "cat": "", "spell": "boule_de_feu", "charges": 7, "dc": 15, "caster": true, "price": 5000,
		"shop": false, "wondrous": true, "min_depth": 7, "desc": "Action : lance Boule de feu, DD 15 (une charge). 7 charges, rechargées à chaque repos long. Réservée aux lanceurs de sorts."},
	# Objets uniques (C11)
	"langue_de_feu": {"name": "Langue de feu", "slot": "arme", "cat": "guerre", "base_item": "epee_longue", "dice": "1d8", "ability": "str", "range": 1,
		"unique": true, "shop": false, "min_depth": 3, "price": 5000, "hit_dice": "2d6", "hit_type": "feu",
		"short": "+2d6 feu", "desc": "À chaque coup porté, la lame s'embrase : +2d6 dégâts de feu."},
	"masse_de_l_aube": {"name": "Masse de l'aube", "slot": "arme", "cat": "simple", "base_item": "masse", "dice": "1d6", "ability": "str", "range": 1,
		"unique": true, "shop": false, "min_depth": 3, "price": 4000, "hit_dice": "2d6", "hit_type": "radiants", "hit_vs": "undead",
		"hit_cond": {"id": "effraye", "save": "wis", "dc": 15, "rounds": 3, "repeat": true},
		"short": "+2d6 radiants contre les morts-vivants",
		"desc": "Contre un mort-vivant : +2d6 dégâts radiants, et il doit réussir un JS de Sagesse DD 15 ou être effrayé."},
	"fleau_des_dragons": {"name": "Fléau des dragons", "slot": "arme", "cat": "guerre", "base_item": "epee_deux_mains", "dice": "2d6", "ability": "str", "range": 1,
		"two_handed": true, "unique": true, "shop": false, "min_depth": 3, "price": 6000, "hit_dice": "3d6", "hit_type": "", "hit_vs": "dragon",
		"short": "+3d6 contre les dragons", "desc": "Contre un dragon : +3d6 dégâts."},
	"brise_rouages": {"name": "Brise-rouages", "slot": "arme", "cat": "guerre", "base_item": "hache", "dice": "1d8", "ability": "str", "range": 1,
		"unique": true, "shop": false, "min_depth": 3, "price": 4000, "hit_dice": "2d6", "hit_type": "", "hit_vs": "construct",
		"short": "+2d6 contre les créatures artificielles",
		"desc": "Contre une créature artificielle (golem, armure animée, gargouille…) : +2d6 dégâts."},
	"arc_de_la_sentinelle": {"name": "Arc de la sentinelle", "slot": "distance", "cat": "guerre", "base_item": "arc_long", "dice": "1d8", "ability": "dex", "range": 30,
		"unique": true, "shop": false, "min_depth": 3, "price": 4000, "to_hit": 2, "close_shot": true,
		"short": "+2 au toucher, tir au contact",
		"desc": "+2 aux jets d'attaque, et pas de désavantage pour tirer avec un ennemi au contact."},
	"harnois_d_adamantium": {"name": "Harnois d'adamantium", "slot": "armure", "cat": "lourde", "base_item": "harnois", "base": 18, "dex_max": 0,
		"unique": true, "shop": false, "min_depth": 3, "price": 6000, "no_crit": true,
		"short": "aucun coup critique", "desc": "Les coups critiques contre le porteur deviennent des coups normaux."},
	"amulette_de_cicatrisation": {"name": "Amulette de cicatrisation", "slot": "amulette", "cat": "", "unique": true, "shop": false, "min_depth": 3, "price": 3000,
		"auto_stable": true, "short": "stabilisé à 0 PV",
		"desc": "À 0 PV, le porteur se stabilise tout seul, sans jet contre la mort."},
	"anneau_de_vigilance": {"name": "Anneau de vigilance", "slot": "anneau", "cat": "", "unique": true, "shop": false, "min_depth": 3, "price": 3000,
		"initiative": 5, "short": "+5 à l'initiative", "desc": "+5 aux jets d'initiative : le porteur agit plus tôt en combat."},
	"cape_des_braises": {"name": "Cape des braises", "slot": "cape", "cat": "", "unique": true, "shop": false, "min_depth": 3, "price": 4000,
		"retaliate": "1d6", "short": "brûle qui le frappe au contact",
		"desc": "Une créature qui touche le porteur au contact subit 1d6 dégâts de feu."},
	"parchemin_sommeil": {"name": "Parchemin de sommeil", "slot": "parchemin", "cat": "", "spell": "sommeil", "price": 75, "min_depth": 1},
	"parchemin_soins": {"name": "Parchemin de soins", "slot": "parchemin", "cat": "", "spell": "soins", "price": 60, "min_depth": 1},
	"parchemin_boule_de_feu": {"name": "Parchemin de boule de feu", "slot": "parchemin", "cat": "", "spell": "boule_de_feu", "price": 300, "min_depth": 3},
	"parchemin_retour_a_la_vie": {"name": "Parchemin de retour à la vie", "slot": "parchemin", "cat": "", "spell": "retour_a_la_vie", "price": 500, "min_depth": 3},
}
const POTION_PRICE := 50

## États (conditions du SRD, simplifiées). icon : lettre de la pastille sur la carte.
## Les effets sont appliqués par GameState (_cond_modifiers, saving_throw, _next_turn...).
const CONDITIONS := {
	"empoisonne": {
		"name": "Empoisonné", "icon": "V", "color": "#7ccf4a",
		"desc": "Désavantage à ses jets d'attaque.",
	},
	"paralyse": {
		"name": "Paralysé", "icon": "P", "color": "#b07cff",
		"desc": "Ne peut ni bouger ni agir. Rate d'office ses jets de sauvegarde de Force et de Dextérité. Les attaques contre lui ont l'avantage ; au contact, chaque coup qui touche est un critique.",
	},
	"effraye": {
		"name": "Effrayé", "icon": "!", "color": "#ffd75e",
		"desc": "Désavantage à ses jets d'attaque. Ne peut pas se rapprocher de ce qui l'effraie.",
	},
	"a_terre": {
		"name": "À terre", "icon": "T", "color": "#d0a070",
		"desc": "Désavantage à ses jets d'attaque. Les attaques contre lui ont l'avantage au contact et le désavantage à distance. Se relève au début de son tour, pour la moitié de son déplacement.",
	},
	"entrave": {
		"name": "Entravé", "icon": "E", "color": "#a8a8b4",
		"desc": "Ne peut pas se déplacer. Désavantage à ses jets d'attaque et à ses jets de sauvegarde de Dextérité. Les attaques contre lui ont l'avantage.",
	},
	"aveugle": {
		"name": "Aveuglé", "icon": "A", "color": "#f0f0f0",
		"desc": "Désavantage à ses jets d'attaque. Les attaques contre lui ont l'avantage.",
	},
	"endormi": {
		"name": "Endormi", "icon": "Z", "color": "#8fb8ff",
		"desc": "Inconscient : ne peut ni bouger ni agir. Rate d'office ses jets de sauvegarde de Force et de Dextérité. Les attaques contre lui ont l'avantage ; au contact, chaque coup qui touche est un critique. Se réveille s'il subit des dégâts.",
	},
	"etourdi": {
		"name": "Étourdi", "icon": "S", "color": "#ff9ad0",
		"desc": "Ne peut ni bouger ni agir. Rate d'office ses jets de sauvegarde de Force et de Dextérité. Les attaques contre lui ont l'avantage.",
	},
	"ralenti": {
		"name": "Ralenti", "icon": "R", "color": "#7fd6d6",
		"desc": "Déplacement divisé par deux, -2 à la CA et aux jets de sauvegarde de Dextérité, pas de réaction, une seule attaque par tour.",
	},
	"moque": {
		"name": "Moqué", "icon": "M", "color": "#ff9ad8",
		"desc": "Désavantage à son prochain jet d'attaque.",
	},
	"transi": {
		"name": "Transi", "icon": "G", "color": "#a8e4ff",
		"desc": "Engourdi par le froid : 2 cases de déplacement en moins.",
	},
	# Effets bénéfiques (good) : tours de magie du clerc, une fois utilisés ils prennent fin.
	"assistance": {
		"name": "Assistance", "icon": "+", "color": "#9ee6a0", "good": true,
		"desc": "+1d4 à son prochain test de caractéristique : initiative, fouille, désamorçage d'un piège ou épreuve d'un événement.",
	},
	"resistance": {
		"name": "Résistance", "icon": "+", "color": "#e6d49e", "good": true,
		"desc": "+1d4 à son prochain jet de sauvegarde.",
	},
	"inspiration": {
		"name": "Inspiration", "icon": "I", "color": "#ff7fbf", "good": true,
		"desc": "Ajoute un dé d'inspiration bardique à son prochain jet d'attaque ou de sauvegarde.",
	},
}
## États qui donnent le désavantage aux attaques de la créature qui les subit.
const COND_ATTACK_DIS := ["empoisonne", "effraye", "a_terre", "entrave", "aveugle", "moque"]
## États qui empêchent de bouger et d'agir (tour passé, JS de Force et de Dextérité ratés d'office,
## attaques contre la créature avec l'avantage).
const COND_INCAPACITATED := ["paralyse", "endormi", "etourdi"]
## États qui rendent critique tout coup porté au contact.
const COND_MELEE_CRIT := ["paralyse", "endormi"]

## kind : attack (jet d'attaque de sort, « rays » rayons), auto (touche toujours), save (jet de
##        sauvegarde, une cible), area (zone autour du lanceur), blast (zone autour de la cible),
##        sleep (endort les ennemis autour de la cible, des plus faibles aux plus forts, dans la
##        limite d'une réserve de PV « dice »), heal (soin d'un allié), heal_all (soin des alliés à
##        portée), revive (relève un héros mort), cure (met fin aux états « cures » d'un allié),
##        stabilize (stabilise un allié à 0 PV), buff (effet bénéfique « buff » sur un allié : un
##        seul allié à la fois par lanceur, 10 rounds au plus en combat, fin avec le combat).
##        kill : tue un ennemi qui n'a pas plus de max_hp PV, sans jet de sauvegarde.
## beams : un rayon de plus aux niveaux 5, 11 et 17 (Décharge occulte) au lieu de dés de plus.
## no_reaction : la cible touchée ne peut plus réagir jusqu'à son prochain tour.
## chill : la cible touchée perd autant de cases de déplacement à son prochain tour (état Transi).
## cond : état infligé si la cible rate son JS (ou est touchée, pour « attack ») :
##        id, save (JS pour s'en libérer à la fin de chacun de ses tours si repeat), rounds (durée max),
##        flee (effrayé : fuit au lieu d'agir), skip (à terre : perd son prochain tour).
## only : cibles permises (humanoid, not_undead, no_charm : ni mort-vivant ni créature artificielle).
## no_save : l'état s'applique sans JS initial. max_hp : sans effet sur une cible qui a plus de PV.
## max_targets : nombre maximal de cibles d'une zone (les plus proches du centre).
## Sans « dice », le sort n'inflige pas de dégâts.
## cost : niveau du sort = emplacements consommés (0 = tour de magie, dont les dés augmentent aux
## niveaux 5, 11 et 17). learn : niveau du personnage pour l'apprendre. range/radius en cases.
## Les sorts de zone ne touchent que les ennemis (Sculpteur de sorts, simplification).
const SPELLS := {
	"trait_de_feu": {
		"name": "Trait de feu", "kind": "attack", "cost": 0, "learn": 1, "range": 24, "dice": "1d10",
		"desc": "Tour de magie. Attaque de sort à distance : 1d10 dégâts de feu (+1d10 aux niveaux 5, 11 et 17).",
	},
	"rayon_de_givre": {
		"name": "Rayon de givre", "kind": "attack", "cost": 0, "learn": 1, "range": 12, "dice": "1d8", "chill": 2,
		"desc": "Tour de magie. Attaque de sort à distance : 1d8 dégâts de froid (+1d8 aux niveaux 5, 11 et 17). La cible touchée est transie : 2 cases de déplacement en moins à son prochain tour.",
	},
	"poigne_electrique": {
		"name": "Poigne électrique", "kind": "attack", "cost": 0, "learn": 1, "range": 1, "dice": "1d8", "no_reaction": true,
		"desc": "Tour de magie. Attaque de sort au contact, sans désavantage : 1d8 dégâts de foudre (+1d8 aux niveaux 5, 11 et 17). La cible touchée ne peut plus réagir jusqu'à son prochain tour : on peut s'éloigner d'elle sans subir d'attaque d'opportunité.",
	},
	"flammes": {
		"name": "Flammes", "kind": "attack", "cost": 0, "learn": 1, "range": 6, "dice": "1d8",
		"desc": "Tour de magie. Une flamme jaillit de la main du druide : attaque de sort à 6 cases, 1d8 dégâts de feu (+1d8 aux niveaux 5, 11 et 17).",
	},
	"decharge_occulte": {
		"name": "Décharge occulte", "kind": "attack", "cost": 0, "learn": 1, "range": 24, "dice": "1d10", "beams": true,
		"desc": "Tour de magie. Un rayon d'énergie crépitante : attaque de sort à distance, 1d10 dégâts de force. Deux rayons au niveau 5, trois au 11, quatre au 17 (une attaque chacun).",
	},
	"moquerie_cruelle": {
		"name": "Moquerie cruelle", "kind": "save", "cost": 0, "learn": 1, "range": 12, "save": "wis", "dice": "1d4",
		"cond": {"id": "moque", "rounds": 1},
		"desc": "Tour de magie. Une insulte chargée de magie : JS de Sagesse ou 1d4 dégâts psychiques (+1d4 aux niveaux 5, 11 et 17) et désavantage à son prochain jet d'attaque.",
	},
	"projectile_magique": {
		"name": "Projectile magique", "kind": "auto", "cost": 1, "learn": 1, "range": 24, "darts": 3, "dice": "1d4+1",
		"desc": "Trois fléchettes de force qui touchent automatiquement (1d4+1 chacune).",
	},
	"rayon_empoisonne": {
		"name": "Rayon empoisonné", "kind": "attack", "cost": 1, "learn": 1, "range": 12, "dice": "2d8",
		"cond": {"id": "empoisonne", "save": "con", "rounds": 1},
		"desc": "Attaque de sort à distance : 2d8 dégâts de poison. La cible touchée fait un JS de Constitution ou est empoisonnée jusqu'à la fin de son prochain tour.",
	},
	"mains_brulantes": {
		"name": "Mains brûlantes", "kind": "area", "cost": 1, "learn": 1, "range": 0, "radius": 2, "save": "dex", "dice": "3d6",
		"desc": "Ennemis à 2 cases ou moins : JS de Dextérité, 3d6 dégâts de feu (moitié si réussi).",
	},
	"sommeil": {
		"name": "Sommeil", "kind": "sleep", "cost": 1, "learn": 1, "range": 18, "radius": 2, "dice": "5d8",
		"cond": {"id": "endormi", "rounds": 10},
		"desc": "Sans jet de sauvegarde : lancez 5d8. Les ennemis à 2 cases de la cible s'endorment, du plus faible (PV restants) au plus fort, tant que leurs PV ne dépassent pas ce total, qui diminue d'autant à chacun. Ils dorment 10 rounds ou jusqu'à ce qu'ils subissent des dégâts. Sans effet sur les morts-vivants et les créatures artificielles.",
	},
	"vague_tonnante": {
		"name": "Vague tonnante", "kind": "area", "cost": 1, "learn": 1, "range": 0, "radius": 1, "save": "con", "dice": "2d8",
		"desc": "Ennemis au contact : JS de Constitution, 2d8 dégâts de tonnerre (moitié si réussi).",
	},
	"enchevetrement": {
		"name": "Enchevêtrement", "kind": "blast", "cost": 1, "learn": 1, "range": 18, "radius": 2, "save": "str",
		"cond": {"id": "entrave", "save": "str", "rounds": 10, "repeat": true},
		"desc": "Des plantes jaillissent autour de la cible : ennemis à 2 cases, JS de Force ou entravés. Ils retentent de se libérer (JS de Force) à la fin de chacun de leurs tours.",
	},
	"murmures_dissonants": {
		"name": "Murmures dissonants", "kind": "save", "cost": 1, "learn": 1, "range": 12, "save": "wis", "dice": "3d6", "half": true,
		"desc": "Une mélodie discordante : JS de Sagesse, 3d6 dégâts psychiques (moitié si réussi).",
	},
	"malefice": {
		"name": "Maléfice", "kind": "mark", "cost": 1, "learn": 1, "range": 18, "bonus": true,
		"desc": "Action bonus : maudit un ennemi jusqu'à la fin du combat ; chaque coup de l'occultiste qui le touche (arme ou sort) lui inflige 1d6 dégâts nécrotiques de plus.",
	},
	"appel_de_la_foudre": {
		"name": "Appel de la foudre", "kind": "blast", "cost": 3, "learn": 5, "range": 24, "radius": 1, "save": "dex", "dice": "3d10",
		"desc": "La foudre frappe autour de la cible : ennemis à 1 case, JS de Dextérité, 3d10 dégâts de foudre (moitié si réussi).",
	},
	"tempete_de_grele": {
		"name": "Tempête de grêle", "kind": "blast", "cost": 4, "learn": 7, "range": 30, "radius": 2, "save": "dex", "dice": "4d10",
		"desc": "Grêlons et froid mordant autour de la cible : ennemis à 2 cases, JS de Dextérité, 4d10 dégâts (moitié si réussi).",
	},
	"cercle_de_mort": {
		"name": "Cercle de mort", "kind": "blast", "cost": 6, "learn": 11, "range": 30, "radius": 3, "save": "con", "dice": "8d6",
		"desc": "Une sphère d'énergie négative : ennemis à 3 cases de la cible, JS de Constitution, 8d6 dégâts nécrotiques (moitié si réussi).",
	},
	"mot_de_pouvoir_mortel": {
		"name": "Mot de pouvoir mortel", "kind": "kill", "cost": 9, "learn": 17, "range": 12, "max_hp": 100,
		"desc": "Sans jet de sauvegarde : un ennemi qui a 100 PV ou moins meurt sur le coup.",
	},
	"rayon_ardent": {
		"name": "Rayon ardent", "kind": "attack", "cost": 2, "learn": 3, "range": 24, "rays": 3, "dice": "2d6",
		"desc": "Trois rayons de feu : une attaque de sort chacun, 2d6 dégâts de feu.",
	},
	"toile_d_araignee": {
		"name": "Toile d'araignée", "kind": "blast", "cost": 2, "learn": 3, "range": 12, "radius": 1, "save": "dex",
		"cond": {"id": "entrave", "save": "str", "rounds": 10, "repeat": true},
		"desc": "Toiles collantes autour de la cible : ennemis à 1 case, JS de Dextérité ou entravés. Ils retentent de se libérer (JS de Force) à la fin de chacun de leurs tours.",
	},
	"immobilisation_de_personne": {
		"name": "Immobilisation de personne", "kind": "save", "cost": 2, "learn": 3, "range": 12, "save": "wis", "only": "humanoid",
		"cond": {"id": "paralyse", "save": "wis", "rounds": 10, "repeat": true},
		"desc": "Un humanoïde (kobold, gobelin, orc, gobelours) : JS de Sagesse ou paralysé. Nouveau JS à la fin de chacun de ses tours, 10 rounds au plus.",
	},
	"immobilisation_de_monstre": {
		"name": "Immobilisation de monstre", "kind": "save", "cost": 5, "learn": 9, "range": 18, "save": "wis", "only": "not_undead",
		"cond": {"id": "paralyse", "save": "wis", "rounds": 10, "repeat": true},
		"desc": "Un monstre qui n'est pas un mort-vivant : JS de Sagesse ou paralysé. Nouveau JS à la fin de chacun de ses tours, 10 rounds au plus.",
	},
	"terreur": {
		"name": "Terreur", "kind": "area", "cost": 3, "learn": 5, "range": 0, "radius": 3, "save": "wis",
		"cond": {"id": "effraye", "save": "wis", "rounds": 10, "repeat": true, "flee": true},
		"desc": "Ennemis à 3 cases ou moins : JS de Sagesse ou effrayés par le lanceur. Ils fuient au lieu d'agir, et retentent le JS à la fin de chacun de leurs tours (10 rounds au plus).",
	},
	"lenteur": {
		"name": "Lenteur", "kind": "blast", "cost": 3, "learn": 5, "range": 24, "radius": 2, "save": "wis", "max_targets": 6,
		"cond": {"id": "ralenti", "save": "wis", "rounds": 10, "repeat": true},
		"desc": "Jusqu'à 6 ennemis à 2 cases de la cible : JS de Sagesse ou ralentis (déplacement divisé par deux, -2 à la CA et aux JS de Dextérité, pas de réaction, une seule attaque par tour). Nouveau JS à la fin de chacun de leurs tours, 10 rounds au plus.",
	},
	"boule_de_feu": {
		"name": "Boule de feu", "kind": "blast", "cost": 3, "learn": 5, "range": 30, "radius": 2, "save": "dex", "dice": "8d6",
		"desc": "Explose autour de la cible : ennemis à 2 cases, JS de Dextérité, 8d6 dégâts de feu (moitié si réussi).",
	},
	"fletrissement": {
		"name": "Flétrissement", "kind": "save", "cost": 4, "learn": 7, "range": 6, "save": "con", "dice": "8d8", "half": true,
		"desc": "JS de Constitution : 8d8 dégâts nécrotiques (moitié si réussi).",
	},
	"cone_de_froid": {
		"name": "Cône de froid", "kind": "area", "cost": 5, "learn": 9, "range": 0, "radius": 3, "save": "con", "dice": "8d8",
		"desc": "Ennemis à 3 cases ou moins : JS de Constitution, 8d8 dégâts de froid (moitié si réussi).",
	},
	"desintegration": {
		"name": "Désintégration", "kind": "save", "cost": 6, "learn": 11, "range": 12, "save": "dex", "dice": "10d6+40",
		"desc": "JS de Dextérité ou 10d6+40 dégâts de force.",
	},
	"doigt_de_mort": {
		"name": "Doigt de mort", "kind": "save", "cost": 7, "learn": 13, "range": 12, "save": "con", "dice": "7d8+30", "half": true,
		"desc": "JS de Constitution : 7d8+30 dégâts nécrotiques (moitié si réussi).",
	},
	"mot_de_pouvoir_etourdissant": {
		"name": "Mot de pouvoir étourdissant", "kind": "save", "cost": 8, "learn": 15, "range": 12, "save": "con",
		"no_save": true, "max_hp": 150,
		"cond": {"id": "etourdi", "save": "con", "rounds": 10, "repeat": true},
		"desc": "Sans jet de sauvegarde : un ennemi qui a 150 PV ou moins est étourdi. Il retente un JS de Constitution à la fin de chacun de ses tours pour s'en libérer (10 rounds au plus).",
	},
	"explosion_solaire": {
		"name": "Explosion solaire", "kind": "blast", "cost": 8, "learn": 15, "range": 30, "radius": 3, "save": "con", "dice": "12d6",
		"cond": {"id": "aveugle", "save": "con", "rounds": 10, "repeat": true},
		"desc": "Lumière aveuglante autour de la cible : ennemis à 3 cases, JS de Constitution, 12d6 dégâts radiants (moitié si réussi). Ceux qui ratent sont aussi aveuglés (nouveau JS à la fin de chacun de leurs tours).",
	},
	"nuee_de_meteores": {
		"name": "Nuée de météores", "kind": "blast", "cost": 9, "learn": 17, "range": 60, "radius": 2, "save": "dex", "dice": "40d6",
		"desc": "Pluie de feu : ennemis à 2 cases de la cible, JS de Dextérité, 40d6 dégâts (moitié si réussi).",
	},
	"flamme_sacree": {
		"name": "Flamme sacrée", "kind": "save", "cost": 0, "learn": 1, "range": 12, "save": "dex", "dice": "1d8",
		"desc": "Tour de magie. JS de Dextérité ou 1d8 dégâts radiants (+1d8 aux niveaux 5, 11 et 17).",
	},
	"epargner_les_mourants": {
		"name": "Épargner les mourants", "kind": "stabilize", "cost": 0, "learn": 1, "range": 1,
		"desc": "Tour de magie. Au contact : un allié inconscient (0 PV) est stabilisé et ne fait plus de jets contre la mort.",
	},
	"assistance": {
		"name": "Assistance", "kind": "buff", "buff": "assistance", "cost": 0, "learn": 1, "range": 1,
		"desc": "Tour de magie. Au contact : l'allié ajoute 1d4 à son prochain test de caractéristique (initiative, fouille, désamorçage d'un piège, épreuve d'un événement). Un seul allié à la fois ; l'effet prend fin avec le combat.",
	},
	"resistance": {
		"name": "Résistance", "kind": "buff", "buff": "resistance", "cost": 0, "learn": 4, "range": 1,
		"desc": "Tour de magie. Au contact : l'allié ajoute 1d4 à son prochain jet de sauvegarde (10 rounds au plus en combat). Un seul allié à la fois ; l'effet prend fin avec le combat.",
	},
	"injonction": {
		"name": "Injonction", "kind": "save", "cost": 1, "learn": 1, "range": 12, "save": "wis", "only": "not_undead",
		"cond": {"id": "a_terre", "rounds": 0, "skip": true},
		"desc": "« Rampe ! » : un ennemi qui n'est pas un mort-vivant fait un JS de Sagesse ou se jette à terre et perd son prochain tour.",
	},
	"soins": {
		"name": "Soins", "kind": "heal", "cost": 1, "learn": 1, "range": 1, "dice": "1d8",
		"desc": "Au contact : soigne 1d8 + modificateur de la caractéristique de sorts (Sagesse, ou Charisme pour le paladin).",
	},
	"mot_de_guerison": {
		"name": "Mot de guérison", "kind": "heal", "cost": 1, "learn": 1, "range": 12, "bonus": true, "dice": "1d4",
		"desc": "Action bonus, à distance : soigne 1d4 + modificateur de Sagesse.",
	},
	"priere_de_guerison": {
		"name": "Prière de guérison", "kind": "heal_all", "cost": 2, "learn": 3, "range": 6, "dice": "2d8", "explore_only": true,
		"desc": "Hors combat : les alliés à 6 cases récupèrent 2d8 + modificateur de Sagesse.",
	},
	"esprits_gardiens": {
		"name": "Esprits gardiens", "kind": "area", "cost": 3, "learn": 5, "range": 0, "radius": 2, "save": "wis", "dice": "3d8",
		"desc": "Ennemis à 2 cases ou moins : JS de Sagesse, 3d8 dégâts radiants (moitié si réussi).",
	},
	"restauration_partielle": {
		"name": "Restauration partielle", "kind": "cure", "cost": 2, "learn": 3, "range": 1,
		"cures": ["empoisonne", "paralyse", "aveugle"],
		"desc": "Au contact : met fin à l'empoisonnement, à la paralysie et à la cécité d'un allié.",
	},
	"marque_du_chasseur": {
		"name": "Marque du chasseur", "kind": "mark", "cost": 1, "learn": 2, "range": 18, "bonus": true,
		"desc": "Action bonus : marque un ennemi jusqu'à la fin du combat ; chaque coup d'arme du rôdeur contre lui inflige 1d6 dégâts de plus.",
	},
	"tir_de_barrage": {
		"name": "Tir de barrage", "kind": "blast", "cost": 3, "learn": 9, "range": 12, "radius": 1, "save": "dex", "dice": "3d8",
		"desc": "Une pluie de projectiles autour de la cible : ennemis à 1 case, JS de Dextérité, 3d8 dégâts (moitié si réussi).",
	},
	"volee_de_fleches": {
		"name": "Volée de flèches", "kind": "blast", "cost": 5, "learn": 17, "range": 30, "radius": 2, "save": "dex", "dice": "8d8",
		"desc": "Des centaines de flèches s'abattent autour de la cible : ennemis à 2 cases, JS de Dextérité, 8d8 dégâts (moitié si réussi).",
	},
	"retour_a_la_vie": {
		"name": "Retour à la vie", "kind": "revive", "cost": 3, "learn": 5, "range": 99,
		"desc": "Ramène à la vie un héros mort pendant l'expédition, avec 1 PV.",
	},
	"mot_de_guerison_de_groupe": {
		"name": "Mot de guérison de groupe", "kind": "heal_all", "cost": 3, "learn": 5, "range": 12, "bonus": true, "dice": "1d4",
		"desc": "Action bonus : les alliés à 12 cases récupèrent 1d4 + modificateur de Sagesse.",
	},
	"soins_de_groupe": {
		"name": "Soins de groupe", "kind": "heal_all", "cost": 5, "learn": 9, "range": 12, "dice": "3d8",
		"desc": "Les alliés à 12 cases récupèrent 3d8 + modificateur de Sagesse.",
	},
	"colonne_de_flamme": {
		"name": "Colonne de flamme", "kind": "blast", "cost": 5, "learn": 9, "range": 12, "radius": 1, "save": "dex", "dice": "8d6",
		"desc": "Ennemis à 1 case de la cible : JS de Dextérité, 8d6 dégâts de feu et radiants (moitié si réussi).",
	},
	"guerison": {
		"name": "Guérison", "kind": "heal", "cost": 6, "learn": 11, "range": 12, "dice": "70",
		"desc": "Un allié à 12 cases récupère 70 PV.",
	},
	"mise_a_mal": {
		"name": "Mise à mal", "kind": "save", "cost": 6, "learn": 11, "range": 12, "save": "con", "dice": "14d6", "half": true,
		"desc": "JS de Constitution : 14d6 dégâts nécrotiques (moitié si réussi).",
	},
	"tempete_de_feu": {
		"name": "Tempête de feu", "kind": "blast", "cost": 7, "learn": 13, "range": 30, "radius": 3, "save": "dex", "dice": "7d10",
		"desc": "Ennemis à 3 cases de la cible : JS de Dextérité, 7d10 dégâts de feu (moitié si réussi).",
	},
	"guerison_de_groupe": {
		"name": "Guérison de groupe", "kind": "heal_all", "cost": 9, "learn": 17, "range": 12, "dice": "150",
		"desc": "Les alliés à 12 cases récupèrent 150 PV.",
	},
}

## Monstres (statistiques du SRD 5.1, simplifiées). dmg = bonus aux dégâts, range en cases
## (1 = corps à corps), multi = attaques par tour, save = bonus à tous les jets de sauvegarde.
## traits : pack (tactique de groupe), undead (mort-vivant), regen (régénère 10 PV par tour),
## humanoid (cible d'Immobilisation de personne), construct (insensible au poison, à la paralysie
## et à la peur), frightful (Présence terrifiante à son premier tour).
## breath : souffle en cône de range cases devant le monstre, dice dégâts (moitié si le JS save
## contre dc réussit) ; recharge sur 5-6 au d6, au début de chacun de ses tours.
## cond d'une attaque : état infligé à la cible touchée qui rate son JS (dc) ; immune_race : race insensible.
const MONSTERS := {
	"rat": {
		"name": "Rat géant", "letter": "r", "color": "#a98a6a", "ac": 12, "hp": "2d6", "speed": 6, "dex": 15, "xp": 25,
		"attacks": [{"name": "Morsure", "to_hit": 4, "dice": "1d4", "dmg": 2, "range": 1}], "traits": ["pack"],
	},
	"kobold": {
		"name": "Kobold", "letter": "k", "color": "#d08a3c", "ac": 12, "hp": "2d6-2", "speed": 6, "dex": 15, "xp": 25,
		"attacks": [
			{"name": "Dague", "to_hit": 4, "dice": "1d4", "dmg": 2, "range": 1},
			{"name": "Fronde", "to_hit": 4, "dice": "1d4", "dmg": 2, "range": 12},
		], "traits": ["pack", "humanoid"],
	},
	"gobelin": {
		"name": "Gobelin", "letter": "g", "color": "#6cc04a", "ac": 15, "hp": "2d6", "speed": 6, "dex": 14, "xp": 50,
		"attacks": [
			{"name": "Cimeterre", "to_hit": 4, "dice": "1d6", "dmg": 2, "range": 1},
			{"name": "Arc court", "to_hit": 4, "dice": "1d6", "dmg": 2, "range": 16},
		], "traits": ["humanoid"],
	},
	"squelette": {
		"name": "Squelette", "letter": "s", "color": "#e6e2cf", "ac": 13, "hp": "2d8+4", "speed": 6, "dex": 14, "xp": 50,
		"attacks": [
			{"name": "Épée courte", "to_hit": 4, "dice": "1d6", "dmg": 2, "range": 1},
			{"name": "Arc court", "to_hit": 4, "dice": "1d6", "dmg": 2, "range": 16},
		], "traits": ["undead"],
	},
	"zombie": {
		"name": "Zombie", "letter": "z", "color": "#7f9f6f", "ac": 8, "hp": "3d8+9", "speed": 4, "dex": 6, "xp": 50,
		"attacks": [{"name": "Coup", "to_hit": 3, "dice": "1d6", "dmg": 1, "range": 1}], "traits": ["undead"],
	},
	"loup": {
		"name": "Loup", "letter": "l", "color": "#9aa0b4", "ac": 13, "hp": "2d8+2", "speed": 8, "dex": 15, "xp": 50,
		"attacks": [{"name": "Morsure", "to_hit": 4, "dice": "2d4", "dmg": 2, "range": 1,
			"cond": {"id": "a_terre", "save": "str", "dc": 11}}], "traits": ["pack"],
	},
	"orc": {
		"name": "Orc", "letter": "o", "color": "#3fae8c", "ac": 13, "hp": "2d8+6", "speed": 6, "dex": 12, "xp": 100,
		"attacks": [
			{"name": "Hache à deux mains", "to_hit": 5, "dice": "1d12", "dmg": 3, "range": 1},
			{"name": "Javeline", "to_hit": 5, "dice": "1d6", "dmg": 3, "range": 12},
		], "traits": ["humanoid"],
	},
	"goule": {
		"name": "Goule", "letter": "u", "color": "#8a9a7a", "ac": 12, "hp": "5d8", "speed": 6, "dex": 15, "xp": 200,
		"attacks": [{"name": "Griffes", "to_hit": 4, "dice": "2d4", "dmg": 2, "range": 1,
			"cond": {"id": "paralyse", "save": "con", "dc": 10, "rounds": 10, "repeat": true, "immune_race": "elfe"}}],
		"traits": ["undead"],
	},
	"gobelours": {
		"name": "Gobelours", "letter": "b", "color": "#c8703a", "ac": 16, "hp": "5d8+5", "speed": 6, "dex": 14, "xp": 200,
		"attacks": [{"name": "Morgenstern", "to_hit": 4, "dice": "2d8", "dmg": 2, "range": 1}], "traits": ["humanoid"],
	},
	"ogre": {
		"name": "Ogre", "letter": "O", "color": "#e04848", "ac": 11, "hp": "7d10+21", "speed": 8, "dex": 8, "xp": 450,
		"attacks": [{"name": "Massue", "to_hit": 6, "dice": "2d8", "dmg": 4, "range": 1}],
	},
	"necrophage": {
		"name": "Nécrophage", "letter": "n", "color": "#7a7f9a", "ac": 14, "hp": "6d8+18", "speed": 6, "dex": 14, "xp": 700,
		"multi": 2, "save": 1, "traits": ["undead"],
		"attacks": [
			{"name": "Épée longue", "to_hit": 4, "dice": "1d8", "dmg": 2, "range": 1},
			{"name": "Arc long", "to_hit": 4, "dice": "1d8", "dmg": 2, "range": 30},
		],
	},
	"ours_hibou": {
		"name": "Ours-hibou", "letter": "h", "color": "#9a7a50", "ac": 13, "hp": "7d10+21", "speed": 8, "dex": 12, "xp": 700,
		"multi": 2, "save": 1,
		"attacks": [{"name": "Bec et griffes", "to_hit": 7, "dice": "1d12", "dmg": 5, "range": 1}],
	},
	"minotaure": {
		"name": "Minotaure", "letter": "M", "color": "#a0522d", "ac": 14, "hp": "9d10+27", "speed": 8, "dex": 11, "xp": 700,
		"save": 1,
		"attacks": [{"name": "Hache à deux mains", "to_hit": 6, "dice": "2d12", "dmg": 4, "range": 1}],
	},
	"ettin": {
		"name": "Ettin", "letter": "E", "color": "#b08060", "ac": 12, "hp": "10d10+30", "speed": 8, "dex": 8, "xp": 1100,
		"multi": 2, "save": 2,
		"attacks": [{"name": "Hache d'armes", "to_hit": 7, "dice": "2d8", "dmg": 5, "range": 1}],
	},
	"troll": {
		"name": "Troll", "letter": "T", "color": "#5a9a5a", "ac": 15, "hp": "8d10+40", "speed": 6, "dex": 13, "xp": 1800,
		"multi": 3, "save": 2, "traits": ["regen"],
		"attacks": [{"name": "Griffes et morsure", "to_hit": 7, "dice": "1d10", "dmg": 4, "range": 1}],
	},
	"geant_collines": {
		"name": "Géant des collines", "letter": "G", "color": "#c09a6a", "ac": 13, "hp": "10d12+40", "speed": 8, "dex": 8, "xp": 1800,
		"multi": 2, "save": 2,
		"attacks": [
			{"name": "Massue", "to_hit": 8, "dice": "3d8", "dmg": 5, "range": 1},
			{"name": "Rocher", "to_hit": 8, "dice": "3d10", "dmg": 5, "range": 12},
		],
	},
	"geant_givre": {
		"name": "Géant du givre", "letter": "G", "color": "#a8d8f0", "ac": 15, "hp": "12d12+60", "speed": 8, "dex": 9, "xp": 3900,
		"multi": 2, "save": 5,
		"attacks": [
			{"name": "Hache à deux mains", "to_hit": 9, "dice": "3d12", "dmg": 6, "range": 1},
			{"name": "Rocher", "to_hit": 9, "dice": "4d10", "dmg": 6, "range": 12},
		],
	},
	"hydre": {
		"name": "Hydre", "letter": "Y", "color": "#4a8a6a", "ac": 15, "hp": "15d12+75", "speed": 6, "dex": 12, "xp": 3900,
		"multi": 5, "save": 3,
		"attacks": [{"name": "Morsure", "to_hit": 8, "dice": "1d10", "dmg": 5, "range": 1}],
	},
	"geant_feu": {
		"name": "Géant du feu", "letter": "G", "color": "#e0703a", "ac": 18, "hp": "13d12+78", "speed": 6, "dex": 9, "xp": 5000,
		"multi": 2, "save": 6,
		"attacks": [
			{"name": "Épée à deux mains", "to_hit": 11, "dice": "6d6", "dmg": 7, "range": 1},
			{"name": "Rocher", "to_hit": 11, "dice": "4d10", "dmg": 7, "range": 12},
		],
	},
	"golem_pierre": {
		"name": "Golem de pierre", "letter": "P", "color": "#9a9a90", "ac": 17, "hp": "17d10+85", "speed": 6, "dex": 9, "xp": 5900,
		"multi": 2, "save": 5, "traits": ["construct"],
		"attacks": [{"name": "Coup", "to_hit": 10, "dice": "3d8", "dmg": 6, "range": 1}],
	},
	"jeune_dragon_rouge": {
		"name": "Jeune dragon rouge", "letter": "D", "color": "#d03030", "ac": 18, "hp": "17d10+85", "speed": 8, "dex": 10, "xp": 5900,
		"multi": 3, "save": 6,
		"attacks": [{"name": "Morsure et griffes", "to_hit": 10, "dice": "2d8", "dmg": 6, "range": 1}],
		"breath": {"name": "Souffle de feu", "dice": "16d6", "dc": 17, "save": "dex", "range": 6},
	},
	"geant_tempetes": {
		"name": "Géant des tempêtes", "letter": "G", "color": "#7090e0", "ac": 16, "hp": "20d12+100", "speed": 10, "dex": 14, "xp": 10000,
		"multi": 2, "save": 8,
		"attacks": [
			{"name": "Épée à deux mains", "to_hit": 14, "dice": "6d6", "dmg": 9, "range": 1},
			{"name": "Rocher", "to_hit": 14, "dice": "4d12", "dmg": 9, "range": 24},
		],
	},
	"ver_pourpre": {
		"name": "Ver pourpre", "letter": "W", "color": "#9a40b0", "ac": 18, "hp": "15d20+90", "speed": 10, "dex": 7, "xp": 13000,
		"multi": 2, "save": 6,
		"attacks": [{"name": "Morsure", "to_hit": 9, "dice": "3d8", "dmg": 8, "range": 1}],
	},
	"golem_fer": {
		"name": "Golem de fer", "letter": "F", "color": "#707a88", "ac": 20, "hp": "20d10+100", "speed": 6, "dex": 9, "xp": 15000,
		"multi": 2, "save": 7, "traits": ["construct"],
		"attacks": [{"name": "Coup", "to_hit": 13, "dice": "3d8", "dmg": 7, "range": 1}],
	},
	"dragon_rouge_adulte": {
		"name": "Dragon rouge adulte", "letter": "D", "color": "#ff3020", "ac": 19, "hp": "19d12+133", "speed": 8, "dex": 10, "xp": 18000,
		"multi": 3, "save": 9, "traits": ["frightful"],
		"attacks": [{"name": "Morsure et griffes", "to_hit": 14, "dice": "2d8", "dmg": 8, "range": 1}],
		"breath": {"name": "Souffle de feu", "dice": "18d6", "dc": 21, "save": "dex", "range": 12},
	},
	"balor": {
		"name": "Balor", "letter": "B", "color": "#ff5010", "ac": 19, "hp": "21d12+136", "speed": 8, "dex": 15, "xp": 22000,
		"multi": 2, "save": 10,
		"attacks": [
			{"name": "Épée longue", "to_hit": 14, "dice": "3d8", "dmg": 8, "range": 1},
			{"name": "Fouet de feu", "to_hit": 14, "dice": "2d6", "dmg": 8, "range": 6},
		],
	},
	# Monstres propres aux thèmes de donjon (THEMES) : ils n'apparaissent que dans leur thème.
	"spectre": {
		"name": "Spectre", "letter": "S", "color": "#b8c8e8", "ac": 12, "hp": "5d8", "speed": 8, "dex": 14, "xp": 200,
		"attacks": [{"name": "Absorption de vie", "to_hit": 4, "dice": "3d6", "dmg": 0, "range": 1}], "traits": ["undead"],
	},
	"momie": {
		"name": "Momie", "letter": "m", "color": "#c8b47a", "ac": 11, "hp": "9d8+27", "speed": 4, "dex": 8, "xp": 700,
		"save": 2, "traits": ["undead"],
		"attacks": [{"name": "Poing pourrissant", "to_hit": 5, "dice": "4d6", "dmg": 3, "range": 1,
			"cond": {"id": "effraye", "save": "wis", "dc": 11, "rounds": 3, "repeat": true}}],
	},
	"araignee_geante": {
		"name": "Araignée géante", "letter": "a", "color": "#6a5a7a", "ac": 14, "hp": "4d10+4", "speed": 6, "dex": 16, "xp": 200,
		"attacks": [{"name": "Morsure", "to_hit": 5, "dice": "1d8", "dmg": 3, "range": 1,
			"cond": {"id": "empoisonne", "save": "con", "dc": 11, "rounds": 3, "repeat": true}}],
	},
	"otyugh": {
		"name": "Otyugh", "letter": "Q", "color": "#8a7a4a", "ac": 14, "hp": "12d10+36", "speed": 6, "dex": 11, "xp": 1800,
		"multi": 3, "save": 1,
		"attacks": [{"name": "Tentacules et morsure", "to_hit": 6, "dice": "1d8", "dmg": 5, "range": 1,
			"cond": {"id": "entrave", "save": "str", "dc": 13, "rounds": 3, "repeat": true}}],
	},
	"armure_animee": {
		"name": "Armure animée", "letter": "A", "color": "#a8b0c0", "ac": 18, "hp": "6d8+6", "speed": 5, "dex": 11, "xp": 200,
		"multi": 2, "traits": ["construct"],
		"attacks": [{"name": "Coup", "to_hit": 4, "dice": "1d6", "dmg": 2, "range": 1}],
	},
	"gargouille": {
		"name": "Gargouille", "letter": "q", "color": "#7a8088", "ac": 15, "hp": "7d8+21", "speed": 8, "dex": 11, "xp": 450,
		"multi": 2,
		"attacks": [{"name": "Morsure et griffes", "to_hit": 4, "dice": "1d6", "dmg": 2, "range": 1}],
	},
	"golem_chair": {
		"name": "Golem de chair", "letter": "C", "color": "#b08a80", "ac": 9, "hp": "11d8+44", "speed": 6, "dex": 9, "xp": 1800,
		"multi": 2, "save": 1, "traits": ["construct"],
		"attacks": [{"name": "Coup", "to_hit": 7, "dice": "2d8", "dmg": 4, "range": 1}],
	},
	# Seigneur du dernier chapitre de la campagne (Campaign) : il n'apparaît nulle part ailleurs.
	"porte_nuit": {
		"name": "Porte-Nuit", "letter": "N", "color": "#8a5ad0", "ac": 17, "hp": "14d10+42", "speed": 8, "dex": 14, "xp": 5900,
		"multi": 2, "save": 5, "traits": ["undead", "regen", "frightful"],
		"attacks": [
			{"name": "Griffes d'ombre", "to_hit": 9, "dice": "2d10", "dmg": 5, "range": 1},
			{"name": "Trait de nuit", "to_hit": 9, "dice": "3d8", "dmg": 5, "range": 12},
		],
		"breath": {"name": "Souffle de ténèbres", "dice": "6d8", "dc": 15, "save": "con", "range": 6},
	},
}

## Monstres rencontrés selon la profondeur (1 à MAX_DEPTH).
const DEPTH_MONSTERS := {
	1: ["rat", "kobold", "gobelin"],
	2: ["gobelin", "kobold", "squelette", "loup"],
	3: ["squelette", "zombie", "loup", "orc"],
	4: ["orc", "gobelours", "zombie", "loup", "goule"],
	5: ["orc", "gobelours", "goule", "squelette"],
	6: ["gobelours", "goule", "ogre", "orc"],
	7: ["ogre", "ours_hibou", "necrophage", "goule"],
	8: ["ours_hibou", "necrophage", "minotaure", "ogre"],
	9: ["minotaure", "ettin", "necrophage", "ours_hibou"],
	10: ["ettin", "troll", "minotaure"],
	11: ["troll", "ettin", "geant_collines"],
	12: ["troll", "geant_collines", "ettin"],
	13: ["geant_collines", "troll", "geant_givre"],
	14: ["troll", "geant_collines", "geant_givre"],
	15: ["geant_givre", "hydre", "troll"],
	16: ["geant_feu", "hydre", "geant_givre"],
	17: ["golem_pierre", "geant_feu", "hydre"],
	18: ["jeune_dragon_rouge", "golem_pierre", "geant_feu"],
	19: ["geant_tempetes", "jeune_dragon_rouge", "golem_pierre"],
	20: ["ver_pourpre", "geant_tempetes", "golem_fer", "jeune_dragon_rouge"],
}
## Seigneur du donjon (dernier étage) selon la profondeur.
const DEPTH_BOSS := {
	1: "ogre", 2: "ogre", 3: "ogre", 4: "ogre", 5: "ogre", 6: "minotaure", 7: "ettin", 8: "troll",
	9: "troll", 10: "geant_collines", 11: "geant_givre", 12: "hydre", 13: "geant_feu", 14: "golem_pierre",
	15: "jeune_dragon_rouge", 16: "geant_tempetes", 17: "ver_pourpre", 18: "golem_fer",
	19: "dragon_rouge_adulte", 20: "balor",
}

## Thèmes de donjon, tirés au sort à chaque expédition : forme des étages (Dungeon.STYLES),
## textures (sol_<thème>, mur_<thème> dans assets/decor, sinon celles du donjon) et monstres
## favoris : [profondeur min, max] où chacun s'ajoute aux monstres de la profondeur, trois fois
## plus souvent choisi que les autres.
const THEME_ORDER := ["donjon", "crypte", "caverne", "forteresse"]
const THEMES := {
	"donjon": {
		"name": "Donjon", "intro": "Votre groupe pénètre dans le donjon.",
		"floor": "L'obscurité vous entoure.", "monsters": {},
	},
	"crypte": {
		"name": "Crypte oubliée", "intro": "Votre groupe descend dans une crypte oubliée, où les morts ne reposent pas en paix.",
		"floor": "Une odeur de poussière et de mort flotte entre les piliers.",
		"monsters": {"squelette": [1, 6], "zombie": [2, 7], "spectre": [2, 6], "goule": [3, 9], "momie": [5, 10], "necrophage": [6, 13]},
	},
	"caverne": {
		"name": "Cavernes", "intro": "Votre groupe s'enfonce dans des cavernes naturelles, repaire de bêtes affamées.",
		"floor": "L'eau goutte de la voûte ; l'écho porte loin.",
		"monsters": {"rat": [1, 3], "loup": [1, 5], "araignee_geante": [2, 6], "ours_hibou": [5, 10], "otyugh": [7, 12],
			"troll": [9, 15], "hydre": [13, 18], "ver_pourpre": [16, 20]},
	},
	"forteresse": {
		"name": "Forteresse naine", "intro": "Votre groupe franchit les portes d'une forteresse naine abandonnée, gardée par d'anciens automates.",
		"floor": "De grandes salles à colonnes s'ouvrent devant vous.",
		"monsters": {"orc": [2, 7], "armure_animee": [2, 6], "gargouille": [3, 8], "golem_chair": [7, 12],
			"golem_pierre": [13, 20], "geant_feu": [14, 19], "golem_fer": [17, 20]},
	},
}

## Pièges (d'après les pièges types du SRD 5.1). Dégâts « contrariants » du Guide du maître, selon la
## profondeur (voir trap_dice). save : JS pour moitié (ou pour éviter, avoid) ; attack : jet d'attaque
## du piège contre la CA ; area : touche aussi les héros au contact de la case.
##   dmg : type de dégâts (texte)   min_depth : profondeur à partir de laquelle on le trouve
const TRAPS := {
	"fosse": {"name": "Fosse dissimulée", "save": "dex", "avoid": true, "dmg": "contondants", "min_depth": 1,
		"desc": "Une trappe s'ouvre sur une fosse hérissée de pieux. JS de Dextérité pour se rattraper au bord.",
		"spring": "le sol se dérobe sous ses pieds"},
	"flechettes": {"name": "Fléchettes empoisonnées", "attack": true, "save": "con", "dmg": "de poison", "min_depth": 1,
		"desc": "Une dalle à pression déclenche une volée de fléchettes empoisonnées (jet d'attaque du piège, JS de Constitution pour moitié).",
		"spring": "une volée de fléchettes jaillit du mur"},
	"flammes": {"name": "Jet de flammes", "save": "dex", "area": true, "dmg": "de feu", "min_depth": 2,
		"desc": "Une dalle à pression libère un jet de flammes qui touche aussi les héros au contact (JS de Dextérité pour moitié).",
		"spring": "des flammes jaillissent du sol"},
	"eboulement": {"name": "Plafond piégé", "save": "dex", "area": true, "dmg": "contondants", "min_depth": 3,
		"desc": "Un fil tendu fait s'effondrer le plafond sur la case et autour (JS de Dextérité pour moitié).",
		"spring": "le plafond s'effondre"},
}
## Événements à choix (C9) : une ou deux salles spéciales par étage. Les choix (avec leur DD ou leur
## coût) sont construits par GameState.event_options et résolus par GameState._act_event.
const EVENT_ORDER := ["fontaine", "autel", "prisonnier", "grimoire"]
const EVENTS := {
	"fontaine": {"name": "Fontaine mystérieuse",
		"desc": "Une eau claire et scintillante coule d'une vasque de pierre couverte de runes."},
	"autel": {"name": "Autel oublié",
		"desc": "Un autel ancien orné de symboles sacrés ; une coupe d'offrande y attend encore."},
	"prisonnier": {"name": "Prisonnier enchaîné",
		"desc": "Un aventurier enchaîné au mur vous implore de le libérer."},
	"grimoire": {"name": "Grimoire runique",
		"desc": "Un grimoire ouvert sur un lutrin, couvert de runes qui luisent faiblement."},
}

## Classes et races qui maîtrisent la Perception ; le roublard maîtrise aussi les outils de voleur,
## avec expertise (bonus de maîtrise doublé pour désamorcer un piège).
const PERCEPTION_PROF := ["roublard", "rodeur", "elfe"]


## Dé des arts martiaux du moine : d4, d6 au niveau 5, d8 au 11, d10 au 17.
static func martial_die(level: int) -> int:
	return 4 + 2 * (int(level >= 5) + int(level >= 11) + int(level >= 17))


## Griffes du druide en forme sauvage : 2d6, 2d8 au niveau 6, 2d10 au 10, 2d12 au 14.
static func wild_claws(level: int) -> String:
	return "2d%d" % (6 + 2 * (int(level >= 6) + int(level >= 10) + int(level >= 14)))


## PV temporaires de la forme sauvage du druide.
static func wild_temp_hp(level: int) -> int:
	return 4 * level + 4


## Dé d'inspiration bardique : d6, d8 au niveau 5, d10 au 10, d12 au 15.
static func bardic_die(level: int) -> int:
	return 6 + 2 * (int(level >= 5) + int(level >= 10) + int(level >= 15))


## Palier de danger d'un piège selon la profondeur (niveaux 1-4, 5-10, 11-16, 17-20).
static func trap_tier(at_depth: int) -> int:
	if at_depth >= 17:
		return 3
	if at_depth >= 11:
		return 2
	if at_depth >= 5:
		return 1
	return 0


## Dégâts d'un piège « contrariant » (Guide du maître) : 1d10, 2d10, 4d10, 10d10.
static func trap_dice(at_depth: int) -> String:
	return ["1d10", "2d10", "4d10", "10d10"][trap_tier(at_depth)]

const NAMES := {
	"humain": ["Aldric", "Brenna", "Cédric", "Elara", "Gareth", "Maëlle", "Roland", "Sybille"],
	"elfe": ["Aelar", "Elyndra", "Thalion", "Lia", "Faelar", "Naïlo", "Sariel"],
	"nain": ["Borin", "Dagna", "Thorgar", "Helja", "Brottor", "Eldeth", "Rurik"],
	"halfelin": ["Pépin", "Rosie", "Milo", "Lidda", "Merric", "Cora", "Fingo"],
}


static func ability_mod(score: int) -> int:
	return floori((score - 10) / 2.0)


## Distance en cases sur la grille (les diagonales comptent pour 1, comme en 5e).
static func dist(a: Vector2i, b: Vector2i) -> int:
	return maxi(absi(a.x - b.x), absi(a.y - b.y))


static func signed(n: int) -> String:
	return "+%d" % n if n >= 0 else "%d" % n


## Multiplicateur de difficulté selon le nombre de monstres (Guide du maître 5e).
static func group_multiplier(count: int) -> float:
	if count <= 1:
		return 1.0
	if count == 2:
		return 1.5
	if count <= 6:
		return 2.0
	return 2.5


static func slots_for(cls: String, level: int) -> int:
	if not CLASSES.has(cls) or CLASSES[cls]["spell_ability"] == "":
		return 0
	if CLASSES[cls].get("caster", "full") == "pact":
		return PACT_POINTS[clampi(level, 1, MAX_LEVEL) - 1]
	# Demi-lanceurs (paladin, rôdeur) : sorts au niveau 2, réserve d'un lanceur de moitié leur niveau.
	if CLASSES[cls].get("caster", "full") == "half":
		if level < 2:
			return 0
		return SPELL_SLOTS[ceili(clampi(level, 1, MAX_LEVEL) / 2.0) - 1]
	return SPELL_SLOTS[clampi(level, 1, MAX_LEVEL) - 1]


## Niveau du personnage auquel cette classe apprend ce sort (les demi-lanceurs ont leur propre table).
static func learn_level(cls: String, spell_id: String) -> int:
	var own: Dictionary = CLASSES[cls].get("learn", {})
	if own.has(spell_id):
		return int(own[spell_id])
	return int(SPELLS[spell_id].get("learn", 1))


## Nombre de rages par repos du barbare (99 = illimitées au niveau 20).
static func rage_uses(level: int) -> int:
	if level >= 20:
		return 99
	return 2 + int(level >= 3) + int(level >= 6) + int(level >= 12) + int(level >= 17)


## Bonus aux dégâts au contact du barbare en rage.
static func rage_damage(level: int) -> int:
	return 2 + int(level >= 9) + int(level >= 16)


static func sneak_dice(level: int) -> int:
	return ceili(level / 2.0)


## Dés d'un tour de magie : +1 dé aux niveaux 5, 11 et 17 (1d10 -> 2d10 -> 3d10 -> 4d10).
static func cantrip_dice(expr: String, level: int) -> String:
	var tier := 1 + int(level >= 5) + int(level >= 11) + int(level >= 17)
	var p := Dice.parse(expr)
	if tier == 1 or int(p["count"]) == 0:
		return expr
	var out := "%dd%d" % [int(p["count"]) * tier, int(p["sides"])]
	if int(p["mod"]) != 0:
		out += signed(int(p["mod"]))
	return out


## Sort de niveau 6 à 9 : utilisable une fois par repos.
static func is_arcanum(spell_id: String) -> bool:
	return int(SPELLS[spell_id]["cost"]) >= 6


## Coût effectif d'un sort (Maîtrise des sorts du magicien au niveau 18).
static func spell_cost(cls: String, level: int, spell_id: String) -> int:
	if cls == "magicien" and level >= 18 and (spell_id == "projectile_magique" or spell_id == "rayon_ardent"):
		return 0
	# Arcanum mystique de l'occultiste : ses sorts de niveau 6 à 9 ne puisent pas dans sa réserve.
	if cls == "occultiste" and is_arcanum(spell_id):
		return 0
	return int(SPELLS[spell_id]["cost"])


## Capacités de classe acquises jusqu'à ce niveau (textes, dans l'ordre).
static func features_for(cls: String, level: int) -> Array:
	var out: Array = []
	var f: Dictionary = CLASSES[cls]["features"]
	var keys := f.keys()
	keys.sort()
	for k in keys:
		if int(k) <= level:
			out.append(Lang.t(f[k]))
	return out


## Nom court d'une capacité de classe (« Attaque supplémentaire : deux attaques... » → « Attaque
## supplémentaire »), dans la langue du jeu.
static func feature_name(text) -> String:
	return Lang.t(str(text)).get_slice(":", 0).strip_edges()


## Le niveau donne-t-il une amélioration de caractéristique ?
static func is_asi_level(cls: String, level: int) -> bool:
	return ASI_LEVELS.has(level) or (ASI_EXTRA.get(cls, []) as Array).has(level)


## Puissance maximale (PX) des morts-vivants détruits par le Renvoi du clerc (0 = aucun).
static func destroy_undead_xp(level: int) -> int:
	if level >= 17:
		return 1100
	if level >= 14:
		return 700
	if level >= 11:
		return 450
	if level >= 8:
		return 200
	if level >= 5:
		return 100
	return 0


## Attribue un jeu de 6 valeurs aux caractéristiques selon la priorité de la classe.
static func assign_scores(cls: String, values: Array) -> Dictionary:
	var sorted := values.duplicate()
	sorted.sort()
	sorted.reverse()
	var prio: Array = CLASSES[cls]["priority"]
	var out := {}
	for i in prio.size():
		out[prio[i]] = int(sorted[i]) if i < sorted.size() else 10
	return out

## Nom affiché d'un objet (avec son bonus magique éventuel).
static func item_name(it: Dictionary) -> String:
	var n: String = Lang.t(ITEMS[it["id"]]["name"])
	var b: int = it.get("bonus", 0)
	return n + (" +%d" % b if b > 0 else "")


## Valeur d'un objet en pièces d'or (prix d'achat ; le marchand rachète à moitié prix).
static func item_value(it: Dictionary) -> int:
	return int(ITEMS[it["id"]]["price"]) + 500 * int(it.get("bonus", 0))


## Résumé des caractéristiques d'un objet.
static func item_stats(it: Dictionary) -> String:
	var d: Dictionary = ITEMS[it["id"]]
	var b: int = it.get("bonus", 0)
	match d["slot"]:
		"arme", "distance":
			var t := "%s%s" % [d["dice"], " +%d" % b if b > 0 else ""]
			if d["ability"] == "finesse":
				t += Lang.t(", finesse")
			if d.get("two_handed", false):
				t += Lang.t(", à deux mains")
			if int(d["range"]) > 1:
				t += Lang.f(", portée %d", [d["range"]])
			if d.has("short"):
				t += ", " + Lang.t(d["short"])
			return t
		"armure":
			var dm: int = d["dex_max"]
			var dex := Lang.t(" + DEX") if dm < 0 else ("" if dm == 0 else Lang.f(" + DEX (max %d)", [dm]))
			return Lang.f("CA %d%s%s", [int(d["base"]) + b, dex, ", " + Lang.t(d["short"]) if d.has("short") else ""])
		"baguette":
			var maxc: int = d["charges"]
			var t := Lang.f("%s, %d/%d charges", [Lang.t(SPELLS[d["spell"]]["name"]), int(it.get("charges", maxc)), maxc])
			if d.has("dc"):
				t += Lang.f(", DD %d", [int(d["dc"])])
			return t
		"parchemin":
			return Lang.f("%s, à usage unique (%s)", [Lang.t(SPELLS[d["spell"]]["name"]), ", ".join(scroll_classes(it["id"]))])
		_:
			if d.has("immune"):
				return Lang.t("insensible : ") + ", ".join((d["immune"] as Array).map(func(c): return Lang.t(CONDITIONS[c]["name"]).to_lower()))
			if d.has("regen"):
				return Lang.f("régénère %s PV par tour", [d["regen"]])
			if d.get("displacement", false):
				return Lang.t("attaques contre lui avec désavantage")
			if d.has("short"):
				return Lang.t(d["short"])
			var t := Lang.f("CA +%d", [(int(d["ac"]) + b)])
			if d.has("save"):
				t += Lang.f(", JS +%d", [(int(d["save"]) + b)])
			return t


## Bulle d'un objet : ce que veulent dire ses caractéristiques (CA, JS, DD…), en toutes lettres.
static func item_tooltip(it: Dictionary) -> String:
	var d: Dictionary = ITEMS[it["id"]]
	var b: int = it.get("bonus", 0)
	var lines: Array = [item_name(it)]
	if d.get("unique", false):
		lines[0] += Lang.t(" (objet unique)")
		lines.append(Lang.t(d["desc"]))
	match d["slot"]:
		"arme", "distance":
			var ab: String = d["ability"]
			var mod_txt: String = Lang.t("Force ou de Dextérité, le meilleur des deux (finesse)") if ab == "finesse" else Lang.t(ABILITY_LONG[ab])
			lines.append(Lang.f("Dégâts : %s + modificateur de %s.", [d["dice"], mod_txt]))
			if b > 0:
				lines.append(Lang.f("Arme magique +%d : +%d aux jets d'attaque et aux dégâts.", [b, b]))
			if d.get("two_handed", false):
				lines.append(Lang.t("À deux mains : pas de bouclier en même temps."))
			if int(d["range"]) > 1:
				lines.append(Lang.f("Portée : %d cases.", [int(d["range"])]))
		"armure":
			var dm: int = d["dex_max"]
			var dex := Lang.t(" + modificateur de Dextérité") if dm < 0 else ("" if dm == 0 else Lang.f(" + modificateur de Dextérité (%d au plus)", [dm]))
			lines.append(Lang.f("CA (classe d'armure) : %d%s.", [int(d["base"]) + b, dex]))
			if b > 0:
				lines.append(Lang.f("Armure magique : +%d compris.", [b]))
			lines.append(Lang.t("Plus la CA est haute, plus le porteur est difficile à toucher."))
		"baguette":
			lines.append(Lang.t(d["desc"]))
			lines.append(Lang.f("Charges restantes : %d sur %d.", [int(it.get("charges", d["charges"])), int(d["charges"])]))
			if d.has("dc"):
				lines.append(Lang.t("DD (degré de difficulté) : le score que la cible doit atteindre à son jet de sauvegarde pour résister."))
		"parchemin":
			lines.append(Lang.f("Lance %s une seule fois, sans puiser dans la réserve de sorts.", [Lang.t(SPELLS[d["spell"]]["name"])]))
			lines.append(Lang.f("Lisible par : %s.", [", ".join(scroll_classes(it["id"]))]))
		_:
			if d.has("ac"):
				lines.append(Lang.f("CA +%d : classe d'armure ; plus elle est haute, plus le porteur est difficile à toucher.", [(int(d["ac"]) + b)]))
				if d.has("save"):
					lines.append(Lang.f("JS +%d : bonus à tous les jets de sauvegarde, pour résister aux sorts, poisons, souffles…", [(int(d["save"]) + b)]))
			elif d.has("desc") and not d.get("unique", false):
				lines.append(Lang.t(d["desc"]))
	return "\n".join(lines)


## Couleur du nom d'un objet unique.
const UNIQUE_COLOR := "#ffb84d"


## Objet unique (un seul exemplaire, nom doré).
static func is_unique(it) -> bool:
	return it is Dictionary and ITEMS.has(it.get("id", "")) and ITEMS[it["id"]].get("unique", false)


## Identifiants des objets uniques.
static func unique_ids() -> Array:
	return ITEMS.keys().filter(func(id): return ITEMS[id].get("unique", false))


## Nouvel objet (charges pleines pour une baguette).
static func new_item(item_id: String, bonus: int = 0) -> Dictionary:
	var it := {"id": item_id, "bonus": bonus}
	if ITEMS[item_id].has("charges"):
		it["charges"] = int(ITEMS[item_id]["charges"])
	return it


## Noms des classes qui peuvent lire ce parchemin (celles qui connaissent son sort).
static func scroll_classes(item_id: String) -> Array:
	var out: Array = []
	for cls in CLASSES:
		if (CLASSES[cls]["spells"] as Array).has(ITEMS[item_id]["spell"]):
			out.append(Lang.t(CLASSES[cls]["name"]).to_lower())
	return out


## Parchemins dans l'ordre du catalogue.
static func scroll_ids() -> Array:
	return ITEMS.keys().filter(func(id): return ITEMS[id]["slot"] == "parchemin")


## Le héros de cette classe sait-il utiliser cet objet ?
static func can_use(cls: String, item_id: String) -> bool:
	var d: Dictionary = ITEMS[item_id]
	var cd: Dictionary = CLASSES[cls]
	match d["slot"]:
		"arme", "distance":
			var wp: Array = cd["weapon_prof"]
			return wp.has(d["cat"]) or wp.has(item_id) or wp.has(d.get("base_item", ""))
		"armure", "bouclier":
			return (cd["armor_prof"] as Array).has(d["cat"])
		"parchemin":
			return (cd["spells"] as Array).has(d["spell"])
		"baguette":
			return not d.get("caster", false) or cd["spell_ability"] != ""
		_:
			return true


## États d'une créature en BBCode coloré (« Paralysé · À terre »), "" s'il n'en a aucun.
static func cond_bbcode(conditions: Dictionary) -> String:
	var parts: Array = []
	for cid in conditions:
		var cd: Dictionary = CONDITIONS.get(cid, {})
		if not cd.is_empty():
			parts.append("[color=%s]%s[/color]" % [cd["color"], Lang.t(cd["name"])])
	return " · ".join(parts)


## Explication des états d'une créature (bulle d'aide) : effet, durée et JS pour s'en libérer.
static func cond_help(conditions: Dictionary) -> String:
	var parts: Array = []
	for cid in conditions:
		var cd: Dictionary = CONDITIONS.get(cid, {})
		if cd.is_empty():
			continue
		var st: Dictionary = conditions[cid]
		var t: String = "%s : %s" % [Lang.t(cd["name"]), Lang.t(cd["desc"])]
		var rounds := int(st.get("rounds", 0))
		if st.get("repeat", false):
			t += Lang.f(" Nouveau JS de %s (DD %d) à la fin de chacun de ses tours ; %d round(s) au plus.", [
				Lang.t(ABILITY_LONG.get(st.get("save", ""), "?")), int(st.get("dc", 0)), rounds])
		elif rounds > 0:
			t += Lang.f(" Encore %d round(s).", [rounds])
		parts.append(t)
	return "\n\n".join(parts)


static func start_equipment(cls: String) -> Dictionary:
	var eq := {}
	for id in CLASSES[cls]["start_gear"]:
		eq[ITEMS[id]["slot"]] = {"id": id, "bonus": 0}
	return eq
