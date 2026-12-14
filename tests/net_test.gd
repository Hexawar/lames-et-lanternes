extends SceneTree
## Test du multijoueur en réseau, sans affichage :
##   Godot --headless --path . -s tests/net_test.gd
## Un hôte et un joueur qui le rejoint, reliés en ENet sur cette machine (127.0.0.1), dans le même
## processus : chacun a son propre Session et sa propre API multijoueur. Vérifie la connexion,
## l'état reçu, le tour de chaque joueur, les actions refusées, l'IA jouée par l'hôte seul et le
## départ d'un joueur. Ne touche ni aux sauvegardes ni à la guilde du joueur.

const SessionScript := preload("res://scripts/net/game_session.gd")
const GUILD_FILES := ["user://guilde_test_reseau_hote.txt", "user://guilde_test_reseau_client.txt"]

var failures := 0


func _initialize() -> void:
	TranslationServer.set_locale("fr")
	_run()


func check(cond: bool, msg: String) -> void:
	if not cond:
		failures += 1
		print("  ÉCHEC : ", msg)


## Un Session sous son propre nœud racine, avec sa propre API multijoueur.
func _make(node_name: String, guild_file: String) -> Node:
	var holder := Node.new()
	holder.name = node_name
	root.add_child(holder)
	set_multiplayer(SceneMultiplayer.new(), holder.get_path())
	var s: Node = SessionScript.new()
	s.name = "Session"
	s.guild_path = guild_file
	s.save_dir = "user://sauvegardes_test/"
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


func _party() -> Array:
	var out: Array = []
	for sp in [["Brak", "nain", "guerrier"], ["Lia", "elfe", "magicien"]]:
		out.append(Creature.make_hero(sp[0], sp[1], sp[2], GameData.assign_scores(sp[2], GameData.STANDARD_ARRAY)))
	return out


func _run() -> void:
	await process_frame   # la racine n'est dans l'arbre qu'après _initialize
	print("- Réseau : hôte et joueur sur cette machine")
	var host := _make("Hote", GUILD_FILES[0])
	var cli := _make("Client", GUILD_FILES[1])
	var joined := []
	var left := []
	host.peer_joined.connect(func(id): joined.append(id))
	host.peer_left.connect(func(id): left.append(id))
	var got_lines := []
	var resets := [0]
	cli.log_added.connect(func(lines): got_lines.append_array(lines))
	cli.state_reset.connect(func(): resets[0] += 1)

	# Connexion
	var port := 24700 + randi() % 200
	check(host.host_game(port) == OK, "l'hôte ouvre la partie sur le port %d" % port)
	check(cli.join_game("127.0.0.1", port) == OK, "le joueur lance la connexion")
	var ok: bool = await _until(func(): return cli.local_peer != 1 and joined.size() == 1)
	check(ok, "connexion établie")
	check(host.net_role == "host" and cli.net_role == "client", "rôles hôte / joueur")
	check(joined == [cli.local_peer] and cli.local_peer in host.peers, "l'hôte voit le joueur arriver (%s)" % [joined])

	# L'hôte part en expédition : le joueur reçoit l'état complet.
	host.new_game(_party(), 4242)
	ok = await _until(func(): return cli.state != null)
	check(ok, "le joueur reçoit l'expédition de l'hôte")
	check(_same(host.state, cli.state), "état du joueur identique à celui de l'hôte")
	check(cli.remote_state and not host.remote_state, "l'état du joueur est marqué comme celui de l'hôte")
	check(resets[0] == 1 and got_lines.size() == host.state.log_lines.size(), "journal de départ reçu en entier (%d lignes)" % got_lines.size())
	check(cli.peers.size() == 2, "liste des joueurs reçue")
	var raw := var_to_bytes(host.state.net_dict())
	print("  état : %d octets, %d compressé" % [raw.size(), raw.compress(FileAccess.COMPRESSION_ZSTD).size()])

	# Le joueur ne sauvegarde pas et ne rentre pas à la guilde : c'est l'expédition de l'hôte.
	check(not cli.save_game("1"), "pas de sauvegarde chez le joueur")
	cli.state.victory = true
	check(cli.finish_expedition().begins_with("Expédition de l'hôte") and not cli.state.settled, "pas de retour à la guilde chez le joueur")
	cli.state.victory = false

	# Terrain d'essai : aucun autre monstre, héros solides (le combat plus bas dure sans mort).
	host.state.creatures = host.state.creatures.filter(func(c): return c.is_hero)
	host.state.mode = GameState.EXPLORE   # cette graine commence au contact de deux rats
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
			check(cli.submit({"type": "move", "dir": d}), "action envoyée")
			check(host.state.leader().pos == lead_pos, "l'action n'est pas appliquée avant d'arriver chez l'hôte")
			ok = await _until(func(): return cli.state.leader().pos == lead_pos + d and host.state.leader().pos == lead_pos + d)
			moved = ok
			break
	check(moved, "déplacement du joueur appliqué par l'hôte et renvoyé")
	check(_same(host.state, cli.state), "états identiques après le déplacement")

	# Action mal formée ou trafiquée : ignorée sans erreur.
	var before := var_to_str(host.state.net_dict())
	cli._rpc_action.rpc_id(1, {"type": "move", "dir": "nord"})
	cli._rpc_action.rpc_id(1, {"type": "move", "dir": [1, 0]})
	cli._rpc_action.rpc_id(1, {"dir": Vector2i(1, 0)})
	await _wait(20)
	check(var_to_str(host.state.net_dict()) == before, "action mal formée ignorée")

	# Un héros chacun, puis combat.
	var brak: Creature = host.state.heroes()[0]
	var lia: Creature = host.state.heroes()[1]
	check(not host.assign_hero(lia.id, 999), "pas de héros pour un joueur absent")
	check(host.assign_hero(lia.id, cli.local_peer), "l'hôte confie Lia au joueur")
	ok = await _until(func(): return cli.state.get_creature(lia.id).owner_peer == cli.local_peer)
	check(ok, "le joueur voit qu'il contrôle Lia")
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

	# Départ du joueur : l'hôte reprend ses héros.
	cli.leave_game()
	ok = await _until(func(): return left.size() == 1, 15.0)
	check(ok and left[0] not in host.peers, "l'hôte voit le joueur partir")
	check(host.state.get_creature(lia.id).owner_peer == 1, "l'hôte reprend le héros du joueur parti")
	check(cli.net_role == "" and cli.state != null and cli.remote_state and not cli.save_game("1"), "le joueur parti garde l'affichage, sans sauvegarde")

	# Nouveau venu en cours de partie : il reçoit tout de suite l'état et le journal.
	var cli2 := _make("Client2", GUILD_FILES[1])
	var resets2 := [0]
	cli2.state_reset.connect(func(): resets2[0] += 1)
	check(cli2.join_game("127.0.0.1", port) == OK, "un second joueur se connecte")
	ok = await _until(func(): return cli2.state != null)
	check(ok and resets2[0] == 1 and _same(host.state, cli2.state), "le second joueur reçoit la partie en cours")

	# L'hôte ferme la partie : le joueur est prévenu.
	var closed := [false]
	cli2.net_closed.connect(func(): closed[0] = true)
	host.leave_game()
	ok = await _until(func(): return closed[0], 10.0)
	check(ok and cli2.net_role == "", "le joueur est prévenu quand l'hôte ferme la partie")
	check(host.net_role == "" and host.state != null, "l'hôte garde sa partie après la fermeture")

	for f in GUILD_FILES:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	if failures == 0:
		print("==== RÉSEAU OK ====")
	else:
		print("==== %d ÉCHEC(S) ====" % failures)
	quit(1 if failures > 0 else 0)
