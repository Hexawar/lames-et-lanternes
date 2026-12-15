extends Control
## Racine : gère le thème et l'enchaînement des écrans (menu, création, jeu).
## Arguments de ligne de commande (après « -- ») utiles au développement :
##   --demo              lance directement une partie avec un groupe de 4 héros
##   --autoplay          le joueur automatique joue la partie
##   --screenshot=CHEMIN enregistre une capture puis quitte (--shot-delay=SECONDES)
##   --sans-maj          ne cherche pas de mise à jour au lancement (jeu exporté)
##   --maj-source=URL    autre adresse que l'API GitHub pour la mise à jour (tests)

const MenuScreen := preload("res://scripts/ui/menu_screen.gd")
const CreationScreen := preload("res://scripts/ui/creation_screen.gd")
const GameScreen := preload("res://scripts/ui/game_screen.gd")
const PartyScreen := preload("res://scripts/ui/party_screen.gd")
const GuildScreen := preload("res://scripts/ui/guild_screen.gd")
const SettingsScreen := preload("res://scripts/ui/settings_screen.gd")
const EpilogueScreen := preload("res://scripts/ui/epilogue_screen.gd")
const CampaignScreen := preload("res://scripts/ui/campaign_screen.gd")
const LobbyScreen := preload("res://scripts/ui/lobby_screen.gd")
const Updater := preload("res://scripts/ui/updater.gd")
const News := preload("res://scripts/ui/news.gd")

var _screen: Control = null
var _args: PackedStringArray
var _updater: Control = null


func _ready() -> void:
	Lang.apply()
	theme = _make_theme()
	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.06, 0.08)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_args = OS.get_cmdline_user_args()
	# Multijoueur, côté joueur qui a rejoint : l'hôte lance l'expédition ou ramène tout le monde au salon.
	Session.state_reset.connect(_on_net_state_reset)
	Session.lobby_opened.connect(func(): show_lobby())
	Session.net_closed.connect(_on_net_closed)
	if _args.has("--demo"):
		_start_demo()
	else:
		show_menu()
		_start_updater()
	for a in _args:
		if a.begins_with("--screenshot="):
			_take_screenshot(a.substr(13))


## Jeu exporté pour Windows : nettoie une mise à jour précédente, présente les nouveautés
## de la version si elle a changé, puis cherche la version suivante.
func _start_updater() -> void:
	if not OS.has_feature("template"):
		return   # lancé depuis Godot ou les tests : ni nouveautés automatiques ni mise à jour
	var done := ""
	var from := ""
	for a in _args:
		if a.begins_with("--apres-maj="):
			done = a.substr(12)
		elif a.begins_with("--depuis="):
			from = a.substr(9)
	var news := News.sections_at_startup(Session.guild != null and not Session.guild.heroes.is_empty(), from)
	if not news.is_empty() or done != "":
		show_news(news, done)
	if not Updater.can_self_update() or _args.has("--sans-maj"):
		return
	Updater.cleanup()
	if done != "":
		# Premier lancement après la mise à jour : pas de nouvelle recherche. L'ancien
		# exécutable peut encore être en train de se fermer : second nettoyage un peu plus tard.
		get_tree().create_timer(3.0).timeout.connect(Updater.cleanup)
		return
	_updater = Updater.new()
	_updater.finished.connect(func(): _updater = null)
	add_child(_updater)
	for a in _args:
		if a.begins_with("--maj-source="):
			_updater.source_url = a.substr(13)
	_updater.check()


## Fenêtre des nouveautés par-dessus l'écran courant (updated : version que la mise à jour
## automatique vient d'installer ; all_versions : toutes les notes, depuis l'écran d'accueil).
func show_news(sections: Array, updated: String = "", all_versions: bool = false) -> Control:
	var w := News.new()
	add_child(w)
	w.show_sections(sections, updated, all_versions)
	if _updater != null:
		move_child(_updater, -1)
	return w


func _make_theme() -> Theme:
	var t := Theme.new()
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "DejaVu Sans", "Arial"])
	var fb := SystemFont.new()
	fb.font_names = f.font_names
	fb.font_weight = 700
	t.default_font = f
	t.default_font_size = 16
	t.set_font("bold_font", "RichTextLabel", fb)
	t.set_font("font", "Button", fb)
	# Bulles d'aide opaques et encadrées : lisibles par-dessus la carte et le journal.
	var tip := StyleBoxFlat.new()
	tip.bg_color = Color(0.13, 0.13, 0.17)
	tip.border_color = Color("#ffd75e")
	tip.set_border_width_all(1)
	tip.set_corner_radius_all(4)
	tip.set_content_margin_all(10)
	tip.shadow_color = Color(0, 0, 0, 0.6)
	tip.shadow_size = 6
	t.set_stylebox("panel", "TooltipPanel", tip)
	t.set_color("font_color", "TooltipLabel", Color(0.93, 0.93, 0.96))
	t.set_font_size("font_size", "TooltipLabel", 15)
	# Cases à cocher bien visibles sur fond sombre : cadre doré, coche sombre sur fond doré.
	for state in [["unchecked", "case_vide"], ["checked", "case_cochee"], ["unchecked_disabled", "case_vide_inactive"], ["checked_disabled", "case_cochee_inactive"]]:
		t.set_icon(state[0], "CheckBox", load("res://assets/ui/%s.png" % state[1]))
	t.set_constant("h_separation", "CheckBox", 8)
	return t


func _switch(screen: Control) -> void:
	if _screen != null:
		_screen.queue_free()
	_screen = screen
	add_child(screen)
	if _updater != null:
		move_child(_updater, -1)   # la fenêtre de mise à jour reste au-dessus des écrans
	if not screen is GameScreen:
		Sons.play_music("menu")   # l'écran de jeu choisit lui-même exploration ou combat


func show_menu() -> void:
	var s := MenuScreen.new()
	s.new_game_pressed.connect(show_party)
	s.campaigns_pressed.connect(show_campaigns)
	s.guild_pressed.connect(show_guild)
	s.multiplayer_pressed.connect(func(): show_lobby())
	s.settings_pressed.connect(show_settings)
	s.news_pressed.connect(func(): show_news(News.load_notes(), "", true))
	s.continue_pressed.connect(_on_continue)
	s.load_slot_requested.connect(_on_load_slot)
	s.quit_pressed.connect(func(): get_tree().quit())
	_switch(s)


## return_to : écran à rouvrir après le recrutement ("party", "party_campaign", "guild" ou "menu").
func show_creation(return_to: String = "menu") -> void:
	var s := CreationScreen.new()
	s.back_requested.connect(func(): _go(return_to))
	_switch(s)


## campaign : partir pour le prochain chapitre de la campagne choisie (écran Campagnes, où
## ramène alors le retour) ; sinon expédition libre ou contrat du tableau.
func show_party(campaign: bool = false) -> void:
	var s := PartyScreen.new()
	if campaign:
		s.contract_index = Session.CAMPAIGN
	s.start_requested.connect(_on_start)
	s.recruit_requested.connect(func(): show_creation("party_campaign" if campaign else "party"))
	s.back_requested.connect(show_campaigns if campaign else show_menu)
	s.reload_requested.connect(func(): show_party(campaign))
	_switch(s)


func show_campaigns() -> void:
	var s := CampaignScreen.new()
	s.back_requested.connect(show_menu)
	s.chapter_requested.connect(func(): show_party(true))
	s.epilogue_requested.connect(show_epilogue)
	_switch(s)


func show_settings() -> void:
	var s := SettingsScreen.new()
	s.back_requested.connect(show_menu)
	s.language_changed.connect(show_settings, CONNECT_DEFERRED)
	_switch(s)


func show_guild() -> void:
	var s := GuildScreen.new()
	s.back_requested.connect(show_menu)
	s.recruit_requested.connect(func(): show_creation("guild"))
	_switch(s)


## Fin de la campagne : épilogue, puis retour à l'écran Campagnes.
func show_epilogue() -> void:
	var s := EpilogueScreen.new()
	s.back_requested.connect(show_campaigns)
	_switch(s)


func _go(screen: String) -> void:
	match screen:
		"party":
			show_party()
		"party_campaign":
			show_party(true)
		"guild":
			show_guild()
		"lobby_party":
			show_lobby_party()
		"lobby":
			show_lobby()
		_:
			show_menu()


## Salon multijoueur (status : message à afficher, par exemple la raison d'une fin de partie).
func show_lobby(status: String = "") -> void:
	var s := LobbyScreen.new()
	s.status = status
	s.back_requested.connect(show_menu)
	s.party_requested.connect(show_lobby_party)
	s.recruit_requested.connect(func(): show_creation("lobby"))
	s.start_requested.connect(_on_lobby_start)
	_switch(s)


## Choix du groupe de l'expédition multijoueur, puis retour au salon.
func show_lobby_party() -> void:
	var s := PartyScreen.new()
	s.for_lobby = true
	s.start_requested.connect(_on_lobby_party)
	s.recruit_requested.connect(func(): show_creation("lobby_party"))
	s.back_requested.connect(func(): show_lobby())
	s.reload_requested.connect(show_lobby_party)
	_switch(s)


func _on_lobby_party(uids: Array, difficulty: String, contract_index: int) -> void:
	Session.set_lobby_party(uids, difficulty, contract_index)
	show_lobby()


func _on_lobby_start(resume: bool) -> void:
	var ok: bool = Session.resume_net_expedition() if resume else Session.start_net_expedition()
	if ok:
		show_game()


## Expédition reçue de l'hôte (nouvelle ou reprise) : l'écran de partie s'ouvre s'il ne l'est pas.
func _on_net_state_reset() -> void:
	if Session.net_role == "client" and not _screen is GameScreen:
		show_game()


## L'hôte a fermé la partie (ou a refusé ce joueur) : retour au salon, avec la raison.
func _on_net_closed() -> void:
	if _screen is GameScreen:
		show_lobby(LobbyScreen.closed_message())


## Fin de l'expédition ou retour demandé depuis la partie : au salon pour l'hôte (les autres y
## reviennent avec lui), au menu pour un joueur qui avait rejoint (il quitte la partie) ou en solo.
func _after_game() -> void:
	if Session.net_role == "host":
		Session.back_to_lobby()
		show_lobby()
		return
	if Session.net_role == "client":
		Session.leave_game()
	show_menu()


func show_game(autoplay: bool = false) -> void:
	var s := GameScreen.new()
	s.autoplay = autoplay
	s.menu_requested.connect(_after_game)
	s.epilogue_requested.connect(show_epilogue)
	s.load_slot_requested.connect(_on_load_slot)
	_switch(s)


func _on_start(uids: Array, difficulty: String = "normal", contract_index: int = -1) -> void:
	Session.start_expedition(uids, 0, difficulty, contract_index)
	show_game()


func _on_continue() -> void:
	if Session.load_game():
		show_game()


func _on_load_slot(slot: String) -> void:
	if Session.load_game(slot):
		show_game()


func _start_demo() -> void:
	# Guilde de démonstration séparée : la vraie guilde du joueur n'est pas touchée.
	Session.guild_path = "user://guilde_demo.txt"
	Session.guild = Guild.new()
	var specs := [["Brak", "nain", "guerrier"], ["Lia", "elfe", "magicien"], ["Sœur Agathe", "humain", "clerc"], ["Pépin", "halfelin", "roublard"]]
	var level := 1
	for a in _args:
		if a.begins_with("--demo-niveau="):
			level = clampi(a.substr(14).to_int(), 1, GameData.MAX_LEVEL)
	var uids: Array = []
	var leveler := GameState.new()
	for sp in specs:
		var h := Creature.make_hero(sp[0], sp[1], sp[2], GameData.assign_scores(sp[2], GameData.STANDARD_ARRAY))
		if level > 1:
			leveler.gain_xp(h, GameData.XP_THRESHOLDS[level - 1])
			_demo_gear(h, level)
		Session.guild.recruit(h)
		uids.append(h.uid)
	Session.start_expedition(uids, 7)
	show_game(_args.has("--autoplay"))


## Démo de haut niveau : meilleure armure et bonus magiques selon le niveau (+1 au 5, +2 au 11, +3 au 17).
func _demo_gear(h: Creature, level: int) -> void:
	var bonus := 3 if level >= 17 else (2 if level >= 11 else (1 if level >= 5 else 0))
	var better := {"guerrier": "harnois", "clerc": "demi_plate", "roublard": "cuir_cloute"}
	if level >= 5 and better.has(h.cls):
		h.equipment["armure"] = {"id": better[h.cls], "bonus": 0}
	for slot in ["arme", "distance", "armure"]:
		if h.equipment.has(slot):
			h.equipment[slot]["bonus"] = bonus
	if level >= 8:
		h.equipment["amulette"] = {"id": "amulette", "bonus": bonus - 1}


func _take_screenshot(path: String) -> void:
	var delay := 3.0
	for a in _args:
		if a.begins_with("--shot-delay="):
			delay = a.substr(13).to_float()
	await get_tree().create_timer(delay).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(path)
	get_tree().quit()
