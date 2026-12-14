extends Control
## Salon multijoueur : héberger une partie ou rejoindre celle d'un autre joueur, puis préparer
## l'expédition ensemble. L'hôte choisit le groupe (héros de sa guilde, difficulté, contrat) et
## qui contrôle chaque héros ; un joueur peut prendre un héros encore à l'hôte, ou le lui rendre.
## Deux façons de jouer : en ligne, par le relais (liste des parties ouvertes, aucun réglage), ou
## en réseau local / par adresse IP (connexion directe, port à ouvrir chez l'hôte pour Internet).
## Le réseau est dans Session (voir « salon » dans game_session.gd) ; cet écran se reconstruit à
## chaque changement (lobby_changed, connexion, refus) ; la liste des parties en ligne (EnLigne) et
## le chat de la partie se mettent à jour à part, sans effacer ce que le joueur est en train d'écrire.

signal back_requested
## (Hôte) Ouvrir l'écran de choix du groupe.
signal party_requested
## Un joueur qui a rejoint veut recruter un héros dans sa guilde (écran de création).
signal recruit_requested
## (Hôte) Lancer l'expédition préparée, ou reprendre celle qui est en cours (resume).
signal start_requested(resume: bool)

const GOLD := Color("#ffd75e")
const MUTED := Color(0.62, 0.62, 0.68)
const BLUE := Color("#8fd3ff")

## Message affiché en haut de l'écran (connexion en cours, refus, partie fermée...).
var status := ""
## Éléments utiles aux tests : "name", "address", "port", "host", "join", "host_online",
## "local", "party", "start", "resume", "leave", "back", "game_<code>" pour chaque partie en ligne,
## et "owner_<uid>" / "claim_<uid>" pour chaque héros du groupe.
var controls: Dictionary = {}
## Chat de la partie (salon), gardé d'une reconstruction à l'autre.
var chat: ChatPanel
var _box: VBoxContainer
var _games_box: VBoxContainer
var _connecting := false
## Dernière adresse saisie pour rejoindre (proposée à nouveau).
static var _last_address := ""
## Section « réseau local ou adresse IP » dépliée.
static var _show_local := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiAssets.add_dungeon_background(self)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", UiAssets.panel_box())
	center.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	panel.add_child(outer)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	outer.add_child(_box)
	chat = ChatPanel.new()
	chat.game = true
	chat.log_height = 120
	outer.add_child(chat)
	EnLigne.load_settings()
	if EnLigne.available():
		EnLigne.connect_hall()
	EnLigne.changed.connect(_fill_games)
	Session.lobby_changed.connect(_rebuild)
	Session.net_connected.connect(_on_connected)
	Session.net_failed.connect(_on_failed)
	Session.net_closed.connect(_on_closed)
	_rebuild()


func _on_connected() -> void:
	_connecting = false
	status = ""
	_rebuild()


func _on_failed() -> void:
	_connecting = false
	status = Session.refused_reason if Session.refused_reason != "" else Lang.t("Connexion impossible : vérifiez l'adresse, le port, et que l'hôte a bien lancé sa partie.")
	_rebuild()


func _on_closed() -> void:
	_connecting = false
	status = closed_message()
	_rebuild()


## Pourquoi la partie s'est arrêtée, côté joueur qui l'avait rejointe.
static func closed_message() -> String:
	return Session.refused_reason if Session.refused_reason != "" else Lang.t("L'hôte a fermé la partie.")


func _rebuild() -> void:
	if not is_inside_tree():
		return
	for ch in _box.get_children():
		_box.remove_child(ch)
		ch.queue_free()
	controls.clear()
	_games_box = null
	chat.visible = Session.net_role != "" and not _connecting
	chat.refill()
	_box.add_child(UiAssets.title(Lang.t("Multijoueur"), 30))
	if status != "":
		var st := _label(status, 15, Color("#ff9a50"))
		_box.add_child(st)
	if Session.net_role == "":
		_build_start()
	else:
		_build_lobby()


# ---------------------------------------------------------------- héberger ou rejoindre

func _build_start() -> void:
	_box.add_child(_label(Lang.t("Un joueur héberge la partie avec les héros de sa guilde ; les autres la rejoignent et contrôlent les héros qu'il leur confie."), 15, MUTED))
	var name_row := HBoxContainer.new()
	name_row.add_theme_constant_override("separation", 10)
	_box.add_child(name_row)
	name_row.add_child(_label(Lang.t("Votre nom :"), 16, Color.WHITE, false))
	var name_edit := LineEdit.new()
	name_edit.text = Session.player_name
	name_edit.placeholder_text = Lang.t("Aventurier")
	name_edit.max_length = Session.NAME_MAX
	name_edit.custom_minimum_size = Vector2(260, 0)
	name_row.add_child(name_edit)
	name_edit.text_changed.connect(_on_name_changed)
	controls["name"] = name_edit

	if EnLigne.available():
		var online := _section(_box, Lang.t("Parties en ligne"))
		online.add_child(_label(Lang.t("Par Internet, sans aucun réglage : les parties ouvertes par les autres joueurs apparaissent ici."), 14, MUTED, true, 680))
		_games_box = VBoxContainer.new()
		_games_box.add_theme_constant_override("separation", 6)
		online.add_child(_games_box)
		_fill_games()
		controls["host_online"] = _button(online, Lang.t("Héberger une partie en ligne"), func(): _host_online(name_edit.text), true)
		var fold := Button.new()
		fold.flat = true
		fold.text = (Lang.t("▾ Réseau local ou adresse IP") if _show_local else Lang.t("▸ Réseau local ou adresse IP"))
		fold.alignment = HORIZONTAL_ALIGNMENT_LEFT
		fold.add_theme_color_override("font_color", MUTED)
		fold.pressed.connect(_toggle_local)
		_box.add_child(fold)
		controls["local"] = fold
	if _show_local or not EnLigne.available():
		_build_local(name_edit)
	var back := _button(_box, Lang.t("Retour"), func(): back_requested.emit())
	controls["back"] = back


## Connexion directe : héberger sur un port de cet ordinateur, ou rejoindre une adresse IP.
func _build_local(name_edit: LineEdit) -> void:
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 16)
	_box.add_child(cols)
	# Héberger
	var host_box := _section(cols, Lang.t("Héberger une partie"))
	host_box.add_child(_label(Lang.t("Les autres joueurs se connectent à cet ordinateur. Votre guilde fournit les héros ; l'expédition et le butin sont les vôtres."), 14, MUTED, true, 330))
	var host_port := _port_edit(host_box)
	controls["port"] = host_port
	var host_btn := _button(host_box, Lang.t("Héberger"), func(): _host(name_edit.text, host_port.value), true)
	controls["host"] = host_btn
	# Rejoindre
	var join_box := _section(cols, Lang.t("Rejoindre une partie"))
	join_box.add_child(_label(Lang.t("Adresse de l'ordinateur de l'hôte (affichée dans son salon) :"), 14, MUTED, true, 330))
	var addr := LineEdit.new()
	addr.placeholder_text = "192.168.1.20"
	addr.text = _last_address
	join_box.add_child(addr)
	controls["address"] = addr
	var join_port := _port_edit(join_box)
	var join_btn := _button(join_box, Lang.t("Rejoindre"), func(): _join(name_edit.text, addr.text, join_port.value), true)
	controls["join"] = join_btn


func _on_name_changed(text: String) -> void:
	Session.player_name = text.strip_edges()


func _toggle_local() -> void:
	_show_local = not _show_local
	_rebuild()


## Liste des parties en ligne (mise à jour à chaque changement reçu du relais).
func _fill_games() -> void:
	if _games_box == null or not is_instance_valid(_games_box):
		return
	for ch in _games_box.get_children():
		_games_box.remove_child(ch)
		ch.queue_free()
	for k in controls.keys():
		if str(k).begins_with("game_"):
			controls.erase(k)
	match EnLigne.status:
		"connecting", "off":
			_games_box.add_child(_label(Lang.t("Connexion au serveur en ligne..."), 15, BLUE))
			return
		"error":
			_games_box.add_child(_label(Lang.t("Serveur en ligne injoignable : nouvel essai dans quelques secondes."), 15, Color("#ff9a50")))
			return
		"banni":
			_games_box.add_child(_label(Lang.f("Accès au serveur en ligne suspendu jusqu'au %s.", [RelayPeer.local_time(EnLigne.banned_until)]), 15, Color("#ff9a50")))
			return
	if EnLigne.games.is_empty():
		_games_box.add_child(_label(Lang.t("Aucune partie en attente pour l'instant : hébergez-en une, ou attendez qu'un autre joueur ouvre la sienne."), 15, MUTED, true, 680))
		return
	for g in EnLigne.games:
		_game_row(g)


func _game_row(g: Dictionary) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_games_box.add_child(row)
	var lbl := _label(Lang.f("Partie de %s", [str(g.get("nom", "?"))]), 16, Color.WHITE, false)
	row.add_child(lbl)
	var details: Array = [Lang.f("%d/%d joueurs", [int(g.get("joueurs", 1)), int(g.get("max", Session.NET_MAX_PLAYERS))])]
	details.append(Lang.t("en expédition") if g.get("enCours", false) else Lang.t("au salon"))
	var diff := str(g.get("titre", ""))
	if GameData.DIFFICULTIES.has(diff):
		details.append(Lang.t(GameData.DIFFICULTIES[diff]["name"]))
	var same_version := str(g.get("version", "")) == EnLigne.version()
	if not same_version:
		details.append(Lang.f("version %s", [str(g.get("version", "?"))]))
	var d := _label(" · ".join(details), 14, MUTED if same_version else Color("#ff9a50"), false)
	d.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(d)
	var full := int(g.get("joueurs", 1)) >= int(g.get("max", Session.NET_MAX_PLAYERS))
	var code := str(g.get("code", ""))
	var b := _button(row, Lang.t("Rejoindre"), func(): _join_online(code))
	b.custom_minimum_size = Vector2(130, 38)
	b.disabled = full or not same_version
	if not same_version:
		b.tooltip_text = Lang.f("L'hôte joue la version %s, vous la version %s : il faut la même version des deux côtés.", [str(g.get("version", "?")), EnLigne.version()])
	elif full:
		b.tooltip_text = Lang.t("Cette partie est complète.")
	controls["game_" + code] = b


func _host_online(player: String) -> void:
	Session.player_name = player.strip_edges()
	EnLigne.save_settings()
	var err: Error = Session.host_online()
	status = "" if err == OK else Session.relay_message("")
	_rebuild()


func _join_online(code: String) -> void:
	EnLigne.save_settings()
	var err: Error = Session.join_online(code)
	if err != OK:
		status = Session.relay_message("")
		Session.leave_game()
	else:
		status = ""
		_connecting = true
	_rebuild()



func _host(player: String, port: float) -> void:
	Session.player_name = player.strip_edges()
	EnLigne.save_settings()
	var err: Error = Session.host_game(int(port))
	status = "" if err == OK else Lang.f("Impossible d'héberger sur le port %d : il est peut-être déjà utilisé (erreur %d).", [int(port), err])
	_rebuild()


func _join(player: String, address: String, port: float) -> void:
	Session.player_name = player.strip_edges()
	EnLigne.save_settings()
	address = address.strip_edges()
	if address == "":
		status = Lang.t("Indiquez l'adresse de l'ordinateur de l'hôte.")
		_rebuild()
		return
	_last_address = address
	var err: Error = Session.join_game(address, int(port))
	if err != OK:
		status = Lang.f("Connexion impossible (erreur %d).", [err])
		Session.leave_game()
	else:
		status = ""
		_connecting = true
	_rebuild()


# ---------------------------------------------------------------- salon

func _build_lobby() -> void:
	var host := Session.net_role == "host"
	var view: Dictionary = Session.lobby_view()
	if _connecting:
		_box.add_child(_label(Lang.t("Connexion à l'hôte..."), 16, BLUE))
		_button(_box, Lang.t("Annuler"), _leave)
		return
	if host and Session.net_online:
		if Session.net_code == "":
			_box.add_child(_label(Lang.t("Ouverture de la partie en ligne..."), 16, BLUE))
		else:
			_box.add_child(_label(Lang.f("Partie en ligne ouverte : les autres joueurs la trouvent dans la liste des parties en ligne (code %s).", [Session.net_code]), 16, BLUE))
	elif host:
		var addrs := local_addresses()
		var where := ", ".join(addrs) if not addrs.is_empty() else Lang.t("adresse inconnue")
		_box.add_child(_label(Lang.f("Partie hébergée sur le port %d. Adresse de cet ordinateur : %s", [Session.net_port, where]), 16, BLUE))
	else:
		_box.add_child(_label(Lang.f("Connecté à la partie de %s.", [Session.player_label(1)]), 16, BLUE))

	# Joueurs
	var players: Array = view.get("players", [])
	var names: Array = []
	for pl in players:
		var n := str(pl[1])
		if int(pl[0]) == 1:
			n += Lang.t(" (hôte)")
		if int(pl[0]) == Session.local_peer:
			n += Lang.t(" (vous)")
		names.append(n)
	_box.add_child(_label(Lang.f("Joueurs (%d/%d) : %s", [players.size(), Session.NET_MAX_PLAYERS, ", ".join(names)]), 16, Color.WHITE))
	_box.add_child(HSeparator.new())

	# Groupe
	var party: Array = view.get("party", [])
	_box.add_child(_label(Lang.t("Chaque joueur amène un héros de sa guilde ; à la fin, il y revient avec sa part de l'or."), 15, MUTED))
	if not host:
		_build_my_hero()
	if party.is_empty():
		_box.add_child(_label(Lang.t("Groupe : aucun héros pour l'instant."), 16, MUTED))
	else:
		var head := Lang.f("Groupe — difficulté : %s", [Lang.t(GameData.DIFFICULTIES.get(view.get("difficulty", "normal"), GameData.DIFFICULTIES["normal"])["name"])])
		if str(view.get("contract", "")) != "":
			head += Lang.f(" — contrat : %s", [str(view["contract"])])
		_box.add_child(_label(head, 17, GOLD))
		var grid := GridContainer.new()
		grid.columns = 3
		grid.add_theme_constant_override("h_separation", 14)
		grid.add_theme_constant_override("v_separation", 6)
		_box.add_child(grid)
		for p in party:
			_hero_row(grid, p)
	var waiting: Array = []
	for pl in players:
		if not party.any(func(p): return int(p["owner"]) == int(pl[0])):
			waiting.append(str(pl[1]))
	if not waiting.is_empty():
		_box.add_child(_label(Lang.f("Sans héros pour l'instant : %s.", [", ".join(waiting)]), 15, MUTED))
	_box.add_child(HSeparator.new())

	# Actions
	if host:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		_box.add_child(row)
		controls["party"] = _button(row, Lang.t("Choisir votre héros...") if not party.any(func(p): return int(p["owner"]) == 1) else Lang.t("Changer votre héros..."), func(): party_requested.emit())
		var start := _button(row, Lang.t("Partir en expédition !"), func(): start_requested.emit(false), true)
		start.disabled = party.is_empty()
		controls["start"] = start
		if view.get("resume", false):
			var resume := _button(row, Lang.t("Reprendre l'expédition en cours"), func(): start_requested.emit(true))
			resume.tooltip_text = Lang.t("Reprend votre dernière sauvegarde d'une expédition en cours, avec tous les joueurs : chacun retrouve le héros qu'il y avait amené (d'après son nom) ; l'hôte joue ceux des absents.")
			controls["resume"] = resume
		for b in row.get_children():
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	else:
		_box.add_child(_label(Lang.t("En attente de l'hôte : il lance l'expédition quand tout le monde est prêt."), 15, MUTED))
	controls["leave"] = _button(_box, Lang.t("Fermer la partie") if host else Lang.t("Quitter la partie"), _leave)


## Choix du héros qu'amène un joueur qui a rejoint : un héros vivant de sa propre guilde.
func _build_my_hero() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	_box.add_child(row)
	row.add_child(_label(Lang.t("Votre héros :"), 16, GOLD, false))
	var living: Array = Session.guild.living() if Session.guild != null else []
	if living.is_empty():
		row.add_child(_label(Lang.t("aucun héros vivant dans votre guilde."), 15, MUTED, false))
	else:
		var opt := OptionButton.new()
		opt.custom_minimum_size = Vector2(320, 0)
		opt.add_item(Lang.t("— aucun —"), 0)
		for h in living:
			opt.add_item(Lang.f("%s — %s niv. %d", [h.name, Lang.t(GameData.CLASSES[h.cls]["name"]), h.level]), h.uid)
			if h.uid == Session.my_hero_uid:
				opt.select(opt.item_count - 1)
		opt.item_selected.connect(func(i): Session.bring_hero(opt.get_item_id(i)))
		opt.tooltip_text = Lang.t("Héros de votre guilde qui part avec le groupe. Il y revient à la fin de l'expédition, avec votre part de l'or.")
		row.add_child(opt)
		controls["my_hero"] = opt
	controls["recruit"] = _button(row, Lang.t("Recruter un héros..."), func(): recruit_requested.emit())


func _hero_row(grid: GridContainer, p: Dictionary) -> void:
	var owner := int(p["owner"])
	var icon := TextureRect.new()
	icon.texture = UiAssets.hero_mini(str(p["cls"]))
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	grid.add_child(icon)
	var hero_lbl := _label(Lang.f("%s — %s niv. %d", [str(p["name"]), Lang.t(GameData.CLASSES[str(p["cls"])]["name"]), int(p["level"])]), 16, Color.WHITE, false)
	hero_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(hero_lbl)
	var who := Lang.t("vous") if owner == Session.local_peer else Session.player_label(owner)
	var by := _label(Lang.f("amené par %s", [who]), 15, GOLD if owner == Session.local_peer else MUTED, false)
	grid.add_child(by)
	controls["hero_of_%d" % owner] = by


func _leave() -> void:
	_connecting = false
	status = ""
	Session.leave_game()
	_rebuild()


## Adresses IPv4 de cet ordinateur sur le réseau local (à donner aux autres joueurs).
static func local_addresses() -> Array:
	var out: Array = []
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and not a.begins_with("127.") and not a.begins_with("169.254."):
			out.append(a)
	out.sort()
	return out


# ---------------------------------------------------------------- éléments

## Texte du salon ; wrap : passe à la ligne dans la largeur donnée (sinon, une seule ligne).
func _label(text: String, size: int, color: Color, wrap := true, width := 700) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(width, 0)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


func _section(parent: Control, title_text: String) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiAssets.panel_box(Color(0.14, 0.14, 0.18)))
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	v.add_child(UiAssets.title(title_text, 20))
	return v


func _port_edit(parent: Control) -> SpinBox:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	row.add_child(_label(Lang.t("Port :"), 15, MUTED, false))
	var sp := SpinBox.new()
	sp.min_value = 1024
	sp.max_value = 65535
	sp.value = Session.NET_PORT
	sp.custom_minimum_size = Vector2(120, 0)
	row.add_child(sp)
	return sp


func _button(parent: Control, text: String, cb: Callable, primary := false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 17)
	UiAssets.style_button(b, primary)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b
