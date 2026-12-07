extends Control
## Écran Campagnes, ouvert depuis le menu principal : à gauche la liste des campagnes (avec leur
## avancement), à droite la campagne choisie : histoire et chapitres, choix à faire entre deux
## chapitres (une ligne de boutons, un par option), bouton du prochain chapitre, épilogue et
## nouvelle partie de la campagne. La campagne choisie est retenue dans la guilde (campaign_id).

signal back_requested
## « Préparer le chapitre » : ouvrir l'écran du groupe avec le prochain chapitre de la campagne choisie.
signal chapter_requested
## « Revoir l'épilogue » : écran de fin de la campagne choisie.
signal epilogue_requested

## Bouton de chaque campagne de la liste, par id.
var campaign_btns: Dictionary = {}
var campaign_text: RichTextLabel
var chapter_btn: Button
var choice_box: VBoxContainer
var choice_btns: Dictionary = {}
var end_row: HBoxContainer
var epilogue_btn: Button
var restart_btn: Button
var restart_confirm: ConfirmationDialog
var message: Label
## Succès débloqués par la dernière action, annoncés avec son message.
var _unlocked: Array = []


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiAssets.add_dungeon_background(self)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)

	var top := HBoxContainer.new()
	root.add_child(top)
	var title := UiAssets.title(Lang.t("Campagnes"), 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var back := Button.new()
	back.text = "Retour au menu  [Échap]"
	back.custom_minimum_size = Vector2(0, 40)
	UiAssets.style_button(back)
	back.pressed.connect(func(): back_requested.emit())
	top.add_child(back)

	var cols := HBoxContainer.new()
	cols.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cols.add_theme_constant_override("separation", 16)
	root.add_child(cols)

	# --- liste des campagnes
	var left := _column(cols, 320)
	var group := ButtonGroup.new()
	for id in Campaign.ids():
		var b := Button.new()
		b.toggle_mode = true
		b.button_group = group
		b.custom_minimum_size = Vector2(0, 64)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		UiAssets.style_button(b)
		b.pressed.connect(_select.bind(id))
		left.add_child(b)
		campaign_btns[id] = b
	var more := Label.new()
	more.text = "D'autres campagnes viendront s'ajouter ici."
	more.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	more.add_theme_color_override("font_color", Color(0.5, 0.5, 0.56))
	left.add_child(more)

	# --- campagne choisie
	var right := _column(cols, 0)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right.add_child(scroll)
	var detail := VBoxContainer.new()
	detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation", 10)
	scroll.add_child(detail)
	campaign_text = RichTextLabel.new()
	campaign_text.bbcode_enabled = true
	campaign_text.fit_content = true
	campaign_text.scroll_active = false
	campaign_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_child(campaign_text)
	choice_box = VBoxContainer.new()
	choice_box.add_theme_constant_override("separation", 8)
	detail.add_child(choice_box)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	right.add_child(actions)
	chapter_btn = Button.new()
	chapter_btn.custom_minimum_size = Vector2(0, 46)
	chapter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chapter_btn.add_theme_font_size_override("font_size", 18)
	UiAssets.style_button(chapter_btn, true)
	chapter_btn.pressed.connect(func(): chapter_requested.emit())
	actions.add_child(chapter_btn)
	end_row = HBoxContainer.new()
	end_row.add_theme_constant_override("separation", 8)
	end_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(end_row)
	epilogue_btn = Button.new()
	epilogue_btn.text = "Revoir l'épilogue"
	epilogue_btn.custom_minimum_size = Vector2(0, 46)
	epilogue_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiAssets.style_button(epilogue_btn)
	epilogue_btn.pressed.connect(func(): epilogue_requested.emit())
	end_row.add_child(epilogue_btn)
	restart_btn = Button.new()
	restart_btn.text = "Recommencer la campagne"
	restart_btn.custom_minimum_size = Vector2(0, 46)
	restart_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	restart_btn.tooltip_text = "Rejouer la campagne depuis le chapitre 1, en faisant d'autres choix. Les succès et les statistiques restent acquis."
	UiAssets.style_button(restart_btn)
	restart_btn.pressed.connect(func(): restart_confirm.popup_centered())
	end_row.add_child(restart_btn)

	message = Label.new()
	message.add_theme_color_override("font_color", Color("#8fd3ff"))
	root.add_child(message)
	restart_confirm = ConfirmationDialog.new()
	restart_confirm.ok_button_text = Lang.t("Recommencer")
	restart_confirm.cancel_button_text = Lang.t("Annuler")
	restart_confirm.dialog_text = Lang.t("Recommencer la campagne au chapitre 1 ? Les chapitres et les choix seront à refaire ; les succès, les statistiques et les objets restent acquis.")
	restart_confirm.confirmed.connect(_restart_campaign)
	add_child(restart_confirm)

	campaign_btns[Campaign.id_of(Session.guild)].button_pressed = true
	refresh()


func _column(parent: Control, width: int) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", UiAssets.panel_box())
	if width > 0:
		panel.custom_minimum_size = Vector2(width, 0)
	else:
		panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	return v


## Choisit la campagne présentée (et suivie par l'écran du groupe) ; retenue dans la guilde.
func _select(id: String) -> void:
	if Session.guild.campaign_id == id:
		return
	Session.guild.campaign_id = id
	Session.save_guild()
	message.text = ""
	refresh()


## Avancement d'une campagne en quelques mots, sous son nom dans la liste.
static func status_text(g: Guild, id: String) -> String:
	if Campaign.finished(g, id):
		return Lang.t("Terminée")
	if not Campaign.started(g, id):
		return Lang.t("À commencer")
	return Lang.f("Chapitre %d sur %d", [Campaign.next_index(g, id) + 1, Campaign.chapters(id).size()])


func refresh() -> void:
	var g: Guild = Session.guild
	for id in campaign_btns:
		campaign_btns[id].text = "%s\n%s" % [Lang.t(Campaign.data(id)["name"]), status_text(g, id)]
	var cp := Campaign.data(Campaign.id_of(g))
	var chs: Array = cp["chapters"]
	var done := Campaign.done(g)
	var nxt := Campaign.next_index(g)
	var pending := Campaign.pending_choice(g)
	var made := Campaign.choices_of(g)
	var t := "[font_size=24][b][color=#ffd75e]%s[/color][/b][/font_size]\n[color=#b8b8c4]%s[/color]\n" % [Lang.t(cp["name"]), Lang.t(cp["pitch"])]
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
		var p := Campaign.progress(g)
		t += Lang.f("\n[b][color=#ffd75e]La campagne est terminée.[/color][/b] [color=#9a9aa8]Expéditions de campagne : %d · chapitres manqués : %d.[/color]", [
			int(p.get("attempts", 0)), int(p.get("fails", 0))])
	campaign_text.text = t.strip_edges()
	chapter_btn.visible = nxt >= 0 and pending.is_empty()
	chapter_btn.text = Lang.f("Préparer le chapitre %d", [(nxt + 1)])
	chapter_btn.disabled = g.living().is_empty()
	chapter_btn.tooltip_text = "Recrutez au moins un héros pour partir." if g.living().is_empty() else Lang.t("Choisir le groupe et la difficulté, puis partir pour ce chapitre.")
	end_row.visible = Campaign.finished(g)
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
		UiAssets.style_button(b)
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


func _say(text: String) -> void:
	message.add_theme_color_override("font_color", Color("#8fd3ff"))
	message.text = text
	if not _unlocked.is_empty():
		message.add_theme_color_override("font_color", Color("#ffd75e"))
		message.text += Lang.f("   ★ Succès débloqué : %s !", [", ".join(_unlocked.map(func(a): return Lang.t(a["name"])))])
		_unlocked.clear()


func _save() -> void:
	_unlocked = Session.guild.unlock_achievements()
	if not _unlocked.is_empty():
		Sons.play("niveau")
	Session.save_guild()


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		back_requested.emit()
