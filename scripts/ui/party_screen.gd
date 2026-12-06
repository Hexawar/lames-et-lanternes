extends Control
## Choix du groupe (1 à 4 héros vivants de la guilde), de la difficulté et du contrat (ou du
## chapitre de campagne) avant une expédition.

signal start_requested(uids: Array, difficulty: String, contract_index: int)
signal recruit_requested
signal back_requested
## Le groupe conseillé du tutoriel vient d'être recruté : l'écran doit être reconstruit.
signal reload_requested

const MAX_PARTY := 4
const GameScreen := preload("res://scripts/ui/game_screen.gd")
const Tutorial := preload("res://scripts/ui/tutorial.gd")

var _checks: Dictionary = {}    # uid -> CheckBox
var start_btn: Button
var info: Label
var difficulty: String = "normal"
var _diff_btns: Dictionary = {}   # clé -> Button
var _depth_label: Label
## Contrat choisi : -1 pour une expédition libre, Session.CAMPAIGN pour le prochain chapitre de
## la campagne, sinon indice dans le tableau de la guilde. À fixer avant l'affichage pour
## présélectionner la campagne.
var contract_index := -1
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
	panel.custom_minimum_size = Vector2(760, 0)
	panel.add_theme_stylebox_override("panel", UiAssets.panel_box())
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	panel.add_child(v)
	v.add_child(UiAssets.title("Nouvelle expédition", 30))
	info = Label.new()
	info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_theme_color_override("font_color", Color(0.72, 0.72, 0.78))
	v.add_child(info)
	var living := Session.guild.living()
	if Tutorial.is_active(Session.guild):
		_build_tutorial(v, living.is_empty())

	var scroll := ScrollContainer.new()
	# Liste vide (nouveau joueur) : une ligne suffit, la place va au conseil du tutoriel.
	scroll.custom_minimum_size = Vector2(0, 300 if not living.is_empty() else 40)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 6)
	scroll.add_child(list)
	for h in living:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiAssets.panel_box(Color(0.16, 0.16, 0.2)))
		list.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)
		var cb := CheckBox.new()
		cb.toggled.connect(func(_on): _update())
		hb.add_child(cb)
		_checks[h.uid] = cb
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(56, 56)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = UiAssets.hero_mini(h.cls)
		hb.add_child(icon)
		var lab := RichTextLabel.new()
		lab.bbcode_enabled = true
		lab.fit_content = true
		lab.scroll_active = false
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lab.text = "[b][color=%s]%s[/color][/b] — %s niveau %d\n[color=#9a9aa8]PV %d · CA %d · %s[/color]" % [
			h.color, h.name, h.class_label(), h.level, h.max_hp, h.ac(), h.attack_summary()]
		hb.add_child(lab)
	if living.is_empty():
		var none := Label.new()
		none.text = "Aucun héros disponible : recrutez-en au moins un."
		list.add_child(none)
	# par défaut, les 4 premiers sont cochés
	var n := 0
	for uid in _checks:
		if n < MAX_PARTY:
			_checks[uid].button_pressed = true
			n += 1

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
		b.text = d["name"]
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
		b.tooltip_text = GameScreen._wrap(d["desc"])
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
	# Chapitre proposé seulement s'il n'attend pas un choix de la guilde (onglet Campagne).
	var chapter_index := Campaign.available_index(Session.guild)
	if contract_index == Session.CAMPAIGN and chapter_index < 0:
		contract_index = -1
	var cl := Label.new()
	cl.text = "Contrat :" if chapter_index < 0 else "Contrat ou campagne :"
	ctitle.add_child(cl)
	var renown := Label.new()
	renown.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	renown.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	renown.add_theme_color_override("font_color", Color("#ffd75e"))
	renown.text = "Renommée de la guilde : %d" % Session.guild.renown
	renown.mouse_filter = Control.MOUSE_FILTER_PASS
	renown.tooltip_text = "Chaque contrat réussi rapporte 1 point de renommée (sauf en difficulté facile) : +10 %% de prime par point (jusqu'à +100 %%) ; à partir de %d, un contrat du tableau promet aussi un objet unique." % Contracts.UNIQUE_RENOWN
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
			cb.text = "Campagne · " + Contracts.title(Campaign.next_contract(Session.guild))
			cb.tooltip_text = "Campagne « %s » : le prochain chapitre de l'histoire. Voir l'onglet Campagne de la guilde." % Campaign.data()["name"]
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
	tutorial_label.text = "[color=#ffd75e][b]Tutoriel[/b][/color] · " + (Tutorial.PARTY_EMPTY_TEXT if empty else Tutorial.PARTY_TEXT)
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


func selected() -> Array:
	var out: Array = []
	for uid in _checks:
		if _checks[uid].button_pressed:
			out.append(uid)
	return out


func _update() -> void:
	if start_btn == null:
		return   # appelé pendant la construction de l'écran
	var sel := selected()
	for uid in _checks:
		var cb: CheckBox = _checks[uid]
		cb.disabled = not cb.button_pressed and sel.size() >= MAX_PARTY
	start_btn.disabled = sel.is_empty()
	start_btn.text = "Partir à l'aventure ! (%d héros)" % sel.size()
	_depth_label.text = "Profondeur au 1er étage : %d" % start_depth(sel) if not sel.is_empty() else ""
	_depth_label.tooltip_text = "Profondeur du donjon au premier étage avec ce groupe et cette difficulté : elle fixe les monstres rencontrés, l'or et le niveau des objets trouvés."
	_update_contract(sel)
	info.text = "Choisissez de 1 à 4 héros. Le donjon s'adapte à leur niveau selon la difficulté. Les %d potion(s) de la guilde partent avec le groupe. Butin et or ne sont rapportés qu'en cas de victoire ; un groupe vaincu est perdu." % Session.guild.potions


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
		_contract_info.text += " [color=#9a9aa8](Pas de renommée en difficulté %s.)[/color]" % str(GameData.DIFFICULTIES[difficulty]["name"]).to_lower()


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
	var t := "[b]%s[/b] — %s, %d étages. %s" % [Contracts.title(c), GameData.THEMES[ch["theme"]]["name"], int(c["floors"]), Contracts.goal(c)]
	var fx := Campaign.effects(c)
	if not fx.is_empty():
		t += " [color=#8fd3ff]Vos choix : %s.[/color]" % "; ".join(fx)
	if lvl > 0 and lvl < int(ch["level"]):
		t += " [color=#ff8a6a]Niveau conseillé : %d (votre groupe : %d).[/color]" % [int(ch["level"]), lvl]
	else:
		t += " [color=#9a9aa8]Niveau conseillé : %d.[/color]" % int(ch["level"])
	t += "\n[color=#ffd75e]Prime : %d po si le groupe revient victorieux, objectif rempli ; le chapitre suivant s'ouvre alors. Raté, le chapitre peut être retenté.[/color]" % pr
	if not Contracts.gives_renown(difficulty):
		t += " [color=#9a9aa8](Pas de renommée en difficulté %s.)[/color]" % str(GameData.DIFFICULTIES[difficulty]["name"]).to_lower()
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
