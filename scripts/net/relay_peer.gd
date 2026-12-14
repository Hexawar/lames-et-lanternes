class_name RelayPeer
extends MultiplayerPeerExtension
## Tuyau réseau qui passe par le relais en ligne (serveur/relais) au lieu d'une connexion directe :
## chaque joueur, hôte compris, ouvre un WebSocket vers le relais, qui fait suivre les paquets.
## Aucune connexion entrante, donc aucun port à ouvrir. Pour SceneMultiplayer, c'est un
## MultiplayerPeer comme ENet : les RPC de Session sont les mêmes en ligne et en réseau local.
## Paquet envoyé : destinataire (int32, 0 : tous) puis données ; paquet reçu : expéditeur puis
## données. L'hôte a l'identifiant 1 ; un joueur qui rejoint tire le sien (vérifié par le relais).

## Longueur maximale d'un message de chat.
const CHAT_MAX := 200


## Texte de chat sur une ligne, raccourci (le relais et l'hôte le nettoient aussi).
static func clean_chat(text: String) -> String:
	for c in ["\n", "\r", "\t"]:
		text = text.replace(c, " ")
	return text.strip_edges().left(CHAT_MAX)


## Date et heure locales d'un instant donné par le relais (ms depuis 1970), pour l'affichage.
static func local_time(ms: float) -> String:
	var unix := int(ms / 1000.0) + int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix)
	return "%02d/%02d/%d %02dh%02d" % [d["day"], d["month"], d["year"], d["hour"], d["minute"]]


## Texte d'un joueur prêt pour un RichTextLabel (sans mise en forme).
static func escape(text: String) -> String:
	return text.replace("[", "[lb]")


## (Hôte) Partie ouverte sur le relais : visible dans la liste des parties, sous ce code.
signal hosted(code: String)

## Délai d'ouverture de la connexion avant d'abandonner.
const TIMEOUT_MS := 12000
## Intervalle des « ping » (le relais répond sans se réveiller) : garde la connexion ouverte.
const PING_MS := 25000

var ws := WebSocketPeer.new()
var host := false
## Code de la partie (donné par le relais à l'hôte, choisi dans la liste par les autres).
var code := ""
## Nom de l'hôte, reçu en rejoignant.
var host_name := ""
## Pourquoi la connexion a été refusée ou perdue : raison du relais ("introuvable", "complete",
## "version", "trop", "fermee", "exclu"...), "injoignable" si le relais ne répond pas, "perdue" si
## la connexion tombe ; version : version de l'hôte quand la raison est "version".
var reason := ""
var reason_version := ""
## Fin d'un bannissement (ms depuis 1970) quand la raison est "banni".
var reason_until := 0.0

var _hello := {}
var _status := CONNECTION_CONNECTING
var _id := 1
var _target := 0
var _incoming: Array = []   # [expéditeur, données]
var _peers: Array = []
var _opened := false
var _started := 0
var _last_ping := 0
var _channel := 0
var _mode := TRANSFER_MODE_RELIABLE
var _refuse := false


## (Hôte) Ouvre une partie sur le relais (url : adresse ws(s)://.../ws).
func start_host(url: String, player: String, version: String) -> Error:
	host = true
	_id = 1
	return _open(url + "?role=hote", player, version)


## Rejoint la partie de ce code sur le relais.
func start_join(url: String, game_code: String, player: String, version: String) -> Error:
	host = false
	code = game_code
	_id = generate_unique_id()
	return _open(url + "?role=rejoindre&code=%s&id=%d" % [game_code.uri_encode(), _id], player, version)


func _open(url: String, player: String, version: String) -> Error:
	_hello = {"t": "bonjour", "nom": player, "version": version}
	ws.inbound_buffer_size = 1 << 21
	ws.outbound_buffer_size = 1 << 21
	ws.max_queued_packets = 4096
	_started = Time.get_ticks_msec()
	var err := ws.connect_to_url(url)
	if err != OK:
		_status = CONNECTION_DISCONNECTED
		reason = "injoignable"
	return err


## (Hôte) Informations affichées dans la liste des parties.
func send_info(title: String, playing: bool) -> void:
	_send_json({"t": "infos", "titre": title, "enCours": playing})


func _send_json(d: Dictionary) -> void:
	if ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		ws.send_text(JSON.stringify(d))


func _poll() -> void:
	if _status == CONNECTION_DISCONNECTED:
		return
	ws.poll()
	var st := ws.get_ready_state()
	var now := Time.get_ticks_msec()
	if st == WebSocketPeer.STATE_OPEN and not _opened:
		_opened = true
		_last_ping = now
		ws.send_text(JSON.stringify(_hello))
	# Aussi après la fermeture : le relais envoie la raison d'un refus juste avant de fermer.
	while _status != CONNECTION_DISCONNECTED and ws.get_available_packet_count() > 0:
		var pkt := ws.get_packet()
		if ws.was_string_packet():
			_control(pkt.get_string_from_utf8())
		elif pkt.size() >= 4 and _status == CONNECTION_CONNECTED:
			_incoming.append([pkt.decode_s32(0), pkt.slice(4)])
	if _status == CONNECTION_DISCONNECTED:
		return
	if st == WebSocketPeer.STATE_OPEN:
		if now - _last_ping > PING_MS:
			_last_ping = now
			ws.send_text("ping")
	elif st == WebSocketPeer.STATE_CLOSED:
		if reason == "":
			reason = "perdue" if _opened else "injoignable"
		_end()
	if _status == CONNECTION_CONNECTING and now - _started > TIMEOUT_MS:
		if reason == "":
			reason = "injoignable"
		ws.close()
		_end()


func _control(text: String) -> void:
	if text == "pong":
		return
	var m = JSON.parse_string(text)
	if not m is Dictionary:
		return
	match str(m.get("t", "")):
		"hote":
			code = str(m.get("code", ""))
			_status = CONNECTION_CONNECTED
			hosted.emit(code)
		"rejoint":
			host_name = str(m.get("nom", ""))
			_status = CONNECTION_CONNECTED
			_peers = [1]
			peer_connected.emit(1)
		"arrivee":
			var id := int(m.get("id", 0))
			if host and id > 1 and not id in _peers:
				_peers.append(id)
				peer_connected.emit(id)
		"depart":
			_drop(int(m.get("id", 0)))
		"fermee":
			reason = "fermee"
			_close()
		"erreur":
			reason = str(m.get("raison", "erreur"))
			reason_version = str(m.get("version", ""))
			reason_until = float(m.get("jusqua", 0))
			_close()


func _drop(id: int) -> void:
	if id in _peers:
		_peers.erase(id)
		peer_disconnected.emit(id)


func _end() -> void:
	_status = CONNECTION_DISCONNECTED
	_incoming.clear()
	_peers.clear()


# ---------------------------------------------------------------- MultiplayerPeer

func _get_available_packet_count() -> int:
	return _incoming.size()


# SceneMultiplayer lit l'expéditeur, le canal et le mode avant de prendre le paquet : ceux du
# premier paquet de la file.
func _get_packet_peer() -> int:
	return int(_incoming[0][0]) if not _incoming.is_empty() else 0


func _get_packet_script() -> PackedByteArray:
	if _incoming.is_empty():
		return PackedByteArray()
	return _incoming.pop_front()[1]


func _put_packet_script(buffer: PackedByteArray) -> Error:
	if _status != CONNECTION_CONNECTED or ws.get_ready_state() != WebSocketPeer.STATE_OPEN:
		return ERR_UNCONFIGURED
	var head := PackedByteArray()
	head.resize(4)
	head.encode_s32(0, _target if host else 1)
	return ws.put_packet(head + buffer)


func _get_max_packet_size() -> int:
	return 1 << 20


func _get_packet_channel() -> int:
	return 0


func _get_packet_mode() -> TransferMode:
	return TRANSFER_MODE_RELIABLE


func _set_transfer_channel(channel: int) -> void:
	_channel = channel


func _get_transfer_channel() -> int:
	return _channel


func _set_transfer_mode(mode: TransferMode) -> void:
	_mode = mode


func _get_transfer_mode() -> TransferMode:
	return _mode


func _set_target_peer(peer: int) -> void:
	_target = peer


func _is_server() -> bool:
	return host


func _get_unique_id() -> int:
	return _id


func _get_connection_status() -> ConnectionStatus:
	return _status


func _close() -> void:
	ws.close()
	_end()


func _disconnect_peer(peer: int, _force: bool) -> void:
	if host:
		_send_json({"t": "exclure", "id": peer})
		_drop(peer)


func _set_refuse_new_connections(enable: bool) -> void:
	_refuse = enable


func _is_refusing_new_connections() -> bool:
	return _refuse


func _is_server_relay_supported() -> bool:
	return true
