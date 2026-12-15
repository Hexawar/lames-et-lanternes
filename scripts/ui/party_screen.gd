extends Control
## Choix du groupe (1 à 4 héros vivants de la guilde), de la difficulté et du contrat (ou du
## chapitre de campagne) avant une expédition.
## Les héros sont présentés en galerie de figurines : un clic ajoute ou retire un héros, dans
## l'ordre de marche (le n° 1 mène le groupe), et la fiche à droite détaille le héros survolé.

signal start_requested(uids: Array, difficulty: String, contract_index: int)
signal recruit_requested
signal back_requested
## Le groupe conseillé du tutoriel vient d'être recruté : l'écran doit être reconstruit.
signal reload_requested

const MAX_PARTY := 4
const GameScreen := preload("res://scripts/ui/game_screen.gd")
const Tutorial := preload("res://scripts/ui/tutorial.gd")

## Galerie : 6 figurines par ligne, 2 lignes visibles (la guilde compte 12 héros au plus).
const GALLERY_COLUMNS := 6
const TILE_SIZE := Vector2(124, 156)
## Hauteur fixe de la galerie et de la fiche : l'écran ne bouge pas quand on passe d'un héros à
## l'autre ; une fiche trop longue (beaucoup de sorts) défile dans son cadre.
const SHEET_HEIGHT := 350
const GOLD := Color("#ffd75e")

var _checks: Dictionary = {}    # uid -> Button (tuile de la galerie, en mode bascule)
var _badges: Dictionary = {}    # uid -> Label (numéro dans l'ordre de marche)
## Héros choisis, dans l'ordre des clics : c'est l'ordre de marche, le premier mène le groupe.
var _order: Array = []
## Héros détaillé dans la fiche quand la souris ne survole aucune figurine.
var focus_uid := -1
var sheet_panel: PanelContainer
var sheet_mini: TextureRect
var sheet_title: RichTextLabel
var sheet_text: RichTextLabel
var sheet_status: RichTextLabel
var _count_label: Label
var start_btn: Button
var info: Label
var difficulty: String = "normal"
var _diff_btns: Dictionary = {}   # clé -> Button
var _depth_label: Label
## Contrat choisi : -1 pour une expédition libre, Session.CAMPAIGN pour le prochain chapitre de
## la campagne, sinon indice dans le tableau de la guilde. Session.CAMPAIGN, fixé avant
## l'affichage (écran Campagnes), présélectionne le chapitre : c'est seulement alors qu'il est
## proposé à côté des contrats.
var contract_index := -1
## Choix du groupe pour le salon multijoueur : le bouton valide le groupe au lieu de partir.
var for_lobby := false
var _contract_btns: Array = []   # bouton n° 0 : expédition libre, puis un par contrat, puis la campagne
var campaign_btn: Button = null
var _contract_info: RichTextLabel
## Tutoriel : conseil de l'écran et bouton du groupe conseillé (null hors tutoriel).
var tutorial_label: RichTextLabel = null
var starter_btn: Button = null


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1240, 0)
	panel.add_theme_stylebox_override("panel", UiAssets.panel_box())
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	var from_campaign := contract_index == Session.CAMPAIGN
	if from_campaign:
		v.add_child(UiAssets.title(Lang.f("Campagne « %s »", [Lang.t(Campaign.data(Campaign.id_of(Session.guild))["name"])]), 30))
	else:
		v.add_child(UiAssets.title(Lang.t("Expédition libre"), 30))
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_color_override("font_color", Color(0.72, 0.72, 0.78))
	v.add_child(info)
	var living := Session.guild.living()
	if Tutorial.is_active(Session.guild):
		_build_tutorial(v, living.is_empty())

	_build_gallery(v, living)
	# par défaut, les 4 premiers sont choisis (le premier seulement pour le multijoueur)
	for h in living.slice(0, max_party()):
		_checks[h.uid].button_pressed = true
	if not living.is_empty():
		focus_uid = living[0].uid

	# difficulté
	var drow := HBoxContainer.new()
	drow.add_theme_constant_override("separation", 8)
	v.add_child(drow)
	var dl := Label.new()
	dl.text = "Difficulté :"
	drow.add_child(dl)
	var group := ButtonGroup.new()
	difficulty = Session.last_difficulty
	for key in GameData.DIFFICULTY_ORDER:
		var d: Dictionary = GameData.DIFFICULTIES[key]
		var b := Button.new()
		b.text = Lang.t(d["name"])
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(110, 38)
		b.button_pressed = key == difficulty
		# difficulté choisie : fond plus clair, cadre et texte dorés
		var sel := UiAssets.panel_box(Color(0.24, 0.21, 0.12))
		sel.set_content_margin_all(6)
		sel.border_color = Color("#ffd75e")
		sel.set_border_width_all(2)
		b.add_theme_stylebox_override("pressed", sel)
		b.add_theme_stylebox_override("hover_pressed", sel)
		b.add_theme_color_override("font_pressed_color", Color("#ffd75e"))
		b.add_theme_color_override("font_hover_pressed_color", Color("#ffd75e"))
		b.tooltip_text = GameScreen._wrap(Lang.t(d["desc"]))
		b.pressed.connect(func():
			difficulty = key
			_update())
		drow.add_child(b)
		_diff_btns[key] = b
	_depth_label = Label.new()
	_depth_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_depth_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_depth_label.add_theme_color_override("font_color", Color("#ffd75e"))
	drow.add_child(_depth_label)

	# contrat
	var ctitle := HBoxContainer.new()
	v.add_child(ctitle)
	# Chapitre proposé seulement depuis l'écran Campagnes, et s'il n'attend pas un choix de la guilde.
	var chapter_index := Campaign.available_index(Session.guild) if from_campaign else -1
	if contract_index == Session.CAMPAIGN and chapter_index < 0:
		contract_index = -1
	var cl := Label.new()
	cl.text = "Contrat :" if chapter_index < 0 else Lang.t("Contrat ou campagne :")
	ctitle.add_child(cl)
	var renown := Label.new()
	renown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	renown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	renown.add_theme_color_override("font_color", Color("#ffd75e"))
	renown.text = Lang.f("Renommée de la guilde : %d", [Session.guild.renown])
	renown.mouse_filter = Control.MOUSE_FILTER_PASS
	renown.tooltip_text = Lang.f("Chaque contrat réussi rapporte 1 point de renommée (sauf en difficulté facile) : +10 %% de prime par point (jusqu'à +100 %%) ; à partir de %d, un contrat du tableau promet aussi un objet unique.", [Contracts.UNIQUE_RENOWN])
	ctitle.add_child(renown)
	var cgrid := GridContainer.new()
	cgrid.columns = 2
	cgrid.add_theme_constant_override("h_separation", 8)
	cgrid.add_theme_constant_override("v_separation", 6)
	v.add_child(cgrid)
	var cgroup := ButtonGroup.new()
	var board: Array = Session.guild.board()
	var choices: Array = range(-1, board.size())
	if chapter_index >= 0:
		choices.append(Session.CAMPAIGN)
	for i in choices:
		var cb := Button.new()
		cb.toggle_mode = true
		cb.button_group = cgroup
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.custom_minimum_size = Vector2(0, 36)
		if i == Session.CAMPAIGN:
			cb.text = Lang.t("Campagne · ") + Contracts.title(Campaign.next_contract(Session.guild))
			cb.tooltip_text = Lang.f("Campagne « %s » : le prochain chapitre de l'histoire. Voir l'écran Campagnes du menu.", [Lang.t(Campaign.data(Campaign.id_of(Session.guild))["name"])])
			campaign_btn = cb
		else:
			cb.text = "Expédition libre" if i < 0 else Contracts.title(board[i]) + ("  ★" if board[i].get("unique", false) else "")
		cb.button_pressed = i == contract_index
		if i >= 0 and board[i].get("unique", false):
			cb.tooltip_text = "★ : un objet unique en plus de la prime, s'il en reste à trouver."
		var csel := UiAssets.panel_box(Color(0.24, 0.21, 0.12))
		csel.set_content_margin_all(6)
		csel.border_color = Color("#ffd75e")
		csel.set_border_width_all(2)
		cb.add_theme_stylebox_override("pressed", csel)
		cb.add_theme_stylebox_override("hover_pressed", csel)
		cb.add_theme_color_override("font_pressed_color", Color("#ffd75e"))
		cb.add_theme_color_override("font_hover_pressed_color", Color("#ffd75e"))
		cb.pressed.connect(func():
			contract_index = i
			_update())
		cgrid.add_child(cb)
		_contract_btns.append(cb)
	_contract_info = RichTextLabel.new()
	_contract_info.bbcode_enabled = true
	_contract_info.fit_content = true
	_contract_info.scroll_active = false
	_contract_info.custom_minimum_size = Vector2(0, 66)
	v.add_child(_contract_info)

	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 10)
	v.add_child(buttons)
	var back := Button.new()
	back.text = "Retour"
	back.pressed.connect(func(): back_requested.emit())
	buttons.add_child(back)
	var rec := Button.new()
	rec.text = "Recruter un héros"
	rec.pressed.connect(func(): recruit_requested.emit())
	buttons.add_child(rec)
	start_btn = Button.new()
	start_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_btn.custom_minimum_size = Vector2(0, 48)
	start_btn.add_theme_font_size_override("font_size", 20)
	start_btn.pressed.connect(_start)
	buttons.add_child(start_btn)
	_update()


## Galerie des héros (à gauche) et fiche du héros survolé (à droite).
func _build_gallery(v: VBoxContainer, living: Array) -> void:
	var head := HBoxContainer.new()
	v.add_child(head)
	var hl := Label.new()
	hl.text = "Héros de la guilde : cliquez une figurine pour l'ajouter au groupe ou l'en retirer. Le n° 1 mène le groupe."
	hl.add_theme_color_override("font_color", Color(0.72, 0.72, 0.78))
	head.add_child(hl)
	_count_label = Label.new()
	_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_count_label.add_theme_color_override("font_color", GOLD)
	head.add_child(_count_label)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(GALLERY_COLUMNS * (TILE_SIZE.x + 8), SHEET_HEIGHT)
	row.add_child(scroll)
	var grid := GridContainer.new()
	grid.columns = GALLERY_COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(grid)
	for h in living:
		grid.add_child(_make_tile(h))
	if living.is_empty():
		var none := Label.new()
		none.text = "Aucun héros disponible : recrutez-en au moins un."
		grid.add_child(none)

	# fiche du héros survolé
	var sheet := PanelContainer.new()
	sheet_panel = sheet
	sheet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sheet.custom_minimum_size = Vector2(0, SHEET_HEIGHT)
	var sb := UiAssets.panel_box(Color(0.15, 0.15, 0.19))
	sb.border_color = Color(0.32, 0.32, 0.4)
	sb.set_border_width_all(1)
	sheet.add_theme_stylebox_override("panel", sb)
	row.add_child(sheet)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 6)
	sheet.add_child(sv)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	sv.add_child(top)
	sheet_mini = TextureRect.new()
	sheet_mini.custom_minimum_size = Vector2(84, 84)
	sheet_mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet_mini.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	top.add_child(sheet_mini)
	sheet_title = _rich()
	sheet_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(sheet_title)
	sheet_text = _rich()
	# hauteur prise sur la place restante, défilement si le texte dépasse
	sheet_text.fit_content = false
	sheet_text.scroll_active = true
	sheet_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sheet_text.mouse_filter = Control.MOUSE_FILTER_STOP
	sheet_text.add_theme_font_size_override("normal_font_size", 14)
	sheet_text.add_theme_font_size_override("bold_font_size", 14)
	sv.add_child(sheet_text)
	sheet_status = _rich()
	sheet_status.add_theme_font_size_override("normal_font_size", 14)
	sv.add_child(sheet_status)


func _rich() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Figurine cliquable d'un héros : bascule son appartenance au groupe.
func _make_tile(h: Creature) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.custom_minimum_size = TILE_SIZE
	b.focus_mode = Control.FOCUS_NONE
	var normal := UiAssets.panel_box(Color(0.16, 0.16, 0.2))
	normal.set_content_margin_all(6)
	normal.border_color = Color(0.24, 0.24, 0.3)
	normal.set_border_width_all(1)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.21, 0.21, 0.26)
	hover.border_color = Color(0.5, 0.5, 0.6)
	var chosen := UiAssets.panel_box(Color(0.24, 0.21, 0.12))
	chosen.set_content_margin_all(6)
	chosen.border_color = GOLD
	chosen.set_border_width_all(3)
	var chosen_hover := chosen.duplicate()
	chosen_hover.bg_color = Color(0.3, 0.26, 0.14)
	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("disabled", normal)
	b.add_theme_stylebox_override("pressed", chosen)
	b.add_theme_stylebox_override("hover_pressed", chosen_hover)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(box)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(0, 92)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = UiAssets.hero_mini(h.cls)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)
	var nm := Label.new()
	nm.text = h.name
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	nm.clip_text = true
	nm.add_theme_font_size_override("font_size", 16)
	nm.add_theme_color_override("font_color", Color(h.color))
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(nm)
	var cl := Label.new()
	cl.text = Lang.f("%s · niv. %d", [GameData.CLASSES[h.cls]["name"], h.level])   # Lang.f traduit déjà le nom
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	cl.clip_text = true
	cl.add_theme_font_size_override("font_size", 13)
	cl.add_theme_color_override("font_color", Color(0.65, 0.65, 0.72))
	cl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(cl)
	# numéro dans l'ordre de marche, en haut à gauche
	var badge := Label.new()
	badge.position = Vector2(9, 5)
	badge.add_theme_font_size_override("font_size", 18)
	badge.add_theme_color_override("font_color", GOLD)
	badge.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	badge.add_theme_constant_override("outline_size", 4)
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(badge)
	_badges[h.uid] = badge
	_checks[h.uid] = b
	var uid: int = h.uid
	b.toggled.connect(func(on: bool):
		_order.erase(uid)
		if on:
			if for_lobby:   # multijoueur : un seul héros, choisir un autre remplace le premier
				for other in _checks:
					if other != uid and _checks[other].button_pressed:
						_checks[other].set_pressed_no_signal(false)
						_order.erase(other)
			_order.append(uid)
		focus_uid = uid
		_update())
	b.mouse_entered.connect(func(): show_sheet(uid))
	b.mouse_exited.connect(func(): show_sheet(focus_uid))
	return b


## Détaille le héros uid dans la fiche de droite.
func show_sheet(uid: int) -> void:
	if sheet_text == null:
		return
	var h: Creature = Session.guild.hero(uid) if uid >= 0 else null
	if h == null:
		sheet_mini.texture = null
		sheet_title.text = ""
		sheet_text.text = "[color=#9a9aa8]Aucun héros disponible : recrutez-en au moins un.[/color]"
		sheet_status.text = ""
		return
	sheet_mini.texture = UiAssets.hero_mini(h.cls)
	sheet_title.text = hero_title(h)
	if sheet_text.text != hero_details(h):
		sheet_text.text = hero_details(h)
		sheet_text.scroll_to_line(0)
	var pos := selected().find(uid)
	if pos == 0:
		sheet_status.text = "[color=#ffd75e]N° 1 du groupe : il mène la marche.[/color] [color=#9a9aa8]Cliquez sa figurine pour le retirer.[/color]"
	elif pos > 0:
		sheet_status.text = Lang.f("[color=#ffd75e]N° %d du groupe.[/color] [color=#9a9aa8]Cliquez sa figurine pour le retirer.[/color]", [(pos + 1)])
	elif for_lobby:
		sheet_status.text = Lang.t("[color=#9a9aa8]Cliquez sa figurine pour l'amener à la place de votre héros actuel.[/color]") if not selected().is_empty() else "[color=#9a9aa8]Cliquez sa figurine pour l'ajouter au groupe.[/color]"
	elif selected().size() >= MAX_PARTY:
		sheet_status.text = Lang.f("[color=#ff8a6a]Le groupe est complet (%d héros) : retirez-en un pour lui faire de la place.[/color]", [MAX_PARTY])
	else:
		sheet_status.text = "[color=#9a9aa8]Cliquez sa figurine pour l'ajouter au groupe.[/color]"


static func hero_title(h: Creature) -> String:
	var next_xp: int = GameData.XP_THRESHOLDS[h.level] if h.level < GameData.MAX_LEVEL else h.xp
	return Lang.f("[font_size=22][b][color=%s]%s[/color][/b][/font_size]\n%s, niveau %d\n[color=#9a9aa8]PX %d / %d[/color]", [
		h.color, h.name, h.class_label(), h.level, h.xp, next_xp])


## PV, CA, caractéristiques, attaques, sorts et équipement d'un héros.
static func hero_details(h: Creature) -> String:
	var t := Lang.f("[b]PV[/b] %d   [b]CA[/b] %d   [b]Vitesse[/b] %d cases\n", [h.max_hp, h.ac(), h.speed])
	var ab_parts: Array = []
	for ab in GameData.ABILITIES:
		ab_parts.append("[b]%s[/b] %d" % [Lang.t(GameData.ABILITY_SHORT[ab]), h.abilities[ab]])
	t += "  ".join(ab_parts) + "\n"
	t += Lang.f("[b]Attaques[/b] : %s", [h.attack_summary()])
	if not h.spells().is_empty():
		var names: Array = []
		for sp in h.spells():
			names.append(Lang.t(GameData.SPELLS[sp]["name"]))
		t += Lang.f("\n[b]Sorts[/b] (réserve %d, DD %d) : %s", [h.slots_max, h.spell_dc(), ", ".join(names)])
	var gear: Array = []
	for slot in GameData.EQUIP_SLOTS:
		var it = h.equipment.get(slot)
		if it == null:
			continue
		var n := GameData.item_name(it)
		gear.append("[color=%s]%s[/color]" % [GameData.UNIQUE_COLOR, n] if GameData.is_unique(it) else n)
	if not gear.is_empty():
		t += Lang.f("\n[b]Équipement[/b] : %s", [", ".join(gear)])
	return t


## Conseil du tutoriel ; sans héros, propose de recruter le groupe conseillé.
func _build_tutorial(v: VBoxContainer, empty: bool) -> void:
	var sb := UiAssets.panel_box(Color(0.15, 0.14, 0.1))
	sb.border_color = Color("#ffd75e")
	sb.set_border_width_all(1)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", sb)
	v.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	tutorial_label = RichTextLabel.new()
	tutorial_label.bbcode_enabled = true
	tutorial_label.fit_content = true
	tutorial_label.scroll_active = false
	tutorial_label.text = Lang.t("[color=#ffd75e][b]Tutoriel[/b][/color] · ") + Lang.t(Tutorial.PARTY_EMPTY_TEXT if empty else Tutorial.PARTY_TEXT)
	box.add_child(tutorial_label)
	if empty:
		starter_btn = Button.new()
		starter_btn.text = "Recruter le groupe conseillé (guerrier, clerc, magicien, roublard)"
		starter_btn.custom_minimum_size = Vector2(0, 42)
		starter_btn.pressed.connect(recruit_starter_party)
		box.add_child(starter_btn)


func recruit_starter_party() -> void:
	Tutorial.recruit_starter_party(Session.guild)
	Session.save_guild()
	reload_requested.emit()


## Nombre de héros qu'on peut choisir : 4, ou 1 pour le multijoueur (chaque joueur amène le sien).
func max_party() -> int:
	return 1 if for_lobby else MAX_PARTY


## Héros choisis, dans l'ordre de marche.
func selected() -> Array:
	return _order.filter(func(uid): return _checks.has(uid) and _checks[uid].button_pressed)


func _update() -> void:
	if start_btn == null:
		return   # appelé pendant la construction de l'écran
	var sel := selected()
	for uid in _checks:
		var cb: Button = _checks[uid]
		cb.disabled = not cb.button_pressed and sel.size() >= MAX_PARTY and not for_lobby
		cb.modulate = Color(1, 1, 1, 0.5) if cb.disabled else Color.WHITE
		var pos := sel.find(uid)
		_badges[uid].text = str(pos + 1) if pos >= 0 else ""
	_count_label.text = Lang.f("Votre héros : %d / %d", [sel.size(), 1]) if for_lobby else Lang.f("Groupe : %d / %d", [sel.size(), MAX_PARTY])
	show_sheet(focus_uid)
	start_btn.disabled = sel.is_empty()
	start_btn.text = Lang.t("Amener ce héros") if for_lobby else Lang.f("Partir à l'aventure ! (%d héros)", [sel.size()])
	_depth_label.text = Lang.f("Profondeur au 1er étage : %d", [start_depth(sel)]) if not sel.is_empty() else ""
	_depth_label.tooltip_text = "Profondeur du donjon au premier étage avec ce groupe et cette difficulté : elle fixe les monstres rencontrés, l'or et le niveau des objets trouvés."
	_update_contract(sel)
	info.text = Lang.f("Partez avec 1 à 4 héros. Le donjon s'adapte à leur niveau selon la difficulté. Les %d potion(s) de la guilde partent avec le groupe. Butin et or ne sont rapportés qu'en cas de victoire ; un groupe vaincu est perdu.", [Session.guild.potions])
	if for_lobby:
		info.text = Lang.f("Multijoueur : chaque joueur amène un seul héros de sa guilde. Choisissez le vôtre, la difficulté et le contrat. Les %d potion(s) de votre guilde partent avec le groupe ; l'or rapporté est partagé entre les joueurs, le butin revient à votre guilde.", [Session.guild.potions])


## Description du contrat choisi, avec la prime pour ce groupe et cette difficulté.
func _update_contract(sel: Array) -> void:
	if contract_index == Session.CAMPAIGN:
		_update_chapter(sel)
		return
	if contract_index < 0:
		_contract_info.text = "[color=#9a9aa8]Aucun contrat : le groupe explore librement, sans prime. Les contrats du tableau sont renouvelés après chaque expédition.[/color]"
		return
	var c: Dictionary = Session.guild.contracts[contract_index]
	var party: Array = []
	for uid in sel:
		party.append(Session.guild.hero(uid))
	var pr: int = Session.contract_prime(c, party, difficulty) if not party.is_empty() else 0
	_contract_info.text = Contracts.describe(c, pr).replace("\n", "\n[color=#ffd75e]") + "[/color]"
	if not Contracts.gives_renown(difficulty):
		_contract_info.text += Lang.f(" [color=#9a9aa8](Pas de renommée en difficulté %s.)[/color]", [str(Lang.t(GameData.DIFFICULTIES[difficulty]["name"])).to_lower()])


## Description du prochain chapitre de la campagne, avec la prime et le niveau conseillé.
func _update_chapter(sel: Array) -> void:
	var idx := Campaign.next_index(Session.guild)
	var c := Campaign.next_contract(Session.guild)
	var ch := Campaign.chapter(idx, Campaign.id_of(Session.guild))
	var party: Array = []
	for uid in sel:
		party.append(Session.guild.hero(uid))
	var st := GameState.new()
	st.difficulty = difficulty
	var lvl := st.party_level(party) if not party.is_empty() else 0
	var pr: int = Session.contract_prime(c, party, difficulty) if not party.is_empty() else 0
	var t := Lang.f("[b]%s[/b] — %s, %d étages. %s", [Contracts.title(c), Lang.t(GameData.THEMES[ch["theme"]]["name"]), int(c["floors"]), Contracts.goal(c)])
	var fx := Campaign.effects(c)
	if not fx.is_empty():
		t += Lang.f(" [color=#8fd3ff]Vos choix : %s.[/color]", ["; ".join(fx)])
	if lvl > 0 and lvl < int(ch["level"]):
		t += Lang.f(" [color=#ff8a6a]Niveau conseillé : %d (votre groupe : %d).[/color]", [int(ch["level"]), lvl])
	else:
		t += Lang.f(" [color=#9a9aa8]Niveau conseillé : %d.[/color]", [int(ch["level"])])
	t += Lang.f("\n[color=#ffd75e]Prime : %d po si le groupe revient victorieux, objectif rempli ; le chapitre suivant s'ouvre alors. Raté, le chapitre peut être retenté.[/color]", [pr])
	if not Contracts.gives_renown(difficulty):
		t += Lang.f(" [color=#9a9aa8](Pas de renommée en difficulté %s.)[/color]", [str(Lang.t(GameData.DIFFICULTIES[difficulty]["name"])).to_lower()])
	_contract_info.text = t


func _start() -> void:
	var sel := selected()
	if not sel.is_empty():
		Session.last_difficulty = difficulty
		start_requested.emit(sel, difficulty, contract_index)


## Profondeur du premier étage pour ce groupe (même règle que GameState.build_floor).
func start_depth(uids: Array) -> int:
	var st := GameState.new()
	st.difficulty = difficulty
	var party: Array = []
	for uid in uids:
		party.append(Session.guild.hero(uid))
	var floor_min := 0
	if contract_index == Session.CAMPAIGN:
		var c := Campaign.next_contract(Session.guild)
		floor_min = Campaign.min_depth_at(c, 1, int(c.get("floors", GameData.FLOORS)))
	return clampi(maxi(maxi(1, st.party_level(party)), floor_min), 1, GameData.MAX_DEPTH)
