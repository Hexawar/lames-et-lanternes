extends Node
## Autoload « Session » : point de passage unique entre l'interface et l'état du jeu.
##
## Solo : les actions sont appliquées directement sur l'état local.
## Multijoueur (étape suivante) : chaque joueur aura un identifiant réseau (peer) et
## contrôlera ses propres héros (Creature.owner_peer). Les clients enverront leurs
## actions à l'hôte via RPC ; seul l'hôte exécutera GameState.apply_action() et l'IA
## des monstres, puis diffusera l'état (GameState.to_dict()) ou les lignes de journal.

signal state_changed
signal log_added(lines: Array)
signal sounds_played(ids: Array)
## Effets visuels de la dernière action (chiffres de dégâts, chemins des monstres...).
signal fx_played(events: Array)

## Dossier des sauvegardes (les tests en utilisent un autre pour ne jamais toucher à celles du joueur).
var save_dir := "user://sauvegardes/"
const OLD_SAVE_PATH := "user://sauvegarde.txt"
const SLOTS := ["auto", "1", "2", "3", "4", "5"]

var state: GameState = null
var guild: Guild = null
## Fichier de la guilde (les tests en utilisent un autre).
var guild_path := "user://guilde.txt"
var local_peer: int = 1
var _seen_log: int = 0


## Dernière difficulté choisie (proposée par défaut à l'expédition suivante).
var last_difficulty: String = "normal"
## contract_index de start_expedition pour jouer le prochain chapitre de la campagne.
const CAMPAIGN := -2
## Vrai quand la dernière expédition vient de terminer la campagne (écran de fin à montrer).
var campaign_ended := false

func new_game(heroes: Array, seed_value: int = 0, start_potions: int = 3, difficulty: String = "normal", contract: Dictionary = {}) -> void:
	for h in heroes:
		h.owner_peer = local_peer
	state = GameState.new()
	state.setup_new_game(heroes, seed_value, start_potions, difficulty, "", contract)
	if guild != null:
		state.owned_uniques = guild.unique_ids()
	_seen_log = state.log_total


# ---------------------------------------------------------------- guilde

func load_guild() -> Guild:
	if FileAccess.file_exists(guild_path):
		var data = str_to_var(FileAccess.get_file_as_string(guild_path))
		if typeof(data) == TYPE_DICTIONARY:
			guild = Guild.from_dict(data)
			if not data.has("returned"):
				_assume_returned()
			return guild
	guild = Guild.new()
	return guild


## Guilde d'avant le suivi des retours : ses sauvegardes ne disent pas si leur expédition est finie.
## Seule la sauvegarde automatique est sûrement en cours (elle est effacée au retour) : les autres
## héros sont considérés comme rentrés maintenant. Enregistré à la prochaine sauvegarde de la guilde.
func _assume_returned() -> void:
	var busy := _save_uids(_read("auto"))
	var now := Time.get_unix_time_from_system()
	for h in guild.heroes:
		if not h.uid in busy:
			guild.returned[h.uid] = now


func save_guild() -> bool:
	if guild == null:
		return false
	var f := FileAccess.open(guild_path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(var_to_str(guild.to_dict()))
	f.close()
	return true


## Part en expédition avec les héros choisis (copies : la guilde n'est mise à jour qu'au retour).
## Toutes les potions de la guilde partent avec le groupe. contract_index : contrat du tableau de
## la guilde accepté pour cette expédition (-1 : expédition libre, CAMPAIGN : prochain chapitre
## de la campagne) ; sa prime est fixée au départ.
func start_expedition(uids: Array, seed_value: int = 0, difficulty: String = "normal", contract_index: int = -1) -> void:
	var party: Array = []
	for uid in uids:
		var h := guild.hero(uid)
		if h == null or h.dead:
			continue
		var c := Creature.from_dict(h.to_dict())
		c.hp = c.max_hp
		c.slots = c.slots_max
		c.restore_features()
		party.append(c)
	var pots := guild.potions
	guild.potions = 0
	var scrolls := guild.scrolls
	guild.scrolls = {}
	var contract: Dictionary = {}
	campaign_ended = false
	if contract_index == CAMPAIGN:
		contract = Campaign.next_contract(guild) if Campaign.available_index(guild) >= 0 else {}
		if not contract.is_empty():
			contract["prime"] = contract_prime(contract, party, difficulty)
	elif contract_index >= 0 and contract_index < guild.board().size():
		contract = (guild.contracts[contract_index] as Dictionary).duplicate(true)
		contract["prime"] = contract_prime(contract, party, difficulty)
	save_guild()
	new_game(party, seed_value, pots, difficulty, contract)
	state.scrolls = scrolls


## Prime d'un contrat pour ce groupe (créatures) et cette difficulté.
func contract_prime(contract: Dictionary, party: Array, difficulty: String) -> int:
	var st := GameState.new()
	st.difficulty = difficulty
	var lvl := st.party_level(party)
	var depth := Campaign.final_depth(contract, lvl) if contract.has("campaign") else Contracts.final_depth(lvl)
	return Contracts.prime(contract, depth, guild.renown)


## Reporte le résultat de l'expédition dans la guilde (une seule fois).
## Victoire : les héros gardent PX, niveaux et équipement ; l'or, le butin et les potions restantes
## vont au coffre. Défaite : tout le groupe meurt et son équipement reste dans le donjon.
func finish_expedition() -> String:
	if state == null or state.settled or not (state.victory or state.game_over):
		return ""
	if guild == null:
		load_guild()
	state.settled = true
	var lines: Array = []
	var now := Time.get_unix_time_from_system()
	for c in state.heroes():
		var h := guild.hero(c.uid)
		if h == null:
			# héros d'une partie lancée avant la guilde : il rejoint la guilde
			h = Creature.from_dict(c.to_dict())
			guild.recruit(h)
		for prop in ["level", "xp", "max_hp", "abilities", "slots_max", "equipment"]:
			var v = c.get(prop)
			h.set(prop, v.duplicate(true) if v is Dictionary else v)
		h.dead = c.dead or state.game_over
		guild.returned[h.uid] = now   # les sauvegardes de cette expédition sont périmées
		h.hp = h.max_hp
		h.slots = h.slots_max
		if state.game_over:
			h.equipment = {}
		lines.append(Lang.f("%s : %s, niveau %d", [h.name, Lang.t("mort") if h.dead else Lang.t("de retour"), h.level]))
	if state.victory:
		guild.gold += state.gold
		guild.potions += state.potions
		Guild.add_scrolls(guild.scrolls, state.scrolls)
		guild.stash.append_array(state.loot)
		lines.append(Lang.f("Rapporté au coffre : %d po, %d objet(s), %d potion(s).", [state.gold, state.loot.size(), state.potions]))
	else:
		lines.append(Lang.t("L'or, le butin et l'équipement du groupe sont perdus dans le donjon."))
	var prime := 0
	var contract_ok := false
	var chapter_ok := false
	if state.contract.has("campaign"):
		var idx := int(state.contract["chapter"])
		var cid := str(state.contract["campaign"])
		var ch := Campaign.chapter(idx, cid)
		var prog := Campaign.progress(guild, cid)
		prog["attempts"] = int(prog.get("attempts", 0)) + 1
		if state.victory and state.contract_done():
			chapter_ok = true
			prime = int(state.contract.get("prime", 0))
			guild.gold += prime
			if Campaign.done(guild, cid) == idx:
				prog["done"] = idx + 1
				if Campaign.finished(guild, cid):
					campaign_ended = true
					guild.campaign_id = cid   # l'épilogue et l'écran Campagnes montrent celle-ci
					guild.stats["campaigns"] = guild.stat("campaigns") + 1
					if int(prog.get("fails", 0)) == 0:
						guild.stats["campaigns_flawless"] = guild.stat("campaigns_flawless") + 1
			var reward := Lang.f("%s réussi : prime de %d po", [Contracts.title(state.contract), prime])
			if Contracts.gives_renown(state.difficulty):
				guild.renown += 1
				reward += Lang.f(", renommée de la guilde %d.", [guild.renown])
			else:
				reward += Lang.t(" (pas de renommée en difficulté facile).")
			lines.append(reward)
			lines.append(str(Lang.t(ch.get("outro", ""))))
			if campaign_ended:
				lines.append(Lang.f("La campagne « %s » est terminée !", [Lang.t(Campaign.data(cid)["name"])]))
		else:
			prog["fails"] = int(prog.get("fails", 0)) + 1
			lines.append(Lang.f("%s non réussi : il reste à faire, vous pourrez le retenter.", [Contracts.title(state.contract)]))
	elif not state.contract.is_empty():
		if state.victory and state.contract_done():
			contract_ok = true
			prime = int(state.contract.get("prime", 0))
			guild.gold += prime
			var reward := Lang.f("Contrat rempli : prime de %d po", [prime])
			if Contracts.gives_renown(state.difficulty):
				guild.renown += 1
				reward += Lang.f(", renommée de la guilde %d.", [guild.renown])
			else:
				reward += Lang.t(" (pas de renommée en difficulté facile).")
			if state.contract.get("unique", false):
				var it := state._random_unique(1.0)
				if not it.is_empty():
					guild.stash.append(it)
					reward += Lang.f(" Objet unique en récompense : %s.", [GameData.item_name(it)])
			lines.append(reward)
		else:
			lines.append(Lang.t("Contrat non rempli : pas de prime."))
	lines.append_array(guild.record_expedition(state, prime, contract_ok, chapter_ok))
	guild.new_contracts()
	save_guild()
	delete_save("auto")
	return "\n".join(lines)


func submit(action: Dictionary) -> bool:
	if state == null:
		return false
	action["peer"] = local_peer
	var ok := state.apply_action(action)
	_flush()
	return ok


func step_ai() -> void:
	if state == null or not state.is_ai_turn():
		return
	state.run_ai_turn()
	_flush()


func _flush() -> void:
	var new_count := state.log_total - _seen_log
	if new_count > 0:
		var n := mini(new_count, state.log_lines.size())
		log_added.emit(state.log_lines.slice(state.log_lines.size() - n))
		_seen_log = state.log_total
	if not state.sounds.is_empty():
		sounds_played.emit(state.sounds.duplicate())
		state.sounds.clear()
	if not state.fx.is_empty():
		fx_played.emit(state.fx.duplicate())
		state.fx.clear()
	state_changed.emit()


# ---------------------------------------------------------------- sauvegardes
# Emplacements : "auto" (sauvegarde automatique) et "1" à "5" (choisis par le joueur).
# Chaque fichier contient {"meta": résumé affichable, "state": GameState.to_dict()}.

func slot_path(slot: String) -> String:
	return save_dir + "partie_%s.txt" % slot


func _migrate_old_save() -> void:
	# Ancienne sauvegarde unique (premières versions) -> sauvegarde automatique.
	if save_dir == "user://sauvegardes/" and FileAccess.file_exists(OLD_SAVE_PATH) and not FileAccess.file_exists(slot_path("auto")):
		var data = str_to_var(FileAccess.get_file_as_string(OLD_SAVE_PATH))
		if typeof(data) == TYPE_DICTIONARY:
			var st := GameState.from_dict(data)
			_write(slot_path("auto"), {"meta": _meta_for(st), "state": data})
		DirAccess.remove_absolute(ProjectSettings.globalize_path(OLD_SAVE_PATH))


func _meta_for(st: GameState) -> Dictionary:
	var names: Array = []
	var lvl := 1
	for h in st.heroes():
		names.append(h.name if not h.dead else h.name + " †")
		lvl = maxi(lvl, h.level)
	return {
		"date": Time.get_datetime_string_from_system(false, true),
		"unix": Time.get_unix_time_from_system(),
		"floor": st.floor_num, "party": names, "level": lvl, "gold": st.gold, "difficulty": st.difficulty,
		"theme": st.theme, "floors": st.floors,
	}


func _write(path: String, data: Dictionary) -> bool:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(save_dir))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(var_to_str(data))
	f.close()
	return true


func _read(slot: String) -> Dictionary:
	var path := slot_path(slot)
	if not FileAccess.file_exists(path):
		return {}
	var data = str_to_var(FileAccess.get_file_as_string(path))
	if typeof(data) != TYPE_DICTIONARY or not data.has("state"):
		return {}
	return data


## Liste des emplacements : [{slot, label, meta (vide si libre)}], la sauvegarde auto en premier.
func list_saves() -> Array:
	_migrate_old_save()
	var out: Array = []
	for slot in SLOTS:
		var data := _read(slot)
		out.append({
			"slot": slot,
			"label": Lang.t("Sauvegarde automatique") if slot == "auto" else Lang.f("Emplacement %s", [slot]),
			"meta": data.get("meta", {}),
		})
	return out


func has_save() -> bool:
	return latest_slot() != ""


## Emplacement de la sauvegarde la plus récente ("" s'il n'y en a aucune). ongoing_only : seulement
## parmi celles d'une expédition en cours (« Continuer l'expédition »), voir is_finished.
func latest_slot(ongoing_only := false) -> String:
	var best := ""
	var best_t := -1.0
	for s in list_saves():
		var meta: Dictionary = s["meta"]
		if ongoing_only and is_finished(s["slot"]):
			continue
		if not meta.is_empty() and float(meta.get("unix", 0)) > best_t:
			best_t = float(meta.get("unix", 0))
			best = s["slot"]
	return best


## Vrai si l'expédition de cette sauvegarde est terminée : déjà réglée, ou un de ses héros est
## rentré à la guilde après qu'elle a été faite (sauvegarde manuelle d'une expédition finie depuis).
## Une partie d'avant la guilde (héros sans uid) compte aussi comme terminée : on peut toujours la
## charger, mais « Continuer » ne la propose pas.
func is_finished(slot: String) -> bool:
	var data := _read(slot)
	if data.is_empty():
		return false
	if (data["state"] as Dictionary).get("settled", false):
		return true
	if guild == null:
		load_guild()
	var t := float((data.get("meta", {}) as Dictionary).get("unix", 0))
	var uids := _save_uids(data)
	if uids.is_empty():
		return true
	for uid in uids:
		if float(guild.returned.get(uid, 0.0)) > t:
			return true
	return false


## uid (guilde) des héros d'une sauvegarde.
func _save_uids(data: Dictionary) -> Array:
	var out: Array = []
	if data.is_empty():
		return out
	var st: Dictionary = data["state"]
	var ids: Array = st.get("hero_ids", [])
	for cd in st.get("creatures", []):
		if int(cd.get("id", -1)) in ids and int(cd.get("uid", 0)) > 0:
			out.append(int(cd["uid"]))
	return out


func save_game(slot: String = "auto") -> bool:
	if state == null:
		return false
	return _write(slot_path(slot), {"meta": _meta_for(state), "state": state.to_dict()})


func _ready() -> void:
	load_guild()


## Reprend une sauvegarde ("" : l'expédition en cours la plus récente). Refusé pour une expédition
## terminée : ses héros sont déjà rentrés, elle serait réglée une seconde fois (or, butin, morts).
func load_game(slot: String = "") -> bool:
	if slot == "":
		slot = latest_slot(true)
	var data := _read(slot)
	if data.is_empty() or is_finished(slot):
		return false
	state = GameState.from_dict(data["state"])
	_seen_log = state.log_total
	return true


func delete_save(slot: String = "auto") -> void:
	var path := slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
