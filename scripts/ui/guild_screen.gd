extends Control
## Gestion de la guilde : héros (fiche, équipement), coffre commun, marchand, bâtiments,
## campagne, statistiques et succès.

signal back_requested
signal recruit_requested
## « Préparer le chapitre » : ouvrir l'écran du groupe avec le chapitre de campagne choisi.
signal campaign_requested
## « Revoir l'épilogue » : écran de fin de la campagne.
signal epilogue_requested

var hero_list: ItemList
var sheet_mini: TextureRect
var sheet_text: RichTextLabel
var slots_box: GridContainer
var dismiss_btn: Button
var stash_list: ItemList
var stash_info: RichTextLabel
var equip_btn: Button
var sell_btn: Button
var forge_btn: Button
var shop_list: ItemList
var shop_info: RichTextLabel
var buy_btn: Button
var gold_label: Label
var message: Label
var confirm: ConfirmationDialog
## Bâtiments : texte, bouton de construction et bouton d'action (temple, bibliothèque) par clé.
var bld_info: Dictionary = {}
var bld_build: Dictionary = {}
var bld_action: Dictionary = {}
var tabs: TabContainer
## Onglet Campagne : histoire et chapitres, bouton du prochain chapitre, choix à faire entre deux
## chapitres (une ligne de boutons, un par option), épilogue et nouvelle partie de la campagne.
var campaign_text: RichTextLabel
var campaign_btn: Button
var choice_box: VBoxContainer
var choice_btns: Dictionary = {}
var epilogue_btn: Button
var restart_btn: Button
var restart_confirm: ConfirmationDialog
## Onglet Succès : statistiques de la guilde et liste des succès.
var achievements_text: RichTextLabel
## Succès débloqués par la dernière action, annoncés avec son message.
var _unlocked: Array = []

var selected_uid := -1
var _hero_uids: Array = []
var _shop_ids: Array = []
## Parchemins listés dans le coffre, après l'équipement (index de la liste - taille du coffre).
var _stash_scrolls: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	# barre du haut
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	root.add_child(top)
	top.add_child(UiAssets.title(Lang.t("La guilde des aventuriers"), 30))
	gold_label = Label.new()
	gold_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gold_label.add_theme_font_size_override("font_size", 20)
	gold_label.add_theme_color_override("font_color", Color("#ffd75e"))
	gold_label.mouse_filter = Control.MOUSE_FILTER_PASS   # bulle d'aide : détail des parchemins
	top.add_child(gold_label)
	var back := Button.new()
	back.text = "Retour au menu"
	back.pressed.connect(func(): back_requested.emit())
	top.add_child(back)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root.add_child(cols)

	# --- colonne 1 : liste des héros
	var c1 := _column(cols, 300)
	c1.add_child(UiAssets.title(Lang.t("Héros"), 22))
	hero_list = ItemList.new()
	hero_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hero_list.fixed_icon_size = Vector2i(44, 44)
	hero_list.max_text_lines = 2
	hero_list.auto_height = true
	hero_list.item_selected.connect(_on_hero_selected)
	c1.add_child(hero_list)
	var recruit := Button.new()
	recruit.text = "Recruter un héros"
	recruit.pressed.connect(func(): recruit_requested.emit())
	c1.add_child(recruit)
	dismiss_btn = Button.new()
	dismiss_btn.text = "Renvoyer ce héros"
	dismiss_btn.pressed.connect(_on_dismiss)
	c1.add_child(dismiss_btn)

	# --- colonne 2 : fiche du héros et équipement
	var c2 := _column(cols, 0)
	c2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	c2.add_child(head)
	sheet_mini = TextureRect.new()
	sheet_mini.custom_minimum_size = Vector2(200, 200)
	sheet_mini.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sheet_mini.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	head.add_child(sheet_mini)
	sheet_text = RichTextLabel.new()
	sheet_text.bbcode_enabled = true
	sheet_text.fit_content = true
	sheet_text.scroll_active = false
	sheet_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sheet_text)
	c2.add_child(UiAssets.title(Lang.t("Équipement"), 20))
	# Emplacements sur deux colonnes : les 8 tiennent sous la fiche sans défiler.
	slots_box = GridContainer.new()
	slots_box.columns = 2
	slots_box.add_theme_constant_override("h_separation", 6)
	slots_box.add_theme_constant_override("v_separation", 6)
	c2.add_child(slots_box)

	# --- colonne 3 : coffre et marchand
	var c3 := _column(cols, 470)
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	c3.add_child(tabs)
	var stash_tab := VBoxContainer.new()
	stash_tab.name = "Coffre"
	stash_tab.add_theme_constant_override("separation", 8)
	tabs.add_child(stash_tab)
	stash_list = ItemList.new()
	stash_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stash_list.fixed_icon_size = Vector2i(40, 40)
	stash_list.item_selected.connect(func(_i): _refresh_buttons())
	stash_tab.add_child(stash_list)
	stash_info = _info_label(stash_tab)
	var srow := HBoxContainer.new()
	stash_tab.add_child(srow)
	equip_btn = Button.new()
	equip_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	equip_btn.pressed.connect(_on_equip)
	srow.add_child(equip_btn)
	sell_btn = Button.new()
	sell_btn.pressed.connect(_on_sell)
	srow.add_child(sell_btn)
	forge_btn = Button.new()
	forge_btn.pressed.connect(_on_forge)
	stash_tab.add_child(forge_btn)
	var shop_tab := VBoxContainer.new()
	shop_tab.name = "Marchand"
	shop_tab.add_theme_constant_override("separation", 8)
	tabs.add_child(shop_tab)
	shop_list = ItemList.new()
	shop_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shop_list.fixed_icon_size = Vector2i(40, 40)
	shop_list.item_selected.connect(func(_i): _refresh_buttons())
	shop_tab.add_child(shop_list)
	shop_info = _info_label(shop_tab)
	buy_btn = Button.new()
	buy_btn.pressed.connect(_on_buy)
	shop_tab.add_child(buy_btn)
	var bld_scroll := ScrollContainer.new()
	bld_scroll.name = "Bâtiments"
	bld_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(bld_scroll)
	var bld_tab := VBoxContainer.new()
	bld_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bld_tab.add_theme_constant_override("separation", 10)
	bld_scroll.add_child(bld_tab)
	for id in Guild.BUILDINGS:
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", UiAssets.panel_box(Color(0.16, 0.16, 0.2)))
		bld_tab.add_child(box)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 6)
		box.add_child(v)
		bld_info[id] = _info_label(v)
		var row := HBoxContainer.new()
		v.add_child(row)
		var b := Button.new()
		b.pressed.connect(_on_build.bind(id))
		row.add_child(b)
		bld_build[id] = b
		if id != "forge":
			var a := Button.new()
			a.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			a.pressed.connect(_on_raise if id == "temple" else _on_study)
			row.add_child(a)
			bld_action[id] = a
	var camp_scroll := ScrollContainer.new()
	camp_scroll.name = "Campagne"
	camp_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(camp_scroll)
	var camp_tab := VBoxContainer.new()
	camp_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_tab.add_theme_constant_override("separation", 10)
	camp_scroll.add_child(camp_tab)
	campaign_btn = Button.new()
	campaign_btn.custom_minimum_size = Vector2(0, 40)
	campaign_btn.pressed.connect(func(): campaign_requested.emit())
	camp_tab.add_child(campaign_btn)
	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 8)
	camp_tab.add_child(choice_box)
	var end_row := HBoxContainer.new()
	end_row.add_theme_constant_override("separation", 8)
	camp_tab.add_child(end_row)
	epilogue_btn = Button.new()
	epilogue_btn.text = "Revoir l'épilogue"
	epilogue_btn.custom_minimum_size = Vector2(0, 40)
	epilogue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	epilogue_btn.pressed.connect(func(): epilogue_requested.emit())
	end_row.add_child(epilogue_btn)
	restart_btn = Button.new()
	restart_btn.text = "Recommencer la campagne"
	restart_btn.custom_minimum_size = Vector2(0, 40)
	restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart_btn.tooltip_text = "Rejouer la campagne depuis le chapitre 1, en faisant d'autres choix. Les succès et les statistiques restent acquis."
	restart_btn.pressed.connect(func(): restart_confirm.popup_centered())
	end_row.add_child(restart_btn)
	campaign_text = RichTextLabel.new()
	campaign_text.bbcode_enabled = true
	campaign_text.fit_content = true
	campaign_text.scroll_active = false
	campaign_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	camp_tab.add_child(campaign_text)
	var ach_scroll := ScrollContainer.new()
	ach_scroll.name = "Succès"
	ach_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(ach_scroll)
	achievements_text = RichTextLabel.new()
	achievements_text.bbcode_enabled = true
	achievements_text.fit_content = true
	achievements_text.scroll_active = false
	achievements_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ach_scroll.add_child(achievements_text)

	message = Label.new()
	message.add_theme_color_override("font_color", Color("#8fd3ff"))
	root.add_child(message)
	confirm = ConfirmationDialog.new()
	confirm.ok_button_text = Lang.t("Oui")
	confirm.cancel_button_text = Lang.t("Annuler")
	confirm.confirmed.connect(_do_dismiss)
	add_child(confirm)
	restart_confirm = ConfirmationDialog.new()
	restart_confirm.ok_button_text = Lang.t("Recommencer")
	restart_confirm.cancel_button_text = Lang.t("Annuler")
	restart_confirm.dialog_text = Lang.t("Recommencer la campagne au chapitre 1 ? Les chapitres et les choix seront à refaire ; les succès, les statistiques et les objets restent acquis.")
	restart_confirm.confirmed.connect(_restart_campaign)
	add_child(restart_confirm)

	_build_shop()
	var living := Session.guild.living()
	if not living.is_empty():
		selected_uid = living[0].uid
	elif not Session.guild.heroes.is_empty():
		selected_uid = Session.guild.heroes[0].uid
	refresh()
	_unlock_reached()


## À l'ouverture : débloque les succès déjà atteints sans action pour les déclencher, par exemple
## par une guilde sauvegardée avant l'arrivée des succès (bâtiments construits, héros de haut niveau).
func _unlock_reached() -> void:
	_unlocked = Session.guild.unlock_achievements()
	if _unlocked.is_empty():
		return
	Sons.play("niveau")
	Session.save_guild()
	_say(Lang.t("Bienvenue à la guilde."))
	refresh()


func _column(parent: Control, width: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiAssets.panel_box())
	if width > 0:
		panel.custom_minimum_size = Vector2(width, 0)
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	if width == 0:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return v


func _info_label(parent: Control) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.custom_minimum_size = Vector2(0, 44)
	parent.add_child(r)
	return r


func _hero() -> Creature:
	return Session.guild.hero(selected_uid)


func _say(text: String, ok: bool = true) -> void:
	message.add_theme_color_override("font_color", Color("#8fd3ff") if ok else Color("#ff8080"))
	message.text = text
	if not _unlocked.is_empty():
		message.add_theme_color_override("font_color", Color("#ffd75e"))
		message.text += Lang.f("   ★ Succès débloqué : %s !", [", ".join(_unlocked.map(func(a): return Lang.t(a["name"])))])
		_unlocked.clear()


## Enregistre la guilde, après avoir débloqué les succès que l'action vient d'atteindre
## (bâtiments, objets uniques, niveau des héros).
func _save() -> void:
	_unlocked = Session.guild.unlock_achievements()
	if not _unlocked.is_empty():
		Sons.play("niveau")
	Session.save_guild()


# ---------------------------------------------------------------- affichage

func refresh() -> void:
	var g: Guild = Session.guild
	gold_label.text = Lang.f("Or : %d po   ·   Potions de soins : %d   ·   Parchemins : %d   ·   Renommée : %d", [g.gold, g.potions, Guild.scrolls_count(g.scrolls), g.renown])
	gold_label.tooltip_text = Lang.f("Parchemins de la guilde : %s.\nRenommée : un point par contrat réussi (sauf en difficulté facile) ; +10 %% de prime par point (jusqu'à +100 %%).", [Guild.scrolls_text(g.scrolls)])
	hero_list.clear()
	_hero_uids.clear()
	for h in g.heroes:
		var txt := Lang.f("%s — %s niv. %d%s", [h.name, h.class_label(), h.level, Lang.t(" (mort)") if h.dead else ""])
		var idx := hero_list.add_item(txt, UiAssets.hero_mini(h.cls))
		if h.dead:
			hero_list.set_item_custom_fg_color(idx, Color(0.55, 0.45, 0.45))
		_hero_uids.append(h.uid)
		if h.uid == selected_uid:
			hero_list.select(idx)
	_refresh_sheet()
	_refresh_stash()
	_refresh_buttons()
	_refresh_buildings()
	_refresh_campaign()
	_refresh_achievements()


## Onglet Campagne : chapitres réussis (avec leur dénouement et le choix fait ensuite), choix à
## faire, prochain chapitre (réglé par les choix), chapitres à venir ; une fois la campagne
## terminée, épilogue et nouvelle partie.
func _refresh_campaign() -> void:
	var g: Guild = Session.guild
	var cp := Campaign.data(Campaign.id_of(g))
	var chs: Array = cp["chapters"]
	var done := Campaign.done(g)
	var nxt := Campaign.next_index(g)
	var pending := Campaign.pending_choice(g)
	var made := Campaign.choices_of(g)
	var t := "[b][color=#ffd75e]%s[/color][/b]\n[color=#b8b8c4]%s[/color]\n" % [Lang.t(cp["name"]), Lang.t(cp["pitch"])]
	for i in chs.size():
		var ch: Dictionary = chs[i]
		var head := Lang.f("Chapitre %d : %s", [i + 1, Lang.t(ch["title"])])
		if i < done:
			t += Lang.f("\n[color=#ffd75e]✓ [b]%s[/b][/color]\n[color=#9a9aa8][i]%s[/i][/color]\n", [head, Lang.t(ch["outro"])])
			for cho in cp.get("choices", []):
				var o := Campaign.option(cho, str(made.get(cho["id"], "")))
				if int(cho["after"]) == i and not o.is_empty():
					t += Lang.f("[color=#8fd3ff]Choix : %s.[/color]\n", [Lang.t(o["name"])])
		elif i == nxt and pending.is_empty():
			var c := Campaign.next_contract(g)
			t += Lang.f("\n[b]▶ %s[/b]\n[color=#9a9aa8]%s, %d étages · niveau conseillé %d[/color]\n%s\n[color=#ffd75e]Objectif : %s[/color]\n", [
				head, Lang.t(GameData.THEMES[ch["theme"]]["name"]), int(c["floors"]), int(ch["level"]), Lang.t(ch["intro"]), Contracts.goal(c)])
			var fx := Campaign.effects(c)
			if not fx.is_empty():
				t += Lang.f("[color=#8fd3ff]Vos choix : %s.[/color]\n", ["; ".join(fx)])
		else:
			t += Lang.f("\n[color=#6a6a78]Chapitre %d : à découvrir[/color]\n", [(i + 1)])
	if Campaign.finished(g):
		t += Lang.f("\n[b][color=#ffd75e]La campagne est terminée.[/color][/b] [color=#9a9aa8]Expéditions de campagne : %d · chapitres manqués : %d.[/color]", [
			int(g.campaign.get("attempts", 0)), int(g.campaign.get("fails", 0))])
	campaign_text.text = t.strip_edges()
	campaign_btn.visible = nxt >= 0 and pending.is_empty()
	campaign_btn.text = Lang.f("Préparer le chapitre %d", [(nxt + 1)])
	campaign_btn.disabled = g.living().is_empty()
	campaign_btn.tooltip_text = "Recrutez au moins un héros pour partir." if g.living().is_empty() else Lang.t("Choisir le groupe et la difficulté, puis partir pour ce chapitre.")
	epilogue_btn.get_parent().visible = Campaign.finished(g)
	_build_choice(pending)


## Choix à faire avant le prochain chapitre : la question, puis un bouton par option.
func _build_choice(cho: Dictionary) -> void:
	for ch in choice_box.get_children():
		ch.queue_free()
	choice_btns.clear()
	choice_box.visible = not cho.is_empty()
	if cho.is_empty():
		return
	var q := RichTextLabel.new()
	q.bbcode_enabled = true
	q.fit_content = true
	q.scroll_active = false
	q.text = Lang.f("[b][color=#ffd75e]Un choix vous attend avant le chapitre %d.[/color][/b]\n%s", [int(cho["after"]) + 2, Lang.t(cho["question"])])
	choice_box.add_child(q)
	for o in cho["options"]:
		var b := Button.new()
		b.text = "%s — %s" % [Lang.t(o["name"]), Lang.t(o["desc"])]
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.custom_minimum_size = Vector2(0, 52)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.pressed.connect(_choose.bind(cho["id"], o["id"]))
		choice_box.add_child(b)
		choice_btns[o["id"]] = b


func _choose(choice_id: String, option_id: String) -> void:
	var txt := Campaign.choose(Session.guild, choice_id, option_id)
	if txt == "":
		return
	_save()
	_say(txt)
	refresh()


func _restart_campaign() -> void:
	Campaign.restart(Session.guild)
	_save()
	_say(Lang.f("La campagne « %s » recommence au chapitre 1.", [Lang.t(Campaign.data(Campaign.id_of(Session.guild))["name"])]))
	refresh()


## Onglet Succès : statistiques cumulées, puis succès débloqués (dorés) et à venir (avec l'avancement).
func _refresh_achievements() -> void:
	var g: Guild = Session.guild
	var t := Lang.t("[b]Statistiques de la guilde[/b]\n")
	for pair in Achievements.STAT_LABELS:
		t += "%s : [b]%d[/b]\n" % [pair[1], g.stat(pair[0])]
	t += Lang.f("\n[b]Succès : %d / %d[/b]\n", [g.achievements.size(), Achievements.LIST.size()])
	for a in Achievements.LIST:
		if g.achievements.has(a["id"]):
			t += Lang.f("[color=#ffd75e]★ [b]%s[/b] — %s[/color]\n", [Lang.t(a["name"]), Lang.t(a["desc"])])
	for a in Achievements.LIST:
		if not g.achievements.has(a["id"]):
			var cur := mini(Achievements.value(g, a["stat"]), int(a["target"]))
			t += Lang.f("[color=#7a7a88]★ %s — %s (%d / %d)[/color]\n", [Lang.t(a["name"]), Lang.t(a["desc"]), cur, int(a["target"])])
	achievements_text.text = t.strip_edges()


## Bâtiments : état, prix, et action sur le héros choisi (temple, bibliothèque).
func _refresh_buildings() -> void:
	var g: Guild = Session.guild
	var h := _hero()
	for id in Guild.BUILDINGS:
		var bd: Dictionary = Guild.BUILDINGS[id]
		var built := g.has_building(id)
		var state := Lang.t("[color=#8ef08e]construite[/color]") if built else Lang.f("[color=#9a9aa8]à construire : %d po[/color]", [int(bd["price"])])
		if id == "temple":
			state = state.replace("construite", "construit")
		var t := "[b]%s[/b] — %s\n%s" % [Lang.t(bd["name"]), state, Lang.t(bd["desc"])]
		var b: Button = bld_build[id]
		b.visible = not built
		b.text = Lang.f("Construire (%d po)", [int(bd["price"])])
		b.disabled = g.gold < int(bd["price"])
		if bld_action.has(id):
			var a: Button = bld_action[id]
			a.visible = built
			if id == "temple":
				if h != null and h.dead:
					a.text = Lang.f("Ressusciter %s (%d po)", [h.name, Guild.raise_cost(h)])
					a.disabled = g.gold < Guild.raise_cost(h)
				else:
					a.text = "Ressusciter (choisir un héros mort)"
					a.disabled = true
			else:
				var why: String = g.study_reason(h) if h != null else Lang.t("Choisissez un héros.")
				if h != null and why == "":
					a.text = Lang.f("Faire étudier %s : niveau %d (%d po)", [h.name, h.level + 1, Guild.study_cost(h)])
					a.disabled = g.gold < Guild.study_cost(h)
				else:
					a.text = "Faire étudier (niveau suivant)"
					a.disabled = true
					if built:
						t += "\n[color=#ff8080]%s[/color]" % why
		elif built:
			t += Lang.t("\n[color=#9a9aa8]Choisissez une arme, une armure ou un bouclier dans le coffre.[/color]")
		bld_info[id].text = t


## Prochaine capacité ou prochain sort à débloquer.
func _next_unlock(h: Creature) -> String:
	if h.level >= GameData.MAX_LEVEL:
		return ""
	var feats: Dictionary = GameData.CLASSES[h.cls]["features"]
	for lv in range(h.level + 1, GameData.MAX_LEVEL + 1):
		var parts: Array = []
		if feats.has(lv):
			parts.append(GameData.feature_name(feats[lv]))
		for sp_id in GameData.CLASSES[h.cls]["spells"]:
			if GameData.learn_level(h.cls, sp_id) == lv:
				parts.append(Lang.t(GameData.SPELLS[sp_id]["name"]))
		if not parts.is_empty():
			return Lang.f("niveau %d — %s", [lv, ", ".join(parts)])
	return ""


func _refresh_sheet() -> void:
	for ch in slots_box.get_children():
		ch.queue_free()
	var h := _hero()
	if h == null:
		sheet_mini.texture = null
		sheet_text.text = "[i]Aucun héros dans la guilde. Recrutez-en un ![/i]"
		dismiss_btn.disabled = true
		return
	dismiss_btn.disabled = false
	sheet_mini.texture = UiAssets.hero_mini(h.cls)
	sheet_mini.modulate = Color(0.45, 0.45, 0.45) if h.dead else Color.WHITE
	var next_xp: int = GameData.XP_THRESHOLDS[h.level] if h.level < GameData.MAX_LEVEL else h.xp
	var t := "[font_size=26][b][color=%s]%s[/color][/b][/font_size]%s\n" % [h.color, h.name, Lang.t("  [color=#ff6b6b](mort)[/color]") if h.dead else ""]
	t += Lang.f("%s, niveau %d — PX %d / %d\n", [h.class_label(), h.level, h.xp, next_xp])
	t += Lang.f("[b]PV[/b] %d   [b]CA[/b] %d   [b]Vitesse[/b] %d cases\n", [h.max_hp, h.ac(), h.speed])
	var ab_parts: Array = []
	for ab in GameData.ABILITIES:
		ab_parts.append("[b]%s[/b] %d (%s)" % [Lang.t(GameData.ABILITY_SHORT[ab]), h.abilities[ab], GameData.signed(h.mod(ab))])
	t += "  ".join(ab_parts) + "\n"
	t += Lang.f("[b]Attaques[/b] : %s", [h.attack_summary()])
	if not h.spells().is_empty():
		var names: Array = []
		for sp in h.spells():
			names.append(Lang.t(GameData.SPELLS[sp]["name"]))
		t += Lang.f("\n[b]Sorts[/b] (réserve %d, DD %d) : %s", [h.slots_max, h.spell_dc(), ", ".join(names)])
	var feats: Array = []
	for f in GameData.features_for(h.cls, h.level):
		feats.append(GameData.feature_name(f))
	t += Lang.f("\n[b]Capacités[/b] : %s", [", ".join(feats)])
	var nxt := _next_unlock(h)
	if nxt != "":
		t += Lang.f("\n[color=#9a9aa8]Prochain palier : %s[/color]", [nxt])
	sheet_text.text = t
	for slot in GameData.EQUIP_SLOTS:
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", UiAssets.panel_box(Color(0.16, 0.16, 0.2)))
		row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slots_box.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 12)
		row.add_child(hb)
		var it = h.equipment.get(slot)
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(52, 52)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = UiAssets.item_icon(it["id"]) if it != null else null
		hb.add_child(icon)
		var lab := RichTextLabel.new()
		lab.bbcode_enabled = true
		lab.fit_content = true
		lab.scroll_active = false
		lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lab.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		if it != null:
			lab.text = "[color=#9a9aa8]%s[/color]\n[b]%s[/b] — %s" % [Lang.t(GameData.SLOT_NAMES[slot]), GameData.item_name(it), GameData.item_stats(it)]
			if GameData.is_unique(it):
				lab.text = lab.text.replace("[b]%s[/b]" % GameData.item_name(it), "[b][color=%s]%s[/color][/b]" % [GameData.UNIQUE_COLOR, GameData.item_name(it)])
			lab.tooltip_text = GameData.item_tooltip(it)
			icon.tooltip_text = lab.tooltip_text
		else:
			var empty := Lang.t("vide")
			if slot == "armure" and h.cls == "magicien":
				empty = Lang.t("vide (Armure du mage : CA 13 + DEX)")
			elif slot == "armure" and h.cls == "barbare":
				empty = Lang.t("vide (Défense sans armure : CA 10 + DEX + CON)")
			elif slot == "armure" and h.cls == "moine":
				empty = Lang.t("vide (Défense sans armure : CA 10 + DEX + SAG)")
			elif slot == "armure" and h.cls == "ensorceleur":
				empty = Lang.t("vide (Lignée draconique : CA 13 + DEX)")
			lab.text = "[color=#9a9aa8]%s[/color]\n[color=#6a6a78]— %s —[/color]" % [Lang.t(GameData.SLOT_NAMES[slot]), empty]
		hb.add_child(lab)
		var rm := Button.new()
		rm.text = "Retirer"
		rm.disabled = it == null
		rm.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		rm.pressed.connect(_on_unequip.bind(slot))
		hb.add_child(rm)


func _refresh_stash() -> void:
	stash_list.clear()
	var h := _hero()
	for it in Session.guild.stash:
		var usable := h != null and GameData.can_use(h.cls, it["id"])
		var idx := stash_list.add_item("%s — %s" % [GameData.item_name(it), GameData.item_stats(it)], UiAssets.item_icon(it["id"]))
		stash_list.set_item_tooltip(idx, GameData.item_tooltip(it))
		if not usable:
			stash_list.set_item_custom_fg_color(idx, Color(0.55, 0.55, 0.6))
		elif GameData.is_unique(it):
			stash_list.set_item_custom_fg_color(idx, Color(GameData.UNIQUE_COLOR))
	_stash_scrolls.clear()
	for sid in GameData.scroll_ids():
		var n := int(Session.guild.scrolls.get(sid, 0))
		if n <= 0:
			continue
		_stash_scrolls.append(sid)
		var sidx := stash_list.add_item(Lang.f("%s × %d", [Lang.t(GameData.ITEMS[sid]["name"]), n]), UiAssets.item_icon(sid))
		stash_list.set_item_tooltip(sidx, Lang.f("Lisible par : %s.", [", ".join(GameData.scroll_classes(sid))]))
		if h == null or not GameData.can_use(h.cls, sid):
			stash_list.set_item_custom_fg_color(sidx, Color(0.55, 0.55, 0.6))
	if Session.guild.stash.is_empty() and _stash_scrolls.is_empty():
		stash_info.text = "[color=#9a9aa8]Le coffre est vide. Le butin de vos expéditions victorieuses arrive ici.[/color]"


func _build_shop() -> void:
	shop_list.clear()
	_shop_ids.clear()
	shop_list.add_item(Lang.f("Potion de soins (2d4+2 PV) — %d po", [GameData.POTION_PRICE]), UiAssets.item_icon("potion"))
	_shop_ids.append("potion")
	# Parchemins juste après les potions, puis l'équipement.
	var ids: Array = GameData.scroll_ids()
	ids.append_array(GameData.ITEMS.keys().filter(func(id): return GameData.ITEMS[id]["slot"] != "parchemin"))
	for id in ids:
		var d: Dictionary = GameData.ITEMS[id]
		if not d.get("shop", true):
			continue
		var it := {"id": id, "bonus": 0}
		shop_list.add_item(Lang.f("%s — %s — %d po", [Lang.t(d["name"]), GameData.item_stats(it), d["price"]]), UiAssets.item_icon(id))
		shop_list.set_item_tooltip(shop_list.item_count - 1, GameData.item_tooltip(it))
		_shop_ids.append(id)


func _refresh_buttons() -> void:
	var h := _hero()
	var sel := stash_list.get_selected_items()
	var has_sel := not sel.is_empty()
	equip_btn.text = Lang.f("Équiper sur %s", [h.name]) if h != null else Lang.t("Équiper")
	equip_btn.disabled = not has_sel or h == null or h.dead
	sell_btn.disabled = not has_sel
	sell_btn.text = "Vendre"
	if has_sel and sel[0] >= Session.guild.stash.size():
		# Parchemin : il ne s'équipe pas, il part avec le groupe.
		var sid: String = _stash_scrolls[sel[0] - Session.guild.stash.size()]
		equip_btn.disabled = true
		sell_btn.text = Lang.f("Vendre 1 (%d po)", [(GameData.item_value({"id": sid, "bonus": 0}) / 2)])
		var who := Lang.f("Lisible par : %s.", [", ".join(GameData.scroll_classes(sid))])
		var readers: Array = Session.guild.living().filter(func(x): return GameData.can_use(x.cls, sid)).map(func(x): return x.name)
		var dispo := (Lang.f("Dans la guilde : %s.", [", ".join(readers)])) if not readers.is_empty() else Lang.t("[color=#ff8080]Aucun héros de la guilde ne sait le lire.[/color]")
		stash_info.text = Lang.f("%s %s\nLes parchemins ne s'équipent pas : ils partent tous avec le groupe et se lisent pendant l'expédition.", [who, dispo])
	elif has_sel:
		var it: Dictionary = Session.guild.stash[sel[0]]
		sell_btn.text = Lang.f("Vendre (%d po)", [(GameData.item_value(it) / 2)])
		if h != null:
			var ok := GameData.can_use(h.cls, it["id"])
			stash_info.text = (Lang.f("[color=#8ef08e]%s peut l'utiliser.[/color]", [h.name])) if ok else (Lang.f("[color=#ff8080]Un %s ne sait pas utiliser cet objet.[/color]", [Lang.t(GameData.CLASSES[h.cls]["name"]).to_lower()]))
			equip_btn.disabled = equip_btn.disabled or not ok
	elif not Session.guild.stash.is_empty() or not _stash_scrolls.is_empty():
		stash_info.text = "[color=#9a9aa8]Sélectionnez un objet. En gris : inutilisable par le héros choisi.[/color]"
	_refresh_forge(sel)
	var ssel := shop_list.get_selected_items()
	buy_btn.disabled = ssel.is_empty()
	buy_btn.text = "Acheter"
	if not ssel.is_empty():
		var id: String = _shop_ids[ssel[0]]
		var price: int = GameData.POTION_PRICE if id == "potion" else int(GameData.ITEMS[id]["price"])
		buy_btn.text = Lang.f("Acheter (%d po)", [price])
		buy_btn.disabled = Session.guild.gold < price
		if id == "potion":
			shop_info.text = "Les potions de la guilde partent toutes avec le groupe en expédition."
		elif GameData.ITEMS[id]["slot"] == "parchemin":
			var who := ", ".join(GameData.scroll_classes(id))
			shop_info.text = Lang.f("À usage unique, lu pendant l'expédition par un héros de cette classe : %s. Les parchemins de la guilde partent tous avec le groupe.", [who])
		elif h != null:
			var ok := GameData.can_use(h.cls, id)
			shop_info.text = (Lang.f("[color=#8ef08e]%s saurait l'utiliser.[/color]", [h.name])) if ok else (Lang.f("[color=#ff8080]Un %s ne sait pas utiliser cet objet.[/color]", [Lang.t(GameData.CLASSES[h.cls]["name"]).to_lower()]))
	else:
		shop_info.text = "[color=#9a9aa8]Prix du SRD. Le marchand rachète vos objets à moitié prix.[/color]"


## Bouton de la forge, sous le coffre : visible une fois la forge construite.
func _refresh_forge(sel: PackedInt32Array) -> void:
	var g: Guild = Session.guild
	forge_btn.visible = g.has_building("forge")
	forge_btn.tooltip_text = ""
	if sel.is_empty() or sel[0] >= g.stash.size():
		forge_btn.text = "Forger (choisir une arme, une armure ou un bouclier)"
		forge_btn.disabled = true
		return
	var it: Dictionary = g.stash[sel[0]]
	var why := Guild.forge_reason(it)
	if why != "":
		forge_btn.text = "Forger : impossible"
		forge_btn.tooltip_text = why
		forge_btn.disabled = true
		return
	forge_btn.text = Lang.f("Forger : %s +%d (%d po)", [Lang.t(GameData.ITEMS[it["id"]]["name"]), int(it.get("bonus", 0)) + 1, Guild.forge_cost(it)])
	forge_btn.disabled = g.gold < Guild.forge_cost(it)


# ---------------------------------------------------------------- actions

func _on_hero_selected(idx: int) -> void:
	selected_uid = _hero_uids[idx]
	_refresh_sheet()
	_refresh_stash()
	_refresh_buttons()
	_refresh_buildings()


func _on_unequip(slot: String) -> void:
	var h := _hero()
	if h == null:
		return
	Session.guild.unequip(h.uid, slot)
	_save()
	Sons.play("equiper")
	_say(Lang.f("%s range son équipement dans le coffre.", [h.name]))
	refresh()


func _on_equip() -> void:
	var sel := stash_list.get_selected_items()
	var h := _hero()
	if sel.is_empty() or h == null or sel[0] >= Session.guild.stash.size():
		return
	var item_label := GameData.item_name(Session.guild.stash[sel[0]])
	var err := Session.guild.equip(h.uid, sel[0])
	if err != "":
		_say(err, false)
		return
	_save()
	Sons.play("equiper")
	_say(Lang.f("%s s'équipe : %s.", [h.name, item_label]))
	refresh()


func _on_sell() -> void:
	var sel := stash_list.get_selected_items()
	if sel.is_empty():
		return
	if sel[0] >= Session.guild.stash.size():
		var sid: String = _stash_scrolls[sel[0] - Session.guild.stash.size()]
		var gain := Session.guild.sell_scroll(sid)
		_save()
		Sons.play("pieces")
		_say(Lang.f("Vendu : %s pour %d po.", [Lang.t(GameData.ITEMS[sid]["name"]), gain]))
		refresh()
		return
	var item_label := GameData.item_name(Session.guild.stash[sel[0]])
	var value := Session.guild.sell(sel[0])
	_save()
	Sons.play("pieces")
	_say(Lang.f("Vendu : %s pour %d po.", [item_label, value]))
	refresh()


func _on_buy() -> void:
	var ssel := shop_list.get_selected_items()
	if ssel.is_empty():
		return
	var id: String = _shop_ids[ssel[0]]
	var err := Session.guild.buy(id)
	if err != "":
		_say(err, false)
		return
	_save()
	Sons.play("pieces")
	_say(Lang.f("Acheté : %s.", [(Lang.t("Potion de soins") if id == "potion" else Lang.t(GameData.ITEMS[id]["name"]))]))
	refresh()


func _on_build(id: String) -> void:
	var err := Session.guild.build(id)
	if err != "":
		_say(err, false)
		return
	_save()
	Sons.play("pieces")
	_say(Lang.f("%s construite pour la guilde !", [Lang.t(Guild.BUILDINGS[id]["name"])]) if id != "temple" else Lang.t("Temple construit pour la guilde !"))
	refresh()


func _on_forge() -> void:
	var sel := stash_list.get_selected_items()
	if sel.is_empty() or sel[0] >= Session.guild.stash.size():
		return
	var index := sel[0]
	var err := Session.guild.forge(index)
	if err != "":
		_say(err, false)
		return
	_save()
	Sons.play("equiper")
	var it: Dictionary = Session.guild.stash[index]
	_say(Lang.f("La forge rend son œuvre : %s.", [GameData.item_name(it)]))
	refresh()
	stash_list.select(index)
	_refresh_buttons()


func _on_raise() -> void:
	var h := _hero()
	if h == null:
		return
	var err := Session.guild.raise_dead(h.uid)
	if err != "":
		_say(err, false)
		return
	_save()
	Sons.play("soin")
	_say(Lang.f("Les prêtres du temple ramènent %s à la vie !", [h.name]))
	refresh()


func _on_study() -> void:
	var h := _hero()
	if h == null:
		return
	var err := Session.guild.study(h.uid)
	if err != "":
		_say(err, false)
		return
	_save()
	Sons.play("niveau")
	_say(Lang.f("Après de longues heures à la bibliothèque, %s passe au niveau %d.", [h.name, h.level]))
	refresh()


func _on_dismiss() -> void:
	var h := _hero()
	if h == null:
		return
	confirm.dialog_text = Lang.f("Renvoyer définitivement %s ? Son équipement sera rangé dans le coffre.", [h.name]) if not h.dead \
		else Lang.f("Retirer %s de la liste des héros ? Son équipement sera rangé dans le coffre.", [h.name])
	confirm.popup_centered()


func _do_dismiss() -> void:
	var h := _hero()
	if h == null:
		return
	Session.guild.dismiss(h.uid)
	_save()
	_say(Lang.f("%s a quitté la guilde.", [h.name]))
	selected_uid = Session.guild.heroes[0].uid if not Session.guild.heroes.is_empty() else -1
	refresh()
