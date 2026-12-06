extends Control
## Menu principal.

signal new_game_pressed
signal guild_pressed
signal settings_pressed
signal news_pressed
signal continue_pressed
signal load_slot_requested(slot: String)
signal quit_pressed

const SavePanel := preload("res://scripts/ui/save_panel.gd")


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(460, 0)
	box.add_theme_constant_override("separation", 14)
	center.add_child(box)

	var logo := TextureRect.new()
	logo.texture = load("res://assets/logo_menu.png")
	logo.custom_minimum_size = Vector2(0, 170)
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	box.add_child(logo)
	var title := Label.new()
	title.text = "Lames & Lanternes"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 60)
	title.add_theme_color_override("font_color", Color("#ffd75e"))
	box.add_child(title)
	var sub := Label.new()
	sub.text = "Un jeu de rôle en donjon, au tour par tour"
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.add_theme_color_override("font_color", Color(0.75, 0.75, 0.8))
	box.add_child(sub)
	var ver := Label.new()
	ver.name = "Version"
	ver.text = Lang.f("Version %s", [ProjectSettings.get_setting("application/config/version", "?")])
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ver.add_theme_font_size_override("font_size", 15)
	ver.add_theme_color_override("font_color", Color("#c9a94a"))
	box.add_child(ver)
	var g: Guild = Session.guild
	var summary := Label.new()
	summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	summary.add_theme_color_override("font_color", Color(0.75, 0.75, 0.8))
	summary.text = Lang.f("Guilde : %d héros · %d po · %d potion(s)", [g.living().size(), g.gold, g.potions])
	box.add_child(summary)
	box.add_child(HSeparator.new())

	_button(box, Lang.t("Nouvelle expédition"), func(): new_game_pressed.emit())
	var cont := _button(box, Lang.t("Continuer l'expédition"), func(): continue_pressed.emit())
	cont.disabled = not Session.has_save()
	var load_btn := _button(box, Lang.t("Charger une partie"), _open_load)
	load_btn.disabled = cont.disabled
	_button(box, Lang.t("Héros et équipement"), func(): guild_pressed.emit())
	_button(box, Lang.t("Réglages"), func(): settings_pressed.emit())
	_button(box, Lang.t("Nouveautés"), func(): news_pressed.emit())
	var multi := _button(box, Lang.t("Multijoueur (bientôt)"), func(): pass)
	multi.disabled = true
	_button(box, Lang.t("Quitter"), func(): quit_pressed.emit())

	var foot := Label.new()
	foot.text = "Règles inspirées du SRD 5.1 (Wizards of the Coast, CC-BY-4.0)."
	foot.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	foot.add_theme_font_size_override("font_size", 12)
	foot.add_theme_color_override("font_color", Color(0.5, 0.5, 0.55))
	box.add_child(foot)


func _button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 46)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _open_load() -> void:
	var p := SavePanel.new()
	p.mode = "load"
	p.load_requested.connect(func(slot): load_slot_requested.emit(slot))
	add_child(p)
