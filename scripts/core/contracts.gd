class_name Contracts
extends RefCounted
## Contrats de la guilde (P2) : un objectif pour une expédition. Le groupe touche la prime s'il
## revient victorieux avec l'objectif rempli ; chaque contrat réussi accroît la renommée de la
## guilde, qui augmente les primes et, à partir de 3, met un objet unique en jeu.
##
## Un contrat : {"kind", "theme" ("" : tiré au sort), "family"/"count" (chasse), "floor"
## (sauvetage, relique), "unique" (objet unique en plus de la prime)}. Pendant l'expédition,
## GameState y ajoute "prime" et la progression : "kills", "rescued", "relic", "broken".

const KINDS := {
	"purge": {"name": "Purge", "rate": 60},
	"chasse": {"name": "Chasse", "rate": 50},
	"sauvetage": {"name": "Sauvetage", "rate": 50},
	"relique": {"name": "Relique", "rate": 60},
	"marche": {"name": "Marche forcée", "rate": 80},
	# Objectif des chapitres de campagne (Campaign) : vaincre le seigneur ; jamais au tableau.
	"seigneur": {"name": "Seigneur", "rate": 60},
}
const KIND_ORDER := ["purge", "chasse", "sauvetage", "relique", "marche"]
## Chasses : thème imposé, nombre de créatures à abattre, niveau de guilde au-delà duquel le
## thème n'en fournit plus assez.
const HUNTS := {
	"undead": {"theme": "crypte", "count": 15, "max_level": 10, "label": "morts-vivants"},
	"construct": {"theme": "forteresse", "count": 4, "max_level": 12, "label": "créatures artificielles"},
}
const BOARD_SIZE := 3
## +10 % de prime par point de renommée, jusqu'à +100 %.
const RENOWN_BONUS := 0.1
const RENOWN_CAP := 10
## Renommée à partir de laquelle un contrat du tableau promet un objet unique.
const UNIQUE_RENOWN := 3
## Difficultés où un contrat réussi ne rapporte pas de renommée (la prime reste versée).
const NO_RENOWN_DIFFICULTIES := ["facile"]


## Tableau de BOARD_SIZE contrats de types différents, pour une guilde de ce niveau.
static func generate(rng: RandomNumberGenerator, level: int, renown: int) -> Array:
	var kinds: Array = KIND_ORDER.duplicate()
	if hunts_for(level).is_empty():
		kinds.erase("chasse")
	for i in range(kinds.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = kinds[i]
		kinds[i] = kinds[j]
		kinds[j] = t
	var out: Array = []
	for k in kinds.slice(0, BOARD_SIZE):
		var c := {"kind": k, "theme": "", "unique": false}
		match k:
			"purge":
				c["theme"] = GameData.THEME_ORDER[rng.randi_range(0, GameData.THEME_ORDER.size() - 1)]
			"chasse":
				var fams := hunts_for(level)
				var fam: String = fams[rng.randi_range(0, fams.size() - 1)]
				c["family"] = fam
				c["count"] = int(HUNTS[fam]["count"])
				c["theme"] = HUNTS[fam]["theme"]
			"sauvetage", "relique":
				c["floor"] = rng.randi_range(2, GameData.FLOORS - 1)
		out.append(c)
	if renown >= UNIQUE_RENOWN and not out.is_empty():
		out[rng.randi_range(0, out.size() - 1)]["unique"] = true
	return out


## Familles qu'on peut chasser à ce niveau de guilde.
static func hunts_for(level: int) -> Array:
	return HUNTS.keys().filter(func(f): return level <= int(HUNTS[f]["max_level"]))


## Un contrat réussi dans cette difficulté rapporte-t-il un point de renommée ?
static func gives_renown(difficulty: String) -> bool:
	return not NO_RENOWN_DIFFICULTIES.has(difficulty)


## Profondeur du dernier étage (celui du seigneur) pour un groupe de ce niveau de référence.
static func final_depth(party_level: int) -> int:
	return clampi(maxi(GameData.FLOORS, party_level), 1, GameData.MAX_DEPTH)


## Prime en or : taux du contrat (ou du chapitre de campagne) × profondeur du dernier étage,
## + 10 % par point de renommée.
static func prime(c: Dictionary, depth: int, renown: int) -> int:
	var rate: int = int(c.get("rate", KINDS[c["kind"]]["rate"]))
	return roundi(rate * depth * (1.0 + RENOWN_BONUS * mini(renown, RENOWN_CAP)))


## Titre court : « Chasse — Crypte oubliée ».
static func title(c: Dictionary) -> String:
	if c.has("campaign"):
		return Campaign.title(c)
	var t: String = Lang.t(KINDS[c["kind"]]["name"])
	if str(c.get("theme", "")) != "":
		t += " — %s" % Lang.t(GameData.THEMES[c["theme"]]["name"])
	return t


## Objectif en toutes lettres.
static func goal(c: Dictionary) -> String:
	if c.has("campaign"):
		return Campaign.goal(c)
	match c["kind"]:
		"purge":
			return Lang.t("Vaincre le seigneur du donjon sans perdre aucun héros (un héros ramené à la vie compte comme vivant).")
		"chasse":
			return Lang.f("Abattre %d %s pendant l'expédition.", [int(c["count"]), Lang.t(HUNTS[c["family"]]["label"])])
		"sauvetage":
			return Lang.f("Un aventurier est retenu prisonnier à l'étage %d : le libérer avant de quitter l'étage.", [int(c["floor"])])
		"relique":
			return Lang.f("Une relique est cachée à l'étage %d, dans une salle secrète : la retrouver avant de quitter l'étage.", [int(c["floor"])])
		"marche":
			return Lang.t("Vaincre le seigneur du donjon sans jamais dresser le camp pour se reposer.")
	return ""


## Texte complet d'un contrat proposé : objectif, condition, récompense.
static func describe(c: Dictionary, prime_value: int) -> String:
	var t := Lang.f("%s %s\nPrime : %d po si le groupe revient victorieux, objectif rempli.", [title(c) + " :", goal(c), prime_value])
	if c.get("unique", false):
		t += Lang.t(" En plus : un objet unique, s'il en reste à trouver.")
	return t
