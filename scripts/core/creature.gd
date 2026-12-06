class_name Creature
extends RefCounted
## Un héros ou un monstre. Uniquement des données sérialisables (pas de nœud),
## pour pouvoir sauvegarder la partie et, plus tard, l'envoyer sur le réseau.

## Propriétés sauvegardées / transmises.
const SAVE_PROPS := [
	"id", "uid", "equipment", "name", "is_hero", "team", "owner_peer", "race", "cls", "mtype", "level", "xp",
	"abilities", "max_hp", "hp", "base_ac", "ac_bonus", "weapon_bonus", "speed", "vision", "pos",
	"monster_attacks", "traits", "slots", "slots_max", "second_wind_ready", "lucky", "awake",
	"initiative", "moves_left", "action_used", "bonus_used", "attacks_left", "sneak_used", "dodging",
	"dead", "stable", "death_successes", "death_failures", "letter", "color", "xp_value", "boss", "idle_rounds",
	"multiattack", "save_bonus", "uses", "reaction_used", "turned_rounds", "conditions", "disengaged",
	"raging", "reckless", "smite_armed", "marked_id", "temp_hp", "wild_shape", "quickened", "stun_armed", "struck",
]

var id: int = 0
## Identifiant du héros dans la guilde (permanent, contrairement à id qui ne vaut que pour une expédition).
var uid: int = 0
## Équipement porté : emplacement -> {"id": clé de GameData.ITEMS, "bonus": bonus magique}.
var equipment: Dictionary = {}
var name: String = ""
var is_hero: bool = false
var team: int = 1
## Joueur qui contrôle ce héros (1 = hôte / joueur local). Servira au multijoueur.
var owner_peer: int = 1
var race: String = ""
var cls: String = ""
var mtype: String = ""
var level: int = 1
var xp: int = 0
var abilities: Dictionary = {}
var max_hp: int = 1
var hp: int = 1
var base_ac: int = 10
var ac_bonus: int = 0
var weapon_bonus: int = 0
var speed: int = 6
var vision: int = 0
var pos: Vector2i = Vector2i.ZERO
var monster_attacks: Array = []
var traits: Array = []
var slots: int = 0
var slots_max: int = 0
var second_wind_ready: bool = true
var lucky: bool = false
var awake: bool = false
var initiative: int = 0
# Ressources du tour en cours
var moves_left: int = 0
var action_used: bool = false
var bonus_used: bool = false
var attacks_left: int = 0
var sneak_used: bool = false
var dodging: bool = false
## S'est désengagé ce tour-ci : ses déplacements ne provoquent pas d'attaque d'opportunité.
var disengaged: bool = false
## Barbare en rage (jusqu'à la fin du combat).
var raging: bool = false
## Attaque téméraire du barbare : jusqu'au début de son tour suivant.
var reckless: bool = false
## Châtiment divin du paladin armé pour le prochain coup au contact.
var smite_armed: bool = false
## Ennemi marqué par la Marque du chasseur du rôdeur (-1 : aucun).
var marked_id: int = -1
## Cape de déplacement : touché depuis le début de son dernier tour (l'illusion est dissipée).
var displacement_broken: bool = false
# À terre / mort (héros)
var dead: bool = false
var stable: bool = false
var death_successes: int = 0
var death_failures: int = 0
# Affichage
var letter: String = "?"
var color: String = "#ffffff"
var xp_value: int = 0
var boss: bool = false
var idle_rounds: int = 0
## Monstres : attaques par tour et bonus aux jets de sauvegarde.
var multiattack: int = 1
var save_bonus: int = 0
## Capacités utilisables un nombre limité de fois par repos : "surge" (Fougue), "luck" (Coup de
## chance), "channel" (Renvoi des morts-vivants). Restaurées par restore_features().
var uses: Dictionary = {}
var reaction_used: bool = false
## Mort-vivant repoussé par un clerc : passe ses tours tant que > 0.
var turned_rounds: int = 0
## États en cours (GameData.CONDITIONS) : id -> {rounds, save, dc, src, repeat}.
##   rounds : durée maximale restante ; save / dc : JS pour s'en libérer à la fin de chacun de ses
##   tours si repeat ; src : id de la créature à l'origine de l'état (celle qui effraie).
var conditions: Dictionary = {}
## PV temporaires (forme sauvage du druide, pacte du Fiélon) : perdus avant les PV, jusqu'à la fin du combat.
var temp_hp: int = 0
## Druide en forme sauvage (jusqu'à la fin du combat ou à la perte de ses PV temporaires).
var wild_shape: bool = false
## Ensorceleur : son prochain sort se lance en action bonus (Sort accéléré).
var quickened: bool = false
## Moine : son prochain coup au contact est une frappe étourdissante.
var stun_armed: bool = false
## A attaqué avec son action ce tour-ci (frappe à mains nues du moine en action bonus).
var struck: bool = false


static func make_hero(p_name: String, p_race: String, p_cls: String, base: Dictionary) -> Creature:
	var c := Creature.new()
	var rd: Dictionary = GameData.RACES[p_race]
	var cd: Dictionary = GameData.CLASSES[p_cls]
	c.is_hero = true
	c.team = 0
	c.name = p_name
	c.race = p_race
	c.cls = p_cls
	var bonus: Dictionary = rd["bonus"]
	for ab in GameData.ABILITIES:
		c.abilities[ab] = int(base.get(ab, 10)) + int(bonus.get(ab, 0))
	c.speed = rd["speed"]
	c.vision = int(rd["vision"]) + int(cd.get("vision", 0))
	c.lucky = rd.get("lucky", false)
	c.max_hp = maxi(1, int(cd["hit_die"]) + c.mod("con") + int(rd.get("hp_per_level", 0)) + int(cd.get("hp_per_level", 0)))
	c.hp = c.max_hp
	c.slots_max = GameData.slots_for(p_cls, 1)
	c.slots = c.slots_max
	c.letter = p_name.substr(0, 1).to_upper() if p_name != "" else "@"
	c.color = cd["color"]
	c.awake = true
	c.equipment = GameData.start_equipment(p_cls)
	c.restore_features()
	return c


static func make_monster(kind: String, dice: Dice) -> Creature:
	var md: Dictionary = GameData.MONSTERS[kind]
	var c := Creature.new()
	c.is_hero = false
	c.team = 1
	c.mtype = kind
	# Nom dans la langue du jeu au moment de l'apparition (numéroté ensuite : « Goule 3 »).
	c.name = Lang.t(md["name"])
	c.abilities = {"str": 10, "dex": int(md["dex"]), "con": 10, "int": 10, "wis": 10, "cha": 10}
	c.max_hp = maxi(1, int(dice.roll(md["hp"])["total"]))
	c.hp = c.max_hp
	c.base_ac = md["ac"]
	c.speed = md["speed"]
	c.xp_value = md["xp"]
	c.monster_attacks = (md["attacks"] as Array).duplicate(true)
	c.traits = (md.get("traits", []) as Array).duplicate()
	c.letter = md["letter"]
	c.color = md["color"]
	c.boss = md.get("boss", false)
	c.multiattack = md.get("multi", 1)
	c.save_bonus = md.get("save", 0)
	return c


func mod(ab: String) -> int:
	return GameData.ability_mod(int(abilities.get(ab, 10)))


func prof() -> int:
	return 2 + floori((level - 1) / 4.0)


func ac() -> int:
	return _base_ac() - (2 if has_cond("ralenti") else 0)


func _base_ac() -> int:
	if not is_hero:
		return base_ac + ac_bonus
	var dexm := mod("dex")
	var total := 0
	var armor = equipment.get("armure")
	if armor != null:
		var d: Dictionary = GameData.ITEMS[armor["id"]]
		var dex_max: int = d["dex_max"]
		if dex_max == 0:
			dexm = 0
		elif dex_max > 0:
			dexm = mini(dexm, dex_max)
		total = int(d["base"]) + int(armor.get("bonus", 0)) + dexm
		# Style Défense du paladin : +1 en armure.
		if cls == "paladin" and level >= 2:
			total += 1
	else:
		total = int(GameData.CLASSES[cls]["unarmored"]) + dexm
		# Défense sans armure du barbare : + CON ; du moine : + SAG.
		if GameData.CLASSES[cls].get("unarmored_con", false):
			total += mod("con")
		if GameData.CLASSES[cls].get("unarmored_wis", false):
			total += mod("wis")
	for slot in ["bouclier", "amulette", "anneau", "cape"]:
		var it = equipment.get(slot)
		if it != null and GameData.ITEMS[it["id"]].has("ac"):
			total += int(GameData.ITEMS[it["id"]]["ac"]) + int(it.get("bonus", 0))
	return total + ac_bonus


func is_conscious() -> bool:
	return not dead and hp > 0


func is_down() -> bool:
	return is_hero and not dead and hp <= 0


func num_attacks() -> int:
	if has_cond("ralenti"):
		return 1
	if not is_hero:
		return maxi(1, multiattack)
	if cls == "guerrier":
		return 1 + int(level >= 5) + int(level >= 11) + int(level >= 20)
	if cls in ["barbare", "paladin", "rodeur", "moine"]:
		return 1 + int(level >= 5)
	return 1


## Plus petit résultat naturel du d20 qui donne un coup critique.
func crit_min() -> int:
	if is_hero and cls == "guerrier":
		if level >= 15:
			return 18
		if level >= 3:
			return 19
	return 20


## Modificateur d'un jet de sauvegarde (héros : + maîtrise dans les sauvegardes de sa classe).
func save_mod(ab: String) -> int:
	var m := mod(ab) + save_bonus
	# Âme de diamant (moine 14) : maîtrise de tous les jets de sauvegarde.
	if is_hero and ((GameData.CLASSES[cls].get("saves", []) as Array).has(ab) or (cls == "moine" and level >= 14)):
		m += prof()
	# Anneau et cape de protection.
	for slot in ["anneau", "cape"]:
		var it = equipment.get(slot)
		if it != null:
			m += int(GameData.ITEMS[it["id"]].get("save", 0))
	return m


## Propriété magique d'un objet porté (anneau, cape...) : sa valeur, ou null si aucun objet ne l'a.
func gear_property(key: String):
	for slot in equipment:
		var it = equipment[slot]
		if it != null and GameData.ITEMS[it["id"]].has(key):
			return GameData.ITEMS[it["id"]][key]
	return null


## Objet porté qui a cette propriété (null sinon).
func gear_with(key: String):
	for slot in equipment:
		var it = equipment[slot]
		if it != null and GameData.ITEMS[it["id"]].has(key):
			return it
	return null


func has_cond(cond_id: String) -> bool:
	return conditions.has(cond_id)


## Paralysé, endormi ou étourdi : ne peut ni bouger ni agir.
func is_incapacitated() -> bool:
	for cid in GameData.COND_INCAPACITATED:
		if conditions.has(cid):
			return true
	return false


func is_undead() -> bool:
	return traits.has("undead")


## Famille de créature visée par une arme unique : undead, construct ou dragon.
func is_family(fam: String) -> bool:
	match fam:
		"undead":
			return is_undead()
		"construct":
			return traits.has("construct")
		"dragon":
			return mtype.contains("dragon")
	return false


## Recharge les capacités « par repos » (repos long, départ en expédition).
func restore_features() -> void:
	second_wind_ready = true
	uses = {}
	if not is_hero:
		return
	if cls == "guerrier" and level >= 2:
		uses["surge"] = 2 if level >= 17 else 1
	if cls == "roublard" and level >= 20:
		uses["luck"] = 1
	if cls == "clerc" and level >= 2:
		uses["channel"] = 1
	if cls == "barbare":
		uses["rage"] = GameData.rage_uses(level)
	if cls == "paladin":
		uses["lay"] = 5 * level
	if cls == "druide" and level >= 2:
		uses["wild"] = 99 if level >= 20 else 2
	if cls == "barde":
		uses["inspiration"] = maxi(1, mod("cha"))
	if cls == "ensorceleur" and level >= 2:
		uses["sorcery"] = level
	if cls == "moine" and level >= 2:
		uses["ki"] = level
	# Sorts de niveau 6 à 9 : une fois chacun par repos (comme l'unique emplacement de ces niveaux en 5e).
	for sp_id in spells():
		if GameData.is_arcanum(sp_id):
			uses[sp_id] = 1
	# Baguette : charges rechargées.
	var wand = equipment.get("baguette")
	if wand != null:
		wand["charges"] = int(GameData.ITEMS[wand["id"]]["charges"])


## Après une montée de niveau : ajoute les capacités nouvellement acquises sans recharger
## celles déjà dépensées.
func grant_new_features() -> void:
	var old := uses.duplicate()
	var sw := second_wind_ready
	restore_features()
	second_wind_ready = sw
	for k in old:
		uses[k] = mini(int(old[k]), int(uses.get(k, 0)))
	# Fougue : la seconde utilisation du niveau 17 s'ajoute à ce qui reste.
	if cls == "guerrier" and level == 17 and old.has("surge"):
		uses["surge"] = int(old["surge"]) + 1
	# Rages et réserve d'imposition des mains : le gain du niveau s'ajoute à ce qui reste.
	if cls == "barbare" and old.has("rage"):
		uses["rage"] = GameData.rage_uses(level) if level >= 20 else int(old["rage"]) + GameData.rage_uses(level) - GameData.rage_uses(level - 1)
	if cls == "paladin" and old.has("lay"):
		uses["lay"] = int(old["lay"]) + 5
	# Points de ki et de sorcellerie : le point du niveau s'ajoute à ce qui reste.
	for key in ["ki", "sorcery"]:
		if old.has(key):
			uses[key] = int(old[key]) + 1
	# Archidruide (20) : forme sauvage illimitée.
	if cls == "druide" and level >= 20:
		uses["wild"] = 99


func uses_left(key: String) -> int:
	return int(uses.get(key, 0))


func spell_mod() -> int:
	if not is_hero:
		return 0
	var ab: String = GameData.CLASSES[cls]["spell_ability"]
	return mod(ab) if ab != "" else 0


func spell_dc() -> int:
	return 8 + prof() + spell_mod()


## DD des capacités de ki du moine (Frappe étourdissante).
func ki_dc() -> int:
	return 8 + prof() + mod("wis")


## Arme de moine : arme simple au contact (sauf à deux mains) ou épée courte.
static func is_monk_weapon(item_id: String) -> bool:
	var w: Dictionary = GameData.ITEMS[item_id]
	return int(w["range"]) <= 1 and not w.get("two_handed", false) and (w["cat"] == "simple" or w.get("base_item", item_id) == "epee_courte")


## Sorts connus à ce niveau.
func spells() -> Array:
	if not is_hero:
		return []
	var out: Array = []
	for sp_id in GameData.CLASSES[cls]["spells"]:
		if GameData.learn_level(cls, sp_id) <= level:
			out.append(sp_id)
	return out


func spell_cost(spell_id: String) -> int:
	return GameData.spell_cost(cls, level, spell_id)


## Liste des attaques : {name, to_hit, dice, dmg_mod, range, finesse}.
func attacks() -> Array:
	var out: Array = []
	if is_hero and wild_shape:
		# Forme sauvage du druide : ses griffes remplacent ses armes.
		return [{"name": Lang.t("Griffes"), "to_hit": prof() + mod("wis"), "dice": GameData.wild_claws(level),
			"dmg_mod": mod("wis"), "range": 1, "finesse": false}]
	if is_hero:
		var monk := cls == "moine"
		for slot in ["arme", "distance"]:
			var it = equipment.get(slot)
			if it == null:
				continue
			var w: Dictionary = GameData.ITEMS[it["id"]]
			var ab: String = w["ability"]
			# Arts martiaux : ses armes de moine utilisent la Force ou la Dextérité.
			if monk and slot == "arme" and is_monk_weapon(it["id"]):
				ab = "finesse"
			var m := maxi(mod("str"), mod("dex")) if ab == "finesse" else mod(ab)
			var bonus: int = int(it.get("bonus", 0)) + weapon_bonus
			var rng_sq: int = w["range"]
			# Style Archerie du rôdeur : +2 au toucher à distance.
			var style := 2 if cls == "rodeur" and level >= 2 and rng_sq > 1 else 0
			var wdice: String = w["dice"]
			# Arts martiaux : le dé du moine remplace celui de son arme s'il est plus gros.
			if monk and slot == "arme" and is_monk_weapon(it["id"]):
				var wp := Dice.parse(wdice)
				if int(wp["count"]) == 1 and int(wp["sides"]) < GameData.martial_die(level):
					wdice = "1d%d" % GameData.martial_die(level)
			out.append({
				"name": GameData.item_name(it), "to_hit": prof() + m + bonus + style + int(w.get("to_hit", 0)), "dice": wdice,
				"dmg_mod": m + bonus, "range": rng_sq, "finesse": ab == "finesse" or rng_sq > 1,
				"item": it["id"], "close_shot": w.get("close_shot", false),
			})
		if monk:
			# Arts martiaux : mains nues au dé du moine, avec la Force ou la Dextérité.
			var mm := maxi(mod("str"), mod("dex"))
			out.append({"name": Lang.t("Mains nues"), "to_hit": prof() + mm, "dice": "1d%d" % GameData.martial_die(level),
				"dmg_mod": mm, "range": 1, "finesse": false, "unarmed": true})
		elif equipment.get("arme") == null:
			# mains nues : 1 + FOR
			out.push_front({"name": Lang.t("Mains nues"), "to_hit": prof() + mod("str"), "dice": "1",
				"dmg_mod": mod("str"), "range": 1, "finesse": false})
	else:
		for a in monster_attacks:
			out.append({
				"name": a["name"], "to_hit": int(a["to_hit"]), "dice": a["dice"],
				"dmg_mod": int(a["dmg"]), "range": int(a.get("range", 1)), "finesse": false,
				"cond": a.get("cond", {}),
			})
	return out


## Pourquoi ce héros ne peut pas porter cet objet ("" s'il le peut).
func cannot_equip_reason(it: Dictionary) -> String:
	if not is_hero:
		return Lang.t("Seuls les héros portent de l'équipement.")
	if dead:
		return Lang.f("%s est mort.", [name])
	if GameData.ITEMS[it["id"]]["slot"] == "parchemin":
		return Lang.t("Un parchemin ne s'équipe pas : on le lit pendant l'expédition.")
	if not GameData.can_use(cls, it["id"]):
		return Lang.f("Un %s ne sait pas utiliser : %s.", [Lang.t(GameData.CLASSES[cls]["name"]).to_lower(), GameData.item_name(it)])
	return ""


## Équipe l'objet et retourne les objets retirés (ancien objet de l'emplacement, et bouclier
## ou arme à deux mains incompatibles). Vérifier cannot_equip_reason() avant.
func equip_item(it: Dictionary) -> Array:
	var removed: Array = []
	var d: Dictionary = GameData.ITEMS[it["id"]]
	var slot: String = d["slot"]
	var old = unequip_slot(slot)
	if old != null:
		removed.append(old)
	if d.get("two_handed", false):
		var sh = unequip_slot("bouclier")
		if sh != null:
			removed.append(sh)
	if slot == "bouclier":
		var w = equipment.get("arme")
		if w != null and GameData.ITEMS[w["id"]].get("two_handed", false):
			removed.append(unequip_slot("arme"))
	equipment[slot] = it
	return removed


## Retire l'objet de l'emplacement et le retourne (null si vide).
func unequip_slot(slot: String):
	var it = equipment.get(slot)
	equipment.erase(slot)
	return it


func class_label() -> String:
	if not is_hero:
		return Lang.t("Monstre")
	var cname := Lang.t(GameData.CLASSES[cls]["name"])
	var rname := Lang.t(GameData.RACES[race]["name"])
	# « Guerrier nain » en français, « Dwarf Fighter » en anglais.
	return "%s %s" % [cname, rname.to_lower()] if Lang.is_french() else "%s %s" % [rname, cname]


func attack_summary() -> String:
	var parts: Array = []
	for a in attacks():
		var s := "%s (%s, %s%s)" % [Lang.t(a["name"]), GameData.signed(a["to_hit"]), a["dice"], GameData.signed(a["dmg_mod"]) if a["dmg_mod"] != 0 else ""]
		if a["range"] > 1:
			s += Lang.f(" portée %d", [a["range"]])
		var cond: Dictionary = a.get("cond", {})
		if not cond.is_empty():
			s += Lang.f(" — peut rendre %s (JS %s DD %d)", [Lang.t(GameData.CONDITIONS[cond["id"]]["name"]).to_lower(),
				Lang.t(GameData.ABILITY_SHORT[cond["save"]]), int(cond["dc"])])
		parts.append(s)
	var br := breath()
	if not br.is_empty():
		parts.append(Lang.f("%s (cône de %d cases, %s, JS %s DD %d pour moitié, recharge 5-6)%s", [Lang.t(br["name"]), int(br["range"]), br["dice"],
			Lang.t(GameData.ABILITY_SHORT[br["save"]]), int(br["dc"]), "" if breath_ready() else Lang.t(" — à recharger")]))
	return ", ".join(parts)


## Souffle du monstre (dragons) : {name, dice, dc, save, range}, vide s'il n'en a pas.
func breath() -> Dictionary:
	if is_hero:
		return {}
	return GameData.MONSTERS.get(mtype, {}).get("breath", {})


func breath_ready() -> bool:
	return not breath().is_empty() and not uses.has("breath_spent")


func to_dict() -> Dictionary:
	var d := {}
	for p in SAVE_PROPS:
		var v = get(p)
		if v is Array or v is Dictionary:
			v = v.duplicate(true)
		d[p] = v
	return d


static func from_dict(d: Dictionary) -> Creature:
	var c := Creature.new()
	for p in SAVE_PROPS:
		if d.has(p):
			var v = d[p]
			if v is Array or v is Dictionary:
				v = v.duplicate(true)
			c.set(p, v)
	# Sauvegardes d'avant l'équipement : on donne le matériel de base de la classe.
	if c.is_hero and not d.has("equipment"):
		c.equipment = GameData.start_equipment(c.cls)
		if c.weapon_bonus > 0 and c.equipment.has("arme"):
			c.equipment["arme"]["bonus"] = c.weapon_bonus
			c.weapon_bonus = 0
	# Attaques et traits des monstres relus dans les données du jeu : une sauvegarde plus
	# ancienne ne connaît pas les états infligés (paralysie de la goule…) ni les traits ajoutés depuis.
	if not c.is_hero and GameData.MONSTERS.has(c.mtype):
		var md: Dictionary = GameData.MONSTERS[c.mtype]
		c.monster_attacks = (md["attacks"] as Array).duplicate(true)
		c.traits = (md.get("traits", []) as Array).duplicate()
	# Réserve de sorts recalculée (la table a changé avec la progression jusqu'au niveau 20).
	if c.is_hero:
		var sm := GameData.slots_for(c.cls, c.level)
		if sm > c.slots_max:
			c.slots += sm - c.slots_max
			c.slots_max = sm
	# Sauvegardes d'avant les capacités « par repos ».
	if c.is_hero and not d.has("uses"):
		var sw := c.second_wind_ready
		c.restore_features()
		c.second_wind_ready = sw
	return c
