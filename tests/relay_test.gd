extends SceneTree
## Test du jeu en ligne par le relais (serveur/relais), sans affichage. Le relais doit tourner :
##   cd serveur/relais && npx wrangler dev --port 8787
##   Godot --headless --path . -s tests/relay_test.gd [-- --relais=ws://127.0.0.1:8787/ws]
## Vérifie la liste des parties et le chat du menu (anti-rafale, texte nettoyé), une partie
## hébergée et rejointe par le relais (salon, expédition, actions, chat de la partie), les refus
## (autre version, partie inconnue, relais injoignable), le départ d'un joueur et la fermeture par
## l'hôte. Fichiers de test seulement (guilde, sauvegardes et réglages du joueur jamais touchés).

const SessionScript := preload("res://scripts/net/game_session.gd")
const OnlineScript := preload("res://scripts/net/online.gd")
const GUILD_FILES := ["user://guilde_test_relais_hote.txt", "user://guilde_test_relais_client.txt"]
const SAVE_DIR := "user://sauvegardes_test_relais/"
const SETTINGS := "user://en_ligne_test_relais.cfg"

var failures := 0
var url := "ws://127.0.0.1:8787/ws"


func _initialize() -> void:
	TranslationServer.set_locale("fr")
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--relais="):
			url = a.trim_prefix("--relais=")
	_run()


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("  ÉCHEC : ", msg)


func _make(node_name: String, guild_file: String, player: String) -> Node:
	var holder := Node.new()
	holder.name = node_name
	root.add_child(holder)
	set_multiplayer(SceneMultiplayer.new(), holder.get_path())
	var s: Node = SessionScript.new()
	s.name = "Session"
	s.guild_path = guild_file
	s.save_dir = SAVE_DIR
	s.player_name = player
	holder.add_child(s)
	return s


func _hall() -> Node:
	var h: Node = OnlineScript.new()
	h.url = url
	h.settings_path = SETTINGS
	root.add_child(h)
	return h


func _until(cond: Callable, timeout := 8.0) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


func _game(h: Node, code: String) -> Dictionary:
	for g in h.games:
		if str(g.get("code", "")) == code:
			return g
	return {}


func _run() -> void:
	await process_frame
	print("- Relais en ligne : ", url)
	var enligne: Node = root.get_node("EnLigne")
	enligne.url = url
	enligne.settings_path = SETTINGS
	var main_session: Node = root.get_node("Session")
	main_session.player_name = "Testeur"

	# --- menu : liste des parties et chat
	var h1 := _hall()
	var h2 := _hall()
	h1.connect_hall()
	h2.connect_hall()
	var ok: bool = await _until(func(): return h1.status == "on" and h2.status == "on")
	check(ok, "deux joueurs du menu connectés au relais (%s, %s)" % [h1.status, h2.status])
	if not ok:
		print("  Relais injoignable : lancez « npx wrangler dev --port 8787 » dans serveur/relais.")
		_finish()
		return
	var got: Array = []
	h2.chat_added.connect(func(l): got.append(l))
	var tag := "essai %d" % randi()
	h1.send_chat("  %s [b]gras[/b]\nfin  " % tag)
	ok = await _until(func(): return got.any(func(l): return str(l["texte"]).begins_with(tag)))
	var line: Dictionary = got.filter(func(l): return str(l["texte"]).begins_with(tag)).back() if ok else {}
	check(ok and line["nom"] == "Testeur", "message du chat du menu reçu par l'autre joueur, avec le nom")
	check(ok and line["texte"] == "%s (b)gras(/b) fin" % tag, "texte nettoyé (une ligne, sans mise en forme) : %s" % line.get("texte", ""))
	var h3 := _hall()
	h3.connect_hall()
	ok = await _until(func(): return h3.status == "on")
	check(ok and h3.chat.any(func(l): return str(l["texte"]).begins_with(tag)), "un arrivant reçoit les derniers messages")
	var slow: Array = []
	h1.chat_added.connect(func(l): if l["nom"] == "": slow.append(l))
	for i in 6:
		h1.send_chat("rafale %d" % i)
	ok = await _until(func(): return slow.size() > 0)
	check(ok, "rafale de messages freinée (avis « Doucement »)")
	var long_text := "x".repeat(500)
	h1._ws.send_text(JSON.stringify({"t": "chat", "texte": long_text}))   # client modifié
	await _until(func(): return false, 2.5)
	check(not got.any(func(l): return str(l["texte"]).length() > 200), "message trop long coupé par le relais")

	# --- partie en ligne : hôte et joueur
	var host := _make("Hote", GUILD_FILES[0], "Alice")
	var cli := _make("Client", GUILD_FILES[1], "Bob")
	var uids: Array = []
	for sp in [["Brak", "nain", "guerrier"], ["Lia", "elfe", "magicien"]]:
		var hero := Creature.make_hero(sp[0], sp[1], sp[2], GameData.assign_scores(sp[2], GameData.STANDARD_ARRAY))
		host.guild.recruit(hero)
		uids.append(hero.uid)
	check(host.host_online() == OK, "l'hôte ouvre une partie en ligne")
	ok = await _until(func(): return host.net_code != "")
	var code: String = host.net_code
	check(ok and code.length() == 5, "le relais donne un code à la partie (%s)" % code)
	ok = await _until(func(): return _game(h2, code).get("nom", "") == "Alice")
	check(ok and int(_game(h2, code)["joueurs"]) == 1 and not _game(h2, code)["enCours"], "la partie apparaît dans la liste du menu (%s)" % [_game(h2, code)])

	check(cli.join_online(code) == OK, "le joueur rejoint la partie par son code")
	ok = await _until(func(): return cli.local_peer != 1 and cli.lobby.get("players", []).size() == 2 and host.player_names.get(cli.local_peer, "") == "Bob")
	check(ok, "connexion par le relais établie, noms échangés")
	ok = await _until(func(): return int(_game(h2, code).get("joueurs", 0)) == 2)
	check(ok, "liste du menu à jour : 2 joueurs")

	host.set_lobby_party(uids, "facile", -1)
	ok = await _until(func(): return cli.lobby.get("party", []).size() == 2)
	check(ok, "le joueur voit le groupe choisi")
	check(host.set_lobby_owner(uids[1], cli.local_peer), "l'hôte confie Lia au joueur")
	ok = await _until(func(): return _game(h2, code).get("titre", "") == "facile")
	check(ok, "difficulté affichée dans la liste")

	# Chat de la partie
	var host_chat: Array = []
	var cli_chat: Array = []
	host.chat_received.connect(func(l): host_chat.append(l))
	cli.chat_received.connect(func(l): cli_chat.append(l))
	cli.send_chat("Salut [i]tous[/i]")
	host.send_chat("Prêts ?")
	ok = await _until(func(): return host_chat.size() == 2 and cli_chat.size() == 2)
	check(ok, "chat de la partie reçu des deux côtés (%d, %d)" % [host_chat.size(), cli_chat.size()])
	check(ok and cli_chat.map(func(l): return l["nom"] + ":" + l["texte"]) == host_chat.map(func(l): return l["nom"] + ":" + l["texte"]), "même ordre chez l'hôte et le joueur")
	check(ok and host_chat.any(func(l): return l["nom"] == "Bob" and l["texte"] == "Salut [i]tous[/i]" and l["peer"] == cli.local_peer), "message du joueur avec son nom (texte gardé tel quel, échappé à l'affichage)")
	for i in 6:
		cli.send_chat("vite %d" % i)
	await _until(func(): return false, 1.5)
	check(host_chat.size() <= 2 + 4, "rafale freinée par l'hôte (%d messages reçus)" % (host_chat.size() - 2))

	# Expédition
	check(host.start_net_expedition(), "l'hôte lance l'expédition")
	ok = await _until(func(): return cli.state != null)
	check(ok and var_to_str(cli.state.net_dict()) == var_to_str(host.state.net_dict()), "état reçu par le relais identique à celui de l'hôte")
	ok = await _until(func(): return bool(_game(h2, code).get("enCours", false)))
	check(ok, "liste du menu : partie en expédition")
	var st: GameState = host.state
	st.creatures = st.creatures.filter(func(c): return c.is_hero)
	st.mode = GameState.EXPLORE
	host._flush()
	await _until(func(): return cli.state.creatures.size() == st.creatures.size())
	var before: Vector2i = st.leader().pos
	var dir := Vector2i(1, 0)
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		if st.can_step(before, d) and st.creature_at(before + d) == null:
			dir = d
			break
	cli.submit({"type": "move", "dir": dir})
	ok = await _until(func(): return host.state.leader().pos != before and cli.state.leader().pos == host.state.leader().pos)
	check(ok, "déplacement du joueur appliqué par l'hôte et renvoyé par le relais")

	# Refus : autre version, partie inconnue, relais injoignable
	var other := RelayPeer.new()
	other.start_join(url, code, "Zed", "0.0.0")
	ok = await _until(func():
		other.poll()
		return other.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED)
	check(ok and other.reason == "version" and other.reason_version == enligne.version(), "autre version refusée par le relais (%s)" % other.reason)
	var lost := _make("Perdu", GUILD_FILES[1], "Zoé")
	var failed := [false]
	lost.net_failed.connect(func(): failed[0] = true)
	check(lost.join_online("ZZZZZ") == OK, "tentative sur un code inconnu")
	ok = await _until(func(): return failed[0])
	check(ok and lost.refused_reason.begins_with("Cette partie n'existe plus"), "code inconnu refusé (%s)" % lost.refused_reason)
	enligne.url = "ws://127.0.0.1:9/ws"
	failed[0] = false
	check(lost.host_online() == OK, "hébergement lancé vers un relais absent")
	ok = await _until(func(): return failed[0], 15.0)
	check(ok and lost.refused_reason.begins_with("Serveur en ligne injoignable"), "relais injoignable signalé (%s)" % lost.refused_reason)
	enligne.url = url

	# Départ d'un joueur, puis fermeture par l'hôte
	var left: Array = []
	host.peer_left.connect(func(id): left.append(id))
	var bob: int = cli.local_peer
	cli.leave_game()
	ok = await _until(func(): return bob in left)
	check(ok and host.state.heroes().all(func(h): return h.owner_peer == 1), "joueur parti : l'hôte reprend ses héros")
	ok = await _until(func(): return int(_game(h2, code).get("joueurs", 0)) == 1)
	check(ok, "liste du menu à jour après le départ")
	var cli2 := _make("Client2", GUILD_FILES[1], "Chloé")
	var closed := [false]
	cli2.net_closed.connect(func(): closed[0] = true)
	cli2.join_online(code)
	ok = await _until(func(): return cli2.state != null)
	check(ok, "un joueur arrive en pleine expédition et reçoit l'état")
	host.leave_game()
	ok = await _until(func(): return closed[0])
	check(ok and cli2.refused_reason == "L'hôte a fermé la partie." and cli2.net_role == "", "l'hôte ferme : le joueur est prévenu (%s)" % cli2.refused_reason)
	ok = await _until(func(): return _game(h2, code).is_empty())
	check(ok, "partie retirée de la liste du menu")
	_finish()


func _finish() -> void:
	for f in GUILD_FILES + [SETTINGS]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	if DirAccess.dir_exists_absolute(SAVE_DIR):
		for f in DirAccess.get_files_at(SAVE_DIR):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_DIR + f))
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_DIR))
	print("==== %s ====" % ("RELAIS OK" if failures == 0 else "%d ÉCHEC(S)" % failures))
	quit(1 if failures > 0 else 0)
