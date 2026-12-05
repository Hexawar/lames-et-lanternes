class_name Campaign
extends RefCounted
## Campagne (P2b) : une suite d'expéditions écrites, les chapitres, liées par une histoire.
##
## Un chapitre est une expédition au thème, à la longueur (étages) et à l'objectif imposés, avec
## un seigneur nommé. Il passe par la mécanique des contrats : Session.start_expedition en fait
## un contrat (chapter_contract) que GameState suit comme les autres. Réussi (retour victorieux,
## objectif rempli), il rapporte une prime et un point de renommée, et ouvre le chapitre suivant.
## Raté, il peut être retenté.
##
## L'avancement est rangé dans la guilde : Guild.campaign = {"id", "done" (chapitres réussis)}.
##
## Un chapitre :
##   title, theme (GameData.THEMES), floors (nombre d'étages), kind (type d'objectif : "seigneur"
##   ou un type de contrat), floor (étage du sauvetage ou de la relique), min_depth (profondeur
##   minimale du dernier étage), level (niveau conseillé), rate (prime : po × profondeur),
##   boss (type de monstre préféré), boss_title (« le Profanateur de la crypte »), goal (objectif
##   en toutes lettres), intro (texte d'ouverture), outro (texte de fin, au bilan).

const DEFAULT := "lanterne_noire"

const CAMPAIGNS := {
	"lanterne_noire": {
		"name": "La Lanterne noire",
		"pitch": "Dans les villages de la vallée, les lanternes s'éteignent une à une, et les morts se relèvent dans l'obscurité. Un culte, la Lanterne noire, prépare la venue d'un maître que l'on nomme le Porte-Nuit. La guilde est la dernière lumière de la vallée.",
		"chapters": [
			{
				"title": "La crypte profanée", "theme": "crypte", "floors": 3, "kind": "seigneur",
				"min_depth": 3, "level": 1, "rate": 60,
				"boss": "necrophage", "boss_title": "le Profanateur de la crypte",
				"goal": "Vaincre le Profanateur, au dernier étage de la crypte.",
				"intro": "Au cimetière de Valbrune, la crypte des anciens seigneurs a été forcée. Chaque nuit, les morts en sortent un peu plus nombreux. Descendez-y et abattez celui qui les réveille.",
				"outro": "Sur le corps du Profanateur, vous trouvez une lanterne de fer noirci frappée d'un œil clos : le sceau de la Lanterne noire. Un nom revient dans ses papiers, celui du passeur des cavernes de Gouffre-Gris.",
			},
			{
				"title": "Les cavernes du passeur", "theme": "caverne", "floors": 4, "kind": "sauvetage", "floor": 3,
				"min_depth": 5, "level": 5, "rate": 70,
				"boss": "ours_hibou", "boss_title": "la Bête du passeur",
				"goal": "Libérer Maëlle, retenue à l'étage 3, puis vaincre la Bête du passeur.",
				"intro": "Le passeur guidait autrefois les voyageurs à travers les cavernes de Gouffre-Gris ; il y guide désormais les cultistes. Maëlle, une éclaireuse de la guilde partie sur sa piste, n'est jamais revenue : on la dit retenue à l'étage 3.",
				"outro": "Maëlle a vu les cultistes charger des caisses vers le nord, jusqu'à la forteresse naine de Durnheim. Ils y cherchent la Lanterne d'aube, la seule lumière que le Porte-Nuit ne puisse éteindre.",
			},
			{
				"title": "La forge scellée", "theme": "forteresse", "floors": 5, "kind": "relique", "floor": 4,
				"min_depth": 7, "level": 6, "rate": 80,
				"boss": "golem_chair", "boss_title": "le Gardien de la forge",
				"goal": "Retrouver la Lanterne d'aube, cachée dans une salle secrète de l'étage 4, puis vaincre le Gardien de la forge.",
				"intro": "Les nains de Durnheim ont scellé leur forge il y a trois siècles, et la Lanterne d'aube avec elle. Les automates veillent toujours, mais les cultistes ont ouvert une brèche. Trouvez la lanterne avant eux : elle dort dans une salle secrète de l'étage 4.",
				"outro": "La Lanterne d'aube brille d'une lumière douce et tenace. Privé d'elle, le culte se replie sur son sanctuaire, où Morvan, son lieutenant, prépare l'éveil du Porte-Nuit.",
			},
			{
				"title": "Le sanctuaire", "theme": "donjon", "floors": 6, "kind": "marche",
				"min_depth": 9, "level": 8, "rate": 90,
				"boss": "troll", "boss_title": "le Bourreau du sanctuaire",
				"goal": "Atteindre le Bourreau du sanctuaire et le vaincre sans jamais dresser le camp : le rituel de Morvan avance à chaque heure perdue.",
				"intro": "Le sanctuaire de la Lanterne noire s'enfonce sous les ruines d'un ancien donjon. Morvan y achève le rituel qui doit éveiller le Porte-Nuit. Il n'y a pas de temps pour le repos : descendez sans vous arrêter.",
				"outro": "Le Bourreau s'effondre, mais l'autel est déjà froid : Morvan a achevé son rituel et s'est enfui par une faille qui plonge vers le cœur des ténèbres, là où le Porte-Nuit s'éveille.",
			},
		],
	},
}


static func data(id: String = DEFAULT) -> Dictionary:
	return CAMPAIGNS.get(id, CAMPAIGNS[DEFAULT])


static func chapters(id: String = DEFAULT) -> Array:
	return data(id)["chapters"]


## Chapitres réussis par la guilde.
static func done(guild: Guild) -> int:
	return int(guild.campaign.get("done", 0))


## Indice du prochain chapitre à jouer, -1 si la campagne est terminée.
static func next_index(guild: Guild) -> int:
	var n := done(guild)
	return n if n < chapters(str(guild.campaign.get("id", DEFAULT))).size() else -1


static func chapter(index: int, id: String = DEFAULT) -> Dictionary:
	var chs := chapters(id)
	return chs[index] if index >= 0 and index < chs.size() else {}


## Contrat d'un chapitre, prêt pour GameState.setup_new_game (la prime est ajoutée au départ).
static func chapter_contract(index: int, id: String = DEFAULT) -> Dictionary:
	var ch := chapter(index, id)
	if ch.is_empty():
		return {}
	var c := {"kind": ch["kind"], "theme": ch["theme"], "unique": false, "campaign": id, "chapter": index,
		"floors": int(ch["floors"]), "min_depth": int(ch["min_depth"]), "rate": int(ch["rate"]),
		"boss": ch["boss"], "boss_title": ch["boss_title"]}
	if ch.has("floor"):
		c["floor"] = int(ch["floor"])
	return c


## « Chapitre 2 : Les cavernes du passeur ».
static func title(c: Dictionary) -> String:
	var ch := chapter(int(c.get("chapter", 0)), str(c.get("campaign", DEFAULT)))
	return "Chapitre %d : %s" % [int(c.get("chapter", 0)) + 1, ch.get("title", "?")]


static func goal(c: Dictionary) -> String:
	return str(chapter(int(c.get("chapter", 0)), str(c.get("campaign", DEFAULT))).get("goal", ""))


## Profondeur minimale de l'étage floor_num pour ce contrat (0 : pas de minimum) : le dernier
## étage est au moins à min_depth, les précédents un cran de moins par étage.
static func min_depth_at(c: Dictionary, floor_num: int, floors: int) -> int:
	if not c.has("min_depth"):
		return 0
	return int(c["min_depth"]) - (floors - floor_num)


## Profondeur du dernier étage d'un chapitre pour un groupe de ce niveau de référence.
static func final_depth(c: Dictionary, party_level: int) -> int:
	return clampi(maxi(maxi(int(c.get("floors", GameData.FLOORS)), party_level), int(c.get("min_depth", 1))), 1, GameData.MAX_DEPTH)


## Type du seigneur à cette profondeur : celui du chapitre, sauf si le seigneur ordinaire de la
## profondeur est plus redoutable (groupe d'un niveau bien supérieur au niveau conseillé).
static func boss_kind(c: Dictionary, depth: int) -> String:
	var usual: String = GameData.DEPTH_BOSS[clampi(depth, 1, GameData.MAX_DEPTH)]
	var kind := str(c.get("boss", ""))
	if not GameData.MONSTERS.has(kind) or int(GameData.MONSTERS[usual]["xp"]) > int(GameData.MONSTERS[kind]["xp"]):
		return usual
	return kind
