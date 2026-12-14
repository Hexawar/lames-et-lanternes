extends SceneTree
## Test du multijoueur en réseau, sans affichage :
##   Godot --headless --path . -s tests/net_test.gd
## Un hôte et des joueurs qui le rejoignent, reliés en ENet sur cette machine (127.0.0.1), dans le
## même processus : chacun a son propre Session et sa propre API multijoueur. Vérifie le salon
## (noms, héros amené par chaque joueur depuis sa guilde, version différente refusée), le départ en expédition,
## l'état reçu, le tour de chaque joueur, les actions refusées, l'IA jouée par l'hôte seul, le
## départ et l'arrivée d'un joueur, le retour au salon et la fermeture. Fichiers de test seulement
## (guilde et sauvegardes du joueur jamais touchées).

const SessionScript := preload("res://scripts/net/game_session.gd")
const GUILD_FILES := ["user://guilde_test_reseau_hote.txt", "user://guilde_test_reseau_client.txt"]
const SAVE_DIR := "user://sauvegardes_test_reseau/"

var failures := 0


func _initialize() -> void:
	TranslationServer.set_locale("fr")
	_run()


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("  ÉCHEC : ", msg)


## Un Session sous son propre nœud racine, avec sa propre API multijoueur.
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


## Attend (au plus timeout secondes) que la condition soit vraie, en laissant le réseau tourner.
func _until(cond: Callable, timeout := 5.0) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000)
	while not cond.call():
		if Time.get_ticks_msec() > end:
			return false
		await process_frame
	return true


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _same(a: GameState, b: GameState) -> bool:
	return a != null and b != null and var_to_str(a.net_dict()) == var_to_str(b.net_dict())


func _owner_in_lobby(s: Node, uid: int) -> int:
	for p in s.lobby_view().get("party", []):
		if int(p["uid"]) == uid:
			return int(p["owner"])
	return -1


func _run() -> void:
	await process_frame   # la racine n'est dans l'arbre qu'après _initialize
	print("- Réseau : hôte et joueurs sur cette machine")
	var host := _make("Hote", GUILD_FILES[0], "Alice")
	var cli := _make("Client", GUILD_FILES[1], "  Bob [le brave]  ")
	var joined := []
	var left := []
	host.peer_joined.connect(func(id): joined.append(id))
	host.peer_left.connect(func(id): left.append(id))
	var got_lines := []
	var resets := [0]
	var lobby_opened := [0]
	cli.log_added.connect(func(lines): got_lines.append_array(lines))
	cli.state_reset.connect(func(): resets[0] += 1)
	cli.lobby_opened.connect(func(): lobby_opened[0] += 1)

	# Guildes (fichiers de test) : Brak et Gor chez l'hôte, Lia et Nim chez le joueur.
	var uids: Array = []
	for sp in [["Brak", "nain", "guerrier", host], ["Lia", "elfe", "magicien", cli], ["Gor", "humain", "clerc", host], ["Nim", "halfelin", "roublard", cli]]:
		var h := Creature.make_hero(sp[0], sp[1], sp[2], GameData.assign_scores(sp[2], GameData.STANDARD_ARRAY))
		sp[3].guild.recruit(h)
		uids.append(h.uid)
	cli.save_guild()   # relue par les joueurs qui partagent ce fichier plus bas
	var lia_uid: int = uids[1]

	# Connexion et noms
	var port := 24700 + randi() % 200
	check(host.host_game(port) == OK, "l'hôte ouvre la partie sur le port %d" % port)
	check(cli.join_game("127.0.0.1", port) == OK, "le joueur lance la connexion")
	var ok: bool = await _until(func(): return cli.local_peer != 1 and cli.lobby.get("players", []).size() == 2 and host.player_names.get(cli.local_peer, "") == "Bob (le brave)")
	check(ok, "connexion établie et nom reçu (%s)" % [host.player_names])
	check(host.net_role == "host" and cli.net_role == "client", "rôles hôte / joueur")
	check(joined == [cli.local_peer] and cli.local_peer in host.peers, "l'hôte voit le joueur arriver (%s)" % [joined])
	check(cli.player_label(1) == "Alice" and host.player_label(cli.local_peer) == "Bob (le brave)", "noms des joueurs vus des deux côtés")
	check(cli.state == null, "pas d'expédition reçue tant que l'hôte est au salon")

	# Salon : l'hôte amène un seul héros de sa guilde, le joueur un de la sienne.
	host.set_lobby_party([uids[0], uids[2]], "facile", -1)
	ok = await _until(func(): return cli.lobby.get("party", []).size() == 1)
	check(ok and cli.lobby["difficulty"] == "facile" and host.lobby_uids == [uids[0]], "un seul héros pour l'hôte, difficulté vue par le joueur")
	cli.bring_hero(uids[3])
	ok = await _until(func(): return _owner_in_lobby(cli, -cli.local_peer) == cli.local_peer)
	check(ok and cli.lobby["party"][1]["name"] == "Nim", "le joueur amène Nim de sa guilde")
	cli.bring_hero(lia_uid)
	ok = await _until(func(): return cli.lobby["party"].size() == 2 and cli.lobby["party"][1]["name"] == "Lia")
	check(ok and cli.my_hero_uid == lia_uid, "un héros par joueur : Lia remplace Nim")
	cli.bring_hero(0)
	ok = await _until(func(): return cli.lobby["party"].size() == 1)
	check(ok, "le joueur peut ne plus amener de héros")
	cli._rpc_bring.rpc_id(1, {"name": "Triche", "cls": "dragon", "race": "elfe", "level": 99})
	await _wait(20)
	check(not host.lobby_guests.has(cli.local_peer), "héros invraisemblable refusé")
	cli.bring_hero(lia_uid)
	ok = await _until(func(): return _owner_in_lobby(cli, -cli.local_peer) == cli.local_peer)
	check(ok, "le joueur amène Lia")

	# Version différente : refusée, avec la raison.
	var cli3 := _make("Client3", GUILD_FILES[1], "Zed")
	var closed3 := [false]
	cli3.net_closed.connect(func(): closed3[0] = true)
	check(cli3.join_game("127.0.0.1", port) == OK, "un joueur d'une autre version se connecte")
	ok = await _until(func(): return cli3.local_peer != 1)
	cli3._rpc_hello.rpc_id(1, "Zed", "0.0.0")
	ok = await _until(func(): return closed3[0], 10.0)
	check(ok and cli3.refused_reason.begins_with("Version différente"), "version différente refusée (%s)" % cli3.refused_reason)
	ok = await _until(func(): return host.peers.size() == 2, 10.0)
	check(ok, "le joueur refusé n'est plus dans la partie")

	# L'hôte lance l'expédition : le joueur reçoit l'état complet, avec Lia à lui.
	check(host.start_net_expedition(), "l'hôte lance l'expédition")
	ok = await _until(func(): return cli.state != null)
	check(ok, "le joueur reçoit l'expédition de l'hôte")
	check(_same(host.state, cli.state), "état du joueur identique à celui de l'hôte")
	check(cli.remote_state and not host.remote_state, "l'état du joueur est marqué comme celui de l'hôte")
	check(resets[0] == 1 and got_lines.is_empty() and cli.state.log_lines == host.state.log_lines, "journal de départ reçu avec l'état, sans doublon (%d lignes en plus)" % got_lines.size())
	check(cli.peers.size() == 2, "liste des joueurs reçue")
	var brak: Creature = host.state.heroes()[0]
	var lia: Creature = host.state.heroes()[1]
	check(host.state.heroes().size() == 2 and lia.name == "Lia" and lia.owner_peer == cli.local_peer and brak.owner_peer == 1, "chacun joue le héros qu'il a amené")
	check(lia.uid < 0 and host.state.guests[lia.uid] == {"name": "Bob (le brave)", "uid": lia_uid} and cli.state.guests.has(lia.uid), "héros du joueur marqué comme venant de sa guilde")
	check(host.state.difficulty == "facile", "difficulté du salon")
	var raw := var_to_bytes(host.state.net_dict())
	print("  état : %d octets, %d compressé" % [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD).size()])

	# Le joueur ne sauvegarde pas, ne charge pas et ne rentre pas à la guilde : c'est l'expédition de l'hôte.
	check(not cli.save_game("1") and not cli.load_game(), "ni sauvegarde ni chargement chez le joueur")
	cli.state.victory = true
	check(cli.finish_expedition().begins_with("Expédition de l'hôte") and not cli.state.settled, "pas de retour à la guilde chez le joueur")
	cli.state.victory = false

	# Terrain d'essai : aucun autre monstre, héros solides (le combat plus bas dure sans mort).
	host.state.creatures = host.state.creatures.filter(func(c): return c.is_hero)
	host.state.mode = GameState.EXPLORE   # le départ peut être au contact de monstres
	host.state.order.clear()
	host.state.turn_index = 0
	for h in host.state.heroes():
		h.max_hp = 500
		h.hp = 500
	host._flush()
	ok = await _until(func(): return _same(host.state, cli.state))
	check(ok, "changement fait par l'hôte renvoyé au joueur")

	# Hors combat, le joueur déplace le groupe : l'action passe par l'hôte.
	var lead_pos: Vector2i = host.state.leader().pos
	var moved := false
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]:
		if host.state.can_step(lead_pos, d) and host.state.creature_at(lead_pos + d) == null:
			check(cli.submit({"type": "move", "dir": d}) and cli.waiting_reply, "action envoyée, réponse attendue")
			check(host.state.leader().pos == lead_pos, "l'action n'est pas appliquée avant d'arriver chez l'hôte")
			ok = await _until(func(): return cli.state.leader().pos == lead_pos + d and host.state.leader().pos == lead_pos + d)
			moved = ok
			break
	check(moved and not cli.waiting_reply, "déplacement du joueur appliqué par l'hôte et renvoyé")
	check(_same(host.state, cli.state), "états identiques après le déplacement")

	# Action mal formée ou trafiquée : ignorée sans erreur.
	var before := var_to_str(host.state.net_dict())
	cli._rpc_action.rpc_id(1, {"type": "move", "dir": "nord"})
	cli._rpc_action.rpc_id(1, {"type": "move", "dir": [1, 0]})
	cli._rpc_action.rpc_id(1, {"dir": Vector2i(1, 0)})
	await _wait(20)
	check(var_to_str(host.state.net_dict()) == before, "action mal formée ignorée")

	# Combat : chacun joue ses héros, l'hôte seul les monstres.
	var foe: Creature = host.state._spawn("gobelin", host.state.leader().pos + Vector2i(3, 0))
	foe.awake = true
	host.state.start_combat()
	host._flush()
	ok = await _until(func(): return cli.state.mode == GameState.COMBAT)
	check(ok, "le joueur voit le combat commencer")

	var client_turns := 0
	var host_turns := 0
	var ai_turns := 0
	for step in 40:
		var s: GameState = host.state
		if s.mode != GameState.COMBAT or s.game_over:
			break
		var actor := s.current_actor()
		var ti := s.turn_index
		var rn := s.round_num
		var turn_moved := func(): return host.state.turn_index != ti or host.state.round_num != rn or host.state.mode != GameState.COMBAT
		if s.is_ai_turn():
			ai_turns += 1
			cli.step_ai()
			await _wait(5)
			check(host.state.turn_index == ti and host.state.round_num == rn, "le joueur ne fait pas jouer les monstres")
			host.step_ai()
		elif actor.owner_peer == cli.local_peer:
			client_turns += 1
			cli.submit({"type": "end_turn"})
			ok = await _until(turn_moved)
			check(ok, "le joueur termine le tour de son héros (%s)" % actor.name)
		else:
			host_turns += 1
			# Le joueur tente de jouer le héros de l'hôte, même en se faisant passer pour lui.
			cli._rpc_action.rpc_id(1, {"type": "end_turn", "peer": 1})
			cli.submit({"type": "end_turn"})
			await _wait(20)
			check(not turn_moved.call(), "le joueur ne joue pas le héros de l'hôte (%s)" % actor.name)
			host.submit({"type": "end_turn"})
		ok = await _until(func(): return _same(host.state, cli.state))
		check(ok, "états identiques après chaque tour")
		if client_turns >= 2 and host_turns >= 2 and ai_turns >= 2:
			break
	check(client_turns >= 1 and host_turns >= 1 and ai_turns >= 1, "tours du joueur, de l'hôte et des monstres joués (%d, %d, %d)" % [client_turns, host_turns, ai_turns])

	# Nouveau venu en cours d'expédition : il reçoit tout de suite l'état et le journal.
	var cli2 := _make("Client2", GUILD_FILES[1], "Chloé")
	var resets2 := [0]
	cli2.state_reset.connect(func(): resets2[0] += 1)
	check(cli2.join_game("127.0.0.1", port) == OK, "un second joueur se connecte")
	ok = await _until(func(): return cli2.state != null)
	check(ok and resets2[0] == 1 and _same(host.state, cli2.state), "le second joueur reçoit l'expédition en cours")
	ok = await _until(func(): return cli2.player_label(cli2.local_peer) == "Chloé" and cli.player_label(cli2.local_peer) == "Chloé")
	check(ok, "le nom du nouveau venu est connu de tous")

	# Sauvegarde de l'hôte faite en réseau, rechargée en solo : il reprend tous les héros.
	check(host.save_game("1"), "l'hôte sauvegarde l'expédition")
	var solo := _make("Solo", GUILD_FILES[0], "Alice")
	check(solo.load_game("1") and solo.state.heroes().all(func(h): return h.owner_peer == 1), "rechargée en solo, l'expédition rend tous les héros au joueur")
	solo.get_parent().queue_free()

	# Départ d'un joueur : l'hôte reprend ses héros.
	var bob: int = cli.local_peer
	cli.leave_game()
	ok = await _until(func(): return bob in left, 15.0)
	check(ok and bob not in host.peers, "l'hôte voit le joueur partir")
	check(host.state.get_creature(lia.id).owner_peer == 1, "l'hôte reprend le héros du joueur parti")
	check(not host.lobby_guests.has(bob), "au salon, le héros du joueur parti n'est plus amené")
	check(cli.net_role == "" and cli.state != null and cli.remote_state and not cli.save_game("1"), "le joueur parti garde l'affichage, sans sauvegarde")

	# Il revient (même nom) : il retrouve son héros.
	var cli4 := _make("Client4", GUILD_FILES[1], "  Bob [le brave]  ")
	check(cli4.join_game("127.0.0.1", port) == OK, "le joueur parti se reconnecte")
	ok = await _until(func(): return cli4.local_peer != 1 and host.state.get_creature(lia.id).owner_peer == cli4.local_peer)
	check(ok and host.state.log_lines.any(func(l): return str(l).contains("est de retour et reprend Lia")), "le joueur revenu retrouve son héros")

	# Retour au salon : le second joueur y revient, et ne reçoit plus d'état.
	host.back_to_lobby()
	var lobby2 := [0]
	cli2.lobby_opened.connect(func(): lobby2[0] += 1)
	ok = await _until(func(): return lobby2[0] == 1)
	check(ok, "le joueur revient au salon avec l'hôte")
	var resets_before: int = resets2[0]
	host.state.say("ligne de test")
	host._flush()
	await _wait(20)
	check(resets2[0] == resets_before and not "ligne de test" in cli2.state.log_lines, "plus d'état envoyé au salon")
	ok = await _until(func(): return cli2.lobby.get("resume", false))
	check(ok, "le salon propose de reprendre l'expédition sauvegardée")

	# Fin de l'expédition : chaque héros rentre dans la guilde de son joueur, l'or est partagé.
	var host_gold: int = host.guild.gold
	var cli_gold: int = cli4.guild.gold
	var lia_end: Creature = host.state.get_creature(lia.id)
	lia_end.xp += 300
	lia_end.equipment["weapon"] = "dague"
	host.state.victory = true
	host.state.gold = 101
	host.state.loot = []
	var summary: String = host.finish_expedition()
	ok = await _until(func(): return cli4.guild.gold == cli_gold + 50)
	var lia_home: Creature = cli4.guild.hero(lia_uid)
	check(ok and lia_home != null and lia_home.xp == lia_end.xp and lia_home.equipment.get("weapon", "") == "dague", "le héros du joueur rentre dans sa guilde (PX, équipement), avec sa part de l'or")
	check(host.guild.gold == host_gold + 51 and host.guild.heroes.size() == 2 and summary.contains("guilde de Bob (le brave)"), "l'hôte garde le reste de l'or, sans le héros du joueur (%d)" % (host.guild.gold - host_gold))
	check(cli4.finish_expedition() == cli4.guest_summary and cli4.guest_summary.contains("Votre part de l'or : 50 po") and cli4.guest_summary.contains("Lia est de retour dans votre guilde"), "bilan du joueur : son héros et sa part (%s)" % cli4.guest_summary)
	var saved = str_to_var(FileAccess.get_file_as_string(GUILD_FILES[1]))
	check(saved is Dictionary and int(saved["gold"]) == cli_gold + 50, "guilde du joueur enregistrée")

	# L'hôte ferme la partie : le joueur est prévenu.
	var closed := [false]
	cli2.net_closed.connect(func(): closed[0] = true)
	host.leave_game()
	ok = await _until(func(): return closed[0], 10.0)
	check(ok and cli2.net_role == "", "le joueur est prévenu quand l'hôte ferme la partie")
	check(host.net_role == "" and host.state != null, "l'hôte garde sa partie après la fermeture")
	check(not host.load_game("1"), "expédition terminée : sa sauvegarde n'est plus rechargeable")

	for f in GUILD_FILES:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	for f in DirAccess.get_files_at(SAVE_DIR):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_DIR + f))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_DIR))
	if failures == 0:
		print("==== RÉSEAU OK ====")
	else:
		print("==== %d ÉCHEC(S) ====" % failures)
	quit(1 if failures > 0 else 0)
