class_name AutoPlayer
extends RefCounted
## Joueur automatique très simple. Sert aux tests (parties simulées) et au mode démo.
## Il ne fait que proposer une action : c'est GameState qui la valide.


static func next_action(s: GameState) -> Dictionary:
	if s.mode == GameState.COMBAT:
		return _combat_action(s)
	return _explore_action(s)


static func _nearest_monster(s: GameState, c: Creature) -> Creature:
	var best: Creature = null
	var best_d := 9999
	for m in s.monsters():
		if not m.awake:
			continue
		# Les monstres visibles passent en priorité (pénalité pour ceux dans le noir).
		var d := GameData.dist(c.pos, m.pos) + (0 if s.visible_tiles.has(m.pos) else 20)
		if d < best_d:
			best = m
			best_d = d
	return best


static func _most_wounded(s: GameState) -> Creature:
	var best: Creature = null
	var best_ratio := 1.0
	for h in s.living_heroes():
		var ratio: float = float(h.hp) / h.max_hp
		if ratio < best_ratio:
			best = h
			best_ratio = ratio
	return best


static func _can_cast(c: Creature, sp_id: String) -> bool:
	var sp: Dictionary = GameData.SPELLS[sp_id]
	if c.wild_shape and c.level < 18:
		return false
	if c.slots < c.spell_cost(sp_id):
		return false
	if GameData.is_arcanum(sp_id) and c.uses_left(sp_id) <= 0:
		return false
	if sp.get("explore_only", false):
		return false
	var is_bonus: bool = sp.get("bonus", false)
	return not c.bonus_used if is_bonus else not c.action_used


## Un sort qui n'inflige qu'un état vaut-il la peine sur cette cible ?
static func _control_worth_it(s: GameState, sp: Dictionary, t: Creature) -> bool:
	var cond: Dictionary = sp.get("cond", {})
	if cond.is_empty() or t.has_cond(cond["id"]) or s.spell_target_reason(sp, t) != "":
		return false
	return t.boss or t.hp >= 25


## Sommeil vaut-il la peine autour de t : au moins deux ennemis endormis avec un jet moyen ?
static func _sleep_worth_it(s: GameState, sp: Dictionary, t: Creature) -> bool:
	var pool := 22   # moyenne de 5d8
	var asleep := 0
	for m in s.sleep_candidates(t.pos, int(sp["radius"])):
		if m.hp > pool:
			break
		pool -= m.hp
		asleep += 1
	return asleep >= 2


static func _dead_hero(s: GameState) -> Creature:
	for h in s.heroes():
		if h.dead:
			return h
	return null


static func _combat_action(s: GameState) -> Dictionary:
	var c := s.current_actor()
	if c == null or not c.is_hero:
		return {"type": "end_turn"}
	var t := _nearest_monster(s, c)
	var hurt := _most_wounded(s)
	# 0. Relever un allié mort
	var dead := _dead_hero(s)
	if dead != null and c.spells().has("retour_a_la_vie") and _can_cast(c, "retour_a_la_vie"):
		return {"type": "spell", "spell": "retour_a_la_vie", "target": dead.id, "actor": c.id}
	var revive_scroll := int(s.scrolls.get("parchemin_retour_a_la_vie", 0)) > 0 and GameData.can_use(c.cls, "parchemin_retour_a_la_vie")
	if dead != null and revive_scroll and not c.action_used:
		return {"type": "scroll", "item": "parchemin_retour_a_la_vie", "target": dead.id, "actor": c.id}
	# 0 bis. Délivrer un allié paralysé, empoisonné ou aveuglé à portée de main
	if c.spells().has("restauration_partielle") and _can_cast(c, "restauration_partielle"):
		for h in s.living_heroes():
			if GameData.dist(c.pos, h.pos) <= 1 and (h.has_cond("paralyse") or h.has_cond("aveugle") or h.has_cond("empoisonne")):
				return {"type": "spell", "spell": "restauration_partielle", "target": h.id, "actor": c.id}
	# 1. Soigner un allié en danger (soin de groupe si plusieurs sont blessés)
	if hurt != null and hurt.hp <= hurt.max_hp / 3:
		var spells := c.spells()
		spells.reverse()   # les sorts les plus puissants d'abord
		for sp_id in spells:
			var sp: Dictionary = GameData.SPELLS[sp_id]
			if not _can_cast(c, sp_id):
				continue
			if sp["kind"] == "heal" and GameData.dist(c.pos, hurt.pos) <= int(sp["range"]):
				return {"type": "spell", "spell": sp_id, "target": hurt.id, "actor": c.id}
			if sp["kind"] == "heal_all" and GameData.dist(c.pos, hurt.pos) <= int(sp["range"]):
				return {"type": "spell", "spell": sp_id, "target": -1, "actor": c.id}
		if c.cls == "paladin" and c.uses_left("lay") > 0 and not c.action_used and GameData.dist(c.pos, hurt.pos) <= 1:
			return {"type": "lay_on_hands", "target": hurt.id, "actor": c.id}
		if s.potions > 0 and not c.action_used and GameData.dist(c.pos, hurt.pos) <= 1:
			return {"type": "potion", "target": hurt.id, "actor": c.id}
	if c.cls == "guerrier" and c.second_wind_ready and not c.bonus_used and c.hp <= c.max_hp / 2:
		return {"type": "second_wind", "actor": c.id}
	if t == null:
		return {"type": "end_turn"}
	var d := GameData.dist(c.pos, t.pos)
	var visible := s.visible_tiles.has(t.pos)
	# Rage du barbare dès qu'un ennemi approche
	if c.cls == "barbare" and not c.raging and not c.bonus_used and c.uses_left("rage") > 0 and d <= 6:
		return {"type": "rage"}
	# Forme sauvage du druide quand sa réserve de sorts s'épuise
	if c.cls == "druide" and c.level >= 2 and not c.wild_shape and not c.bonus_used and c.uses_left("wild") > 0 and d <= 6 and c.slots < 2:
		return {"type": "wild_shape"}
	# Inspiration bardique pour un allié au contact d'un ennemi
	if c.cls == "barde" and not c.bonus_used and c.uses_left("inspiration") > 0:
		for h in s.conscious_heroes():
			if h != c and not h.has_cond("inspiration") and GameData.dist(c.pos, h.pos) <= 12 and s._enemy_adjacent(h):
				return {"type": "inspire", "target": h.id}
	# Maléfice de l'occultiste sur une proie coriace
	if c.spells().has("malefice") and _can_cast(c, "malefice") and visible and c.marked_id != t.id and d <= 18 and (t.boss or t.hp >= 20):
		return {"type": "spell", "spell": "malefice", "target": t.id, "actor": c.id}
	# Frappe étourdissante du moine sur une cible coriace
	if c.cls == "moine" and c.level >= 5 and not c.stun_armed and c.uses_left("ki") >= 2 and d <= 1 and (t.boss or t.hp > 20) and not t.is_incapacitated():
		return {"type": "stun"}
	# Marque du chasseur sur une proie coriace
	if c.spells().has("marque_du_chasseur") and _can_cast(c, "marque_du_chasseur") and visible and c.marked_id != t.id 			and d <= 18 and (t.boss or t.hp >= 20):
		return {"type": "spell", "spell": "marque_du_chasseur", "target": t.id, "actor": c.id}
	# Renvoi des morts-vivants
	if c.uses_left("channel") > 0 and not c.action_used and t.is_undead() and d <= 6:
		return {"type": "turn_undead"}
	# 2. Sorts offensifs (du plus puissant au plus faible, en gardant de quoi soigner)
	if not c.action_used and visible:
		var spells := c.spells()
		spells.reverse()
		for sp_id in spells:
			var sp: Dictionary = GameData.SPELLS[sp_id]
			var kind: String = sp["kind"]
			if kind in ["heal", "heal_all", "revive", "cure", "stabilize", "buff", "mark"] or not _can_cast(c, sp_id):
				continue
			# Sorts sans dégâts (Immobilisation, Toile) : seulement sur une cible coriace et sensible.
			if not sp.has("dice") and not _control_worth_it(s, sp, t):
				continue
			if kind == "sleep" and not _sleep_worth_it(s, sp, t):
				continue
			var cost := c.spell_cost(sp_id)
			if c.cls == "clerc" and cost > 0 and c.slots - cost < 3:
				continue
			# Gros sorts réservés aux cibles qui en valent la peine.
			if cost >= 3 and t.hp < 10 * cost and not t.boss:
				continue
			if kind == "area":
				if d <= int(sp["radius"]) and c.slots > cost:
					return {"type": "spell", "spell": sp_id, "target": -1, "actor": c.id}
				continue
			if d <= int(sp["range"]) and s.dungeon.line_clear(c.pos, t.pos):
				return {"type": "spell", "spell": sp_id, "target": t.id, "actor": c.id}
	# 2 bis. Baguette (projectiles magiques, toile d'araignée, boules de feu)
	var wand = c.equipment.get("baguette")
	if wand != null and not c.action_used and visible and int(wand.get("charges", 0)) > 0 and GameData.can_use(c.cls, wand["id"]):
		var wsp: Dictionary = GameData.SPELLS[GameData.ITEMS[wand["id"]]["spell"]]
		if d <= int(wsp["range"]) and s.dungeon.line_clear(c.pos, t.pos) and (wsp.has("dice") or _control_worth_it(s, wsp, t)):
			return {"type": "wand", "target": t.id, "actor": c.id}
	# 3. Attaque avec une arme (témérité du barbare en forme, châtiment du paladin sur une cible coriace)
	if (not c.action_used or c.attacks_left > 0) and not s.best_attack(c, t).is_empty():
		if d <= 1 and c.cls == "barbare" and c.level >= 2 and not c.reckless and c.hp > c.max_hp / 2:
			return {"type": "reckless"}
		if d <= 1 and c.cls == "paladin" and c.level >= 2 and not c.smite_armed and c.slots >= 1 and (t.boss or t.hp > 15):
			return {"type": "smite"}
		return {"type": "attack", "target": t.id}
	# Arts martiaux du moine : frappe(s) à mains nues en action bonus après avoir attaqué
	if c.cls == "moine" and c.struck and not c.bonus_used and d <= 1:
		return {"type": "martial", "target": t.id, "flurry": c.level >= 2 and c.uses_left("ki") >= 1}
	# Fougue : une seconde action quand l'ennemi est au contact
	if c.uses_left("surge") > 0 and c.action_used and c.attacks_left == 0 and d <= 1 and (t.boss or t.hp > 20):
		return {"type": "surge"}
	# 4. Se rapprocher
	if c.moves_left > 0 and d > 1:
		var path := s.find_path(c.pos, t.pos, false, false, c.team)
		if path.size() > 1:
			return {"type": "move", "dir": path[0] - c.pos}
	return {"type": "end_turn"}


static func _explore_action(s: GameState) -> Dictionary:
	var lead := s.leader()
	if lead == null:
		return {}
	# Événement à choix : la première option possible.
	if not s.pending_event.is_empty():
		for o in s.event_options(s.pending_event):
			if o["enabled"]:
				return {"type": "event", "choice": o["id"]}
	var hurt := _most_wounded(s)
	var dead := _dead_hero(s)
	if dead != null:
		for h in s.living_heroes():
			if h.spells().has("retour_a_la_vie") and h.slots >= 3:
				return {"type": "spell", "spell": "retour_a_la_vie", "target": dead.id, "actor": h.id}
	if hurt != null and float(hurt.hp) / hurt.max_hp < 0.5:
		if not s.rested_this_floor:
			return {"type": "rest"}
		if s.potions > 1 and GameData.dist(lead.pos, hurt.pos) <= 1:
			return {"type": "potion", "target": hurt.id, "actor": lead.id}
	# Seigneur vaincu, objectif encore à finir : le joueur automatique rentre (pas de traque).
	if s.can_return_home():
		return {"type": "return_home"}
	if s.party_on_stairs():
		return {"type": "descend"}
	var goal: Vector2i = s.dungeon.stairs
	if goal.x < 0:
		for m in s.monsters():
			if m.boss:
				goal = m.pos
	if goal.x < 0:
		return {}
	var path := s.find_path(lead.pos, goal, true)
	if path.is_empty():
		return {}
	# Piège repéré sur le chemin : on le désamorce.
	if s.known_trap(path[0]):
		return {"type": "disarm"}
	return {"type": "move", "dir": path[0] - lead.pos}
