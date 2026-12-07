class_name Guild
extends RefCounted
## La guilde : héros permanents, coffre commun (objets non équipés), or, potions et bâtiments.
## Persiste d'une expédition à l'autre (fichier séparé des sauvegardes de partie).

const MAX_HEROES := 12
const START_GOLD := 50
const START_POTIONS := 3
## Bâtiments de la guilde, construits une fois pour toutes contre de l'or.
const BUILDINGS := {
	"forge": {"name": "Forge", "price": 500,
		"desc": "Améliore une arme, une armure ou un bouclier du coffre : +1, puis +2, puis +3. Prix : 500 po par point de bonus visé (+1 : 500 po, +2 : 1000 po, +3 : 1500 po)."},
	"temple": {"name": "Temple", "price": 750,
		"desc": "Ramène à la vie un héros mort, pour 200 po par niveau du héros. L'équipement perdu dans le donjon ne revient pas."},
	"bibliotheque": {"name": "Bibliothèque", "price": 500,
		"desc": "Un héros étudie pour gagner un niveau : 1 po pour 2 PX manquants, sans dépasser le niveau du meilleur héros de la guilde moins 1."},
}
## Emplacements des objets que la forge sait améliorer.
const FORGE_SLOTS := ["arme", "distance", "armure", "bouclier"]
const FORGE_MAX := 3
const FORGE_PRICE := 500
const RAISE_PRICE := 200

var heroes: Array = []      # Creature (uid > 0)
var stash: Array = []       # objets {"id", "bonus"}
var gold: int = START_GOLD
var potions: int = START_POTIONS
## Parchemins : clé d'objet (parchemin_...) -> nombre. Ils partent tous avec le groupe, comme les potions.
var scrolls: Dictionary = {}
var next_uid: int = 1
## Bâtiments construits (clés de BUILDINGS).
var buildings: Array = []
## Tableau des contrats proposés (voir Contracts), renouvelé après chaque expédition.
var contracts: Array = []
## Contrats réussis : chaque point augmente les primes de 10 % (jusqu'à +100 %).
var renown: int = 0
## Statistiques cumulées de toutes les expéditions (clés : Achievements.STATS).
var stats: Dictionary = {}
## Succès débloqués (identifiants d'Achievements.LIST), dans l'ordre.
var achievements: Array = []
## Avancement dans chaque campagne (Campaign) : id de la campagne -> {"done" (chapitres réussis),
## "choices", "attempts", "fails", "runs"} ; vide au départ.
var campaigns: Dictionary = {}
## Campagne choisie dans l'écran Campagnes ("" : la première).
var campaign_id: String = ""
## Date (temps Unix) du dernier retour d'expédition de chaque héros : uid -> date. Une sauvegarde
## faite avant le retour d'un de ses héros appartient à une expédition terminée.
var returned: Dictionary = {}


func hero(uid: int) -> Creature:
	for h in heroes:
		if h.uid == uid:
			return h
	return null


## Objets uniques que possède la guilde (coffre et équipement de tous ses héros).
func unique_ids() -> Array:
	var out: Array = []
	for it in stash:
		if GameData.is_unique(it):
			out.append(it["id"])
	for h in heroes:
		for slot in h.equipment:
			if GameData.is_unique(h.equipment[slot]):
				out.append(h.equipment[slot]["id"])
	return out


func living() -> Array:
	return heroes.filter(func(h): return not h.dead)


func recruit(h: Creature) -> void:
	h.uid = next_uid
	next_uid += 1
	h.hp = h.max_hp
	heroes.append(h)


func dismiss(uid: int) -> void:
	var h := hero(uid)
	if h == null:
		return
	# Un héros renvoyé laisse son équipement dans le coffre.
	for slot in GameData.EQUIP_SLOTS:
		var it = h.equipment.get(slot)
		if it != null:
			stash.append(it)
	heroes.erase(h)


## Équipe l'objet n° index du coffre sur le héros. Retourne un message d'erreur ou "".
func equip(uid: int, index: int) -> String:
	var h := hero(uid)
	if h == null or index < 0 or index >= stash.size():
		return Lang.t("Objet introuvable.")
	var it: Dictionary = stash[index]
	var err := h.cannot_equip_reason(it)
	if err != "":
		return err
	stash.remove_at(index)
	stash.append_array(h.equip_item(it))
	return ""


func unequip(uid: int, slot: String) -> void:
	var h := hero(uid)
	if h == null:
		return
	var it = h.unequip_slot(slot)
	if it != null:
		stash.append(it)


## Achat chez le marchand ("potion" ou une clé d'objet). Retourne un message d'erreur ou "".
func buy(item_id: String) -> String:
	var price: int = GameData.POTION_PRICE if item_id == "potion" else int(GameData.ITEMS[item_id]["price"])
	if gold < price:
		return Lang.f("Pas assez d'or (%d po nécessaires).", [price])
	gold -= price
	if item_id == "potion":
		potions += 1
	elif GameData.ITEMS[item_id]["slot"] == "parchemin":
		scrolls[item_id] = int(scrolls.get(item_id, 0)) + 1
	else:
		stash.append({"id": item_id, "bonus": 0})
	return ""


func sell(index: int) -> int:
	if index < 0 or index >= stash.size():
		return 0
	var value := GameData.item_value(stash[index]) / 2
	stash.remove_at(index)
	gold += value
	return value


## Vend un parchemin de la guilde à moitié prix. Retourne l'or gagné (0 s'il n'y en a pas).
func sell_scroll(item_id: String) -> int:
	var n := int(scrolls.get(item_id, 0))
	if n <= 0:
		return 0
	var value := GameData.item_value({"id": item_id, "bonus": 0}) / 2
	if n == 1:
		scrolls.erase(item_id)
	else:
		scrolls[item_id] = n - 1
	gold += value
	return value


# ---------------------------------------------------------------- bâtiments

func has_building(id: String) -> bool:
	return buildings.has(id)


## Construit un bâtiment. Retourne un message d'erreur ou "".
func build(id: String) -> String:
	if not BUILDINGS.has(id):
		return Lang.t("Bâtiment inconnu.")
	if has_building(id):
		return Lang.f("%s : déjà construite.", [Lang.t(BUILDINGS[id]["name"])])
	var price: int = BUILDINGS[id]["price"]
	if gold < price:
		return Lang.f("Pas assez d'or (%d po nécessaires).", [price])
	gold -= price
	buildings.append(id)
	return ""


## Prix pour faire passer l'objet au bonus suivant à la forge.
static func forge_cost(it: Dictionary) -> int:
	return FORGE_PRICE * (int(it.get("bonus", 0)) + 1)


## Pourquoi la forge ne peut pas améliorer cet objet ("" si elle le peut, or mis à part).
static func forge_reason(it: Dictionary) -> String:
	var d: Dictionary = GameData.ITEMS[it["id"]]
	if not FORGE_SLOTS.has(d["slot"]):
		return Lang.t("La forge ne travaille que les armes, les armures et les boucliers.")
	if d.get("unique", false):
		return Lang.t("Un objet unique ne se reforge pas.")
	if int(it.get("bonus", 0)) >= FORGE_MAX:
		return Lang.f("Déjà au plus haut (+%d).", [FORGE_MAX])
	return ""


## Améliore l'objet n° index du coffre d'un point de bonus. Retourne un message d'erreur ou "".
func forge(index: int) -> String:
	if not has_building("forge"):
		return Lang.t("Il faut d'abord construire la forge.")
	if index < 0 or index >= stash.size():
		return Lang.t("Objet introuvable.")
	var it: Dictionary = stash[index]
	var err := forge_reason(it)
	if err != "":
		return err
	var price := forge_cost(it)
	if gold < price:
		return Lang.f("Pas assez d'or (%d po nécessaires).", [price])
	gold -= price
	it["bonus"] = int(it.get("bonus", 0)) + 1
	return ""


## Prix de la résurrection d'un héros au temple.
static func raise_cost(h: Creature) -> int:
	return RAISE_PRICE * h.level


## Ressuscite un héros mort au temple. Retourne un message d'erreur ou "".
func raise_dead(uid: int) -> String:
	if not has_building("temple"):
		return Lang.t("Il faut d'abord construire le temple.")
	var h := hero(uid)
	if h == null:
		return Lang.t("Héros introuvable.")
	if not h.dead:
		return Lang.f("%s est bien vivant.", [h.name])
	var price := raise_cost(h)
	if gold < price:
		return Lang.f("Pas assez d'or (%d po nécessaires).", [price])
	gold -= price
	h.dead = false
	h.hp = h.max_hp
	h.slots = h.slots_max
	h.conditions.clear()
	h.stable = false
	h.death_successes = 0
	h.death_failures = 0
	return ""


## Niveau qu'un héros peut atteindre en étudiant : celui du meilleur héros vivant moins 1.
func study_cap() -> int:
	var best := 0
	for h in living():
		best = maxi(best, h.level)
	return best - 1


## PX qui manquent au héros pour le niveau suivant.
static func study_xp(h: Creature) -> int:
	if h.level >= GameData.MAX_LEVEL:
		return 0
	return maxi(0, int(GameData.XP_THRESHOLDS[h.level]) - h.xp)


## Prix de l'étude : 1 po pour 2 PX manquants.
static func study_cost(h: Creature) -> int:
	return maxi(1, (study_xp(h) + 1) / 2)


## Pourquoi le héros ne peut pas étudier ("" s'il le peut, or mis à part).
func study_reason(h: Creature) -> String:
	if h.dead:
		return Lang.f("%s est mort.", [h.name])
	if h.level >= GameData.MAX_LEVEL:
		return Lang.f("%s a atteint le niveau maximal.", [h.name])
	if h.level + 1 > study_cap():
		return Lang.f("Les livres n'apprennent rien à %s : on ne dépasse pas, en étudiant, le niveau du meilleur héros de la guilde moins 1 (niveau %d).", [h.name, maxi(1, study_cap())])
	return ""


## Le héros étudie à la bibliothèque et gagne un niveau. Retourne un message d'erreur ou "".
func study(uid: int) -> String:
	if not has_building("bibliotheque"):
		return Lang.t("Il faut d'abord construire la bibliothèque.")
	var h := hero(uid)
	if h == null:
		return Lang.t("Héros introuvable.")
	var err := study_reason(h)
	if err != "":
		return err
	var price := study_cost(h)
	if gold < price:
		return Lang.f("Pas assez d'or (%d po nécessaires).", [price])
	gold -= price
	GameState.new().gain_xp(h, study_xp(h))
	h.hp = h.max_hp
	h.slots = h.slots_max
	return ""


# ---------------------------------------------------------------- contrats

## Niveau de la guilde pour les contrats : celui du meilleur héros vivant (1 sans héros).
func level() -> int:
	var best := 1
	for h in living():
		best = maxi(best, h.level)
	return best


## Renouvelle le tableau des contrats.
func new_contracts(rng: RandomNumberGenerator = null) -> void:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	contracts = Contracts.generate(rng, level(), renown)


## Tableau des contrats, créé s'il est vide (guilde neuve ou d'avant les contrats).
func board() -> Array:
	if contracts.is_empty():
		new_contracts()
	return contracts


# ---------------------------------------------------------------- statistiques et succès

func stat(key: String) -> int:
	return int(stats.get(key, 0))


func _add_stat(key: String, n: int) -> void:
	stats[key] = stat(key) + n


## Reporte une expédition terminée dans les statistiques ; prime : or du contrat versé.
## Retourne les lignes du bilan pour les succès débloqués.
func record_expedition(st: GameState, prime: int = 0, contract_ok: bool = false, chapter_ok: bool = false) -> Array:
	var es: Dictionary = st.stats
	_add_stat("expeditions", 1)
	_add_stat("victories" if st.victory else "defeats", 1)
	for k in ["kills", "bosses", "dragons", "downs"]:
		_add_stat(k, int(es.get(k, 0)))
	# Héros perdus : morts à la fin de l'expédition (tout le groupe en cas de défaite).
	_add_stat("deaths", st.heroes().filter(func(h): return h.dead or st.game_over).size())
	stats["max_depth"] = maxi(stat("max_depth"), st.depth)
	if st.victory:
		_add_stat("gold", st.gold + prime)
		if int(es.get("downs", 0)) == 0:
			_add_stat("flawless", 1)
		if int(es.get("rests", 0)) == 0:
			_add_stat("no_rest", 1)
	if contract_ok:
		_add_stat("contracts", 1)
	if chapter_ok:
		_add_stat("chapters", 1)
	var lines: Array = []
	for a in unlock_achievements():
		lines.append(Lang.f("Succès débloqué : %s — %s", [Lang.t(a["name"]), Lang.t(a["desc"])]))
	return lines


## Débloque les succès atteints. Retourne les succès nouvellement débloqués.
func unlock_achievements() -> Array:
	var got := Achievements.newly_reached(self)
	for a in got:
		achievements.append(a["id"])
	return got


func to_dict() -> Dictionary:
	var hs: Array = []
	for h in heroes:
		hs.append(h.to_dict())
	return {"heroes": hs, "stash": stash.duplicate(true), "gold": gold, "potions": potions, "scrolls": scrolls.duplicate(), "next_uid": next_uid,
		"buildings": buildings.duplicate(), "contracts": contracts.duplicate(true), "renown": renown,
		"stats": stats.duplicate(), "achievements": achievements.duplicate(), "campaigns": campaigns.duplicate(true), "campaign_id": campaign_id,
		"returned": returned.duplicate()}


## Parchemins en texte (« 2 × Parchemin de soins, 1 × ... »), "aucun" s'il n'y en a pas.
static func scrolls_text(bag: Dictionary) -> String:
	var parts: Array = []
	for id in GameData.scroll_ids():
		if int(bag.get(id, 0)) > 0:
			parts.append(Lang.f("%d × %s", [int(bag[id]), Lang.t(GameData.ITEMS[id]["name"])]))
	return ", ".join(parts) if not parts.is_empty() else Lang.t("aucun")


## Nombre total de parchemins.
static func scrolls_count(bag: Dictionary) -> int:
	var n := 0
	for id in bag:
		n += int(bag[id])
	return n


## Ajoute les parchemins de from dans into.
static func add_scrolls(into: Dictionary, from: Dictionary) -> void:
	for id in from:
		into[id] = int(into.get(id, 0)) + int(from[id])


static func from_dict(d: Dictionary) -> Guild:
	var g := Guild.new()
	for hd in d.get("heroes", []):
		g.heroes.append(Creature.from_dict(hd))
	g.stash = (d.get("stash", []) as Array).duplicate(true)
	g.gold = d.get("gold", START_GOLD)
	g.potions = d.get("potions", START_POTIONS)
	g.scrolls = (d.get("scrolls", {}) as Dictionary).duplicate()
	g.next_uid = d.get("next_uid", 1)
	g.buildings = (d.get("buildings", []) as Array).duplicate()
	g.contracts = (d.get("contracts", []) as Array).duplicate(true)
	g.renown = int(d.get("renown", 0))
	g.stats = (d.get("stats", {}) as Dictionary).duplicate()
	g.achievements = (d.get("achievements", []) as Array).duplicate()
	g.campaigns = (d.get("campaigns", {}) as Dictionary).duplicate(true)
	g.campaign_id = str(d.get("campaign_id", ""))
	var ret: Dictionary = d.get("returned", {})
	for uid in ret:
		g.returned[int(uid)] = float(ret[uid])
	# Guilde d'avant les campagnes multiples : une seule campagne, rangée sous "campaign" avec son id.
	var old: Dictionary = (d.get("campaign", {}) as Dictionary).duplicate(true)
	if not d.has("campaigns") and not old.is_empty():
		var id := str(old.get("id", "lanterne_noire"))
		old.erase("id")
		g.campaigns[id] = old
		g.campaign_id = id
	return g
