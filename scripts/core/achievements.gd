class_name Achievements
extends RefCounted
## Succès de la guilde (P3) : chacun suit une statistique et se débloque une fois sa cible atteinte.
##
## Statistiques cumulées par la guilde (Guild.stats), reportées au retour de chaque expédition :
## expeditions, victories, defeats, kills (monstres vaincus), bosses (seigneurs du donjon),
## dragons, downs (héros tombés à 0 PV), deaths (héros morts), max_depth (plus grande
## profondeur atteinte), gold (or rapporté, primes comprises), flawless (victoires sans qu'aucun
## héros ne tombe), no_rest (victoires sans repos), contracts (contrats réussis), chapters
## (chapitres de campagne réussis), campaigns (campagnes terminées), campaigns_flawless (campagnes
## terminées sans manquer un chapitre).
## Valeurs calculées sur la guilde : max_level, uniques, buildings.

const STATS := ["expeditions", "victories", "defeats", "kills", "bosses", "dragons", "downs", "deaths",
	"max_depth", "gold", "flawless", "no_rest", "contracts", "chapters", "campaigns", "campaigns_flawless"]

## Statistiques affichées, dans l'ordre, avec leur libellé.
const STAT_LABELS := [
	["expeditions", "Expéditions"], ["victories", "Victoires"], ["defeats", "Défaites"],
	["kills", "Monstres vaincus"], ["bosses", "Seigneurs du donjon vaincus"], ["dragons", "Dragons vaincus"],
	["max_depth", "Plus grande profondeur"], ["downs", "Héros tombés à 0 PV"], ["deaths", "Héros morts"],
	["gold", "Or rapporté (po)"], ["contracts", "Contrats réussis"],
	["chapters", "Chapitres de campagne réussis"], ["campaigns", "Campagnes terminées"],
]

const LIST := [
	{"id": "premiere_victoire", "name": "Premier trophée", "desc": "Revenir victorieux d'une expédition.", "stat": "victories", "target": 1},
	{"id": "veterans", "name": "Vétérans", "desc": "Revenir victorieux de 10 expéditions.", "stat": "victories", "target": 10},
	{"id": "chasseurs", "name": "Chasseurs", "desc": "Vaincre 100 monstres.", "stat": "kills", "target": 100},
	{"id": "fleau", "name": "Fléau des ténèbres", "desc": "Vaincre 1 000 monstres.", "stat": "kills", "target": 1000},
	{"id": "tueurs_de_dragons", "name": "Tueurs de dragons", "desc": "Vaincre un dragon.", "stat": "dragons", "target": 1},
	{"id": "profondeurs", "name": "Dans les profondeurs", "desc": "Atteindre la profondeur 10.", "stat": "max_depth", "target": 10},
	{"id": "abysses", "name": "Jusqu'aux abysses", "desc": "Atteindre la profondeur 20.", "stat": "max_depth", "target": 20},
	{"id": "sans_egratignure", "name": "Sans une égratignure", "desc": "Revenir victorieux sans qu'aucun héros ne tombe à 0 PV.", "stat": "flawless", "target": 1},
	{"id": "infatigables", "name": "Infatigables", "desc": "Revenir victorieux sans s'être reposé une seule fois.", "stat": "no_rest", "target": 1},
	{"id": "fortune", "name": "Fortune faite", "desc": "Rapporter 10 000 po à la guilde.", "stat": "gold", "target": 10000},
	{"id": "hommes_de_parole", "name": "Gens de parole", "desc": "Réussir 5 contrats.", "stat": "contracts", "target": 5},
	{"id": "heros_confirme", "name": "Héros confirmé", "desc": "Mener un héros au niveau 10.", "stat": "max_level", "target": 10},
	{"id": "legende", "name": "Légende vivante", "desc": "Mener un héros au niveau 20.", "stat": "max_level", "target": 20},
	{"id": "collection", "name": "Collectionneurs", "desc": "Posséder 3 objets uniques.", "stat": "uniques", "target": 3},
	{"id": "tresor", "name": "Le trésor complet", "desc": "Posséder les 9 objets uniques.", "stat": "uniques", "target": 9},
	{"id": "batisseurs", "name": "Bâtisseurs", "desc": "Construire les 3 bâtiments de la guilde.", "stat": "buildings", "target": 3},
	{"id": "il_etait_une_fois", "name": "Il était une fois", "desc": "Réussir un chapitre de la campagne.", "stat": "chapters", "target": 1},
	{"id": "lanterne_rallumee", "name": "La Lanterne rallumée", "desc": "Terminer la campagne « La Lanterne noire ».", "stat": "campaigns", "target": 1},
	{"id": "sans_faillir", "name": "Sans faillir", "desc": "Terminer la campagne sans manquer un seul chapitre.", "stat": "campaigns_flawless", "target": 1},
]


## Valeur actuelle d'une statistique pour cette guilde.
static func value(g: Guild, stat: String) -> int:
	match stat:
		"max_level":
			var best := 0
			for h in g.heroes:
				best = maxi(best, h.level)
			return best
		"uniques":
			return g.unique_ids().size()
		"buildings":
			return g.buildings.size()
	return int(g.stats.get(stat, 0))


## Succès atteints mais pas encore débloqués.
static func newly_reached(g: Guild) -> Array:
	return LIST.filter(func(a): return not g.achievements.has(a["id"]) and value(g, a["stat"]) >= int(a["target"]))
