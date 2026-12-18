class_name GameState
extends RefCounted
## État complet et autoritaire d'une partie, sans aucune dépendance à l'affichage.
## Toute modification passe par apply_action(action) : en multijoueur, seul l'hôte
## exécutera ces actions et diffusera le résultat aux autres joueurs.

const EXPLORE := "explore"
const COMBAT := "combat"
const MAP_W := 48
const MAP_H := 32
const BASE_VISION := 7
const MAX_LOG := 300
const DIRS := [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(-1, 1), Vector2i(1, -1), Vector2i(-1, -1),
]

const C_DMG := "#ffcc66"
const C_MISS := "#9a9a9a"
const C_BAD := "#ff6b6b"
const C_GOOD := "#8ef08e"
const C_INFO := "#8fd3ff"
const C_GOLD := "#ffd75e"
const C_FIGHT := "#ff9a50"

var dice: Dice = Dice.new()
var floor_num: int = 1
var dungeon: Dungeon = null
var creatures: Array = []
var hero_ids: Array = []        # ordre du groupe ; le premier vivant est le chef
var next_id: int = 1
var mode: String = EXPLORE
var order: Array = []           # ids dans l'ordre d'initiative
var turn_index: int = 0
var round_num: int = 0
var gold: int = 0
var potions: int = 3
## Parchemins du groupe : clé d'objet (parchemin_...) -> nombre.
var scrolls: Dictionary = {}
## DD imposé par une baguette pendant qu'elle lance son sort (-1 : DD du lanceur).
var _dc_override := -1
var chests: Array = []          # {pos: Vector2i, opened: bool, secret: bool (salle secrète)}
## Pièges de l'étage : {pos, kind (GameData.TRAPS), dc (repérer et désamorcer), found, spent, searched}.
var traps: Array = []
## Compteur d'alertes (piège déclenché ou repéré, porte secrète) : l'interface arrête la marche
## automatique quand il change. Non sauvegardé.
var alerts: int = 0
## Événements à choix de l'étage (salles spéciales) : {pos, kind (GameData.EVENTS), dc, done,
## failed : options déjà ratées}.
var events: Array = []
## Événement sur lequel le chef vient de s'arrêter : l'interface propose ses choix (event_options).
## Vidé par toute autre action. Non sauvegardé.
var pending_event: Dictionary = {}
## Bénédiction de l'autel, jusqu'à la fin de l'étage : +1d4 aux jets d'attaque avec une arme et aux
## jets de sauvegarde des héros.
var blessed: bool = false
var log_lines: Array = []
var log_total: int = 0          # nombre total de lignes écrites depuis le début
var visible_tiles: Dictionary = {}
var pending_xp: int = 0
var rested_this_floor: bool = false
var game_over: bool = false
var victory: bool = false
var boss_killed: bool = false
## Trésor du seigneur déjà donné (le seigneur vaincu, l'expédition peut continuer : objectif à finir).
var boss_looted: bool = false
## Butin de l'expédition (objets trouvés), rapporté à la guilde en cas de victoire.
var loot: Array = []
## Objets uniques que la guilde possède déjà hors de l'expédition (coffre, héros restés à la
## guilde) : ils ne peuvent pas être trouvés une seconde fois.
var owned_uniques: Array = []
## Chances de trouver un objet unique : dans un coffre caché, et sur le seigneur du donjon.
const UNIQUE_CHANCE_SECRET := 0.08
const UNIQUE_CHANCE_BOSS := 0.25
## Profondeur effective : dépend de l'étage ET du niveau du groupe (le donjon s'adapte).
var depth: int = 1
## Vrai une fois le résultat de l'expédition reporté dans la guilde.
var settled: bool = false
## Difficulté de l'expédition : clé de GameData.DIFFICULTIES.
var difficulty: String = "normal"
## Thème du donjon (GameData.THEMES), tiré au sort au début de l'expédition.
var theme: String = "donjon"
## Contrat de la guilde accepté pour cette expédition ({} : expédition libre). Voir Contracts.
var contract: Dictionary = {}
## Héros amenés par les autres joueurs d'une partie en réseau (uid négatif dans l'expédition) :
## uid -> {"name": nom du joueur, "uid": uid du héros dans sa propre guilde}. Ils ne rentrent pas
## dans la guilde de l'hôte : chacun revient dans celle de son joueur.
var guests: Dictionary = {}
## Nombre d'étages de l'expédition (le dernier abrite le seigneur) : GameData.FLOORS, ou celui
## du chapitre de campagne.
var floors: int = GameData.FLOORS
## Statistiques de l'expédition, cumulées par la guilde au retour (voir Achievements) : kills,
## bosses, dragons, downs (héros tombés à 0 PV), rests.
var stats: Dictionary = {}
## Bruitages déclenchés depuis le dernier passage de la session (non sauvegardé ; la session les joue puis vide la liste).
var sounds: Array = []
## Effets visuels depuis le dernier passage de la session (non sauvegardés) :
## {t: "hit" | "heal" | "miss" | "path", id, pos, amount, crit, hero, cells}.
var fx: Array = []


# ---------------------------------------------------------------- mise en place

func setup_new_game(heroes: Array, seed_value: int = 0, start_potions: int = 3, diff: String = "normal", theme_id: String = "", contract_data: Dictionary = {}) -> void:
	dice = Dice.new(seed_value)
	difficulty = diff if GameData.DIFFICULTIES.has(diff) else "normal"
	contract = contract_data.duplicate(true)
	stats = {"kills": 0, "bosses": 0, "dragons": 0, "downs": 0, "rests": 0}
	if not contract.is_empty():
		for k in ["kills", "rescued", "relic", "broken"]:
			contract[k] = 0 if k == "kills" else false
		if theme_id == "" and str(contract.get("theme", "")) != "":
			theme_id = contract["theme"]
	floors = clampi(int(contract.get("floors", GameData.FLOORS)), 1, GameData.MAX_DEPTH)
	theme = theme_id if GameData.THEMES.has(theme_id) else GameData.THEME_ORDER[dice.rng.randi_range(0, GameData.THEME_ORDER.size() - 1)]
	creatures.clear()
	hero_ids.clear()
	next_id = 1
	for h in heroes:
		h.id = next_id
		next_id += 1
		creatures.append(h)
		hero_ids.append(h.id)
	floor_num = 1
	gold = 0
	potions = start_potions
	loot.clear()
	settled = false
	game_over = false
	victory = false
	boss_killed = false
	boss_looted = false
	if contract.has("campaign"):
		var cp := Campaign.data(str(contract["campaign"]))
		say("[color=%s][b]%s — %s[/b][/color]" % [C_GOLD, Lang.t(cp["name"]), Contracts.title(contract)])
		say(str(Lang.t(Campaign.chapter(int(contract["chapter"]), str(contract["campaign"])).get("intro", ""))))
		if contract.get("scout", false):
			say(Lang.t("Maëlle vous guide : l'escalier de chaque étage est repéré sur la carte dès votre arrivée."))
		if int(contract.get("potions", 0)) > 0:
			potions += int(contract["potions"])
			say(Lang.f("La guilde vous confie %d potions de soins pour l'assaut.", [int(contract["potions"])]))
		if contract.get("boss_weak", false):
			say(Lang.t("La Lanterne d'aube brille à votre côté : sa lumière tiendra la nuit en respect."))
	say(Lang.f("[b]%s[/b] Trouvez l'escalier (>) de chaque étage et terrassez le seigneur du donjon au niveau %d.", [Lang.t(GameData.THEMES[theme]["intro"]), floors]))
	if not contract.is_empty():
		say(Lang.f("[color=%s][b]%s (%s)[/b] : %s Prime : %d po.[/color]", [C_GOLD, Lang.t("Objectif") if contract.has("campaign") else Lang.t("Contrat"),
			Contracts.title(contract), Contracts.goal(contract), int(contract.get("prime", 0))]))
	build_floor()


# ---------------------------------------------------------------- contrat

func _stat(key: String, n: int = 1) -> void:
	stats[key] = int(stats.get(key, 0)) + n


## Le contrat de ce type porte-t-il sur l'étage où se trouve le groupe ?
func contract_here(kind: String) -> bool:
	return contract.get("kind", "") == kind and int(contract.get("floor", 0)) == floor_num


## Objectif du contrat rempli (le groupe doit encore revenir victorieux pour la prime).
func contract_done() -> bool:
	if contract.is_empty() or contract.get("broken", false):
		return false
	match contract["kind"]:
		"purge":
			return boss_killed and not heroes().any(func(h): return h.dead)
		"chasse":
			return int(contract["kills"]) >= int(contract["count"])
		"sauvetage":
			return contract["rescued"]
		"relique":
			return contract["relic"]
		"marche", "seigneur":
			return boss_killed
	return false


## Avancement du contrat, en une ligne (en-tête de l'écran de jeu).
func contract_progress() -> String:
	if contract.is_empty():
		return ""
	var t := Lang.f("Contrat %s : ", [Lang.t(Contracts.KINDS[contract["kind"]]["name"]).to_lower()])
	if contract.has("campaign"):
		t = Lang.f("Chapitre %d : ", [(int(contract["chapter"]) + 1)])
	if contract.get("broken", false):
		return t + (Lang.t("manqué, à retenter") if contract.has("campaign") else Lang.t("rompu"))
	match contract["kind"]:
		"purge":
			var dead: Array = heroes().filter(func(h): return h.dead).map(func(h): return h.name)
			return t + (Lang.t("aucun héros mort") if dead.is_empty() else Lang.f("%s mort, à ramener à la vie", [", ".join(dead)]))
		"chasse":
			return t + "%d / %d %s" % [mini(int(contract["kills"]), int(contract["count"])), int(contract["count"]), Lang.t(Contracts.HUNTS[contract["family"]]["label"])]
		"sauvetage":
			return t + (Lang.t("prisonnier libéré") if contract["rescued"] else Lang.f("prisonnier à libérer à l'étage %d", [int(contract["floor"])]))
		"relique":
			return t + (Lang.t("relique trouvée") if contract["relic"] else Lang.f("relique cachée à l'étage %d", [int(contract["floor"])]))
		"marche":
			return t + Lang.t("aucun repos")
		"seigneur":
			return t + (Lang.t("seigneur vaincu") if boss_killed else Lang.f("vaincre %s", [str(contract.get("boss_title", Lang.t("le seigneur du donjon")))]))
	return t


func _break_contract(reason: String) -> void:
	if contract.is_empty() or contract.get("broken", false) or contract_done():
		return
	contract["broken"] = true
	if contract.has("campaign"):
		say(Lang.f("[color=%s][b]Chapitre manqué[/b] : %s Il faudra le retenter.[/color]", [C_BAD, reason]))
		return
	say(Lang.f("[color=%s][b]Contrat rompu[/b] : %s Pas de prime pour cette expédition.[/color]", [C_BAD, reason]))


## Seigneur vaincu mais objectif du contrat encore faisable (chasse incomplète, héros mort à
## ramener à la vie pour une purge) : l'expédition continue au lieu de se terminer.
func objective_pending() -> bool:
	return boss_killed and not victory and not contract.is_empty() and not contract.get("broken", false) and not contract_done()


## Ce qu'il reste à faire pour remplir l'objectif (message après la mort du seigneur).
func objective_hint() -> String:
	match contract.get("kind", ""):
		"chasse":
			return Lang.f("il reste %d %s à abattre.", [int(contract["count"]) - int(contract["kills"]), Lang.t(Contracts.HUNTS[contract["family"]]["label"])])
		"purge":
			var dead: Array = heroes().filter(func(h): return h.dead).map(func(h): return h.name)
			return Lang.f("ramenez %s à la vie avant de rentrer.", [", ".join(dead)])
	return contract_progress() + "."


## Le seigneur est vaincu et l'expédition n'est pas finie : le groupe peut rentrer à la guilde.
func can_return_home() -> bool:
	return boss_killed and not victory and not game_over and mode == EXPLORE


## Fin victorieuse : le groupe rentre avec son or et son butin (objectif rempli ou non).
func _win() -> void:
	victory = true
	if contract.is_empty() or contract_done():
		sfx("victoire")
		say(Lang.f("[color=%s][b]Le seigneur du donjon est vaincu ! Victoire ![/b] Vous repartez avec %d pièces d'or et %d objet(s).[/color]", [C_GOLD, gold, loot.size()]))
	else:
		say(Lang.f("[color=%s][b]Le groupe rentre à la guilde, objectif manqué.[/b] Vous repartez avec %d pièces d'or et %d objet(s).[/color]", [C_BAD, gold, loot.size()]))


## Avertissement avant une action qui ferait manquer l'objectif (descendre sans le prisonnier ou
## la relique de l'étage, dresser le camp pendant une marche forcée) ; "" si rien à craindre.
func objective_warning(action_type: String) -> String:
	if contract.is_empty() or contract.get("broken", false) or contract_done() or mode != EXPLORE:
		return ""
	var what := ""
	if action_type == "descend" and party_on_stairs():
		if contract_here("sauvetage") and not contract["rescued"]:
			what = Lang.t("Le prisonnier est toujours retenu à cet étage.")
		elif contract_here("relique") and not contract["relic"]:
			what = Lang.t("La relique est toujours cachée à cet étage.")
	elif action_type == "rest" and contract.get("kind", "") == "marche" and not rested_this_floor:
		what = Lang.t("La marche forcée interdit de dresser le camp.")
	if what == "":
		return ""
	return what + " " + (Lang.t("Le chapitre sera manqué.") if contract.has("campaign") else Lang.t("Le contrat sera rompu."))


func _contract_fulfilled(text: String) -> void:
	sfx("niveau")
	say(Lang.f("[color=%s][b]Objectif du contrat rempli[/b] : %s Il reste à revenir victorieux pour toucher la prime.[/color]", [C_GOLD, text]))


func build_floor() -> void:
	creatures = creatures.filter(func(c): return c.is_hero)
	dungeon = Dungeon.new()
	dungeon.generate(dice.rng, MAP_W, MAP_H, floor_num >= floors, theme)
	chests.clear()
	mode = EXPLORE
	order.clear()
	turn_index = 0
	rested_this_floor = false
	blessed = false
	pending_event = {}
	pending_xp = 0
	visible_tiles.clear()
	var party := living_heroes()
	depth = clampi(maxi(maxi(floor_num, party_level(party)), Campaign.min_depth_at(contract, floor_num, floors)), 1, GameData.MAX_DEPTH)
	var cells := _cells_near(dungeon.start, party.size())
	for i in party.size():
		party[i].pos = cells[i]
		_reset_turn(party[i])
	_populate()
	_place_events()
	_place_hidden()
	if contract.get("scout", false) and dungeon.stairs.x >= 0:
		for y in range(dungeon.stairs.y - 1, dungeon.stairs.y + 2):
			for x in range(dungeon.stairs.x - 1, dungeon.stairs.x + 2):
				if dungeon.in_bounds(Vector2i(x, y)):
					dungeon.set_explored(Vector2i(x, y))
	if floor_num >= floors:
		say(Lang.f("[color=%s][b]Étage %d[/b] — Un grondement résonne : %s vous attend quelque part ici.[/color]", [C_FIGHT, floor_num, str(contract.get("boss_title", Lang.t("le seigneur du donjon")))]))
	else:
		say(Lang.f("[color=%s][b]Étage %d[/b][/color] — %s", [C_INFO, floor_num, Lang.t(GameData.THEMES[theme]["floor"])]))
	update_visibility()
	check_threats()


## Niveau de référence du groupe pour la profondeur : le plus faible (facile), la moyenne arrondie
## (normal) ou le plus fort (difficile).
func party_level(party: Array) -> int:
	if party.is_empty():
		return 1
	var levels: Array = party.map(func(h): return h.level)
	match diff_rule("depth"):
		"min":
			return levels.min()
		"max":
			return levels.max()
	var total := 0
	for l in levels:
		total += l
	return roundi(float(total) / levels.size())


func diff_rule(key: String):
	return GameData.DIFFICULTIES.get(difficulty, GameData.DIFFICULTIES["normal"])[key]


func _cells_near(center: Vector2i, n: int) -> Array:
	var out: Array = []
	var seen := {center: true}
	var queue: Array = [center]
	var head := 0
	while head < queue.size() and out.size() < n:
		var cur: Vector2i = queue[head]
		head += 1
		if dungeon.get_tile(cur) == Dungeon.FLOOR:
			out.append(cur)
		for d in DIRS:
			var nx: Vector2i = cur + d
			if dungeon.is_floor(nx) and not seen.has(nx):
				seen[nx] = true
				queue.append(nx)
	while out.size() < n:
		out.append(center)
	return out


func _shuffle(arr: Array) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j := dice.rng.randi_range(0, i)
		var tmp = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


func _populate() -> void:
	var party := maxi(1, living_heroes().size())
	var budget: int = int(GameData.ENCOUNTER_XP[depth - 1] * party * diff_rule("encounter"))
	for ri in range(1, dungeon.rooms.size()):
		var cells := dungeon.room_cells(dungeon.rooms[ri])
		_shuffle(cells)
		if ri == dungeon.boss_room:
			var kind: String = Campaign.boss_kind(contract, depth) if contract.has("boss") else GameData.DEPTH_BOSS[depth]
			var boss := _spawn(kind, cells.pop_back())
			boss.boss = true
			boss.name = Lang.t(str(contract["boss_name"])) if contract.has("boss_name") and kind == str(contract.get("boss", "")) 				else "%s, %s" % [Lang.t(boss.name), Lang.t(str(contract.get("boss_title", Lang.t("seigneur du donjon"))))]
			boss.max_hp = maxi(30, int(boss.max_hp * (0.5 + 0.25 * party)))
			# Seigneur imposé par la campagne : plus robuste face à un groupe plus fort que conseillé.
			if contract.get("boss_fixed", false) and depth > int(contract.get("min_depth", depth)):
				boss.max_hp = int(boss.max_hp * (1.0 + 0.1 * (depth - int(contract["min_depth"]))))
			boss.max_hp = maxi(30, int(boss.max_hp * float(contract.get("boss_hp", 1.0))))
			if contract.get("boss_weak", false):
				boss.traits = boss.traits.filter(func(t): return t != "regen" and t != "frightful")
			boss.hp = boss.max_hp
			_spawn_encounter(cells, budget / 2)
			continue
		if dice.rng.randf() < 0.5:
			_spawn_encounter(cells, budget)
		if dice.rng.randf() < 0.4 and not cells.is_empty():
			chests.append({"pos": cells.pop_back(), "opened": false})


func _spawn(kind: String, p: Vector2i) -> Creature:
	var m := Creature.make_monster(kind, dice)
	m.id = next_id
	next_id += 1
	m.pos = p
	var same := 0
	for c in creatures:
		if not c.is_hero and c.mtype == kind:
			same += 1
	if same > 0:
		m.name = "%s %d" % [m.name, same + 1]
	creatures.append(m)
	return m


## Monstres favoris du thème à cette profondeur.
func theme_monsters(at_depth: int) -> Array:
	var out: Array = []
	var fav: Dictionary = GameData.THEMES[theme]["monsters"]
	for k in fav:
		if at_depth >= int(fav[k][0]) and at_depth <= int(fav[k][1]):
			out.append(k)
	return out


func _spawn_encounter(cells: Array, budget: int) -> Array:
	# Budget en PX « ajusté » façon 5e : plus il y a de monstres, plus la rencontre coûte.
	var spawned: Array = []
	var pool: Array = GameData.DEPTH_MONSTERS[depth]
	# Groupe trop petit pour les monstres de cette profondeur : on prend ceux d'une profondeur
	# moindre qui rentrent dans le budget (un héros seul ne croise pas un géant).
	for dd in range(depth, 0, -1):
		var p: Array = GameData.DEPTH_MONSTERS[dd]
		var fits := false
		for k in p:
			if int(GameData.MONSTERS[k]["xp"]) <= budget:
				fits = true
		if fits:
			pool = p
			break
	var favored := theme_monsters(depth)
	pool = pool.duplicate()
	for k in favored:
		if not pool.has(k):
			pool.append(k)
	var total := 0
	while spawned.size() < 6 and not cells.is_empty():
		var affordable: Array = []
		for k in pool:
			var adjusted := (total + int(GameData.MONSTERS[k]["xp"])) * GameData.group_multiplier(spawned.size() + 1)
			if adjusted <= budget:
				affordable.append(k)
		if affordable.is_empty():
			if not spawned.is_empty():
				break
			var cheapest: String = pool[0]
			for k in pool:
				if GameData.MONSTERS[k]["xp"] < GameData.MONSTERS[cheapest]["xp"]:
					cheapest = k
			affordable = [cheapest]
		# Les monstres du thème sortent trois fois plus souvent.
		for k in affordable.duplicate():
			if favored.has(k):
				affordable.append_array([k, k])
		var kind: String = affordable[dice.rng.randi_range(0, affordable.size() - 1)]
		var m := _spawn(kind, cells.pop_back())
		spawned.append(m)
		total += m.xp_value
		if dice.rng.randf() < 0.2:
			break
	return spawned


# ---------------------------------------------------------------- requêtes

func _fx(e: Dictionary) -> void:
	fx.append(e)
	if fx.size() > 300:   # parties sans affichage (tests) : on ne garde que les derniers
		fx = fx.slice(-150)


func sfx(id: String) -> void:
	if not sounds.has(id):
		sounds.append(id)


func say(text: String) -> void:
	log_lines.append(text)
	log_total += 1
	if log_lines.size() > MAX_LOG:
		log_lines.pop_front()


func get_creature(id: int) -> Creature:
	for c in creatures:
		if c.id == id:
			return c
	return null


func creature_at(p: Vector2i) -> Creature:
	for c in creatures:
		if not c.dead and c.pos == p:
			return c
	return null


## Cases occupées ; pass_team : équipe dont on peut traverser les cases (alliés).
func _occupied(pass_team: int = -1) -> Dictionary:
	var occ := {}
	for c in creatures:
		if not c.dead and c.team != pass_team:
			occ[c.pos] = true
	return occ


func heroes() -> Array:
	var out: Array = []
	for id in hero_ids:
		var c := get_creature(id)
		if c != null:
			out.append(c)
	return out


func living_heroes() -> Array:
	return heroes().filter(func(c): return not c.dead)


func conscious_heroes() -> Array:
	return heroes().filter(func(c): return c.is_conscious())


func monsters() -> Array:
	return creatures.filter(func(c): return not c.is_hero and not c.dead)


func leader() -> Creature:
	for h in heroes():
		if h.is_conscious():
			return h
	for h in heroes():
		if not h.dead:
			return h
	return null


func current_actor() -> Creature:
	if mode == COMBAT and turn_index < order.size():
		return get_creature(order[turn_index])
	return leader()


func party_on_stairs() -> bool:
	for h in living_heroes():
		if dungeon.get_tile(h.pos) == Dungeon.STAIRS:
			return true
	return false


func is_ai_turn() -> bool:
	if game_over or victory or mode != COMBAT:
		return false
	var c := current_actor()
	return c != null and not c.is_hero


## Déplacement d'une case possible ? (pas de passage en diagonale entre deux murs)
func can_step(from: Vector2i, dir: Vector2i) -> bool:
	var to := from + dir
	if not dungeon.is_floor(to):
		return false
	if dir.x != 0 and dir.y != 0:
		if not dungeon.is_floor(Vector2i(from.x + dir.x, from.y)) or not dungeon.is_floor(Vector2i(from.x, from.y + dir.y)):
			return false
	return true


## Chemin le plus court (liste de cases, sans la case de départ). Vide si impossible.
## pass_team : on peut traverser (en échangeant de place) les créatures de cette équipe.
func find_path(from: Vector2i, to: Vector2i, ignore_creatures: bool = false, known_only: bool = false, pass_team: int = -1) -> Array:
	if from == to:
		return []
	var occ := {} if ignore_creatures else _occupied(pass_team)
	var prev := {from: from}
	var queue: Array = [from]
	var head := 0
	var found := false
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		if cur == to:
			found = true
			break
		for d in DIRS:
			if not can_step(cur, d):
				continue
			var nx: Vector2i = cur + d
			if prev.has(nx):
				continue
			if nx != to and occ.has(nx):
				continue
			if known_only and not dungeon.is_explored(nx):
				continue
			# Les chemins des héros contournent les pièges repérés.
			if known_only and nx != to and known_trap(nx):
				continue
			prev[nx] = cur
			queue.append(nx)
	if not found:
		return []
	var path: Array = []
	var p: Vector2i = to
	while p != from:
		path.push_front(p)
		p = prev[p]
	return path


## Cases atteignables avec le déplacement restant (pour l'affichage en combat).
func reachable(c: Creature) -> Dictionary:
	var out := {}
	if c == null or c.moves_left <= 0:
		return out
	var occ := _occupied(c.team)
	var dist := {c.pos: 0}
	var queue: Array = [c.pos]
	var head := 0
	while head < queue.size():
		var cur: Vector2i = queue[head]
		head += 1
		var dc: int = dist[cur]
		if dc >= c.moves_left:
			continue
		for d in DIRS:
			if not can_step(cur, d):
				continue
			var nx: Vector2i = cur + d
			if dist.has(nx) or occ.has(nx) or (c.is_hero and known_trap(nx)):
				continue
			dist[nx] = dc + 1
			out[nx] = true
			queue.append(nx)
	return out


func best_attack(c: Creature, t: Creature) -> Dictionary:
	var d := GameData.dist(c.pos, t.pos)
	var best := {}
	for a in c.attacks():
		if a["range"] == 1:
			if d <= 1:
				return a
		elif d <= a["range"] and dungeon.line_clear(c.pos, t.pos) and best.is_empty():
			best = a
	return best


## Chemin le plus court, dans la limite du déplacement restant, vers une case au contact de t d'où
## c peut frapper avec une arme de corps à corps. Les alliés se traversent en échangeant de place
## (un allié inconscient dans un couloir étroit ne bloque donc pas). Vide si c est déjà au contact,
## n'a pas d'arme de contact ou ne peut pas atteindre t ce tour-ci.
func approach_path(c: Creature, t: Creature) -> Array:
	if _melee_attack(c).is_empty() or GameData.dist(c.pos, t.pos) <= 1:
		return []
	var best: Array = []
	for d in DIRS:
		var p: Vector2i = t.pos + d
		if not dungeon.is_floor(p) or known_trap(p):
			continue
		var o := creature_at(p)
		if o != null and o.team != c.team:
			continue
		var path := find_path(c.pos, p, false, true, c.team)
		if path.is_empty() or path.size() > c.moves_left:
			continue
		if best.is_empty() or path.size() < best.size():
			best = path
	return best


func _melee_attack(c: Creature) -> Dictionary:
	for a in c.attacks():
		if a["range"] == 1:
			return a
	return {}


func _ranged_attack(c: Creature) -> Dictionary:
	for a in c.attacks():
		if a["range"] > 1:
			return a
	return {}


func _enemy_adjacent(c: Creature) -> bool:
	for o in creatures:
		if o.team != c.team and o.is_conscious() and GameData.dist(o.pos, c.pos) <= 1:
			return true
	return false


func _ally_adjacent(target: Creature, attacker: Creature) -> bool:
	for o in creatures:
		if o != attacker and o.team == attacker.team and o.is_conscious() and GameData.dist(o.pos, target.pos) <= 1:
			return true
	return false


# ---------------------------------------------------------------- visibilité

func update_visibility() -> void:
	_compute_visibility()
	# Une porte secrète repérée ouvre la vue sur ce qu'il y a derrière.
	if _spot_hidden():
		_compute_visibility()


func _compute_visibility() -> void:
	visible_tiles.clear()
	for h in living_heroes():
		for p in dungeon.fov(h.pos, BASE_VISION + h.vision):
			visible_tiles[p] = true
	for p in visible_tiles:
		dungeon.set_explored(p)


# ---------------------------------------------------------------- pièges et portes secrètes

## Pièges et salle secrète de l'étage. Les pièges sont loin du départ, jamais deux côte à côte,
## un sur deux dans un couloir ; la salle secrète cache un coffre plus riche.
func _place_hidden() -> void:
	traps.clear()
	for sd in dungeon.secrets:
		sd["dc"] = _hidden_dc()
	for r in dungeon.secret_rooms:
		chests.append({"pos": dungeon._center(r), "opened": false, "secret": true})
	if contract_here("relique"):
		_place_relic()
	var kinds: Array = GameData.TRAPS.keys().filter(func(k): return depth >= int(GameData.TRAPS[k]["min_depth"]))
	var dist := dungeon.bfs_distances(dungeon.start)
	var occ := _occupied()
	var chest_cells := {}
	for ch in chests:
		chest_cells[ch["pos"]] = true
	for ev in events:
		chest_cells[ev["pos"]] = true
	var corridor: Array = []
	var room: Array = []
	for p in dist:
		if dist[p] < 6 or dungeon.get_tile(p) != Dungeon.FLOOR or occ.has(p) or chest_cells.has(p):
			continue
		if dungeon.rooms.any(func(r): return r.has_point(p)):
			room.append(p)
		else:
			corridor.append(p)
	_shuffle(corridor)
	_shuffle(room)
	var n := dice.rng.randi_range(3, 5)
	var tries := 0
	while traps.size() < n and tries < 40:
		tries += 1
		var pool := corridor if (tries % 2 == 1 and not corridor.is_empty()) or room.is_empty() else room
		if pool.is_empty():
			break
		var p: Vector2i = pool.pop_back()
		if traps.any(func(t): return GameData.dist(t["pos"], p) <= 2):
			continue
		traps.append({"pos": p, "kind": kinds[dice.rng.randi_range(0, kinds.size() - 1)], "dc": _hidden_dc(),
			"found": false, "spent": false, "searched": false})


## Relique du contrat : dans le coffre de la salle secrète, sinon dans un coffre de la salle la
## plus éloignée du départ (hors salle du seigneur).
func _place_relic() -> void:
	for ch in chests:
		if ch.get("secret", false):
			ch["relic"] = true
			return
	var dist := dungeon.bfs_distances(dungeon.start)
	var occ := _occupied()
	var best := Vector2i(-1, -1)
	for ri in range(1, dungeon.rooms.size()):
		if ri == dungeon.boss_room:
			continue
		for p in dungeon.room_cells(dungeon.rooms[ri]):
			if dungeon.get_tile(p) != Dungeon.FLOOR or occ.has(p) or not dist.has(p) or chests.any(func(c): return c["pos"] == p):
				continue
			if best.x < 0 or int(dist[p]) > int(dist[best]):
				best = p
	if best.x >= 0:
		chests.append({"pos": best, "opened": false, "relic": true})


## DD pour repérer un piège ou une porte secrète (et désamorcer le piège) : 12 à 15, +2 par palier.
func _hidden_dc() -> int:
	return dice.rng.randi_range(12, 15) + 2 * GameData.trap_tier(depth)


## Bonus de Sagesse (Perception) d'un héros.
func perception(h: Creature) -> int:
	var b := h.mod("wis")
	if h.cls in GameData.PERCEPTION_PROF or h.race in GameData.PERCEPTION_PROF:
		b += h.prof()
	else:
		b += jack(h)
	return b


## Touche-à-tout (barde 2+) : la moitié du bonus de maîtrise aux tests qu'il ne maîtrise pas.
func jack(h: Creature) -> int:
	return h.prof() / 2 if h.is_hero and h.cls == "barde" and h.level >= 2 else 0


## Bonus pour désamorcer un piège : Dextérité, plus l'expertise du roublard aux outils de voleur.
func disarm_bonus(h: Creature) -> int:
	return h.mod("dex") + (2 * h.prof() if h.cls == "roublard" else jack(h))


func trap_at(p: Vector2i) -> Variant:
	for t in traps:
		if t["pos"] == p:
			return t
	return null


## Piège repéré et encore armé à cette case : les héros refusent d'y marcher.
func known_trap(p: Vector2i) -> bool:
	var t = trap_at(p)
	return t != null and t["found"] and not t["spent"]


## Perception passive : un héros repère un piège visible à 3 cases ou une porte secrète à 2 cases
## si 10 + son bonus de Perception atteint le DD. Retourne vrai si une porte s'est ouverte.
func _spot_hidden() -> bool:
	for t in traps:
		if t["found"] or t["spent"] or not visible_tiles.has(t["pos"]):
			continue
		var h := _spotter(t["pos"], 3, int(t["dc"]))
		if h != null:
			_reveal_trap(t, Lang.f("%s repère un piège", [h.name]))
	var opened := false
	for sd in dungeon.secrets:
		if sd["found"]:
			continue
		var h := _spotter(sd["pos"], 2, int(sd["dc"]))
		if h != null:
			_reveal_secret(sd, Lang.f("%s remarque", [h.name]))
			opened = true
	return opened


## Héros conscient assez proche (et en vue) dont la Perception passive atteint le DD.
func _spotter(p: Vector2i, radius: int, dc: int) -> Creature:
	for h in conscious_heroes():
		if GameData.dist(h.pos, p) <= radius and dungeon.line_clear(h.pos, p) and 10 + perception(h) >= dc:
			return h
	return null


func _reveal_trap(t: Dictionary, who: String) -> void:
	t["found"] = true
	alerts += 1
	sfx("clic")
	say(Lang.f("[color=%s]%s : %s ![/color] Contournez-le, ou désamorcez-le [b][N][/b].", [C_INFO, who, Lang.t(GameData.TRAPS[t["kind"]]["name"]).to_lower()]))


func _reveal_secret(sd: Dictionary, who: String) -> void:
	dungeon.reveal_secret(sd)
	alerts += 1
	sfx("clic")
	say(Lang.f("[color=%s]%s une porte secrète dans le mur ![/color]", [C_INFO, who]))


## Chance qu'une nouvelle fouille d'un endroit déjà fouillé attire des monstres errants.
const SEARCH_AGAIN_AMBUSH := 0.25

## Fouiller (hors combat) : chaque héros conscient fait un jet de Sagesse (Perception) pour chaque
## piège ou porte secrète à 5 cases et en vue. On peut refouiller après un échec (sinon une salle
## secrète, et la relique d'un contrat, deviendraient introuvables), mais ces recherches insistantes
## font du bruit : une chance sur quatre d'attirer des monstres errants.
func _act_search() -> bool:
	if mode != EXPLORE:
		say(Lang.t("Pas le temps de fouiller en plein combat !"))
		return false
	var hs := conscious_heroes()
	if hs.is_empty():
		return false
	say(Lang.t("Le groupe fouille les environs..."))
	var found := 0
	var opened := false
	var again := false
	for t in traps:
		if t["found"] or t["spent"]:
			continue
		var r := _search_roll(hs, t["pos"], int(t["dc"]))
		if not r["in_range"]:
			continue
		again = again or t["searched"]
		t["searched"] = true
		if r["hero"] != null:
			found += 1
			_reveal_trap(t, Lang.f("%s découvre un piège", [r["hero"].name]))
	for sd in dungeon.secrets:
		if sd["found"]:
			continue
		var r := _search_roll(hs, sd["pos"], int(sd["dc"]))
		if not r["in_range"]:
			continue
		again = again or sd["searched"]
		sd["searched"] = true
		if r["hero"] != null:
			found += 1
			opened = true
			_reveal_secret(sd, Lang.f("%s découvre", [r["hero"].name]))
	if found == 0:
		say(Lang.t("Rien de suspect."))
	if opened:
		_compute_visibility()
		check_threats()
	if again and mode == EXPLORE and dice.rng.randf() < SEARCH_AGAIN_AMBUSH:
		_ambush(Lang.f("[color=%s]Vos recherches insistantes font du bruit... Des monstres errants surgissent ![/color]", [C_FIGHT]))
	return true


## Jets de Perception des héros à portée d'une cachette : {in_range: un héros au moins à 5 cases et
## en vue, hero: celui qui l'a trouvée (null si tous ont raté)}.
func _search_roll(hs: Array, p: Vector2i, dc: int) -> Dictionary:
	var in_range := false
	for h in hs:
		if GameData.dist(h.pos, p) > 5 or not dungeon.line_clear(h.pos, p):
			continue
		in_range = true
		if int(_d20(h, false, false)["nat"]) + perception(h) + _assist(h) >= dc:
			return {"in_range": true, "hero": h}
	return {"in_range": in_range, "hero": null}


## Désamorcer (hors combat) le piège repéré le plus proche du chef, au contact d'un héros : le plus
## habile du groupe s'en charge (jet de Dextérité contre le DD du piège). Raté de 5 ou plus : le piège
## se déclenche sur lui.
func _act_disarm() -> bool:
	if mode != EXPLORE:
		say(Lang.t("Impossible de désamorcer un piège en plein combat."))
		return false
	var lead := leader()
	var hs := conscious_heroes()
	if lead == null or hs.is_empty():
		return false
	var trap = null
	for t in traps:
		if not t["found"] or t["spent"] or not hs.any(func(h): return GameData.dist(h.pos, t["pos"]) <= 1):
			continue
		if trap == null or GameData.dist(lead.pos, t["pos"]) < GameData.dist(lead.pos, trap["pos"]):
			trap = t
	if trap == null:
		say(Lang.t("Aucun piège repéré au contact du groupe."))
		return false
	var best: Creature = hs[0]
	for h in hs:
		if disarm_bonus(h) > disarm_bonus(best):
			best = h
	var tname: String = Lang.t(GameData.TRAPS[trap["kind"]]["name"]).to_lower()
	var r := _d20(best, false, false)
	var help := _assist(best)
	var total: int = int(r["nat"]) + disarm_bonus(best) + help
	var dc: int = trap["dc"]
	if help > 0:
		say(Lang.f("%s bénéficie de l'assistance : +%d.", [best.name, help]))
	if total >= dc:
		trap["spent"] = true
		trap["disarmed"] = true
		sfx("equiper")
		var xp := 10 * depth
		say(Lang.f("[color=%s]%s désamorce le piège (%s) : %d contre DD %d. Chaque héros gagne %d PX.[/color]", [C_GOOD, best.name, tname, total, dc, xp]))
		for h in living_heroes():
			gain_xp(h, xp)
	elif total <= dc - 5:
		say(Lang.f("[color=%s]%s rate son coup (%d contre DD %d) et déclenche le piège ![/color]", [C_BAD, best.name, total, dc]))
		_spring_trap(trap, best)
	else:
		say(Lang.f("%s n'arrive pas à désamorcer le piège (%s) : %d contre DD %d. Vous pouvez réessayer.", [best.name, tname, total, dc]))
	return true


## Un héros marche sur un piège armé.
func _check_trap(c: Creature) -> void:
	var t = trap_at(c.pos)
	if t != null and not t["spent"] and c.is_hero and not c.dead:
		_spring_trap(t, c)


## Déclenche un piège : jet d'attaque ou JS, dégâts selon la profondeur. Hors combat, un héros tombé
## est relevé par ses compagnons avec 1 PV (s'il en reste un debout).
func _spring_trap(t: Dictionary, victim: Creature) -> void:
	var td: Dictionary = GameData.TRAPS[t["kind"]]
	t["spent"] = true
	t["found"] = true
	alerts += 1
	sfx({"fosse": "touche", "flechettes": "fleche"}.get(t["kind"], "explosion"))
	say(Lang.f("[color=%s][b]Piège ![/b] %s : %s (%s).[/color]", [C_BAD, victim.name, td["spring"], Lang.t(td["name"]).to_lower()]))
	var tier := GameData.trap_tier(depth)
	var dc := 11 + tier
	var targets: Array = [victim]
	if td.get("area", false):
		var cells: Array = []
		for dy in range(-1, 2):
			for dx in range(-1, 2):
				var q: Vector2i = t["pos"] + Vector2i(dx, dy)
				if dungeon.is_floor(q):
					cells.append(q)
		_fx({"t": "cone", "id": victim.id, "cells": cells})
		for h in heroes():
			if h != victim and not h.dead and GameData.dist(h.pos, t["pos"]) <= 1:
				targets.append(h)
	for h in targets:
		if h.dead:
			continue
		if td.get("attack", false):
			var roll := dice.d(20)
			var atk := roll + 4 + tier
			if roll != 20 and (roll == 1 or atk < h.ac()):
				say(Lang.f("  Les fléchettes manquent %s (%d contre CA %d).", [h.name, atk, h.ac()]))
				_fx({"t": "miss", "id": h.id, "pos": h.pos})
				continue
		var dmg: int = int(dice.roll(GameData.trap_dice(depth))["total"])
		var sv := saving_throw(h, td["save"], dc)
		var evasion: bool = h.cls == "moine" and h.level >= 7 and td["save"] == "dex"
		if evasion and sv["ok"]:
			say(Lang.f("  %s : %s contre DD %d — esquive tout (dérobade) !", [h.name, sv["text"], dc]))
			continue
		if evasion:
			dmg = maxi(1, dmg / 2)
		elif sv["ok"]:
			if td.get("avoid", false):
				say(Lang.f("  %s : %s contre DD %d — se rattrape de justesse !", [h.name, sv["text"], dc]))
				continue
			dmg = maxi(1, dmg / 2)
		say(Lang.f("  [color=%s]%s : %s contre DD %d — %d dégâts %s.[/color]", [C_BAD, h.name, sv["text"], dc, dmg, td["dmg"]]))
		_damage(h, dmg)
	_rally_after_hazard()


## Hors combat, après un danger (piège, eau croupie, grimoire) : les héros tombés sont relevés avec
## 1 PV par leurs compagnons ; si plus personne n'est debout, la partie est perdue.
func _rally_after_hazard() -> void:
	if mode != EXPLORE:
		return
	if conscious_heroes().is_empty():
		if not game_over:
			say(Lang.f("[color=%s]Personne n'est plus debout pour secourir les blessés...[/color]", [C_BAD]))
			_set_game_over()
		return
	for h in living_heroes():
		if h.hp <= 0:
			h.hp = 1
			h.stable = false
			h.death_successes = 0
			h.death_failures = 0
			say(Lang.f("%s est relevé par ses compagnons avec 1 PV.", [h.name]))


# ---------------------------------------------------------------- événements à choix

## Jets de caractéristique des événements : caractéristique et classes qui ajoutent leur maîtrise.
const EVENT_CHECKS := {
	"prier": ["wis", ["clerc", "paladin", "druide"]],
	"briser": ["str", ["guerrier", "barbare", "paladin", "moine"]],
	"dechiffrer": ["int", ["magicien", "occultiste"]],
}


## Une ou deux salles spéciales par étage, de préférence dans une salle sans monstres, jamais dans
## la salle de départ ni dans celle du boss.
func _place_events() -> void:
	events.clear()
	var kinds: Array = GameData.EVENT_ORDER.duplicate()
	_shuffle(kinds)
	if contract_here("sauvetage"):
		kinds.erase("prisonnier")
		kinds.push_front("prisonnier")
	var n := 1 + (1 if dice.rng.randf() < 0.5 else 0)
	var occ := _occupied()
	var taken := {}
	for ch in chests:
		taken[ch["pos"]] = true
	var cand: Array = []
	for ri in range(1, dungeon.rooms.size()):
		if ri != dungeon.boss_room:
			cand.append(ri)
	_shuffle(cand)
	var calm: Array = cand.filter(func(ri): return not monsters().any(func(m): return dungeon.rooms[ri].has_point(m.pos)))
	var busy: Array = cand.filter(func(ri): return not calm.has(ri))
	for ri in calm + busy:
		if events.size() >= n:
			break
		var center := dungeon._center(dungeon.rooms[ri])
		var cells: Array = dungeon.room_cells(dungeon.rooms[ri]).filter(func(p): return dungeon.get_tile(p) == Dungeon.FLOOR and not occ.has(p) and not taken.has(p))
		if cells.is_empty():
			continue
		var best: Vector2i = cells[0]
		for p in cells:
			if GameData.dist(p, center) < GameData.dist(best, center):
				best = p
		events.append({"pos": best, "kind": kinds[events.size()], "dc": _hidden_dc(), "done": false, "failed": []})


func event_at(p: Vector2i) -> Variant:
	for ev in events:
		if ev["pos"] == p:
			return ev
	return null


## Le chef s'arrête sur un événement pas encore résolu : l'interface affiche ses choix.
func _check_event(c: Creature) -> void:
	var ev = event_at(c.pos)
	if ev == null or ev["done"] or mode != EXPLORE:
		return
	pending_event = ev
	alerts += 1
	var ed: Dictionary = GameData.EVENTS[ev["kind"]]
	say("[color=%s][b]%s[/b] — %s[/color]" % [C_INFO, Lang.t(ed["name"]), Lang.t(ed["desc"])])


## Bonus d'un héros au jet d'une option d'événement.
func event_bonus(h: Creature, opt: String) -> int:
	if opt == "crocheter":
		return disarm_bonus(h)
	var spec: Array = EVENT_CHECKS[opt]
	return h.mod(spec[0]) + (h.prof() if h.cls in spec[1] else jack(h))


## Le héros conscient le plus doué pour une option d'événement.
func event_hero(opt: String) -> Creature:
	var best: Creature = null
	for h in conscious_heroes():
		if best == null or event_bonus(h, opt) > event_bonus(best, opt):
			best = h
	return best


func event_dc(ev: Dictionary, opt: String) -> int:
	return int(ev["dc"]) - (2 if opt == "crocheter" else 0)


func _event_gold(base: int) -> int:
	return maxi(1, roundi(base * depth * float(diff_rule("gold"))))


## Choix proposés par un événement : {id, label, enabled, why (si désactivé), tip}. « partir » est
## toujours le dernier.
func event_options(ev: Dictionary) -> Array:
	var out: Array = []
	var failed: Array = ev.get("failed", [])
	var check := func(opt: String, verb: String, ab: String, tip: String) -> void:
		var h := event_hero(opt)
		if h == null:
			return
		out.append({"id": opt, "label": Lang.f("%s (%s, %s %s, DD %d)", [verb, h.name, ab, GameData.signed(event_bonus(h, opt)), event_dc(ev, opt)]),
			"enabled": not failed.has(opt), "why": Lang.t("Déjà tenté."), "tip": tip})
	match str(ev["kind"]):
		"fontaine":
			out.append({"id": "boire", "label": Lang.t("Boire à la fontaine"), "enabled": true, "why": "",
				"tip": Lang.t("Tout le groupe boit. Effet au hasard : eau croupie (poison), soins, ou eau miraculeuse (PV et sorts restaurés, parfois des PX).")})
			out.append({"id": "fiole", "label": Lang.t("Remplir une fiole"), "enabled": true, "why": "",
				"tip": Lang.t("Une potion de soins de plus. La fontaine se tarit ensuite.")})
		"autel":
			check.call("prier", Lang.t("Prier"), Lang.t("Sagesse"), Lang.t("Réussite : bénédiction jusqu'à la fin de l'étage (+1d4 aux attaques avec une arme et aux jets de sauvegarde). Le clerc et le paladin ajoutent leur maîtrise."))
			var cost := 25 * depth
			out.append({"id": "offrande", "label": Lang.f("Faire une offrande (%d po)", [cost]), "enabled": gold >= cost,
				"why": Lang.f("Pas assez d'or (%d po).", [cost]), "tip": Lang.t("Bénédiction assurée jusqu'à la fin de l'étage.")})
			out.append({"id": "piller", "label": Lang.t("Piller l'autel"), "enabled": true, "why": "",
				"tip": Lang.t("De l'or... mais les gardiens de l'autel se réveillent : combat !")})
		"prisonnier":
			check.call("briser", Lang.t("Briser les chaînes"), Lang.t("Force"), Lang.t("Réussite : le prisonnier, libéré, vous révèle les pièges et passages secrets de l'étage et vous donne sa bourse. Échec : le vacarme attire des monstres."))
			check.call("crocheter", Lang.t("Crocheter les fers"), Lang.t("Dextérité"), Lang.t("Même récompense. Échec : le crochet se brise, sans autre danger."))
		"grimoire":
			check.call("dechiffrer", Lang.t("Déchiffrer"), Lang.t("Intelligence"), Lang.t("Réussite : PX pour tout le groupe et un parchemin. Échec : le lecteur subit des dégâts psychiques. Le magicien ajoute sa maîtrise."))
			out.append({"id": "emporter", "label": Lang.f("Emporter le grimoire (%d po)", [_event_gold(50)]), "enabled": true, "why": "",
				"tip": Lang.t("Revendu au poids de l'or, sans le lire.")})
	out.append({"id": "partir", "label": Lang.t("Partir"), "enabled": true, "why": "", "tip": Lang.t("Laisser l'événement tel quel : vous pourrez revenir plus tard.")})
	return out


## Résout le choix fait sur l'événement en attente.
func _act_event(choice: String) -> bool:
	if mode != EXPLORE:
		return false
	var ev: Dictionary = pending_event
	if ev.is_empty():
		# Retour sur un événement laissé de côté : le chef se tient dessus.
		var lead := leader()
		var here = event_at(lead.pos) if lead != null else null
		if here == null or here["done"]:
			return false
		ev = here
	if choice == "partir":
		pending_event = {}
		return true
	var opt: Dictionary = {}
	for o in event_options(ev):
		if o["id"] == choice:
			opt = o
	if opt.is_empty() or not opt["enabled"]:
		return false
	pending_event = {}
	match choice:
		"boire":
			_drink_fountain()
			ev["done"] = true
		"fiole":
			potions += 1
			sfx("potion")
			say(Lang.f("[color=%s]Vous remplissez une fiole d'eau scintillante : +1 potion de soins. La fontaine se tarit.[/color]", [C_GOOD]))
			ev["done"] = true
		"prier":
			ev["done"] = true
			var r := _event_roll(ev, choice)
			if r["ok"]:
				_bless(Lang.f("%s prie devant l'autel (%s).", [r["hero"].name, r["text"]]))
			else:
				say(Lang.f("%s prie devant l'autel (%s), mais l'autel reste muet.", [r["hero"].name, r["text"]]))
		"offrande":
			gold -= 25 * depth
			ev["done"] = true
			_bless(Lang.f("Vous déposez %d pièces d'or dans la coupe d'offrande.", [(25 * depth)]))
		"piller":
			ev["done"] = true
			var g := _event_gold(int(dice.roll("4d10")["total"]) * 5)
			gold += g
			sfx("coffre")
			say(Lang.f("[color=%s]Vous raflez les offrandes de l'autel : %d pièces d'or.[/color]", [C_GOLD, g]))
			_ambush(Lang.f("[color=%s]Un grondement sacré ! Les gardiens de l'autel surgissent de l'ombre ![/color]", [C_FIGHT]), 3, 7)
		"briser", "crocheter":
			var r := _event_roll(ev, choice)
			if r["ok"]:
				_free_prisoner(ev, r["hero"], choice)
			else:
				ev["failed"].append(choice)
				if choice == "briser":
					say(Lang.f("[color=%s]%s tire sur les chaînes (%s), en vain : le vacarme attire des monstres ![/color]", [C_BAD, r["hero"].name, r["text"]]))
					_ambush(Lang.f("[color=%s]Des monstres accourent ![/color]", [C_FIGHT]), 4, 8)
				else:
					say(Lang.f("%s s'acharne sur la serrure (%s) : le crochet se brise.", [r["hero"].name, r["text"]]))
				if ev["failed"].size() >= 2:
					ev["done"] = true
					say(Lang.t("Impossible de libérer le prisonnier : vous devez l'abandonner à son sort."))
					if contract_here("sauvetage"):
						_break_contract(Lang.t("le prisonnier du contrat est abandonné."))
		"dechiffrer":
			ev["done"] = true
			var r := _event_roll(ev, choice)
			if r["ok"]:
				var xp := 50 * depth
				var sid := _random_scroll()
				scrolls[sid] = int(scrolls.get(sid, 0)) + 1
				sfx("sort")
				say(Lang.f("[color=%s]%s déchiffre le grimoire (%s) : chaque héros gagne %d PX, et une page se détache : %s (%s).[/color]", [C_GOOD, r["hero"].name, r["text"], xp,
					Lang.t(GameData.ITEMS[sid]["name"]).to_lower(), ", ".join(GameData.scroll_classes(sid))]))
				for h in living_heroes():
					gain_xp(h, xp)
			else:
				var dmg: int = int(dice.roll("%dd6" % (2 + 2 * GameData.trap_tier(depth)))["total"])
				say(Lang.f("[color=%s]Les runes se tordent sous les yeux de %s (%s) : %d dégâts psychiques ! Le grimoire tombe en cendres.[/color]", [C_BAD, r["hero"].name, r["text"], dmg]))
				_damage(r["hero"], dmg)
				_rally_after_hazard()
		"emporter":
			ev["done"] = true
			var g := _event_gold(50)
			gold += g
			sfx("coffre")
			say(Lang.f("[color=%s]Vous emportez le grimoire : %d pièces d'or.[/color]", [C_GOLD, g]))
	# Option ratée sans combat : les autres choix restent proposés.
	if not ev["done"] and mode == EXPLORE and not game_over:
		pending_event = ev
	return true


## Jet du meilleur héros pour une option : {hero, ok, text}.
func _event_roll(ev: Dictionary, opt: String) -> Dictionary:
	var h := event_hero(opt)
	var r := _d20(h, false, false)
	var help := _assist(h)
	var total: int = int(r["nat"]) + event_bonus(h, opt) + help
	var dc := event_dc(ev, opt)
	var extra := Lang.f(" + %d (assistance)", [help]) if help > 0 else ""
	return {"hero": h, "ok": total >= dc, "text": Lang.f("%s%s%s = %d contre DD %d", [r["text"], GameData.signed(event_bonus(h, opt)), extra, total, dc])}


func _bless(intro: String) -> void:
	blessed = true
	sfx("sacre")
	say(Lang.f("[color=%s]%s Une lumière dorée enveloppe le groupe : béni jusqu'à la fin de l'étage (+1d4 aux attaques avec une arme et aux jets de sauvegarde).[/color]", [C_GOOD, intro]))


## Tout le groupe boit à la fontaine : effet tiré au d6.
func _drink_fountain() -> void:
	var r := dice.d(6)
	var hs := living_heroes()
	if r == 1:
		var tier := GameData.trap_tier(depth)
		var dc := 11 + tier
		say(Lang.f("[color=%s]L'eau est croupie ![/color]", [C_BAD]))
		for h in hs:
			if not h.is_conscious():
				continue
			var dmg: int = int(dice.roll("%dd6" % (1 + tier))["total"])
			var sv := saving_throw(h, "con", dc)
			if sv["ok"]:
				dmg = maxi(1, dmg / 2)
			say(Lang.f("  [color=%s]%s : %s contre DD %d — %d dégâts de poison.[/color]", [C_BAD, h.name, sv["text"], dc, dmg]))
			_damage(h, dmg)
		_rally_after_hazard()
		return
	sfx("soin")
	if r <= 3:
		say(Lang.f("[color=%s]L'eau fraîche ravive le groupe.[/color]", [C_GOOD]))
		for h in hs:
			var amount: int = mini(h.max_hp / 2, h.max_hp - maxi(h.hp, 0))
			if amount > 0:
				_heal(h, amount, h.name)
		return
	var xp := 25 * depth if r == 6 else 0
	say(Lang.f("[color=%s]Une eau miraculeuse ! PV et réserves de sorts restaurés%s.[/color]", [C_GOOD, (Lang.t(", et chaque héros gagne %d PX") % xp) if xp > 0 else ""]))
	for h in hs:
		var amount: int = h.max_hp - maxi(h.hp, 0)
		if amount > 0:
			_heal(h, amount, h.name)
		h.slots = h.slots_max
		if xp > 0:
			gain_xp(h, xp)


## Prisonnier libéré : il révèle pièges et portes secrètes de l'étage et donne sa bourse.
func _free_prisoner(ev: Dictionary, h: Creature, how: String) -> void:
	ev["done"] = true
	if contract_here("sauvetage") and not contract["rescued"]:
		contract["rescued"] = true
		_contract_fulfilled(Lang.t("le prisonnier est libre."))
	var n_traps := 0
	for t in traps:
		if not t["found"] and not t["spent"]:
			t["found"] = true
			n_traps += 1
	var n_doors := 0
	for sd in dungeon.secrets:
		if not sd["found"]:
			dungeon.reveal_secret(sd)
			n_doors += 1
	var g := _event_gold(15)
	gold += g
	var xp := 20 * depth
	for c in living_heroes():
		gain_xp(c, xp)
	alerts += 1
	sfx("equiper")
	say(Lang.f("[color=%s]%s %s ! Libéré, l'aventurier vous donne sa bourse (%d po) et vous indique %d piège%s et %d passage%s secret%s de l'étage. Chaque héros gagne %d PX.[/color]", [C_GOOD, h.name,
		Lang.t("brise les chaînes") if how == "briser" else Lang.t("crochète les fers"), g, n_traps, "s" if n_traps > 1 else "", n_doors, "s" if n_doors > 1 else "", "s" if n_doors > 1 else "", xp]))
	if n_doors > 0:
		_compute_visibility()
		check_threats()


## Réveille les monstres vus par le groupe (et leurs voisins) ; déclenche le combat.
func check_threats() -> void:
	var newly: Array = []
	for m in monsters():
		if not m.awake and visible_tiles.has(m.pos):
			m.awake = true
			newly.append(m)
	_wake_neighbours(newly)
	if newly.is_empty():
		return
	if mode == EXPLORE:
		start_combat()
	else:
		for m in newly:
			if order.has(m.id):
				continue
			m.initiative = _roll_initiative(m)
			order.append(m.id)
			say(Lang.f("[color=%s]%s rejoint le combat ![/color]", [C_FIGHT, m.name]))


func _wake_neighbours(newly: Array) -> void:
	# Pas de réaction en chaîne : seuls les proches voisins des monstres repérés se réveillent.
	var spotted := newly.duplicate()
	for n in spotted:
		for m in monsters():
			if not m.awake and GameData.dist(m.pos, n.pos) <= 4 and dungeon.line_clear(m.pos, n.pos):
				m.awake = true
				newly.append(m)


# ---------------------------------------------------------------- combat

func start_combat() -> void:
	mode = COMBAT
	sfx("alerte")
	round_num = 1
	order.clear()
	var fighters: Array = []
	for h in living_heroes():
		fighters.append(h)
	for m in monsters():
		if m.awake:
			fighters.append(m)
	for h in living_heroes():
		if h.level < 20:
			continue
		if h.cls == "barde" and h.uses_left("inspiration") <= 0:
			h.uses["inspiration"] = 1
			say(Lang.f("%s retrouve une inspiration (Inspiration supérieure).", [h.name]))
		elif h.cls == "moine" and h.uses_left("ki") <= 0:
			h.uses["ki"] = 4
			say(Lang.f("%s retrouve 4 points de ki (Perfection de l'être).", [h.name]))
		elif h.cls == "ensorceleur" and h.uses_left("sorcery") < h.level:
			h.uses["sorcery"] = mini(h.level, h.uses_left("sorcery") + 4)
	var assisted: Array = []
	for f in fighters:
		f.initiative = _roll_initiative(f)
		var help := _assist(f)
		if help > 0:
			f.initiative += help
			assisted.append(f.id)
	fighters.sort_custom(_by_initiative)
	var parts: Array = []
	for f in fighters:
		order.append(f.id)
		parts.append("%s %d%s" % [f.name, f.initiative, Lang.t(" (assistance)") if assisted.has(f.id) else ""])
	say(Lang.f("[color=%s][b]Combat ![/b][/color] Initiative (d20 + DEX) : %s", [C_FIGHT, ", ".join(parts)]))
	turn_index = 0
	var first := current_actor()
	_reset_turn(first)
	_start_of_turn(first)
	_announce_turn(first)


## Assistance (tour de magie du clerc) : 1d4 à ajouter au prochain test de caractéristique de c,
## puis l'effet prend fin (0 sans assistance).
func _assist(c: Creature) -> int:
	if c == null or not c.has_cond("assistance"):
		return 0
	c.conditions.erase("assistance")
	return dice.d(4)


## d20 + DEX ; Instinct sauvage du barbare (niveau 7) : avec l'avantage.
func _roll_initiative(c: Creature) -> int:
	var r := dice.d(20)
	if c.is_hero and c.cls == "barbare" and c.level >= 7:
		r = maxi(r, dice.d(20))
	var vig = c.gear_property("initiative")
	return r + c.mod("dex") + (int(vig) if vig != null else 0) + jack(c)


static func _by_initiative(a: Creature, b: Creature) -> bool:
	if a.initiative != b.initiative:
		return a.initiative > b.initiative
	return a.is_hero and not b.is_hero


func _reset_turn(c: Creature) -> void:
	if c == null:
		return
	c.moves_left = c.speed
	c.action_used = false
	c.bonus_used = false
	c.attacks_left = 0
	c.sneak_used = false
	c.dodging = false
	c.disengaged = false
	c.reckless = false
	c.reaction_used = false
	c.quickened = false
	c.struck = false
	if c.has_cond("ralenti"):
		c.moves_left = maxi(1, c.speed / 2)
		c.reaction_used = true   # ralenti : pas de réaction
	if c.has_cond("transi"):
		c.moves_left = maxi(0, c.moves_left - 2)
	if c.has_cond("entrave") or c.is_incapacitated():
		c.moves_left = 0


## Effets de début de tour (se relever, régénération du troll, Survivant du guerrier).
func _start_of_turn(c: Creature) -> void:
	if c == null or c.dead or c.hp <= 0:
		return
	if c.has_cond("a_terre"):
		c.conditions.erase("a_terre")
		var cost := ceili(c.speed / 2.0)
		c.moves_left = maxi(0, c.moves_left - cost)
		say(Lang.f("%s se relève (%d case(s) de déplacement).", [c.name, cost]))
	if c.traits.has("regen") and c.hp < c.max_hp:
		c.hp = mini(c.max_hp, c.hp + 10)
		say(Lang.f("[color=%s]%s régénère 10 PV (%d/%d).[/color]", [C_FIGHT, c.name, c.hp, c.max_hp]))
	if c.is_hero and c.cls == "guerrier" and c.level >= 18 and c.hp < c.max_hp / 2:
		_heal(c, 5 + c.mod("con"), Lang.f("%s (Survivant)", [c.name]))
	c.displacement_broken = false
	var regen = c.gear_property("regen")
	if regen != null and c.hp < c.max_hp:
		var r := dice.roll(str(regen))
		_heal(c, int(r["total"]), Lang.f("%s (anneau de régénération) : %s", [c.name, r["text"]]))


func _announce_turn(c: Creature) -> void:
	if c != null and c.is_hero:
		say(Lang.f("[color=%s]— Round %d : tour de %s —[/color]", [C_INFO, round_num, c.name]))


func _next_turn() -> void:
	if mode == COMBAT and turn_index < order.size():
		_end_of_turn(get_creature(order[turn_index]))
	var guard := 0
	while guard < 1000:
		guard += 1
		if _check_combat_end():
			return
		turn_index += 1
		if turn_index >= order.size():
			turn_index = 0
			round_num += 1
		var c := get_creature(order[turn_index])
		if c == null or c.dead or not c.awake:
			continue
		_reset_turn(c)
		if c.is_down():
			_death_save(c)
			continue
		if c.turned_rounds > 0:
			c.turned_rounds -= 1
			say(Lang.f("[color=%s]%s fuit, terrifié par la puissance divine.[/color]", [C_MISS, c.name]))
			continue
		if c.is_incapacitated():
			say(Lang.f("[color=%s]%s est %s et ne peut pas agir.[/color]", [C_BAD if c.is_hero else C_MISS, c.name, _incapacity_name(c)]))
			_end_of_turn(c)
			continue
		if c.has_cond("a_terre") and c.conditions["a_terre"].get("skip", false):
			c.conditions["a_terre"].erase("skip")
			say(Lang.f("[color=%s]%s obéit à l'injonction : il reste face contre terre et perd son tour.[/color]", [C_BAD if c.is_hero else C_MISS, c.name]))
			_end_of_turn(c)
			continue
		if is_fleeing(c):
			_flee(c, fear_source(c))
			_end_of_turn(c)
			if _check_combat_end():
				return
			continue
		_start_of_turn(c)
		_announce_turn(c)
		return


## Vrai si le combat est terminé (victoire ou défaite).
func _check_combat_end() -> bool:
	if mode != COMBAT:
		return true
	if conscious_heroes().is_empty():
		_set_game_over()
		return true
	for id in order:
		var c := get_creature(id)
		if c != null and not c.is_hero and not c.dead and c.awake:
			return false
	_end_combat()
	return true


func _set_game_over() -> void:
	if game_over:
		return
	game_over = true
	sfx("defaite")
	say(Lang.f("[color=%s][b]Plus aucun héros ne tient debout... L'aventure s'achève ici.[/b][/color]", [C_BAD]))


func _end_combat() -> void:
	mode = EXPLORE
	order.clear()
	turn_index = 0
	say(Lang.f("[color=%s]Le combat est terminé.[/color]", [C_GOOD]))
	# Simplification : les états prennent fin avec le combat.
	var suffered := _cond_names_of(living_heroes())
	if suffered != "":
		say(Lang.f("Les héros se remettent de leurs états (%s).", [suffered]))
	for c in creatures:
		c.conditions.clear()
		c.raging = false
		c.reckless = false
		c.smite_armed = false
		c.marked_id = -1
		c.temp_hp = 0
		c.wild_shape = false
		c.quickened = false
		c.stun_armed = false
	# Magie de pacte : l'occultiste récupère la moitié de sa réserve.
	for h in living_heroes():
		if GameData.CLASSES[h.cls].get("caster", "") == "pact" and h.slots < h.slots_max:
			var back := mini(h.slots_max - h.slots, ceili(h.slots_max / 2.0))
			h.slots += back
			say(Lang.f("%s récupère %d point(s) de réserve de sorts (magie de pacte).", [h.name, back]))
	for h in living_heroes():
		if h.hp <= 0:
			h.hp = 1
			h.stable = false
			h.death_successes = 0
			h.death_failures = 0
			say(Lang.f("%s reprend connaissance avec 1 PV.", [h.name]))
		_reset_turn(h)
	if pending_xp > 0:
		var lh := living_heroes()
		var share := ceili(float(pending_xp) / lh.size())
		say(Lang.f("[color=%s]Chaque héros gagne %d PX.[/color]", [C_GOLD, share]))
		for h in lh:
			gain_xp(h, share)
		pending_xp = 0
	if boss_killed and not boss_looted:
		boss_looted = true
		var treasure := _random_unique(UNIQUE_CHANCE_BOSS)
		if not treasure.is_empty():
			loot.append(treasure)
			say(Lang.f("[color=%s][b]Dans le trésor du seigneur du donjon : un objet unique, %s ![/b] (%s)[/color]", [C_GOLD, GameData.item_name(treasure), GameData.item_stats(treasure)]))
		if objective_pending():
			sfx("niveau")
			say(Lang.f("[color=%s][b]Le seigneur du donjon est vaincu, mais l'objectif n'est pas encore rempli[/b] : %s L'expédition continue ; « Rentrer à la guilde » y met fin quand vous le voulez.[/color]", [C_GOLD, objective_hint()]))
		else:
			_win()
			return
	# Objectif rempli après la mort du seigneur (dernier monstre de la chasse) : victoire.
	if boss_looted and not victory and contract_done():
		_win()
		return
	update_visibility()
	check_threats()


func _death_save(c: Creature) -> void:
	if c.stable:
		return
	if c.gear_property("auto_stable") != null:
		c.stable = true
		say(Lang.f("[color=%s]%s est stabilisé par son amulette de cicatrisation.[/color]", [C_GOOD, c.name]))
		return
	var r := dice.d(20)
	if r == 20:
		c.hp = 1
		c.death_successes = 0
		c.death_failures = 0
		say(Lang.f("[color=%s]%s : jet contre la mort 20 ! Se relève avec 1 PV.[/color]", [C_GOOD, c.name]))
		return
	if r >= 10:
		c.death_successes += 1
		say(Lang.f("%s : jet contre la mort d20(%d) — réussite (%d/3).", [c.name, r, c.death_successes]))
		if c.death_successes >= 3:
			c.stable = true
			say(Lang.f("%s est stabilisé.", [c.name]))
	else:
		c.death_failures = mini(3, c.death_failures + (2 if r == 1 else 1))
		say(Lang.f("[color=%s]%s : jet contre la mort d20(%d) — échec (%d/3).[/color]", [C_BAD, c.name, r, c.death_failures]))
		if c.death_failures >= 3:
			_kill_hero(c)


func _kill_hero(c: Creature) -> void:
	c.dead = true
	sfx("heros_tombe")
	c.hp = 0
	say(Lang.f("[color=%s][b]%s est mort.[/b][/color]", [C_BAD, c.name]))


func _kill_monster(m: Creature) -> void:
	m.dead = true
	m.hp = 0
	creatures.erase(m)
	sfx("mort_monstre")
	var gained := roundi(m.xp_value * GameData.XP_FACTOR * diff_rule("xp"))
	pending_xp += gained
	say(Lang.f("[color=%s]%s est vaincu ! (+%d PX pour le groupe)[/color]", [C_GOOD, m.name, gained]))
	# Pacte du Fiélon : l'occultiste qui abat un ennemi pendant son tour gagne des PV temporaires.
	var killer := current_actor() if mode == COMBAT else null
	if killer != null and killer.is_hero and killer.cls == "occultiste" and killer.is_conscious():
		var th := maxi(1, killer.mod("cha") + killer.level)
		if th > killer.temp_hp:
			killer.temp_hp = th
			say(Lang.f("[color=%s]%s puise dans son pacte : %d PV temporaires.[/color]", [C_GOOD, killer.name, th]))
	if m.boss:
		boss_killed = true
		_stat("bosses")
	_stat("kills")
	if m.is_family("dragon"):
		_stat("dragons")
	if contract.get("kind", "") == "chasse" and m.is_family(str(contract["family"])):
		contract["kills"] = int(contract["kills"]) + 1
		if int(contract["kills"]) == int(contract["count"]):
			_contract_fulfilled(Lang.f("%d %s abattus.", [int(contract["count"]), Lang.t(Contracts.HUNTS[contract["family"]]["label"])]))
	# Ceux qu'il effrayait n'ont plus de raison d'avoir peur.
	for c in creatures:
		if c.has_cond("effraye") and int(c.conditions["effraye"].get("src", -1)) == m.id:
			c.conditions.erase("effraye")
			say(Lang.f("%s n'est plus effrayé.", [c.name]))


func _d20(c: Creature, adv: bool, dis: bool) -> Dictionary:
	var a := dice.d(20)
	if c.lucky and a == 1:
		a = dice.d(20)
	if adv != dis:
		var b := dice.d(20)
		if c.lucky and b == 1:
			b = dice.d(20)
		var nat := maxi(a, b) if adv else mini(a, b)
		return {"nat": nat, "text": Lang.f("d20(%s %d|%d)", [Lang.t("avantage") if adv else Lang.t("désavantage"), a, b])}
	return {"nat": a, "text": "d20(%d)" % a}


func _consume_attack(c: Creature) -> bool:
	if c.attacks_left > 0:
		c.attacks_left -= 1
		return true
	if c.action_used:
		return false
	c.action_used = true
	c.struck = true
	c.attacks_left = c.num_attacks() - 1
	return true


## reaction : attaque d'opportunité, portée avec la réaction (ni action ni attaque consommée).
func _perform_attack(att: Creature, tgt: Creature, atk: Dictionary, reaction := false) -> bool:
	if not reaction and not _consume_attack(att):
		if att.is_hero:
			say(Lang.f("%s a déjà utilisé son action ce tour-ci.", [att.name]))
		return false
	var d := GameData.dist(att.pos, tgt.pos)
	var cm := _cond_modifiers(att, tgt, d)
	var adv: bool = cm["adv"]
	var dis: bool = cm["dis"]
	if tgt.dodging:
		dis = true
	var displaced: bool = tgt.gear_property("displacement") != null and not tgt.displacement_broken and tgt.is_conscious()
	if displaced:
		dis = true
	if atk["range"] > 1 and _enemy_adjacent(att) and not atk.get("close_shot", false):
		dis = true
	if att.traits.has("pack") and _ally_adjacent(tgt, att):
		adv = true
	if tgt.is_down():
		adv = true
	# Attaque téméraire : avantage au contact pendant son tour ; on l'attaque avec l'avantage.
	if att.reckless and atk["range"] <= 1 and current_actor() == att:
		adv = true
	if tgt.reckless:
		adv = true
	if tgt.is_hero and tgt.cls == "roublard" and tgt.level >= 18:
		adv = false   # Insaisissable
	var r := _d20(att, adv, dis)
	var nat: int = r["nat"]
	var to_hit: int = atk["to_hit"]
	var total := nat + to_hit
	var bless_txt := ""
	if att.is_hero and blessed:
		var b := dice.d(4)
		total += b
		bless_txt = Lang.f(" +%d (béni)", [b])
	var insp := _inspiration(att)
	if insp > 0:
		total += insp
		bless_txt += Lang.f(" +%d (inspiration)", [insp])
	if att.has_cond("moque"):
		att.conditions.erase("moque")   # la moquerie ne gêne qu'une attaque
	var crit := nat >= att.crit_min() or (tgt.is_down() and d <= 1)
	var hit := nat != 1 and (crit or total >= tgt.ac())
	# Cible paralysée ou endormie : tout coup porté au contact est un critique.
	if hit and d <= 1 and GameData.COND_MELEE_CRIT.any(func(cid): return tgt.has_cond(cid)):
		crit = true
	var no_crit := false
	if crit and hit and tgt.gear_property("no_crit") != null:
		crit = false
		no_crit = true
	if atk["range"] > 1:
		sfx("fleche")
	var line := Lang.f("%s attaque %s (%s) : %s%s%s = %d contre CA %d", [att.name, tgt.name, Lang.t(atk["name"]), r["text"], GameData.signed(to_hit), bless_txt, total, tgt.ac()])
	if not hit and att.uses_left("luck") > 0:
		att.uses["luck"] = att.uses_left("luck") - 1
		hit = true
		line += Lang.f(" — [color=%s]Coup de chance ![/color]", [C_GOLD])
	if not hit:
		if atk["range"] <= 1:
			sfx("rate")
		say(line + Lang.f(" — [color=%s]raté%s[/color]", [C_MISS, Lang.t(" (échec critique)") if nat == 1 else ""]))
		_fx({"t": "miss", "id": tgt.id, "pos": tgt.pos})
		return true
	sfx("critique" if crit else "touche")
	if no_crit:
		line += Lang.f(" — [color=%s]son armure d'adamantium annule le critique[/color]", [C_MISS])
	if displaced:
		tgt.displacement_broken = true
		line += Lang.f(" — [color=%s]l'illusion de sa cape se dissipe[/color]", [C_MISS])
	var dmg := dice.roll(atk["dice"], crit, int(atk["dmg_mod"]))
	var amount: int = maxi(1, dmg["total"])
	var dtext: String = dmg["text"]
	var stun := false
	if att.is_hero:
		var extra := _class_damage(att, tgt, atk, crit)
		amount += int(extra["total"])
		dtext += extra["text"]
		stun = extra.get("stun", false)
	var wd: Dictionary = GameData.ITEMS.get(str(atk.get("item", "")), {})
	var vs_ok: bool = wd.has("hit_dice") and (str(wd.get("hit_vs", "")) == "" or tgt.is_family(str(wd["hit_vs"])))
	if vs_ok:
		var hd := dice.roll(str(wd["hit_dice"]), crit)
		amount += int(hd["total"])
		dtext += " + %s %s" % [wd["hit_type"] if str(wd["hit_type"]) != "" else Lang.t(wd["name"]).to_lower(), hd["text"]]
	if att.is_hero and att.cls == "clerc" and att.level >= 8 and not att.sneak_used:
		att.sneak_used = true
		var ds := dice.roll("%dd8" % (2 if att.level >= 14 else 1), crit)
		amount += int(ds["total"])
		dtext += Lang.f(" + frappe divine %s", [ds["text"]])
	if att.is_hero and att.cls == "roublard" and not att.sneak_used and atk["finesse"] and not dis \
			and (adv or _ally_adjacent(tgt, att)):
		att.sneak_used = true
		var sa := dice.roll("%dd6" % GameData.sneak_dice(att.level), crit)
		amount += int(sa["total"])
		dtext += Lang.f(" + sournoise %s", [sa["text"]])
	line += Lang.f(" — [color=%s]%s ![/color] Dégâts %s = %d", [C_DMG, Lang.t("CRITIQUE") if crit else Lang.t("touché"), dtext, amount])
	# Parade de projectiles (moine 3+) : sa réaction réduit les dégâts d'une attaque à distance.
	if tgt.is_hero and tgt.cls == "moine" and tgt.level >= 3 and int(atk["range"]) > 1 and not tgt.reaction_used and tgt.is_conscious():
		tgt.reaction_used = true
		var dr := dice.d(10) + tgt.mod("dex") + tgt.level
		amount = maxi(0, amount - dr)
		line += Lang.f(" — parade de projectiles (-%d) : %d", [dr, amount])
		if amount == 0:
			say(line)
			return true
	if tgt.is_hero and ((tgt.cls == "roublard" and tgt.level >= 5) or (tgt.cls == "rodeur" and tgt.level >= 15)) 			and not tgt.reaction_used and tgt.is_conscious():
		tgt.reaction_used = true
		amount = maxi(1, amount / 2)
		line += Lang.f(" — esquive instinctive : %d", [amount])
	if tgt.raging:
		amount = maxi(1, amount / 2)
		line += Lang.f(" — rage : %d", [amount])
	say(line)
	_damage(tgt, amount, crit)
	if stun and tgt.is_conscious():
		say(Lang.f("  %s frappe un point vital : frappe étourdissante !", [att.name]))
		inflict(tgt, {"id": "etourdi", "save": "con", "rounds": 1}, att.ki_dc(), "con", att)
	var cond: Dictionary = atk.get("cond", {})
	if not cond.is_empty() and tgt.is_conscious():
		inflict(tgt, cond, int(cond["dc"]), str(cond["save"]), att)
	if vs_ok and wd.has("hit_cond") and tgt.is_conscious() and not tgt.dead:
		var hc: Dictionary = wd["hit_cond"]
		inflict(tgt, hc, int(hc["dc"]), str(hc["save"]), att)
	var burn = tgt.gear_property("retaliate")
	if burn != null and d <= 1 and not att.dead and att.hp > 0:
		var br := dice.roll(str(burn))
		say(Lang.f("  [color=%s]La cape de %s s'embrase : %s subit %s = %d dégâts de feu.[/color]", [C_DMG, tgt.name, att.name, br["text"], int(br["total"])]))
		_damage(att, maxi(1, int(br["total"])))
	return true


func _damage(t: Creature, amount: int, crit: bool = false) -> void:
	_fx({"t": "hit", "id": t.id, "pos": t.pos, "amount": amount, "crit": crit, "hero": t.is_hero})
	if t.is_hero:
		if t.is_down():
			t.stable = false
			t.death_failures = mini(3, t.death_failures + (2 if crit else 1))
			say(Lang.f("[color=%s]%s, inconscient, encaisse le coup : échec contre la mort (%d/3).[/color]", [C_BAD, t.name, t.death_failures]))
			if t.death_failures >= 3:
				_kill_hero(t)
			return
		if t.temp_hp > 0:
			var soak := mini(t.temp_hp, amount)
			t.temp_hp -= soak
			amount -= soak
			if t.temp_hp == 0 and t.wild_shape:
				t.wild_shape = false
				say(Lang.f("[color=%s]%s perd ses PV temporaires et reprend sa forme.[/color]", [C_BAD, t.name]))
			if amount <= 0:
				return
		t.hp -= amount
		if t.hp <= 0:
			var over := -t.hp
			t.hp = 0
			if over >= t.max_hp:
				_stat("downs")
				say(Lang.f("[color=%s]Le coup est si violent que %s meurt sur le coup ![/color]", [C_BAD, t.name]))
				_kill_hero(t)
			elif _relentless(t):
				pass
			else:
				t.stable = false
				t.death_successes = 0
				t.death_failures = 0
				t.conditions.clear()   # inconscient : ses autres états n'ont plus d'effet
				t.raging = false
				t.reckless = false
				sfx("heros_tombe")
				_stat("downs")
				say(Lang.f("[color=%s][b]%s tombe inconscient ![/b][/color]", [C_BAD, t.name]))
				if t.gear_property("auto_stable") != null:
					t.stable = true
					say(Lang.f("[color=%s]%s est stabilisé par son amulette de cicatrisation.[/color]", [C_GOOD, t.name]))
	else:
		t.hp -= amount
		if t.hp <= 0:
			_kill_monster(t)
	if t.is_conscious() and t.has_cond("endormi"):
		t.conditions.erase("endormi")
		say(Lang.f("[color=%s]%s se réveille ![/color]", [C_BAD if not t.is_hero else C_GOOD, t.name]))


# ---------------------------------------------------------------- capacités de classe

## Dégâts ajoutés par les capacités du héros att sur un coup d'arme : rage, critique brutal
## (barbare), châtiment divin (paladin), marque du chasseur et tueur de colosses (rôdeur).
func _class_damage(att: Creature, tgt: Creature, atk: Dictionary, crit: bool) -> Dictionary:
	var total := 0
	var text := ""
	var stun := false
	var melee: bool = int(atk["range"]) <= 1
	# Marque du chasseur (rôdeur) ou maléfice (occultiste) : 1d6 de plus contre la cible marquée.
	if att.marked_id == tgt.id:
		var hm := dice.roll("1d6", crit)
		total += int(hm["total"])
		text += " + %s %s" % [Lang.t("maléfice") if att.cls == "occultiste" else Lang.t("marque"), hm["text"]]
	match att.cls:
		"barbare":
			if att.raging and melee:
				var rb := GameData.rage_damage(att.level)
				total += rb
				text += Lang.f(" + rage %d", [rb])
			if crit and melee and att.level >= 9:
				var n := 1 + int(att.level >= 13) + int(att.level >= 17)
				var bc := dice.roll("%dd%d" % [n, int(Dice.parse(atk["dice"])["sides"])])
				total += int(bc["total"])
				text += Lang.f(" + critique brutal %s", [bc["text"]])
		"paladin":
			if melee and att.smite_armed:
				att.smite_armed = false
				if att.slots >= 1:
					att.slots -= 1
					var sd := dice.roll("%dd8" % (3 if tgt.is_undead() else 2), crit)
					total += int(sd["total"])
					text += Lang.f(" + châtiment divin %s", [sd["text"]])
			if melee and att.level >= 11:
				var ia := dice.roll("1d8", crit)
				total += int(ia["total"])
				text += Lang.f(" + radiant %s", [ia["text"]])
		"moine":
			if melee and att.stun_armed and att.uses_left("ki") >= 1:
				att.stun_armed = false
				att.uses["ki"] = att.uses_left("ki") - 1
				stun = true
		"rodeur":
			if att.level >= 3 and not att.sneak_used and tgt.hp < tgt.max_hp:
				att.sneak_used = true
				var cs := dice.roll("1d8", crit, att.mod("wis") if att.level >= 20 else 0)
				total += int(cs["total"])
				text += Lang.f(" + tueur de colosses %s", [cs["text"]])
	return {"total": total, "text": text, "stun": stun}


## Rage implacable (barbare 11+, en rage) : un JS de CON le garde debout à 1 PV.
func _relentless(t: Creature) -> bool:
	if not (t.cls == "barbare" and t.level >= 11 and t.raging):
		return false
	var dc := 10 + 5 * t.uses_left("implacable")
	t.uses["implacable"] = t.uses_left("implacable") + 1
	var sv := saving_throw(t, "con", dc)
	if not sv["ok"]:
		say(Lang.f("  %s : rage implacable, %s contre DD %d — raté.", [t.name, sv["text"], dc]))
		return false
	t.hp = 1
	say(Lang.f("[color=%s]%s : rage implacable, %s contre DD %d — reste debout à 1 PV ![/color]", [C_GOLD, t.name, sv["text"], dc]))
	return true


## Héros conscient de cette classe (niveau >= min_level) à radius cases ou moins de t (null sinon).
func _class_near(t: Creature, cls: String, min_level: int, radius: int) -> Creature:
	for h in conscious_heroes():
		if h.cls == cls and h.level >= min_level and GameData.dist(h.pos, t.pos) <= radius:
			return h
	return null


## Inspiration bardique : le dé à ajouter au jet de c (0 sans inspiration), puis l'effet prend fin.
func _inspiration(c: Creature) -> int:
	if c == null or not c.has_cond("inspiration"):
		return 0
	var die := int(c.conditions["inspiration"].get("die", 6))
	c.conditions.erase("inspiration")
	return dice.d(die)


## Dérobade (moine 7+) contre un effet à JS de Dextérité : aucun dégât si réussi, moitié sinon.
## Retourne les dégâts subis (full : dégâts pleins).
func _evade(h: Creature, ab: String, ok: bool, full: int) -> int:
	if h.is_hero and h.cls == "moine" and h.level >= 7 and ab == "dex":
		return 0 if ok else full / 2
	return full / 2 if ok else full


## Paladin (conscient, niveau >= niv) dont l'aura couvre t : 2 cases, 6 au niveau 18.
func _paladin_aura(t: Creature, min_level: int) -> Creature:
	var best: Creature = null
	for h in conscious_heroes():
		if h.cls != "paladin" or h.level < min_level:
			continue
		if GameData.dist(h.pos, t.pos) > (6 if h.level >= 18 else 2):
			continue
		if best == null or h.mod("cha") > best.mod("cha"):
			best = h
	return best


func _act_rage(peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.cls != "barbare" or c.raging or c.bonus_used or c.uses_left("rage") <= 0:
		return false
	c.bonus_used = true
	c.raging = true
	if c.level < 20:
		c.uses["rage"] = c.uses_left("rage") - 1
	say(Lang.f("[color=%s]%s entre en rage ! (+%d dégâts au contact, dégâts subis divisés par deux)[/color]", [C_FIGHT, c.name, GameData.rage_damage(c.level)]))
	return true


func _act_reckless(peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.cls != "barbare" or c.level < 2 or c.reckless:
		return false
	c.reckless = true
	say(Lang.f("%s attaque avec témérité : avantage au contact ce tour-ci, mais les ennemis l'attaquent avec l'avantage.", [c.name]))
	return true


func _act_smite(peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.cls != "paladin" or c.level < 2 or c.smite_armed:
		return false
	if c.slots < 1:
		say(Lang.f("%s n'a plus de réserve de sorts pour le châtiment divin.", [c.name]))
		return false
	c.smite_armed = true
	say(Lang.f("%s appelle le châtiment divin sur son prochain coup au contact.", [c.name]))
	return true


## Imposition des mains (paladin) : soigne un allié au contact (ou lui-même) avec sa réserve.
func _act_lay_on_hands(target_id: int, actor_id: int, peer: int) -> bool:
	var c: Creature = _turn_hero(peer) if mode == COMBAT else _explore_actor(actor_id)
	if c == null or c.cls != "paladin":
		return false
	if mode == COMBAT and c.action_used:
		return false
	var t := get_creature(target_id)
	if t == null or not t.is_hero or t.dead:
		return false
	if mode == COMBAT and GameData.dist(c.pos, t.pos) > 1:
		say(Lang.f("%s doit être au contact de %s.", [c.name, t.name]))
		return false
	var need := t.max_hp - maxi(t.hp, 0)
	var pool := c.uses_left("lay")
	if need <= 0:
		say(Lang.f("%s est déjà en pleine forme.", [t.name]))
		return false
	if pool <= 0:
		say(Lang.f("%s a épuisé son imposition des mains (reposez-vous).", [c.name]))
		return false
	var amount := mini(need, pool)
	c.uses["lay"] = pool - amount
	if mode == COMBAT:
		c.action_used = true
	_heal(t, amount, Lang.f("%s impose les mains à %s (réserve %d)", [c.name, t.name, c.uses_left("lay")]))
	return true


# ---------------------------------------------------------------- attaques d'opportunité

## Ennemis au contact de la case from qui frapperaient c s'il s'en éloignait : conscients, réaction
## encore disponible, armés pour le corps à corps, ni paralysés ni en fuite. Rien si c s'est désengagé.
func threatening(c: Creature, from: Vector2i) -> Array:
	var out: Array = []
	if mode != COMBAT or c.disengaged:
		return out
	for e in creatures:
		if e.team == c.team or not e.is_conscious() or e.reaction_used:
			continue
		if not e.is_hero and (not e.awake or e.turned_rounds > 0):
			continue
		if e.is_incapacitated() or e.has_cond("ralenti") or is_fleeing(e) or GameData.dist(e.pos, from) > 1 or _melee_attack(e).is_empty():
			continue
		out.append(e)
	return out


## Ennemis qui frapperaient c s'il passait de from à to (au contact de from mais plus de to).
func opportunity_attackers(c: Creature, from: Vector2i, to: Vector2i) -> Array:
	return threatening(c, from).filter(func(e): return GameData.dist(e.pos, to) > 1)


## Attaques d'opportunité subies par c avant qu'il quitte from pour to.
## Retourne faux s'il ne peut plus avancer (inconscient, mort, paralysé, entravé ou à terre).
func _provoke(c: Creature, from: Vector2i, to: Vector2i) -> bool:
	for e in opportunity_attackers(c, from, to):
		if not c.is_conscious() or game_over:
			break
		e.reaction_used = true
		say(Lang.f("[color=%s]%s quitte le contact de %s : attaque d'opportunité ![/color]", [C_FIGHT, c.name, e.name]))
		_perform_attack(e, c, _melee_attack(e), true)
	if c.dead or not c.is_conscious() or c.is_incapacitated() or c.has_cond("entrave") or c.has_cond("a_terre"):
		c.moves_left = 0
		return false
	return true


# ---------------------------------------------------------------- états

## Pourquoi t ne peut pas subir cet état ("" s'il le peut).
func immunity(t: Creature, cond_id: String) -> String:
	if cond_id == "empoisonne" and t.is_hero and t.cls == "moine" and t.level >= 10:
		return Lang.f("%s est immunisé contre le poison (pureté du corps).", [t.name])
	var ring = t.gear_with("immune")
	if ring != null and (GameData.ITEMS[ring["id"]]["immune"] as Array).has(cond_id):
		return Lang.f("%s est protégé par son %s.", [t.name, Lang.t(GameData.ITEMS[ring["id"]]["name"]).to_lower()])
	if cond_id == "effraye" and t.is_hero:
		var pal := _paladin_aura(t, 10)
		if pal != null:
			return Lang.f("%s est protégé de la peur par l'aura de courage de %s.", [t.name, pal.name])
	if t.is_undead() and cond_id == "empoisonne":
		return Lang.f("%s, mort-vivant, est insensible au poison.", [t.name])
	if t.traits.has("construct") and cond_id in ["empoisonne", "paralyse", "effraye", "endormi"]:
		return Lang.f("%s, créature artificielle, est insensible à cet effet.", [t.name])
	if t.is_undead() and cond_id == "endormi":
		return Lang.f("%s, mort-vivant, ne dort jamais.", [t.name])
	return ""


## Pourquoi ce sort ne peut pas viser t ("" s'il le peut) : cibles permises et immunités.
func spell_target_reason(sp: Dictionary, t: Creature) -> String:
	match sp.get("only", ""):
		"humanoid":
			if not t.traits.has("humanoid"):
				return Lang.f("%s ne vise que les humanoïdes (kobold, gobelin, orc, gobelours) : %s n'en est pas un.", [Lang.t(sp["name"]), t.name])
		"not_undead":
			if t.is_undead():
				return Lang.f("%s est sans effet sur les morts-vivants.", [Lang.t(sp["name"])])
	if sp.has("max_hp") and t.hp > int(sp["max_hp"]):
		return Lang.f("%s est sans effet sur une créature qui a plus de %d PV : %s en a %d.", [Lang.t(sp["name"]), int(sp["max_hp"]), t.name, t.hp])
	var cond: Dictionary = sp.get("cond", {})
	if not cond.is_empty() and not sp.has("dice"):
		return immunity(t, cond["id"])
	return ""


## Jet de sauvegarde de t : {total, text, ok}. cond_id : état que le jet doit éviter ou faire cesser
## (seigneurs du donjon avec l'avantage ; halfelins contre la peur, nains contre le poison).
func saving_throw(t: Creature, ab: String, dc: int, cond_id: String = "") -> Dictionary:
	var short: String = Lang.t(GameData.ABILITY_SHORT[ab])
	if t.is_incapacitated() and (ab == "str" or ab == "dex"):
		return {"total": 0, "text": Lang.f("JS %s raté d'office (%s)", [short, _incapacity_name(t)]), "ok": false}
	var adv := false
	var dis := t.has_cond("entrave") and ab == "dex"
	if cond_id != "":
		adv = t.boss or (t.race == "halfelin" and cond_id == "effraye") or (t.race == "nain" and cond_id == "empoisonne")
	if t.is_hero and t.cls == "barbare" and ((t.raging and ab == "str") or (t.level >= 2 and ab == "dex")):
		adv = true   # rage (Force), sens du danger (Dextérité)
	if t.is_hero and cond_id == "effraye" and _class_near(t, "barde", 6, 6) != null:
		adv = true   # contre-charme
	var r := _d20(t, adv, dis)
	var total: int = int(r["nat"]) + t.save_mod(ab)
	if t.has_cond("ralenti") and ab == "dex":
		total -= 2
	# Aura de protection du paladin.
	var pal := _paladin_aura(t, 6) if t.is_hero else null
	if pal != null:
		total += maxi(1, pal.mod("cha"))
	var how := ""
	if adv != dis:
		how = Lang.t(" (avantage)") if adv else Lang.t(" (désavantage)")
	# Bénédiction de l'autel.
	if t.is_hero and blessed:
		total += dice.d(4)
		how += Lang.t(" (béni)")
	var insp := _inspiration(t)
	if insp > 0:
		total += insp
		how += Lang.f(" (inspiration +%d)", [insp])
	# Résistance (tour de magie du clerc) : +1d4 au prochain jet de sauvegarde.
	if t.has_cond("resistance"):
		var rb := dice.d(4)
		t.conditions.erase("resistance")
		total += rb
		how += Lang.f(" (résistance +%d)", [rb])
	return {"total": total, "text": Lang.f("JS %s %d%s", [short, total, how]), "ok": total >= dc}


## Inflige un état à t s'il rate son JS (save_ab contre dc). cond : id, rounds, repeat, save (JS
## pour s'en libérer, par défaut save_ab), immune_race. Retourne vrai si l'état est appliqué.
func inflict(t: Creature, cond: Dictionary, dc: int, save_ab: String, src: Creature) -> bool:
	var cid: String = cond["id"]
	if t.dead or not t.is_conscious():
		return false
	var cname: String = Lang.t(GameData.CONDITIONS[cid]["name"])
	if cond.get("immune_race", "") != "" and t.race == cond["immune_race"]:
		say(Lang.f("  %s, %s, est insensible à cet effet.", [t.name, Lang.t(GameData.RACES[t.race]["name"]).to_lower()]))
		return false
	var why := immunity(t, cid)
	if why != "":
		say("  " + why)
		return false
	var sv := saving_throw(t, save_ab, dc, cid)
	if sv["ok"]:
		say(Lang.f("  %s : %s contre DD %d — résiste (%s évité).", [t.name, sv["text"], dc, cname.to_lower()]))
		return false
	say(Lang.f("  [color=%s]%s : %s contre DD %d — %s ![/color]", [C_BAD if t.is_hero else C_GOOD, t.name, sv["text"], dc, cname]))
	_set_cond(t, cond, dc, save_ab, src)
	return true


## Applique l'état sans jet (déjà raté). Un état déjà présent garde la plus longue durée.
func _set_cond(t: Creature, cond: Dictionary, dc: int, save_ab: String, src: Creature) -> void:
	var cid: String = cond["id"]
	var rounds := int(cond.get("rounds", 0))
	if t.conditions.has(cid):
		rounds = maxi(rounds, int(t.conditions[cid].get("rounds", 0)))
	t.conditions[cid] = {
		"rounds": rounds, "save": cond.get("save", save_ab), "dc": dc,
		"src": src.id if src != null else -1, "repeat": cond.get("repeat", false),
	}
	for flag in ["flee", "skip"]:
		if cond.get(flag, false):
			t.conditions[cid][flag] = true


## Fin du tour de c : nouveau JS contre ses états « repeat », puis décompte des durées.
## « À terre » ne s'use pas : on se relève au début de son tour.
func _end_of_turn(c: Creature) -> void:
	if c == null or c.dead or c.conditions.is_empty():
		return
	for cid in c.conditions.keys():
		if cid == "a_terre":
			continue
		var st: Dictionary = c.conditions[cid]
		var cname: String = Lang.t(GameData.CONDITIONS[cid]["name"]).to_lower()
		if st.get("repeat", false) and c.is_conscious():
			var sv := saving_throw(c, st["save"], int(st["dc"]), cid)
			if sv["ok"]:
				c.conditions.erase(cid)
				say(Lang.f("[color=%s]%s : %s contre DD %d — n'est plus %s.[/color]", [C_GOOD if c.is_hero else C_MISS, c.name, sv["text"], int(st["dc"]), cname]))
				continue
			say(Lang.f("%s : %s contre DD %d — reste %s.", [c.name, sv["text"], int(st["dc"]), cname]))
		st["rounds"] = int(st.get("rounds", 0)) - 1
		if int(st["rounds"]) <= 0:
			c.conditions.erase(cid)
			if GameData.CONDITIONS[cid].get("good", false):
				say(Lang.f("%s : l'effet de %s prend fin.", [c.name, Lang.t(GameData.CONDITIONS[cid]["name"])]))
			else:
				say(Lang.f("%s n'est plus %s.", [c.name, cname]))


## Avantage / désavantage d'une attaque de att contre tgt (à d cases) dus à leurs états.
func _cond_modifiers(att: Creature, tgt: Creature, d: int) -> Dictionary:
	var adv := false
	var dis := false
	for cid in GameData.COND_ATTACK_DIS:
		if att.has_cond(cid):
			dis = true
	if tgt.is_incapacitated() or tgt.has_cond("entrave") or tgt.has_cond("aveugle"):
		adv = true
	if tgt.has_cond("a_terre"):
		if d <= 1:
			adv = true
		else:
			dis = true
	return {"adv": adv, "dis": dis}


## Créature qui effraie c (null s'il n'a pas peur ou si elle a disparu).
func fear_source(c: Creature) -> Creature:
	if not c.has_cond("effraye"):
		return null
	var src := get_creature(int(c.conditions["effraye"].get("src", -1)))
	return src if src != null and not src.dead else null


## Vrai si c, effrayé, se rapprocherait de ce qui l'effraie en allant en dest.
func _fear_blocks(c: Creature, dest: Vector2i) -> bool:
	var src := fear_source(c)
	return src != null and GameData.dist(dest, src.pos) < GameData.dist(c.pos, src.pos)


## Vrai si c fuit au lieu d'agir : renvoyé par le clerc, ou effrayé par Terreur (tant que ce qui
## l'effraie est en vie).
func is_fleeing(c: Creature) -> bool:
	if c.turned_rounds > 0:
		return true
	return c.has_cond("effraye") and c.conditions["effraye"].get("flee", false) and fear_source(c) != null


## Nom de l'état qui empêche c d'agir (« paralysé », « endormi », « étourdi »).
func _incapacity_name(c: Creature) -> String:
	for cid in GameData.COND_INCAPACITATED:
		if c.has_cond(cid):
			return Lang.t(GameData.CONDITIONS[cid]["name"]).to_lower()
	return ""


## Tour d'une créature effrayée par Terreur : elle s'éloigne le plus possible de src, case par
## case, en subissant les attaques d'opportunité de ceux qu'elle quitte.
func _flee(c: Creature, src: Creature) -> void:
	say(Lang.f("[color=%s]%s fuit, terrifié par %s.[/color]", [C_BAD if c.is_hero else C_MISS, c.name, src.name]))
	var steps: Array = []
	while c.moves_left > 0 and c.is_conscious():
		var best := Vector2i.ZERO
		var best_d := GameData.dist(c.pos, src.pos)
		for d in DIRS:
			var p: Vector2i = c.pos + d
			if not can_step(c.pos, d) or creature_at(p) != null:
				continue
			var dd := GameData.dist(p, src.pos)
			if dd > best_d:
				best = d
				best_d = dd
		if best == Vector2i.ZERO:
			break
		if not _provoke(c, c.pos, c.pos + best):
			break
		c.pos += best
		c.moves_left -= 1
		steps.append(c.pos)
	if not steps.is_empty():
		_fx({"t": "path", "id": c.id, "cells": steps})


## Ennemis que Sommeil pourrait endormir autour de center, du plus faible au plus fort (PV restants).
func sleep_candidates(center: Vector2i, radius: int) -> Array:
	var out: Array = []
	for m in monsters():
		if GameData.dist(center, m.pos) <= radius and dungeon.line_clear(center, m.pos) \
				and not m.has_cond("endormi") and immunity(m, "endormi") == "":
			out.append(m)
	out.sort_custom(func(a, b): return a.hp < b.hp)
	return out


## Sommeil : réserve de PV tirée aux dés ; les ennemis autour de la cible s'endorment du plus
## faible au plus fort tant que leurs PV ne la dépassent pas. Faux si le sort ne peut pas être lancé.
func _sleep_spell(c: Creature, t: Creature, sp: Dictionary, head: String, dice_expr: String, max_range: int) -> bool:
	if not _valid_enemy_target(c, t, max_range):
		return false
	var radius: int = sp["radius"]
	var cands := sleep_candidates(t.pos, radius)
	if cands.is_empty():
		say(Lang.f("Aucun ennemi à %d cases de %s ne peut être endormi (morts-vivants, créatures artificielles et dormeurs ne comptent pas).", [radius, t.name]))
		return false
	var roll := dice.roll(dice_expr)
	var pool: int = roll["total"]
	say(Lang.f("%s autour de %s : %s = %d PV endormis au plus.", [head, t.name, roll["text"], pool]))
	var asleep := 0
	for m in cands:
		if m.hp > pool:
			break
		pool -= m.hp
		_set_cond(m, sp["cond"], 0, "", c)
		asleep += 1
		say(Lang.f("  [color=%s]%s (%d PV) s'endort ![/color]", [C_GOOD, m.name, m.hp]))
	if asleep == 0:
		say(Lang.f("  [color=%s]Sans effet : %s a trop de PV (%d).[/color]", [C_MISS, cands[0].name, cands[0].hp]))
	return true


## Noms des états d'un groupe de créatures (« paralysé, à terre »).
func _cond_names_of(list: Array) -> String:
	var names: Array = []
	for c in list:
		for cid in c.conditions:
			if GameData.CONDITIONS[cid].get("good", false):
				continue
			var n: String = Lang.t(GameData.CONDITIONS[cid]["name"]).to_lower()
			if not names.has(n):
				names.append(n)
	return ", ".join(names)


## Présence terrifiante (dragon rouge adulte) : à son premier tour, les héros à 24 cases qui le
## voient font un JS de Sagesse DD 19 ou sont effrayés.
func _frightful_presence(m: Creature) -> void:
	m.uses["fright"] = 0
	say(Lang.f("[color=%s]%s pousse un rugissement terrifiant ![/color]", [C_FIGHT, m.name]))
	for h in conscious_heroes():
		if GameData.dist(m.pos, h.pos) <= 24 and dungeon.line_clear(m.pos, h.pos):
			inflict(h, {"id": "effraye", "save": "wis", "rounds": 10, "repeat": true}, 19, "wis", m)


## Largeur du cône de souffle : cosinus du demi-angle (un peu plus large que les 26,6° du SRD,
## pour qu'il remplisse bien la grille).
const BREATH_COS := 0.85


## Cases du cône de souffle de m dirigé vers aim (sans sa propre case), en vue de m.
func breath_cells(m: Creature, aim: Vector2i) -> Array:
	var br := m.breath()
	var out: Array = []
	if br.is_empty() or aim == m.pos:
		return out
	var reach: int = br["range"]
	var v := Vector2(aim - m.pos).normalized()
	for y in range(m.pos.y - reach, m.pos.y + reach + 1):
		for x in range(m.pos.x - reach, m.pos.x + reach + 1):
			var p := Vector2i(x, y)
			if p == m.pos or GameData.dist(m.pos, p) > reach or not dungeon.is_floor(p):
				continue
			if Vector2(p - m.pos).normalized().dot(v) < BREATH_COS:
				continue
			if dungeon.line_clear(m.pos, p):
				out.append(p)
	return out


## Héros (vivants, conscients ou à terre) pris dans le cône de souffle de m dirigé vers aim.
func breath_victims(m: Creature, aim: Vector2i) -> Array:
	var cells := breath_cells(m, aim)
	return living_heroes().filter(func(h): return cells.has(h.pos))


## Visée du souffle qui prend le plus de héros conscients ; {aim, count} (count 0 : aucune).
func best_breath(m: Creature) -> Dictionary:
	var best := {"aim": m.pos, "count": 0}
	if not m.breath_ready():
		return best
	for h in conscious_heroes():
		if GameData.dist(m.pos, h.pos) > int(m.breath()["range"]) or not dungeon.line_clear(m.pos, h.pos):
			continue
		var n := breath_victims(m, h.pos).filter(func(x): return x.is_conscious()).size()
		if n > int(best["count"]):
			best = {"aim": h.pos, "count": n}
	return best


## Souffle : un seul jet de dégâts ; chaque héros du cône fait son JS (moitié s'il le réussit).
func _breathe(m: Creature, aim: Vector2i) -> void:
	var br := m.breath()
	var victims := breath_victims(m, aim)
	m.uses["breath_spent"] = 1
	var dmg := dice.roll(br["dice"])
	var full: int = dmg["total"]
	var dc: int = br["dc"]
	sfx("explosion")
	_fx({"t": "cone", "id": m.id, "cells": breath_cells(m, aim)})
	say(Lang.f("[color=%s][b]%s crache son %s ![/b][/color] %s = %d dégâts (JS %s DD %d pour moitié)", [
		C_FIGHT, m.name, str(Lang.t(br["name"])).to_lower(), dmg["text"], full, Lang.t(GameData.ABILITY_SHORT[br["save"]]), dc]))
	for h in victims:
		if h.is_down():
			say(Lang.f("  %s, à terre, est pris dans le souffle.", [h.name]))
			_damage(h, full)
			continue
		var sv := saving_throw(h, br["save"], dc)
		var taken := _evade(h, br["save"], sv["ok"], full)
		say(Lang.f("  %s : %s — %d dégâts%s", [h.name, sv["text"], taken, Lang.t(" (dérobade)") if h.cls == "moine" and h.level >= 7 and br["save"] == "dex" else ""]))
		if taken > 0:
			_damage(h, taken)
		if game_over:
			return


## Début du tour d'un monstre qui a soufflé : 5 ou 6 au d6, son souffle est rechargé.
func _recharge_breath(m: Creature) -> void:
	if not m.uses.has("breath_spent"):
		return
	var r := dice.d(6)
	if r >= 5:
		m.uses.erase("breath_spent")
		say(Lang.f("[color=%s]%s reprend son souffle (d6 : %d) ![/color]", [C_FIGHT, m.name, r]))


func _heal(t: Creature, amount: int, prefix: String) -> void:
	var was_down := t.is_down()
	_fx({"t": "heal", "id": t.id, "pos": t.pos, "amount": amount})
	t.hp = mini(t.max_hp, maxi(t.hp, 0) + amount)
	if was_down:
		t.stable = false
		t.death_successes = 0
		t.death_failures = 0
	say(Lang.f("[color=%s]%s : +%d PV (%d/%d)%s[/color]", [C_GOOD, prefix, amount, t.hp, t.max_hp, Lang.t(" — se relève !") if was_down else ""]))


func gain_xp(h: Creature, amount: int) -> void:
	h.xp += amount
	while h.level < GameData.MAX_LEVEL and h.xp >= GameData.XP_THRESHOLDS[h.level]:
		_level_up(h)


func _level_up(h: Creature) -> void:
	h.level += 1
	sfx("niveau")
	var cd: Dictionary = GameData.CLASSES[h.cls]
	var gain := maxi(1, int(cd["hit_die"]) / 2 + 1 + h.mod("con")) + int(GameData.RACES[h.race].get("hp_per_level", 0)) + int(cd.get("hp_per_level", 0))
	h.max_hp += gain
	h.hp += gain
	var extra := ""
	var new_slots := GameData.slots_for(h.cls, h.level)
	if new_slots > h.slots_max:
		h.slots += new_slots - h.slots_max
		h.slots_max = new_slots
		extra += Lang.f(" Emplacements de sorts : %d.", [h.slots_max])
	if GameData.is_asi_level(h.cls, h.level):
		# +2 à la première caractéristique de la classe qui n'est pas déjà à 20.
		for ab in cd["priority"]:
			if int(h.abilities[ab]) < 20:
				h.abilities[ab] = mini(20, int(h.abilities[ab]) + 2)
				extra += Lang.f(" %s +2.", [Lang.t(GameData.ABILITY_LONG[ab])])
				break
	if h.cls == "barbare" and h.level == 5:
		h.speed += 2
	# Mouvement sans armure du moine : +2 cases au niveau 2, puis +1 aux niveaux 6, 10, 14 et 18.
	if h.cls == "moine" and h.level in [2, 6, 10, 14, 18]:
		h.speed += 2 if h.level == 2 else 1
	if h.cls == "druide" and h.level == 18:
		extra += Lang.t(" Sorts de la bête.")
	if h.cls == "barbare" and h.level == 20:
		for ab in ["str", "con"]:
			h.abilities[ab] = mini(24, int(h.abilities[ab]) + 4)
		extra += Lang.t(" Force et Constitution +4.")
	if h.level in [5, 11, 17] and h.spells().any(func(id): return int(GameData.SPELLS[id]["cost"]) == 0):
		extra += Lang.t(" Tours de magie renforcés !")
	if h.cls == "roublard" and h.level % 2 == 1:
		extra += Lang.f(" Attaque sournoise : %dd6.", [GameData.sneak_dice(h.level)])
	var feat = cd["features"].get(h.level)
	if feat != null:
		extra += " [i]%s[/i]" % GameData.feature_name(feat)
	var learned: Array = []
	for sp_id in h.spells():
		if GameData.learn_level(h.cls, sp_id) == h.level:
			learned.append(Lang.t(GameData.SPELLS[sp_id]["name"]))
	if not learned.is_empty():
		extra += Lang.f(" Nouveau(x) sort(s) : %s.", [", ".join(learned)])
	h.grant_new_features()
	say(Lang.f("[color=%s][b]%s passe au niveau %d ![/b] +%d PV max.%s[/color]", [C_GOLD, h.name, h.level, gain, extra]))


# ---------------------------------------------------------------- actions

## Point d'entrée unique. action = {type, peer, ...}. Retourne vrai si l'action a eu lieu.
func apply_action(a: Dictionary) -> bool:
	if game_over or victory or dungeon == null:
		return false
	var t: String = a.get("type", "")
	var peer: int = a.get("peer", 1)
	var ok := false
	# Toute autre action abandonne l'événement en attente (le déplacement le reprend s'il y a lieu).
	if t != "event":
		pending_event = {}
	match t:
		"move":
			ok = _act_move(a.get("dir", Vector2i.ZERO), peer)
		"attack":
			ok = _act_attack(int(a.get("target", -1)), peer)
		"spell":
			ok = _act_spell(str(a.get("spell", "")), int(a.get("target", -1)), int(a.get("actor", -1)), peer)
		"potion":
			ok = _act_potion(int(a.get("target", -1)), int(a.get("actor", -1)), peer)
		"scroll":
			ok = _act_scroll(str(a.get("item", "")), int(a.get("target", -1)), int(a.get("actor", -1)), peer)
		"wand":
			ok = _act_wand(int(a.get("target", -1)), int(a.get("actor", -1)), peer)
		"dodge":
			ok = _act_dodge(bool(a.get("bonus", false)), peer)
		"wild_shape":
			ok = _act_wild_shape(peer)
		"inspire":
			ok = _act_inspire(int(a.get("target", -1)), peer)
		"quicken":
			ok = _act_quicken(peer)
		"martial":
			ok = _act_martial(int(a.get("target", -1)), bool(a.get("flurry", false)), peer)
		"stun":
			ok = _act_stun(peer)
		"dash":
			ok = _act_dash(bool(a.get("bonus", false)), peer)
		"disengage":
			ok = _act_disengage(bool(a.get("bonus", false)), peer)
		"rage":
			ok = _act_rage(peer)
		"reckless":
			ok = _act_reckless(peer)
		"smite":
			ok = _act_smite(peer)
		"lay_on_hands":
			ok = _act_lay_on_hands(int(a.get("target", -1)), int(a.get("actor", -1)), peer)
		"second_wind":
			ok = _act_second_wind(int(a.get("actor", -1)), peer)
		"surge":
			ok = _act_surge(peer)
		"turn_undead":
			ok = _act_turn_undead(peer)
		"end_turn":
			ok = _act_end_turn(peer)
		"rest":
			ok = _act_rest()
		"descend":
			ok = _act_descend()
		"return_home":
			ok = _act_return_home()
		"search":
			ok = _act_search()
		"disarm":
			ok = _act_disarm()
		"event":
			ok = _act_event(str(a.get("choice", "")))
		"cycle_leader":
			ok = _act_cycle_leader()
		"equip":
			ok = _act_equip(int(a.get("actor", -1)), int(a.get("index", -1)))
		"unequip":
			ok = _act_unequip(int(a.get("actor", -1)), str(a.get("slot", "")))
	if ok:
		_action_sound(t, a)
	if ok and mode == COMBAT:
		_check_combat_end()
	if ok and boss_looted and not victory and not game_over and mode == EXPLORE and contract_done():
		_win()
	return ok


func _action_sound(t: String, a: Dictionary) -> void:
	match t:
		"move":
			if mode == EXPLORE:
				sfx("pas")
		"spell", "scroll", "wand":
			var kind: String = GameData.SPELLS.get(_action_spell(a), {}).get("kind", "")
			match kind:
				"heal", "heal_all":
					sfx("soin")
				"revive":
					sfx("sacre")
				"area", "blast":
					sfx("explosion")
				_:
					sfx("sort")
		"potion":
			sfx("potion")
		"second_wind", "lay_on_hands":
			sfx("soin")
		"turn_undead", "smite":
			sfx("sacre")
		"rest":
			sfx("repos")
		"descend":
			sfx("escalier")
		"equip", "unequip":
			sfx("equiper")


## Sort lancé par une action "spell", "scroll" ou "wand" ("" sinon).
func _action_spell(a: Dictionary) -> String:
	match str(a.get("type", "")):
		"spell":
			return str(a.get("spell", ""))
		"scroll":
			return str(GameData.ITEMS.get(str(a.get("item", "")), {}).get("spell", ""))
		"wand":
			var c := get_creature(int(a.get("actor", -1)))
			if c != null and c.equipment.get("baguette") != null:
				return str(GameData.ITEMS[c.equipment["baguette"]["id"]]["spell"])
	return ""


## Le héros dont c'est le tour, s'il appartient bien au joueur qui envoie l'action.
func _turn_hero(peer: int) -> Creature:
	if mode != COMBAT:
		return null
	var c := current_actor()
	if c == null or not c.is_hero or not c.is_conscious() or c.owner_peer != peer:
		return null
	return c


## Héros qui agit hors combat : celui demandé s'il est valide, sinon le chef.
func _explore_actor(actor_id: int) -> Creature:
	var c := get_creature(actor_id) if actor_id >= 0 else null
	if c == null or not c.is_hero or not c.is_conscious():
		c = leader()
	return c


func _act_move(dir: Vector2i, peer: int) -> bool:
	if dir == Vector2i.ZERO or absi(dir.x) > 1 or absi(dir.y) > 1:
		return false
	if mode == EXPLORE:
		var lead := leader()
		if lead == null or not can_step(lead.pos, dir):
			return false
		var to := lead.pos + dir
		if known_trap(to):
			say(Lang.f("Un piège est repéré ici (%s) : contournez-le, ou désamorcez-le [b][N][/b].", [Lang.t(GameData.TRAPS[trap_at(to)["kind"]]["name"]).to_lower()]))
			return false
		var occ := creature_at(to)
		if occ != null and not occ.is_hero:
			say(Lang.f("[color=%s]%s tombe nez à nez avec %s ![/color]", [C_FIGHT, lead.name, occ.name]))
			occ.awake = true
			_wake_neighbours([occ])
			start_combat()
			return true
		var old: Array = []
		for h in living_heroes():
			old.append(h.pos)
		if occ != null:
			occ.pos = lead.pos
			lead.pos = to
		else:
			lead.pos = to
			_follow(old)
		_after_hero_moved(lead)
		if not game_over:
			_check_event(lead)
		return true
	var c := _turn_hero(peer)
	if c == null or not can_step(c.pos, dir):
		return false
	var dest := c.pos + dir
	var other := creature_at(dest)
	if other != null and not other.is_hero:
		var melee := _melee_attack(c)
		if melee.is_empty():
			return false
		return _perform_attack(c, other, melee)
	if c.has_cond("entrave"):
		say(Lang.f("%s est entravé et ne peut pas se déplacer.", [c.name]))
		return false
	if _fear_blocks(c, dest):
		say(Lang.f("%s est effrayé par %s et ne peut pas s'en approcher.", [c.name, fear_source(c).name]))
		return false
	if c.moves_left <= 0:
		return false
	if known_trap(dest):
		say(Lang.f("Un piège est repéré ici (%s) : %s refuse d'y marcher.", [Lang.t(GameData.TRAPS[trap_at(dest)["kind"]]["name"]).to_lower(), c.name]))
		return false
	if not _provoke(c, c.pos, dest):
		# Arrêté net par une attaque d'opportunité : inconscient ou paralysé, son tour s'achève.
		if not game_over and (not c.is_conscious() or c.is_incapacitated()):
			_next_turn()
		return true
	c.moves_left -= 1
	if other != null:
		# On peut traverser la case d'un allié : les deux échangent leur place.
		other.pos = c.pos
	c.pos = dest
	_after_hero_moved(c)
	# Tombé dans un piège pendant son tour : son tour s'achève.
	if mode == COMBAT and not game_over and not c.is_conscious() and current_actor() == c:
		_next_turn()
	return true


## En exploration, les membres du groupe suivent le chef à la file : chacun va vers l'ancienne case
## de celui qui le précède. Après un combat, l'ordre de marche est mélangé : un suiveur peut donc
## échanger sa place avec un allié (sauf le chef), et un retardataire fait deux pas pour rattraper.
func _follow(old: Array) -> void:
	var hs := living_heroes()
	for i in range(1, hs.size()):
		var f: Creature = hs[i]
		var target: Vector2i = old[i - 1]
		var late := false
		for n in 2:
			if f.pos == target:
				break
			var path := find_path(f.pos, target, false, true, f.team)
			if path.is_empty():
				break
			if n == 0:
				late = path.size() >= 2
			elif not late:
				break
			var step: Vector2i = path[0]
			if known_trap(step):
				break
			var other := creature_at(step)
			if other != null:
				if not other.is_hero or other == hs[0]:
					break
				other.pos = f.pos
			f.pos = step
			_check_trap(f)
			if game_over:
				return


func _after_hero_moved(c: Creature) -> void:
	_check_trap(c)
	if game_over:
		return
	for ch in chests:
		if ch["pos"] == c.pos and not ch["opened"]:
			ch["opened"] = true
			_loot(c, ch.get("secret", false))
			if ch.get("relic", false) and not contract.is_empty() and not contract["relic"]:
				contract["relic"] = true
				_contract_fulfilled(Lang.f("%s trouve la relique au fond du coffre.", [c.name]))
	if mode == EXPLORE and dungeon.get_tile(c.pos) == Dungeon.STAIRS:
		say(Lang.t("Un escalier s'enfonce vers l'étage suivant. [b][Entrée][/b] pour descendre."))
	update_visibility()
	check_threats()


## Coffre ouvert par c. Le coffre d'une salle secrète (rich) contient deux fois plus d'or et
## toujours un objet, magique deux fois plus souvent.
func _loot(c: Creature, rich: bool = false) -> void:
	sfx("coffre")
	var g: int = roundi(int(dice.roll("2d10")["total"]) * 5 * depth * diff_rule("gold") * (2 if rich else 1))
	gold += g
	var msg := Lang.f("%s ouvre un coffre%s : %d pièces d'or", [c.name, Lang.t(" caché") if rich else "", g])
	if rich:
		var it := _random_unique(UNIQUE_CHANCE_SECRET)
		if not it.is_empty():
			msg += Lang.t(" et un objet unique")
		else:
			var magic := float(diff_rule("magic")) * 2.0
			it = _random_item(dice.rng.randf() < magic)
		loot.append(it)
		msg += Lang.f(" et : %s (%s) — [I] pour l'équiper", [GameData.item_name(it), GameData.item_stats(it)])
		say("[color=%s]%s.[/color]" % [C_GOLD, msg])
		return
	var r := dice.rng.randf()
	if r < 0.30:
		potions += 1
		msg += Lang.t(" et une potion de soins")
	elif r < 0.42:
		var sid := _random_scroll()
		scrolls[sid] = int(scrolls.get(sid, 0)) + 1
		msg += Lang.f(" et un %s (%s)", [Lang.t(GameData.ITEMS[sid]["name"]).to_lower(), ", ".join(GameData.scroll_classes(sid))])
	elif r < 0.85:
		var it := _random_item(r >= 0.85 - float(diff_rule("magic")))
		loot.append(it)
		msg += Lang.f(" et : %s (%s) — [I] pour l'équiper", [GameData.item_name(it), GameData.item_stats(it)])
	say("[color=%s]%s.[/color]" % [C_GOLD, msg])


## Objets uniques encore libres à cette profondeur : ni à la guilde, ni dans le sac, ni portés.
func free_uniques() -> Array:
	var taken: Array = owned_uniques.duplicate()
	for it in loot:
		taken.append(it["id"])
	for h in heroes():
		for slot in h.equipment:
			if h.equipment[slot] != null:
				taken.append(h.equipment[slot]["id"])
	return GameData.unique_ids().filter(func(id): return not taken.has(id) and depth >= int(GameData.ITEMS[id].get("min_depth", 1)))


## Un objet unique libre, avec cette chance ({} sinon).
func _random_unique(chance: float) -> Dictionary:
	var free := free_uniques()
	if free.is_empty() or dice.rng.randf() >= chance:
		return {}
	return GameData.new_item(free[dice.rng.randi_range(0, free.size() - 1)])


## Parchemin aléatoire parmi ceux qu'on trouve à cette profondeur.
func _random_scroll() -> String:
	var ids: Array = GameData.scroll_ids().filter(func(id): return depth >= int(GameData.ITEMS[id].get("min_depth", 1)))
	return ids[dice.rng.randi_range(0, ids.size() - 1)]


## Objet aléatoire : équipement ordinaire, ou magique (+1, +2 dans les profondeurs), ou objet
## merveilleux (amulette, anneau, cape, baguette) selon la profondeur.
func _random_item(magic: bool) -> Dictionary:
	if magic and dice.rng.randf() < 0.35:
		var wondrous: Array = []
		for id in GameData.ITEMS:
			var d: Dictionary = GameData.ITEMS[id]
			if d.get("wondrous", false) and depth >= int(d.get("min_depth", 1)):
				wondrous.append(id)
		var wid: String = wondrous[dice.rng.randi_range(0, wondrous.size() - 1)]
		if wid == "amulette":
			return {"id": "amulette", "bonus": dice.rng.randi_range(0, _max_bonus() - 1)}
		return GameData.new_item(wid)
	var ids: Array = []
	for id in GameData.ITEMS:
		var d: Dictionary = GameData.ITEMS[id]
		if d.get("shop", true) and d["slot"] != "parchemin" and (magic or int(d["price"]) <= 100 * depth):
			ids.append(id)
	var id: String = ids[dice.rng.randi_range(0, ids.size() - 1)]
	var bonus := 0
	if magic:
		bonus = 1
		while bonus < _max_bonus() and dice.rng.randf() < 0.4:
			bonus += 1
	return {"id": id, "bonus": bonus}


## Bonus magique maximal trouvé à cette profondeur (+1, +2 dès 4, +3 dès 11).
func _max_bonus() -> int:
	return mini(3, (3 if depth >= 11 else (2 if depth >= 4 else 1)) + int(diff_rule("bonus_step")))


func _act_attack(target_id: int, peer: int) -> bool:
	var c := _turn_hero(peer)
	var t := get_creature(target_id)
	if c == null or t == null or t.is_hero or t.dead:
		return false
	var atk := best_attack(c, t)
	if atk.is_empty():
		say(Lang.f("%s est hors de portée de %s.", [t.name, c.name]))
		return false
	return _perform_attack(c, t, atk)


## Le sort de c peut-il atteindre t : à max_range cases au plus, sans mur entre eux (ligne de
## tir) ? Même règle pour le jeu et pour l'interface (cibles proposées, sorts grisés).
func spell_reaches(c: Creature, t: Creature, max_range: int) -> bool:
	return GameData.dist(c.pos, t.pos) <= max_range and dungeon.line_clear(c.pos, t.pos)


func _valid_enemy_target(c: Creature, t: Creature, max_range: int) -> bool:
	if t == null or t.is_hero or t.dead or not visible_tiles.has(t.pos):
		say(Lang.t("Choisissez d'abord une cible visible (clic sur un monstre ou [Tab])."))
		return false
	if not spell_reaches(c, t, max_range):
		say(Lang.f("%s est hors de portée.", [t.name]))
		return false
	return true


## source : "" (sort connu, emplacements), "scroll" (parchemin) ou "wand" (baguette) : ni
## emplacement ni limite par repos, pas d'Évocation renforcée.
func _act_spell(spell_id: String, target_id: int, actor_id: int, peer: int, source: String = "") -> bool:
	if not GameData.SPELLS.has(spell_id):
		return false
	var sp: Dictionary = GameData.SPELLS[spell_id]
	var kind: String = sp["kind"]
	var c: Creature = _turn_hero(peer) if mode == COMBAT else _explore_actor(actor_id)
	if c == null or (source == "" and not c.spells().has(spell_id)):
		return false
	if c.wild_shape and c.level < 18:
		say(Lang.f("%s, sous forme de bête, ne peut pas lancer de sort.", [c.name]))
		return false
	var supportive := kind in ["heal", "heal_all", "revive", "cure", "stabilize", "buff"]
	if mode == EXPLORE and not supportive:
		say(Lang.t("Aucun ennemi en vue."))
		return false
	if mode == COMBAT and sp.get("explore_only", false):
		say(Lang.f("%s demande trop de temps pour être lancé en plein combat.", [Lang.t(sp["name"])]))
		return false
	var cost := c.spell_cost(spell_id) if source == "" else 0
	var arcanum := source == "" and GameData.is_arcanum(spell_id)
	if arcanum and c.uses_left(spell_id) <= 0:
		say(Lang.f("%s a déjà lancé %s depuis le dernier repos.", [c.name, Lang.t(sp["name"])]))
		return false
	if c.slots < cost:
		say(Lang.f("%s n'a plus assez de réserve de sorts (coût %d ; reposez-vous).", [c.name, cost]))
		return false
	# Sort accéléré (ensorceleur) : un sort d'une action se lance en action bonus.
	var quick: bool = mode == COMBAT and c.quickened and source == "" and not sp.get("bonus", false)
	var is_bonus: bool = sp.get("bonus", false) or quick
	if mode == COMBAT:
		if is_bonus and c.bonus_used:
			say(Lang.f("%s a déjà utilisé son action bonus.", [c.name]))
			return false
		if not is_bonus and c.action_used:
			say(Lang.f("%s a déjà utilisé son action.", [c.name]))
			return false
	var t := get_creature(target_id)
	var max_range: int = sp["range"]
	var dice_expr: String = sp.get("dice", "0")
	if int(sp["cost"]) == 0 and not sp.get("beams", false):
		dice_expr = GameData.cantrip_dice(dice_expr, c.level)
	# Évocation renforcée (magicien 10+) : + INT aux dégâts des sorts.
	var dmg_bonus := c.spell_mod() if c.cls == "magicien" and c.level >= 10 and source == "" else 0
	# Affinité élémentaire (ensorceleur 6+) : + CHA aux dégâts des sorts de feu.
	if c.cls == "ensorceleur" and c.level >= 6 and source == "" and GameData.FIRE_SPELLS.has(spell_id):
		dmg_bonus += c.mod("cha")
	# Décharge déchirante (occultiste 2+) : + CHA aux dégâts de chaque rayon.
	if spell_id == "decharge_occulte" and c.cls == "occultiste" and c.level >= 2:
		dmg_bonus += c.mod("cha")
	var head := Lang.f("%s lance [b]%s[/b]%s", [c.name, Lang.t(sp["name"]), Lang.t(" (accéléré)") if quick else ""])
	if source == "scroll":
		head = Lang.f("%s lit un parchemin : [b]%s[/b]", [c.name, Lang.t(sp["name"])])
	elif source == "wand":
		head = Lang.f("%s brandit sa baguette : [b]%s[/b]", [c.name, Lang.t(sp["name"])])
	match kind:
		"heal":
			if t == null or not t.is_hero or t.dead:
				return false
			if GameData.dist(c.pos, t.pos) > max_range:
				say(Lang.f("%s est trop loin pour %s.", [t.name, Lang.t(sp["name"])]))
				return false
			if t.hp >= t.max_hp:
				say(Lang.f("%s est déjà en pleine forme.", [t.name]))
				return false
			var h := _heal_roll(c, sp, dice_expr)
			_heal(t, h["total"], Lang.f("%s sur %s : %s", [head, t.name, h["text"]]))
		"heal_all":
			var allies: Array = []
			for h in living_heroes():
				if GameData.dist(c.pos, h.pos) <= max_range and h.hp < h.max_hp:
					allies.append(h)
			if allies.is_empty():
				say(Lang.f("Personne n'a besoin de soins à %d cases ou moins.", [max_range]))
				return false
			say("%s." % head)
			for h in allies:
				var r := _heal_roll(c, sp, dice_expr)
				_heal(h, r["total"], "  %s : %s" % [h.name, r["text"]])
		"revive":
			if t == null or not t.is_hero or not t.dead:
				say(Lang.t("Choisissez un héros mort à ramener à la vie."))
				return false
			_revive(t, c)
			say(Lang.f("[color=%s]%s sur %s : il revient à la vie avec 1 PV ![/color]", [C_GOOD, head, t.name]))
		"cure":
			if t == null or not t.is_hero or t.dead:
				say(Lang.t("Choisissez un allié à soigner."))
				return false
			if GameData.dist(c.pos, t.pos) > max_range:
				say(Lang.f("%s doit être au contact de %s pour %s.", [c.name, t.name, Lang.t(sp["name"])]))
				return false
			var cured: Array = []
			for cid in sp["cures"]:
				if t.has_cond(cid):
					t.conditions.erase(cid)
					cured.append(Lang.t(GameData.CONDITIONS[cid]["name"]).to_lower())
			if cured.is_empty():
				say(Lang.f("%s n'est ni empoisonné, ni paralysé, ni aveuglé.", [t.name]))
				return false
			say(Lang.f("[color=%s]%s sur %s : n'est plus %s ![/color]", [C_GOOD, head, t.name, ", ".join(cured)]))
		"stabilize":
			if t == null or not t.is_down():
				say(Lang.t("Choisissez un allié inconscient (0 PV) à stabiliser."))
				return false
			if GameData.dist(c.pos, t.pos) > max_range:
				say(Lang.f("%s doit être au contact de %s pour %s.", [c.name, t.name, Lang.t(sp["name"])]))
				return false
			if t.stable:
				say(Lang.f("%s est déjà stabilisé.", [t.name]))
				return false
			t.stable = true
			say(Lang.f("[color=%s]%s sur %s : stabilisé, il ne fait plus de jets contre la mort.[/color]", [C_GOOD, head, t.name]))
		"buff":
			if t == null or not t.is_hero or not t.is_conscious():
				say(Lang.t("Choisissez un allié conscient."))
				return false
			if GameData.dist(c.pos, t.pos) > max_range:
				say(Lang.f("%s doit être au contact de %s pour %s.", [c.name, t.name, Lang.t(sp["name"])]))
				return false
			var bid: String = sp["buff"]
			if t.has_cond(bid):
				say(Lang.f("%s bénéficie déjà de %s.", [t.name, Lang.t(sp["name"])]))
				return false
			# Un seul allié à la fois : l'effet quitte l'allié qui le tenait de ce lanceur.
			for h in heroes():
				if h.has_cond(bid) and int(h.conditions[bid].get("src", -1)) == c.id:
					h.conditions.erase(bid)
			_set_cond(t, {"id": bid, "rounds": 10}, 0, "", c)
			say(Lang.f("[color=%s]%s sur %s : %s[/color]", [C_GOOD, head, t.name, Lang.t(GameData.CONDITIONS[bid]["desc"])]))
		"attack":
			if not _valid_enemy_target(c, t, max_range):
				return false
			var rays: int = sp.get("rays", 1)
			if sp.get("beams", false):
				rays = 1 + int(c.level >= 5) + int(c.level >= 11) + int(c.level >= 17)
			for i in rays:
				if t == null or t.dead:
					t = _next_spell_target(c, max_range)
					if t == null:
						break
				_spell_attack(c, t, head, dice_expr, dmg_bonus, sp)
		"auto":
			if not _valid_enemy_target(c, t, max_range):
				return false
			var total := dmg_bonus
			var parts: Array = []
			for i in int(sp["darts"]):
				var dart := dice.roll(dice_expr)
				total += int(dart["total"])
				parts.append(dart["text"])
			if dmg_bonus > 0:
				parts.append(str(dmg_bonus))
			say(Lang.f("%s sur %s : %s = [color=%s]%d dégâts[/color]", [head, t.name, " + ".join(parts), C_DMG, total]))
			_damage(t, total)
		"save":
			if not _valid_enemy_target(c, t, max_range):
				return false
			var why := spell_target_reason(sp, t)
			if why != "":
				say(why)
				return false
			var save_ab: String = sp["save"]
			var cond: Dictionary = sp.get("cond", {})
			if not sp.has("dice") and sp.get("no_save", false):
				# Sans jet de sauvegarde (Mot de pouvoir étourdissant).
				say(Lang.f("%s sur %s — [color=%s]%s ![/color]", [head, t.name, C_GOOD, Lang.t(GameData.CONDITIONS[cond["id"]]["name"])]))
				_set_cond(t, cond, _spell_dc(c), save_ab, c)
			elif not sp.has("dice"):
				# Sort sans dégâts : seulement l'état (Immobilisation...).
				var svc := saving_throw(t, save_ab, _spell_dc(c), cond["id"])
				var lab := Lang.f("%s sur %s : %s contre DD %d", [head, t.name, svc["text"], _spell_dc(c)])
				if svc["ok"]:
					say(Lang.f("%s — [color=%s]réussi, aucun effet[/color]", [lab, C_MISS]))
				else:
					say(Lang.f("%s — [color=%s]raté : %s ![/color]", [lab, C_GOOD, Lang.t(GameData.CONDITIONS[cond["id"]]["name"])]))
					_set_cond(t, cond, _spell_dc(c), save_ab, c)
			else:
				_save_spell_damage(c, t, sp, head, dice_expr, dmg_bonus)
		"area", "blast":
			if not _area_spell(c, t, sp, kind, head, dice_expr, dmg_bonus, max_range):
				return false
		"sleep":
			if not _sleep_spell(c, t, sp, head, dice_expr, max_range):
				return false
		"mark":
			if not _valid_enemy_target(c, t, max_range):
				return false
			if c.marked_id == t.id:
				say(Lang.f("%s est déjà marqué.", [t.name]))
				return false
			c.marked_id = t.id
			if spell_id == "malefice":
				say(Lang.f("%s sur %s : chaque coup de %s (arme ou sort) lui inflige 1d6 dégâts nécrotiques de plus jusqu'à la fin du combat.", [head, t.name, c.name]))
			else:
				say(Lang.f("%s sur %s : chaque coup d'arme de %s lui inflige 1d6 dégâts de plus jusqu'à la fin du combat.", [head, t.name, c.name]))
		"kill":
			if not _valid_enemy_target(c, t, max_range):
				return false
			var why_k := spell_target_reason(sp, t)
			if why_k != "":
				say(why_k)
				return false
			say(Lang.f("[color=%s]%s sur %s : il s'effondre, mort ![/color]", [C_GOOD, head, t.name]))
			_damage(t, t.hp)
		_:
			return false
	c.slots -= cost
	if arcanum:
		c.uses[spell_id] = c.uses_left(spell_id) - 1
	if quick:
		c.quickened = false
		c.uses["sorcery"] = c.uses_left("sorcery") - 2
	if mode == COMBAT:
		if is_bonus:
			c.bonus_used = true
		else:
			c.action_used = true
	return true


## DD des sorts de c, ou DD fixe de la baguette qu'il utilise.
func _spell_dc(c: Creature) -> int:
	return _dc_override if _dc_override > 0 else c.spell_dc()


## Lit un parchemin (clé d'objet) : lance son sort sans emplacement, puis le parchemin disparaît.
func _act_scroll(item_id: String, target_id: int, actor_id: int, peer: int) -> bool:
	if not GameData.ITEMS.has(item_id) or GameData.ITEMS[item_id]["slot"] != "parchemin":
		return false
	var c: Creature = _turn_hero(peer) if mode == COMBAT else _explore_actor(actor_id)
	if c == null:
		return false
	if int(scrolls.get(item_id, 0)) <= 0:
		say(Lang.f("Le groupe n'a plus de %s.", [Lang.t(GameData.ITEMS[item_id]["name"]).to_lower()]))
		return false
	if not GameData.can_use(c.cls, item_id):
		say(Lang.f("Seul un %s peut lire ce parchemin.", [Lang.t(" ou un ").join(GameData.scroll_classes(item_id))]))
		return false
	if not _act_spell(GameData.ITEMS[item_id]["spell"], target_id, c.id, peer, "scroll"):
		return false
	scrolls[item_id] = int(scrolls[item_id]) - 1
	if int(scrolls[item_id]) <= 0:
		scrolls.erase(item_id)
	return true


## Utilise la baguette du héros : lance son sort (une charge, DD de la baguette s'il en a un).
func _act_wand(target_id: int, actor_id: int, peer: int) -> bool:
	var c: Creature = _turn_hero(peer) if mode == COMBAT else _explore_actor(actor_id)
	if c == null:
		return false
	var wand = c.equipment.get("baguette")
	if wand == null:
		say(Lang.f("%s n'a pas de baguette.", [c.name]))
		return false
	var d: Dictionary = GameData.ITEMS[wand["id"]]
	if int(wand.get("charges", d["charges"])) <= 0:
		say(Lang.f("La %s de %s n'a plus de charge (reposez-vous).", [Lang.t(d["name"]).to_lower(), c.name]))
		return false
	_dc_override = int(d.get("dc", -1))
	var ok := _act_spell(d["spell"], target_id, c.id, peer, "wand")
	_dc_override = -1
	if ok:
		wand["charges"] = int(wand.get("charges", d["charges"])) - 1
	return ok


## Sort à une cible qui inflige des dégâts : JS pour moitié (half) ou pour rien.
func _save_spell_damage(c: Creature, t: Creature, sp: Dictionary, head: String, dice_expr: String, dmg_bonus: int) -> void:
	var save_ab: String = sp["save"]
	var svr := saving_throw(t, save_ab, _spell_dc(c))
	var dmg := dice.roll(dice_expr, false, dmg_bonus)
	var full: int = maxi(1, dmg["total"])
	var label := Lang.f("%s sur %s : %s contre DD %d", [head, t.name, svr["text"], _spell_dc(c)])
	if svr["ok"]:
		if sp.get("half", false):
			say(Lang.f("%s — [color=%s]réussi, moitié des dégâts[/color] : %d", [label, C_MISS, full / 2]))
			if full / 2 > 0:
				_damage(t, full / 2)
		else:
			say(Lang.f("%s — [color=%s]réussi, aucun effet[/color]", [label, C_MISS]))
	else:
		say(Lang.f("%s — [color=%s]raté ![/color] Dégâts %s = %d", [label, C_DMG, dmg["text"], full]))
		_damage(t, full)
		var cond: Dictionary = sp.get("cond", {})
		if not cond.is_empty() and t.is_conscious() and immunity(t, cond["id"]) == "":
			_set_cond(t, cond, _spell_dc(c), save_ab, c)
			say("  %s : %s." % [t.name, Lang.t(GameData.CONDITIONS[cond["id"]]["name"]).to_lower()])


## Sort de zone (autour du lanceur ou de la cible) : dégâts (moitié si JS réussi) et/ou état pour
## ceux qui ratent. Retourne faux si le sort ne peut pas être lancé.
func _area_spell(c: Creature, t: Creature, sp: Dictionary, kind: String, head: String, dice_expr: String, dmg_bonus: int, max_range: int) -> bool:
	var radius: int = sp["radius"]
	var center := c.pos
	if kind == "blast":
		if not _valid_enemy_target(c, t, max_range):
			return false
		center = t.pos
	var victims: Array = []
	for m in monsters():
		if GameData.dist(center, m.pos) <= radius and dungeon.line_clear(center, m.pos):
			victims.append(m)
	if victims.is_empty():
		say(Lang.f("Aucun ennemi à %d cases ou moins pour %s.", [radius, Lang.t(sp["name"])]))
		return false
	if sp.has("max_targets") and victims.size() > int(sp["max_targets"]):
		victims.sort_custom(func(a, b): return GameData.dist(center, a.pos) < GameData.dist(center, b.pos))
		victims = victims.slice(0, int(sp["max_targets"]))
	var save_ab: String = sp["save"]
	var dc := _spell_dc(c)
	var cond: Dictionary = sp.get("cond", {})
	var cname: String = Lang.t(GameData.CONDITIONS[cond["id"]]["name"]) if not cond.is_empty() else ""
	var has_dmg := sp.has("dice")
	var full := 0
	if has_dmg:
		var dmg := dice.roll(dice_expr, false, dmg_bonus)
		full = dmg["total"]
		say(Lang.f("%s : %s = %d dégâts (JS %s DD %d pour moitié)", [head, dmg["text"], full, Lang.t(GameData.ABILITY_SHORT[save_ab]), dc]))
	else:
		say(Lang.f("%s : JS %s DD %d ou %s", [head, Lang.t(GameData.ABILITY_SHORT[save_ab]), dc, cname.to_lower()]))
	for m in victims:
		# Sort sans dégâts : le seigneur du donjon résiste mieux à l'état (avantage).
		var sv := saving_throw(m, save_ab, dc, "" if has_dmg or cond.is_empty() else cond["id"])
		var line := "  %s : %s" % [m.name, sv["text"]]
		if has_dmg:
			var taken := full if not sv["ok"] else full / 2
			line += Lang.f(" — %d dégâts", [taken])
			say(line)
			if taken > 0:
				_damage(m, taken)
		else:
			say(line + (Lang.t(" — résiste") if sv["ok"] else Lang.f(" — [color=%s]%s ![/color]", [C_GOOD, cname])))
		if not sv["ok"] and not cond.is_empty() and m.is_conscious():
			var why := immunity(m, cond["id"])
			if why != "":
				say("  " + why)
			else:
				if has_dmg:
					say(Lang.f("  [color=%s]%s : %s ![/color]", [C_GOOD, m.name, cname]))
				_set_cond(m, cond, dc, save_ab, c)
	return true


## Jet d'attaque d'un sort (un rayon). sp.cond : état infligé à la cible touchée qui rate son JS.
func _spell_attack(c: Creature, t: Creature, head: String, dice_expr: String, dmg_bonus: int, sp: Dictionary = {}) -> void:
	var d := GameData.dist(c.pos, t.pos)
	var cm := _cond_modifiers(c, t, d)
	# Une attaque de sort à distance a le désavantage au contact d'un ennemi (pas Poigne électrique).
	var r := _d20(c, cm["adv"], cm["dis"] or (int(sp.get("range", 99)) > 1 and _enemy_adjacent(c)))
	var nat: int = r["nat"]
	var to_hit := c.prof() + c.spell_mod()
	var total := nat + to_hit
	var crit := nat == 20
	var insp := _inspiration(c)
	total += insp
	var line := Lang.f("%s sur %s : %s%s%s = %d contre CA %d", [head, t.name, r["text"], GameData.signed(to_hit), Lang.t(" +%d (inspiration)") % insp if insp > 0 else "", total, t.ac()])
	if nat == 1 or (not crit and total < t.ac()):
		say(line + Lang.f(" — [color=%s]raté[/color]", [C_MISS]))
		_fx({"t": "miss", "id": t.id, "pos": t.pos})
		return
	var dmg := dice.roll(dice_expr, crit, dmg_bonus)
	var amount: int = maxi(1, dmg["total"])
	var dtext: String = dmg["text"]
	# Maléfice : 1d6 nécrotiques de plus à chaque sort qui touche la cible maudite.
	if c.cls == "occultiste" and c.marked_id == t.id:
		var hx := dice.roll("1d6", crit)
		amount += int(hx["total"])
		dtext += Lang.f(" + maléfice %s", [hx["text"]])
	say(line + Lang.f(" — [color=%s]%s ![/color] Dégâts %s = %d", [C_DMG, Lang.t("CRITIQUE") if crit else Lang.t("touché"), dtext, amount]))
	_damage(t, amount, crit)
	var cond: Dictionary = sp.get("cond", {})
	if not cond.is_empty() and t.is_conscious():
		inflict(t, cond, _spell_dc(c), str(cond["save"]), c)
	if sp.get("no_reaction", false) and t.is_conscious():
		t.reaction_used = true
		say(Lang.f("  %s ne peut plus réagir jusqu'à son prochain tour.", [t.name]))
	if int(sp.get("chill", 0)) > 0 and t.is_conscious():
		_set_cond(t, {"id": "transi", "rounds": 1}, 0, "", c)
		say(Lang.f("  %s est transi : %d cases de déplacement en moins à son prochain tour.", [t.name, int(sp["chill"])]))


## Ennemi visible le plus proche à portée (rayons suivants quand la cible est tombée).
func _next_spell_target(c: Creature, max_range: int) -> Creature:
	var best: Creature = null
	for m in monsters():
		if not visible_tiles.has(m.pos) or not dungeon.line_clear(c.pos, m.pos):
			continue
		var d := GameData.dist(c.pos, m.pos)
		if d <= max_range and (best == null or d < GameData.dist(c.pos, best.pos)):
			best = m
	return best


## Soins d'un sort : dés + modificateur, + 2 + niveau du sort (Disciple de la vie du clerc),
## dés au maximum avec la Guérison suprême (clerc 17+).
func _heal_roll(c: Creature, sp: Dictionary, dice_expr: String) -> Dictionary:
	var p := Dice.parse(dice_expr)
	var flat_spell := int(p["count"]) == 0   # Guérison, Guérison de groupe : montant fixe
	var bonus := 0 if flat_spell else c.spell_mod()
	if c.cls == "clerc":
		bonus += 2 + int(sp["cost"])
	if c.cls == "clerc" and c.level >= 17 and not flat_spell:
		var mx := int(p["count"]) * int(p["sides"]) + int(p["mod"]) + bonus
		return {"total": maxi(1, mx), "text": Lang.f("%s au maximum = %d", [dice_expr, mx])}
	var h := dice.roll(dice_expr, false, bonus)
	return {"total": maxi(1, int(h["total"])), "text": h["text"]}


## Ramène un héros mort à la vie près du lanceur.
func _revive(t: Creature, caster: Creature) -> void:
	t.dead = false
	t.hp = 1
	t.conditions.clear()
	t.stable = false
	t.death_successes = 0
	t.death_failures = 0
	var occ := _occupied()
	for cell in _cells_near(caster.pos, 12):
		if not occ.has(cell):
			t.pos = cell
			break
	_reset_turn(t)
	if mode == COMBAT and not order.has(t.id):
		order.append(t.id)


func _act_potion(target_id: int, actor_id: int, peer: int) -> bool:
	if potions <= 0:
		say(Lang.t("Le groupe n'a plus de potion de soins."))
		return false
	var c: Creature = _turn_hero(peer) if mode == COMBAT else _explore_actor(actor_id)
	if c == null:
		return false
	if mode == COMBAT and c.action_used:
		say(Lang.f("%s a déjà utilisé son action.", [c.name]))
		return false
	var t := get_creature(target_id)
	if t == null:
		t = c
	if not t.is_hero or t.dead:
		return false
	if GameData.dist(c.pos, t.pos) > 1:
		say(Lang.f("%s doit être au contact de %s pour lui faire boire une potion.", [c.name, t.name]))
		return false
	if t.hp >= t.max_hp:
		say(Lang.f("%s est déjà en pleine forme.", [t.name]))
		return false
	potions -= 1
	if mode == COMBAT:
		c.action_used = true
	var h := dice.roll("2d4+2")
	var who := Lang.f("%s boit une potion de soins", [c.name]) if t == c else Lang.f("%s fait boire une potion à %s", [c.name, t.name])
	_heal(t, h["total"], "%s : %s" % [who, h["text"]])
	return true


## Ki du moine (2+) pour une action bonus (Défense patiente, Pas du vent) : vrai s'il peut la payer.
func _ki_bonus(c: Creature) -> bool:
	if c.cls != "moine" or c.level < 2 or c.bonus_used or c.uses_left("ki") < 1:
		return false
	c.bonus_used = true
	c.uses["ki"] = c.uses_left("ki") - 1
	return true


## Esquiver : action, ou action bonus pour 1 point de ki (Défense patiente du moine).
func _act_dodge(bonus: bool, peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.dodging:
		return false
	if bonus:
		if not _ki_bonus(c):
			return false
	elif c.action_used:
		return false
	else:
		c.action_used = true
	c.dodging = true
	say(Lang.f("%s se met sur la défensive (les attaques contre lui ont le désavantage).", [c.name]))
	return true


func _act_dash(bonus: bool, peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null:
		return false
	if c.has_cond("entrave"):
		say(Lang.f("%s est entravé : foncer ne lui servirait à rien.", [c.name]))
		return false
	if bonus:
		if c.cls == "roublard" and not c.bonus_used:
			c.bonus_used = true
		elif not _ki_bonus(c):
			return false
	else:
		if c.action_used:
			return false
		c.action_used = true
	c.moves_left += c.speed
	say(Lang.f("%s fonce (+%d cases de déplacement).", [c.name, c.speed]))
	return true


## Se désengager : ses déplacements ne provoquent plus d'attaque d'opportunité ce tour-ci.
## Action, ou action bonus pour le roublard (Ruse).
func _act_disengage(bonus: bool, peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.disengaged:
		return false
	if bonus:
		if c.cls == "roublard" and not c.bonus_used:
			c.bonus_used = true
		elif not _ki_bonus(c):
			return false
	else:
		if c.action_used:
			return false
		c.action_used = true
	c.disengaged = true
	say(Lang.f("%s se désengage : ses déplacements ne provoquent pas d'attaque d'opportunité ce tour-ci.", [c.name]))
	return true


## Forme sauvage (druide 2+) : action bonus, PV temporaires et griffes jusqu'à la fin du combat.
func _act_wild_shape(peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.cls != "druide" or c.level < 2 or c.wild_shape or c.bonus_used:
		return false
	if c.uses_left("wild") <= 0:
		say(Lang.f("%s a déjà pris deux fois la forme d'une bête depuis le dernier repos.", [c.name]))
		return false
	c.bonus_used = true
	if c.level < 20:
		c.uses["wild"] = c.uses_left("wild") - 1
	c.wild_shape = true
	c.temp_hp = maxi(c.temp_hp, GameData.wild_temp_hp(c.level))
	say(Lang.f("[color=%s]%s prend la forme d'une bête : %d PV temporaires, griffes %s.[/color]", [C_FIGHT, c.name, c.temp_hp, GameData.wild_claws(c.level)]))
	return true


## Inspiration bardique : en action bonus, un allié à 12 cases reçoit un dé d'inspiration.
func _act_inspire(target_id: int, peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.cls != "barde" or c.bonus_used:
		return false
	if c.uses_left("inspiration") <= 0:
		say(Lang.f("%s n'a plus d'inspiration avant le prochain repos.", [c.name]))
		return false
	var t := get_creature(target_id)
	if t == null or not t.is_hero or t == c or not t.is_conscious():
		say(Lang.t("Choisissez un allié conscient à inspirer (pas le barde lui-même)."))
		return false
	if GameData.dist(c.pos, t.pos) > 12:
		say(Lang.f("%s est trop loin pour entendre %s (12 cases au plus).", [t.name, c.name]))
		return false
	if t.has_cond("inspiration"):
		say(Lang.f("%s a déjà un dé d'inspiration.", [t.name]))
		return false
	c.bonus_used = true
	c.uses["inspiration"] = c.uses_left("inspiration") - 1
	var die := GameData.bardic_die(c.level)
	_set_cond(t, {"id": "inspiration", "rounds": 10}, 0, "", c)
	t.conditions["inspiration"]["die"] = die
	say(Lang.f("[color=%s]%s inspire %s : +1d%d à son prochain jet d'attaque ou de sauvegarde.[/color]", [C_GOOD, c.name, t.name, die]))
	return true


## Sort accéléré (ensorceleur 3+) : pour 2 points de sorcellerie, le prochain sort se lance en action bonus.
func _act_quicken(peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.cls != "ensorceleur" or c.level < 3 or c.quickened or c.bonus_used:
		return false
	if c.uses_left("sorcery") < 2:
		say(Lang.f("%s n'a plus assez de points de sorcellerie (2 nécessaires).", [c.name]))
		return false
	c.quickened = true
	say(Lang.f("%s accélère son prochain sort : il se lancera en action bonus (2 points de sorcellerie).", [c.name]))
	return true


## Arts martiaux du moine : après avoir attaqué avec son action, une frappe à mains nues en action
## bonus ; Déluge de coups (2+) : deux frappes pour 1 point de ki.
func _act_martial(target_id: int, flurry: bool, peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.cls != "moine" or c.bonus_used:
		return false
	if not c.struck:
		say(Lang.f("%s doit d'abord attaquer avec son action.", [c.name]))
		return false
	if flurry and (c.level < 2 or c.uses_left("ki") < 1):
		say(Lang.f("%s n'a plus de ki pour un déluge de coups.", [c.name]))
		return false
	var unarmed := {}
	for a in c.attacks():
		if a.get("unarmed", false):
			unarmed = a
	var t := get_creature(target_id)
	if t == null or t.is_hero or t.dead or GameData.dist(c.pos, t.pos) > 1:
		t = null
		for m in monsters():
			if GameData.dist(c.pos, m.pos) <= 1:
				t = m
				break
	if unarmed.is_empty() or t == null:
		say(Lang.f("Aucun ennemi au contact de %s.", [c.name]))
		return false
	c.bonus_used = true
	if flurry:
		c.uses["ki"] = c.uses_left("ki") - 1
		say(Lang.f("%s déchaîne un déluge de coups !", [c.name]))
	for i in (2 if flurry else 1):
		if t == null or t.dead or not t.is_conscious():
			t = null
			for m in monsters():
				if GameData.dist(c.pos, m.pos) <= 1:
					t = m
					break
			if t == null:
				break
		_perform_attack(c, t, unarmed, true)
		if game_over:
			break
	return true


## Frappe étourdissante (moine 5+) : le prochain coup au contact coûtera 1 point de ki.
func _act_stun(peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.cls != "moine" or c.level < 5 or c.stun_armed:
		return false
	if c.uses_left("ki") < 1:
		say(Lang.f("%s n'a plus de ki.", [c.name]))
		return false
	c.stun_armed = true
	say(Lang.f("%s se concentre : son prochain coup au contact sera une frappe étourdissante (1 point de ki).", [c.name]))
	return true


func _act_second_wind(actor_id: int, peer: int) -> bool:
	var c: Creature = _turn_hero(peer) if mode == COMBAT else _explore_actor(actor_id)
	if c == null or c.cls != "guerrier" or not c.second_wind_ready:
		return false
	if mode == COMBAT and c.bonus_used:
		return false
	if c.hp >= c.max_hp:
		say(Lang.f("%s est déjà en pleine forme.", [c.name]))
		return false
	c.second_wind_ready = false
	if mode == COMBAT:
		c.bonus_used = true
	var h := dice.roll("1d10", false, c.level)
	_heal(c, h["total"], Lang.f("%s reprend son souffle : %s", [c.name, h["text"]]))
	return true


## Fougue (guerrier) : regagne son action pendant ce tour.
func _act_surge(peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.uses_left("surge") <= 0:
		return false
	if not c.action_used or c.attacks_left > 0:
		say(Lang.f("%s n'a pas encore utilisé son action.", [c.name]))
		return false
	c.uses["surge"] = c.uses_left("surge") - 1
	c.action_used = false
	c.attacks_left = 0
	say(Lang.f("[color=%s]%s puise dans ses réserves : Fougue ! Il peut agir à nouveau.[/color]", [C_GOLD, c.name]))
	return true


## Renvoi des morts-vivants (clerc) : JS de Sagesse ; ratés, ils fuient 3 rounds ou sont détruits.
func _act_turn_undead(peer: int) -> bool:
	var c := _turn_hero(peer)
	if c == null or c.uses_left("channel") <= 0 or c.action_used:
		return false
	var targets: Array = []
	for m in monsters():
		if m.is_undead() and m.awake and GameData.dist(c.pos, m.pos) <= 6 and dungeon.line_clear(c.pos, m.pos):
			targets.append(m)
	if targets.is_empty():
		say(Lang.t("Aucun mort-vivant à 6 cases ou moins."))
		return false
	c.uses["channel"] = c.uses_left("channel") - 1
	c.action_used = true
	var dc := c.spell_dc()
	var max_xp := GameData.destroy_undead_xp(c.level)
	say(Lang.f("[color=%s]%s brandit son symbole sacré : Renvoi des morts-vivants (DD %d) ![/color]", [C_GOLD, c.name, dc]))
	for m in targets:
		var sv: int = dice.d(20) + m.save_mod("wis")
		if sv >= dc:
			say(Lang.f("  %s : JS %d — résiste.", [m.name, sv]))
		elif m.xp_value <= max_xp and not m.boss:
			say(Lang.f("  [color=%s]%s : JS %d — détruit ![/color]", [C_GOOD, m.name, sv]))
			_kill_monster(m)
		else:
			m.turned_rounds = 3
			say(Lang.f("  %s : JS %d — fuit pendant 3 rounds.", [m.name, sv]))
	return true


func _act_end_turn(peer: int) -> bool:
	if _turn_hero(peer) == null:
		return false
	_next_turn()
	return true


func _act_rest() -> bool:
	if mode != EXPLORE:
		say(Lang.t("Impossible de se reposer en plein combat !"))
		return false
	if rested_this_floor:
		say(Lang.t("Vous vous êtes déjà reposés à cet étage."))
		return false
	rested_this_floor = true
	_stat("rests")
	if contract.get("kind", "") == "marche":
		_break_contract(Lang.t("le groupe a dressé le camp."))
	if dice.rng.randf() < 0.3 and _ambush():
		return true
	for h in living_heroes():
		h.hp = h.max_hp
		h.slots = h.slots_max
		h.restore_features()
	say(Lang.f("[color=%s]Le groupe dresse le camp et se repose. PV, réserves de sorts et capacités sont restaurés.[/color]", [C_GOOD]))
	return true


## Des monstres errants surgissent entre dmin et dmax cases du chef (repos interrompu, vacarme,
## gardiens d'un autel pillé) : le combat commence.
func _ambush(msg: String = "", dmin: int = 5, dmax: int = 9) -> bool:
	var lead := leader()
	var distances := dungeon.bfs_distances(lead.pos)
	var occ := _occupied()
	var hidden := {}
	for ch in chests:
		hidden[ch["pos"]] = true
	for ev in events:
		hidden[ev["pos"]] = true
	for t in traps:
		if not t["spent"]:
			hidden[t["pos"]] = true
	var cells: Array = []
	for p in distances:
		var d: int = distances[p]
		if d >= dmin and d <= dmax and not occ.has(p) and not hidden.has(p) and dungeon.get_tile(p) == Dungeon.FLOOR:
			cells.append(p)
	if cells.is_empty():
		return false
	_shuffle(cells)
	var party := maxi(1, living_heroes().size())
	var budget: int = int(GameData.ENCOUNTER_XP[depth - 1] * party * 0.7 * diff_rule("encounter"))
	var group := _spawn_encounter(cells, budget)
	for m in group:
		m.awake = true
	say(msg if msg != "" else Lang.f("[color=%s]Des bruits de pas dans le noir... Votre repos est interrompu par des monstres errants ![/color]", [C_FIGHT]))
	start_combat()
	return true


func _act_return_home() -> bool:
	if not can_return_home():
		return false
	_win()
	return true


func _act_descend() -> bool:
	if mode != EXPLORE:
		return false
	if not party_on_stairs():
		say(Lang.t("Il faut se tenir sur l'escalier (>) pour descendre."))
		return false
	if contract_here("sauvetage") and not contract["rescued"]:
		_break_contract(Lang.f("le groupe a quitté l'étage %d sans libérer le prisonnier.", [floor_num]))
	if contract_here("relique") and not contract["relic"]:
		_break_contract(Lang.f("le groupe a quitté l'étage %d sans la relique.", [floor_num]))
	floor_num += 1
	_floor_milestone()
	build_floor()
	return true


## Étape franchie : en arrivant à l'étage N, chaque héros survivant atteint au moins le niveau N.
func _floor_milestone() -> void:
	var target_level := mini(floor_num, GameData.MAX_LEVEL)
	var target_xp: int = GameData.XP_THRESHOLDS[target_level - 1]
	for h in living_heroes():
		if h.xp < target_xp:
			say(Lang.f("[color=%s]Étape franchie : %s gagne %d PX en atteignant l'étage %d.[/color]", [C_GOLD, h.name, target_xp - h.xp, floor_num]))
			gain_xp(h, target_xp - h.xp)


## Équipe un objet du sac du groupe (butin) sur un héros. Hors combat seulement :
## on n'enfile pas une armure en pleine mêlée.
func _act_equip(actor_id: int, index: int) -> bool:
	if mode != EXPLORE:
		say(Lang.t("Impossible de changer d'équipement pendant un combat."))
		return false
	var h := get_creature(actor_id)
	if h == null or not h.is_hero or index < 0 or index >= loot.size():
		return false
	var it: Dictionary = loot[index]
	var err := h.cannot_equip_reason(it)
	if err != "":
		say(err)
		return false
	loot.remove_at(index)
	var removed := h.equip_item(it)
	loot.append_array(removed)
	var msg := Lang.f("%s s'équipe : %s", [h.name, GameData.item_name(it)])
	if not removed.is_empty():
		var names: Array = []
		for r in removed:
			names.append(GameData.item_name(r))
		msg += Lang.f(" (%s retourne dans le sac)", [", ".join(names)])
	say("[color=%s]%s.[/color]" % [C_INFO, msg])
	return true


func _act_unequip(actor_id: int, slot: String) -> bool:
	if mode != EXPLORE:
		say(Lang.t("Impossible de changer d'équipement pendant un combat."))
		return false
	var h := get_creature(actor_id)
	if h == null or not h.is_hero or h.dead:
		return false
	var it = h.unequip_slot(slot)
	if it == null:
		return false
	loot.append(it)
	say(Lang.f("[color=%s]%s range %s dans le sac.[/color]", [C_INFO, h.name, GameData.item_name(it)]))
	return true


func _act_cycle_leader() -> bool:
	if mode != EXPLORE or living_heroes().size() < 2:
		return false
	for i in hero_ids.size():
		hero_ids.push_back(hero_ids.pop_front())
		var c := get_creature(hero_ids[0])
		if c != null and c.is_conscious():
			break
	say(Lang.f("%s prend la tête du groupe.", [leader().name]))
	return true


# ---------------------------------------------------------------- monstres (IA)

## Joue le tour du monstre courant puis passe au suivant.
func run_ai_turn() -> void:
	if not is_ai_turn():
		return
	var m := current_actor()
	var start_pos := m.pos
	var attacked := _ai_act(m)
	if attacked or m.pos != start_pos:
		m.idle_rounds = 0
	else:
		m.idle_rounds += 1
		# Bloqué et hors de vue depuis 3 rounds : il perd la trace du groupe.
		if m.idle_rounds >= 3 and not visible_tiles.has(m.pos):
			m.awake = false
			m.idle_rounds = 0
			say(Lang.f("[color=%s]%s perd votre trace.[/color]", [C_MISS, m.name]))
	if _check_combat_end():
		return
	_next_turn()


## Les monstres ne tirent pas depuis l'obscurité totale : portée limitée à 8 cases.
func _ai_shot_range(ranged: Dictionary) -> int:
	return mini(int(ranged["range"]), 8)


## Joue un monstre ; retourne vrai s'il a attaqué.
func _ai_act(m: Creature) -> bool:
	if m.traits.has("frightful") and not m.uses.has("fright"):
		_frightful_presence(m)
	_recharge_breath(m)
	var targets := conscious_heroes()
	if targets.is_empty():
		return false
	# Souffle prêt : il vise le plus de héros possible.
	var br := best_breath(m)
	if int(br["count"]) > 0:
		_breathe(m, br["aim"])
		return true
	var best: Creature = null
	var best_d := 9999
	for h in targets:
		var dd := GameData.dist(m.pos, h.pos)
		if dd < best_d or (dd == best_d and h.hp < best.hp):
			best = h
			best_d = dd
	var melee := _melee_attack(m)
	var ranged := _ranged_attack(m)
	if best_d <= 1 and not melee.is_empty():
		return _ai_attack(m, best, melee)
	if not ranged.is_empty() and best_d <= _ai_shot_range(ranged) and dungeon.line_clear(m.pos, best.pos):
		return _ai_attack(m, best, ranged)
	var path := find_path(m.pos, best.pos, false, false, m.team)
	if path.is_empty():
		path = find_path(m.pos, best.pos, true)
	var steps: Array = []
	while m.moves_left > 0 and not path.is_empty():
		var nxt: Vector2i = path[0]
		if nxt == best.pos:
			break
		var occ := creature_at(nxt)
		if occ != null and occ.team != m.team:
			break
		if _fear_blocks(m, nxt):
			break
		if not _provoke(m, m.pos, nxt):
			if m.dead or m.is_incapacitated():
				return true
			break
		path.pop_front()
		if occ != null:
			occ.pos = m.pos
		m.pos = nxt
		steps.append(nxt)
		m.moves_left -= 1
		if GameData.dist(m.pos, best.pos) <= 1:
			break
	if not steps.is_empty():
		_fx({"t": "path", "id": m.id, "cells": steps})
	# Ne pas finir son déplacement sur la case d'un allié : c'est déjà garanti par l'échange.
	var d2 := GameData.dist(m.pos, best.pos)
	if d2 <= 1 and not melee.is_empty():
		return _ai_attack(m, best, melee)
	if not ranged.is_empty() and d2 <= _ai_shot_range(ranged) and dungeon.line_clear(m.pos, best.pos):
		return _ai_attack(m, best, ranged)
	# Un héros à terre lui barre la route : il l'achève.
	if not melee.is_empty():
		for h in living_heroes():
			if h.is_down() and GameData.dist(m.pos, h.pos) <= 1:
				return _ai_attack(m, h, melee)
	return false


## Toutes les attaques du monstre (attaques multiples) : si la cible tombe, il frappe un autre
## héros conscient à portée de la même attaque.
func _ai_attack(m: Creature, target: Creature, atk: Dictionary) -> bool:
	if not _perform_attack(m, target, atk):
		return false
	var guard := 0
	while m.attacks_left > 0 and guard < 10:
		guard += 1
		if game_over or conscious_heroes().is_empty():
			break
		var t := target
		if not t.is_conscious():
			t = null
			for h in conscious_heroes():
				var dd := GameData.dist(m.pos, h.pos)
				if dd <= int(atk["range"]) and (atk["range"] == 1 or dungeon.line_clear(m.pos, h.pos)):
					t = h
					break
		if t == null:
			break
		_perform_attack(m, t, atk)
	m.attacks_left = 0
	return true


# ---------------------------------------------------------------- sauvegarde

func to_dict() -> Dictionary:
	var cs: Array = []
	for c in creatures:
		cs.append(c.to_dict())
	return {
		"version": 1, "rng_seed": dice.rng.seed, "rng_state": dice.rng.state,
		"floor_num": floor_num, "dungeon": dungeon.to_dict(), "creatures": cs,
		"hero_ids": hero_ids.duplicate(), "next_id": next_id, "mode": mode,
		"order": order.duplicate(), "turn_index": turn_index, "round_num": round_num,
		"gold": gold, "potions": potions, "scrolls": scrolls.duplicate(), "chests": chests.duplicate(true),
		"traps": traps.duplicate(true), "events": events.duplicate(true), "blessed": blessed,
		"log_lines": log_lines.slice(-80), "pending_xp": pending_xp,
		"rested_this_floor": rested_this_floor, "game_over": game_over,
		"victory": victory, "boss_killed": boss_killed, "boss_looted": boss_looted,
		"loot": loot.duplicate(true), "depth": depth, "settled": settled, "difficulty": difficulty,
		"theme": theme, "owned_uniques": owned_uniques.duplicate(), "contract": contract.duplicate(true), "stats": stats.duplicate(),
		"floors": floors, "guests": guests.duplicate(true),
	}


static func from_dict(d: Dictionary) -> GameState:
	var s := GameState.new()
	s.dice = Dice.new(1)
	s.dice.rng.seed = d["rng_seed"]
	s.dice.rng.state = d["rng_state"]
	s.floor_num = d["floor_num"]
	s.dungeon = Dungeon.from_dict(d["dungeon"])
	s.creatures = []
	for cd in d["creatures"]:
		s.creatures.append(Creature.from_dict(cd))
	s.hero_ids = (d["hero_ids"] as Array).duplicate()
	s.next_id = d["next_id"]
	s.mode = d["mode"]
	s.order = (d["order"] as Array).duplicate()
	s.turn_index = d["turn_index"]
	s.round_num = d["round_num"]
	s.gold = d["gold"]
	s.potions = d["potions"]
	s.scrolls = (d.get("scrolls", {}) as Dictionary).duplicate()
	s.chests = (d["chests"] as Array).duplicate(true)
	s.traps = (d.get("traps", []) as Array).duplicate(true)
	s.events = (d.get("events", []) as Array).duplicate(true)
	s.blessed = d.get("blessed", false)
	s.log_lines = (d["log_lines"] as Array).duplicate()
	s.log_total = s.log_lines.size()
	s.pending_xp = d["pending_xp"]
	s.rested_this_floor = d["rested_this_floor"]
	s.game_over = d["game_over"]
	s.victory = d["victory"]
	s.boss_killed = d["boss_killed"]
	s.boss_looted = bool(d.get("boss_looted", s.boss_killed))
	s.loot = (d.get("loot", []) as Array).duplicate(true)
	s.owned_uniques = (d.get("owned_uniques", []) as Array).duplicate()
	s.contract = (d.get("contract", {}) as Dictionary).duplicate(true)
	var g: Dictionary = d.get("guests", {})
	for k in g:
		s.guests[int(k)] = (g[k] as Dictionary).duplicate(true)
	s.floors = int(d.get("floors", GameData.FLOORS))
	s.stats = (d.get("stats", {}) as Dictionary).duplicate()
	s.depth = d.get("depth", s.floor_num)
	s.settled = d.get("settled", false)
	s.difficulty = d.get("difficulty", "normal")
	s.theme = d.get("theme", "donjon")
	if not GameData.THEMES.has(s.theme):
		s.theme = "donjon"
	s.update_visibility()
	return s


## État envoyé par l'hôte aux autres joueurs : la sauvegarde, plus ce qu'elle ne garde pas mais
## que l'écran d'un joueur doit voir (événement en attente de choix, alertes, compteur du journal).
func net_dict() -> Dictionary:
	var d := to_dict()
	d["pending_event"] = pending_event.duplicate(true)
	d["alerts"] = alerts
	d["log_total"] = log_total
	return d


static func from_net(d: Dictionary) -> GameState:
	var s := from_dict(d)
	s.pending_event = (d.get("pending_event", {}) as Dictionary).duplicate(true)
	s.alerts = int(d.get("alerts", 0))
	s.log_total = int(d.get("log_total", s.log_total))
	return s
