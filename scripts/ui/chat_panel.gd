class_name ChatPanel
extends PanelContainer
## Chat texte. Deux usages :
## - game = false : chat du menu, partagé par tous les joueurs connectés au relais (EnLigne). Le
##   joueur l'active une fois (retenu) ; un clic sur un nom masque les messages de ce joueur.
## - game = true : chat de la partie en réseau (salon et jeu), transmis par l'hôte (Session).

const GOLD := Color("#ffd75e")
const MUTED := Color(0.62, 0.62, 0.68)

## Chat de la partie (Session) plutôt que celui du menu (EnLigne).
var game := false
## Hauteur minimale de la zone des messages.
var log_height := 150.0
## Éléments utiles aux tests.
var log_box: RichTextLabel
var input: LineEdit
var join_btn: Button
var quit_btn: Button
var unmute_btn: Button
var info: Label
var _body: VBoxContainer
var _offer: VBoxContainer


func _ready() -> void:
	add_theme_stylebox_override("panel", UiAssets.panel_box(Color(0.09, 0.09, 0.12, 0.92)))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := UiAssets.title(Lang.t("Chat de la partie") if game else Lang.t("Chat en ligne"), 17)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if not game:
		quit_btn = Button.new()
		quit_btn.text = Lang.t("Quitter le chat")
		quit_btn.flat = true
		quit_btn.add_theme_font_size_override("font_size", 13)
		quit_btn.tooltip_text = Lang.t("Se déconnecter du chat en ligne (il ne se rouvrira plus au lancement du jeu).")
		quit_btn.pressed.connect(_on_quit)
		head.add_child(quit_btn)

	# Menu, chat pas encore activé : proposition de le rejoindre.
	_offer = VBoxContainer.new()
	_offer.add_theme_constant_override("separation", 8)
	v.add_child(_offer)
	var offer_text := Label.new()
	offer_text.text = Lang.t("Discutez avec les autres joueurs en ligne et trouvez des compagnons d'expédition. Votre nom se choisit dans l'écran Multijoueur.")
	offer_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	offer_text.custom_minimum_size = Vector2(300, 0)
	offer_text.add_theme_font_size_override("font_size", 14)
	offer_text.add_theme_color_override("font_color", MUTED)
	_offer.add_child(offer_text)
	join_btn = Button.new()
	join_btn.text = Lang.t("Rejoindre le chat")
	join_btn.custom_minimum_size = Vector2(0, 38)
	UiAssets.style_button(join_btn)
	join_btn.pressed.connect(func(): EnLigne.set_chat_enabled(true))
	_offer.add_child(join_btn)

	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 6)
	_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(_body)
	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.selection_enabled = true
	log_box.custom_minimum_size = Vector2(0, log_height)
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_box.add_theme_font_size_override("normal_font_size", 14)
	log_box.add_theme_font_size_override("bold_font_size", 14)
	log_box.meta_clicked.connect(_on_meta)
	_body.add_child(log_box)
	var info_row := HBoxContainer.new()
	_body.add_child(info_row)
	info = Label.new()
	info.add_theme_font_size_override("font_size", 12)
	info.add_theme_color_override("font_color", MUTED)
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_row.add_child(info)
	unmute_btn = Button.new()
	unmute_btn.text = Lang.t("Tout afficher")
	unmute_btn.flat = true
	unmute_btn.add_theme_font_size_override("font_size", 12)
	unmute_btn.visible = false
	unmute_btn.pressed.connect(func(): EnLigne.unmute_all())
	info_row.add_child(unmute_btn)
	input = LineEdit.new()
	input.max_length = RelayPeer.CHAT_MAX
	input.placeholder_text = Lang.t("Écrire un message (Entrée pour envoyer)")
	input.text_submitted.connect(_send)
	_body.add_child(input)

	if game:
		Session.chat_received.connect(_on_line)
	else:
		EnLigne.chat_added.connect(_on_line)
		EnLigne.changed.connect(refill)
	refill()


## Réaffiche tout (connexion, joueurs masqués, nouvelle partie).
func refill() -> void:
	if log_box == null:
		return
	var offer := not game and not EnLigne.chat_enabled
	_offer.visible = offer
	_body.visible = not offer
	if quit_btn != null:
		quit_btn.visible = not offer
	log_box.clear()
	for l in (Session.chat_lines if game else EnLigne.chat):
		_append(l)
	info.text = ""
	if not game:
		var n := EnLigne.muted.size()
		match EnLigne.status:
			"connecting":
				info.text = Lang.t("Connexion au chat...")
			"error":
				info.text = Lang.t("Serveur en ligne injoignable : nouvel essai dans quelques secondes.")
			"banni":
				info.text = Lang.f("Accès au serveur en ligne suspendu jusqu'au %s.", [RelayPeer.local_time(EnLigne.banned_until)])
			"on":
				info.text = Lang.f("Cliquez sur un nom pour masquer ses messages (%d joueur(s) masqué(s)).", [n]) if n > 0 else Lang.t("Cliquez sur un nom pour masquer ses messages.")
		unmute_btn.visible = n > 0
		input.editable = EnLigne.status == "on"


func _append(l: Dictionary) -> void:
	var who := str(l.get("nom", ""))
	var text := RelayPeer.escape(str(l.get("texte", "")))
	if who == "":
		log_box.append_text("[color=#9a9aa8][i]%s[/i][/color]\n" % text)
		return
	if not game and EnLigne.is_muted(who):
		return
	var mine := (game and int(l.get("peer", 0)) == Session.local_peer) or (not game and who == EnLigne.player())
	var color := "#ffd75e" if mine else "#8fd3ff"
	if game:
		log_box.append_text("[color=%s][b]%s[/b][/color] : %s\n" % [color, RelayPeer.escape(who), text])
	else:
		log_box.append_text("[url=%s][color=%s][b]%s[/b][/color][/url] : %s\n" % [who.uri_encode(), color, RelayPeer.escape(who), text])


func _on_line(l: Dictionary) -> void:
	if _body.visible:
		_append(l)


func _send(text: String) -> void:
	if game:
		Session.send_chat(text)
	else:
		EnLigne.send_chat(text)
	input.clear()


func _on_meta(meta) -> void:
	var who := str(meta).uri_decode()
	if not game and who != EnLigne.player():
		EnLigne.toggle_mute(who)


func _on_quit() -> void:
	EnLigne.set_chat_enabled(false)
	refill()
