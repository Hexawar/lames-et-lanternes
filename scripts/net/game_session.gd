extends Node
## Autoload « Session » : point de passage unique entre l'interface et l'état du jeu.
##
## Solo : les actions sont appliquées directement sur l'état local.
## Multijoueur (voir « réseau » plus bas) : un joueur héberge la partie (ENet), les autres la
## rejoignent. Chaque joueur a un identifiant réseau (peer) et contrôle ses propres héros
## (Creature.owner_peer). Seul l'hôte exécute GameState.apply_action() et l'IA des monstres ; les
## autres envoient leurs actions par RPC et reçoivent l'état complet après chaque changement.

signal state_changed
signal log_added(lines: Array)
signal sounds_played(ids: Array)
## Effets visuels de la dernière action (chiffres de dégâts, chemins des monstres...).
signal fx_played(events: Array)
## Nouvelle expédition ou partie rechargée reçue de l'hôte : le journal affiché repart de zéro.
signal state_reset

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
		h.owner_peer = _owner_for(h)
	state = GameState.new()
	state.setup_new_game(heroes, seed_value, start_potions, difficulty, "", contract)
	state.guests = _pending_guests
	_pending_guests = {}
	if guild != null:
		state.owned_uniques = guild.unique_ids()
	_seen_log = state.log_total
	remote_state = false
	_sync_all(state.log_lines.duplicate(), [], [], true)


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
## de la campagne) ; sa prime est fixée au départ. guests (partie en réseau) : héros amenés par les
## autres joueurs, [{"peer", "name", "hero": dictionnaire du héros}] ; ils suivent ceux de l'hôte.
func start_expedition(uids: Array, seed_value: int = 0, difficulty: String = "normal", contract_index: int = -1, guests: Array = []) -> void:
	var party: Array = []
	for uid in uids:
		var h := guild.hero(uid)
		if h == null or h.dead:
			continue
		party.append(_fresh(h))
	_pending_guests = {}
	for g in guests:
		var c := _fresh(Creature.from_dict(g["hero"]))
		var orig := c.uid
		c.uid = -(_pending_guests.size() + 1)
		_pending_guests[c.uid] = {"name": str(g["name"]), "uid": orig}
		_net_owners[c.uid] = int(g["peer"])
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


## Copie d'un héros prête à partir (PV, sorts et capacités au maximum).
func _fresh(h: Creature) -> Creature:
	var c := Creature.from_dict(h.to_dict())
	c.hp = c.max_hp
	c.slots = c.slots_max
	c.restore_features()
	return c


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
	if state != null and remote_state:   # avant le test « déjà réglé » : l'hôte a pu le régler
		if guest_summary != "":
			return guest_summary
		return Lang.t("Expédition de l'hôte : votre héros rentre dans votre guilde, avec votre part de l'or, quand l'hôte termine l'expédition.")
	if state == null or state.settled or not (state.victory or state.game_over):
		return ""
	if guild == null:
		load_guild()
	state.settled = true
	var lines: Array = []
	var now := Time.get_unix_time_from_system()
	# Héros des autres joueurs : chacun rentre dans la guilde de son joueur s'il est encore là
	# (sinon il est perdu pour lui) ; l'or est partagé entre l'hôte et ces joueurs.
	var back: Array = []
	for c in state.heroes():
		if c.uid < 0:
			if net_role == "host" and c.owner_peer != 1 and c.owner_peer in peers:
				back.append(c)
			continue
		var h := guild.hero(c.uid)
		if h == null:
			# héros d'une partie lancée avant la guilde : il rejoint la guilde
			h = Creature.from_dict(c.to_dict())
			guild.recruit(h)
		_bring_back(h, c, state.game_over, now)
		lines.append(Lang.f("%s : %s, niveau %d", [h.name, Lang.t("mort") if h.dead else Lang.t("de retour"), h.level]))
	var share := state.gold / (back.size() + 1) if state.victory else 0
	for c in back:
		var g: Dictionary = state.guests.get(c.uid, {})
		_rpc_hero_back.rpc_id(c.owner_peer, c.to_dict(), int(g.get("uid", 0)), share, state.game_over)
		lines.append(Lang.f("%s : %s, niveau %d (guilde de %s)", [c.name, Lang.t("mort") if c.dead or state.game_over else Lang.t("de retour"), c.level, player_label(c.owner_peer)]))
	if state.victory:
		var mine: int = state.gold - share * back.size()
		guild.gold += mine
		guild.potions += state.potions
		Guild.add_scrolls(guild.scrolls, state.scrolls)
		guild.stash.append_array(state.loot)
		lines.append(Lang.f("Rapporté au coffre : %d po, %d objet(s), %d potion(s).", [mine, state.loot.size(), state.potions]))
		if not back.is_empty():
			lines.append(Lang.f("Or partagé : %d po pour chacun des %d autre(s) joueur(s).", [share, back.size()]))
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


## Reporte dans la guilde un héros rentré d'expédition (c : son état à la fin).
func _bring_back(h: Creature, c: Creature, lost: bool, now: float) -> void:
	for prop in ["level", "xp", "max_hp", "abilities", "slots_max", "equipment"]:
		var v = c.get(prop)
		h.set(prop, v.duplicate(true) if v is Dictionary else v)
	h.dead = c.dead or lost
	guild.returned[h.uid] = now   # les sauvegardes de cette expédition sont périmées
	h.hp = h.max_hp
	h.slots = h.slots_max
	if lost:
		h.equipment = {}


## Envoie une action du joueur local. Chez un joueur qui a rejoint une partie, l'action part vers
## l'hôte et le résultat arrive plus tard avec l'état (vrai veut seulement dire « envoyée »).
func submit(action: Dictionary) -> bool:
	if state == null:
		return false
	if net_role == "client":
		waiting_reply = true
		_rpc_action.rpc_id(1, action)
		return true
	action["peer"] = local_peer
	var ok := state.apply_action(action)
	_flush()
	return ok


## Fait jouer le monstre dont c'est le tour. En réseau, seul l'hôte fait jouer les monstres.
func step_ai() -> void:
	if state == null or net_role == "client" or not state.is_ai_turn():
		return
	state.run_ai_turn()
	_flush()


func _flush() -> void:
	var lines: Array = []
	var new_count := state.log_total - _seen_log
	if new_count > 0:
		var n := mini(new_count, state.log_lines.size())
		lines = state.log_lines.slice(state.log_lines.size() - n)
		_seen_log = state.log_total
	var snd: Array = state.sounds.duplicate()
	state.sounds.clear()
	var fx: Array = state.fx.duplicate()
	state.fx.clear()
	_emit(lines, snd, fx)
	_sync_all(lines, snd, fx)


func _emit(lines: Array, snd: Array, fx: Array) -> void:
	if not lines.is_empty():
		log_added.emit(lines)
	if not snd.is_empty():
		sounds_played.emit(snd)
	if not fx.is_empty():
		fx_played.emit(fx)
	state_changed.emit()


# ---------------------------------------------------------------- réseau
# Un joueur héberge (host_game) : son Session fait autorité. Les autres rejoignent (join_game) :
# submit() envoie leurs actions à l'hôte (_rpc_action), qui les applique au nom de l'expéditeur
# (GameState refuse un héros qui n'est pas le sien) puis envoie à tous, après chaque changement,
# l'état complet compressé avec les nouvelles lignes du journal, les bruitages et les effets
# (_rpc_sync). Chez eux, Session émet les mêmes signaux qu'en solo : l'écran ne voit pas la
# différence. L'expédition, la guilde et les sauvegardes restent celles de l'hôte.

## Un joueur a rejoint la partie hébergée (hôte seulement).
signal peer_joined(peer: int)
## Un joueur a quitté la partie hébergée ; ses héros reviennent à l'hôte (hôte seulement).
signal peer_left(peer: int)
## Connexion à l'hôte établie : local_peer est connu (joueur qui rejoint).
signal net_connected
## Connexion à l'hôte impossible (joueur qui rejoint).
signal net_failed
## L'hôte a fermé la partie ou la connexion est perdue (joueur qui rejoint).
signal net_closed

const NET_PORT := 24660
const NET_MAX_PLAYERS := 4
## Types de valeur acceptés dans une action reçue (ni objet, ni tableau, ni dictionnaire).
const _NET_VALUE_TYPES := [TYPE_BOOL, TYPE_INT, TYPE_FLOAT, TYPE_STRING, TYPE_STRING_NAME, TYPE_VECTOR2I]

## "" : partie solo ; "host" : ce joueur héberge ; "client" : ce joueur a rejoint une partie.
var net_role := ""
## Port de la partie hébergée ou rejointe.
var net_port := NET_PORT
## Partie en ligne : elle passe par le relais (RelayPeer) au lieu d'une connexion directe.
var net_online := false
## (En ligne) Code de la partie sur le relais ("" tant que le relais ne l'a pas ouverte).
var net_code := ""
## Messages du chat de la partie (salon et jeu) : {peer, nom, texte}.
var chat_lines: Array = []
var _relay: RelayPeer
## (Hôte) Anti-rafale du chat, par joueur : [jetons, dernière mise à jour (ms)].
var _chat_tokens: Dictionary = {}
## Joueurs de la partie en réseau (identifiants), hôte (1) compris.
var peers: Array = []
## Vrai quand l'état affiché est celui d'une partie hébergée par un autre joueur : ni sauvegarde
## ni retour à la guilde ici, c'est l'hôte qui s'en charge.
var remote_state := false
## (Joueur qui a rejoint) Action envoyée, réponse de l'hôte pas encore reçue : l'écran attend
## avant d'envoyer la suivante (marche case par case).
var waiting_reply := false
## Nom du joueur local, annoncé aux autres (salon).
var player_name := ""
## Noms des joueurs de la partie : identifiant -> nom (tenus par l'hôte, envoyés aux autres).
var player_names: Dictionary = {}
## (Hôte) Une expédition est en cours en réseau ; sinon les joueurs sont au salon.
var playing := false
## (Hôte) Groupe préparé au salon : héros de la guilde, difficulté, contrat, propriétaires.
var lobby_uids: Array = []
var lobby_difficulty := "normal"
var lobby_contract := -1
var lobby_owners: Dictionary = {}
## (Joueur qui a rejoint) Dernier état du salon reçu de l'hôte (voir lobby_view).
var lobby: Dictionary = {}
## Raison donnée par l'hôte qui a refusé ce joueur (version différente...), "" sinon.
var refused_reason := ""
## Propriétaires à appliquer à la prochaine expédition lancée (uid -> joueur).
var _net_owners: Dictionary = {}
## (Hôte) Héros amenés au salon par les autres joueurs : joueur -> dictionnaire du héros.
var lobby_guests: Dictionary = {}
## (Joueur qui a rejoint) Héros de sa guilde qu'il amène (uid), 0 si aucun.
var my_hero_uid := 0
## (Joueur qui a rejoint) Bilan du retour de son héros, reçu de l'hôte à la fin de l'expédition.
var guest_summary := ""
var _pending_guests: Dictionary = {}


## Héberge une partie : les autres joueurs peuvent la rejoindre sur ce port.
func host_game(port: int = NET_PORT) -> Error:
	leave_game()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_server(port, NET_MAX_PLAYERS - 1)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = p
	net_role = "host"
	net_port = port
	local_peer = 1
	peers = [1]
	player_names = {1: _clean_name(player_name, 1)}
	playing = false
	return OK


## Rejoint la partie hébergée à cette adresse. Résultat : signal net_connected ou net_failed.
func join_game(address: String, port: int = NET_PORT) -> Error:
	leave_game()
	var p := ENetMultiplayerPeer.new()
	var err := p.create_client(address, port)
	if err != OK:
		return err
	multiplayer.multiplayer_peer = p
	net_role = "client"
	net_port = port
	refused_reason = ""
	return OK


## Quitte la partie en réseau (ou la ferme pour tous, chez l'hôte). L'état affiché est gardé.
func leave_game() -> void:
	if net_role == "":
		return
	net_role = ""
	peers = []
	player_names = {}
	lobby = {}
	playing = false
	waiting_reply = false
	net_online = false
	net_code = ""
	_relay = null
	chat_lines = []
	_chat_tokens = {}
	lobby_guests = {}
	my_hero_uid = 0
	guest_summary = ""
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	local_peer = 1


## (Hôte) Confie un héros de l'expédition à un joueur connecté (1 : l'hôte le reprend).
func assign_hero(creature_id: int, peer: int) -> bool:
	if net_role != "host" or state == null or not peer in peers:
		return false
	var c := state.get_creature(creature_id)
	if c == null or not c.is_hero:
		return false
	c.owner_peer = peer
	_flush()
	return true


func _on_peer_connected(id: int) -> void:
	if net_role != "host":
		return
	if not id in peers:
		peers.append(id)
	player_names[id] = _clean_name("", id)
	peer_joined.emit(id)
	if playing and state != null:
		_send_sync(id, state.log_lines.duplicate(), [], [], true)
	_broadcast_lobby()


func _on_peer_disconnected(id: int) -> void:
	if net_role != "host":
		return
	peers.erase(id)
	player_names.erase(id)
	lobby_guests.erase(id)
	if playing and state != null:
		# Ses héros reviennent à l'hôte : la partie ne reste pas bloquée sur son tour.
		var n := 0
		for h in state.heroes():
			if h.owner_peer == id:
				h.owner_peer = 1
				n += 1
		if n > 0:
			state.say(Lang.f("Un joueur a quitté la partie : l'hôte reprend ses héros (%d).", [n]))
			_flush()
	peer_left.emit(id)
	_broadcast_lobby()


func _on_connected() -> void:
	local_peer = multiplayer.get_unique_id()
	_rpc_hello.rpc_id(1, player_name, str(ProjectSettings.get_setting("application/config/version", "")))
	net_connected.emit()


func _on_connection_failed() -> void:
	_relay_reason()
	leave_game()
	net_failed.emit()


func _on_server_disconnected() -> void:
	_relay_reason()
	leave_game()
	net_closed.emit()


## (Hôte) Envoie l'état à tous les autres joueurs. full : nouvelle expédition ou partie rechargée
## (le journal reçu remplace l'ancien).
func _sync_all(lines: Array, snd: Array, fx: Array, full := false) -> void:
	if net_role != "host" or state == null or not playing:
		return
	for id in peers:
		if id != 1:
			_send_sync(id, lines, snd, fx, full)


func _send_sync(id: int, lines: Array, snd: Array, fx: Array, full: bool) -> void:
	var data := {"state": state.net_dict(), "lines": lines, "sounds": snd, "fx": fx, "full": full, "peers": peers.duplicate(), "names": player_names.duplicate()}
	var raw := var_to_bytes(data)
	_rpc_sync.rpc_id(id, raw.compress(FileAccess.COMPRESSION_ZSTD), raw.size())


## Reçu par l'hôte : action d'un autre joueur, appliquée en son nom.
@rpc("any_peer", "call_remote", "reliable")
func _rpc_action(action: Dictionary) -> void:
	if net_role != "host" or state == null:
		return
	var clean := {}
	for k in action:
		if typeof(k) == TYPE_STRING and typeof(action[k]) in _NET_VALUE_TYPES:
			clean[k] = action[k]
	if typeof(clean.get("type")) != TYPE_STRING or (clean.has("dir") and typeof(clean["dir"]) != TYPE_VECTOR2I):
		return
	clean["peer"] = multiplayer.get_remote_sender_id()   # jamais celui annoncé par l'expéditeur
	state.apply_action(clean)
	_flush()


## Reçu de l'hôte : nouvel état de la partie, avec ce qui s'est passé depuis le précédent.
@rpc("authority", "call_remote", "reliable")
func _rpc_sync(packed: PackedByteArray, size: int) -> void:
	if net_role != "client":
		return
	var data = bytes_to_var(packed.decompress(size, FileAccess.COMPRESSION_ZSTD))
	if typeof(data) != TYPE_DICTIONARY or typeof(data.get("state")) != TYPE_DICTIONARY:
		return
	state = GameState.from_net(data["state"])
	remote_state = true
	waiting_reply = false
	peers = data.get("peers", [])
	player_names = data.get("names", player_names)
	_seen_log = state.log_total
	if data.get("full", false):
		# Nouvelle expédition ou partie rechargée : l'écran reprend le journal depuis l'état reçu.
		guest_summary = ""
		state_reset.emit()
		_emit([], data.get("sounds", []), data.get("fx", []))
	else:
		_emit(data.get("lines", []), data.get("sounds", []), data.get("fx", []))


# ---------------------------------------------------------------- salon
# Avant l'expédition, les joueurs se retrouvent au salon : chacun donne son nom et amène un héros
# de sa propre guilde (l'hôte aussi, qui choisit en plus la difficulté et le contrat) ; à la fin,
# chaque héros rentre dans la guilde de son joueur avec sa part de l'or. L'hôte lance l'expédition
# (start_net_expedition) ou reprend celle qu'il a en cours ; à la fin, back_to_lobby ramène
# tout le monde au salon pour la suivante.

## Le salon a changé (joueurs, groupe, propriétaires) : l'écran du salon se met à jour.
signal lobby_changed
## (Joueur qui a rejoint) L'hôte ramène tout le monde au salon.
signal lobby_opened

const NAME_MAX := 20


## Nom affichable d'un joueur.
func player_label(peer: int) -> String:
	return str(player_names.get(peer, Lang.f("Joueur %d", [peers.find(peer) + 1 if peer in peers else 0])))


func _clean_name(text: String, peer: int) -> String:
	var n := text.strip_edges().replace("[", "(").replace("]", ")").left(NAME_MAX)
	if n == "":
		n = Lang.t("Hôte") if peer == 1 else Lang.f("Joueur %d", [maxi(peers.find(peer) + 1, 2)])
	return n


## Propriétaire d'un héros au début d'une expédition ou d'une partie rechargée. En solo : le
## joueur local (tous les héros). Chez l'hôte : les siens pour lui, celui d'un autre joueur pour ce
## joueur (au départ, celui qui l'a amené ; à la reprise, celui qui porte le même nom), sinon l'hôte.
func _owner_for(h: Creature) -> int:
	if net_role != "host":
		return local_peer
	var p := int(_net_owners.get(h.uid, 1))
	if h.uid < 0 and not _net_owners.has(h.uid) and state != null:
		p = _peer_named(str(state.guests.get(h.uid, {}).get("name", "")))
	return p if p in peers else 1


## (Hôte) Joueur connecté qui porte ce nom (pas l'hôte), 1 sinon.
func _peer_named(text: String) -> int:
	for id in peers:
		if id != 1 and text != "" and str(player_names.get(id, "")) == text:
			return id
	return 1


## État du salon, tel que les joueurs le voient. Chez l'hôte, calculé ; ailleurs, le dernier reçu.
func lobby_view() -> Dictionary:
	if net_role != "host":
		return lobby
	var party: Array = []
	for uid in lobby_uids:
		var h := guild.hero(uid) if guild != null else null
		if h == null or h.dead:
			continue
		party.append({"uid": uid, "name": h.name, "cls": h.cls, "level": h.level, "owner": 1})
	for id in peers:
		if lobby_guests.has(id):
			var g: Dictionary = lobby_guests[id]
			party.append({"uid": -id, "name": str(g.get("name", "")), "cls": str(g.get("cls", "")), "level": int(g.get("level", 1)), "owner": id})
	var players: Array = []
	for id in peers:
		players.append([id, player_label(id)])
	var contract := ""
	if lobby_contract >= 0 and guild != null and lobby_contract < guild.board().size():
		contract = Contracts.title(guild.contracts[lobby_contract])
	return {"players": players, "party": party, "difficulty": lobby_difficulty, "contract": contract,
		"resume": playing == false and latest_slot(true) != ""}


func _broadcast_lobby() -> void:
	if net_role != "host":
		return
	var view := lobby_view()
	for id in peers:
		if id != 1:
			_rpc_lobby.rpc_id(id, view)
	if _relay != null and net_code != "":
		_relay.send_info(lobby_difficulty, playing)
	lobby_changed.emit()


## (Hôte) Groupe choisi pour la prochaine expédition (écran de choix du groupe).
func set_lobby_party(uids: Array, difficulty: String = "normal", contract_index: int = -1) -> void:
	if net_role != "host":
		return
	lobby_uids = uids.slice(0, 1)   # en multijoueur, chacun amène un seul héros, l'hôte aussi
	lobby_difficulty = difficulty
	lobby_contract = contract_index
	_broadcast_lobby()


## (Joueur qui a rejoint) Amène ce héros de sa propre guilde dans la partie (0 : n'en amène plus).
## Il est renvoyé à l'hôte, qui le garde pour la prochaine expédition.
func bring_hero(uid: int) -> void:
	if net_role != "client":
		return
	var h := guild.hero(uid) if guild != null and uid > 0 else null
	if h != null and h.dead:
		h = null
	my_hero_uid = h.uid if h != null else 0
	_rpc_bring.rpc_id(1, h.to_dict() if h != null else {})


## Héros reçu d'un joueur, s'il est plausible ; null sinon.
static func guest_hero(data: Dictionary) -> Creature:
	if not GameData.CLASSES.has(str(data.get("cls", ""))) or not GameData.RACES.has(str(data.get("race", ""))):
		return null
	var lvl := int(data.get("level", 0))
	if lvl < 1 or lvl > GameData.MAX_LEVEL or bool(data.get("dead", false)) or str(data.get("name", "")).strip_edges() == "":
		return null
	var c := Creature.from_dict(data)
	return c if c != null and c.max_hp > 0 else null


## (Hôte) Lance l'expédition préparée au salon, pour tous les joueurs.
func start_net_expedition() -> bool:
	if net_role != "host" or lobby_view()["party"].is_empty():
		return false
	var uids: Array = []
	var guests: Array = []
	for p in lobby_view()["party"]:
		if int(p["owner"]) == 1:
			uids.append(p["uid"])
		else:
			guests.append({"peer": int(p["owner"]), "name": player_label(int(p["owner"])), "hero": lobby_guests[int(p["owner"])]})
	playing = true
	_net_owners = {}
	start_expedition(uids, 0, lobby_difficulty, lobby_contract, guests)
	_net_owners = {}
	_broadcast_lobby()
	return true


## (Hôte) Reprend pour tous l'expédition en cours de l'hôte (sauvegarde la plus récente) ; chaque
## joueur retrouve le héros qu'il avait amené (d'après son nom), les autres reviennent à l'hôte.
func resume_net_expedition() -> bool:
	if net_role != "host":
		return false
	playing = true
	_net_owners = {}
	var ok := load_game()
	if not ok:
		playing = false
	_broadcast_lobby()
	return ok


## (Hôte) Fin de l'expédition ou retour au salon : tout le monde y revient.
func back_to_lobby() -> void:
	if net_role != "host":
		return
	playing = false
	for id in peers:
		if id != 1:
			_rpc_to_lobby.rpc_id(id)
	_broadcast_lobby()


@rpc("any_peer", "call_remote", "reliable")
func _rpc_hello(name_text: String, version: String) -> void:
	if net_role != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	var mine := str(ProjectSettings.get_setting("application/config/version", ""))
	if version != mine:
		_rpc_refused.rpc_id(id, Lang.f("Version différente : l'hôte joue la version %s, vous la version %s. Mettez le jeu à jour des deux côtés.", [mine, version]))
		get_tree().create_timer(0.5).timeout.connect(_kick.bind(id))   # le temps que le refus parte
		return
	player_names[id] = _clean_name(name_text, id)
	for line in chat_lines.slice(-20):
		_rpc_chat_line.rpc_id(id, line)
	if playing and state != null:
		# Un joueur qui revient (même nom) retrouve le héros qu'il avait amené.
		for h in state.heroes():
			if h.uid < 0 and h.owner_peer == 1 and str(state.guests.get(h.uid, {}).get("name", "")) == player_names[id]:
				h.owner_peer = id
				state.say(Lang.f("%s est de retour et reprend %s.", [player_names[id], h.name]))
		_flush()   # les autres voient son nom à côté de ses héros
	_broadcast_lobby()


func _kick(id: int) -> void:
	if net_role == "host" and id in multiplayer.get_peers():
		multiplayer.multiplayer_peer.disconnect_peer(id)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_bring(data: Dictionary) -> void:
	if net_role != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	if data.is_empty() or guest_hero(data) == null:
		lobby_guests.erase(id)
	else:
		lobby_guests[id] = data.duplicate(true)
	_broadcast_lobby()


## (Joueur qui a rejoint) Fin de l'expédition : son héros rentre dans sa guilde, avec sa part de l'or.
@rpc("authority", "call_remote", "reliable")
func _rpc_hero_back(data: Dictionary, uid: int, gold: int, lost: bool) -> void:
	if net_role != "client":
		return
	if guild == null:
		load_guild()
	var c := Creature.from_dict(data)
	var h := guild.hero(uid)
	if h == null:
		h = Creature.from_dict(data)   # renvoyé de la guilde entre-temps : il y revient
		guild.recruit(h)
	_bring_back(h, c, lost, Time.get_unix_time_from_system())
	guild.gold += gold
	save_guild()
	var lines: Array = [Lang.f("%s est mort (le temple de votre guilde peut le ramener à la vie).", [h.name]) if h.dead else Lang.f("%s est de retour dans votre guilde, niveau %d.", [h.name, h.level])]
	if gold > 0:
		lines.append(Lang.f("Votre part de l'or : %d po.", [gold]))
	if lost:
		lines.append(Lang.t("Son équipement est perdu dans le donjon."))
	guest_summary = "\n".join(lines)
	# Prêt pour la suite : le héros, mis à jour, reste amené (ou n'est plus amené s'il est mort).
	if my_hero_uid == h.uid or my_hero_uid == uid:
		bring_hero(0 if h.dead else h.uid)
	state_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_lobby(view: Dictionary) -> void:
	if net_role != "client":
		return
	lobby = view
	for pl in view.get("players", []):
		player_names[int(pl[0])] = str(pl[1])
	lobby_changed.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_to_lobby() -> void:
	if net_role == "client":
		lobby_opened.emit()


@rpc("authority", "call_remote", "reliable")
func _rpc_refused(reason: String) -> void:
	if net_role == "client":
		refused_reason = reason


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
	if state == null or remote_state:
		return false
	return _write(slot_path(slot), {"meta": _meta_for(state), "state": state.to_dict()})


func _ready() -> void:
	load_guild()
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)


## Reprend une sauvegarde ("" : l'expédition en cours la plus récente). Refusé pour une expédition
## terminée : ses héros sont déjà rentrés, elle serait réglée une seconde fois (or, butin, morts).
func load_game(slot: String = "") -> bool:
	if net_role == "client":
		return false
	if slot == "":
		slot = latest_slot(true)
	var data := _read(slot)
	if data.is_empty() or is_finished(slot):
		return false
	state = GameState.from_dict(data["state"])
	for h in state.heroes():
		h.owner_peer = _owner_for(h)
	_seen_log = state.log_total
	remote_state = false
	_sync_all(state.log_lines.duplicate(), [], [], true)
	return true


func delete_save(slot: String = "auto") -> void:
	var path := slot_path(slot)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


# ---------------------------------------------------------------- en ligne (relais)

## Héberge une partie en ligne, par le relais (_online_url()) : elle apparaît dans la liste des
## parties des autres joueurs, sans port à ouvrir. Résultat : lobby_changed avec net_code, ou
## net_failed (refused_reason dit pourquoi).
func host_online() -> Error:
	leave_game()
	var p := RelayPeer.new()
	var err := p.start_host(_online_url(), _clean_name(player_name, 1), _game_version())
	if err != OK:
		return err
	p.hosted.connect(_on_relay_hosted)
	multiplayer.multiplayer_peer = p
	_relay = p
	net_role = "host"
	net_online = true
	net_code = ""
	local_peer = 1
	peers = [1]
	player_names = {1: _clean_name(player_name, 1)}
	playing = false
	refused_reason = ""
	return OK


## Rejoint la partie en ligne de ce code (liste des parties). Résultat : net_connected ou
## net_failed (refused_reason dit pourquoi : partie fermée, complète, autre version...).
func join_online(code: String) -> Error:
	leave_game()
	var p := RelayPeer.new()
	var err := p.start_join(_online_url(), code, _clean_name(player_name, 2), _game_version())
	if err != OK:
		return err
	multiplayer.multiplayer_peer = p
	_relay = p
	net_role = "client"
	net_online = true
	net_code = code
	refused_reason = ""
	return OK


## Adresse du relais (autoload EnLigne, cherché à l'exécution : les deux autoloads se citent).
func _online_url() -> String:
	var o := get_node_or_null("/root/EnLigne")
	return str(o.url) if o != null else ""


static func _game_version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


func _on_relay_hosted(code: String) -> void:
	net_code = code
	_broadcast_lobby()


## Connexion au relais refusée ou perdue : raison à afficher (sauf si l'hôte en a déjà donné une).
func _relay_reason() -> void:
	if _relay == null or refused_reason != "":
		return
	refused_reason = relay_message(_relay.reason, _relay.reason_version, _relay.reason_until)


## Texte d'une raison donnée par le relais (voir RelayPeer.reason).
static func relay_message(reason: String, host_version := "", until := 0.0) -> String:
	match reason:
		"banni":
			return Lang.f("Accès au serveur en ligne suspendu jusqu'au %s.", [RelayPeer.local_time(until)])
		"introuvable":
			return Lang.t("Cette partie n'existe plus : l'hôte l'a fermée.")
		"complete":
			return Lang.t("Cette partie est complète.")
		"version":
			return Lang.f("Version différente : l'hôte joue la version %s, vous la version %s. Mettez le jeu à jour des deux côtés.", [host_version, _game_version()])
		"trop":
			return Lang.t("Trop de connexions depuis votre adresse : fermez les autres fenêtres du jeu.")
		"fermee":
			return Lang.t("L'hôte a fermé la partie.")
		"exclu":
			return Lang.t("L'hôte vous a retiré de la partie.")
		"perdue":
			return Lang.t("Connexion au serveur en ligne perdue.")
	return Lang.t("Serveur en ligne injoignable : vérifiez votre connexion à Internet.")


# ---------------------------------------------------------------- chat de la partie

## Message reçu dans le chat de la partie (salon et jeu) : {peer, nom, texte}.
signal chat_received(line: Dictionary)

const CHAT_BURST := 3.0
const CHAT_REFILL_MS := 2000.0


## Envoie un message dans le chat de la partie (l'hôte le transmet à tous).
func send_chat(text: String) -> void:
	text = RelayPeer.clean_chat(text)
	if text == "":
		return
	if net_role == "host":
		_add_chat(1, text)
	elif net_role == "client":
		_rpc_chat.rpc_id(1, text)


@rpc("any_peer", "call_remote", "reliable")
func _rpc_chat(text: String) -> void:
	if net_role != "host":
		return
	var id := multiplayer.get_remote_sender_id()
	# Anti-rafale : quelques messages d'affilée, puis un toutes les 2 secondes.
	var now := float(Time.get_ticks_msec())
	var t: Array = _chat_tokens.get(id, [CHAT_BURST, now])
	var tokens := minf(CHAT_BURST, float(t[0]) + (now - float(t[1])) / CHAT_REFILL_MS)
	if tokens < 1.0:
		_chat_tokens[id] = [tokens, now]
		return
	_chat_tokens[id] = [tokens - 1.0, now]
	text = RelayPeer.clean_chat(text)
	if text != "":
		_add_chat(id, text)


func _add_chat(id: int, text: String) -> void:
	var line := {"peer": id, "nom": player_label(id), "texte": text}
	chat_lines.append(line)
	chat_lines = chat_lines.slice(-50)
	chat_received.emit(line)
	for p in peers:
		if p != 1:
			_rpc_chat_line.rpc_id(p, line)


@rpc("authority", "call_remote", "reliable")
func _rpc_chat_line(line: Dictionary) -> void:
	if net_role != "client":
		return
	var clean := {"peer": int(line.get("peer", 0)), "nom": str(line.get("nom", "")).left(NAME_MAX + 4), "texte": RelayPeer.clean_chat(str(line.get("texte", "")))}
	chat_lines.append(clean)
	chat_lines = chat_lines.slice(-50)
	chat_received.emit(clean)
