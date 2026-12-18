extends Control
## Écran de jeu : carte à gauche, panneau d'information et d'actions à droite.

signal menu_requested
## Retour du dernier chapitre réussi de la campagne : écran de fin.
signal epilogue_requested
signal load_slot_requested(slot: String)

const SoundSettings := preload("res://scripts/ui/sound_settings.gd")
const MapView := preload("res://scripts/ui/map_view.gd")
const SavePanel := preload("res://scripts/ui/save_panel.gd")
const InventoryPanel := preload("res://scripts/ui/inventory_panel.gd")
const Tutorial := preload("res://scripts/ui/tutorial.gd")
const AI_DELAY := 0.35
const WALK_DELAY := 0.07
const AUTOPLAY_DELAY := 0.05
## Hauteur minimale du journal (environ 9 lignes) et hauteur maximale de la zone des actions.
const LOG_MIN_H := 190
const ACTIONS_MAX_H := 250
## Hauteur en dessous de laquelle le journal ne descend pas pour laisser la place aux actions (4 lignes).
const LOG_FLOOR_H := 90
const HELP_TEXT := """Se déplacer : flèches, ZQSD ou pavé numérique (7-9-1-3 en diagonale). Vers un monstre : attaque au contact.
Clic gauche : cibler un monstre (deux clics ou double-clic = attaquer), choisir un allié, se déplacer vers une case (le trajet s'affiche au survol ; « ! » : attaque d'opportunité).
Clic droit : menu de la case (attaquer, sorts, potion, désamorcer, descendre, examiner). Molette : zoom. Bouton du milieu maintenu : faire glisser la carte.
Sort choisi dans le menu Sorts : cliquez sa cible (zone affichée au survol), clic droit ou Échap pour annuler.

F : attaquer la cible (hors d'atteinte, le héros s'en approche d'abord)
1 à 9, 0 : sorts du héros actif (dans l'ordre du menu Sorts)
B : action bonus (second souffle, ruse)
G / V : foncer / esquiver
C : fougue (guerrier), attaque téméraire (barbare), châtiment divin (paladin)
T : renvoi des morts-vivants (clerc), imposition des mains (paladin)
E : se désengager (s'éloigner sans attaque d'opportunité)
P : potion
Tab : cible suivante (combat), changer de chef (exploration)
Espace : fin du tour
R : repos long · Entrée : descendre l'escalier
X : fouiller (pièges, portes secrètes) · N : désamorcer un piège repéré
Salles spéciales (fontaine, autel, prisonnier, grimoire) : marchez dessus pour choisir quoi faire (touches 1 à 9 dans la fenêtre)
I : sac du groupe
F5 / F9 : sauvegarder / charger
M : couper / rétablir le son
Échap : pause (et réglages du son)"""

var autoplay := false
## Mode, alertes et heure avant le dernier pas de la marche : comparés au pas suivant, car chez un
## joueur qui a rejoint, le résultat d'un pas n'arrive qu'après (voir _walk_step).
var _walk_watch: Array = []

var map_view: MapView
var header: Label
var party_box: VBoxContainer
var turn_label: RichTextLabel
var target_label: RichTextLabel
var actions_box: GridContainer
var actions_scroll: ScrollContainer
## « Fin du tour », hors de la grille qui défile : toujours visible pendant le tour d'un héros.
var end_turn_btn: Button
## Colonne du panneau de droite (pour répartir la hauteur, voir _fit_side).
var side_box: VBoxContainer
var _fit_queued := false
var log_box: RichTextLabel
var _spell_menu: PopupMenu
var _spell_menu_ids: Array = []
var _spell_menu_caster: Creature = null
var _help_dialog: AcceptDialog
## Champ du chat de la partie, sous le journal (partie en réseau seulement).
var chat_input: LineEdit
## Bandeau « Combat — round N », en haut au milieu de la carte, semi-transparent.
var round_banner: Label
const BANNER_BG := Color(0.06, 0.06, 0.08, 0.35)
var overlay: Control
var overlay_label: Label
## Confirmation affichée avant de quitter l'étage de l'objectif ou de dresser le camp (tests).
var objective_confirm: ConfirmationDialog
var overlay_summary: Label
var overlay_btn: Button

var target_id := -1
var ally_id := -1
var hover_tile := Vector2i(-1, -1)
var walk_path: Array = []
## Cible à frapper une fois la marche d'approche finie (voir _attack) ; -1 sinon.
var _attack_after_walk := -1
## Action à faire une fois la marche finie (désamorcer, descendre…), lancée depuis le menu du clic droit.
var _after_walk := Callable()
## Sort en cours de visée : {entry, caster} (entrée du menu des sorts et id du lanceur), {} sinon.
var _aim: Dictionary = {}
## Menu du clic droit et ses actions (indice d'entrée -> Callable).
var _ctx_menu: PopupMenu
var _ctx_actions: Array = []
var _ai_timer := 0.0
var _walk_timer := 0.0
var _auto_timer := 0.0
var _modal: Control = null      # fenêtre ouverte (pause, sauvegarde) : le jeu est suspendu
## Choix de la fenêtre d'événement ouverte (ids d'options, dans l'ordre des touches 1 à 9, "" pour une
## option indisponible) ; vide sinon.
var _event_choices: Array = []
## Carte du tutoriel (null hors tutoriel ou en partie automatique).
var tutorial: Tutorial = null
var _last_floor := -1


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := HBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	map_view = MapView.new()
	map_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_view.tile_clicked.connect(_on_tile_clicked)
	map_view.tile_hovered.connect(_on_tile_hovered)
	root.add_child(map_view)
	round_banner = Label.new()
	round_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	round_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	round_banner.add_theme_font_size_override("font_size", 26)
	round_banner.add_theme_color_override("font_color", Color("#ff9a50"))
	round_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	round_banner.add_theme_constant_override("outline_size", 6)
	var bsb := StyleBoxFlat.new()
	bsb.bg_color = BANNER_BG
	bsb.set_corner_radius_all(8)
	bsb.content_margin_left = 22
	bsb.content_margin_right = 22
	bsb.content_margin_top = 4
	bsb.content_margin_bottom = 6
	round_banner.add_theme_stylebox_override("normal", bsb)
	round_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	round_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	round_banner.position.y = 12
	round_banner.visible = false
	map_view.add_child(round_banner)
	if not autoplay and Session.net_role == "" and Tutorial.is_active(Session.guild):
		_build_tutorial()

	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(480, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.10, 0.10, 0.13)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	side.add_theme_stylebox_override("panel", sb)
	root.add_child(side)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	side.add_child(v)
	side_box = v

	header = Label.new()
	header.add_theme_font_size_override("font_size", 19)
	header.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header.mouse_filter = Control.MOUSE_FILTER_PASS   # pour la bulle d'aide
	header.add_theme_color_override("font_color", Color("#ffd75e"))
	v.add_child(header)
	party_box = VBoxContainer.new()
	party_box.add_theme_constant_override("separation", 4)
	v.add_child(party_box)
	v.add_child(HSeparator.new())
	turn_label = _rich(v)
	target_label = _rich(v)
	# Les actions passent avant le journal ; elles ne défilent qu'au-delà de ACTIONS_MAX_H ou quand la place manque.
	actions_scroll = ScrollContainer.new()
	actions_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(actions_scroll)
	actions_box = GridContainer.new()
	actions_box.columns = 2
	actions_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions_box.add_theme_constant_override("h_separation", 6)
	actions_box.add_theme_constant_override("v_separation", 6)
	actions_scroll.add_child(actions_box)
	end_turn_btn = Button.new()
	end_turn_btn.custom_minimum_size = Vector2(0, 34)
	end_turn_btn.focus_mode = Control.FOCUS_NONE
	end_turn_btn.add_theme_font_size_override("font_size", 15)
	end_turn_btn.visible = false
	end_turn_btn.pressed.connect(func(): Session.submit({"type": "end_turn"}))
	v.add_child(end_turn_btn)
	v.add_child(HSeparator.new())
	log_box = RichTextLabel.new()
	log_box.bbcode_enabled = true
	log_box.scroll_following = true
	log_box.selection_enabled = true
	log_box.focus_mode = Control.FOCUS_NONE
	log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_box.custom_minimum_size = Vector2(0, LOG_MIN_H)
	log_box.add_theme_font_size_override("normal_font_size", 14)
	log_box.add_theme_font_size_override("bold_font_size", 14)
	v.add_child(log_box)
	if Session.net_role != "":
		chat_input = LineEdit.new()
		chat_input.max_length = RelayPeer.CHAT_MAX
		chat_input.placeholder_text = Lang.t("Message aux autres joueurs (Entrée pour envoyer)")
		chat_input.add_theme_font_size_override("font_size", 14)
		chat_input.text_submitted.connect(_send_chat)
		v.add_child(chat_input)
	var help := Label.new()
	help.add_theme_font_size_override("font_size", 12)
	help.add_theme_color_override("font_color", Color(0.6, 0.6, 0.66))
	help.text = "F1 : aide des commandes"
	v.add_child(help)
	_help_dialog = AcceptDialog.new()
	_help_dialog.title = "Commandes"
	_help_dialog.ok_button_text = Lang.t("Fermer")
	_help_dialog.dialog_autowrap = true
	_help_dialog.min_size = Vector2i(620, 0)
	_help_dialog.dialog_text = Lang.t(HELP_TEXT)
	add_child(_help_dialog)
	_spell_menu = PopupMenu.new()
	_spell_menu.id_pressed.connect(_on_spell_menu)
	add_child(_spell_menu)
	_ctx_menu = PopupMenu.new()
	_ctx_menu.id_pressed.connect(_on_ctx_menu)
	add_child(_ctx_menu)

	_build_overlay()
	resized.connect(_fit_side)
	# Les textes du haut (groupe, tour, cible) ne connaissent leur hauteur qu'une fois mis en page,
	# parfois plusieurs images après _refresh : la répartition est refaite à chaque changement.
	for ch in side_box.get_children():
		if ch is Control and ch != actions_scroll and ch != log_box:
			ch.resized.connect(_queue_fit_side)
			ch.visibility_changed.connect(_queue_fit_side)
	_last_floor = Session.state.floor_num
	Session.state_changed.connect(_refresh)
	Session.log_added.connect(_on_log)
	Session.fx_played.connect(map_view.play_fx)
	Session.state_reset.connect(_on_state_reset)
	Session.chat_received.connect(_on_chat)
	for line in Session.state.log_lines.slice(-60):
		log_box.append_text(_fmt_log(str(line)) + "\n")
	_refresh()


## Carte du tutoriel en bas à gauche de la carte ; les conteneurs laissent passer la souris.
func _build_tutorial() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 12)
	map_view.add_child(margin)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_END
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(col)
	tutorial = Tutorial.new()
	tutorial.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	tutorial.acknowledged.connect(func(_id): _update_tutorial(Session.state))
	col.add_child(tutorial)


## Conseils qui s'appliquent maintenant : id -> valeurs de son texte (voir Tutorial.STEPS).
func tutorial_facts(s: GameState) -> Dictionary:
	var f := {}
	var heroes := s.heroes()
	var combat := s.mode == GameState.COMBAT
	if not combat:
		f["exploration"] = {"etages": s.floors}
		if not s.contract.is_empty():
			f["contrat"] = {}
		for ch in s.chests:
			if not ch["opened"] and s.visible_tiles.has(ch["pos"]):
				f["coffre"] = {}
				break
		var st: Vector2i = s.dungeon.stairs
		if st != Vector2i(-1, -1) and s.visible_tiles.has(st):
			f["escalier"] = {}
	else:
		f["combat"] = {}
		var actor := s.current_actor()
		if actor != null and actor.is_hero and not s.is_ai_turn() and not _usable_spells(actor).is_empty():
			f["sorts"] = {"nom": actor.name}
	for t in s.traps:
		if t["found"] and not t["spent"]:
			f["piege"] = {}
			break
	for h in heroes:
		if h.is_down():
			f["a_terre"] = {"nom": h.name}
			break
	for h in heroes:
		if not h.dead and h.hp > 0 and h.hp * 2 <= h.max_hp:
			f["blesse"] = {"nom": h.name}
			break
	if Session.guild != null:
		for h in heroes:
			var g := Session.guild.hero(h.uid)
			if g != null and not h.dead and h.level > g.level:
				f["niveau"] = {"nom": h.name, "niveau": h.level}
				break
	return f


func _update_tutorial(s: GameState) -> void:
	if tutorial == null or tutorial.visible or s == null or s.game_over or s.victory:
		return
	if Tutorial.mode() == "non":   # désactivé depuis la carte
		tutorial = null
		return
	var f := tutorial_facts(s)
	var id := Tutorial.next_step(f)
	if id != "":
		tutorial.show_step(id, f[id])


func _rich(parent: Control) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.focus_mode = Control.FOCUS_NONE
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _build_overlay() -> void:
	overlay = ColorRect.new()
	(overlay as ColorRect).color = Color(0, 0, 0, 0.65)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.visible = false
	add_child(overlay)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.add_child(center)
	var box := _framed_box(center, 20)
	box.custom_minimum_size = Vector2(460, 0)
	overlay_label = Label.new()
	overlay_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_label.add_theme_font_size_override("font_size", 40)
	box.add_child(overlay_label)
	overlay_summary = Label.new()
	overlay_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay_summary.add_theme_font_size_override("font_size", 18)
	# Les longues lignes du bilan (dénouement d'un chapitre de campagne) passent à la ligne.
	overlay_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	overlay_summary.custom_minimum_size = Vector2(760, 0)
	box.add_child(overlay_summary)
	overlay_btn = Button.new()
	overlay_btn.text = "Retour à la guilde"
	overlay_btn.custom_minimum_size = Vector2(300, 50)
	overlay_btn.pressed.connect(_on_overlay_menu)
	box.add_child(overlay_btn)


## Cadre opaque bordé d'or (comme la fenêtre de sauvegarde) : le texte reste lisible
## par-dessus la carte. Renvoie la colonne où placer le contenu.
static func _framed_box(parent: Control, separation: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.11, 0.11, 0.14)
	sb.border_color = Color("#ffd75e")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(24)
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = 10
	panel.add_theme_stylebox_override("panel", sb)
	parent.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	panel.add_child(box)
	return box


func _on_overlay_menu() -> void:
	if Session.campaign_ended:
		epilogue_requested.emit()
	else:
		menu_requested.emit()


# ---------------------------------------------------------------- boucle

func _process(delta: float) -> void:
	var s: GameState = Session.state
	if s == null or s.game_over or s.victory:
		return
	# En réseau, l'hôte fait jouer les monstres même quand il a une fenêtre ouverte (les autres attendent).
	if _modal != null and not (Session.net_role == "host" and s.is_ai_turn()):
		return
	if s.is_ai_turn():
		walk_path.clear()
		_attack_after_walk = -1
		_after_walk = Callable()
		# On laisse le monstre précédent finir de se déplacer avant de faire jouer le suivant.
		if map_view.is_moving():
			return
		_ai_timer += delta
		if _ai_timer >= AI_DELAY:
			_ai_timer = 0.0
			Session.step_ai()
		return
	_ai_timer = 0.0
	if Session.waiting_reply:
		return   # action envoyée à l'hôte : on attend l'état qui en résulte
	if autoplay:
		_auto_timer += delta
		if _auto_timer >= AUTOPLAY_DELAY:
			_auto_timer = 0.0
			var a := AutoPlayer.next_action(s)
			if a.is_empty() or not Session.submit(a):
				if s.mode == GameState.COMBAT:
					Session.submit({"type": "end_turn"})
		return
	if not walk_path.is_empty():
		_walk_timer += delta
		if _walk_timer >= WALK_DELAY:
			_walk_timer = 0.0
			_walk_step()


func _walk_step() -> void:
	var s: GameState = Session.state
	var actor := s.current_actor()
	if not _walk_watch.is_empty() and Time.get_ticks_msec() - int(_walk_watch[2]) < 1000 and (s.mode != _walk_watch[0] or s.alerts != _walk_watch[1]):
		_walk_watch = []
		walk_path.clear()
		_attack_after_walk = -1
		_after_walk = Callable()
		return
	if actor == null or not actor.is_hero or not _my_turn(s):
		walk_path.clear()
		_attack_after_walk = -1
		_after_walk = Callable()
		return
	var nxt: Vector2i = walk_path.pop_front()
	var dir := nxt - actor.pos
	var mode_before := s.mode
	var alerts_before := s.alerts
	_walk_watch = [mode_before, alerts_before, Time.get_ticks_msec()]
	# La marche s'arrête aussi sur un piège (déclenché ou repéré) et sur une porte secrète.
	if absi(dir.x) > 1 or absi(dir.y) > 1 or not Session.submit({"type": "move", "dir": dir}) or s.mode != mode_before or s.alerts != alerts_before:
		walk_path.clear()
		_attack_after_walk = -1
		_after_walk = Callable()
		return
	# Arrivé au contact de la cible : l'attaque demandée part.
	if walk_path.is_empty() and _attack_after_walk >= 0:
		var tid := _attack_after_walk
		_attack_after_walk = -1
		_after_walk = Callable()
		if s.mode == GameState.COMBAT and s.current_actor() == actor and actor.is_conscious():
			target_id = tid
			Session.submit({"type": "attack", "target": tid})
	if walk_path.is_empty() and _after_walk.is_valid():
		var then := _after_walk
		_after_walk = Callable()
		then.call()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed:
		return
	if _modal != null:
		return
	var k := event as InputEventKey
	var s: GameState = Session.state
	if chat_input != null and chat_input.has_focus():
		if k.keycode == KEY_ESCAPE:
			chat_input.release_focus()
		get_viewport().set_input_as_handled()
		return
	if k.keycode == KEY_ESCAPE and not _aim.is_empty():
		_cancel_aim()
		get_viewport().set_input_as_handled()
		return
	if k.keycode == KEY_ESCAPE:
		_open_pause()
		get_viewport().set_input_as_handled()
		return
	if k.keycode == KEY_I and not k.echo:
		_open_inventory()
		get_viewport().set_input_as_handled()
		return
	if k.keycode == KEY_F1:
		_help_dialog.popup_centered()
		get_viewport().set_input_as_handled()
		return
	if k.keycode == KEY_M and not k.echo:
		Sons.set_muted(not Sons.muted)
		_note(Lang.t("Son coupé.") if Sons.muted else Lang.t("Son rétabli."))
		get_viewport().set_input_as_handled()
		return
	if k.keycode == KEY_F9:
		if not _net_client_note():
			_open_panel("load")
		get_viewport().set_input_as_handled()
		return
	if s.game_over or s.victory or s.is_ai_turn():
		return
	if not _my_turn(s):
		_note(_wait_text(s))
		get_viewport().set_input_as_handled()
		return
	var dir := _dir_for(k)
	if dir != Vector2i.ZERO:
		walk_path.clear()
		_attack_after_walk = -1
		_after_walk = Callable()
		Session.submit({"type": "move", "dir": dir})
		get_viewport().set_input_as_handled()
		return
	if k.echo:
		return
	var handled := true
	match k.keycode:
		KEY_SPACE:
			Session.submit({"type": "end_turn"})
		KEY_F:
			_attack()
		KEY_TAB:
			if s.mode == GameState.COMBAT:
				_cycle_target()
			else:
				Session.submit({"type": "cycle_leader"})
		KEY_P:
			_potion()
		KEY_R:
			_submit_checked("rest")
		KEY_ENTER, KEY_KP_ENTER:
			_submit_checked("descend")
		KEY_B:
			_bonus()
		KEY_G:
			_dash()
		KEY_V:
			_dodge()
		KEY_E:
			_disengage()
		KEY_F5:
			_save()
		KEY_X:
			Session.submit({"type": "search"})
		KEY_N:
			Session.submit({"type": "disarm"})
		_:
			handled = false
	if not handled:
		var n := -1
		if k.physical_keycode >= KEY_1 and k.physical_keycode <= KEY_9:
			n = k.physical_keycode - KEY_1
		elif k.physical_keycode == KEY_0:
			n = 9
		elif k.physical_keycode == KEY_C:
			_class_key_c()
		elif k.physical_keycode == KEY_T:
			_class_key_t()
		if n >= 0:
			_cast(n)
	get_viewport().set_input_as_handled()


func _dir_for(k: InputEventKey) -> Vector2i:
	match k.physical_keycode:
		KEY_UP, KEY_W, KEY_KP_8:
			return Vector2i(0, -1)
		KEY_DOWN, KEY_S, KEY_KP_2:
			return Vector2i(0, 1)
		KEY_LEFT, KEY_A, KEY_KP_4:
			return Vector2i(-1, 0)
		KEY_RIGHT, KEY_D, KEY_KP_6:
			return Vector2i(1, 0)
		KEY_KP_7:
			return Vector2i(-1, -1)
		KEY_KP_9:
			return Vector2i(1, -1)
		KEY_KP_1:
			return Vector2i(-1, 1)
		KEY_KP_3:
			return Vector2i(1, 1)
	return Vector2i.ZERO


# ---------------------------------------------------------------- actions du joueur

func _note(text: String) -> void:
	log_box.append_text("[color=#9a9aa8][i]%s[/i][/color]\n" % text)


func _visible_monsters() -> Array:
	var s: GameState = Session.state
	return s.monsters().filter(func(m): return s.visible_tiles.has(m.pos))


func _ensure_target() -> void:
	var s: GameState = Session.state
	var t := s.get_creature(target_id)
	if t != null and not t.dead and not t.is_hero and s.visible_tiles.has(t.pos):
		return
	target_id = -1
	var c := s.current_actor()
	if c == null:
		return
	var best_d := 9999
	for m in _visible_monsters():
		var d := GameData.dist(c.pos, m.pos)
		if d < best_d:
			best_d = d
			target_id = m.id


func _cycle_target() -> void:
	var s: GameState = Session.state
	var c := s.current_actor()
	var ms := _visible_monsters()
	if ms.is_empty() or c == null:
		return
	ms.sort_custom(func(a, b): return GameData.dist(c.pos, a.pos) < GameData.dist(c.pos, b.pos))
	var idx := -1
	for i in ms.size():
		if ms[i].id == target_id:
			idx = i
	target_id = ms[(idx + 1) % ms.size()].id
	_refresh()


func _attack() -> void:
	_ensure_target()
	if target_id < 0:
		_note(Lang.t("Aucune cible en vue."))
		return
	# Cible hors d'atteinte : le héros s'en approche (en enjambant ses alliés), puis frappe.
	var s: GameState = Session.state
	var c := s.current_actor()
	var t := s.get_creature(target_id)
	if s.mode == GameState.COMBAT and c != null and c.is_hero and t != null and s.best_attack(c, t).is_empty() \
			and (not c.action_used or c.attacks_left > 0):
		var path := s.approach_path(c, t)
		if not path.is_empty():
			walk_path = path
			_walk_timer = WALK_DELAY
			_attack_after_walk = t.id
			return
	Session.submit({"type": "attack", "target": target_id})


## Allié à soigner : l'allié sélectionné s'il est à portée, sinon le plus blessé à portée.
func _heal_target(c: Creature, max_range: int) -> int:
	var s: GameState = Session.state
	var a := s.get_creature(ally_id)
	if a != null and a.is_hero and not a.dead and a.hp < a.max_hp and GameData.dist(c.pos, a.pos) <= max_range:
		return a.id
	var best: Creature = null
	var best_ratio := 1.0
	for h in s.living_heroes():
		var ratio: float = float(h.hp) / h.max_hp
		if ratio < best_ratio and GameData.dist(c.pos, h.pos) <= max_range:
			best = h
			best_ratio = ratio
	return best.id if best != null else c.id


## Allié à délivrer de ses états : l'allié sélectionné s'il en souffre, sinon le premier à portée.
func _cure_target(c: Creature, sp: Dictionary) -> int:
	var s: GameState = Session.state
	var cures: Array = sp["cures"]
	var suffers := func(h: Creature) -> bool: return cures.any(func(cid): return h.has_cond(cid))
	var a := s.get_creature(ally_id)
	if a != null and a.is_hero and not a.dead and suffers.call(a):
		return a.id
	for h in s.living_heroes():
		if suffers.call(h) and GameData.dist(c.pos, h.pos) <= int(sp["range"]):
			return h.id
	return a.id if a != null and a.is_hero else c.id


## Allié à stabiliser : l'allié sélectionné s'il est inconscient, sinon le premier inconscient à portée.
func _stabilize_target(c: Creature, max_range: int) -> int:
	var s: GameState = Session.state
	var a := s.get_creature(ally_id)
	if a != null and a.is_down() and not a.stable:
		return a.id
	for h in s.heroes():
		if h.is_down() and not h.stable and GameData.dist(c.pos, h.pos) <= max_range:
			return h.id
	return a.id if a != null and a.is_hero else c.id


## Allié à qui donner un effet bénéfique : l'allié sélectionné s'il ne l'a pas encore, sinon le
## premier allié conscient à portée qui ne l'a pas.
func _buff_target(c: Creature, sp: Dictionary) -> int:
	var s: GameState = Session.state
	var bid: String = sp["buff"]
	var a := s.get_creature(ally_id)
	if a != null and a.is_hero and a.is_conscious() and not a.has_cond(bid):
		return a.id
	for h in s.conscious_heroes():
		if not h.has_cond(bid) and GameData.dist(c.pos, h.pos) <= int(sp["range"]):
			return h.id
	return c.id


## Ce sort de soutien sert-il sur cet allié en ce moment ?
static func ally_spell_useful(sp: Dictionary, c: Creature) -> bool:
	match sp["kind"]:
		"heal":
			return c.hp < c.max_hp and not c.dead
		"cure":
			return (sp["cures"] as Array).any(func(cid): return c.has_cond(cid))
		"stabilize":
			return c.is_down() and not c.stable
		"buff":
			return c.is_conscious() and not c.has_cond(sp["buff"])
	return false


## Sorts proposés au héros dans la situation actuelle (en combat : sans les sorts trop longs).
func _usable_spells(c: Creature) -> Array:
	var out: Array = []
	for sp_id in c.spells():
		if Session.state.mode == GameState.COMBAT and GameData.SPELLS[sp_id].get("explore_only", false):
			continue
		out.append(sp_id)
	return out


## Lance le sort n° index de la liste du héros actif (touches 1 à 9, 0).
func _cast(index: int) -> void:
	var c := Session.state.current_actor()
	if c == null or not c.is_hero:
		return
	var spells := _usable_spells(c)
	if index >= spells.size():
		return
	var sp: Dictionary = GameData.SPELLS[spells[index]]
	if aim_side(sp) != "enemy":
		_cast_id(spells[index], c)
		return
	# Sort offensif : la cible choisie si elle est à portée, sinon le seul ennemi à portée,
	# sinon on vise à la souris parmi ceux qui le sont.
	var ts := enemies_in_range(Session.state, c, sp)
	if ts.is_empty():
		_note(Lang.f("%s : aucun ennemi à portée (%d cases au plus, sans mur entre eux).", [Lang.t(sp["name"]), int(sp["range"])]))
		return
	var t := Session.state.get_creature(target_id)
	if t != null and ts.has(t):
		_cast_id(spells[index], c, t.id)
	elif ts.size() == 1:
		_cast_id(spells[index], c, ts[0].id)
	else:
		_start_aim(spells[index], c)


## Sort d'une entrée du menu des sorts : un sort connu, un parchemin (clé d'objet) ou "baguette".
func _entry_spell(c: Creature, entry: String) -> String:
	if entry == "baguette":
		var w = c.equipment.get("baguette")
		return str(GameData.ITEMS[w["id"]]["spell"]) if w != null else ""
	if GameData.ITEMS.has(entry):
		return str(GameData.ITEMS[entry]["spell"])
	return entry


## Baguette et parchemins que c peut utiliser (only_support : ceux qui servent hors combat).
func _item_entries(c: Creature, only_support: bool = false) -> Array:
	var s: GameState = Session.state
	var out: Array = []
	var w = c.equipment.get("baguette")
	if w != null and not only_support and GameData.can_use(c.cls, w["id"]):
		out.append("baguette")
	var hurt := s.living_heroes().any(func(x): return x.hp < x.max_hp)
	var dead := s.heroes().any(func(x): return x.dead)
	for id in GameData.scroll_ids():
		if int(s.scrolls.get(id, 0)) <= 0 or not GameData.can_use(c.cls, id):
			continue
		var kind: String = GameData.SPELLS[GameData.ITEMS[id]["spell"]]["kind"]
		if only_support and not (((kind == "heal" or kind == "heal_all") and hurt) or (kind == "revive" and dead)):
			continue
		out.append(id)
	return out


## Lance une entrée du menu des sorts. forced_tid : cible choisie à la souris (-2 : choisie ici).
func _cast_id(entry: String, c: Creature, forced_tid: int = -2) -> void:
	var s: GameState = Session.state
	var sp_id := _entry_spell(c, entry)
	if sp_id == "":
		return
	var sp: Dictionary = GameData.SPELLS[sp_id]
	var tid := -1
	match "forced" if forced_tid > -2 else str(sp["kind"]):
		"forced":
			tid = forced_tid
			if s.get_creature(tid) != null and not s.get_creature(tid).is_hero:
				target_id = tid
		"heal":
			tid = _heal_target(c, int(sp["range"]))
		"area", "heal_all":
			tid = -1
		"cure":
			tid = _cure_target(c, sp)
		"stabilize":
			tid = _stabilize_target(c, int(sp["range"]))
		"buff":
			tid = _buff_target(c, sp)
		"revive":
			var a := s.get_creature(ally_id)
			if a == null or not a.dead:
				a = null
				for h in s.heroes():
					if h.dead:
						a = h
						break
			tid = a.id if a != null else -1
		_:
			_ensure_target()
			tid = target_id
	if entry == "baguette":
		Session.submit({"type": "wand", "target": tid, "actor": c.id})
	elif entry != sp_id:
		Session.submit({"type": "scroll", "item": entry, "target": tid, "actor": c.id})
	else:
		Session.submit({"type": "spell", "spell": sp_id, "target": tid, "actor": c.id})


func _potion() -> void:
	var s: GameState = Session.state
	var c := s.current_actor()
	if c == null or not c.is_hero:
		return
	Session.submit({"type": "potion", "target": _heal_target(c, 1), "actor": c.id})


func _bonus() -> void:
	var c := Session.state.current_actor()
	if c == null or not c.is_hero:
		return
	if c.cls == "guerrier":
		Session.submit({"type": "second_wind", "actor": c.id})
	elif c.cls == "roublard":
		Session.submit({"type": "dash", "bonus": true})
	elif c.cls == "barbare":
		Session.submit({"type": "rage"})
	elif c.cls == "druide":
		Session.submit({"type": "wild_shape"})
	elif c.cls == "barde":
		Session.submit({"type": "inspire", "target": _inspire_target(c)})
	elif c.cls == "moine":
		_ensure_target()
		Session.submit({"type": "martial", "target": target_id, "flurry": false})


## Allié à inspirer : l'allié sélectionné s'il peut l'être, sinon l'allié à 12 cases au contact
## d'un ennemi, sinon le plus proche (jamais le barde lui-même).
func _inspire_target(c: Creature) -> int:
	var s: GameState = Session.state
	var ok := func(h: Creature) -> bool: return h != c and h.is_conscious() and not h.has_cond("inspiration") and GameData.dist(c.pos, h.pos) <= 12
	var a := s.get_creature(ally_id)
	if a != null and a.is_hero and ok.call(a):
		return a.id
	var best: Creature = null
	for h in s.heroes():
		if not ok.call(h):
			continue
		if best == null or (s._enemy_adjacent(h) and not s._enemy_adjacent(best)) or GameData.dist(c.pos, h.pos) < GameData.dist(c.pos, best.pos):
			best = h
	return best.id if best != null else -1


## Le moine paie-t-il cette action en action bonus avec 1 point de ki (son action déjà utilisée) ?
func _monk_ki_bonus(c: Creature) -> bool:
	return c.cls == "moine" and c.level >= 2 and c.uses_left("ki") >= 1 and not c.bonus_used and c.action_used


func _dash() -> void:
	var c := Session.state.current_actor()
	if c == null or not c.is_hero:
		return
	Session.submit({"type": "dash", "bonus": _monk_ki_bonus(c)})


func _dodge() -> void:
	var c := Session.state.current_actor()
	if c == null or not c.is_hero:
		return
	Session.submit({"type": "dodge", "bonus": _monk_ki_bonus(c)})


## Touche C : fougue (guerrier), attaque téméraire (barbare), châtiment divin (paladin),
## sort accéléré (ensorceleur), déluge de coups (moine).
func _class_key_c() -> void:
	var c := Session.state.current_actor()
	if c == null or not c.is_hero:
		return
	match c.cls:
		"barbare":
			Session.submit({"type": "reckless"})
		"paladin":
			Session.submit({"type": "smite"})
		"ensorceleur":
			Session.submit({"type": "quicken"})
		"moine":
			_ensure_target()
			Session.submit({"type": "martial", "target": target_id, "flurry": true})
		_:
			Session.submit({"type": "surge"})


## Touche T : renvoi des morts-vivants (clerc), imposition des mains (paladin), frappe
## étourdissante (moine).
func _class_key_t() -> void:
	var s: GameState = Session.state
	var c := s.current_actor() if s.mode == GameState.COMBAT else null
	if c != null and c.is_hero and c.cls == "paladin":
		_lay_on_hands(c)
	elif c != null and c.is_hero and c.cls == "moine":
		Session.submit({"type": "stun"})
	else:
		Session.submit({"type": "turn_undead"})


## Imposition des mains : l'allié sélectionné s'il est blessé, sinon le plus mal en point à portée.
func _lay_on_hands(c: Creature) -> void:
	var combat := Session.state.mode == GameState.COMBAT
	Session.submit({"type": "lay_on_hands", "target": _heal_target(c, 1 if combat else 99), "actor": c.id})


## Se désengager : le roublard y consacre son action bonus (Ruse) tant qu'elle est libre.
func _disengage() -> void:
	var c := Session.state.current_actor()
	if c == null or not c.is_hero:
		return
	Session.submit({"type": "disengage", "bonus": (c.cls == "roublard" and not c.bonus_used) or _monk_ki_bonus(c)})


func _save() -> void:
	if _net_client_note():
		return
	if Session.state.mode != GameState.EXPLORE:
		_note(Lang.t("Impossible de sauvegarder pendant un combat."))
		return
	_open_panel("save")


func _open_inventory() -> void:
	if _modal != null:
		_modal.queue_free()
	var p := InventoryPanel.new()
	p.closed.connect(func(): _modal = null)
	_modal = p
	add_child(p)


func _open_panel(panel_mode: String) -> void:
	if _modal != null:
		_modal.queue_free()
	var p := SavePanel.new()
	p.mode = panel_mode
	p.saved.connect(func(slot): _note(Lang.f("Partie sauvegardée dans l'emplacement %s.", [slot])))
	p.load_requested.connect(func(slot): load_slot_requested.emit(slot))
	p.closed.connect(func(): _modal = null)
	_modal = p
	add_child(p)


## Menu pause (Échap) : reprendre, sauvegarder, charger, revenir au menu principal.
func _open_pause() -> void:
	var p := Control.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.add_child(center)
	var box := _framed_box(center, 12)
	box.custom_minimum_size = Vector2(380, 0)
	var title := Label.new()
	title.text = "Pause"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color("#ffd75e"))
	box.add_child(title)
	var in_combat := Session.state.mode == GameState.COMBAT
	var client := Session.net_role == "client"
	var leave_text := Lang.t("Retour au menu principal")
	if Session.net_role == "host":
		leave_text = Lang.t("Retour au salon (pour tous les joueurs)")
	elif client:
		leave_text = Lang.t("Quitter la partie")
	var entries := [
		[Lang.t("Reprendre [Échap]"), _close_modal, true],
		[Lang.t("Sauvegarder [F5]") if not in_combat else Lang.t("Sauvegarder (impossible en combat)"), func(): _open_panel("save"), not in_combat and not client],
		[Lang.t("Charger une partie [F9]"), func(): _open_panel("load"), not client],
		[leave_text, _to_menu, true],
	]
	for e in entries:
		var b := Button.new()
		b.text = e[0]
		b.custom_minimum_size = Vector2(0, 46)
		b.add_theme_font_size_override("font_size", 18)
		b.disabled = not e[2]
		b.pressed.connect(e[1])
		box.add_child(b)
	box.add_child(SoundSettings.new())
	var hint := Label.new()
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if client:
		hint.text = "La partie est celle de l'hôte : c'est lui qui la sauvegarde."
	elif not in_combat:
		hint.text = "En revenant au menu, la partie est sauvegardée automatiquement."
	else:
		hint.text = "En plein combat, revenir au menu fait perdre la progression depuis la dernière sauvegarde."
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.add_theme_color_override("font_color", Color(0.7, 0.7, 0.75))
	box.add_child(hint)
	_modal = p
	add_child(p)


func _close_modal() -> void:
	if _modal != null:
		_modal.queue_free()
		_modal = null
	_event_choices = []


## Fenêtre d'un événement à choix (fontaine, autel...) : une ligne par option, avec ce qu'elle
## risque ou rapporte. Échap revient à « Partir ».
func _open_event(ev: Dictionary) -> void:
	var s: GameState = Session.state
	_close_modal()
	var ed: Dictionary = GameData.EVENTS[ev["kind"]]
	var p := Control.new()
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.add_child(center)
	var box := _framed_box(center, 8)
	box.custom_minimum_size = Vector2(560, 0)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 14)
	box.add_child(head)
	var tex_path := "res://assets/decor/evenement_%s.png" % ev["kind"]
	if ResourceLoader.exists(tex_path):
		var img := TextureRect.new()
		img.texture = load(tex_path)
		img.custom_minimum_size = Vector2(96, 96)
		img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		head.add_child(img)
	var head_text := VBoxContainer.new()
	head_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(head_text)
	var title := Label.new()
	title.text = Lang.t(ed["name"])
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color("#ffd75e"))
	head_text.add_child(title)
	var desc := Label.new()
	desc.text = Lang.t(ed["desc"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size = Vector2(420, 0)
	desc.add_theme_color_override("font_color", Color(0.85, 0.85, 0.9))
	head_text.add_child(desc)
	_event_choices = []
	for o in s.event_options(ev):
		_event_choices.append(o["id"] if o["enabled"] else "")
		var b := Button.new()
		b.text = "%d. %s" % [_event_choices.size(), Lang.t(o["label"])]
		b.custom_minimum_size = Vector2(0, 42)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 17)
		b.disabled = not o["enabled"]
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_event_choice.bind(o["id"]))
		box.add_child(b)
		var tip := Label.new()
		tip.text = Lang.t(o["tip"]) if o["enabled"] else "%s %s" % [o["why"], Lang.t(o["tip"])]
		tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tip.custom_minimum_size = Vector2(520, 0)
		tip.add_theme_font_size_override("font_size", 13)
		tip.add_theme_color_override("font_color", Color(0.68, 0.68, 0.74))
		box.add_child(tip)
	_modal = p
	add_child(p)


func _event_choice(id: String) -> void:
	_close_modal()
	Session.submit({"type": "event", "choice": id})


func _input(event: InputEvent) -> void:
	if not _event_choices.is_empty() and event is InputEventKey and event.pressed and not event.echo:
		var k: int = (event as InputEventKey).keycode
		if k == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			_event_choice("partir")
			return
		var n := -1
		if k >= KEY_1 and k <= KEY_9:
			n = k - KEY_1
		elif k >= KEY_KP_1 and k <= KEY_KP_9:
			n = k - KEY_KP_1
		if n >= 0 and n < _event_choices.size():
			get_viewport().set_input_as_handled()
			if _event_choices[n] != "":
				_event_choice(_event_choices[n])
		return
	# Échap referme le menu pause (la fenêtre de sauvegarde gère son propre Échap).
	if _modal != null and not (_modal is SavePanel or _modal is InventoryPanel) and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		_close_modal()


## Descendre ou dresser le camp : confirmation d'abord si l'objectif du contrat serait manqué.
func _submit_checked(t: String) -> void:
	var warn: String = Session.state.objective_warning(t)
	if warn == "":
		Session.submit({"type": t})
		return
	var dlg := ConfirmationDialog.new()
	dlg.title = Lang.t("Objectif du contrat")
	dlg.dialog_text = warn + "\n\n" + (Lang.t("Descendre quand même ?") if t == "descend" else Lang.t("Dresser le camp quand même ?"))
	dlg.ok_button_text = Lang.t("Oui")
	dlg.cancel_button_text = Lang.t("Rester") if t == "descend" else Lang.t("Annuler")
	dlg.confirmed.connect(func(): Session.submit({"type": t}))
	dlg.canceled.connect(dlg.queue_free)
	dlg.confirmed.connect(dlg.queue_free)
	add_child(dlg)
	objective_confirm = dlg
	dlg.popup_centered()


func _to_menu() -> void:
	var s: GameState = Session.state
	if s.game_over or s.victory:
		Session.finish_expedition()
	elif s.mode == GameState.EXPLORE:
		Session.save_game("auto")
	menu_requested.emit()


func _on_tile_clicked(tile: Vector2i, button: int) -> void:
	var s: GameState = Session.state
	if chat_input != null:
		chat_input.release_focus()
	if not _my_turn(s) and not (s.game_over or s.victory or s.is_ai_turn()):
		_note(_wait_text(s))
		return
	if button == MOUSE_BUTTON_RIGHT:
		if not _aim.is_empty():
			_cancel_aim()
		else:
			_open_context(tile)
		return
	if s.game_over or s.victory or s.is_ai_turn():
		return
	if not _aim.is_empty():
		_aim_click(tile)
		return
	var c := s.creature_at(tile)
	if c != null and not c.is_hero and s.visible_tiles.has(tile):
		if target_id == c.id and s.mode == GameState.COMBAT:
			_attack()
		else:
			target_id = c.id
			_refresh()
		return
	if c != null and c.is_hero:
		ally_id = -1 if ally_id == c.id else c.id
		_refresh()
		return
	if not s.dungeon.is_explored(tile) or not s.dungeon.is_floor(tile):
		return
	var actor := s.current_actor()
	if actor == null or not actor.is_hero:
		return
	var path: Array
	if s.mode == GameState.COMBAT:
		path = s.find_path(actor.pos, tile, false, true, actor.team)
		if path.size() > actor.moves_left:
			_note(Lang.f("Trop loin : %d cases de déplacement restantes.", [actor.moves_left]))
			return
	else:
		path = s.find_path(actor.pos, tile, true, true)
	walk_path = path
	_attack_after_walk = -1
	_after_walk = Callable()
	_walk_timer = WALK_DELAY


func _on_tile_hovered(tile: Vector2i) -> void:
	hover_tile = tile
	_refresh_target(Session.state)
	_update_preview()


func _describe(tile: Vector2i) -> void:
	var s: GameState = Session.state
	if not s.dungeon.is_explored(tile):
		return
	var c := s.creature_at(tile)
	if c != null and (c.is_hero or s.visible_tiles.has(tile)):
		var desc := Lang.f("%s — %s, PV %d/%d, CA %d. Attaques : %s", [c.name, c.class_label(), c.hp, c.max_hp, c.ac(), c.attack_summary()])
		if not c.conditions.is_empty():
			desc += "\n" + GameData.cond_help(c.conditions)
		_note(desc)
		return
	match s.dungeon.get_tile(tile):
		Dungeon.WALL:
			_note(Lang.t("Un mur de pierre."))
		Dungeon.STAIRS:
			_note(Lang.t("Un escalier qui descend vers l'étage suivant."))
		_:
			for ch in s.chests:
				if ch["pos"] == tile:
					_note(Lang.t("Un coffre (vide).") if ch["opened"] else Lang.t("Un coffre fermé. Marchez dessus pour l'ouvrir."))
					return
			var ev = s.event_at(tile)
			if ev != null:
				var ed: Dictionary = GameData.EVENTS[ev["kind"]]
				_note("%s : %s" % [Lang.t(ed["name"]), Lang.t("il n'y a plus rien à faire ici.") if ev["done"] else Lang.t(ed["desc"]) + Lang.t("\nMarchez dessus pour choisir quoi faire.")])
				return
			var t = s.trap_at(tile)
			if t != null and t["found"]:
				var td: Dictionary = GameData.TRAPS[t["kind"]]
				if t.get("disarmed", false):
					_note(Lang.f("%s, désamorcé.", [Lang.t(td["name"])]))
				elif t["spent"]:
					_note(Lang.f("%s, déjà déclenché.", [Lang.t(td["name"])]))
				else:
					_note(Lang.f("%s (DD %d). %s\nLes héros refusent d'y marcher : contournez-le, ou désamorcez-le [N] depuis une case voisine.", [Lang.t(td["name"]), t["dc"], Lang.t(td["desc"])]))
				return
			for sd in s.dungeon.secrets:
				if sd["pos"] == tile and sd["found"]:
					_note(Lang.t("Une porte secrète, ouverte."))
					return
			_note(Lang.t("Le sol du donjon."))


# ---------------------------------------------------------------- affichage

func _on_log(lines: Array) -> void:
	for line in lines:
		log_box.append_text(_fmt_log(str(line)) + "\n")


## Mise en forme d'une ligne du journal : « (>) » devient le dessin de l'escalier.
func _fmt_log(line: String) -> String:
	return line.replace("(>)", "[img=18x18]res://assets/decor/escalier.png[/img]")


func _refresh() -> void:
	var s: GameState = Session.state
	if s == null or map_view == null:
		return
	Sons.play_music("combat" if s.mode == GameState.COMBAT else "exploration")
	var t := s.get_creature(target_id)
	if t == null or t.dead or t.is_hero:
		target_id = -1
	if s.mode == GameState.COMBAT:
		_ensure_target()
	var a := s.get_creature(ally_id)
	if a == null or a.dead:
		ally_id = -1
	var actor := s.current_actor()
	var lead := s.leader()
	map_view.state = s
	if actor != null and actor.is_hero:
		map_view.focus = actor.pos
	elif s.mode == GameState.EXPLORE and lead != null:
		map_view.focus = lead.pos
	map_view.target_id = target_id
	map_view.ally_id = ally_id
	map_view.reach = s.reachable(actor) if s.mode == GameState.COMBAT and actor != null and actor.is_hero else {}
	map_view.queue_redraw()
	if s.floor_num != _last_floor and s.mode == GameState.EXPLORE and not s.game_over:
		_last_floor = s.floor_num
		if Session.save_game("auto"):
			_note(Lang.t("Nouvel étage : sauvegarde automatique."))
	header.text = Lang.f("%s  ·  étage %d / %d  ·  prof. %d\n%s · %d po · Potions : %d · Parchemins : %d", [Lang.t(GameData.THEMES[s.theme]["name"]), s.floor_num, s.floors,
		s.depth, Lang.t(GameData.DIFFICULTIES[s.difficulty]["name"]), s.gold, s.potions, s.scrolls.values().reduce(func(acc, n): return acc + int(n), 0)])
	header.tooltip_text = _wrap(Lang.f("%s.\n\nProfondeur : niveau de danger de l'étage (monstres, or, objets).\n\n%s", [Lang.t(GameData.THEMES[s.theme]["intro"]).trim_suffix("."), Lang.t(GameData.DIFFICULTIES[s.difficulty]["desc"])]))
	if not s.contract.is_empty():
		header.text += "\n" + s.contract_progress()
		header.tooltip_text += "\n\n" + _wrap(Contracts.describe(s.contract, int(s.contract.get("prime", 0))))
	_refresh_party(s)
	_refresh_turn(s)
	_refresh_target(s)
	_refresh_actions(s)
	if not _aim.is_empty():
		var ai := _aim_info()
		if ai.is_empty() or s.is_ai_turn() or (s.mode == GameState.COMBAT and s.current_actor() != ai["caster"]) 				or (s.mode != GameState.COMBAT and ai["side"] == "enemy"):
			_aim = {}
	_update_preview()
	if not s.pending_event.is_empty() and _modal == null and not autoplay and not s.game_over:
		_open_event(s.pending_event)
	_update_tutorial(s)
	if s.game_over or s.victory:
		if not s.settled or Session.remote_state:   # un joueur qui a rejoint reçoit son bilan plus tard
			overlay_summary.text = Session.finish_expedition()
			if Session.campaign_ended:
				overlay_btn.text = "Épilogue de la campagne"
		if Session.net_role == "host":
			overlay_btn.text = Lang.t("Retour au salon")
		elif Session.net_role == "client":
			overlay_btn.text = Lang.t("Quitter la partie")
		# Rentré sans l'objectif du contrat : pas de « Victoire » (le chapitre ou le contrat est manqué).
		var missed := s.victory and not s.contract.is_empty() and not s.contract_done()
		if missed:
			overlay_label.text = Lang.t("Chapitre manqué") if s.contract.has("campaign") else Lang.t("Contrat manqué")
		else:
			overlay_label.text = "VICTOIRE !" if s.victory else Lang.t("Le groupe a péri...")
		overlay_label.add_theme_color_override("font_color", Color("#e0a040") if missed else Color("#ffd75e") if s.victory else Color("#ff6b6b"))
		overlay.visible = true


func _refresh_party(s: GameState) -> void:
	for ch in party_box.get_children():
		ch.queue_free()
	var actor := s.current_actor()
	for h in s.heroes():
		var box := VBoxContainer.new()
		box.add_theme_constant_override("separation", 1)
		party_box.add_child(box)
		var line := RichTextLabel.new()
		line.bbcode_enabled = true
		line.fit_content = true
		line.scroll_active = false
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var mark := "► " if h == actor else ""
		var lead_mark := Lang.t(" [color=#ffd75e](chef)[/color]") if s.mode == GameState.EXPLORE and h == s.leader() else ""
		line.text = Lang.f("%s[b][color=%s]%s[/color][/b] — %s niv. %d%s", [
			mark, h.color, h.name, Lang.t(GameData.CLASSES[h.cls]["name"]), h.level, lead_mark])
		if Session.net_role != "":
			line.text += "  [color=%s]· %s[/color]" % ["#ffd75e" if h.owner_peer == Session.local_peer else "#9a9aa8", _player_text(h.owner_peer)]
		box.add_child(line)
		var row := HBoxContainer.new()
		box.add_child(row)
		var hp_text := Label.new()
		hp_text.custom_minimum_size = Vector2(175, 0)
		hp_text.add_theme_font_size_override("font_size", 14)
		if h.dead:
			hp_text.text = "MORT"
			hp_text.add_theme_color_override("font_color", Color("#ff6b6b"))
		elif h.hp <= 0:
			hp_text.text = "INCONSCIENT (stabilisé)" if h.stable else Lang.f("INCONSCIENT (%d✓ %d✗)", [h.death_successes, h.death_failures])
			hp_text.add_theme_color_override("font_color", Color("#ff9a50"))
		else:
			hp_text.text = Lang.f("PV %d / %d%s · CA %d", [h.hp, h.max_hp, " (+%d)" % h.temp_hp if h.temp_hp > 0 else "", h.ac()])
		row.add_child(hp_text)
		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0, 14)
		bar.show_percentage = false
		bar.max_value = h.max_hp
		bar.value = maxi(0, h.hp)
		var ratio: float = float(h.hp) / h.max_hp
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color("#50c050") if ratio > 0.5 else (Color("#e0a030") if ratio > 0.25 else Color("#e04848"))
		bar.add_theme_stylebox_override("fill", fill)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.2, 0.08, 0.08)
		bar.add_theme_stylebox_override("background", bg)
		row.add_child(bar)
		var extras: Array = []
		if h.level < GameData.MAX_LEVEL:
			extras.append(Lang.f("PX %d %%", [int(100.0 * (h.xp - GameData.XP_THRESHOLDS[h.level - 1]) / (GameData.XP_THRESHOLDS[h.level] - GameData.XP_THRESHOLDS[h.level - 1]))]))
		if h.slots_max > 0:
			extras.append(Lang.f("Sorts %d/%d", [h.slots, h.slots_max]))
		if h.cls == "guerrier":
			extras.append(Lang.t("Second souffle ") + (Lang.t("prêt") if h.second_wind_ready else Lang.t("utilisé")))
		if h.uses.has("surge"):
			extras.append(Lang.f("Fougue %d", [h.uses_left("surge")]))
		if h.uses.has("channel"):
			extras.append(Lang.t("Renvoi ") + (Lang.t("prêt") if h.uses_left("channel") > 0 else Lang.t("utilisé")))
		if h.uses.has("luck"):
			extras.append(Lang.t("Coup de chance ") + (Lang.t("prêt") if h.uses_left("luck") > 0 else Lang.t("utilisé")))
		if h.uses.has("rage"):
			extras.append(Lang.t("EN RAGE") if h.raging else (Lang.t("Rage illimitée") if h.level >= 20 else Lang.f("Rage %d", [h.uses_left("rage")])))
		if h.uses.has("lay"):
			extras.append(Lang.f("Imposition %d PV", [h.uses_left("lay")]))
		if h.smite_armed:
			extras.append(Lang.t("Châtiment armé"))
		if h.wild_shape:
			extras.append(Lang.t("FORME SAUVAGE"))
		elif h.uses.has("wild"):
			extras.append(Lang.t("Forme sauvage illimitée") if h.level >= 20 else Lang.f("Forme sauvage %d", [h.uses_left("wild")]))
		if h.uses.has("inspiration"):
			extras.append(Lang.f("Inspiration %d", [h.uses_left("inspiration")]))
		if h.uses.has("sorcery"):
			extras.append(Lang.f("Sorcellerie %d", [h.uses_left("sorcery")]))
		if h.quickened:
			extras.append(Lang.t("Sort accéléré"))
		if h.uses.has("ki"):
			extras.append(Lang.f("Ki %d", [h.uses_left("ki")]))
		if h.stun_armed:
			extras.append(Lang.t("Frappe étourdissante armée"))
		var w = h.equipment.get("arme")
		if w != null and int(w.get("bonus", 0)) > 0:
			extras.append(GameData.item_name(w))
		if not h.conditions.is_empty() and not h.dead:
			var st := RichTextLabel.new()
			st.bbcode_enabled = true
			st.fit_content = true
			st.scroll_active = false
			st.mouse_filter = Control.MOUSE_FILTER_PASS
			st.add_theme_font_size_override("normal_font_size", 13)
			st.text = Lang.t("   États : ") + GameData.cond_bbcode(h.conditions)
			st.tooltip_text = _wrap(GameData.cond_help(h.conditions))
			box.add_child(st)
		if not extras.is_empty() and s.mode == GameState.COMBAT:
			# En combat, place aux actions : la ligne de détails passe dans la bulle des PV.
			hp_text.tooltip_text = " · ".join(extras)
			hp_text.mouse_filter = Control.MOUSE_FILTER_PASS
		elif not extras.is_empty():
			var ex := Label.new()
			ex.clip_text = true
			ex.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			ex.tooltip_text = " · ".join(extras)
			ex.mouse_filter = Control.MOUSE_FILTER_PASS
			ex.text = "   " + " · ".join(extras)
			ex.add_theme_font_size_override("font_size", 13)
			ex.add_theme_color_override("font_color", Color(0.65, 0.65, 0.72))
			box.add_child(ex)


func _yes(b: bool) -> String:
	return Lang.t("[color=#8ef08e]disponible[/color]") if b else Lang.t("[color=#9a9a9a]utilisée[/color]")


## Ordre d'initiative sur une seule ligne, à partir du combattant dont c'est le tour : ceux qui
## ne tiennent pas dans la largeur du panneau sont résumés par « +N ».
func _initiative_line(s: GameState) -> String:
	var entries: Array = []   # [bbcode, texte brut]
	var n := s.order.size()
	for k in n:
		var i := (s.turn_index + k) % n
		var o := s.get_creature(s.order[i])
		if o == null or o.dead:
			continue
		var nm := ("[b][u]%s[/u][/b]" % o.name) if i == s.turn_index else o.name
		entries.append(["[color=%s]%s[/color]" % [o.color, nm], o.name])
	var font := turn_label.get_theme_font("normal_font")
	var fsize := turn_label.get_theme_font_size("normal_font_size")
	var width: float = (turn_label.size.x if turn_label.size.x > 50.0 else 456.0) - 12.0
	var plain := Lang.t("Initiative : ")
	var shown: Array = []
	for j in entries.size():
		var cand: String = plain + ("" if j == 0 else " › ") + entries[j][1]
		var rest: int = entries.size() - j - 1
		var suffix := (Lang.f(" › +%d", [rest])) if rest > 0 else ""
		if j > 0 and font.get_string_size(cand + suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, fsize).x > width:
			break
		plain = cand
		shown.append(entries[j][0])
	var line := Lang.t("Initiative : ") + " › ".join(shown)
	var hidden := entries.size() - shown.size()
	if hidden > 0:
		line += Lang.f(" › [color=#9a9aa8]+%d[/color]", [hidden])
	return line


func _refresh_turn(s: GameState) -> void:
	var c := s.current_actor()
	round_banner.visible = s.mode == GameState.COMBAT and not s.game_over and not s.victory
	round_banner.text = Lang.f("Combat — round %d", [s.round_num])
	if s.mode == GameState.EXPLORE:
		var lead_name: String = c.name if c != null else "?"
		turn_label.text = Lang.f("[b]Exploration[/b] — %s mène le groupe. Ouvrez les coffres et trouvez l'escalier qui descend.%s", [lead_name, _bless_text(s)])
		return
	var t := _initiative_line(s) + "\n"
	if c != null and c.is_hero:
		var act := _yes(not c.action_used)
		if c.attacks_left > 0:
			act = Lang.f("[color=#8ef08e]encore %d attaque(s)[/color]", [c.attacks_left])
		t += Lang.f("Tour de [b]%s[/b] : déplacement %d/%d · action %s · action bonus %s", [c.name, c.moves_left, c.speed, act, _yes(not c.bonus_used)])
		if c.slots_max > 0:
			t += Lang.f(" · réserve de sorts [b]%d/%d[/b]", [c.slots, c.slots_max])
		if not c.conditions.is_empty():
			t += "\n%s : %s" % [c.name, GameData.cond_bbcode(c.conditions)]
			var fear := s.fear_source(c)
			if fear != null:
				t += Lang.f(" (ne peut pas s'approcher de %s)", [fear.name])
		var stances: Array = []
		if c.raging:
			stances.append(Lang.t("en rage"))
		if c.reckless:
			stances.append(Lang.t("téméraire"))
		if c.smite_armed:
			stances.append(Lang.t("châtiment armé"))
		var marked := s.get_creature(c.marked_id) if c.marked_id >= 0 else null
		if marked != null:
			stances.append(Lang.f("marque sur %s", [marked.name]))
		if not stances.is_empty():
			t += "
[color=#ffd75e]%s : %s[/color]" % [c.name, ", ".join(stances)]
		var threats := s.threatening(c, c.pos)
		if not threats.is_empty():
			t += Lang.f("\n[color=#ff9a50]Au contact de %s : s'en éloigner provoque une attaque d'opportunité (sauf en se désengageant [E]).[/color]",
				[", ".join(threats.map(func(e): return Lang.t(e.name)))])
		elif c.disengaged:
			t += Lang.t("\n[color=#8ef08e]Désengagé : se déplace sans provoquer d'attaque d'opportunité.[/color]")
	elif c != null:
		t += Lang.f("[color=#ff9a50]%s agit...[/color]", [c.name])
	if c != null and c.is_hero and not _my_turn(s):
		t += "\n[color=#8fd3ff]%s[/color]" % _wait_text(s)
	turn_label.text = t + _bless_text(s)


func _bless_text(s: GameState) -> String:
	if not s.blessed:
		return ""
	return Lang.t("\n[color=#ffd75e]Groupe béni : +1d4 aux attaques avec une arme et aux jets de sauvegarde, jusqu'à la fin de l'étage.[/color]")


func _refresh_target(s: GameState) -> void:
	var lines: Array = []
	var t := s.get_creature(target_id)
	var c := s.current_actor()
	if c != null and not c.is_hero:
		c = s.leader()   # pendant le tour d'un monstre, distance mesurée depuis le groupe
	if t != null and c != null:
		lines.append(Lang.f("[b]Cible[/b] : [color=%s]%s[/color] — PV %d/%d, CA %d, à %d case(s)", [t.color, t.name, t.hp, t.max_hp, t.ac(), GameData.dist(c.pos, t.pos)]))
		if not t.conditions.is_empty():
			lines.append("   " + GameData.cond_bbcode(t.conditions))
	var a := s.get_creature(ally_id)
	if a != null:
		lines.append(Lang.f("[b]Allié sélectionné[/b] : %s (soins, potion)", [a.name]))
	target_label.text = "\n".join(lines)
	_fit_side.call_deferred()
	# Créature survolée : bulle posée près de sa figurine sur la carte (plus dans ce panneau).
	var h: Creature = null
	if s.dungeon.in_bounds(hover_tile) and s.visible_tiles.has(hover_tile):
		h = s.creature_at(hover_tile)
	map_view.show_creature_info(-1 if h == null else h.id, "" if h == null else _hover_text(h))


## Texte de la bulle de survol : nom, classe et niveau (héros), PV, CA et états.
func _hover_text(h: Creature) -> String:
	var t := "[b][color=%s]%s[/color][/b]" % [h.color, h.name]
	if h.is_hero:
		t += Lang.f(" — %s, niv. %d", [h.class_label(), h.level])
	t += Lang.f("\nPV %d/%d · CA %d", [h.hp, h.max_hp, h.ac()])
	if not h.conditions.is_empty():
		t += "\n" + GameData.cond_bbcode(h.conditions)
	return t


## Coupe un texte de bulle d'aide en lignes d'environ width caractères (Godot ne les coupe pas).
static func _wrap(text: String, width: int = 60) -> String:
	var out: Array = []
	for para in text.split("\n"):
		var line := ""
		for word in para.split(" ", false):
			if line != "" and line.length() + 1 + word.length() > width:
				out.append(line)
				line = word
			else:
				line = word if line == "" else line + " " + word
		out.append(line)
	return "\n".join(out)


## Bouton d'action. tip : ce que fait l'action ; why : pourquoi elle est indisponible (si grisée).
func _btn(text: String, cb: Callable, enabled: bool = true, tip: String = "", why: String = "") -> void:
	var b := Button.new()
	b.text = text
	var full := tip
	if not enabled and why != "":
		full += ("\n\n" if tip != "" else "") + Lang.t("Indisponible : ") + why
	b.tooltip_text = _wrap(full)
	# Libellés longs (sorts de haut niveau) : tronqués pour ne pas élargir le panneau.
	b.clip_text = true
	b.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	b.focus_mode = Control.FOCUS_NONE
	b.disabled = not enabled
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.custom_minimum_size = Vector2(0, 32)
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(cb)
	actions_box.add_child(b)


func _refresh_actions(s: GameState) -> void:
	for ch in actions_box.get_children():
		actions_box.remove_child(ch)
		ch.queue_free()
	end_turn_btn.visible = false
	_fill_actions(s)
	_fit_side()
	_fit_side.call_deferred()   # les textes à hauteur variable ne connaissent leur taille qu'après coup


## Répartit la hauteur du panneau de droite pour qu'il ne dépasse jamais de la fenêtre : en haut
## (en-tête, groupe, tour, cible) chacun prend sa place ; les actions passent avant le journal :
## elles s'affichent en entier (jusqu'à ACTIONS_MAX_H) tant que le journal garde LOG_FLOOR_H, et ne
## défilent qu'au-delà ; le journal prend tout le reste (LOG_MIN_H quand la fenêtre le permet).
func _queue_fit_side() -> void:
	if _fit_queued:
		return
	_fit_queued = true
	_fit_side_queued.call_deferred()


func _fit_side_queued() -> void:
	_fit_queued = false
	_fit_side()


func _fit_side() -> void:
	if side_box == null or actions_scroll == null:
		return
	var avail := size.y - 20.0   # marges haute et basse du panneau
	var used := 0.0
	var shown := 0
	for ch in side_box.get_children():
		if not (ch is Control) or not ch.visible:
			continue
		shown += 1
		if ch != actions_scroll and ch != log_box:
			used += ch.get_combined_minimum_size().y
	used += side_box.get_theme_constant("separation") * maxi(0, shown - 1)
	var room := avail - used
	var content := actions_box.get_combined_minimum_size().y
	var row := 38.0   # une rangée de boutons
	var act_h := clampf(room - LOG_FLOOR_H, minf(content, row), minf(content, ACTIONS_MAX_H))
	if act_h < content - 0.5:
		# Zone qui défile : des rangées entières (une rangée = bouton + espacement de 6 px).
		var sep := float(actions_box.get_theme_constant("v_separation"))
		act_h = maxf(row - sep, floorf((act_h + sep) / row) * row - sep)
	actions_scroll.custom_minimum_size.y = act_h
	actions_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO if content > act_h + 0.5 else ScrollContainer.SCROLL_MODE_DISABLED
	log_box.custom_minimum_size.y = clampf(room - act_h, 60.0, LOG_MIN_H)


func _fill_actions(s: GameState) -> void:
	if s.game_over or s.victory or not _my_turn(s):
		return
	var c := s.current_actor()
	if s.mode == GameState.COMBAT:
		if c == null or not c.is_hero:
			return
		var action_why := Lang.f("%s a déjà utilisé son action ce tour-ci.", [c.name])
		var bonus_why := Lang.f("%s a déjà utilisé son action bonus ce tour-ci.", [c.name])
		var can_attack := not c.action_used or c.attacks_left > 0
		var n_att := c.num_attacks()
		_btn(Lang.t("Attaquer la cible [F]"), _attack, can_attack,
			Lang.f("Attaque la cible sélectionnée avec l'arme adaptée à la distance (contact ou tir). Hors d'atteinte, le héros s'en approche d'abord s'il le peut (en enjambant ses alliés), puis frappe.\n%s : %s.\nArmes : %s", [
				c.name, Lang.t("%d attaques par action") % n_att if n_att > 1 else Lang.t("1 attaque par action"), c.attack_summary()]),
			action_why)
		var spells := _usable_spells(c)
		if not spells.is_empty():
			var n_ready := spells.filter(func(id): return _can_cast_now(c, id)).size()
			_btn(Lang.f("Sorts (%d) [1-9] ▾", [n_ready]), _open_spell_menu.bind(c, spells), n_ready > 0,
				Lang.f("Ouvre la liste des sorts de %s : %d sort(s) lançable(s) maintenant, réserve de sorts %d/%d, DD des sorts %d.\nLes touches 1 à 9 et 0 lancent directement un sort.", [
					c.name, n_ready, c.slots, c.slots_max, c.spell_dc()]),
				Lang.f("%s, sous forme de bête, ne peut pas lancer de sort.", [c.name]) if c.wild_shape and c.level < 18 else Lang.t("réserve de sorts insuffisante, ou action déjà utilisée ce tour-ci."))
		var magic_items := _item_entries(c)
		if not magic_items.is_empty():
			var n_items := magic_items.filter(func(id): return _can_cast_now(c, id)).size()
			_btn(Lang.f("Objets magiques (%d) ▾", [n_items]), _open_spell_menu.bind(c, magic_items), n_items > 0,
				Lang.f("Baguette et parchemins que %s peut utiliser : une action chacun, sans rien coûter sur la réserve de sorts.\nParchemins du groupe : %s.", [
					c.name, Guild.scrolls_text(s.scrolls)]),
				Lang.t("baguette vide, ou action déjà utilisée ce tour-ci."))
		if c.cls == "guerrier":
			_btn(Lang.t("Second souffle [B]"), _bonus, c.second_wind_ready and not c.bonus_used,
				Lang.f("Action bonus : %s récupère 1d10 + %d PV (PV actuels %d / %d).\nUne fois par repos.", [c.name, c.level, c.hp, c.max_hp]),
				Lang.t("déjà utilisé depuis le dernier repos.") if not c.second_wind_ready else bonus_why)
			if c.uses.has("surge"):
				var surge_ok := c.uses_left("surge") > 0 and c.action_used and c.attacks_left == 0
				_btn(Lang.f("Fougue (%d) [C]", [c.uses_left("surge")]), func(): Session.submit({"type": "surge"}), surge_ok,
					Lang.f("Une fois l'action utilisée (toutes ses attaques comprises), %s en regagne une nouvelle ce tour-ci : attaquer encore, foncer, boire une potion...\nReste %d utilisation(s) avant le prochain repos.", [c.name, c.uses_left("surge")]),
					Lang.t("plus d'utilisation avant le prochain repos.") if c.uses_left("surge") <= 0 else Lang.t("utilisez d'abord votre action et toutes vos attaques."))
		elif c.cls == "roublard":
			_btn(Lang.t("Ruse : foncer [B]"), _bonus, not c.bonus_used,
				Lang.f("Action bonus : %s gagne %d cases de déplacement ce tour-ci et garde son action pour attaquer.", [c.name, c.speed]),
				bonus_why)
		elif c.cls == "barbare":
			var rage_why := Lang.f("%s est déjà en rage.", [c.name]) if c.raging else (Lang.t("plus de rage avant le prochain repos.") if c.uses_left("rage") <= 0 else bonus_why)
			_btn(Lang.f("Rage (%s) [B]", [("∞" if c.level >= 20 else str(c.uses_left("rage")))]), _bonus,
				not c.raging and not c.bonus_used and c.uses_left("rage") > 0,
				Lang.f("Action bonus : jusqu'à la fin du combat, +%d aux dégâts au contact, dégâts des attaques subies divisés par deux, avantage aux JS de Force.", [GameData.rage_damage(c.level)]),
				rage_why)
			if c.level >= 2:
				_btn(Lang.t("Attaque téméraire [C]"), _class_key_c, not c.reckless,
					Lang.t("Sans coût : avantage à ses attaques au contact pendant ce tour, mais les ennemis l'attaquent avec l'avantage jusqu'à son prochain tour."),
					Lang.f("%s attaque déjà avec témérité ce tour-ci.", [c.name]))
		elif c.cls == "paladin":
			_btn(Lang.f("Imposition des mains (%d) [T]", [c.uses_left("lay")]), _lay_on_hands.bind(c), not c.action_used and c.uses_left("lay") > 0,
				Lang.f("Action : rend jusqu'à %d PV (réserve restante) à l'allié sélectionné s'il est au contact, sinon au héros le plus blessé au contact (%s compris).", [c.uses_left("lay"), c.name]),
				Lang.t("réserve épuisée : reposez-vous.") if c.uses_left("lay") <= 0 else action_why)
			if c.level >= 2:
				_btn(Lang.t("Châtiment divin [C]"), _class_key_c, not c.smite_armed and c.slots >= 1,
					Lang.t("Sans coût immédiat : le prochain coup au contact coûte 1 sur la réserve de sorts pour +2d8 dégâts radiants (+1d8 contre un mort-vivant, doublés sur un critique)."),
					Lang.t("le châtiment est déjà armé.") if c.smite_armed else Lang.t("réserve de sorts vide : reposez-vous."))
		elif c.cls == "druide" and c.level >= 2:
			_btn(Lang.f("Forme sauvage (%s) [B]", [("∞" if c.level >= 20 else str(c.uses_left("wild")))]), _bonus,
				not c.wild_shape and not c.bonus_used and c.uses_left("wild") > 0,
				Lang.f("Action bonus : jusqu'à la fin du combat, %s prend la forme d'une bête : %d PV temporaires, griffes %s + SAG.%s", [
					c.name, GameData.wild_temp_hp(c.level), GameData.wild_claws(c.level), "" if c.level >= 18 else Lang.t(" Il ne peut plus lancer de sort sous cette forme.")]),
				Lang.f("%s est déjà sous forme de bête.", [c.name]) if c.wild_shape else (Lang.t("plus d'utilisation avant le prochain repos.") if c.uses_left("wild") <= 0 else bonus_why))
		elif c.cls == "barde":
			_btn(Lang.f("Inspiration bardique (%d) [B]", [c.uses_left("inspiration")]), _bonus, not c.bonus_used and c.uses_left("inspiration") > 0,
				Lang.f("Action bonus : l'allié sélectionné (sinon l'allié au contact d'un ennemi) à 12 cases ou moins reçoit un dé d'inspiration (1d%d) qu'il ajoute à son prochain jet d'attaque ou de sauvegarde.", [GameData.bardic_die(c.level)]),
				Lang.t("plus d'inspiration avant le prochain repos.") if c.uses_left("inspiration") <= 0 else bonus_why)
		elif c.cls == "ensorceleur" and c.level >= 3:
			_btn(Lang.f("Sort accéléré (%d pts) [C]", [c.uses_left("sorcery")]), _class_key_c, not c.quickened and not c.bonus_used and c.uses_left("sorcery") >= 2,
				Lang.f("Pour 2 points de sorcellerie : le prochain sort de %s se lance en action bonus, et il garde son action (pour un autre sort, une attaque...).", [c.name]),
				Lang.t("le prochain sort est déjà accéléré.") if c.quickened else (Lang.t("pas assez de points de sorcellerie (2).") if c.uses_left("sorcery") < 2 else bonus_why))
		elif c.cls == "moine":
			var strike_why := bonus_why if c.bonus_used else Lang.t("attaquez d'abord avec votre action.")
			_btn(Lang.t("Frappe à mains nues [B]"), _bonus, c.struck and not c.bonus_used,
				Lang.f("Action bonus, après avoir attaqué avec son action : une frappe à mains nues (1d%d + %d) sur la cible au contact.", [GameData.martial_die(c.level), maxi(c.mod("str"), c.mod("dex"))]),
				strike_why)
			if c.level >= 2:
				_btn(Lang.f("Déluge de coups (ki %d) [C]", [c.uses_left("ki")]), _class_key_c, c.struck and not c.bonus_used and c.uses_left("ki") >= 1,
					Lang.t("Action bonus, après avoir attaqué avec son action, pour 1 point de ki : deux frappes à mains nues."),
					Lang.t("plus de ki avant le prochain repos.") if c.uses_left("ki") < 1 else strike_why)
			if c.level >= 5:
				_btn(Lang.t("Frappe étourdissante [T]"), _class_key_t, not c.stun_armed and c.uses_left("ki") >= 1,
					Lang.f("Sans coût immédiat : le prochain coup au contact qui touche coûte 1 point de ki ; la cible doit réussir un JS de Constitution (DD %d) ou être étourdie jusqu'à la fin de son prochain tour.", [c.ki_dc()]),
					Lang.t("la frappe est déjà armée.") if c.stun_armed else Lang.t("plus de ki avant le prochain repos."))
		elif c.cls == "clerc" and c.uses.has("channel"):
			var destroy := GameData.destroy_undead_xp(c.level) > 0
			_btn(Lang.t("Renvoi des morts-vivants [T]"), func(): Session.submit({"type": "turn_undead"}),
				c.uses_left("channel") > 0 and not c.action_used,
				Lang.f("Action : les morts-vivants (squelettes, zombies, goules, nécrophages) à 6 cases ou moins font un jet de sauvegarde de Sagesse contre DD %d. En cas d'échec, ils fuient pendant 3 rounds%s.\nUne fois par repos.", [
					c.spell_dc(), Lang.t(" ; les plus faibles sont détruits") if destroy else ""]),
				Lang.t("déjà utilisé depuis le dernier repos.") if c.uses_left("channel") <= 0 else action_why)
		var ki_bonus := _monk_ki_bonus(c)
		_btn(Lang.f("Foncer%s [G]", [(Lang.t(" (Pas du vent)") if ki_bonus else "")]), _dash, not c.action_used or ki_bonus,
			Lang.f("%s : %s gagne %d cases de déplacement ce tour-ci%s.", [Lang.t("Action bonus pour 1 point de ki (Pas du vent)") if ki_bonus else Lang.t("Action"), c.name, c.speed, "" if ki_bonus else Lang.t(" (il ne pourra plus attaquer)")]), action_why)
		_btn(Lang.f("Esquiver%s [V]", [(Lang.t(" (Défense patiente)") if ki_bonus else "")]), _dodge, not c.dodging and (not c.action_used or ki_bonus),
			Lang.f("%s : jusqu'au prochain tour de %s, les attaques contre lui ont le désavantage (deux d20, on garde le plus faible).", [Lang.t("Action bonus pour 1 point de ki (Défense patiente)") if ki_bonus else Lang.t("Action"), c.name]),
			Lang.f("%s esquive déjà.", [c.name]) if c.dodging else action_why)
		var rogue_bonus := (c.cls == "roublard" and not c.bonus_used) or ki_bonus
		_btn(Lang.f("Se désengager%s [E]", [((Lang.t(" (Ruse)") if c.cls == "roublard" else Lang.t(" (Pas du vent)")) if rogue_bonus else "")]), _disengage,
			not c.disengaged and (rogue_bonus or not c.action_used),
			Lang.f("%s : jusqu'à la fin du tour, %s peut s'éloigner des ennemis au contact sans subir d'attaque d'opportunité.", [
				(Lang.t("Action bonus (Ruse du roublard)") if c.cls == "roublard" else Lang.t("Action bonus pour 1 point de ki (Pas du vent)")) if rogue_bonus else Lang.t("Action"), c.name]),
			Lang.f("%s s'est déjà désengagé ce tour-ci.", [c.name]) if c.disengaged else action_why)
		_btn(Lang.f("Potion (%d) [P]", [s.potions]), _potion, s.potions > 0 and not c.action_used,
			Lang.f("Action : fait boire une potion de soins (2d4+2 PV) à l'allié sélectionné s'il est au contact, sinon au héros le plus blessé à portée de main (%s compris). Permet de relever un allié inconscient.", [c.name]),
			Lang.t("le groupe n'a plus de potion.") if s.potions <= 0 else action_why)
		# Plus de déplacement ni d'action : seul reste de finir le tour, le bouton le signale.
		var spent := c.moves_left <= 0 and c.action_used and c.attacks_left <= 0
		end_turn_btn.text = Lang.f("Fin du tour [Espace]%s", [(Lang.t(" — plus rien à faire") if spent else "")])
		end_turn_btn.tooltip_text = _wrap(Lang.f("Termine le tour de %s (déplacement restant : %d case(s)). La créature suivante dans l'ordre d'initiative joue.", [c.name, c.moves_left]))
		if spent:
			end_turn_btn.add_theme_color_override("font_color", Color("#ffd75e"))
		else:
			end_turn_btn.remove_theme_color_override("font_color")
		end_turn_btn.visible = true
		return
	var someone_hurt := s.living_heroes().any(func(x): return x.hp < x.max_hp)
	if s.can_return_home():
		_btn(Lang.t("Rentrer à la guilde"), func(): Session.submit({"type": "return_home"}), true,
			Lang.f("Le seigneur est vaincu : le groupe rentre à la guilde avec son or et son butin. L'objectif n'est pas rempli (%s) : il sera manqué.", [s.objective_hint().trim_suffix(".")]))
	_btn(Lang.f("Sac du groupe (%d) [I]", [s.loot.size()]), _open_inventory, true,
		Lang.f("Butin de l'expédition (%d objet(s)) : équiper un objet trouvé sur un héros, ou ranger un objet porté. Ce qui reste dans le sac rejoint le coffre de la guilde en cas de victoire.", [s.loot.size()]))
	_btn(Lang.t("Descendre [Entrée]"), _submit_checked.bind("descend"), s.party_on_stairs(),
		Lang.f("Le groupe descend à l'étage %d. L'étage %d abrite le seigneur du donjon. Sauvegarde automatique à l'arrivée.", [s.floor_num + 1, s.floors]),
		Lang.t("un héros doit se tenir sur l'escalier."))
	_btn(Lang.t("Fouiller [X]"), func(): Session.submit({"type": "search"}), true,
		Lang.t("Chaque héros fait un jet de Sagesse (Perception) pour repérer les pièges et les portes secrètes à 5 cases et en vue. Après un échec, on peut refouiller, mais une fois sur quatre le bruit attire des monstres errants.\nLes héros repèrent aussi d'eux-mêmes ce qui est à leur portée (Perception passive : 10 + bonus)."))
	var lead := s.leader()
	var here = s.event_at(lead.pos) if lead != null else null
	if here != null and not here["done"]:
		_btn(Lang.f("Examiner : %s", [Lang.t(GameData.EVENTS[here["kind"]]["name"]).to_lower()]), _open_event.bind(here), true,
			Lang.t("Rouvre les choix de cet événement, laissé de côté tout à l'heure."))
	var trap_near := s.traps.any(func(t): return t["found"] and not t["spent"] and s.conscious_heroes().any(func(h): return GameData.dist(h.pos, t["pos"]) <= 1))
	_btn(Lang.t("Désamorcer le piège [N]"), func(): Session.submit({"type": "disarm"}), trap_near,
		Lang.t("Le héros le plus habile du groupe tente de désamorcer le piège repéré au contact (jet de Dextérité, expertise du roublard avec ses outils de voleur). Raté de 5 ou plus : le piège se déclenche."),
		Lang.t("aucun piège repéré au contact du groupe."))
	_btn(Lang.t("Repos long [R]"), _submit_checked.bind("rest"), not s.rested_this_floor,
		Lang.t("Tout le groupe récupère ses PV, ses réserves de sorts et ses capacités (second souffle, fougue, renvoi...).\nUne fois par étage, avec 30 % de risque d'être surpris par des monstres errants."),
		Lang.t("le groupe s'est déjà reposé à cet étage."))
	_btn(Lang.f("Potion (%d) [P]", [s.potions]), _potion, s.potions > 0 and someone_hurt,
		Lang.t("Fait boire une potion de soins (2d4+2 PV) à l'allié sélectionné (clic sur lui), sinon au héros le plus blessé au contact du chef (chef compris)."),
		Lang.t("le groupe n'a plus de potion.") if s.potions <= 0 else Lang.t("personne n'est blessé."))
	if s.living_heroes().size() > 1:
		_btn(Lang.t("Changer de chef [Tab]"), func(): Session.submit({"type": "cycle_leader"}), true,
			Lang.t("Le héros suivant prend la tête du groupe : c'est lui que l'on dirige, les autres le suivent en file."))
	# Sorts utiles hors combat (soins seulement si quelqu'un est blessé, Retour à la vie si un héros est mort,
	# Assistance et Résistance tant qu'un allié ne les a pas).
	for h in s.living_heroes():
		var useful := _explore_spells(s, h)
		useful.append_array(_item_entries(h, true))
		if not useful.is_empty():
			var n_ready := useful.filter(func(id): return _can_cast_now(h, id)).size()
			var names: Array = useful.map(func(id): return Lang.t(GameData.ITEMS[id]["name"]) if GameData.ITEMS.has(id) else Lang.t(GameData.SPELLS[id]["name"]))
			_btn(Lang.f("Sorts de %s (%d) ▾", [h.name, n_ready]), _open_spell_menu.bind(h, useful), n_ready > 0,
				Lang.f("Sorts utiles maintenant (%s). Réserve de sorts de %s : %d/%d.", [", ".join(names), h.name, h.slots, h.slots_max]),
				Lang.t("réserve de sorts insuffisante : reposez-vous."))
		if h.cls == "paladin" and h.uses_left("lay") > 0 and s.living_heroes().any(func(x): return x.hp < x.max_hp):
			_btn(Lang.f("%s : Imposition des mains", [h.name]), _lay_on_hands.bind(h), true,
				Lang.f("Rend des PV à l'allié sélectionné, sinon au héros le plus blessé (réserve : %d PV, rechargée au repos).", [h.uses_left("lay")]))
		if h.cls == "guerrier" and h.second_wind_ready and h.hp < h.max_hp:
			_btn(Lang.f("%s : Second souffle", [h.name]), func(): Session.submit({"type": "second_wind", "actor": h.id}), true,
				Lang.f("%s récupère 1d10 + %d PV (PV actuels %d / %d). Une fois par repos.", [h.name, h.level, h.hp, h.max_hp]))
	var host_side := Session.net_role != "client"   # en réseau, seul l'hôte sauvegarde ou charge
	_btn(Lang.t("Sauvegarder [F5]"), _save, host_side, Lang.t("Enregistre la partie dans l'un des 5 emplacements de sauvegarde."))
	_btn(Lang.t("Charger [F9]"), func(): _open_panel("load"), host_side, Lang.t("Reprend une partie sauvegardée. Ce qui n'a pas été sauvegardé dans la partie en cours est perdu."))
	_btn(Lang.t("Pause / menu [Échap]"), _open_pause, true, Lang.t("Met le jeu en pause : reprendre, sauvegarder, charger ou revenir au menu principal."))


## Sorts de soutien qui ont un intérêt hors combat en ce moment.
func _explore_spells(s: GameState, h: Creature) -> Array:
	var out: Array = []
	var hurt := s.living_heroes().any(func(x): return x.hp < x.max_hp)
	var dead := s.heroes().any(func(x): return x.dead)
	for sp_id in h.spells():
		var kind: String = GameData.SPELLS[sp_id]["kind"]
		if (kind == "heal" or kind == "heal_all") and hurt:
			out.append(sp_id)
		elif kind == "revive" and dead:
			out.append(sp_id)
		elif kind == "cure" and s.living_heroes().any(func(x): return ally_spell_useful(GameData.SPELLS[sp_id], x)):
			out.append(sp_id)
		elif kind == "buff" and s.conscious_heroes().any(func(x): return ally_spell_useful(GameData.SPELLS[sp_id], x)):
			out.append(sp_id)
	return out


## Le sort peut-il être lancé maintenant (emplacements, une fois par repos, action disponible) ?
func _can_cast_now(c: Creature, entry: String) -> bool:
	var sp_id := _entry_spell(c, entry)
	if sp_id == "":
		return false
	var sp: Dictionary = GameData.SPELLS[sp_id]
	if c.wild_shape and c.level < 18:
		return false   # forme sauvage du druide : pas de sort avant Sorts de la bête
	if entry == "baguette":
		var w: Dictionary = c.equipment["baguette"]
		if int(w.get("charges", GameData.ITEMS[w["id"]]["charges"])) <= 0:
			return false
	elif entry != sp_id:
		if int(Session.state.scrolls.get(entry, 0)) <= 0:
			return false
	else:
		if c.slots < c.spell_cost(sp_id):
			return false
		if GameData.is_arcanum(sp_id) and c.uses_left(sp_id) <= 0:
			return false
	if no_enemy_in_range(Session.state, c, sp):
		return false
	if Session.state.mode == GameState.COMBAT:
		return not c.bonus_used if sp.get("bonus", false) else not c.action_used
	return true


## Menu déroulant des sorts d'un héros, sous le bouton cliqué.
func _open_spell_menu(c: Creature, spells: Array) -> void:
	_spell_menu.clear()
	_spell_menu_ids = spells.duplicate()
	_spell_menu_caster = c
	var combat := Session.state.mode == GameState.COMBAT
	for i in spells.size():
		var entry: String = spells[i]
		var sp_id := _entry_spell(c, entry)
		var sp: Dictionary = GameData.SPELLS[sp_id]
		var label: String = Lang.t(sp["name"])
		var details: Array = []
		var tip: String = Lang.t(sp["desc"])
		if entry == "baguette":
			var w: Dictionary = c.equipment["baguette"]
			var d: Dictionary = GameData.ITEMS[w["id"]]
			label = Lang.t(d["name"])
			details.append(Lang.f("%d/%d charges", [int(w.get("charges", d["charges"])), int(d["charges"])]))
			if d.has("dc"):
				details.append(Lang.f("DD %d", [int(d["dc"])]))
			tip = "%s\n\n%s : %s" % [Lang.t(d["desc"]), Lang.t(sp["name"]), Lang.t(sp["desc"])]
		elif entry != sp_id:
			label = Lang.t(GameData.ITEMS[entry]["name"])
			details.append(Lang.f("× %d", [int(Session.state.scrolls.get(entry, 0))]))
			details.append("gratuit")
			tip = Lang.f("Parchemin à usage unique (DD des sorts de %s).\n\n%s : %s", [c.name, Lang.t(sp["name"]), Lang.t(sp["desc"])])
		else:
			var cost := c.spell_cost(entry)
			details.append(Lang.t("tour de magie, gratuit") if cost == 0 else Lang.f("coût %d", [cost]))
			if GameData.is_arcanum(entry):
				details.append(Lang.t("une fois par repos"))
		if sp.get("bonus", false):
			details.append(Lang.t("action bonus"))
		if no_enemy_in_range(Session.state, c, sp):
			details.append(Lang.f("aucun ennemi à portée (%d cases, sans mur entre eux)", [int(sp["range"])]))
		label += "  ·  " + ", ".join(details)
		if combat and i < 10 and entry == sp_id:
			label = "[%d]  %s" % [(i + 1) % 10, label]
		_spell_menu.add_item(label, i)
		_spell_menu.set_item_tooltip(i, _wrap(tip))
		_spell_menu.set_item_disabled(i, not _can_cast_now(c, spells[i]))
	_spell_menu.reset_size()
	# Ouvert à gauche du pointeur (le panneau est à droite), sans sortir de l'écran.
	var vp := get_viewport_rect().size
	var pos := get_viewport().get_mouse_position()
	var x := clampi(int(pos.x) - _spell_menu.size.x, 0, maxi(0, int(vp.x) - _spell_menu.size.x))
	var y := clampi(int(pos.y), 0, maxi(0, int(vp.y) - _spell_menu.size.y))
	_spell_menu.popup(Rect2i(x, y, 0, 0))


func _on_spell_menu(id: int) -> void:
	if _spell_menu_caster != null and id >= 0 and id < _spell_menu_ids.size():
		_start_aim(_spell_menu_ids[id], _spell_menu_caster)


# ---------------------------------------------------------------- souris : visée, trajet, menu

## Qui vise le sort : "enemy" (un ennemi), "ally" (un allié vivant), "self" (zone autour du
## lanceur, confirmée d'un clic), "none" (lancé tout de suite : soins de groupe, retour à la vie).
static func aim_side(sp: Dictionary) -> String:
	match sp["kind"]:
		"heal", "cure", "stabilize", "buff":
			return "ally"
		"area":
			return "self"
		"heal_all", "revive":
			return "none"
	return "enemy"


## Ennemis en vue que c peut viser avec ce sort (à portée).
static func enemies_in_range(s: GameState, c: Creature, sp: Dictionary) -> Array:
	var rng := int(sp["range"])
	return s.monsters().filter(func(m): return s.visible_tiles.has(m.pos) and s.spell_reaches(c, m, rng))


## Seul ennemi à portée du sort : la cible évidente, sans visée (null s'il y en a plusieurs ou aucun).
static func single_enemy_target(s: GameState, c: Creature, sp: Dictionary) -> Creature:
	var ts := enemies_in_range(s, c, sp)
	return ts[0] if ts.size() == 1 else null


## Sort offensif sans aucun ennemi à portée, en combat : il ne peut pas être lancé.
static func no_enemy_in_range(s: GameState, c: Creature, sp: Dictionary) -> bool:
	return s.mode == GameState.COMBAT and aim_side(sp) == "enemy" and enemies_in_range(s, c, sp).is_empty()


## Sort choisi dans le menu : on vise sa cible à la souris (zone affichée au survol). Un sort qui
## vise un ennemi part tout de suite s'il n'y a qu'un ennemi à portée.
func _start_aim(entry: String, c: Creature) -> void:
	var sp_id := _entry_spell(c, entry)
	if sp_id == "":
		return
	var sp: Dictionary = GameData.SPELLS[sp_id]
	var side := aim_side(sp)
	if side == "none":
		_cast_id(entry, c)
		return
	if side == "enemy":
		var only := single_enemy_target(Session.state, c, sp)
		if only != null:
			_aim = {}
			_cast_id(entry, c, only.id)
			_update_preview()
			return
	_aim = {"entry": entry, "caster": c.id}
	var what := {"enemy": Lang.t("cliquez sur un ennemi"), "ally": Lang.t("cliquez sur un allié"), "self": Lang.f("cliquez sur la carte pour le lancer autour de %s", [c.name])}
	_note(Lang.f("%s : %s (clic droit ou Échap pour annuler).", [Lang.t(sp["name"]), what[side]]))
	_update_preview()


func _cancel_aim() -> void:
	if _aim.is_empty():
		return
	_aim = {}
	_note(Lang.t("Sort annulé."))
	_update_preview()


## Sort visé : lanceur, sort et camp visé ({} si plus de visée possible).
func _aim_info() -> Dictionary:
	var s: GameState = Session.state
	var c := s.get_creature(int(_aim.get("caster", -1)))
	if c == null or c.dead or not c.is_conscious():
		return {}
	var sp_id := _entry_spell(c, str(_aim["entry"]))
	if sp_id == "":
		return {}
	var sp: Dictionary = GameData.SPELLS[sp_id]
	return {"caster": c, "sp": sp, "side": aim_side(sp)}


## Créature visable sur cette case pour ce camp (null sinon).
func _aim_target_at(tile: Vector2i, side: String) -> Creature:
	var s: GameState = Session.state
	var t := s.creature_at(tile)
	if t == null:
		return null
	if side == "enemy" and not t.is_hero and s.visible_tiles.has(tile):
		return t
	if side == "ally" and t.is_hero:
		return t
	return null


## Clic gauche pendant la visée : lance le sort sur la cible cliquée.
func _aim_click(tile: Vector2i) -> void:
	var info := _aim_info()
	if info.is_empty():
		_aim = {}
		_update_preview()
		return
	var c: Creature = info["caster"]
	var sp: Dictionary = info["sp"]
	var entry: String = _aim["entry"]
	if info["side"] == "self":
		_aim = {}
		_cast_id(entry, c, -1)
		_update_preview()
		return
	var t := _aim_target_at(tile, info["side"])
	if t == null:
		_note(Lang.f("Cliquez sur %s (clic droit ou Échap pour annuler).", [(Lang.t("un ennemi") if info["side"] == "enemy" else Lang.t("un allié"))]))
		return
	if info["side"] == "enemy" and not enemies_in_range(Session.state, c, sp).has(t):
		var why := Lang.t("un mur bloque la ligne de tir") if GameData.dist(c.pos, t.pos) <= int(sp["range"]) else Lang.f("%d cases au plus", [int(sp["range"])])
		_note(Lang.f("%s est hors de portée de %s (%s).", [t.name, Lang.t(sp["name"]), why]))
		return
	if int(sp["range"]) > 0 and GameData.dist(c.pos, t.pos) > int(sp["range"]):
		_note(Lang.f("%s est hors de portée de %s (%d cases au plus).", [t.name, Lang.t(sp["name"]), int(sp["range"])]))
		return
	_aim = {}
	_cast_id(entry, c, t.id)
	_update_preview()


## Aperçu au survol : trajet (et attaques d'opportunité), zone d'un sort visé, forme du curseur.
func _update_preview() -> void:
	var s: GameState = Session.state
	if map_view == null or s == null:
		return
	map_view.preview_path = []
	map_view.preview_limit = -1
	map_view.preview_risky = {}
	map_view.aim_cells = {}
	map_view.aim_ids = []
	map_view.aim_bad = false
	map_view.mouse_default_cursor_shape = Control.CURSOR_ARROW
	var tile := hover_tile
	var d := s.dungeon
	if s.game_over or s.victory or s.is_ai_turn() or _modal != null or not walk_path.is_empty():
		map_view.queue_redraw()
		return
	if not _aim.is_empty():
		_update_aim_preview(tile)
		map_view.queue_redraw()
		return
	var actor := s.current_actor()
	if actor == null or not actor.is_hero or not d.in_bounds(tile) or not d.is_explored(tile):
		map_view.queue_redraw()
		return
	var combat := s.mode == GameState.COMBAT
	var c := s.creature_at(tile)
	var path: Array = []
	if c != null and not c.is_hero and s.visible_tiles.has(tile):
		map_view.mouse_default_cursor_shape = Control.CURSOR_CROSS
		if combat and s.best_attack(actor, c).is_empty():
			path = s.approach_path(actor, c)
	elif c != null and c.is_hero:
		map_view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	elif d.is_floor(tile) and tile != actor.pos:
		path = s.find_path(actor.pos, tile, false, true, actor.team) if combat else s.find_path(actor.pos, tile, true, true)
		if path.is_empty() or (combat and path.size() > actor.moves_left):
			map_view.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
		elif _interesting(tile):
			map_view.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		else:
			map_view.mouse_default_cursor_shape = Control.CURSOR_MOVE
	if not path.is_empty():
		map_view.preview_path = path
		if combat:
			map_view.preview_limit = actor.moves_left
			map_view.preview_risky = risky_cells(s, actor, path)
	map_view.queue_redraw()


## Cases du trajet d'où partirait une attaque d'opportunité (chaque ennemi ne frappe qu'une fois).
static func risky_cells(s: GameState, actor: Creature, path: Array) -> Dictionary:
	var out := {}
	var seen := {}
	var prev: Vector2i = actor.pos
	for p in path:
		for e in s.opportunity_attackers(actor, prev, p):
			if not seen.has(e.id):
				seen[e.id] = true
				out[prev] = true
		prev = p
	return out


## Case où cliquer fait quelque chose de plus que marcher : coffre fermé, escalier, salle spéciale, piège repéré.
func _interesting(tile: Vector2i) -> bool:
	var s: GameState = Session.state
	if s.dungeon.get_tile(tile) == Dungeon.STAIRS:
		return true
	if s.chests.any(func(ch): return ch["pos"] == tile and not ch["opened"]):
		return true
	var ev = s.event_at(tile)
	return ev != null and not ev["done"]


## Visée d'un sort : zone autour de la cible survolée (ou du lanceur), cibles possibles cerclées.
func _update_aim_preview(tile: Vector2i) -> void:
	var s: GameState = Session.state
	var info := _aim_info()
	if info.is_empty():
		return
	var c: Creature = info["caster"]
	var sp: Dictionary = info["sp"]
	var side: String = info["side"]
	var rng := int(sp["range"])
	map_view.mouse_default_cursor_shape = Control.CURSOR_CROSS
	var ids: Array = []
	if side == "enemy":
		for m in enemies_in_range(s, c, sp):
			ids.append(m.id)
	elif side == "ally":
		for h in s.living_heroes():
			if rng <= 0 or GameData.dist(c.pos, h.pos) <= rng:
				ids.append(h.id)
	map_view.aim_ids = ids
	var center := Vector2i(-1, -1)
	if side == "self":
		center = c.pos
	else:
		var t := _aim_target_at(tile, side)
		if t != null:
			center = t.pos
			map_view.aim_bad = not ids.has(t.id)
			if map_view.aim_bad:
				map_view.mouse_default_cursor_shape = Control.CURSOR_FORBIDDEN
	if center.x < 0:
		return
	var radius := int(sp.get("radius", 0))
	var cells := {}
	for y in range(center.y - radius, center.y + radius + 1):
		for x in range(center.x - radius, center.x + radius + 1):
			var p := Vector2i(x, y)
			if s.dungeon.in_bounds(p) and s.dungeon.is_floor(p) and s.dungeon.is_explored(p) and (p == center or s.dungeon.line_clear(center, p)):
				cells[p] = true
	map_view.aim_cells = cells


## Menu du clic droit : actions possibles sur la case (attaquer, sorts, potion, désamorcer,
## descendre, y aller) et « Examiner ».
func _open_context(tile: Vector2i) -> void:
	var items := context_items(tile)
	if items.is_empty():
		return
	_ctx_menu.clear()
	_ctx_actions.clear()
	for it in items:
		_ctx_menu.add_item(Lang.t(it["label"]), _ctx_actions.size())
		_ctx_menu.set_item_disabled(_ctx_actions.size(), not it.get("enabled", true))
		_ctx_actions.append(it["do"])
	_ctx_menu.reset_size()
	var vp := get_viewport_rect().size
	var pos := get_viewport().get_mouse_position()
	var x := clampi(int(pos.x), 0, maxi(0, int(vp.x) - _ctx_menu.size.x))
	var y := clampi(int(pos.y), 0, maxi(0, int(vp.y) - _ctx_menu.size.y))
	_ctx_menu.popup(Rect2i(x, y, 0, 0))


func _on_ctx_menu(id: int) -> void:
	if id >= 0 and id < _ctx_actions.size():
		var f: Callable = _ctx_actions[id]
		f.call()


## Entrées du menu du clic droit pour cette case : [{label, do (Callable), enabled}].
func context_items(tile: Vector2i) -> Array:
	var s: GameState = Session.state
	var d := s.dungeon
	if not d.in_bounds(tile) or not d.is_explored(tile):
		return []
	var out: Array = []
	var playing := not (s.game_over or s.victory or s.is_ai_turn())
	var combat := s.mode == GameState.COMBAT
	var actor := s.current_actor()
	var hero_turn := playing and actor != null and actor.is_hero
	var c := s.creature_at(tile)
	if c != null and not c.is_hero and s.visible_tiles.has(tile) and hero_turn:
		var attack_fn := func():
			target_id = c.id
			_attack()
		out.append({"label": Lang.f("Attaquer %s", [c.name]), "do": attack_fn, "enabled": not actor.action_used or actor.attacks_left > 0})
		for entry in _usable_spells(actor) + _item_entries(actor):
			var sp: Dictionary = GameData.SPELLS[_entry_spell(actor, entry)]
			if aim_side(sp) != "enemy" or not _can_cast_now(actor, entry):
				continue
			var in_range := int(sp["range"]) <= 0 or GameData.dist(actor.pos, c.pos) <= int(sp["range"])
			out.append({"label": Lang.f("%s sur %s%s", [_entry_label(actor, entry), c.name, "" if in_range else Lang.t(" (hors de portée)")]),
				"do": _cast_id.bind(entry, actor, c.id), "enabled": in_range})
		if target_id != c.id:
			var target_fn := func():
				target_id = c.id
				_refresh()
			out.append({"label": Lang.t("Prendre pour cible"), "do": target_fn})
	elif c != null and c.is_hero and playing:
		var casters: Array = [actor] if combat else s.conscious_heroes()
		if hero_turn or not combat:
			var giver: Creature = actor if combat else c
			var near := not combat or GameData.dist(giver.pos, c.pos) <= 1
			out.append({"label": Lang.f("Potion de soins pour %s (%d)", [c.name, s.potions]),
				"do": func(): Session.submit({"type": "potion", "target": c.id, "actor": giver.id}),
				"enabled": s.potions > 0 and c.hp < c.max_hp and near and (not combat or not actor.action_used)})
		for h in casters:
			if h == null or not h.is_hero or (combat and not hero_turn):
				continue
			for entry in _usable_spells(h) + _item_entries(h):
				var sp: Dictionary = GameData.SPELLS[_entry_spell(h, entry)]
				if aim_side(sp) != "ally" or not _can_cast_now(h, entry):
					continue
				var useful := ally_spell_useful(sp, c)
				var in_range := GameData.dist(h.pos, c.pos) <= int(sp["range"])
				if not useful:
					continue
				out.append({"label": Lang.f("%s%s sur %s", ["" if combat else h.name + " : ", _entry_label(h, entry), c.name]),
					"do": _cast_id.bind(entry, h, c.id), "enabled": in_range})
			if combat and h.cls == "barde" and h != c and h.uses_left("inspiration") > 0 and c.is_conscious() and not c.has_cond("inspiration"):
				out.append({"label": Lang.f("Inspiration bardique pour %s", [c.name]),
					"do": func(): Session.submit({"type": "inspire", "target": c.id}),
					"enabled": not h.bonus_used and GameData.dist(h.pos, c.pos) <= 12})
			if h.cls == "paladin" and h.uses_left("lay") > 0 and c.hp < c.max_hp:
				out.append({"label": Lang.f("%sImposition des mains sur %s", ["" if combat else h.name + " : ", c.name]),
					"do": func(): Session.submit({"type": "lay_on_hands", "target": c.id, "actor": h.id}),
					"enabled": not combat or GameData.dist(h.pos, c.pos) <= 1})
		if ally_id != c.id:
			var ally_fn := func():
				ally_id = c.id
				_refresh()
			out.append({"label": Lang.f("Choisir %s pour les soins", [c.name]), "do": ally_fn})
	elif c == null and playing and d.is_floor(tile):
		var trap = s.trap_at(tile)
		if trap != null and trap["found"] and not trap["spent"] and not trap.get("disarmed", false) and not combat:
			out.append({"label": Lang.t("Désamorcer le piège"), "do": _walk_then.bind(_cell_next_to(tile), func(): Session.submit({"type": "disarm"}))})
		elif d.get_tile(tile) == Dungeon.STAIRS and not combat:
			if s.party_on_stairs():
				out.append({"label": Lang.f("Descendre à l'étage %d", [(s.floor_num + 1)]), "do": _submit_checked.bind("descend")})
			else:
				out.append({"label": Lang.t("Aller à l'escalier et descendre"), "do": _walk_then.bind(tile, _submit_checked.bind("descend"))})
		elif hero_turn and tile != actor.pos:
			out.append({"label": Lang.t("Aller ici"), "do": _on_tile_clicked.bind(tile, MOUSE_BUTTON_LEFT)})
	out.append({"label": Lang.t("Examiner"), "do": _describe.bind(tile)})
	return out


## Nom court d'une entrée du menu des sorts (sort, parchemin ou baguette).
func _entry_label(c: Creature, entry: String) -> String:
	if entry == "baguette":
		return Lang.t(GameData.ITEMS[c.equipment["baguette"]["id"]]["name"])
	if GameData.ITEMS.has(entry):
		return Lang.t(GameData.ITEMS[entry]["name"])
	return Lang.t(GameData.SPELLS[entry]["name"])


## Case libre voisine de p la plus proche du chef (pour désamorcer un piège sans marcher dessus).
func _cell_next_to(p: Vector2i) -> Vector2i:
	var s: GameState = Session.state
	var lead := s.leader()
	var best := Vector2i(-1, -1)
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			var q := p + Vector2i(dx, dy)
			if q == p or not s.dungeon.is_floor(q) or s.trap_at(q) != null:
				continue
			if lead != null and q == lead.pos:
				return q
			if best.x < 0 or (lead != null and GameData.dist(lead.pos, q) < GameData.dist(lead.pos, best)):
				best = q
	return best


## Marche jusqu'à la case puis fait l'action (tout de suite si le groupe y est déjà).
func _walk_then(tile: Vector2i, then: Callable) -> void:
	var s: GameState = Session.state
	var actor := s.current_actor()
	if actor == null or tile.x < 0:
		return
	if actor.pos == tile:
		then.call()
		return
	var path := s.find_path(actor.pos, tile, true, true)
	if path.is_empty():
		_note(Lang.t("Impossible d'y aller."))
		return
	walk_path = path
	_attack_after_walk = -1
	_after_walk = then
	_walk_timer = WALK_DELAY


# ---------------------------------------------------------------- multijoueur

## Vrai si le joueur local peut agir maintenant : toujours en solo et hors combat (chacun déplace
## le groupe) ; en combat en réseau, seulement pendant le tour d'un de ses héros.
func _my_turn(s: GameState) -> bool:
	if Session.net_role == "" or s.mode != GameState.COMBAT:
		return true
	var c := s.current_actor()
	return c == null or not c.is_hero or c.owner_peer == Session.local_peer


## Nom du joueur d'un héros (« vous » pour le joueur local).
func _player_text(peer: int) -> String:
	return Lang.t("vous") if peer == Session.local_peer else Session.player_label(peer)


func _wait_text(s: GameState) -> String:
	var c := s.current_actor()
	if c == null:
		return ""
	return Lang.f("Tour de %s, joué par %s : attendez votre tour.", [c.name, Session.player_label(c.owner_peer)])


## Joueur qui a rejoint la partie d'un autre : rappelle que seul l'hôte sauvegarde (vrai si c'est le cas).
func _net_client_note() -> bool:
	if Session.net_role != "client":
		return false
	_note(Lang.t("La partie est celle de l'hôte : lui seul la sauvegarde ou en charge une autre."))
	return true


## Nouvelle expédition ou partie rechargée reçue de l'hôte : journal et repères remis à zéro.
func _on_state_reset() -> void:
	log_box.clear()
	for line in Session.state.log_lines.slice(-60):
		log_box.append_text(_fmt_log(str(line)) + "\n")
	_last_floor = Session.state.floor_num
	walk_path.clear()
	_walk_watch = []
	_aim = {}
	overlay.visible = false
	_close_modal()


## Message du chat de la partie, envoyé à tous ; le clavier revient au jeu.
func _send_chat(text: String) -> void:
	Session.send_chat(text)
	chat_input.clear()
	chat_input.release_focus()


## Message du chat de la partie, affiché dans le journal (en doré pour les siens).
func _on_chat(line: Dictionary) -> void:
	var color := "#ffd75e" if int(line.get("peer", 0)) == Session.local_peer else "#8fd3ff"
	log_box.append_text("[color=%s][b]%s[/b] :[/color] %s\n" % [color, RelayPeer.escape(str(line.get("nom", ""))), RelayPeer.escape(str(line.get("texte", "")))])
