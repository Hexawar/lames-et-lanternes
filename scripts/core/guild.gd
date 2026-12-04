class_name Guild
extends RefCounted
## La guilde : héros permanents, coffre commun (objets non équipés), or et potions.
## Persiste d'une expédition à l'autre (fichier séparé des sauvegardes de partie).

const MAX_HEROES := 12
const START_GOLD := 50
const START_POTIONS := 3

var heroes: Array = []      # Creature (uid > 0)
var stash: Array = []       # objets {"id", "bonus"}
var gold: int = START_GOLD
var potions: int = START_POTIONS
## Parchemins : clé d'objet (parchemin_...) -> nombre. Ils partent tous avec le groupe, comme les potions.
var scrolls: Dictionary = {}
var next_uid: int = 1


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
		return "Objet introuvable."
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
		return "Pas assez d'or (%d po nécessaires)." % price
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


func to_dict() -> Dictionary:
	var hs: Array = []
	for h in heroes:
		hs.append(h.to_dict())
	return {"heroes": hs, "stash": stash.duplicate(true), "gold": gold, "potions": potions, "scrolls": scrolls.duplicate(), "next_uid": next_uid}


## Parchemins en texte (« 2 × Parchemin de soins, 1 × ... »), "aucun" s'il n'y en a pas.
static func scrolls_text(bag: Dictionary) -> String:
	var parts: Array = []
	for id in GameData.scroll_ids():
		if int(bag.get(id, 0)) > 0:
			parts.append("%d × %s" % [int(bag[id]), GameData.ITEMS[id]["name"]])
	return ", ".join(parts) if not parts.is_empty() else "aucun"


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
	return g
