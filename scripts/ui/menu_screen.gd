extends Control
## Menu principal : « Continuer » mis en avant (avec le lieu de la dernière sauvegarde), puis les
## campagnes, l'expédition libre et la guilde ; charger, réglages et nouveautés en petit dessous.
## Fond : UiAssets.add_dungeon_background.

signal new_game_pressed
signal campaigns_pressed
signal guild_pressed
signal multiplayer_pressed
signal settings_pressed
signal news_pressed
signal continue_pressed
signal load_slot_requested(slot: String)
signal quit_pressed

const SavePanel := preload("res://scripts/ui/save_panel.gd")
const GOLD := Color("#ffd75e")
const MUTED := Color(0.62, 0.62, 0.68)

## Boutons principaux, pour les tests : "continue", "campaigns", "expedition", "guild",
## "multiplayer", "load", "settings", "news", "quit".
var buttons: Dictionary = {}
## Chat en ligne, en bas à droite (null sans relais configuré).
var chat_panel: ChatPanel


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiAssets.add_dungeon_background(self)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	_add_chat()
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(440, 0)
	box.add_theme_constant_override("separation", 10)
	center.add_child(box)

	var logo := TextureRect.new()
	logo.texture = load("res://assets/logo_menu.png")
	logo.custom_minimum_size = Vector2(0, 150)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(logo)
	var title := Label.new()
	title.text = "Lames & Lanternes"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 52)
	title.add_theme_color_override("font_color", GOLD)
	title.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	title.add_theme_constant_override("shadow_offset_y", 3)
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Un jeu de rôle en donjon, au tour par tour"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", MUTED)
	box.add_child(sub)
	box.add_child(_spacer(10))

	# Grisé sans expédition en cours (aucune sauvegarde, ou seulement celles d'expéditions terminées).
	var cont_slot := Session.latest_slot(true)
	var can_continue := cont_slot != ""
	# Deux lignes de tailles différentes : l'action, puis le lieu de la partie en cours.
	var cont := _button(box, "continue", "", func(): continue_pressed.emit(), can_continue)
	cont.custom_minimum_size = Vector2(0, 70)
	cont.disabled = not can_continue
	if not can_continue:
		cont.tooltip_text = Lang.t("Aucune expédition en cours : partez en campagne ou en expédition libre.")
	var lines := VBoxContainer.new()
	lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 0)
	lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cont.add_child(lines)
	var place := _save_place(cont_slot) if can_continue else Lang.t("Aucune expédition en cours")
	for part in [[Lang.t("Continuer l'expédition"), 21, GOLD], [place, 15, Color("#d9c48a")]]:
		var l := Label.new()
		l.text = part[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_font_size_override("font_size", part[1])
		if part[1] > 18:
			l.add_theme_font_override("font", cont.get_theme_font("font"))   # gras, comme les boutons
		l.add_theme_color_override("font_color", part[2] if can_continue else cont.get_theme_color("font_disabled_color"))
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		lines.add_child(l)
	var camp := _button(box, "campaigns", Lang.t("Campagnes"), func(): campaigns_pressed.emit(), not can_continue)
	camp.tooltip_text = Lang.t("Les histoires de la guilde, chapitre après chapitre.")
	var free_btn := _button(box, "expedition", Lang.t("Expédition libre"), func(): new_game_pressed.emit())
	free_btn.tooltip_text = Lang.t("Une expédition au hasard, avec ou sans contrat du tableau de la guilde.")
	var guild_btn := _button(box, "guild", Lang.t("Guilde"), func(): guild_pressed.emit())
	guild_btn.tooltip_text = Lang.t("Héros, équipement, marchand, bâtiments et succès.")
	var multi := _button(box, "multiplayer", Lang.t("Multijoueur"), func(): multiplayer_pressed.emit())
	multi.tooltip_text = Lang.t("Jouer à plusieurs : héberger une partie avec les héros de votre guilde, ou rejoindre celle d'un autre joueur.")

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var load_btn := _button(row, "load", Lang.t("Charger"), _open_load, false, 40, 16)
	load_btn.disabled = not Session.has_save()
	load_btn.tooltip_text = Lang.t("Reprendre une autre partie sauvegardée.")
	_button(row, "settings", Lang.t("Réglages"), func(): settings_pressed.emit(), false, 40, 16)
	_button(row, "news", Lang.t("Nouveautés"), func(): news_pressed.emit(), false, 40, 16)
	for b in row.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	box.add_child(_spacer(6))
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_CENTER
	foot.add_theme_constant_override("separation", 16)
	box.add_child(foot)
	var quit := _button(foot, "quit", Lang.t("Quitter"), func(): quit_pressed.emit(), false, 34, 15)
	quit.custom_minimum_size.x = 120
	var ver := Label.new()
	ver.name = "Version"
	ver.text = Lang.f("Version %s", [ProjectSettings.get_setting("application/config/version", "?")])
	ver.add_theme_font_size_override("font_size", 14)
	ver.add_theme_color_override("font_color", Color("#c9a94a"))
	foot.add_child(ver)
	var srd := Label.new()
	srd.text = "Règles inspirées du SRD 5.1 (Wizards of the Coast, CC-BY-4.0)."
	srd.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	srd.add_theme_font_size_override("font_size", 12)
	srd.add_theme_color_override("font_color", Color(0.45, 0.45, 0.5))
	box.add_child(srd)


## Lieu de la dernière sauvegarde, sous « Continuer » : « Crypte, étage 2/3 · niveau 4 ».
func _save_place(slot: String) -> String:
	for s in Session.list_saves():
		if s["slot"] == slot:
			var meta: Dictionary = s["meta"]
			var theme: String = Lang.t(GameData.THEMES.get(meta.get("theme", "donjon"), GameData.THEMES["donjon"])["name"])
			return Lang.f("%s, étage %d/%d · niveau %d", [theme, int(meta.get("floor", 1)), int(meta.get("floors", GameData.FLOORS)), int(meta.get("level", 1))])
	return ""


func _spacer(h: int) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c


func _button(parent: Control, key: String, text: String, cb: Callable, primary: bool = false, height: int = 50, font_size: int = 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, height)
	b.add_theme_font_size_override("font_size", font_size)
	UiAssets.style_button(b, primary)
	b.pressed.connect(cb)
	parent.add_child(b)
	buttons[key] = b
	return b


func _open_load() -> void:
	var p := SavePanel.new()
	p.mode = "load"
	p.load_requested.connect(func(slot): load_slot_requested.emit(slot))
	add_child(p)


## Chat en ligne en bas à droite : proposé tant que le joueur ne l'a pas activé, puis ouvert à
## chaque passage au menu (connexion au relais).
func _add_chat() -> void:
	EnLigne.load_settings()
	if not EnLigne.available():
		return
	if EnLigne.chat_enabled:
		EnLigne.connect_hall()
	chat_panel = ChatPanel.new()
	chat_panel.log_height = 220
	chat_panel.anchor_left = 1.0
	chat_panel.anchor_top = 1.0
	chat_panel.anchor_right = 1.0
	chat_panel.anchor_bottom = 1.0
	chat_panel.offset_left = -400
	chat_panel.offset_right = -20
	chat_panel.offset_bottom = -20
	chat_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	add_child(chat_panel)
