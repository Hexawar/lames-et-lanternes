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
## Entre deux chapitres, la guilde fait des choix (CHOICES) qui pèsent sur la suite : effet
## immédiat (or, objet unique) ou réglage des chapitres suivants (contract : clés ajoutées à leur
## contrat, voir GameState). Le dernier chapitre réussi, l'épilogue raconte la fin selon ces choix.
##
## L'avancement est rangé dans la guilde, une entrée par campagne : Guild.campaigns[id] =
## {"done" (chapitres réussis), "choices" (id du choix -> option), "attempts" et "fails"
## (expéditions de campagne, chapitres manqués, depuis le début de la campagne), "runs"
## (campagnes terminées puis recommencées)}. Guild.campaign_id est la campagne choisie dans
## l'écran Campagnes : celle que les fonctions ci-dessous suivent quand on ne leur en donne pas.
##
## Un chapitre :
##   title, theme (GameData.THEMES), floors (nombre d'étages), kind (type d'objectif : "seigneur"
##   ou un type de contrat), floor (étage du sauvetage ou de la relique), min_depth (profondeur
##   minimale du dernier étage), level (niveau conseillé), rate (prime : po × profondeur),
##   boss (type de monstre préféré), boss_title (« le Profanateur de la crypte »), goal (objectif
##   en toutes lettres), intro (texte d'ouverture), outro (texte de fin, au bilan), boss_name (nom
##   complet du seigneur, à la place de « Monstre, titre »), boss_fixed (toujours ce seigneur, plus
##   robuste face à un groupe plus fort que conseillé).
##
## Clés de contrat posées par les choix : scout (escalier repéré à l'arrivée), boss_weak (seigneur
## sans régénération ni présence terrifiante), boss_hp (facteur de PV du seigneur), potions (en
## plus au départ), goal (objectif réécrit), kind et floors (remplacent ceux du chapitre).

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
			{
				"title": "Le cœur des ténèbres", "theme": "crypte", "floors": 7, "kind": "seigneur",
				"min_depth": 11, "level": 10, "rate": 100,
				"boss": "porte_nuit", "boss_title": "le Porte-Nuit", "boss_name": "Le Porte-Nuit", "boss_fixed": true,
				"goal": "Descendre jusqu'au cœur des ténèbres et vaincre le Porte-Nuit.",
				"intro": "Par la faille, Morvan a gagné le cœur des ténèbres, une nécropole engloutie sous la vallée où dort le Porte-Nuit. Son éveil a commencé : déjà, les dernières lanternes vacillent. C'est la dernière descente de la guilde.",
				"outro": "Le Porte-Nuit s'effondre dans un dernier hurlement. Au-dessus de vous, dans la vallée, les lanternes se rallument une à une.",
			},
		],
		"choices": [
			{
				"id": "maelle", "after": 1,
				"question": "Maëlle connaît désormais les chemins du culte. Que lui demander ?",
				"options": [
					{"id": "guide", "name": "Qu'elle guide la guilde",
						"desc": "Aux chapitres suivants, l'escalier de chaque étage est repéré sur la carte dès l'arrivée.",
						"from": 2, "contract": {"scout": true},
						"epilogue": "Maëlle, qui a guidé la guilde jusqu'au cœur des ténèbres, en devient la première éclaireuse : on dit qu'aucun chemin de la vallée ne lui est inconnu."},
					{"id": "villages", "name": "Qu'elle prévienne les villages",
						"desc": "Les villages de la vallée, reconnaissants, versent tout de suite 500 po à la guilde.",
						"gold": 500,
						"epilogue": "Prévenus à temps par Maëlle, les villages ont tenu bon : chaque année, ils fêtent les lanternes en l'honneur de la guilde."},
				],
			},
			{
				"id": "lanterne", "after": 2,
				"question": "La Lanterne d'aube est entre vos mains. Qu'en faire ?",
				"options": [
					{"id": "garder", "name": "La garder pour l'assaut final",
						"desc": "Au dernier chapitre, sa lumière empêche le Porte-Nuit de se régénérer et dissipe sa présence terrifiante.",
						"from": 4, "contract": {"boss_weak": true},
						"epilogue": "La Lanterne d'aube, dont la lumière a brisé la nuit du Porte-Nuit, brille désormais au-dessus de la porte de la guilde."},
					{"id": "nains", "name": "La rendre aux nains de Durnheim",
						"desc": "En remerciement, les nains offrent à la guilde un objet unique (dans le coffre ; 1 000 po s'il n'en reste aucun à trouver).",
						"unique": true,
						"epilogue": "Les nains de Durnheim ont rallumé leur forge, où la Lanterne d'aube veille de nouveau : la guilde y sera toujours la bienvenue."},
				],
			},
			{
				"id": "faille", "after": 3,
				"question": "Morvan s'est enfui par la faille. Comment le suivre ?",
				"options": [
					{"id": "poursuivre", "name": "Le poursuivre sur-le-champ",
						"desc": "Le dernier chapitre ne compte que 5 étages et le Porte-Nuit, à peine éveillé, a un quart de PV en moins ; mais il faut l'atteindre sans jamais dresser le camp.",
						"from": 4, "contract": {"kind": "marche", "floors": 5, "boss_hp": 0.75,
							"goal": "Rattraper Morvan et vaincre le Porte-Nuit, à peine éveillé, sans jamais dresser le camp."},
						"epilogue": "Rattrapé avant la fin de son rituel, Morvan a été ramené enchaîné dans la vallée pour y être jugé."},
					{"id": "preparer", "name": "Préparer l'assaut",
						"desc": "Le dernier chapitre compte 7 étages et le Porte-Nuit est pleinement éveillé ; mais la guilde fournit 3 potions de soins au départ, et le repos est permis.",
						"from": 4, "contract": {"potions": 3},
						"epilogue": "Morvan, lui, n'a pas survécu à son maître : le Porte-Nuit l'a dévoré à son éveil. Il ne reste rien de la Lanterne noire."},
				],
			},
		],
		"epilogue_start": "Le Porte-Nuit n'est plus. L'obscurité qui l'enveloppait se dissipe comme une fumée, et dans toute la vallée, une à une, les lanternes se rallument.",
		"epilogue_end": "La guilde, dernière lumière de la vallée, est entrée dans la légende.",
	},
}


static func data(id: String = DEFAULT) -> Dictionary:
	return CAMPAIGNS.get(id, CAMPAIGNS[DEFAULT])


static func chapters(id: String = DEFAULT) -> Array:
	return data(id)["chapters"]


## Ids des campagnes, dans l'ordre de l'écran Campagnes.
static func ids() -> Array:
	return CAMPAIGNS.keys()


## Campagne choisie par la guilde (Guild.campaign_id), la première si aucune ne l'est.
static func id_of(guild: Guild) -> String:
	return guild.campaign_id if CAMPAIGNS.has(guild.campaign_id) else DEFAULT


## Id de campagne à suivre : celui donné, sinon la campagne choisie par la guilde.
static func _cid(guild: Guild, id: String) -> String:
	return id if id != "" else id_of(guild)


## Avancement de la guilde dans une campagne (Guild.campaigns[id], créé vide au besoin) : le
## dictionnaire rangé dans la guilde, qu'on peut modifier directement.
static func progress(guild: Guild, id: String = "") -> Dictionary:
	var cid := _cid(guild, id)
	if not guild.campaigns.has(cid):
		guild.campaigns[cid] = {}
	return guild.campaigns[cid]


## La guilde a-t-elle commencé cette campagne (au moins une expédition ou un chapitre réussi) ?
static func started(guild: Guild, id: String = "") -> bool:
	var p: Dictionary = guild.campaigns.get(_cid(guild, id), {})
	return int(p.get("attempts", 0)) > 0 or int(p.get("done", 0)) > 0 or int(p.get("runs", 0)) > 0


## Chapitres réussis par la guilde.
static func done(guild: Guild, id: String = "") -> int:
	return int((guild.campaigns.get(_cid(guild, id), {}) as Dictionary).get("done", 0))


## Indice du prochain chapitre à jouer, -1 si la campagne est terminée.
static func next_index(guild: Guild, id: String = "") -> int:
	var n := done(guild, id)
	return n if n < chapters(_cid(guild, id)).size() else -1


## Campagne terminée (tous les chapitres réussis) ?
static func finished(guild: Guild, id: String = "") -> bool:
	return done(guild, id) >= chapters(_cid(guild, id)).size()


## Choix faits par la guilde : id du choix -> option.
static func choices_of(guild: Guild, id: String = "") -> Dictionary:
	return (guild.campaigns.get(_cid(guild, id), {}) as Dictionary).get("choices", {})


## Choix à faire avant de partir pour le prochain chapitre ({} : aucun).
static func pending_choice(guild: Guild, id: String = "") -> Dictionary:
	var made := choices_of(guild, id)
	for cho in data(_cid(guild, id)).get("choices", []):
		if done(guild, id) > int(cho["after"]) and not made.has(cho["id"]):
			return cho
	return {}


## Prochain chapitre qu'on peut lancer : -1 si la campagne est terminée ou si un choix attend.
static func available_index(guild: Guild, id: String = "") -> int:
	return next_index(guild, id) if pending_choice(guild, id).is_empty() else -1


## Contrat du prochain chapitre, choix de la guilde compris.
static func next_contract(guild: Guild, id: String = "") -> Dictionary:
	return chapter_contract(next_index(guild, id), _cid(guild, id), choices_of(guild, id))


static func option(cho: Dictionary, option_id: String) -> Dictionary:
	for o in cho.get("options", []):
		if o["id"] == option_id:
			return o
	return {}


## Fait un choix : il est retenu et son effet immédiat appliqué (or, objet unique). Retourne le
## texte à afficher (vide si le choix n'est pas possible).
static func choose(guild: Guild, choice_id: String, option_id: String, id: String = "") -> String:
	var cho := pending_choice(guild, id)
	if cho.is_empty() or cho["id"] != choice_id:
		return ""
	var o := option(cho, option_id)
	if o.is_empty():
		return ""
	var made: Dictionary = choices_of(guild, id).duplicate()
	made[choice_id] = option_id
	progress(guild, id)["choices"] = made
	var out := Lang.f("Choix retenu : %s.", [Lang.t(o["name"])])
	if o.has("gold"):
		guild.gold += int(o["gold"])
		out += Lang.f(" La guilde reçoit %d po.", [int(o["gold"])])
	if o.get("unique", false):
		var free: Array = GameData.unique_ids().filter(func(u): return not guild.unique_ids().has(u))
		if free.is_empty():
			guild.gold += 1000
			out += Lang.t(" Plus aucun objet unique à offrir : les nains versent 1 000 po.")
		else:
			var it := GameData.new_item(free[randi() % free.size()])
			guild.stash.append(it)
			out += Lang.f(" Objet unique ajouté au coffre : %s.", [GameData.item_name(it)])
	return out


## Épilogue de la campagne selon les choix de la guilde.
static func epilogue(guild: Guild, id: String = "") -> String:
	var cp := data(_cid(guild, id))
	var parts: Array = [Lang.t(str(cp.get("epilogue_start", "")))]
	var made := choices_of(guild, id)
	for cho in cp.get("choices", []):
		var o := option(cho, str(made.get(cho["id"], "")))
		if not o.is_empty():
			parts.append(str(Lang.t(o["epilogue"])))
	parts.append(Lang.t(str(cp.get("epilogue_end", ""))))
	return "\n\n".join(parts.filter(func(t): return t != ""))


## Recommence la campagne au chapitre 1 (après l'avoir terminée) ; les succès restent acquis.
static func restart(guild: Guild, id: String = "") -> void:
	var cid := _cid(guild, id)
	guild.campaigns[cid] = {"done": 0, "runs": int(progress(guild, cid).get("runs", 0)) + 1}


static func chapter(index: int, id: String = DEFAULT) -> Dictionary:
	var chs := chapters(id)
	return chs[index] if index >= 0 and index < chs.size() else {}


## Contrat d'un chapitre, prêt pour GameState.setup_new_game (la prime est ajoutée au départ).
## choices : choix de la guilde, qui règlent les chapitres suivants.
static func chapter_contract(index: int, id: String = DEFAULT, choices: Dictionary = {}) -> Dictionary:
	var ch := chapter(index, id)
	if ch.is_empty():
		return {}
	var c := {"kind": ch["kind"], "theme": ch["theme"], "unique": false, "campaign": id, "chapter": index,
		"floors": int(ch["floors"]), "min_depth": int(ch["min_depth"]), "rate": int(ch["rate"]),
		"boss": ch["boss"], "boss_title": ch["boss_title"]}
	for k in ["floor", "boss_name", "boss_fixed"]:
		if ch.has(k):
			c[k] = ch[k]
	for cho in data(id).get("choices", []):
		var o := option(cho, str(choices.get(cho["id"], "")))
		if not o.is_empty() and o.has("contract") and index >= int(o.get("from", 0)):
			for k in o["contract"]:
				c[k] = o["contract"][k]
	return c


## Effets des choix de la guilde sur ce contrat de chapitre, en toutes lettres.
static func effects(c: Dictionary) -> Array:
	var out: Array = []
	if c.get("scout", false):
		out.append(Lang.t("Maëlle vous guide : l'escalier de chaque étage est repéré dès l'arrivée"))
	if c.get("boss_weak", false):
		out.append(Lang.t("la Lanterne d'aube empêche le Porte-Nuit de se régénérer et de vous terrifier"))
	if float(c.get("boss_hp", 1.0)) < 1.0:
		out.append(Lang.f("le Porte-Nuit, à peine éveillé, a %d %% de ses PV", [roundi(100 * float(c["boss_hp"]))]))
	if int(c.get("potions", 0)) > 0:
		out.append(Lang.f("la guilde fournit %d potions de soins au départ", [int(c["potions"])]))
	return out


## « Chapitre 2 : Les cavernes du passeur ».
static func title(c: Dictionary) -> String:
	var ch := chapter(int(c.get("chapter", 0)), str(c.get("campaign", DEFAULT)))
	return Lang.f("Chapitre %d : %s", [int(c.get("chapter", 0)) + 1, Lang.t(ch.get("title", "?"))])


static func goal(c: Dictionary) -> String:
	if c.has("goal"):
		return str(Lang.t(c["goal"]))
	return str(Lang.t(chapter(int(c.get("chapter", 0)), str(c.get("campaign", DEFAULT))).get("goal", "")))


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
	if GameData.MONSTERS.has(kind) and c.get("boss_fixed", false):
		return kind
	if not GameData.MONSTERS.has(kind) or int(GameData.MONSTERS[usual]["xp"]) > int(GameData.MONSTERS[kind]["xp"]):
		return usual
	return kind
