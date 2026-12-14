extends Node
## Connexion du menu au relais en ligne (serveur/relais, autoload EnLigne) : liste des parties en
## attente et chat du menu, partagé par tous les joueurs connectés. Les parties elles-mêmes passent
## par Session (host_online / join_online, avec RelayPeer). Le joueur choisit d'activer le chat du
## menu ; ce choix, son nom et les joueurs qu'il a masqués sont retenus dans settings_path.

## Connexion, liste des parties ou chat masqué/affiché : l'écran se met à jour.
signal changed
## Nouveau message du chat du menu : {nom, texte, heure} ; nom vide pour un avis du jeu.
signal chat_added(line: Dictionary)

## Adresse du relais déployé (voir serveur/relais et le README). Vide : pas de jeu en ligne.
## Remplaçable au lancement : -- --relais=ws://127.0.0.1:8787/ws (essai avec wrangler dev).
const DEFAULT_URL := "wss://lames-relais.lames-relais.workers.dev/ws"
const CHAT_MAX := 200
const HISTORY := 60
const TIMEOUT_MS := 12000
const PING_MS := 25000
const RETRY_MS := 15000

var url := DEFAULT_URL
var settings_path := "user://en_ligne.cfg"
## "off" : pas connecté ; "connecting" ; "on" ; "error" : relais injoignable (nouvel essai régulier) ;
## "banni" : accès suspendu par la modération jusqu'à banned_until (pas de nouvel essai).
var status := "off"
## Fin de la suspension (ms depuis 1970) quand status vaut "banni".
var banned_until := 0.0
## Parties en attente : {code, nom, version, titre, enCours, joueurs, max}.
var games: Array = []
## Derniers messages du chat du menu.
var chat: Array = []
## Le joueur a activé le chat du menu (connexion dès l'ouverture du menu).
var chat_enabled := false
## Noms des joueurs dont les messages sont masqués.
var muted: Array = []

var _ws: WebSocketPeer
var _keep := false
var _loaded := false
var _opened := false
var _started := 0
var _last_ping := 0
var _retry_at := 0


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--relais="):
			url = a.trim_prefix("--relais=")


## Vrai si un relais est configuré (jeu en ligne possible).
func available() -> bool:
	return url != ""


## Nom annoncé aux autres joueurs.
func player() -> String:
	var n := str(_session().player_name).strip_edges()
	return n if n != "" else Lang.t("Aventurier")


func version() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


func load_settings() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(settings_path) != OK:
		return
	chat_enabled = bool(cfg.get_value("en_ligne", "chat", false))
	muted = Array(cfg.get_value("en_ligne", "masques", []))
	if str(_session().player_name).strip_edges() == "":
		_session().player_name = str(cfg.get_value("en_ligne", "nom", ""))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("en_ligne", "chat", chat_enabled)
	cfg.set_value("en_ligne", "masques", muted)
	cfg.set_value("en_ligne", "nom", str(_session().player_name).strip_edges())
	cfg.save(settings_path)


## Ouvre la connexion au relais (et la rouvre si elle tombe) ; sans effet si elle l'est déjà.
func connect_hall() -> void:
	load_settings()
	if status == "banni" and Time.get_unix_time_from_system() * 1000.0 < banned_until:
		return
	_keep = true
	if not available() or _ws != null:
		return
	_ws = WebSocketPeer.new()
	_ws.inbound_buffer_size = 1 << 20
	_opened = false
	_started = Time.get_ticks_msec()
	if _ws.connect_to_url(url + "?role=salle") != OK:
		_ws = null
		_fail()
		return
	status = "connecting"
	changed.emit()


func disconnect_hall() -> void:
	_keep = false
	if _ws != null:
		_ws.close()
		_ws = null
	status = "off"
	games = []
	changed.emit()


## Active ou coupe le chat du menu (retenu pour les lancements suivants).
func set_chat_enabled(on: bool) -> void:
	load_settings()
	chat_enabled = on
	save_settings()
	if on:
		connect_hall()
	else:
		disconnect_hall()


func send_chat(text: String) -> void:
	text = clean_chat(text)
	if text == "" or status != "on":
		return
	_ws.send_text(JSON.stringify({"t": "chat", "texte": text, "nom": player()}))


## Masque (ou affiche à nouveau) les messages d'un joueur.
func toggle_mute(name_text: String) -> void:
	load_settings()
	if name_text in muted:
		muted.erase(name_text)
	else:
		muted.append(name_text)
	save_settings()
	changed.emit()


func unmute_all() -> void:
	load_settings()
	muted.clear()
	save_settings()
	changed.emit()


func is_muted(name_text: String) -> bool:
	return name_text in muted


## Texte de chat sur une ligne, raccourci (le relais et l'hôte le nettoient aussi).
static func clean_chat(text: String) -> String:
	return RelayPeer.clean_chat(text)


## Session (autoload), cherché à l'exécution : Session cite aussi EnLigne.
func _session() -> Node:
	return get_node("/root/Session")


func _fail() -> void:
	status = "error"
	games = []
	_retry_at = Time.get_ticks_msec() + RETRY_MS
	changed.emit()


func _process(_delta: float) -> void:
	var now := Time.get_ticks_msec()
	if _ws == null:
		if _keep and status == "error" and now >= _retry_at:
			connect_hall()
		return
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not _opened:
			_opened = true
			_last_ping = now
			_ws.send_text(JSON.stringify({"t": "bonjour", "nom": player(), "version": version()}))
		while _ws != null and _ws.get_available_packet_count() > 0:
			var pkt := _ws.get_packet()
			if _ws.was_string_packet():
				_message(pkt.get_string_from_utf8())
		if _ws != null and now - _last_ping > PING_MS:
			_last_ping = now
			_ws.send_text("ping")
	elif st == WebSocketPeer.STATE_CLOSED or (status == "connecting" and now - _started > TIMEOUT_MS):
		_ws = null
		_fail()


func _message(text: String) -> void:
	if text == "pong":
		return
	var m = JSON.parse_string(text)
	if not m is Dictionary:
		return
	match str(m.get("t", "")):
		"bienvenue":
			status = "on"
			games = _games(m.get("parties", []))
			chat = []
			for l in m.get("chat", []):
				if l is Dictionary:
					chat.append(_line(l))
			changed.emit()
		"parties":
			games = _games(m.get("parties", []))
			changed.emit()
		"chat":
			var line := _line(m)
			chat.append(line)
			chat = chat.slice(-HISTORY)
			chat_added.emit(line)
		"lent":
			chat_added.emit({"nom": "", "texte": Lang.t("Doucement : attendez quelques secondes avant le message suivant."), "heure": 0})
		# Modération : message retiré, historique vidé, auteur interdit de chat ou adresse bannie.
		"supprime":
			var id := int(m.get("id", -1))
			chat = chat.filter(func(l): return int(l.get("id", 0)) != id)
			changed.emit()
		"vide":
			chat = []
			changed.emit()
		"banni":
			chat_added.emit({"nom": "", "texte": Lang.f("Vous ne pouvez plus écrire dans le chat jusqu'au %s.", [RelayPeer.local_time(float(m.get("jusqua", 0)))]), "heure": 0})
		"erreur":
			if str(m.get("raison", "")) == "banni":
				banned_until = float(m.get("jusqua", 0))
				status = "banni"
				_keep = false
				games = []
				_ws.close()
				_ws = null
				changed.emit()


func _line(m: Dictionary) -> Dictionary:
	return {"id": int(m.get("id", 0)), "nom": str(m.get("nom", "")), "texte": str(m.get("texte", "")), "heure": float(m.get("heure", 0))}


func _games(list) -> Array:
	var out: Array = []
	if list is Array:
		for g in list:
			if g is Dictionary:
				out.append(g)
	return out
